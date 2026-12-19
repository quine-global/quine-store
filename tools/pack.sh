#!/usr/bin/env bash
# Packs an extension into the store: extensions/<name>/<name>.crx, signed
# with its key (tools/crx3.py), and the update.xml Chrome checks for new
# versions.
#
#   tools/pack.sh <name> <extension checkout> <key.pem>
#
# The key fixes the extension's ID: use the same one for every version, or
# Chrome sees a different extension. Chrome only updates to a higher
# "version" in manifest.json.
set -euo pipefail
name=$1 src=$2 key=$3
here=$(cd "$(dirname "$0")/.." && pwd)
base="https://git.quineglobal.com/quine-global/quine-store.git/tree/extensions/$name"

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
# The extension's tracked files, without tests, tools and packaging.
mkdir "$work/ext"
git -C "$src" ls-files |
  grep -vE '^(test|tests|tools|node_modules|\.forgejo|\.github)/|^(package(-lock)?\.json|README.*|LICENSE.*|\.git.*)$' |
  tar -C "$src" -cf - -T - | tar -C "$work/ext" -xf -
version=$(python3 -c 'import json,sys;print(json.load(open(sys.argv[1]))["version"])' "$work/ext/manifest.json")
python3 - "$work/ext/manifest.json" "$base/update.xml?raw=true" <<'PY'
import json,sys
p,u=sys.argv[1:]; m=json.load(open(p)); m["update_url"]=u
json.dump(m,open(p,"w"),indent=2)
PY

id=$(python3 "$here/tools/crx3.py" pack "$work/ext" "$key" "$work/$name.crx")
[ "$(python3 "$here/tools/crx3.py" verify "$work/$name.crx")" = "$id" ]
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
