"""Check the resolved Info.plist of a built TMS .app; not a signing or network test."""
import argparse
import plistlib
import re
from pathlib import Path
from tempfile import TemporaryDirectory

PRODUCTION = "tmswizard.cloud"
UNCONFIGURED = "tms-isolated.invalid"


def isolated_host(host):
    labels = host.split(".")
    return (
        len(host) <= 253 and len(labels) >= 2
        and re.match(r"[a-z]", labels[-1]) is not None
        and all(re.fullmatch(r"[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?", x) for x in labels)
        and host != PRODUCTION and not host.endswith("." + PRODUCTION)
        and not host.endswith(".invalid")
    )


def verify(app, variant, origin=None):
    if variant == "production" and origin is not None:
        raise ValueError("Production does not accept an origin override")
    if origin is not None and not isolated_host(origin):
        raise ValueError("Invalid isolated hostname")
    if app.suffix != ".app" or not app.is_dir():
        raise ValueError("Supply a built .app directory")
    with (app / "Info.plist").open("rb") as f:
        info = plistlib.load(f)
    test = variant == "isolated"
    host = (origin or UNCONFIGURED) if test else PRODUCTION
    expected = {
        "CFBundleIdentifier": "cloud.tmswizard.mobile" + (".isolated" if test else ""),
        "CFBundleDisplayName": "TMS Wizard" + (" TEST" if test else ""),
        "CFBundlePackageType": "APPL",
        "WKAppBoundDomains": [host],
    }
    for key, value in expected.items():
        if info.get(key) != value:
            raise ValueError(f"Unexpected {key}")
    if (test and info.get("TMSWorkspaceHost") != host) or (not test and "TMSWorkspaceHost" in info):
        raise ValueError("Unexpected TMSWorkspaceHost")
    if info.get("NSAppTransportSecurity", {}) != {}:
        raise ValueError("Unexpected transport security overrides")
    for key in ("NSCameraUsageDescription", "NSLocationWhenInUseUsageDescription"):
        if not isinstance(info.get(key), str) or not info[key].strip():
            raise ValueError(f"Missing {key}")
    exe = info.get("CFBundleExecutable")
    if not isinstance(exe, str) or not exe or Path(exe).name != exe or exe in (".", ".."):
        raise ValueError("Invalid bundle executable name")
    if not (app / exe).is_file():
        raise ValueError("Bundle executable missing")


def self_test():
    count = 0
    with TemporaryDirectory() as temp:
        app = Path(temp) / "Synthetic.app"
        app.mkdir()
        (app / "Synthetic").touch()
        common = {"CFBundlePackageType": "APPL", "CFBundleExecutable": "Synthetic",
                  "NSCameraUsageDescription": "Synthetic camera", "NSLocationWhenInUseUsageDescription": "Synthetic location"}
        for variant, origin in (("production", None), ("isolated", None), ("isolated", "test.example.org")):
            test = variant == "isolated"
            host = (origin or UNCONFIGURED) if test else PRODUCTION
            info = dict(common, CFBundleIdentifier="cloud.tmswizard.mobile" + (".isolated" if test else ""),
                        CFBundleDisplayName="TMS Wizard" + (" TEST" if test else ""), WKAppBoundDomains=[host])
            if test:
                info["TMSWorkspaceHost"] = host
            def write(data):
                with (app / "Info.plist").open("wb") as f:
                    plistlib.dump(data, f, fmt=plistlib.FMT_BINARY)
            write(info)
            verify(app, variant, origin)
            count += 1
            for key, bad in (("CFBundleIdentifier", "wrong"), ("CFBundleDisplayName", "wrong"),
                             ("CFBundlePackageType", "BNDL"), ("WKAppBoundDomains", [host, "other.example.org"]),
                             ("WKAppBoundDomains", ["wrong.example.org"]), ("TMSWorkspaceHost", "wrong.example.org"),
                             ("NSAppTransportSecurity", {"NSAllowsArbitraryLoads": True}),
                             ("NSCameraUsageDescription", ""), ("NSLocationWhenInUseUsageDescription", " "),
                             ("CFBundleExecutable", "../Synthetic"), ("CFBundleExecutable", "missing")):
                write(dict(info, **{key: bad}))
                try:
                    verify(app, variant, origin)
                except ValueError:
                    count += 1
                else:
                    raise AssertionError(f"Accepted unsafe {variant} {key}")
        for host in (PRODUCTION, "sub." + PRODUCTION, UNCONFIGURED, "https://test.example.org", "test.example.org:443", "TEST.example.org", "test..org", "-test.org", "127.0.0.1"):
            if isolated_host(host):
                raise AssertionError(f"Accepted unsafe origin {host}")
            count += 1
    print(f"{count} synthetic bundle/origin checks passed")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("app", type=Path, nargs="?")
    parser.add_argument("--variant", choices=("production", "isolated"))
    parser.add_argument("--origin", help="Independently verified isolated hostname only")
    parser.add_argument("--self-test", action="store_true")
    args = parser.parse_args()
    if args.self_test:
        self_test()
    elif args.app and args.variant:
        try:
            verify(args.app, args.variant, args.origin)
        except (ValueError, OSError, plistlib.InvalidFileException) as exc:
            parser.exit(1, f"Bundle verification failed: {exc}\n")
        print("Resolved bundle metadata checks passed (not signing or backend isolation)")
    else:
        parser.error("Specify --self-test or --variant and a built .app")
