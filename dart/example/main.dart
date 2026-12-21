import 'dart:convert';
import 'dart:io';

import 'package:cucumber_html_formatter/cucumber_html_formatter.dart';
import 'package:cucumber_messages/cucumber_messages.dart';

/// Reads NDJSON from stdin and writes a standalone HTML report to stdout.
Future<void> main() async {
  final lines = stdin.transform(utf8.decoder).transform(const LineSplitter());
  await stdout.addStream(
    messagesToHtml(decodeNdjsonEnvelopes(lines)).transform(utf8.encoder),
  );
  await stdout.flush();
}
