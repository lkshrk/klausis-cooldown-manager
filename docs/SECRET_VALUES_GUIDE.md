# WoW 12.0+ Secret Values — Developer Guide

## Table of Contents

1. [What Are Secret Values?](#1-what-are-secret-values)
2. [When Do Secrets Activate?](#2-when-do-secrets-activate)
3. [Detection: The Available APIs](#3-detection-the-available-apis)
4. [The Golden Rule: Never Read, Always Forward](#4-the-golden-rule-never-read-always-forward)
5. [Pattern Catalog: Do This / Not That](#5-pattern-catalog-do-this--not-that)
6. [Using Secrets to Update the UI](#6-using-secrets-to-update-the-ui)
7. [SavedVariables and Secrets](#7-savedvariables-and-secrets)
8. [Testing Secrets](#8-testing-secrets)
9. [Manual Testing with `/console scrubsecretvalues`](#9-manual-testing-with-console-scrubsecretvalues)
10. [Quick Reference Card](#10-quick-reference-card)
11. [Best Practices (from cross-addon analysis)](#11-best-practices-from-cross-addon-analysis)
12. [Sources](#12-sources)

---

## 1. What Are Secret Values?

Secret Values (**Patch 12.0.0**, War Within) = opaque tokens from certain WoW APIs instead of real values. Addons **display** info, cannot **read** or **decide** on it.

> *"Secret Values are like black boxes, which contain a Lua value of any type (number, string, boolean, etc) inside them. Insecure (tainted) Lua code can receive Secrets from our APIs and pass those Secrets into certain APIs, but it cannot actually see the value that is inside of that box."*
> — Blizzard, [Planned API Changes](https://warcraft.wiki.gg/wiki/Patch_12.0.0/Planned_API_changes)

**Meaning**: Secrets active → `C_Spell.GetSpellCooldown()` may return secret timing fields. `if duration > 0 then` = Lua error. Per March 2026 hotfixes, tainted code must route cooldown widgets through `Cooldown:SetCooldownFromDurationObject()` instead of feeding secret timing fields to `SetCooldown()` or `SetCooldownFromExpirationTime()`.

### Which APIs Return Secrets?

**Treat ALL combat API returns as potentially secret.** Unlisted APIs from `C_` namespaces or unit/aura/combat functions — assume secret returns.

Secrets fire **in combat** for combat-sensitive APIs:

| Category | APIs | Secret Aspect |
|----------|------|---------------|
| **Cooldowns** | `C_Spell.GetSpellCooldown()`, `C_Item.GetItemCooldown()` | `SecretWhenInCombat` — returns struct; `startTime`, `duration`, `modRate` secret; `isActive`, `maxCharges`, `isEnabled`, `isOnGCD` **non-secret** (12.0.1 hotfix) |
| **Auras** | `C_UnitAuras.GetAuraDataByIndex()`, `C_UnitAuras.GetPlayerAuraBySpellID()` | `SecretWhenInCombat` — `auraInstanceID` always readable (`NeverSecret`); `spellId`, `isFromPlayerOrPlayerPet`, `duration`, `expirationTime` secret when `C_Secrets.ShouldAurasBeSecret()` |
| **Charges** | `C_Spell.GetSpellCharges()` | `SecretWhenInCombat` |
| **Unit Identity** | `UnitName(otherPlayer)`, `UnitGUID(otherPlayer)` | `SecretWhenUnitIdentityRestricted` — `C_Secrets.ShouldUnitIdentityBeSecret(unit)` canonical predicate |
| **Health/Power** | `UnitHealth()`, `UnitHealthMax()`, `UnitPower()`, `UnitPowerMax()` | `SecretWhenInCombat` |
| **Spell Info** | `C_Spell.GetSpellInfo()` — returns table; `.name`, `.iconID` fields may be secret | `SecretWhenInCombat` |
| **Item Info** | `C_Item.GetItemInfo()` — name/icon fields | `SecretWhenInCombat` |
| **Cast Info** | `UnitCastingInfo()`, `UnitChannelInfo()` | `SecretWhenInCombat` |

**Note**: `UnitName("player")`/`UnitGUID("player")` usually **not** secret (player knows self). Other units — players, **enemy NPCs, raid bosses, dungeon mobs** — may return secrets in combat. Canonical predicate: `C_Secrets.ShouldUnitIdentityBeSecret(unit)` (12.0). Tag: `SecretWhenUnitIdentityRestricted`. **Raid/instance combat: assume every enemy NPC has secret identity.** Addons can't use GUIDs for cast target aura attribution — use unit tokens (`"target"`, `"mouseover"`, `"focus"`, `"nameplate1-40"`). Section 11 covers token-routing.

### `auraInstanceID` — readable, but NOT unique-per-cast in current 12.0

`auraInstanceID` tagged `NeverSecret`, one of few readable aura fields. **Not unique per cast** in current 12.0 (April 2026):

- Different spells → different instanceIDs (no cross-spell collision).
- Same spell, multiple casts → **same** instanceID. Cast Corruption → id 5. Recast → still id 5. Id identifies spell-on-unit binding, not cast instance.
- Blizzard committed to per-cast unique instanceIDs later — **not yet**.

**Implications:**
- ID dedup of auras fragile within single spell lifecycle.
- `OnCooldownDone` callbacks clearing by `id == X` wrongly clear fresh recasts (id unchanged).
- **Use DurationObject userdata identity for "same aura I installed" checks.** Engine returns new DurationObject per `GetAuraDuration` call → userdata refs reliably distinct across recasts.

### `UNIT_SPELLCAST_SENT.target` is `ConditionalSecret`

`target` param of `UNIT_SPELLCAST_SENT(unitTarget, target, castGUID, spellID)` tagged `string ConditionalSecret : UnitId`. Enemy NPC combat casts → secret string. **Don't use for cast attribution.** `spellID`/`castGUID` non-secret, safe.

### `C_UnitAuras.GetUnitAuraBySpellID` returns `nil` during combat for restricted units

API silently returns `nil` (not secret, not error — just `nil`) for spells whose aura would be secret. **Unusable** for enemy debuff tracking in combat. Replacement: `GetAuraDataByIndex` loop with filter string:

```lua
-- WRONG: returns nil in combat for enemy debuffs
local aura = C_UnitAuras.GetUnitAuraBySpellID("target", spellID)

-- RIGHT: iterate via GetAuraDataByIndex — filter processed at C++ level
local i = 1
while true do
    local aura = C_UnitAuras.GetAuraDataByIndex(unit, i, "HARMFUL|PLAYER")
    if not aura then break end
    -- aura.auraInstanceID always readable, aura.spellId may be secret
    i = i + 1
end
```

**Avoid `AuraUtil.ForEachAura`** — fragile FrameXML wrapper. Production addons (BigDebuffs, Plater, KCDM) use `GetAuraDataByIndex` directly or `GetAuraSlots`+`GetAuraDataBySlot` (TMW).

Filter strings `"HARMFUL|PLAYER"`, `"HELPFUL|PLAYER"`, `"PLAYER"`, etc. processed at C++ level (controls which auras are returned). However, field values (`spellId`, `isFromPlayerOrPlayerPet`) remain secret when aura restrictions are active. `auraInstanceID` is always readable.

### `C_UnitAuras.IsAuraFilteredOutByInstanceID` — secret-safe filter membership

`C_UnitAuras.IsAuraFilteredOutByInstanceID(unit, auraInstanceID, filter)` returns a **non-secret boolean**. This is the secret-safe predicate for checking whether an aura belongs to a given filter set:

- Returns `false` if the aura **IS present** under that filter on that unit
- Returns `true` if the aura is filtered out (not present under that filter)

Use this when `spellId` and `isFromPlayerOrPlayerPet` are secret but you need to confirm filter membership:

```lua
-- Check if aura belongs to "HARMFUL|PLAYER" filter (player-cast debuff)
local isFilteredOut = C_UnitAuras.IsAuraFilteredOutByInstanceID(unit, auraInstanceID, "HARMFUL|PLAYER")
if isFilteredOut == false then
    -- Aura IS present under HARMFUL|PLAYER — it's a player-cast debuff
end
```

**Used by**: Plater, TMW, Cell, KCDM for filter membership checks when field reads are blocked by secrets.

### SavedVariables

`SavedVariables` entries can be marked secret. Table entry persisted while secret → reading it back may yield secret.

---

## 2. When Do Secrets Activate?

Activation = **context** + **API-specific rules**:

1. **In combat** — main trigger for cooldown/aura/health/power secrets
2. **`/console scrubsecretvalues 1`** — forces ALL values secret for testing (see [Section 9](#9-manual-testing-with-console-scrubsecretvalues))
3. **Certain PvP zones** — extra restrictions
4. **`NeverSecret` fields** — explicit never-secret returns (e.g., `C_Spell.GetSpellCooldown().isOnGCD`)

**Query** domain secret status via `C_Secrets` predicates:

```lua
-- Check before doing any work
if C_Secrets.ShouldCooldownsBeSecret() then
    -- Cooldown values from APIs will be secret
    -- Plan your code path accordingly
end
```

---

## 3. Detection: The Available APIs

### 3.1 Global Lua Functions

#### `issecretvalue(value)` → `boolean`

Returns `true` if secret. **Primary tool.**

```lua
local info = C_Spell.GetSpellInfo(spellID)
local name = info and info.name
if issecretvalue(name) then
    -- Cannot read this value — use fallback or pass-through
end
```

#### `issecrettable(table)` → `boolean`

Returns `true` if table contains secrets or access yields secrets.

```lua
local auraData = C_UnitAuras.GetAuraDataByIndex(unit, index)
if issecrettable(auraData) then
    -- The entire table (or fields within it) are secret
    -- Don't iterate or access fields without issecretvalue checks
end
```

#### `canaccessvalue(value)` → `boolean`

Returns `true` if current secure context **can** access value. Use in secure hooks, `OnAttributeChanged` handlers.

```lua
-- Blizzard's own pattern from ChatFrameFilters:
local function ApplyFilter(event, decoratedPlayerName, ...)
    if canaccessvalue(decoratedPlayerName) then
        return callback(event, decoratedPlayerName, ...)
    else
        return decoratedPlayerName  -- Pass through unchanged
    end
end
```

#### `hasanysecretvalues(...)` → `boolean`

Returns `true` if **any** arg is secret.

```lua
-- Bulk-check multiple fields from a structured API return
local info = C_Spell.GetSpellInfo(spellID)
if info and hasanysecretvalues(info.name, info.iconID, info.castTime) then
    -- At least one is secret — handle conservatively
end
```

### 3.2 C_Secrets Query Predicates

**Proactively** check domain secret status before API calls:

| Function | Returns |
|----------|---------|
| `C_Secrets.ShouldAurasBeSecret()` | Are aura queries producing secrets? |
| `C_Secrets.ShouldCooldownsBeSecret()` | Are cooldown queries producing secrets? |
| `C_Secrets.ShouldUnitIdentityBeSecret(unit)` | Are name/GUID producing secrets for this unit? |
| `C_Secrets.ShouldUnitHealthMaxBeSecret(unit)` | Is max health producing secrets? |
| `C_Secrets.ShouldUnitPowerBeSecret(unit, powerType)` | Is power producing secrets? |
| `C_Secrets.ShouldSpellAuraBeSecret(spellId)` | Is a specific spell's aura data secret? |

```lua
-- Proactively check before expensive aura processing
if C_Secrets.ShouldSpellAuraBeSecret(spellId) then
    -- Skip validation — just pass through to widget
end
```

### 3.3 Widget-Level Methods

| Method | Purpose |
|--------|---------|
| `frame:HasSecretValues()` → `boolean` | Does this frame contain secret-derived data? |
| `frame:IsAnchoringSecret()` → `boolean` | Are this frame's anchors locked by secrets? |
| `frame:SetToDefaults()` | Reset frame to clear secret state |

### 3.4 type() Behavior

**Important**: `type(secretValue)` returns **underlying** Lua type (`"number"`, `"string"`, etc.) — NOT `"secret"`. Secret number → `type() == "number"`, secret string → `type() == "string"`. Type checks alone **insufficient** for secret detection.

```lua
-- WRONG: type check passes for secrets too
if type(value) == "number" then
    local ratio = value / max  -- ERROR if value is a secret number
end

-- RIGHT: always check issecretvalue when you need to compare/compute
if type(value) == "number" and not issecretvalue(value) then
    local ratio = value / max  -- Safe
end
```

---

## 4. The Golden Rule: Never Read, Always Forward

Core principle:

| Operation | Allowed? | Notes |
|-----------|----------|-------|
| **Assignment** (`local x = secretValue`) | Yes | Store the token |
| **Identity comparison** (`x ~= cachedToken`) | Yes | Detect change without reading value |
| **Pass to widget API** (`fs:SetText(secretValue)`) | Yes | Widget displays the real value |
| **String concatenation** (`secret .. "text"`) | **NO** | Lua error |
| **`tostring()`** | **NO** | Lua error |
| **Arithmetic** (`secret + 1`, `secret / max`) | **NO** | Lua error |
| **Value comparison** (`secret > 0`, `secret == "Bob"`) | **NO** | Lua error |
| **Table key** (`t[secret] = ...`) | **NO** | Lua error |
| **String methods** (`secret:lower()`, `secret:sub(1,3)`) | **NO** | Lua error |
| **`string.format` precision** (`format("%.1s", secret)`) | **NO** | Blocked since 12.0.1 — `%.Ns` precision specifiers with secret string inputs error instead of truncating |

---

## 5. Pattern Catalog: Do This / Not That

### Pattern 1: String Concatenation

```lua
-- WRONG: Concatenation with potentially-secret API return
local info = C_Spell.GetSpellInfo(spellID)
local name = info and info.name
local label = "Spell: " .. name  -- CRASH if name is secret

-- RIGHT: Guard with issecretvalue, provide fallback
local info = C_Spell.GetSpellInfo(spellID)
local name = info and info.name
if issecretvalue(name) then
    name = "Spell #" .. spellID  -- Safe fallback
end
local label = "Spell: " .. name
```

**Safe string checker** — reuse helper wherever spell/item names consumed:

```lua
local function isPublicNonEmptyString(value)
    if type(value) ~= "string" then
        return false
    end
    if issecretvalue(value) then
        return false
    end
    return value ~= ""
end
```

### Pattern 2: Numeric Comparison

```lua
-- WRONG: Direct comparison with potentially-secret number
local duration = cooldownData.duration
if duration > 0 then  -- CRASH if duration is secret
    showCooldown()
end

-- RIGHT: Use the API's public boolean when one exists
local isActive = cooldownData.isActive
if isActive == true then
    showCooldown()
end

-- If no public boolean exists, guard before comparison
local duration = cooldownData.duration
if type(duration) == "number" and not issecretvalue(duration) and duration > 0 then
    showSomethingTimeBased()
end
```

**Common pattern — skip validation when secret**:

```lua
-- Can't validate a secret — accept it blindly or skip
if issecretvalue(spellID) then
    return  -- Skip — can't validate
end
if spellID <= 0 then
    return  -- Normal validation
end
```

**Accept secret OR normal check**:

```lua
-- Accept if secret (can't validate) OR if passes normal check
if type(id) == "number" and (issecretvalue(id) or id > 0) then
    -- Process
end
```

### Pattern 3: Arithmetic / Derived Values

```lua
-- WRONG: Deriving a value from potentially-secret API returns
local health = UnitHealth(unit)
local maxHealth = UnitHealthMax(unit)
local percent = health / maxHealth  -- CRASH if either is secret
statusBar:SetValue(percent)

-- RIGHT: Pass both values to the widget — let it do the math
local health = UnitHealth(unit)       -- May be secret
local maxHealth = UnitHealthMax(unit) -- May be secret
statusBar:SetMinMaxValues(0, maxHealth)  -- Widget handles secret
statusBar:SetValue(health)               -- Widget handles secret
```

### Pattern 4: Table Key Usage

```lua
-- WRONG: Using API return as table key
local info = C_Spell.GetSpellInfo(spellID)
local spellName = info and info.name
spellCache[spellName] = spellID  -- CRASH if spellName is secret

-- RIGHT: Use the non-secret ID as key, or guard the name
local info = C_Spell.GetSpellInfo(spellID)
local spellName = info and info.name
if spellName and not issecretvalue(spellName) then
    nameCache[spellName] = spellID
end
spellCache[spellID] = true  -- spellID as key is fine if not secret
```

### Pattern 5: Conditional Logic Based on Value

```lua
-- WRONG: Making decisions based on a potentially-secret value
local charges = chargesData.currentCharges
if charges == 0 then     -- CRASH if charges is secret
    hideIcon()
end

-- PREFERRED: guard first with issecretvalue, then compare normally
local charges = chargesData.currentCharges
if issecretvalue(charges) then
    return charges  -- pass through to widget — can't make decisions
end
if charges == 0 then
    hideIcon()
end

-- FALLBACK: pcall when you truly can't guard first (e.g. multi-value expressions)
local charges = chargesData.currentCharges
local okZero, isZero = pcall(function() return charges == 0 end)
if okZero and isZero then
    hideIcon()
end
```

**Guard-first helpers** — for entry objects holding potentially-secret values needing comparison:

```lua
function GetChargesText(charges)
    if type(charges) ~= "number" then return nil end
    if issecretvalue(charges) then return charges end  -- pass through to widget
    if charges == 0 then return nil end
    return charges
end

function IsZeroCharges(charges)
    if charges == nil then return false end
    if issecretvalue(charges) then return false end  -- can't determine — conservative
    return charges == 0
end
```

### Pattern 6: Time Formatting

```lua
-- WRONG: Formatting a potentially-secret duration
local d = cooldownData.duration
if d >= 60 then
    return string.format("%.0fm", d / 60)  -- CRASH if d is secret
end

-- RIGHT: Use the Cooldown widget's built-in countdown via a duration object
-- No Lua-side formatting needed — the widget displays the correct time
-- even when the underlying timing values are secret.
-- See Section 6.1 for the full BCM pattern.
```

### Pattern 7: API Boundary Wrapping

```lua
-- WRONG: Exposing raw API returns without protection
function GetCooldownData(spellID)
    local data = C_Spell.GetSpellCooldown(spellID)
    return data.startTime, data.duration  -- Caller gets secrets, no error boundary
end

-- RIGHT: Wrap in pcall at the boundary, return structured result
function GetCooldownData(spellID)
    local ok, data = pcall(C_Spell.GetSpellCooldown, spellID)
    if not ok or type(data) ~= "table" then
        return { ok = false }
    end
    return {
        ok = true,
        startTime = data.startTime,   -- May be secret — that's OK
        duration = data.duration,     -- May be secret — that's OK
        modRate = data.modRate,
        isOnGCD = data.isOnGCD,       -- NeverSecret
    }
end
```

---

## 6. Using Secrets to Update the UI

Key concept: **display secrets without reading them**. Secret token = opaque handle WoW's C++ internals understand, Lua cannot.

### Cooldown Widget APIs — Blocked vs. Allowed (12.0.1 Hotfix)

Post-12.0.1 hotfix: tainted code **cannot** pass secret timing fields to legacy Cooldown APIs. These are all **BLOCKED** for tainted code with secret values:

| API | Status |
|-----|--------|
| `Cooldown:SetCooldown(start, duration)` | **BLOCKED** — silently fails or throws |
| `Cooldown:SetCooldownFromExpirationTime(...)` | **BLOCKED** |
| `Cooldown:SetCooldownDuration(...)` | **BLOCKED** |
| `Cooldown:SetCooldownUNIX(...)` | **BLOCKED** |
| `ActionButton_ApplyCooldown(...)` | **BLOCKED** — throws Lua error (no longer routes through secure delegate) |

The **only valid path** for secret-value cooldown timers:

| API | Status |
|-----|--------|
| `Cooldown:SetCooldownFromDurationObject(durObj, clearIfZero)` | **WORKS** — accepts secret-value DurationObjects from `C_UnitAuras.GetAuraDuration` and `C_Spell.GetSpellCooldownDuration` |

### 6.1 The BCM (Best Current Method) Pattern

Skip Lua computation, **forward values into secret-safe widget APIs**. Widget system runs privileged — can "open the box."

```lua
function UpdateCooldownIcon(iconData, result)
    local cooldown = iconData.cooldown
    local durationObject = result.durationObject

    -- Check non-secret isActive (12.0.1) before installing DurationObject
    if result.isActive and durationObject then
        if type(cooldown) == "table"
            and type(cooldown.SetCooldownFromDurationObject) == "function" then
            pcall(cooldown.SetCooldownFromDurationObject, cooldown, durationObject, false)
        end
    end
end
```

**Important**: `isActive` is a **non-secret** boolean added in the 12.0.1 hotfix. Use it as the cooldown-render decider instead of inferring active state from secret `startTime > 0 and duration > 0`. When `isActive == false`, the API returns a zero-span DurationObject (`IsZero() == true`).

### 6.2 Widget APIs That Accept Secrets

These methods tagged `AllowedWhenTainted` — still accept secrets. Cooldown widgets now have one supported secret-safe config path:

| Widget | Method | Secret Aspect |
|--------|--------|---------------|
| `Cooldown` | `SetCooldownFromDurationObject(duration, clearIfZero)` | Supported secret-safe cooldown widget path after March 2026 |
| `StatusBar` | `SetValue(value)` | Displays secret numbers correctly |
| `StatusBar` | `SetMinMaxValues(min, max)` | Handles secret numbers |
| `FontString` | `SetText(text)` | `SecretAspect.Text` — displays secret strings |
| `Texture` | `SetTexture(textureFileID)` | Displays secret icon fileIDs |
| `FontString` | `SetTextColor(r, g, b, a)` | Color operations work normally |
| `Frame` | `SetAlpha(alpha)` | Alpha operations work normally |
| `Frame` | `Show()` / `Hide()` | Visibility control always works |

### 6.3 Aura Cooldowns: Always Use `C_UnitAuras.GetAuraDuration`

Aura cooldowns (DoTs, HoTs, buff windows): get DurationObject directly from API. **Never** build yourself from secret `expirationTime`/`duration` scalars — engine handles this internally.

```lua
-- In your UNIT_AURA addedAura handler:
local durationObject = C_UnitAuras.GetAuraDuration(unit, aura.auraInstanceID)
if type(cooldown.SetCooldownFromDurationObject) == "function" then
    pcall(cooldown.SetCooldownFromDurationObject, cooldown, durationObject, false)
end
```

**Why not `C_DurationUtil.CreateDuration() + SetTimeFromEnd(secret, secret, ...)`?**

Feeding raw secret scalars (`aura.expirationTime`, `aura.duration` from UNIT_AURA payload) into user-built DurationObject → unreliable object, may report `IsZero() == true` immediately, cooldown widget renders nothing. Engine-built `C_UnitAuras.GetAuraDuration` returns DurationObject with proper secret-value plumbing — ticks correctly even when underlying values secret.

**Only** correct path for secret-value DoT timers. Confirmed in production: BigDebuffs, oUF, ElvUI, Amadeus dev guide.

**Pass `clearIfZero=false`** to `SetCooldownFromDurationObject`. Default `true` → widget self-clears on momentarily-zero state, which happens on first frame after install with secret-value DurationObject. `false` → widget renders through transient state.

### 6.4 Change Detection via DurationObject Identity

For change detection, compare **DurationObject userdata refs** against what you last installed. Engine returns a fresh DurationObject per API call, so refs are reliably distinct across recasts.

```lua
function UpdateCooldown(spellID)
    local data = C_Spell.GetSpellCooldown(spellID)
    if not data.isActive then return end

    -- Compare the userdata ref against what you last installed.
    if data.durationObject ~= cooldown._kcdmInstalledDurationObject then
        cooldown:SetCooldownFromDurationObject(data.durationObject, false)
        cooldown._kcdmInstalledDurationObject = data.durationObject
    end
end
```

**Do not compare secret scalar tokens for change detection.** Identity comparison of secret scalars (e.g. `secret_number_a == secret_number_b`) is **not a documented contract**. Only DurationObject userdata identity is reliable. See BP5 for the full pattern.

### 6.5 Displaying Charge Counts

```lua
-- If you need to show a charge number that might be secret:
local charges = chargesData.currentCharges

if issecretvalue(charges) then
    -- Option A: Pass directly to widget — WoW renders the real number
    chargeFontString:SetText(charges)

    -- Option B: Use pcall to detect if it's zero, otherwise pass through
    local okZero, isZero = pcall(function() return charges == 0 end)
    if okZero and isZero then
        chargeFontString:SetText("")  -- Hide when zero
    else
        chargeFontString:SetText(charges)  -- Pass secret token
    end
end
```

### 6.6 Status Bars (Health, Power, Cast Progress)

```lua
function UpdateHealthBar(frame, unit)
    local current = UnitHealth(unit)    -- May be secret
    local maximum = UnitHealthMax(unit)  -- May be secret

    -- These widget calls accept secret values — the bar renders correctly
    frame:SetMinMaxValues(0, maximum)
    frame:SetValue(current)

    -- Color and text styling work normally (non-secret operations)
    frame:SetStatusBarColor(0, 1, 0)
end
```

### 6.7 The Secret Anchor Propagation Problem

Widget receiving secret values = "marked as secret." Can propagate to child frames, **lock anchor positions**:

```lua
-- Detect and reset secret-anchored frames
if iconFrame.IsAnchoringSecret and iconFrame:IsAnchoringSecret() then
    iconFrame:SetToDefaults()     -- Clear secret state
    iconBd:SetToDefaults()
    -- Re-apply normal positioning after reset
    reApplyIcon = true
end
```

Errors like *"attempt to perform action on forbidden Frame"* or stuck frames → check secret anchor propagation.

### 6.8 What Happens When You SetText with a Secret

Call `FontString:SetText(secretValue)`:
1. WoW accepts the secret token
2. FontString **marked as containing secret data**
3. `FontString:GetText()` returns **secret** (unreadable)
4. Displayed text shows **actual value** to user
5. Visual rendering correct — only Lua code restricted

---

## 7. SavedVariables and Secrets

### Never Save Secrets

Secrets can't persist meaningfully. Don't write secrets to SavedVariables:

```lua
function SaveSpellData(spellID, spellName, icon)
    if issecretvalue(spellName) or issecretvalue(icon) then
        return  -- Don't persist secret data
    end
    profile.spellIndex[spellID] = { name = spellName, icon = icon }
end
```

### Scrubbing SavedVariables

WoW provides `scrubsecretvalues()` to nil-out secrets. For cleaning corrupted SavedVariables:

```lua
local cleanName, cleanIcon = scrubsecretvalues(savedName, savedIcon)
```

### Reading SavedVariables That May Contain Secrets

Reading back table saved while secret:

```lua
local entry = profile.spellIndex[spellID]
if entry then
    local name = entry.name
    -- Guard before using
    if issecretvalue(name) then
        name = "Spell #" .. spellID
    end
end
```

---

## 8. Testing Secrets

### Writing Secret-Safe Tests

Mock secret behavior when testing secret-handling code. Mock secret should:

- Throw on ordering comparisons (`>`, `<`, `>=`, `<=`)
- Throw on arithmetic (`+`, `-`, `*`, `/`, etc.)
- Throw on string concatenation (`..`)
- Allow identity comparison (`==`, `~=`) — same secret equals itself, different secrets unequal
- Allow `tostring()` for debug output

```lua
describe("cooldown entry with secrets", function()
    it("handles secret charges via pass-through", function()
        local secretCharges = MockSecretNumber(3)
        local text = GetChargesText(secretCharges)
        assert.is_truthy(text)  -- Returns secret for widget pass-through
    end)

    it("wraps secret comparison in pcall safely", function()
        local secretCharges = MockSecretNumber(0)
        local result = IsZeroCharges(secretCharges)
        assert.is_true(result)  -- pcall catches the comparison, returns result
    end)
end)
```

### Automated Verification

Static analysis script can scan unsafe patterns (raw arithmetic on API returns, unguarded concat, etc.). Wire into CI.

---

## 9. Manual Testing with `/console scrubsecretvalues`

**Fastest way to verify addon handles secrets correctly.**

### How to Test

1. Log in with addon loaded
2. Open chat console, type:

```
/console scrubsecretvalues 1
```

3. Forces **all** API returns secret — as if in combat
4. Use addon normally: open config, add spells, check cooldowns
5. **Addon must not throw errors**

### What to Watch For

| Symptom | Likely Cause |
|---------|-------------|
| Error popup on login | String concatenation with `UnitName()` in profile init |
| Config panel shows errors | Spell/item names concatenated in labels |
| Cooldown icons blank | Still using `SetCooldown()` / `SetCooldownFromExpirationTime()` with secret values |
| Tooltip errors | Name/text concatenation in tooltip formatting |
| Slash command errors | `print()` with API values |

### Disable When Done

```
/console scrubsecretvalues 0
```

Or reload: `/reload`

---

## 10. Quick Reference Card

### Decision Tree: "I got a value from a WoW API. What do I do?"

```
Is it secret? (issecretvalue(v))
├── YES → Can I pass it directly to a widget?
│   ├── YES → Pass it, but use the right widget API. (`FontString:SetText`, `Cooldown:SetCooldownFromDurationObject`, etc.)
│   └── NO  → Need to read the value?
│       ├── YES → pcall() the read, return fallback on error
│       └── NO  → Store token for identity comparison, skip processing
└── NO  → Use it normally. No restrictions.
```

### The 5 Patterns You'll Use 99% of the Time

| # | Pattern | When | Code |
|---|---------|------|------|
| 1 | **Forward to widget** | Displaying any API value | `widget:SetText(apiValue)` |
| 2 | **Guard before concat** | Building strings from API returns | `if not issecretvalue(name) then str = name .. "suffix" end` |
| 3 | **pcall comparison** | Must compare a potentially-secret number | `local ok, r = pcall(function() return x > 0 end)` |
| 4 | **Presence-check** | Just need to know if value exists | `if v ~= nil then` — works with secrets too |
| 5 | **Guard before save** | Writing to SavedVariables | `if not issecretvalue(v) then db[key] = v end` |

### Common Error Messages

| Error | Cause | Fix |
|-------|-------|-----|
| `attempt to compare a secret number value` | `secret > 0`, `secret == x` | pcall or issecretvalue guard |
| `attempt to perform arithmetic on a secret number value` | `secret + 1`, `secret / max` | Forward to widget instead |
| `attempt to concatenate a secret value` | `secret .. "text"` | issecretvalue guard + fallback |
| `attempt to call a secret value` | `secret()` | Don't call secrets as functions |
| `attempt to index a secret value` | `secret.field` | Don't access fields on secrets |

---

## 11. Best Practices (from cross-addon analysis)

Distilled from mature addons (ElvUI, Cell, BigWigs, DBM) and Blizzard FrameXML production secret handling.

### BP1. Call `issecretvalue()` directly

Addon targets 12.x only → `issecretvalue` always exists. Call direct, no existence guards:

```lua
return _G.issecretvalue(v)
```

**Used by**: All mature 12.x addons. Pre-12.0 compat guards belong in multi-version addons, not 12.x-only.

### BP2. Guard-then-process, not process-then-recover

Check secrets **before** ops, not after catching errors. Clearer intent, avoids error handling for normal flow:

```lua
-- GOOD: explicit guard — intent is clear
if issecretvalue(charges) then return charges end  -- pass through to widget
if charges == 0 then return nil end

-- AVOID: pcall-as-control-flow — obscures intent
local ok, isZero = pcall(function() return charges == 0 end)
if not ok or isZero then return nil end
```

**When pcall IS appropriate**: around API boundary calls (`C_Spell.GetSpellCooldown`, etc.) and widget calls that may error unrelated to secrets. pcall-every-comparison = code smell — prefer `issecretvalue` guards.

**Used by**: Cell, ElvUI — both use `issecretvalue()` guards primary; pcall only for API boundaries.

### BP3. Use `issecretvalue()` before comparison, not `type()` checks

`type(secretNumber)` returns `"number"` → type checks pass for secrets. Always use `issecretvalue()` to disambiguate:

```lua
-- WRONG: passes for secret numbers too
if type(charges) == "number" and charges > 0 then

-- RIGHT: explicitly check for secret
if type(charges) == "number" and not issecretvalue(charges) and charges > 0 then

-- RIGHT: accept secret OR positive (dual path)
if type(charges) == "number" and (issecretvalue(charges) or charges > 0) then
```

### BP4. Prefer public `isActive` and duration objects for cooldowns

Post-12.0.1 hotfix cooldowns: don't forward secret timing fields to `SetCooldown()`-style APIs (blocked for tainted code with secrets). Use public `isActive` flag + duration-object APIs:

```lua
-- WRONG: blocked post-12.0.1 for tainted code with secret values
if startTime ~= nil and duration ~= nil then
    cooldown:SetCooldown(startTime, duration, modRate)
end

-- RIGHT: duration object + public isActive
if result.isActive and type(result.durationObject) == "table" then
    cooldown:SetCooldownFromDurationObject(result.durationObject, false)
end
```

Aura cooldowns: **always** use `C_UnitAuras.GetAuraDuration(unit, instanceID)` for DurationObject — see Section 6.3. Don't build DurationObjects from secret aura scalars.

### BP5. Use DurationObject userdata identity for "still the same install" checks

Checking whether held DurationObject still matches widget install (e.g. inside `OnCooldownDone` callback clearing local state), compare userdata refs directly:

```lua
-- Track the DurationObject you installed:
cooldown:SetCooldownFromDurationObject(durObj, false)
self._installedDurationObject = durObj

-- Later, in a callback:
local function onCooldownDone(self)
    if entry.slot.durationObject == self._installedDurationObject then
        -- This is the same install — safe to clear
    end
end
```

Engine returns fresh DurationObject per `C_UnitAuras.GetAuraDuration`/`C_Spell.GetSpellCooldownDuration` call → refs reliably distinct across recasts. Canonical pattern for `auraInstanceID` persistence problem (Section 1) — object identity, not id equality.

**Caveat other secret tokens:** secret scalar identity (comparing two secret numbers via `==`) **not** documented contract. Don't rely on identity comparison for secret numbers/strings/non-userdata values. Userdata identity claim applies only to engine-returned DurationObjects.

### BP6. Use `C_Secrets.Should*` predicates for proactive decisions

Decisions needed BEFORE API call (e.g., code path selection) → use `C_Secrets` predicates:

```lua
-- Use when you need to branch BEFORE making expensive API calls
if C_Secrets.ShouldSpellAuraBeSecret(spellId) then
    -- Skip validation, use simplified path
end
```

More efficient than API-call-then-secret-check. Unnecessary for simple guard-before-use patterns where value already in hand.

**Used by**: Cell (heavy aura processing use), ElvUI (`ShouldUnitIdentityBeSecret` via pcall).

### BP7. Detect and reset secret-anchored frames

Widget receiving secrets = "marked as secret" → can propagate to child frames, lock anchor positions:

```lua
if iconFrame.IsAnchoringSecret and iconFrame:IsAnchoringSecret() then
    iconFrame:SetToDefaults()
    -- Re-apply normal positioning after reset
end
```

Essential for addons dynamically positioning icons/bars during combat.

**Used by**: BigWigs (bar icon styling), Blizzard layout code.

### BP8. Guard table key access with secret values

Secrets can't be table keys. Always guard API returns before key use:

```lua
-- WRONG: crashes if spellName is secret
cache[spellName] = spellID

-- RIGHT: guard before key access
if not issecretvalue(spellName) then
    cache[spellName] = spellID
end
-- Use non-secret IDs as keys when possible
cache[spellID] = true
```

**Used by**: Cell (debuff order lookups, indicator checks).

### BP9. Guard string concatenation with secret-safe helpers

Reuse helper wherever API spell/item names consumed:

```lua
local function isPublicNonEmptyString(value)
    if type(value) ~= "string" then return false end
    if issecretvalue(value) then return false end
    return value ~= ""
end
```

Consolidates three-check pattern (type, secret, empty) into single call.

### BP10. Wrap C_Secrets predicates in pcall in restricted contexts

`C_Secrets.Should*` may error in restricted secure contexts. Wrap in pcall for event handlers firing during combat lockdown:

```lua
local ok, isSecret = pcall(C_Secrets.ShouldUnitIdentityBeSecret, unit)
if ok and isSecret then
    -- Skip identity-dependent logic
end
```

**Used by**: ElvUI/oUF — wraps `ShouldUnitIdentityBeSecret` in pcall.

---

## 12. Sources

### Official Documentation
- [Blizzard Blog: Addon API Changes in 12.0](https://worldofwarcraft.blizzard.com/en-us/news/24246290)
- [Warcraft Wiki: Patch 12.0.0 Planned API Changes](https://warcraft.wiki.gg/wiki/Patch_12.0.0/Planned_API_changes)
- [Warcraft Wiki: Patch 12.0.0 API Changes](https://warcraft.wiki.gg/wiki/Patch_12.0.0/API_changes)
- Blizzard WoWUI Discord hotfix notes, March 2026 (cooldown widget restrictions, `isActive`, duration-object migration)
- [Blizzard FrameXML Source (GitHub)](https://github.com/Gethe/wow-ui-source)

### Real-World Implementations
- [ElvUI / oUF — IsSecretValue, CanAccessValue, HasSecretValues](https://github.com/tukui-org/ElvUI/blob/main/ElvUI_Libraries/Game/Shared/oUF/init.lua)
- [Cell — IsSpellAuraNonSecret, secret table guards](https://github.com/enderneko/Cell/blob/master/Utils.lua)
- [Details! — Secret text skipping, SavedVariable guards](https://github.com/Tercioo/Details-Damage-Meter)
- [BigWigs — IsAnchoringSecret detection and reset](https://github.com/BigWigsMods/BigWigs)
- [DBM — hasanysecretvalues, bulk checking](https://github.com/DeadlyBossMods/DeadlyBossMods)
- [TellMeWhen — HideWhileSecret aura pattern](https://github.com/ascott18/TellMeWhen)
- [QUI — IsSecretValue unit guards](https://github.com/zol-wow/QUI)
- [OmniCC — Cooldown display with secrets](https://github.com/tullamods/OmniCC)