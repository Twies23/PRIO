# Project history

Compiled from the Claude Code session transcripts. Session IDs are the `.jsonl` file
names under `~/.claude/projects/C--Program-Files--x86--World-of-Warcraft--{ptr,retail}--Interface-AddOns-PRIO/`
if you need the full conversation. Dates are 2026. Versions are in parentheses.

## Phase 1: Elemental and the engine (Aug 19-23)

**Session `cffe9c8f`** (ptr, Aug 19-31): the founding session.

- Aug 19: the user shared the Hekili and Blizzkili zips and EllesmereUI. Researched what
  12.1 lets addons read. The key finding came from EllesmereUI's Cooldown Manager: clean
  `isActive` / `isOnGCD` booleans, and CDM frame `IsActive()` for aura presence (Flame
  Shock). Scoped to **Elemental Shaman only** (Farseer). Built **v0.1.0** with Core, API,
  Engine, Spec_Elemental, UI, Display, Options (to the HTML mockup) and Debug, then a
  separate debug window. Fixed secret-compare errors. Enemy count got an "engaged" mode.
  Built the custom priority editor with AND/OR conditions and cross-spell references
  ("Ascendance if Stormkeeper off CD OR SK buff up"), a responsive options window, the
  minimap button, fonts, talent checks and the forward-simulation queue. Predicted
  Maelstrom (it's secret).
- Aug 20: "go down the list, exclude the row, walk again" queue model. Cast look-ahead
  (`spellEffects`: Lava Burst consumes Lava Surge and Purging Flames). Cooldown swipe from
  real cast time, proc flash, "previous cast" condition, polling-rate setting. **Lava Burst
  charge prediction** (Echo = 3, 8 s, Lava Surge = +1, castable = ≥1). Checked against the
  SimC APL, giving all-inclusive lists. Hardcoded opener, pre-combat checks. Shipped to
  **retail as well as PTR**. Started Hunter MM and BM, put it on **GitHub**
  (Twies23/PRIO), and set up CurseForge packaging with the logo.
- Aug 21: CurseForge webhook. "Always package as alpha until I say main release."
  Changelogs leaked the email, so `manual-changelog` was added. Added Enhancement. Research
  showed Chi and Holy Power are readable discrete powers. Pandemic read via the CDM, the
  **Setup checklist**, class-color accent, per-row live pass/fail dots, list export, a
  talent refresh fix, the **"defaults changed, reset?" prompt**, and profiles. Applied the
  same treatment to Hunter and Arms. Started **Windwalker and Devourer**. First stable,
  **v0.2.0**.
- Aug 22: separated the editing-list tabs from the active mode. In-app changelog.
  Profiles dropdown. Arms tweaks. Idea: hero-talent-specific lists. WW chi condition,
  Combo Strikes no-repeat rule, untracked buffs must **fail** the row.

## Phase 2: Windwalker deep work (Aug 24-25, Sep 1-3, Sep 15-16)

**Session `54587d6a`** (ptr, Aug 24 to Oct 12).

- Aug 24: Zenith charges via **duration objects and the `isActive` charge flag** (from
  EllesmereUI Nameplates' interrupt tracking). **Energy dead-reckoning** (1 per 0.1 s,
  "near cap" boolean). The user: offer only conditions that work. Shado-Pan ST, cleave and
  AoE defaults. Xuen 120 s cooldown assumption. Then the user asked for tests, and the
  **headless test harness** was created (lupa).
- Sep 1-3: **Warcraft Logs API** integration (`tools/wcl.py`). Conduit rewritten toward
  top logs. Zenith glow at 20 Tigereye as a condition. Configurable openers for both hero
  trees. Rotation debug window. Shado-Pan finalized (**0.7.20**). Cleave removed for WW.
  **v0.8.0 stable** ("WW done"). BM also declared done.
- Sep 9-14: log coaching for the user's Elemental play (PRIO vs one-button, MotE in AoE,
  holding Ascendance) and a "Key Night" report. Not code.
- Sep 15-16: **deep Conduit rework** with a cast-by-cast analysis of three top logs, an
  engine-in-the-loop sim, and pro-decision replay. Shipped **0.10.2-0.10.15**: TP gating,
  Zenith after Xuen and chaining, Harmonic Combo cost, `affordGate`, `curSlot`, channel
  cost fix (the "TP, TP, TP" bug), `usableAfter`, Unbroken Rhythm ID fix, and the user's
  own 24-row Conduit AoE list.
- Oct 11-12: built the standalone **warcraftlogs MCP plugin**.

## Phase 3: Arms (Aug 26, Oct 14)

**Session `3d1c8fd5`** (Aug 26-31): hero split for Arms. "Rotation Ability and Buff
Debug" window (minimap middle click). **Proc-glow reads** for secret stacks (Sudden
Death, Imminent Demise, Collateral Damage), predicted **Executioner's Precision**
counter, named presets instead of raw glows, "enemy missing debuff". Execute-range latch.
ST / ST Exec / AoE / AoE Exec lists with cleave dropped. Configurable openers with
conditions and an opener indicator. Clickable, movable mode buttons. Colossus parked
("for me and Hugo"). Setup checklist for Arms. Storm Bolt and Charge. Cleave single-use in
the queue. Bladestorm lockout prediction. Changelog popup on new versions. **v0.3.0
stable.**

**Session `25a128b9`** (Oct 14): log compare against five top Ula'tek players with an
action-by-action replay. Found cast-ID aliases (Execute 281000, Bladestorm 446035) and
the Executioner's Precision talent vs buff ID. Lists became ST / AoE / ST(Exec), with the
AoE Exec list dropped. Sudden Death stack count was unreadable, so the glow stayed.
Bladestorm and rage-starved queues show upcoming abilities dimmed. **v1.0.0 stable.**

## Phase 4: Outlaw (Aug 26 to Sep 9)

**Session `bb190885`** (Aug 26 to Oct 13).

- Aug 26: Outlaw built. **RtB 12.1 rework**: one named buff per stage. Stage read by
  **combo-point timing after Sinister Strike** (`/prio ssdelay` showed the stage bonus is
  instant and the double strike delayed). Opportunity count, Keep It Rolling **alert**,
  Fang Strike 4-set, low-energy handling (`UsableOrNoPower` / `softPowerUsable`), and a
  movable reroll frame.
- Aug 27: Elemental Maelstrom gating fix, then 4-set free spender via glow, then
  **switched to the insufficient-power boolean** ("prediction isn't really working").
  Fatebound cloned from Trickster. Finisher cost clamp, Supercharger counter, `=`
  operators, Stealth and Vanish, Deal Fate.
- Aug 30: M+ report of Outlaw "stuck on Sinister Strike". Investigated an EllesmereUI
  dependency, with the CDM being the real dependency. Reviewed RogueFlow. Aura-read spikes
  proved direct aura APIs are dead in combat and CDM `IsActive` is solid. Trickster
  finalized (**0.4.11**). Setup refactored into general checks plus abilities and auras
  columns, opening on new versions. Major version **v0.5.0**.
- Sep 9: decoded a wago WeakAura and RollTheBonesSlots. Built the **Roll-Keeper overlay**
  (native AuraContainer mask on the primary icon). Committed without touching floating Ret
  and Encounters work.

## Phase 5: Devourer (Aug 27-31)

**Session `986334f0`**: real IDs, Fury secret, cooldown-reset talents (`cdResets`), soul
tracking (collected is readable, ground is estimated with the user's rules), the
four-mode **phase overlay** (ST / ST Meta / AoE / AoE Meta), Cull charges, hero split,
Hungering Slash and Voidstep chain, Soulburst via glow, the **strict sequence** follower
plus its in-game authoring UI, and mode-bar overflow fixes.

## Phase 6: Hunters (Aug 31 to Sep 1)

**Session `e542d0a9`**: **Beast Mastery** rebuilt (Pack Leader / Dark Ranger, Bestial
Wrath cooldown tracking, charge-time conditions, the discovery that recharge time is
secret in combat, count from `IsReady`, focus dimming, Hunter's Mark, Nature's Ally
talent vs buff, pet check rows), **stable**. **Marksmanship** rebuilt (Sentinel default,
Explosive Shot window, Trueshot duration, Unbreakable Bond, Moonlight Chakram override
tracking, action nodes / "Target Switch", Hunter's Mark target read left inert),
**stable**.

**Session `b4be89f9`** (Sep 1): **keybind nudge** with the user's joke confirmation text.

**Session `830adb1b`** (Aug 30): started the **GitHub wiki** and its spec page template.
Spec pages were added by later sessions.

## Phase 7: Retribution and Encounters (Sep 6-9)

**Session `bd5d96e4`**: Ret Paladin (Herald of the Sun): exact Holy Power, fixed-cooldown
tracking, the Hammer of Wrath / Judgment override saga (`overrideReads`, `knownAlias`,
`keybindAlias`), no fillers, and dimming. **v0.10.0 stable** (Ret, Encounters, Rogue
fixes, UI facelift). Drafted a guild announcement and updated the wiki.

**Session `6fa15fc6`** (Sep 8): researched a raid cooldown planner (MRT, lorrgs, Liquid
timeline reminders, NSRT, Viserio). Design doc `docs/encounter-planner.md`. Interactive
HTML mockup, which the user loved and approved as the **whole-UI facelift**. Built the
facelift, then the **Encounters module** overnight (BigWigs abilities, raid and boss
pickers that load on demand from Options, MRT paste import, a timeline lane). Filtered to
Venomous Abyss and Nymrissa.

**Session `8a041eb0`** (Sep 9): feature brainstorm. Defensives and interrupts might suit
a separate addon.

## Phase 8: Assassination (Oct 12-13)

**Session `bb190885`** (continued): Assassination with both hero trees from Icy Veins,
Wowhead, Maxroll and three +22 logs. Covered the 12.1 reworks (Crimson Tempest builder,
Slice and Dice cast once, Caustic Spatter). **0.10.16 broke Options (`name` vs `label`)**,
fixed in 0.10.17, which led to the spec contract test. The `noPower` / `hasPower`
conditions (Energy < cost) and Thistle Tea. Then the **Garrote / Rupture tracking
debacle**: many wrong guesses until EllesmereUI's source showed the real model
(`wasSetFromAura`, pandemic hooks, pooled frames), fixed in **0.10.26** for all specs.
"In pandemic" became "Is refreshable". Deathstalker's Mark presence. A rotation simulator
(`tools/sim.lua`).

## Phase 9: Subtlety, keybinds, condition cleanup (Oct 19-21)

**Session `f5abdbe9`** (its retail duplicate is `163c35a8`): Subtlety with both hero
trees (**1.1.0**). Supercharger generalized (`superchargeTrack`), Sub queue predictions,
`repeatable`, `usableAfter` (**1.2.0**). The user's Trickster list (1.2.1, 1.2.2 stable).
Setup macros. **Keybind overrides** page (**1.3.0 stable**). Trickster AoE list
(1.3.1, 1.3.2). **Condition Test panel** (1.3.3, experimental), then hiding untracked
targets for tracked-only conditions (1.3.4). Shadow Dance charges and Vanish tracked,
`unusableWhile` (1.3.5). Elemental Overcharge! 4-set and new user lists (**1.3.6
stable**).

**Session `57a2052c`** (Oct 14-21): Elemental log questions (what follows Ancestral
Swiftness, Stormkeeper on 2 targets, MotE in AoE). Analysis only.

## Phase 10: Retail-only workflow and Blood DK (Oct 24, Nov 26 to Dec 1)

**Session `7dd421fe`** (Oct 24): a quick probe to see if DK runes read like combo
points.

**Session `48f21145`** (retail, Nov 26 to Dec 1):

- Nov 26: **workflow change**: retail only, no per-change alphas. First tank, **Blood
  DK**. Rune reads plus recharge tracking. The user's lists. Runic Power not readable, so
  no "RP ≥ 75". **Per-spec reset** (no more wiping other specs). **v1.4.0 stable.**
- Nov 28-29 (**unreleased**): Blood Boil charge tracking ("at max charges" / "recharging"
  conditions), the Vampiric Blood vs DRW trigger for Gift of the San'layn, Boiling Point
  read via glow, condition pass/fail colors not class-tinted, and new user lists.
- Nov 30 (**unreleased**): **Bone Shield stack count from max-health steps** (Foul
  Bulwark), with cap inference and melee-pressure "lost in 5 s". The **time-aware
  look-ahead**. Low-health signals: `LowHealthFrame` flash and the **Audio Assist health
  pulse**. **Runic Power from Audio Assist line crossings and floating combat text
  energize ticks**, the `/prio resourcedebug` window, the unanchored comparison row, and
  30% audio lines. "Blizzard suggests" (Assisted Combat) condition.
- Dec 1 (**unreleased**): Death Pact in the picker, condition menu cleanup (`condHide`).

**Session `6356e88b`** (Dec 8): Raider.IO season analysis (not PRIO).

## Non-PRIO sessions in these folders

`e8677e72` (WCL log comparisons, defensive usage), `05f92a42` (the "80s Wall Street Guy"
key-night HTML report), `61249eb8` / `4a6f53ea` (trivial). They're useful only as
examples of the user's log-analysis requests.
