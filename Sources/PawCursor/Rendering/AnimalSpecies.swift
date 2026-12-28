import Foundation

// Placeholder hooks for species whose bodies arrive in later port phases
// (hamsters, mustelids, perching birds/ducks, wild snakes/geckos/frogs/
// insects, milk frog). Enabled gallery ids 16..34 do not reach these paths.
extension Cat {
    func hamsterPose() {}
    func hamsterTail() {}
    func hamsterTorso() {
        drawSpine()
        for n in 0..<4 { drawLeg(n) }
    }
    func hamsterFeet() {}
    func snack() {}
    func hamsterFace() { faceParts() }
    func hamsterMask(_ x: Double, _ y: Double, _ z: Double) -> UInt32 { return fur }
    func hamsterBodyInk(_ q: V) -> UInt32 { return fur }
    func felt(_ d: Double, _ width: Double) -> Double { return Ease.ramp(d, 1.0 + width * 0.5, 1.0 - width * 0.5) }

    func mustelidBody() {
        drawSpine()
        for n in 0..<4 { drawLeg(n) }
        faceParts()
    }
    func mustelidMask(_ x: Double, _ y: Double, _ z: Double) -> UInt32 { return fur }
    func mustelidBodyInk(_ q: V) -> UInt32 { return fur }

    func perchBody() {
        furTail()
        drawSpine()
        for n in 0..<4 { drawLeg(n) }
    }
    func perchFace() { faceParts() }
    func perchMask(_ x: Double, _ y: Double, _ z: Double) -> UInt32 { return fur }
    func perchInk(_ q: V, _ id: Int, _ light: Double) -> UInt32 { return velvet(fur, light) }

    func duckBody() {
        furTail()
        drawSpine()
        for n in 0..<4 { drawLeg(n) }
    }
    func duckFace() { faceParts() }
    func duckMask(_ x: Double, _ y: Double, _ z: Double) -> UInt32 { return fur }
    func duckTorsoInk(_ q: V) -> UInt32 { return fur }
    func duckLimbInk(_ id: Int, _ q: V) -> UInt32 { return fur }
    func duckBillInk(_ q: V) -> UInt32 { return footPaint }

    func wildSolve() {}
    func wildBuild() {}
    func wildCollar(_ center: inout V, _ collar: inout Axes, _ width: inout Double, _ r: inout Double) {}
    func wildPaint(_ q: V, _ id: Int, _ shade: Double) -> UInt32 { return velvet(fur, shade) }
}