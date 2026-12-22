import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

/// Reads report resources from the package or a supplied directory.
final class AssetsLoader {
  /// Uses the packaged assets unless [assetsPath] is provided.
  AssetsLoader({
    String? assetsPath,
    Uri? Function(Uri) resolve = Isolate.resolvePackageUriSync,
  }) : _directory = assetsPath == null
           ? _packageDirectory(resolve)
           : Directory(assetsPath).absolute;

  static Directory _packageDirectory(Uri? Function(Uri) resolve) {
    final library = resolve(
      Uri.parse('package:cucumber_html_formatter/cucumber_html_formatter.dart'),
    );
    if (library == null || !library.isScheme('file')) {
      throw StateError(
        'Cannot locate the bundled Cucumber HTML Formatter assets. '
        'Pass assetsPath pointing to the report asset directory.',
      );
    }
    return Directory.fromUri(library.resolve('../assets/'));
  }

  final Directory _directory;

  File _file(String name) => File.fromUri(_directory.uri.resolve(name));

  /// Reads the template as UTF-8 for placeholder validation.
  String read(String name) => _file(name).readAsStringSync();

  /// Streams a UTF-8 resource, respecting pauses and cancellation.
  Stream<String> open(String name) =>
      _file(name).openRead().transform(utf8.decoder);

  /// Copies a UTF-8 resource without closing the caller's sink.
  void writeTo(String name, StringSink out, {HtmlEscape? escape}) {
    final sink = StringConversionSink.fromStringSink(out);
    final decoder = utf8.decoder.startChunkedConversion(
      escape?.startChunkedConversion(sink) ?? sink,
    );
    final buffer = Uint8List(8192);
    final file = _file(name).openSync();
    try {
      while (true) {
        final count = file.readIntoSync(buffer);
        if (count == 0) break;
        decoder.addSlice(buffer, 0, count, false);
      }
      decoder.close();
    } finally {
      file.closeSync();
    }
  }
}
