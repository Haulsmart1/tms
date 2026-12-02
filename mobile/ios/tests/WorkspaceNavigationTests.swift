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
            "https://tmswizard.cloud:443/login"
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
        for value in allowed {
            let url = URL(string: value)!
            precondition(WorkspaceNavigationPolicy.allows(url), "Rejected permitted navigation")
            precondition(!WorkspaceNavigationPolicy.opensExternally(url, userActivated: true), "Internal link escaped")
        }
        for value in denied {
            precondition(!WorkspaceNavigationPolicy.allows(URL(string: value)!), "Accepted forbidden navigation")
        }
        let internalAdmin = URL(string: "https://tmswizard.cloud/super-admin")!
        precondition(!WorkspaceNavigationPolicy.opensExternally(internalAdmin, userActivated: true))
        let external = URL(string: "https://example.org/help")!
        precondition(!WorkspaceNavigationPolicy.opensExternally(external, userActivated: false))
        precondition(WorkspaceNavigationPolicy.opensExternally(external, userActivated: true))
        precondition(WorkspaceNavigationPolicy.opensExternally(URL(string: "mailto:support@example.org")!, userActivated: true))
        print("29 navigation policy checks passed")
    }
}
