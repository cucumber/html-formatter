import 'dart:convert';

import 'package:cucumber_html_formatter/cucumber_html_formatter.dart';
import 'package:cucumber_html_formatter/src/assets.g.dart' as assets;
import 'package:cucumber_messages/cucumber_messages.dart';
import 'package:test/test.dart';

const _started = Envelope(
  testRunStarted: TestRunStarted(timestamp: Timestamp(seconds: 10, nanos: 0)),
);
const _finished = Envelope(
  testRunFinished: TestRunFinished(
    success: true,
    timestamp: Timestamp(seconds: 15, nanos: 0),
  ),
);

String _render(
  List<Envelope> envelopes, {
  HtmlReportOptions options = const HtmlReportOptions(),
}) {
  final output = StringBuffer();
  final writer = MessagesToHtmlWriter(output, options: options);
  envelopes.forEach(writer.write);
  writer.close();
  return output.toString();
}

void main() {
  final css = assets.css.join();
  final script = assets.script.join();

  test('closes an empty report with the default title and assets', () {
    expect(
      _render([]),
      stringContainsInOrder([
        '<title>Cucumber</title>',
        'href="data:image/svg+xml;base64,',
        css,
        'window.CUCUMBER_MESSAGES = [];',
        script,
        '</html>',
      ]),
    );
  });

  test('writes immediately and accepts messages after testRunFinished', () {
    final output = StringBuffer();
    final writer = MessagesToHtmlWriter(output)..write(_finished);
    expect(output.toString(), endsWith(envelopeToJsonString(_finished)));
    writer
      ..write(_started)
      ..close();
    expect(
      output.toString(),
      contains(
        'window.CUCUMBER_MESSAGES = '
        '[${envelopeToJsonString(_finished)},'
        '${envelopeToJsonString(_started)}];',
      ),
    );
  });

  test('escapes the title and icon and appends trusted CSS and JS', () {
    final html = _render(
      [],
      options: const HtmlReportOptions(
        title: 'A & B',
        icon: 'a"b',
        css: 'base-css',
        customCss: 'a > b {}',
        script: 'base-script',
        customScript: 'if (1 < 2) {}',
      ),
    );
    expect(html, contains('<title>A &amp; B</title>'));
    expect(html, contains('href="a&quot;b"'));
    expect(html, stringContainsInOrder(['base-css', 'a > b {}']));
    expect(html, stringContainsInOrder(['base-script', 'if (1 < 2) {}']));
    expect(html, isNot(contains(script)));
    expect(html, isNot(contains(css)));
  });

  test('prevents attachment text from ending the script element', () {
    const envelope = Envelope(
      attachment: Attachment(
        body: '</script><!--',
        contentEncoding: AttachmentContentEncoding.identity,
        mediaType: 'text/plain',
      ),
    );
    expect(_render([envelope]), contains(r'"body":"\x3C/script>\x3C!--"'));
  });

  test('matches Java control escapes and preserves literal text', () {
    const envelope = Envelope(
      attachment: Attachment(
        body:
            '\x1b[31m'
            r'\u001b'
            '\\\x0f',
        contentEncoding: AttachmentContentEncoding.identity,
        mediaType: 'text/plain',
      ),
    );
    expect(
      _render([envelope]),
      contains(r'"body":"\u001B[31m\\u001b\\\u000F"'),
    );
  });

  test('close is idempotent and further writes fail', () {
    final output = StringBuffer();
    final writer = MessagesToHtmlWriter(output)..close();
    final before = output.toString();
    writer.close();
    expect(output.toString(), before);
    expect(() => writer.write(_started), throwsStateError);
  });

  test('does not retry a failed write', () {
    final output = _RecordingSink();
    final writer = MessagesToHtmlWriter(output)..write(_started);
    output.fail = true;
    expect(() => writer.write(_finished), throwsStateError);
    output.fail = false;
    expect(() => writer.write(_finished), throwsStateError);
    writer.close();
    expect(output.chunks.last, envelopeToJsonString(_started));
  });

  test('does not retry a failed close', () {
    final output = _RecordingSink();
    final writer = MessagesToHtmlWriter(output)..write(_started);
    output.fail = true;
    expect(writer.close, throwsStateError);
    writer.close();
    expect(() => writer.write(_started), throwsStateError);
  });

  test('writes bundled assets in independently UTF-8 encodable chunks', () {
    final output = _RecordingSink();
    MessagesToHtmlWriter(output).close();
    final bytes = output.chunks.expand(utf8.encode).toList();
    expect(utf8.decode(bytes), _render([]));
    expect(output.chunks, everyElement(hasLength(lessThan(script.length))));
  });
}

class _RecordingSink implements StringSink {
  final chunks = <String>[];
  bool fail = false;

  @override
  void write(Object? object) {
    if (fail) throw StateError('output failed');
    chunks.add('$object');
  }

  @override
  void writeAll(Iterable<Object?> objects, [String separator = '']) =>
      write(objects.join(separator));

  @override
  void writeCharCode(int charCode) => write(String.fromCharCode(charCode));

  @override
  void writeln([Object? object = '']) => write('$object\n');
}
