# TESTING KNOWLEDGE BASE

## OVERVIEW
Test harness for KCDM using Busted unit specs plus a wowless Docker harness; mocks model WoW APIs and enforce secret-value safety behavior.

## STRUCTURE
```
tests/
├── .busted                              # Busted configuration
├── AGENTS.md                            # This file
├── helper.lua                           # Global test bootstrap
├── mocks/                               # WoW API simulation (11 files)
│   ├── init.lua                         # Mock registry/reset entrypoint
│   ├── globals.lua                      # Global mocks, secret-value toggles
│   ├── frame.lua                        # Frame/cooldown widget mocks, SecretNumber
│   ├── settings.lua                     # Settings API mocks
│   ├── libsharedmedia.lua               # LibSharedMedia mock
│   ├── c_spell.lua                      # C_Spell API mock
│   ├── c_item.lua                       # C_Item API mock
│   ├── c_spellbook.lua                  # C_SpellBook API mock
│   ├── c_container.lua                  # C_Container API mock
│   ├── c_timer.lua                      # C_Timer API mock
│   └── c_duration_util.lua              # Duration utility mocks
├── spec/unit/                           # Busted unit specs (51 files)
├── support/                             # Addon loader, fixtures
│   ├── addon_loader.lua                 # Mirrors KCDM.toc load order
│   └── fixtures.lua                     # Test fixtures
└── wowless/                             # Headless integration runner
```

## UNIT SPEC FILES (51)

| Spec File | Coverage Area |
|-----------|---------------|
| `api_item_spec.lua` | C_Item API wrappers |
| `api_service_spec.lua` | ApiService pcall behavior |
| `api_spell_spec.lua` | C_Spell API wrappers |
| `aura_cache_spec.lua` | AuraCache per-unit-token cache |
| `aura_event_handler_spec.lua` | AuraEvent dispatch and routing |
| `aura_mapping_spec.lua` | Cast→aura correlation |
| `anchor_frames_spec.lua` | Anchor frame positioning |
| `autocomplete_spec.lua` | Search/autocomplete system |
| `bar_config_spec.lua` | Resource/cast bar configuration |
| `buff_text_spec.lua` | Buff/debuff text rendering |
| `castbar_spec.lua` | Cast bar behavior |
| `config_spec.lua` | Config UI policy surface |
| `container_drag_spec.lua` | Container drag functionality |
| `datastore_spec.lua` | DataStore runtime cache |
| `datastore_typeindex_spec.lua` | typeIndex optimization |
| `db_spec.lua` | AceDB integration |
| `duration_spec.lua` | Duration calculation utilities |
| `entry_charge_spec.lua` | Entry charge handling |
| `entry_duration_spec.lua` | Entry duration pipeline |
| `entry_spec.lua` | Entry model class |
| `error_spec.lua` | Error logging |
| `events_spec.lua` | Event handlers |
| `glow_spec.lua` | Glow effects |
| `group_entry_row_spec.lua` | Group entry row widget |
| `init_spec.lua` | Addon initialization |
| `integration_pipeline_spec.lua` | Cross-module integration |
| `kcdm_row_spec.lua` | Config row widgets |
| `loader_spec.lua` | Addon loader |
| `loader_toc_drift_spec.lua` | TOC/loader sync validation |
| `mock_spec.lua` | Mock contracts |
| `petcache_spec.lua` | Pet spell caching |
| `pool_rendering_spec.lua` | Icon pool rendering pipeline |
| `profile_spec.lua` | Profile management |
| `query_spec.lua` | Query + ApiService contracts |
| `resourcebar_runtime_spec.lua` | Resource bar runtime behavior |
| `secret_handling_spec.lua` | Secret-safety policy |
| `secret_number_formatter_spec.lua` | Secret-safe number formatting |
| `slash_spec.lua` | Slash commands |
| `spec_filter_spec.lua` | Spec-aware spell filtering |
| `spellbook_spec.lua` | Spellbook scanning |
| `spellindex_spec.lua` | Spell index search |
| `stockcdm_spec.lua` | Stock CDM integration |
| `swipe_color_spec.lua` | Cooldown swipe colors |
| `text_defaults_spec.lua` | Text setting defaults |
| `ui_layout_spec.lua` | UI layout |
| `ui_refresh_spec.lua` | UI refresh orchestration |
| `ui_spec.lua` | General UI behavior |
| `ui_text_spec.lua` | Cooldown/charge text rendering |
| `ui_zoom_strata_spec.lua` | Frame strata/zoom |
| `utils_spec.lua` | Utility functions |
| `visibility_spec.lua` | Visibility state |

## MOCK FILES (11)

### Core Mocks

| Mock | Purpose |
|------|---------|
| `init.lua` | Primary setup/reset entrypoint for specs |
| `globals.lua` | Global mocks; secrets are on by default |
| `frame.lua` | `SecretNumber` behavior, frame/cooldown widget mocks |
| `settings.lua` | Settings API simulation |
| `libsharedmedia.lua` | LibSharedMedia mock |

### WoW API Mocks

| Mock | Coverage |
|------|----------|
| `c_spell.lua` | C_Spell API (GetSpellCooldown, GetSpellCharges, etc.) |
| `c_item.lua` | C_Item API (GetItemCount, GetItemCooldown, etc.) |
| `c_spellbook.lua` | C_SpellBook API with override spell handling |
| `c_container.lua` | C_Container API (bag slot info) |
| `c_timer.lua` | C_Timer API (After, NewTicker) |
| `c_duration_util.lua` | Duration utility functions |

### Spell Override Mock Behavior (`c_spellbook.lua`)

`mock.baseSpellOverrides` maps `{ [baseID] = overrideID }`. Both `FindBaseSpellByID` and `FindSpellOverrideByID` read from this table:

- `FindBaseSpellByID(spellID)` → `baseSpellOverrides[spellID]` or `spellID` — given any spell, returns the base if it's an override
- `FindSpellOverrideByID(spellID)` → `baseSpellOverrides[spellID]` or `spellID` — given a base spell, returns its override

### Blizzard Spell Override API (Retail 12.x)

In Retail, spec abilities can override base spells. Example: Wither replaces Immolate for Demonology Warlocks. The API behavior is counterintuitive:

- `IsSpellKnown(baseID)` returns `true` — the base is in the spellbook
- `IsSpellKnown(overrideID)` may return `true` even if the override is NOT the active ability for the current spec (e.g., Hand of Gul'dan)
- `FindBaseSpellByID(spellID)` / `FindSpellOverrideByID(spellID)` return static class-level mappings — they do NOT consider which spec is active
- Neither API tells you "is this override currently active for the player's spec"

So `IsKnown` in SpellIndex must resolve this itself:
1. **Base with a PERMANENT override** (via FindSpellOverrideByID) → hidden (e.g., Drain Soul replaces Shadow Bolt)
2. **Base with only a TEMPORARY override** (via GetOverrideSpell) → shown (e.g., Shadow Bolt with Malefic Grasp active)
3. **Override that IS the active one for its base** → shown (it's what the player uses)
4. **Override that is NOT the active one** → hidden (e.g., Hand of Gul'dan when base's active override is something else)
5. **Normal spell** → shown as-is

Test IDs: IMMOLATE=100, WITHER=200, HAND_OF_GULD_DAN=300, HOG_BASE=400, SHADOW_BOLT=686, MALEFIC_GRASP=1261153, DRAIN_SOUL=198590, UNKNOWN_SPELL=999.

## COVERAGE MAP

Approximate overall coverage is **~50%**. Current coverage is concentrated in policy-heavy core modules, loader invariants, and visible UI behavior.

| Coverage | Modules / Areas |
|----------|-----------------|
| **Covered by dedicated specs** | `Init.lua`, `Core/Error.lua`, `Core/Utils.lua`, `Core/Secret.lua`, `Core/Duration.lua`, `Core/DB.lua`, `Core/Data/Entry.lua`, `Core/Data/AuraCache.lua`, `Core/Data/AuraMapping.lua`, `Core/Query/Cooldown.lua`, `Core/Query/SpellIndex.lua`, `Core/Query/SpecFilter.lua`, `Core/Events/`, `Core/API/*.lua`, `Services/Autocomplete.lua`, `Services/Slash/`, `Services/StockCDM.lua`, `Services/Visibility.lua`, `Services/SecretNumberFormatter.lua`, `Profile.lua`, `Config/*.lua` policy surface, `Config/Widgets/Row.lua`, `UI/Container.lua`, `UI/Icons/*.lua`, `UI/ResourceBar/`, `UI/CastBar/`, mock contracts, secret handling, loader/TOC drift |
| **Partial or indirect coverage** | `Core/ApiService.lua` via `query_spec.lua`, `Core/Data/DataStore.lua` via `datastore_spec.lua`, `Services/AuraService.lua` via aura-related specs |
| **No dedicated spec yet** | `Profile/Shared.lua`, `Profile/Validation.lua`, `Profile/Store.lua`, `Profile/Codec.lua`, `Profile/SpecMapping.lua`, `Config/Components.lua`, `Config/Widgets/IconButton.lua`, `Config/Widgets/MultiLineEditBox.lua`, `UI/Font.lua`, `Debug/Debug.lua`, `Localization/enUS.lua` |

## TEST STRATEGY
- **Unit tests** — run `busted tests/`; they execute under Lua 5.1 with mocks only, no WoW client.
- **Integration** — wowless Docker runner lives under `tests/wowless/`, but the dedicated `tests/spec/integration/` Busted suite is still planned and not yet implemented.
- **Mock secrets** — secrets are on by default. Combat-restricted mock APIs (`C_Spell.GetSpellCooldown`, etc.) return `SecretNumber` wrappers for active scalars. Tests must treat every non-out-of-fight path as secret-carrying; production must handle secrets in that path, no fallbacks.
- **TOC drift** — `tests/spec/unit/loader_toc_drift_spec.lua` catches `support/addon_loader.lua` vs `KCDM.toc` mismatches.
- **Tags** — current tag vocabulary includes `#unit`, `#mock`, `#visibility`, `#query`, `#integration`, and `#secret`.

## CONVENTIONS
- Specs usually `require("tests.mocks.init")`, call `mock.setup()` or `mock.reset()`, then load addon code through `tests/support/addon_loader.lua`.
- Keep mock contracts aligned with Retail WoW API shapes; return-count mismatches are test bugs, not conveniences.
- Prefer targeted policy specs over broad end-to-end fixtures unless the behavior crosses module boundaries.
- Update both `addon/KCDM.toc` and `tests/support/addon_loader.lua` when first-party load order changes.

## ANTI-PATTERNS
- Do not add addon files without updating `tests/support/addon_loader.lua` and keeping `loader_toc_drift_spec.lua` green.
- Do not mutate shared mock state across specs without a reset boundary.
- Do not hide secret-value problems by stringifying or comparing mock secrets in assertions.
- Do not assume wowless coverage exists just because the harness files exist; treat it as a planned integration path unless a task explicitly adds/uses it.

## COMMANDS
```bash
busted tests/                                  # Full busted run
busted tests/spec/unit/query_spec.lua          # Single spec
busted -t unit tests/                          # Unit-tagged suite
RUN_WOWLESS=true bash tools/test.sh            # Include wowless path when configured
bash tests/wowless/run-wowless.sh              # Direct wowless Docker runner
```
