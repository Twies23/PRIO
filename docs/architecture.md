# Architecture

PRIO is plain Lua with **no external libraries** and a single saved variable, `PRIODB`.
All files share the addon namespace table `PRIO` (`local ADDON, PRIO = ...`), which is also
exported as `_G.PRIO`.

## Files and load order (`PRIO.toc`)

| # | File | Lines | Role |
|---|---|---|---|
| 1 | `Core.lua` | ~1500 | Bootstrap: `PRIO.defaults`, saved vars and profile migration, `PRIO:On(event, fn)` event dispatcher (pcall-wrapped), the **ticker** (`PRIO:Tick` → `Engine:Evaluate` → `Display:Render`), the per-spec "defaults changed" prompt (`PRIO:ChangedDefaultSpecs`), the probe-log window (`PRIO:ProbeLog`), and the **`/prio` slash handler** with all its probes. |
| 2 | `API.lua` | ~1950 | **Every** WoW read, secret-safe and fail-safe: readiness, charges, usable / insufficient-power, power and runes, enemy count, CDM tracked-frame reads (`RefreshTracked`, `IsAuraActive`, `InPandemic`), glows, talents, keybind scanning, max health, Assisted Combat, low-health flash, Audio Assist hooks. Nothing else should call raw WoW APIs for game state. |
| 3 | `Engine.lua` | ~3700 | `PRIO.Cond` (condition types, eval, labels, editor metadata) and `PRIO.Engine` (prediction state `P`, cast handlers, opener, sequences, mode resolution, `BuildState`, the pick walk and look-ahead in `Evaluate`). |
| 4-15 | `Spec_*.lua` | 160-725 each | One data table per spec, registered as `PRIO.specs[specID] = spec`. See [spec-authoring.md](spec-authoring.md). Order: Elemental, Enhancement, Marksmanship, Beast Mastery, Arms, Windwalker, Outlaw, Assassination, Subtlety, Devourer, Retribution, Blood. |
| 16 | `Encounter.lua` | ~500 | Raid cooldown planner: pure logic (`TriggerOpen`, `Resolve`, `ParseMRT`, `SidToKey`) plus BigWigs glue (guarded). |
| 17 | `UI.lua` | ~520 | Shared widget kit in the EllesmereUI style: colors `UI.C`, `Solid` / `Font` / `Card`, `Toggle`, `Slider`, `Segmented`, `Dropdown`, `OpenMenu`, `Stepper`, `Window`, `CopyBox`. |
| 18 | `Display.lua` | ~620 | The movable, non-secure on-screen strip: primary and queue icons, keybind and name text, cast and GCD swipe, proc flash, dimming, mode buttons, alert banner, Outlaw **Roll-Keeper** mask (native `AuraContainer`). |
| 19 | `Options.lua` | ~2000 | The options window: sidebar `NAV`, `PAGE_META`, `Pages.*` renderers, the priority list editor, the condition editor popup (`OpenCondEditorCore`), the sequence editor, opener editor, Encounters page, Keybinds page, Profiles. |
| 20 | `Debug.lua` | ~850 | `/prio debug` (context, live reads, predicted state, output) and `/prio rotdebug` (per-spec `rotationDebug` rows: glows, charges, probes, auras). |
| 21 | `ResourceDebug.lua` | ~220 | `/prio resourcedebug` (Blood Runic Power model: engine value, unanchored "casts + ticks only" value, audio band). **Unreleased; new since 1.4.0.** |
| 22 | `CondTest.lua` | — | **Experimental** `/prio condtest` panel that samples every condition in combat and gives verdicts. Removable: see [open-questions.md](open-questions.md). |
| 23 | `Setup.lua` | ~440 | The `/prio setup` checklist: general checks plus a two-column "abilities to validate" and "auras to add to your CDM" list driven by `spec.setup`. Opens on new versions. Also shows recommended macros (`spec.macros`). |
| 24 | `Binds.lua` | — | Keybind nudge for unbound recommendable abilities, plus the manual keybind-override storage. |
| 25 | `Changelog.lua` | ~570 | In-game changelog popup (`ENTRIES`, newest first). Shows on the first login of a new version. |
| 26 | `Minimap.lua` | ~110 | Minimap button without LibDBIcon. Left click opens options, right click opens debug, middle click opens rotdebug, drag to move. |

Other folders: `media/fonts/` (bundled TTFs), `branding/` (SVG logo, not packaged),
`tests/` (headless suite, not packaged), `tools/` (simulator and WCL scripts, not
packaged), and `docs/` (this folder). **`docs/` is currently packaged.** It isn't in the
`.pkgmeta` ignore list.

## Data flow per tick

```
ticker (combatRate 0.15s in combat / idleRate 0.5s out)  -- Core.lua PRIO:Tick
  └─ Engine:Evaluate()
       1. Opener active?  -> return opener picks (modeLabel "Opener")
       2. enemies = API.EnemyCount(); mode = ResolveMode(enemies)   (auto | forced st/cleave/aoe)
       3. execute overlay  (spec.executeMode, latched execute range)  st -> st_execute
       4. SyncStacks / UpdateHealthStacks / UpdateLowHealth
       5. phase overlay    (spec.phaseMode + spec.phaseActive())       st -> st_meta
       6. list = EffectiveList(spec.key, mode, heroVariant)  (custom list or built-in default)
       7. S = BuildState(...)   live reads + predicted values, one table the conditions read
       8. UpdateCharges / UpdateEnergy
       9. Encounter overlay: S.bossManaged (suppress), S.bossInject (force slot 1)
      10. SequenceDrive: an active strict sequence returns its own picks
      11. PICK WALK + LOOK-AHEAD -> { primary, queue[], alerts, modeLabel, debug, ... }
  └─ Display:Render(result)
  (out of combat with no result: Engine:PrecombatResult -> pre-combat reminder)
```

### The pick walk (the user's rule)

"Go down the list and take the first row that passes for the primary. Then **exclude that
row** and walk again for the next slot, unless it's a repeatable (a charge spell with
charges left, a declared filler, or `spec.repeatable`)." The row test is `tryCandidate`:

- **Hard gates** (never relaxed): known (`IsKnown`, `knownAlias`), not suppressed by a boss
  plan, charges and cooldown ready (live for slot 1, simulated for later slots), usable
  (see below), affordable (`ResourceCost` / `affordGate`), not a duplicate single-use, and
  the row's `cond`.
- **Usable gate**: `IsUsable` by default. With `spec.softPowerUsable` it becomes
  `UsableOrNoPower`, so a spell that's unusable **only** for lack of a fast-regen resource
  still shows, **dimmed**. Specs that build their resource by casting (Maelstrom, Holy
  Power) must leave this off.
- **Soft gates**, relaxed only in a fallback pass when a slot would otherwise be empty:
  Windwalker Combo Strikes (no repeats) and the Energy prediction.
- While **casting or channeling** (if `advanceWhileCasting` is on), the in-flight cast is
  folded into the sim and excluded, so the primary shows the **next** GCD. During channels
  and `spec.lockout` windows (Arms Bladestorm) the usable gate is skipped, because the game
  reports everything unusable. Instead the strip shows what to press when it ends.
- **Safety net**: if nothing passes, a fallback pick is made so the strip never blanks.
  With `timeAwareQueue`, slot 1 instead shows the first thing that becomes castable,
  dimmed.

### The look-ahead simulation

After each pick, a sim state `sim` is advanced as if the pick had been cast:
`spellEffects` (grant / consume auras into `S._sim`), predicted stacks (`stackTrack`),
supercharge, charges spent, virtual cooldowns for real-cooldown spells, `cdResets`,
`ResourceDelta` (combo points / chi / holy power generation and spend), the energy model
(credits regen per slot), runes (`runeModel`, regen per slot), `lastCastKey` (so "Just
cast" conditions see the previous queued pick), and `usableAfter` enablers (a queued WDP
may pass after a simulated RSK). With `spec.timeAwareQueue` (Blood), each queued slot is
judged **at its own time**: one GCD per slot, with runes, charges and cooldowns returning
on their real timelines. The primary always uses **real** reads. Queued slots use the
**simulated** state. The rule that matters: a live insufficient-power flag withholds only
in slot 1. Queued slots defer to the simulated resource.

## Prediction state `Engine.P`

`Engine.P` is a table advanced by `UNIT_SPELLCAST_SUCCEEDED` (and the power, aura and
max-health event handlers), and mostly wiped on `PLAYER_REGEN_ENABLED` and on spec change.
Notable fields: `lastCast` / `lastCastKey`, `charges[key] = {cur, rechargeEnd, dur}`,
`cdExpire[sid]`, `cdSeed`, `auraExpire[sid]`, `stacks[auraID]`, `predFlags[name]`,
`superCharge`, `oppStacks`, `maelstrom` / `energy` estimates, `groundSouls`, `seq`
(sequence follower), `hs` (health-stack model), plus resource-line and energize-tick
bookkeeping. `spec.OnCast(key, sid, P)` lets a spec add its own bookkeeping.

## Mode resolution

Modes: `st`, `cleave`, `aoe`, plus the derived `*_execute` and `*_meta` variants.
`db.mode` is `auto` or forced. Auto picks `aoe` at ≥ `aoeAt` enemies (the per-spec
override is `db.aoeThreshold[specKey]`, otherwise the spec default) and `cleave` at ≥
`cleaveAt`. Specs without a cleave tier set `cleaveAt == aoeAt` and list only ST and AoE
in `spec.modes`. Execute and phase variants are swapped in automatically. They're hidden
from the mode buttons but editable in the Options "Editing list" tabs.

## Lists: defaults vs custom

- Built-in: `spec.priority[mode]`, or per hero `spec.priorityByVariant[variant][mode]`,
  where `spec.activeHero()` picks the variant. `spec.priority` is a metatable proxy onto
  the active variant.
- Custom: `db.customPriorities[specKey][variant][mode]` (legacy flat
  `[specKey][mode]` is still read). These are **copy-on-write**. Editing a list in Options
  copies the default and from then on the custom list replaces it entirely, so shipped
  default changes don't reach a customized player until they reset. Hence the per-spec
  `defaultsRevision` prompt (Core.lua `PRIO:ChangedDefaultSpecs`, which resets **only**
  the specs whose revision changed).
- `Engine:MigrateCustom` remaps saved entries whose spell IDs went stale to the current
  same-named known spell.
- Row shapes: `{ spell = <id or spec key>, cond = <cond>, off = true? }`,
  `{ action = "<key>", cond }` (spell-less action node), and
  `{ sequence = "<id>" }` (strict sequence).

## Saved variables (`PRIODB`)

Top-level display and behavior settings (see `PRIO.defaults` in Core.lua and
`PRIO.PROFILE_KEYS` for what profiles capture), plus: `customPriorities`,
`customOpeners`, `customSequences`, `keybindOverrides`, `openerRequireAll`,
`aoeThreshold`, `encounterPlans`, `encounterLearned`, `encounterNames`,
`defaultsRevisionSeen` / per-spec seen revisions, the last-seen version for the changelog
popup, setup and bind-nudge dismissals, and the minimap angle.

## Events used (main ones)

`PLAYER_LOGIN` / `PLAYER_ENTERING_WORLD` (init, popups), `PLAYER_REGEN_DISABLED` / `ENABLED`
(ticker rate, opener start, wipe P), `PLAYER_SPECIALIZATION_CHANGED`, `TRAIT_CONFIG_UPDATED` /
`PLAYER_TALENT_UPDATE` (talent refresh, hero detection), `UNIT_SPELLCAST_SUCCEEDED` / `START` /
`CHANNEL_*`, `UNIT_POWER_UPDATE` (Outlaw CP timing, resource sync), `UNIT_MAXHEALTH` (Bone
Shield), `COMBAT_TEXT_UPDATE` (energize ticks), `ENCOUNTER_START` / `END`, and BigWigs
messages (`BigWigs_StartBar`, stage messages).
