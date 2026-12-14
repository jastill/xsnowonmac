import Foundation

/// Shared wind, so every screen blows the same way.
final class Weather {
    /// Horizontal wind in points per second (positive blows to the right).
    private(set) var wind: CGFloat = 0
    var enabled = true

    private var target: CGFloat = 0
    private var untilNextChange: Double = 5
    private var blastTime: Double = 0

    var isBlasting: Bool { blastTime > 0 }

    func update(dt: Double) {
        untilNextChange -= dt
        if blastTime > 0 {
            blastTime -= dt
            if blastTime <= 0 { target = 0; untilNextChange = Double.random(in: 4...8) }
        } else if !enabled {
            target = 0
        } else if untilNextChange <= 0 {
            if abs(target) < 40 && Double.random(in: 0...1) < 0.45 {
                // A gust: strong and short.
                target = CGFloat.random(in: 90...170) * (Bool.random() ? 1 : -1)
                untilNextChange = Double.random(in: 3...7)
            } else {
                // A gentle breeze.
                target = CGFloat.random(in: -25...25)
                untilNextChange = Double.random(in: 8...20)
            }
        }
        wind += (target - wind) * CGFloat(min(1, dt * 0.8))
    }

    /// A storm-force blast for a few seconds, used to blow the snow away.
    func blast(direction: CGFloat) {
        wind = direction * 450
        target = direction * 350
        blastTime = 3
    }
}
