import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:cucumber_html_formatter/cucumber_html_formatter.dart';
import 'package:cucumber_html_formatter/src/assets_loader.dart';
import 'package:cucumber_messages/cucumber_messages.dart' hide Duration;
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
  String? assetsPath,
}) {
  final output = StringBuffer();
  final writer = MessagesToHtmlWriter(
    output,
    options: options,
    assetsPath: assetsPath,
  );
  for (final envelope in envelopes) {
    writer.write(envelope);
  }
  writer.close();
  return output.toString();
}

void main() {
  final assets = AssetsLoader();

  group('MessagesToHtmlWriter', () {
    test('rejects reordered placeholders before writing any HTML', () async {
      final directory = await Directory.systemTemp.createTemp('report assets ');
      addTearDown(() => directory.delete(recursive: true));
      await File('${directory.path}/index.mustache').writeAsString(
        '{{icon}}{{title}}{{css}}{{custom_css}}'
        '{{messages}}{{script}}{{custom_script}}',
      );
      final output = StringBuffer();
      final writer = MessagesToHtmlWriter(output, assetsPath: directory.path);
      expect(writer.close, throwsFormatException);
      expect(output.isEmpty, isTrue);
    });

    test('renders zero messages with the exact shared template and assets', () {
      final expected = assets
          .read('index.mustache')
          .replaceFirst('{{title}}', 'Cucumber')
          .replaceFirst('{{icon}}', assets.read('icon.url'))
          .replaceFirst('{{css}}', assets.read('main.css'))
          .replaceFirst('{{custom_css}}', '')
          .replaceFirst('{{messages}}', '')
          .replaceFirst('{{script}}', assets.read('main.js'))
          .replaceFirst('{{custom_script}}', '');
      expect(_render([]), expected);
      expect(expected, startsWith('<!DOCTYPE html>'));
      expect(expected, matches(r'</html>\r?\n$'));
    });

    test('writes one message', () {
      expect(
        _render([_started]),
        contains(
          'window.CUCUMBER_MESSAGES = '
          '[{"testRunStarted":{"timestamp":{"seconds":10,"nanos":0}}}];',
        ),
      );
    });

    test('writes commas only between messages', () {
      expect(
        _render([_started, _finished]),
        contains(
          'window.CUCUMBER_MESSAGES = '
          '[${envelopeToJsonString(_started)},'
          '${envelopeToJsonString(_finished)}];',
        ),
      );
    });

    test('does not finish on a testRunFinished envelope', () {
      expect(
        _render([_finished, _started]),
        contains(
          '[${envelopeToJsonString(_finished)},'
          '${envelopeToJsonString(_started)}];',
        ),
      );
    });

    test('supports all customization slots and their ordering', () {
      final html = _render(
        [],
        options: const HtmlReportOptions(
          title: 'Custom',
          icon: 'https://example.org/icon.svg',
          css: 'base-css',
          customCss: 'extra-css',
          script: 'base-script',
          customScript: 'extra-script',
        ),
      );
      expect(html, contains('<title>Custom</title>'));
      expect(html, contains('href="https://example.org/icon.svg"'));
      expect(html.indexOf('base-css'), lessThan(html.indexOf('extra-css')));
      expect(
        html.indexOf('base-script'),
        lessThan(html.indexOf('extra-script')),
      );
      expect(html, isNot(contains(assets.read('main.css'))));
      expect(html, isNot(contains(assets.read('main.js'))));
      expect(html, isNot(contains('{{')));
    });

    test('escapes text and attribute options, but not trusted source', () {
      final html = _render(
        [],
        options: const HtmlReportOptions(
          title: '<title>&"\'',
          icon: '" onload="bad&<>',
          customCss: 'a > b { color: red; }',
          customScript: 'if (1 < 2) { /* trusted */ }',
        ),
      );
      expect(html, contains('<title>&lt;title&gt;&amp;&quot;&#39;</title>'));
      expect(html, contains('href="&quot; onload=&quot;bad&amp;&lt;&gt;"'));
      expect(html, contains('a > b { color: red; }'));
      expect(html, contains('if (1 < 2) { /* trusted */ }'));
    });

    test('allows empty replacement assets', () {
      final html = _render(
        [],
        options: const HtmlReportOptions(icon: '', css: '', script: ''),
      );
      expect(html, contains('href=""'));
      expect(html, isNot(contains(assets.read('main.css'))));
      expect(html, isNot(contains(assets.read('main.js'))));
    });

    test('escapes every opening angle bracket after JSON encoding', () {
      const text = '</script><ScRiPt><!-- 💚 "\'\n\\\u001a';
      const envelope = Envelope(
        attachment: Attachment(
          body: text,
          contentEncoding: AttachmentContentEncoding.identity,
          mediaType: 'text/plain',
        ),
      );
      final json = envelopeToJsonString(envelope);
      expect(
        _render([envelope]),
        contains('[${json.replaceAll('<', r'\x3C')}];'),
      );
      expect(_render([envelope]), isNot(contains(text)));
    });

    test('preserves false, zero, empty collections, and enum values', () {
      const envelope = Envelope(
        testRunFinished: TestRunFinished(
          success: false,
          timestamp: Timestamp(seconds: 0, nanos: 0),
        ),
      );
      expect(_render([envelope]), contains('"success":false'));
      expect(_render([envelope]), contains('"seconds":0,"nanos":0'));
      expect(
        _render([
          const Envelope(
            gherkinDocument: GherkinDocument(comments: []),
          ),
        ]),
        contains('"comments":[]'),
      );
    });

    test('handles large messages without changing content', () {
      final body = List.filled(10000, '<💚\\\n').join();
      final envelope = Envelope(
        attachment: Attachment(
          body: body,
          contentEncoding: AttachmentContentEncoding.identity,
          mediaType: 'text/plain',
        ),
      );
      expect(
        _render([envelope]),
        contains(envelopeToJsonString(envelope).replaceAll('<', r'\x3C')),
      );
    });

    test('close is idempotent and writes after close fail', () {
      final output = StringBuffer();
      final writer = MessagesToHtmlWriter(output)..close();
      final before = output.toString();
      writer.close();
      expect(output.toString(), before);
      expect(() => writer.write(_started), throwsStateError);
      // The sink remains usable and caller-owned.
      output.write('after');
      expect(output.toString(), matches(r'</html>\r?\nafter$'));
    });

    test('failed message output cannot be retried or finalized twice', () {
      final output = _RecordingSink(failAt: 1);
      final writer = MessagesToHtmlWriter(output);
      expect(() => writer.write(_started), throwsStateError);
      final attempts = output.attempts;
      writer.close();
      expect(output.attempts, attempts);
      expect(() => writer.write(_started), throwsStateError);
    });

    test('failed close cannot duplicate partially written output', () {
      final output = _RecordingSink();
      final writer = MessagesToHtmlWriter(output)..write(_started);
      // Fail while writing the renderer, after the end of the message array.
      output.failAt = output.attempts + 2;
      expect(writer.close, throwsStateError);
      final attempts = output.attempts;
      writer.close();
      expect(output.attempts, attempts);
    });
  });

  group('messagesToHtml', () {
    test('streams large UTF-8 assets and escapes the bundled icon', () async {
      final directory = await Directory.systemTemp.createTemp('report assets ');
      addTearDown(() => directory.delete(recursive: true));
      final script = '${'a' * 8191}💚${'b' * 200000}';
      for (final entry in {
        'index.mustache':
            '{{title}}{{icon}}{{css}}{{custom_css}}'
            '{{messages}}{{script}}{{custom_script}}',
        'icon.url': 'a&b',
        'main.css': 'css',
        'main.js': script,
      }.entries) {
        await File('${directory.path}/${entry.key}').writeAsString(entry.value);
      }
      final expected = 'Cucumbera&amp;bcss$script';
      final output = _RecordingSink();
      MessagesToHtmlWriter(output, assetsPath: directory.path).close();
      expect(output.chunks.join(), expected);
      expect(output.chunks, everyElement(hasLength(lessThan(script.length))));
      final chunks = await messagesToHtml(
        const Stream.empty(),
        assetsPath: directory.path,
      ).toList();
      expect(chunks.join(), expected);
      expect(chunks, everyElement(hasLength(lessThan(script.length))));
    });

    test('a missing asset stops output even if errors are handled', () async {
      final directory = await Directory.systemTemp.createTemp('report assets ');
      addTearDown(() => directory.delete(recursive: true));
      await File('${directory.path}/index.mustache').writeAsString(
        assets.read('index.mustache'),
      );
      final errors = <Object>[];
      final html = await messagesToHtml(
        Stream.value(_started),
        assetsPath: directory.path,
      ).handleError(errors.add).join();
      expect(errors, [isA<FileSystemException>()]);
      expect(html, isNot(contains('window.CUCUMBER_MESSAGES')));
      expect(html, isNot(contains('</html>')));
    });

    test('uses an explicit asset directory for both APIs', () async {
      final directory = await Directory.systemTemp.createTemp('report assets ');
      addTearDown(() => directory.delete(recursive: true));
      for (final entry in {
        'index.mustache':
            '{{title}}|{{icon}}|{{css}}|{{custom_css}}|'
            '{{messages}}|{{script}}|{{custom_script}}',
        'icon.url': 'fixture.ico',
        'main.css': 'fixture-css',
        'main.js': 'fixture-script',
      }.entries) {
        await File('${directory.path}/${entry.key}').writeAsString(entry.value);
      }
      final expected =
          'Cucumber|fixture.ico|fixture-css||'
          '${envelopeToJsonString(_started)}|fixture-script|';
      expect(_render([_started], assetsPath: directory.path), expected);
      expect(
        await messagesToHtml(
          Stream.value(_started),
          assetsPath: directory.path,
        ).join(),
        expected,
      );
    });

    test('matches the push writer for empty and nonempty streams', () async {
      for (final envelopes in [
        <Envelope>[],
        [_started],
        [_started, _finished],
      ]) {
        expect(
          await messagesToHtml(Stream.fromIterable(envelopes)).join(),
          _render(envelopes),
        );
      }
    });

    test('passes custom options through', () async {
      const options = HtmlReportOptions(title: 'Stream');
      expect(
        await messagesToHtml(
          Stream.value(_started),
          options: options,
        ).join(),
        _render([_started], options: options),
      );
    });

    test('emits a message before the source completes', () async {
      final input = StreamController<Envelope>();
      final iterator = StreamIterator(messagesToHtml(input.stream));
      input.add(_started);
      final html = StringBuffer();
      do {
        expect(await iterator.moveNext(), isTrue);
        html.write(iterator.current);
      } while (!html.toString().contains(envelopeToJsonString(_started)));
      expect(html.toString(), isNot(matches(r'</html>\r?\n$')));
      final closing = input.close();
      while (await iterator.moveNext()) {
        html.write(iterator.current);
      }
      expect(html.toString(), matches(r'</html>\r?\n$'));
      await closing;
      await iterator.cancel();
    });

    test('propagates source errors without a successful footer', () async {
      final chunks = <String>[];
      final error = StateError('input failed');
      Stream<Envelope> input() async* {
        yield _started;
        throw error;
      }

      await expectLater(
        messagesToHtml(input()).forEach(chunks.add),
        throwsA(same(error)),
      );
      expect(chunks.join(), isNot(matches(r'</html>\r?\n$')));
    });

    test(
      'cancels the input and does not append a footer on cancellation',
      () async {
        var cancelled = false;
        final input = StreamController<Envelope>(
          onCancel: () {
            cancelled = true;
          },
        );
        final iterator = StreamIterator(messagesToHtml(input.stream));
        input.add(_started);
        expect(await iterator.moveNext(), isTrue);
        await iterator.cancel();
        expect(cancelled, isTrue);
        await input.close();
      },
    );

    test('respects downstream pauses', () async {
      var read = 0;
      Stream<Envelope> input() async* {
        for (var i = 0; i < 10; i++) {
          read++;
          yield _started;
        }
      }

      final iterator = StreamIterator(messagesToHtml(input()));
      expect(await iterator.moveNext(), isTrue);
      await Future<void>.delayed(Duration.zero);
      expect(read, lessThan(10));
      await iterator.cancel();
    });
  });

  test('serialized payload is JavaScript, not plain JSON, after escaping', () {
    const envelope = Envelope(
      attachment: Attachment(
        body: '<',
        contentEncoding: AttachmentContentEncoding.identity,
        mediaType: 'text/plain',
      ),
    );
    final html = _render([envelope]);
    final payload = html
        .split('window.CUCUMBER_MESSAGES = [')[1]
        .split('];')[0];
    expect(() => jsonDecode(payload), throwsFormatException);
  });
}

class _RecordingSink implements StringSink {
  _RecordingSink({this.failAt});

  final chunks = <String>[];
  int? failAt;
  int attempts = 0;

  @override
  void write(Object? object) {
    if (++attempts == failAt) throw StateError('output failed');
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
