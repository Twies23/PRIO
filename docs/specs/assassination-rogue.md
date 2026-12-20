# Assassination Rogue (259)

`Spec_Assassination.lua`, tests in `tests/test_assassination.lua`. Added in **0.10.16**
(Oct 12). Simulator: `tools/sim.py` + `tools/sim.lua`. Both hero trees ship as separate
lists. **Waiting for the user's in-game rework** (the same flow as Trickster).

## Hero

`IsKnownStrict(452536 Hand of Fate)` means Fatebound; `IsKnownStrict(1293340 Mark for
Death)` means Deathstalker; the **fallback is Fatebound**. The guides disagree on which
tree is best, so the user picks.

## 12.1 reworks that break any older list (all log-confirmed)

1. **Crimson Tempest (1247227) is a BUILDER**: 60 Energy, +1 CP, no CP cost. Keep it
   **out of `spec.finishers`**.
2. **Slice and Dice is cast once**, then maintained by Envenom (Cut to the Chase). It's a
   single `buffDown` opener-style line.
3. **Caustic Spatter** moved onto Envenom and Kingsbane, so there's nothing to gate.
4. Deathmark no longer duplicates bleeds (+75%, 16 s, 2 min). **Deathstalker's Mark is
   applied by Garrote**, not Ambush. "Fatal Intent" doesn't exist in 12.1.

## Signal reality

- Combo points are clean, **max 7**. Energy is secret (`softPowerUsable`). Energy pooling
  and Envenom chaining **can't be modelled**.
- **`noPower(Mutilate)` (50 Energy) means "Energy < 50"**, which is how Thistle Tea is
  gated. That made `noPower` / `hasPower` general conditions (they fail closed).
- **DoTs on target** (Garrote 703, Rupture 1943) are read from the CDM ability icon's
  `wasSetFromAura` plus the pandemic hooks. This is the 0.10.26 read model, which came out
  of this spec's tracking bug. See [the API doc](../wow-12.1-api-constraints.md#cooldown-manager-cdm-frame-read-model-since-01026).
- Deathstalker's Mark 457052 and Darkest Night 457058: presence only.
- Scent of Blood (CDM 381799) gains 4 stacks per bleeding target and **caps at 20**, so
  Crimson Tempest stops at `stacksMax(SCENT, 16)`.

## List logic highlights

- Deathstalker: re-Garrote when the Mark is **down** (above the routine pandemic refresh).
  Rupture is gated `buffDown(DarkestNight)`. Shiv is single target only. The Darkest Night
  loop is Envenom at full CP.
- Fatebound: no coin-flip conditions (you have zero control). Shiv is **last** (about a 1%
  DPS loss for Fatebound). Logs show Deathstalker cast Shiv 31 times vs 14 and 19 for the
  Fatebound players.
- Approximations: the Crimson Tempest to Fan of Knives handoff is a proxy (`cpMax(2)` /
  `cpMax(4)`, enemies ≥ 2), and the Improved Garrote snapshot is unreadable (only the IG
  window is). Ambush is omitted (zero casts in the logs). Mark for Death is pickable but
  not in the list.

## Key IDs (CDM IDs are authoritative)

Mutilate 1329, Garrote 703, Rupture 1943, Envenom 32645, Deathmark 360194, Kingsbane
385627 (buff 394095), Fan of Knives 51723, Crimson Tempest 1247227, SnD 315496, Mark for
Death 1293340 (off GCD), Shiv 5938, Vanish 1856, Improved Garrote 381632, DS Mark 457052,
Darkest Night 457058, Lingering Darkness 457056, Thistle Tea 1298826, Scent of Blood
381799, Caustic Spatter 421975, Amplifying Poison 383414 (weapon buff 381664), Deadly
Poison 2823 (weapon) / 2818 (DoT), Momentum of Despair 457067, Cold Blooded Killer 382245.
Log IDs differ: Darkest Night 457280, Scent 394080 and others.

## Lessons from this spec

- 0.10.16 shipped with `name` instead of `label`, which broke Options. That's why
  `tests/test_spec_contract.lua` exists.
- The Garrote tracking session is the reason for the "read reference addons before
  guessing" rule.

Sources: Icy Veins (browser pane; per-hero lists in hidden tabs), Wowhead 12.1.0, Maxroll
12.1.5, and logs VHRPMJNnBZhCTAY8, Z7WpDarfthvxTj4H, WY3Bhvg8DC7HTpKM.
