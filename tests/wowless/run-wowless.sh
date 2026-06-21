#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

echo "╔════════════════════════════════════════════════════════════╗"
echo "║  KCDM Wowless Integration Tests - One Command Build & Run ║"
echo "╚════════════════════════════════════════════════════════════╝"
echo ""

# Colors
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Step 1: Setup Docker image
echo "🐳 Step 1/5: Setting up Docker image..."
echo ""

# Try to pull the official image
if docker pull ghcr.io/wowless/wowless-devcontainer:latest 2>&1 | grep -q "Downloaded newer image"; then
    echo -e "${GREEN}  ✓${NC} Using official wowless image"
    IMAGE_NAME="ghcr.io/wowless/wowless-devcontainer:latest"
elif docker image inspect kcdm-wowless:latest &>/dev/null; then
    echo -e "${GREEN}  ✓${NC} Using local kcdm-wowless image"
    IMAGE_NAME="kcdm-wowless:latest"
else
    echo -e "${YELLOW}  ⚠${NC}  No wowless image found"
    echo "  Building local image (this takes 2-3 minutes)..."
    bash "$SCRIPT_DIR/build-image.sh"
    IMAGE_NAME="kcdm-wowless:latest"
    echo -e "${GREEN}  ✓${NC} Local image built"
fi

# Update docker-compose.yml to use the correct image
sed -i.bak "s|image:.*|image: $IMAGE_NAME|" docker-compose.yml
rm -f docker-compose.yml.bak

echo "  Using image: $IMAGE_NAME"
echo ""

# Step 2: Start container
echo "📦 Step 2/5: Starting container..."
if docker compose ps | grep -q "wowless.*Up"; then
    echo -e "${GREEN}  ✓${NC} Container already running"
else
    docker compose up -d
    echo -e "${GREEN}  ✓${NC} Container started"
fi
echo ""

# Step 3: Wait for container to be ready
echo "⏳ Step 3/5: Waiting for container to be ready..."
for i in {1..30}; do
    if docker compose exec -T wowless pwd &>/dev/null; then
        echo -e "${GREEN}✓${NC} Container is ready"
        break
    fi
    if [ $i -eq 30 ]; then
        echo "❌ Container failed to start"
        exit 1
    fi
    sleep 1
done
echo ""

# Step 4: Initialize wowless (if needed)
echo "🔧 Step 4/6: Initializing wowless..."
docker compose exec -T wowless bash -c '
    set -e
    cd /workspaces/wowless

    # Clone wowless if not present
    if [ ! -f CMakeLists.txt ]; then
        echo "  Cloning wowless repository..."
        git clone --depth 1 https://github.com/wowless/wowless.git /tmp/wowless-src
        cp -a /tmp/wowless-src/. .
        echo "  ✓ Wowless cloned"
    else
        echo "  ✓ Wowless already present"
    fi

    # Create .env if needed
    if [ ! -f .env ]; then
        echo "  Creating .env..."
        cp .env.dist .env
        echo "  ✓ .env created"
    else
        echo "  ✓ .env already exists"
    fi

    # Initialize submodules if needed
    if [ ! -d .git/modules ]; then
        echo "  Initializing submodules (this may take a while)..."
        git submodule update --init --depth 1
        echo "  ✓ Submodules initialized"
    else
        echo "  ✓ Submodules already initialized"
    fi
'
echo ""

# Step 5: Build wowless (if needed)
echo "🔨 Step 5/6: Building wowless..."
docker compose exec -T wowless bash -c '
    set -e
    cd /workspaces/wowless

    # Check if already built
    if [ -f build/cmake/wowless_wow ]; then
        echo "  ✓ Wowless already built"
        exit 0
    fi

    # Configure and build
    if [ ! -f build/CMakeCache.txt ]; then
        echo "  Configuring with CMake..."
        cmake --preset default
    fi

    echo "  Building wowless_wow (this may take a few minutes)..."
    cmake --build build --target wowless_wow --parallel $(nproc)

    echo "  ✓ Build complete"
'
echo ""

# Step 6: Run tests
echo "🧪 Step 6/6: Running KCDM integration tests..."
echo ""

docker compose exec -T wowless bin/run.sh wow \
    --addondir /workspaces/kcdm/addon \
    --addondir /workspaces/kcdm/tests/wowless/KCDMTest \
    --maxerrors 10 \
    "$@"

TEST_EXIT_CODE=$?

echo ""
echo "╔════════════════════════════════════════════════════════════╗"
if [ $TEST_EXIT_CODE -eq 0 ]; then
    echo -e "║${GREEN}  ✓ All tests passed!${NC}                                        ║"
else
    echo "║  ⚠️  Tests completed with exit code: $TEST_EXIT_CODE                ║"
fi
echo "╚════════════════════════════════════════════════════════════╝"
echo ""

# Show how to run again
echo "📝 To run tests again (fast, everything cached):"
echo ""
echo "  cd tests/wowless"
echo "  ./run-wowless.sh"
echo ""
echo "📝 To exec into container:"
echo ""
echo "  docker compose exec wowless bash"
echo ""
echo "📝 To stop container:"
echo ""
echo "  docker compose down"
echo ""

exit $TEST_EXIT_CODE
