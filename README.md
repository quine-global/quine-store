# quine-store

Quine's Chrome extension store. Chrome installs extensions from outside
the Chrome Web Store only when policy allows it, so the store is two
things: the extensions, served from
[git.quineglobal.com](https://git.quineglobal.com/quine-global/quine-store.git),
and a macOS profile that gives Chrome that policy.

## The store

| Extension | What it does | Install | Source |
|---|---|---|---|
| Signed Userscripts (`qglobal`) | Mounts URLs of userscripts signed by authorities you trust | [Install](https://git.quineglobal.com/quine-global/quine-store.git/tree/extensions/qglobal/qglobal.crx?raw=true) | [quine-global/qglobal](https://forge.in.quineglobal.com/quine-global/qglobal) |

**Install** works once the profile is in place ([INSTALL.md](INSTALL.md));
Chrome asks before adding it. This page is the store: Chrome itself can't
search or list one other than its own. Its address, for a bookmark:
[git.quineglobal.com/quine-global/quine-store.git/about](https://git.quineglobal.com/quine-global/quine-store.git/about).

## In Q-Roam

[Q-Roam](https://forge.in.quineglobal.com/Cold-Air-Networks/chromium-fork)
needs no profile: trust this store in `chrome://extensions` → **Sources** →
**Trust a source…**, with its store manifest's address:

    https://git.quineglobal.com/quine-global/quine-store.git/tree/store.json?raw=true

([`store.json`](store.json): its name, description and the prefix its
files live under.)

## How it works

Each extension is `extensions/<name>/<name>.crx` plus its `update.xml`,
which Chrome polls for a newer version. The profile lets Chrome install
from `https://git.quineglobal.com/quine-global/quine-store.git/*`, so
the links above work, and installs the extensions marked `installed` in
[`extensions.txt`](extensions.txt) without asking (Chrome keeps them
updated; they can be turned off but not removed). Removing the profile
removes those.

## Publishing a version

Bump `version` in the extension's `manifest.json` and push it to the
branch in [`extensions.txt`](extensions.txt). Within the hour, the
**Publish** workflow packs and signs it (`tools/publish.sh`), commits
`extensions/<name>/`, and git.quineglobal.com serves it a minute or so
later. Chrome picks it up on its next update check (every few hours;
**Update** in `chrome://extensions` forces it). **Actions → Publish → Run
workflow** skips the wait.

**A new extension:**
1. A key: `openssl genpkey -algorithm RSA -pkeyopt rsa_keygen_bits:2048 -out <name>.pem`.
2. Its line in `extensions.txt`, and the key as the secret `CRX_KEY_<NAME>`
   (upper case, `-` as `_`) here, plus its `env` line in
   `.forgejo/workflows/publish.yml`.
3. Its row in the table above, linking to its `.crx`.
4. To have the profile install it without asking: `installed` on its line
   in `extensions.txt`, then (after its first publish) `tools/profile.py`,
   commit, and reinstall the profile.

By hand, without CI: `tools/pack.sh <name> <checkout> <key.pem>`.
`tools/crx3.py` is the packer (CRX3, standard library and openssl);
`crx3.py verify <file>` checks a `.crx` and prints its ID.

**Keys:** each extension's signing key fixes its ID: lose it and the next
version is a different extension. They live only in this repo's secrets
and a backup, never in the repo (it's public). qglobal's backup is
`~/.config/quine-store/qglobal.pem` on the Mac that made it.
