# Conditions reference

Conditions live in `Engine.lua` (`PRIO.Cond`). `Cond.types` is the editor's menu (in
order), and `EvalClause` is the evaluator. `Cond.ClauseStatus` and `Cond.RowStatus`
produce the editor's live pass, fail and unreadable dots. `Cond.TypesForSpec(spec)`
filters by tag and `condHide`. `Cond.TrackedSpells(spec, type)` restricts the spell
dropdown for "tracked-only" kinds.

## Shape

```lua
cond = nil                                         -- always
cond = { type = "cdReady", spell = 191634 }        -- single clause (spell nil = the row's own spell, "Self")
cond = { type = "resourceMin", v = 5 }             -- valued clause
cond = { op = "and", clauses = { c1, c2, { op = "or", clauses = {...} } } }   -- nested groups
cond = { type = "preset:suddenDeath" }             -- named preset from spec.condPresets
```

## Fail-open vs fail-closed (the important part)

- **Default: fail OPEN.** If a read is unreadable or secret, the clause passes, so a secret
  never blanks the strip. In the editor that shows as an **amber dot**.
- **Exceptions that fail CLOSED** (never fire on a bad read), chosen because a false
  positive would spam something:
  - `buffActive` / `debuffActive` on an **untracked** aura return **false**.
  - `buffMissing` on an untracked aura returns **true**, so a row like "Rend missing"
    spams when Rend isn't tracked. That's why the Setup checklist matters.
    `buffMissingConfirmed` fires only on a clean "absent".
  - `noPower` / `hasPower`, `resourceReadMin`, `resourceLineMin`, `runesMin/Max`,
    `soulsGroundMin`, `soulsHeldMin`, `hsLost*`, `healthPulse`, `lowHealth`,
    `assistSuggests`, `tgtAura` / `tgtAuraMissing`, `overrideActive`, `iconCount*`, and
    stack conditions when the count is unknown (Blood Bone Shield before it's anchored).
- Untracked-but-referenced "Has buff" lines are inert by design. For example the 4-set
  lines (Fang Strike, Cobra Fang) do nothing until the set is equipped and the buff
  tracked.
- A gotcha found by tests: a `sed` global replace on
  `if not API.IsTracked(sid) then return X end` hits **both** `buffActive` (false) and
  `buffMissing` (true). Don't normalize them.

## Editor types (`Cond.types`)

| Value | Label | Notes |
|---|---|---|
| `buffActive` / `buffMissing` | Has buff / Missing buff | CDM presence. Cross-spell (any aura). |
| `buffMissingConfirmed` | Missing buff (confirmed) | Only a clean absent read (1.4.0). |
| `debuffActive` / `debuffMissing` | Enemy has debuff / missing debuff | CDM frame for the target debuff. |
| `cdReady` / `cdNotReady` | Off cooldown / On cooldown | Clean `isActive` / `isOnGCD`. Cross-spell. |
| `talentYes` / `talentNo` | Talent selected / not | Keyed by talent **node** spell ID. |
| `lastCast` / `lastCastNot` | Just cast / Didn't just cast | Override-aware. Sees the simulated previous pick in queued slots. |
| `refreshable` | Is refreshable (missing or pandemic) | Was "In pandemic" before 1.0. |
| `moteUp` / `moteDown` / `skStacks` | MotE up/down, SK stacks ≥ | Elemental (tag `ele`). |
| `stacksMin/Max/Eq` | Buff stacks ≥ ≤ = | **Tracked-only**: offered only for auras the spec models. |
| `chargesMin/Max/Eq` | Charges ≥ ≤ = | Tracked-only. |
| `chargesFull` / `chargesRecharging` | At max charges / Recharging | Clean `isActive` flag. Look-ahead aware. |
| `auraRemainMin/Max` | Buff time left ≥ ≤ | Tracked-only (`auraDurations`, `auraGainTimers`). |
| `cdRemainMin/Max` | Cooldown ≥ ≤ | Tracked-only (`cooldownTrack`). |
| `chargeTimeMin/Max` | Next charge ≥ ≤ (s) | Predicted. Unreliable in combat (recharge is secret). |
| `resourceMin/Max/Eq` | Resource ≥ ≤ = | Exact for discrete resources, a prediction for secret ones. |
| `resourceReadMin` | Resource ≥ (read only) | Only on a real read (1.4.0). |
| `resourceLineMin` | Resource above (audio line) | Audio Assist line crossing. Blood RP. **Unreleased.** |
| `usable` / `notUsable` | Usable / Not usable | Live usable flag. |
| `assistSuggests` | Blizzard suggests | `C_AssistedCombat`. Primary only. **Unreleased.** |
| `healthPulse` | Health under audio pulse % | Audio Assist health pulse. **Unreleased.** |
| `lowHealth` | Low health (screen flash) within N sec | `LowHealthFrame`. **Unreleased.** |
| `noPower` / `hasPower` | Can't afford / Can afford | Tag `nopower`. The probe spell's cost is the threshold. |
| `enemiesMin/Max/Eq` | Enemies ≥ ≤ = | Nameplate count. |
| `energyNearCap` / `energyNotNearCap` / `energyPctMin/Max` | Energy … | Tag `energy` (Windwalker model). |
| `oppStacksMin/Max/Eq` | Opportunity ≥ ≤ = | Tag `outlaw`. Predicted 0/3/6. |
| `superChargeMin/Max/Eq` | Supercharged CP | Tag `supercharge`. |
| `stealthed` / `notStealthed` | Stealthed / Not | Tag `stealth`. |
| `hsLostMin/Max` | Bone Shield lost (5s) | Tag `healthstacks`. Melee pressure. **Unreleased.** |
| `runesMin/Max` | Runes ≥ ≤ | Tag `runes`. |
| `petMissing` / `petDead` / `petActive` | Pet state | Tag `pet`. |
| `soulsGroundMin/Max`, `soulsHeldMin/Max` | Ground / collected souls | Tag `devourer`. |

## Evaluated but not in the picker (use via presets)

`glowing` / `notGlowing` (proc glow), `predStackMin` / `predStackMax` (predicted counters),
`predTrue` / `predFalse` (named predicted flags such as `rtbStage2` or `chakramUsed`),
`overrideActive` (`{spell=base, v=overrideID}`, for example Coup de Grace or Vampiric
Strike), `iconCountMin/Max` (the number drawn on a CDM icon, when readable), `tgtAura` /
`tgtAuraMissing` (target aura API, effectively dead in combat), `inExecuteRange` /
`notExecuteRange` (Arms latch), and `mote`.

## Presets (`spec.condPresets`)

A preset is `{ key, label, clause }`. It shows in the editor by label, and rows store
`{ type = "preset:<key>" }`. Use presets for any glow or predicted signal so players never
need to know that "Execute glowing" means Sudden Death. Examples: Arms `suddenDeath`,
`immDemise3`, `collateral3`. Windwalker `zenithLit`, `bokProc`, `danceProc`. Outlaw
"Coup de Grace ready". Ret "Divine Arbiter proc", "Art of War proc". MM "Chakram
available". Blood `ossuaryUp`.

## Editor behavior notes

- The spell dropdown's `target` decides which list it draws from: `buff` (auras),
  `ability` (castables) or `duration` (auras with a tracked duration).
- **Tracked-only kinds** (duration, stacks, charges, cooldown) list only the targets the
  spec actually models. When there are none, the row says "none are tracked for this spec"
  (1.3.4). This came out of the Condition Test run.
- `=` operators exist for discrete counts only. Time and percent types stay ≥ / ≤.
- Pass and fail dot colors must **not** take the class color (a bug fixed in Nov).
