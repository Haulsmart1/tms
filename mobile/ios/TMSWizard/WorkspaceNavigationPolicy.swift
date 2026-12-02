import Foundation

// The native shell is a navigation boundary, not an authorization system.
// The server decides which workspace the authenticated account can access.
enum WorkspaceNavigationPolicy {
    static func isTrustedOrigin(_ url: URL, trustedHost: String = WorkspaceOrigin.productionHost) -> Bool {
        url.scheme == "https" && url.host?.lowercased() == trustedHost
            && (url.port == nil || url.port == 443)
            && url.user == nil && url.password == nil
    }

    static func allows(_ url: URL, trustedHost: String = WorkspaceOrigin.productionHost) -> Bool {
        guard isTrustedOrigin(url, trustedHost: trustedHost),
              let encodedPath = URLComponents(url: url, resolvingAgainstBaseURL: false)?.percentEncodedPath
        else { return false }
        // Reject ambiguous path segments before checking the portal prefix.
        // Browsers and servers can normalize dot segments and encoded separators differently.
        for component in encodedPath.split(separator: "/", omittingEmptySubsequences: false) {
            guard let segment = component.removingPercentEncoding,
                  segment != ".", segment != "..",
                  !segment.contains("/"), !segment.contains("\\"), !segment.contains("%"),
                  !segment.unicodeScalars.contains(where: { CharacterSet.controlCharacters.contains($0) })
            else { return false }
        }
        let path = url.path
        return path == "/driver" || path.hasPrefix("/driver/")
            || path == "/warehouse" || path.hasPrefix("/warehouse/")
            || ["/login", "/auth/confirm", "/api/auth/callback"].contains(path)
    }

    enum Target { case mainFrame, subframe, newWindow }
    enum Decision: Equatable { case allow, openInWorkspace, openExternally, cancel }

    // Never turn a popup POST or background frame into a top-level request.
    // Ordinary same-origin form submissions and auth redirects stay in WebKit.
    static func decision(for url: URL, trustedHost: String, target: Target,
                         sourceIsMainFrame: Bool, userActivated: Bool,
                         method: String?, externalLinksEnabled: Bool) -> Decision {
        let isReadOnly = (method ?? "GET").uppercased() == "GET"
        if allows(url, trustedHost: trustedHost) {
            if target != .newWindow { return .allow }
            return sourceIsMainFrame && userActivated && isReadOnly ? .openInWorkspace : .cancel
        }
        guard externalLinksEnabled, sourceIsMainFrame, target != .subframe,
              isReadOnly, url.host?.lowercased() != trustedHost,
              opensExternally(url, userActivated: userActivated) else { return .cancel }
        return .openExternally
    }

    static func opensExternally(_ url: URL, userActivated: Bool) -> Bool {
        guard userActivated, !isTrustedOrigin(url), url.user == nil, url.password == nil else { return false }
        return ["https", "mailto", "tel"].contains(url.scheme ?? "")
    }
}
