import Foundation

@main
struct WorkspaceNavigationTests {
    static func main() {
        let allowed = [
            "https://tmswizard.cloud/driver/dashboard",
            "https://tmswizard.cloud/driver/login",
            "https://tmswizard.cloud/warehouse",
            "https://tmswizard.cloud/warehouse/login?next=%2Fwarehouse",
            "https://tmswizard.cloud/auth/confirm?token_hash=synthetic",
            "https://tmswizard.cloud/api/auth/callback",
            "https://tmswizard.cloud:443/login",
            "https://tmswizard.cloud/driver",
            "https://tmswizard.cloud/warehouse/",
            "https://tmswizard.cloud/driver/jobs/synthetic-123",
            "https://tmswizard.cloud/login?next=%2Fdriver%2Fdashboard",
            "https://tmswizard.cloud/auth/confirm?token_hash=synthetic%252Ftoken&next=%2Fwarehouse",
            "https://tmswizard.cloud/warehouse#scan"
        ]
        let denied = [
            "http://tmswizard.cloud/warehouse",
            "https://tmswizard.cloud.evil.example/warehouse",
            "https://evil.example/driver/dashboard",
            "https://user:pass@tmswizard.cloud/warehouse",
            "https://tmswizard.cloud:444/warehouse",
            "https://tmswizard.cloud/warehouse-admin",
            "https://tmswizard.cloud/driver-admin",
            "https://tmswizard.cloud/super-admin",
            "https://tmswizard.cloud/dashboard",
            "https://tmswizard.cloud/api/auth/callback/other",
            "javascript:alert(1)"
        ]
        let ambiguousTrustedPaths = [
            "/driver/../dashboard",
            "/warehouse/./scan",
            "/warehouse/%2e%2e/super-admin",
            "/driver/.%2E/dashboard",
            "/warehouse/%2E./dashboard",
            "/driver/%2Fdashboard",
            "/warehouse/%2fscan",
            "/driver/%5Cdashboard",
            "/warehouse/%5cscan",
            "/driver/%252e%252e/dashboard",
            "/warehouse/%252Fscan",
            "/driver/%255c/dashboard",
            "/warehouse/%00scan",
            "/driver/%0Ajob",
            "/warehouse/%0Dscan",
            "/driver/%7Fjob",
            "/warehouse/%C2%85scan"
        ]
        var checks = 0
        func check(_ condition: @autoclosure () -> Bool, _ message: String) {
            precondition(condition(), message)
            checks += 1
        }
        for value in allowed {
            let url = URL(string: value)!
            check(WorkspaceNavigationPolicy.allows(url), "Rejected permitted navigation: \(value)")
            check(!WorkspaceNavigationPolicy.opensExternally(url, userActivated: true), "Internal link escaped: \(value)")
        }
        for value in denied {
            check(!WorkspaceNavigationPolicy.allows(URL(string: value)!), "Accepted forbidden navigation: \(value)")
        }
        for path in ambiguousTrustedPaths {
            let url = URL(string: "https://tmswizard.cloud" + path)!
            check(!WorkspaceNavigationPolicy.allows(url), "Accepted ambiguous path: \(path)")
            check(!WorkspaceNavigationPolicy.opensExternally(url, userActivated: true), "Ambiguous path escaped: \(path)")
        }
        let internalAdmin = URL(string: "https://tmswizard.cloud/super-admin")!
        check(!WorkspaceNavigationPolicy.opensExternally(internalAdmin, userActivated: true), "Internal admin link escaped")
        let external = URL(string: "https://example.org/help")!
        check(!WorkspaceNavigationPolicy.opensExternally(external, userActivated: false), "Automatic external redirect escaped")
        check(WorkspaceNavigationPolicy.opensExternally(external, userActivated: true), "User-selected help link rejected")
        check(WorkspaceNavigationPolicy.opensExternally(URL(string: "mailto:support@example.org")!, userActivated: true), "Mail link rejected")
        check(WorkspaceNavigationPolicy.opensExternally(URL(string: "tel:+441234567890")!, userActivated: true), "Telephone link rejected")
        for value in ["http://example.org", "javascript:alert(1)", "file:///tmp/test", "https://user:pass@example.org/"] {
            check(!WorkspaceNavigationPolicy.opensExternally(URL(string: value)!, userActivated: true), "Unsafe external link escaped: \(value)")
        }
        print("\(checks) navigation policy checks passed")
    }
}
