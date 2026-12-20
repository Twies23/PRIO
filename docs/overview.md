# PRIO overview

## What it is

PRIO is a **configurable rotation helper** for WoW retail 12.1 "Midnight". It shows a
movable strip with the ability to press **now** (the primary icon) plus a queue of the
next few abilities. Every spec's priority is **data**: an ordered list of
`{ ability, condition }` rows that the player can edit in a standalone options window.

The user's motivation (Aug 19, 2026): Blizzard's own *Single-Button Assistant*
(`C_AssistedCombat`, what the reference addon **Blizzkili** wraps) works on 12.1 but can't
be configured. **Hekili**, the classic configurable helper, stopped working when 12.1
introduced "secret values". An earlier attempt by the user, **EllesmereUIMekili** (a module
in the EllesmereUI suite), didn't work out. PRIO is the rebuild: a Hekili/"Mekili"-style
configurable priority engine designed from the start around 12.1's restrictions.

## The core idea

In 12.1 combat, most numbers are **secret**: health, filling-bar resources (Energy, Rage,
Focus, Maelstrom, Fury, Runic Power), aura stacks and durations, cooldown remaining, and
target debuffs. Addons can't do arithmetic or branch on them. PRIO therefore:

1. **Reads every clean signal it can**: cooldown-ready booleans, discrete class power
   (combo points, chi, holy power, runes), Cooldown Manager frame state for aura presence
   and pandemic, proc glows, the insufficient-power flag, your own cast events, nameplate
   enemy count, max health and a few Blizzard accessibility signals.
2. **Predicts the rest** with a local state machine driven by the player's own
   `UNIT_SPELLCAST_SUCCEEDED` events: charges, stack counters, buff timers, fixed cooldowns,
   resource estimates, Roll the Bones stage and so on. Predictions are clamped and
   re-anchored to clean signals whenever possible.
3. **Walks a priority list** top to bottom for the primary, then runs a **look-ahead
   simulation** (apply the pick's effects, walk again) to fill the queue.

Details are in [wow-12.1-api-constraints.md](wow-12.1-api-constraints.md) and
[architecture.md](architecture.md).

## Audience and scope

- It's **effectively a personal tool** for the user and their friends (a regular Mythic+
  group, including "Hugo", who plays Arms). Tune the specs they actually play deeply
  rather than covering every spec broadly. It's still published on CurseForge, so keep it
  generic and shippable.
- Arms is **Slayer**-focused. Colossus is parked on older defaults ("only like 1% of
  players use it").
- The user plays Elemental Shaman (Farseer), Windwalker Monk, Outlaw/Subtlety Rogue
  (Trickster), Beast Mastery Hunter (Pack Leader), Retribution Paladin (Herald), Devourer
  DH and Blood DK (San'layn).

## Supported specs (as of 2026-12-19)

| Class | Spec | ID | Hero variants | Status | Doc |
|---|---|---|---|---|---|
| Shaman | Elemental | 262 | Farseer (one all-inclusive list) | **Tuned**: user's lists (1.3.6) | [specs/elemental-shaman.md](specs/elemental-shaman.md) |
| Shaman | Enhancement | 263 | Stormbringer / Totemic (all-inclusive) | **Stub**: best-guess IDs, untested | [specs/enhancement-shaman.md](specs/enhancement-shaman.md) |
| Warrior | Arms | 71 | Slayer (tuned) / Colossus (parked) | **Tuned** (Slayer), log-validated | [specs/arms-warrior.md](specs/arms-warrior.md) |
| Monk | Windwalker | 269 | Conduit / Shado-Pan | **Tuned**: Shado-Pan by hand, Conduit log- and sim-validated | [specs/windwalker-monk.md](specs/windwalker-monk.md) |
| Rogue | Outlaw | 260 | Trickster (tuned) / Fatebound | **Tuned** (Trickster) | [specs/outlaw-rogue.md](specs/outlaw-rogue.md) |
| Rogue | Assassination | 259 | Deathstalker / Fatebound | Guide-exact lists, awaiting the user's in-game rework | [specs/assassination-rogue.md](specs/assassination-rogue.md) |
| Rogue | Subtlety | 261 | Trickster (user's list) / Deathstalker | **Tuned** (Trickster) | [specs/subtlety-rogue.md](specs/subtlety-rogue.md) |
| Hunter | Beast Mastery | 253 | Pack Leader / Dark Ranger | **Tuned** (Pack Leader) | [specs/beast-mastery-hunter.md](specs/beast-mastery-hunter.md) |
| Hunter | Marksmanship | 254 | Sentinel / Dark Ranger | User's Sentinel list; "not tuned" per the user | [specs/marksmanship-hunter.md](specs/marksmanship-hunter.md) |
| Paladin | Retribution | 70 | Herald of the Sun | **Tuned** | [specs/retribution-paladin.md](specs/retribution-paladin.md) |
| Demon Hunter | Devourer | 1480 | Void-Scarred / Annihilator | Experimental; the user is still working out the rotation | [specs/devourer-demon-hunter.md](specs/devourer-demon-hunter.md) |
| Death Knight | Blood | 250 | San'layn (user's list) / Deathbringer | **First tank**; San'layn tuned, heavy unreleased work | [specs/blood-death-knight.md](specs/blood-death-knight.md) |

Survival Hunter and all other classes are **not implemented**.

## Feature modules

- **Opener**: per-mode and per-hero opener sequences, configurable in Options > Opener.
  Starts out of combat, before the pull, when its signature cooldowns are ready.
- **Pre-combat reminders**: weapon imbues and self-buffs out of combat (Elemental).
- **Strict sequences**: a priority row `{ sequence = "<id>" }` that takes over until a
  stop condition. Authorable in the UI. Built for Devourer Void-Scarred AoE.
- **Action rows**: spell-less rows such as MM's "Target Switch" icon.
- **Alerts**: banner prompts (for example, Outlaw Keep It Rolling). Superseded for Outlaw
  by the Roll-Keeper overlay mask on the primary icon.
- **Encounters (raid cooldown planner)**, v0.9.x: assign cooldowns to pull times, boss
  casts or phases per encounter and difficulty. The engine suppresses them from the
  normal list and injects them into slot 1 on cue. Needs **BigWigs**. Built and unit
  tested but **little used in game**. The design is in
  [encounter-planner.md](encounter-planner.md).
- **Setup checklist** (`/prio setup`): which abilities and auras to add to the Blizzard
  Cooldown Manager. Opens on new versions.
- **Keybind nudge** (`/prio binds`): reminds players to bind abilities PRIO may recommend.
- **Keybind overrides** (Options > Keybinds), 1.3.0: manual key text per ability.
- **Profiles**, **changelog popup** (`Changelog.lua`), **minimap button**, the
  **"defaults changed, reset?" prompt** (per spec since 1.4.0).
- **Diagnostics**: `/prio debug`, `/prio rotdebug`, `/prio condtest` (experimental),
  `/prio resourcedebug`, `/prio log`, plus many probes (see
  [ui-and-commands.md](ui-and-commands.md)).

## Dependencies

- **Blizzard Cooldown Manager / Cooldown Viewer** (built into the game) is **required in
  practice**. PRIO reads aura presence and pandemic state from its frames, so the player
  must add the listed spells and auras to it. `/prio setup` lists them per spec.
- **Enemy nameplates** must be on for enemy counting. PRIO can auto-enable them
  (`manageNameplates`).
- **BigWigs** is needed only for the Encounters module. Core PRIO has no dependencies.
- **EllesmereUI** isn't a dependency, but it's the **reference implementation** for
  reading Blizzard frames, and its design language is the UI's visual target. It's
  installed in the retail AddOns folder and its source is on the user's Desktop.

## Visual identity

The design follows EllesmereUI: accent `#0CD29D` (optionally tinted to class color), panel
`#0D1217`, control boxes `#1A1F29`, a grouped left sidebar, a header band with an accent
underline, custom toggles, sliders and dropdowns. Fonts are bundled in `media/fonts/`
(Expressway, Barlow, Fira Sans, Saira Condensed). The logo is in `branding/`. The options
facelift (Sep 8, v0.9.0) matched an approved HTML mockup (the "PRIO Encounter Planner"
artifact).
