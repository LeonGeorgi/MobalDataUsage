import SwiftUI
import WidgetKit
import UsageKit

enum BalanceDesign: String, CaseIterable {
    case gauge = "Gauge"
    case fuji = "Fuji"
}

private extension Color {
    init(rgb: Int) {
        self.init(.sRGB, red: Double((rgb >> 16) & 255) / 255,
                  green: Double((rgb >> 8) & 255) / 255, blue: Double(rgb & 255) / 255)
    }
}

struct WidgetArtwork: View {
    let design: BalanceDesign
    let fraction: Double
    let wide: Bool

    var body: some View {
        switch design {
        case .gauge:
            LinearGradient(colors: [Color(rgb: 0x27292b), Color(rgb: 0x121315)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
        case .fuji:
            FujiScene(light: FujiLight(fraction: fraction, wide: wide), wide: wide)
        }
    }
}

private struct FujiScene: View {
    let light: FujiLight
    let wide: Bool

    var body: some View {
        GeometryReader { proxy in
            let w = proxy.size.width
            let h = proxy.size.height
            let x = w * CGFloat(light.sunX)
            let sunlight = Color(rgb: light.sunlight)
            let landscape = Color(rgb: light.landscape)
            ZStack(alignment: .topLeading) {
                LinearGradient(stops: [
                    .init(color: Color(rgb: light.skyTop), location: 0),
                    .init(color: Color(rgb: light.skyMiddle), location: 0.46),
                    .init(color: Color(rgb: light.horizon), location: 0.714)
                ], startPoint: .top, endPoint: .bottom)
                Image("FujiStars").renderingMode(.original).resizable()
                    .opacity(light.stars)
                Image("FujiSun").renderingMode(.original).resizable()
                    .frame(width: h * 0.30, height: h * 0.30)
                    .colorMultiply(sunlight)
                    .opacity(light.sunVisibility)
                    .position(x: x, y: h * CGFloat(light.sunY))

                // The small tile shows columns 900...1900 of the 2200-unit panorama.
                // Drawing the ridges after the sun lets the disk set behind the mountain.
                Image("FujiTerrain").renderingMode(.original).resizable()
                    .frame(width: wide ? w : w * 2.2, height: h)
                    .colorMultiply(landscape)
                    .offset(x: wide ? 0 : -w * 0.9)
                Image("FujiReflection").renderingMode(.original).resizable()
                    .frame(width: h * 0.30, height: h * 0.18)
                    .colorMultiply(sunlight)
                    .opacity(0.87 * light.sunVisibility)
                    .position(x: min(x, w * (wide ? 0.61 : 0.46)), y: h * 0.91)
                Image("FujiPine").renderingMode(.original).resizable()
                    .frame(width: h * 0.322, height: h * 0.362)
                    .colorMultiply(landscape)
                    .offset(x: -h * 0.016, y: h * 0.638)
            }
            .frame(width: w, height: h, alignment: .topLeading)
            .clipped()
        }
        .accessibilityHidden(true)
    }
}

/// The SVG track and the value stroke share a radius of 462 and a stroke of 76 per 1000 units.
struct AllowanceGauge: View {
    let fraction: Double
    let fullColor: Bool

    private var colors: [Color] {
        if !fullColor { return [.primary, .primary] }
        if fraction <= 0.25 { return [Color(rgb: 0xff8729), Color(rgb: 0xffcc49)] }
        return [Color(rgb: 0x21b8bc), Palette.mint]
    }

    var body: some View {
        GeometryReader { proxy in
            let d = min(proxy.size.width, proxy.size.height)
            let line = d * 0.076
            ZStack {
                if fullColor {
                    Image("GaugeTrack").renderingMode(.original).resizable()
                } else {
                    Circle().trim(from: 0, to: 0.75)
                        .stroke(.primary.opacity(0.2), style: StrokeStyle(lineWidth: line, lineCap: .round))
                        .padding(line / 2)
                        .rotationEffect(.degrees(135))
                }
                if fraction > 0 {
                    Circle().trim(from: 0, to: 0.75 * CGFloat(fraction))
                        .stroke(AngularGradient(colors: colors, center: .center,
                                                startAngle: .zero, endAngle: .degrees(270 * fraction)),
                                style: StrokeStyle(lineWidth: line, lineCap: .round))
                        .padding(line / 2)
                        .rotationEffect(.degrees(135))
                        .widgetAccentable()
                }
            }
            .frame(width: d, height: d)
        }
        .accessibilityHidden(true)
    }
}
