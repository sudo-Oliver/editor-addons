#!/bin/sh
# Publishes what scripts/package.sh built: a GitHub release with the packages
# and the README, and the entry in catalog.json. Every installed editor sees
# it, so it asks before it does anything.
set -eu

[ $# -eq 1 ] || { echo "usage: scripts/publish.sh dist/<id>-<version>" >&2; exit 2; }
out=$(cd "$1" && pwd)
repo=$(cd "$(dirname "$0")/.." && pwd)
[ -f "$out/entry.json" ] || { echo "$out has no entry.json; run scripts/package.sh first." >&2; exit 1; }
[ -z "$(git -C "$repo" status --porcelain -- catalog.json)" ] || { echo "catalog.json has uncommitted changes." >&2; exit 1; }

value() { python3 -I -c 'import json,sys; print(json.load(open(sys.argv[1]))[sys.argv[2]])' "$out/entry.json" "$1"; }
id=$(value id); version=$(value version)
tag="$id-v$version"
if gh release view "$tag" --repo sudo-Oliver/editor-addons >/dev/null 2>&1; then
    echo "$tag already has a release. Raise the version in addon.toml." >&2
    exit 1
fi

echo "This publishes $id $version to every editor that opens the Add-ons view:"
ls "$out"/*.tar.gz "$out/README.md"
printf 'Type %s to publish: ' "$tag"
read -r answer
[ "$answer" = "$tag" ] || { echo "Nothing was published." >&2; exit 1; }

gh release create "$tag" "$out"/*.tar.gz "$out/README.md" --repo sudo-Oliver/editor-addons --title "$tag" --notes "$id $version for macOS (Apple silicon and Intel) and Windows x64."

python3 -I - "$repo/catalog.json" "$out/entry.json" <<'PY'
import json, sys
catalog_path, entry_path = sys.argv[1:]
entry = json.load(open(entry_path))
catalog = json.load(open(catalog_path))
catalog["addons"] = sorted([a for a in catalog["addons"] if a["id"] != entry["id"]] + [entry], key=lambda a: a["id"])
json.dump(catalog, open(catalog_path, "w"), indent=2, ensure_ascii=False)
open(catalog_path, "a").write("\n")
PY

git -C "$repo" add catalog.json
git -C "$repo" commit -q -m "feat: release $id $version"
git -C "$repo" push -q origin main
echo "Published $tag"
