#!/bin/bash
# Run with Apple's Command Line Tools or Xcode 16 or later.
set -euo pipefail
cd "$(dirname "$0")"
if [[ $(uname -s) != Darwin ]]; then
    echo "Building CavaCursor.app requires macOS and the Apple SDK." >&2
    exit 1
fi
sdk="$(xcrun --sdk macosx --show-sdk-path)"
app="$PWD/build/CavaCursor.app"
contents="$app/Contents"
mkdir -p "$contents/MacOS" "$contents/Resources"
plutil -lint Info.plist
xcrun --sdk macosx swiftc -sdk "$sdk" -target arm64-apple-macosx15.7.3 \
    -swift-version 5 -parse-as-library -O -whole-module-optimization \
    -framework AppKit -framework QuartzCore -framework ImageIO \
    Sources/*.swift -o "$contents/MacOS/CavaCursor"
cp Info.plist "$contents/"
cp Resources/*.png Resources/AppIcon.icns "$contents/Resources/"
codesign --force --sign - --timestamp=none "$app"
codesign --verify --strict "$app"
echo "Built $app"
