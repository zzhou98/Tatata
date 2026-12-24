#!/bin/bash
set -eu
cd "$(dirname "$0")/Tatata.swiftpm"
sdk=$(xcrun --show-sdk-path --sdk macosx)
support=$sdk/System/iOSSupport
out=${1:-/private/tmp/tatata/native}
mkdir -p "$out"
swiftc -swift-version 5 -parse-as-library -target "$(uname -m)-apple-ios17.0-macabi" -sdk "$sdk" -Fsystem "$support/System/Library/Frameworks" -I "$support/usr/lib/swift" -L "$support/usr/lib/swift" -L "$support/usr/lib" -module-name Tatata $(find . -maxdepth 1 -name '*.swift' ! -name Package.swift) -o "$out/Tatata"
