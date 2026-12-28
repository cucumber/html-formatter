@TestOn('vm')
library;

import 'dart:io';
import 'package:test/test.dart';

void main() {
  test('third-party notices match the JavaScript build license file', () async {
    final license = await File(
      '../javascript/dist/main.js.LICENSE.txt',
    ).readAsBytes();
    final notices = await File('THIRD_PARTY_NOTICES.txt').readAsBytes();

    expect(license, isNotEmpty);
    expect(notices, equals(license));
  });
}
