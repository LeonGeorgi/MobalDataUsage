import Foundation
import SwiftSoup

public enum Portal {
    /// Parse only the usage card. Hidden plan-change dialogs contain unrelated quotas.
    public static func parse(_ html: String) throws -> Lookup {
        do {
            let document = try SwiftSoup.parse(html)
            guard let card = try document.select("#data-usage-section").first() else {
                if try document.select("input[type=password], #login-form").first() != nil
                    || EmailVerification.isChallenge(document.text()) {
                    throw PortalError.signIn
                }
                throw PortalError.unexpectedPage
            }
            if try card.select(".processing-sim-data-usage").first() != nil { return .pending }
            let text = try card.text()
            guard text.localizedCaseInsensitiveContains("REMAINING THIS PERIOD"),
                  let stamp = try card.select("[data-date-of-lookup-utc]").first(),
                  let asOf = date(try stamp.attr("data-date-of-lookup-utc"), format: "yyyy-MM-dd HH:mm", inUTC: true),
                  let renewalText = match(#"Renews\s+(\d{1,2}\s+[A-Za-z]{3,9}\s+\d{4})"#, in: text),
                  let renewal = date(renewalText, format: "d MMM yyyy", inUTC: false),
                  renewal > asOf,
                  let remaining = amount(after: #"REMAINING THIS PERIOD\s*"#, before: "", in: text),
                  let used = try card.select("small").first().flatMap({ item -> Double? in
                      try amount(after: "^", before: #"\s+used$"#, in: item.text())
                  }),
                  let total = try card.select("small").last().flatMap({ item -> Double? in
                      try amount(after: "^", before: "$", in: item.text())
                  }), total > 0, remaining <= total + 0.001, used <= total + 0.001
            else { throw PortalError.unexpectedPage }
            return .complete(Usage(remainingGB: remaining, usedGB: used, totalGB: total,
                                   asOf: asOf, renewal: renewal))
        } catch let error as PortalError {
            throw error
        } catch {
            throw PortalError.unexpectedPage
        }
    }

    private static func match(_ pattern: String, in text: String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive),
              let result = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
              let range = Range(result.range(at: 1), in: text) else { return nil }
        return String(text[range])
    }

    private static func amount(after: String, before: String, in text: String) -> Double? {
        guard let value = match(after + #"(\d+(?:[.,]\d+)?\s*[GMK]B)"# + before, in: text) else { return nil }
        let number = value.dropLast(2).trimmingCharacters(in: .whitespacesAndNewlines)
        guard let n = Double(number.replacingOccurrences(of: ",", with: ".")), n.isFinite else { return nil }
        switch value.suffix(2).uppercased() {
        case "MB": return n / 1_000
        case "KB": return n / 1_000_000
        default: return n
        }
    }

    private static func date(_ value: String, format: String, inUTC: Bool) -> Date? {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Usage.calendar
        formatter.timeZone = inUTC ? TimeZone(secondsFromGMT: 0) : Usage.calendar.timeZone
        formatter.dateFormat = format
        formatter.isLenient = false
        return formatter.date(from: value)
    }

    /// Retry a pending card with read-only page loads. Never send account-changing forms.
    public static func refresh(
        retries: Int,
        load: () async throws -> String,
        wait: () async throws -> Void = { try await Task.sleep(for: .seconds(11)) }
    ) async throws -> Usage {
        var remaining = retries
        while true {
            try Task.checkCancellation()
            let html = try await load()
            switch try parse(html) {
            case .complete(let usage): return usage
            case .pending:
                guard remaining > 0 else { throw PortalError.pending }
                remaining -= 1
                try await wait()
            }
        }
    }
}
