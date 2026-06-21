Script directory symlinked outside allowed sandbox. Compressing manually per skill rules.

Here's the compressed version:

---

# CLAUDE.md

Claude Code (claude.ai/code) guidance for this repo.

## What is KCDM?

KCDM = WoW Retail 12.x cooldown tracker addon. Lua 5.1 + Ace3. Replaces stock cooldown manager with configurable icon groups, resource bars, cast bars.

## Mandatory Reading

Before code work, read **AGENTS.md** — hard constraints, architecture, patterns, anti-patterns. Tests: also **tests/AGENTS.md**. API returns: **docs/SECRET_VALUES_GUIDE.md**.

## Commands

```bash
just test              # Full pipeline: TOC check → luacheck → secret-safety → busted
just unit              # Busted unit tests only
just lint              # Luacheck only
just libs              # Download vendored libs (required after clone)
just sync              # One-shot sync to WoW AddOns/KCDM-Dev/
just sync-watch        # Auto-sync on file changes
just package           # Build release zip

busted tests/spec/unit/entry_spec.lua          # Run a single spec file
busted -t unit tests/                          # Run tagged tests
```

## Code Comments Policy

Only comments explaining **why**, not what. No branch/commit/milestone refs (`M009`, `M009.2`), no "legacy"/"was previously"/"removed because" notes, no verbose justification blocks citing other addons. If comment goes stale after next refactor, skip it. One-line inline comments.

## Architecture Overview

**No `require()`** — files share state via `KCDM` global. Load order from `KCDM.toc` (source of truth). Later files ref earlier modules directly. `tests/support/addon_loader.lua` mirrors order (validated by `loader_toc_drift_spec.lua`).

**Module pattern**: `local X = KCDM.X or {}; KCDM.X = X` or `KCDM.Module("X")`.

**Data flow**: WoW events → `Core/Events/Handlers/*.lua` (route) → `AuraCache` + `DataStore` → `Entry` model (cache-backed) → `UI.Refresh()` (dirty-checked icon pool).

**Key subsystems**:
- `Core/Data/Entry.lua` — Entry model. Aura state from AuraCache (no local slots).
- `Core/Data/AuraCache.lua` — **Per-unit-token aura cache**. Single source of truth for aura state. Nameplate-aware.
- `Core/Data/DataStore.lua` — Runtime cache, `typeIndex` + `spellIdIndex` for O(1) lookups
- `Core/Data/AuraMapping.lua` — Cast→aura correlation. Persisted in AceDB global, seeded from `MagicValues.KNOWN_AURA_MAPPINGS`, discovered at runtime via pending casts. Token-only: no GUID capture (`UnitGUID` secret in raid combat).
- `Core/Events/Handlers.lua` — Event dispatch. Bucket events (0.05s aggregation) vs direct.
- `Core/Events/Handlers/AuraEvent.lua` — Thin cache dispatcher → AuraCache. `OnTargetChanged` resolves via `GetNamePlateForUnit` + `UnitIsUnit`. `OnSpellCastSent` sets pendingIntent.
- `Core/ApiService.lua` — All WoW API calls, pcall-wrapped
- `UI/Icons/Pool.lua` — Frame pooling, dirty-check via `getEntryStateKey()`. DurationObject fetched on demand at render.
- `UI/Icons/Cooldown.lua` — Drives Cooldown widget (swipe + countdown) via `SetCooldownFromDurationObject`
- `Init.lua` — Player login init sequence (last in TOC)

### Aura Duration Pipeline

Core challenge: show aura remaining time on spell icons. In 12.0+ combat, aura fields (`spellId`, `isFromPlayerOrPlayerPet`, `duration`, `expirationTime`) **SECRET** on restricted units — even nameplate tokens for player-cast auras when `C_Secrets.ShouldAurasBeSecret()` true. Only `auraInstanceID` readable (`NeverSecret`).

**Architecture: AuraCache as single source of truth**

`AuraCache` (`Core/Data/AuraCache.lua`) maintains per-unit-token cache:

```lua
data[unit] = {
  instances = { [auraInstanceID] = auraRecord },
  bySpell   = { [spellId] = { [auraInstanceID] = true } },
}

auraRecord = { auraInstanceID, spellId (nil if secret), isMine (nil if secret), applications, sourceUnit }
```

DurationObjects **NOT cached** — fetched on demand at render via `Aura.GetDuration(resolvedUnit, instanceID)`. Re-fetch every render (Plater pattern).

**Spell identity inference (hard problem)**

When `spellId` secret, KCDM infers from cast timing:

1. `UNIT_SPELLCAST_SENT(spellID=980)` → `entry.pendingIntent = { spellID=980, expiresAt=now+1.5 }`. (`spellID` from SENT event NOT secret — do NOT gate on `issecretvalue`.)
2. `UNIT_AURA addedAura` on nameplate → `auraInstanceID` readable, `spellId` secret.
3. `inferSpellFromPendingCasts`: if `IsAuraFilteredOutByInstanceID(unit, id, "HARMFUL|PLAYER")` = false (player-cast), AND fresh `pendingIntent` exists → assign `record.spellId = pendingIntent.spellID`.
4. `inferSpellFromCastHistory`: on target swap, use session-wide `castSpellHistory` (from first inference) instead of fresh `pendingIntent`.

**Target → nameplate resolution**

`"target"` token fully restricted for aura APIs. Nameplate tokens work. Resolution:

1. `C_NamePlate.GetNamePlateForUnit("target", true)` — works in 12.0+ (Plater, oUF confirm). Pass `includeForbidden=true`.
2. `C_NamePlate.GetNamePlateForUnit("softenemy", true)` — fallback for tab-target.
3. Iterate `C_NamePlate.GetNamePlates()` + `UnitIsUnit(npUnit, "target")` — Plater pattern. Handle `issecretvalue` on result.
4. Fall back to existing alias.

**Display priority** (`Entry:GetActiveAura` → queries AuraCache):

1. Self-buff: `AuraCache.FindPlayerAura("player"|"pet", spellId)`
2. Target: `AuraCache.FindPlayerAuraOnTarget(spellId)` — resolves via alias
3. Anchor fallback: `AuraCache.FindPlayerAura(entry._anchorUnit, spellId)` — for mouseover/focus macro casts

**Event flow:**

1. `UNIT_SPELLCAST_SENT` → `pendingIntent` set on tracked entries.
2. `UNIT_AURA` → `AuraCache.OnUnitAura(unit, updateInfo)` — cache updated:
   - `addedAuras`: `processAuraData` + `inferSpellFromPendingCasts`
   - `updatedAuraInstanceIDs`: re-fetch or keep (`IsAuraFilteredOutByInstanceID` tiebreaker)
   - `removedAuraInstanceIDs`: delete from cache
   - `isFullUpdate`: `RebuildUnit` (scan via `GetAuraDataByIndex`) + `inferSpellFromCastHistory`
3. `PLAYER_TARGET_CHANGED` → `ResolveUnit` → alias updated → `InferFromCastHistory` → `RequestRefresh`
4. `NAME_PLATE_UNIT_ADDED/REMOVED` → rebuild/invalidate nameplate cache
5. `UI.Refresh` → `Entry:GetCooldown` → `GetActiveAura` (cache query) → `Aura.GetDuration(resolvedUnit, id)` → `SetCooldownFromDurationObject`

### Secret-value contracts (12.0+, raid combat)

Confirmed via Warcraft Wiki + Amadeus dev guide + production addons (BigDebuffs):

| Datum | Status | Notes |
|---|---|---|
| Unit tokens (`"target"`, `"mouseover"`, `"focus"`, `"nameplate1-40"`, etc.) | **Always readable** | String literals, not secret. Primary identity for AuraCache. |
| `auraInstanceID` from `UNIT_AURA addedAura` | **Always readable** | `NeverSecret`. **See persistent-ID gotcha below.** |
| `auraInstanceID` from `C_UnitAuras.GetUnitAuras(...)` AuraData | **Always readable** | Same. |
| `aura.spellId` (player-cast) | **SECRET when `C_Secrets.ShouldAurasBeSecret()` true** | Confirmed by Cell, TMW, WeakAuras. Readable only when aura restrictions inactive. Use cast-timing inference or CDM hooking. |
| `aura.isFromPlayerOrPlayerPet` | **SECRET when aura restrictions active** | Same as spellId. Use `IsAuraFilteredOutByInstanceID` for secret-safe filter membership. |
| `aura.duration`, `aura.expirationTime` | **SECRET in raid combat** | For player-cast debuffs on enemy targets. Never cache as scalars. |
| `aura.applications` | Probably secret in raid | Forward opaquely; check `issecretvalue()` before numeric read. |
| `UnitGUID(unit)` for enemy NPC in combat | **SECRET** | `SecretWhenUnitIdentityRestricted`. `C_Secrets.ShouldUnitIdentityBeSecret(unit)` canonical predicate. Never compare. |
| `UnitName(unit)` for enemy NPC in combat | **SECRET** | Same as GUID. |
| `UNIT_SPELLCAST_SENT.target` parameter | **`ConditionalSecret : UnitId`** | Secret for hostile NPCs. Don't use; rely on spell ID + fresh pendingIntent + unit token from next UNIT_AURA. |
| `UNIT_SPELLCAST_SENT.spellID` parameter | **NOT secret** | Readable for own casts. **Do NOT gate on `issecretvalue`** — may be tainted but real readable number. Tainted ≠ secret for event params. |
| `UNIT_SPELLCAST_SUCCEEDED.spellID` | **NOT secret** | Same. |
| `C_UnitAuras.GetAuraDuration(unit, instanceID)` return | **DurationObject secret-safe** | Native LuaDurationObject from engine. Handles secret expirationTime/duration internally. **Only correct DurationObject source for secret-value aura.** |
| `C_UnitAuras.GetUnitAuraBySpellID("target", spellID)` | **Returns nil in combat** for restricted units | Per Amadeus dev guide — NOT usable for enemy debuff lookup. Use `AuraUtil.ForEachAura` with filter. |
| `C_UnitAuras.GetAuraDataByIndex("target", i, "HARMFUL\|PLAYER")` | **Returns auras but fields SECRET** | Filter at C++ level (controls which auras returned), but field values (`spellId`, `isFromPlayerOrPlayerPet`) secret when restrictions active. `auraInstanceID` always readable. Use `IsAuraFilteredOutByInstanceID` for secret-safe checks. |
| `AuraUtil.ForEachAura(unit, filter, max, callback)` | **Fragile FrameXML wrapper, avoid** | Production addons use `GetAuraDataByIndex` (BigDebuffs) or `GetAuraSlots`+`GetAuraDataBySlot` (TMW). KCDM uses `GetAuraDataByIndex`. |
| `C_UnitAuras.IsAuraFilteredOutByInstanceID(unit, id, filter)` | **Non-secret boolean** | Secret-safe predicate: returns `false` if aura IS present under filter. Used by Plater/TMW/Cell when field reads blocked. |
| `C_Secrets.ShouldAurasBeSecret()` | **Non-secret boolean** | Global gate: aura restrictions active? True during encounters, M+, PvP. |
| `C_Secrets.ShouldSpellAuraBeSecret(spellID)` | **Non-secret boolean** | Per-spell check. |
| `C_NamePlate.GetNamePlateForUnit("target", true)` | **Works in 12.0+** | Returns nameplate frame for target. Pass `includeForbidden=true`. Nil only when no visible nameplate. NOT secret-restricted. |
| `UnitIsUnit(unit1, unit2)` | **May return secret boolean** | When `C_Secrets.ShouldUnitComparisonBeSecret` true. Guard with `issecretvalue`. |
| `Cooldown:SetCooldown(start, duration)` | **Rejects secret values in tainted execution** | Confirmed by BigDebuffs. Don't use for aura/DoT timers. |
| `Cooldown:SetCooldownFromExpirationTime(...)` | **Rejects secret values in tainted execution** | Same. Unusable for aura timers. |
| `Cooldown:SetCooldownFromDurationObject(durObj, clearIfZero)` | **Works for secret-value DurationObjects from `C_UnitAuras.GetAuraDuration`** | Only valid path for secret-value aura timers. **Pass `clearIfZero=false`** to avoid self-clearing on momentary-zero. |
| `OnCooldownDone` script on `Cooldown` widgets | **Fires from C++ when DurationObject reaches zero** | Natural-expiry safety net. No secrets cross back into Lua. |
| `DurationObject` userdata from API | **Live (tracks wallclock)** | Not snapshot. Re-installing shows current remaining. May report `IsZero()` if endTime passed. |
| `C_DurationUtil.CreateDuration() + SetTimeFromEnd(secret, secret, 1)` | **Don't do this** | User-built DurationObject fed secret scalars = unreliable. Always use `C_UnitAuras.GetAuraDuration`. |

### `auraInstanceID` persistent-ID caveat (12.0)

`auraInstanceID` is `NeverSecret` (always readable) but **NOT unique-per-cast** in 12.0. IDs persist across recasts of same spell (Cast Corruption → id 5; recast → still id 5). Different spells get different ids (no cross-spell collision). Blizzard committed to unique-per-cast in future patch. AuraCache handles via `(unit, instanceID)` tuples + re-fetching DurationObjects on demand.

### Why we don't use GUIDs

`UnitGUID(unit)` secret for any unit where `C_Secrets.ShouldUnitIdentityBeSecret(unit)` true. Raid/instance combat: **every enemy NPC**. No workaround — engine-enforced. AuraCache keyed by unit token strings (`"target"`, `"nameplate1"`, etc.), never GUIDs. Target → nameplate resolution uses `GetNamePlateForUnit` + `UnitIsUnit`, not GUID comparison.

**Secret values (WoW 12.0+) — general policy**: Combat API returns = opaque tokens. Never read/compare/concatenate — forward to widgets or guard with `issecretvalue()`. #1 combat crash source. See AGENTS.md for full policy, `docs/SECRET_VALUES_GUIDE.md` for migration playbook.

### Recent 12.0.1 hotfix changes (post-launch — often missing from external research)

Blizzard hotfixes tightened secret-value contract beyond most public docs. **Authoritative — overrides older guidance.**

**Cooldown frame configuration:**

- `Cooldown:SetCooldown`, `SetCooldownFromExpirationTime`, `SetCooldownDuration`, `SetCooldownUNIX` — **all blocked for tainted code with secret values**. Throws / silently fails.
- `Cooldown:SetCooldownFromDurationObject` = **only** way to configure cooldown frame with secret values.
- `ActionButton_ApplyCooldown` no longer routes through secure delegate — passing secrets throws Lua errors. Replace with `SetCooldownFromDurationObject` + `isActive` boolean. (`shouldReplaceNormalCooldown` only on LoC cooldown info struct, not `SpellCooldownInfo`.)

**Action/Spell cooldown APIs — new non-secret fields:**

- `isEnabled` — non-secret
- `maxCharges` — non-secret
- `isActive` — **new**, non-secret bool. True when UI should render cooldown:
  - Regular: `isEnabled and startTime > 0 and duration > 0`
  - Charge: `maxCharges > 1 and currentCharges < maxCharges and startTime > 0 and duration > 0`
  - LoC: `startTime > 0 and duration > 0`
- DurationObject returns **zero-span** when `isActive == false`. Fresh DurationObject for inactive cooldown returns `IsZero() == true` — handle in OnCooldownDone gating.

**Cooldown aura integration (no addon code needed):**

- Action/Spell cooldown APIs auto-reflect cooldown-aura effects on player. Example: PvP trinket (Sigil of Adaptation) passive auto-removes LoC debuff with 1-min ICD — `GetActionCooldown` auto-tracks when Adaptation debuff applied.
- **No addon code needs `C_UnitAuras.GetCooldownAuraBySpellID`** — cooldown APIs handle transparently.

**Loss of Control cooldown APIs — restructured:**

- Old `Get(Spell|Action)LossOfControlCooldown` deprecated; new `GetSpellLossOfControlCooldownInfo` / `GetActionLossOfControlCooldownInfo` return structured tables:
  - `isActive` (non-secret)
  - `modRate` (secret)
  - `shouldReplaceNormalCooldown` (non-secret) — true when LoC expiration later than regular cooldown
- New `C_LossOfControl.GetActiveLossOfControlDuration(unitToken, index)` returns DurationObject.
- New `GetTotemDuration(slot)` returns DurationObject.

**Other tightenings (12.0.1):**

- `format("%.1s", secretwrap("..."))` — `%.Ns` precision with secret strings blocked.
- `UnitCreatureID(unit)` returns **nil** when identity secret.
- `Frame:GetEffectiveAlpha()`, `StatusBar:IsStatusBarDesaturated()`, `Texture:IsDesaturated()` return **nil** if secret aspects assigned. Guard reads.
- `C_TooltipInfo` unit-aura APIs now consistent (assume restricted in combat).
- Macro `/wm` and `/cwm` limited to 3/sec.
- Macros cannot send BNet whispers during encounters.
- These `C_UnitAuras` APIs **blocked in combat**: `AddPrivateAuraAnchor`, `RemovePrivateAuraAnchor`, `SetPrivateWarningTextAnchor`, `AddPrivateAuraAppliedSound`, `RemovePrivateAuraAppliedSound`. Move to load-time or out-of-combat.

**Net effect on KCDM design:**

- Aura duration pipeline = **structurally correct**: only `SetCooldownFromDurationObject`, only fetch DurationObjects via `C_UnitAuras.GetAuraDuration` on demand, never touch blocked APIs. Spell identity inferred from cast timing when aura fields secret.
- `Entry:IsOnCooldown` checks `timing.isActive` first (non-secret), falls back to `startTime` for older API paths.
- No `AddPrivateAuraAnchor`-class calls without out-of-combat gate.

## Project Layout

```
KCDM/
├── addon/                 # WoW addon source (packaged as KCDM/)
│   ├── KCDM.toc           # Load order (source of truth)
│   ├── Core/              # Data models, events, API wrappers
│   ├── UI/                # Icons, resource bar, cast bar
│   ├── Config/            # AceConfig UI panels
│   ├── Services/          # Slash commands, visibility, CDM integration
│   ├── Profile/           # Profile management, import/export
│   └── Libs/              # Vendored (gitignored — run just libs)
├── tests/                 # Busted specs + mocks
├── tools/                 # setup-libs.sh, sync.sh, test.sh, package.sh
├── .pkgmeta               # BigWigsMods packager externals
└── .github/workflows/     # CI, wowless, release
```

## Lib Management

All libs gitignored. `tools/setup-libs.sh` downloads everything. `.pkgmeta` declares externals for release packager. No libs in git.

## Dev Workflow

`just sync` copies `addon/` to `WOW_ADDONS_PATH/KCDM-Dev/` (set in `.env`). Separate addon — enable/disable independently from release KCDM. `just sync-watch` auto-syncs on changes.

**After code changes**: always run `just sync` when done editing addon source files. Tests alone don't deploy — sync pushes changes to the live dev addon folder.

**Releasing**: push `v*` tag. CI pass → BigWigsMods/packager → uploads to GitHub Releases, CurseForge, Wago.

## Testing

Busted with mocks in `tests/mocks/` simulating WoW APIs. Bootstrap (`tests/helper.lua`) loads mocks, specs use `addon_loader.lua` for TOC-order loading.

Secret value testing: secrets on by default. Combat-restricted mock APIs return `SecretNumber` wrappers for active scalars. Production must handle secrets everywhere outside clearly out-of-fight code paths — no fallbacks.

## Adding a New File

1. Create file following module pattern
2. Add to `KCDM.toc` at correct position (respect deps)
3. Add same line to `tests/support/addon_loader.lua`
4. Write unit spec
5. Run `just test`

## WoW API Reference

Vendored annotations at `docs/api/wow-api/Annotations/Core/` — grep before web searching. Run `bash tools/update-wow-api.sh` if empty.

Canonical API contract under 12.0+ secret-value rules: see **"Secret-value contracts"** table + **"Recent 12.0.1 hotfix changes"** above. Those supersede older notes.

**Quick pointers** (details above):

- `SpellCooldownInfo` fields (post-12.0.1): `startTime`, `duration`, `isEnabled`, `modRate`, `activeCategory`, `timeUntilEndOfStartRecovery`, `isOnGCD`, **`isActive`**, **`maxCharges`**. `isActive` and `maxCharges` non-secret per 12.0.1 hotfix.
- `C_UnitAuras.GetAuraDuration(unit, auraInstanceID)` and `C_Spell.GetSpellCooldownDuration(spellID)` return native `LuaDurationObject` — only secret-safe DurationObject sources for auras and spell cooldowns.
- Secret-value timers on Cooldown widgets: **`SetCooldownFromDurationObject` = only path** — `SetCooldown`, `SetCooldownFromExpirationTime`, `SetCooldownDuration`, `SetCooldownUNIX`, `ActionButton_ApplyCooldown` all blocked for tainted code with secrets.
- Vendored annotations may lag live API for hotfix fields. When in doubt: Warcraft Wiki / Amadeus dev guide / live client.