import 'dart:io';

import 'package:cucumber_html_formatter/src/assets_loader.dart';
import 'package:test/test.dart';

void main() {
  test('explains how to supply assets when package resolution fails', () {
    expect(
      () => AssetsLoader(resolve: (_) => null),
      throwsA(
        isA<StateError>().having(
          (error) => error.message,
          'message',
          contains('assetsPath'),
        ),
      ),
    );
  });

  test('packaged assets exactly match the frontend build', () {
    final loader = AssetsLoader();
    for (final name in [
      'index.mustache',
      'icon.url',
      'main.css',
      'main.js',
      'main.js.LICENSE.txt',
    ]) {
      final source = name == 'index.mustache' || name == 'icon.url'
          ? '../javascript/dist/src/$name'
          : '../javascript/dist/$name';
      final content = loader.read(name);
      expect(content, isNotEmpty, reason: name);
      expect(content, File(source).readAsStringSync(), reason: name);
    }
  });

  group('custom asset directory', () {
    late Directory directory;

    setUp(() async {
      directory = await Directory.systemTemp.createTemp('report assets ');
    });

    tearDown(() async {
      await directory.delete(recursive: true);
    });

    test('loads from a directory with spaces', () async {
      await File('${directory.path}/main.css').writeAsString('body {}\n');
      expect(
        AssetsLoader(assetsPath: directory.path).read('main.css'),
        'body {}\n',
      );
    });

    test('preserves Unicode and control characters', () async {
      const content = '💚\u001a\r\n\u2028\u2029';
      await File('${directory.path}/main.js').writeAsString(content);
      expect(
        AssetsLoader(assetsPath: directory.path).read('main.js'),
        content,
      );
    });

    test('propagates missing file errors', () {
      expect(
        () => AssetsLoader(assetsPath: directory.path).read('missing'),
        throwsA(isA<FileSystemException>()),
      );
    });

    test('rejects malformed UTF-8', () async {
      await File('${directory.path}/main.js').writeAsBytes([0xff]);
      expect(
        () => AssetsLoader(assetsPath: directory.path).read('main.js'),
        throwsA(isA<FileSystemException>()),
      );
    });
  });
}
