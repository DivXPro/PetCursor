import UniformTypeIdentifiers
import AppKit
import PetMotion

final class Playground: NSView {
    private static let actions: [(title: String, clip: String, still: Double)] = [
        (localized("移动", "Move"),"walk",0.3), (localized("左键", "Left"),"pawLeft",0.27), (localized("右键", "Right"),"pawRight",0.27),
        (localized("中键", "Middle"),"pawBoth",0.27), (localized("拖毛线球", "Yarn"),"stretch",0.2), (localized("加载", "Loading"),"loading",0),
        (localized("滚动", "Scroll"),"roll",0.86), (localized("喵叫", "Meow"),"meow",0.4), (localized("轻摇", "Shake"),"purr360",0.18),
        (localized("用力摇", "Spin"),"spinFall",0.74), (localized("休息", "Rest"),"sleep",0.4)
    ]
    var coat = Coat.black { didSet { buttons.forEach { $0.needsDisplay = true }; needsDisplay = true } }
    var audible: Bool {
        get { PetSound.shared.enabled }
        set { PetSound.shared.enabled = newValue }
    }
    private var buttons: [PreviewButton] = []
    private var action: String?
    private var start = 0.0
    private var demo = false
    private var featured: PreviewSprite?
    private var yarn = CGPoint(x: 0.74, y: 0.66)
    private var dragging = false
    private var dragged = false
    private var lastDrag = 0.0
    private var lastTick = 0.0
    private var velocity = CGPoint.zero
    private var rotation = 0.0
    private var lastTurn = 0.0
    private var turns = 0
    private var previousDX = 0.0
    private var tracking: NSTrackingArea?
    private let file = PreviewButton("meow.txt") {}
    private let editor = NSPopover()
    private var documentName = "meow.txt"
    private var lastScroll = -Double.infinity

    override var isFlipped: Bool { true }
    private var stage: CGRect { CGRect(x: 0, y: 0, width: bounds.width, height: bounds.height - 125) }
    private var center: CGPoint { CGPoint(x: stage.midX, y: stage.midY + 43) }
    private var ball: CGPoint { CGPoint(x: yarn.x * stage.width, y: yarn.y * stage.height) }
    private var yarnRect: CGRect { CGRect(x: ball.x - 25, y: ball.y - 25, width: 50, height: 50) }

    init() {
        super.init(frame: .zero)
        for item in Self.actions {
            let button = PreviewButton(item.title) { [weak self] in self?.trigger(item.clip, inCenter: true) }
            button.render = { [weak self] button in self?.drawAction(item, button: button) }
            buttons.append(button)
            addSubview(button)
        }
        file.render = { [weak self] button in
            if button.hover { PreviewStyle.pill(button.bounds.insetBy(dx: 8, dy: 0), .white.withAlphaComponent(0.35)) }
            let icon = NSWorkspace.shared.icon(for: .plainText)
            icon.draw(in: CGRect(x: button.bounds.midX - 32, y: 3, width: 64, height: 64))
            PreviewStyle.label(self?.documentName ?? "", x: button.bounds.midX, y: 79, size: 12, bold: false, color: .black)
        }
        file.onPress = { [weak self] in self?.openNote() }
        let menu = NSMenu()
        for (title, selector) in [(localized("打开", "Open"),#selector(openNote)),(localized("重命名", "Rename"),#selector(rename)),(localized("显示简介", "Get Info"),#selector(info))] {
            menu.addItem(withTitle: title, action: selector, keyEquivalent: "").target = self
        }
        file.menu = menu
        addSubview(file)
        let text = NSTextView(frame: CGRect(x: 0, y: 0, width: 300, height: 144))
        text.font = NSFont.monospacedSystemFont(ofSize: 14, weight: .regular)
        text.textContainerInset = NSSize(width: 14, height: 14)
        text.string = localized("喵～\n\n在这里输入或选中文字，观察光标的变化。", "Type or select text here to see the cursor change.")
        text.isRichText = false
        let content = NSViewController()
        content.view = text
        editor.contentViewController = content
        editor.contentSize = text.bounds.size
        editor.behavior = .transient
    }

    required init?(coder: NSCoder) { nil }

    @objc private func openNote() {
        editor.show(relativeTo: file.bounds, of: file, preferredEdge: .minX)
        editor.contentViewController?.view.window?.makeFirstResponder(editor.contentViewController?.view)
    }

    @objc private func rename() {
        let alert = NSAlert()
        alert.messageText = localized("重命名预览文件", "Rename Preview File")
        let input = NSTextField(string: documentName)
        input.frame.size = NSSize(width: 220, height: 24)
        alert.accessoryView = input
        alert.addButton(withTitle: localized("完成", "Done"))
        alert.addButton(withTitle: localized("取消", "Cancel"))
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        let name = input.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        if !name.isEmpty {
            documentName = String(name.prefix(12))
            file.setAccessibilityLabel(documentName)
            file.needsDisplay = true
        }
    }

    @objc private func info() {
        let alert = NSAlert()
        alert.messageText = documentName
        alert.informativeText = localized("预览用纯文本。内容保留到 PetCursor 退出。", "This text is kept until you quit PetCursor.")
        alert.runModal()
    }

    override func layout() {
        super.layout()
        let width = (bounds.width - 36) / CGFloat(buttons.count)
        for (i, button) in buttons.enumerated() {
            button.frame = CGRect(x: 18 + CGFloat(i) * width, y: stage.height, width: width, height: 118)
        }
        file.frame = CGRect(x: bounds.width - 108, y: 4, width: 100, height: 94)
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        let area = NSTrackingArea(rect: .zero, options: [.activeInKeyWindow,.mouseMoved,.inVisibleRect],
                                  owner: self, userInfo: nil)
        tracking = area
        addTrackingArea(area)
    }

    override func resetCursorRects() {
        addCursorRect(bounds, cursor: .arrow)
        addCursorRect(yarnRect, cursor: .openHand)
    }

    func reset() {
        demo = false
        dragging = false
        velocity = .zero
        action = nil
        turns = 0
        featured = nil
        PetSound.shared.stop()
        buttons.forEach { $0.selected = false }
        needsDisplay = true
    }

    private func playSound(_ name: String) { PetSound.shared.play(name) }

    func meow() { playSound("meow1") }

    func trigger(_ clip: String, inCenter: Bool) {
        if clip == "loading" && action == clip { reset(); return }
        start = PreviewStyle.now()
        demo = inCenter
        action = clip
        highlight(clip)
        switch clip {
        case "meow": meow()
        case "pawLeft","pawRight","pawBoth": playSound("pat")
        case "spinFall": playSound("fall")
        case "purr360": playSound("purr")
        case "roll": playSound("roll")
        default: break
        }
        needsDisplay = true
    }

    private func highlight(_ clip: String) {
        let name = ["run":"walk", "lieDown":"sleep", "sit":"sleep"][clip] ?? clip
        for (button, action) in zip(buttons, Self.actions) { button.selected = action.clip == name }
    }

    override func mouseDown(with event: NSEvent) {
        let p = convert(event.locationInWindow, from: nil)
        dragging = yarnRect.contains(p)
        if dragging {
            NSCursor.closedHand.set()
            velocity = .zero
            dragged = false
            lastDrag = event.timestamp
        }
        trigger(dragging ? "stretch" : "pawLeft", inCenter: false)
    }
    override func rightMouseDown(with event: NSEvent) { trigger("pawRight", inCenter: false) }
    override func otherMouseDown(with event: NSEvent) { trigger("pawBoth", inCenter: false) }

    override func mouseDragged(with event: NSEvent) {
        NSCursor.closedHand.set()
        guard dragging else { return }
        let p = convert(event.locationInWindow, from: nil)
        let dt = max(0.008, event.timestamp - lastDrag)
        velocity.x = min(1450, max(-1450, (p.x - ball.x)/dt))
        velocity.y = min(1450, max(-1450, (p.y - ball.y)/dt))
        dragged = true
        lastDrag = event.timestamp
        moveBall(to: p)
    }

    override func mouseUp(with event: NSEvent) {
        if dragging {
            dragging = false
            if dragged {
                if event.timestamp - lastDrag > 0.09 { velocity = .zero }
                action = nil
                playSound("drop")
            } else {
                velocity = CGPoint(x: ball.x > stage.midX ? -570 : 570, y: -240)
                trigger("pawLeft", inCenter: false)
            }
        }
        window?.invalidateCursorRects(for: self)
    }

    private func moveBall(to point: CGPoint) {
        let x = min(stage.width - 57, max(26, point.x))
        let y = min(stage.height - 34, max(26, point.y))
        if x != point.x { velocity.x *= -0.63 }
        if y != point.y { velocity.y *= -0.63 }
        rotation += (x - ball.x) / 20
        yarn = CGPoint(x: x / stage.width, y: y / stage.height)
        needsDisplay = true
    }

    private func advanceBall(_ time: Double) {
        defer { lastTick = time }
        guard !dragging, velocity != .zero else { return }
        let dt = min(0.04, max(0, time - lastTick))
        moveBall(to: CGPoint(x: ball.x + velocity.x*dt, y: ball.y + velocity.y*dt))
        velocity.x *= exp(-3.8*dt)
        velocity.y *= exp(-3.8*dt)
        if hypot(velocity.x, velocity.y) < 5 {
            velocity = .zero
            window?.invalidateCursorRects(for: self)
        }
    }

    override func scrollWheel(with event: NSEvent) {
        let now = PreviewStyle.now()
        guard now - lastScroll > 0.48 else { return }
        lastScroll = now
        trigger("roll", inCenter: false)
    }

    override func mouseMoved(with event: NSEvent) {
        let p = convert(event.locationInWindow, from: nil)
        guard stage.contains(p), !file.frame.contains(p) else { return }
        if demo && action != "loading" { reset() }
        guard abs(event.deltaX) > 2 else { return }
        let time = event.timestamp
        defer { previousDX = event.deltaX }
        guard previousDX * event.deltaX < 0 else { return }
        turns = time - lastTurn < 0.3 ? turns + 1 : 1
        lastTurn = time
        if turns >= 4 {
            trigger(abs(event.deltaX) > 18 || turns >= 7 ? "spinFall" : "purr360", inCenter: false)
            if action == "spinFall" { turns = 0 }
        }
    }

    func advance(time: Double, enabled: Bool) {
        advanceBall(time)
        for button in buttons where button.hover { button.needsDisplay = true }
        if let name = action, let clip = PreviewClip.byName[name],
           !dragging, name != "loading", time - start > max(demo ? 1.25 : 0, clip.duration) {
            action = nil
            demo = false
            highlight("idle")
        }
        let inWindow = window.map { $0.isKeyWindow && $0.contentView?.bounds.contains($0.mouseLocationOutsideOfEventStream) == true } ?? false
        let showSample = demo || (!enabled && action != nil) || (!inWindow && enabled)
        let name = action ?? "sleep"
        let clip = PreviewClip.byName[name]!
        let next = showSample ? PreviewSprite(coat: coat, clip: name, direction: 7, index: clip.frame(at: time - start)) : nil
        if featured != next {
            featured = next
            needsDisplay = true
        }
        if !inWindow && action == nil { highlight(enabled ? "sleep" : "idle") }
    }

    func follower(_ motion: PetMotion, time: Double, interactive: Bool) -> SpriteFrame? {
        if interactive && demo { return nil }
        let frame = SpriteFrame(motion)
        let name = frame.sheet.components(separatedBy: "-")[0]
        let direction = (Int((motion.heading * 4 / .pi).rounded()) + 8) % 8
        if interactive, let action, let clip = PreviewClip.byName[action] {
            return SpriteFrame(PreviewSprite(coat: coat, clip: action, direction: direction, index: clip.frame(at: time - start)))
        }
        if interactive { highlight(name) }
        return frame
    }

    private func drawAction(_ item: (title: String, clip: String, still: Double), button: PreviewButton) {
        let b = button.bounds
        let size = min(1, b.width / 102)
        if button.selected || button.hover {
            (button.selected ? PreviewStyle.gold : NSColor.black.withAlphaComponent(0.075)).setFill()
            NSBezierPath(ovalIn: CGRect(x: b.midX - 39*size, y: 67, width: 78*size, height: 26)).fill()
        }
        let clip = PreviewClip.byName[item.clip]!
        let index = button.hover ? clip.frame(at: PreviewStyle.now()) : Int(item.still * Double(clip.count))
        let direction = item.clip == "pawBoth" ? 0 : 7
        PreviewSprite(coat: coat, clip: item.clip, direction: direction, index: index)
            .draw(at: CGPoint(x: b.midX, y: 80), scale: 0.83*size, bones: false, in: NSGraphicsContext.current!.cgContext)
        PreviewStyle.label(item.title, x: b.midX, y: 103, size: b.width < 80 ? 12 : 14,
                           bold: button.selected, color: button.selected ? .black : PreviewStyle.muted)
    }

    override func draw(_ dirtyRect: NSRect) {
        if let featured {
            var point = center
            if featured.clip == "stretch" { point = CGPoint(x: ball.x + 32, y: ball.y - 14) }
            if featured.clip == "walk" { point.x += 65 - 105 * CGFloat(PreviewStyle.now() - start) }
            featured.draw(at: point, scale: 1, bones: false, in: NSGraphicsContext.current!.cgContext)
        }
        let ctx = NSGraphicsContext.current!.cgContext
        ctx.saveGState()
        ctx.translateBy(x: ball.x, y: ball.y)
        ctx.setLineCap(.round)
        for (color, width) in [(PreviewStyle.paper, 7.0), (PreviewStyle.gold, 2.2)] {
            ctx.setStrokeColor(color.cgColor)
            ctx.setLineWidth(width)
            ctx.move(to: CGPoint(x: -5, y: 15))
            ctx.addCurve(to: CGPoint(x: 29, y: 18), control1: CGPoint(x: 20,y: 34), control2: CGPoint(x: 15,y: 12))
            ctx.addQuadCurve(to: CGPoint(x: 51,y: 20), control: CGPoint(x: 44,y: 24))
            ctx.strokePath()
        }
        let circle = CGRect(x: -20, y: -20, width: 40, height: 40)
        ctx.setFillColor(PreviewStyle.paper.cgColor)
        ctx.fillEllipse(in: circle.insetBy(dx: -3,dy: -3))
        ctx.setFillColor(PreviewStyle.gold.cgColor)
        ctx.fillEllipse(in: circle)
        ctx.addEllipse(in: circle)
        ctx.clip()
        ctx.rotate(by: rotation)
        ctx.setLineWidth(1.5)
        ctx.setStrokeColor(NSColor(srgbRed: 0.71,green: 0.48,blue: 0.1,alpha: 1).cgColor)
        for _ in 0..<3 {
            for i in 0..<5 {
                let y = CGFloat(i)*4 - 19
                ctx.move(to: CGPoint(x: -22,y: y+9))
                ctx.addQuadCurve(to: CGPoint(x: 12,y: y), control: CGPoint(x: -10,y: y-4))
                ctx.strokePath()
            }
            ctx.rotate(by: 2 * .pi / 3)
        }
        ctx.restoreGState()
    }
}
