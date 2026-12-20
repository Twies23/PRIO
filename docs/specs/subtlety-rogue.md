# Subtlety Rogue (261)

`Spec_Subtlety.lua`, tests in `tests/test_subtlety.lua`. Added in **1.1.0** (Oct 18). The
user runs **Trickster**.

## Hero

`IsKnownStrict(Unseen Blade 441146)` means Trickster, otherwise Deathstalker (detection
also uses Mark for Death 1293340). Deathstalker lists are guide-derived (Icy Veins
12.1.5) and untested. The Deathstalker aura IDs are unverified on Sub.

## 12.1 shape

No Rupture, no Symbols of Death, no Shuriken Tornado in the rotation. Shadow Blades (90 s)
with two Shadow Dances inside it, Secret Technique each Dance, finishers at 6+ CP (max 7).
SnD is maintained by Cut to the Chase. Energy isn't managed (`softPowerUsable`; Thistle Tea
via the auto-cast talent).

## Trickster default (1.2.1 onwards: the user's list, used for ST and AoE as the base)

Stealth (`notStealthed`), Shadowstrike (Stealth buff), Shadow Blades (Dance ready),
Goremaw's Bite (Dance ready), Shadow Dance (6+ CP AND ST ready), Shadow Dance (6+ AND
Blades up), Vanish (≤ 2 CP), Secret Technique (6+ AND in Dance AND supercharge ≥ 1),
Eviscerate (6+), Shadowstrike (in Dance), Backstab (not in Dance). The 1.2.2 change: an
Eviscerate at 6+ starts a missing SnD before the cooldowns, and Vanish waits until Dance
ends. The 1.3.1 AoE list keeps the same cooldown block, then Coup de Grace when up, Black
Powder at 6+ (always with Potent Powder, otherwise at 3+ targets), Eviscerate on exactly 2
targets without Potent Powder, and Shuriken Storm as the builder. 1.3.2 fixed the Coup de
Grace condition on line 10 to use a preset.

## Signal reality and engine features first used here

- **Coup de Grace** is an Eviscerate override (441776) after 4 Unseen Blade strikes. It's
  read with `overrideActive`, and `overrideDisplay` shows the CdG and Gloomblade icons.
- **Supercharger** (470347): Shadow Dance supercharges 2 CP, and each Eviscerate, Secret
  Technique or Black Powder consumes one. `superchargeTrack` with `persist = true` (a
  pre-pull Dance carries into the fight).
- `repeatable = { Eviscerate, BlackPowder, Shadowstrike }`: before this, no finisher could
  appear twice in a queue.
- `ResourceDelta`: with Ancient Arts, a finisher refunds to max. Shadowstrike +2, Backstab
  +1, Storm +1 per target, Premeditation (after Vanish or Stealth) fills to max, Shadow
  Blades doubles.
- `usableAfter`: Shadowstrike after Dance, Vanish or Stealth.
- **Shadow Dance**: 2 charges, flat 20 s recharge, not hasted (`chargeTrack`).
  `unusableWhile.ShadowDance = Dance buff`, so the queue never shows Dance then Dance. The
  user chose this over editing the list, because the Dance buff duration is hasted.
- `cooldownTrack`: Shadow Blades 90, Vanish 120.
- Recommended macros (in Setup, with Copy buttons): Powder+Coup, Blades+Trinkets, Shadow
  Tea.

## Key IDs

Eviscerate 196819, Secret Technique 280719, Shadow Dance 185313 (buff 185422), Shadow
Blades 121471, Goremaw's Bite 426591, Backstab 53 (Gloomblade 200758), Shadowstrike
185438, Shuriken Storm 197835, Black Powder 319175, Vanish 1856, Stealth 1784, SnD
315496, Silent Storm 385722, Shadow Techniques 196912, Premeditation 343160, Ancient Arts
1268932 (buff 1269163), Coup de Grace 441776.

## Open items

The Vanish `cpMax(2)` gate is PRIO's own choice. The Trickster pre-Dance setup isn't
modelled. `GetUnitChargedPowerPoints` could read supercharge directly (not tried). It's
unknown whether Dance triggers Premeditation.
