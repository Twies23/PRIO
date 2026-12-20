# Windwalker Monk (269)

`Spec_Windwalker.lua`, tests in `test_hero.lua` and `test_queue.lua`. The user's character
is **Initiative**. This spec got the most log work of any.

## Hero and modes

- Detection: `IsKnownStrict(Invoke Xuen)` means **Conduit** of the Celestials, otherwise
  **Shado-Pan**. Variant keys are `conduit` and `shadopan`.
- Modes: **ST and AoE only** (`cleaveAt == aoeAt == 3`). Cleave aliases AoE and the
  "Cleave at" slider is hidden.

## Signal reality

- **Chi is discrete and readable**: exact gates. Costs are modelled by `ResourceCost`:
  Fists of Fury 3, or **2 with Harmonic Combo** (talent 1250041). RSK 2, SCK 2, BoK 1,
  WDP 0, RWK 0. **Every spender costs 1 less during Zenith.** All of this is
  log-validated.
- **Energy is secret**: dead-reckoned by `energyModel` at 10/s plus haste, synced out of
  combat and anchored on usability. The user accepts some residual drift. Conditions:
  `energyNearCap`, `energyPctMin/Max`. Tiger Palm also has `affordGate`. Don't propose
  "anchor to UnitPowerPercent".
- **Combo Strikes** mastery: never the same ability twice in a row
  (`spec.comboStrikes`). It's a soft gate, relaxed only to avoid a blank slot.
- **Proc stacks are secret** (Blackout Kick!, Dance of Chi-Ji, Tigereye Brew), so they're
  read via glows as presets: `zenithLit` (Zenith glows at 20 Tigereye), `bokProc` and
  `danceProc`. Default lists **must** use `{ type = "preset:<key>" }`.
- **Zenith**: 2 charges, about 90 s base recharge, with talent `reduce` (Spiritual Focus
  280197 −20 s, Efficient Training 450989 −10 s). `chargeTrack` plus the clean charge
  flags. `spellEffects.Zenith` grants the Zenith and Heart of the Jade Serpent buffs so the
  queue doesn't double-queue Zenith.
- Xuen has a 120 s cooldown (`cooldownTrack`; Xuen's Bond is the only modifier).
- `usableAfter.WhirlingDragonPunch = { RisingSunKick, FistsOfFury }` lets the queue show
  WDP after a simulated enabler.
- Channels (Fists, Celestial Conduit) pay at channel start, so the look-ahead must not
  re-apply their cost. That was the "TP, TP, TP while channeling" bug fixed in 0.10.10.

## Shado-Pan (finalized 0.7.20, the user's lists)

`shadopan_st` has 15 rows. `shadopan_aoe` has 22 rows and is a **Fists-pooling build**:
Tiger Palm and free Energy-Burst BoK bank chi, and spenders gate on `cdNotReady(Fists)` so
they don't rob the pool. Open idea: the pros' **Zenith→Fists** pairing (about 80%) isn't
encoded. The user was offered a "Fists when just cast Zenith" line but didn't decide.

## Conduit (log- and sim-validated, 0.10.2-0.10.15)

Built from three top Conduit M+ logs (Shakyaa, 东海蒂皇, Oshuu, Den of Nalorakk +20/21,
about 1,100 casts each).

- **Burst**: Invoke Xuen, then Zenith on the next GCD, then Fists (free in HoJS), then
  spenders, WDP the GCD it lights, and Celestial Conduit about 13 s in. Zenith is also
  used on its own roughly every 80 s.
- **Decision function**: cooldowns, then free procs (Dance-SCK, BoK!-BoK, RWK), then the
  best castable chi spender (Fists, then SCK in AoE / RSK in ST, then paid BoK), then Zenith
  Stomp on cooldown, then **Tiger Palm only when nothing above is castable AND chi ≤ 4**.
  The pros are GCD-bound, not chi-starved.
- Shipped rules: TP gated `chi ≤ 4 AND (near cap OR chi ≤ 1)`; Zenith after Xuen gated
  `OR(lastCast(Xuen), cdRemainMin(Xuen, 80))`; `zenithChain = AND(cdRemainMin(Xuen,60),
  buffDown(Zenith), chiMax(3))`; the 2-charge Zenith line is `chargesMin(2)` with **no**
  Tigereye wait; the AoE RSK line is the WDP enabler (`AND(cdReady(WDP),
  cdNotReady(Fists))`); Zenith Stomp's "Zenith ending" branch is capped at chi 3; ST SCK
  (Unbroken) sits above RSK; and `wdpGate` keeps WDP from pivoting into the primary
  mid-Fists.
- **Conduit AoE default = the user's 24-row rewrite** (0.10.15) with two fixes from A/B
  testing: row 17 as the guide's AND, and row 6 Xuen = `cdReady(CC)`. The ST list is
  still the long accreted one.
- **Unbroken Rhythm ID** was wrong until 0.10.13 (1296624 became **1297033**). Every
  Unbroken line had been dead.

## Tested and rejected

`nearCapAt` 120 (neutral); holding WDP when Xuen < 20 s; a 1-charge Zenith dump at
Tigereye ≥ 25.

## Notes

The Icy Veins guide puts TP too high (42% precision against the pros vs 88-91% for
PRIO's lists) and has no Xuen or Zenith lines. The user casts Celestial Conduit on the
pull manually. Openers are configurable for both hero trees. CDM IDs differ from log IDs
for HoJS (CDM 443294 vs log 443421) and Tigereye (1261703 vs 1261724). Use CDM IDs. The
exception is the RWK proc: the spec uses 1250554 (the log ID; the CDM shows 1250566) and
it reads correctly. Dance of Chi-Ji 325202, Combo Breaker 137284,
Blackout Kick! 116768, RWK 123904.
