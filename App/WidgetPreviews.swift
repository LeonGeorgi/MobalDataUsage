import SwiftUI
import UsageKit

/// Purely local examples. The slider never writes to the connection or requests a refresh.
struct WidgetPreviews: View {
    @Environment(\.dismiss) private var dismiss
    @State private var wide = false
    @State private var percent = 50.0
    @State private var date = Date()

    private var sample: Usage {
        let plan = Usage.example(at: date)
        let remaining = plan.totalGB * percent / 100
        return Usage(remainingGB: remaining, usedGB: plan.totalGB - remaining,
                     totalGB: plan.totalGB, asOf: date, renewal: plan.renewal)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    Picker("Widget size", selection: $wide) {
                        Text("Small").tag(false)
                        Text("Medium").tag(true)
                    }.pickerStyle(.segmented)
                    ForEach(BalanceDesign.allCases, id: \.self) { design in
                        VStack(spacing: 6) {
                            BalanceFace(design: design, data: sample, now: date,
                                        issue: nil, wide: wide, preview: true)
                                .aspectRatio(wide ? 2.14 : 1, contentMode: .fit)
                                .frame(maxWidth: wide ? 378 : 178)
                                .background(WidgetArtwork(design: design, fraction: sample.fraction, wide: wide))
                                .clipShape(RoundedRectangle(cornerRadius: 33, style: .continuous))
                                .shadow(color: .black.opacity(0.12), radius: 6, y: 3)
                            Text(design.rawValue).font(.subheadline.weight(.medium))
                        }
                    }
                    Text("To add one, edit the Home Screen and look for Data Usage in the widget gallery.")
                        .foregroundStyle(.secondary).font(.footnote)
                        .multilineTextAlignment(.center)
                }
                .padding(20).frame(maxWidth: 420).frame(maxWidth: .infinity)
            }
            .background(Color(uiColor: .systemGroupedBackground).ignoresSafeArea())
            .safeAreaInset(edge: .bottom) {
                VStack(spacing: 7) {
                    HStack {
                        Text("Sample data").font(.subheadline)
                        Spacer()
                        Text(sample.percentage).font(.headline).monospacedDigit()
                    }
                    Slider(value: $percent, in: 0...100, step: 1)
                        .accessibilityLabel("Remaining")
                        .accessibilityValue(sample.percentage)
                }
                .padding(.horizontal, 24).padding(.vertical, 14)
                .frame(maxWidth: 420).frame(maxWidth: .infinity)
                .background(.regularMaterial)
            }
            .navigationTitle("Widget previews")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}
