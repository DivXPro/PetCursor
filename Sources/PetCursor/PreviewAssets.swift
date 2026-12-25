import AppKit
import PetMotion
import PetArt

extension Bundle {
    static let petResources: Bundle = {
        if let url = Bundle.main.url(forResource: "PetCursor_PetCursor", withExtension: "bundle"),
           let resources = Bundle(url: url) { return resources }
        return Bundle.module
    }()
}

private let chinese = Locale.preferredLanguages.first?.hasPrefix("zh") == true

func localized(_ zh: String, _ en: String) -> String { chinese ? zh : en }

enum Coat: String, CaseIterable {
    case black, orange, tuxedo, calico, siamese, smoke, fox, bunny, bear, puppy, santa, frog

    static var chosen = Coat(rawValue: UserDefaults.standard.string(forKey: "Pet") ?? "") ?? .black {
        didSet { UserDefaults.standard.set(chosen.rawValue, forKey: "Pet") }
    }
    var id: Int { Self.allCases.firstIndex(of: self)! }
    var title: String {
        let zh = ["黑猫","橘猫","奶牛猫","三花猫","暹罗猫","灰虎斑","赤狐","白兔","棕熊","小狗","圣诞猫","青蛙"]
        let en = ["Black Cat","Tabby","Tuxedo","Calico","Siamese","Smoke","Fox","Bunny","Bear","Puppy","Santa Cat","Frog"]
        return localized(zh[id], en[id])
    }
}

struct PreviewClip: Decodable {
    let name: String
    let count: Int
    let duration: Double
    let loop: Bool

    static let all: [PreviewClip] = {
        let url = Bundle.petResources.url(forResource: "clips", withExtension: "json", subdirectory: "Sprites/Preview")!
        return try! JSONDecoder().decode([PreviewClip].self, from: Data(contentsOf: url))
    }()
    static let titles = [localized("待机", "Idle"),localized("行走", "Walk"),localized("奔跑", "Run"),localized("坐下", "Sit"),localized("加载", "Loading"),localized("趴下", "Lie"),localized("睡觉", "Sleep"),localized("醒来", "Wake"),localized("左爪", "Left"),localized("右爪", "Right"),localized("双爪", "Both"),localized("转圈摔倒", "Spin"),localized("呼噜转身", "Purr"),localized("伸展", "Stretch"),localized("喵叫", "Meow"),localized("翻滚", "Roll")]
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

    private var key: String { "\(coat == .orange ? "orange" : "black")-\(clip)-\(direction)" }
    private var pack: Pack {
        if let cached = Self.packs.object(forKey: key as NSString) { return cached }
        let url = Bundle.petResources.url(forResource: key, withExtension: "plist", subdirectory: "Sprites/Preview")!
        let data = try! Data(contentsOf: url, options: .mappedIfSafe)
        let result = try! PropertyListDecoder().decode(Pack.self, from: data)
        Self.packs.setObject(result, forKey: key as NSString, cost: data.count)
        return result
    }

    private static let originalDirectory = Bundle.petResources.resourceURL?.appendingPathComponent("Sprites/OriginalPets")
    private static let originals = NSCache<NSString, NSArray>()
    private var original: Data? {
        guard coat.id >= 2, let directory = Self.originalDirectory else { return nil }
        let name = "\(coat.rawValue)-\(clip)-\(direction)"
        if let frames = Self.originals.object(forKey: name as NSString) { return frames[index] as? Data }
        guard let data = try? Data(contentsOf: directory.appendingPathComponent(name + ".plist"), options: .mappedIfSafe),
              let frames = try? PropertyListDecoder().decode([Data].self, from: data),
              frames.count == PreviewClip.byName[clip]?.count else { return nil }
        Self.originals.totalCostLimit = 32 * 1024 * 1024
        Self.originals.setObject(frames as NSArray, forKey: name as NSString, cost: data.count)
        return frames[index]
    }

    private func image(_ original: Data?) -> CGImage {
        let id = "\(coat.rawValue)/\(key)/\(index)" as NSString
        if let cached = Self.images.object(forKey: id) { return cached }
        let source = CGImageSourceCreateWithData((original ?? pack.frames[index]) as CFData, nil)!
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
        let frame = original
        if coat.id < 2 || frame != nil {
            context.draw(image(frame), in: CGRect(x: -96, y: -40, width: 192, height: 168))
        } else {
            var marks = [PetMark](repeating: PetMark(), count: 128)
            let count = pack.bones[index].withUnsafeBytes { bytes in
                petMarks(Int32(coat.id), Int32(direction), clip == "sleep" ? 1 : 0,
                         bytes.bindMemory(to: UInt8.self).baseAddress, Int32(bytes.count), &marks, 128)
            }
            context.setLineCap(.round)
            for outline in [true, false] {
                for mark in marks.prefix(Int(count)) {
                    let color = outline ? 0xffffff : Int(mark.rgb)
                    let radius = CGFloat(mark.radius) + (outline ? 2 : 0)
                    let a = CGPoint(x: CGFloat(mark.a.x), y: -CGFloat(mark.a.y))
                    let b = CGPoint(x: CGFloat(mark.b.x), y: -CGFloat(mark.b.y))
                    let rgb = CGColor(red: CGFloat(color >> 16)/255, green: CGFloat((color >> 8)&255)/255,
                                      blue: CGFloat(color&255)/255, alpha: 1)
                    if a == b {
                        context.setFillColor(rgb)
                        context.fillEllipse(in: CGRect(origin: a, size: .zero).insetBy(dx: -radius, dy: -radius))
                    } else {
                        context.setStrokeColor(rgb)
                        context.setLineWidth(2 * radius)
                        context.move(to: a)
                        context.addLine(to: b)
                        context.strokePath()
                    }
                }
            }
        }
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
