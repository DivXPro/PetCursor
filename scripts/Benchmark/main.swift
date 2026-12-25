import AppKit
import Metal

let c = CGContext(
  data: nil, width: 384, height: 336, bitsPerComponent: 8, bytesPerRow: 0,
  space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
c.scaleBy(x: 2, y: 2)
for pass in 0..<2 {
  var times = [Double]()
  for coat in Coat.allCases {
    for i in 0..<240 {
      autoreleasepool {
        let start = ProcessInfo.processInfo.systemUptime
        c.clear(CGRect(x: 0, y: 0, width: 192, height: 168))
        PreviewSprite(coat: coat, clip: "run", direction: (i / 15) % 8, index: i % 12).draw(
          at: CGPoint(x: 96, y: 40), scale: 1, bones: false, in: c)
        c.flush()
        times.append((ProcessInfo.processInfo.systemUptime - start) * 1000)
      }
    }
  }
  let a = times.sorted()
  print(
    "offscreen ms pass", pass, "count, mean, median, p95, p99, max", a.count,
    a.reduce(0, +) / Double(a.count), a[a.count / 2], a[a.count * 95 / 100], a[a.count * 99 / 100],
    a.last!)
}
let device = Renderer.shared.device
print(device.name)
let descriptor = MTLTextureDescriptor.texture2DDescriptor(
  pixelFormat: .bgra8Unorm, width: 320, height: 293, mipmapped: false)
descriptor.usage = .renderTarget
descriptor.storageMode = .private
let textures = (0..<3).map { _ in device.makeTexture(descriptor: descriptor)! }
var buffers = [MTLCommandBuffer]()
var costs = [Double]()
var cpu = [Double]()
let start = ProcessInfo.processInfo.systemUptime
for i in 0..<2640 {
  autoreleasepool {
    if buffers.count == 3 {
      let old = buffers.removeFirst()
      old.waitUntilCompleted()
      precondition(old.status == .completed)
      costs.append((old.gpuEndTime - old.gpuStartTime) * 1000)
    }
    let t = ProcessInfo.processInfo.systemUptime
    let a = PetAnimation.animator("run", Float(i % 24) / 24, 0.44, Float(i) * 0.03)
    let f = buildRig(
      a.pose, style: Style.builtins[i / 240], heading: a.heading, eyes: a.eyes, spinner: -1,
      time: a.time, wind: a.wind)
    let cb = Renderer.shared.encode(f, to: textures[i % 3], scale: 320 / 240)!
    cb.commit()
    buffers.append(cb)
    cpu.append((ProcessInfo.processInfo.systemUptime - t) * 1000)
  }
}
for b in buffers {
  b.waitUntilCompleted()
  precondition(b.status == .completed)
  costs.append((b.gpuEndTime - b.gpuStartTime) * 1000)
}
print("total", ProcessInfo.processInfo.systemUptime - start)
for (name, values) in [("GPU", costs), ("CPU submit", cpu)] {
  let a = values.sorted()
  print(
    name, "ms count, mean, median, p95, p99, max", a.count, a.reduce(0, +) / Double(a.count),
    a[a.count / 2], a[a.count * 95 / 100], a[a.count * 99 / 100], a.last!)
}
