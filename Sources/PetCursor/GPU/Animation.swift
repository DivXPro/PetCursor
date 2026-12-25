import Foundation

enum PetAnimation {
    static let actions: [String: Act] = [
        "idle": .idle, "walk": .walk, "run": .run, "sit": .sit, "loading": .loading,
        "lieDown": .sleep, "sleep": .sleep, "wake": .wake, "pawLeft": .leftPaw,
        "pawRight": .rightPaw, "pawBoth": .bothPaws, "spinFall": .fall, "purr360": .purr,
        "stretch": .stretch, "meow": .meow, "roll": .roll, "drag": .drag
    ]

    static func animator(_ clip: String, _ progress: Float, _ duration: Float, _ heading: Float) -> Animator {
        let act = actions[clip]!
        let a = Animator()
        a.heading = heading
        a.gait = act == .run ? 2.6 : 1.6
        a.play(act)
        let cycle = act == .run || act == .walk || act == .drag ? 1 / a.gait : duration
        a.seek((clip == "sleep" ? 1 : 0) + progress * (act.duration ?? cycle))
        return a
    }
}
