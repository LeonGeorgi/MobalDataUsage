import SwiftUI
import UsageKit

struct BalanceView: View {
    let usage: Usage
    let now: Date

    var body: some View {
        VStack(spacing: 16) {
            VStack(spacing: 22) {
                HStack {
                    Label("Mobal", systemImage: "simcard.fill").fontWeight(.semibold)
                    Spacer()
                    Text(usage.percentage)
                        .monospacedDigit().fontWeight(.bold)
                        .foregroundStyle(Palette.balance(usage.fraction))
                }
                ZStack {
                    BalanceRing(fraction: usage.fraction)
                    VStack(spacing: 4) {
                        let amount = Amount(usage.remainingGB)
                        Text(amount.number)
                            .font(.system(size: 54, weight: .bold, design: .rounded))
                            .monospacedDigit().contentTransition(.numericText())
                            .lineLimit(1).minimumScaleFactor(0.5)
                        Text(amount.unit).font(.headline)
                        Text("Remaining").font(.subheadline).foregroundStyle(.white.opacity(0.75))
                    }
                    .frame(maxWidth: 174)
                }
                .frame(maxWidth: 240)
                .accessibilityElement(children: .combine)
                HStack {
                    metric("Used", Amount(usage.usedGB).text)
                    Spacer()
                    metric("Allowance", Amount(usage.totalGB).text)
                }
            }
            .padding(24)
            .foregroundStyle(.white)
            .background(LinearGradient(colors: [Palette.ink, Color(red: 0.025, green: 0.24, blue: 0.26)],
                                       startPoint: .topLeading, endPoint: .bottomTrailing),
                        in: RoundedRectangle(cornerRadius: 32, style: .continuous))
            .privacySensitive()

            if let daily = usage.dailyBudget(at: now) {
                VStack(spacing: 15) {
                    stat("Renews", icon: "calendar", value: usage.renewalLabel)
                    Divider()
                    stat("Days left", icon: "hourglass", value: String(usage.daysLeft(at: now)))
                    Divider()
                    stat("Daily budget", icon: "chart.bar.fill", value: Amount(daily).text)
                }
                .padding(20)
                .background(Color(uiColor: .secondarySystemGroupedBackground),
                            in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            } else {
                Text("The billing period has ended. Refresh for your new balance.")
                    .font(.subheadline)
            }

            VStack(spacing: 5) {
                if usage.isStale(at: now) {
                    Label("Last known balance", systemImage: "clock.badge.exclamationmark")
                        .fontWeight(.medium)
                }
                HStack(spacing: 5) {
                    Text("As of")
                    Text(usage.asOf.formatted(date: .abbreviated, time: .shortened))
                }
                Text("Renewal and daily budget use Japan time.")
            }
            .font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center)
        }
    }

    private func metric(_ label: LocalizedStringKey, _ value: String) -> some View {
        VStack(spacing: 4) {
            Text(label).font(.subheadline).foregroundStyle(.white.opacity(0.75))
            Text(value).font(.headline).monospacedDigit()
        }.accessibilityElement(children: .combine)
    }

    private func stat(_ label: LocalizedStringKey, icon: String, value: String) -> some View {
        HStack {
            Image(systemName: icon).foregroundStyle(.secondary).frame(width: 22)
            Text(label)
            Spacer()
            Text(value).fontWeight(.semibold).monospacedDigit()
        }.accessibilityElement(children: .combine)
    }
}
