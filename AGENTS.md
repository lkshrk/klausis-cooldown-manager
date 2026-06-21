# PROJECT KNOWLEDGE BASE

## OVERVIEW
KCDM = WoW Retail 12.x cooldown tracker addon. Lua-based, uses Ace3 libs, tested w/ Busted + wowless.

## HARD CONSTRAINTS

1. **WoW 12.x only** — No backwards compat, fallbacks, legacy/classic paths. Missing API → fail explicitly.
2. **API returns potentially secret** — ALL combat API values = opaque tokens. No read/compare/concat/arithmetic. See SECRET VALUES POLICY.
3. **No nil checks on known APIs** — Don't nil-check 12.x APIs or TOC-loaded modules. Guard *return values*, not existence. See ANTI-PATTERNS → Nil checking.
4. **Implement ALL requirements exactly** — No skip/simplify/defer. Impossible → surface blocker. No silent drop.
5. **Work carefully** — Read plan fully. Verify each step. No broken code left behind.
6. **Don't invent requirements** — Implement planned. Think plan wrong → flag, don't "improve."
7. **Commit per task** — Multi-step → commit after each. No batching unrelated changes.
8. **Update docs during impl** — Docs inaccurate → update immediately.
9. **Manage context window** — Be concise. Task complete → finish session. Long conversation → wrap up.
10. **Ask when uncertain** — Wrong guess costs more than question. Flag: "X do Y or Z?"
11. **Small increments** — Each commit = working addon. Too large → split.
12. **Stop for review** — Don't auto-commit. Stage, say what changed, wait for approval.

## MANDATORY READING

| Topic | Location | When |
|-------|----------|------|
| **Secret values (12.0+)** | `docs/SECRET_VALUES_GUIDE.md` | ANY work touching API returns, cooldowns, auras, charges, spell/item info, UI rendering |
| Testing | `tests/AGENTS.md` | ANY test-related work |

## LOCAL WoW API REFERENCE

**Prefer local lookups over web search.** Vendored LuaCATS annotations at `docs/api/wow-api/Annotations/Core/` ([Ketho/vscode-wow-api](https://github.com/Ketho/vscode-wow-api)). Covers: function signatures, widget APIs, events, enums, GlobalStrings.

Lookup: `grep -r "SetCooldown" docs/api/wow-api/Annotations/Core/`. Empty → `bash tools/update-wow-api.sh`.

## SECRET VALUES POLICY

Assume every combat API return secret until proven otherwise.

1. **Never read** — no concat/compare/arithmetic/`tostring()` on secrets
2. **Widget forwarding only** — `SetCooldownFromDurationObject(durObj, false)` = ONLY cooldown path. `SetCooldown`/`SetCooldownFromExpirationTime`/`SetCooldownDuration`/`SetCooldownUNIX`/`ActionButton_ApplyCooldown` all blocked post-12.0.1. `SetText()`/`SetValue()`/`SetTexture()`/`SetAlpha()` accept secrets.
3. **Never persist** secrets to SavedVariables
4. **Detect via `issecretvalue()`** — `type()` returns underlying type, insufficient alone
5. **`/console scrubsecretvalues 1`** — must not error
6. **Enemy identity secret** — `UnitGUID`/`UnitName` for NPCs = secrets. Use unit tokens, never GUIDs.
7. **`auraInstanceID` not unique-per-cast** — persists across recasts. Use DurationObject userdata identity.
8. **DurationObject source** — `C_UnitAuras.GetAuraDuration(unit, instanceID)` only. Never `CreateDuration() + SetTimeFromEnd(secret, ...)`.

Pattern: `if not issecretvalue(v) then use(v) else fallback(v) end`. Full guide: `docs/SECRET_VALUES_GUIDE.md`

## STRUCTURE
```
KCDM/
├── AGENTS.md
├── CONTRIBUTING.md                        # Dev setup: just libs → just test
├── docs/
│   ├── CODEBASE_ANALYSIS.md
│   └── SECRET_VALUES_GUIDE.md
├── tests/
│   ├── .busted
│   ├── AGENTS.md
│   ├── helper.lua
│   ├── mocks/                             # WoW API simulation (11 files)
│   ├── spec/unit/                         # Busted unit specs (78 files)
│   ├── support/                           # Addon loader, fixtures
│   └── wowless/                           # Headless integration runner
├── tools/
│   ├── setup-libs.sh                      # Download vendored libs (Ace3, etc.)
│   ├── sync.sh                            # One-shot sync addon/ to WoW AddOns dir
│   ├── package.sh                         # Build release zip
│   ├── verify-secret-safe.sh              # Secret-safety lint pass
│   ├── update-wow-api.sh                  # Fetch vendored WoW API annotations
│   └── check_toc.py                       # TOC ↔ filesystem drift check
└── addon/
    ├── KCDM.toc                           # Addon load order (source of truth)
    ├── Init.lua                           # Addon initialization
    ├── Core/
    │   ├── Loader.lua                     # Namespace and library loading
    │   ├── Error.lua                      # Error logging with deduplication
    │   ├── Utils.lua                      # Shared utilities (localization, type checks)
    │   ├── Secret.lua                     # Secret value utilities
    │   ├── Duration.lua                   # Duration calculation utilities
    │   ├── ApiService.lua                 # ALL WoW API calls (pcall-wrapped, secret-safe)
    │   ├── API/                           # API wrapper modules
    │   │   ├── Spell.lua                  # C_Spell API wrappers
    │   │   ├── Item.lua                   # C_Item API wrappers
    │   │   ├── Aura.lua                   # C_UnitAuras API wrappers
    │   │   ├── Spellbook.lua              # C_SpellBook API wrappers
    │   │   └── Container.lua              # C_Container API wrappers
    │   ├── Data/                          # Data models and storage
    │   │   ├── Entry.lua                  # Cooldown entry model class
    │   │   ├── DataStore.lua              # Runtime data cache, group management
    │   │   ├── DB/                        # AceDB integration, SavedVariables    │   │   │   ├── init.lua               # AceDB init, schema defaults, DB.Get/Init
    │   │   │   ├── Groups.lua             # KCDM.DB.Groups.* — group+entry CRUD
    │   │   │   └── Config.lua             # KCDM.DB.Config.* — effective config accessors
    │   │   └── MagicValues.lua            # Hardcoded spell constants, CDM viewer names
    │   ├── Events/                        # Event system
    │   │   ├── init.lua                   # Events module (was Core/Events.lua)
    │   │   ├── Registry.lua               # Event registration
    │   │   ├── Handlers.lua               # Event handler dispatcher
    │   │   └── Handlers/                  # Individual handler modules
    │   │       ├── AuraEvent.lua          # Instance-ID routing for UNIT_AURA sub-arrays
    │   │       ├── Cooldown.lua           # Cooldown event handling
    │   │       └── Player.lua             # Player state events
    │   └── Query/                         # Query layer
    │       ├── Cooldown.lua               # Cooldown query logic
    │       ├── SpecFilter.lua             # Spec-aware spell visibility cache
    │       └── SpellIndex.lua             # Spell/item knowledge index, search
    ├── Services/                          # Business logic services
    │   ├── AuraService.lua                # Aura scanning, CDM frame detection
    │   ├── Autocomplete.lua               # Search/autocomplete system
    │   ├── SecretNumberFormatter.lua      # Secret-safe number formatting for resource bar
    │   ├── Slash/                         # Slash command system
    │   │   ├── init.lua                 # Slash command registration
    │   │   ├── Search.lua               # Search functionality
    │   │   └── Commands.lua             # Command implementations
    │   ├── StockCDM.lua                   # Stock Cooldown Manager integration
    │   └── Visibility.lua                 # Visibility state management
    ├── Profile/                           # Profile management
    │   ├── Validation.lua                 # Profile validation, migration
    │   ├── Store.lua                      # AceDB profile operations
    │   ├── Codec.lua                      # Profile import/export
    │   ├── Shared.lua                     # DeepCopy utility
    │   └── SpecMapping.lua                # Specialization ID mapping
    ├── Profile.lua                        # Profile facade
    ├── Config/                            # Configuration UI
    │   ├── init.lua                       # AceConfig registry, UI refresh, args cache
    │   ├── Components.lua                 # Reusable AceGUI widgets
    │   └── Panels/                        # Config panel modules
    │       ├── Shared.lua                 # BuildSection — generic panel section builder
    │       ├── AnchorUtils.lua            # Anchor parent detection, EnsureGroupAnchor
    │       ├── FontUtils.lua              # Font value helpers, EnsureGroupTextConfig
    │       ├── Display.lua                # Display settings
    │       ├── Text.lua                   # Text/font settings
    │       ├── Group.lua                  # Per-group settings
    │       ├── Advanced.lua               # Advanced settings
    │       ├── General.lua                # General settings
    │       ├── ImportExport.lua           # Profile import/export UI
    │       ├── ResourceBar.lua            # Resource bar config panel
    │       └── CastBar.lua                # Cast bar config panel
    │   └── Widgets/                       # Custom widgets
    │       ├── Row.lua                    # Custom row widget
    │       ├── IconButton.lua             # Icon button widget
    │       └── MultiLineEditBox.lua       # Multi-line editbox widget
    ├── UI/                                # UI components
    │   ├── init.lua                       # UI initialization, Refresh() orchestrator
    │   ├── Container.lua                  # Group container frames, layout
    │   ├── Font.lua                       # Font handling via LibSharedMedia
    │   ├── Layout.lua                     # Icon layout algorithm
    │   ├── Icons/                         # Icon system
    │   │   ├── Pool.lua                   # Icon frame pooling, glow effects
    │   │   ├── Cooldown.lua               # Cooldown text rendering
    │   │   └── Glow.lua                   # Glow effect handling
    │   ├── ResourceBar/                   # Resource bar UI
    │   │   ├── init.lua                   # Resource bar orchestrator
    │   │   ├── Frame.lua                  # Frame creation, lifecycle, labels, prediction
    │   │   ├── Config.lua                 # Resource bar settings (UI)
    │   │   ├── Prediction.lua             # Cast-cost prediction logic
    │   │   ├── Absorb.lua                 # Absorb shield integration
    │   │   ├── Text.lua                   # Resource bar text formatting
    │   │   └── PowerDetection.lua         # Power type detection
    │   └── CastBar/                       # Cast bar UI
    │       ├── init.lua                   # Cast bar orchestrator
    │       ├── Frame.lua                  # Cast bar frame
    │       └── Config.lua                 # Cast bar settings (UI)
    ├── Debug/
    │   └── Debug.lua                      # Debug utilities
    ├── Localization/
    │   └── enUS.lua                       # English locale
    └── Libs/                              # Vendored (gitignored, downloaded by tools/setup-libs.sh)
```

## ARCHITECTURE

- **No `require()`** — shared `KCDM` global + TOC load order.
- **Module patterns**: (1) Single-file: `KCDM.Module("X") ... KCDM.X = X`. (2) Multi-file: shared `_internal` table. (3) Private: `KCDM.Module("ProfileInternal")` — never exported.
- **DB sub-namespaces**: `KCDM.DB.Groups.*` (CRUD), `KCDM.DB.Config.*` (accessors), `KCDM.DB.*` (init/schema).
- **Load order** — `addon/KCDM.toc` = contract. `tests/support/addon_loader.lua` must mirror.
- **Ace3** — AceEvent, AceTimer, AceBucket, AceGUI, AceConfig, AceDB, AceConsole.
- **Libs** — ALL gitignored. `just libs` after clone. AceConfigDialog re-open = runtime hook in `Config/init.lua`.

## KEY PATTERNS IN THIS CODEBASE

### Secret Value Handling
| Pattern | Location | Notes |
|---------|----------|-------|
| `issecretvalue()` direct call | `Core/Secret.lua`, all API-consuming files | No pre-12.0 fallback — call `_G.issecretvalue(v)` directly |
| `issecretvalue()` before comparison | All entry/data files | Guard before `>`, `<`, `==`, arithmetic on API values |
| pcall for API boundaries | `Core/ApiService.lua`, `Core/API/*.lua` | All C_Spell/C_Item/C_UnitAuras calls wrapped |
| Widget forwarding | `UI/Icons/Cooldown.lua`, UI components | Pass secrets to `SetCooldownFromDurationObject()`, `SetText()`, `SetValue()` |
| Presence checks | UI, data code | `value ~= nil` works w/ secrets; `type()` does NOT identify secrets |

### Duration Model| Pattern | Location | Notes |
|---------|----------|-------|
| Cooldown scalars on entry | `Core/Data/Entry.lua` | `expirationTime`, `duration`, `modRate` — only for spell/item cooldown timing. Set via `Entry:SetDurationInfo()`. |
| Aura state in slots | `Core/Data/Entry.lua` | `currentTargetAura` + `anchorAura`, each `{ auraInstanceID, durationObject, applications, sourceToken }` or nil. See "Aura Tracking" below. |
| DurationObject sourcing | `Core/Events/Handlers/AuraEvent.lua` | **Always** via `C_UnitAuras.GetAuraDuration(unit, instanceID)` — engine-built, secret-safe. Never user-built `CreateDuration() + SetTimeFromEnd(secret, ...)`. |
| Widget call | `UI/Icons/Cooldown.lua` | `cooldown:SetCooldownFromDurationObject(durObj, false)` — only secret-safe path post-12.0.1. `clearIfZero=false` prevents first-frame self-clearing. |
| Swipe direction | UI refresh | Cooldown: forward (grey→colored). Aura: reverse (gold reverse swipe). |

### UI Rendering| Pattern | Location | Notes |
|---------|----------|-------|
| Aura active check | `entry:HasActiveAura()` / `entry:GetActiveAura()` | Returns active slot (currentTarget > anchor) or nil. Drives `UI/Icons/Cooldown.lua` aura-styling branch + Pool.lua state key. |
| `getEntryStateKey` slot identity | `UI/Icons/Pool.lua` | State key includes `currentTargetAura.auraInstanceID` + `anchorAura.auraInstanceID` (or "n" sentinels) plus `activeKind` letter ("C"/"A"/"n"). No GUID compares. |
| Target border = anchor fallback indicator | `UI/Icons/Pool.lua applyTargetBorder()` | Border shown ONLY when `anchorAura` set + `currentTargetAura` empty (fallback because current target lacks DoT). Color from `globalConfig.notOnTargetColor`. |
| Border = overlay texture, not `SetBackdrop` | `UI/Icons/Pool.lua createIconFrame()` | Overlay texture toggled via `Show`/`Hide`. Icon frames = plain `Frame`s, not `BackdropTemplate`. |
| Natural-expiry cleanup | `UI/Icons/Pool.lua createIconFrame()` | Each Cooldown widget gets `OnCooldownDone` script handler. Fires when installed DurationObject reaches zero. **Pending fix**: clear by DurationObject userdata identity, not instanceID equality (current code uses id, buggy under persistent IDs — see CLAUDE.md). |
| `findIconDataForSpell` helper | `tests/spec/unit/pool_rendering_spec.lua` | Traverses `KCDM.UI._internal.groupIconPools` (keyed by groupIndex, NOT array of `{iconPool=...}` tables): `for _, iconPool in pairs(groupIconPools) do for _, iconData in ipairs(iconPool) do`. |

### Aura Tracking| Pattern | Location | Notes |
|---------|----------|-------|
| Two-slot per entry | `Core/Data/Entry.lua` | `currentTargetAura` (display priority) + `anchorAura` (fallback when current target lacks aura). Each slot: `{ auraInstanceID, durationObject, applications, sourceToken }`. |
| Token-routed slot dispatch | `Core/Events/Handlers/AuraEvent.lua routeAuraToSlots` | Routing by event unit token: `"player"`/`"pet"` → currentTarget (self-buff). `"target"` → both slots. `"mouseover"`/`"focus"`/`"softenemy"` w/ fresh pendingIntent → anchor. Else → ignored (AoE spread). |
| `pendingIntent` from `UNIT_SPELLCAST_SENT` | `Core/Events/Handlers/AuraEvent.lua OnSpellCastSent` | Sets `entry.pendingIntent = { spellID, expiresAt = GetTime() + 1.5 }` on every entry tracking cast spell. Consumed by next matching addedAura on non-target token. SENT `target` param **never read** (it's `ConditionalSecret` unit name string — secret for enemy NPCs). |
| `requeryUnitForTrackedSpells` (filter strings) | `Core/Events/Handlers/AuraEvent.lua` | Iterates auras via `AuraUtil.ForEachAura(unit, filter, nil, callback)` w/ `"HARMFUL\|PLAYER"` (enemy) or `"HELPFUL\|PLAYER"` (self). Filter strings bypass secret-value restrictions at C++ level. Returned AuraData has readable `spellId`, `isFromPlayerOrPlayerPet`, `auraInstanceID`. |
| `OnTargetChanged` (PTC requery) | `Core/Events/Handlers/AuraEvent.lua OnTargetChanged` | Called from `PLAYER_TARGET_CHANGED` dispatcher. Requeries `unit="target"` w/ `"HARMFUL\|PLAYER"`. Updates `currentTargetAura`. Never touches `anchorAura`. |
| `handleIsFullUpdate` (per-unit requery) | `Core/Events/Handlers/AuraEvent.lua` | For `unit="player"`/`"pet"`, scan **both** `"HELPFUL\|PLAYER"` + `"HARMFUL\|PLAYER"` (tanks track self-debuffs). Other tokens → `"HARMFUL\|PLAYER"` only. |
| `isFromPlayerOrPlayerPet` filter | `routeAuraToSlots`, requery callback | Only player-applied auras pass. Filter also enforced at C++ level by `"PLAYER"` filter string. |
| `auraSpellId → castSpellId` mapping | `Core/Data/AuraMapping.lua` | Account-wide, discovered on cast, validated on login. For cross-ID DoTs (cast spell ID ≠ aura spell ID). |
| `pendingCasts` table | `Core/Data/AuraMapping.lua` | Local: `spellID → { castGUID, timestamp }`. Mapping discovery only (no GUID capture, no targetGUID). TTL ~1.5s via `CleanPendingCasts`. |
| `Entry:SetAuraSlot(kind, data)` | `Core/Data/Entry.lua` | kinds: `"currentTarget"`, `"anchor"`, `"both"`. **Latent footgun**: `"both"` currently assigns same Lua table to both slots (shared ref). Pending fix: clone-on-set. |
| `Entry:ClearAuraInstance(id)` | `Core/Data/Entry.lua` | Clears any slot where `auraInstanceID == id`. **Pending fix**: scope by `(unit, id)` tuple AND/OR clear by DurationObject userdata identity, since instanceIDs not unique-per-cast in current 12.0. |
| `Entry:RefreshAuraInstance(id, durObj, apps)` | `Core/Data/Entry.lua` | Pandemic refresh path. Same persistent-id caveat. |
| `findEntryByInstanceID(id)` | `Core/Data/DataStore.lua` | Scans both slot fields across `typeIndex["spell"]` + `typeIndex["aura"]`. Best-effort under id collisions. |

### Aura Mapping| Pattern | Location | Notes |
|---------|----------|-------|
| `OnSpellCastSucceeded(unit, castGUID, spellID)` | `Core/Data/AuraMapping.lua` | Guard: `unit=="player"`, spellID readable. Records `pendingCasts[spellID] = { castGUID, timestamp }`. **No** UnitGUID capture. |
| `OnUnitAura(unit, updateInfo)` | `Core/Data/AuraMapping.lua` | Discovery pass: for each addedAura w/ readable spellId+fromPlayer, if no mapping exists, calls `TryCorrelateFromPending(auraSpellId)`. Runs **before** `AuraEventHandler.OnUnitAura` per dispatch order in `Handlers.lua`. |
| `TryCorrelateFromPending(auraSpellId)` | `Core/Data/AuraMapping.lua` | Direct match (cast spellId == aura spellId): set mapping, remove pending cast. Indirect match: pick oldest pending cast as best guess (no GUID comparison possible — both addon-side identity + enemy unit GUIDs secret in raid combat). |
| `ValidateOnLogin()` | `Core/Data/AuraMapping.lua` | One-time login scan via `C_UnitAuras.GetUnitAuraBySpellID` for tracked spell IDs across `target`/`player`. Only fills gaps, no overwrite. Out-of-combat at login → `GetUnitAuraBySpellID` works (nil's only during combat for restricted units). |

### Aura Event Handler| Pattern | Location | Notes |
|---------|----------|-------|
| Single public entry | `AuraEventHandler.OnUnitAura(unit, updateInfo)` | Routes addedAuras / updatedAuraInstanceIDs / removedAuraInstanceIDs / isFullUpdate via dedicated handlers. |
| Synchronous dispatch order | `Core/Events/Handlers.lua` | `AuraMapping.OnUnitAura` → `AuraEventHandler.OnUnitAura` → `Events.Aura.DebounceUpdate`. AuraMapping runs first so cast→aura correlation available when slot routing happens. |
| addedAura processing | `routeAuraToSlots(entry, aura, unit)` | Token rules table above. Uses `getApiDurationObject(unit, instanceID)` (calls `C_UnitAuras.GetAuraDuration`) to build slot's DurationObject. |
| updatedAura processing | `handleUpdatedAuras(unit, ids)` | For each id, find entry via `findEntryByInstanceID`, call `getApiDurationObject` for fresh DurationObject, call `entry:RefreshAuraInstance(id, newDurObj, apps)`. Pandemic refresh path. |
| removedAura processing | `handleRemovedAuras(unit, ids)` | For each id, find entry, call `entry:ClearAuraInstance(id)`. **Pending fix**: scope clear by `(unit, id)` tuple to avoid cross-entry id collisions. |
| isFullUpdate processing | `handleIsFullUpdate(unit)` | Per-token requery via `requeryUnitForTrackedSpells` w/ appropriate filter string(s). Player/pet: scan both HELPFUL + HARMFUL. |
| `OnSpellCastSent(spellID)` | Wired in `Handlers.lua` from `UNIT_SPELLCAST_SENT` (player only) | Sets pendingIntent. Does NOT consult SENT `target` param (secret). |
| `OnTargetChanged()` | Wired in `Handlers.lua` from `PLAYER_TARGET_CHANGED` | Calls `requeryUnitForTrackedSpells("target", "HARMFUL|PLAYER")`. Updates currentTarget slots; never touches anchor. |
| `ApplyAuraToMatchingEntries(aura, unit)` | Public entry-point for `AuraMapping.ValidateOnLogin` | Login scan path. Slots into `currentTargetAura` directly (no intent filter — login out of combat, no recent cast context). |
| No frame scanning | Architecture contract | All aura state flows through `UNIT_AURA` events + filter-string requeries. `AuraService` only for CDM frame detection. Never iterate frames for aura data. |

### Legacy Patterns
| Pattern | Location | Notes |
|---------|----------|-------|
| `isPublicNonEmptyString()` | `Core/Query/SpellIndex.lua` | Secret-safe string check |
| MagicValues constants | `Core/Data/MagicValues.lua` | CDM viewer names, cast count overrides |
| Profile boundary pattern | `Profile/*.lua` | Validation/Store/Codec/SpecMapping bound via Profile facade |
| SecretNumber mock | `tests/mocks/frame.lua` | Identity comparison semantics for tests |
| Secrets default | `tests/mocks/globals.lua` | Secrets on by default; combat-restricted mock APIs return `SecretNumber` wrappers. No toggle — production must handle secrets everywhere, no fallbacks. |

## PERFORMANCE ANALYSIS

### Issues Addressed by Aura Tracking Refactor

| Issue | Solution |
|-------|----------|
| O(n) full scans on UNIT_AURA | Instance ID tracking — direct entry lookup, no scanning |
| AuraService frame scanning | Deprecated — frame-scanning functions marked DEPRECATED in AuraService.lua; event handlers use instance-ID routing. Functions remain until Entry API refactoring removes dependency. |
| DataStore linear lookups by key | Entry type indices added; further indexing possible |
| Query double-call overhead | Unified duration model reduces redundant API calls for auras |

### Remaining Performance Concerns

| Issue | Location | Impact | Potential Solution |
|-------|----------|--------|-------------------|
| SPELL_UPDATE_COOLDOWN spam | Event handlers | High event volume | Keep debouncing, use typeIndex |
| UI refresh rebuilds all icons | `UI/Icons/Pool.lua` | Per-refresh cost | Dirty-checking, incremental updates |
| SpellIndex table allocation | `Core/Query/SpellIndex.lua` | Memory pressure | Object pooling, cache results |
| OnUpdate every frame | CastBar, ResourceBar | CPU in combat | Throttle or event-driven |

### Memory Allocation Hotspots

| Location | Issue | Frequency |
|----------|-------|-----------|
| `SpellIndex.SearchAll` | New results table + sort every search | User typing |
| `SpellIndex.ScanSpellbook` | Nested loops + per-item temp tables | Spellbook rebuilds |
| `DataStore.GetAll` | Rebuilds allEntries table every refresh | Every 0.05s in combat |
| `Entry.ComposeKey` | String concat for keys | Every lookup |
| `Query.GetSpellCooldown` | Builds cooldown result table after double API call | Every spell refresh |
| `UI.IconPool.RefreshGroup` | Tables for entries, iconPool iteration | Every refresh |
| `ApiService.*` | Multiple return value tables | Every API call |

### Optimization Strategies

**High**: (1) `typeIndex` for O(1) entry lookups, not `GetAll()`. (2) `getEntryStateKey()` dirty-check in Pool.lua. (3) Scratch table reuse across refresh calls.

**Medium**: (4) Batch `UNIT_AURA` via `C_Timer.After()`. (5) Cache SpellIndex search w/ TTL.

**Low**: (6) Lazy icon frame creation. (7) Glow toggle only on state change.

### Profiling

```lua
local start = debugprofilestop()
-- ... code to measure ...
print(string.format("Took %.3f ms", debugprofilestop() - start))
```

`/console taintLog 1` for taint. `collectgarbage("count")` for memory.

### Perf Test Checklist

- [ ] 50+ tracked spells
- [ ] Raid combat (high event volume)
- [ ] Memory w/ `collectgarbage("count")`
- [ ] No taint in combat
- [ ] Framerate w/ `/console scriptErrors 1`

## DEVELOPMENT WORKFLOW

### Commands
```bash
just test              # Full pipeline: TOC check → luacheck → secret-safety → busted
just unit              # Busted unit tests only
just lint              # Luacheck only
just libs              # Download vendored libs
just sync              # One-shot sync to WoW AddOns/KCDM-Dev/
just sync-watch        # Auto-sync on file changes
just package           # Build release zip
```

### Syncing to WoW
`just sync` → `WOW_ADDONS_PATH/KCDM-Dev/` (set in `.env`). Separate addon from release KCDM.

### Releasing
Push `v*` tag → CI passes → BigWigsMods/packager → GitHub Releases + CurseForge + Wago. Secrets: `CF_API_KEY`, `WAGO_API_TOKEN`.

### Lib Management
ALL gitignored. `tools/setup-libs.sh` downloads all. `.pkgmeta` for packager externals at release.

## ANTI-PATTERNS

### Secret safety
- ALL combat API returns potentially secret — #1 crash source
- No concat/compare/`tostring()`/`string.format()`/`tonumber()` w/o `issecretvalue()` guard
- No persist secrets to SavedVariables

### Aura tracking- **Never scan frames for aura state** — use UNIT_AURA event sub-arrays + filter-string `AuraUtil.ForEachAura` for requeries.
- **Always check `isFromPlayerOrPlayerPet`** — filter to player-applied only. `"PLAYER"` filter string also enforces at C++ level.
- **Never use `C_UnitAuras.GetUnitAuraBySpellID` in combat** — returns nil for restricted units. Use `AuraUtil.ForEachAura(unit, "HARMFUL|PLAYER", nil, callback)` (or `"HELPFUL|PLAYER"` for self-buffs). Filter strings bypass secret-value restrictions at C++ level.
- **Never use `UnitGUID` for aura attribution** — enemy NPC GUIDs secret in raid combat. Use unit tokens (`"target"`, `"mouseover"`, `"focus"`, `"softenemy"`, `"nameplate1-40"`) — string literals, never secret. Token-routed slot dispatch by design.
- **Never compare aura instances by `auraInstanceID` alone within single spell's lifecycle** — IDs persist across recasts. Use DurationObject userdata identity (compare `slot.durationObject == iconData._installedDurationObject`) for "same install" compares.
- **Don't store same aura state in only one entry when multiple entries track same spell** — `handleRemovedAuras` / `handleUpdatedAuras` must iterate **all** entries w/ matching spell ID (multi-entry same-spell scenario), not just first returned by lookup.
- **Don't consume `UNIT_SPELLCAST_SENT.target`** — `ConditionalSecret : UnitId` string, secret for enemy NPCs. Use `spellID` param (non-secret) to set `pendingIntent` on tracked entries instead.
- **Don't build DurationObjects from secret scalars** — `C_DurationUtil.CreateDuration() + SetTimeFromEnd(secret, secret, ...)` = unreliable object. Always use `C_UnitAuras.GetAuraDuration(unit, instanceID)` for aura DurationObjects (engine-built, secret-safe).
- **Don't pass `clearIfZero=true` to `SetCooldownFromDurationObject`** — pass `false`. Default `true` causes widget self-clear on momentarily-zero state (first frame after install w/ secret-value DurationObject), wipes visual.
- **Don't store `auraInstanceID` in SavedVariables** — per-session only.
- **Don't call `AuraService.UpdateEntryFromCDM()` from event handlers** — frame-scanning removed in M001/S03. All aura state flows through `AuraEventHandler.OnUnitAura()` + `requeryUnitForTrackedSpells()`.
- **Don't add new AuraService frame-scan paths** — `AuraService` now only for CDM frame detection at login.

### UI Rendering- **Don't read removed fields** — `entry.hasAura`, `entry.durationType`, `entry.targetGUID`, `entry.auraInstanceID`, `entry.auraDurationObject`, `entry.auraExpirationTime`, `entry.auraDuration`, `entry.auraApplications`, `entry.auraUnit` all removed. Use `entry:HasActiveAura()`, `entry:GetActiveAura()`, read fields from returned slot table.
- **Don't call `GetSpellCooldown` inside `GetCooldown()` when aura slot active** — `GetCooldown` returns aura result via active slot when one exists; cooldown fall-through path runs only when no slot active.
- **Don't use `SetBackdrop` on icon frames** — icon frames = simple `Frame` widgets; use overlay textures (`frame:CreateTexture(nil, "OVERLAY")`) for border indicators; `SetBackdrop` only on `BackdropTemplate`-mixed frames.
- **Don't key dirty-check state by GUID** — use slot's `auraInstanceID` + `activeKind` letter (`"C"` / `"A"` / `"n"`) instead. UnitGUID secret in combat.
- **Don't test slot state via `mock.createdFrames`** — use `findIconDataForSpell` traversing `KCDM.UI._internal.groupIconPools` for direct iconData access; `mock.createdFrames` captures construction order, not iconData table.

### Performance
- **Never iterate all entries on every event** — use targeted updates via indices
- **Avoid table creation in hot paths** — cache, pool, or reuse tables
- **Don't rebuild UI from scratch** — implement dirty-checking + incremental updates
- **Don't scan frames repeatedly** — cache frame references
- **Avoid string concat in loops** — use table.concat or format patterns
- **Don't call sort() unnecessarily** — cache sorted results when possible
- **Minimize pcall overhead** — check API availability once, not per-call

### Nil checking
- Don't nil-check 12.x APIs or TOC-loaded modules — call directly
- No `_G.` prefix except `_G.issecretvalue()` (may not exist in tests)
- DO guard *return values* (nil/secret), not function/module existence
- DO `issecretvalue()` on combat API returns before compare/concat/persist

### Code quality
- Don't mutate vendored Libs/ (gitignored) or `docs/api/` (gitignored)
- No backwards compat or fallback code paths (12.x only)
- No huge monolithic files — split by responsibility
- No dead code — remove during cleanup phase

### Coding style conventions
- **Naming**: Public module functions UpperCamel (`Module.FunctionName`). Private local functions lowerCamel (`local function functionName`). Single-letter localization accessor `Utils.t()` = only exception.
- **Return**: Use bare `return` (not `return nil`) as idiomatic Lua for early exits w/o value.
- **Single-line if**: Allowed only for guard clauses: `if not x then return end`. Never for logic.
- **Module export**: Every file calling `KCDM.Module("X")` must end w/ `KCDM.X = X` to make ownership explicit. Exception: multi-file modules (UI, Config) where only last-loaded file writes export.
- **No `or {}` guards on module refs**: `local Utils = KCDM.Utils` — not `local Utils = KCDM.Utils or {}`. TOC load order guarantees availability. Legit exceptions: self-init patterns (`KCDM._eventHost or {}`) where new table created on first load.