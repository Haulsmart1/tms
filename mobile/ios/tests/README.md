# iOS navigation regression checks

Run from the repository root on macOS or Linux with Swift installed:

```sh
swiftc mobile/ios/TMSWizard/WorkspaceOrigin.swift mobile/ios/TMSWizard/WorkspaceNavigationPolicy.swift mobile/ios/tests/WorkspaceNavigationTests.swift -o /tmp/tms-ios-navigation-tests
/tmp/tms-ios-navigation-tests
```

Native policy allows the server to route between Driver and Warehouse within the same
WebKit session. It does not grant access to either workspace. Server authorization
and the Warehouse-only changes must be tested independently with synthetic accounts.
The existing picker is an entry choice, not proof of role membership.

The existing email magic-link paste flow remains the fallback. Verified Apple
Universal Links require a confirmed Apple Developer Team ID, associated-domain
entitlement, site association file with the exact app identifier, and device tests.
Do not open or consume one-time tokens automatically in background.

Before TestFlight: confirm Apple Developer team membership, registered bundle
identifier cloud.tmswizard.mobile, distribution signing certificate/private key
or authorized managed signing, matching provisioning profile and App Store Connect
app record. No signing credentials should be committed. Test camera permission,
barcode, POD, offline retry and account switching on a synthetic-data device.

## Isolated simulator target (local only)

The separate `isolated.yml` project uses bundle ID `cloud.tmswizard.mobile.isolated`
and a TEST display name. The default invalid host prevents opening a workspace.
The runtime checks the configured hostname and app-bound domain, refuses the
production hostname and its subdomains, and disables external link handoff.
A different hostname is **not** evidence of database, auth, storage, API or
payment isolation. Verify those independently before configuring any real host.
Use synthetic accounts only. Do not reuse a live preview backend.

Run the additional Foundation tests from the root:

```sh
swiftc mobile/ios/TMSWizard/WorkspaceOrigin.swift mobile/ios/TMSWizard/WorkspaceNavigationPolicy.swift mobile/ios/tests/WorkspaceIsolationTests.swift -o /tmp/tms-ios-isolation-tests
/tmp/tms-ios-isolation-tests
```

On an existing authorized Mac with Xcode and XcodeGen, generate and build locally
without signing or CI dispatch:

```sh
cd mobile/ios
xcodegen generate --spec isolated.yml
xcodebuild -project TMSWizardIsolated.xcodeproj -scheme TMSWizardIsolated -sdk iphonesimulator -destination 'generic/platform=iOS Simulator' -configuration Debug -derivedDataPath build-isolated CODE_SIGNING_ALLOWED=NO build
```

Inspect the built Info.plist to confirm bundle identity, TEST label and matching
TMSWorkspaceHost/WKAppBoundDomains. Confirm the unconfigured app cannot open
a workspace. Only after the integration lead verifies backend isolation, repeat
the build with `TMS_WORKSPACE_HOST=<verified-isolated-hostname>` (host only).
Check the resolved Info.plist again. Test Driver/Warehouse-only routing, denial
of the wrong role and cross-tenant access, auth callback, external/production
redirect rejection, camera/barcode, POD offline/retry and account switching.
WebKit navigation restrictions are not a network sandbox; verify subresource
and API destinations on the isolated backend before use. Do not submit this
test app to any store. Release project and signing remain unchanged.

## Navigation action / popup regression

Run the Foundation-only action matrix without a CI dispatch:

```sh
swiftc mobile/ios/TMSWizard/WorkspaceOrigin.swift mobile/ios/TMSWizard/WorkspaceNavigationPolicy.swift mobile/ios/tests/WorkspaceActionTests.swift -o /tmp/tms-ios-action-tests
/tmp/tms-ios-action-tests
```

Normal trusted in-frame navigation (including authentication POSTs and redirects)
is preserved. Only explicitly tapped main-frame GET popup links may reopen in
the existing workspace; automatic popups and popup form submissions must not
replace the current page. External handoff is restricted to user-tapped
main-frame GET links and remains disabled in the isolated build. Device
acceptance must check these cases with actual WKNavigationAction frame and
method values, along with magic-link login, barcode and POD retry. This is
not a server authorization or network isolation boundary.

## Installed bundle identity regression

```sh
swiftc mobile/ios/TMSWizard/WorkspaceOrigin.swift mobile/ios/tests/WorkspaceIdentityTests.swift -o /tmp/tms-ios-identity-tests
/tmp/tms-ios-identity-tests
```

The runtime requires the compiled variant, installed bundle ID and resolved
app-bound domains to agree before exposing either workspace. Check the default
isolated app, a configured isolated app (only after independent backend
verification), and a production-equivalent simulator build. A mismatch must
show a configuration error without creating a web view or making a request.
This is an initial launch check, not network or tenant isolation proof.
