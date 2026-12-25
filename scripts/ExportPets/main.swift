import AppKit

struct Clip: Decodable {
    let name: String
    let count: Int
    let duration: Float
}

let metadata = URL(fileURLWithPath: "Sources/PetCursor/Sprites/Preview/clips.json")
let clips = try JSONDecoder().decode([Clip].self, from: Data(contentsOf: metadata))
let actions: [String: Act] = [
    "idle": .idle, "walk": .walk, "run": .run, "sit": .sit, "loading": .loading,
    "lieDown": .sleep, "sleep": .sleep, "wake": .wake, "pawLeft": .leftPaw,
    "pawRight": .rightPaw, "pawBoth": .bothPaws, "spinFall": .fall, "purr360": .purr,
    "stretch": .stretch, "meow": .meow, "roll": .roll
]
let output = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
for id in ["tuxedo", "calico", "siamese", "smoke", "fox", "bunny", "bear", "puppy", "santa", "frog"] {
    guard let style = Style.builtins.first(where: { $0.id == id }) else { fatalError(id) }
    for clip in clips {
        let act = actions[clip.name]!
        let duration = act.duration ?? (act == .run ? 1 / 2.6 : act == .walk ? 1 / 1.6 : clip.duration)
        for direction in 0..<8 {
            let path = output.appendingPathComponent("\(id)-\(clip.name)-\(direction).plist")
            let frames: [Data] = (0..<clip.count).map { index in
                autoreleasepool {
                    let time = (clip.name == "sleep" ? 1 : 0) + Float(index) / Float(clip.count) * duration
                    let frame = Still.image(style, act: act, t: time, heading: Float(direction - 2) * .pi / 4,
                                            scale: 2 / 3, crop: CGRect(x: -24, y: -2, width: 288, height: 252))!
                    let png = NSBitmapImageRep(cgImage: frame).representation(using: .png, properties: [:])!
                    precondition(png.count > 500)
                    return png
                }
            }
            try PropertyListSerialization.data(fromPropertyList: frames, format: .binary, options: 0)
                .write(to: path, options: .atomic)
        }
        print(id, clip.name)
    }
}
