# Blood Death Knight (250): PRIO's first tank

`Spec_Blood.lua`, tests in `tests/test_blood.lua` (the largest suite). Added in **1.4.0**
(2026-11-26), with heavy **unreleased** work from Nov 28 to Dec 1 (see
[open-questions.md](../open-questions.md#unreleased-work-in-the-working-copy)).
`defaultsRevision = 7`.

## Hero trees

- **San'layn** (default; about 97% of top keys, and the user's build). Uses the
  **user's tuned 15-row list** for both ST and AoE.
- **Deathbringer**: Method's 12.1.5 list, built from shared named rows. **Untested in
  game.** Reaper's Mark goes before DRW.
- Detection: `IsKnownStrict(439843 Reaper's Mark)` means Deathbringer, otherwise San'layn.
- Modes: ST and AoE (`cleaveAt == aoeAt == 3`). Both variants use one list for both modes.

## Tank scope (the user's call)

The queue carries the rotation plus the two rotational tank jobs: **Bone Shield upkeep**
and **Death Strike spending**. Big defensives (Icebound Fortitude, Anti-Magic Shell) are
left to the player and aren't in the defaults. Rune Tap no longer exists. The exception is
**Vampiric Blood on cooldown** in San'layn: Red Thirst brings it back every 35-45 s and it
boosts Death Strike. **Gift of the San'layn comes from Dancing Rune Weapon** (tooltip
434152), not Vampiric Blood. During DRW, Heart Strike becomes Vampiric Strike. Death
Pact (48743) is in the picker but not the lists.

## San'layn default list (current, unreleased version)

1. Dancing Rune Weapon (on cooldown)
2. Blood Boil: DRW up AND just cast DRW (DRW entry)
3. Death's Caress: Bone Shield refill at 5, OR Bone Shield ≤ 5 s left
4. Marrowrend: refill AND Death's Caress on cooldown
5. Death and Decay: Crimson Scourge proc
6. Death and Decay: not standing in DnD
7. Blood Boil: Boiling Point proc OR at max charges
8. Blood Boil: 1 charge AND next charge ≤ 2 s
9. Vampiric Blood (on cooldown)
10. Death Strike: **Blizzard suggests** (Assisted Combat sees RP at about 90)
11. Heart Strike: runes ≥ 4 (keep 3 recharging)
12. Death Strike (whenever affordable)
13. Vampiric Strike (disabled; Heart Strike rows cast it through the override)
14. Heart Strike: Ossuary up
15. Blood Boil

## Signal reality

- **Runes** are a discrete count, read via `UnitPower` and per-rune `GetRuneCooldown`. One
  read gave 6/6 at 0 runes in 12.1, so reads are **cross-checked against probes**: Heart
  Strike (1 rune) and Marrowrend (2) read "on cooldown" when you can't pay, and a read that
  contradicts them is dropped for the session. Three runes recharge at once. The
  conditions are `runesMin` / `runesMax`.
- **Runic Power is secret.** The layers, best first:
  1. `UnitPowerPercent` × max (`resourcePercentRead`). This is a real read when it works,
     and only that may fire "Resource ≥ (read only)".
  2. **Audio Assist line crossings** (`resourceLines`). "Say Your Runic Power: Every N%"
     at volume 0 and throttle 0 fires exactly when RP crosses a line. A Death Strike at
     that moment means down, otherwise up. The condition is "RP above (audio line)"
     (`resourceLineMin`). Every 30% puts the top line at 87.5 RP, close to the 90
     breakpoint. Jumps across several bands are resolved by picking the band the estimate
     is in. Set it up with `/prio audiosetup`.
  3. **Floating combat text energize ticks** (`energizeTick`): each RP gain fires
     `COMBAT_TEXT_UPDATE` with a secret amount. Lone ticks are Runic Attenuation (+3).
     Heartbreaker gives +2 per target hit, so the tick count tells how many targets a
     Heart Strike hit.
  4. A cast-based estimate (about +10 per rune spent, Death Strike −40, or −35 with
     Ossuary), clamped by Death Strike's clean insufficient-power flag
     (`resourceAnchors`). It's for the look-ahead only. **Over-anchoring caused drift**,
     and `/prio resourcedebug` shows an unanchored "casts + ticks only" row for
     comparison.
  - The "Resource ≥ / ≤ / =" steppers are hidden for Blood (`condHide`).
- **Bone Shield** (keep ≥ 5, cap 12). Four strict reads:
  1. The Bone Shield bar is cleanly absent: rebuild.
  2. **Ossuary (219788)** is up exactly when Bone Shield is at 5+, so "Bone Shield up, Ossuary
     cleanly absent" means below 5.
  3. A cast-seeded 30 s duration timer: refresh at ≤ 5 s.
  4. **The exact count from max health** (`healthStacks`, unreleased). Foul Bulwark
     (206974) gives +1% of base max health per charge, and each charge produces one
     `UNIT_MAXHEALTH`. Gains: Marrowrend +3, Death's Caress +2, DRW +5, Death Grip and
     Gorefiend's Grasp +1 each (Bone Collector, even with nothing pulled). There are more
     during DRW (the weapon copies gains). Big gains count only right after one of those
     casts. Vampiric Blood multiplies max health by 1.30 and is treated as a foreign
     modifier. **Cap inference**: if a generator yields less than its fixed amount, the
     count is at 12. Anchors: cleanly gone means 0, Ossuary dropping means 4. Losses (one
     per melee hit) feed the "Bone Shield lost (5s)" melee-pressure conditions. The CDM's
     own stack number reads "×1 assumed" and is **not** used (it over-recommended
     Marrowrend).
- **Health**: secret. Usable signals: the low-health **screen flash** (`LowHealthFrame`,
  the `lowHealth` condition, needs the option on) and the **Audio Assist health pulse**
  ("Pulse Your Health: Under N%", the `healthPulse` condition). Both are primary slot
  only and fail closed. Rune of Sanguination's heal and Blizzard's red edge were explored.
- **Procs**: Crimson Scourge (free DnD) from the CDM plus the DnD glow. Vampiric Strike is
  Heart Strike's override, read via `GetOverrideSpell`, the CDM buff and the glow.
  **Boiling Point** (proc buff 1265968; the talent is 1265790) is read via the Blood Boil
  glow. Exterminate overrides Marrowrend (ID to be confirmed).
- **Charges**: Blood Boil has 2 charges and a 7.5 s hasted recharge (`chargeTrack`). The
  clean at-max flag always wins.
- **Cooldowns** (`cooldownTrack`): DRW 90 s, Reaper's Mark 45 s (−15 s with Reaper's
  Onslaught 469870), Vampiric Blood 90 s (pulled in by Red Thirst per Death Strike).
- **Essence of the Blood Queen** (433925): `stackTrack`, max 7, from Vampiric Strike.
- **Time-aware look-ahead** (`timeAwareQueue`, unreleased): queued slots are judged at
  their own GCD time, with runes returning on the real timeline and +10 RP per rune spent.
  When rune-starved, the primary shows the first thing that frees up, dimmed.

## Key IDs

Heart Strike 206930, Vampiric Strike 433895 (cast), Marrowrend 195182, Blood Boil 50842,
DnD 43265, DRW 49028 (buff 81256), Death Strike 49998, Death's Caress 195292, Vampiric
Blood 55233, Consumption 1263824, Reaper's Mark 439843, Exterminate 441378 (to be
confirmed), Raise Dead 46585, Death Pact 48743, Death Grip 49576, Gorefiend's 108199,
Bone Shield 195181, DnD buff 188290, Crimson Scourge 81141 (CDM 81136), VS proc 433899
(CDM 433901), Gift 434153 (CDM 434152), Ossuary 219788, Coagulating Blood 463730, Blood
Plague 55078, Blood Debt 1310372, Heartbreaker 221536, Red Thirst 205723.

## Setup the player needs

Track in the Cooldown Manager: Bone Shield, **Ossuary** (the most important), DRW, DnD,
Crimson Scourge, Vampiric Blood. Optionally turn on Audio Assist "Say Your Runic Power:
Every 30%" (volume 0, throttle 0), "Pulse Your Health", and the low-health screen flash.

## Sources

Method's Blood guide (12.1.5, Oct 13) plus two top +24 San'layn logs (7m4kFCRwBnbYDQv6,
tBqcKNg7W96nFGHr). Press order in those logs: Death Strike, Heart Strike, Vampiric
Strike, Blood Boil, DnD, Marrowrend, Death's Caress, DRW.
