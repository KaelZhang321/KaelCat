import CoreGraphics
import Foundation

/// Pure, deterministic mouse gesture detector: recognizes repeated circular cursor motion
/// followed by a brief stop, and rapid left-right shaking. Never touches key content.
struct MouseGestureTracker {
    enum Event {
        case circleSpinStop
        case mouseShake
    }

    private var samples: [(t: Double, x: Double, y: Double)] = []
    private var latchedCircle = false
    private var stillSince: Double = -1
    private var lastCircleFireAt: Double = -100
    private var lastShakeFireAt: Double = -100

    mutating func reset() {
        samples.removeAll(keepingCapacity: true)
        latchedCircle = false
        stillSince = -1
    }

    mutating func step(now: Double, point: CGPoint) -> Event? {
        guard now.isFinite, point.x.isFinite, point.y.isFinite else { return nil }
        if let last = samples.last, now < last.t { reset() }
        if let last = samples.last, now - last.t < 0.012 {
            // Still update endpoint to latest position without dense duplicates.
            samples[samples.count - 1] = (last.t, point.x, point.y)
        } else {
            samples.append((now, point.x, point.y))
        }
        samples.removeAll { now - $0.t > 1.75 }

        // --- Circle spin detection ---
        if latchedCircle {
            if now - lastCircleFireAt > 2.6 { latchedCircle = false }
        } else if samples.count >= 10, now - lastCircleFireAt > 1.5 {
            let win = samples.filter { now - $0.t <= 1.6 }
            if win.count >= 10 {
                let n = Double(win.count)
                let cx = win.reduce(0.0) { $0 + $1.x } / n
                let cy = win.reduce(0.0) { $0 + $1.y } / n
                var meanR = 0.0
                for s in win { meanR += hypot(s.x - cx, s.y - cy) }
                meanR /= n
                var signedAngle = 0.0
                var absAngle = 0.0
                for i in 1..<win.count {
                    let dt = win[i].t - win[i - 1].t
                    if dt <= 0 || dt > 0.18 { continue }
                    let ax = win[i - 1].x - cx, ay = win[i - 1].y - cy
                    let bx = win[i].x - cx, by = win[i].y - cy
                    if hypot(ax, ay) < 12 || hypot(bx, by) < 12 { continue }
                    let da = atan2(ax * by - ay * bx, ax * bx + ay * by)
                    if abs(da) < 2.2 {
                        signedAngle += da
                        absAngle += abs(da)
                    }
                }
                let revolutions = abs(signedAngle) / (2 * Double.pi)
                let consistency = absAngle > 0.01 ? abs(signedAngle) / absAngle : 0
                // Recent cursor speed over last ~0.16s
                let recent = win.first { now - $0.t <= 0.20 } ?? win[0]
                let span = max(0.016, now - recent.t)
                let speed = hypot(point.x - recent.x, point.y - recent.y) / span
                if revolutions >= 2.0 && meanR >= 22 && consistency >= 0.62 {
                    if speed < 95 {
                        if stillSince < 0 { stillSince = now }
                        if now - stillSince >= 0.22 {
                            latchedCircle = true
                            lastCircleFireAt = now
                            stillSince = -1
                            return .circleSpinStop
                        }
                    } else {
                        stillSince = -1
                    }
                } else {
                    stillSince = -1
                }
            }
        }

        // --- Rapid horizontal shake detection (within last 1.0s) ---
        if now - lastShakeFireAt > 5.0 {
            let win = samples.filter { now - $0.t <= 1.0 }
            if win.count >= 10 {
                var extrema: [Double] = [win[0].x]
                var dir = 0 // 1 rising, -1 falling
                var extremeX = win[0].x
                for i in 1..<win.count {
                    let x = win[i].x
                    if dir == 0 {
                        if x - extremeX >= 22 { dir = 1; extremeX = x }
                        else if extremeX - x >= 22 { dir = -1; extremeX = x }
                        else if x > extremeX { extremeX = x }
                        continue
                    }
                    if dir == 1 {
                        if x >= extremeX { extremeX = x }
                        else if extremeX - x >= 22 {
                            extrema.append(extremeX)
                            dir = -1
                            extremeX = x
                        }
                    } else {
                        if x <= extremeX { extremeX = x }
                        else if x - extremeX >= 22 {
                            extrema.append(extremeX)
                            dir = 1
                            extremeX = x
                        }
                    }
                }
                // Require meaningful peak-to-peak swing (>=45pt) between turns and >=6 turns in 1s.
                var strongTurns = 0
                for i in 1..<extrema.count where abs(extrema[i] - extrema[i - 1]) >= 45 {
                    strongTurns += 1
                }
                if strongTurns >= 5 {
                    lastShakeFireAt = now
                    return .mouseShake
                }
            }
        }
        return nil
    }
}
