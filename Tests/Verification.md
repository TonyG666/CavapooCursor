# Verification

## Completed in the Linux workspace

- Version 1.2 tested reading numbers and numeric strings from binary and XML preferences, including missing, invalid and out-of-range data. A separate two-process test of the Core Foundation lookup sequence in Swift's Linux runtime used an isolated test domain. It detected an initial 3× scale, subsequent 1.5×, 2.433×, 4× and 1× writes from another process, and removal of the value.
- Compiled the production placement code with Swift 6.0.3 and ran 391,680 cases using transparent pixel masks. The suite varies pointer size between 100%, 125%, 150%, 175%, 200%, 243.3%, 300% and 400%. Each setting covers five pointer shapes, two display backing scales and three simulated display layouts, including negative origins, corner cases and fractional hot spot locations.
- Measured the closest distance between occupied pixel runs independently of the production placement calculation. All frames fit the screen and aligned to backing pixels. No simulated placement overlapped the pointer. The Retina arrow cases measured 1.60–2.83 pt of clearance. All default-size cases had 1–3 pt of clearance. At enlarged sizes, pixel rounding and very tight corners can change the spacing, particularly for the pointing hand and resize cursors.
- Checked the final PNGs against the original pixel grids, inspected the artwork and placement sheets, parsed the Swift sources, checked shell syntax and validated Info.plist. The original Swift AppKit frontend has not been compiled against an Apple SDK here.

The developer previews use a reconstruction of Apple's [hot spot diagram](https://developer.apple.com/documentation/appkit/nscursor/hotspot), including its four-point inset. The other test masks approximate the [system cursor illustrations](https://developer.apple.com/documentation/appkit/nscursor). These are geometric tests. Actual pointers vary by OS version and user preferences. The app uses [the current system cursor](https://developer.apple.com/documentation/appkit/nscursor/currentsystem) at runtime.

## Downloadable build

The alternative native AppKit frontend compiled as Objective-C and linked with the same Swift placement implementation for macOS arm64. The ARM64 machine code for size, silhouette extraction and placement in the release executable passed the same 391,680 cases under CPU emulation. Each signed executable page, the special data slots and the four resource hashes were independently checked. The Mach-O layout also passed LIEF validation. These checks use simulated size values and do not exercise the live Accessibility slider, AppKit runtime, Finder or Gatekeeper.

For 1.2, a separate emulator test ran the compiled app's settings callbacks, placement and panel update code. It supplied simulated macOS preferences, foreground application, timer events and window methods. Starting with 250% already selected produced a 30 × 27.5 pt panel on a 2× display. Subsequent changes at a stationary mouse location exercised both preference lookups, the fallback file path, a reset to default, delayed updates after leaving System Settings, and timer shutdown when hidden. The view frame, drawing bounds and panel size agreed on all nine resizes. A separate 1,210-step placement sweep checked growth and shrinkage without accumulating size errors.

## On a Mac

Run `bash test.sh` in a logged-in graphical session. It builds and checks the local signature, compares the bundled artwork's measured outlines to the reference grids and generates native cursor previews for inspection.

The following checks still need a physical Mac.

- Set a large pointer size before launch. Confirm the menu bar tooltip says 1.2 and reports a percentage above 100. With the app open, drag the slider through several positions, including the largest and smallest. Change the slider with the keyboard while the mouse is stationary. Confirm that Molly scales in both directions, stays clear of the arrow and returns to the original size. Repeat with the dog hidden and then shown.
- Launch twice. Confirm one icon, one dog, no Dock icon, no focus change and no prompts.
- Check arrow, pointing hand, I-beam and resize gaps. Test single, double and secondary clicks, hover, scrolling, text selection, dragging, resizing and shortcuts in several apps.
- Cross display edges and corners, including 1× and 2× displays. Try Spaces, full screen, sleep and wake, an external mouse and the trackpad.
- Check responsiveness at 60 Hz and 120 Hz. Compare Activity Monitor while moving, at rest and hidden. Mouse events wake a paused display link. It normally pauses after four quiet frames, except during menu tracking or if the global monitor failed to register.
- Hide and show Molly. Quit and confirm both the icon and panel disappear with native cursor behavior unchanged.
