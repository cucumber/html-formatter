import 'dart:io';
import 'dart:isolate';

/// Reads report resources from the package or a supplied directory.
final class AssetsLoader {
  /// Uses the packaged assets unless [assetsPath] is provided.
  AssetsLoader({String? assetsPath})
    : _directory = assetsPath == null
          ? _packageDirectory
          : Directory(assetsPath).absolute;

  static final _packageDirectory = Directory.fromUri(
    Isolate.resolvePackageUriSync(
      Uri.parse('package:cucumber_html_formatter/cucumber_html_formatter.dart'),
    )!.resolve('../assets/'),
  );

  final Directory _directory;

  /// Reads an asset as UTF-8.
  String read(String name) =>
      File.fromUri(_directory.uri.resolve(name)).readAsStringSync();
}
