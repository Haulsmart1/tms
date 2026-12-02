import Foundation

// Test origins are explicit hostnames, never URLs or production aliases.
enum WorkspaceOrigin {
    static let productionHost = "tmswizard.cloud"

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
