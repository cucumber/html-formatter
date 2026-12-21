# Contributing to Cucumber HTML Formatter for Dart

## Setup

Install Node.js and the supported [Dart SDK](https://dart.dev/get-dart).
Build the report assets from the repository root:

```sh
make prepare
```

Fetch the package dependencies from this directory:

```sh
dart pub get
```

## Verification

Run these commands from the `dart/` directory before opening a pull request:

```sh
dart format --output=none --set-exit-if-changed .
dart analyze
dart test
dart pub publish --dry-run
```

