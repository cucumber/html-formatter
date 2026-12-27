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
dart pub publish --dry-run
```

## Compare with Java

After setup, use the same JavaScript build and matching Cucumber Messages
versions for both formatters. From the repository root on Linux or macOS,
with Maven and JDK 21 installed:

```sh
set -e
mvn -f java/pom.xml test-compile dependency:build-classpath \
  -Dmdep.outputFile=target/parity-cp.txt
classpath="java/target/classes:java/target/test-classes:$(cat java/target/parity-cp.txt)"
mkdir -p dart/build
(cd dart && dart compile exe example/main.dart -o build/formatter)
for input in javascript/node_modules/@cucumber/compatibility-kit/features/*/*.ndjson; do
  echo "$input"
  java -cp "$classpath" io.cucumber.htmlformatter.Main "$input" > dart/build/java.html
  dart/build/formatter < "$input" > dart/build/dart.html
  cmp dart/build/java.html dart/build/dart.html
done
```

This compares complete default reports, including the embedded assets.
For custom reports, Dart HTML-escapes the title and icon; Java inserts them
verbatim.
