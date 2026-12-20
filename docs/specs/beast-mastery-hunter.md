# Beast Mastery Hunter (253)

`Spec_BeastMastery.lua`, tests in `tests/test_bm.lua`. Rebuilt from a stub on Aug 30-31.
**Stable and "done"** for **Pack Leader** (the user's tree). Dark Ranger is a solid but
less-tested default.

## Hero and modes

`IsKnownStrict(471876 Howl of the Pack Leader)` means Pack Leader, otherwise Black Arrow
466930 means Dark Ranger. **ST and AoE only** (`cleaveAt == aoeAt == 2`).

## Signal reality

- **Focus is secret**, so `softPowerUsable` applies: unaffordable Kill Command, Cobra
  Shot and Wild Thrash show **dimmed** (the user asked for dimmed rather than hidden).
- **Charges** (Barbed Shot, Kill Command with 2 via Alpha Predator): the count is exact
  from `ChargeState`. At max is the clean flag. Below max, **charge-aware `IsReady`** means
  ≥1. **Not `IsSpellUsable`**, which reads true at 0 charges (fixed 0.5.10). **Recharge
  time is fully secret in combat** (duration objects and cooldown fields come back blank),
  so "don't overcap" gates on `chargesMin(2)`, not a timer. Haste-scaled prediction
  (`chargeTrack.hasted`, `chargeCdr`) remains for the look-ahead and out-of-combat only.
- **Howl of the Pack Leader is ready** when the **Kill Command button glows** (clean).
- **Frenzy** (272790) is on the pet, so the player-only CDM can't see it. It's kept up
  indirectly by spending Barbed Shot before 2 charges.
- **Beast Cleave is 115939** (TrackedBar), not 268877.
- **Hunter's Mark 257284** shows as a TrackedBuff and is maintained with a
  reapply-when-down line. It's unverified whether the read is per target.
- **Bestial Wrath**: `cooldownTrack` base 90, The Beast Within (231548) −60 s, so 30 s.
  The "BW soon" condition is `cdRemainMax(BestialWrath, X)`.
- **Nature's Ally has two IDs**: talent node **1273126** (use for talent conditions) and
  buff **1273145** (the next KC +30%; unverified). Lesson: talent dropdowns use **node**
  IDs.
- **Cobra Fang** 1299389 (4-set) stacks to 4, then spend Cobra Shot. Inert without the
  set (the user didn't have it).
- Pet check: `CallPet` (883) on `petMissing` and `RevivePet` (982) on `petDead` sit at the
  **top of all lists**. These are visible and editable rows, not the hidden engine hook
  that was briefly built in 0.5.16 and removed.

## Lists

The empowered Kill Command line keys on `buffUp(Nature's Ally 1273145)` with a plain
`usable(KC)` fallback below it. Gating the primary spender on a proc needs a fallback, or
it never fires. Wild Thrash (1264359, replaces Multi-Shot, 35 Focus, 8 s) grants Beast
Cleave.

## Key IDs

Cobra Fang 1299389, Nature's Ally 1273145 / 1273126, Howl 471876, Wild Thrash 1264359,
Beast Cleave 115939, Wailing Arrow 392060, Black Arrow 466930, Hunter's Mark 257284, Call
Pet 883, Revive Pet 982, Mend Pet 136. Passives: Dire Summons 472352, Pack Mentality
472358, War Orders 393933, Barbed Scales 469880, The Beast Within 231548, Killer Cobra
199532, Master Handler 424558, Soul Drinker 469638, Ebon Bowstring 467897.

## Open

Withering Fire (471877) is unverified. The Deathblow aura is unknown (read via the Black
Arrow glow). Whether the Hunter's Mark read is per target. Nature's Ally buff ID.
