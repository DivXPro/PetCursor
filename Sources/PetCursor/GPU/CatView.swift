import AppKit
import QuartzCore

private final class FXLayer: CALayer {
    var paint: ((CGContext) -> Void)?
    override func draw(in c: CGContext) { c.scaleBy(x: bounds.width / CGFloat(canvasW), y: bounds.height / CGFloat(canvasH)); paint?(c) }
}

final class CatView: NSView {
    private let metal = CAMetalLayer(), sticker = CALayer(), stickerShadow = CAShapeLayer(), fx = FXLayer()
    private(set) var contact: V2?
    private var fxShown = false

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        metal.device = MTLCreateSystemDefaultDevice(); metal.pixelFormat = .bgra8Unorm; metal.isOpaque = false; metal.framebufferOnly = true
        metal.maximumDrawableCount = 3; metal.allowsNextDrawableTimeout = true
        metal.colorspace = CGColorSpace(name: CGColorSpace.sRGB)
        stickerShadow.fillColor = NSColor(white: 0, alpha: 0.13).cgColor
        for l in [metal, stickerShadow, sticker, fx] as [CALayer] { l.actions = ["contents": NSNull(), "bounds": NSNull(), "position": NSNull(), "transform": NSNull(), "hidden": NSNull(), "path": NSNull()]; layer!.addSublayer(l) }
    }
    required init?(coder: NSCoder) { fatalError() }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    private func arrange() {
        let k = window?.backingScaleFactor ?? 2, size = CGSize(width: bounds.width * k, height: bounds.height * k)
        guard metal.frame != bounds || metal.drawableSize != size else { return }
        metal.frame = bounds; metal.contentsScale = k; metal.drawableSize = size
        fx.frame = bounds; fx.contentsScale = k
    }

    func render(_ a: Animator, _ s: Style, bones: Bool = false) {
        guard bounds.width > 4 else { return }
        CATransaction.begin(); CATransaction.setDisableActions(true); defer { CATransaction.commit() }
        arrange()
        let f = buildRig(a.pose, style: s, heading: a.heading + a.spin, eyes: a.eyes, spinner: a.act == .loading ? frac(a.time * 1.1) : -1, time: a.time, wind: a.wind)
        let pic = s.animal == .picture
        contact = pic ? nil : f.contact(a.act)
        metal.isHidden = pic; sticker.isHidden = !pic; stickerShadow.isHidden = !pic
        if pic { drawSticker(a, s) } else { Renderer.shared.draw(f, in: metal) }
        let want = Effects.active(a) || (bones && !pic)
        if want { fx.paint = { Effects.draw($0, a, f, s, bones: bones && !pic) }; fx.setNeedsDisplay(); fx.displayIfNeeded() }
        else if fxShown { fx.paint = nil; fx.setNeedsDisplay(); fx.displayIfNeeded() }
        fxShown = want
    }

    private func drawSticker(_ a: Animator, _ s: Style) {
        let u = bounds.width / CGFloat(canvasW)
        let img = Sticker.image(s)
        if sticker.contents as AnyObject? !== img { sticker.contents = img }
        let pose = StickerPose(a)
        stickerShadow.path = CGPath(ellipseIn: pose.shadow.applying(CGAffineTransform(scaleX: u, y: u)), transform: nil)
        sticker.bounds = CGRect(x: 0, y: 0, width: 78*u, height: 78*u)
        sticker.anchorPoint = CGPoint(x: 0.5, y: pose.anchor)
        sticker.position = CGPoint(x: pose.position.x * u, y: pose.position.y * u)
        sticker.setAffineTransform(pose.transform)
    }
}
