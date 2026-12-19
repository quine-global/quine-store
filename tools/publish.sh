#!/usr/bin/env bash
# For each extension in extensions.txt: if its source's manifest.json has a
# higher version than the store's update.xml, pack it (tools/pack.sh).
# Prints what it packed; the workflow commits it.
#
# Keys come from the environment: CRX_KEY_<NAME> (upper case, - as _),
# the PEM itself. SOURCE_URL, if set, replaces https://forge.in.quineglobal.com
# in the source URLs (CI reaches the forge at localhost).
set -euo pipefail
here=$(cd "$(dirname "$0")/.." && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
status=0

while read -r name repo branch _; do
  case $name in '' | '#'*) continue ;; esac
  [ -n "${SOURCE_URL:-}" ] && repo=${repo/https:\/\/forge.in.quineglobal.com/$SOURCE_URL}
  git clone -q --depth 1 --branch "$branch" "$repo" "$work/$name"
  new=$(python3 -c 'import json,sys;print(json.load(open(sys.argv[1]))["version"])' "$work/$name/manifest.json")
  old=$(sed -n "s/.*<updatecheck .*version='\([^']*\)'.*/\1/p" "$here/extensions/$name/update.xml" 2>/dev/null || true)
  if [ -n "$old" ] && [ "$(printf '%s\n%s\n' "$old" "$new" | sort -V | tail -1)" = "$old" ]; then
    echo "$name: $old is current"
    continue
  fi
  var="CRX_KEY_$(echo "$name" | tr 'a-z-' 'A-Z_')"
  if [ -z "${!var:-}" ]; then
    echo "$name: $new is newer than ${old:-nothing}, but $var isn't set"
    status=1
    continue
  fi
  (umask 077 && printf '%s\n' "${!var}" >"$work/key.pem")
  "$here/tools/pack.sh" "$name" "$work/$name" "$work/key.pem"
  rm -f "$work/key.pem"
done <"$here/extensions.txt"
exit $status
