import Foundation

@main
struct WorkspaceActionTests {
    static func main() {
        var checks = 0
        for (host, external) in [(WorkspaceOrigin.productionHost, true), ("tms-isolated.example.test", false)] {
            for target in [WorkspaceNavigationPolicy.Target.mainFrame, .subframe, .newWindow] {
                for sourceMain in [false, true] {
                    for activated in [false, true] {
                        for method in [nil, "GET", "POST", "PUT", "DELETE"] as [String?] {
                            func check(_ value: String, _ expected: WorkspaceNavigationPolicy.Decision) {
                                let actual = WorkspaceNavigationPolicy.decision(for: URL(string: value)!, trustedHost: host,
                                    target: target, sourceIsMainFrame: sourceMain, userActivated: activated,
                                    method: method, externalLinksEnabled: external)
                                precondition(actual == expected, "Unexpected action for \(value), \(target), \(String(describing: method))")
                                checks += 1
                            }
                            let canOpen = sourceMain && activated && (method == nil || method == "GET")
                            let allowed: WorkspaceNavigationPolicy.Decision = target != .newWindow ? .allow : (canOpen ? .openInWorkspace : .cancel)
                            check("https://\(host)/warehouse", allowed)
                            check("https://\(host)/auth/confirm?token_hash=synthetic", allowed)
                            check("https://\(host)/super-admin", .cancel)
                            check("https://\(host):444/warehouse", .cancel)
                            check("http://\(host)/warehouse", .cancel)
                            check("https://\(host)/driver/%2e%2e/dashboard", .cancel)
                            let outside: WorkspaceNavigationPolicy.Decision = external && canOpen && target != .subframe ? .openExternally : .cancel
                            check("https://example.org/help", outside)
                            check("mailto:support@example.org", outside)
                            check("tel:+441234567890", outside)
                            check("https://user:pass@example.org/help", .cancel)
                            check("javascript:alert(1)", .cancel)
                            if !external { check("https://tmswizard.cloud/warehouse", .cancel) }
                        }
                    }
                }
            }
        }
        print("\(checks) navigation action checks passed")
    }
}
