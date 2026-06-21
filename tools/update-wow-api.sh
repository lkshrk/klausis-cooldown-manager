#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

UPSTREAM_URL="https://github.com/Ketho/vscode-wow-api"
CLONE_DIR="$TMP_DIR/vscode-wow-api"

git clone --depth 1 "$UPSTREAM_URL" "$CLONE_DIR" >/dev/null

UPSTREAM_SHA="$(git -C "$CLONE_DIR" rev-parse HEAD)"
UPDATE_DATE="$(date -u +%F)"

DEST_ROOT="$ROOT/docs/api/wow-api"
DEST_CORE="$DEST_ROOT/Annotations/Core"

mkdir -p "$DEST_ROOT/Annotations"
rm -rf "$DEST_CORE"
cp -R "$CLONE_DIR/Annotations/Core" "$DEST_CORE"
cp "$CLONE_DIR/LICENSE" "$DEST_ROOT/LICENSE.txt"

NOTICES_FILE="$ROOT/THIRD_PARTY_NOTICES.md"
python3 - "$NOTICES_FILE" "$UPSTREAM_SHA" "$UPDATE_DATE" <<'PY'
import pathlib
import sys

path = pathlib.Path(sys.argv[1])
sha = sys.argv[2]
date = sys.argv[3]

start = "<!-- BEGIN: vscode-wow-api -->"
end = "<!-- END: vscode-wow-api -->"

block = "\n".join(
    [
        start,
        "## Ketho/vscode-wow-api",
        "",
        "- Name: vscode-wow-api (LuaCATS annotations)",
        "- URL: https://github.com/Ketho/vscode-wow-api",
        "- License: MIT",
        f"- Last Updated: {date}",
        f"- Upstream Commit: {sha}",
        "",
        end,
    ]
)

if path.exists():
    text = path.read_text(encoding="utf-8")
else:
    text = "# Third-Party Notices\n\nThis file tracks third-party assets that are copied into this repository.\n"

if start in text and end in text:
    before = text.split(start, 1)[0].rstrip()
    after = text.split(end, 1)[1].lstrip()
    rebuilt = f"{before}\n\n{block}\n"
    if after:
        rebuilt = f"{rebuilt}\n{after}"
    path.write_text(rebuilt, encoding="utf-8")
else:
    base = text.rstrip() + "\n\n"
    path.write_text(base + block + "\n", encoding="utf-8")
PY

echo "Updated WoW API annotations"
echo "- Source: $UPSTREAM_URL"
echo "- Commit: $UPSTREAM_SHA"
echo "- Destination: $DEST_CORE"
echo "- Notices: $NOTICES_FILE"
