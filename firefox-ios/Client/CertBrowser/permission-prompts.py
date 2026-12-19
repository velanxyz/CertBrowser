import plistlib
import sys
from pathlib import Path


def personalize(path, name):
    data = path.read_bytes()
    values = plistlib.loads(data)
    updated = {
        key: value.replace("Firefox", name) if key.endswith("UsageDescription") and isinstance(value, str) else value
        for key, value in values.items()
    }
    if "UIApplicationShortcutItems" in values:
        updated["UIApplicationShortcutItems"] = [
            item for item in values["UIApplicationShortcutItems"]
            if not item["UIApplicationShortcutItemType"].endswith(".AppIcon")
        ]
    if updated != values:
        fmt = plistlib.FMT_BINARY if data.startswith(b"bplist") else plistlib.FMT_XML
        path.write_bytes(plistlib.dumps(updated, fmt=fmt, sort_keys=False))


if __name__ == "__main__":
    info = Path(sys.argv[1])
    app = plistlib.loads(info.read_bytes())
    if app.get("CertBrowserPersonalBuild") == "YES":
        for path in [info, *info.parent.glob("*.lproj/InfoPlist.strings")]:
            personalize(path, app["CFBundleDisplayName"])
