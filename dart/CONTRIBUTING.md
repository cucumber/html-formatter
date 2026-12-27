# Contributing to Cucumber HTML Formatter for Dart

## Setup

Install Node.js and the supported [Dart SDK](https://dart.dev/get-dart).
Build the report assets from the repository root:

```sh
make prepare
```

This generates `lib/src/assets.g.dart` and `THIRD_PARTY_NOTICES.txt` from the
shared JavaScript build. Both files are included when publishing to pub.dev.
Consumers of the published package do not need Node.js or Make.

Fetch the package dependencies from this directory:

```sh
dart pub get
```

## Verification

Run these commands from the `dart/` directory before opening a pull request:

```sh
dart format --output=none --set-exit-if-changed .
dart analyze --fatal-infos
dart run coverage:test_with_coverage --fail-under 100
dart test -p chrome -c dart2js,dart2wasm
dart pub publish --dry-run
```
