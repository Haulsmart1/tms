"""Verify the packaged Android manifest offline; requires apkanalyzer for real APKs.
Run --self-test without an SDK. Manifest checks are not device or backend tests.
"""
import argparse
import re
import subprocess
import unittest
import xml.etree.ElementTree as ET

ANDROID = '{http://schemas.android.com/apk/res/android}'
PACKAGE = 'cloud.tmswizard.mobile'
PRODUCTION = 'https://tmswizard.cloud'
UNCONFIGURED = 'https://tms-isolated.invalid'
PICKER = PACKAGE + '.WorkspaceActivity'
BROWSER = 'com.google.androidbrowserhelper.trusted.LauncherActivity'
DEFAULT_URL = 'android.support.customtabs.trusted.DEFAULT_URL'
FALLBACK = 'android.support.customtabs.trusted.FALLBACK_STRATEGY'


def expected_origin(variant, origin=None):
    if variant == 'production':
        if origin is not None and origin != PRODUCTION:
            raise ValueError('Production variant must retain its production origin')
        return PRODUCTION
    origin = UNCONFIGURED if origin is None else origin
    if not re.fullmatch(r'https://[a-z0-9-]+(?:\.[a-z0-9-]+)+', origin):
        raise ValueError('Isolated variant requires a bare HTTPS origin')
    host = origin.removeprefix('https://')
    if host == 'tmswizard.cloud' or host.endswith('.tmswizard.cloud'):
        raise ValueError('Isolated variant must not target the live domain')
    return origin


def verify_manifest(xml, variant, origin=None):
    """Return errors from the final merged manifest, not source placeholders."""
    target = expected_origin(variant, origin)
    package = PACKAGE + ('.isolated' if variant == 'isolated' else '')
    root = ET.fromstring(xml)
    errors = []

    def require(condition, message):
        if not condition:
            errors.append(message)

    require(root.tag == 'manifest' and root.get('package') == package,
            'Unexpected APK package identity')
    app = root.find('application')
    if app is None:
        return errors + ['Missing application']
    for name in ('allowBackup', 'usesCleartextTraffic'):
        require(app.get(ANDROID + name) == 'false', f'{name} must be false')

    def name_of(node):
        name = node.get(ANDROID + 'name', '')
        if name.startswith('.'):
            return package + name
        return name if '.' in name else package + '.' + name

    components = app.findall('activity') + app.findall('activity-alias')
    for name, exported in ((PICKER, 'true'), (BROWSER, 'false')):
        matches = [node for node in components if name_of(node) == name]
        require(len(matches) == 1 and matches[0].tag == 'activity',
                f'Expected exactly one {name} activity')
        if len(matches) != 1:
            continue
        node = matches[0]
        require(node.get(ANDROID + 'exported') == exported,
                f'{name} exported must be {exported}')
        if name == BROWSER:
            for key, expected in ((DEFAULT_URL, target + '/driver/dashboard'),
                                  (FALLBACK, 'customtabs')):
                values = [m.get(ANDROID + 'value') for m in node.findall('meta-data')
                          if m.get(ANDROID + 'name') == key]
                require(values == [expected], f'Unexpected browser metadata: {key}')
            require(not node.findall('intent-filter'), 'Browser must have no intent filters')

    launchers = []
    for node in components:
        for filt in node.findall('intent-filter'):
            actions = {a.get(ANDROID + 'name') for a in filt.findall('action')}
            categories = {c.get(ANDROID + 'name') for c in filt.findall('category')}
            if 'android.intent.category.LAUNCHER' in categories:
                require(actions == {'android.intent.action.MAIN'} and not filt.findall('data'),
                        'Launcher filter must be MAIN without URI data')
                launchers.append(name_of(node))
            if name_of(node) == PICKER:
                require(actions == {'android.intent.action.MAIN'} and not filt.findall('data'),
                        'Picker must not accept external URI/deep-link filters')
        if node.tag == 'activity-alias' and node.get(ANDROID + 'exported') != 'false':
            target_activity = node.get(ANDROID + 'targetActivity', '')
            require(target_activity not in (BROWSER, '.' + BROWSER),
                    'Exported alias must not expose the browser')
    require(launchers == [PICKER], 'Picker must be the only launcher')
    return errors


class ManifestTests(unittest.TestCase):
    @staticmethod
    def fixture(variant='isolated', origin=UNCONFIGURED):
        package = PACKAGE + ('.isolated' if variant == 'isolated' else '')
        return f'''<manifest xmlns:android="http://schemas.android.com/apk/res/android" package="{package}">
          <application android:allowBackup="false" android:usesCleartextTraffic="false">
            <activity android:name="{PICKER}" android:exported="true">
              <intent-filter><action android:name="android.intent.action.MAIN"/>
                <category android:name="android.intent.category.LAUNCHER"/></intent-filter>
            </activity>
            <activity android:name="{BROWSER}" android:exported="false">
              <meta-data android:name="{DEFAULT_URL}" android:value="{origin}/driver/dashboard"/>
              <meta-data android:name="{FALLBACK}" android:value="customtabs"/>
            </activity>
          </application></manifest>'''

    def test_valid_variants(self):
        for variant, origin in [('isolated', UNCONFIGURED),
                                ('isolated', 'https://synthetic.example.test'),
                                ('production', PRODUCTION)]:
            with self.subTest(variant=variant, origin=origin):
                self.assertEqual(verify_manifest(self.fixture(variant, origin), variant, origin), [])

    def test_bad_origins(self):
        for origin in [PRODUCTION, 'https://preview.tmswizard.cloud', 'http://example.test',
                       'https://example.test/', 'https://example.test:443',
                       'https://example.test?x=1', 'https://a@example.test', '']:
            with self.subTest(origin=origin), self.assertRaises(ValueError):
                expected_origin('isolated', origin)
        with self.assertRaises(ValueError):
            expected_origin('production', UNCONFIGURED)

    def test_unsafe_manifest_mutations(self):
        xml = self.fixture()
        changes = [
            (f'package="{PACKAGE}.isolated"', f'package="{PACKAGE}"'),
            ('android:allowBackup="false"', 'android:allowBackup="true"'),
            ('android:usesCleartextTraffic="false"', 'android:usesCleartextTraffic="true"'),
            (f'android:name="{BROWSER}" android:exported="false"', f'android:name="{BROWSER}" android:exported="true"'),
            (f'android:name="{PICKER}" android:exported="true"', f'android:name="{PICKER}" android:exported="false"'),
            (UNCONFIGURED, PRODUCTION),
            ('/driver/dashboard', '/warehouse'),
            ('android:value="customtabs"', 'android:value="webview"'),
            ('android.intent.action.MAIN', 'android.intent.action.VIEW'),
            ('</intent-filter>', '<data android:scheme="https"/></intent-filter>'),
            ('</application>', f'<activity-alias android:name=".Unsafe" android:exported="true" android:targetActivity="{BROWSER}"/></application>'),
            ('</application>', '<activity android:name=".Extra"><intent-filter><action android:name="android.intent.action.MAIN"/><category android:name="android.intent.category.LAUNCHER"/></intent-filter></activity></application>'),
            ('</activity>\n          </application>', '<intent-filter/></activity>\n          </application>'),
        ]
        for old, new in changes:
            with self.subTest(old=old, new=new):
                self.assertIn(old, xml)
                self.assertTrue(verify_manifest(xml.replace(old, new), 'isolated'))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--self-test', action='store_true')
    parser.add_argument('--variant', choices=['isolated', 'production'])
    parser.add_argument('--origin', help='Expected isolated HTTPS origin; default is fail-closed')
    parser.add_argument('--apkanalyzer', default='apkanalyzer')
    parser.add_argument('apk', nargs='?')
    args = parser.parse_args()
    if args.self_test:
        return 0 if unittest.TextTestRunner(verbosity=2).run(
            unittest.defaultTestLoader.loadTestsFromTestCase(ManifestTests)).wasSuccessful() else 1
    if not args.apk or not args.variant:
        parser.error('Provide --variant and the APK path, or --self-test')
    try:
        expected_origin(args.variant, args.origin)
        xml = subprocess.run([args.apkanalyzer, 'manifest', 'print', args.apk],
                             check=True, capture_output=True, text=True).stdout
        errors = verify_manifest(xml, args.variant, args.origin)
    except (OSError, subprocess.CalledProcessError, ValueError, ET.ParseError) as exc:
        print(f'APK verification could not run: {exc}')
        return 1
    if errors:
        for error in errors:
            print(f'FAIL: {error}')
        return 1
    print('Packaged manifest checks passed; no device, signing or backend acceptance implied.')
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
