#!/usr/bin/env bash
# release.sh — Tag and push a release.
#
# Usage:
#   bash tools/release.sh v1.2.3       # explicit version
#   bash tools/release.sh major         # 0.1.0 → 1.0.0
#   bash tools/release.sh minor         # 0.1.0 → 0.2.0
#   bash tools/release.sh patch         # 0.1.0 → 0.1.1
#   bash tools/release.sh patch --force # overwrite existing tag
#
# Tags and pushes. CI must pass before the release workflow packages.
# TOC uses @project-version@ — packager replaces it at build time.

set -euo pipefail

FORCE=false
ARG=""
for a in "$@"; do
  case "$a" in
    --force) FORCE=true ;;
    *) ARG="$a" ;;
  esac
done

if [[ -z "$ARG" ]]; then
  echo "Usage: bash tools/release.sh <v1.2.3|major|minor|patch> [--force]"
  exit 1
fi

# Get latest version tag
LATEST=$(git tag -l 'v*' --sort=-v:refname 2>/dev/null | head -1)
if [[ -z "$LATEST" ]]; then
  LATEST="v0.0.0"
fi

# Parse current version
CURRENT="${LATEST#v}"
IFS='.' read -r CUR_MAJOR CUR_MINOR CUR_PATCH <<< "$CURRENT"
CUR_MAJOR="${CUR_MAJOR:-0}"
CUR_MINOR="${CUR_MINOR:-0}"
CUR_PATCH="${CUR_PATCH:-0}"

# Resolve target version
case "$ARG" in
  major) NEW_VERSION="$((CUR_MAJOR + 1)).0.0" ;;
  minor) NEW_VERSION="${CUR_MAJOR}.$((CUR_MINOR + 1)).0" ;;
  patch) NEW_VERSION="${CUR_MAJOR}.${CUR_MINOR}.$((CUR_PATCH + 1))" ;;
  v*)    NEW_VERSION="${ARG#v}" ;;
  *)     echo "ERROR: argument must be v1.2.3, major, minor, or patch"; exit 1 ;;
esac

TAG="v${NEW_VERSION}"

if ! [[ "$NEW_VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
  echo "ERROR: invalid version format: $NEW_VERSION"
  exit 1
fi

# Check tag
if git rev-parse "$TAG" &>/dev/null; then
  if [[ "$FORCE" == "true" ]]; then
    echo "Overwriting existing tag $TAG"
    git tag -d "$TAG" >/dev/null
    git push origin ":refs/tags/$TAG" 2>/dev/null || true
  else
    echo "ERROR: tag $TAG already exists (use --force to overwrite)"
    exit 1
  fi
fi

echo "Releasing: $LATEST → $TAG"

git tag -a "$TAG" -m "Release ${TAG}"
git push origin HEAD
git push origin "$TAG"

echo "Pushed $TAG. CI will gate the release workflow."
