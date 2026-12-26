import AppKit
import PetMotion

final class CursorGlyph {
    private let width: Int
    private let rect: CGRect
    private let pixels: Data
    private static let hands = [NSCursor.pointingHand, .openHand, .closedHand].compactMap(CursorGlyph.init)
    private(set) lazy var shape = makeShape()

    init?(_ cursor: NSCursor) {
        let size = cursor.image.size
        let hot = cursor.hotSpot
        guard size.width > 0, size.width <= 128, size.height > 0, size.height <= 128,
              (0...size.width).contains(hot.x), (0...size.height).contains(hot.y),
              let source = cursor.image.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return nil }
        let width = Int(ceil(size.width * 2)), height = Int(ceil(size.height * 2))
        guard let bitmap = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8,
                                     bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
                                     bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue),
              let data = bitmap.data else { return nil }
        bitmap.draw(source, in: CGRect(x: 0, y: 0, width: width, height: height))
        let pixels = Data(bytes: data, count: width * height * 4)
        guard pixels.contains(where: { $0 != 0 }) else { return nil }
        self.pixels = pixels
        self.width = width
        rect = CGRect(x: -hot.x, y: hot.y - size.height, width: size.width, height: size.height)
    }

    func matches(_ other: CursorGlyph) -> Bool {
        rect == other.rect && pixels == other.pixels
    }

    private func makeShape() -> CursorShape {
        let lightFill = Self.hands.contains { matches($0) }
        let height = pixels.count / (4 * width)
        var coverage = [CGFloat](repeating: 0, count: width * height)
        for i in coverage.indices {
            let p = i * 4
            let alpha = CGFloat(pixels[p + 3]) / 255
            let value = CGFloat(min(pixels[p], pixels[p + 1], pixels[p + 2])) / 255
            let ink = lightFill ? value : 1.4 * (alpha - value)
            coverage[i] = max(0, min(1, (alpha - 0.56) * 2.5, ink))
        }
        if !coverage.contains(where: { $0 > 0.35 }) {
            for i in coverage.indices { coverage[i] = pixels[i * 4 + 3] > 0 ? 1 : 0 }
        }

        // 圆头线段收缩到热点时仍能保持实心，避免宽描边在轮廓内部形成空洞。
        var rows: [CursorShape.Row] = []
        for row in 0..<height {
            let offset = row * width
            let y = rect.maxY - (CGFloat(row) + 0.5) / 2
            var spans: [ClosedRange<CGFloat>] = []
            var x = 0
            while x < width {
                guard coverage[offset + x] > 0.35 else { x += 1; continue }
                let start = x
                repeat { x += 1 } while x < width && coverage[offset + x] > 0.35
                let left = CGFloat(start + 1) - coverage[offset + start]
                let right = CGFloat(x - 1) + coverage[offset + x - 1]
                let center = (left + right) / 4 + rect.minX
                let radius = max(0.01, (right - left) / 4 - 0.25)
                spans.append((center - radius)...(center + radius))
            }
            if !spans.isEmpty { rows.append((y, spans)) }
        }
        return CursorShape(rows: rows, radius: 0.45, rim: 2)
    }
}

struct DotStyle: Equatable {
    static var current: DotStyle = {
        let defaults = UserDefaults.standard
        let size = defaults.object(forKey: "dotDiameter") as? Int ?? 10
        return DotStyle(rgb: defaults.integer(forKey: "dotColor"), diameter: min(24, max(4, size)))
    }()

    var rgb = 0
    var diameter = 10

    func color(weight: CGFloat = 1) -> NSColor {
        let scale = weight / 255
        return NSColor(srgbRed: CGFloat((rgb >> 16) & 255) * scale,
                       green: CGFloat((rgb >> 8) & 255) * scale,
                       blue: CGFloat(rgb & 255) * scale, alpha: 1)
    }

    func outline(weight: CGFloat) -> NSColor {
        let brightness = 299 * ((rgb >> 16) & 255) + 587 * ((rgb >> 8) & 255) + 114 * (rgb & 255)
        return NSColor(white: brightness > 165000 ? 1 - weight * 215 / 255 : 1, alpha: 1)
    }

    static func apply(_ color: NSColor, diameter: Int) {
        guard let c = color.usingColorSpace(.sRGB) else { return }
        func byte(_ value: CGFloat) -> Int { Int((255 * min(1, max(0, value))).rounded()) }
        let rgb = (byte(c.redComponent) << 16) | (byte(c.greenComponent) << 8) | byte(c.blueComponent)
        current = DotStyle(rgb: rgb, diameter: diameter)
        UserDefaults.standard.set(rgb, forKey: "dotColor")
        UserDefaults.standard.set(diameter, forKey: "dotDiameter")
    }
}

struct CursorFrame: Equatable {
    private let style: DotStyle
    let point: CGPoint
    let shape: CursorShape

    init(point: CGPoint, shape: CursorShape, style: DotStyle = .current) {
        self.style = style
        self.point = point
        self.shape = shape
    }

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.point == rhs.point && lhs.shape === rhs.shape && lhs.style == rhs.style
    }

    func draw(in context: CGContext) {
        context.saveGState()
        defer { context.restoreGState() }
        context.translateBy(x: point.x, y: point.y)
        context.setLineCap(.round)
        let radius = shape.styledRadius(diameter: CGFloat(style.diameter))
        let fill = style.color(weight: shape.dotWeight)
        let outline = style.outline(weight: shape.dotWeight)
        for (color, width) in [(outline, radius + shape.rim), (fill, radius)] {
            context.setStrokeColor(color.cgColor)
            context.setLineWidth(2 * width)
            context.addPath(shape.path)
            context.strokePath()
        }
    }
}

struct CursorRenderer {
    private let arrow = CursorGlyph(.arrow)
    private var sample: CursorGlyph?
    private var sampleTime = -Double.infinity
    private var transition = CursorTransition()

    mutating func reset() {
        sampleTime = -.infinity
        sample = nil
        transition = CursorTransition()
    }

    mutating func frame(at point: CGPoint, time: Double, dragging: Bool) -> CursorFrame? {
        if time - sampleTime >= 0.032 {
            sampleTime = time
            guard let current = NSCursor.currentSystem, let next = CursorGlyph(current) else {
                reset()
                return nil
            }
            if let arrow, next.matches(arrow) {
                sample = arrow
            } else if sample?.matches(next) != true {
                sample = next
            }
        }
        guard let sample else { return nil }
        let target = sample === arrow && !dragging ? CursorShape.dot : sample.shape
        let shape = transition.advance(to: target, time: time,
                                       reduceMotion: NSWorkspace.shared.accessibilityDisplayShouldReduceMotion)
        return CursorFrame(point: point, shape: shape)
    }
}
