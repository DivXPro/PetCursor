import AppKit

private final class OverlayPanel: NSPanel {
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }
}

private final class OverlayView: NSView {
    private let pet = CatView(frame: CGRect(origin: .zero, size: SpriteRenderer.size))
    private var cursorFrame: CursorFrame?
    private var lastDraw: (coat: Coat, action: Act, time: Float)?

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        addSubview(pet)
    }

    required init?(coder: NSCoder) { nil }

    func update(_ frame: SpriteFrame?, at point: CGPoint, target: CGPoint, cursor: CursorFrame?, live: Animator) {
        if cursor != cursorFrame { needsDisplay = true }
        cursorFrame = cursor
        pet.isHidden = frame == nil
        guard let frame, let window else { return }
        let anchor = SpriteRenderer.anchor
        defer {
            let pos = SpriteRenderer.position(point, target: target, contact: frame.isOverride ? nil : pet.contact, time: live.t)
            pet.setFrameOrigin(CGPoint(x: pos.x - window.frame.minX - anchor.x,
                                       y: pos.y - window.frame.minY - anchor.y))
        }
        let a = frame.isOverride ? frame.preview.animator(heading: live.heading) : live
        let coat = frame.preview.coat
        if !frame.isOverride, a.act == .sit || a.act == .sleep || a.act == .idle,
           a.t > 1, let previous = lastDraw, previous.coat == coat, previous.action == a.act,
           a.time >= previous.time, a.time - previous.time < 1.0 / 24 { return }
        pet.render(a, Style.builtins[coat.id])
        lastDraw = frame.isOverride ? nil : (coat, a.act, a.time)
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let context = NSGraphicsContext.current?.cgContext, let window else { return }
        context.clear(bounds)
        context.saveGState()
        context.translateBy(x: -window.frame.minX, y: -window.frame.minY)
        cursorFrame?.draw(in: context)

        context.restoreGState()
    }
}

final class DesktopFollower {
    var sprite: (Animator, Double) -> SpriteFrame? = { motion, _ in SpriteFrame(motion) }
    private let cursor = DesktopCursor()
    private let overlay = OverlayView()
    private let panel: OverlayPanel
    private var renderer = CursorRenderer()
    private var monitors: [Any] = []
    private var live = Follower()
    private var lastTick: Double?
    private var retriedFront = false
    private var clicks = MouseSample()
    private var press: CGPoint?
    private var dragging = false
    private(set) var enabled = false
    private(set) var replacesCursor = false

    init() {
        panel = OverlayPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                             backing: .buffered, defer: false)
        panel.contentView = overlay
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.hidesOnDeactivate = false
        // Display utilities can put full-screen filters above the usual overlay level.
        panel.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.maximumWindow)))
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle, .stationary]
        panel.animationBehavior = .none
    }

    func start() {
        guard !enabled else { return }
        replacesCursor = cursor?.enable() == true
        enabled = true
        if let global = NSEvent.addGlobalMonitorForEvents(matching: .scrollWheel, handler: { [weak self] event in
            self?.clicks.scroll += event.scrollingDeltaY
        }) { monitors.append(global) }
        if let local = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel, handler: { [weak self] event in
            self?.clicks.scroll += event.scrollingDeltaY
            return event
        }) { monitors.append(local) }
        let buttons: NSEvent.EventTypeMask = [.leftMouseDown, .rightMouseDown, .otherMouseDown]
        if let global = NSEvent.addGlobalMonitorForEvents(matching: buttons, handler: { [weak self] event in
            self?.mouseDown(event.buttonNumber)
            PetSound.shared.play("pat")
        }) { monitors.append(global) }
        if let local = NSEvent.addLocalMonitorForEvents(matching: buttons, handler: { [weak self] event in
            self?.mouseDown(event.buttonNumber)
            return event
        }) { monitors.append(local) }
    }

    private func mouseDown(_ button: Int) {
        switch button {
        case 0: clicks.leftClicks += 1
        case 1: clicks.rightClicks += 1
        default: clicks.otherClicks += 1
        }
        press = NSEvent.mouseLocation
    }

    func stop() {
        enabled = false
        replacesCursor = false
        monitors.forEach(NSEvent.removeMonitor)
        monitors.removeAll()
        press = nil
        dragging = false
        suspend()
        cursor?.disable()
    }

    func suspend() {
        cursor?.restore()
        if panel.isVisible { panel.orderOut(nil) }
        retriedFront = false
        lastTick = nil
        clicks = MouseSample()
        renderer.reset()
    }

    private func isDragging(at point: CGPoint) -> Bool {
        if NSEvent.pressedMouseButtons == 0 {
            dragging = false
            press = nil
            return false
        }
        guard let press else { return true }
        if hypot(point.x - press.x, point.y - press.y) > 3 { dragging = true }
        return dragging
    }

    func tick(at time: Double) {
        guard enabled else { return }
        let point = NSEvent.mouseLocation
        guard !NSApp.isHidden, NSScreen.screens.contains(where: { $0.frame.contains(point) }) else {
            suspend()
            return
        }
        let dragging = isDragging(at: point)
        let frame = replacesCursor && cursor?.canReplace == true
            ? renderer.frame(at: point, time: time, dragging: dragging) : nil
        if frame == nil { cursor?.restore() }

        if lastTick == nil {
            live = Follower()
            live.size = 2.0 / 3
            live.jump(to: CGPoint(x: point.x + 16, y: point.y + 8))
        }
        clicks.p = point
        let buttons = NSEvent.pressedMouseButtons
        clicks.left = buttons & 1 != 0
        clicks.right = buttons & 2 != 0
        clicks.other = buttons & 4 != 0
        live.step(min(0.05, max(0.001, time - (lastTick ?? time - 1.0 / 60))), clicks)
        switch live.cue {
        case .fall: PetSound.shared.play("fall")
        case .purr: PetSound.shared.play("purr")
        case .roll: PetSound.shared.play("roll")
        default: break
        }
        clicks = MouseSample()
        lastTick = time
        display(sprite: sprite(live.anim, time), at: point, cursorFrame: frame)
    }

    private func display(sprite: SpriteFrame?, at point: CGPoint, cursorFrame: CursorFrame?) {
        let cat = CGRect(x: live.pos.x - SpriteRenderer.anchor.x, y: live.pos.y - SpriteRenderer.anchor.y,
                         width: SpriteRenderer.size.width, height: SpriteRenderer.size.height)
        let base = CGRect(x: point.x.rounded() - 176, y: point.y.rounded() - 144, width: 352, height: 288)
        let frame = base.union(cat).integral
        if frame.size != panel.frame.size {
            panel.setFrame(frame, display: false)
            overlay.needsDisplay = true
        } else if frame.origin != panel.frame.origin {
            panel.setFrameOrigin(frame.origin)
            overlay.needsDisplay = true
        }
        if !panel.isVisible {
            panel.orderFrontRegardless()
            retriedFront = true
        }
        guard panel.isVisible, panel.isOnActiveSpace else {
            suspend()
            return
        }
        // An ordered window can still be fully covered. Keep the system pointer
        // available until AppKit confirms visibility, and retry ordering only once
        // per occlusion so we don't compete with another app on every frame.
        let visible = panel.occlusionState.contains(.visible)
        if visible {
            retriedFront = false
        } else {
            cursor?.restore()
            if !retriedFront {
                retriedFront = true
                panel.orderFrontRegardless()
            }
        }
        let replacement = visible ? cursorFrame : nil
        overlay.update(sprite, at: live.pos, target: point, cursor: replacement, live: live.anim)
        panel.displayIfNeeded()
        if replacement != nil && cursor?.hide() != true {
            overlay.update(sprite, at: live.pos, target: point, cursor: nil, live: live.anim)
            panel.displayIfNeeded()
        }
    }
}
