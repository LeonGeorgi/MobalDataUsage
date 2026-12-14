import Foundation
import UsageKit

/// A redirect (including one to the login screen) never receives session data.
private final class DirectOnly: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask,
                    willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest,
                    completionHandler: @escaping (URLRequest?) -> Void) {
        completionHandler(nil)
    }
}

private final class PortalClient {
    let contract: Contract
    let session: URLSession
    let jar: HTTPCookieStorage

    init(connection: Connection) throws {
        guard let contract = Contract(id: connection.contractID) else { throw PortalError.signIn }
        self.contract = contract
        let configuration = URLSessionConfiguration.ephemeral
        guard let storage = configuration.httpCookieStorage else { throw PortalError.unavailable }
        storage.setCookies(connection.cookies.compactMap(\.httpCookie), for: contract.url, mainDocumentURL: contract.url)
        guard storage.cookies(for: contract.url)?.isEmpty == false else { throw PortalError.signIn }
        jar = storage
        configuration.urlCache = nil
        configuration.urlCredentialStorage = nil
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        configuration.timeoutIntervalForRequest = 12
        configuration.timeoutIntervalForResource = 18
        session = URLSession(configuration: configuration, delegate: DirectOnly(), delegateQueue: nil)
    }

    func load() async throws -> String {
        var request = URLRequest(url: contract.url)
        request.setValue("text/html", forHTTPHeaderField: "Accept")
        request.setValue("en", forHTTPHeaderField: "Accept-Language")
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw PortalError.unavailable }
        switch http.statusCode {
        case 300..<400, 401, 403: throw PortalError.signIn
        case 200: break
        default: throw PortalError.unavailable
        }
        guard let html = String(data: data, encoding: .utf8) else { throw PortalError.unexpectedPage }
        return html
    }

    var cookies: [SessionCookie] {
        (jar.cookies(for: contract.url) ?? []).compactMap { SessionCookie($0, for: contract) }
    }
}

actor UsageStore {
    static let shared = UsageStore()
    private var inflight: Task<Snapshot, Never>?

    func snapshot() -> Snapshot {
        do { return try Vault.load()?.snapshot ?? .empty }
        catch { return .inaccessible }
    }

    func connect(_ contract: Contract, cookies: [SessionCookie], usage: Usage) throws -> Snapshot {
        guard !cookies.isEmpty else { throw PortalError.signIn }
        let snapshot = Snapshot(usage: usage, lastAttempt: Date())
        let connection = Connection(id: UUID(), contractID: contract.id, cookies: cookies, snapshot: snapshot)
        try Vault.replace(with: connection)
        return snapshot
    }

    func disconnect() throws {
        inflight?.cancel()
        try Vault.remove()
    }

    func refresh(force: Bool, retries: Int = 1) async -> Snapshot {
        if let inflight { return await inflight.value }
        let task = Task { await fetch(force: force, retries: retries) }
        inflight = task
        let result = await task.value
        inflight = nil
        return result
    }

    private func fetch(force: Bool, retries: Int) async -> Snapshot {
        var record: Connection
        do {
            guard let current = try Vault.load() else { return .empty }
            record = current
        } catch { return .inaccessible }
        if record.snapshot.needsLogin || (!force && !record.snapshot.due(at: Date())) {
            return record.snapshot
        }

        let started = Date()
        do {
            let client = try PortalClient(connection: record)
            defer {
                record.cookies = client.cookies
                client.session.finishTasksAndInvalidate()
            }
            let usage = try await Portal.refresh(retries: retries, load: client.load)
            if usage.asOf >= (record.snapshot.usage?.asOf ?? .distantPast) {
                record.snapshot.usage = usage
                record.snapshot.issue = nil
            } else {
                record.snapshot.issue = .pending
            }
        } catch PortalError.signIn {
            record.snapshot.issue = .signIn
            record.cookies = []
        } catch PortalError.pending {
            record.snapshot.issue = .pending
        } catch PortalError.unexpectedPage {
            record.snapshot.issue = .changed
        } catch {
            record.snapshot.issue = .offline
        }

        do {
            guard let current = try Vault.load() else { return .empty }
            guard !Task.isCancelled, current.id == record.id,
                  (current.snapshot.lastAttempt ?? .distantPast) <= started else { return current.snapshot }
            record.snapshot.lastAttempt = Date()
            try Vault.update(record)
            return record.snapshot
        } catch { return snapshot() }
    }
}
