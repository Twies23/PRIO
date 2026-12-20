# WoW 12.1 "secret values": what PRIO can and can't read

This is the most important background for PRIO. Patch 12.1 (Midnight) deliberately hides
combat state from addons. In combat (and in M+, raids and PvP), many API returns are
**secret values**: opaque objects that can be passed to Blizzard widgets for display but
can't be compared, used in arithmetic, or tested as booleans. Doing any of those with a
secret causes an error, for example *"attempt to compare local 'dur' (a secret number
value, while execution tainted by 'PRIO')"*. The combat log (CLEU) is also unavailable in
restricted content.

Everything below was verified **in game** during development unless marked otherwise.
Always guard reads with `issecretvalue` / `issecret` and `pcall`. `API.IsSecret` wraps
both, and every `API.*` function is fail-safe.

## Reads clean in combat

| Signal | API | Notes / used for |
|---|---|---|
| Cooldown ready | `C_Spell.GetSpellCooldown(id).isActive`, `.isOnGCD` | `ready = not (isActive and not isOnGCD)`. The foundation of every "off cooldown" gate (`API.IsReady`). Learned from EllesmereUI. |
| Charges at max | `C_Spell.GetSpellCharges(id).isActive` | `false` **only at max charges**. `maxCharges` is static. The current count is secret. |
| Charge count (2-charge spells) | at max → max; else charge-aware `IsReady` → ≥1, otherwise 0 | `API.ChargeState`. **Don't use `IsSpellUsable` for this**: the usable flag ignores charges and reads true at 0 charges (BM bug, fixed 0.5.10). |
| Usable | `C_Spell.IsSpellUsable(id)` → `isUsable`, `insufficientPower` | `insufficientPower` is a **clean boolean**, so "can't afford spell X" is an exact read of "resource < X's cost" for secret bars (`API.InsufficientPower`, the `noPower` / `hasPower` conditions, `affordGate`). Confirmed for Maelstrom, Energy, Focus and Runic Power (Death Strike). |
| Discrete class power | `UnitPower(player, type)` for Combo Points, Chi, Holy Power, Soul Shards, Arcane Charges, Essence, **Runes** | Exact gates. Runes are also read per rune via `GetRuneCooldown` (`API.Runes`). One read returned 6/6 at 0 runes in 12.1, so runes are cross-checked against Heart Strike and Marrowrend probes. |
| Own cast events | `UNIT_SPELLCAST_SUCCEEDED` arg 3 (spellID), plus `UNIT_SPELLCAST_START` / `CHANNEL_*` | Drives the entire prediction model. Some casts report a **different ID** from the spellbook: Arms Execute fires as 281000 and Slayer Bladestorm as 446035, hence `spec.castAliases`. |
| Own cast and channel timing | `UnitCastingInfo` / `UnitChannelInfo` for the player | Used for the primary icon's cast swipe and "advance while casting". Enemy cast times are secret. |
| Enemy count | `C_NamePlate.GetNamePlates()` + `UnitCanAttack` + `UnitAffectingCombat` / threat | Needs enemy nameplates on. Two modes: **engaged** (threat/combat/target, the default and right in the open world) and **nameplates** (all attackable). Undercounts on plain training dummies. |
| Spell known / override | `IsSpellKnownOrOverridesKnown`, `C_Spell.GetOverrideSpell` | `API.IsKnown` also treats Cooldown Viewer-tracked spells as known. `IsKnownStrict` is spellbook and talent only, used for hero detection so it can't flip mid-combat. |
| Talents | `C_ClassTalents` + `C_Traits` tree walk | `API.RefreshTalents`, keyed by **talent node spell ID**, which can differ from the buff ID (BM Nature's Ally: talent 1273126, buff 1273145). |
| Proc glow | `IsSpellOverlayed` / `C_SpellActivationOverlay.IsSpellOverlayed` | `API.SpellGlowing`. Clean even when the stack count is secret. Examples: Execute glow = Sudden Death; Bladestorm glow = Imminent Demise at 3; Cleave glow = Collateral Damage at 3; Pistol Shot = Opportunity; Kill Command = Howl of the Pack Leader; Zenith glow = 20 Tigereye Brew; Consume glow = Soulburst; free-spender glow = Elemental 4-set. **Some button glows aren't overlays** (Moonlight Chakram) and don't read this way. |
| Aura presence (Cooldown Manager) | Blizzard `EssentialCooldownViewer` / `UtilityCooldownViewer` / `BuffIconCooldownViewer` / `BuffBarCooldownViewer` → `viewer.itemFramePool:EnumerateActive()` → frame state | **PRIO's key in-combat aura source** (`API.IsAuraActive`). Works for player buffs and target DoTs, **but only if the player added the spell or aura to their Cooldown Manager**. See "CDM read model" below. |
| Pandemic window | `hooksecurefunc` on the item frame's `ShowPandemicStateFrame` / `HidePandemicStateFrame` | `API.InPandemic`. Fallback: `PandemicIcon:IsShown()`. EllesmereUI hides that icon when a custom glow style is set, which is why the hooks are primary. |
| Duration objects | `C_Spell.GetSpellCooldownDuration` / `GetSpellChargeDuration` → `:IsZero()`, `:GetRemainingDuration()` | Readable out of combat. **In combat the charge recharge time came back blank** (BM, verified). Don't rely on it for "next charge in X s". |
| Resource percent | `UnitPowerPercent(unit, type, true, CurveConstants.ScaleTo100)` | The sanctioned clean percent. Blood tries it for Runic Power (`resourcePercentRead`). Not a universal answer. |
| Max health | `UnitHealthMax("player")`, `UNIT_MAXHEALTH` | Clean. Blood reads **Bone Shield stacks from max-health steps** (Foul Bulwark gives +1% per charge, `spec.healthStacks`). |
| Blizzard Assisted Combat | `C_AssistedCombat.GetNextCastSpell()` | `API.AssistSuggests` and the condition "Blizzard suggests". It's computed from values addons can't read, for example Death Strike at about 90 RP. Primary slot only. |
| Low-health screen flash | `LowHealthFrame:IsShown()` | Clean in combat **if** the player's red screen-flash option is on. Condition `lowHealth`. |
| Audio Assist (Combat Audio Alerts) | hooks on `CombatAudioAlertManager` | Midnight accessibility feature. "Pulse Your Health: Under N%" gives the condition `healthPulse`. "Say Your <Power>: Every N%" fires on every **line crossing**, which is a fact rather than an estimate, so it anchors secret Runic Power (`spec.resourceLines`, condition `resourceLineMin`). Works at **volume 0, throttle 0**. `/prio audiosetup N` configures it. |
| Floating combat text energize | `COMBAT_TEXT_UPDATE` (ENERGIZE) | The amount is secret but each tick is an event. Blood counts Runic Attenuation ticks and Heartbreaker per-target ticks (`spec.energizeTick`). |
| Stealth | `IsStealthed()` | `API.Stealthed`. |
| Pet | `UnitExists("pet")`, `UnitIsDead("pet")` | Hunter pet check rows. |
| Main-hand enchant | `GetWeaponEnchantInfo` | Elemental Flametongue pre-combat check. |
| Auras-secret flag | `C_Secrets.ShouldAurasBeSecret()` | Found in RollTheBonesSlots. A clean "are auras secret right now" flag. Not yet used. |

## Secret (unreadable) in combat

- **Filling-bar resources**: Energy, Rage, Focus, Maelstrom, Fury, Runic Power, Mana and
  Insanity (raw value). Only discrete point resources were made readable. Energy is
  "tainted if read in combat". EllesmereUI only displays it, never reads it. Check any
  class with `/prio power` in combat.
- **Health**, both target and player. Execute range can't be read directly.
- **Aura data from direct queries**: `C_UnitAuras.GetPlayerAuraBySpellID` returns nil in
  combat, `GetAuraDataByIndex` and `AuraUtil.ForEachAura` **throw**, and the `UNIT_AURA`
  payload withholds spell IDs. This was confirmed from a clean, untainted frame, so it's
  the game and not PRIO taint. Out of combat everything reads fully (identity, stacks,
  duration).
- **Stack counts** of most procs (Sudden Death, Imminent Demise, Blackout Kick!, Dance of
  Chi-Ji, Tigereye, Maelstrom Weapon, Art of War, Opportunity's live count, Ground Soul
  Fragments). The CDM often renders "×1 (assumed)" or the **max** charges instead of the
  live count, so don't trust `AuraStackCount` in combat unless proven for that aura.
- **Remaining durations** of buffs, debuffs and cooldowns (the raw `startTime` / `duration`).
- **Target debuffs via API** (`GetAuraDataBySpellID("target", ...)`). A Cooldown Manager
  frame for a target debuff is the only read.
- **Roll the Bones outcome tier**: genuinely unreadable by every path (direct query, event
  payload, CDM, filtered AuraContainer). The four outcome auras all alias to one CDM
  frame. A filtered `AuraContainer` can **display** the right icon, but its `IsShown()`
  is a secret boolean.

## Cooldown Manager (CDM) frame read model (since 0.10.26)

Source: `API.RefreshTracked`, `API.IsAuraActive`, `API.InPandemic`, and the tests in
`tests/test_cdm_reads.py`.

- Map frames by `frame.cooldownID` → `C_CooldownViewer.GetCooldownViewerCooldownInfo(cdID)`
  → `{spellID, overrideSpellID, linkedSpellIDs, ...}`. **One spell ID can have several
  frames.** Garrote is an Essential ability icon and also a Tracked Buff.
  `trackedEntries[spellID]` keeps all of them, and the aura is "up" if **any** says so:
  - **Aura viewers** (BuffIcon / BuffBar): `frame:IsActive()`. It can **stall** for a
    target debuff until a real target switch, so it must not be the only source.
  - **Ability viewers** (Essential / Utility): Blizzard shows the aura timer on the ability
    icon and sets `frame.wasSetFromAura` / `frame.auraInstanceID`. A test like
    `type(frame.auraInstanceID) ~= "nil"` is safe even when the ID is secret. This is the
    user's "timer on the icon = active" rule and the dependable read for target DoTs.
- **Frames are pooled.** Any CDM re-layout hands a frame to a different cooldown, so the
  map is rebuilt on a 1 s throttle and immediately when `frame.cooldownID ~= entry.cdID`.
- A pandemic flag is believed only while that frame's aura is still up.
- Tracked **Bars are not required** (an earlier claim, retracted). A tooltip `UnitAuraID`
  often isn't the CDM-keyed ID. Always build specs against **`/prio tracked`** output.
- **Two ID namespaces**: Warcraft Logs records aura IDs that differ from the CDM's for the
  same buff (HoJS 443421 vs CDM 443294; Scent of Blood 394080 vs 381799; Darkest Night
  457280 vs 457058). **PRIO must use CDM IDs.** Logs are for behavior only.
- A "gone" in `/prio debug` **out of combat proves nothing**. Verify a tracked-buff ID by
  seeing it ACTIVE mid-fight. (The Windwalker Unbroken Rhythm ID was wrong for weeks.)

## Techniques PRIO uses to get around the limits

1. **Clean booleans first**: ready, usable, insufficient-power, glow, CDM presence.
2. **Cast-driven prediction** (`Engine.P`) for things with a deterministic trigger:
   charges (`chargeTrack`), fixed cooldowns (`cooldownTrack`), stack counters
   (`stackTrack`), aura timers from a cast or rising edge (`auraDurations`,
   `auraGainTimers`, `assumeOnCast`), named flags (`predFlags`), supercharged combo points,
   soul counts, Bone Shield and so on. **Always clamp or re-anchor to a clean signal**:
   castable means ≥1 charge, glow off means 0, buff cleanly gone means 0, an audio line
   crossing pins the band.
3. **Resource-timing inference**: Outlaw reads the Roll the Bones stage from **when**
   combo points arrive after Sinister Strike. The stage bonus lands instantly (≤120 ms);
   the double strike arrives 200-330 ms later.
4. **Proxy signals**: Ossuary up means Bone Shield ≥5; Execute usable without its glow
   means execute range (Arms latch); `noPower(Mutilate)` means Energy < 50.
5. **Display-only pass-through**: when a value can't be read but can be **shown**, let
   Blizzard draw it. Examples are the Outlaw Roll-Keeper `AuraContainer` mask and
   cooldown swipes via `SetCooldownFromDurationObject`.

## Dead ends (verified; don't retry without new evidence)

- Reading RtB tier by any path (query API, `UNIT_AURA` payload, CDM, AuraContainer
  `IsShown`). Three shipping addons (RogueFlow, a wago WeakAura, RollTheBonesSlots) also
  only display it.
- Predicting secret Maelstrom precisely enough to gate spenders (drifted; replaced by the
  insufficient-power flag).
- Opportunity 3-vs-6 from the CDM (it renders max charges; a phantom 6 overcapped combo
  points).
- In-combat charge recharge remaining (blank).
- Reading the target's Hunter's Mark via the target aura API (secret).
- Sudden Death stack count via icon text or charge fields (`/prio iconcount`, unreadable).
- Runic Power via raw `UnitPower` (secret). The percent read isn't reliable either. Audio
  lines and energize ticks are what work.
- Health via the API (secret). Only the screen flash, audio pulse and max-health steps are
  usable.
- Direct `GetPlayerAuraBySpellID` fallbacks in combat (always nil).
