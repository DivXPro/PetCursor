import AppKit
import ServiceManagement

final class LoginItem: NSObject {
    let item = NSMenuItem(title: "开机自启动", action: #selector(toggle), keyEquivalent: "")

    override init() {
        super.init()
        item.target = self
        refresh()
    }

    func refresh() {
        guard Bundle.main.bundleURL.pathExtension == "app" else {
            item.title = "开机自启动（请运行 PetCursor.app）"
            item.isEnabled = false
            return
        }
        let status = SMAppService.mainApp.status
        item.state = status == .enabled ? .on : .off
        item.title = status == .requiresApproval ? "开机自启动（需系统批准）…" : "开机自启动"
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
            alert.messageText = "无法更改开机自启动"
            alert.informativeText = error.localizedDescription
            alert.addButton(withTitle: "好")
            alert.addButton(withTitle: "打开登录项设置")
            NSApp.activate(ignoringOtherApps: true)
            if alert.runModal() == .alertSecondButtonReturn { SMAppService.openSystemSettingsLoginItems() }
        }
    }
}
