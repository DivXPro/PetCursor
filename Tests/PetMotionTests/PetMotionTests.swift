import CoreGraphics
import XCTest
import PetMotion

private struct Path {
    var point = CGPoint(x: 420, y: 450)
    var time = 0.0
    var bounds = CGRect(x: 0, y: 0, width: 1600, height: 900)
    var cat: PetMotion
    var dx: CGFloat { cat.position.x - point.x }
    var dy: CGFloat { cat.position.y - point.y }

    init() {
        cat = PetMotion(pointer: point, time: time, bounds: bounds)
    }

    mutating func move(_ x: CGFloat, _ y: CGFloat, frames: Int, interval: Double = 0.016) {
        for _ in 0..<frames {
            point.x += x
            point.y += y
            time += interval
            cat.advance(pointer: point, time: time, bounds: bounds)
        }
    }
}

final class PetMotionTests: XCTestCase {
    private let horizontal = CursorShape(rows: [(0, [-10.0 ... -3.0, -1.0...1.0, 3.0...10.0])], radius: 0.45, rim: 2)
    private let vertical = CursorShape(rows: [(8, [-3.0...3.0]), (0, [-1.0...1.0]), (-8, [-3.0...3.0])],
                                       radius: 0.45, rim: 2)

    func testDotStyleFollowsMorphWithoutResizingOtherCursors() {
        let dot = CursorShape.dot
        let half = dot.interpolated(to: vertical, progress: 0.5)
        XCTAssertEqual(half.dotWeight, 0.5)
        for diameter: CGFloat in [4, 10, 24] {
            XCTAssertEqual(dot.styledRadius(diameter: diameter), diameter / 2)
            XCTAssertEqual(vertical.styledRadius(diameter: diameter), vertical.radius)
            XCTAssertEqual(half.styledRadius(diameter: diameter), (diameter / 2 + vertical.radius) / 2, accuracy: 0.001)
        }
    }

    func testCursorMorphsDirectlyBetweenShapes() {
        var cursor = CursorTransition()
        XCTAssertTrue(cursor.advance(to: vertical, time: 0, reduceMotion: false) === vertical)
        XCTAssertTrue(cursor.advance(to: horizontal, time: 1, reduceMotion: false) === vertical)
        let half = cursor.advance(to: horizontal, time: 1.075, reduceMotion: false)
        XCTAssertEqual(half.path.boundingBox.width, 13, accuracy: 0.001)
        XCTAssertEqual(half.path.boundingBox.height, 8, accuracy: 0.001)
        XCTAssertLessThan(half.radius, CursorShape.dot.radius / 2)
        XCTAssertEqual(half.rim, 2, accuracy: 0.001)
        XCTAssertTrue(cursor.advance(to: horizontal, time: 1.16, reduceMotion: false) === horizontal)
    }

    func testInterruptedCursorMorphStartsFromVisibleContour() {
        var cursor = CursorTransition()
        _ = cursor.advance(to: .dot, time: 0, reduceMotion: false)
        _ = cursor.advance(to: vertical, time: 1, reduceMotion: false)
        let first = cursor.advance(to: vertical, time: 1.085, reduceMotion: false)
        XCTAssertEqual(first.path.boundingBox.height, 8, accuracy: 0.001)
        XCTAssertTrue(cursor.advance(to: horizontal, time: 1.09, reduceMotion: false) === first)
        let second = cursor.advance(to: horizontal, time: 1.165, reduceMotion: false)
        XCTAssertEqual(second.path.boundingBox.height, 4, accuracy: 0.001)
        XCTAssertTrue(cursor.advance(to: .dot, time: 1.17, reduceMotion: false) === second)
        XCTAssertTrue(cursor.advance(to: .dot, time: 1.32, reduceMotion: false) === CursorShape.dot)
    }

    func testCursorAppearsImmediatelyOnStartupAndWithReducedMotion() {
        var cursor = CursorTransition()
        XCTAssertTrue(cursor.advance(to: horizontal, time: 3, reduceMotion: false) === horizontal)
        XCTAssertTrue(cursor.advance(to: vertical, time: 3.01, reduceMotion: true) === vertical)
        XCTAssertTrue(cursor.advance(to: .dot, time: 3.02, reduceMotion: true) === CursorShape.dot)
    }

    func testChaseAndReverse() {
        var path = Path()
        XCTAssertEqual(path.dx, 28, accuracy: 1)
        XCTAssertEqual(path.dy, 11, accuracy: 1)
        path.move(2, 0, frames: 79)
        XCTAssertEqual(path.cat.pose, .walk)
        XCTAssertEqual(path.dx, -39, accuracy: 6)
        path.move(14, 0, frames: 30)
        XCTAssertEqual(path.cat.pose, .run)
        XCTAssertEqual(path.dx, -60, accuracy: 4)
        XCTAssertEqual(path.cat.heading, .pi / 2, accuracy: 0.05)
        path.move(-11, 0, frames: 5)
        XCTAssertEqual(path.dx, 0, accuracy: 10)
        XCTAssertGreaterThan(path.cat.heading, 0)
        XCTAssertLessThan(path.cat.heading, .pi / 2)
        path.move(-11, 0, frames: 4)
        XCTAssertLessThan(path.cat.heading, 0)
        XCTAssertGreaterThan(path.dx, 25)
        path.move(-11, 0, frames: 16)
        XCTAssertEqual(path.cat.heading, -.pi / 2, accuracy: 0.12)
        XCTAssertEqual(path.dx, 55, accuracy: 5)
        XCTAssertEqual(path.cat.pose, .run)
    }

    func testVerticalAndDiagonalPursuit() {
        var path = Path()
        path.move(0, 9, frames: 30)
        XCTAssertEqual(abs(path.cat.heading), .pi, accuracy: 0.05)
        XCTAssertEqual(path.dy, -27, accuracy: 2)
        path.move(0, -9, frames: 30)
        XCTAssertEqual(path.cat.heading, 0, accuracy: 0.05)
        XCTAssertEqual(path.dy, 27, accuracy: 2)
        path.move(6, 4, frames: 40)
        XCTAssertLessThan(path.dx, -10)
        XCTAssertLessThan(path.dy, -10)
        XCTAssertGreaterThan(path.cat.heading, .pi / 2)
        XCTAssertLessThan(path.cat.heading, .pi)
    }

    func testDecelerationOrbitAndSleep() {
        var path = Path()
        path.move(10, 0, frames: 35)
        path.move(0, 0, frames: 20)
        XCTAssertEqual(path.dx, -40, accuracy: 2)
        XCTAssertEqual(path.cat.pose, .idle)
        XCTAssertFalse(path.cat.returning)
        path.move(0, 0, frames: 42)
        XCTAssertTrue(path.cat.returning)
        XCTAssertEqual(path.cat.pose, .walk)
        XCTAssertEqual(path.dx, -24, accuracy: 9)
        XCTAssertEqual(path.dy, 12, accuracy: 4)
        path.move(0, 0, frames: 50)
        XCTAssertEqual(path.dx, 28, accuracy: 1)
        XCTAssertEqual(path.dy, 11, accuracy: 1)
        XCTAssertEqual(path.cat.pose, .sitDown)
        path.move(0, 0, frames: 13)
        XCTAssertEqual(path.cat.pose, .sit)
        path.move(0, 0, frames: 32)
        XCTAssertEqual(path.cat.pose, .lieDown)
        path.move(0, 0, frames: 85)
        XCTAssertEqual(path.cat.pose, .sleep)
        let sleeping = path.cat.position
        path.move(3, 0, frames: 1)
        XCTAssertEqual(path.cat.pose, .sleep)
        XCTAssertEqual(path.cat.position, sleeping)
        path.move(5, 0, frames: 1)
        XCTAssertEqual(path.cat.pose, .wake)
        path.move(12, 0, frames: 25)
        XCTAssertEqual(path.cat.pose, .run)
    }

    func testReturnInterruptedByJumpAndClick() {
        var path = Path()
        path.move(10, 0, frames: 35)
        path.move(0, 0, frames: 48)
        XCTAssertTrue(path.cat.returning)
        let origin = path.cat.position
        path.move(405, 0, frames: 1)
        XCTAssertFalse(path.cat.returning)
        XCTAssertLessThan(path.cat.position.x - origin.x, 45)
        path.move(0, 0, frames: 26)
        XCTAssertEqual(path.dx, -40, accuracy: 3)
        path.cat.click(at: path.time)
        path.move(0, 0, frames: 5)
        XCTAssertEqual(path.cat.pose, .paw)
        path.move(0, 0, frames: 23)
        XCTAssertEqual(path.cat.pose, .idle)
    }

    func testTimeBasedMotionAndEdgePlacement() {
        for hz in [30, 60, 120] {
            var path = Path()
            path.move(800 / Double(hz), 0, frames: hz, interval: 1 / Double(hz))
            XCTAssertEqual(path.dx, -58, accuracy: 3)
            path.move(0, 0, frames: hz, interval: 1 / Double(hz))
            XCTAssertEqual(path.dx, -24, accuracy: 8)
            path.move(0, 0, frames: hz, interval: 1 / Double(hz))
            XCTAssertEqual(path.cat.pose, .sit)
        }
        var path = Path()
        path.move(1175, 440, frames: 1)
        path.move(0, 0, frames: 260)
        XCTAssertEqual(path.cat.pose, .sleep)
        XCTAssertEqual(path.dx, -28, accuracy: 1)
        XCTAssertLessThanOrEqual(path.cat.position.y, path.bounds.maxY - 85)
        XCTAssertTrue(path.bounds.contains(path.cat.position))
    }
}
