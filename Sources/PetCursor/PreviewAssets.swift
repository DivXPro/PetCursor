import AppKit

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
    let coat: Coat
    let clip: String
    let direction: Int
    let index: Int

    private static var cachedCoat: Coat?
    private static let cache: NSCache<NSString, CGImage> = {
        let cache = NSCache<NSString, CGImage>()
        cache.totalCostLimit = 40 * 1024 * 1024
        return cache
    }()

    func animator(heading: Float? = nil, progress: Float? = nil) -> Animator {
        let spec = PreviewClip.byName[clip]!
        return PetAnimation.animator(clip, progress ?? Float(index) / Float(spec.count),
                                     Float(spec.duration), heading ?? Float(direction - 2) * .pi / 4)
    }

    func draw(at anchor: CGPoint, scale: CGFloat, bones: Bool, in context: CGContext) {
        context.saveGState()
        defer { context.restoreGState() }
        context.translateBy(x: anchor.x, y: anchor.y)
        let k = scale * 2 / 3
        context.scaleBy(x: k, y: NSGraphicsContext.current?.isFlipped == true ? -k : k)
        let resolution: CGFloat = scale > 1 ? 3 : scale > 0.6 ? 4.0 / 3 : 0.75
        if Self.cachedCoat != coat {
            Self.cache.removeAllObjects()
            Self.cachedCoat = coat
        }
        let key = "\(coat.id)/\(clip)/\(direction)/\(index)/\(resolution)/\(bones)" as NSString
        let image: CGImage
        if let cached = Self.cache.object(forKey: key) { image = cached }
        else {
            let a = animator()
            guard let rendered = Still.image(Style.builtins[coat.id], act: a.act, t: a.t, heading: a.heading,
                                              scale: resolution, bones: bones) else { return }
            image = rendered
            Self.cache.setObject(image, forKey: key, cost: image.bytesPerRow * image.height)
        }
        context.draw(image, in: CGRect(x: -120, y: -58, width: 240, height: 220))
    }
}
