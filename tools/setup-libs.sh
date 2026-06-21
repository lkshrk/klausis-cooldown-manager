#!/usr/bin/env bash
# setup-libs.sh — Download all vendored WoW addon libraries.
#
# Usage:
#   bash tools/setup-libs.sh          # skip files that already exist
#   bash tools/setup-libs.sh --force  # overwrite existing files
#
# All libs are gitignored. Run this after cloning or when updating lib versions.

set -euo pipefail

FORCE=false
for arg in "$@"; do
  if [[ "$arg" == "--force" ]]; then
    FORCE=true
  fi
done

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
LIBS="$ROOT/addon/Libs"

mkdir -p "$LIBS"

dl() {
  local url="$1"
  local dest="$2"
  mkdir -p "$(dirname "$dest")"
  if [[ "$FORCE" == "true" ]] || [[ ! -f "$dest" ]]; then
    printf "  -> %s\n" "$(basename "$dest")"
    curl -fsSL "$url" -o "$dest"
  else
    printf "  ok %s\n" "$(basename "$dest")"
  fi
}

ACE3="https://raw.githubusercontent.com/Stanzilla/Ace3/master"
LDEFLATE="https://raw.githubusercontent.com/SafeteeWoW/LibDeflate/master"
LSERIALIZE="https://raw.githubusercontent.com/rossnichols/LibSerialize/main"
LSM3="https://raw.githubusercontent.com/WowLua/LibSharedMedia-3.0/master"
LCG="https://raw.githubusercontent.com/ArtifactMMO/LibCustomGlow-1.0/master"

# ---------------------------------------------------------------------------
echo "LibStub..."
dl "$ACE3/LibStub/LibStub.lua" "$LIBS/LibStub/LibStub.lua"

echo "CallbackHandler-1.0..."
dl "$ACE3/CallbackHandler-1.0/CallbackHandler-1.0.lua" \
   "$LIBS/CallbackHandler-1.0/CallbackHandler-1.0.lua"

echo "AceLocale-3.0..."
dl "$ACE3/AceLocale-3.0/AceLocale-3.0.lua" "$LIBS/AceLocale-3.0/AceLocale-3.0.lua"

echo "AceEvent-3.0..."
dl "$ACE3/AceEvent-3.0/AceEvent-3.0.lua" "$LIBS/AceEvent-3.0/AceEvent-3.0.lua"

echo "AceTimer-3.0..."
dl "$ACE3/AceTimer-3.0/AceTimer-3.0.lua" "$LIBS/AceTimer-3.0/AceTimer-3.0.lua"

echo "AceConsole-3.0..."
dl "$ACE3/AceConsole-3.0/AceConsole-3.0.lua" "$LIBS/AceConsole-3.0/AceConsole-3.0.lua"

echo "AceBucket-3.0..."
dl "$ACE3/AceBucket-3.0/AceBucket-3.0.lua" "$LIBS/AceBucket-3.0/AceBucket-3.0.lua"

echo "AceGUI-3.0..."
dl "$ACE3/AceGUI-3.0/AceGUI-3.0.lua" "$LIBS/AceGUI-3.0/AceGUI-3.0.lua"
for widget in \
  AceGUIContainer-BlizOptionsGroup \
  AceGUIContainer-DropDownGroup \
  AceGUIContainer-Frame \
  AceGUIContainer-InlineGroup \
  AceGUIContainer-ScrollFrame \
  AceGUIContainer-SimpleGroup \
  AceGUIContainer-TabGroup \
  AceGUIContainer-TreeGroup \
  AceGUIContainer-Window \
  AceGUIWidget-Button \
  AceGUIWidget-CheckBox \
  AceGUIWidget-ColorPicker \
  AceGUIWidget-DropDown-Items \
  AceGUIWidget-DropDown \
  AceGUIWidget-EditBox \
  AceGUIWidget-Heading \
  AceGUIWidget-Icon \
  AceGUIWidget-InteractiveLabel \
  AceGUIWidget-Keybinding \
  AceGUIWidget-Label \
  AceGUIWidget-MultiLineEditBox \
  AceGUIWidget-Slider; do
  dl "$ACE3/AceGUI-3.0/widgets/${widget}.lua" \
     "$LIBS/AceGUI-3.0/widgets/${widget}.lua"
done

echo "AceConfig-3.0..."
dl "$ACE3/AceConfig-3.0/AceConfig-3.0.lua" "$LIBS/AceConfig-3.0/AceConfig-3.0.lua"
dl "$ACE3/AceConfig-3.0/AceConfigCmd-3.0/AceConfigCmd-3.0.lua" \
   "$LIBS/AceConfig-3.0/AceConfigCmd-3.0/AceConfigCmd-3.0.lua"
dl "$ACE3/AceConfig-3.0/AceConfigRegistry-3.0/AceConfigRegistry-3.0.lua" \
   "$LIBS/AceConfig-3.0/AceConfigRegistry-3.0/AceConfigRegistry-3.0.lua"
dl "$ACE3/AceConfig-3.0/AceConfigDialog-3.0/AceConfigDialog-3.0.lua" \
   "$LIBS/AceConfig-3.0/AceConfigDialog-3.0/AceConfigDialog-3.0.lua"

echo "AceDB-3.0..."
dl "$ACE3/AceDB-3.0/AceDB-3.0.lua" "$LIBS/AceDB-3.0/AceDB-3.0.lua"

echo "AceDBOptions-3.0..."
dl "$ACE3/AceDBOptions-3.0/AceDBOptions-3.0.lua" "$LIBS/AceDBOptions-3.0/AceDBOptions-3.0.lua"

echo "LibDeflate..."
dl "$LDEFLATE/LibDeflate.lua" "$LIBS/LibDeflate.lua"

echo "LibSerialize..."
dl "$LSERIALIZE/LibSerialize.lua" "$LIBS/LibSerialize.lua"

echo "LibSharedMedia-3.0..."
dl "$LSM3/LibSharedMedia-3.0/LibSharedMedia-3.0.lua" \
   "$LIBS/LibSharedMedia-3.0/LibSharedMedia-3.0.lua"

echo "LibCustomGlow-1.0..."
dl "$LCG/LibCustomGlow-1.0.lua" "$LIBS/LibCustomGlow-1.0.lua"

echo ""
echo "Done. All libs downloaded to addon/Libs/."
