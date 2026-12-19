#!/usr/bin/env python3
"""Writes policy/quine-store.mobileconfig: a macOS profile with Chrome
policy that lets Chrome install extensions from this store (its page's
Install links), and installs the ones marked `installed` in
extensions.txt (normal_installed: Chrome keeps them updated; they can be
turned off, not removed).

    tools/profile.py

Run it after changing what's `installed`, and reinstall the profile: its
fixed identifiers make the new one replace the old.
"""
import pathlib
import plistlib
import re

here = pathlib.Path(__file__).resolve().parent.parent
store = "https://git.quineglobal.com/quine-global/quine-store.git"
source = store + "/*"

marked = [
    line.split()[0]
    for line in (here / "extensions.txt").read_text().splitlines()
    if line.strip() and not line.startswith("#") and "installed" in line.split()[3:]
]
installed = {}
for name in marked:
    update = here / "extensions" / name / "update.xml"
    if not update.exists():
        raise SystemExit(f"{name} is marked installed but not published yet")
    appid = re.search(r"appid='([a-p]{32})'", update.read_text()).group(1)
    installed[appid] = {
        "installation_mode": "normal_installed",
        "update_url": f"{store}/tree/extensions/{name}/update.xml?raw=true",
    }

chrome = {
    "PayloadType": "com.google.Chrome",
    "PayloadVersion": 1,
    "PayloadIdentifier": "com.quineglobal.store.chrome",
    "PayloadUUID": "6B0E3A52-8C1F-4F0B-9A55-2D7C4E1A9F01",
    "PayloadDisplayName": "Chrome: Quine store",
    "ExtensionInstallSources": [source],
    "ExtensionSettings": {"*": {"install_sources": [source]}, **installed},
}
profile = {
    "PayloadType": "Configuration",
    "PayloadVersion": 1,
    "PayloadIdentifier": "com.quineglobal.store",
    "PayloadUUID": "6B0E3A52-8C1F-4F0B-9A55-2D7C4E1A9F00",
    "PayloadDisplayName": "Quine store for Chrome",
    "PayloadDescription": (
        "Lets Chrome install extensions from Quine's store "
        "(git.quineglobal.com/quine-global/quine-store), and installs "
        + (", ".join(marked) or "none of them") + "."
    ),
    "PayloadOrganization": "Quine",
    "PayloadScope": "System",
    "PayloadRemovalDisallowed": False,
    "PayloadContent": [chrome],
}
out = here / "policy" / "quine-store.mobileconfig"
out.parent.mkdir(exist_ok=True)
with open(out, "wb") as f:
    plistlib.dump(profile, f)
print(f"{out}: {len(installed)} extension(s)")
