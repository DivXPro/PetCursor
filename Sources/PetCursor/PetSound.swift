import AppKit

final class PetSound {
    static let shared = PetSound()
    private var sound: NSSound?
    private var last = -Double.infinity
    var enabled: Bool {
        get { !UserDefaults.standard.bool(forKey: "Muted") }
        set {
            UserDefaults.standard.set(!newValue, forKey: "Muted")
            if !newValue { stop() }
        }
    }

    func stop() { sound?.stop() }

    func play(_ name: String) {
        let time = ProcessInfo.processInfo.systemUptime
        guard enabled, name != "pat" || time - last > 0.15,
              let url = Bundle.petResources.url(forResource: name, withExtension: "mp3", subdirectory: "Sprites/Preview") else { return }
        last = time
        stop()
        sound = NSSound(contentsOf: url, byReference: true)
        sound?.volume = 0.32
        sound?.play()
    }
}
