import Foundation

// The arrow fixtures model the proportions and four-point hot spot in Apple's
// NSCursor.hotSpot diagram. Check the nearest opaque edges independently of the
// app's diagonal algorithm by comparing horizontal runs of pixels.
struct Mask {
    var outline: Outline
    var runs = [CGRect]()

    init(_ path: String, scale: CGFloat, hotSpot: CGPoint = .zero) throws {
        let lines = try String(contentsOfFile: path, encoding: .utf8).split(separator: "\n")
        let width = lines[0].count
        let size = CGSize(width: CGFloat(width) / scale, height: CGFloat(lines.count) / scale)
        let stride = 4 * width + 12  // Ensure the reader handles padded ARGB rows.
        var bytes = [UInt8](repeating: 34, count: lines.count * stride)
        for (y, line) in lines.enumerated() {
            precondition(line.count == width)
            var start: Int?
            for (x, c) in (String(line) + ".").enumerated() {
                if c != "." {
                    bytes[y * stride + x * 4] = 255
                    if start == nil { start = x }
                } else if let from = start {
                    runs.append(CGRect(x: CGFloat(from) / scale - hotSpot.x,
                                       y: CGFloat(y) / scale - hotSpot.y,
                                       width: CGFloat(x - from) / scale, height: 1 / scale))
                    start = nil
                }
            }
        }
        outline = bytes.withUnsafeBufferPointer {
            Outline(alpha: $0, width: width, height: lines.count, stride: stride, pixelStride: 4,
                    size: size, hotSpot: hotSpot, threshold: Style.cursorAlpha)!
        }
    }

    // Keep the cached 100% outline and measure rendered pixel runs separately.
    func scaled(_ x: CGFloat, _ y: CGFloat, snapTo scale: CGFloat? = nil) -> Mask {
        func pixel(_ n: CGFloat) -> CGFloat {
            guard let scale else { return n }
            return (n * scale).rounded() / scale
        }
        var copy = self
        copy.runs = runs.map { r in
            let left = pixel(r.minX * x), top = pixel(r.minY * y)
            return CGRect(x: left, y: top, width: pixel(r.maxX * x) - left,
                          height: pixel(r.maxY * y) - top)
        }
        return copy
    }

    func gap(to dog: Mask, offset: CGPoint) -> CGFloat {
        var best = CGFloat.infinity
        for a in runs {
            for b in dog.runs {
                let x = max(0, a.minX - b.maxX - offset.x, b.minX + offset.x - a.maxX)
                let y = max(0, a.minY - b.maxY - offset.y, b.minY + offset.y - a.maxY)
                best = min(best, x * x + y * y)
            }
        }
        return best.squareRoot()
    }
}

@main
struct Checks {
    static func pointerSettings() throws {
        precondition(PointerSize.decoded(nil) == nil)
        precondition(PointerSize.decoded(Double.nan) == nil)
        precondition(PointerSize.decoded(0) == nil && PointerSize.decoded(9) == nil)
        precondition(PointerSize.saved(in: Data([0, 255])) == nil)
        let samples: [(Any, CGFloat?)] = [(1, 1), (2.433, 2.433), ("3.5", 3.5),
                                         (4, 4), (0, nil), ("bad", nil)]
        for format in [PropertyListSerialization.PropertyListFormat.binary, .xml] {
            for (input, expected) in samples {
                let data = try PropertyListSerialization.data(
                    fromPropertyList: ["mouseDriverCursorSize": input], format: format, options: 0)
                precondition(PointerSize.saved(in: data) == expected)
            }
        }
        #if os(macOS)
        print("Current pointer setting:", PointerSize.read().map { String(describing: $0) } ?? "using default")
        #endif
        print("Pointer preference decoding passed for XML and binary settings.")
    }

    @MainActor
    static func main() throws {
        try pointerSettings()
        let transparent: [UInt8] = [0, 80, 0, 34]
        transparent.withUnsafeBufferPointer {
            precondition(Outline(alpha: $0, width: 2, height: 2, stride: 2,
                                 size: Style.size, threshold: Style.cursorAlpha) == nil)
        }
        precondition(Style.pointerScale(0) == 1 && Style.pointerScale(.nan) == 1)
        precondition(Style.pointerScale(2.433) == 2.433 && Style.pointerScale(12) == 4)
        let detailed = try Mask("Design/\(Style.retinaArt).txt", scale: 2)
        let sizes: [CGFloat] = [1, 1.25, 1.5, 1.75, 2, 2.433, 3, 4]
        for factor in 1...2 {
            let scale = CGFloat(factor)
            let art = factor == 1 ? Style.art : Style.retinaArt
            let dog = try Mask("Design/\(art).txt", scale: scale)
            let arrow = try Mask("Tests/Arrow\(factor)x.txt", scale: scale, hotSpot: CGPoint(x: 4, y: 4))
            for name in ["Arrow", "Hand", "Beam", "Resize", "Diagonal"] {
                let spot = name == "Hand" ? CGPoint(x: 13, y: 7) : CGPoint(x: 16, y: 16)
                let cursor = try name == "Arrow" ? arrow : Mask("Tests/\(name).txt", scale: 1, hotSpot: spot)
                for zoom in sizes {
                    let width = (12 * zoom * scale).rounded() / scale
                    let height = (11 * zoom * scale).rounded() / scale
                    let sprite = (zoom >= 2 ? detailed : dog).scaled(width / 12, height / 11, snapTo: scale)
                    check(name, cursor: cursor.scaled(zoom, zoom), dog: sprite, scale: scale,
                          zoom: zoom, expected: CGSize(width: width, height: height))
                }
            }
            #if canImport(AppKit)
            try checkAppKit(scale: scale, art: art, expected: dog.outline)
            #endif
        }
    }

    static func check(_ name: String, cursor: Mask, dog: Mask, scale: CGFloat,
                      zoom: CGFloat, expected: CGSize) {
        let displays = [
            CGRect(x: 0, y: 0, width: 1512, height: 982),
            CGRect(x: -1920, y: -340, width: 1920, height: 1080),
            CGRect(x: 40, y: 982, width: 1440, height: 900)
        ]
        var smallest = CGFloat.infinity, largest: CGFloat = 0, count = 0
        for display in displays {
            var xs = [display.midX, display.maxX - 22 * zoom, display.maxX - 20 * zoom]
            for d in 0...6 {
                xs.append(display.minX + CGFloat(d))
                xs.append(display.maxX - CGFloat(d + 1))
            }
            let ys = [display.minY, display.minY + 1, display.minY + 20 * zoom, display.minY + 25 * zoom,
                      display.midY, display.maxY - 1]
            for x in xs {
                for y in ys {
                    for ix in 0...3 {
                        for iy in 0...3 {
                            let mouse = CGPoint(x: x + CGFloat(ix) / 4, y: y + CGFloat(iy) / 4)
                            guard let box = Placement.frame(mouse: mouse, screen: display, scale: scale,
                                    cursor: cursor.outline, dog: dog.outline, pointerScale: zoom) else {
                                fatalError("Missing \(name) placement at \(mouse) on \(display)")
                            }
                            precondition(display.contains(box) && box.size == expected)
                            precondition((box.minX * scale).rounded() == box.minX * scale)
                            precondition((box.minY * scale).rounded() == box.minY * scale)
                            let offset = CGPoint(x: box.minX - mouse.x, y: mouse.y - box.maxY)
                            let gap = cursor.gap(to: dog, offset: offset)
                            precondition(gap > 0, "Overlap at \(zoom)× for \(name) at \(mouse)")
                            if zoom == 1 { precondition((1...3).contains(gap)) }
                            if x == display.midX && y == display.midY {
                                precondition(box.midX > mouse.x && box.midY < mouse.y)
                                if name == "Arrow" {
                                    precondition(offset.x > 0 && offset.y > 0)
                                    precondition((1...3).contains(gap))
                                }
                                if ix == 0 && iy == 0 && display.minX == 0 {
                                    print("\(name) \(Int(scale))x • zoom \(zoom) • right \(offset.x) pt, down \(offset.y) pt, gap \(gap) pt")
                                }
                            }
                            smallest = min(smallest, gap)
                            largest = max(largest, gap)
                            count += 1
                        }
                    }
                }
            }
        }
        precondition(Placement.frame(mouse: .zero, screen: .zero, scale: scale,
                                     cursor: cursor.outline, dog: dog.outline) == nil)
        print("\(count) placements passed. Gap range \(smallest)...\(largest) pt")
    }
}
