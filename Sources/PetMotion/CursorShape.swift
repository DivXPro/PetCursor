import CoreGraphics

public final class CursorShape {
    public typealias Row = (y: CGFloat, spans: [ClosedRange<CGFloat>])
    public static let dot = CursorShape(rows: [(0, [-0.01...0.01])], radius: 5, rim: 3, dotWeight: 1)

    private let rows: [Row]
    public let radius: CGFloat
    public let rim: CGFloat
    public let dotWeight: CGFloat

    public func styledRadius(diameter: CGFloat) -> CGFloat {
        radius + dotWeight * (diameter / 2 - Self.dot.radius)
    }

    public let path: CGPath

    public init(rows: [Row], radius: CGFloat, rim: CGFloat, dotWeight: CGFloat = 0) {
        self.dotWeight = dotWeight
        precondition(!rows.isEmpty && rows.allSatisfy { !$0.spans.isEmpty })
        self.rows = rows
        self.radius = radius
        self.rim = rim
        let path = CGMutablePath()
        for row in rows {
            for span in row.spans {
                path.move(to: CGPoint(x: span.lowerBound, y: row.y))
                path.addLine(to: CGPoint(x: span.upperBound, y: row.y))
            }
        }
        self.path = path
    }

    public func interpolated(to target: CursorShape, progress t: CGFloat) -> CursorShape {
        if t <= 0 || self === target { return self }
        if t >= 1 { return target }
        func mix(_ a: CGFloat, _ b: CGFloat) -> CGFloat { a * (1 - t) + b * t }

        // 按上下、左右顺序配对，重复较少一侧的线段，保持两端原有的轮廓和空隙。
        let count = max(rows.count, target.rows.count)
        var result: [Row] = []
        result.reserveCapacity(count)
        for i in 0..<count {
            let a = rows[i * rows.count / count]
            let b = target.rows[i * target.rows.count / count]
            let n = max(a.spans.count, b.spans.count)
            var spans: [ClosedRange<CGFloat>] = []
            for j in 0..<n {
                let left = a.spans[j * a.spans.count / n]
                let right = b.spans[j * b.spans.count / n]
                spans.append(mix(left.lowerBound, right.lowerBound)...mix(left.upperBound, right.upperBound))
            }
            result.append((mix(a.y, b.y), spans))
        }
        let thickness = mix(radius, target.radius)
        let rounding = 0.45 + 0.75 * 4 * t * (1 - t)
        return CursorShape(rows: result, radius: max(thickness, rounding), rim: mix(rim, target.rim),
                           dotWeight: mix(dotWeight, target.dotWeight))
    }
}

public struct CursorTransition {
    private var source = CursorShape.dot
    private var destination: CursorShape?
    private var current = CursorShape.dot
    private var startTime = 0.0

    public init() {}

    public mutating func advance(to target: CursorShape, time: Double, reduceMotion: Bool) -> CursorShape {
        if destination == nil || reduceMotion {
            destination = target
            current = target
            source = target
            return target
        }
        if destination !== target {
            source = current
            destination = target
            startTime = time
        }
        if current === target { return current }
        let duration = target === CursorShape.dot ? 0.14 : (source === CursorShape.dot ? 0.17 : 0.15)
        let phase = max(0, min(1, (time - startTime) / duration))
        current = source.interpolated(to: target, progress: phase * phase * (3 - 2 * phase))
        return current
    }
}
