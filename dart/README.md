# Cucumber HTML Formatter for Dart

[![pub package](https://img.shields.io/pub/v/cucumber_html_formatter.svg)](https://pub.dev/packages/cucumber_html_formatter)

[Cucumber HTML Formatter](https://github.com/cucumber/html-formatter) turns
[Cucumber Messages](https://github.com/cucumber/messages) into customizable
standalone HTML reports.

This package provides a stream converter and an incremental writer for Dart
on Linux, macOS and Windows.

## Usage

```sh
dart pub add cucumber_html_formatter cucumber_messages
```

Use `messagesToHtml` when your runner produces a `Stream<Envelope>`. The
report finishes when the input stream closes.

```dart
import 'dart:convert';
import 'dart:io';

import 'package:cucumber_html_formatter/cucumber_html_formatter.dart';
import 'package:cucumber_messages/cucumber_messages.dart';

Future<void> saveReport(Stream<Envelope> messages, File file) async {
  final report = messagesToHtml(
    messages,
    options: const HtmlReportOptions(title: 'Acceptance tests'),
  );
  await report.transform(utf8.encoder).pipe(file.openWrite());
}
```

For a runner that delivers individual envelopes, use `MessagesToHtmlWriter`:

```dart
final writer = MessagesToHtmlWriter(output);
for (final envelope in messages) {
  writer.write(envelope);
}
writer.close();
```

`close()` finishes the HTML. The caller owns the `StringSink` and is responsible
for flushing or closing it. For asynchronous file output, prefer the stream API
so the destination can pause the input.

`HtmlReportOptions` accepts a plain-text `title` and an `icon` URL. Use
`customCss` and `customScript` to extend the report, or `css` and `script` to
replace the defaults. Only supply trusted CSS and JavaScript.

See the [example](https://github.com/cucumber/html-formatter/blob/main/dart/example/main.dart)
for converting NDJSON to HTML. The template, stylesheet, renderer and icon are
built into the package. An executable compiled with `dart compile exe` can
generate reports without any accompanying asset files.

For general information about Cucumber HTML Formatter and the other language
implementations, see the repository root [README](https://github.com/cucumber/html-formatter/blob/main/README.md).
