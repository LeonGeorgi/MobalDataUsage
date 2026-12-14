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
        Key(fraction: 0.37, x: 0.54, y: 0.578, top: 0x082d43, middle: 0x184e65,
            horizon: 0xffae67, land: 0xffceb8, sun: 0xffc56d),
        Key(fraction: 0.50, x: 0.655, y: 0.505, top: 0x073147, middle: 0x195568,
            horizon: 0xffce80, land: 0xffdfc4, sun: 0xffd975),
        Key(fraction: 0.60, x: 0.715, y: 0.46, top: 0x073348, middle: 0x165b72,
            horizon: 0xdfd09e, land: 0xffe6ce, sun: 0xffe293),
        Key(fraction: 0.72, x: 0.765, y: 0.393, top: 0x063449, middle: 0x12627e,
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
        let span = b.fraction - a.fraction
        let t = (f - a.fraction) / span

        // Adjacent cubic Béziers share a tangent in allowance space, even when
        // their percentage ranges differ. At either end use the one-sided slope.
        func position(_ axis: KeyPath<Key, Double>) -> Double {
            let before = keys[max(0, i - 2)]
            let after = keys[min(keys.count - 1, i + 1)]
            let start = a[keyPath: axis]
            let end = b[keyPath: axis]
            let slopeA = (end - before[keyPath: axis]) / (b.fraction - before.fraction)
            let slopeB = (after[keyPath: axis] - start) / (after.fraction - a.fraction)
            let c1 = start + slopeA * span / 3
            let c2 = end - slopeB * span / 3
            let u = 1 - t
            return u * u * u * start + 3 * u * u * t * c1
                + 3 * u * t * t * c2 + t * t * t * end
        }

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

        let x = position(\.x)
        sunX = wide ? 0.22 + x * 0.74 : x
        sunY = position(\.y)
        sunVisibility = min(1, f / 0.075)
        stars = max(0, 1 - f / 0.1)
        skyTop = blend(a.top, b.top)
        skyMiddle = blend(a.middle, b.middle)
        horizon = blend(a.horizon, b.horizon)
        landscape = blend(a.land, b.land)
        sunlight = blend(a.sun, b.sun)
    }
}
