import Foundation

// The native shell is a navigation boundary, not an authorization system.
// The server decides which workspace the authenticated account can access.
enum WorkspaceNavigationPolicy {
    static func isTrustedOrigin(_ url: URL) -> Bool {
        url.scheme == "https" && url.host?.lowercased() == "tmswizard.cloud"
            && (url.port == nil || url.port == 443)
            && url.user == nil && url.password == nil
    }

    static func allows(_ url: URL) -> Bool {
        guard isTrustedOrigin(url) else { return false }
        let path = url.path
        return path == "/driver" || path.hasPrefix("/driver/")
            || path == "/warehouse" || path.hasPrefix("/warehouse/")
            || ["/login", "/auth/confirm", "/api/auth/callback"].contains(path)
    }

    static func opensExternally(_ url: URL, userActivated: Bool) -> Bool {
        guard userActivated, !isTrustedOrigin(url), url.user == nil, url.password == nil else { return false }
        return ["https", "mailto", "tel"].contains(url.scheme ?? "")
    }
}
