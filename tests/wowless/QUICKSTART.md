# KCDM Wowless Tests - Quick Start

## One-Command Run

```bash
# From anywhere in the project:
cd tests/wowless
./run-wowless.sh

# Or use the shortcut:
./test.sh
```

## What It Does

The `run-wowless.sh` script automates everything:

### Step 1/5: Start Container
- Starts Docker container with `wowless-local:latest`
- Creates persistent volume for caching

### Step 2/5: Wait for Ready
- Waits for container to be accessible
- ~5 seconds

### Step 3/5: Initialize Wowless
- Clones wowless repo (if needed)
- Creates `.env` file
- Initializes submodules (first time: ~2-3 min)

### Step 4/5: Build Wowless
- Runs CMake configuration
- Builds `wowless_wow` binary (first time: ~5-10 min)
- **Skipped if already built**

### Step 5/5: Run Tests
- Executes your 138 integration tests
- Shows results in real-time
- ~10-30 seconds

## Timing

**First run**: 10-15 minutes (builds everything)
**Subsequent runs**: 10-30 seconds (everything cached)

## Commands

### Run Tests
```bash
cd tests/wowless
./run-wowless.sh
```

### Run Specific Test Suite
```bash
./run-wowless.sh --filter "kcdm_duration"
```

### Exec Into Container
```bash
docker compose exec wowless bash
```

Inside container:
```bash
cd /workspaces/wowless
bin/run.sh wow --addondir /workspaces/kcdm/addon --addondir /workspaces/kcdm/tests/wowless/KCDMTest
```

### Stop Container
```bash
docker compose down
```

### Clean and Restart
```bash
docker compose down -v  # Removes cached build
./run-wowless.sh        # Fresh start
```

## Environment Variables

```bash
# Pass additional arguments to wowless
WOWLESS_ARGS="--verbose" ./run-wowless.sh

# Or pass them directly
./run-wowless.sh --maxerrors 20
```

## Troubleshooting

### Build stuck
```bash
docker compose down
./run-wowless.sh  # Will resume from where it left off
```

### Clean rebuild
```bash
docker compose down -v
./run-wowless.sh  # Fresh build
```

### Check build status
```bash
docker exec wowless-wowless-1 ls -la /workspaces/wowless/build/
```

### View test results
```bash
docker exec wowless-wowless-1 cat /workspaces/wowless/test.out
```

## CI/CD Integration

```yaml
# .github/workflows/wowless.yml
- name: Run Wowless Tests
  run: |
    cd tests/wowless
    ./run-wowless.sh
```

## Test Coverage

- 14 test suites
- 138 integration tests
- Real WoW API coverage
- See [TEST_COVERAGE.md](TEST_COVERAGE.md) for details
