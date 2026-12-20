# UI, windows and `/prio` commands

## On-screen display (`Display.lua`)

- A movable strip: a **primary** icon (default 64 px) plus `numQueue` queue icons (40 px),
  growth RIGHT, LEFT, UP or DOWN, spacing, scale, and a title line in the accent color.
  `/prio unlock` makes it draggable.
- Per icon: keybind text (from action-bar scanning, `keybindAlias`, or manual overrides),
  optional name, **cast or GCD swipe** on the primary (real cast time from
  `UnitCastingInfo`, reversed for channels), **proc flash** (`spec.flash`, atlas
  `UI-HUD-RotationHelper-ProcAltGlow-2x`), glow pulse, and **dimming** for picks that are
  unaffordable or not yet castable. Action rows are desaturated and get a text overlay.
- Optional **mode buttons** (Auto / ST / AoE) under the strip (`showModeButtons`). They're
  movable, and derived `_execute` / `_meta` modes are excluded.
- **Alert banner** above the strip (`spec.alerts`, `showAlerts`).
- **Roll-Keeper mask** (Outlaw, `showRollKeeper`): native `AuraContainer` overlays on the
  primary icon that Blizzard lights for Triple Threat or Jackpot. It's display-only, sized
  like the primary, and shows the keybind. Built Sep 9, it replaced the KiR text banner.
- Out of combat it shows only if `showOOC` is on, or a pre-combat reminder or opener is
  pending.

## Options window (`Options.lua`, `/prio options`, `/prio` with no argument, minimap left click)

Sidebar (`NAV`):

| Group | Page | What's there |
|---|---|---|
| DISPLAY | Icons & Layout (`display`) | Sizes, queue length, growth, fonts (bundled Expressway, Barlow, Fira Sans, Saira plus WoW fonts) and font sizes, show keybinds / names / title / cooldown swipe / flash / glow, class-color accent, mode buttons. |
| DISPLAY | Keybinds (`keybinds`) | Manual keybind overrides per spec (1.3.0). Each row shows what PRIO found on your bars. Clear it to revert. |
| ROTATION | Priorities (`rotation`) | The list editor: hero-variant picker, "Editing list" mode tabs (separate from the active mode so you can edit mid-combat), rows with icon, name, ID, condition chip, live pass/fail dot and enable toggle, add / remove / reorder, "+ Add strict sequence", Reset to default, **Export** (text dump for pasting). A note says the defaults assume the current meta build. |
| ROTATION | Opener (`opener`) | Per-mode and per-hero opener steps, plus the require-all-cooldowns gate. |
| RAID | Encounters (`encounters`) | Raid dropdown (BigWigs raid packs filtered by `E.RAID_ALLOW`), difficulty pills, boss tabs, cooldown assignment rows (spell → trigger at / boss cast / phase → value), timeline lane, "What PRIO shows", MRT note paste import. |
| GENERAL | Behavior (`general`) | Enabled, show out of combat, opener, pre-combat, advance while casting, enemy detection (engaged / nameplates), manage nameplates, AoE-at / Cleave-at sliders (per spec), update rates, alerts, minimap. |
| GENERAL | Profiles (`profiles`) | Dropdown, save, load and delete (captures `PRIO.PROFILE_KEYS`). |

The **condition editor** popup (`Options:OpenCondEditor` → `OpenCondEditorCore`) offers
Match ALL / ANY groups of clauses, a type dropdown (`Cond.TypesMenu`), a spell or talent
dropdown, a value stepper and live status dots. The **sequence editor**
(`OpenSequenceEditor`) edits start and stop conditions, steps, and "end after N off-sequence
casts".

## Other windows

| Command | Window |
|---|---|
| `/prio debug` (minimap right click) | Live engine state: context (spec, hero, mode, enemies), live reads, predicted state, output. |
| `/prio rotdebug` / `rotation` (minimap middle click) | Per-spec "Rotation Ability and Buff Debug": glows, charges with live or predicted tags, aura presence, predicted counters, probes. Has a copy button. |
| `/prio resourcedebug` / `resdebug` / `res` | Resource-only window (runes, Runic Power: engine value, unanchored "casts + ticks only", audio band). **Unreleased.** |
| `/prio condtest` | **Experimental** Condition Test: Record, then fight. Gives per-condition verdicts (works / always true / always false / unreadable / error) and an Export. |
| `/prio setup` | Setup checklist: general checks, then "Ability cooldowns validation" and "Auras to add to your Cooldown Manager", plus recommended macros. Opens on each new version. |
| `/prio binds` / `keybinds` | Keybind nudge listing unbound recommendable abilities. Its dismiss confirmation reads "The American Pope himself stated binding buttons is the path to the promised land. Are you sure?" (the user's wording). "Don't remind me" resets on versions with a new changelog. |
| `/prio changelog` / `changes` | In-game changelog (`Changelog.lua`). |
| `/prio log` | Probe log window: copyable, resizable, last 500 lines. Probes write here via `PRIO:ProbeLog`. |
| `/prio pandemic` | Popup explaining the CDM pandemic alert setup. |

## Basic commands

`/prio lock`, `unlock`, `toggle` (enable or disable), `options` (anything unrecognized
also opens Options), `export` (export the current list), `setup`, `changelog`.

## Probes and diagnostics (mostly for development)

| Command | Purpose |
|---|---|
| `/prio spells` | Is each spec spell ID known and tracked? |
| `/prio tracked` / `auras` | Dump the Cooldown Viewer: every tracked spell or aura ID with override, linked and tooltip IDs. **The source of truth for aura IDs.** |
| `/prio aura [id …]` | Per registered CDM frame: IsActive, wasSetFromAura, auraInstanceID, pandemic state. |
| `/prio usable` | IsSpellUsable plus insufficientPower for each rotation ability, and PRIO's decision. |
| `/prio power` | Which power types read clean vs SECRET (run it in combat). |
| `/prio iconcount [id]` | What a CDM icon exposes about its number (Sudden Death stacks; unreadable in combat). |
| `/prio stackprobe` | Raw stack reads and rendered font strings for rotationDebug buffs. |
| `/prio myauras [ids]`, `/prio buffs`, `/prio rtb` | Enumerate player buffs (out of combat) and direct per-ID probes. |
| `/prio rtbframe`, `/prio ssdelay` | Outlaw: RtB bar frame dump, and combo-point arrival timing after Sinister Strike. |
| `/prio souls` | Devourer soul fragment carriers. |
| `/prio bw` | BigWigs detection for Encounters. |
| `/prio runes`, `/prio runeswatch` | DK rune reads and continuous logging. |
| `/prio health`, `/prio lowhpwatch` | Player health carriers, and low-health signal changes (screen flash, audio pulse). |
| `/prio aurawatch` | Bone Shield: UNIT_AURA vs max-health change log. |
| `/prio ttswatch`, `/prio rpwatch`, `/prio cltwatch`, `/prio ctwatch` | Audio Assist speech, Runic Power events, combat-log text, and floating combat text probes (Blood RP research). |
| `/prio audiosetup [N]` | Set Audio Assist "Say Your Runic Power" to Every N% (default 30) at volume 0. **Known bug:** spaces are stripped before matching, so `/prio audiosetup 20` doesn't match and opens Options instead. Plain `/prio audiosetup` (30%) works. |

## Minimap button

Left click opens Options, right click opens Debug, middle click opens Rotation Debug, and
dragging moves it (`db.minimapAngle`). Toggle with `minimapShow`. The icon is the PRIO logo.
