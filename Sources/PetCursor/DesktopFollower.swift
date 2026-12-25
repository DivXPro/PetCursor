import AppKit
import PetMotion

private final class OverlayPanel: NSPanel {
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }
}

private final class OverlayView: NSView {
    private var position = CGPoint.zero
    private var sprite: SpriteFrame?
    private var cursorFrame: CursorFrame?

    func update(_ frame: SpriteFrame?, at point: CGPoint, cursor: CursorFrame?) {
        guard cursor != cursorFrame || sprite != frame || position != point else { return }
        position = point
        sprite = frame
        cursorFrame = cursor
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let context = NSGraphicsContext.current?.cgContext, let window else { return }
        context.clear(bounds)
        context.saveGState()
        context.translateBy(x: -window.frame.minX, y: -window.frame.minY)
        cursorFrame?.draw(in: context)
        if let sprite { SpriteRenderer.draw(sprite, at: position, in: context) }
        context.restoreGState()
    }
}

final class DesktopFollower {
    var sprite: (PetMotion, Double) -> SpriteFrame? = { motion, _ in SpriteFrame(motion) }
    private let cursor = DesktopCursor()
    private let overlay = OverlayView()
    private let panel: OverlayPanel
    private var renderer = CursorRenderer()
    private var monitors: [Any] = []
    private var motion: PetMotion?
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
        panel.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.overlayWindow)))
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle, .stationary]
        panel.animationBehavior = .none
    }

    func start() {
        guard !enabled else { return }
        replacesCursor = cursor?.enable() == true
        enabled = true
        let buttons: NSEvent.EventTypeMask = [.leftMouseDown, .rightMouseDown, .otherMouseDown]
        if let global = NSEvent.addGlobalMonitorForEvents(matching: buttons, handler: { [weak self] _ in
            self?.mouseDown()
            PetSound.shared.play("pat")
        }) { monitors.append(global) }
        if let local = NSEvent.addLocalMonitorForEvents(matching: buttons, handler: { [weak self] event in
            self?.mouseDown()
            return event
        }) { monitors.append(local) }
    }

    private func mouseDown() {
        press = NSEvent.mouseLocation
        motion?.click(at: ProcessInfo.processInfo.systemUptime)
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
        motion = nil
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
        guard !NSApp.isHidden, let screen = NSScreen.screens.first(where: { $0.frame.contains(point) }) else {
            suspend()
            return
        }
        let dragging = isDragging(at: point)
        let frame = replacesCursor && cursor?.canReplace == true
            ? renderer.frame(at: point, time: time, dragging: dragging) : nil
        if frame == nil { cursor?.restore() }

        var next = motion ?? PetMotion(pointer: point, time: time, bounds: screen.visibleFrame)
        next.advance(pointer: point, time: time, bounds: screen.visibleFrame)
        motion = next
        display(next, sprite: sprite(next, time), at: point, cursorFrame: frame)
    }

    private func display(_ next: PetMotion, sprite: SpriteFrame?, at point: CGPoint, cursorFrame: CursorFrame?) {
        let cat = CGRect(x: next.position.x - SpriteRenderer.anchor.x, y: next.position.y - SpriteRenderer.anchor.y,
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
        overlay.update(sprite, at: next.position, cursor: cursorFrame)
        if !panel.isVisible { panel.orderFrontRegardless() }
        panel.displayIfNeeded()
        guard panel.isVisible, panel.isOnActiveSpace else {
            suspend()
            return
        }
        if cursorFrame != nil && cursor?.hide() != true {
            overlay.update(sprite, at: next.position, cursor: nil)
            panel.displayIfNeeded()
        }
    }
}
