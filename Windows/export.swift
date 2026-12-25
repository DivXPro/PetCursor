import AppKit
import PetMotion
let _ = NSApplication.shared
var data=Data()
func put<T>(_ v:T){var v=v;withUnsafeBytes(of:&v){data.append(contentsOf:$0)}}
let shapes:[(UInt32,NSCursor)]=[(32513,.iBeam),(32515,.crosshair),(32649,.pointingHand),(32648,.operationNotAllowed),(32644,.resizeLeftRight),(32645,.resizeUpDown)]
for (id,c) in shapes{
 let shape=CursorGlyph(c)!.shape
 var start=CGPoint.zero
 var spans=[[Float]]()
 shape.path.applyWithBlock{p in
 let e=p.pointee
 if e.type == .moveToPoint {start=e.points[0]}
 if e.type == .addLineToPoint {spans.append([Float(start.x),Float(e.points[0].x),Float(-start.y)])}
 }
 put(id); put(UInt32(spans.count));for s in spans{for n in s{put(n)}}
 print(id,spans.count)
}
try! data.write(to:URL(fileURLWithPath:"Windows/contours.bin"))
