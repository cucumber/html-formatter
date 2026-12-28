import 'dart:convert';
import 'dart:io';

import 'package:cucumber_html_formatter/cucumber_html_formatter.dart';
import 'package:cucumber_messages/cucumber_messages.dart';

/// Reads NDJSON from stdin and writes a standalone HTML report to stdout.
///
/// `dart run example/main.dart < messages.ndjson > report.html`
Future<void> main() async {
  final lines = stdin.transform(utf8.decoder).transform(const LineSplitter());
  stdout.encoding = utf8;
  final writer = MessagesToHtmlWriter(stdout);
  await for (final envelope in decodeNdjsonEnvelopes(lines)) {
    writer.write(envelope);
    await stdout.flush();
  }
  writer.close();
  await stdout.flush();
}
