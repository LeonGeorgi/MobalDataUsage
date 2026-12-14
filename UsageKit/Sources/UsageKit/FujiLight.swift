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

    private struct ColorKey {
        let fraction: Double
        let top, middle, horizon, land, sun: Int
    }

    private static let colors = [
        ColorKey(fraction: 0, top: 0x041124, middle: 0x0c2d50,
            horizon: 0x38749b, land: 0x5794c1, sun: 0xff9e60),
        ColorKey(fraction: 0.13, top: 0x0a263c, middle: 0x194663,
            horizon: 0xff774c, land: 0xffb6aa, sun: 0xffa354),
        ColorKey(fraction: 0.37, top: 0x082d43, middle: 0x184e65,
            horizon: 0xffae67, land: 0xffceb8, sun: 0xffc56d),
        ColorKey(fraction: 0.50, top: 0x073147, middle: 0x195568,
            horizon: 0xffce80, land: 0xffdfc4, sun: 0xffd975),
        ColorKey(fraction: 0.60, top: 0x073348, middle: 0x165b72,
            horizon: 0xdfd09e, land: 0xffe6ce, sun: 0xffe293),
        ColorKey(fraction: 0.72, top: 0x063449, middle: 0x12627e,
            horizon: 0xb6d2bd, land: 0xffefda, sun: 0xffedb5),
        ColorKey(fraction: 1, top: 0x063456, middle: 0x086a90,
            horizon: 0x83ddd1, land: 0xffffff, sun: 0xffffe0)
    ]

    // Tangents are derivatives with respect to the remaining fraction.
    // Keep the sunset below 37% and use one uninterrupted arc above it.
    private typealias Point = SIMD2<Double>
    private static let path: [(fraction: Double, point: Point, tangent: Point)] = [
        (0,    Point(0.22, 0.75),  Point(0.07, -0.10) / 0.13),
        (0.13, Point(0.29, 0.65),  Point(0.32, -0.172) / 0.37),
        (0.37, Point(0.54, 0.578), Point(0.365, -0.145) / 0.37),
        (1,    Point(0.84, 0.28),  Point(0.14, -0.36))
    ]

    private static func sunPosition(at fraction: Double) -> Point {
        let i = path.dropFirst().firstIndex { fraction <= $0.fraction } ?? path.count - 1
        let a = path[i - 1]
        let b = path[i]
        let span = b.fraction - a.fraction
        let t = (fraction - a.fraction) / span
        let u = 1 - t
        let c1 = a.point + a.tangent * (span / 3)
        let c2 = b.point - b.tangent * (span / 3)
        let left = a.point * (u * u * u) + c1 * (3 * u * u * t)
        let right = c2 * (3 * u * t * t) + b.point * (t * t * t)
        return left + right
    }

    public init(fraction: Double, wide: Bool) {
        let f = fraction.isFinite ? min(1, max(0, fraction)) : 0
        let keys = Self.colors
        let i = keys.dropFirst().firstIndex { f <= $0.fraction } ?? keys.count - 1
        let a = keys[i - 1]
        let b = keys[i]
        let span = b.fraction - a.fraction
        let t = (f - a.fraction) / span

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

        let sun = Self.sunPosition(at: f)
        sunX = wide ? 0.22 + sun.x * 0.74 : sun.x
        sunY = sun.y
        sunVisibility = min(1, f / 0.075)
        stars = max(0, 1 - f / 0.1)
        skyTop = blend(a.top, b.top)
        skyMiddle = blend(a.middle, b.middle)
        horizon = blend(a.horizon, b.horizon)
        landscape = blend(a.land, b.land)
        sunlight = blend(a.sun, b.sun)
    }
}
