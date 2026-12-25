import CoreGraphics
import Foundation

public enum PetPose: Equatable { case idle, walk, run, paw, sitDown, sit, lieDown, sleep, wake }

private typealias Vector = SIMD2<Double>

private extension Vector {
    var length: Double { hypot(x, y) }
    var angle: Double { atan2(x, -y) }

    func limited(to maximum: Double) -> Self {
        let distance = length
        return distance > maximum ? self * (maximum / distance) : self
    }
}

public struct PetMotion {
    // The apparent ground plane is foreshortened vertically in the sprites.
    private static let depth = sin(22 * Double.pi / 180)
    private static let reach = 39.7
    private static func ground(_ point: CGPoint) -> Vector {
        Vector(point.x, point.y / depth)
    }

    private static func restAngle(at point: CGPoint, in bounds: CGRect) -> Double {
        point.x > bounds.maxX - 75 ? .pi / 4 : -.pi / 4
    }

    private static func wrapped(_ angle: Double) -> Double { atan2(sin(angle), cos(angle)) }

    private var forward: Vector { Vector(sin(heading), -cos(heading)) }
    private var body: Vector
    private var pointer: Vector
    private var lastMovement: CGPoint
    private var velocity = Vector.zero
    private var angularSpeed = 0.0
    private var dashSpeed = 0.0
    private var lastTime: Double
    private var activeTime: Double
    private var clickTime = -Double.infinity
    private var wakeTime: Double?
    private var seatedAt: Double?
    private var gait = PetPose.idle
    private var stride = 0.0

    public private(set) var heading: Double
    public private(set) var speed = 0.0
    public private(set) var pose = PetPose.idle
    public private(set) var phase = 0.0
    public private(set) var returning = false
    public private(set) var position = CGPoint.zero

    public init(pointer point: CGPoint, time: Double, bounds: CGRect) {
        heading = Self.restAngle(at: point, in: bounds)
        pointer = Self.ground(point)
        body = pointer - Vector(sin(heading), -cos(heading)) * Self.reach
        lastMovement = point
        lastTime = time
        activeTime = time
        constrain(to: bounds)
    }

    public mutating func click(at time: Double) {
        seatedAt = nil
        clickTime = time
        activeTime = time
        wakeTime = nil
        returning = false
    }

    public mutating func advance(pointer point: CGPoint, time: Double, bounds: CGRect) {
        guard time > lastTime else { return }
        let elapsed = min(time - lastTime, 0.1)
        lastTime = time
        let target = Self.ground(point)
        let delta = target - pointer
        let distance = hypot(point.x - lastMovement.x, point.y - lastMovement.y)
        let sleeping = pose == .sleep || (pose == .lieDown && phase > 0.38)
        if distance > (sleeping ? 5 : 2.5) {
            if sleeping { wakeTime = time }
            seatedAt = nil
            lastMovement = point
            activeTime = time
            returning = false
        }

        let idle = time - activeTime
        let rest = Self.restAngle(at: lastMovement, in: bounds)
        if let start = wakeTime {
            let progress = (time - start) / 0.26
            if progress < 1 && distance < 26 && delta.length < 14 {
                setPose(.wake, progress * 0.35)
                constrain(to: bounds)
                return
            }
            wakeTime = nil
        }
        if hypot(delta.x, delta.y * Self.depth) > 150 {
            dashSpeed = max(500, (target - body).length / 0.3)
        }

        let previous = body
        let input = delta / elapsed
        let response = input.x * forward.x + input.y * forward.y < -110 ? 0.014 : 0.025
        let steps = Int(ceil(elapsed * 180))
        let dt = elapsed / Double(steps)
        for step in 1...steps {
            pointer += delta / Double(steps)
            velocity += (input - velocity) * (1 - exp(-dt / response))
            let orbitTime = idle - 0.5 - Double(steps - step) * dt
            if orbitTime > 0 {
                returnToRest(at: Self.ground(lastMovement), angle: rest, elapsed: orbitTime, dt: dt)
            } else {
                pursue(dt: dt)
            }
        }
        pointer = target
        constrain(to: bounds)

        let travel = body - previous
        let distanceMoved = hypot(travel.x, travel.y * 0.72)
        speed += (distanceMoved / elapsed - speed) * (1 - exp(-elapsed / 0.045))
        updateGait(distance: distanceMoved, elapsed: elapsed)
        let aligned = abs(Self.wrapped(rest - heading)) < 0.001
        returning = idle >= 0.5 && !aligned
        if time - clickTime < 0.42 {
            setPose(.paw, (time - clickTime) / 0.42)
        } else if aligned && idle >= 1 {
            let start = seatedAt ?? time
            seatedAt = start
            restPose(idle: idle, sitting: time - start)
        } else {
            setPose(gait, stride)
        }
    }

    private mutating func pursue(dt: Double) {
        let offset = pointer - body
        let distance = offset.length
        let anticipation = min(1, max(0, (velocity.length - 150) / 270))
        let lead = (velocity * (0.045 + 0.07 * anticipation)).limited(to: 64)
        let aim = offset + lead
        if aim.length > 12 {
            var error = Self.wrapped(aim.angle - heading)
            if abs(error) > .pi - 0.05 {
                error = forward.x > 0 ? -abs(error) : abs(error)
            }
            let acceleration = 21 * (21 * error - 2 * angularSpeed)
            angularSpeed = min(17, max(-17, angularSpeed + acceleration * dt))
            heading = Self.wrapped(heading + angularSpeed * dt)
        } else {
            angularSpeed *= exp(-dt / 0.04)
        }

        let excess = distance - Self.reach
        if excess > 0 {
            let lag = min(32, excess * exp(-dt / 0.026))
            let step = dashSpeed > 0 ? min(excess, dashSpeed * dt) : excess - lag
            body += offset * (step / distance)
            if excess - step < 1 { dashSpeed = 0 }
            return
        }
        dashSpeed = 0
        // Let a reversing pointer pass underneath before the cat turns to follow it.
        let reverse = velocity.x * forward.x + velocity.y * forward.y
        if reverse < -95 { return }
        let correction = offset - forward * Self.reach
        body += (correction * (1 - exp(-dt / 0.06))).limited(to: 200 * dt)
    }

    private mutating func returnToRest(at anchor: Vector, angle: Double, elapsed: Double, dt: Double) {
        angularSpeed = 0
        dashSpeed = 0
        let error = Self.wrapped(angle - heading)
        let limit = 2.25 * dt * (1 - exp(-elapsed / 0.09))
        heading = abs(error) <= limit ? angle : Self.wrapped(heading + (error < 0 ? -limit : limit))
        let target = anchor - forward * Self.reach
        body += (target - body).limited(to: 360 * dt)
    }

    private mutating func constrain(to bounds: CGRect) {
        let margin = min(22, bounds.width / 2)
        let bottom = min(15, bounds.height / 2)
        let top = min(88, bounds.height / 2)
        position.x = min(bounds.maxX - margin, max(bounds.minX + margin, body.x))
        position.y = min(bounds.maxY - top, max(bounds.minY + bottom, body.y * Self.depth))
    }

    private mutating func updateGait(distance: Double, elapsed: Double) {
        if speed > 185 || (gait == .run && speed > 130) {
            gait = .run
        } else if speed > 20 || (gait != .idle && speed > 9) || abs(angularSpeed) > 1 {
            gait = .walk
        } else {
            gait = .idle
        }
        guard gait != .idle else { return }
        let rate = gait == .walk ? min(3.5, distance / elapsed / 40) : min(4.6, speed / 100)
        stride = (stride + max(rate, abs(angularSpeed) * 0.16) * elapsed).truncatingRemainder(dividingBy: 1)
    }

    private mutating func restPose(idle: Double, sitting: Double) {
        if sitting < 0.22 {
            setPose(.sitDown, sitting / 0.22)
        } else if idle < 2.2 {
            setPose(.sit, (sitting - 0.22) / 4)
        } else if idle < 3.75 {
            setPose(.lieDown, 0.26 + (idle - 2.2) / 1.55 * 0.74)
        } else {
            setPose(.sleep, ((idle - 3.75) / 3.6).truncatingRemainder(dividingBy: 1))
        }
    }

    private mutating func setPose(_ next: PetPose, _ progress: Double) {
        pose = next
        phase = min(1, max(0, progress))
    }
}
