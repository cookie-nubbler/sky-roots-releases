#!/bin/bash
# Builds the Mac, Windows and Linux zips. Usage: ./make_zips.sh [output folder, default builds]
# Needs Godot 4.8 with its export templates. New game files are picked up automatically.
set -euo pipefail
root="$(cd "$(dirname "$0")" && pwd)"
out="${1:-$root/builds}"
mkdir -p "$out"
out="$(cd "$out" && pwd)"
stage="$(mktemp -d)"
trap 'rm -rf "$stage"' EXIT
mkdir "$stage/windows" "$stage/linux"

export_game() {
	# Godot can exit cleanly after a failed export, so also check that the file exists.
	if ! godot --headless --path "$root/sky-roots" --export-release "$1" "$2" >"$stage/log" 2>&1 || [ ! -s "$2" ]; then
		cat "$stage/log"
		echo "FAILED: $1" >&2
		exit 1
	fi
}

export_game "macOS" "$stage/mac.zip"
export_game "Windows" "$stage/windows/Sky Roots.exe"
export_game "Linux" "$stage/linux/Sky Roots.x86_64"
# GodotSteam's MIT license asks that its notice goes with every copy.
notice="$root/sky-roots/addons/godotsteam/license.md"
cp "$notice" "$stage/windows/GodotSteam-LICENSE.md"
cp "$notice" "$stage/linux/GodotSteam-LICENSE.md"
cp "$notice" "$stage/GodotSteam-LICENSE.md"
zip -qj "$stage/mac.zip" "$stage/GodotSteam-LICENSE.md"
(cd "$stage/windows" && zip -qr "$stage/windows.zip" .)
(cd "$stage/linux" && zip -qr "$stage/linux.zip" .)

mv "$stage/mac.zip" "$out/Sky Roots Mac.zip"
mv "$stage/windows.zip" "$out/Sky Roots Windows.zip"
mv "$stage/linux.zip" "$out/Sky Roots Linux.zip"
cp "$root/INSTALL.md" "$out/"
echo "Done:"
ls -lh "$out"
