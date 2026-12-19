# quine-store

Quine's Chrome extension store. Chrome installs extensions from outside
the Chrome Web Store only when policy allows it, so the store is two
things: the extensions, served from
[git.quineglobal.com](https://git.quineglobal.com/quine-global/quine-store.git),
and a macOS profile that gives Chrome that policy.

## Install (macOS)

1. Open [`policy/quine-store.mobileconfig`](policy/quine-store.mobileconfig).
2. **System Settings → General → Device Management**: under
   **Downloaded**, open **Quine store for Chrome** and click **Install**.
3. In Chrome, `chrome://policy` → **Reload policies**. Every extension in
   the store appears in `chrome://extensions`, installed by your
   organization.
4. For Signed Userscripts (qglobal): its details page → turn on
   **Allow User Scripts**. Policy can't.

The profile lets Chrome install from
`https://git.quineglobal.com/quine-global/quine-store.git/*`, and installs
each extension here as `normal_installed`: Chrome keeps it updated, and it
can be turned off but not removed. Removing the profile removes both.

Whether Chrome honours this from a profile installed by hand, rather than
one pushed by MDM, is what we're testing first. If `chrome://policy` shows
the policies but nothing installs, that's the reason.

## Extensions

| Name | ID | Source |
|---|---|---|
| `qglobal` (Signed Userscripts) | `iahboniflcglljmpodbkhhjpgkmpekho` | [quine-global/qglobal](https://forge.in.quineglobal.com/quine-global/qglobal) |

Each is `extensions/<name>/<name>.crx` plus its `update.xml`, which Chrome
polls for a newer version.

## Publishing a version

1. Bump `version` in the extension's `manifest.json` (Chrome only updates
   to a higher one).
2. `tools/pack.sh <name> <extension checkout> <key.pem>`: packs it with
   Chrome's own packer and writes its `update.xml`.
3. For a new extension: `tools/profile.py`, and reinstall the profile.
4. Commit and push. git.quineglobal.com serves the default branch within
   a minute or so, and Chrome picks the update up on its next check
   (every few hours; **Update** in `chrome://extensions` forces it).

**Keys:** each extension's signing key fixes its ID: lose it and the next
version is a different extension. They're kept out of this repo (it's
public); qglobal's is in `~/.config/quine-store/qglobal.pem` on the Mac
that made it.
