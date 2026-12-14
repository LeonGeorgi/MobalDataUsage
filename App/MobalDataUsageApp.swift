import SwiftUI
import UsageKit
import WidgetKit

@main
struct MobalDataUsageApp: App {
    var body: some Scene {
        WindowGroup { Dashboard().tint(Palette.tide) }
    }
}

struct Dashboard: View {
    @Environment(\.scenePhase) private var phase
    @State private var snapshot = Snapshot.empty
    @State private var loaded = false
    @State private var refreshing = false
    @State private var connecting = false
    @State private var previewWidgets = false
    @State private var confirmDisconnect = false
    @State private var demo: Usage?
    @State private var removalFailed = false

    var body: some View {
        NavigationStack {
            Group {
                if !loaded {
                    ProgressView()
                } else if let usage = demo ?? snapshot.usage {
                    ScrollView {
                        VStack(spacing: 18) {
                            if demo != nil {
                                Label("Sample data", systemImage: "sparkles").font(.subheadline)
                            } else if let issue = snapshot.issue {
                                notice(issue)
                            }
                            TimelineView(.periodic(from: .now, by: 60)) { context in
                                BalanceView(usage: usage, now: context.date)
                            }
                            if demo != nil { connectButton }
                        }
                        .padding(.horizontal, 18)
                        .padding(.bottom)
                        .frame(maxWidth: 570)
                        .frame(maxWidth: .infinity)
                    }
                    .refreshable { if demo == nil { await update(force: true) } }
                } else if snapshot.issue == .storage {
                    ContentUnavailableView {
                        Label("Storage unavailable", systemImage: "lock.trianglebadge.exclamationmark")
                    } description: {
                        Text("Unlock your device or check the App Group and signing team in Xcode.")
                    } actions: {
                        Button("Retry") { Task { await update() } }
                        Button("Preview with sample data") { demo = .example(at: Date()) }
                    }
                } else {
                    welcome
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color(uiColor: .systemGroupedBackground).ignoresSafeArea())
            .navigationTitle("Data Usage")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if demo != nil {
                    ToolbarItem(placement: .topBarLeading) {
                        previewsButton
                    }
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Done") { demo = nil }
                    }
                } else if snapshot.usage != nil {
                    ToolbarItem(placement: .topBarLeading) {
                        Menu {
                            previewsButton
                            Button { connecting = true } label: {
                                Label("Reconnect or switch SIM", systemImage: "simcard.2")
                            }
                            Button(role: .destructive) { confirmDisconnect = true } label: {
                                Label("Disconnect", systemImage: "rectangle.portrait.and.arrow.right")
                            }
                        } label: { Label("Account", systemImage: "ellipsis.circle") }
                        .disabled(refreshing)
                    }
                    ToolbarItem(placement: .topBarTrailing) {
                        if refreshing {
                            ProgressView()
                        } else {
                            Button {
                                Task { await update(force: true) }
                            } label: { Label("Refresh", systemImage: "arrow.clockwise") }
                        }
                    }
                }
            }
            .sheet(isPresented: $previewWidgets) { WidgetPreviews() }
            .sheet(isPresented: $connecting) {
                PortalView { fresh in
                    snapshot = fresh
                    demo = nil
                    WidgetCenter.shared.reloadAllTimelines()
                }
            }
            .confirmationDialog("Remove this connection?", isPresented: $confirmDisconnect, titleVisibility: .visible) {
                Button("Disconnect", role: .destructive) {
                    Task {
                        do {
                            try await UsageStore.shared.disconnect()
                            snapshot = .empty
                            WidgetCenter.shared.reloadAllTimelines()
                        } catch { removalFailed = true }
                    }
                }
            } message: {
                Text("This removes the session and balance from this device. Your Mobal plan stays active.")
            }
            .alert("Couldn’t remove the connection", isPresented: $removalFailed) {
                Button("OK", role: .cancel) {}
            }
            .task { await update() }
            .onChange(of: phase) { _, state in
                if state == .active && !connecting { Task { await update() } }
            }
        }
    }

    private var previewsButton: some View {
        Button { previewWidgets = true } label: {
            Label("Widget previews", systemImage: "rectangle.grid.1x2")
        }
    }

    private var welcome: some View {
        ScrollView {
            VStack(spacing: 21) {
                ZStack {
                    RoundedRectangle(cornerRadius: 38, style: .continuous).fill(Palette.ink)
                    BalanceRing(fraction: 0.72, compact: true).padding(22)
                    Image(systemName: "antenna.radiowaves.left.and.right")
                        .font(.system(size: 31, weight: .medium)).foregroundStyle(Palette.mint)
                }
                .frame(width: 144, height: 144)
                .accessibilityHidden(true)
                Text("Your data at a glance")
                    .font(.system(.largeTitle, design: .rounded).weight(.bold))
                Text("See how much high-speed data you have left on your iPhone and in your widgets.")
                    .foregroundStyle(.secondary)
                connectButton
                Button("Preview with sample data") { demo = .example(at: Date()) }
                Label("Sign in directly with Mobal. Your session stays in this device’s Keychain.",
                      systemImage: "lock.shield")
                    .font(.footnote).foregroundStyle(.secondary).padding(.top)
            }
            .multilineTextAlignment(.center)
            .padding(28).padding(.top, 44)
            .frame(maxWidth: 470).frame(maxWidth: .infinity)
        }
    }

    private var connectButton: some View {
        Button { connecting = true } label: {
            Text("Connect to Mobal").fontWeight(.semibold)
                .frame(maxWidth: .infinity).padding(.vertical, 8)
        }.buttonStyle(.borderedProminent).buttonBorderShape(.capsule)
    }

    private func notice(_ issue: UpdateIssue) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            switch issue {
            case .pending: Text("Mobal is checking your balance. Try again shortly.")
            case .offline: Text("Couldn’t reach Mobal. Showing the last confirmed balance.")
            case .changed: Text("The portal didn’t return a usable balance. Check your SIM in MyAccount.")
            case .signIn: Text("Your session expired. Sign in again for new readings.")
            case .storage: Text("Unlock your device or check the App Group and signing team in Xcode.")
            }
            if issue == .signIn || issue == .changed || issue == .pending {
                Button("Connect to Mobal") { connecting = true }.fontWeight(.semibold)
            }
        }
        .font(.subheadline).frame(maxWidth: .infinity, alignment: .leading)
        .padding().background(.orange.opacity(0.13), in: RoundedRectangle(cornerRadius: 18))
    }

    @MainActor private func update(force: Bool = false) async {
        guard !refreshing, demo == nil else { return }
        refreshing = true
        defer { refreshing = false }
        let saved = await UsageStore.shared.snapshot()
        snapshot = saved
        loaded = true
        if saved.needsLogin {
            if force { connecting = true }
            return
        }
        guard force || saved.due(at: Date()) else { return }
        snapshot = await UsageStore.shared.refresh(force: force, retries: 2)
        WidgetCenter.shared.reloadAllTimelines()
    }
}
