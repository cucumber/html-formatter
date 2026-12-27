import 'dart:convert';
import 'dart:io';

import 'package:cucumber_html_formatter/cucumber_html_formatter.dart';
import 'package:cucumber_messages/cucumber_messages.dart';

/// Reads NDJSON from stdin and writes a standalone HTML report to stdout.
///
/// `dart run example/main.dart < messages.ndjson > report.html`
Future<void> main() async {
  final lines = stdin.transform(utf8.decoder).transform(const LineSplitter());
  final report = messagesToHtml(decodeNdjsonEnvelopes(lines));
  await stdout.addStream(report.transform(utf8.encoder));
  await stdout.flush();
}

/// Writes individual envelopes to a caller-owned sink with a custom title.
void writeReport(Iterable<Envelope> messages, StringSink output) {
  final writer = MessagesToHtmlWriter(
    output,
    options: const HtmlReportOptions(title: 'Acceptance tests'),
  );
  for (final message in messages) {
    writer.write(message);
  }
  writer.close();
}
