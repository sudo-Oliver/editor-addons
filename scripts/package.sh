#!/bin/sh
# Builds an add-on for every platform the editor ships on and writes the
# packages and their catalog entry to dist/<id>-<version>. Publishes nothing:
# scripts/publish.sh does that, and only after you confirm.
#
# Needs: Rust targets aarch64-apple-darwin, x86_64-apple-darwin and
# x86_64-pc-windows-msvc, and cargo-xwin for the Windows build.
set -eu

[ $# -eq 1 ] || { echo "usage: scripts/package.sh <add-on source folder>" >&2; exit 2; }
source=$(cd "$1" && pwd)
repo=$(cd "$(dirname "$0")/.." && pwd)
[ "$(uname -s)" = "Darwin" ] || { echo "Packages are built on a Mac." >&2; exit 1; }

field() { python3 -I -c 'import sys,tomllib; print(tomllib.load(open(sys.argv[1],"rb")).get(sys.argv[2], ""))' "$source/addon.toml" "$1"; }
id=$(field id); version=$(field version); program=$(field program); icon=$(field icon)
[ -n "$id" ] && [ -n "$version" ] && [ -n "$program" ] || { echo "addon.toml needs id, version and program." >&2; exit 1; }
[ -f "$source/README.md" ] || { echo "$source/README.md is missing; the details page shows it." >&2; exit 1; }
tag="$id-v$version"
out="$repo/dist/$id-$version"
rm -rf "$out"
mkdir -p "$out"

target_dir="$out/.target"
# Keeps the path of this computer out of the programs.
export RUSTFLAGS="--remap-path-prefix=$HOME=/build"
export CARGO_TARGET_DIR="$target_dir"

pack() { # platform, rust target, program file
    pack_dir="$out/.pack-$1"
    mkdir -p "$pack_dir"
    cp "$source/addon.toml" "$source/README.md" "$target_dir/$2/release/$3" "$pack_dir/"
    files="addon.toml README.md $3"
    if [ -n "$icon" ]; then cp "$source/$icon" "$pack_dir/"; files="$files $icon"; fi
    [ -f "$source/CHANGELOG.md" ] && { cp "$source/CHANGELOG.md" "$pack_dir/"; files="$files CHANGELOG.md"; }
    # shellcheck disable=SC2086
    COPYFILE_DISABLE=1 tar -czf "$out/$id-$version-$1.tar.gz" -C "$pack_dir" $files
    rm -rf "$pack_dir"
}

(cd "$source" && cargo build --release --locked --target aarch64-apple-darwin)
pack darwin-arm64 aarch64-apple-darwin "$program"
(cd "$source" && cargo build --release --locked --target x86_64-apple-darwin)
pack darwin-x86_64 x86_64-apple-darwin "$program"
(cd "$source" && cargo xwin build --release --locked --target x86_64-pc-windows-msvc)
pack windows-x86_64 x86_64-pc-windows-msvc "$program.exe"
rm -rf "$target_dir"
cp "$source/README.md" "$out/README.md"

python3 -I - "$out" "$source/addon.toml" "$tag" "$id" "$version" "$icon" "$source" <<'PY'
import hashlib, json, os, sys, tomllib
out, manifest_path, tag, id, version, icon, source = sys.argv[1:]
manifest = tomllib.load(open(manifest_path, "rb"))
base = f"https://github.com/sudo-Oliver/editor-addons/releases/download/{tag}"
entry = {key: manifest[key] for key in ("id", "name", "version", "author", "description", "api", "permissions")}
if "editor" in manifest:
    entry["editor"] = manifest["editor"]
entry["readme_url"] = f"{base}/README.md"
if icon:
    entry["icon"] = open(os.path.join(source, icon)).read().strip()
entry["downloads"] = {}
for platform in ("darwin-arm64", "darwin-x86_64", "windows-x86_64"):
    asset = f"{id}-{version}-{platform}.tar.gz"
    sha = hashlib.sha256(open(os.path.join(out, asset), "rb").read()).hexdigest()
    entry["downloads"][platform] = {"url": f"{base}/{asset}", "sha256": sha}
json.dump(entry, open(os.path.join(out, "entry.json"), "w"), indent=2, ensure_ascii=False)
PY

echo "Packaged $id $version into $out"
ls -l "$out"
