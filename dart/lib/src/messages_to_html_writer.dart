import 'dart:convert';

import 'package:cucumber_html_formatter/src/assets.g.dart' as assets;
import 'package:cucumber_html_formatter/src/html_report_options.dart';
import 'package:cucumber_messages/cucumber_messages.dart';

/// Writes Cucumber messages incrementally into a standalone HTML report.
///
/// Call [close] to finish the report. The caller owns the sink and must flush
/// or close it to observe asynchronous I/O errors.
final class MessagesToHtmlWriter {
  /// Creates a writer using [out] and optional report customizations.
  MessagesToHtmlWriter(
    StringSink out, {
    HtmlReportOptions options = const HtmlReportOptions(),
  }) : _out = out,
       _options = options;

  static const _escape = HtmlEscape(
    HtmlEscapeMode(escapeLtGt: true, escapeQuot: true, escapeApos: true),
  );

  final StringSink _out;
  final HtmlReportOptions _options;
  bool _first = true;
  bool _closed = false;

  /// Writes an envelope in input order.
  ///
  /// Throws [StateError] after [close] or a synchronous output failure.
  void write(Envelope envelope) {
    if (_closed) throw StateError('Writer closed');
    final json = _encode(envelope);

    // A partially failed sink write cannot safely be retried.
    _closed = true;
    if (_first) {
      _writeHeader();
      _first = false;
    } else {
      _out.write(',');
    }
    _out.write(json);
    _closed = false;
  }

  void _writeHeader() {
    _out
      ..write(assets.templateParts[0])
      ..write(_escape.convert(_options.title))
      ..write(assets.templateParts[1])
      ..write(_escape.convert(_options.icon ?? assets.icon))
      ..write(assets.templateParts[2]);
    _writeAsset(_options.css, assets.css);
    _out
      ..write(assets.templateParts[3])
      ..write(_options.customCss)
      ..write(assets.templateParts[4]);
  }

  void _writeAsset(String? replacement, List<String> chunks) {
    if (replacement != null) {
      _out.write(replacement);
    } else {
      chunks.forEach(_out.write);
    }
  }

  /// Finishes the report without closing the caller's sink.
  ///
  /// Repeated calls have no effect.
  void close() {
    if (_closed) return;
    _closed = true;
    if (_first) _writeHeader();
    _out.write(assets.templateParts[5]);
    _writeAsset(_options.script, assets.script);
    _out
      ..write(assets.templateParts[6])
      ..write(_options.customScript)
      ..write(assets.templateParts[7]);
  }
}

// Match Java's control escapes without changing literal text such as \u001b.
final _controlEscape = RegExp(r'\\\\|\\u00[01][a-f]');

String _encode(Envelope envelope) {
  final json = envelopeToJsonString(envelope).replaceAll('<', r'\x3C');
  if (!json.contains(r'\u00')) return json;
  return json.replaceAllMapped(_controlEscape, (match) {
    final escape = match[0]!;
    return escape.substring(0, 2) + escape.substring(2).toUpperCase();
  });
}
