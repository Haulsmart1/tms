# Android isolated acceptance

The existing debug and release variants use the live website. Do not use
synthetic accounts or test PODs against those variants. The separate
`isolated` build type has application ID `cloud.tmswizard.mobile.isolated`,
a TEST launcher label, no production asset statement, and a deliberately
unresolvable default host. Both picker routes refuse to launch a browser with
that default and display a configuration message, including after resume.
It does not change the release signing configuration.

After the integration lead has verified a separate backend, tenant, storage,
authentication callbacks and sandbox-only billing, build on a local SDK:

```sh
cd mobile/android
gradle --no-daemon -PtmsIsolatedOrigin=https://synthetic.example.test :app:assembleIsolated
adb install app/build/outputs/apk/isolated/app-isolated.apk
```

Replace the example with the verified isolated HTTPS origin (no path, port,
trailing slash, credentials or query). The live TMS domain and its subdomains
are refused. A different hostname alone does **not** establish backend
isolation. Verify redirect destinations, database identity and storage before
any authenticated test; abort if redirected to production. The test variant
does not prevent a browser from navigating to other origins. Use a fresh
emulator/browser profile without live credentials.

The test APK can use Custom Tabs until an isolated Digital Asset Links
statement is verified for its distinct package and debug certificate. Do not
add the test package or debug certificate to the production asset statement.

Run the host-JVM smoke checks from the repository root:

```sh
python3 mobile/android/tests/workspace_smoke.py
```

Device acceptance still requires actual SDK compilation, login/logout with
synthetic Driver and Warehouse accounts, denied cross-role/tenant access,
system Back, camera/barcode permissions and denial/retry, offline POD capture
and reconnect without duplicate uploads, and evidence persistence on process
death. No store submission, release signature or device acceptance is implied
by the host-JVM smoke checks.
