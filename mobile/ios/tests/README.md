# iOS navigation regression checks

Run from the repository root on macOS or Linux with Swift installed:

```sh
swiftc mobile/ios/TMSWizard/WorkspaceNavigationPolicy.swift mobile/ios/tests/WorkspaceNavigationTests.swift -o /tmp/tms-ios-navigation-tests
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
