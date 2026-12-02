import Foundation

@main
struct WorkspaceIsolationTests {
    static func main() {
        var checks = 0
        func check(_ condition: @autoclosure () -> Bool, _ message: String) {
            precondition(condition(), message)
            checks += 1
        }
        let host = "tms-isolated.example.test"
        check(WorkspaceOrigin.isolatedHost(host, appBoundDomains: [host]) == host, "Valid test host")
        for value in ["", "tms-isolated.invalid", "tmswizard.cloud", "sub.tmswizard.cloud", "TMSWIZARD.CLOUD", "tmswizard.cloud.", "https://example.test", "example.test:443", "example.test/path", "user@example.test", "127.0.0.1", "localhost", "a..test", "-a.test", "a-.test", "a_b.test", "a.étest", "a.123", "a.test\n", "$(TMS_WORKSPACE_HOST)", String(repeating: "a", count: 64) + ".test"] {
            check(WorkspaceOrigin.isolatedHost(value, appBoundDomains: [value]) == nil, "Accepted unsafe host: \(value)")
        }
        check(WorkspaceOrigin.isolatedHost(nil, appBoundDomains: [host]) == nil, "Missing host")
        check(WorkspaceOrigin.isolatedHost(host, appBoundDomains: nil) == nil, "Missing app-bound domain")
        check(WorkspaceOrigin.isolatedHost(host, appBoundDomains: []) == nil, "Empty app-bound domains")
        check(WorkspaceOrigin.isolatedHost(host, appBoundDomains: ["tmswizard.cloud"]) == nil, "Wrong app-bound domain")
        check(WorkspaceOrigin.isolatedHost(host, appBoundDomains: [host, "tmswizard.cloud"]) == nil, "Multiple app-bound domains")
        for path in ["/driver/dashboard", "/warehouse", "/login", "/auth/confirm?token_hash=synthetic", "/api/auth/callback"] {
            let test = URL(string: "https://" + host + path)!
            let live = URL(string: "https://tmswizard.cloud" + path)!
            check(WorkspaceNavigationPolicy.allows(test, trustedHost: host), "Denied test route")
            check(!WorkspaceNavigationPolicy.allows(live, trustedHost: host), "Allowed live route in test")
            check(WorkspaceNavigationPolicy.allows(live), "Broke live route")
            check(!WorkspaceNavigationPolicy.allows(test), "Allowed test route in live")
        }
        for url in ["http://" + host + "/warehouse", "https://" + host + ":444/warehouse", "https://user@" + host + "/warehouse", "https://" + host + "/super-admin", "https://" + host + "/warehouse/%2e%2e/dashboard"] {
            check(!WorkspaceNavigationPolicy.allows(URL(string: url)!, trustedHost: host), "Unsafe test route")
        }
        print("\(checks) isolated origin checks passed")
    }
}
