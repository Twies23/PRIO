# Outlaw Rogue (260)

`Spec_Outlaw.lua`, tests in `test_outlaw_stage.lua`, `test_outlaw_opportunity.lua` and
`test_outlaw_supercharge.lua`. **Trickster is finalized** ("Trickster done", 0.4.11).
Fatebound is a **clone of Trickster** waiting for the user's rework.

## Hero and modes

- Detection: `IsKnownStrict(441146 Unseen Blade)` means Trickster, otherwise Fatebound.
  TODO: a positive Fatebound keystone. Harmless while the lists are identical.
- Modes ST and AoE. AoE is the core list plus two Blade Flurry lines after Stealth.

## Signal reality

- **Combo points are discrete and readable**: exact gates. Max 7 on the meta build.
- **Energy is secret** and **not pooled** (Icy Veins: Outlaw doesn't pool, Sinister Strike
  is the baseline filler). `softPowerUsable` keeps spenders visible when only short of
  energy. No energy model.
- `finishers = { Dispatch, BetweenTheEyes, SliceandDice }`: `GetSpellPowerCost` reports a
  finisher's cost as the **max**, so the cost gate clamps it to 1 (fixed 0.4.8). Killing
  Spree is also a damaging finisher for supercharge.
- **Roll the Bones (12.1 rework)**: one named buff whose identity is its stage: One of a
  Kind 1214933 (1), Double Trouble 1214934 (2), Triple Threat 1214935 (3), Jackpot
  1214937 (4). The effects are cumulative. **The tier is unreadable** by every path (see
  [the API doc](../wow-12.1-api-constraints.md)). All four alias to the one CDM bar
  (1214909), so `IsAuraActive` means only "a roll is up".
- **Stage inference from combo-point timing** (0.3.16 / 0.3.18, `spec.stageInfer`). After
  Sinister Strike, the **first** CP bump is the first strike plus the stage bonus: +1
  means stage 1, +2 means stage 2+. Detection is by **order**, not a millisecond cutoff
  (the instant lands at 0-120 ms, the double strike at 200-330 ms, window 0.6 s). This sets
  the `rtbStage2` predicted flag. Stage 3+ can't be told apart from 2. Reroll =
  `OR(buffDown(RtB), predFalse("rtbStage2"))`.
- **Opportunity** (279876) count 0/3/6 (`spec.oppInfer`, 0.3.17): the **delayed** CP bump
  is a reliable double strike, which means one Opportunity proc (+3 with Fan the Hammer,
  cap 6). Pistol Shot spends 3. It's glow-anchored: glow off means 0, glow on at 0 means at
  least the gain. **Never read the count from the CDM** (it renders max charges, the
  "phantom 6" that overcapped CP).
- **Keep It Rolling** isn't auto-cast. Originally an alert ("2 or better detected, extend
  if 3 or Jackpot"). Since Sep 9 the **Roll-Keeper mask** has replaced it: native
  `AuraContainer` slots overlaid on the primary icon, which Blizzard lights on Triple
  Threat or Jackpot. It's display-only and can't feed the queue.
- **Supercharger** (talent 470347): Adrenaline Rush supercharges 2 CP, and each damaging
  finisher consumes one. It's a generic `superchargeTrack` since 1.2.0. Conditions are
  `superCharge*`.
- Fang Strike 1301405 (4-set): the next Dispatch is empowered. Its lines are inert
  without the set.
- `Stealth` 1784 is unusable in combat, so it only shows before the pull.

## Default list (both trees, 0.4.10 / 0.4.11)

Stealth (ST: `notStealthed`), RtB (reroll), Preparation (BtE / AR / KS on cooldown), AR
(cp ≤ 2), BtE (supercharge ≥ 2 AND cp ≥ 6), Killing Spree (supercharge ≥ 1 AND cp ≥ 6),
Killing Spree (`AND(buffUp(AR), cdDown(AR))`), Dispatch (Fang Strike), Blade Rush, BtE
(cp ≥ 6), Dispatch (cp ≥ 6), Sinister Strike (**Deal Fate** 454419 talented AND good roll
AND cp = 1, so inert on Trickster), Pistol Shot (Opportunity ≥ 6), Pistol Shot (glow AND
cp ≤ 3), Sinister Strike (cp ≤ 5). Opener (Icy Veins): AR, RtB, SnD, Blade Rush, SS, BtE.

## Key IDs

Sinister Strike 193315, Pistol Shot 185763, Dispatch 2098, Between the Eyes 315341, Roll
the Bones 1214909 (not 315508), Slice and Dice 315496 (not 5171), Blade Flurry 13877,
Blade Rush 271877, Adrenaline Rush 13750, Killing Spree 51690, Keep It Rolling 381989,
Preparation 1277933, Opportunity 279876, Loaded Dice buff 256171 (talent 256170), Unseen
Blade 441146, Flawless Form buff 441326 (talent 441321), Fan the Hammer 381846,
Supercharger 470347, Deal Fate 454419, Zero In 1259486, Escalating Blade 441786.

## History notes

On Aug 30 someone reported Outlaw "stuck on Sinister Strike" in keys. The investigation
pointed at the Cooldown Manager setup (an EllesmereUI user had CDM tracking configured)
rather than PRIO logic. The reviewed reference addons were RogueFlow v2.0.6,
RollTheBonesSlots 0.1.2 and the wago WeakAura p9LMRkEwr. None of them reads the tier
either.
