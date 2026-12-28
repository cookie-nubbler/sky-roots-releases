#!/bin/bash
# Builds the game and publishes it for the updater, in the public repository for downloads.
# Usage: ./release.sh 0.5.0 [notes.md]     publish that version
#        ./release.sh --check 0.5.0 [notes.md]     only build it and look for personal information
# Commit your work first. The script raises config/version, commits, pushes and tags by itself.
set -euo pipefail
releases="cookie-nubbler/sky-roots-releases"
project="sky-roots/project.godot"

fail() { echo "$1" >&2; exit 1; }

check=false
if [ "${1:-}" = "--check" ]; then check=true; shift; fi
version="${1:-}"
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || fail "Usage: ./release.sh [--check] 0.5.0 [notes.md]"
stage="$(mktemp -d)"
trap 'rm -rf "$stage"' EXIT
if [ -n "${2:-}" ]; then
	cp "$2" "$stage/notes.md"
else
	echo "Mac, Windows and Linux builds. See INSTALL.md for setup. For co-op, everyone needs this same version." >"$stage/notes.md"
fi
cd "$(dirname "$0")"

[ -z "$(git status --porcelain)" ] || fail "Commit your changes first."
[ "$(git branch --show-current)" = "main" ] || fail "Switch to main first."
git fetch --quiet origin
git merge-base --is-ancestor origin/main HEAD || fail "Pull the changes from GitHub first."
if ! $check; then
	gh repo view "$releases" --json name >/dev/null || fail "Cannot reach $releases."
	! gh release view "v$version" --repo "$releases" >/dev/null 2>&1 || fail "v$version is already released."
fi

# The updater compares this version with the release's tag, so both come from here.
# Until it is committed, a failure puts the old version back.
trap 'git checkout --quiet -- "$project"; rm -rf "$stage"' EXIT
sed -i '' "s/^config\/version=.*/config\/version=\"$version\"/" "$project"
grep -q "^config/version=\"$version\"$" "$project" || fail "No config/version in $project."

./make_zips.sh "$stage/out"

# Looks through everything that is about to be public. The names to look for come from this
# computer, so they are not written down here.
./check_private.sh "$stage"
./publish_code.sh --check

if $check; then
	echo "Checked only, nothing was published."
	exit
fi

if [ -n "$(git status --porcelain)" ]; then
	git commit --quiet -m "Release v$version" -- "$project"
fi
git push --quiet origin main
# Before the release, so that its tag in the public repository points at this code.
./publish_code.sh "Code of v$version"
gh release create "v$version" "$stage/out/Sky Roots Mac.zip" "$stage/out/Sky Roots Windows.zip" "$stage/out/Sky Roots Linux.zip" "$stage/out/INSTALL.md" \
	--repo "$releases" --title "Sky Roots v$version" --notes-file "$stage/notes.md"
git tag "v$version"
git push --quiet origin "v$version"
