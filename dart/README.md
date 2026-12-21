# Cucumber HTML Formatter for Dart

[![pub package](https://img.shields.io/pub/v/cucumber_html_formatter.svg)](https://pub.dev/packages/cucumber_html_formatter)

Renders [Cucumber Messages](https://github.com/cucumber/messages) as standalone
HTML reports using [Cucumber's React components](https://github.com/cucumber/react-components).

This package provides an incremental writer and a stream converter.
Reports include the renderer and styles.

Supports desktop Dart on Linux/macOS/Windows. Compiled apps must ship
the asset directory and pass `assetsPath` to the formatter.

See the [example](https://github.com/cucumber/html-formatter/blob/main/dart/example/main.dart)
for converting NDJSON to HTML.

For general information see the repository root [README](https://github.com/cucumber/html-formatter/blob/main/README.md).
