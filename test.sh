#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p build
swiftc -frontend -parse Sources/*.swift
files=(Sources/Placement.swift Sources/PointerSize.swift Tests/Checks.swift)
if [[ $(uname -s) == Darwin ]]; then
    bash build.sh
    files+=(-target arm64-apple-macosx15.7.3 Sources/Artwork.swift Tests/MacChecks.swift)
fi
swiftc -swift-version 5 -O -parse-as-library "${files[@]}" -o build/checks
build/checks
