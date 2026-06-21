# KCDM Wowless Integration Tests

## Overview
Comprehensive integration test suite for KCDM addon using the wowless headless WoW environment.

## Test Statistics
- **14 test suites**
- **138 integration tests**
- **955 lines** of test code
- **482 unit tests** passing (baseline)

## Test Suites

### 1. kcdm_api_item (7 tests)
Real `C_Item` API integration:
- GetInfo, GetName, GetIcon, GetCooldown
- Valid/invalid item ID handling
- Real item data retrieval

### 2. kcdm_api_spell (10 tests)
Real `C_Spell` API integration:
- GetInfo, GetName, GetIcon, GetCooldown
- GetCharges, GetSpellID
- Valid/invalid spell ID handling
- Real spell data retrieval

### 3. kcdm_auraservice (6 tests)
Aura service integration:
- HasAuraInstanceID validation
- ValidateAura with real units
- expirationTime handling
- Secret auraInstanceID support

### 4. kcdm_config (6 tests)
Configuration system:
- Init, Open, RefreshEntryList
- Config panel operations
- DB integration

### 5. kcdm_cooldown_frames (8 tests)
Cooldown frame integration:
- Real cooldown frame creation
- SetCooldown API calls
- Start/Stop operations
- Reverse cooldown mode
- Swipe texture application

### 6. kcdm_db (6 tests)
Database operations:
- AddEntryToGroup
- GetGroupEntries
- RemoveFromGroupByIndex
- Persistence

### 7. kcdm_duration (10 tests) ✨ NEW
Duration API integration:
- CreateFromExpiration with real C_DurationUtil
- CreateFromStart baseline
- CreateZero validation
- SetTimeFromEnd vs SetTimeFromStart
- ModRate handling
- Secret value propagation

### 8. kcdm_events (8 tests)
Event system:
- RegisterRuntimeEvents
- OnEvent callbacks
- RequestRefresh
- IsSpellGlowing
- Frame event handling

### 9. kcdm_glow (11 tests)
Visual glow effects:
- LibCustomGlow integration
- ApplyProc with real frames
- ApplyAutocast for pets
- StopAll, Cleanup
- Glow state transitions

### 10. kcdm_pet (6 tests)
Pet system:
- IsValidUnit for pet/anyenemy
- HasPet detection
- Real UnitExists calls

### 11. kcdm_secret_values (10 tests)
Secret value system:
- Real secret API behavior
- Secret.Is with public values
- IsPublicNumber validation
- IsPublicNonEmptyString validation
- Duration object secrecy

### 12. kcdm_slash (6 tests)
Slash commands:
- Register, Handle
- Command parsing
- Help system
- Config integration

### 13. kcdm_ui (11 tests)
UI system:
- Init, Refresh
- Spell/item/mixed entries
- Cooldown visibility
- Restricted/unrestricted states
- Group show/hide logic

### 14. kcdm_visibility (12 tests) ✨ NEW
Visibility system:
- Real UnitExists API
- IsMounted, IsInVehicle
- InCombat, InCombatLockdown
- HasTarget validation
- CheckMode integration

## Running Tests

### Prerequisites

**Option 1: Local Build (Recommended)**
- CMake
- Build tools (Xcode Command Line Tools on macOS, build-essential on Linux)
- git

**Option 2: Docker**
- Docker installed and running
- Access to ghcr.io/wowless/wowless-devcontainer:latest

### Run Tests (Local Build)
```bash
cd tests/wowless
./run-wowless-local.sh
```

### Run Tests (Docker)
```bash
cd tests/wowless
./run-wowless.sh
```

### Run with Custom Arguments
```bash
./run-wowless-local.sh --filter "kcdm_duration"
```

### Run via Main Test Script
```bash
RUN_WOWLESS=true bash tools/test.sh
```

## Build Process

The local build script will:
1. Clone wowless from GitHub (`.wowless-build/wowless`)
2. Initialize submodules
3. Configure with CMake
4. Build wowless_wow binary
5. Run KCDM integration tests

First run takes 5-10 minutes for cloning and building.

## Docker Issues

If you encounter `403 Forbidden` when pulling the wowless image:
1. Check Docker login: `docker login ghcr.io`
2. Verify GitHub token has read permissions
3. Or use alternative registry

## Coverage Benefits

### Real API Integration
- ✅ Actual C_DurationUtil behavior
- ✅ Real C_Spell/C_Item calls
- ✅ True WoW combat/mount state
- ✅ Actual frame creation

### Protected Functions
- ✅ InCombatLockdown behavior
- ✅ EditModeManager integration
- ✅ Unit target validation

### Integration Paths
- ✅ Aura → expirationTime → Duration → UI
- ✅ Spell → Query → Cooldown frame
- ✅ Events → Glow → Frame state
- ✅ Slash → Config → DB

### Secret Values
- ✅ Real secret API handling
- ✅ Duration secret propagation
- ✅ Spell/item ID secrecy

## Continuous Integration

These tests should run in CI/CD:
- GitHub Actions
- GitLab CI
- Local pre-commit hooks

## Test Maintenance

When adding new features:
1. Add unit tests in `tests/spec/unit/`
2. Add wowless tests here if using real WoW APIs
3. Update this README

## Troubleshooting

### Docker can't pull image
```bash
docker logout ghcr.io
docker login ghcr.io
```

### Tests pass locally but fail in CI
- Check WoW version differences
- Verify API compatibility
- Check for race conditions

### Frame tests fail
- Verify frame creation order
- Check for parent frame dependencies
- Ensure proper cleanup

## Related Files

- `tests/spec/unit/` - Unit tests with mocks
- `tests/mocks/` - Mock implementations
- `addon/` - Main addon code
- `tests/wowless/KCDMTest/` - Test addon

## Contributing

When adding new wowless tests:
1. Create a new testsuite function
2. Add module existence check
3. Test real API behavior, not logic
4. Handle nil cases gracefully
5. Use assertTrue/assertFalse/assertEquals
