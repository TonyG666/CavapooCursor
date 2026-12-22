# CavaCursor

Molly sits beside the native pointer in a transparent, click-through panel. The app runs offline on Apple Silicon Macs with macOS Sequoia 15.7.3 or later.

![Molly beside an arrow on white, gray and dark backgrounds](Previews/Actual-2x.png)

## Install CavaCursor

[Download CavaCursor 1.2 for Apple Silicon](Downloads/CavaCursor-1.2-Mac.zip?raw=true)

1. If you're updating, click the dog in the menu bar and choose **Quit CavaCursor**. Hiding Molly leaves that copy running.
2. Open `CavaCursor-1.2-Mac.zip` in Finder. Drag **CavaCursor.app** into **Applications** and choose **Replace** if asked.
3. Double-click **CavaCursor** in Applications. Launchpad on Sequoia should index it automatically. Hover over the dog in the menu bar to check that the running copy says **CavaCursor 1.2**. There is no Dock icon or main window.

The download is ad hoc signed and has no Apple notarization. If Sequoia says it cannot verify the developer, only proceed if you trust the download. After the first opening attempt, use **System Settings → Privacy & Security → Open Anyway** for CavaCursor. See [Apple’s guidance](https://support.apple.com/en-us/102445). No Terminal, Xcode, or developer account is required to run it.

## Automatic pointer sizing in version 1.2

Move the **Pointer size** slider in **System Settings → Accessibility → Display**. Molly grows and shrinks in proportion to the pointer. She measures 12 × 11 points at the default size, 24 × 22 at double size and 48 × 44 at maximum size. The target gap stays at about two points. Close to a screen edge the app can change sides or allow extra space.

The menu bar icon's hover label shows the pointer size CavaCursor is using. **100% (default)** means macOS did not supply a usable value. This can be normal with the slider all the way to the left. If Molly stays small with a large pointer, please note the entire label and your macOS version. Temporary enlargement from shaking the mouse is separate.

At launch and when display settings or the active app change, CavaCursor refreshes the `com.apple.universalaccess` preferences and looks up `mouseDriverCursorSize` with Core Foundation. If the key is missing or invalid, it also checks the user's saved preferences file for that key. It changes no settings. While System Settings is in front and briefly after leaving it, CavaCursor checks every 0.2 seconds, even with the mouse stationary. It redraws the artwork when the size changes. The key and file location are macOS implementation details. If all reads fail, CavaCursor uses the default size.

[See the scaling preview](Previews/Scaling.png)

## Optional source build on a Mac

The instructions below build the all-Swift version. The [release build notes](PortableBuild/README.md) describe the Swift and Objective-C cross-build used for the download.

1. Unzip the project. Install Apple's Command Line Tools with `xcode-select --install` if you don't already have them or Xcode 16 or later.
2. In Terminal, change to the unzipped `CavaCursor` folder and run `bash build.sh`. The script compiles for arm64 and signs the app locally. It needs no Apple developer account or external packages.
3. Double-click `build/CavaCursor.app`. You can move it to Applications first. Molly appears immediately, with a small dog icon in the menu bar.

Click the menu bar dog to **Hide Dog** or **Show Dog**. Choose **Quit CavaCursor** to remove the overlay and exit. The app never replaces the system cursor, installs a login item or saves settings.

## Permissions and limits

No special permission should be required. The app observes mouse events through AppKit. It never monitors keys, captures the screen or requests Accessibility access.

The overlay can be excluded from protected surfaces and some exclusive full-screen apps. While the pointer is idle, a shape change or a programmatic cursor move may wait for the next mouse or workspace event. If macOS doesn't report a system cursor, the app uses the standard arrow. Custom cursor images and some screen edges may have different spacing. The window and hardware pointer are composited separately, so a frame of separation is possible during fast motion.

## Artwork and testing

The hand-drawn 24 × 22 Retina sprite and its 12 × 11 standard-display counterpart both occupy **12 × 11 points** at the default pointer size. Change `Style` at the top of [Placement.swift](Sources/Placement.swift) to adjust size, target gap or asset names. Coordinates come from the cursor's hot spot and visible edges. The dog changes sides at screen boundaries.

Run `bash test.sh` for the geometry checks and a Mac build. On macOS the tests also write `build/Native-1x.png` and `build/Native-2x.png` using AppKit cursor images. See [verification notes](Tests/Verification.md) for the results and remaining Mac checks. Only the files in `Resources` ship as app resources.

[Three artwork studies](Previews/Artwork.png) · [Placement comparison](Previews/Placement.png) · [Enlarged sprite](Previews/Molly-enlarged.png)
