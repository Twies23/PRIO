# Devourer Demon Hunter (1480): experimental

`Spec_Devourer.lua`, tests in `test_devourer_cdreset.lua`, `test_devourer_souls.lua` and
`test_devourer_meta.lua`. Built Aug 27-30. The user said "Devourer I'm figuring out", so
treat the lists as **work in progress** and don't change the defaults unless they send
lists.

## Structure

- **Hero split**: Annihilator when Voidfall (1253304) is learned, otherwise Void-Scarred
  (key passive Voidsurge 452402). Both start from the same four lists.
- **Four-mode phase overlay**: `st`, `st_meta`, `aoe`, `aoe_meta`.
  `spec.phaseMode = { st = "st_meta", aoe = "aoe_meta" }`, with `phaseActive` reading the
  **Void Metamorphosis form buff 1217607** from the CDM. Meta modes are swapped in
  automatically and hidden from the mode bar. `cleaveAt == aoeAt == 2`.
- **Strict sequence** `vs_aoe_meta` (Void-Scarred inside-Meta AoE): Eradicate, Void Ray,
  [Reaper's Toll, VR (Voidstep), Pierce], [… Predator's Wake], Eradicate, Devour, Void
  Ray. It starts on `activeHero == "voidscarred"`. Off-sequence casts don't end it by
  default (defensives and interrupts are safe); `deviations = N` ends it after N. This
  feature is general and has an in-game editor.

## Signal reality

- **Fury is secret**, so `softPowerUsable`. Risk: if Void Meta's 50-soul requirement reads
  as `insufficientPower`, it could surface early. Check with `/prio usable`.
- **Collected souls** (0-50, progress to Meta) read clean from aura **1225789**'s stack
  count. Inside Meta the counter pivots to **Collapsing Star 1227702** (30 is the
  breakpoint). `spec.soulTrack` handles it. The conditions are `soulsHeld*`.
- **Ground souls** (0-10, count secret) use the **user's counting rules**: Consume and
  Devour +2, Void Ray +4, Collapsing Star +5, Void Meta +5, Reap and Cull −4, Eradicate
  clears to 0. It's anchored to 0 when the "souls on ground" boolean (1245577) reads false,
  clamped 0-10, and the `soulsGround*` conditions fail closed. Breakpoints are Reap/Cull at
  4 and Eradicate at 10.
- `cdResets` (talent-gated with `IsTalentSelected` only): Moment of Craving 1238488 (Void
  Ray resets Reap), Mass Acceleration 1256295 (Void Meta resets Reap), Violent
  Transformation 452409 (Void Meta resets Voidblade and The Hunt; The Hunt resets Soul
  Immolation).
- Cull charges with Second Helping (1239537): `chargeTrack.Cull = {max 2, recharge 8}`.
  In Meta, Cull fires on `OR(soulsGround(4), chargesMin(Cull, 2))`.
- Moment of Craving (1238488) has an 8 s timer seeded on its rising edge
  (`auraGainTimers`), plus a preset to dump it before it expires.
- The Hungering Slash (1239519) window comes from Voidblade or The Hunt and grants
  Voidstep (1239520). This is modelled with `spellEffects` and `assumeOnCast`.
- **Soulburst** (2-set, 1297432) is read from the **Consume glow** (the Devour glow in
  form): a top line plus a flash.

## Key IDs

Reap 1226019, Void Ray 473728, Soul Immolation 1241937, Void Meta cast 1217605 / form
1217607, Voidblade 1245412, Void Nova 1234195, Throw Glaive 185123, Consume 473662, The
Hunt 1246167, Hungering Slash 1239519, Reaper's Toll 1245470, Pierce the Veil 1245483,
Predator's Wake 1259431, Eradicate cast 1225826 (buff 1226033), Cull 1245453, Devour
1217610, Collapsing Star 1227702, Voidstep 1239520, Voidsurge 1246160.
