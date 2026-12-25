import AppKit
import PetMotion

struct SpriteFrame: Equatable {
    let sheet: String
    let index: Int
    let preview: PreviewSprite?

    init(_ sprite: PreviewSprite) {
        sheet = sprite.clip
        index = sprite.index
        preview = sprite
    }

    init(_ motion: PetMotion) {
        let direction = (Int((motion.heading * 16 / .pi).rounded()) + 32) % 32
        let clip: (name: String, count: Int)
        switch motion.pose {
        case .idle: clip = ("idle", 1)
        case .walk: clip = ("walk", 16)
        case .run: clip = ("run", 12)
        case .paw: clip = ("pawLeft", 16)
        case .sitDown: clip = ("lieDown", 9)
        case .lieDown: clip = ("lieDown", 32)
        case .sit: clip = ("sit", 32)
        case .sleep: clip = ("sleep", 32)
        case .wake: clip = ("wake", 42)
        }
        sheet = "\(clip.name)-\(direction)"
        index = min(clip.count - 1, Int(motion.phase * Double(clip.count)))
        preview = Coat.chosen == .black ? nil : PreviewSprite(coat: Coat.chosen, clip: clip.name,
            direction: (Int((motion.heading * 4 / .pi).rounded()) + 8) % 8, index: index)
    }
}

enum SpriteRenderer {
    static let size = CGSize(width: 192, height: 144)
    static let anchor = CGPoint(x: 96, y: 36)
    private static let cache: NSCache<NSString, CGImage> = {
        let cache = NSCache<NSString, CGImage>()
        cache.totalCostLimit = 60 * 1024 * 1024
        return cache
    }()

    private static func sheet(named name: String) -> CGImage {
        if let image = cache.object(forKey: name as NSString) { return image }
        guard let url = Bundle.petResources.url(forResource: name, withExtension: "png", subdirectory: "Sprites"),
              let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, [kCGImageSourceShouldCacheImmediately: true] as CFDictionary)
        else { preconditionFailure("Missing sprite sheet: \(name)") }
        cache.setObject(image, forKey: name as NSString, cost: image.bytesPerRow * image.height)
        return image
    }

    static func draw(_ motion: PetMotion, cursor: CursorFrame?, in context: CGContext) {
        cursor?.draw(in: context)
        draw(SpriteFrame(motion), at: motion.position, in: context)
    }

    static func draw(_ frame: SpriteFrame, at position: CGPoint, in context: CGContext) {
        if let preview = frame.preview {
            preview.draw(at: position, scale: 1, bones: false, in: context)
            return
        }
        let image = sheet(named: frame.sheet)
        let crop = CGRect(x: CGFloat(frame.index % 8) * size.width, y: CGFloat(frame.index / 8) * size.height,
                          width: size.width, height: size.height).applying(CGAffineTransform(scaleX: 2, y: 2))
        guard let sprite = image.cropping(to: crop) else { preconditionFailure("Invalid sprite frame") }
        context.draw(sprite, in: CGRect(x: position.x - anchor.x, y: position.y - anchor.y,
                                        width: size.width, height: size.height))
    }
}
