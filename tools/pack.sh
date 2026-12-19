#!/usr/bin/env bash
# Packs an extension into the store: extensions/<name>/<name>.crx, signed
# with its key, and the update.xml Chrome checks for new versions.
#
#   tools/pack.sh <name> <extension dir> <key.pem>
#
# The key fixes the extension's ID: keep it, and use the same one for every
# version, or Chrome sees a different extension. Needs Google Chrome (its
# own packer) and openssl. Chrome only updates to a higher "version" in
# manifest.json, so bump it in the extension before packing a new release.
set -euo pipefail
name=$1 src=$2 key=$3
here=$(cd "$(dirname "$0")/.." && pwd)
base="https://git.quineglobal.com/quine-global/quine-store.git/tree/extensions/$name"
chrome=${CHROME:-"/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"}

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
# The extension's own files: manifest.json and what it names, nothing from
# git, tests or tools.
mkdir "$work/$name"
(cd "$src" && git ls-files -z 2>/dev/null || find . -type f -print0) |
  (cd "$src" && grep -zvE '^(\./)?(test|tests|tools|node_modules)/|^(\./)?(package(-lock)?\.json|README.*|\.git.*)$' |
    xargs -0 -I{} rsync -R "{}" "$work/$name/")
version=$(python3 -c 'import json,sys;print(json.load(open(sys.argv[1]))["version"])' "$work/$name/manifest.json")
python3 - "$work/$name/manifest.json" "$base/update.xml?raw=true" <<'PY'
import json,sys
p,u=sys.argv[1:]; m=json.load(open(p)); m["update_url"]=u
json.dump(m,open(p,"w"),indent=2)
PY

"$chrome" --user-data-dir="$work/profile" --no-first-run --no-message-box \
  --pack-extension="$work/$name" --pack-extension-key="$key" >/dev/null 2>&1
[ "$(head -c 4 "$work/$name.crx")" = Cr24 ] || { echo "Chrome didn't pack $name" >&2; exit 1; }

id=$(openssl pkey -in "$key" -pubout -outform DER | shasum -a 256 | cut -c1-32 | tr 0-9a-f a-p)
out="$here/extensions/$name"
mkdir -p "$out"
cp "$work/$name.crx" "$out/$name.crx"
cat >"$out/update.xml" <<XML
<?xml version='1.0' encoding='UTF-8'?>
<gupdate xmlns='http://www.google.com/update2/response' protocol='2.0'>
  <app appid='$id'>
    <updatecheck codebase='$base/$name.crx?raw=true' version='$version' />
  </app>
</gupdate>
XML
echo "$name $version, id $id"
