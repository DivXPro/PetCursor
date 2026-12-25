import AppKit
import PetMotion

enum Coat: String { case black, orange }

struct PreviewClip: Decodable {
    let name: String
    let count: Int
    let duration: Double
    let loop: Bool

    static let all: [PreviewClip] = {
        let url = Bundle.module.url(forResource: "clips", withExtension: "json", subdirectory: "Sprites/Preview")!
        return try! JSONDecoder().decode([PreviewClip].self, from: Data(contentsOf: url))
    }()
    static let titles = ["待机","行走","奔跑","坐下","加载","趴下","睡觉","醒来","左爪","右爪","双爪","转圈摔倒","呼噜转身","伸展","喵叫","翻滚"]
    static let byName = Dictionary(uniqueKeysWithValues: all.map { ($0.name, $0) })

    func frame(at elapsed: Double) -> Int {
        let time = elapsed.truncatingRemainder(dividingBy: duration + (loop ? 0 : 0.6))
        return min(count - 1, Int(max(0, time) / duration * Double(count)))
    }
}

struct PreviewSprite: Equatable {
    private final class Pack: Decodable {
        let frames: [Data]
        let bones: [Data]
    }
    private static let packs: NSCache<NSString, Pack> = {
        let cache = NSCache<NSString, Pack>()
        cache.totalCostLimit = 24 * 1024 * 1024
        return cache
    }()
    private static let images: NSCache<NSString, CGImage> = {
        let cache = NSCache<NSString, CGImage>()
        cache.totalCostLimit = 72 * 1024 * 1024
        return cache
    }()

    let coat: Coat
    let clip: String
    let direction: Int
    let index: Int

    private var key: String { "\(coat.rawValue)-\(clip)-\(direction)" }
    private var pack: Pack {
        if let cached = Self.packs.object(forKey: key as NSString) { return cached }
        let url = Bundle.module.url(forResource: key, withExtension: "plist", subdirectory: "Sprites/Preview")!
        let data = try! Data(contentsOf: url, options: .mappedIfSafe)
        let result = try! PropertyListDecoder().decode(Pack.self, from: data)
        Self.packs.setObject(result, forKey: key as NSString, cost: data.count)
        return result
    }

    private var image: CGImage {
        let id = "\(key)/\(index)" as NSString
        if let cached = Self.images.object(forKey: id) { return cached }
        let source = CGImageSourceCreateWithData(pack.frames[index] as CFData, nil)!
        let result = CGImageSourceCreateImageAtIndex(source, 0, [kCGImageSourceShouldCacheImmediately: true] as CFDictionary)!
        Self.images.setObject(result, forKey: id, cost: result.bytesPerRow * result.height)
        return result
    }

    func draw(at anchor: CGPoint, scale: CGFloat, bones: Bool, in context: CGContext) {
        context.saveGState()
        defer { context.restoreGState() }
        context.translateBy(x: anchor.x, y: anchor.y)
        context.scaleBy(x: scale, y: NSGraphicsContext.current?.isFlipped == true ? -scale : scale)
        context.interpolationQuality = .high
        context.draw(image, in: CGRect(x: -96, y: -40, width: 192, height: 168))
        guard bones else { return }
        let data = pack.bones[index]
        var offset = 0
        func coordinate() -> CGFloat {
            defer { offset += 2 }
            return CGFloat(Int16(bitPattern: UInt16(data[offset]) | UInt16(data[offset+1]) << 8)) / 10
        }
        for color in [NSColor.systemCyan, .systemCyan, .systemPink, .systemPink, .systemPurple,
                      .systemGreen, .systemGreen, .systemYellow] {
            let count = Int(data[offset])
            offset += 1
            let points = (0..<count).map { _ in CGPoint(x: coordinate(), y: -coordinate()) }
            context.setStrokeColor(color.cgColor)
            context.setLineWidth(max(1, 1.2 / scale))
            context.addLines(between: points)
            context.strokePath()
            context.setFillColor(NSColor.white.cgColor)
            context.setLineWidth(0.45)
            for point in points {
                let dot = CGRect(x: point.x - 1.1, y: point.y - 1.1, width: 2.2, height: 2.2)
                context.fillEllipse(in: dot)
                context.strokeEllipse(in: dot)
            }
        }
    }
}
