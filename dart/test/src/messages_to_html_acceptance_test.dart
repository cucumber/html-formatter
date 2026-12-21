import 'dart:convert';
import 'dart:io';

import 'package:cucumber_html_formatter/cucumber_html_formatter.dart';
import 'package:cucumber_messages/cucumber_messages.dart';
import 'package:test/test.dart';

void main() {
  final fixtures = Directory(
    '../javascript/node_modules/@cucumber/compatibility-kit/features',
  );
  if (!fixtures.existsSync()) {
    throw StateError('Missing CCK fixtures; run make prepare first');
  }
  final files =
      fixtures
          .listSync(recursive: true)
          .whereType<File>()
          .where((file) => file.path.endsWith('.ndjson'))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));
  if (files.isEmpty) {
    throw StateError('No CCK NDJSON fixtures found');
  }

  for (final file in files) {
    test('renders and preserves CCK messages: ${file.path}', () async {
      final input = file
          .openRead()
          .transform(utf8.decoder)
          .transform(
            const LineSplitter(),
          );
      final envelopes = await decodeNdjsonEnvelopes(input).toList();
      final original = (await file.readAsLines())
          .where((line) => line.trim().isNotEmpty)
          .map(jsonDecode)
          .toList();
      expect(
        envelopes.map((envelope) => envelope.toJson()).toList(),
        original,
        reason: 'All CCK fields must survive the supported messages version',
      );
      final html = await messagesToHtml(
        Stream.fromIterable(envelopes),
      ).join();
      // Compare the exact serialized segment rather than trying to decode
      // JavaScript's \x3C escapes as JSON.
      final expected = envelopes
          .map(envelopeToJsonString)
          .map((json) => json.replaceAll('<', r'\x3C'))
          .join(',');
      expect(html, contains('window.CUCUMBER_MESSAGES = [$expected];'));
      expect(html, startsWith('<!DOCTYPE html>'));
      expect(html, matches(r'</html>\r?\n$'));
    });
  }
}
