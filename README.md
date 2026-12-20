# quine-store

Quine's extension store, for Chrome and Firefox. Chrome installs
extensions from outside the Chrome Web Store only when policy allows it,
and Firefox only those Mozilla signed, so the store is two things: the
extensions, served from
[git.quineglobal.com](https://git.quineglobal.com/quine-global/quine-store.git)
(the Firefox ones signed through addons.mozilla.org, but not listed there),
and a macOS profile with the browsers' policy that installs them.

## The store

| Extension | What it does | Install | Source |
|---|---|---|---|
| GlobalOS (`qglobal`) | Mounts URLs of userscripts signed by authorities you trust | [Chrome](https://git.quineglobal.com/quine-global/quine-store.git/tree/extensions/qglobal/qglobal.crx?raw=true) · [Firefox](https://git.quineglobal.com/quine-global/quine-store.git/tree/extensions/qglobal/qglobal.xpi?raw=true) | [quine-global/qglobal](https://forge.in.quineglobal.com/quine-global/qglobal) |

**Chrome** works once the profile is in place ([INSTALL.md](INSTALL.md));
Chrome asks before adding it. **Firefox** needs no profile: the link
downloads the `.xpi`; open it in Firefox (drag it onto a window, or
**File → Open File…**) and Firefox asks before adding it. It updates
itself either way. This page is the store: Chrome itself can't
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
which Chrome polls for a newer version; and, if it has a Firefox edition,
`<name>.xpi` plus its `updates.json`, which Firefox polls. The profile lets Chrome install
from `https://git.quineglobal.com/quine-global/quine-store.git/*`, so
the links above work, and installs the extensions marked `installed` in
[`extensions.txt`](extensions.txt) without asking (Chrome keeps them
updated; they can be turned off but not removed). Its Firefox policy
installs the Firefox editions of those the same way. Removing the profile
removes those.

## Publishing a version

Bump `version` in the extension's `manifest.json` and push it to the
branch in [`extensions.txt`](extensions.txt). Within the hour, the
**Publish** workflow packs and signs it (`tools/publish.sh`), for Firefox
too if it has a `manifest.firefox.json` (`tools/pack-xpi.sh`), commits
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
5. For Firefox: a `manifest.firefox.json` in its source (qglobal's README
   explains it), a second link in the table, and `tools/profile.py` again
   after its first Firefox publish.

### Firefox

Release Firefox runs only add-ons Mozilla signed, so `tools/pack-xpi.sh`
uploads each version to addons.mozilla.org as *unlisted* (`web-ext sign
--channel=unlisted`): Mozilla signs it, reviews it automatically (usually
in minutes), and doesn't list it in their store. The `.xpi` is served from
here like the `.crx`.

That takes an AMO API key: on addons.mozilla.org, signed in as the
account that owns the store's add-ons, **Tools → Manage API Keys**. Its
JWT issuer and secret are this repo's secrets `AMO_JWT_ISSUER` and
`AMO_JWT_SECRET`; one key signs every extension. An add-on's ID (its
`browser_specific_settings.gecko.id`) belongs to the AMO account that
first signed it, and fixes which add-on it is, like a `.crx` key.

By hand, without CI: `tools/pack.sh <name> <checkout> <key.pem>`, and
`AMO_JWT_ISSUER=… AMO_JWT_SECRET=… tools/pack-xpi.sh <name> <checkout>`
(Node, for `npx web-ext`).
`tools/crx3.py` is the packer (CRX3, standard library and openssl);
`crx3.py verify <file>` checks a `.crx` and prints its ID.

**Keys:** each extension's signing key fixes its ID: lose it and the next
version is a different extension. They live only in this repo's secrets
and a backup, never in the repo (it's public). qglobal's backup is
`~/.config/quine-store/qglobal.pem` on the Mac that made it.
