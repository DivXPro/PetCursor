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
    private let dotColor = NSColorWell(frame: .zero)
    private let dotSize = NSSlider(value: Double(DotStyle.current.diameter), minValue: 4, maxValue: 24,
                                   target: nil, action: nil)
    private let resetDot = PreviewButton(localized("重置", "Reset")) {}
    private let coats = NSPopUpButton()
    private let sound = PreviewButton(localized("宠物音效", "Pet Sounds")) {}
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
        for (index, name) in [localized("互动区", "Play"),localized("精灵图", "Sheet")].enumerated() {
            let tab = PreviewButton(name) { [weak self] in self?.selectPage(index) }
            tab.baseColor = .clear
            tab.activeColor = PreviewStyle.paper
            tabs.append(tab)
            addSubview(tab)
        }
        dotColor.colorWellStyle = .minimal
        dotColor.color = DotStyle.current.color()
        dotColor.toolTip = localized("圆点颜色", "Dot color")
        dotSize.toolTip = localized("圆点直径", "Dot diameter")
        dotSize.isContinuous = true
        for control in [dotColor as NSControl, dotSize] {
            control.setAccessibilityLabel(control.toolTip)
            control.target = self
            control.action = #selector(changeDot)
            addSubview(control)
        }
        resetDot.toolTip = localized("重置圆点颜色和大小", "Reset dot color and size")
        resetDot.onPress = { [weak self] in
            guard let self else { return }
            dotColor.color = .black
            dotSize.doubleValue = 10
            changeDot()
        }
        addSubview(resetDot)
        coats.addItems(withTitles: Coat.allCases.map(\.title))
        coats.target = self
        coats.action = #selector(choosePet)
        addSubview(coats)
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
        selectCoat(Coat.chosen)
    }

    required init?(coder: NSCoder) { nil }

    @objc private func changeDot() {
        DotStyle.apply(dotColor.color, diameter: Int(dotSize.doubleValue.rounded()))
        needsDisplay = true
    }

    func syncSound() {
        sound.symbol = play.audible ? "speaker.wave.2.fill" : "speaker.slash.fill"
        sound.toolTip = play.audible ? localized("关闭宠物音效", "Mute Pet Sounds") : localized("打开宠物音效", "Enable Pet Sounds")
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

    @objc private func choosePet() { selectCoat(Coat.allCases[coats.indexOfSelectedItem]) }

    func selectCoat(_ coat: Coat) {
        Coat.chosen = coat
        play.coat = coat
        sheet.coat = coat
        coats.selectItem(at: coat.id)
    }

    override func layout() {
        super.layout()
        let w = bounds.width
        play.frame = CGRect(x: 0, y: 72, width: w, height: bounds.height - 72)
        scroll.frame = play.frame
        sheet.resize(width: scroll.contentSize.width, height: scroll.contentSize.height)
        let start = dotStart
        dotColor.frame = CGRect(x: start + 42, y: 21, width: 30, height: 30)
        dotSize.frame = CGRect(x: start + 82, y: 24, width: 110, height: 24)
        resetDot.frame = CGRect(x: start + 236, y: 20, width: 60, height: 32)
        toggle.frame = CGRect(x: w - 123, y: 24, width: 112, height: 26)
        coats.frame = CGRect(x: w - 251, y: 22, width: 125, height: 28)
        sound.frame = CGRect(x: w - 295, y: 16, width: 40, height: 40)
        for i in tabs.indices {
            tabs[i].frame = CGRect(x: w - 478 + CGFloat(i) * 83, y: 15, width: 80, height: 42)
        }
    }

    private var dotStart: CGFloat { bounds.width >= 970 ? 195 : 16 }

    override func draw(_ dirtyRect: NSRect) {
        PreviewStyle.background.setFill()
        dirtyRect.fill()
        if bounds.width >= 970 {
            if let url = Bundle.petResources.url(forResource: "Cat", withExtension: "png", subdirectory: "Sprites") {
                NSImage(contentsOf: url)?.draw(in: CGRect(x: 20, y: 15, width: 41, height: 41))
            }
            PreviewStyle.label("PetCursor", x: 118, y: 35, size: 21, bold: true, color: .black)
        }
        PreviewStyle.label(localized("圆点", "Dot"), x: dotStart + 18, y: 36, size: 14, bold: true, color: PreviewStyle.ink)
        if let context = NSGraphicsContext.current?.cgContext {
            CursorFrame(point: CGPoint(x: dotStart + 214, y: 36), shape: .dot).draw(in: context)
        }
    }

    func refresh(time: Double, enabled: Bool) {
        guard let window, window.isVisible, !window.isMiniaturized, window.occlusionState.contains(.visible) else { return }
        if play.isHidden { sheet.advance(time: time) }
        else { play.advance(time: time, enabled: enabled) }
    }

    func sprite(_ motion: Animator, time: Double) -> SpriteFrame? {
        guard let window, window.isVisible, window.isKeyWindow, !window.isMiniaturized,
              bounds.contains(convert(window.mouseLocationOutsideOfEventStream, from: nil))
        else { return SpriteFrame(motion) }
        return play.follower(motion, time: time, interactive: !play.isHidden)
    }
}
