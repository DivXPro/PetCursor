import AppKit

enum Still {
    static func image(_ s: Style, act: Act = .idle, t: Float = 0, heading: Float = -2.3, scale: CGFloat = 2, crop: CGRect = CGRect(x: 0, y: 0, width: 240, height: 220), shadow: Float = 1, bones: Bool = false, tweak: ((inout Pose) -> Void)? = nil) -> CGImage? {
        let w = Int(crop.width * scale), h = Int(crop.height * scale)
        guard let c = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        let a = Animator(); a.heading = heading
        if act == .walk { a.gait = 1.6 } else if act == .run { a.gait = 2.6 }
        a.play(act); a.seek(t)
        c.scaleBy(x: scale, y: scale); c.translateBy(x: -crop.minX, y: -crop.minY)
        if s.animal == .picture {
            guard let g = Sticker.image(s) else { return nil }
            let pose = StickerPose(a)
            c.setFillColor(NSColor(white: 0, alpha: 0.13).cgColor)
            c.fillEllipse(in: pose.shadow)
            c.translateBy(x: pose.position.x, y: pose.position.y)
            c.concatenate(pose.transform)
            c.draw(g, in: CGRect(x: -39, y: -78 * pose.anchor, width: 78, height: 78))
            return c.makeImage()
        }
        var p = a.pose; tweak?(&p)
        let f = buildRig(p, style: s, heading: heading + a.spin, eyes: a.eyes, spinner: act == .loading ? frac(t) : -1, time: t, shadow: shadow, wind: a.wind)
        guard let image = Renderer.shared.image(f, crop: crop, scale: scale) else { return nil }
        if !bones && !Effects.active(a) { return image }
        c.draw(image, in: crop)
        Effects.draw(c, a, f, s, bones: bones)
        return c.makeImage()
    }

}

enum Sticker {
    private static var cache: [String: CGImage] = [:]
    static func image(_ s: Style) -> CGImage? {
        let key = "\(s.emoji)|\(s.imageFile ?? "")|\(s.outline)|\(s.outlineWidth)"
        if let i = cache[key] { return i }
        let N = 360, c = { CGContext(data: nil, width: N, height: N, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)! }
        let base = c()
        base.interpolationQuality = .high
        do {
            let previous = NSGraphicsContext.current
            NSGraphicsContext.current = NSGraphicsContext(cgContext: base, flipped: false)
            let a = NSAttributedString(string: s.emoji.isEmpty ? "🐾" : s.emoji, attributes: [.font: NSFont.systemFont(ofSize: 230)]), z = a.size()
            a.draw(at: CGPoint(x: 180 - z.width / 2, y: 180 - z.height / 2))
            NSGraphicsContext.current = previous
        }
        guard let art = base.makeImage() else { return nil }
        let mask = c(); mask.draw(art, in: CGRect(x: 0, y: 0, width: N, height: N)); mask.setBlendMode(.sourceIn); mask.setFillColor(NSColor(hex: s.outline).cgColor); mask.fill(CGRect(x: 0, y: 0, width: N, height: N))
        let out = c()
        if let m = mask.makeImage() { for i in 0..<32 { let g = CGFloat(i) / 32 * 2 * .pi, r = 10 * CGFloat(s.outlineWidth); out.draw(m, in: CGRect(x: cos(g) * r, y: sin(g) * r, width: CGFloat(N), height: CGFloat(N))) } }
        out.draw(art, in: CGRect(x: 0, y: 0, width: N, height: N))
        let r = out.makeImage(); if cache.count > 30 { cache.removeAll() }; cache[key] = r; return r
    }
}

struct StickerPose {
    let anchor: CGFloat
    let position: CGPoint
    let shadow: CGRect
    let transform: CGAffineTransform

    init(_ a: Animator) {
        let t = CGFloat(a.t), T = CGFloat(a.time), w = CGFloat(a.phase) * 2 * .pi
        let left: CGFloat = cos(a.heading) <= 0 ? 1 : -1
        var x: CGFloat = 0, y: CGFloat = 0, rot: CGFloat = 0, sx: CGFloat = 1, sy: CGFloat = 1
        switch a.act {
        case .walk, .drag: y = abs(sin(w)) * 9; rot = sin(w) * 0.12; sy = 1 + sin(w * 2) * 0.05; sx = 2 - sy
        case .run: y = abs(sin(w)) * 16; rot = left * 0.2 + sin(w) * 0.08; sy = 1 + abs(sin(w)) * 0.1; sx = 2 - sy
        case .leftPaw, .rightPaw, .bothPaws: let k = t < 0.07 ? t / 0.07 : max(0, 1 - (t - 0.07) / 0.3); sy = 1 - 0.25 * k; sx = 1 + 0.2 * k; rot = left * 0.18 * k
        case .fall: rot = t < 0.8 ? t / 0.8 * 4 * .pi : .pi * 0.5 * left * min(1, max(0, (2.6 - t) * 3)); y = t < 0.8 ? 8 : 0
        case .purr: rot = sin(T * 12) * 0.12; x = sin(T * 40) * 0.8
        case .roll: rot = CGFloat(a.rollAngle) * left
        case .sleep: let k = min(1, t * 2); sy = 1 - 0.28 * k + sin(T * 1.6) * 0.03; sx = 1 + 0.14 * k
        case .meow: sy = 1 + sin(min(1, t) * .pi) * 0.14; sx = 2 - sy
        case .stretch, .wake: sx = 1 + sin(min(1, t) * .pi) * 0.22; sy = 2 - sx
        case .loading: rot = sin(T * 3) * 0.15
        default: sy = 1 + sin(T * 2.4) * 0.025; sx = 2 - sy
        }
        let spin = a.act == .roll || a.act == .fall
        anchor = spin ? 0.5 : 0.2
        position = CGPoint(x: 120 + x, y: 58 + y + (spin ? 78 * 0.42 : 0))
        shadow = CGRect(x: 122 - 28 * sx, y: 50, width: 60 * sx, height: 16)
        transform = CGAffineTransform(rotationAngle: rot).scaledBy(x: sx, y: sy)
    }
}
