import SwiftUI
import UsageKit

enum Palette {
    static let ink = Color(red: 0.025, green: 0.15, blue: 0.18)
    static let mint = Color(red: 0.35, green: 0.93, blue: 0.75)
    static let tide = Color(red: 0.025, green: 0.49, blue: 0.44)
    static let gold = Color(red: 1.0, green: 0.76, blue: 0.37)
    static let coral = Color(red: 1.0, green: 0.49, blue: 0.40)

    static func balance(_ fraction: Double) -> Color {
        fraction <= 0.1 ? coral : fraction <= 0.25 ? gold : mint
    }
}

struct Amount {
    var number: String
    var unit: String

    init(_ gb: Double) {
        let scale: Double = gb == 0 || gb >= 1 ? 1 : gb >= 0.001 ? 1_000 : 1_000_000
        unit = scale == 1 ? "GB" : scale == 1_000 ? "MB" : "KB"
        number = (gb * scale).formatted(.number.precision(.fractionLength(0...2)))
    }

    var text: String { "\(number) \(unit)" }
}

extension Usage {
    var renewalLabel: String {
        var style = Date.FormatStyle.dateTime.day().month(.abbreviated)
        style.timeZone = Self.calendar.timeZone
        return renewal.formatted(style)
    }

    var percentage: String { fraction.formatted(.percent.precision(.fractionLength(0))) }
}

struct BalanceRing: View {
    let fraction: Double
    var compact = false

    var body: some View {
        GeometryReader { proxy in
            let size = min(proxy.size.width, proxy.size.height)
            let width = size * (compact ? 0.082 : 0.059)
            let tint = Palette.balance(fraction)
            ZStack {
                Circle().stroke(.white.opacity(0.13), lineWidth: width)
                if fraction > 0 {
                    Circle().trim(from: 0, to: fraction)
                        .stroke(AngularGradient(colors: [tint.opacity(0.53), tint, tint],
                                                center: .center, startAngle: .zero, endAngle: .degrees(360 * fraction)),
                                style: StrokeStyle(lineWidth: width, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    Circle().fill(Color.white)
                        .frame(width: width * 0.56, height: width * 0.56)
                        .offset(y: -(size - width) / 2)
                        .rotationEffect(.degrees(360 * fraction))
                }
            }
            .padding(width / 2)
            .frame(width: size, height: size)
            .position(x: proxy.size.width / 2, y: proxy.size.height / 2)
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }
}
