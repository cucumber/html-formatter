import 'dart:async';
import 'dart:convert';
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
  String readAsset(String path) =>
      File('../javascript/dist/$path').readAsStringSync();
  final css = readAsset('main.css');
  final script = readAsset('main.js');

  group('MessagesToHtmlWriter', () {
    test('closes an empty report with the default title and assets', () {
      const escape = HtmlEscape(
        HtmlEscapeMode(escapeLtGt: true, escapeQuot: true, escapeApos: true),
      );
      final replacements = {
        'title': 'Cucumber',
        'icon': escape.convert(readAsset('src/icon.url')),
        'css': css,
        'custom_css': '',
        'messages': '',
        'script': script,
        'custom_script': '',
      };
      final expected = readAsset('src/index.mustache').replaceAllMapped(
        RegExp(r'\{\{(\w+)\}\}'),
        (match) => replacements[match[1]]!,
      );
      expect(_render([]), expected);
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

    test('both APIs emit bundled assets in UTF-8-safe chunks', () async {
      final output = _RecordingSink();
      MessagesToHtmlWriter(output).close();
      final stream = await messagesToHtml(const Stream.empty()).toList();
      for (final chunks in [output.chunks, stream]) {
        final decoded = await Stream.fromIterable(
          chunks,
        ).transform(utf8.encoder).transform(utf8.decoder).join();
        expect(decoded, _render([]));
        expect(chunks, everyElement(hasLength(lessThan(script.length))));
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

    test('stops listening on error even if the consumer handles it', () async {
      final input = StreamController<Envelope>.broadcast();
      final errors = <Object>[];
      final done = messagesToHtml(input.stream).handleError(errors.add).join();
      final error = StateError('input failed');
      input.addError(error);
      expect(await done, isEmpty);
      expect(errors, [error]);
      expect(input.hasListener, isFalse);
      await input.close();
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
