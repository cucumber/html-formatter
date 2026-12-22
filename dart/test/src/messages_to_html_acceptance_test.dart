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
      final html = await messagesToHtml(decodeNdjsonEnvelopes(input)).join();
      final original = (await file.readAsLines())
          .where((line) => line.trim().isNotEmpty)
          .map(jsonDecode)
          .toList();
      final assignment = RegExp(
        r'^window\.CUCUMBER_MESSAGES = (\[.*\]);\r?$',
        multiLine: true,
      ).firstMatch(html);
      expect(assignment, isNotNull);
      // Decode JavaScript's hex escape while preserving literal backslashes.
      final json = assignment![1]!.replaceAllMapped(
        RegExp(r'\\\\|\\x3C'),
        (match) => match[0] == r'\\' ? r'\\' : '<',
      );
      expect(jsonDecode(json), original);
      expect(html, startsWith('<!DOCTYPE html>'));
      expect(html, matches(r'</html>\r?\n$'));
    });
  }
}
