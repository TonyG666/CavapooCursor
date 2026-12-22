#!/bin/bash
# Build with the official Swift 6.0.3 Linux toolchain and apple-codesign 0.29.
set -euo pipefail
cd "$(dirname "$0")/.."
out="$PWD/build/arm64"
app="$out/CavaCursor.app"
dest="$app/Contents"
mkdir -p "$dest/MacOS" "$dest/Resources"
plutil -lint -- Info.plist
swiftc -target arm64-apple-none-macho -enable-experimental-feature Embedded \
    -Xcc -D__MACH__=1 -Xcc -D__APPLE__=1 -D CAVA_EMBEDDED -parse-as-library -Osize \
    -whole-module-optimization -emit-ir Sources/Placement.swift PortableBuild/Bridge.swift -o "$out/Placement.ll"
# Generate the machine code with the Darwin ABI, including its reserved x18 register.
clang -target arm64-apple-macosx15.7.3 -ffixed-x18 -Wno-override-module -Oz -x ir \
    -c "$out/Placement.ll" -o "$out/Placement.o"
clang -target arm64-apple-macosx15.7.3 -fobjc-arc -fblocks -Wall -Werror -Oz \
    -c PortableBuild/App.m -o "$out/App.o"
ld64.lld -arch arm64 -platform_version macos 15.7.3 15.7.3 \
    -pie -dead_strip -no_adhoc_codesign -fixup_chains \
    "$out/App.o" "$out/Placement.o" PortableBuild/Imports/*.tbd -o "$dest/MacOS/CavaCursor"
cp Info.plist "$dest/"
cp Resources/Molly.png Resources/Molly@2x.png Resources/MenuDog.png Resources/AppIcon.icns "$dest/Resources/"
chmod 755 "$app" "$dest" "$dest/MacOS" "$dest/Resources" "$dest/MacOS/CavaCursor"
chmod 644 "$dest/Info.plist" "$dest/Resources/"*
rcodesign sign "$app"
chmod 755 "$dest/_CodeSignature"
chmod 644 "$dest/_CodeSignature/CodeResources"
python3 PortableBuild/verify.py "$app"
