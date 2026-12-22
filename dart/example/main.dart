import 'dart:convert';
import 'dart:io';

import 'package:cucumber_html_formatter/cucumber_html_formatter.dart';
import 'package:cucumber_messages/cucumber_messages.dart';

/// Reads NDJSON from stdin and writes a standalone HTML report to stdout.
///
/// `dart run example/main.dart < messages.ndjson > report.html`
///
/// For a compiled executable, pass the bundled assets directory as an argument.
Future<void> main(List<String> args) async {
  final lines = stdin.transform(utf8.decoder).transform(const LineSplitter());
  final report = messagesToHtml(
    decodeNdjsonEnvelopes(lines),
    options: const HtmlReportOptions(title: 'Acceptance tests'),
    assetsPath: args.isEmpty ? null : args.single,
  );
  await stdout.addStream(report.transform(utf8.encoder));
  await stdout.flush();
}
