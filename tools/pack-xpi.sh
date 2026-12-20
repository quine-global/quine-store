#!/usr/bin/env bash
# Packs an extension's Firefox edition into the store:
# extensions/<name>/<name>.xpi and the updates.json Firefox checks for new
# versions.
#
#   tools/pack-xpi.sh <name> <extension checkout>
#
# The checkout's manifest.firefox.json, a JSON merge patch (RFC 7386) over
# its manifest.json, makes the Firefox manifest; it names the add-on's ID
# (browser_specific_settings.gecko.id), which fixes which add-on it is.
#
# The .xpi is unsigned: nothing goes to Mozilla. Release Firefox refuses
# it; Developer Edition, Nightly and ESR take it with
# xpinstall.signatures.required off (INSTALL.md).
set -euo pipefail
name=$1 src=$2
here=$(cd "$(dirname "$0")/.." && pwd)
base="https://git.quineglobal.com/quine-global/quine-store.git/tree/extensions/$name"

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

# Sorted, with fixed times: the same files make the same .xpi.
xpi=$work/$name.xpi
python3 - "$work/ext" "$xpi" <<'PY'
import pathlib, sys, zipfile
src, out = pathlib.Path(sys.argv[1]), sys.argv[2]
with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED) as z:
    for f in sorted(p for p in src.rglob("*") if p.is_file()):
        info = zipfile.ZipInfo(f.relative_to(src).as_posix(), (1980, 1, 1, 0, 0, 0))
        info.compress_type = zipfile.ZIP_DEFLATED
        z.writestr(info, f.read_bytes())
PY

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
