import Foundation

public enum EmailVerification {
    /// The portal chooses the route and signs the link. Keep its encoding intact.
    /// Only an explicit user paste may supply a link for the current sign-in window.
    public static func destination(for text: String) -> URL? {
        let raw = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !raw.isEmpty, raw.utf8.count <= 8192,
              raw.rangeOfCharacter(from: .whitespacesAndNewlines.union(.controlCharacters)) == nil,
              !raw.contains("\\"),
              let url = URL(string: raw), url.absoluteString == raw,
              Contract.isPortal(url),
              !url.path.trimmingCharacters(in: CharacterSet(charactersIn: "/")).isEmpty
                || url.query?.isEmpty == false || url.fragment?.isEmpty == false
        else { return nil }
        return url
    }

    public static func isChallenge(_ text: String) -> Bool {
        let normalized = text.lowercased().split { $0.isWhitespace || $0 == "-" }.joined(separator: " ")
        return normalized.contains("two factor authentication required")
            || normalized.contains("check your email for a verification link")
    }
}
