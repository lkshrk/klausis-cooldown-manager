#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

WOWLESS_BUILD_DIR="$SCRIPT_DIR/.wowless-build"

echo "╔════════════════════════════════════════════════════════════╗"
echo "║  KCDM Wowless Integration Tests - Local Build & Run      ║"
echo "╚════════════════════════════════════════════════════════════╝"
echo ""

# Colors
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Check dependencies
if ! command -v cmake >/dev/null 2>&1; then
    echo "❌ ERROR: cmake is required"
    echo "Install with: brew install cmake (macOS) or apt-get install cmake (Linux)"
    exit 1
fi

if ! command -v ninja >/dev/null 2>&1 && ! command -v make >/dev/null 2>&1; then
    echo "❌ ERROR: ninja or make is required"
    echo "Install with: brew install ninja (macOS) or apt-get install ninja-build (Linux)"
    exit 1
fi

# Step 1: Clone wowless
echo "📦 Step 1/5: Setting up wowless..."
if [ ! -d "$WOWLESS_BUILD_DIR/wowless" ]; then
    echo "  Cloning wowless..."
    mkdir -p "$WOWLESS_BUILD_DIR"
    git clone --depth 1 https://github.com/wowless/wowless.git "$WOWLESS_BUILD_DIR/wowless"
    echo -e "${GREEN}  ✓${NC} Cloned"
else
    echo -e "${GREEN}  ✓${NC} Already present"
fi
echo ""

# Step 2: Setup environment
echo "🔧 Step 2/5: Setting up environment..."
cd "$WOWLESS_BUILD_DIR/wowless"

if [ ! -f .env ]; then
    echo "  Creating .env..."
    cp .env.dist .env
    echo -e "${GREEN}  ✓${NC} .env created"
else
    echo -e "${GREEN}  ✓${NC} .env exists"
fi
echo ""

# Step 3: Initialize submodules
echo "📚 Step 3/5: Initializing submodules..."
if [ ! -d .git/modules ]; then
    echo "  Updating submodules (this may take a few minutes)..."
    git submodule update --init --depth 1
    echo -e "${GREEN}  ✓${NC} Submodules initialized"
else
    echo -e "${GREEN}  ✓${NC} Submodules already initialized"
fi
echo ""

# Step 4: Build wowless
echo "🔨 Step 4/5: Building wowless..."
if [ ! -f build/cmake/wowless_wow ]; then
    if [ ! -f build/CMakeCache.txt ]; then
        echo "  Configuring with CMake..."
        local generator="Unix Makefiles"
        if command -v ninja >/dev/null 2>&1; then
            generator="Ninja"
        fi
        cmake -B build -G "$generator" || cmake -B build
    fi

    echo "  Building wowless_wow (this may take 5-10 minutes)..."
    cmake --build build --target wowless_wow --parallel "${CI_CORES:-$(sysctl -n hw.ncpu 2>/dev/null || echo 4)}"
    echo -e "${GREEN}  ✓${NC} Build complete"
else
    echo -e "${GREEN}  ✓${NC} Already built"
fi
echo ""

# Step 5: Run tests
echo "🧪 Step 5/5: Running KCDM integration tests..."
echo ""

./build/cmake/wowless_wow run -p wow \
    --addondir "$SCRIPT_DIR/../../addon" \
    --addondir "$SCRIPT_DIR/KCDMTest" \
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
echo "  ./run-wowless-local.sh"
echo ""

exit $TEST_EXIT_CODE
