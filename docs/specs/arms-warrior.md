# Arms Warrior (71)

`Spec_Arms.lua`, tests in `test_arms_hero.lua`, `test_arms_stacks.lua` and
`test_arms_execprec.lua`. Played by the user's friend Hugo. Tuned for **Slayer**.
**Colossus is parked** on older defaults (about 1% of players). Don't rebuild it unless
asked.

## Hero and modes

- Detection: `IsKnownStrict(436358 Demolish)` means Colossus, otherwise Slayer.
- Modes: **ST, AoE, ST (Exec)** (`executeMode = { st = "st_execute" }`). The AoE list is
  used at any target health (AoE Exec was removed in 0.10.34 / 1.0). `cleaveAt = aoeAt = 2`;
  the user sets "AoE at" in Behavior.
- **Execute range** is inferred: Execute (163201) is usable only in range or on a Sudden
  Death proc, so "usable without the glow" means in range. It's latched through rage dips
  (`executeHold = 4` s) and cleared on target change or combat end.

## Signal reality

- **Rage is secret**, so `softPowerUsable` applies: rage-starved spenders stay in the
  queue, **dimmed**. Execute above 35% without Sudden Death stays filtered.
- **Proc glows** (clean) stand in for secret stacks. Execute glowing means **Sudden
  Death**. Bladestorm glowing means **Imminent Demise at 3**. Cleave glowing means
  **Collateral Damage at 3**. They're exposed as presets (`suddenDeath`, `immDemise3`,
  `immDemiseLt3`, `collateral3`, …). The Sudden Death (2) preset reads the CDM icon count
  and fires only if that's readable, which it isn't in combat.
- **Executioner's Precision**: no glow. Predicted by `stackTrack`: +1 per Execute (cap 2),
  reset by Mortal Strike. **Talent 386634, buff 386633.** The count is also reset when the
  tracked buff reads missing. Before 0.10.29 every EP line was dead because Execute
  **casts as 281000**, not 163201, which is why `castAliases` exists. Slayer Bladestorm
  casts as **446035** (listed 227847).
- **Bladestorm** is a lockout (`lockout = { key = "Bladestorm", dur = 4.5, aura = buff }`).
  During it the strip shows what to press when it ends. The game doesn't report it as a
  channel.
- Rend and the Colossus Smash debuff: CDM presence plus pandemic. Rend remaining isn't
  predicted (it's per target).
- Cleave has a hasted cooldown (unless talented), so it's single-use in the look-ahead.
  Crushing Combo free Cleaves aren't modelled.

## Default list shape (Slayer, 1.0)

- **ST**: Cleave when Rend is missing or Colossus Smash is ready, Avatar with CS,
  Colossus Smash, Execute right before Bladestorm (under 3 Imminent Demise, CS up),
  Bladestorm in CS, Execute on Sudden Death, Heroic Strike, Mortal Strike, Overpower,
  Cleave to reapply Rend, Slam.
- **AoE**: Sweeping Strikes, Cleave for Rend, Avatar with CS, CS, Cleave at 3 Collateral
  Damage, Bladestorm, Execute on Sudden Death, Cleave, Overpower, Execute, Mortal Strike,
  Heroic Strike, Slam.
- **ST (Exec)**: Avatar with CS, CS, Heroic Strike, Bladestorm in CS, Mortal Strike at 2
  EP, Execute on Sudden Death, Overpower, Execute.
- The user later edited lists from a log review (Oct 14), so check the file for the
  current rows. Openers are per mode, in the user's order.

## Log findings (Oct 14; five top Ula'tek logs plus a Planckwar/Gorillaz report)

Pros spam Mortal Strike every GCD inside Bladestorm, play single target at 2 targets
(Cleave wins at 3+), make Avatar wait for Colossus Smash, prefer Execute over Overpower in
range, and prefer Heroic Strike over Mortal Strike (81%). Proc-less Executes always landed
on targets under 35%. Log aura IDs: Sudden Death 52437, Imminent Demise 445606, Heroic
Strike proc "Master of Warfare" 1269391, CS debuff 208086, Rend 388539. A replay tool
(since deleted) showed a candidate list doubling agreement with the pros (26.5% to 53%).

## Key IDs

Mortal Strike 12294, Overpower 7384, Execute 163201 (cast 281000), Slam 1464, Cleave 845,
Bladestorm 227847 (Slayer cast 446035), Colossus Smash 167105, Warbreaker 262161, Rend
772, Avatar 107574, Sweeping Strikes 260708, Demolish 436358, Storm Bolt 107570, Charge,
Champion's Spear 376079, Ravager 228920, Thunderous Roar 384318, EP talent 386634 / buff
386633.

## Setup

Track Rend and the Colossus Smash debuff in the CDM. The Rend pandemic alert is optional.
The glow-based procs need nothing.
