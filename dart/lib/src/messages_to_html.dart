import 'dart:async';
import 'dart:convert';

import 'package:cucumber_html_formatter/src/assets.g.dart' as assets;
import 'package:cucumber_html_formatter/src/html_report_options.dart';
import 'package:cucumber_messages/cucumber_messages.dart';

/// Writes Cucumber messages incrementally into a standalone HTML report.
///
/// Call [close] to finish the report. The caller owns the sink and must flush
/// or close it to observe asynchronous IO errors.
final class MessagesToHtmlWriter {
  /// Creates a writer using [out] and optional report customizations.
  MessagesToHtmlWriter(
    StringSink out, {
    HtmlReportOptions options = const HtmlReportOptions(),
  }) : _out = out,
       _template = _Template(options);

  final StringSink _out;
  final _Template _template;
  bool _first = true;
  bool _closed = false;

  /// Writes an envelope in input order.
  ///
  /// Throws [StateError] after [close] or a synchronous output failure.
  void write(Envelope envelope) {
    if (_closed) {
      throw StateError('Stream closed');
    }
    final json = _encode(envelope);
    // A partially failed sink write cannot safely be retried.
    _closed = true;
    if (_first) {
      _writeParts(_template.header);
    } else {
      _out.write(',');
    }
    _out.write(json);
    _first = false;
    _closed = false;
  }

  void _writeParts(List<String> parts) => parts.forEach(_out.write);

  /// Finishes the report without closing the caller's sink.
  ///
  /// Repeated calls have no effect.
  void close() {
    if (_closed) {
      return;
    }
    _closed = true;
    if (_first) _writeParts(_template.header);
    _writeParts(_template.footer);
  }
}

/// Converts messages to standalone HTML without buffering the full stream.
///
/// For broadcast input, start listening to the report before emitting messages.
/// Input completion finishes the report. Errors or cancellation can leave
/// partial HTML.
Stream<String> messagesToHtml(
  Stream<Envelope> envelopes, {
  HtmlReportOptions options = const HtmlReportOptions(),
}) {
  return Stream<String>.multi((output) {
    // Listen immediately so a broadcast source cannot lose events before
    // the async generator starts. Forward pauses while it yields the header.
    final input = StreamController<Envelope>(sync: true);
    final source = envelopes.listen(
      input.add,
      onError: input.addError,
      onDone: input.close,
    )..pause();
    input
      ..onListen = source.resume
      ..onPause = source.pause
      ..onResume = source.resume;
    final report = _report(input.stream, options).listen(
      output.addSync,
      onError: output.addErrorSync,
      onDone: output.closeSync,
    );
    output
      ..onPause = report.pause
      ..onResume = report.resume
      ..onCancel = () async {
        unawaited(input.close());
        await Future.wait([source.cancel(), report.cancel()]);
      };
  });
}

Stream<String> _report(
  Stream<Envelope> envelopes,
  HtmlReportOptions options,
) async* {
  final template = _Template(options);
  var first = true;
  await for (final envelope in envelopes) {
    final json = _encode(envelope);
    if (first) {
      for (final chunk in template.header) {
        if (chunk.isNotEmpty) yield chunk;
      }
      first = false;
    } else {
      yield ',';
    }
    yield json;
  }
  if (first) {
    for (final chunk in template.header) {
      if (chunk.isNotEmpty) yield chunk;
    }
  }
  for (final chunk in template.footer) {
    if (chunk.isNotEmpty) yield chunk;
  }
}

// Match the Java formatter's JSON control escapes. Consume escaped backslashes
// in pairs so literal text such as \u001b is preserved.
final _controlEscape = RegExp(r'\\\\|\\u00[01][a-f]');

String _encode(Envelope envelope) {
  final json = envelopeToJsonString(envelope).replaceAll('<', r'\x3C');
  if (!json.contains(r'\u00')) return json;
  return json.replaceAllMapped(_controlEscape, (match) {
    final escape = match[0]!;
    return escape.length == 2
        ? escape
        : r'\u' + escape.substring(2).toUpperCase();
  });
}

// Both output paths use the template split at build time.
final class _Template {
  _Template(HtmlReportOptions options)
    : header = [
        assets.templateParts[0],
        _escape.convert(options.title),
        assets.templateParts[1],
        _escape.convert(options.icon ?? assets.icon),
        assets.templateParts[2],
        if (options.css case final css?) css else ...assets.css,
        assets.templateParts[3],
        options.customCss,
        assets.templateParts[4],
      ],
      footer = [
        assets.templateParts[5],
        if (options.script case final script?) script else ...assets.script,
        assets.templateParts[6],
        options.customScript,
        assets.templateParts[7],
      ];

  static const _escape = HtmlEscape(
    HtmlEscapeMode(escapeLtGt: true, escapeQuot: true, escapeApos: true),
  );

  final List<String> header;
  final List<String> footer;
}
