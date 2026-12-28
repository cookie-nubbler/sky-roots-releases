#!/bin/bash
# Puts the committed code in the public repository as one commit, only for people to look at.
# release.sh runs this with every release.
# Usage: ./publish_code.sh ["commit message"]
#        ./publish_code.sh --check     only look for personal information
set -euo pipefail
public="https://github.com/cookie-nubbler/sky-roots-releases.git"
cd "$(dirname "$0")"

fail() { echo "$1" >&2; exit 1; }

stage="$(mktemp -d)"
trap 'rm -rf "$stage"' EXIT
mkdir "$stage/code"
# The design notes, the agent guide and the Steam libraries are not part of what is shown.
git archive HEAD -- . ':!AGENTS.md' ':!sky-roots/docs' ':!*.so' ':!*.dylib' ':!*.dll' | tar -x -C "$stage/code"
./check_private.sh "$stage/code"
if [ "${1:-}" = "--check" ]; then exit; fi

name="$(git config user.name)"
email="$(git config user.email)"
[[ "$email" == *@users.noreply.github.com ]] || fail "The commit would show your email address: $email"
git clone --quiet --depth 1 "$public" "$stage/public"
# The readme belongs to the public repository.
rsync -a --delete --exclude /.git --exclude /README.md "$stage/code/" "$stage/public/"
cd "$stage/public"
git add --all
if git diff --cached --quiet; then echo "The public code is already up to date."; exit; fi
git -c user.name="$name" -c user.email="$email" commit --quiet -m "${1:-Update the code}"
git push --quiet origin HEAD:main
echo "Published the code."
