import AppIntents
import Foundation
import WidgetKit

struct RefreshUsage: AppIntent {
    static var title: LocalizedStringResource = "Refresh data usage"
    static var description = IntentDescription("Ask Mobal for your latest high-speed balance.")
    static var openAppWhenRun: Bool = false
    static var isDiscoverable: Bool = false

    func perform() async throws -> some IntentResult {
        _ = await UsageStore.shared.refresh(force: true)
        WidgetCenter.shared.reloadAllTimelines()
        return .result()
    }
}
