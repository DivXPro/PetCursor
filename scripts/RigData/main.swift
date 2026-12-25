import AppKit

struct Clip: Decodable {
  let name: String
  let count: Int
  let duration: Float
}
let clips = try JSONDecoder().decode(
  [Clip].self,
  from: Data(contentsOf: URL(fileURLWithPath: "Sources/PetCursor/Sprites/Preview/clips.json")))
var data = Data()
func append<T>(_ value: T) {
  withUnsafeBytes(of: value) { data.append(contentsOf: $0) }
}
for facing in [Float(0), -Float.pi] {
  for style in Style.builtins.prefix(11) {
    for clip in clips {
      if facing != 0
        && !["idle", "sit", "loading", "lieDown", "sleep", "spinFall"].contains(clip.name)
      {
        continue
      }
      for i in 0...clip.count {
        let a = PetAnimation.animator(
          clip.name, Float(i) / Float(clip.count), clip.duration, facing)
        let f = buildRig(
          a.pose, style: style, heading: a.spin, eyes: a.eyes,
          spinner: a.act == .loading ? frac(a.time) : -1, time: a.time, wind: a.wind)
        precondition(f.prims.count <= 100)
        append(f.u)
        for p in f.prims { append(p) }
      }
    }
  }
}
try data.write(to: URL(fileURLWithPath: "Windows/rig.bin"), options: .atomic)
let frog = Sticker.image(Style.builtins[11])!
try NSBitmapImageRep(cgImage: frog).representation(using: .png, properties: [:])!.write(
  to: URL(fileURLWithPath: "Windows/frog.png"))
