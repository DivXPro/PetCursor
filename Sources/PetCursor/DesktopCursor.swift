import AppKit

final class DesktopCursor {
    private typealias ConnectionID = @convention(c) () -> Int32
    private typealias SetProperty = @convention(c) (Int32, Int32, CFString, CFBoolean) -> Int32
    private typealias Visibility = @convention(c) () -> UInt32

    private let connection: Int32
    private let setProperty: SetProperty
    private let visibility: Visibility
    private var configured = false
    private(set) var ownsHide = false

    var canReplace: Bool { configured && (ownsHide || visibility() != 0) }

    init?() {
        guard let symbols = dlopen(nil, RTLD_NOW) else { return nil }
        defer { dlclose(symbols) }
        guard let main = dlsym(symbols, "CGSMainConnectionID"),
              let property = dlsym(symbols, "CGSSetConnectionProperty"),
              let visible = dlsym(symbols, "CGCursorIsVisible") else { return nil }
        connection = unsafeBitCast(main, to: ConnectionID.self)()
        setProperty = unsafeBitCast(property, to: SetProperty.self)
        visibility = unsafeBitCast(visible, to: Visibility.self)
        guard connection != 0 else { return nil }
    }

    private func setBackgroundControl(_ enabled: Bool) -> Bool {
        let value = enabled ? kCFBooleanTrue! : kCFBooleanFalse!
        return setProperty(connection, connection, "SetsCursorInBackground" as CFString, value) == 0
    }

    func enable() -> Bool {
        if !configured { configured = setBackgroundControl(true) }
        return configured
    }

    func hide() -> Bool {
        guard configured else { return false }
        if ownsHide {
            if visibility() == 0 { return true }
            restore()
            return false
        }
        guard visibility() != 0, CGDisplayHideCursor(CGMainDisplayID()) == .success else { return false }
        // WindowServer publishes visibility asynchronously. Verify it on the next frame.
        ownsHide = true
        return true
    }

    func restore() {
        guard ownsHide else { return }
        if CGDisplayShowCursor(CGMainDisplayID()) == .success { ownsHide = false }
    }

    func disable() {
        restore()
        if configured && !ownsHide && setBackgroundControl(false) { configured = false }
    }

    deinit { disable() }
}
