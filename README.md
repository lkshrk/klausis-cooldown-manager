# KCDM — Klausi's Cooldown Manager

A cooldown tracker for **WoW Retail 12.x (Midnight)**.

> Blizzard's stock Cooldown Manager has four fixed viewers you can't add a fifth to, a hard cap of five custom layouts for the whole account, no font picker, no texture picker, no swipe color, no per‑icon size control, single‑row layouts only, and an auto‑spec‑switch path that's been quietly resetting people's layouts to default since launch.
>
> KCDM is what you install after you've spent half an hour fighting the stock UI and given up.

---

## What KCDM offers (that the stock CDM doesn't)

### Groups and layout
- **Unlimited groups**, not four fixed viewers. Make as many as you want, name them whatever you want.
- **Free positioning per group** — anchor to screen, UIParent, another group, or any named frame. Multi‑row grids fall out naturally as multiple groups stacked.
- **Per‑group icon size**, not a single global slider for the whole viewer.
- **Pick your grow direction**: up, down, left, or right.
- **Padding goes to 0** if you want it to.
- **Font, font size, outline, color, swipe color, swipe texture, background, border** are all customizable. Settings cascade global → group → entry — override only what you want.
- **LibSharedMedia** integration for textures and fonts. Drop in your favourite media addon and it appears in the picker.

### Profiles
- **Unlimited profiles**, not five.
- **Per‑specialization auto‑switching that actually works** — including the dungeon‑queue auto‑spec‑switch path that's currently bugged in the stock CDM.
- **Per‑class entry lists.** One profile, every character. Each group remembers what your Warrior tracks vs. your Druid.
- **Import / export** as a single base64 string. Profile schema is versioned and migrates forward across updates.

### Visuals
- **Pixel glow, autocast spinner, solid border** — separately configurable for procs vs. autocast spells, per entry. The stock CDM has alert flashes and marching ants, but no procedural glows.
- **Out‑of‑range alpha** — fade icons when you're out of range, instead of the stock binary show/hide.
- **Class‑colored bars and swipes** by default, or pick your own color.
- **Zoomed icons** without Blizzard borders.

### Cooldown tracking
- **Spells and items** in the same tracked list.
- **Pet spells** as first‑class entries.
- **Cross‑spell charge tracking.** Show Spell B's charges on Spell A's icon — useful for procs and shared‑cooldown abilities. Stock CDM only shows each icon's own charges.
- **Periodic tracking** for cooldowns that don't fire normal events — polled every 0.5 s.

### Aura / DoT integration
- Tracked spells **automatically swap to aura mode** when their buff or DoT is up on you, your pet, or your target.
- **Pandemic refresh** is reflected in the swipe (gold reverse = aura, grey forward = cooldown).
- **Anchor fallback** — if your current target doesn't have your DoT but you applied it on a mouseover/focus/softenemy, the icon still shows the remaining timer with a configurable "not on target" border. Stock CDM is bound to whatever Blizzard decides to show on the player.
- Cross‑ID aura mappings (cast spell ID ≠ aura spell ID) are **discovered at runtime** and persisted account‑wide.

### Display modes per entry
- `auto` — KCDM decides cooldown vs. maintenance.
- `cooldown` — always show the CD timer.
- `maintenance` — show aura, warn when missing.

### Visibility
- **Per‑group visibility modes**: always, on cooldown, with target, in combat, on cast, never. Stock CDM is on/off for the whole HUD.

### Resource bars (3 of them, all optional, all off by default)
- **Primary** — mana, energy, focus, rage, runic power, fury, etc.
- **Secondary** — combo points, holy power, soul shards, chi, runes, arcane charges, essence, maelstrom, soul fragments.
- **Health** with **absorb shield overlay** (configurable direction, texture, color, amount text).
- **Cost prediction** — see the bar drop the exact amount your next cast will cost while holding the keybind.
- **Heal prediction** on the health bar.
- Match width to a group anchor, or fixed dimensions.

### Cast bar
- Optional, opt‑in.
- Spell name + cast time + icon, class‑colored or custom.
- Channel + cast handling, including cast‑cancellation cleanup.

### Slash commands
```
/kcdm                              Open the config UI
/kcdm lock | unlock                Toggle drag mode
/kcdm config <key> <value>         Quick config set
/kcdm displaymode <id> <mode>      Change a single entry's display mode
/kcdm refresh                      Force a UI refresh
```
(`/kcdm help` for the full list.)

---

## Installation

1. Download from CurseForge / Wago / GitHub Releases.
2. Drop `KCDM/` into `Interface/AddOns/`.
3. Type `/kcdm` in‑game.

---

## FAQ

### Will this conflict with Blizzard's Cooldown Manager?
KCDM hides the stock Cooldown Manager by default so you don't see two HUDs. If you want both visible, uncheck "Disable Blizzard Cooldown Manager" in the General tab.

### Why don't my DoTs always show on the target?
In raid combat, Blizzard hides the spell ID of every aura you cast, so KCDM has to infer "the DoT that just appeared is probably the spell I just pressed." If you're chain‑casting through macros at low FPS that guess can briefly miss and self‑correct on the next event. For tighter tracking, go to **Profiles → Aura Helper → Import** — it sets up a backing data source for your spec and aura tracking gets noticeably more reliable. One click, one reload.

### My buff icon is stuck gold after the boss died. Is the addon broken?
There's a known Blizzard quirk in 12.0 around aura cleanup between pulls. `/kcdm refresh` clears it instantly. If it happens more than rarely, please open an issue with what you were casting.

### Can I share my setup with my guild?
**Profiles → Import / Export → Export.** Copy the string, paste in Discord. They paste it into Import. Class‑specific entries are preserved per class, so a Druid importing a Mage profile won't end up with Polymorph in their tracked list.

### Will my profile break next patch?
No. KCDM versions every profile and migrates the schema forward automatically. Worst case you'll see a one‑line "fixes applied" message in chat the first time you log in after an update.

### Does it auto‑switch profiles when I change spec?
Yes, if you turn it on. **General → Per‑Spec Profiles → enable**, then go to the Profiles tab and pick which profile each spec should use. Works for the dungeon‑queue auto‑spec‑switch path too — the one that's currently bugged in Blizzard's CDM.

### Can I show the same spell in multiple groups?
Yes. Add it to each group separately. The icons render and update independently — useful for an "interrupts" group and a "defensives" group that both contain a spell that does both jobs.

### Do I need to disable Blizzard's player frame to use the resource bars?
No. KCDM's resource bars are completely independent and **off by default**. Turn them on under **Resources** if you want them.

### Will it cause taint?
No. KCDM never modifies secure frames and never calls anything that requires combat permissions. Safe to enable mid‑combat.

### Will it tank my framerate in raid?
Not in any reasonable setup. Updates are event‑driven with a small aggregation buffer, icons only redraw when they actually change state, and lookups are O(1). Profiled with 50+ tracked spells under raid event load.

### What about Classic / Cataclysm / Wrath / Pandaria Remix?
**Retail 12.x only.** Back‑porting would be a separate addon, not a flag — too much of KCDM is built around 12.0‑specific APIs.

### Why doesn't KCDM use the combat log?
Because in 12.0 the combat log is mostly secret values during M+, raid encounters and rated PvP — exactly when you want it to work. KCDM uses unit events and Blizzard's own Cooldown Manager data instead, both of which keep working in restricted combat.

### Why doesn't [my favourite spell] show up?
A few likely reasons:
- It's a **pet spell** for a pet you've never summoned on this character — summon the pet once, log out, log in.
- It's a **passive** with no real cooldown — there's nothing to track.
- It's a **proc** — try adding the proc spell ID via Charge Tracking instead.
- It's brand‑new and isn't in the spell index cache yet — `/kcdm purge <spellID>` then `/kcdm known refresh`.

### Can I move a single icon out of its group?
No. Movement is per‑group. If you want one spell in its own spot, make a new group with one entry. That's intentional — it keeps 50‑spell layouts manageable.

### Does it conflict with WeakAuras / OmniCC / Bartender / ElvUI?
- **OmniCC** — works fine. KCDM uses standard Cooldown widgets, OmniCC will overlay text on them.
- **WeakAuras** — independent.
- **Bartender / ElvUI action bars** — independent. KCDM is a HUD, not an action bar replacement.

### How do I show one spell's charges on a different spell's icon?
This is the **Charge Tracking** feature, and it's the answer to "I want my Crusader Strike icon to show how many Hammer of Wrath procs I have stacked." Open **Advanced → Charge Tracking → add a mapping**: pick the source (the spell whose charges/stacks you want to read) and the target (the icon you want them to appear on). KCDM persists these account‑wide. Useful for procs, shared‑cooldown abilities, and any "this spell is ready when *that* one is up" relationship.

### What is Periodic Tracking and when do I need it?
Some cooldowns don't fire normal `SPELL_UPDATE_COOLDOWN` events — typically trinkets with passive procs, certain talented effects, or items with weird internal cooldown behavior. If a spell's icon never seems to start its swipe even though you know it's on cooldown, add it to **Advanced → Periodic Tracking**. KCDM polls those entries every 0.5 seconds. You don't need it for normal spells; only reach for it when an icon is misbehaving.

### What's the "not on target" border on my DoT icon?
That border means: "your DoT is still ticking somewhere, but not on your current target." It typically lights up when you applied a DoT via mouseover/focus/softenemy and then swapped your main target to something else. The icon keeps showing the remaining duration so you know whether to refresh the original target or just apply a new one. The color is configurable in the Display panel ("Not On Target Color").

### What are display modes and when should I touch them?
Each tracked entry has a display mode: `auto` (default — KCDM decides cooldown vs. maintenance based on the spell's metadata), `cooldown` (always show the cooldown swipe), or `maintenance` (show the aura, gold reverse swipe, warn when missing). For most spells `auto` does the right thing. Override per spell with `/kcdm displaymode <spellID> <mode>` if you want, for example, your Slice and Dice icon to *always* be in maintenance mode regardless of how the metadata classifies it.

### What's the difference between global, group, and entry settings?
KCDM uses a cascade. **Global** is the baseline — set the icon size, font, glow effect once and it applies everywhere. **Group** overrides global for a specific group ("my interrupts group is bigger than my CDs group"). **Entry** is per‑icon override (rare; mostly for charge text overrides). Anything you don't override inherits from the level above. To wipe a group's overrides and re‑inherit from global, hit "Reset to Defaults" on its panel.

### Can I anchor one group to another group?
Yes. In a group's Position panel set **Anchor Parent** to another group instead of UIParent. The child group then moves with the parent. Useful for "my secondary defensive row sits below my primary CD row" without re‑measuring offsets every time you move the parent.

### What does "Match Anchor Width" do on the resource bars?
If you anchor a resource bar to a group and tick **Match Anchor Width**, the bar resizes to exactly match that group's current width. Useful for keeping a health bar visually tied to a row of cooldown icons even after you add/remove spells from the row.

### What's the Aura Helper and why does it want a reload?
KCDM can read aura data that Blizzard otherwise hides in raid combat — but only if Blizzard's own Cooldown Manager is configured to track those auras. The Aura Helper button (**Profiles → Aura Helper → Import**) writes a hidden CDM layout for your spec containing every spell KCDM knows you might want aura tracking for. It needs a reload because Blizzard's CDM layout system doesn't pick up changes live. One click, one reload, then you can forget it exists.

### LibSharedMedia — do I need to install something?
KCDM ships with the basic textures and a default font. The **font, texture, and statusbar pickers** in the config will show whatever LibSharedMedia‑registered media is available. If you have **SharedMedia** or any addon that registers extra textures/fonts (Masque, ElvUI, most popular UI suites), those will appear in the dropdowns automatically. No manual setup needed.

### Why is my UI locked / how do I drag groups around?
By default the UI is locked so you don't drag a group out of position by accident. **Unlock** via the Display panel checkbox or `/kcdm unlock`. Groups will then show a faint backdrop you can drag with the mouse. Re‑lock when you're done — KCDM remembers each group's position via its anchor settings.

### Can I track items (trinkets, potions)?
Yes. Use **Add cooldown** in the group's Tracked List and type the item name or paste the item ID. Items appear alongside spells in the same group.

### Why does my icon fade when I'm out of range?
That's **Out of Range Opacity** — by default 50% alpha when the spell is out of range of your current target. Adjust or disable it in the Display panel. The stock CDM doesn't offer this at all (icons either show or don't).

### Can I have one group's spells, but visible only in combat?
Yes. Each group has its own **Visibility Mode**: always, on cooldown, with target, in combat, on cast, or never. Set "in combat" on a defensives group, "always" on your main rotation group, "on cooldown" on a long‑CD utility group — whatever fits.

### My charge text is in a weird spot / looks wrong.
Charge text uses the **Charges Text** font config (separate from cooldown text and buff text). Each text type has its own font/size/outline/color/anchor offset. Group panel → Text section → expand the relevant subgroup.

---

## Limitations and known caveats

Listed honestly because hiding limitations is how trust dies.

- **Pet spell cooldowns** depend on the pet spellbook being populated. Summon the pet at least once per character.
- **Aura attribution on AoE spread effects** is best‑effort. KCDM tracks player‑applied auras only, on units it has events for (player, pet, target, mouseover, focus, softenemy, nameplates).
- **Hostile NPC GUIDs are secret** in raid combat (Blizzard‑enforced). All aura attribution is by unit token. Rare edge cases exist where two of your DoTs on the same enemy collide on aura instance ID.
- **Cast bar is intentionally minimal.** Not trying to be Quartz.
- **Resource bar prediction** during cast‑while‑moving and queued casts can briefly over‑deduct. Cosmetic only.
- **Aura Helper** depends on Blizzard's Cooldown Manager as a backing data source. If a future patch changes the CDM layout schema, you may need to re‑import (one click).

---

## Development

Architecture, secret‑values handling, contribution guide:
- [`AGENTS.md`](AGENTS.md) — architecture and patterns reference
- [`CLAUDE.md`](CLAUDE.md) — implementation deep‑dive (aura pipeline, secret‑value contracts, 12.0.1 hotfix notes)
- [`CONTRIBUTING.md`](CONTRIBUTING.md) — dev environment setup
- [`docs/SECRET_VALUES_GUIDE.md`](docs/SECRET_VALUES_GUIDE.md) — secret‑values migration playbook

```bash
just libs              # Download vendored libraries (after clone)
just test              # Full pipeline: TOC check → luacheck → secret-safety → busted
just sync              # Sync addon/ to your WoW AddOns dir (set WOW_ADDONS_PATH in .env)
just sync-watch        # Auto-sync on file change
just package           # Build release zip
```

---

## License

See [`LICENSE`](LICENSE). Third‑party libraries: see [`THIRD_PARTY_NOTICES.md`](THIRD_PARTY_NOTICES.md).
