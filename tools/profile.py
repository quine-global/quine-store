#!/usr/bin/env python3
"""Writes policy/quine-store.mobileconfig: a macOS profile with Chrome
policy that lets Chrome install extensions from this store, and installs
every extension in extensions/ (normal_installed: Chrome keeps it updated;
you can turn it off, not remove it).

    tools/profile.py

Run it after adding an extension, and reinstall the profile: its fixed
identifiers make the new one replace the old.
"""
import pathlib
import plistlib
import re

here = pathlib.Path(__file__).resolve().parent.parent
store = "https://git.quineglobal.com/quine-global/quine-store.git"
source = store + "/*"

installed = {}
for update in sorted(here.glob("extensions/*/update.xml")):
    appid = re.search(r"appid='([a-p]{32})'", update.read_text()).group(1)
    name = update.parent.name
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
        "(git.quineglobal.com/quine-global/quine-store), and installs its "
        f"extensions: {', '.join(sorted(p.parent.name for p in here.glob('extensions/*/update.xml')))}."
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
