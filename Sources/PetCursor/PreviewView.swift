import AppKit
import PetMotion

enum PreviewStyle {
    static let background = NSColor(white: 0.918, alpha: 1)
    static let paper = NSColor(srgbRed: 0.974, green: 0.974, blue: 0.955, alpha: 1)
    static let gold = NSColor(srgbRed: 0.92, green: 0.72, blue: 0.27, alpha: 1)
    static let ink = NSColor(white: 0.08, alpha: 1)
    static let muted = NSColor(white: 0.34, alpha: 1)
    static let now = { ProcessInfo.processInfo.systemUptime }

    static func label(_ value: String, x: CGFloat, y: CGFloat, size: CGFloat, bold: Bool, color: NSColor) {
        let attributes: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: size, weight: bold ? .bold : .medium),
                                                         .foregroundColor: color]
        let string = value as NSString
        let extent = string.size(withAttributes: attributes)
        string.draw(at: CGPoint(x: x - extent.width / 2, y: y - extent.height / 2), withAttributes: attributes)
    }

    static func pill(_ rect: CGRect, _ color: NSColor) {
        color.setFill()
        NSBezierPath(roundedRect: rect, xRadius: rect.height / 2, yRadius: rect.height / 2).fill()
    }
}

final class PreviewButton: NSButton {
    var selected = false { didSet { if selected != oldValue { needsDisplay = true } } }
    var hover = false { didSet { needsDisplay = true } }
    var render: ((PreviewButton) -> Void)?
    var onPress: (() -> Void)?
    var baseColor: NSColor = PreviewStyle.paper
    var activeColor: NSColor = PreviewStyle.gold
    var symbol: String? { didSet { needsDisplay = true } }
    private var tracking: NSTrackingArea?
    override var isFlipped: Bool { true }

    init(_ text: String, action: @escaping () -> Void) {
        super.init(frame: .zero)
        title = text
        setAccessibilityLabel(text)
        isBordered = false
        target = self
        self.action = #selector(invoke)
        onPress = action
    }

    required init?(coder: NSCoder) { nil }

    @objc private func invoke() { onPress?() }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        let area = NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited,.activeInKeyWindow,.inVisibleRect],
                                  owner: self, userInfo: nil)
        tracking = area
        addTrackingArea(area)
    }

    override func mouseEntered(with event: NSEvent) { hover = true }
    override func mouseExited(with event: NSEvent) { hover = false }
    override func resetCursorRects() { addCursorRect(bounds, cursor: .pointingHand) }

    override func draw(_ dirtyRect: NSRect) {
        if let render { render(self); return }
        let color = selected ? activeColor : (hover ? .white : baseColor)
        PreviewStyle.pill(bounds, color)
        if let symbol, let icon = NSImage(systemSymbolName: symbol, accessibilityDescription: title) {
            let size = icon.size
            icon.draw(in: CGRect(x: bounds.midX - size.width/2, y: bounds.midY - size.height/2,
                                 width: size.width, height: size.height))
        } else {
            PreviewStyle.label(title, x: bounds.midX, y: bounds.midY, size: 14, bold: selected, color: PreviewStyle.ink)
        }
        if isHighlighted { PreviewStyle.pill(bounds, NSColor.black.withAlphaComponent(0.08)) }
    }
}

final class PreviewView: NSView {
    let play = Playground()
    let sheet = AnimationSheet()
    private let scroll = NSScrollView()
    private let toggle: NSButton
    private var tabs: [PreviewButton] = []
    private var coats: [PreviewButton] = []
    private let sound = PreviewButton("猫咪音效") {}
    override var isFlipped: Bool { true }
    override var isOpaque: Bool { true }

    init(toggle: NSButton) {
        self.toggle = toggle
        super.init(frame: NSRect(x: 0, y: 0, width: 1120, height: 680))
        appearance = NSAppearance(named: .aqua)
        addSubview(play)
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.documentView = sheet
        addSubview(scroll)
        for (index, name) in ["互动区","精灵图"].enumerated() {
            let tab = PreviewButton(name) { [weak self] in self?.selectPage(index) }
            tab.baseColor = .clear
            tab.activeColor = PreviewStyle.paper
            tabs.append(tab)
            addSubview(tab)
        }
        for (i, coat) in [Coat.black, .orange].enumerated() {
            let button = PreviewButton(i == 0 ? "黑猫" : "橘猫") { [weak self] in self?.selectCoat(coat) }
            button.render = { b in
                if b.selected || b.hover {
                    PreviewStyle.pill(b.bounds, b.selected ? PreviewStyle.gold : .white)
                    PreviewStyle.pill(b.bounds.insetBy(dx: 2, dy: 2), PreviewStyle.paper)
                }
                NSBezierPath(ovalIn: b.bounds.insetBy(dx: 2, dy: 2)).addClip()
                PreviewSprite(coat: coat, clip: "sit", direction: 0, index: 0)
                    .draw(at: CGPoint(x: b.bounds.midX, y: 57), scale: 0.61, bones: false, in: NSGraphicsContext.current!.cgContext)
            }
            coats.append(button)
            addSubview(button)
        }
        sound.baseColor = .clear
        sound.onPress = { [weak self] in
            guard let self else { return }
            play.audible.toggle()
            syncSound()
            if play.audible { play.meow() }
        }
        syncSound()
        addSubview(sound)
        addSubview(toggle)
        selectPage(0)
        selectCoat(.black)
    }

    required init?(coder: NSCoder) { nil }

    func syncSound() {
        sound.symbol = play.audible ? "speaker.wave.2.fill" : "speaker.slash.fill"
        sound.toolTip = play.audible ? "关闭猫咪音效" : "打开猫咪音效"
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        NotificationCenter.default.removeObserver(self, name: NSWindow.willCloseNotification, object: nil)
        if let window {
            NotificationCenter.default.addObserver(self, selector: #selector(endPreview),
                                                   name: NSWindow.willCloseNotification, object: window)
        }
    }

    @objc private func endPreview() {
        play.reset()
        sheet.resumeClock()
    }

    func selectPage(_ index: Int) {
        play.isHidden = index != 0
        scroll.isHidden = index == 0
        for (i, tab) in tabs.enumerated() { tab.selected = i == index }
        play.reset()
        sheet.resumeClock()
        window?.invalidateCursorRects(for: self)
    }

    func selectCoat(_ coat: Coat) {
        play.coat = coat
        sheet.coat = coat
        coats[0].selected = coat == .black
        coats[1].selected = coat == .orange
    }

    override func layout() {
        super.layout()
        let w = bounds.width
        play.frame = CGRect(x: 0, y: 72, width: w, height: bounds.height - 72)
        scroll.frame = play.frame
        sheet.resize(width: scroll.contentSize.width, height: scroll.contentSize.height)
        toggle.frame = CGRect(x: w - 123, y: 24, width: 112, height: 26)
        for (i, button) in coats.enumerated() {
            button.frame = CGRect(x: w - 234 + CGFloat(i) * 50, y: 13, width: 46, height: 46)
        }
        sound.frame = CGRect(x: w - 285, y: 16, width: 40, height: 40)
        for i in tabs.indices {
            tabs[i].frame = CGRect(x: w - 468 + CGFloat(i) * 83, y: 15, width: 80, height: 42)
        }
    }

    override func draw(_ dirtyRect: NSRect) {
        PreviewStyle.background.setFill()
        dirtyRect.fill()
        let face = NSBezierPath()
        face.move(to: CGPoint(x: 26, y: 27))
        for (x,y) in [(26,17),(36,26),(44,26),(52,17),(53,35),(50,42),(55,48),(46,46),(34,46),(27,40)] {
            face.line(to: CGPoint(x: x, y: y))
        }
        face.close()
        NSColor.black.setFill()
        face.fill()
        for x in [35,44] {
            let eye = NSBezierPath(ovalIn: CGRect(x: x-2, y: 33, width: 5, height: 5))
            PreviewStyle.gold.setStroke()
            eye.lineWidth = 1.4
            eye.stroke()
        }
        PreviewStyle.label("PetCursor", x: 118, y: 35, size: 21, bold: true, color: .black)
    }

    func refresh(time: Double, enabled: Bool) {
        guard let window, window.isVisible, !window.isMiniaturized, window.occlusionState.contains(.visible) else { return }
        if play.isHidden { sheet.advance(time: time) }
        else { play.advance(time: time, enabled: enabled) }
    }

    func sprite(_ motion: PetMotion, time: Double) -> SpriteFrame? {
        guard let window, window.isVisible, window.isKeyWindow, !window.isMiniaturized,
              bounds.contains(convert(window.mouseLocationOutsideOfEventStream, from: nil))
        else { return SpriteFrame(motion) }
        return play.follower(motion, time: time, interactive: !play.isHidden)
    }
}
