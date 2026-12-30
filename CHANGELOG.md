# PRIO Changelog

## 1.8.0-beta.1
**Patch 12.2 PTR beta — tier-set support across the roster + 4 newly scaffolded specs.**
- **New spec scaffolds (both hero trees each, ready to tune in `/prio options`):**
  - **Fire Mage** (Sunfury & Frostfire) — Hot Streak! / Heating Up separation, Combustion, Hyperthermia, Frostfire Empowerment, plus 12.2 **Void Corrosion** and **Void Empowerment**.
  - **Frost Mage** (Spellslinger & Frostfire) — Brain Freeze, Fingers of Frost, Freezing / Shatter, Freezing Rain, Glacial Spike!, Comet Storm!, Splinterstorm, plus 12.2 **Thermal Void**.
  - **Survival Hunter** (Pack Leader & Sentinel) — Raptor Strike / Raptor Swipe!, Tip of the Spear, Mongoose Fury, Takedown, Boomstick, Wildfire Bomb, pet checks, plus 12.2 **Twilight Rot**.
  - **Havoc Demon Hunter** (Aldrachi Reaver & Fel-Scarred) — Metamorphosis / Annihilation / Death Sweep / Reaver's Glaive overrides, Inertia, Unbound Chaos, Thrill of the Fight, and Demonsurge.
  - **Enhancement Shaman** (rebuilt with Stormbringer & Totemic hero trees) — fixed Doom Winds / Flame Shock / Primordial Storm IDs and added 12.2 **Elemental Infusion**.
- **12.2 tier-set buffs & ID fixes across existing specs:**
  - **Shadow Priest:** Added **Void Tear** (4pc 3s debuff) + Mind Blast look-ahead.
  - **Elemental Shaman:** Added **Void Surge** (2pc Lava Surge replacement, including Lava Burst flash & charge-reset support) and **Elemental Void** (4pc).
  - **Outlaw Rogue:** Added **Void Infusion** (4pc).
  - **Arms Warrior:** Added **Void Infusion** and **Void Burn** (2pc/4pc).
  - **Retribution Paladin:** Added **Corrupted** and **Corrupted (Empowered)** (2pc/4pc).
  - **Arcane Mage:** Added **Void Focus** (4pc).
  - **Marksmanship Hunter:** Added **Shadow Hunter** (2pc), **Deathblow** (4pc), and Void Shot override display.
  - **Beast Mastery Hunter:** Added **Void Claws** (2pc/4pc) and fixed Nature's Ally & Withering Fire tracking IDs.
  - **Devourer Demon Hunter:** Added **Star Remnant** (4pc) and fixed Soulburst tracking ID.
  - **Windwalker Monk:** Fixed Combo Breaker tracking ID (`137384`).
- **Tools:** Added `/prio tracked all` to inspect unlearned/unequipped Cooldown Manager entries.

## 1.7.0
**New spec: Discipline Priest (Oracle), PRIO's first healer.**
- **Oracle core loop & Atonement backbone:** Maintains Shadow Word: Pain (pandemic), casts Power Infusion, Mind Blast, and Penance on cooldown, fires **Void Shield** automatically when **Master the Darkness** (Apex) is active (without overwriting Void Shield with unprocced Power Word: Shield in M+), dumps Power Word: Radiance at max charges in 5-man groups, executes with Shadow Word: Death (<20% glow), weaves Power Word: Shield with Weal and Woe in Raid (`6+` players), and fills with Smite. Reactive spot healing (Shadow Mend) and major cooldown triggers stay in your hands.
- **Built-in Evangelism & Ultimate Penitence Ramp sequences:** Pressing **Evangelism** kicks off the Evangelism Ramp (`Radiance` → 2nd `Radiance` in Raid → `Power Infusion` if ready → `Mind Blast` → `Penance` → `Void Shield`). Pressing **Ultimate Penitence** kicks off the UP Ramp (`Void Shield / PW:S` → `Penance` → `PW:S` → `Penance`).
- **Pre-combat & Setup:** Power Word: Fortitude pre-combat reminder, optional Mana Audio Assist (`Every 20%`), and Cooldown Manager tracking checklist for Shadow Word: Pain, Power of the Dark Side, Weal and Woe, Archangel, and Master the Darkness.

**Group Size, Opener & Strict Sequence upgrades (all specs)**
- **New `Group size >= / <=` conditions:** Available under **Other** in `/prio options` (`1` solo, `2` Delve, `5` M+, `6+` Raid) so rules and sequence steps can adapt cleanly between solo, dungeons, and raids.
- **Seamless post-opener & post-sequence look-ahead:** As an Opener or Strict Sequence nears its final 1–2 steps, the remaining queue slots now fill automatically from your normal priority list (with the final steps folded into the simulation) instead of going blank.
- **Strict Sequence polish & fixes:** Fixed a bug where editing a priority list dropped built-in Strict Sequence entries to `nil`, fixed clicking **Edit steps** on built-in sequences, added cast-in-flight preview (with cancel revert) to Strict Sequences, and added named labels and spell icons for built-in sequences in `/prio options`.

## 1.6.1
**Arcane Mage (Sunfury) accuracy & rotation upgrades**
- **Anchored Arcane Salvo tracking:** Tracks your Arcane Salvo stacks across casts (Expanded Mind, Focusing Crystal, Overpowered Missiles, Polished Focus, Spellfire Salvo 20/25 cap, and Memory of Al'ar +5 during Arcane Soul), snapping to max when Arcane Barrage glows or Intuition procs and to 0 when spent — so the queue lines up Barrage ahead of time.
- **Arcane Soul prediction:** Predicts the 4-second Arcane Soul window starting when Arcane Phoenix expires (15s after Arcane Surge), so slots 2–3 start queueing Arcane Barrage right before Phoenix ends and transition back out cleanly on the last GCD.
- **Exact Sunfury priority & opener:** Updated ST/AoE defaults to match the 12.1 Sunfury priority (Clearcasting Missiles <12 Salvo, Barrage at ≥12 Salvo with Clearcasting or at max Salvo, Arcane Surge → Missiles → Barrage → Touch of the Magi opener), plus automatic **Touch of the Magi ↔ Arcane Surge sync** (holds TotM if Surge is under 15s away) and an OOM Barrage fallback.
- **Optional Mana conservation (Audio Assist):** Added `Mana below (audio line)` support (`Every 20%`), a low-Mana Barrage conservation row when Arcane Surge is ≥15s away, and a one-click **Fix** button in `/prio setup` (plus an **Open CDM** shortcut).
- **Arcane Orb charges:** Now tracked as a 2-charge ability (auto-scaling with talents).

**Queue & Cooldown fixes (all specs)**
- **Fix for 1-charge spells on cooldown:** Spells that carry a legacy `0/1` charge table (like Touch of the Magi) no longer leak into slot 2 while on a long cooldown.
- **No duplicate glow echoes in look-ahead:** Once a glowing proc (like max-Salvo Arcane Barrage) is picked in slot 1, slots 2–3 no longer echo the live glow a second time.
- **Stale cooldown guard:** Cast-seeded cooldown timers that expire slightly early while the spell is still on cooldown no longer promote the spell into slot 2 prematurely.

## 1.6.0
**New spec: Arcane Mage (Sunfury).** Includes complex single-target and AoE (3+ targets) default lists, pre-combat Arcane Intellect reminder, and Sunfury openers.
- **Clean Arcane Charges:** Arcane Charges (0–4) read cleanly in combat, so charge conditions and look-ahead simulations stay exact with no drift.
- **Sunfury procs & Barrage timing:** Tracks Arcane Salvo stacks (preventing overcap at 25 and dumping at 4 Charges + Clearcasting + 12+ Salvo), Arcane Soul Barrage spam, Overpowered Missiles, Glorious Incandescence, Intuition, and pre-Touch of the Magi Barrage alignment. Pre-wired for Prismatic Bolt (level 81+ Apex override on Arcane Blast).
- **Track in your Cooldown Manager:** Arcane Salvo, Clearcasting, and Arcane Soul (plus Overpowered Missiles, Glorious Incandescence, Intuition, Prismatic Bolt, and Touch of the Magi optionally). The setup checklist lists them.

**Shadow Priest: Voidweaver hero tree & look-ahead upgrades**
- **Voidweaver support:** Automatically switches between Archon and Voidweaver based on your talents, with dedicated Voidweaver ST/AoE lists and openers around Void Torrent, Entropic Rift, and Void Blast (automatically shown on the Mind Blast slot while Rift is active).
- **Smarter talent awareness:** Mind Blast now respects 1 charge baseline vs. 2 charges with Thought Harvester, and Vampiric Touch / Tentacle Slam skip suggesting Shadow Word: Pain in look-ahead when Misery is talented.
- **Mind Flay progression:** Channeling plain Mind Flay immediately advances slot 1 to the next ready ability (flashing to clip) or the next coming-up cooldown (dimmed with its cooldown swipe).

**Strip & Opener polish (all specs)**
- **Combat cooldown swipes:** Queue icons (and coming-up primary icons) now show live cooldown swipes reliably in combat using Blizzard's secret-safe cooldown duration API.
- **Opener cast-advance:** Opener icons and queue now advance as soon as you start casting the current step, and automatically revert if you cancel the cast.

## 1.5.0
**New spec: Shadow Priest (Archon).** Includes single-target and AoE (2+ targets) default lists, pre-combat reminders (Shadowform and Power Word: Fortitude), and the Archon opener.
- **Insanity stays clean:** Insanity can't be read in combat, so Shadow Word: Madness uses the game's own "can you afford it" check. No drifting estimates needed.
- **Overrides and procs:** Voidform automatically follows into Void Volley, Mind Flay follows into Mind Flay: Insanity (gated on Shadow Word: Madness being up), and Shadow Word: Death lights up on its execute glow below 20%.
- **Mind Flay clipping:** When something higher priority comes up while you're channeling plain Mind Flay, PRIO drops the channel swipe and flashes the icon so you know to clip it right away. Mind Flay: Insanity is never clipped.
- **Smarter queue look-ahead:** The queue looks ahead for Tentacle Slam (15s, 2 charges), Mind Blast (haste-scaled), Shadow Word: Death (10s), and expiring DoTs (including Shadow Word: Madness, automatically adjusting between 6s and 12s when Distorted Reality is talented). AoE banks one Tentacle Slam charge for the next pack.
- **Track in your Cooldown Manager:** Vampiric Touch, Shadow Word: Pain, Shadow Word: Madness, Voidform, and Mind Flay: Insanity (plus Resonant Energy optionally). The setup checklist lists them.

**Blood Death Knight improvements (since 1.4.0)**
- **Time-aware look-ahead:** Queued slots judge runes, charges, and cooldowns at the time each slot will actually happen, and when nothing is castable yet, slot 1 shows the first ability coming up dimmed instead of going blank.
- **Bone Shield count from max health:** Reads your exact Bone Shield stack count from Foul Bulwark max-health steps, plus new "Bone Shield lost (5s)" pressure conditions.
- **Blood Boil charges & new conditions:** Tracks Blood Boil charges with new "At max charges" and "Recharging" conditions, adds "Blizzard suggests" (`C_AssistedCombat`), low-health cues (screen flash and Combat Audio Alerts pulse), and optional Audio Assist Runic Power line tracking (`/prio resourcedebug`). Death Pact is now in the ability picker.

## 1.4.0
**New spec: Blood Death Knight, PRIO's first tank.** It covers both hero trees, San'layn and Deathbringer, and picks the right one from your talents.
- **San'layn:** one list for single target and AoE. Dancing Rune Weapon opens with Blood Boil, and Death and Decay goes out on Crimson Scourge procs. Vampiric Blood is used on cooldown, since Red Thirst brings it back quickly. Death Strike goes out whenever you can afford it, and Bone Shield is kept at 5+ stacks.
- **Deathbringer:** follows the 12.1.5 guide, with Reaper's Mark before Dancing Rune Weapon. It hasn't been tested in-game yet.
- **Tank scope:** big defensives (Icebound Fortitude, Anti-Magic Shell, Rune Tap) and "Death Strike to stay alive" are left to you, because health can't be read in combat.
- **Track in your Cooldown Manager:** Bone Shield, Ossuary, Dancing Rune Weapon, Death and Decay, Crimson Scourge and Vampiric Blood. The setup screen lists them. Ossuary matters most: it's how PRIO knows Bone Shield is below 5, because the stack number itself can't be read.

**Runes are read like combo points.** PRIO reads how many runes are ready and when each recharging rune comes back, and the queue spends them ahead, so it won't line up spenders you can't pay for. There are new "Runes >= / <=" conditions.

**Runic Power can't be read in combat**, not even as a percentage, so nothing waits on an RP number. Death Strike uses the game's own "can you afford it" check instead.

**The "defaults changed" prompt no longer resets other specs.** After an update it used to reset every spec's custom lists. It now names only the specs whose defaults changed and resets only those.

**Condition editor**
- New "Missing buff (confirmed)": fires only when the buff is definitely gone, never on an unreadable read.
- New "Resource >= (read only)": fires only on a real resource read, never on PRIO's estimate.
- The priority export no longer shows override abilities (like Vampiric Strike) as "not known".

## 1.3.6
**Elemental: new default lists** for single target, cleave and AoE. Tempest is gone from the defaults. If you've customised Elemental, reset to default to pick these up.
- **Single target:** Stormkeeper, Ancestral Swiftness, Flame Shock upkeep, Ascendance, the Master of the Elements block, then Elemental Blast, Lava Burst and Lightning Bolt.
- **Cleave:** Voltaic Blaze when talented and Purging Flames is down. Chain Lightning in the Master of the Elements window. Lava Burst only with Purging Flames (plus Lava Surge, or Voltaic Blaze ready).
- **AoE:** the same shape as cleave, with Earthquake as the spender.

**Elemental: Overcharge! (4-set) is tracked.** Track Overcharge! in your Cooldown Manager. Your next Earth Shock, Elemental Blast or Earthquake is then free: PRIO stops holding it for Maelstrom and flashes it. It also reads the proc's glow, so nothing changes if you don't track the buff. Overcharge! is in the setup checklist, and there's a new "Overcharge! up (free spender)" condition.

**Notes added:** the Priorities page and the setup screen now say that default lists assume the current meta talent build for your spec.

## 1.3.5
**Subtlety: Shadow Dance charges and Vanish are now tracked.**
- **Shadow Dance** has 2 charges on a 20-second recharge. PRIO keeps count from your casts, so the queue can show a second Dance when one is banked. It never queues Dance right behind Dance, because the game won't let you Dance while Dance is up. Charges conditions now work on Shadow Dance.
- **Vanish** is a fixed 2-minute cooldown, so Cooldown >= / <= now works for it, alongside Shadow Blades.

## 1.3.4
**Condition editor: no more conditions that can never fire.** The Condition Test showed that these five conditions only give a real answer in combat for things PRIO deliberately tracks for your spec:
- Buff time left
- Buff stacks
- Charges
- Next charge
- Cooldown left

For anything else they never changed. The editor now only offers those tracked targets. When a spec tracks none, the row says "none are tracked for this spec", and a Charges row on an untracked ability says "not tracked for this ability".

For example, on Subtlety only Shadow Blades can be used with Cooldown ≥ / ≤. Existing lists still work the same way.

The Condition Test (`/prio condtest`) follows the same rule and lists the "none tracked" types separately.

## 1.3.3
**Experimental: Condition Test panel** (`/prio condtest`). It checks which conditions actually give an answer in combat, to help find ones worth removing from the editor.
- Press **Record**, then fight a dummy or a pull for a minute or two. Recording keeps going if you close the window.
- It tests every condition in your current lists, every named condition, and every condition type the editor offers (each tried against your spec's abilities and buffs).
- Each one gets a verdict from in-combat samples only:
  - **works** -- seen both true and false.
  - **always true / always false** -- never changed while recording.
  - **unreadable** -- the game never gave an answer.
  - **error** -- the check failed.
- **Export** gives a text report to paste back.

## 1.3.2
Fix: in the Subtlety Trickster AoE list, the Coup de Grace condition on Eviscerate (line 10) showed as a blank "-" in the condition editor. It now uses the "Coup de Grace ready (Trickster)" condition, so it shows and can be edited. Reset Subtlety to default to pick this up.

## 1.3.1
**Subtlety Trickster: new default AoE list.** It keeps the same cooldown block as single target, then spends with:
- Coup de Grace when it's up.
- Black Powder at 6+ combo points: always with Potent Powder, otherwise at 3+ targets.
- Eviscerate on exactly 2 targets without Potent Powder.

Shuriken Storm is the builder. The single-target list is unchanged. If you've customised Subtlety, reset to default to pick this up.

## 1.3.0
**New: Keybind overrides** (Options > Display > Keybinds). PRIO finds your keybinds by scanning your action bars, so it misses abilities that only live on a stealth or stance bar, are cast from a macro, or are bound through another addon. You can now add any ability from your priority lists and type the key PRIO should show for it.
- Overrides are per spec, and each row shows what PRIO found on your bars.
- Clear the text to go back to the bar bind.
- Overrides are saved in profiles, and count as "bound" for the keybind reminder.

## 1.2.2
**Subtlety Trickster default list updated** (single target and AoE). Eviscerate at 6+ combo points now starts a missing Slice and Dice before the cooldowns, and Vanish waits until Shadow Dance is over. If you've customised Subtlety, reset to default to pick this up.

**Setup now has recommended macros.** Subtlety lists three, each with a Copy button: Powder+Coup, Blades+Trinkets and Shadow Tea. Copy opens the macro text selected, so press Ctrl+C and paste it into a new macro.

## 1.2.1
**Subtlety Trickster: new default list, used for both single target and AoE.** Shadowstrike from Stealth. Shadow Blades and Goremaw's Bite go when Shadow Dance is ready. Shadow Dance at 6+ combo points with Secret Technique ready or Shadow Blades up. Vanish at 2 or fewer combo points. Secret Technique inside Dance with a supercharged combo point. Then Eviscerate at 6+, Shadowstrike in Dance, and Backstab outside it. Deathstalker is unchanged. If you've customised Subtlety, reset to default to pick this up.

## 1.2.0
**Subtlety: Supercharger tracking.** Shadow Dance banks 2 supercharged combo points, and each Eviscerate, Secret Technique or Black Powder spends one. PRIO counts them and keeps the count out of combat, so a pre-pull Dance carries into the fight. The count shows in the rotation debug, and new "Supercharged CP" conditions are in the editor. Outlaw uses the same tracker, which now also counts down through the queued slots.

**Subtlety: better "next" predictions.** The queue now accounts for:
- Shadow Blades doubling builders.
- Premeditation: the Shadowstrike after Vanish fills you to max.
- Ancient Arts refunding a finisher back to max, so two finishers in a row show up.
- Shuriken Storm giving 1 combo point per target.
- Shadowstrike after a queued Shadow Dance or Vanish, and Shadowstrike / Eviscerate repeating when nothing stops them.
- An Eviscerate keeping Slice and Dice up.

**Editor:** Stealthed / Not stealthed conditions are now available to Subtlety too.

## 1.1.1
Subtlety setup: Shadowstrike, Black Powder and Shuriken Storm are no longer listed under abilities to add. The Cooldown Manager doesn't offer them, so they could never turn green. PRIO doesn't need them tracked.

## 1.1.0
**New spec: Subtlety Rogue, both hero trees (Trickster and Deathstalker).** Single-target and AoE lists follow the 12.1.5 Icy Veins guide. Lists are built around Shadow Blades and two Shadow Dances:
- **Trickster** enters Shadow Dance at 6+ combo points with Secret Technique ready. **Deathstalker** enters at 2 or fewer. Both Dance again right away while Shadow Blades is up.
- Shadow Dance is held when Shadow Blades is less than 10 seconds from ready, so both Dances land inside it.
- **Ancient Arts:** if it isn't up when you're about to cast Secret Technique (Trickster) or your Darkest Night Eviscerate (Deathstalker), PRIO asks for one extra Shadowstrike first. Track Ancient Arts in the Cooldown Manager.
- **Coup de Grace** needs no tracking. PRIO sees when Eviscerate turns into Coup de Grace, shows its icon, and in AoE prefers it over Black Powder.
- Deathstalker re-applies the Mark with Shadowstrike and pulses Eviscerate during Darkest Night.
- Hero-specific openers for ST and AoE.

## 1.0.0
First 1.0 release: everything since 0.10.0, promoted to stable.

**New spec: Assassination Rogue, both hero trees (Deathstalker and Fatebound).** Single-target and AoE lists follow the 12.1 guide line by line. They include Deathstalker's Darkest Night loop (Envenom at full combo points, re-applying the Mark when it's missing), Crimson Tempest only until the pack is bled, and a readable "low Energy" check built from the game's not-enough-power flag.

**Arms Warrior, rebuilt and checked against real logs.**
- **Executioner's Precision now actually counts.** In game, Execute is cast under a different spell ID than the one PRIO listed, so every "Mortal Strike at 2 Executioner's Precision" line was dead. Now each Execute adds a stack (up to 2) and Mortal Strike resets it, only when talented. If you track the buff, the count also resets when the buff falls off.
- **New default Slayer lists: ST, AoE and ST (Exec).** The AoE list is used at any target health. When AoE starts is still the "AoE at" setting in Behavior.
- **During Bladestorm**, PRIO now shows what to press when it ends instead of one fallback button.
- **Out of rage**, the queue no longer collapses: abilities that are only short on rage stay listed, dimmed.
- New "Sudden Death (2)" condition and `/prio iconcount` probe. In combat the game hides the stack count from addons, so the condition only fires when the number is readable.

**Windwalker re-tuned from top-player logs.** Conduit and Shado-Pan lists were rebuilt from about 3,400 replayed casts, including Zenith charge chaining inside Xuen, Rising Sun Kick to enable Whirling Dragon Punch, and Unbroken Rhythm. The queue no longer spams Tiger Palm while channelling, double-queues Zenith, or empties when you're starved.

**Cooldown Manager reads, fixed for every spec.**
- DoTs on your target (Garrote, Rupture and similar) no longer read "gone" while visibly ticking.
- The refresh window is read from Blizzard's own pandemic signal, so it works even with UI addons that restyle the glow.
- PRIO keeps up when the Cooldown Manager rearranges its icons.
- Target debuffs that only have a Tracked Buff icon get a backstop read.
- The "In pandemic" condition is now **"Is refreshable"** (missing or in pandemic).

**Also:** the queue understands abilities that only become castable after another one (for example, Whirling Dragon Punch after Rising Sun Kick). New diagnostics: `/prio aura`, `/prio tracked` showing every ID on a Cooldown Manager entry, and `/prio iconcount`.

**Heads-up:** if you've customised your Arms or Assassination lists, use **reset to default** to get the new ones (you'll be prompted). Any custom row that used "In pandemic" now also fires when the aura is missing.

## 0.10.35 (alpha)
- **Arms: PRIO no longer collapses to a single button during Bladestorm.** Nothing can be pressed while Bladestorm is up, but the game doesn't report it as a cast or channel, so PRIO used to fall back to one button. It now treats Bladestorm like a channel: for its duration it shows what to press when it ends, based on cooldowns and your list's conditions, and Bladestorm itself isn't shown. If you track the Bladestorm buff in your Cooldown Manager, PRIO switches back the moment it ends. This follows the existing "Advance primary while casting" option, which is on by default.
- **Arms: running out of rage no longer shrinks the queue to one button.** An ability that's unusable only because you lack rage is now still recommended, with its icon dimmed until you can afford it, so the queue keeps showing what comes next. Execute above 35% without Sudden Death is unusable for a different reason and still isn't shown.

## 0.10.34 (alpha)
- **Arms Slayer: new default lists, and no more AoE (Exec).** Arms now has three lists: **ST, AoE and ST (Exec)**. The AoE list is used at any target health. When AoE starts is still set by "AoE at" in the Behavior panel. **Reset your Arms lists to default to pick this up.**
  - **ST:** Cleave when Rend is missing or Colossus Smash is ready, Avatar with Colossus Smash, Colossus Smash, Execute right before Bladestorm (under 3 Imminent Demise, Colossus Smash up), Bladestorm in Colossus Smash, Execute on Sudden Death, Heroic Strike, Mortal Strike, Overpower, Cleave to re-apply Rend, Slam.
  - **AoE:** Sweeping Strikes, Cleave to apply Rend, Avatar with Colossus Smash, Colossus Smash, Cleave at 3 Collateral Damage, Bladestorm, Execute on Sudden Death, Cleave, Overpower, Execute (when usable), Mortal Strike, Heroic Strike, Slam.
  - **ST (Exec):** Avatar with Colossus Smash, Colossus Smash, Heroic Strike, Bladestorm in Colossus Smash, Mortal Strike at 2 Executioner's Precision, Execute on Sudden Death, Overpower, Execute.
- The Sweeping Strikes tracking step is removed from the Arms setup checklist; the AoE list no longer needs it.

## 0.10.33 (alpha)
- **Sudden Death stacks: a second way to read the count.** Your probe showed that the 1/2 on Execute is drawn as the spell's charge/cast count, and that its on-screen text is hidden from addons in combat. PRIO now also asks the game for that same number through Execute's spell information, which can be readable when the text isn't. As before, the count is only used when it's genuinely readable, and nothing is guessed.
- `/prio iconcount` now also prints Execute's cast count and charge fields (current, max, recharging, cooldown) for both Execute IDs. Please run it again with 1 and 2 stacks, in and out of combat.

## 0.10.32 (alpha)
- **Arms: PRIO now tries to read the Sudden Death stack count (1 or 2) off the Execute icon in your Cooldown Manager.** It shows in the Arms debug window, and there is a new **"Sudden Death (2)"** condition in the editor. The default lists don't use it yet.
  - The number is only used when the game lets addons read it. Blizzard hides some numbers from addons in combat. If it's hidden, the condition simply never fires and the debug window says **"up, count secret"**. PRIO never guesses a 2.
  - Execute has to be in your Cooldown Manager (Essential or Utility) for this.
- **New `/prio iconcount`**: shows exactly what the Execute icon gives PRIO about that number. Run it with 1 and with 2 Sudden Death stacks, both out of combat and in combat (a training dummy is fine), and send the output; it tells us whether the count can be used in combat.

## 0.10.31 (alpha)
- **Arms is back to four lists: ST, AoE, ST (Exec) and AoE (Exec).** The separate "2 Targets" list from 0.10.30 is gone. When the AoE list starts is set by **"AoE at" in the Behavior panel** (default 2 enemies, as before). All the other 0.10.30 list changes stay. Reset your Arms lists to default to pick this up.

## 0.10.30 (alpha)
- **Arms Slayer lists rebuilt from real logs.** Every decision in four top Ula'tek logs and a top Coiled Altar kill was replayed through PRIO. The old lists recommended what those players pressed 29% of the time; the new ones get 45%. **Reset your Arms lists to default to pick this up** (you'll be prompted if you customised them).
  - **Sweeping Strikes is only asked for when it has dropped.** It used to come back every time it came off cooldown. **Track the Sweeping Strikes buff** in your Cooldown Manager for this (it's in the Arms setup checklist).
  - **Avatar waits for Colossus Smash** instead of firing on its own.
  - **Spend a Sudden Death proc right before Bladestorm.** This replaces the old "Execute before Bladestorm at under 3 Imminent Demise" line; top players were almost always at 3 stacks already.
  - **Heroic Strike is now in the AoE lists.** It used to appear only as the Slam replacement at the very bottom.
  - **In execute range, Execute comes before Overpower.**
  - Cleave refreshes Rend before Colossus Smash when Rend is about to run out, rather than whenever you didn't just Cleave.
- Bladestorm is a channel and nothing is pressable during it; the Mortal Strikes you see during it are Unhinged procs. They also consume Executioner's Precision, which PRIO already accounts for.

## 0.10.29 (alpha)
- **Fix (Arms): Executioner's Precision never counted up.** The game casts Execute under a different spell ID (281000) than the one PRIO listed (163201), so PRIO never saw your Executes and the count stayed at 0. Every "Mortal Strike at 2 Executioner's Precision" line was dead as a result, mostly in the execute-phase lists. PRIO now recognises the real cast ID, so:
  - each **Execute adds 1 stack (max 2)**, and **Mortal Strike resets it to 0**;
  - it only counts when you have the **Executioner's Precision talent**;
  - if you **track the Executioner's Precision buff** in your Cooldown Manager (optional), PRIO also resets the count to 0 when the buff falls off.
  The same count drives both the main recommendation and the upcoming icons in the queue.
- Slayer's Bladestorm is now recognised by the ID the game actually casts (446035), so "didn't just cast" checks see it.
- The Arms debug windows now read the Executioner's Precision buff itself (386633) instead of the talent ID.

## 0.10.28 (alpha)
- **Deathstalker's Mark is read by presence from Tracked Buffs, with a backstop.** The Mark has no ability icon, so its Tracked Buff item is the only Cooldown Manager frame for it, and that kind of item can fail to pick up a debuff on your target until you switch targets. When the item says "not up", PRIO now also asks the game directly for *your* aura of that name on the current target. A hit means the Mark is up; no hit (or an unreadable result) changes nothing. Stacks are not read at all. This backstop applies to any buff-tracked aura you put on a target, for every spec.
- The Mark now shows in the main debug window (`Deathstalker's Mark (DS)`), and its setup hint says what PRIO actually does with it: when the Mark is missing and Darkest Night isn't pending, Garrote moves to the top to re-apply it.
- `/prio aura` shows the result of the direct target read alongside each frame.

## 0.10.27 (alpha)
- **The "In pandemic" condition is now "Is refreshable" and means *missing OR in pandemic*.** One condition covers DoT upkeep, instead of needing "Missing buff" OR "In pandemic" on every maintenance row. It follows the same rules as "Missing buff" for a spell you just cast or one the look-ahead has already queued, so it won't ask for the same refresh twice, and the pandemic half still only fires when Blizzard confirms it.
- **Heads-up for existing lists (all specs):** any row using the old "In pandemic" condition now also fires when the aura is missing. Rows that paired it with "Missing buff" behave exactly as before.

## 0.10.26 (alpha)
- **Fix: DoTs on your target (Garrote, Rupture) read "gone" while visibly ticking.** Three separate faults in how PRIO read the Cooldown Manager, all fixed:
  - **Wrong frame trusted.** PRIO asked the Tracked Buff item whether the aura was up, but that item is known to stall for a debuff on your *target* (it can sit inactive until you switch targets). Blizzard also shows the aura's timer on the **ability icon** and marks that frame when it does — the "there's a timer on the icon" signal. PRIO now accepts either, so one stalled frame no longer hides the DoT.
  - **Stale frame map.** The spell → frame map was built once per spec change, but those frames are pooled: whenever the Cooldown Manager re-laid out (an icon hiding when inactive, adding or removing a tracked spell) PRIO kept reading a frame that now belonged to a different spell. It now rebuilds every second and immediately when a frame is seen to have changed hands.
  - **Refresh glow not detected.** PRIO read Blizzard's pandemic icon, but UI addons that draw their own glow (EllesmereUI does) hide that icon the moment it appears. PRIO now listens for Blizzard's own "entering / leaving pandemic" calls on the frame instead, so the refresh window reads correctly whatever is drawing the glow.
- **Correction to 0.10.25:** Tracked *Bars* are **not** required. That advice was wrong and has been removed from the setup hints and the debug window — Essential and/or Tracked Buffs is enough.
- `/prio aura` rewritten to show one line per registered frame with exactly the signals above (which frame says the aura is up, and whether it's flagged in pandemic).
- New test suite that loads the real `API.lua` against simulated Cooldown Manager frames, covering the stalled-viewer, hidden-glow and re-layout cases.

## 0.10.25 (alpha)
- **Why Garrote/Rupture showed no refresh, and how to fix it.** PRIO reads the refresh/pandemic state off Blizzard's `PandemicIcon`, and that region exists on the **Tracked Bar** item frames — not the Tracked Buff (icon) ones. Elemental reads Flame Shock's refresh for exactly this reason: Flame Shock is tracked as a **bar**. So: **track Garrote and Rupture as Tracked Bars and enable their Pandemic Time alert.** Presence works either way; the refresh glow needs the bar.
- The debug window now says so instead of going quiet — a DoT with no readable refresh reads `no refresh read - track it as a BAR + enable Pandemic Time` rather than a blank or "untracked".
- `/prio aura` now enumerates **every** region-like field on the frame with its shown state, so an unknown glow field can be found by diffing the output with the aura fresh vs glowing.

## 0.10.24 (alpha)
- **`/prio tracked` now shows every spell id on a Cooldown Viewer entry**, not just the primary one — `override`, `tooltip` and `linked` ids are listed alongside it. This matters because an aura entry frequently carries a *different* id for the aura than for the castable spell: Flame Shock is **cast** as `188389` but its Cooldown Viewer **aura** is `470411`, and the aura id is the one PRIO has to read. Printing only the primary id hid that, which is why Garrote was being tracked under the wrong number.
- `/prio aura` (the frame probe added in 0.10.23) is now hardened: every field read and method call is individually guarded, so one restricted field degrades to a single "threw" line instead of killing the whole dump, and the error text is printed rather than swallowed.

## 0.10.23 (alpha)
- **New: `/prio aura` — a Cooldown Manager frame probe.** Dumps what Blizzard's frames actually expose for an aura, so "is it up / is it refreshable" can be settled from evidence instead of guesswork: which viewers registered the id, whether an **aura-viewer** frame exists at all, `IsActive()`, the **cooldown timer** (the visible countdown on the icon), the PandemicIcon, any glow-shaped child, every rendered FontString, and what PRIO currently concludes. Secret values are labelled, never touched.
- Run it bare (`/prio aura`) to probe the current spec's gated auras, or with ids (`/prio aura 703 1943`) for Garrote and Rupture specifically. Run it **in combat** — that is where the reads differ.

## 0.10.22 (alpha)
- **Fix: a DoT that shares its spell id with its own ability could be read off the wrong frame.** PRIO maps Cooldown Manager frames by spell id, but many spells sit in an **ability** viewer *and* an **aura** viewer under the *same* id — every Assassination DoT does (Garrote 703, Rupture 1943, Envenom 32645, Deathmark 360194, Slice and Dice 315496, Kingsbane 385627 are each in Essential **and** Tracked Buffs). An Essential frame's "is active" means **the ability is on cooldown**, which is a completely different question from "the aura is up" — so an aura check could silently answer with cooldown state. Aura reads now resolve through the **aura viewers first**, falling back to the general map only when there is no aura frame. Affects `buffUp`/`buffDown`, stack counts, and pandemic/refresh reads.
- Elemental was never hit by this because Flame Shock's aura id (`470411`) differs from its cast id (`188389`), so the two never collided — which is exactly why Assassination was the spec that exposed it.
- **New debug warning:** a tracked aura that is still resolving from a cooldown frame now shows `[cooldown frame! add to Tracked Buffs]` in the debug window, so the setup gap is visible instead of silent.

## 0.10.21 (alpha)
- **Fix: Improved Garrote tracked under the wrong id.** 0.10.20 made PRIO also accept `392403` (the buff's UnitAuraID) and pointed the debug row at it — but the Cooldown Manager is keyed on the **passive id `381632`**, and the CDM is the only aura source that reads in combat. There is no CDM frame for `392403`, so that debug row would have read "untracked". Back to `381632` alone, with a note in the file so it does not get "fixed" again.

## 0.10.20 (alpha)
- **Fix: Improved Garrote wasn't reading.** The Cooldown Manager tracks it under the talent id `381632`, but the buff the game actually applies is `392403`. PRIO now accepts either, so the "re-Garrote inside the empowered window" line works regardless of which one your setup tracks.
- **Garrote and Rupture now show refresh state in the debug window.** PRIO reads Blizzard's own pandemic indicator off the Cooldown Manager (the glow), so each shows `active` plus `REFRESH` / `hold`. Enable **Pandemic Time** on Garrote and Rupture in the Cooldown Manager for it to light up — the rotation already used this signal, it just wasn't visible.
- **Assassination debug trimmed to what the rotation actually reads**: Garrote and Rupture (with refresh), Improved Garrote, Slice and Dice, Deathmark, Darkest Night, Deathstalker's Mark, Scent of Blood, combo points, and an **Energy low** probe. Dropped Kingsbane/Caustic Spatter/Amplifying Poison/Momentum of Despair/Cold Blooded Killer rows — nothing gates on them.
- **New debug probe: Energy low.** Energy's value is secret in combat, so this shows the clean insufficient-power flag PRIO actually gates Thistle Tea on.

## 0.10.19 (alpha)
- **Assassination priority lists rewritten to follow the Icy Veins 12.1 per-hero lists line for line**, with the guide's own numbering kept against each row so they can be audited. This fixed real ordering mistakes in the first pass — most importantly **Rupture now sits above Deathmark** (both trees), the Deathstalker **Garrote-for-the-Mark row is first**, and **Shiv moved above Envenom** for Deathstalker (and to the bottom for Fatebound, where it is a ~1% loss). Fan of Knives, Ambush and Thistle Tea now appear at their guide positions.
- **Fix: Deathstalker wasted a global re-applying the Mark.** The Garrote-for-the-Mark row now also requires Darkest Night to be down — the Darkest-Night Envenom re-applies the Mark itself, so Garroting while it is pending burned a GCD and 45 Energy for nothing.
- **Fix: Shiv could overcap combo points.** Now that it sits above Envenom it is capped at 6 CP, so it never fires at max and throws a point away.
- **Envenom now genuinely waits for 7 combo points while Darkest Night is up** instead of dumping at 5, with the Shiv / Fan of Knives bridge hoisted above it so the 7th point is actually reachable.
- **New: a headless rotation simulator** (`python tools/sim.py`). It drives the real engine through a modelled fight and reports DoT uptimes, combo-point waste, time stalled on energy and Darkest Night cycling, for both hero trees at 1 and 5 targets. It is what caught the Garrote bug above. Its calibration limits are documented in the file — relative comparisons are trustworthy, the absolute cast mix is not.

## 0.10.18 (alpha)
- **Assassination: Energy is usable after all — indirectly.** The Energy *value* is a secret in combat, but the game's insufficient-power *flag* is clean, so "can't afford Mutilate" (50 Energy) is an exact read of "Energy < 50". New **Can't afford / Can afford** conditions expose this to any spec whose resource is a secret filling bar, and **Thistle Tea is now gated on it** instead of being left out of the rotation. Both fail closed — an unreadable flag never fires the clause, so a bad read can't spam a cooldown.
- **Assassination: picked up the newly tracked auras** from an updated Cooldown Manager setup — Kingsbane, Thistle Tea, Scent of Blood, Caustic Spatter, Amplifying Poison, Momentum of Despair and Cold Blooded Killer are all readable now, and the stale "Kingsbane isn't tracked" setup warning is gone.
- **Deathstalker: a missing Deathstalker's Mark now pulls Garrote up the list.** Only Garrote can apply the Mark and the whole hero loop stalls without it, so it outranks a routine bleed refresh.
- **AoE: Crimson Tempest now stops once the pack is actually bled.** It is gated on Scent of Blood being below cap — 4 stacks per bleeding target, cap 20 (confirmed from logs), which is Wowhead's real stop condition. Below 5 targets the cap is unreachable, so this only ever makes Crimson Tempest fire *less*, never more, and Fan of Knives takes over as the cheaper builder.
- **New test suite: every registered spec is checked against the contract the UI reads** (label, key, specID, resource, spells, pickable, a priority list, and hero-split consistency). This is the check that would have caught 0.10.16's broken Assassination registration immediately — verified by reintroducing that bug and watching it fail.

## 0.10.17 (alpha)
- **Fix: Assassination didn't register in the UI** — the spec shipped with a `name` field where every other spec uses `label`, so Options showed "No spec profile" and an empty Specialization dropdown. Also filled in the other fields it was missing: class name, the Combo Points resource label and 7-point cap, the look-ahead combo-point simulation (`ResourceDelta`), condition presets, the aura map, and the `/prio rotdebug` rows.

## 0.10.16 (alpha)
- **Assassination Rogue (spec 259) added, with both hero trees — Deathstalker and Fatebound.** Priorities built from the 12.1 Icy Veins (per-hero tabs), Wowhead and Maxroll lists, then cross-checked against three live +22 Mythic+ logs (two Fatebound, one Deathstalker). Three 12.1 reworks that break any ported TWW-era list are handled explicitly:
  - **Crimson Tempest is a builder now**, not a finisher (60 Energy, generates 1 CP, spreads your bleeds) — confirmed in the logs, where its casts carry no combo-point spend. It is deliberately *not* cost-clamped as a finisher.
  - **Slice and Dice is cast once and then maintained by Envenom** (Cut to the Chase) — the logs show 1 cast for 95% uptime, so it is a single opener line, not a maintenance line.
  - **Caustic Spatter rides Envenom/Kingsbane**, not Shiv, so there is nothing left to gate.
- **Deathstalker** gets the real Darkest Night loop (log-confirmed from aura timestamps): Envenom at max combo points when it is up, a Shiv / Fan of Knives bridge at exactly 6 CP, Shiv on cooldown in single target only, and Rupture **held** while Darkest Night is pending so it does not eat a Deathstalker's Mark stack.
- **Fatebound** needs no coin-flip decisions (you have no control over them), so it is the plain 5+ combo-point list with Shiv demoted to the bottom — Wowhead measures it as a ~1% loss for this tree.
- Energy is a secret value in combat, so PRIO does **not** attempt Assassination's energy pooling or Envenom chaining, and leaves Thistle Tea out of the priority — take the auto-cast talent. `/prio setup` spells this out, along with the Kingsbane gap in the default Cooldown Manager setup.

## 0.10.15 (alpha)
- **Conduit AoE list rewritten (simpler, 24 rows), adopted from a player rewrite after A/B.** Zenith on cooldown (never over its own window) with the chained 2nd charge, cooldowns, then every spender and proc ahead of Tiger Palm. Versus the previous AoE list: sim +1.4%, Chi waste halved, 3-deep look-ahead consistency 39% → 44%; against the pros' decision points, Tiger Palm is recommended over a castable spender 18 times instead of 85 (96% precision), with better Zenith Stomp / WDP / Rushing Wind Kick / SCK matching. Two rows kept from the validated list because the sim priced them: Invoke Xuen still goes with Celestial Conduit (gating it on Zenith lost a third of Xuen casts), and the Obsidian Spiral Blackout Kick row is the guide's AND. Reset the Conduit AoE list to default to pick this up.

## 0.10.14 (alpha)
- **Look-ahead now understands "just cast" enablers.** Whirling Dragon Punch reads as unusable until Rising Sun Kick and Fists are both on cooldown, so a queued WDP right after a simulated RSK was being dropped from the strip. Specs can now declare which earlier picks enable a spell (Windwalker: RSK / Fists → WDP), and the queue honors it — RSK → WDP now shows the way the pros play it. Primary picks are unaffected (they still require the real usable flag).

## 0.10.13 (alpha)
- **Windwalker: Unbroken Rhythm is now actually tracked.** The addon was watching the wrong aura ID (1296624) — in-game the buff is 1297033 — so every line gated on Unbroken Rhythm has been silently inert: the empowered Spinning Crane Kick line on both hero trees, and the "Rushing Wind Kick without Unbroken" gates. Confirmed with the buff visibly up while PRIO reported it gone. No list changes; nothing to reset.

## 0.10.12 (alpha)
- **Conduit ST: Spinning Crane Kick with Unbroken Rhythm now out-ranks Rising Sun Kick** (the Icy Veins order). Replaying the pros through both orders: SCK recall 28% → 35%, Tiger Palm precision 88% → 91%; free sim +3.3% single-target. Reset the Conduit lists to default to pick this up.

## 0.10.11 (alpha)
- **Look-ahead: the strip stays filled when you're starved.** When Chi and Energy were both out, the whole queue went blank (or a lone dimmed Tiger Palm) because the "can't afford Tiger Palm right now" flag was applied to every queued slot. It now gates only the primary; the 2nd/3rd icons use the simulated Energy (regen credited per slot), so the strip still names what's next.
- **Conduit: the chained 2nd Zenith now waits until Chi is spent down to 3** instead of firing the instant the first window ends — spend the −1-cost window first, then open the next. This is how the pros do it (Chi 1-3 at the chain, no wait for Tigereye stacks). Sim-neutral. Reset the Conduit lists to default to pick this up.

## 0.10.10 (alpha)
- **Look-ahead: no more Tiger Palm spam while channeling.** While Fists of Fury (or Celestial Conduit) channels, the queue was re-charging the channel's Chi cost on top of the live read — Chi already dropped when the channel started — so every spender looked unaffordable and Tiger Palm filled the strip ("TP, TP, TP"). The channel's cost is no longer double-counted; hard casts (which pay on completion) are unchanged. Chi, cooldowns and conditions now drive the mid-channel picks the way they should.

## 0.10.9 (alpha)
- **Look-ahead: no more double Zenith.** The queue could show Zenith, something, Zenith — it simulated the first cast without knowing the Zenith window would then be up. Casting Zenith now grants its window (and Yu'lon's Heart of the Jade Serpent) in the look-ahead, and all Conduit Zenith lines require the window to be down (pros never overlap it).
- **Look-ahead: WDP no longer pivots into the primary mid-Fists while Rising Sun Kick is up.** Castability is skipped while channeling, so WDP looked available. Its real gate — RSK *and* Fists on cooldown — is now a condition (with "just cast" so RSK → WDP still shows in the queue).
- Cleanup: Zenith Stomp no longer pretends to grant the Zenith window in the look-ahead. Reset the Conduit lists to default to pick this up.

## 0.10.8 (alpha)
- **Conduit: the second Zenith charge is chained inside the Xuen window.** Top players re-cast Zenith the moment the first window ends (never overlapping, ~17s apart) while Xuen is up; PRIO had no line for it, so after the Xuen Zenith a remaining charge just sat there. New line: Zenith when its window has ended and Invoke Xuen was pressed within the last ~30s. Outside the Xuen window the last charge is still held for the next Xuen. Sim: +2.4% ST / +1.4% AoE (same number of Zeniths, better timing). Reset the Conduit lists to default to pick this up.

## 0.10.7 (alpha)
- **Conduit: Zenith Stomp's "Zenith is ending" line no longer fires above 3 Chi.** Inside Zenith every spender costs 1 less, so Chi sits at 5-6 — and Zenith Stomp (+2, +4 in AoE) was landing there and wasting it (a third of the Chi lost in your last capture). Sim: chi waste roughly halved, +1.4% AoE. Reset the Conduit lists to default to pick this up.

## 0.10.6 (alpha)
- **Conduit AoE: Rising Sun Kick is now cast to enable Whirling Dragon Punch, not on cooldown.** Your AoE capture had RSK at 6.5/min vs the pros' 3.5, with the extra GCDs coming out of Spinning Crane Kick and Fists. The main AoE RSK line now fires when WDP's own cooldown is up and Fists is down (the same gate Shado-Pan AoE uses); the HoJS / Zenith RSK lines and the end-of-list filler are unchanged. Sim: +3.4% AoE, RSK 5.3 → 4.0/min, SCK up; single-target untouched. Reset the Conduit lists to default to pick this up.

## 0.10.5 (alpha)
- **Conduit: Zenith's 2nd charge is spent as soon as it's back.** The 2-charge line no longer waits for the Tigereye Brew glow — top players cast Zenith on every returning charge (~80s cadence, plus the one after Invoke Xuen) and never sit on two; the glow wait left your Tigereye capped at 30 stacks for 30+ seconds. Shado-Pan lists unchanged. Reset the Conduit lists to default to pick this up.
- Fixes 0.10.4: the Spiritual Focus / Efficient Training reduction to Zenith's predicted recharge wasn't actually applied (the prediction kept the un-talented base). Now it is; covered by a test.

## 0.10.4 (alpha)
- **Zenith's predicted recharge now accounts for Spiritual Focus (−20s) and Efficient Training (−10s)** on top of the 90s base, so the 2-charge Zenith line lands on time whichever of those you run. (Engine: charge-tracked spells can now declare talent reductions.)

## 0.10.3 (alpha)
- **Conduit fixes from the first live capture (your dummy log, followed to the letter):**
  - **Zenith after Invoke Xuen now sticks.** The "Zenith on the GCD after Xuen" line only checked that Xuen was the *very last* press; if anything slipped in, Zenith was skipped and, at 1 charge, never offered again (your 2nd window went 13.6s without it). It now fires on any pick within ~10s of the Xuen press.
  - **AoE Tiger Palm never at 5-6 Chi.** The AoE "Energy near cap" Tiger Palm line had no Chi cap, so it fired at 5-6 Chi (5 of your 21 Tiger Palms). Pros do that 1-7% of the time; now capped at 4.
  - Zenith's predicted recharge corrected (60s → 90s; observed ~80-95s). Reset the Conduit lists to default to pick this up.

## 0.10.2 (alpha)
- **Conduit Windwalker re-tuned from three top-player logs (~3,400 real casts, replayed through PRIO's engine).** The old list recommended Tiger Palm over a castable spender or free proc about 490 times per three dungeons; the new one does it ~80 times.
  - **Tiger Palm no longer outranks Fists of Fury, Rising Sun Kick, or the free Dance of Chi-Ji / Blackout Kick! procs.** It now fires only at Chi ≤ 4 when Energy is near cap or Chi ≤ 1 — how the pros actually use it (an Energy dump with Chi headroom, never at 5-6 Chi).
  - **Zenith is the very next press after Invoke Xuen** (it was waiting on Celestial Conduit). Every one of 52 pro burst windows does this; Celestial Conduit keeps its "Whirling Dragon Punch on cooldown" timing, which matched the pros 80%.
  - **Harmonic Combo is accounted for** — Fists of Fury costs 2 Chi with the talent, so the queue no longer thinks Fists is unaffordable at 2 Chi and pushes Tiger Palm instead.
  - **Steadier 2nd icon.** Tiger Palm is now withheld by the game's own "not enough Energy" flag rather than the drifting Energy estimate — in the sim, the second icon went from castable-next-tick 41% of the time to 100%. And after a Whirling Dragon Punch the queue expects the free Spinning Crane Kick / Blackout Kick it procs most of the time.
  - A placeholder pick (shown only when nothing at all is castable) is now dimmed like any other not-yet-castable icon instead of lighting up as "Now".
  - Reset the Conduit lists to default to pick this up. (The unaffordable-Tiger-Palm withholding and the WDP look-ahead also apply on Shado-Pan; its lists are unchanged.)

## 0.10.1 (alpha)
- **Shado-Pan Windwalker tuning from a top-log comparison.** Two changes, both matching how strong Shado-Pan players actually play (validated against multiple Kings' Rest logs):
  - **Spinning Crane Kick is now the primary single-target spender** instead of Blackout Kick. On Shado-Pan, Spinning Crane Kick drives Chi Explosion, so it's higher value even on one target — the old list only cast it off a Dance of Chi-Ji proc, which is why it was under-used. Blackout Kick drops to proc / low-Chi / filler.
  - **Fists of Fury now fires immediately after Zenith** in the burst window (ST + AoE), instead of letting Rising Sun Kick cut in front of it.
  - Reset lists to default to pick it up.


## 0.10.0
Second stable release — everything from the 0.9 line, promoted. Three big things since 0.8:

**New spec: Retribution Paladin (Herald of the Sun).** Single-target and AoE priorities built from the guide and cross-checked against top logs.
- Holy Power is read directly, so the "5 Holy Power" dumps and 3-HP spends are exact.
- Divine Arbiter (empowered Divine Storm / Final Verdict), Art of War, and Empyrean Legacy are tracked from your Cooldown Manager with a proc-glow fallback, and surfaced as named editor conditions.
- Hammer of Wrath is handled as what it is in Herald — Judgment empowered during Avenging Wrath — reading its cooldown/charges through the active spell so it correctly goes on cooldown, while showing the Hammer of Wrath icon and Judgment's keybind.
- Fixed (non-haste) cooldowns tracked: Avenging Wrath, Execution Sentence, Divine Toll, Wake of Ashes — with Divine Toll's Quickened Invocation talent accounted for.

**Raid cooldown planner (new "Encounters" tab).** Assign your cooldowns to fight timings, boss casts, or phases; PRIO pulls those out of your normal rotation and jumps them to the primary slot when their trigger fires.
- Triggers: a time from the pull (no addon needed), or a boss cast / phase via **BigWigs** (with an occurrence count for "the 2nd cast").
- Pick a raid and PRIO force-loads its BigWigs modules so boss names and full ability lists show with no pull required.
- Import an MRT / lorrgs note and PRIO extracts just *your* cooldowns. A lorrgs-style timeline lets you drag cooldowns to set their pull time, and a master toggle turns the whole planner on/off (your plans are kept).

**Outlaw Rogue: exact Keep It Rolling prompt.** When you roll a Triple Threat or Jackpot and Keep It Rolling is ready, a prompt masks the primary so you extend the good roll — read from the real roll, not a guess, so it no longer over-nudges on weaker rolls.

**Across all specs.** Queued abilities that aren't castable yet (on cooldown or unaffordable) are drawn slightly dimmed, so the thing to press right now stands out. Options UI facelift: bundled fonts (Saira Condensed / Barlow), redesigned sidebar, and the new Raid section.

If you've customized any lists, hit "Reset to default" to pick up the tuned defaults.

## 0.9.15 (alpha)
Hammer of Wrath now correctly goes on cooldown (Retribution), and stays a separate entry:
- The game tracks Hammer of Wrath's cooldown on the **empowered spell itself** (its own 2 charges / ~6.7s recharge), not on the base Judgment — so PRIO now reads the cooldown/charges through the **currently-active spell**. It dims and stops recommending Hammer of Wrath the moment it's actually down, instead of suggesting it every global.
- **Hammer of Wrath stays its own row** in the editor (not merged into Judgment), shows the Hammer of Wrath icon during Avenging Wrath, and uses Judgment's keybind — the button you actually press.

Hit "Reset to default" on the Retribution lists to pick these up.

## 0.9.14 (alpha)
Fixes the Retribution Hammer of Wrath spam (it was recommended over and over and never seen as on cooldown):
- **Hammer of Wrath is now driven by Judgment**, because in Herald they're one and the same ability — Hammer of Wrath is just Judgment empowered during Avenging Wrath (same cooldown, same 2 charges, same button). The previous version keyed it off a passive spell that never reports a cooldown, so PRIO thought it was always ready. Now the real cooldown/charges are read, so it stops as soon as it's actually down.
- **The icon still shows as Hammer of Wrath during Avenging Wrath** (it resolves the game's spell override), and its keybind is Judgment's — matching your action bar.
- **No more free-repeating fillers on Retribution.** Every ability has a cooldown or a Holy Power cost, so nothing repeats in the queue just because it "could."

Hit "Reset to default" on the Retribution lists to pick these up.

## 0.9.13 (alpha)
- **Hammer of Wrath shows its keybind again.** It's Judgment empowered during Avenging Wrath, so it has no button of its own — PRIO now shows Judgment's keybind on the Hammer of Wrath icon (Retribution).
- **Queued abilities that aren't castable yet are now dimmed.** Any recommendation that's still on cooldown or that you can't afford yet is drawn slightly desaturated, so the thing to press *right now* stands out from what's coming up next. (Applies to every spec.)

## 0.9.12 (alpha)
Retribution default lists rebuilt to the user's tuned ST + AoE (with the Empyrean Legacy Final Verdict line in AoE), and the Hammer of Wrath spell ID fixed.
- **Hammer of Wrath now uses spell 1241288** (the Herald "Judgment → Hammer of Wrath during Avenging Wrath", granted for free) instead of #24275, which read as *not known* — so the Hammer of Wrath lines are live again. It's back to two lines (Wings + 2 charges, and Wings + ready), with the 2-charge count predicted (approximate; the Avenging Wrath gate is the reliable half).
- **ST + AoE default priorities** rebuilt to match the tuned lists; builders now carry explicit "ready" gates and the AoE list includes the Empyrean Legacy Final Verdict line.

Hit "Reset to default" on the Retribution lists to pick these up.

## 0.9.11 (alpha)
- **Retribution: Empyrean Legacy is now tracked.** While it's up during Avenging Wrath, your next Final Verdict automatically casts Divine Storm (+25%). PRIO surfaces it as a tracked buff, a named editor condition ("Empyrean Legacy (free Divine Storm armed)"), and a row in the debug windows — so you can see it and keep spending Final Verdict while it's up. (Track buff 387170 in your Cooldown Manager; only relevant if you run the talent.)

## 0.9.10 (alpha)
Retribution Hammer of Wrath fix + more cooldown tracking (from live testing):
- **Hammer of Wrath is now modeled correctly** for Herald of the Sun: it's the empowered **Judgment during Avenging Wrath**, not a health-based execute. PRIO now suggests it only while Wings are up (read from the "Hammer of Wrath can be cast" buff / the Avenging Wrath buff), and relies on the clean off-cooldown read for "a charge is available" instead of predicting the charge count — the count is haste-scaled and refilled by Avenging Wrath, so predicting it just drifted. The old 2-charge prediction is gone.
- **Avenging Wrath cooldown is now tracked** (fixed 60s), alongside Execution Sentence / Divine Toll / Wake of Ashes, for "cooldown remaining" conditions and queue placement. `/prio debug` shows all four timers.

Reset lists to default to pick up the new Hammer of Wrath handling.

## 0.9.9 (alpha)
- **Outlaw: exact Keep It Rolling prompt.** When you roll a **Triple Threat or Jackpot** and Keep It Rolling is off cooldown, a KiR icon (primary-sized, with its keybind) now masks the primary recommendation — so you press it, then it clears itself. It reads the *real* roll via a self-owned native `AuraContainer` (Blizzard drives its visibility; PRIO never reads the secret tier), so it's exact instead of inferred and no longer over-nudges on Double Trouble. Replaces the old "2+ roll detected" advisory banner. Self-owned, so it works with or without a Cooldown Manager setup. Toggle: **Roll-keeper prompt** (`showRollKeeper`, on by default).

## 0.9.8 (alpha)
- **Enable/disable the whole encounter planner** with one toggle at the top of the Encounters tab. When off, the engine ignores all plans (normal rotation everywhere); your plans are kept.
- **Boss abilities now show on the timeline right away** as a reference row, instead of an empty "pull first" message. Exact positions still snap in once you've pulled the boss with BigWigs (Blizzard only exposes real timings during a pull).

## 0.9.7 (alpha)
- **Fix: bosses from other raids leaked into the list** (Midnight Lairs showed 4 bosses instead of just Nymrissa). The boss list is now exactly the selected raid's bosses.
- **Boss is now a dropdown** (like the raid picker).
- **Timeline redesigned like lorrgs:** a fixed 10-minute pull clock, boss abilities marked along the top (they populate once you've pulled the boss with BigWigs), and **your cooldowns on the bottom that you can drag** to set their pull time.

## 0.9.6 (alpha)
- **Fix: MRT import skipped everything.** The parser now reads notes where your name comes *before* the spell (e.g. `{time:0:05} - You {spell:...}`), handles decimal seconds, and — if no line names you — treats the whole note as your personal cooldown list and imports it. Previously it only recognized the name-after-spell layout and skipped the rest.

## 0.9.5 (alpha)
- **Encounters tab redesigned to the mockup:** a Plan card (raid + difficulty, boss tabs, and the cooldown editor with real spell icons), a Timeline card that places your timed cooldowns along a pull clock, and a "What PRIO shows" card listing the cooldowns held out of your rotation and when they fire.
- **Raid list trimmed to current progression** — only The Venomous Abyss and Midnight Lairs (Nymrissa) now show in the picker.

## 0.9.4 (alpha)
- **Fix: boss abilities weren't listing for the "on boss cast" trigger.** PRIO now reads a boss's ability list the same way BigWigs' own options do (its processed `toggleOptions`, falling back to the raw declaration), matched by encounter ID. `/prio bw` now also prints each boss's ability count so issues are easy to spot.

## 0.9.3 (alpha)
- **Fix: raids listed but their bosses didn't.** The encounter list now uses BigWigs' own zone→boss mapping (the same one its options panel uses), so picking a raid force-loads it and lists every boss — and each boss's abilities — with no pull. `/prio bw` now loads and lists all raids for easy diagnosis.

## 0.9.2 (alpha)
- **Fix: the Encounters "Raid" dropdown was empty.** It now finds your installed BigWigs raid packs directly (the previous method looked at BigWigs' expansion bundle, which isn't tagged as a raid), so raids like The Venomous Abyss list their bosses and abilities without a pull. Added `/prio bw` to print what BigWigs content PRIO can see, if anything still looks off.

## 0.9.1 (alpha)
**Raid cooldown planner (new "Encounters" tab).** Assign cooldowns to fight timings or boss abilities per encounter; PRIO takes those cooldowns *out* of your normal rotation and recommends them when their trigger fires — a triggered cooldown jumps to the primary slot while the rest of the strip keeps your usual rotation.
- **Triggers:** at a time from the pull, on a boss cast (via BigWigs, matched by spell — with an occurrence count for "the 2nd one"), or on a phase. Boss-cast and phase triggers need **BigWigs** (the combat log isn't readable in 12.1); time triggers work without it.
- **Import MRT notes.** Paste a lorrgs or guild MRT note and PRIO extracts just *your* cooldowns, decoding `{time:}` / `SCC` / phase tags into triggers. Review before it goes live.
- **Abilities from BigWigs — no pull needed.** Pick a raid from the new dropdown and PRIO force-loads that raid's BigWigs modules on the spot, so the encounter and boss-cast pickers list real boss names and their full ability lists without ever entering the instance. Cached so they persist afterward.
- On-cooldown safety: if an assigned cooldown has drifted onto cooldown when its window opens, PRIO simply flows the normal rotation instead of nagging.

**Fonts.** The UI now uses Saira Condensed (headers) + Barlow (body); both, plus Expressway and Fira Sans, are selectable for the in-game strip's keybind/name text. Falls back to the game font if media is missing. Backdrop colors matched to the design mockup.

## 0.9.0 (alpha)
**Options UI facelift.**
- **Bundled UI fonts** with an automatic fallback to the default game font if the files are ever missing.
- **Sidebar redesign.** Grouped navigation with an accent left-bar + dot marking the active page, hover states, a two-tone **PR·IO** wordmark, and your current spec profile shown under it.
- **New "Raid" section** — the home for the encounter cooldown planner. See `docs/encounter-planner.md` for the design.

## 0.8.2 (alpha)
Retribution polish from live testing:
- **Hammer of Wrath now reads its "can be cast" buff** (execute range / Avenging Wrath) as a clean signal instead of guessing from the target's health, which is often unreadable in combat. The Hammer of Wrath lines gate on it (with the usable flag as a fallback if you don't track the buff), it drives the icon proc-flash, and it shows in the debug windows. New named condition: "Hammer of Wrath castable".
- **Predicted cooldowns for Execution Sentence (60s), Divine Toll (60s), and Wake of Ashes (30s).** These are fixed (non-haste) cooldowns, so the predicted timer stays accurate — it powers "cooldown remaining" conditions and more accurate placement of the big cooldowns in the "next" queue. Divine Toll automatically accounts for **Quickened Invocation** (−30s), the one talent that changes these.

Reset lists to default to pick up the updated Hammer of Wrath gating.

## 0.8.1 (alpha)
**New spec: Retribution Paladin (Herald of the Sun).** Single-target and AoE priorities built from the Herald of the Sun guide and cross-checked against three top logs.
- **Holy Power is read directly** (it's a discrete resource), so the "5 Holy Power" dumps and the 3-Holy-Power spends are exact.
- **Divine Arbiter** (the empowered Divine Storm / Final Verdict proc) and **Art of War** are read from your Cooldown Manager and, as a fallback, from the button proc-glow — surfaced as named editor conditions ("Divine Arbiter proc", "Art of War proc").
- **Hammer of Wrath runs on 2 charges**, predicted the same way as other secret charge counts, so the "dump at 2 charges" line works.
- **Judgment and Blade of Justice** are woven in as on-cooldown builders (the simplified guide priority leaves them implicit; the logs show they're core to keeping Holy Power flowing). Crusading Strikes is your auto-attack replacement, so it's intentionally not in the list.
- **Rotation Debug window** (`/prio rotdebug`) and a configurable opener (Blade of Justice → Avenging Wrath → Execution Sentence → Wake of Ashes → Final Verdict → spend → Divine Toll).

## 0.8.0
First stable of the 0.8 line — **Windwalker Monk is now fully tuned** for both hero trees (Shado-Pan and Conduit of the Celestials), single-target and AoE.
- **Shado-Pan:** separate tuned ST and AoE lists (AoE is a Fists-of-Fury-pooling build — Tiger Palm and a free Energy-Burst Blackout Kick bank Chi, spenders hold while Fists is coming up). Cleave tier removed (one shared shape). Zenith fires at 2 charges or on its lit-up glow (20 Tigereye Brew stacks).
- **Conduit:** the Xuen → Celestial Conduit → Zenith burst, log-validated priority, and Celestial Conduit now also requires Whirling Dragon Punch to be on cooldown.
- **Aggressive free-proc spending:** Blackout Kick! / Combo Breaker and Dance of Chi-Ji are dumped on their glow (their stack counts aren't readable in combat), so they don't waste to timeout or overcap.
- **New Rotation Debug window** (`/prio rotdebug`): live proc glows, key buffs, and predicted Tigereye Brew stacks.
- **Proc glows as named conditions** in the editor: "Zenith lit up", "Blackout Kick! proc", "Dance of Chi-Ji proc".
- **Hero-split, configurable openers** for Shado-Pan and Conduit (ST + AoE).

Reset lists and openers to default to pick up the tuned defaults.


## 0.7.22 (alpha)
- **Conduit:** Celestial Conduit (line 5, both ST and AoE) now also requires **Whirling Dragon Punch to be on cooldown** — it builds Heart of the Jade Serpent only when WDP isn't available. Reset lists to default to pick it up.
- **Windwalker openers updated (all four).** Shado-Pan (ST & AoE): Tiger Palm → Zenith → Strike of the Windlord → Fists of Fury → Rising Sun Kick. Conduit (ST & AoE): Tiger Palm → Invoke Xuen → Zenith → Strike of the Windlord → Fists of Fury → Rising Sun Kick. Hit "Reset to default" on an opener to pick it up.


## 0.7.21 (alpha)
- **Shado-Pan AoE:** the free Energy-Burst Blackout Kick line (#4) now gates on the **Blackout Kick! proc** preset (glow OR proc/Combo Breaker buff) instead of the raw buff, so it triggers even when the proc buff isn't readable. Reset lists to default to pick it up.


## 0.7.20 (alpha)
- **Shado-Pan rotation finalized.** ST and AoE are separate lists again (cleave stays hidden and aliases the AoE list). The AoE list is the user's Fists-pooling build: Tiger Palm and a free Energy-Burst Blackout Kick bank Chi for Fists of Fury, and the AoE spenders (Spinning Crane Kick / Rising Sun Kick / filler Blackout Kick) gate on Fists being on cooldown so they don't drain the pool right before it comes up. Reset lists to default to pick it up.


## 0.7.19 (alpha)
- **Windwalker drops the Cleave tier from the UI.** Windwalker uses one shared list for all target counts, so the Cleave tab is gone from the priority editor, the "Live mode (what's shown)" selector now offers only Auto / ST / AoE, the "Cleave at (enemies)" slider is hidden, and auto mode never resolves to cleave (it goes straight ST → AoE). No reset needed — takes effect on reload.


## 0.7.18 (alpha)
- **Fixed Windwalker glow conditions rendering as a blank "—" in the condition editor.** Glow clause types are only surfaced through named presets, but the default lists were authored with a raw glow clause, so lines like Zenith's "lit up" second condition showed as an empty row. The lists now reference the presets (`Zenith lit up`, `Blackout Kick! proc`, `Dance of Chi-Ji proc`), so they display their label — and the Shado-Pan Dance/BoK! proc lines are now flat, fully editable rows instead of a read-only nested group. Evaluation is identical. Reset lists to default to pick it up.


## 0.7.17 (alpha)
- **Shado-Pan Windwalker now runs a single tuned list for every mode.** ST, cleave, and AoE all share one priority (Windwalker doesn't need a distinct cleave rotation), replacing the old split ST/AoE defaults with the user's tuned Shado-Pan rotation: Zenith on 2 charges / glow, Whirling Dragon Punch, Zenith Stomp, energy-dump Tiger Palm, Fists, Rushing Wind Kick proc, Dance+Unbroken SCK, Rising Sun Kick, aggressive Blackout Kick! dump, Touch of Death, then Chi-building/filler. Conduit ST/AoE are unchanged. Reset lists to default to pick it up.


## 0.7.16 (alpha)
- **Shado-Pan now spends free procs aggressively.** Both the Shado-Pan ST and AoE lists dump Blackout Kick! (and Combo Breaker) and Dance of Chi-Ji the moment they proc — glow-gated, placed right after Fists of Fury — instead of leaving them buried near the bottom where they'd time out or overcap. Since the proc *stack counts* aren't readable in combat, a wasted proc is silently lost, so this protects your resource economy. Shado-Pan Zenith also dumps on its lit-up glow (20 Tigereye stacks), matching Conduit. Reset lists to default to pick it up.


## 0.7.15 (alpha)
- **Windwalker glow signals are now pickable conditions.** When you add or edit a condition, the type dropdown now offers named presets: **Zenith lit up (20 Tigereye stacks)**, **Blackout Kick! proc**, and **Dance of Chi-Ji proc** (each reads the Cooldown-Manager glow — the only in-combat-readable form of these), plus **Heart of the Jade Serpent up** and **Zenith window active**. No need to know the glow spell IDs.


## 0.7.14 (alpha)
- **New Rotation Debug window for Windwalker.** Run `/prio rotdebug` (or `/prio rotation`) to open a standalone window showing the raw signals the rotation keys off: the Zenith glow (your 20 Tigereye Brew stacks "lit up" state), the Blackout Kick! and Dance of Chi-Ji proc glows, key buffs (Heart of the Jade Serpent, Zenith window, Unbroken Rhythm, Combo Breaker), and the predicted Tigereye Brew stack count.
- **Windwalker spends free procs more aggressively.** Because Blackout Kick! and Dance of Chi-Ji stack *counts* aren't readable in combat, PRIO now dumps them on their glow/buff (placed high in both Conduit lists) so they don't overcap. Reset lists to default to pick it up.


## 0.7.13 (alpha)
- **Windwalker openers are now hero-split and configurable.** Options → Opener has a "Hero opener to edit" switch (Shado-Pan / Conduit), each with its own ST and AoE sequence. Conduit opens the Xuen → Celestial Conduit → Zenith burst; Shado-Pan is Zenith-centric. The opener's "wait for cooldowns ready" gate is hero-aware too. Existing custom openers carry over as a shared fallback until you make a hero-specific one.


## 0.7.12 (alpha)
- **Zenith's overcap dump now reads the real "lit up" state instead of predicting stacks.** When you hit 20 Tigereye Brew stacks, Blizzard glows Zenith on the Cooldown Manager — PRIO now gates the 2nd-charge dump on that glow (a clean read), which is more accurate than the predicted stack count. Reset lists to default to pick it up.


## 0.7.11 (alpha)
- **Fixed "dead" condition rows in the editor.** A condition with a nested group (e.g. `A OR (B AND C)`) used to show a blank, un-editable row. The condition editor now renders any nested group as a read-only `( … )` summary. The Conduit Zenith line is also split into two clean rows (burst cast / overcap dump) so it's fully editable. Reset lists to default to pick up the split.


## 0.7.10 (alpha)
- **Zenith's overcap dump now waits for 20 Tigereye Brew stacks.** Zenith consumes up to 20 stacks to buff its crit, so dumping the 2nd charge early wastes value. Tigereye Brew stacks are secret, so PRIO predicts them (every 3 Chi spent = +1 stack, cap 30, Zenith eats 20) and holds the dump until you have 20. The burst Zenith (right after Celestial Conduit) still fires regardless. Debug shows predicted Tigereye stacks. Reset lists to default to pick it up.


## 0.7.9 (alpha)
- **Conduit Zenith timing now matches the logs precisely.** Top players cast Zenith right after Celestial Conduit in the burst (Xuen → Celestial Conduit → Zenith), and dump the 2nd charge only to avoid overcapping. Zenith is now recommended right after Celestial Conduit, or at 2 charges — so you get the burst cast at 1 charge and the overcap dump, but it won't fire randomly mid-fight. Reset lists to default to pick it up.


## 0.7.8 (alpha)
- **Conduit now recommends casting Zenith.** Based on the logs (Zenith is popped in the burst window and its 2nd charge is never wasted), it's added high with the burst cooldowns, gated on being at 2 charges — you spend the first charge on judgment during burst, and PRIO flags the second before it overcaps. Reset lists to default to pick it up.


## 0.7.7 (alpha)
- **Conduit now actually recommends casting Invoke Xuen.** Both Conduit lists were missing a line to press Xuen itself — it's added high in the priority, gated to fire when Celestial Conduit is ready, so you press Xuen to open the Celestial Conduit window (its main role in Midnight). Reset lists to default to pick it up.


## 0.7.6 (alpha)
- **Conduit single-target: restored the two lines dropped in 0.7.5** — Strike of the Windlord (held for the Xuen window, alongside Whirling Dragon Punch) and Slicing Winds. The ST list now matches the Icy Veins guide line-for-line (17 lines). Reset lists to default to pick it up.


## 0.7.5 (alpha)
- **Conduit Windwalker rebuilt to match top-player logs.** Both the single-target and cleave/AoE lists now faithfully follow the Icy Veins Conduit priority, cross-checked against three top Conduit logs (consistent: Tiger Palm ~22%, Rising Sun Kick ~16%, Fists of Fury ~14%, Rushing Wind Kick ~5%). Rising Sun Kick is now cast on cooldown (Heart of the Jade Serpent spams it) and Rushing Wind Kick is properly included in the AoE list. Reset your Windwalker lists to default to pick it up.


## 0.7.4
- **Keybind nudge — "Don't remind me" resets each update.** Muting the nudge for a spec now lasts only until the next PRIO version with changelog notes, then it comes back once — since a new version can add abilities worth binding. (Per-ability **Ignore** still sticks.)

## 0.7.3
- Keybind nudge — reworded the Ignore / Don't remind me confirmation prompt.

## 0.7.2
- **Keybind nudge — confirm before dismissing.** **Ignore** and **Don't remind me** now ask you to confirm first, so you don't silence the nudge by accident.

## 0.7.1
- **Keybind nudge.** On login, if the active spec has abilities PRIO can recommend that you don't have a key for, a small panel pops up listing them — bind each on your bars and its row turns green. Because it's easy to end up clicking an ability PRIO told you to press. Open it anytime with `/prio binds`.
  - Honors override abilities (e.g. Moonlight Chakram shares Trueshot's key) so they aren't false-flagged, and skips passives and abilities you don't know.
  - Cast something from a macro? Hit **Ignore** on its row to silence it for that spec. Or **Don't remind me** to mute the panel for that spec entirely. It shows at most once per session and never nags.

## 0.7.0
- **Marksmanship Hunter added.** Full Sentinel and Dark Ranger support (auto-selected from your hero talent), built to the same bar as the other specs.
  - **Sentinel** default rotation: hold Trueshot to line up with Explosive Shot, the Explosive Shot double-cast (Unstable Trigger), Moonlight Chakram inside Trueshot, Precise Shots spending (Kill Shot / Arcane), and Aimed Shot on charges.
  - **Trueshot** gets a predicted cooldown and duration that account for Can't Miss (+2s) and Calling the Shots (−30s), for the "Trueshot soon" hold logic.
  - **Moonlight Chakram** tracked correctly through the Trueshot-button override — suggested once per Trueshot and cleared after use.
  - **Target Switch** action node you can drop anywhere in the priority with your own condition.
  - Focus-affordability dimming, an Aimed Shot charge+haste model, and a pet check gated on Unbreakable Bond (inert on Lone Wolf).
  - Hunter's Mark upkeep is included but still being finalized (see Rotation Debug); it stays inert until the right per-target read is confirmed, so it won't misfire.

## 0.6.20
- **Marksmanship — Hunter's Mark diagnostic.** Target auras are likely secret in combat, so Rotation Debug now shows the Hunter's Mark read **two ways** — the CDM buff frame and the target unit aura — side by side. With a marked target, note which reads "up"; then swap to an unmarked target and watch which one clears. Whichever follows the swap is the per-target signal, and the upkeep line will be wired to it. Until then the line stays inert (it won't misfire).

## 0.6.19
- **Marksmanship — Hunter's Mark now tracked per-target.** It's read as the debuff on your *current target* (UnitAuraID 257284), not the Cooldown Manager buff — so it correctly re-prompts when you swap to an unmarked target, and never nags when you have no target or the read is unavailable. The Hunter's Mark upkeep line is back in the Sentinel and Dark Ranger defaults, and Rotation Debug shows the live "Hunter's Mark (target)" read. Two new conditions — **"Hunter's Mark missing (target)"** and **"Hunter's Mark on target"** — are available in the editor.

## 0.6.18
- **Marksmanship — Moonlight Chakram tracking fixed properly.** Its button glow doesn't read (it's not a proc overlay) and its cooldown always reads ready, so PRIO now gates it on **Trueshot being active** plus a once-per-window flag that correctly handles the override — a Trueshot-key press *while Trueshot is active* is counted as the Chakram cast. So it's suggested once during Trueshot and doesn't come back after you use it. Added a **"Chakram available"** condition you can drop on any line.

## 0.6.17
- **Marksmanship — "Chakram glowing" is now a selectable condition.** You can add it (plus the individual Chakram / Trueshot icon-glow reads) to any priority line in the condition editor, to tune the Moonlight Chakram timing yourself.

## 0.6.16
- **Marksmanship — Moonlight Chakram now tracked by its glow, and shows the Trueshot keybind.** Chakram *replaces* the Trueshot button, so its own cooldown read is unreliable. PRIO now reads its "castable" state from the icon **glow** (which clears once you use it), so it's suggested only while actually available and only once per Trueshot. Its keybind now mirrors Trueshot's, and Rotation Debug shows the Chakram/Trueshot glow.

## 0.6.15
- **Marksmanship — Moonlight Chakram no longer double-recommended.** After you use it in Trueshot the button keeps reading "ready", so it was suggested a second time. Both Chakram lines now also gate on a "used this window" flag (reset when you press Trueshot), so it shows once per Trueshot. Rotation Debug shows the flag.

## 0.6.14
- **Marksmanship — Sentinel default finalized (ST + AoE).** The tuned Sentinel priority now ships for both single-target and AoE — the Aspect of the Hydra Multi-Shot line self-gates on 2+ targets, so one list covers both — replacing the separate AoE list.

## 0.6.13
- **Action nodes are now addable in the priority editor.** The "+ Add ability" picker lists action nodes (like Marksmanship's **Target Switch**) alongside spells, so you can drop one anywhere in a list and set its condition like any other row. Action rows show their label + icon and open the condition editor on click.

## 0.6.12
- **New: action nodes — "Target Switch" for Marksmanship.** A priority row can now be a spell-less instruction that shows a labeled icon whenever its condition passes (always "off cooldown"). Marksmanship uses it for **Target Switch** — the desaturated arrows icon with a "Target Switch" label — placed before Trueshot to prompt swapping off an already-marked target. It's a general building block any spec can use.

## 0.6.11
- **Marksmanship — Sentinel AoE handles Trick Shots / Aspect of the Hydra.** The two AoE-defining talents (the Trick Shots vs Aspect of the Hydra choice node) are now talent-gated lines in the Sentinel AoE list: Trick Shots activates the Aimed / Rapid Fire ricochet via Multi-Shot on 3+; Aspect of the Hydra spends Precise Shots on Multi-Shot at 2+. On a pure single-target build both stay inert (AoE plays like ST).

## 0.6.10
- **Marksmanship — Sentinel / Dark Ranger variant split.** Added the hero-style variant system (auto-selected from Black Arrow): your tuned **Sentinel** lists plus a first-pass **Dark Ranger** single-target priority (Black Arrow as the Precise spender + core cooldown, Wailing Arrow, Aimed-in-Trueshot). Also fixed variant auto-detection, which was always falling back to Sentinel.

## 0.6.9
- **Marksmanship — tuned Sentinel ST/AoE as the default.** Shipped the hand-tuned single-target priority: Explosive Shot / Volley on cooldown, Trueshot held until Explosive is 15s+ out (then popped right after Explosive), Moonlight Chakram inside Trueshot, Precise Shots spent on Kill / Arcane Shot, Aimed Shot on cooldown, Steady Shot filler. Without Trick Shots the AoE list is identical (a Trick Shots AoE variant is coming).

## 0.6.8
- **Marksmanship — Moonlight Chakram no longer over-recommended.** During Trueshot the button becomes Moonlight Chakram, usable once. PRIO now suggests it a single time near the end of the Trueshot window (~5s left) — tracked so it won't re-appear every global cooldown until you press it.

## 0.6.7
- **Marksmanship — pet lines gate on Unbreakable Bond.** MM is petless (Lone Wolf) without the Unbreakable Bond talent, so the Call Pet / Revive Pet lines now only appear when you've taken it — no stray pet suggestions on a Lone Wolf build.

## 0.6.6
- **Marksmanship — Trueshot duration and cooldown-reduction tracking.** PRIO now times Trueshot's buff (15s, +2s with **Can't Miss, Won't Miss**) so "seconds left on Trueshot" gates read (e.g. Moonlight Chakram near the end), and its predicted cooldown accounts for **Calling the Shots** (120s → 90s). Rotation Debug shows both the duration and cooldown left.

## 0.6.5
- **Marksmanship — Hunter's Mark is now a first-class tracked buff**, so the setup and condition editor recognise it, with a "Hunter's Mark" row in Rotation Debug to watch the read. PRIO reads it from your Cooldown Manager's Tracked Buffs.

## 0.6.4
- **Marksmanship — Explosive Shot cooldown tracking (Unstable Trigger aware).** Added a predicted 30s cooldown for Explosive Shot. Unstable Trigger lets you fire it a second time within 3 seconds, and the 30s runs from the *first* press — so the second cast no longer restarts the timer. Rotation Debug shows the Explosive Shot cooldown alongside Trueshot.

## 0.6.3
- **Marksmanship — tracking leans on booleans + charges.** Dropped predicted-cooldown tracking for everything except **Trueshot** (2 min, for the hold/delay logic). Short cooldowns just read the live ready flag, and the rotation gates on buffs (Precise Shots, the mark, Trick Shots, Unstable Trigger, Bullseye) and Aimed Shot charges.

## 0.6.2
- **Marksmanship — tracked IDs corrected from the live Cooldown Viewer.** Lock and Load (194595), Bullseye (204089), and the target mark is now **Spotter's Mark** (1219616), which becomes Sentinel's Mark once you take the Sentinel hero talent. Added **Unstable Trigger** (the Explosive Shot double-cast) and **Bulletstorm** tracking; dropped the Streamline / Lunar Storm guesses (not present without the talent/hero). While levelling, lines for abilities you haven't learned yet (Kill Shot, Black Arrow, Wailing Arrow) stay inert and light up as you get them.

## 0.6.1
- **Marksmanship Hunter — tracking rebuilt (Sentinel).** Corrected the abilities, buffs, and predicted cooldowns for 12.1 (Precise Shots, Trick Shots, Sentinel's Mark, Moonlight Chakram, the Aimed Shot charge/haste model, and Trueshot / Rapid Fire / Volley cooldown tracking), and added a first-pass Sentinel rotation, the pet check, Hunter's Mark upkeep, and Focus-affordability dimming. A few buff IDs (Bullseye, Streamline, Lunar Storm) are still being verified in-game — work in progress.

## 0.6.0
Sixth stable release — headlined by **Beast Mastery Hunter**, built and tuned end-to-end for 12.1 (Midnight). Everything since 0.5.0.

**Beast Mastery Hunter (new)**
- Full **Pack Leader** (default) and **Dark Ranger** priority lists — single-target and AoE — with the hand-tuned Pack Leader rotation shipping as the default, and spell/buff IDs verified against the live client.
- Reads only what's actually readable in combat: **Howl of the Pack Leader** from the Kill Command glow; **Cobra Fang / Nature's Ally / Beast Cleave / Hunter's Mark / Bestial Wrath** from your Cooldown Manager; and **Focus affordability** from the game's clean insufficient-power flag (the Focus number itself is secret).
- **Charges rebuilt:** the exact 0/1/2 count for Barbed Shot / Kill Command via the charge-aware cooldown (fixes a "reads 1 when it's 0" bug that affected every 2-charge spell), plus haste-correct next-charge prediction — the recharge *time* is secret, so "about to cap" gates on the readable count.
- **Pet check** at the top of every list (Call Pet if you have none, Revive Pet if it's dead), **Hunter's Mark** upkeep, Bestial Wrath cooldown tracking, and cast-triggered cooldown-reduction modelling for Kill Command / Barbed Shot.

**Display & engine (all specs)**
- Unaffordable spenders are now shown **dimmed** (slightly desaturated) instead of hidden — a "press this once your resource is up" cue, driven by the clean insufficient-power flag.
- New conditions: **Next charge ≤ / ≥ X sec** (charge spells), **No pet / Pet dead**, and enemy target-debuff checks.
- Rotation Debug (`/prio rotdebug`) shows live charges + seconds-to-next and cooldown timers inline per ability.

## 0.5.17
- **Beast Mastery — the pet check is now editable list lines** at the top of both ST and AoE (Call Pet if you have no pet, Revive Pet if it's dead), instead of a hidden guardian. Same behavior — shown before everything else — but now you can see and reorder them in the condition editor. Added **No pet** / **Pet dead** as conditions you can use on any line.

## 0.5.16
- **Beast Mastery — pet check.** If your pet is dead or missing, PRIO now shows **Revive Pet / Call Pet** before anything else — a guardian that runs in and out of combat and can't be edited away, since your whole rotation depends on having a pet.
- **Empowered Kill Command now keys on the Nature's Ally buff** (not the talent), with a plain Kill Command fallback beneath it so Kill Command still fires on cooldown when the buff isn't up.

## 0.5.15
- **Beast Mastery — fixed the "no Nature's Ally talent" Kill Command condition.** It was pointing at the Nature's Ally *buff* ID instead of the *talent node*, so it showed "—" in the condition editor and didn't resolve. It now uses the correct talent (1273126) and reads as "Nature's Ally", so the plain Kill Command line correctly applies only on builds that don't take Nature's Ally.

## 0.5.14
- **Beast Mastery — Pack Leader default lists updated to the tuned in-game version.** Single-target and AoE now ship the hand-tuned Pack Leader priority: Focus-gated spenders (shown only when affordable), the Howl / Nature's Ally Kill Command split with last-charge banking before Bestial Wrath, Wild Thrash right after Bestial Wrath and on cooldown, Bestial Wrath held for Wild Thrash / Beast Cleave, and Hunter's Mark upkeep. Reset a mode to default to pick these up if you've customized.

## 0.5.13
- **Beast Mastery — Hunter's Mark is now maintained on your target.** PRIO reapplies Hunter's Mark when the target is missing the 3% damage-taken debuff (e.g. after a target swap), reading it from your Cooldown Manager's Tracked Buffs.
- **Fixed the Beast Cleave tracking ID (now 115939).** The previous ID never matched what the game actually tracks, so the AoE "keep Beast Cleave up" lines couldn't read it — they work now. Make sure Beast Cleave is on your Cooldown Manager (it shows as a Tracked Bar) so Wild Thrash refreshes it correctly.

## 0.5.12
- **Beast Mastery — unaffordable spenders are shown dimmed, not hidden.** When you can't yet afford Kill Command / Cobra Shot / Wild Thrash, the icon stays in place slightly desaturated (a "press this once your Focus is up" cue) instead of vanishing. It uses the game's clean insufficient-power flag, so it's exact even though the Focus bar is secret in combat — the dim clears the instant you have the Focus.

## 0.5.11
- **Beast Mastery — Focus spenders are now gated on affordability.** Kill Command, Cobra Shot, and Wild Thrash (plus the other Focus costs) only show when you can actually afford them. Focus is secret in combat, but the game exposes a clean "insufficient power" flag even so — so this is exact, with no guessing: the spender appears the instant you have the Focus and stays hidden when you don't.

## 0.5.10
- **Fixed the charge count reading 1 when it was actually 0.** The count was derived from WoW's "usable" flag, which ignores cooldown/charges and reads *true even at 0 charges*. It now uses the charge-aware cooldown — the same signal that makes Lava Burst castable at 1/3 but not 0/3 — so Barbed Shot / Kill Command show the true 0/1/2. (Applies to every 2-charge spell, not just Hunter.)
- **Beast Mastery charge maintenance now gates on the readable count, not a predicted timer.** We confirmed in-game that the recharge *time* is fully secret in combat (both game reads come back blank), so "about to cap" is simply "at 2 charges" — exact and drift-free. Rotation Debug shows the true count and, out of combat, the recharge; in combat it honestly says "recharge secret".

## 0.5.9
- **Diagnostic build for charge-timer drift.** The charge-spell rows in `/prio rotdebug` now show the count + its source (**clean**/**secret**) and both readable recharge candidates — `dur:` (charge-duration object) and `cd:` (spell cooldown) — so we can see exactly which reads survive combat and fix the drift at the source. `--` means that read is currently secret/unavailable.

## 0.5.8
- **Rotation Debug (`/prio rotdebug`) now shows charges and cooldown seconds inline.** The Abilities section reads, e.g., `on CD / unusable   1/2  next 3.2s (pred)` for charge spells (Barbed Shot, Kill Command) and `28s left` for tracked cooldowns (Bestial Wrath) — tagged **live/pred** so you can see whether the recharge read is live or predicted, and watch the "about to cap" and Bestial Wrath timers where you're already looking.

## 0.5.7
- **Beast Mastery — charge timer re-anchors on every charge gained.** On top of the haste-correct prediction, the moment Barbed Shot / Kill Command actually gains a charge (a readable event even in combat) PRIO restarts the next-charge timer from that instant — so any accumulated drift, including from effects it doesn't model (e.g. Pack Mentality's beast-summon reduction), is wiped clean each recharge cycle. The "about to cap" call should now stay accurate all fight.

## 0.5.6
- **Beast Mastery — Barbed Shot / Kill Command "about to cap" is now haste-correct.** The game's own charge-recharge read turns out to be secret in combat, so PRIO predicts the next-charge time from the recharge base and your **live haste** (base ÷ (1 + haste%)) rather than a fixed duration — the timer no longer drifts as your haste changes. (Barbed Scales and the other cast-triggered reductions are already folded in; Pack Mentality's occasional beast-summon −4s is the only remaining unmodeled nudge.)

## 0.5.5
- **Beast Mastery — fixed Barbed Shot / Kill Command charge-timer drift.** The "next charge in Xs" (and the "about to cap" Barbed Shot check) now reads the game's own recharge — which is correctly hasted — instead of a fixed-duration prediction that drifted with haste and unmodeled cooldown reductions. The cast-based prediction stays only as a fallback.
- Rotation Debug tags each charge row **(live)** or **(predicted)** so you can see whether that readable recharge value stays available in combat or goes secret.

## 0.5.4
- **Beast Mastery — cooldown-reduction modeling.** The predicted Kill Command / Barbed Shot recharge — and so the "Next charge ≤ X sec" gates and the Rotation Debug seconds — now account for the cast-triggered cooldown reductions: Cobra Shot −1s Kill Command, War Orders −3s Kill Command (on Barbed Shot), Barbed Scales −2s Barbed Shot (on Cobra Shot), and Killer Cobra's Kill Command reset during Bestial Wrath. "Next charge in Xs" now reflects how fast they actually come back. (Pack Mentality's beast-summon and Master Handler's per-tick reductions are periodic, so they stay handled by the live charge read.)

## 0.5.3
- **Beast Mastery — quantified, tunable timing.**
  - New condition **"Next charge ≤ / ≥ X sec"** for charge spells (Barbed Shot, Kill Command) — the seconds until the next charge lands. The plain "Cooldown" condition can't show this (it reads 0 while you still have a charge banked).
  - Bestial Wrath's cooldown now reads in combat, so **"Cooldown ≤ X sec"** on Bestial Wrath is your editable *"Bestial Wrath in less than X seconds"* gate.
  - Barbed Shot now fires at 2 charges **or when the next charge is within ~1.5s** (about to cap), not only at the hard cap.
  - Rotation Debug shows Kill Command / Barbed Shot as **charges + seconds to next**, and Bestial Wrath as **cooldown seconds left**.
- **Cobra Fang is the 4-set tier bonus** — its tracking is now optional, so Setup won't flag it red without the set (those lines stay inert until you have it).

## 0.5.2
- **Beast Mastery: simplified to ST and AoE only.** Dropped the separate Cleave tier — the AoE list now covers 2+ targets, so there are just two mode tabs to tune.

## 0.5.1
**Beast Mastery Hunter — full rotation rebuild (12.1 Midnight).** The placeholder Beast Mastery lists are replaced with a complete, tuned build for both hero trees — **Pack Leader** (default) and **Dark Ranger** — each with its own single-target, cleave, and AoE lists you can customize.
- **Reads your real proc signals:** Howl of the Pack Leader is detected from the **Kill Command glow** (so the empowered Kill Command is suggested the instant it lights up), Cobra Shot is prioritized at **4 stacks of Cobra Fang**, and Nature's Ally empowers Kill Command.
- **Bestial Wrath cooldown is tracked** (30s with The Beast Within), so Barbed Shot is refreshed right before it — keeping Frenzy up across the burst window without needing to see the pet buff.
- **AoE** builds and holds Beast Cleave with Wild Thrash (which replaced Multi-Shot); Dark Ranger opens Beast Cleave with Black Arrow and uses the Withering Fire / Wailing Arrow window.

## 0.5.0
Fifth stable release — headlined by a **redesigned Setup** and the finalized **Outlaw Trickster** lists. Everything since 0.4.11.

**Setup (`/prio setup`) rebuilt**
- General checks up top (**Cooldown Manager active**, nameplates), then a **two-column** layout: **Ability cooldowns** (left, validation — for your own cooldown display; PRIO reads cooldowns directly) and **Auras to add** (right, *required* — PRIO reads buffs only from the Cooldown Manager).
- **Auto-derived from your real rotation** — the required auras come straight from the priority conditions (default *and* custom), so it can't miss one and doesn't list buffs the rotation never reads. **Glow-driving abilities** (e.g. Pistol Shot for Opportunity) are flagged required.
- Status updates **live** as you edit the Cooldown Manager; **re-opens after each update** to re-verify; rows no longer overlap; build-specific auras (4-set) show as optional.

**Outlaw**
- Finalized Trickster default ST/AoE lists; corrected two tracked-aura IDs (Loaded Dice, Flawless Form).

## 0.4.16
- **Setup: glow-driving abilities are now flagged as required.** Some reads use an ability's proc *glow* (e.g. Outlaw reads Opportunity from Pistol Shot's glow), which only lights up when that spell is present — so those show in the Abilities column tagged **(glow)** and turn red until added, instead of being merely recommended. Columns reframed: left is **"ability cooldowns — validation"** (confirm your cooldowns are tracked for your own display), right is **"auras to add to your Cooldown Manager"** (required — PRIO reads these).
- Dots update **live** as you add/remove spells in the Cooldown Manager, and on an update the Setup no longer stacks on top of the changelog (it opens after you close it).

## 0.4.14
- **Setup polish:** the intro text no longer overlaps the first row (rows start below it now), and a build-specific aura like **Fang Strike (4-set)** shows amber "optional" instead of red "required" when you don't have the set — so non-tier-set players aren't told to track something they don't need.

## 0.4.13
- **Setup redesigned into a cleaner, clearer checklist.** `/prio setup` now shows general checks up top (Cooldown Manager active, nameplates), then a two-column layout: **Abilities** on the left (add to your Cooldown Manager's Essential/Utility — recommended, so your cooldowns show) and **Auras** on the right (add to Tracked Buffs — *required*, PRIO reads these). Rows grow to fit their text (no more overlap), and it drops the misleading entries that weren't actually needed (e.g. the "Between the Eyes debuff window"). It also **re-opens after each update** so you can re-verify — handy since an update can add a newly-required aura.
- **"Apply recommended settings" now enables the opener and the primary glow.**

## 0.4.12
- **Setup (`/prio setup`) is now robust — it can't miss a required aura.** Two additions: a **"Cooldown Manager active"** check at the top (PRIO reads all your buffs/debuffs from Blizzard's Cooldown Manager — without it, it's blind in combat, and now you're told so directly), and the checklist now **auto-derives every aura your rotation actually gates on** from the priority lists themselves and lists any that were missing. This closes gaps like Outlaw's Adrenaline Rush, and Elemental's Stormkeeper / Purging Flames, that the hand-written lists had omitted. Nothing existing was removed — only missing items added.

## 0.4.11
- **Outlaw — finalized Trickster default lists.** Two tuning tweaks: Killing Spree during Adrenaline Rush now also requires AR to be on cooldown (fires inside the AR window), and single-target **Stealth** only shows when you're **not already stealthed** (AoE keeps it on always). Reset to default (per mode) to pick these up if you've customized. Also corrected two tracked-aura IDs (Loaded Dice → 256171, Flawless Form → 441326, the buff auras rather than the talents).

## 0.4.10
Fourth stable release — full **Outlaw Fatebound** support and a big round of Elemental & Outlaw fixes. Everything since 0.4.0.

**Outlaw Rogue**
- **Fatebound hero tree** — a Trickster / Fatebound split, auto-selected from your talents (like Arms' Slayer / Colossus). Both share tuned ST/AoE defaults, each still customizable per hero.
- **New tuned default lists** — a Stealth opener, supercharge-aware finishers, Killing Spree during Adrenaline Rush, the 4-set free Dispatch, and a Fatebound **Deal Fate** line that self-activates only on that talent.
- **Supercharged Combo Points** (Supercharger talent) tracked, with new "Supercharged CP ≥ / ≤ / = N" conditions.
- **Finishers fire at the combo points you set**, not only at max — the game reports a finisher's cost as its maximum, which was overriding your own condition (0 CP still correctly blocks).
- **Stealth** added as an ability; new **Stealthed / Not stealthed** condition (covers Stealth, Vanish, Shadow Dance).

**Elemental Shaman**
- **Spenders gate on the game's readable insufficient-power flag** instead of predicted Maelstrom — exact, no drift; fixes both showing too early and being held back while you overcap.
- **Flame Shock's passive (per-tick) Maelstrom** is now counted and **Chain Lightning scales per target**, so the prediction tracks your real Maelstrom far better.
- **4-set (Ophidian Oracle) free spender** read from the Cooldown Manager glow — not withheld, and not mispredicted as draining Maelstrom.

**Engine & editor**
- **New "=" (equals) operator** for count conditions — Combo Points/Resource, Opportunity, Supercharged CP, Buff stacks, Charges, and Enemies.
- **Fixed the Rotation Debug window** showing some "≥" / glowing / usable conditions' pass/fail inverted (display-only; the rotation itself was always correct).

## 0.4.0
Third stable release — headlined by full **Outlaw Rogue** support, plus engine improvements that help every spec. Everything since 0.3.0.

**Outlaw Rogue (Trickster)**
- Complete single-target and AoE priorities and the opener.
- **Roll the Bones read exactly.** PRIO figures out your roll's stage from combo-point *timing* — a stage-2+ roll makes Sinister Strike generate an extra combo point, landing an instant beat before a double-strike does — so it rerolls a stage-1 roll and never a good one.
- **Opportunity tracked (0/3/6)** by detecting Sinister Strike double-strikes from that same timing, driving the Pistol Shot lines. New adjustable "Opportunity ≥ N" condition.
- **Keep It Rolling** is a movable advisory alert (only you can tell if a roll's a 3/Jackpot worth extending); the free **Dispatch** keys off the 4-set **Fang Strike** buff.

**Engine (all specs)**
- The queue now predicts combo-point generation, so the upcoming icons build toward a finisher and back down.
- Abilities unusable *only* because you're low on a filling resource (Energy, etc.) keep showing — you'll press them the instant it regenerates — instead of collapsing to the cheapest filler.
- Fixed a resource-cost check that compared an ability's Energy cost against a different resource (combo points), and a couple of default conditions that opened blank in the editor.
- The advisory alert banner can be dragged to its own spot (unlock the display).

## 0.3.0
Second stable release — everything since 0.2.0, headlined by full **Arms Warrior** and **Windwalker Monk** support and a much deeper secret-value engine.

**Specs**
- **Arms Warrior — rebuilt end to end.** Auto-detected **hero-tree split** (Slayer / Colossus); separate **ST** and **AoE** priority lists, each with an **execute-phase variant that swaps in automatically** in execute range; the Cleave tier is dropped in favour of a configurable **AoE-at-N** threshold. Tuned Slayer defaults, ST/AoE openers.
- **Windwalker Monk — full 12.1 rebuild.** Auto-selected **Shado-Pan / Conduit of the Celestials** hero split (ST + AoE), accurate Chi cost/generation, **Combo Strikes** (never repeat an ability), and tuned lists.

**Reading the game under the secret-value API**
- **Proc-glow reads** stand in for stack counts the game hides (Arms: Sudden Death = Execute glow, Imminent Demise 3 = Bladestorm glow, Collateral Damage 3 = Cleave glow).
- **Predicted stack counters** for stacks with no readable signal (Executioner's Precision: +1 per Execute, reset by Mortal Strike).
- **Execute-range detection** — target health is secret, so it's inferred from Execute being usable without a proc, **latched** to ride rage dips, and drives the auto-swap to Arms' execute lists.
- **Energy prediction (Windwalker)** dead-reckoned to your real cap (haste-scaled, checkpoint-anchored) so avoid-capping lines work; **charges, cooldowns, buff durations and pandemic windows** read exactly where the game exposes them and predicted secret-safely where it doesn't.
- **Keeps predicting during channels** (e.g. Bladestorm) instead of collapsing to a filler.

**Condition editor**
- New types: **Buff stacks**, **Charges**, **Resource ≥/≤**, **Usable**, **Buff time left**, **Cooldown ≥/≤**, **Energy % / near cap**, **Enemy has/missing debuff**, and spec-specific **named presets** (e.g. "Sudden Death up") that hide the raw glow/stack mechanics. Type/target lists are filtered so you only see choices that work.

**Openers**
- **Configurable**, split into **ST and AoE** (picked by pull size), edited on their own page. They now **show before the pull** and flow into the fight, with an **"only when all cooldowns are ready"** gate and a gold **▶ OPENER** badge while playing.

**UI & tooling**
- **Clickable, movable mode buttons** (Auto / ST / AoE) to hot-swap in combat; **Rotation Debug** window (minimap middle-click or `/prio rotdebug`) exposing the raw signals the rotation reads; per-spec **mode tabs**; reworked **Profiles**; corrected per-spec **Setup** checklists; and the **changelog auto-opens** on a new version.

**Fixes & robustness**
- The queue never goes short and never suggests an ability whose condition is false; cooldown abilities (Cleave) no longer stack as fake fillers; untracked buffs fail their row instead of silently passing; the priority list keeps its scroll position while editing.

Also includes an early **Devourer Demon Hunter** scaffold (pending in-game ID verification).


## 0.2.0
First stable release. Configurable rotation priority & queue helper for WoW 12.1, working within the secret-value API.
- Specs: **Elemental Shaman**, **Marksmanship Hunter**, **Beast Mastery Hunter**, **Arms Warrior**.
- Priority editor with live pass/fail dots, condition builder, and text export.
- DoT **pandemic-window** refresh (Elemental Flame Shock, Arms Rend) via the Cooldown Manager.
- Per-spec first-time **Setup** checklist, **Profiles**, class-colored UI, and a text-export tool.
- Predicts secret values (Maelstrom/Focus/Rage, charges, procs) and advances the primary while casting.


## 0.1.25
- Fixed the Profiles page buttons rendering as solid blocks with no visible text.
- **Arms:** removed the redundant Warbreaker line — the Colossus Smash button smart-swaps to Warbreaker when talented.
- **Marksmanship:** Black Arrow moved to a low-priority Precise Shots spender, matching the guide.

## 0.1.24
- **Profiles** (Options → Profiles): save your settings and priority lists as named profiles, then apply or delete them. The recommended preset lives here too.
- When a future release changes the default priorities, PRIO now prompts you on login (only if you have customized lists) to reset to the new defaults.

## 0.1.23
- Elemental: Voltaic Blaze in Cleave/AoE now only appears when the **Voltaic Blaze talent is selected**. It was showing even without it because Voltaic Blaze shares an override with Flame Shock (so "is known" read true). Reset Cleave/AoE to default to pick this up.

## 0.1.22
- Fixed conditions showing "?" — old custom lists made before a fix could collapse a nested condition into an empty clause. Condition copy is now recursive, and the pandemic clause reads "in pandemic".
- Priority dots (and the text export) now show a grey **not talented** state for abilities you don't have, instead of a misleading green.
- Elemental tuning: ST drops the separate Voltaic Blaze line (Flame Shock smart-swaps to it); AoE drops Elemental Blast (unused there) and a redundant Chain Lightning; Cleave drops a redundant Chain Lightning. Reset your Elemental lists to default to pick these up.

## 0.1.21
- **Export a priority list as text** — the Priorities page has an Export button (or /prio export). It opens a selectable box you can copy (Ctrl+A, Ctrl+C) with each ability, its condition, and live pass/fail — handy for sharing or annotating.
- Fixed: switching **talent loadouts** is now detected automatically out of combat (previously the talent-based logic only updated when you changed an individual talent).

## 0.1.20
- The condition editor now lists each spec's full set of relevant buffs/debuffs, so you can build lists referencing anything the spec uses even when you aren't talented into it.
- **Arms:** Rend now refreshes in its pandemic window (like Elemental Flame Shock), with a setup checklist and optional Rend pandemic alert.
- **Marksmanship & Beast Mastery:** added first-time setup checklists and their relevant-buff lists.

## 0.1.19
- Fixed the condition editor showing a blank ("—") spell for build-specific buffs (like Purging Flames or Lava Surge) when you aren't talented into them. The dropdown now always lists every aura referenced by the spec's conditions, across all specs.

## 0.1.18
- Fixed the Elemental Flame Shock / Voltaic Blaze default conditions (they used a nested condition group that showed blank in the editor and evaluated incorrectly). They now correctly refresh when Flame Shock is missing or in its pandemic window. If you customized your Elemental list, use "Reset to default".

## 0.1.17
- Elemental: Voltaic Blaze now refreshes Flame Shock in its pandemic window in **single target** (matching Flame Shock), but is cast **on cooldown** in Cleave/AoE, matching the guide. If you've customized your Elemental list, use "Reset to default" to pick this up.

## 0.1.16
- The priority list now shows a **live pass/fail dot** next to each ability, so you can see at a glance whether its condition is currently met (green = passing, red = failing, amber = unreadable).
- Elemental: Flame Shock now always refreshes if it drops off, and only does the early pandemic-window refresh when you're not mid Master-of-the-Elements spend.

## 0.1.15
- Fixed the **close (×) button** on PRIO windows not responding (it was being covered by window content), and gave it a cleaner look that highlights red on hover.

## 0.1.14
- The UI accent is now **class-colored** by default (toggle "Class-colored accent" in Behavior to go back to PRIO green).
- The Setup checklist now has **Apply recommended settings** (a tuned layout preset) and **Customize** (opens the options) buttons.

## 0.1.13
- Added a per-spec **first-time Setup checklist** that auto-opens once per spec: it shows what to configure (tracked auras, enemy nameplates, optional pandemic alerts) with a live status that turns green as you set each one up. Reopen anytime with /prio setup.

## 0.1.12
- Added a one-time tip on login explaining how to enable pandemic-window tracking in the Cooldown Manager (only for specs that use it). Dismiss with "Got it", or re-open anytime with /prio pandemic.

## 0.1.11
- **Flame Shock now refreshes in its pandemic window** (the last ~30%, refresh without clipping) using Blizzard's own pandemic state. New "In pandemic (refreshable)" condition is available in the priority editor for any tracked DoT. Needs the spell's "Pandemic Time" alert enabled in the Cooldown Manager; without it, Flame Shock still refreshes when it drops off.

## 0.1.10
- Re-added a Flame Shock pandemic readout to the Debug window using Blizzard's own pandemic state (secret-safe). Requires enabling the "Pandemic Time" alert for Flame Shock in the Cooldown Manager.

## 0.1.9
- Fixed Lava Surge tracking (was pointing at the passive spell 77756 instead of the buff aura 77762) — the instant-Lava-Burst lines, proc flash, and Lava Burst charge reset now read it correctly.

## 0.1.8
- Removed the experimental Flame Shock pandemic rows from the Debug window — testing confirmed aura durations are hidden in combat, so a true pandemic/refresh window isn't readable. Flame Shock refresh timing continues to use PRIO's own prediction.

## 0.1.7
- **Fixed a flood of Lua errors** when the Debug window was open — the pandemic/aura probes were touching secret values. They're now fully guarded, and the Debug panel can't error out even if a probe fails.

## 0.1.6
- Added `/prio power` — a diagnostic that shows which of your class resources read cleanly in combat, used to validate spec support.

## 0.1.5
- Added the groundwork for **pandemic / refresh windows** — PRIO can now read Blizzard's Cooldown Manager pandemic state for DoTs like Flame Shock.
- Debug window shows live pandemic and aura-timing info to validate what's readable in combat.

## 0.1.4
- **New spec: Enhancement Shaman** (Stormbringer + Totemic).
- Debug window now shows live Maelstrom Weapon / aura details for tuning.

## 0.1.3
- Packaging setup for CurseForge.

## 0.1.2
- **Fixed target counting** so Cleave/AoE actually kicks in: PRIO now enables enemy nameplates for you (it needs them to see the pack). New option to turn that off.
- Debug window shows nameplate status.

## 0.1.1
- **Elemental:** now correctly spends Master of the Elements instead of double-casting Lava Burst.
- **Primary advances while casting** — as you hard-cast, the shown ability moves to your next button.
- **Fixed mode getting stuck in Single Target** in real content.
- **Arms:** Rend no longer locks the priority; Mortal Strike leads single target.
- Debug window is now per-spec.

## 0.1.0
- First release.
- Specs: **Elemental Shaman**, **Marksmanship Hunter**, **Beast Mastery Hunter**, **Arms Warrior**.
- Shows your current ability plus the upcoming queue, with cast/GCD swipes and proc flashes.
- Standalone options UI with a priority editor, a spec-aware Debug window, and a minimap button.
- Priority lists adapt to your talents and hero tree automatically.
