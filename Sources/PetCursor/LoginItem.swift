import AppKit
import ServiceManagement

final class LoginItem: NSObject {
    let item = NSMenuItem(title: localized("开机自启动", "Launch at Login"), action: #selector(toggle), keyEquivalent: "")

    override init() {
        super.init()
        item.target = self
        refresh()
    }

    func refresh() {
        guard Bundle.main.bundleURL.pathExtension == "app" else {
            item.title = localized("开机自启动（请运行 PetCursor.app）", "Launch at Login (Run PetCursor.app)")
            item.isEnabled = false
            return
        }
        let status = SMAppService.mainApp.status
        item.state = status == .enabled ? .on : .off
        item.title = status == .requiresApproval ? localized("开机自启动（需系统批准）…", "Launch at Login (Approval Required)…") : localized("开机自启动", "Launch at Login")
    }

    @objc private func toggle() {
        let service = SMAppService.mainApp
        defer { refresh() }
        do {
            switch service.status {
            case .enabled:
                try service.unregister()
            case .requiresApproval:
                SMAppService.openSystemSettingsLoginItems()
            case .notRegistered, .notFound:
                try service.register()
                if service.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
            @unknown default:
                SMAppService.openSystemSettingsLoginItems()
            }
        } catch {
            let alert = NSAlert()
            alert.messageText = localized("无法更改开机自启动", "Could not change Launch at Login")
            alert.informativeText = error.localizedDescription
            alert.addButton(withTitle: localized("好", "OK"))
            alert.addButton(withTitle: localized("打开登录项设置", "Open Login Items"))
            NSApp.activate(ignoringOtherApps: true)
            if alert.runModal() == .alertSecondButtonReturn { SMAppService.openSystemSettingsLoginItems() }
        }
    }
}
