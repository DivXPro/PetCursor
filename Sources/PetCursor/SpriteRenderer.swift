import AppKit

struct SpriteFrame {
    let preview: PreviewSprite
    let isOverride: Bool

    init(_ sprite: PreviewSprite) {
        preview = sprite
        isOverride = true
    }

    init(_ motion: Animator) {
        let name: String
        switch motion.act {
        case .leftPaw: name = "pawLeft"
        case .rightPaw: name = "pawRight"
        case .bothPaws: name = "pawBoth"
        case .fall: name = "spinFall"
        case .purr: name = "purr360"
        default: name = motion.act.rawValue
        }
        preview = PreviewSprite(coat: Coat.chosen, clip: name, direction: 0, index: 0)
        isOverride = false
    }
}

enum SpriteRenderer {
    static let size = CGSize(width: 160, height: 220 * 2.0 / 3)
    static let anchor = CGPoint(x: 80, y: 58 * 2.0 / 3)
}
