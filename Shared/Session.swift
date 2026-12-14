import Foundation
import Security
import UsageKit

/// Only first-party cookies that apply to the selected HTTPS page enter the Keychain.
struct SessionCookie: Codable, Sendable {
    let name: String
    let value: String
    let path: String
    let expires: Date?

    init?(_ cookie: HTTPCookie, for contract: Contract) {
        let domain = cookie.domain.lowercased()
        guard [Contract.host, "." + Contract.host, ".mobal.com", "mobal.com"].contains(domain),
              contract.url.path.hasPrefix(cookie.path),
              cookie.expiresDate.map({ $0 > Date() }) ?? true else { return nil }
        name = cookie.name
        value = cookie.value
        path = cookie.path
        expires = cookie.expiresDate
    }

    var httpCookie: HTTPCookie? {
        var properties: [HTTPCookiePropertyKey: Any] = [
            .name: name, .value: value, .path: path, .domain: Contract.host, .secure: "TRUE"
        ]
        if let expires {
            guard expires > Date() else { return nil }
            properties[.expires] = expires
        }
        return HTTPCookie(properties: properties)
    }
}

enum UpdateIssue: String, Codable, Sendable {
    case signIn, pending, changed, offline, storage
}

struct Snapshot: Codable, Sendable {
    var usage: Usage?
    var issue: UpdateIssue?
    var lastAttempt: Date?

    static let empty = Snapshot()
    static let inaccessible = Snapshot(issue: .storage)

    var needsLogin: Bool { issue == .signIn || (usage == nil && issue != .storage) }

    func due(at now: Date) -> Bool {
        guard !needsLogin, issue != .storage else { return false }
        let delay: TimeInterval = issue == nil ? 25 * 60 : 10 * 60
        return now.timeIntervalSince(lastAttempt ?? .distantPast) >= delay
    }
}

struct Connection: Codable, Sendable {
    let id: UUID
    let contractID: String
    var cookies: [SessionCookie]
    var snapshot: Snapshot
}

/// One record per connection. An in-flight update can never recreate a deleted session.
enum Vault {
    enum Failure: Error { case unavailable }

    private static func query(id: UUID? = nil) throws -> [String: Any] {
        guard let group = Bundle.main.object(forInfoDictionaryKey: "UsageGroup") as? String,
              group.hasPrefix("group.") else { throw Failure.unavailable }
        var fields: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccessGroup as String: group,
            kSecAttrService as String: "local.usage.connection.v1"
        ]
        if let id { fields[kSecAttrAccount as String] = id.uuidString }
        return fields
    }

    static func load() throws -> Connection? {
        var query = try Self.query()
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess, let data = item as? Data else { throw Failure.unavailable }
        return try JSONDecoder().decode(Connection.self, from: data)
    }

    static func replace(with connection: Connection) throws {
        var fields = try query(id: connection.id)
        fields[kSecValueData as String] = try JSONEncoder().encode(connection)
        fields[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        try remove()
        guard SecItemAdd(fields as CFDictionary, nil) == errSecSuccess else { throw Failure.unavailable }
    }

    static func update(_ connection: Connection) throws {
        let changes = [kSecValueData as String: try JSONEncoder().encode(connection)]
        let match = try query(id: connection.id)
        guard SecItemUpdate(match as CFDictionary, changes as CFDictionary) == errSecSuccess
        else { throw Failure.unavailable }
    }

    static func remove() throws {
        let match = try query()
        let result = SecItemDelete(match as CFDictionary)
        guard result == errSecItemNotFound || result == errSecSuccess else { throw Failure.unavailable }
    }
}
