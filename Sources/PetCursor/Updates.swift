import AppKit
import CryptoKit

final class Updates: NSObject {
    private struct Release: Decodable {
        struct Asset: Decodable { let name: String; let digest: String? }
        let tag_name: String
        let assets: [Asset]
    }
    private let check = NSMenuItem(title: localized("检查更新…", "Check for Updates…"), action: #selector(manual), keyEquivalent: "")
    private let automatic = NSMenuItem(title: localized("自动更新", "Automatic Updates"), action: #selector(toggle), keyEquivalent: "")
    private let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0.0.0"

    func attach(_ menu: NSMenu) {
        automatic.state = UserDefaults.standard.bool(forKey: "AutoUpdate") ? .on : .off
        for item in [check, automatic] { item.target = self; menu.addItem(item) }
        if automatic.state == .on { run(true) }
        Timer.scheduledTimer(withTimeInterval: 86400, repeats: true) { [weak self] _ in
            if self?.automatic.state == .on { self?.run(true) }
        }
    }

    @objc private func manual() { run(false) }
    @objc private func toggle() {
        automatic.state = automatic.state == .off ? .on : .off
        UserDefaults.standard.set(automatic.state == .on, forKey: "AutoUpdate")
        if automatic.state == .on { run(true) }
    }
    private func notify(_ text: String, ask: Bool) -> Bool {
        let alert = NSAlert()
        alert.messageText = text
        alert.addButton(withTitle: ask ? localized("更新并重启", "Update and Restart") : localized("好", "OK"))
        if ask { alert.addButton(withTitle: localized("稍后", "Later")) }
        NSApp.activate(ignoringOtherApps: true)
        return alert.runModal() == .alertFirstButtonReturn
    }

    private func run(_ background: Bool) {
        guard check.isEnabled else { return }
        check.isEnabled = false
        check.title = localized("正在检查更新…", "Checking for Updates…")
        Task { @MainActor in
            defer { check.isEnabled = true; check.title = localized("检查更新…", "Check for Updates…") }
            do {
                let api = URL(string: "https://api.github.com/repos/DivXPro/PetCursor/releases/latest")!
                var request = URLRequest(url: api, cachePolicy: .reloadIgnoringLocalCacheData)
                request.setValue("PetCursor/" + version, forHTTPHeaderField: "User-Agent")
                let release: Release
                do {
                    let (data, _) = try await URLSession.shared.data(for: request)
                    release = try JSONDecoder().decode(Release.self, from: data)
                } catch {
                    let fallback = URL(string: "https://github.com/DivXPro/PetCursor/releases/latest/download/update.json")!
                    let (data, _) = try await URLSession.shared.data(for: URLRequest(url: fallback, cachePolicy: .reloadIgnoringLocalCacheData))
                    release = try JSONDecoder().decode(Release.self, from: data)
                }
                let tag = release.tag_name
                guard tag.wholeMatch(of: try Regex("v[0-9]+[.][0-9]+[.][0-9]+")) != nil else { throw URLError(.badServerResponse) }
                let next = String(tag.dropFirst())
                guard next.compare(version, options: .numeric) == .orderedDescending else {
                    if !background { _ = notify(localized("当前已是最新版本 v", "You’re up to date. Version ") + version, ask: false) }
                    return
                }
                let name = "PetCursor-macOS.zip"
                guard let digest = release.assets.first(where: { $0.name == name })?.digest,
                      Bundle.main.bundleURL.pathExtension == "app" else { throw URLError(.badServerResponse) }
                guard background || notify(localized("发现新版本 ", "New version available ") + tag, ask: true) else { return }
                check.title = localized("正在下载更新…", "Downloading Update…")
                let url = URL(string: "https://github.com/DivXPro/PetCursor/releases/download/" + tag + "/" + name)!
                let (zip, _) = try await URLSession.shared.download(from: url)
                let hash = try await Task.detached {
                    try SHA256.hash(data: Data(contentsOf: zip, options: .mappedIfSafe)).map { String(format: "%02x", $0) }.joined()
                }.value
                guard digest == "sha256:" + hash else { throw URLError(.cannotDecodeContentData) }
                if background && automatic.state != .on { return }
                try install(zip, next)
            } catch {
                if !background { _ = notify(localized("更新失败，", "Update failed. ") + error.localizedDescription, ask: false) }
            }
        }
    }

    private func install(_ zip: URL, _ next: String) throws {
        let app = Bundle.main.bundleURL
        let dir = app.deletingLastPathComponent().appendingPathComponent(".update-" + UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: false)
        let unpack = Process()
        unpack.executableURL = URL(fileURLWithPath: "/usr/bin/ditto")
        unpack.arguments = ["-x","-k",zip.path,dir.path]
        try unpack.run()
        unpack.waitUntilExit()
        let new = dir.appendingPathComponent("PetCursor.app")
        guard unpack.terminationStatus == 0, let bundle = Bundle(url: new),
              bundle.bundleIdentifier == Bundle.main.bundleIdentifier,
              bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String == next else {
            try? FileManager.default.removeItem(at: dir)
            throw URLError(.cannotParseResponse)
        }
        let swap = Process()
        swap.executableURL = URL(fileURLWithPath: "/bin/sh")
        swap.arguments = ["-c", """
        while kill -0 "$1" 2>/dev/null; do sleep 0.2; done
        mv "$2" "$3/old.app" || exit 1
        if mv "$3/PetCursor.app" "$2" && /usr/bin/open "$2"; then
            rm -rf "$3"
        else
            if test -e "$2"; then mv "$2" "$3/failed.app"; fi
            mv "$3/old.app" "$2" && /usr/bin/open "$2"
        fi
        """, "PetCursor", String(ProcessInfo.processInfo.processIdentifier), app.path, dir.path]
        try swap.run()
        NSApp.terminate(nil)
    }
}
