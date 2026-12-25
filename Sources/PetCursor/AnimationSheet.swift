import AppKit

final class AnimationSheet: NSView {
    private let player = CatView(frame: .zero)
    var coat = Coat.black { didSet { renderPlayer(); needsDisplay = true } }
    private(set) var clipIndex = 1
    private(set) var direction = 6
    private(set) var frameIndex = 0
    private(set) var playing = true
    private(set) var speed = 1.0
    private(set) var bones = false
    private var clock = 0.0
    private var lastTime: Double?
    private var clips: [PreviewButton] = []
    private var transport: [PreviewButton] = []
    private var directions: [PreviewButton] = []
    private var speeds: [PreviewButton] = []
    private let skeleton = PreviewButton(localized("显示骨骼", "Bones")) {}
    private let slider = NSSlider()
    private var clip: PreviewClip { PreviewClip.all[clipIndex] }
    private var panelX: CGFloat { bounds.width - 411 }
    private var playerHeight: CGFloat = 450
    private var playerRect: CGRect { CGRect(x: 0, y: 0, width: panelX-8, height: playerHeight) }
    private var columns: Int { bounds.width >= 1000 ? 16 : 8 }
    private var rowHeight: CGFloat { columns == 16 ? 137 : 211 }
    private var unit: CGFloat { (bounds.width - 48) / CGFloat(columns) }
    private var padY: CGFloat { playerHeight - 162 }
    override var isFlipped: Bool { true }

    init() {
        super.init(frame: CGRect(x: 0, y: 0, width: 1080, height: 700))
        addSubview(player)
        for (i,title) in PreviewClip.titles.enumerated() {
            let button = PreviewButton(title) { [weak self] in self?.selectClip(i) }
            addSubview(button)
            clips.append(button)
        }
        for (i,title) in [localized("上一帧", "Previous"),localized("暂停", "Pause"),localized("下一帧", "Next")].enumerated() {
            let button = PreviewButton(title) { [weak self] in
                guard let self else { return }
                if i == 1 { playing.toggle(); resumeClock(); sync() }
                else { seek((frameIndex + i - 1 + clip.count) % clip.count) }
            }
            button.symbol = ["chevron.left","pause.fill","chevron.right"][i]
            addSubview(button)
            transport.append(button)
        }
        for (i,name) in [localized("下", "S"),localized("右下", "SE"),localized("右", "E"),localized("右上", "NE"),localized("上", "N"),localized("左上", "NW"),localized("左", "W"),localized("左下", "SW")].enumerated() {
            let button = PreviewButton(localized("朝向", "Facing ") + name) { [weak self] in self?.setDirection(i) }
            button.symbol = ["arrow.down","arrow.down.right","arrow.right","arrow.up.right","arrow.up",
                             "arrow.up.left","arrow.left","arrow.down.left"][i]
            directions.append(button)
            addSubview(button)
        }
        for (i,title) in ["0.25×","0.5×","1×"].enumerated() {
            let button = PreviewButton(title) { [weak self] in
                self?.speed = [0.25,0.5,1][i]
                self?.sync()
            }
            speeds.append(button)
            addSubview(button)
        }
        skeleton.onPress = { [weak self] in self?.bones.toggle(); self?.sync() }
        addSubview(skeleton)
        slider.minValue = 0
        slider.isContinuous = true
        slider.target = self
        slider.action = #selector(scrub)
        slider.trackFillColor = PreviewStyle.ink
        slider.setAccessibilityLabel(localized("动画帧", "Frame"))
        addSubview(slider)
        sync()
    }
    required init?(coder: NSCoder) { nil }

    func resize(width: CGFloat, height: CGFloat) {
        playerHeight = min(530, max(430, height - 150))
        setFrameSize(CGSize(width: width, height: playerHeight + (width >= 1000 ? 137 : 211) * 16 + 12))
        needsLayout = true
        needsDisplay = true
    }

    override func layout() {
        super.layout()
        let k = min(playerRect.width / 167, playerHeight / 162) * 2 / 3
        player.frame = CGRect(x: playerRect.midX - 120*k, y: playerHeight * 0.74 - 162*k,
                              width: 240*k, height: 220*k)
        renderPlayer()
        for (i, button) in clips.enumerated() {
            button.frame = CGRect(x: panelX + CGFloat(i % 4)*97, y: 6 + CGFloat(i/4)*46, width: 90, height: 40)
        }
        for (i, button) in transport.enumerated() {
            button.frame = CGRect(x: panelX + CGFloat(i)*48, y: 203, width: 41, height: 41)
        }
        slider.frame = CGRect(x: panelX, y: 249, width: 378, height: 22)
        for (i,button) in directions.enumerated() {
            let angle = CGFloat(i) * .pi / 4
            button.frame = CGRect(x: panelX + 48 + 48*sin(angle).rounded(),
                                  y: padY + 48 + 48*cos(angle).rounded(), width: 42, height: 42)
        }
        for (i,button) in speeds.enumerated() {
            button.frame = CGRect(x: panelX + 164 + CGFloat(i)*72, y: padY + 22, width: 66, height: 42)
        }
        skeleton.frame = CGRect(x: panelX + 164, y: padY + 74, width: 108, height: 42)
    }

    private func renderPlayer() {
        guard window != nil, !isHiddenOrHasHiddenAncestor, player.frame.intersects(visibleRect) else { return }
        let cycle = clip.duration + (clip.loop ? 0 : 0.6)
        let progress = min(1, clock.truncatingRemainder(dividingBy: cycle) / clip.duration)
        let sprite = PreviewSprite(coat: coat, clip: clip.name, direction: direction, index: frameIndex)
        player.render(sprite.animator(progress: playing ? Float(progress) : nil),
                      Style.builtins[coat.id], bones: bones)
    }

    private func sync() {
        renderPlayer()
        for (i,button) in clips.enumerated() { button.selected = i == clipIndex }
        for (i,button) in directions.enumerated() { button.selected = i == direction }
        for (i,button) in speeds.enumerated() { button.selected = speed == [0.25, 0.5, 1][i] }
        skeleton.selected = bones
        transport[1].symbol = playing ? "pause.fill" : "play.fill"
        transport[1].setAccessibilityLabel(playing ? localized("暂停", "Pause") : localized("播放", "Play"))
        slider.maxValue = Double(clip.count - 1)
        slider.integerValue = frameIndex
        needsDisplay = true
    }

    func resumeClock() { lastTime = nil }

    func selectClip(_ i: Int) {
        clipIndex = i
        frameIndex = 0
        clock = 0
        playing = true
        resumeClock()
        sync()
    }

    func setDirection(_ i: Int) {
        direction = i
        sync()
    }

    @objc private func scrub() { seek(Int(slider.doubleValue.rounded())) }

    func seek(_ index: Int) {
        playing = false
        frameIndex = min(clip.count - 1, max(0,index))
        clock = (Double(frameIndex) + 0.001) * clip.duration / Double(clip.count)
        sync()
    }

    func advance(time: Double) {
        defer { lastTime = time }
        guard playing, let lastTime else { if lastTime == nil { renderPlayer() }; return }
        clock += min(0.1, time - lastTime) * speed
        renderPlayer()
        let next = clip.frame(at: clock)
        guard next != frameIndex else { return }
        frameIndex = next
        slider.integerValue = next
        setNeedsDisplay(CGRect(x: panelX + 160, y: 202, width: 200, height: 44))
    }

    private func frameCount(_ clip: PreviewClip) -> Int { min(16,clip.count) }
    private func frameNumber(_ i: Int, clip: PreviewClip) -> Int {
        i * (clip.count - 1) / (frameCount(clip) - 1)
    }

    override func mouseDown(with event: NSEvent) {
        let p = convert(event.locationInWindow, from: nil)
        if playerRect.contains(p) {
            let anchor = CGPoint(x: playerRect.midX, y: playerHeight * 0.74)
            let angle = atan2(p.x - anchor.x, (p.y - anchor.y) / 0.375)
            setDirection((Int((angle * 4 / .pi).rounded()) + 8) % 8)
            return
        }
        guard p.y >= playerHeight, p.x >= 24, p.x < bounds.width - 24 else { return }
        let row = Int((p.y - playerHeight) / rowHeight)
        guard PreviewClip.all.indices.contains(row) else { return }
        let dy = p.y - playerHeight - CGFloat(row)*rowHeight - 42
        let index = Int((p.x - 24) / unit) + max(0,Int(dy / 74))*columns
        selectClip(row)
        if dy > 0 && index < frameCount(clip) { seek(frameNumber(index, clip: clip)) }
        scrollToVisible(CGRect(x: 0, y: 0, width: bounds.width, height: 1))
    }

    override func resetCursorRects() {
        addCursorRect(playerRect, cursor: .pointingHand)
        addCursorRect(CGRect(x: 24, y: playerHeight, width: bounds.width - 48, height: bounds.height - playerHeight),
                      cursor: .pointingHand)
    }

    override func draw(_ dirtyRect: CGRect) {
        let context = NSGraphicsContext.current!.cgContext
        PreviewStyle.background.setFill()
        dirtyRect.fill()
        if dirtyRect.minY < playerHeight {
            let center = CGPoint(x: playerRect.midX, y: playerHeight * 0.74)
            let scale = min(playerRect.width / 167, playerHeight / 162)
            let radius = 65 * scale
            NSColor(white: 0.88, alpha: 1).setFill()
            NSBezierPath(ovalIn: CGRect(x: center.x - radius, y: center.y - radius*0.375,
                                        width: radius*2, height: radius*0.75)).fill()
            for i in 0..<8 {
                let angle = CGFloat(i) * .pi / 4
                let r: CGFloat = i == direction ? 9 : 3.6
                (i == direction ? PreviewStyle.gold : .lightGray).setFill()
                NSBezierPath(ovalIn: CGRect(x: center.x + radius*0.9*sin(angle)-r,
                                            y: center.y + radius*0.3375*cos(angle)-r*0.375,
                                            width: r*2, height: r*0.75)).fill()
            }
            PreviewStyle.label(localized("第 \(frameIndex + 1) 帧  /  共 \(clip.count) 帧", "Frame \(frameIndex + 1) / \(clip.count)"), x: panelX+238, y: 224,
                               size: 14, bold: false, color: PreviewStyle.muted)
            NSColor.lightGray.setFill()
            NSBezierPath(ovalIn: CGRect(x: panelX+65, y: padY+65, width: 8, height: 8)).fill()
        }
        for (i, entry) in PreviewClip.all.enumerated() {
            let top = playerHeight + CGFloat(i) * rowHeight
            guard dirtyRect.maxY > top, dirtyRect.minY < top + rowHeight else { continue }
            NSColor(white: 0.82, alpha: 1).setFill()
            CGRect(x: 24, y: top, width: bounds.width - 48, height: 1).fill()
            let title = PreviewClip.titles[i]
            let titleWidth = CGFloat(title.count) * 18
            PreviewStyle.label(title, x: 24 + titleWidth/2, y: top+25, size: 18, bold: true, color: .black)
            PreviewStyle.label(localized("\(entry.count) 帧 · \(entry.duration) 秒", "\(entry.count) frames · \(entry.duration) s"), x: 93 + titleWidth, y: top+26,
                               size: 13, bold: false, color: PreviewStyle.muted)
            for n in 0..<frameCount(entry) {
                let point = CGPoint(x: 24 + (CGFloat(n%columns)+0.5)*unit, y: top+104+CGFloat(n/columns)*74)
                let index = frameNumber(n, clip: entry)
                PreviewSprite(coat: coat, clip: entry.name, direction: direction, index: index)
                    .draw(at: point, scale: min(0.73,unit/110), bones: bones, in: context)
            }
        }
    }
}
