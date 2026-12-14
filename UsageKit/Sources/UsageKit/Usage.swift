import Foundation

public struct Usage: Codable, Equatable, Sendable {
    public let remainingGB: Double
    public let usedGB: Double
    public let totalGB: Double
    public let asOf: Date
    public let renewal: Date

    public init(remainingGB: Double, usedGB: Double, totalGB: Double, asOf: Date, renewal: Date) {
        self.remainingGB = remainingGB
        self.usedGB = usedGB
        self.totalGB = totalGB
        self.asOf = asOf
        self.renewal = renewal
    }

    public static var calendar: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Asia/Tokyo")!
        return cal
    }

    public var fraction: Double {
        totalGB > 0 ? min(1, max(0, remainingGB / totalGB)) : 0
    }

    /// Count the current Japanese calendar day until midnight.
    public func daysLeft(at date: Date) -> Int {
        let calendar = Self.calendar
        return max(0, calendar.dateComponents([.day], from: calendar.startOfDay(for: date), to: renewal).day ?? 0)
    }

    public func dailyBudget(at date: Date) -> Double? {
        let days = daysLeft(at: date)
        guard days > 0 else { return nil }
        return remainingGB / Double(days)
    }

    public func isStale(at date: Date) -> Bool {
        date >= renewal || date.timeIntervalSince(asOf) >= 7200
    }

    public static func example(at date: Date) -> Usage {
        let next = calendar.date(byAdding: .day, value: 12, to: calendar.startOfDay(for: date))!
        return Usage(remainingGB: 13.6, usedGB: 6.4, totalGB: 20, asOf: date, renewal: next)
    }
}

public enum PortalError: Error, Equatable, Sendable {
    case signIn, pending, unexpectedPage, unavailable
}

public enum Lookup: Equatable, Sendable {
    case pending
    case complete(Usage)
}

/// Store only a validated contract identifier. Never persist the URL's query or fragment.
public struct Contract: Equatable, Sendable {
    public static let host = "myaccount.mobal.com"
    public static let home = URL(string: "https://myaccount.mobal.com/")!
    public let id: String

    public static func isPortal(_ url: URL) -> Bool {
        url.scheme == "https" && url.host?.lowercased() == host && url.user == nil
            && url.password == nil && (url.port == nil || url.port == 443)
    }

    public init?(id: String) {
        guard (1...64).contains(id.utf8.count),
              id.utf8.allSatisfy({ (48...57).contains($0) || (65...90).contains($0)
                  || (97...122).contains($0) || $0 == 45 || $0 == 95 }) else { return nil }
        self.id = id
    }

    public init?(url: URL) {
        guard Self.isPortal(url) else { return nil }
        let path = url.pathComponents
        guard path.count == 4, path[1] == "contracts", path[2] == "details" else { return nil }
        self.init(id: path[3])
    }

    public var url: URL { Self.home.appendingPathComponent("contracts/details").appendingPathComponent(id) }
}
