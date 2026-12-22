# Apple Silicon release build

The downloadable app is a standalone ARM64 Mach-O executable. It has no external runtime dependencies beyond macOS. It has an ad hoc bundle signature and no Apple Developer ID or notarization ticket.

This directory contains the alternate build used to create the release on Linux. The Swift compiler generates LLVM IR from the shared `Sources/Placement.swift` and the fixed-size data bridge in `Bridge.swift`. Clang emits Darwin ARM64 instructions. `App.m` supplies the native Objective-C AppKit entry point, panel, drawing, menu, and display link. The cross-build uses declarations of public selectors in `PublicAPI.h` and public library import lists in `Imports`. macOS supplies all of the actual framework implementations. Only the executable, Info.plist, four resources and signature go into the bundle.

For developers reproducing this build, use Swift 6.0.3 for Linux with its matching Clang and ld64.lld, apple-codesign 0.29.0 (`rcodesign`) and Python 3 on PATH. Run `bash PortableBuild/build.sh` in the project folder. It writes `build/arm64/CavaCursor.app`. The Python build check verifies the Mach-O target and integrity hashes of the executable pages, metadata, requirement set and packaged resources. Ad hoc signing has no publisher certificate, so identity verification with a CMS verifier will fail. No signing key is supplied or required for the ad hoc build.

The top-level `build.sh` remains the original all-Swift AppKit build for a Mac. It uses the same artwork and placement math, with a separate Swift implementation of the native UI.
