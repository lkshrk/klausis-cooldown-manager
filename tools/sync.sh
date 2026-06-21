#!/usr/bin/env bash
# sync.sh — Sync addon to WoW AddOns/KCDM-Dev/ for testing.
#
# Usage:
#   bash tools/sync.sh              # one-shot sync
#   bash tools/sync.sh --watch      # auto-sync on file changes
#
# Configure target:
#   export WOW_ADDONS_PATH="/Volumes/Gaming/World of Warcraft/_retail_/Interface/AddOns"
#   Or put it in .env at the repo root.
#
# Installs as KCDM-Dev (separate addon). Enable/disable independently from
# the release KCDM in WoW's addon list. No risk of overwriting your live version.

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SOURCE="$ROOT/addon"

if [[ -f "$ROOT/.env" ]]; then
  set -a
  # shellcheck disable=SC1091
  source "$ROOT/.env"
  set +a
fi

if [[ -z "${WOW_ADDONS_PATH:-}" ]]; then
  echo "ERROR: WOW_ADDONS_PATH not set."
  echo ""
  echo "Set it in .env or export it:"
  echo '  export WOW_ADDONS_PATH="/Volumes/Gaming/World of Warcraft/_retail_/Interface/AddOns"'
  exit 1
fi

DEST="$WOW_ADDONS_PATH/KCDM-Dev"

do_sync() {
  # Build transformed tree on a LOCAL staging dir first (fast, reliable).
  # Then a single atomic swap over SMB — one-shot write per file, no in-place sed.
  local STAGE
  STAGE="$(mktemp -d -t kcdm-sync.XXXXXX)"
  trap 'rm -rf "$STAGE"' RETURN

  local branch short_sha version
  branch=$(git -C "$ROOT" rev-parse --abbrev-ref HEAD 2>/dev/null || echo "dev")
  short_sha=$(git -C "$ROOT" rev-parse --short HEAD 2>/dev/null || echo "unknown")
  version="dev-${branch//\//-}-${short_sha}"

  # Copy source tree into stage (excluding dev/ and dotfiles)
  (cd "$SOURCE" && find . -not -path './dev/*' -not -name '.*' -not -name 'dev' | while IFS= read -r f; do
    if [[ -d "$SOURCE/$f" ]]; then
      mkdir -p "$STAGE/$f"
    elif [[ -f "$SOURCE/$f" ]]; then
      # Transform addon .lua files (skip Libs — no KCDMDB references there)
      if [[ "$f" == *.lua && "$f" != ./Libs/* ]]; then
        sed -e 's/KCDMDB/KCDMDevDB/g' -e 's/KCDMErrors/KCDMDevErrors/g' \
            "$SOURCE/$f" > "$STAGE/$f"
      else
        cp "$SOURCE/$f" "$STAGE/$f"
      fi
    fi
  done)

  # Build renamed TOC in stage
  if [[ -f "$STAGE/KCDM.toc" ]]; then
    sed -e 's/^## Title: .*/## Title: Klausis CDM [DEV]/' \
        -e "s|@project-version@|${version}|" \
        -e 's/^## SavedVariables: KCDMDB, KCDMErrors/## SavedVariables: KCDMDevDB, KCDMDevErrors/' \
        "$STAGE/KCDM.toc" > "$STAGE/KCDM-Dev.toc"
    rm "$STAGE/KCDM.toc"
  fi

  # Atomic swap: push staged tree to SMB, verify, then replace DEST.
  # Copy stage → DEST with cp -R (single write per file on SMB).
  mkdir -p "$DEST"
  rm -rf "$DEST"/*
  (cd "$STAGE" && cp -R . "$DEST"/)

  # Verify: every file in STAGE must match size in DEST. Retry mismatches once.
  local mismatches=0
  while IFS= read -r f; do
    local src_size dst_size
    src_size=$(stat -f %z "$STAGE/$f" 2>/dev/null || echo -1)
    dst_size=$(stat -f %z "$DEST/$f" 2>/dev/null || echo -2)
    if [[ "$src_size" != "$dst_size" ]]; then
      echo "  !! size mismatch: $f (src=$src_size dst=$dst_size) — retrying"
      cp "$STAGE/$f" "$DEST/$f"
      dst_size=$(stat -f %z "$DEST/$f" 2>/dev/null || echo -2)
      if [[ "$src_size" != "$dst_size" ]]; then
        echo "  !! STILL mismatched after retry: $f"
        mismatches=$((mismatches + 1))
      fi
    fi
  done < <(cd "$STAGE" && find . -type f | sed 's|^\./||')

  if [[ "$mismatches" -gt 0 ]]; then
    echo "[$(date +%H:%M:%S)] Synced with $mismatches unrecoverable mismatches — FIX MANUALLY"
    return 1
  fi

  echo "[$(date +%H:%M:%S)] Synced to $DEST (verified)"
}

do_sync

if [[ "${1:-}" == "--watch" ]]; then
  if ! command -v fswatch &>/dev/null; then
    echo "ERROR: fswatch not installed. brew install fswatch"
    exit 1
  fi
  echo "Watching for changes... (Ctrl+C to stop)"
  fswatch -o -r --exclude='\.git' --exclude='\.DS_Store' "$SOURCE" | while read -r; do
    do_sync
  done
fi
