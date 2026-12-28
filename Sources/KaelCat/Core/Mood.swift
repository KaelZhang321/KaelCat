import Foundation

/// Hidden, pressure-free mood model (never surfaced as numeric levels).
/// Petting, yarn play and near-cat clicks lift mood and reset loneliness; time apart
/// slowly drifts it back to calm and, after long neglect, to a sleepy low state.
final class MoodModel {
    private(set) var value: Double = 66.0 // internal [0, 100]
    private(set) var sinceAttention: Double = 0

    var isHigh: Bool { value >= 78 }
    var isLonely: Bool { value < 32 && sinceAttention > 480 }

    func recordPet(dt: Double) {
        guard dt.isFinite, dt > 0 else { return }
        sinceAttention = 0
        value = min(100, value + min(dt, 0.2) * 5.0)
    }

    func recordPlay(bonus: Double) {
        guard bonus.isFinite else { return }
        sinceAttention = 0
        value = min(100, value + max(0, bonus))
    }

    func recordClick() {
        sinceAttention = 0
        value = min(100, value + 2.5)
    }

    func tick(dt rawDt: Double, enabled: Bool) {
        let dt = rawDt.isFinite ? max(0, min(rawDt, 5.0)) : 0.016
        sinceAttention += dt
        guard enabled else { return }
        let target: Double
        if sinceAttention < 600 { target = 68 } else if sinceAttention < 2400 { target = 46 } else { target = 20 }
        let tau = 420.0 // ~7 min exponential time constant
        value += (target - value) * (1.0 - exp(-dt / tau))
        value = max(0, min(100, value))
    }

    func label(lang: Int) -> String {
        let zh = lang <= 1
        if value >= 78 { return zh ? "心情：很亲人" : "Mood: affectionate" }
        if value >= 50 { return zh ? "心情：平静舒服" : "Mood: content" }
        if value >= 32 { return zh ? "心情：有点无聊" : "Mood: a little bored" }
        return zh ? "心情：安静打盹" : "Mood: drowsy"
    }
}
