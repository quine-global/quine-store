#!/usr/bin/env bash
# For each extension in extensions.txt: if its source's manifest.json has a
# higher version than the store's update.xml, pack it (tools/pack.sh); and
# if the source has a Firefox edition (manifest.firefox.json) and a higher
# version than the store's updates.json, pack and sign that
# (tools/pack-xpi.sh). Prints what it packed; the workflow commits it.
#
# Keys come from the environment: CRX_KEY_<NAME> (upper case, - as _),
# the PEM itself, and for Firefox AMO_JWT_ISSUER and AMO_JWT_SECRET, the
# store's AMO API key. SOURCE_URL, if set, replaces https://forge.in.quineglobal.com
# in the source URLs (CI reaches the forge at localhost).
set -euo pipefail
here=$(cd "$(dirname "$0")/.." && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
status=0

# newer <old> <new>: whether <new> is a higher version than <old> (or there
# is no <old>).
newer() { [ -z "$1" ] || [ "$(printf '%s\n%s\n' "$1" "$2" | sort -V | tail -1)" != "$1" ]; }

while read -r name repo branch _; do
  case $name in '' | '#'*) continue ;; esac
  [ -n "${SOURCE_URL:-}" ] && repo=${repo/https:\/\/forge.in.quineglobal.com/$SOURCE_URL}
  git clone -q --depth 1 --branch "$branch" "$repo" "$work/$name"
  new=$(python3 -c 'import json,sys;print(json.load(open(sys.argv[1]))["version"])' "$work/$name/manifest.json")
  old=$(sed -n "s/.*<updatecheck .*version='\([^']*\)'.*/\1/p" "$here/extensions/$name/update.xml" 2>/dev/null || true)
  var="CRX_KEY_$(echo "$name" | tr 'a-z-' 'A-Z_')"
  if ! newer "$old" "$new"; then
    echo "$name: $old is current"
  elif [ -z "${!var:-}" ]; then
    echo "$name: $new is newer than ${old:-nothing}, but $var isn't set"
    status=1
  else
    (umask 077 && printf '%s\n' "${!var}" >"$work/key.pem")
    "$here/tools/pack.sh" "$name" "$work/$name" "$work/key.pem" || status=1
    rm -f "$work/key.pem"
  fi

  [ -f "$work/$name/manifest.firefox.json" ] || continue
  old=$(python3 -c 'import json,sys
for a in json.load(open(sys.argv[1]))["addons"].values(): print(a["updates"][-1]["version"])' "$here/extensions/$name/updates.json" 2>/dev/null || true)
  if ! newer "$old" "$new"; then
    echo "$name: $old for Firefox is current"
  elif [ -z "${AMO_JWT_ISSUER:-}" ] || [ -z "${AMO_JWT_SECRET:-}" ]; then
    echo "$name: $new for Firefox is newer than ${old:-nothing}, but AMO_JWT_ISSUER and AMO_JWT_SECRET aren't set"
    status=1
  else
    "$here/tools/pack-xpi.sh" "$name" "$work/$name" || { echo "$name: $new for Firefox failed to sign"; status=1; }
  fi
done <"$here/extensions.txt"
exit $status
