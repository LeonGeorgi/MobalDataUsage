import Foundation

public enum EmailVerification {
    /// Validate the verification route without rebuilding or logging the one-time URL.
    /// Only an explicit user paste may supply a link for the current sign-in window.
    public static func destination(for text: String) -> URL? {
        let raw = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !raw.isEmpty, raw.utf8.count <= 8192,
              raw.rangeOfCharacter(from: .whitespacesAndNewlines.union(.controlCharacters)) == nil,
              !raw.contains("\\"),
              let url = URL(string: raw), url.absoluteString == raw,
              Contract.isPortal(url),
              let components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        else { return nil }

        let prefix = "/customers/verify-browser/"
        let path = components.percentEncodedPath
        guard path.hasPrefix(prefix) else { return nil }
        let value = path.dropFirst(prefix.count)
        guard !value.isEmpty || components.percentEncodedQuery?.isEmpty == false else { return nil }
        for part in value.split(separator: "/", omittingEmptySubsequences: false) {
            guard let decoded = part.removingPercentEncoding, decoded != ".", decoded != "..",
                  !decoded.contains("\\") else { return nil }
        }
        return url
    }

    public static func isChallenge(_ text: String) -> Bool {
        let normalized = text.lowercased().split { $0.isWhitespace || $0 == "-" }.joined(separator: " ")
        return normalized.contains("two factor authentication required")
            || normalized.contains("check your email for a verification link")
    }
}
