import Foundation

// Test origins are explicit hostnames, never URLs or production aliases.
enum WorkspaceOrigin {
    static let productionHost = "tmswizard.cloud"
    static let productionBundleID = "cloud.tmswizard.mobile"
    static let isolatedBundleID = "cloud.tmswizard.mobile.isolated"

    // Fail closed when build flags, installed identity or resolved metadata disagree.
    static func launchHost(isolated: Bool, bundleID: String?, configuredHost: String?,
                           appBoundDomains: [String]?) -> String? {
        if isolated {
            guard bundleID == isolatedBundleID else { return nil }
            return isolatedHost(configuredHost, appBoundDomains: appBoundDomains)
        }
        guard bundleID == productionBundleID, configuredHost == nil,
              appBoundDomains == [productionHost] else { return nil }
        return productionHost
    }

    static func isolatedHost(_ value: String?, appBoundDomains: [String]?) -> String? {
        guard let host = value, host == host.lowercased(), host.count <= 253,
              host != productionHost, !host.hasSuffix("." + productionHost),
              !host.hasSuffix(".invalid"), appBoundDomains == [host] else { return nil }
        let labels = host.split(separator: ".", omittingEmptySubsequences: false)
        guard labels.count >= 2, labels.last?.first?.isLetter == true,
              labels.allSatisfy({ label in
                  !label.isEmpty && label.count <= 63 && label.first != "-" && label.last != "-"
                      && label.utf8.allSatisfy { (97...122).contains($0) || (48...57).contains($0) || $0 == 45 }
              }) else { return nil }
        return host
    }
}
