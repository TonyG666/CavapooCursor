#if !CAVA_EMBEDDED
import Foundation
#endif

enum Style {
    #if !CAVA_EMBEDDED
    static let art = "Molly"
    static let retinaArt = "Molly@2x"
    static let menuArt = "MenuDog"
    #endif
    static let size = CGSize(width: 12, height: 11)     // Logical points
    static let gap: CGFloat = 2                         // Visible edge to edge
    static let cornerClearance: CGFloat = 0.5          // Minimum before backing-pixel rounding
    static let cursorAlpha: UInt8 = 112                // Include the stroke, skip the shadow

    // A missing preference reads as zero. The macOS slider runs from 1× to 4×.
    static func pointerScale(_ value: CGFloat) -> CGFloat {
        value.isFinite ? min(4, max(1, value)) : 1
    }

    static func dogSize(zoom: CGFloat, backing: CGFloat) -> CGSize {
        CGSize(width: (size.width * zoom * backing).rounded() / backing,
               height: (size.height * zoom * backing).rounded() / backing)
    }
}

// Local image coordinates are measured right and down from the hot spot.
// Each point lies on the outermost pixel edge along one of the four diagonals.
struct Outline: Equatable {
    var top: CGFloat
    var bottomRight: CGPoint
    var bottomLeft: CGPoint
    var topRight: CGPoint
    var topLeft: CGPoint

    init(rect: CGRect) {
        top = rect.minY
        bottomRight = CGPoint(x: rect.maxX, y: rect.maxY)
        bottomLeft = CGPoint(x: rect.minX, y: rect.maxY)
        topRight = CGPoint(x: rect.maxX, y: rect.minY)
        topLeft = CGPoint(x: rect.minX, y: rect.minY)
    }

    // Scan only when reading a shape. Transparent image borders don't count.
    init?(alpha: UnsafeBufferPointer<UInt8>, width: Int, height: Int, stride: Int,
          pixelStride: Int = 1, size: CGSize, hotSpot: CGPoint = .zero, threshold: UInt8 = 1) {
        guard width > 0, height > 0, stride >= width * pixelStride, alpha.count >= stride * height else { return nil }
        let dx = size.width / CGFloat(width)
        let dy = size.height / CGFloat(height)
        var result: Outline?
        for y in 0..<height {
            let start = y * stride
            var left = 0
            while left < width && alpha[start + left * pixelStride] < threshold { left += 1 }
            if left == width { continue }
            var right = width - 1
            while right > left && alpha[start + right * pixelStride] < threshold { right -= 1 }

            let row = CGRect(x: CGFloat(left) * dx - hotSpot.x, y: CGFloat(y) * dy - hotSpot.y,
                             width: CGFloat(right + 1 - left) * dx, height: dy)
            if result == nil { result = Outline(rect: row) }
            result?.include(row)
        }
        guard let result else { return nil }
        self = result
    }

    private mutating func include(_ row: CGRect) {
        if row.maxX + row.maxY > bottomRight.x + bottomRight.y {
            bottomRight = CGPoint(x: row.maxX, y: row.maxY)
        }
        if row.maxY - row.minX > bottomLeft.y - bottomLeft.x {
            bottomLeft = CGPoint(x: row.minX, y: row.maxY)
        }
        if row.maxX - row.minY > topRight.x - topRight.y {
            topRight = CGPoint(x: row.maxX, y: row.minY)
        }
        if row.minX + row.minY <= topLeft.x + topLeft.y {
            topLeft = CGPoint(x: row.minX, y: row.minY)
        }
    }
}

enum Placement {
    // Separate the two supporting lines perpendicular to the chosen diagonal.
    // Their closest points are 'gap' apart before snapping to backing pixels.
    static func frame(mouse: CGPoint, screen: CGRect, scale: CGFloat,
                      cursor: Outline, dog: Outline, pointerScale: CGFloat = 1) -> CGRect? {
        // Both cached outlines are at 100%. Scale the cursor about the hot spot
        // and the dog to its actual pixel-aligned size. The gap stays in points.
        let zoom = Style.pointerScale(pointerScale)
        let size = Style.dogSize(zoom: zoom, backing: scale)
        let dogX = size.width / Style.size.width
        let dogY = size.height / Style.size.height
        let step = Style.gap / CGFloat(2).squareRoot()
        func candidate(_ tip: CGPoint, _ fur: CGPoint, _ sx: CGFloat, _ sy: CGFloat) -> CGRect? {
            var x = mouse.x + tip.x * zoom - fur.x * dogX + sx * step
            // AppKit's screen y increases up. The panel origin is its bottom left.
            var y = mouse.y - (tip.y * zoom - fur.y * dogY + sy * step) - size.height
            // Slide along the separating line as the panel meets a side.
            // This keeps the ears close even at the largest pointer size.
            let fittedX = sx > 0 ? max(x, screen.minX) : min(x, screen.maxX - size.width)
            y += (fittedX - x) * sx * sy
            x = fittedX
            if sy < 0 && y < screen.minY - step {
                // The palm of a pointing hand can extend past the bottom edge.
                // Fit above its fingertip. At a corner the rounded chin adds space.
                x = min(max(screen.minX, mouse.x - size.width / 2), screen.maxX - size.width)
                let displacement = abs(mouse.x - (x + size.width / 2))
                let inset = max(0, displacement - size.width / 3)
                y = mouse.y - cursor.top * zoom + max(Style.cornerClearance, Style.gap - inset)
            } else {
                y = sy > 0 ? min(y, screen.maxY - size.height) : max(y, screen.minY)
            }
            let origin = CGPoint(x: screen.minX + ((x - screen.minX) * scale).rounded() / scale,
                                 y: screen.minY + ((y - screen.minY) * scale).rounded() / scale)
            let rect = CGRect(origin: origin, size: size)
            return screen.contains(rect) ? rect : nil
        }

        // Never clamp the dog back over the pointer when a display runs out of room.
        return candidate(cursor.bottomRight, dog.topLeft, 1, 1)
            ?? candidate(cursor.bottomLeft, dog.topRight, -1, 1)
            ?? candidate(cursor.topRight, dog.bottomLeft, 1, -1)
            ?? candidate(cursor.topLeft, dog.bottomRight, -1, -1)
    }
}
