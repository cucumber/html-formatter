import 'dart:async';
import 'dart:convert';

import 'package:cucumber_html_formatter/src/assets_loader.dart';
import 'package:cucumber_html_formatter/src/html_report_options.dart';
import 'package:cucumber_messages/cucumber_messages.dart';

/// Writes Cucumber messages incrementally into a standalone HTML report.
///
/// Call [close] to finish the report. The caller owns the sink and must flush
/// or close it to observe asynchronous IO errors.
final class MessagesToHtmlWriter {
  /// Creates a writer using [out] and optional report customizations.
  ///
  /// Uses packaged resources unless [assetsPath] names an asset directory.
  MessagesToHtmlWriter(
    StringSink out, {
    HtmlReportOptions options = const HtmlReportOptions(),
    String? assetsPath,
  }) : _out = out,
       _options = options,
       _assets = AssetsLoader(assetsPath: assetsPath);

  final StringSink _out;
  final HtmlReportOptions _options;
  final AssetsLoader _assets;
  late final _Template _template = _Template(
    _assets.read('index.mustache'),
    _options,
  );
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

  void _writeParts(List<_Part> parts) {
    for (final part in parts) {
      if (part.asset case final name?) {
        _assets.writeTo(name, _out, escape: part.escape);
      } else {
        _out.write(part.text);
      }
    }
  }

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
  String? assetsPath,
}) {
  if (!envelopes.isBroadcast) {
    return _report(envelopes, options, assetsPath);
  }

  return Stream<String>.multi((output) {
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
    final report = _report(input.stream, options, assetsPath).listen(
      output.addSync,
      onError: output.addErrorSync,
      onDone: output.closeSync,
    );
    output
      ..onPause = report.pause
      ..onResume = report.resume
      ..onCancel = () async {
        await source.cancel();
        unawaited(input.close());
        await report.cancel();
      };
  });
}

Stream<String> _report(
  Stream<Envelope> envelopes,
  HtmlReportOptions options,
  String? assetsPath,
) async* {
  final assets = AssetsLoader(assetsPath: assetsPath);
  final template = _Template(
    await assets.open('index.mustache').join(),
    options,
  );
  var first = true;
  await for (final envelope in envelopes) {
    final json = _encode(envelope);
    if (first) {
      // Stop on a resource error even if the listener keeps listening.
      await for (final chunk in _render(template.header, assets)) {
        yield chunk;
      }
      first = false;
    } else {
      yield ',';
    }
    yield json;
  }
  final remaining = [if (first) ...template.header, ...template.footer];
  await for (final chunk in _render(remaining, assets)) {
    yield chunk;
  }
}

Stream<String> _render(List<_Part> parts, AssetsLoader assets) async* {
  for (final part in parts) {
    if (part.asset case final name?) {
      final chunks = assets.open(name);
      yield* part.escape?.bind(chunks) ?? chunks;
    } else if (part.text.isNotEmpty) {
      yield part.text;
    }
  }
}

String _encode(Envelope envelope) =>
    envelopeToJsonString(envelope).replaceAll('<', r'\x3C');

// Both output paths use the same template, with file reads deferred until
// their position in the report is reached.
final class _Template {
  _Template(String template, HtmlReportOptions options) {
    final placeholder = RegExp(r'\{\{(\w+)\}\}');
    final names = placeholder.allMatches(template).map((m) => m[1]).join(',');
    if (names != 'title,icon,css,custom_css,messages,script,custom_script') {
      throw const FormatException('Unexpected placeholders in index.mustache');
    }
    final parts = template.split(placeholder);
    const escape = HtmlEscape(
      HtmlEscapeMode(escapeLtGt: true, escapeQuot: true, escapeApos: true),
    );
    header = [
      _Part(parts[0]),
      _Part(escape.convert(options.title)),
      _Part(parts[1]),
      _Part.resource('icon.url', options.icon, escape: escape),
      _Part(parts[2]),
      _Part.resource('main.css', options.css),
      _Part(parts[3]),
      _Part(options.customCss),
      _Part(parts[4]),
    ];
    footer = [
      _Part(parts[5]),
      _Part.resource('main.js', options.script),
      _Part(parts[6]),
      _Part(options.customScript),
      _Part(parts[7]),
    ];
  }

  late final List<_Part> header;
  late final List<_Part> footer;
}

final class _Part {
  _Part(this.text) : asset = null, escape = null;

  _Part.resource(String name, String? replacement, {this.escape})
    : asset = replacement == null ? name : null,
      text = replacement == null
          ? ''
          : escape?.convert(replacement) ?? replacement;

  final String text;
  final String? asset;
  final HtmlEscape? escape;
}
