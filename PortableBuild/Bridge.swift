// This build uses the same Placement.swift with Embedded Swift. Coordinates on
// Apple Silicon are doubles. Keep the bridge C-compatible and allocation-free.
#if CAVA_EMBEDDED
typealias CGFloat = Double

struct CGPoint: Equatable {
    var x, y: Double
    static let zero = CGPoint(x: 0, y: 0)
}
struct CGSize: Equatable { var width, height: Double }
struct CGRect {
    var origin: CGPoint
    var size: CGSize
    var minX: Double { origin.x }
    var minY: Double { origin.y }
    var maxX: Double { minX + size.width }
    var maxY: Double { minY + size.height }

    init(origin: CGPoint, size: CGSize) {
        self.origin = origin
        self.size = size
    }

    init(x: Double, y: Double, width: Double, height: Double) {
        self.init(origin: CGPoint(x: x, y: y), size: CGSize(width: width, height: height))
    }

    func contains(_ rect: CGRect) -> Bool {
        rect.minX >= minX && rect.maxX <= maxX && rect.minY >= minY && rect.maxY <= maxY
    }
}

private extension Outline {
    func write(_ buffer: UnsafeMutablePointer<Double>) {
        buffer[0] = top
        buffer[1] = bottomRight.x
        buffer[2] = bottomRight.y
        buffer[3] = bottomLeft.x
        buffer[4] = bottomLeft.y
        buffer[5] = topRight.x
        buffer[6] = topRight.y
        buffer[7] = topLeft.x
        buffer[8] = topLeft.y
    }
    init(read buffer: UnsafePointer<Double>) {
        self.init(rect: CGRect(x: 0, y: 0, width: 0, height: 0))
        top = buffer[0]
        bottomRight = CGPoint(x: buffer[1], y: buffer[2])
        bottomLeft = CGPoint(x: buffer[3], y: buffer[4])
        topRight = CGPoint(x: buffer[5], y: buffer[6])
        topLeft = CGPoint(x: buffer[7], y: buffer[8])
    }
}

@_cdecl("CavaSize")
public func cavaSize(_ out: UnsafeMutablePointer<Double>) {
    out[0] = Style.size.width
    out[1] = Style.size.height
}

@_cdecl("CavaMeasure")
public func cavaMeasure(_ argb: UnsafePointer<UInt8>?, _ pixelsW: Int, _ pixelsH: Int,
                        _ stride: Int, _ points: UnsafePointer<Double>, _ isCursor: Int32,
                        _ out: UnsafeMutablePointer<Double>) {
    let size = CGSize(width: points[0], height: points[1])
    let spot = CGPoint(x: points[2], y: points[3])
    if let argb, let shape = Outline(alpha: UnsafeBufferPointer(start: argb, count: stride * pixelsH),
            width: pixelsW, height: pixelsH, stride: stride, pixelStride: 4, size: size, hotSpot: spot,
            threshold: isCursor != 0 ? Style.cursorAlpha : 1) {
        shape.write(out)
    } else {
        Outline(rect: CGRect(origin: CGPoint(x: -spot.x, y: -spot.y), size: size)).write(out)
    }
}

@_cdecl("CavaPlace")
public func cavaPlace(_ data: UnsafePointer<Double>, _ cursor: UnsafePointer<Double>,
                      _ dog: UnsafePointer<Double>, _ out: UnsafeMutablePointer<Double>) -> Int32 {
    let point = CGPoint(x: data[0], y: data[1])
    let screen = CGRect(x: data[2], y: data[3], width: data[4], height: data[5])
    guard let frame = Placement.frame(mouse: point, screen: screen, scale: data[6],
            cursor: Outline(read: cursor), dog: Outline(read: dog), pointerScale: data[7]) else { return 0 }
    out[0] = frame.origin.x
    out[1] = frame.origin.y
    out[2] = frame.size.width
    out[3] = frame.size.height
    return 1
}
#endif
