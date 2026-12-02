import Foundation

@main
struct WorkspaceIdentityTests {
    static func main() {
        let live = "tmswizard.cloud"
        let test = "tms-isolated.example.test"
        let identities: [String?] = [nil, "", "cloud.tmswizard.mobile", "cloud.tmswizard.mobile.isolated", "cloud.tmswizard.other", "CLOUD.TMSWIZARD.MOBILE"]
        let hosts: [String?] = [nil, "", live, "sub." + live, "tms-isolated.invalid", test, "https://" + test, test + ":443"]
        let domains: [[String]?] = [nil, [], [live], [test], [test, live], ["sub." + live], ["tms-isolated.invalid"]]
        var count = 0
        for isolated in [false, true] {
            for identity in identities {
                for host in hosts {
                    for bound in domains {
                        let expected: String?
                        if isolated && identity == "cloud.tmswizard.mobile.isolated" && host == test && bound == [test] {
                            expected = test
                        } else if !isolated && identity == "cloud.tmswizard.mobile" && host == nil && bound == [live] {
                            expected = live
                        } else {
                            expected = nil
                        }
                        precondition(WorkspaceOrigin.launchHost(isolated: isolated, bundleID: identity, configuredHost: host, appBoundDomains: bound) == expected, "Unexpected launch permission")
                        count += 1
                    }
                }
            }
        }
        print("\(count) launch identity checks passed")
    }
}
