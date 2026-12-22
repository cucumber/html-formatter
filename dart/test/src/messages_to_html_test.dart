import 'dart:async';
import 'dart:io';

import 'package:cucumber_html_formatter/cucumber_html_formatter.dart';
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
  group('MessagesToHtmlWriter', () {
    test('closes an empty report with the default title and assets', () {
      final html = _render([]);
      expect(html, contains('<title>Cucumber</title>'));
      expect(html, contains('href="data:image/svg+xml;base64,'));
      expect(html, contains('window.CUCUMBER_MESSAGES = [];'));
      expect(html, contains(File('assets/main.css').readAsStringSync()));
      expect(html, contains(File('assets/main.js').readAsStringSync()));
      expect(html.trimRight(), endsWith('</html>'));
    });

    test('separates messages and keeps writing after testRunFinished', () {
      expect(
        _render([_finished, _started]),
        contains(
          'window.CUCUMBER_MESSAGES = '
          '[{"testRunFinished":{"success":true,'
          '"timestamp":{"seconds":15,"nanos":0}}},'
          '{"testRunStarted":{"timestamp":{"seconds":10,"nanos":0}}}];',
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
      expect(html, isNot(contains(File('assets/main.js').readAsStringSync())));
      expect(html, isNot(contains(File('assets/main.css').readAsStringSync())));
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

    test('close is idempotent and further writes fail', () {
      final output = StringBuffer();
      final writer = MessagesToHtmlWriter(output)..close();
      final before = output.toString();
      writer.close();
      expect(output.toString(), before);
      expect(() => writer.write(_started), throwsStateError);
    });

    test('does not retry output after a sink failure', () {
      final output = _RecordingSink();
      final writer = MessagesToHtmlWriter(output)..write(_started);
      output.fail = true;
      expect(writer.close, throwsStateError);
      writer.close();
      expect(() => writer.write(_started), throwsStateError);
    });
  });

  group('messagesToHtml', () {
    test('matches the writer for empty and populated reports', () async {
      const options = HtmlReportOptions(title: 'Custom');
      for (final messages in [
        <Envelope>[],
        [_started, _finished],
      ]) {
        final stream = messagesToHtml(
          Stream.fromIterable(messages),
          options: options,
        );
        expect(await stream.join(), _render(messages, options: options));
      }
    });

    test(
      'captures immediate broadcast messages and forwards cancellation',
      () async {
        final input = StreamController<Envelope>.broadcast();
        final first = messagesToHtml(input.stream).firstWhere(
          (chunk) => chunk.contains(envelopeToJsonString(_started)),
        );
        input.add(_started);
        await first;
        expect(input.hasListener, isFalse);
        await input.close();
      },
    );

    test('cancels an idle single-subscription input', () async {
      final listening = Completer<void>();
      final input = StreamController<Envelope>(onListen: listening.complete);
      final report = messagesToHtml(input.stream).listen(null);

      await listening.future;
      await report.cancel();
      expect(input.hasListener, isFalse);
      await input.close();
    });

    test('propagates input errors without finishing the report', () async {
      final error = StateError('input failed');
      Stream<Envelope> input() async* {
        yield _started;
        throw error;
      }

      final chunks = <String>[];
      await expectLater(
        messagesToHtml(input()).forEach(chunks.add),
        throwsA(same(error)),
      );
      expect(chunks.join(), isNot(contains('</html>')));
    });
  });

  group('custom asset directory', () {
    late Directory directory;
    File asset(String name) => File('${directory.path}/$name');

    setUp(() async {
      directory = await Directory.systemTemp.createTemp('report assets ');
      addTearDown(() => directory.delete(recursive: true));
    });

    test('rejects reordered placeholders before writing HTML', () async {
      await asset('index.mustache').writeAsString(
        '{{icon}}{{title}}{{css}}{{custom_css}}'
        '{{messages}}{{script}}{{custom_script}}',
      );
      final output = StringBuffer();
      final writer = MessagesToHtmlWriter(output, assetsPath: directory.path);
      expect(writer.close, throwsFormatException);
      expect(output.isEmpty, isTrue);
    });

    test('both APIs stream UTF-8 across buffer boundaries', () async {
      // Split the emoji across the writer's 8 KiB reads.
      final script = '${'a' * 8191}💚${'b' * 200000}';
      await asset('index.mustache').writeAsString(
        '{{title}}{{icon}}{{css}}{{custom_css}}'
        '{{messages}}{{script}}{{custom_script}}',
      );
      await asset('icon.url').writeAsString('a&b');
      await asset('main.css').writeAsString('css');
      await asset('main.js').writeAsString(script);

      final output = _RecordingSink();
      MessagesToHtmlWriter(output, assetsPath: directory.path).close();
      final stream = messagesToHtml(
        const Stream.empty(),
        assetsPath: directory.path,
      );
      for (final chunks in [output.chunks, await stream.toList()]) {
        expect(chunks.join(), 'Cucumbera&amp;bcss$script');
        expect(chunks, everyElement(hasLength(lessThan(script.length))));
      }
    });

    test('a missing asset stops output even if errors are handled', () async {
      await File('assets/index.mustache').copy(asset('index.mustache').path);
      final errors = <Object>[];
      final html = await messagesToHtml(
        Stream.value(_started),
        assetsPath: directory.path,
      ).handleError(errors.add).join();
      expect(errors, [isA<FileSystemException>()]);
      expect(html, isNot(contains('window.CUCUMBER_MESSAGES')));
    });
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
