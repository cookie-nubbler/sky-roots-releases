#!/bin/bash
# Fails when a folder that is about to be public holds personal information. Also looks in zips.
# Usage: ./check_private.sh folder
set -euo pipefail
folder="$(cd "$1" && pwd)"
cd "$(dirname "$0")"
python3 - "$folder" "$HOME" "$(id -un)" "$(id -F)" "$(git config user.email || true)" "$(git config --global user.email || true)" <<'PY'
import pathlib, re, sys, zipfile
stage, home, login, full_name, *emails = sys.argv[1:]
words = {home, "/Users/" + login, full_name}
words |= {email for email in emails if not email.endswith("@users.noreply.github.com")}
patterns = {"a name, address or folder of this computer": [
    re.escape(word.encode(coding)) for word in words if len(word) > 3 for coding in ("utf-8", "utf-16-le")
], "a GitHub token": [rb"gh[pousr]_[A-Za-z0-9]{36}", rb"github_pat_[A-Za-z0-9_]{50}"],
   "a private key": [rb"-----BEGIN [A-Z ]*PRIVATE KEY-----\s+[A-Za-z0-9+/]{40}"]}
files = {}
for path in pathlib.Path(stage).rglob("*"):
    if path.suffix == ".zip":
        with zipfile.ZipFile(path) as archive:
            files.update({f"{path.name}: {name}": archive.read(name) for name in archive.namelist()})
    elif path.is_file():
        files[str(path.relative_to(stage))] = path.read_bytes()
found = [f"{name} contains {kind}" for name, data in files.items() for kind, options in patterns.items()
         if re.search(b"|".join(options), data, re.IGNORECASE)]
if len(files) < 10:
    found.append("Fewer files than expected: the builds are not complete.")
print("\n".join(found) or f"No personal information in {len(files)} files.")
sys.exit(bool(found))
PY
