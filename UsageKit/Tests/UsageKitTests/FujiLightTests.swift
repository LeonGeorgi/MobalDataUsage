import Testing
@testable import UsageKit

@Test func theSunSetsAsTheAllowanceIsUsed() {
    for wide in [true, false] {
        var previous = FujiLight(fraction: 1, wide: wide)
        #expect(previous.sunVisibility == 1)
        #expect(previous.stars == 0)
        for point in (0..<1000).reversed() {
            let light = FujiLight(fraction: Double(point) / 1000, wide: wide)
            #expect(light.sunX < previous.sunX)
            #expect(light.sunY > previous.sunY)
            #expect(light.sunVisibility <= previous.sunVisibility)
            #expect(light.stars >= previous.stars)
            #expect(light.sunY - previous.sunY < 0.002)
            #expect(previous.sunX - light.sunX < 0.002)
            previous = light
        }
        #expect(previous.sunVisibility == 0)
        #expect(previous.stars == 1)
    }
}

@Test func sunVelocityIsContinuousAcrossKeyframes() {
    let step = 0.00001
    for wide in [false, true] {
        for fraction in [0.13, 0.37, 0.50, 0.60, 0.72] {
            let before = FujiLight(fraction: fraction - step, wide: wide)
            let at = FujiLight(fraction: fraction, wide: wide)
            let after = FujiLight(fraction: fraction + step, wide: wide)
            let incoming = ((at.sunX - before.sunX) / step, (at.sunY - before.sunY) / step)
            let outgoing = ((after.sunX - at.sunX) / step, (after.sunY - at.sunY) / step)
            #expect(abs(incoming.0 - outgoing.0) < 0.001)
            #expect(abs(incoming.1 - outgoing.1) < 0.001)
        }
    }
}

@Test func theSunClearsTheSmallWidgetText() {
    for point in 0...1000 {
        let light = FujiLight(fraction: Double(point) / 1000, wide: false)
        let left = light.sunX - 0.049
        let top = light.sunY - 0.049
        #expect(top > 0.21)
        #expect(left > 0.64 || top > 0.426)
        #expect(left > 0.48 || top > 0.526)
    }
}

@Test func daylightClampsAndResets() {
    let full = FujiLight(fraction: 1, wide: false)
    let night = FujiLight(fraction: 0, wide: false)
    #expect(FujiLight(fraction: 1.2, wide: false).skyTop == full.skyTop)
    #expect(FujiLight(fraction: -0.1, wide: false).skyTop == night.skyTop)
    #expect(FujiLight(fraction: .nan, wide: false).sunVisibility == 0)
    #expect(full.skyTop != night.skyTop)
    #expect(FujiLight(fraction: 0.5, wide: false).sunY == 0.505)
    #expect(FujiLight(fraction: 0.13, wide: false).sunY == 0.65)
}
