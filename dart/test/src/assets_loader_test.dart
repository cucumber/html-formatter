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
}
