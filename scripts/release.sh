#!/bin/sh
# Builds an add-on, publishes it as a release and lists it in catalog.json.
set -eu

[ $# -eq 1 ] || { echo "usage: scripts/release.sh <add-on source folder>" >&2; exit 2; }
source=$(cd "$1" && pwd)
repo=$(cd "$(dirname "$0")/.." && pwd)
[ "$(uname -sm)" = "Darwin arm64" ] || { echo "Only darwin-arm64 is released so far." >&2; exit 1; }
[ -z "$(git -C "$repo" status --porcelain)" ] || { echo "$repo has uncommitted changes." >&2; exit 1; }
[ -z "$(git -C "$source" status --porcelain)" ] || { echo "$source has uncommitted changes." >&2; exit 1; }

field() { python3 -I -c 'import sys,tomllib; print(tomllib.load(open(sys.argv[1],"rb"))[sys.argv[2]])' "$source/addon.toml" "$1"; }
id=$(field id); version=$(field version); program=$(field program); icon=$(field icon)
field description >/dev/null
tag="$id-v$version"
asset="$id-$version-darwin-arm64.tar.gz"
if gh release view "$tag" --repo sudo-Oliver/editor-addons >/dev/null 2>&1; then
    echo "$tag already has a release. Raise the version in addon.toml." >&2
    exit 1
fi

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
# Keeps the path of this computer out of the program.
(cd "$source" && RUSTFLAGS="--remap-path-prefix=$HOME=/build" CARGO_TARGET_DIR="$work/target" cargo build --release --locked)
mkdir "$work/pack"
cp "$source/addon.toml" "$source/$icon" "$work/target/release/$program" "$work/pack/"
tar -czf "$work/$asset" -C "$work/pack" addon.toml "$icon" "$program"
sha=$(shasum -a 256 "$work/$asset" | cut -d' ' -f1)

gh release create "$tag" "$work/$asset" --repo sudo-Oliver/editor-addons --title "$tag" --notes "$id $version for darwin-arm64. sha256: $sha"

python3 -I - "$repo/catalog.json" "$source/addon.toml" "$tag" "$asset" "$sha" <<'PY'
import json, sys, tomllib
catalog_path, manifest_path, tag, asset, sha = sys.argv[1:]
manifest = tomllib.load(open(manifest_path, "rb"))
catalog = json.load(open(catalog_path))
entry = {key: manifest[key] for key in ("id", "name", "version", "author", "description", "api", "permissions")}
entry["downloads"] = {"darwin-arm64": {
    "url": f"https://github.com/sudo-Oliver/editor-addons/releases/download/{tag}/{asset}",
    "sha256": sha,
}}
catalog["addons"] = sorted([a for a in catalog["addons"] if a["id"] != entry["id"]] + [entry], key=lambda a: a["id"])
json.dump(catalog, open(catalog_path, "w"), indent=2, ensure_ascii=False)
open(catalog_path, "a").write("\n")
PY

git -C "$repo" add catalog.json
git -C "$repo" commit -q -m "feat: release $id $version"
git -C "$repo" push -q origin main
echo "Released $tag ($sha)"
