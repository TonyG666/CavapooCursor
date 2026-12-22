import AppKit

// Invoked only by test.sh on macOS. No monitor, app window or screen capture.
@MainActor
func checkAppKit(scale: CGFloat, art: String, expected: Outline) throws {
    let app = NSApplication.shared
    app.setActivationPolicy(.prohibited)
    let directory = URL(fileURLWithPath: "build", isDirectory: true)
    let bundle = Bundle(url: directory.appendingPathComponent("CavaCursor.app"))!
    let dog = Sprite(named: art, bundle: bundle)
    precondition(dog.outline == expected, "Bundled pixels differ from the design grid")
    precondition(CGFloat(dog.image.width) == Style.size.width * scale)
    precondition(CGFloat(dog.image.height) == Style.size.height * scale)

    let reader = CursorReader()
    let cursors: [NSCursor] = [.arrow, .iBeam, .pointingHand, .columnResize]
    let size = CGSize(width: 320, height: 72)
    let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size.width * scale),
        pixelsHigh: Int(size.height * scale), bitsPerSample: 8, samplesPerPixel: 4,
        hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    let context = NSGraphicsContext(bitmapImageRep: bitmap)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = context
    let cg = context.cgContext
    cg.scaleBy(x: scale, y: scale)
    cg.setFillColor(CGColor(gray: 0.85, alpha: 1))
    cg.fill(CGRect(origin: .zero, size: size))
    for (index, cursor) in cursors.enumerated() {
        let mouse = CGPoint(x: CGFloat(30 + index * 80), y: 44)
        let box = Placement.frame(mouse: mouse, screen: CGRect(origin: .zero, size: size),
                                  scale: scale, cursor: reader.outline(for: cursor), dog: dog.outline)!
        let origin = CGPoint(x: mouse.x - cursor.hotSpot.x,
                             y: mouse.y + cursor.hotSpot.y - cursor.image.size.height)
        cursor.image.draw(at: origin, from: .zero, operation: .sourceOver, fraction: 1)
        cg.interpolationQuality = .none
        cg.draw(dog.image, in: box)
    }
    NSGraphicsContext.restoreGraphicsState()
    let url = directory.appendingPathComponent("Native-\(Int(scale))x.png")
    try bitmap.representation(using: .png, properties: [:])!.write(to: url)
    print("Checked bundled sprite and wrote \(url.lastPathComponent) from AppKit cursors.")
}
