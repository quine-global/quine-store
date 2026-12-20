#!/usr/bin/env python3
"""Writes policy/quine-store.mobileconfig: a macOS profile with Chrome
policy that lets Chrome install extensions from this store (its page's
Install links), and installs the ones marked `installed` in
extensions.txt (normal_installed: Chrome keeps them updated; they can be
turned off, not removed). For those with a published Firefox edition
(extensions/<name>/updates.json), Firefox Developer Edition policy does
the same, after turning off Mozilla's signature check: the store's
.xpis are unsigned (README, Firefox).

    tools/profile.py

Run it after changing what's `installed`, and reinstall the profile: its
fixed identifiers make the new one replace the old.
"""
import json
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
firefox = {}
firefox_names = []
for name in marked:
    update = here / "extensions" / name / "update.xml"
    if not update.exists():
        raise SystemExit(f"{name} is marked installed but not published yet")
    appid = re.search(r"appid='([a-p]{32})'", update.read_text()).group(1)
    installed[appid] = {
        "installation_mode": "normal_installed",
        "update_url": f"{store}/tree/extensions/{name}/update.xml?raw=true",
    }
    updates = here / "extensions" / name / "updates.json"
    if updates.exists():
        firefox_names.append(name)
        for addon_id in json.loads(updates.read_text())["addons"]:
            # Firefox then updates it from the update_url in its manifest.
            firefox[addon_id] = {
                "installation_mode": "normal_installed",
                "install_url": f"{store}/tree/extensions/{name}/{name}.xpi?raw=true",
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
# Firefox reads policy from its app's macOS preferences domain (Developer
# Edition's own, not release Firefox's, which can't run unsigned add-ons),
# and only when EnterprisePoliciesEnabled is set.
firefox_payload = {
    "PayloadType": "org.mozilla.firefoxdeveloperedition",
    "PayloadVersion": 1,
    "PayloadIdentifier": "com.quineglobal.store.firefox",
    "PayloadUUID": "6B0E3A52-8C1F-4F0B-9A55-2D7C4E1A9F02",
    "PayloadDisplayName": "Firefox Developer Edition: Quine store",
    "EnterprisePoliciesEnabled": True,
    "Preferences": {"xpinstall.signatures.required": {"Value": False, "Status": "locked"}},
    "ExtensionSettings": {
        # With signing off, where add-ons come from is the check.
        "*": {"install_sources": [source, "https://addons.mozilla.org/*"]},
        **firefox,
    },
}
browsers = "Chrome and Firefox" if firefox else "Chrome"
profile = {
    "PayloadType": "Configuration",
    "PayloadVersion": 1,
    "PayloadIdentifier": "com.quineglobal.store",
    "PayloadUUID": "6B0E3A52-8C1F-4F0B-9A55-2D7C4E1A9F00",
    "PayloadDisplayName": f"Quine store for {browsers}",
    "PayloadDescription": (
        "Lets Chrome" + (" and Firefox Developer Edition" if firefox else "")
        + " install extensions from Quine's store "
        "(git.quineglobal.com/quine-global/quine-store), and installs "
        + (", ".join(marked) or "none of them")
        + (" in Chrome, and " + ", ".join(firefox_names) + " in Firefox Developer Edition" if firefox else "")
        + "."
    ),
    "PayloadOrganization": "Quine",
    "PayloadScope": "System",
    "PayloadRemovalDisallowed": False,
    "PayloadContent": [chrome] + ([firefox_payload] if firefox else []),
}
out = here / "policy" / "quine-store.mobileconfig"
out.parent.mkdir(exist_ok=True)
with open(out, "wb") as f:
    plistlib.dump(profile, f)
print(f"{out}: {len(installed)} for Chrome, {len(firefox)} for Firefox")
