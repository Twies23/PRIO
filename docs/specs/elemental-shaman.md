# Elemental Shaman (262)

`Spec_Elemental.lua`, tests in `tests/test_elemental.lua` (plus Maelstrom cases in
`test_outlaw_stage.lua`). PRIO's **first and most-tested spec**. It's the user's main
(character Bilbrotem).

## Build

**Farseer** (about 89% usage, the default). Stormbringer works through the all-inclusive
lists. There's **one list per mode** (ST / Cleave / AoE) that covers every talent choice:
untalented rows are filtered by `IsKnown`, and buff-gated rows stay inert when the buff
never appears. The defaults (1.3.6) are the **user's own exports**. Tempest was dropped.

- **ST**: Stormkeeper, Ancestral Swiftness, Flame Shock upkeep, Ascendance, the Master of
  the Elements block, then Elemental Blast, Lava Burst, Lightning Bolt.
- **Cleave**: Voltaic Blaze when talented and Purging Flames is down. Chain Lightning in
  the MotE window. Lava Burst only with Purging Flames plus (Lava Surge or Voltaic Blaze
  ready).
- **AoE**: the same shape, with Earthquake as the spender.
- The opener (`spec.opener`) is Stormkeeper, Lava Burst, Ascendance, Ancestral Swiftness,
  Lava Burst, Lightning Bolt, Lightning Bolt. It starts on a fresh pull when a big
  cooldown is ready.
- Pre-combat: Flametongue Weapon (main-hand enchant check), Skyfury, Lightning Shield.

## Signal reality

- **Maelstrom is secret** (a filling bar). Spenders (Earth Shock, Elemental Blast,
  Earthquake) gate on the **clean insufficient-power flag** (`affordGate`, confirmed
  working in game 2026-08-27). The predicted-Maelstrom machinery is kept as a fallback and
  for debug only: `gatePredictedResource`, `maelstromGen` (LB 8, LvB 8, CL 2 per target),
  and `maelstromPassive` (Flame Shock 3 per tick).
- **Lava Burst charges**: Echo means always 3 charges, an 8 s recharge, and Lava Surge
  grants a charge. `chargeTrack` is clamped by castable (≥1) and syncs out of combat.
- **Flame Shock** (470411; Voltaic Blaze 470057 applies it): CDM presence plus pandemic
  (`refreshable`). Flame Shock is the **canonical working DoT read**, so compare against
  it when another spec's DoT tracking misbehaves.
- **Lava Surge** 77756, **Purging Flames** 1259471, Ascendance buff 1219480, Stormkeeper
  191634: CDM tracked. Lava Surge and Purging Flames need **tank dummies with aggro tables
  or real mobs** to read.
- **Master of the Elements** isn't CDM-tracked, so it's predicted (`moteUp` / `moteDown`,
  gated on the talent via `spec.moteTalent`).
- **4-set**: Ophidian Oracle and 12.1's **Overcharge!** (aura 1300222). After Stormkeeper
  or Ascendance fade, the next ES / EB / EQ is free. Read from the tracked buff
  (`freeSpendAura`) or the glow (`freeSpendGlow`). The latch is set each frame because the
  glow clears on cast. Also gives a flash and a preset.
- `spellEffects`: Lava Burst consumes Purging Flames and Lava Surge, so the queue doesn't
  show two LvBs on one proc.

## Key IDs

Lightning Bolt 188196, Chain Lightning 188443, Lava Burst 51505, Flame Shock 470411,
Voltaic Blaze 470057, Elemental Blast 117014, Earthquake 462620, Earth Shock 8042,
Stormkeeper 191634, Ascendance 114050 (buff 1219480), Ancestral Swiftness 443454, Tempest
454009, Fire Elemental 198067, Lightning Shield 192106, Flametongue 318038, Skyfury 462854,
Lava Surge 77756, Purging Flames 1259471, Overcharge! 1300222.

## Log findings (Sep and Oct, analysis only)

Top players don't worry about consuming Lava Surge right after Ancestral Swiftness. On 2
targets the Stormkeeper consumption pattern was studied. Earthquake damage doesn't appear
to change with MotE up or down. The user's PRIO-driven keys were compared to one-button
play.
