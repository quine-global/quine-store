#!/usr/bin/env bash
# Packs an extension's Firefox edition into the store:
# extensions/<name>/<name>.xpi, signed by Mozilla, and the updates.json
# Firefox checks for new versions.
#
#   AMO_JWT_ISSUER=… AMO_JWT_SECRET=… tools/pack-xpi.sh <name> <extension checkout>
#
# The checkout's manifest.firefox.json, a JSON merge patch (RFC 7386) over
# its manifest.json, makes the Firefox manifest; it names the add-on's ID
# (browser_specific_settings.gecko.id), which fixes which add-on it is.
#
# Release Firefox runs only add-ons Mozilla signed. web-ext sends this one
# to addons.mozilla.org as unlisted (signed, not listed in their store;
# reviewed automatically, usually in minutes) and fetches the signed .xpi.
# AMO signs each version once: Firefox only updates to a higher version
# anyway. The AMO_JWT_* pair is an AMO API key (README, Firefox).
set -euo pipefail
name=$1 src=$2
here=$(cd "$(dirname "$0")/.." && pwd)
base="https://git.quineglobal.com/quine-global/quine-store.git/tree/extensions/$name"
: "${AMO_JWT_ISSUER:?}" "${AMO_JWT_SECRET:?}"
command -v npx >/dev/null || { echo "$name: Firefox needs node (npx) to sign" >&2; exit 1; }

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
# The extension's tracked files, without tests, tools and packaging.
mkdir "$work/ext"
git -C "$src" ls-files |
  grep -vE '^(test|tests|tools|node_modules|dist|\.forgejo|\.github)/|^(package(-lock)?\.json|manifest\.firefox\.json|README.*|LICENSE.*|\.git.*)$' |
  tar -C "$src" -cf - -T - | tar -C "$work/ext" -xf -
read -r id version < <(python3 - "$work/ext/manifest.json" "$src/manifest.firefox.json" "$base/updates.json?raw=true" <<'PY'
import json, sys
path, patch_path, update_url = sys.argv[1:]

def merge(target, patch):
    if not isinstance(patch, dict):
        return patch
    out = dict(target) if isinstance(target, dict) else {}
    for k, v in patch.items():
        if v is None:
            out.pop(k, None)
        else:
            out[k] = merge(out.get(k), v)
    return out

m = merge(json.load(open(path)), json.load(open(patch_path)))
gecko = m["browser_specific_settings"]["gecko"]
gecko["update_url"] = update_url
json.dump(m, open(path, "w"), indent=2)
print(gecko["id"], m["version"])
PY
)

npx --yes web-ext@10 sign --channel=unlisted --source-dir "$work/ext" \
  --artifacts-dir "$work/signed" --api-key "$AMO_JWT_ISSUER" --api-secret "$AMO_JWT_SECRET" >&2
xpi=$(find "$work/signed" -name '*.xpi' | head -1)
[ -n "$xpi" ] || { echo "$name: AMO returned no signed .xpi" >&2; exit 1; }

out="$here/extensions/$name"
mkdir -p "$out"
cp "$xpi" "$out/$name.xpi"
python3 - "$out/updates.json" "$id" "$version" "$base/$name.xpi?raw=true" "$out/$name.xpi" <<'PY'
import hashlib, json, sys
path, id, version, link, xpi = sys.argv[1:]
sha = hashlib.sha256(open(xpi, "rb").read()).hexdigest()
doc = {"addons": {id: {"updates": [{"version": version, "update_link": link, "update_hash": f"sha256:{sha}"}]}}}
with open(path, "w") as f:
    json.dump(doc, f, indent=2)
    f.write("\n")
PY
echo "$name $version for Firefox, id $id"
