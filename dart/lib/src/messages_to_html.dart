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

  late final List<String> _parts = _readTemplate();

  List<String> _readTemplate() {
    final template = _assets.read('index.mustache');
    final placeholder = RegExp(r'\{\{(\w+)\}\}');
    final names = placeholder.allMatches(template).map((m) => m[1]).join(',');
    if (names != 'title,icon,css,custom_css,messages,script,custom_script') {
      throw const FormatException('Unexpected placeholders in index.mustache');
    }
    return template.split(placeholder);
  }

  static const _escape = HtmlEscape(
    HtmlEscapeMode(escapeLtGt: true, escapeQuot: true, escapeApos: true),
  );

  final StringSink _out;
  final HtmlReportOptions _options;
  final AssetsLoader _assets;
  bool _started = false;
  bool _first = true;
  bool _closed = false;

  /// Writes an envelope in input order.
  ///
  /// Throws [StateError] after [close] or a synchronous output failure.
  void write(Envelope envelope) {
    if (_closed) {
      throw StateError('Stream closed');
    }
    final json = envelopeToJsonString(envelope).replaceAll('<', r'\x3C');
    // A partially failed sink write cannot safely be retried.
    _closed = true;
    _start();
    if (!_first) {
      _out.write(',');
    }
    _out.write(json);
    _first = false;
    _closed = false;
  }

  void _start() {
    if (_started) {
      return;
    }
    _out
      ..write(_parts[0])
      ..write(_escape.convert(_options.title))
      ..write(_parts[1])
      ..write(_escape.convert(_options.icon ?? _assets.read('icon.url')))
      ..write(_parts[2])
      ..write(_options.css ?? _assets.read('main.css'))
      ..write(_parts[3])
      ..write(_options.customCss)
      ..write(_parts[4]);
    _started = true;
  }

  /// Finishes the report without closing the caller's sink.
  ///
  /// Repeated calls have no effect.
  void close() {
    if (_closed) {
      return;
    }
    _closed = true;
    _start();
    _out
      ..write(_parts[5])
      ..write(_options.script ?? _assets.read('main.js'))
      ..write(_parts[6])
      ..write(_options.customScript)
      ..write(_parts[7]);
  }
}

/// Converts messages to standalone HTML without buffering the full stream.
///
/// Input completion finishes the report. Errors or cancellation can leave
/// partial HTML.
Stream<String> messagesToHtml(
  Stream<Envelope> envelopes, {
  HtmlReportOptions options = const HtmlReportOptions(),
  String? assetsPath,
}) async* {
  final buffer = StringBuffer();
  final writer = MessagesToHtmlWriter(
    buffer,
    options: options,
    assetsPath: assetsPath,
  );
  await for (final envelope in envelopes) {
    writer.write(envelope);
    final chunk = buffer.toString();
    buffer.clear();
    yield chunk;
  }
  writer.close();
  yield buffer.toString();
}
