import AppKit
import PetMotion

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var window: NSWindow?
    private let statusMenu = NSMenu(title: "PetCursor")
    private var pendingMenu: Timer?
    private let pets = NSMenu()
    private let updates = Updates()
    private let soundItem = NSMenuItem(title: localized("宠物音效", "Pet Sounds"), action: #selector(toggleSound), keyEquivalent: "")
    private let loginItem = LoginItem()
    private var preview: PreviewView?
    private lazy var desktop = DesktopFollower()
    private var timer: Timer?
    private var suspended = Set<Notification.Name>()
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private lazy var toggle = NSButton(checkboxWithTitle: localized("宠物效果", "Pet Effects"), target: self, action: #selector(toggleEffects))
    private let effectItem = NSMenuItem(title: "", action: #selector(toggleEffects), keyEquivalent: "")

    func applicationDidFinishLaunching(_ notification: Notification) {
        configureMenu()
        configureStatusItem()
        let center = NSWorkspace.shared.notificationCenter
        for (pause, resume) in Self.suspensions {
            center.addObserver(self, selector: #selector(workspaceChanged(_:)), name: pause, object: nil)
            center.addObserver(self, selector: #selector(workspaceChanged(_:)), name: resume, object: nil)
        }
        desktop.start()
        syncEffectControls()
        let t = Timer(timeInterval: 1.0/60.0, repeats: true) { [weak self] _ in self?.tick() }
        timer = t; RunLoop.main.add(t, forMode: .common)
    }

    private func makePreview() -> NSWindow {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1120, height: 680),
                          styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
        window.title = localized("PetCursor · 预览", "PetCursor · Preview")
        window.minSize = NSSize(width: 810, height: 555)
        window.isReleasedWhenClosed = false
        window.isRestorable = false
        window.center()
        window.acceptsMouseMovedEvents = true
        window.titlebarAppearsTransparent = true
        window.backgroundColor = PreviewStyle.background
        window.appearance = NSAppearance(named: .aqua)
        window.titleVisibility = .hidden
        let view = PreviewView(toggle: toggle)
        preview = view
        window.contentView = view
        desktop.sprite = { [weak view] motion, time in
            guard let view else { return SpriteFrame(motion) }
            return view.sprite(motion, time: time)
        }
        return window
    }

    private func configureStatusItem() {
        let button = statusItem.button
        if let url = Bundle.petResources.url(forResource: "Cat", withExtension: "png", subdirectory: "Sprites"),
           let icon = NSImage(contentsOf: url) {
            icon.size = NSSize(width: 21, height: 21)
            button?.image = icon
        }
        button?.setAccessibilityLabel("PetCursor")
        let menu = statusMenu
        menu.autoenablesItems = false
        menu.delegate = self
        effectItem.target = self
        menu.addItem(effectItem)
        let picker = menu.addItem(withTitle: localized("选择宠物", "Choose Pet"), action: nil, keyEquivalent: "")
        picker.submenu = pets
        for coat in Coat.allCases {
            let item = pets.addItem(withTitle: coat.title, action: #selector(choosePet(_:)), keyEquivalent: "")
            item.tag = coat.id
            item.state = coat == Coat.chosen ? .on : .off
            item.target = self
        }
        menu.addItem(withTitle: localized("打开预览", "Open Preview"), action: #selector(showPreview), keyEquivalent: "1").target = self
        menu.addItem(.separator())
        menu.addItem(loginItem.item)
        soundItem.target = self
        menu.addItem(soundItem)
        updates.attach(menu)
        menu.addItem(.separator())
        menu.addItem(withTitle: localized("退出 PetCursor", "Quit PetCursor"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q").target = NSApp
        button?.target = self
        button?.action = #selector(statusClick)
        button?.sendAction(on: [.leftMouseUp, .rightMouseUp])
    }

    @objc private func statusClick() {
        pendingMenu?.invalidate()
        guard let event = NSApp.currentEvent else { return }
        if event.type == .rightMouseUp || event.modifierFlags.contains(.control) {
            openStatusMenu()
        } else if event.clickCount >= 2 {
            showPreview()
        } else {
            pendingMenu = Timer.scheduledTimer(withTimeInterval: NSEvent.doubleClickInterval, repeats: false) {
                [weak self] _ in self?.openStatusMenu()
            }
        }
    }

    private func openStatusMenu() {
        guard let button = statusItem.button else { return }
        button.highlight(true)
        defer { button.highlight(false) }
        statusMenu.popUp(positioning: nil, at: NSPoint(x: 0, y: button.bounds.maxY + 4), in: button)
    }

    @objc private func choosePet(_ sender: NSMenuItem) {
        Coat.chosen = Coat.allCases[sender.tag]
        preview?.selectCoat(Coat.chosen)
        for item in pets.items { item.state = item == sender ? .on : .off }
    }

    @objc private func toggleSound() {
        PetSound.shared.enabled.toggle()
        preview?.syncSound()
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        for item in pets.items { item.state = item.tag == Coat.chosen.id ? .on : .off }
        loginItem.refresh()
        soundItem.state = PetSound.shared.enabled ? .on : .off
    }

    private func configureMenu() {
        let menu = NSMenu()
        let app = NSMenuItem()
        menu.addItem(app); let sub = NSMenu(); app.submenu = sub
        let preview = NSMenuItem(title: localized("打开预览", "Open Preview"), action: #selector(showPreview), keyEquivalent: "1")
        preview.target = self; sub.addItem(preview)
        sub.addItem(withTitle: localized("关闭预览", "Close Preview"), action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        sub.addItem(.separator())
        sub.addItem(NSMenuItem(title: localized("退出 PetCursor", "Quit PetCursor"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        let editMenu = NSMenu(title: localized("编辑", "Edit"))
        let edit = NSMenuItem(title: localized("编辑", "Edit"), action: nil, keyEquivalent: "")
        edit.submenu = editMenu; menu.addItem(edit)
        for (title, action, key) in [(localized("剪切", "Cut"), "cut:", "x"), (localized("复制", "Copy"), "copy:", "c"), (localized("粘贴", "Paste"), "paste:", "v"), (localized("全选", "Select All"), "selectAll:", "a")] {
            editMenu.addItem(NSMenuItem(title: title, action: NSSelectorFromString(action), keyEquivalent: key))
        }
        NSApp.mainMenu = menu
    }

    @objc private func showPreview() {
        let window = self.window ?? makePreview()
        self.window = window
        if window.isMiniaturized { window.deminiaturize(nil) }
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    @objc private func toggleEffects() {
        if desktop.enabled {
            desktop.stop()
        } else {
            desktop.start()
            tick()
        }
        syncEffectControls()
    }

    private func syncEffectControls() {
        let enabled = desktop.enabled
        toggle.state = enabled ? .on : .off
        effectItem.title = enabled ? localized("还原系统光标", "Restore System Cursor") : localized("开启宠物效果", "Enable Pet Effects")
        statusItem.button?.toolTip = enabled ? localized("PetCursor · 宠物效果已开启", "PetCursor · Pet effects on") : localized("PetCursor · 使用系统光标", "PetCursor · System cursor")
        toggle.toolTip = enabled ? localized("还原系统光标", "Restore System Cursor") : localized("开启宠物效果", "Enable Pet Effects")
        if !enabled { preview?.play.reset() }
    }

    private static let suspensions = [
        NSWorkspace.willSleepNotification: NSWorkspace.didWakeNotification,
        NSWorkspace.screensDidSleepNotification: NSWorkspace.screensDidWakeNotification,
        NSWorkspace.sessionDidResignActiveNotification: NSWorkspace.sessionDidBecomeActiveNotification
    ]

    @objc private func workspaceChanged(_ notification: Notification) {
        if let resume = Self.suspensions[notification.name] {
            suspended.insert(resume)
            desktop.suspend()
        } else {
            suspended.remove(notification.name)
        }
    }

    private func tick() {
        guard suspended.isEmpty else { return }
        let time = ProcessInfo.processInfo.systemUptime
        preview?.refresh(time: time, enabled: desktop.enabled)
        desktop.tick(at: time)
    }

    func applicationWillHide(_ notification: Notification) { desktop.suspend() }
    func applicationDidChangeScreenParameters(_ notification: Notification) { desktop.suspend() }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showPreview()
        return true
    }
    func applicationWillTerminate(_ notification: Notification) {
        timer?.invalidate()
        desktop.stop()
        NSStatusBar.system.removeStatusItem(statusItem)
        NSWorkspace.shared.notificationCenter.removeObserver(self)
    }
}

if CommandLine.arguments.contains("--smoke-check") {
    let checkCursors = CommandLine.arguments.contains("--check-cursors")
    if checkCursors { _ = NSApplication.shared }
    let point = CGPoint(x: 128, y: 128)
    let bounds = CGRect(x: 0, y: 0, width: 256, height: 256)
    var cat = PetMotion(pointer: point, time: 0, bounds: bounds)
    let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 256, pixelsHigh: 256,
                                  bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true,
                                  isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    let graphics = NSGraphicsContext(bitmapImageRep: bitmap)!
    if checkCursors {
        let shapes: [NSCursor] = [.iBeam, .pointingHand, .closedHand, .openHand, .resizeLeftRight,
                                  .resizeUpDown, .crosshair, .dragCopy, .operationNotAllowed]
        let contours = shapes.compactMap { CursorGlyph($0)?.shape }
        precondition(contours.count == shapes.count)
        for contour in contours {
            for target in contours where contour !== target {
                var transition = CursorTransition()
                _ = transition.advance(to: contour, time: 0, reduceMotion: false)
                for tick in 0...10 {
                    let frame = transition.advance(to: target, time: Double(tick) / 60, reduceMotion: false)
                    precondition(frame !== CursorShape.dot && frame.radius < 2)
                    precondition(frame.path.boundingBox.height > 5)
                    if tick == 0 { precondition(frame === contour) }
                    if tick == 10 { precondition(frame === target) }
                }
            }
            for progress in [0.03, 0.25, 0.5, 0.8, 1.0] {
                graphics.cgContext.clear(bounds)
                let shape = CursorShape.dot.interpolated(to: contour, progress: progress)
                CursorFrame(point: point, shape: shape).draw(in: graphics.cgContext)
                var black = 0, white = 0
                for y in 96..<160 {
                    for x in 96..<160 {
                        let pixel = bitmap.colorAt(x: x, y: y)!
                        guard pixel.alphaComponent > 0.9 else { continue }
                        precondition(pixel.redComponent == pixel.greenComponent && pixel.greenComponent == pixel.blueComponent)
                        if pixel.redComponent < 0.1 { black += 1 }
                        if pixel.redComponent > 0.9 { white += 1 }
                    }
                }
                precondition(black > 8 && white > 8)
                if progress < 0.3 {
                    let center = bitmap.colorAt(x: 128, y: 128)!
                    precondition(center.alphaComponent > 0.9 && center.redComponent < 0.1)
                }
            }
        }
        print("光标之间直接变形、黑色填充、白色描边和热点覆盖通过")
    }
    func drawSample(_ cursor: CursorFrame?) {
        graphics.cgContext.clear(bounds)
        SpriteRenderer.draw(cat, cursor: cursor, in: graphics.cgContext)
    }
    func rimBrightness() -> CGFloat {
        drawSample(CursorFrame(point: point, shape: .dot))
        return bitmap.colorAt(x: 133, y: 128)!.redComponent
    }
    func visibleArea(_ frame: CursorFrame) -> CGFloat {
        func alphaSum() -> CGFloat {
            var total: CGFloat = 0
            for y in 116..<140 {
                for x in 116..<140 {
                    total += bitmap.colorAt(x: x, y: y)!.alphaComponent
                }
            }
            return total
        }
        drawSample(nil)
        let baseline = alphaSum()
        drawSample(frame)
        return alphaSum() - baseline
    }
    drawSample(nil)
    precondition(bitmap.colorAt(x: 128, y: 128)!.alphaComponent < 0.02)
    precondition(bitmap.colorAt(x: 156, y: 90)!.alphaComponent > 0.9)
    precondition(rimBrightness() > 0.9)
    precondition(bitmap.colorAt(x: 128, y: 128)!.alphaComponent == 1)
    let text = checkCursors ? CursorGlyph(.iBeam).map { CursorFrame(point: point, shape: $0.shape) } : nil
    precondition(!checkCursors || text != nil)
    let initialArea = text.map(visibleArea)
    cat.click(at: 0)
    cat.advance(pointer: point, time: 0.19, bounds: bounds)
    precondition(rimBrightness() < 0.2)
    if let text, let initialArea {
        precondition(initialArea > 0 && visibleArea(text) < initialArea * 0.6)
    }
    cat.advance(pointer: point, time: 0.45, bounds: bounds)
    precondition(rimBrightness() > 0.9)
    if let text, let initialArea {
        precondition(visibleArea(text) > initialArea * 0.9)
        print("文本光标的前爪遮挡和收爪恢复通过")
    }
    print("原生光标下的猫咪绘制、圆点、前爪遮挡和收爪恢复均通过")
} else {
    let app = NSApplication.shared
    app.setActivationPolicy(.accessory)
    let delegate = AppDelegate()
    app.delegate = delegate
    app.run()
}

