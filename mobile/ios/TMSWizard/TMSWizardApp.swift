import SwiftUI
import WebKit

private enum Workspace: String, CaseIterable, Identifiable {
    case driver = "Driver"
    case warehouse = "Warehouse"

    var id: String { rawValue }
    var path: String {
        switch self {
        case .driver: "/driver/dashboard"
        case .warehouse: "/warehouse"
        }
    }

    var icon: String {
        switch self {
        case .driver: "truck.box"
        case .warehouse: "barcode.viewfinder"
        }
    }

    static let host: String? = {
#if TMS_ISOLATED
        let isolated = true
#else
        let isolated = false
#endif
        let configured = Bundle.main.object(forInfoDictionaryKey: "TMSWorkspaceHost")
        if configured != nil && !(configured is String) { return nil }
        return WorkspaceOrigin.launchHost(
            isolated: isolated, bundleID: Bundle.main.bundleIdentifier,
            configuredHost: configured as? String,
            appBoundDomains: Bundle.main.object(forInfoDictionaryKey: "WKAppBoundDomains") as? [String]
        )
    }()

    static var title: String {
#if TMS_ISOLATED
        return "TMS Wizard TEST"
#else
        return "TMS Wizard"
#endif
    }

    static var allowsExternalLinks: Bool {
#if TMS_ISOLATED
        return false
#else
        return true
#endif
    }

}

@main
struct TMSWizardApp: App {
    var body: some Scene {
        WindowGroup { WorkspacePicker() }
    }
}

private struct WorkspacePicker: View {
    var body: some View {
        NavigationStack {
            Group {
                if let host = Workspace.host {
                    List(Workspace.allCases) { workspace in
                        NavigationLink {
                            WorkspaceScreen(workspace: workspace, host: host)
                        } label: {
                            Label(workspace.rawValue, systemImage: workspace.icon)
                        }
                    }
                } else {
                    ContentUnavailableView(
                        "Workspace configuration unavailable", systemImage: "lock.shield",
                        description: Text("This build cannot open a workspace safely. No connection has been made.")
                    )
                }
            }
            .navigationTitle(Workspace.title)
        }
    }
}

private struct WorkspaceScreen: View {
    let workspace: Workspace
    let host: String
    @State private var error: String?
    @State private var retryID = UUID()
    @State private var hasCommittedPage = false
    @Environment(\.openURL) private var openURL

    var body: some View {
        WorkspaceWebView(
            workspace: workspace, host: host, error: $error,
            hasCommittedPage: $hasCommittedPage, retryID: retryID
        ) { url in
            openURL(url)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if let error {
                VStack(alignment: .leading, spacing: 8) {
                    Label("Connection problem", systemImage: "wifi.exclamationmark")
                        .font(.headline)
                    Text(error)
                        .font(.subheadline)
                    if hasCommittedPage {
                        Text("Keep this page open and use its own retry controls when connected.")
                            .font(.footnote)
                        Button("Dismiss") { self.error = nil }
                            .buttonStyle(.bordered)
                    } else {
                        Button("Retry opening TMS") {
                            self.error = nil
                            retryID = UUID()
                        }
                        .buttonStyle(.borderedProminent)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
                .background(.regularMaterial)
            }
        }
        .navigationTitle(workspace.rawValue)
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct WorkspaceWebView: UIViewRepresentable {
    let workspace: Workspace
    let host: String
    @Binding var error: String?
    @Binding var hasCommittedPage: Bool
    let retryID: UUID
    let openExternal: (URL) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.limitsNavigationsToAppBoundDomains = true
        let view = WKWebView(frame: .zero, configuration: configuration)
        view.navigationDelegate = context.coordinator
        view.uiDelegate = context.coordinator
        view.allowsBackForwardNavigationGestures = true
        view.load(URLRequest(url: URL(string: "https://\(host)\(workspace.path)")!))
        return view
    }

    func updateUIView(_ view: WKWebView, context: Context) {
        let coordinator = context.coordinator
        coordinator.parent = self
        guard coordinator.lastRetryID != retryID else { return }
        coordinator.lastRetryID = retryID
        // Retry only the fixed entry GET before the first page commits.
        // Never recreate the WebView or replay an auth callback or upload.
        guard !coordinator.hasCommittedPage else { return }
        view.load(URLRequest(url: URL(string: "https://\(host)\(workspace.path)")!))
    }

    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate {
        var parent: WorkspaceWebView
        var lastRetryID: UUID
        private(set) var hasCommittedPage = false

        init(_ parent: WorkspaceWebView) {
            self.parent = parent
            lastRetryID = parent.retryID
        }

        func webView(
            _ view: WKWebView, decidePolicyFor action: WKNavigationAction,
            decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
        ) {
            guard let url = action.request.url else {
                decisionHandler(.cancel)
                return
            }
            // A server-authorized Warehouse redirect must work even if the Driver entry was selected.
            let target: WorkspaceNavigationPolicy.Target = action.targetFrame.map {
                $0.isMainFrame ? .mainFrame : .subframe
            } ?? .newWindow
            switch WorkspaceNavigationPolicy.decision(
                for: url, trustedHost: parent.host, target: target,
                sourceIsMainFrame: action.sourceFrame.isMainFrame,
                userActivated: action.navigationType == .linkActivated,
                method: action.request.httpMethod,
                externalLinksEnabled: Workspace.allowsExternalLinks
            ) {
            case .allow:
                decisionHandler(.allow)
            case .openInWorkspace:
                decisionHandler(.cancel)
                view.load(action.request)
            case .openExternally:
                decisionHandler(.cancel)
                parent.openExternal(url)
            case .cancel:
                decisionHandler(.cancel)
            }
        }

        func webView(
            _ view: WKWebView, requestMediaCapturePermissionFor origin: WKSecurityOrigin,
            initiatedByFrame frame: WKFrameInfo, type: WKMediaCaptureType,
            decisionHandler: @escaping (WKPermissionDecision) -> Void
        ) {
            let cameraOnTMS = frame.isMainFrame && origin.protocol == "https"
                && origin.host == parent.host && (origin.port == 0 || origin.port == 443)
                && type == .camera
            decisionHandler(cameraOnTMS ? .prompt : .deny)
        }

        func webView(_ view: WKWebView, didCommit navigation: WKNavigation!) {
            hasCommittedPage = true
            parent.hasCommittedPage = true
        }

        func webView(_ view: WKWebView, didFinish navigation: WKNavigation!) {
            parent.error = nil
        }

        func webView(_ view: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            show(error)
        }

        func webView(_ view: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            show(error)
        }

        private func show(_ error: Error) {
            let failure = error as NSError
            guard !(failure.domain == NSURLErrorDomain && failure.code == NSURLErrorCancelled) else { return }
            parent.error = "Check your connection and try again."
        }
    }
}
