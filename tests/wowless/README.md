# KCDM Wowless Integration Tests

## Quick Start

### Run Tests Locally (Recommended)
```bash
# First time: builds wowless from source (5-10 min)
tests/wowless/run-wowless-local.sh

# Subsequent runs: uses cached build
tests/wowless/run-wowless-local.sh

# Run specific test suite
tests/wowless/run-wowless-local.sh --filter "kcdm_duration"
```

### Run All Tests Including Wowless
```bash
RUN_WOWLESS=true bash tools/test.sh
```

## What This Does

The local build script:
1. ✅ Clones wowless from GitHub (if needed)
2. ✅ Initializes submodules (first time only)
3. ✅ Builds wowless with CMake (first time only)
4. ✅ Runs KCDM integration tests in headless WoW environment

**First run**: ~5-10 minutes (clone + build)
**Subsequent runs**: ~10-30 seconds (uses cached build)

## Test Coverage

- **14 test suites**, **138 integration tests**
- Real WoW API coverage (C_DurationUtil, C_Spell, C_Item, etc.)
- See [TEST_COVERAGE.md](TEST_COVERAGE.md) for details

## Requirements

- macOS: Xcode Command Line Tools (`xcode-select --install`)
- Linux: `build-essential cmake git`
- Check: `cmake --version`

## Troubleshooting

### Build Fails
```bash
# Clean and rebuild
rm -rf .wowless-build
tests/wowless/run-wowless-local.sh
```

### Missing CMake
```bash
# macOS
brew install cmake ninja

# Ubuntu/Debian
sudo apt-get install cmake ninja-build

# Fedora
sudo dnf install cmake ninja-build
```

### Tests Pass Locally But Fail in CI
- Check WoW version differences
- Verify API compatibility
- Check for race conditions

## CI/CD

Tests run automatically in GitHub Actions:
- Pull requests
- Pushes to main
- Manual workflow dispatch

See `.github/workflows/wowless.yml`

## Files

- `run-wowless-local.sh` - Local build runner (NEW)
- `run-wowless.sh` - Docker runner
- `TEST_COVERAGE.md` - Detailed test documentation
- `KCDMTest/testsuite.lua` - Test implementations
