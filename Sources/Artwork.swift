import AppKit
import ImageIO

// Reuse the small alpha buffer even if AppKit hands back new cursor objects.
@MainActor
final class AlphaReader {
    private var buffer: CGContext?

    func read(_ image: CGImage, size: CGSize, hotSpot: CGPoint = .zero,
              threshold: UInt8 = 1) -> Outline? {
        let w = image.width, h = image.height
        guard w > 0, h > 0, w <= 256, h <= 256 else { return nil }
        if buffer?.width != w || buffer?.height != h {
            buffer = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8,
                               bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                               bitmapInfo: CGBitmapInfo.byteOrder32Big.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue)
        }
        guard let buffer, let data = buffer.data else { return nil }
        // Default Quartz orientation copies the CGImage's first row to byte row zero.
        buffer.setBlendMode(.copy)
        buffer.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        let bytes = UnsafeBufferPointer(start: data.assumingMemoryBound(to: UInt8.self),
                                        count: h * buffer.bytesPerRow)
        return Outline(alpha: bytes, width: w, height: h, stride: buffer.bytesPerRow,
                       pixelStride: 4, size: size, hotSpot: hotSpot, threshold: threshold)
    }
}

@MainActor
final class CursorReader {
    private let reader = AlphaReader()
    private var lastCursor: NSCursor?
    private var lastImage: CGImage?
    private var lastOutline: Outline?

    func current() -> Outline {
        outline(for: NSCursor.currentSystem ?? .arrow)
    }

    func outline(for cursor: NSCursor) -> Outline {
        if cursor === lastCursor, let lastOutline { return lastOutline }
        let size = cursor.image.size
        let spot = cursor.hotSpot
        let image = cursor.image.cgImage(forProposedRect: nil, context: nil, hints: nil)
        if let image, image === lastImage, spot == lastCursor?.hotSpot,
           size == lastCursor?.image.size, let lastOutline {
            lastCursor = cursor
            return lastOutline
        }

        // Unreadable, transparent or unusually large custom cursor: stay outside its entire frame.
        let box = CGRect(origin: CGPoint(x: -spot.x, y: -spot.y), size: size)
        let outline = image.flatMap {
            reader.read($0, size: size, hotSpot: spot, threshold: Style.cursorAlpha)
        } ?? Outline(rect: box)
        lastCursor = cursor
        lastImage = image
        lastOutline = outline
        return outline
    }
}

struct Sprite {
    let image: CGImage
    let outline: Outline

    @MainActor
    init(named name: String, bundle: Bundle = .main) {
        guard let url = bundle.url(forResource: name, withExtension: "png"),
              let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let bitmap = CGImageSourceCreateImageAtIndex(source, 0, nil),
              let shape = AlphaReader().read(bitmap, size: Style.size) else {
            fatalError("Missing or invalid sprite \(name).png")
        }
        image = bitmap
        outline = shape
    }
}

final class DogView: NSView {
    private let standard = Sprite(named: Style.art)
    private let retina = Sprite(named: Style.retinaArt)
    private var useRetina = false

    func sprite(for scale: CGFloat, zoom: CGFloat) -> Sprite {
        let detailed = scale >= 1.5 || zoom >= 2
        if useRetina != detailed {
            useRetina = detailed
            needsDisplay = true
        }
        return useRetina ? retina : standard
    }

    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let context = NSGraphicsContext.current?.cgContext else { return }
        context.interpolationQuality = .none
        context.setShouldAntialias(false)
        context.setBlendMode(.copy)
        context.draw((useRetina ? retina : standard).image, in: bounds)
    }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}

final class DogPanel: NSPanel {
    let dog = DogView(frame: CGRect(origin: .zero, size: Style.size))

    static func make() -> DogPanel {
        let panel = DogPanel(contentRect: CGRect(origin: .zero, size: Style.size),
                             styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.configureOverlay()
        return panel
    }

    private func configureOverlay() {
        isReleasedWhenClosed = false
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        hidesOnDeactivate = false
        ignoresMouseEvents = true
        isMovable = false
        isRestorable = false
        isExcludedFromWindowsMenu = true
        animationBehavior = .none
        collectionBehavior = [.canJoinAllSpaces, .canJoinAllApplications, .fullScreenAuxiliary,
                              .stationary, .ignoresCycle]
        level = NSWindow.Level(rawValue: NSWindow.Level.popUpMenu.rawValue + 1)
        contentView = dog
        dog.setAccessibilityElement(false)
        setAccessibilityElement(false)
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect {
        frameRect
    }
}
