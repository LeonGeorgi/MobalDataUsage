import Foundation

/// Normalized positions and sRGB tints for the hand-drawn layers.
/// The sun follows the remaining allowance, independently of the local clock.
public struct FujiLight: Sendable {
    public let sunX: Double
    public let sunY: Double
    public let sunVisibility: Double
    public let stars: Double
    public let skyTop: Int
    public let skyMiddle: Int
    public let horizon: Int
    public let landscape: Int
    public let sunlight: Int

    private struct Key {
        let fraction, x, y: Double
        let top, middle, horizon, land, sun: Int
    }

    private static let keys = [
        Key(fraction: 0, x: 0.22, y: 0.75, top: 0x041124, middle: 0x0c2d50,
            horizon: 0x38749b, land: 0x5794c1, sun: 0xff9e60),
        Key(fraction: 0.13, x: 0.29, y: 0.65, top: 0x0a263c, middle: 0x194663,
            horizon: 0xff774c, land: 0xffb6aa, sun: 0xffa354),
        Key(fraction: 0.37, x: 0.54, y: 0.583, top: 0x082d43, middle: 0x184e65,
            horizon: 0xffae67, land: 0xffceb8, sun: 0xffc56d),
        Key(fraction: 0.50, x: 0.625, y: 0.505, top: 0x073147, middle: 0x195568,
            horizon: 0xffce80, land: 0xffdfc4, sun: 0xffd975),
        Key(fraction: 0.60, x: 0.708, y: 0.483, top: 0x073348, middle: 0x165b72,
            horizon: 0xdfd09e, land: 0xffe6ce, sun: 0xffe293),
        Key(fraction: 0.72, x: 0.765, y: 0.37, top: 0x063449, middle: 0x12627e,
            horizon: 0xb6d2bd, land: 0xffefda, sun: 0xffedb5),
        Key(fraction: 1, x: 0.84, y: 0.28, top: 0x063456, middle: 0x086a90,
            horizon: 0x83ddd1, land: 0xffffff, sun: 0xffffe0)
    ]

    public init(fraction: Double, wide: Bool) {
        let f = fraction.isFinite ? min(1, max(0, fraction)) : 0
        let keys = Self.keys
        let i = keys.dropFirst().firstIndex { f <= $0.fraction } ?? keys.count - 1
        let a = keys[i - 1]
        let b = keys[i]
        let t = (f - a.fraction) / (b.fraction - a.fraction)
        func mix(_ a: Double, _ b: Double) -> Double { a + (b - a) * t }
        func blend(_ a: Int, _ b: Int) -> Int {
            var value = 0
            for shift in [16, 8, 0] {
                let left = Double((a >> shift) & 255)
                let right = Double((b >> shift) & 255)
                value |= Int(mix(left, right).rounded()) << shift
            }
            return value
        }

        let x = mix(a.x, b.x)
        sunX = wide ? 0.22 + x * 0.74 : x
        sunY = mix(a.y, b.y)
        sunVisibility = min(1, f / 0.075)
        stars = max(0, 1 - f / 0.1)
        skyTop = blend(a.top, b.top)
        skyMiddle = blend(a.middle, b.middle)
        horizon = blend(a.horizon, b.horizon)
        landscape = blend(a.land, b.land)
        sunlight = blend(a.sun, b.sun)
    }
}
