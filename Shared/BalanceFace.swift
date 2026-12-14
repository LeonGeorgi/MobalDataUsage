import SwiftUI
import UsageKit
import WidgetKit

/// Used by the extension and the in-app preview. Only a real widget gets an AppIntent.
struct BalanceFace: View {
    let design: BalanceDesign
    let data: Usage
    let now: Date
    let issue: UpdateIssue?
    let wide: Bool
    var fullColor = true
    var preview = false

    private var needsLogin: Bool { issue == .signIn }
    private var stale: Bool { issue != nil || data.isStale(at: now) }
    private var tint: Color {
        guard fullColor else { return .primary }
        if design == .fuji { return Color(red: 0.72, green: 0.98, blue: 0.82) }
        return data.fraction <= 0.25 ? Palette.gold : Palette.mint
    }

    var body: some View {
        GeometryReader { proxy in
            let w = proxy.size.width
            let h = proxy.size.height
            ZStack(alignment: .topLeading) {
                switch design {
                case .gauge:
                    dial(width: w, height: h)
                case .fuji:
                    readout(width: w, height: h)
                }
                header(height: h)
                    .frame(width: w, height: h * 0.23)
            }
            .frame(width: w, height: h, alignment: .topLeading)
            .foregroundStyle(fullColor ? Color.white : Color.primary)
            .lineLimit(1)
            .minimumScaleFactor(0.5)
        }
    }

    private func header(height h: CGFloat) -> some View {
        HStack(spacing: 4) {
            Text("Mobal")
                .font(.system(size: h * 0.08, weight: .semibold))
                .padding(.leading, h * 0.08)
            Spacer(minLength: 0)
            if needsLogin {
                Label("Sign in again", systemImage: "lock.fill")
                    .font(.system(size: h * 0.068, weight: .semibold))
                    .padding(.trailing, h * 0.08)
            } else if preview {
                refreshLabel(height: h).accessibilityHidden(true)
            } else {
                Button(intent: RefreshUsage()) {
                    refreshLabel(height: h)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Refresh")
                .accessibilityValue(Text(data.asOf.formatted(date: .abbreviated, time: .shortened)))
            }
        }
    }

    private func refreshLabel(height h: CGFloat) -> some View {
        HStack(spacing: h * 0.025) {
            Image(systemName: "arrow.clockwise")
                .font(.system(size: h * 0.085, weight: .semibold))
            if design == .fuji { timestamp(height: h) }
        }
        .padding(.leading, 6)
        .padding(.trailing, h * 0.08)
        .frame(minWidth: 36, minHeight: h * 0.23)
        .contentShape(Rectangle())
    }

    private func timestamp(height h: CGFloat) -> some View {
        HStack(spacing: 3) {
            if stale { Image(systemName: "exclamationmark.circle.fill") }
            if Calendar.current.isDate(data.asOf, inSameDayAs: now) {
                Text(data.asOf, style: .time)
            } else {
                Text(data.asOf, style: .date)
            }
        }
        .font(.system(size: h * 0.072, weight: .semibold))
        .monospacedDigit()
        .accessibilityLabel(stale ? Text("Last known balance") : Text("As of"))
        .accessibilityValue(Text(data.asOf.formatted(date: .abbreviated, time: .shortened)))
    }

    private func amount(_ size: CGFloat) -> some View {
        Text(Amount(data.remainingGB).text)
            .font(.system(size: size, weight: .bold))
            .tracking(-size * 0.035)
            .accessibilityLabel("Remaining")
            .accessibilityValue(Amount(data.remainingGB).text)
    }

    private func readout(width w: CGFloat, height h: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            amount(h * 0.184)
                .frame(width: wide ? w * 0.51 : w * 0.56, height: h * 0.205, alignment: .leading)
            Text("\(data.percentage) left")
                .font(.system(size: h * 0.084, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: w * 0.40, height: h * 0.1, alignment: .leading)
                .widgetAccentable()
        }
        .shadow(color: .black.opacity(fullColor ? 0.18 : 0), radius: 2, y: 1)
        .offset(x: h * 0.08, y: h * 0.221)
    }

    @ViewBuilder private func dial(width w: CGFloat, height h: CGFloat) -> some View {
        let center = wide ? h * 0.55 : w / 2
        let size = h * (wide ? 0.81 : 0.79)
        AllowanceGauge(fraction: data.fraction, fullColor: fullColor)
            .frame(width: size, height: size)
            .position(x: center, y: h * 0.57)
        VStack(spacing: 0) {
            amount(h * 0.174)
            Text(data.percentage)
                .font(.system(size: h * 0.12, weight: .bold, design: .rounded))
                .foregroundStyle(tint)
                .widgetAccentable()
        }
        .frame(width: size * 0.76)
        .position(x: center, y: h * 0.554)
        timestamp(height: h)
            .opacity(0.78)
            .frame(width: size * 0.62)
            .position(x: center, y: h * 0.89)
        if wide {
            VStack(alignment: .leading, spacing: h * 0.067) {
                metric("Allowance", Amount(data.totalGB).text)
                metric("Renews", data.renewalLabel)
            }
            .frame(width: w - h * 1.21, alignment: .leading)
            .position(x: (w + h * 0.99) / 2, y: h * 0.559)
        }
    }

    private func metric(_ title: LocalizedStringKey, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title).font(.caption).opacity(0.75)
            Text(value).font(.headline)
        }.accessibilityElement(children: .combine)
    }
}
