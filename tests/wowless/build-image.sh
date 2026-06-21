#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

echo "╔════════════════════════════════════════════════════════════╗"
echo "║  Building KCDM Wowless Docker Image                          ║"
echo "╚════════════════════════════════════════════════════════════╝"
echo ""

IMAGE_NAME="kcdm-wowless:latest"

# Check if image exists
if docker image inspect "$IMAGE_NAME" &>/dev/null; then
    echo "✓ Image $IMAGE_NAME already exists"
    echo ""
    echo "To rebuild:"
    echo "  docker image rm $IMAGE_NAME"
    echo "  ./build-image.sh"
    exit 0
fi

echo "🔨 Building Docker image: $IMAGE_NAME"
echo ""

# Build from devcontainer Dockerfile
cd ../..
docker build \
    -f .devcontainer/Dockerfile \
    -t "$IMAGE_NAME" \
    .

echo ""
echo "✓ Build complete!"
echo ""
echo "Image: $IMAGE_NAME"
echo "Size: $(docker image inspect "$IMAGE_NAME" --format='{{.Size}}' | numfmt --to=iec-i --suffix=B)"
echo ""
