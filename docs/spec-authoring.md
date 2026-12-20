# Spec authoring

Each spec is one file, `Spec_<Name>.lua`, that builds a table and registers it with
`PRIO.specs[spec.specID] = spec`. Add the file to `PRIO.toc` **after `Engine.lua` and
before `Encounter.lua`**. To test it headlessly, also load it in `tests/harness.lua` and
add a `tests/test_<spec>.lua` that is `dofile`d from `tests/main.lua`. Nothing in the
engine hardcodes spec lists. Everything is resolved through `PRIO.specs[GetSpecID()]`.

Good templates to copy:

- **Outlaw** (`Spec_Outlaw.lua`): hero split, combo points, alerts, stage inference.
- **Subtlety** (`Spec_Subtlety.lua`): supercharge, `repeatable`, `unusableWhile`,
  `usableAfter`, macros.
- **Blood** (`Spec_Blood.lua`): runes, secret-resource tracking, `healthStacks`,
  `timeAwareQueue`. It's the most advanced spec.

## Required fields (enforced by `tests/test_spec_contract.lua`)

| Field | Meaning |
|---|---|
| `key` | Stable string such as `"ROGUE_OUTLAW"`. Saved custom lists, openers and keybind overrides are keyed on it. **Never rename it.** |
| `label` | Display name. Must be **`label`, not `name`**. Assassination 0.10.16 shipped with `name`, and Options found no spec at all. |
| `specID` | The numeric spec ID (Devourer is 1480). |
| `resource` | `Enum.PowerType` the engine's resource gates use (combo points, chi, holy power, maelstrom, rage, and so on). |
| `spells` | `{ Key = spellID }` map. Lists may reference rows by key or ID. `idToKey` (in Engine) maps base and override IDs back to keys. |
| `pickable` | The keys offered by the editor's "+ Add ability" picker. Include talent options that aren't currently known. The user needs to build lists for builds they aren't specced into. |
| `priority` or `priorityByVariant` | The default lists. With `priorityByVariant`, `activeHero()` and `priorityVariants` are also required. The contract test checks every offered variant has lists. |

Strongly expected (the UI degrades without them): `className`, `resourceLabel`, `modes`,
`cleaveAt` / `aoeAt`, `auras` (the buff picker list), `setup` (the CDM checklist),
`condPresets`, `debug` / `rotationDebug`, `ResourceDelta` (look-ahead resource
generation), and `defaultsRevision`.

## Lists and conditions

```lua
priority = {
  st  = { { spell = "Stormkeeper" }, { spell = "LavaBurst", cond = AND(buffUp(ID_FS), ...) }, ... },
  aoe = { ... },
}
-- hero split:
priorityByVariant = { trickster = { st = ..., aoe = ... }, fatebound = { ... } },
activeHero = function() return API.IsKnownStrict(ID_UNSEENBLADE) and "trickster" or "fatebound" end,
priorityVariants = { { key = "trickster", label = "Trickster" }, { key = "fatebound", label = "Fatebound" } },
```

Conditions are declarative tables: `{ type = "...", spell = id, v = n }` clauses, grouped
as `{ op = "and"|"or", clauses = {...} }`. Each spec defines local helpers (`AND`, `OR`,
`buffUp`, `buffDown`, `cdReady`, `resourceMin`, `preset("key")`, and so on). See
[conditions.md](conditions.md). Lists ship as **data that the editor can round-trip**.
Avoid raw clause types the editor doesn't offer (for example `glowing`). Wrap them in a
`condPresets` entry and reference it with `{ type = "preset:<key>" }`.

Hero detection must use **`API.IsKnownStrict`** on a hero-exclusive keystone. It reads
spellbook and talents only, so it never flips mid-combat. Current keystones: Arms Demolish
436358 means Colossus; WW Invoke Xuen means Conduit; Outlaw Unseen Blade 441146 means
Trickster; Assassination Hand of Fate 452536 means Fatebound and Mark for Death 1293340
means Deathstalker; Subtlety Unseen Blade means Trickster; BM Howl 471876 means Pack
Leader; MM Black Arrow 466930 means Dark Ranger; Devourer Voidfall 1253304 means
Annihilator; Blood Reaper's Mark 439843 means Deathbringer.

## Optional spec fields (engine features)

Every feature below is **opt-in**. Leaving a field nil keeps the engine's default
behavior, which is what protects other specs from regressions.

### Modes and overlays
- `modes = { {value="st",text="ST"}, {value="aoe",text="AoE"} }`: what the mode bar and
  editor tabs show. Set `cleaveAt == aoeAt` to drop the cleave tier.
- `executeMode = { st = "st_execute" }`, `executeSpell`, `executeHold`: Arms
  execute-range latch (Execute usable without the Sudden Death glow means in range).
- `phaseMode = { st = "st_meta", aoe = "aoe_meta" }` + `phaseActive = function() ... end`:
  form or phase list swap (Devourer Void Metamorphosis, read from the CDM form buff).
- `lockout`: windows where nothing is usable (Arms Bladestorm). The strip predicts the
  post-lockout actions.

### Resources
- `ResourceCost(key, sid, S)` / `ResourceDelta(key, sid, S)`: custom cost and generation
  for the look-ahead (combo points, chi, holy power, RP).
- `finishers = { Key = true }`: rogue finishers report max combo-point cost. The cost
  gate clamps them to 1 so the row's own CP condition governs.
- `affordGate = { Key = true }`: gate on the clean insufficient-power flag (slot 1 only;
  later slots use the sim).
- `softPowerUsable = true`: show spells that are unusable only for lack of a fast-regen
  resource, dimmed. **Never** for Maelstrom or Holy Power style built resources.
- `gatePredictedResource`, `maelstromMax`, `maelstromGen`, `maelstromPassive`,
  `freeSpendGlow`, `freeSpendAura`: Elemental's predicted-Maelstrom fallback and 4-set free
  spender latch.
- `energyModel`, `tigereye`, `comboStrikes`: Windwalker energy dead-reckoning
  (10/s plus haste), Tigereye Brew, and the no-repeat mastery rule.
- `runeModel = { max, perSlot, probes, costs, runeOnly }`: DK runes in the look-ahead.
- `resourcePercentRead`, `resourceAnchors`, `energizeTick`, `resourceLines`: Blood's
  secret Runic Power tracking (clean percent read, insufficient-power clamp, floating
  combat text ticks, Audio Assist line crossings).
- `timeAwareQueue = true`: judge each queued slot at its own future time.

### Cooldowns and charges
- `chargeTrack[Key] = { max, recharge, hasted?, resetAura?, reduce? }`: predicted
  charges, clamped by the clean castable and at-max flags.
- `chargeCdr`: cast-triggered recharge reductions.
- `cooldownTrack[Key] = { base, reduce = { [talentID]=seconds }, window? }`:
  dead-reckoned fixed cooldowns for "Cooldown ≥/≤". `window` means a re-press within N
  seconds doesn't restart it (MM Explosive Shot with Unstable Trigger).
- `cdResets[TriggerKey] = { { target = "Key", talent = id } }`: a cast resets another
  spell's cooldown in the look-ahead. Gate on `API.IsTalentSelected` **only**, because
  `IsKnown` returns true for unpicked talent spells.
- `fillers`: no-cooldown spells that may repeat freely in the queue. Retribution has
  **none** (`fillers = {}`).
- `repeatable`: no-cooldown non-filler spells allowed to repeat (Subtlety Eviscerate,
  Black Powder, Shadowstrike).
- `unusableWhile[Key] = auraID`: in the sim, skip the ability while its aura is simulated
  up (Shadow Dance while Dance is active).
- `usableAfter[Key] = { EnablerKey = true }`: a queued slot may pass a live-unusable flag
  if an enabler was simulated earlier (WDP after RSK/Fists, Shadowstrike after
  Dance/Vanish).

### Auras, stacks and procs
- `auras`: the buff and aura list for the editor picker.
- `spellEffects[Key] = { grant = {...}, consume = {...}, ... }`: what a cast does to
  simulated auras.
- `assumeOnCast[Key] = { [auraID] = seconds }`: assume an aura from a cast, covering CDM
  read lag.
- `auraDurations[auraID] = { base, talents... }`: predicted timers from casts (Zenith,
  Trueshot).
- `auraGainTimers[auraID] = seconds`: seed a timer on the tracked buff's rising edge
  (Devourer Moment of Craving).
- `stackTrack[auraID] = { max, gen = {...}, reset = {...}, aura? }`: predicted stack
  counters (Arms Executioner's Precision, Blood Essence of the Blood Queen).
- `superchargeTrack = { talent, charge = {Key=n}, consume = {Key=true}, persist }`:
  supercharged combo points (Outlaw, Subtlety).
- `stageInfer`, `oppInfer`: Outlaw Roll the Bones stage and Opportunity charge inference
  from combo-point timing.
- `soulTrack`: Devourer soul fragment counters.
- `healthStacks`: Blood Bone Shield count from max-health steps.
- `flash[Key] = cond`: proc-flash the icon when the cond is true.
- `castAliases = { [castID] = baseID }`: cast events that report a different ID.

### Overrides and keybinds
- `overrideReads = true`: read readiness, charges and usable through
  `C_Spell.GetOverrideSpell` (Ret Hammer of Wrath on Judgment).
- `overrideDisplay = true`: show the override's icon and name.
- `knownAlias[sid] = baseSid`: the known-check follows the base (an override spell reads
  not-known outside its window).
- `keybindAlias[sid] = baseSid`: show the base spell's keybind (Moonlight Chakram uses
  Trueshot's).

### UI, tooling and other
- `condTags = { runes = true, nopower = true, ... }`: opt in to tag-gated condition types.
- `condHide = { resourceMin = true, ... }`: hide condition types that don't work for this
  spec.
- `condPresets = { { key, label, clause }, ... }`: named boolean conditions (glow reads,
  predicted stacks).
- `opener`, `openerAoe`, `openerByVariant`, `openerReady`, `openerReadyByVariant`: opener
  sequences and their readiness gate.
- `precombat`: out-of-combat reminders (imbues, self-buffs).
- `sequences[id] = { start, stop, steps, deviations }`: strict sequences referenced by a
  `{ sequence = id }` row.
- `actions[key] = { texture, label, desaturate }`: spell-less action rows ("Target
  Switch").
- `alerts = { { when = cond, text, spell } }`: banner prompts.
- `setup = { { kind = "trackedAura"|"trackedSpell"|"pandemic"|"info", label, spell, hint }, ... }`:
  the `/prio setup` checklist.
- `macros`: recommended macros with Copy buttons in Setup.
- `debug`, `rotationDebug`, `economy`: rows for the debug windows (kinds include `glow`,
  `charges`, `chargeTime`, `predCount`, `resource`, `directAura`, `targetAura`,
  `healthStacks`, `resourceLines`, `energizeTicks`).
- `defaultsRevision = N`: **bump it whenever a shipped default list changes.** Players
  with customized lists get a "defaults changed for <spec>, reset?" prompt for that spec
  only.
- `OnCast = function(P, key, now) ... end`: spec-specific prediction bookkeeping.
- `cdmUnavailable`, `usesPandemic`, `twin`, `dev` and other one-off flags: grep for them in
  Engine.lua before reusing.

## Workflow the user follows for a new spec

This is the pattern every spec since Outlaw followed:

1. **Research** the current 12.1 / 12.1.5 rotation. Icy Veins is the first source; it
   **403s WebFetch**, so use the browser pane. Its per-hero lists are hidden CSS tab
   panels, `rotation_line_preset-1_on` and `-2_on`. Also check Wowhead, Method and Maxroll.
   Watch for Midnight reworks that make older lists wrong (Assassination Crimson Tempest
   became a builder; Subtlety lost Rupture and Symbols).
2. **Tracking first.** The user pastes `/prio tracked` (the CDM dump) and tooltips. Build
   the ID table from those, **not** from Wowhead guesses. Verify with `/prio spells` (is it
   known?) and in-combat `/prio debug` (does it actually read?).
3. Decide **what's readable vs predicted** for each signal the rotation needs. Ask the
   user for mechanic facts.
4. Write the lists (guide-derived first pass), `setup` entries, `condPresets`, debug rows
   and tests.
5. Optionally **validate against top logs** with the Warcraft Logs tooling. Replay the
   pros' decision points through the real engine. See
   [testing-and-tools.md](testing-and-tools.md).
6. The user tunes in game, exports, and sends the list. **That becomes the default**
   verbatim. Bump `defaultsRevision`.
7. Update the spec page in these docs (and optionally the GitHub wiki), CHANGELOG.md and
   Changelog.lua. Release only when asked.
