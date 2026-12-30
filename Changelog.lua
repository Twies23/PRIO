-- Changelog.lua ----------------------------------------------------------------
-- In-app changelog viewer (/prio changelog). Addons can't read CHANGELOG.md at
-- runtime, so the recent entries are embedded here -- keep the top few in sync.
--------------------------------------------------------------------------------

local ADDON, PRIO = ...
local UI = PRIO.UI
local C  = UI.C
local Changelog = {}
PRIO.Changelog = Changelog

-- Newest first. { version, { line, line, ... } }
local ENTRIES = {
    { "1.8.0-beta.1", {
        "Patch 12.2 PTR beta: wired 12.2 tier-set buffs/debuffs across all existing specs (Shadow Void Tear, Elemental Void Surge & Elemental Void, Outlaw Void Infusion, Arms Void Infusion & Void Burn, Retribution Corrupted & Corrupted Empowered, Arcane Void Focus, Marksmanship Shadow Hunter & Deathblow + Void Shot override display, Beast Mastery Void Claws, Devourer Star Remnant).",
        "New spec scaffolds (both hero trees each, ready to tune in /prio options): Fire Mage (Sunfury & Frostfire), Frost Mage (Spellslinger & Frostfire), Survival Hunter (Pack Leader & Sentinel), Havoc Demon Hunter (Aldrachi Reaver & Fel-Scarred), and rebuilt Enhancement Shaman (Stormbringer & Totemic + Elemental Infusion).",
        "Tracking ID fixes: Beast Mastery Nature's Ally & Withering Fire, Windwalker Combo Breaker, Devourer Soulburst, and Enhancement Doom Winds / Flame Shock / Primordial Storm.",
        "Added /prio tracked all to list unlearned/unequipped Cooldown Manager entries.",
    } },
    { "1.7.0", {
        "New spec: Discipline Priest (Oracle), PRIO's first healer! Drives the 12.1 Oracle damage/Atonement loop (SW:P, Power Infusion, Mind Blast, Penance, Master the Darkness -> Void Shield, 5-man Radiance max-charge dump, SW:D execute, Raid-only Weal and Woe PW:S, Smite filler) while leaving reactive spot heals and CD triggers to you.",
        "Discipline Ramps: built-in Evangelism Ramp (1x Radiance in M+, 2x in Raid -> PI -> Mind Blast -> Penance -> Void Shield) and Ultimate Penitence Ramp (Void Shield -> Penance -> PW:S -> Penance) Strict Sequences trigger automatically when you press those CDs.",
        "New Group size >= / <= conditions (under Other in /prio options) so priority rows and sequence steps can adapt between solo, Delves, 5-man M+, and Raid.",
        "Opener & Strict Sequence upgrades (all specs): finishing an Opener or Strict Sequence now seamlessly tail-fills the remaining queue slots from your normal priority; Strict Sequences advance while casting (and revert on cancel), show their own names/icons in /prio options, and no longer flip to nil when editing a priority list.",
    } },
    { "1.6.1", {
        "Arcane Mage: anchored Arcane Salvo stack tracking (Expanded Mind, Focusing Crystal, Overpowered Missiles, Polished Focus, Spellfire Salvo 20/25 cap, Barrage glow anchor) and Arcane Soul look-ahead prediction when Arcane Phoenix expires.",
        "Arcane Mage: updated to the exact 12.1 Sunfury priority & opener (Surge -> Missiles -> Barrage -> TotM), added Touch of the Magi / Arcane Surge sync (holds TotM if Surge is <15s away), 2-charge Arcane Orb tracking, and optional Mana Audio Assist (Every 20%) conservation.",
        "Setup: added a one-click Fix button for Audio Assist Mana alerts and an Open CDM shortcut in /prio setup.",
        "Engine fixes (all specs): fixed 1-charge spells (like Touch of the Magi) leaking into slot 2 while on cooldown, stopped live proc glows from echoing into slots 2-3 after slot 1 spends them, and guarded stale cooldown timers.",
    } },
    { "1.6.0", {
        "New spec: Arcane Mage (Sunfury) with complex ST and AoE (3+ targets) lists, Arcane Intellect pre-combat check, and Sunfury openers. Arcane Charges (0-4) read cleanly in combat.",
        "Arcane Sunfury tracking: Arcane Salvo stacks (25-stack cap & 12+ Clearcasting Barrage), Arcane Soul Barrage spam, pre-Touch of the Magi Barrage, Overpowered Missiles, Glorious Incandescence, Intuition, and Prismatic Bolt (81+ Arcane Blast override).",
        "Shadow Priest: added Voidweaver hero tree (auto-detected via Void Torrent) with Entropic Rift, Void Blast override display, Thought Harvester 1/2-charge Mind Blast detection, Misery look-ahead, and Mind Flay advancing slot 1 while channeling.",
        "Strip & Opener fixes: queue icons and coming-up primaries now show live cooldown swipes in combat, and opener steps advance as soon as you start casting (reverting if you cancel the cast).",
    } },
    { "1.5.0", {
        "New spec: Shadow Priest (Archon) with single-target and AoE (2+ targets) lists, opener, and Shadowform / Fortitude pre-combat checks. AoE banks a Tentacle Slam charge for the next pack.",
        "Shadow Priest reads: Shadow Word: Madness uses the game's clean 'can you afford it' check (no Insanity estimate needed), Voidform follows into Void Volley, Mind Flay follows into Mind Flay: Insanity, and Shadow Word: Death fires on its <20% execute glow.",
        "Shadow Mind Flay clipping & look-ahead: drops the channel swipe and flashes when something higher priority comes up during plain Mind Flay (never Mind Flay: Insanity), and looks ahead for Tentacle Slam (15s), Mind Blast (hasted), Shadow Word: Death (10s), and expiring DoTs (auto-detects Distorted Reality 6s/12s).",
        "Blood Death Knight: time-aware look-ahead, exact Bone Shield count from max-health steps, Blood Boil charge tracking ('At max charges' / 'Recharging'), low-health and Audio Assist Runic Power conditions (/prio resourcedebug), 'Blizzard suggests' condition, and Death Pact in the ability picker.",
    } },
    { "1.4.0", {
        "New spec: Blood Death Knight (San'layn and Deathbringer), PRIO's first tank. San'layn: one ST/AoE list -- Dancing Rune Weapon with Blood Boil on entry, Crimson Scourge Death and Decay, Vampiric Blood on cooldown (Red Thirst brings it back quickly), Death Strike whenever affordable, Bone Shield kept at 5+. Big defensives and 'Death Strike to stay alive' stay yours -- health can't be read in combat.",
        "Blood setup: track Bone Shield, Ossuary, Dancing Rune Weapon, Death and Decay, Crimson Scourge and Vampiric Blood in your Cooldown Manager. Ossuary is how PRIO knows Bone Shield is below 5 -- the stack number can't be read.",
        "Runes are read like combo points: runes ready plus when each recharging rune is back, so the queue doesn't line up spenders you can't pay for. New 'Runes >= / <=' conditions.",
        "The 'defaults changed' prompt after an update now resets only the specs whose defaults changed -- it used to reset every spec's custom lists.",
        "Condition editor: new 'Missing buff (confirmed)' (never fires on an unreadable read) and 'Resource >= (read only)'. The priority export no longer shows override abilities like Vampiric Strike as 'not known'.",
    } },
    { "1.3.6", {
        "Elemental: new default single target, cleave and AoE lists (no Tempest; Voltaic Blaze when Purging Flames is down; Lava Burst only with Purging Flames in cleave / AoE). Reset Elemental to default to pick them up.",
        "Elemental: Overcharge! (4-set) is tracked -- with it in your Cooldown Manager, the free Earth Shock / Elemental Blast / Earthquake is never held for Maelstrom and flashes. New 'Overcharge! up' condition.",
        "The Priorities page and the setup screen now note that default lists assume the current meta talent build.",
    } },
    { "1.3.5", {
        "Subtlety: Shadow Dance charges are tracked (2 charges, 20s recharge), so the queue can show a second Dance when one is banked -- never Dance right behind Dance. Charges conditions work on Shadow Dance, and Cooldown >= / <= works on Vanish (fixed 2 minutes) as well as Shadow Blades.",
    } },
    { "1.3.4", {
        "Condition editor: Buff time left, Buff stacks, Charges, Next charge and Cooldown left only offer what your spec actually tracks -- for anything else they never fire in combat. With none, the row says 'none are tracked for this spec'. Existing lists work exactly as before.",
    } },
    { "1.3.3", {
        "Experimental: Condition Test panel (/prio condtest). Press Record, then fight for a minute or two -- it checks every condition in your lists, every named condition and every editor condition type, and marks each works / always true / always false / unreadable / error from in-combat samples. Export gives a text report.",
    } },
    { "1.3.2", {
        "Fix: Subtlety Trickster AoE line 10 (Eviscerate) -- its Coup de Grace condition showed as a blank '-' in the condition editor. It now uses the 'Coup de Grace ready (Trickster)' condition. Reset Subtlety to default to pick this up.",
    } },
    { "1.3.1", {
        "Subtlety Trickster: new default AoE list -- same cooldowns as single target, then Coup de Grace, Black Powder at 6+ (always with Potent Powder, otherwise at 3+ targets), Eviscerate on exactly 2 targets without Potent Powder, and Shuriken Storm to build.",
    } },
    { "1.3.0", {
        "New: Keybind overrides (Options > Display > Keybinds). Add any ability from your lists and type the key PRIO should show -- for abilities on a stealth / stance bar, macros, or binds from other addons. Per spec, saved in profiles, and clear the text to go back to the bar bind.",
    } },
    { "1.2.2", {
        "Subtlety Trickster default list: Eviscerate at 6+ combo points starts a missing Slice and Dice before the cooldowns, and Vanish waits until Shadow Dance is over.",
        "Setup: recommended macros with a Copy button (Subtlety: Powder+Coup, Blades+Trinkets, Shadow Tea). Copy opens the text selected -- Ctrl+C, then paste into a new macro.",
    } },
    { "1.2.1", {
        "Subtlety Trickster: new default list, the same for single target and AoE -- Shadowstrike from Stealth, Blades + Goremaw's when Dance is ready, Dance at 6+ combo points (Secret Technique ready or Blades up), Vanish at 2 or fewer, Secret Technique in Dance with a supercharged combo point, then Eviscerate / Shadowstrike in Dance / Backstab outside. Deathstalker unchanged.",
    } },
    { "1.2.0", {
        "Subtlety: Supercharger is tracked -- Shadow Dance banks 2 supercharged combo points, each Eviscerate / Secret Technique / Black Powder spends one, and the count survives out of combat for a pre-pull Dance. Shown in the rotation debug; new Supercharged CP conditions. Outlaw shares the tracker and now counts it down in the queue too.",
        "Subtlety: better queue predictions -- Shadow Blades doubles builders, Premeditation fills the Shadowstrike after Vanish, Ancient Arts refunds a finisher (two finishers in a row), Shuriken Storm gives 1 combo point per target, and Shadowstrike shows after a queued Dance or Vanish.",
    } },
    { "1.1.1", {
        "Subtlety setup: Shadowstrike, Black Powder and Shuriken Storm are no longer listed under abilities to add -- the Cooldown Manager doesn't offer them, and PRIO doesn't need them tracked.",
    } },
    { "1.1.0", {
        "New spec: Subtlety Rogue (Trickster and Deathstalker), lists following the 12.1.5 guide. Trickster Dances at 6+ combo points, Deathstalker at 2 or fewer, and both Dance again right away while Shadow Blades is up. Dance is held when Shadow Blades is under 10 seconds from ready.",
        "Subtlety: one extra Shadowstrike when Ancient Arts isn't up before Secret Technique (Trickster) or the Darkest Night Eviscerate (Deathstalker) -- track Ancient Arts in the Cooldown Manager. Coup de Grace needs no tracking: PRIO sees when Eviscerate turns into it and, in AoE, prefers it over Black Powder.",
    } },
    { "1.0.0", {
        "First 1.0 release -- everything since 0.10.0, promoted to stable.",
        "New spec: Assassination Rogue (Deathstalker and Fatebound), lists following the 12.1 guide, with the Darkest Night loop and a readable low-Energy check.",
        "Arms rebuilt and checked against real logs: Executioner's Precision now counts, new ST / AoE / ST (Exec) Slayer lists, the queue keeps going through Bladestorm and when you're out of rage, and a Sudden Death (2) condition (fires only when the count is readable).",
        "Windwalker Conduit and Shado-Pan re-tuned from top-player logs, plus queue fixes (no Tiger Palm spam while channelling, no double Zenith, stays full when starved).",
        "Cooldown Manager reads fixed for every spec: target DoTs no longer read gone while ticking, refresh windows come from Blizzard's pandemic signal, and PRIO keeps up when icons rearrange. In pandemic is now Is refreshable (missing or in pandemic).",
        "If you've customised Arms or Assassination lists, reset to default to get the new ones.",
    } },
    { "0.10.35", {
        "Arms: during Bladestorm PRIO now shows what to press when it ends (based on cooldowns and your list), instead of one fallback button; Bladestorm itself isn't shown. If the Bladestorm buff is tracked, PRIO switches back as soon as it ends. Follows Advance primary while casting.",
        "Arms: out of rage, abilities that are only short on rage are still recommended (dimmed), so the queue no longer collapses to one button. Execute above 35% without Sudden Death still isn't shown.",
    } },
    { "0.10.34", {
        "Arms Slayer: new default ST, AoE and ST (Exec) lists, and AoE (Exec) is removed -- the AoE list runs at any target health. AoE start is still AoE at in the Behavior panel. Reset Arms lists to default to pick this up.",
    } },
    { "0.10.33", {
        "Sudden Death stacks: the 1/2 on Execute is drawn as its charge/cast count, and the on-screen text is hidden from addons in combat. PRIO now also reads the same number from Execute's spell information, which can be readable when the text isn't. Still only used when genuinely readable. /prio iconcount now prints those fields too.",
    } },
    { "0.10.32", {
        "Arms: PRIO tries to read the Sudden Death stack count (1 or 2) off the Execute icon in your Cooldown Manager; it shows in the debug window and a new Sudden Death (2) condition can use it. It is only used when the number is readable; if Blizzard hides it in combat, the condition never fires. New /prio iconcount shows what the icon exposes: run it with 1 and 2 stacks, in and out of combat.",
    } },
    { "0.10.31", {
        "Arms is back to four lists (ST, AoE, ST Exec, AoE Exec); the 2 Targets list is gone. AoE start is set by AoE at in the Behavior panel (default 2). The other 0.10.30 list changes stay -- reset Arms lists to default.",
    } },
    { "0.10.30", {
        "Arms Slayer lists rebuilt from real logs: matched what top players pressed 29% of the time before, 45% now. Reset your Arms lists to default to pick this up.",
        "Sweeping Strikes is only asked for when it has dropped (track its buff in the Cooldown Manager). Avatar waits for Colossus Smash. A Sudden Death Execute goes right before Bladestorm. Heroic Strike is in the AoE lists. In execute range, Execute comes before Overpower.",
    } },
    { "0.10.29", {
        "Fix (Arms): Executioner's Precision never counted -- the game casts Execute as 281000, not the 163201 PRIO listed, so your Executes were never seen and every Mortal Strike at 2 Executioner's Precision line was dead. Now: Execute +1 (max 2), Mortal Strike resets to 0, only when talented, and if you track the buff in the Cooldown Manager PRIO also resets the count when it falls off. Drives both the main pick and the queue.",
        "Slayer's Bladestorm is recognised by its real cast ID (446035), and the Arms debug windows read the Executioner's Precision buff (386633).",
    } },
    { "0.10.28", {
        "Deathstalker's Mark is read by presence (never stacks) from its Tracked Buff item, and when that item reads not-up PRIO now also asks the game for your aura of that name on the current target, since buff items can miss a target debuff until you switch targets. The Mark now appears in the main debug window. The same backstop applies to any buff-tracked aura you put on a target.",
    } },
    { "0.10.27", {
        "The In pandemic condition is now Is refreshable and means missing OR in pandemic, so one condition covers DoT upkeep. Heads-up: any existing row using the old condition now also fires when the aura is missing (rows that already paired it with Missing buff are unchanged).",
    } },
    { "0.10.26", {
        "Fix: Garrote and Rupture read as gone while ticking on your target. PRIO now also reads the aura timer Blizzard shows on the ability icon (the Tracked Buff item can stall for target debuffs), rebuilds its Cooldown Manager frame map every second instead of once per spec change (the frames are pooled and get reassigned), and detects the refresh glow from Blizzard's own pandemic calls rather than an icon that UI addons hide. Correction: Tracked Bars are NOT required -- that advice in 0.10.25 was wrong.",
    } },
    { "0.10.25", {
        "Garrote and Rupture show no refresh state because PRIO reads Blizzard's PandemicIcon, which only exists on the Tracked BAR frames -- not Tracked Buff icons. That is why Flame Shock (tracked as a bar) reads refresh and these did not. Track Garrote and Rupture as Tracked Bars with Pandemic Time enabled. The debug window now says this outright instead of going quiet.",
    } },
    { "0.10.24", {
        "/prio tracked now lists every spell id on a Cooldown Viewer entry (override / tooltip / linked), not just the primary one. Aura entries often carry a different id for the aura than for the castable spell -- Flame Shock is cast as 188389 but its viewer aura is 470411 -- and the aura id is the one PRIO must read. /prio aura is also hardened so a restricted field no longer kills the whole dump.",
    } },
    { "0.10.23", {
        "New /prio aura command: dumps what the Cooldown Manager frames actually expose for an aura (which viewers registered it, whether an aura-viewer frame exists, IsActive, the cooldown timer, the PandemicIcon, glow children, every rendered FontString, and what PRIO concludes). Run it in combat to settle whether a DoT reads correctly.",
    } },
    { "0.10.22", {
        "Fix: a DoT sharing its spell id with its own ability could be read off the ability's cooldown frame instead of its aura frame -- an Essential frame reports IS ON COOLDOWN, not AURA IS UP. Every Assassination DoT hit this (Garrote, Rupture, Envenom, Deathmark, Slice and Dice, Kingsbane are in Essential AND Tracked Buffs under the same id). Aura reads now resolve through the aura viewers first. The debug window flags any aura still coming from a cooldown frame.",
    } },
    { "0.10.21", {
        "Fix: Improved Garrote is tracked under the passive id 381632 (what the Cooldown Manager is keyed on), not the buff UnitAuraID 392403 that 0.10.20 switched to. There is no CDM frame for 392403, so the debug row read untracked and the empowered-window line could not resolve.",
    } },
    { "0.10.20", {
        "Fix: Improved Garrote was not reading -- the Cooldown Manager tracks the talent id 381632 but the real buff aura is 392403, so PRIO now accepts either. Garrote and Rupture now show their refresh window in the debug (read off the Cooldown Manager pandemic glow; enable Pandemic Time on both). Assassination debug trimmed to only the signals the rotation gates on, plus a new Energy low probe.",
    } },
    { "0.10.19", {
        "Assassination priority lists rewritten to follow the Icy Veins 12.1 per-hero lists exactly: Rupture now above Deathmark, the Deathstalker Garrote-for-the-Mark row first, Shiv above Envenom for Deathstalker and last for Fatebound. Fixes: Deathstalker no longer wastes a global re-Garroting while Darkest Night is pending (the Envenom re-applies the Mark itself), Shiv can no longer overcap combo points, and Envenom properly waits for 7 CP under Darkest Night. Also adds a headless rotation simulator (python tools/sim.py) that drives the real engine and reports uptimes, combo-point waste and energy stalls.",
    } },
    { "0.10.18", {
        "Assassination: Thistle Tea now fires on low energy. Energy's value is secret in combat, but the insufficient-power flag is clean -- \"can't afford Mutilate\" (50 Energy) reads as \"Energy < 50\". New Can't afford / Can afford conditions expose this to any secret-resource spec. Also picked up the newly tracked auras (Kingsbane, Thistle Tea, Scent of Blood, Caustic Spatter, Amplifying Poison); Deathstalker re-Garrotes when the Mark drops; and Crimson Tempest stops once Scent of Blood is capped, handing off to Fan of Knives.",
    } },
    { "0.10.17", {
        "Fix: Assassination did not show up in Options (\"No spec profile\", empty Specialization dropdown) -- it shipped with the wrong name field. Also added its missing resource label / combo-point cap, look-ahead combo-point simulation, condition presets and rotation-debug rows.",
    } },
    { "0.10.16", {
        "Assassination Rogue (spec 259) added, with BOTH hero trees: Deathstalker and Fatebound. Built from the 12.1 Icy Veins/Wowhead/Maxroll priorities and cross-checked against three live +22 Mythic+ logs. Three 12.1 reworks a ported list gets wrong are handled: Crimson Tempest is a BUILDER now (not a finisher), Slice and Dice is cast once and then maintained by Envenom, and Caustic Spatter rides Envenom instead of Shiv. Deathstalker gets the Darkest Night rules (max-combo-point Envenom, Shiv bridge at exactly 6, and holding Rupture while it is up); Fatebound needs no coin decisions and drops Shiv to the bottom.",
    } },
    { "0.10.15", {
        "Conduit AoE list rewritten (simpler, 24 rows; adopted from a player rewrite after A/B): Zenith on cooldown + chained 2nd charge, cooldowns, then every spender/proc ahead of Tiger Palm. Sim +1.4%, chi waste halved, look-ahead 39->44% consistent; pro replay TP-over-spender 85->18. Reset the Conduit AoE list to default to pick this up.",
    } },
    { "0.10.14", {
        "Look-ahead understands 'just cast' enablers: a queued Whirling Dragon Punch right after a simulated Rising Sun Kick / Fists is no longer dropped for reading live-unusable -- RSK > WDP now shows in the strip. Primary picks still require the real usable flag.",
    } },
    { "0.10.13", {
        "Windwalker: Unbroken Rhythm is now actually tracked (aura 1297033; the old ID was never present in-game), so the empowered Spinning Crane Kick lines and the Rushing-Wind-Kick-without-Unbroken gates are live on both hero trees. No list changes.",
    } },
    { "0.10.12", {
        "Conduit ST: Spinning Crane Kick with Unbroken Rhythm out-ranks Rising Sun Kick (guide order; pro replay SCK recall 28->35%, sim +3.3% ST). Reset the Conduit lists to default to pick this up.",
    } },
    { "0.10.11", {
        "Look-ahead: the strip stays filled when Chi and Energy are both out -- the can't-afford-Tiger-Palm flag now gates only the primary; queued icons use the simulated Energy with regen.",
        "Conduit: the chained 2nd Zenith waits until Chi is spent down to 3 (pros chain at Chi 1-3; no wait for Tigereye stacks). Reset the Conduit lists to default to pick this up.",
    } },
    { "0.10.10", {
        "Look-ahead: no more Tiger Palm spam while channeling -- the channel's Chi cost was being counted twice (live Chi already reflects it), starving every spender in the queue. Fixed; hard casts unchanged.",
    } },
    { "0.10.9", {
        "Look-ahead: no more double Zenith in the queue -- casting Zenith grants its window in the simulation and Conduit Zenith lines require the window to be down.",
        "Look-ahead: Whirling Dragon Punch no longer pivots into the primary mid-Fists while Rising Sun Kick is up -- its real gate (RSK and Fists on cooldown, or just cast) is now a condition. Reset the Conduit lists to default to pick this up.",
    } },
    { "0.10.8", {
        "Conduit: the second Zenith charge is chained inside the Xuen window -- re-cast when the first window ends and Invoke Xuen was pressed within ~30s (pros chain at ~17s). Outside Xuen the last charge is held. Sim: +2.4% ST / +1.4% AoE. Reset the Conduit lists to default to pick this up.",
    } },
    { "0.10.7", {
        "Conduit: Zenith Stomp's 'Zenith is ending' line no longer fires above 3 Chi -- inside Zenith Chi sits at 5-6 and the +2/+4 stomp was wasting it (sim: chi waste roughly halved, +1.4% AoE). Reset the Conduit lists to default to pick this up.",
    } },
    { "0.10.6", {
        "Conduit AoE: Rising Sun Kick is cast to enable Whirling Dragon Punch (WDP's cooldown up, Fists down) instead of on cooldown -- the extra RSKs were eating Spinning Crane Kick / Fists GCDs (user capture 6.5/min vs pros 3.5; sim +3.4% AoE). ST untouched. Reset the Conduit lists to default to pick this up.",
    } },
    { "0.10.5", {
        "Conduit: Zenith's 2nd charge is spent as soon as it's back -- no longer waits for the Tigereye glow (pros cast on every returning charge, ~80s cadence; the wait capped Tigereye at 30 for 30s+). Shado-Pan unchanged. Reset the Conduit lists to default to pick this up.",
        "Fixes 0.10.4: the Spiritual Focus / Efficient Training reduction to Zenith's predicted recharge is now actually applied.",
    } },
    { "0.10.4", {
        "Zenith's predicted recharge accounts for Spiritual Focus (-20s) and Efficient Training (-10s) on top of the 90s base, so the 2-charge Zenith line lands on time with either talent.",
    } },
    { "0.10.3", {
        "Conduit: Zenith after Invoke Xuen now sticks -- it fires on any pick within ~10s of the Xuen press, not only when Xuen was the very last cast (a slipped-in cast used to drop it, and at 1 charge it was never offered again).",
        "Conduit AoE: the Energy-near-cap Tiger Palm line is capped at 4 Chi (it fired at 5-6 Chi). Zenith's predicted recharge corrected to 90s. Reset the Conduit lists to default to pick this up.",
    } },
    { "0.10.2", {
        "Conduit Windwalker re-tuned from three top-player logs replayed through PRIO's engine: Tiger Palm no longer outranks Fists of Fury, Rising Sun Kick, or the free Dance of Chi-Ji / Blackout Kick! procs, and only fires at Chi <= 4 when Energy is near cap or Chi <= 1 (the old list recommended it over a castable spender ~490 times per three dungeons; now ~80).",
        "Conduit: Zenith is the very next press after Invoke Xuen (52/52 pro burst windows) instead of waiting on Celestial Conduit. Harmonic Combo is accounted for (Fists costs 2 Chi), so the queue stops pushing Tiger Palm at 2 Chi.",
        "Steadier 2nd icon: Tiger Palm is withheld by the game's own not-enough-Energy flag instead of the drifting Energy estimate (sim: icon 2 castable next tick 41% -> 100%), and the queue expects the free Spinning Crane Kick / Blackout Kick that Whirling Dragon Punch procs. A placeholder pick (nothing castable at all) now shows dimmed instead of as 'Now'. Reset the Conduit lists to default to pick this up (Shado-Pan lists unchanged).",
    } },
    { "0.10.1", {
        "Shado-Pan Windwalker: Spinning Crane Kick is now the primary single-target spender (it drives Chi Explosion) instead of Blackout Kick, which drops to proc/low-Chi/filler. Matches top Shado-Pan logs. Reset lists to default to pick it up.",
        "Shado-Pan Windwalker: Fists of Fury now fires right after Zenith in the burst window (ST + AoE) instead of Rising Sun Kick cutting in.",
    } },
    { "0.10.0", {
        "Second stable release -- the whole 0.9 line promoted. Three big things since 0.8:",
        "New spec: Retribution Paladin (Herald of the Sun) -- ST + AoE, exact Holy Power gates, Divine Arbiter / Art of War / Empyrean Legacy tracking, correct Hammer of Wrath (Judgment-during-Wings) handling, and fixed-cooldown tracking (Avenging Wrath / Execution Sentence / Divine Toll / Wake of Ashes).",
        "Raid cooldown planner (new Encounters tab): assign cooldowns to fight timings, boss casts, or phases (BigWigs for casts/phases), force-load a raid's boss + ability lists with no pull, import MRT/lorrgs notes, drag cooldowns on a pull-clock timeline, and a master on/off toggle.",
        "Outlaw Rogue: exact Keep It Rolling prompt on a real Triple Threat / Jackpot roll (no longer over-nudges).",
        "All specs: queued abilities that aren't castable yet are dimmed. Options UI facelift (bundled fonts, redesigned sidebar, Raid section). If you customized lists, Reset to default to pick up the tuned defaults.",
    } },
    { "0.9.15", {
        "Retribution: Hammer of Wrath now correctly goes on cooldown. The game tracks its cooldown on the empowered spell (its own 2 charges / ~6.7s recharge), not the base Judgment, so PRIO reads cooldown/charges through the currently-active spell -- it dims and stops suggesting HoW when it's actually down instead of every global.",
        "Retribution: Hammer of Wrath stays its own editor row (not merged into Judgment), shows the HoW icon during Avenging Wrath, and uses Judgment's keybind. Hit 'Reset to default' on the Retribution lists to pick these up.",
    } },
    { "0.9.14", {
        "Retribution: fixed Hammer of Wrath being recommended over and over / never seen as on cooldown. HoW is now driven by Judgment (in Herald they're one ability -- HoW is Judgment empowered during Avenging Wrath), so the real cooldown/charges are read. The icon still shows as Hammer of Wrath during Wings and uses Judgment's keybind.",
        "Retribution: removed free-repeating fillers -- every ability has a cooldown or a cost, so nothing repeats in the queue just because it could. Hit 'Reset to default' on the Retribution lists to pick these up.",
    } },
    { "0.9.13", {
        "Retribution: Hammer of Wrath shows Judgment's keybind (it's the empowered Judgment during Avenging Wrath, so it has no button of its own).",
        "All specs: queued abilities that aren't castable yet -- still on cooldown or unaffordable -- are now drawn slightly desaturated, so the ability to press right now stands out from what's coming up.",
    } },
    { "0.9.12", {
        "Retribution: Hammer of Wrath now uses spell 1241288 (the Herald 'Judgment -> Hammer of Wrath during Avenging Wrath', granted free) instead of #24275 which read as not-known -- so the HoW lines are live again (Wings + 2 charges, and Wings + ready; charge count predicted/approximate).",
        "Retribution: ST + AoE default lists rebuilt to the tuned versions (builders carry explicit 'ready' gates; AoE includes the Empyrean Legacy Final Verdict line). Hit 'Reset to default' on the Retribution lists to pick these up.",
    } },
    { "0.9.11", {
        "Retribution: Empyrean Legacy (387170) is now tracked -- while it's up during Avenging Wrath your next Final Verdict auto-casts Divine Storm (+25%). Shown as a tracked buff, a named editor condition, and a debug row. Track buff 387170 in your Cooldown Manager (only if you run the talent).",
    } },
    { "0.9.10", {
        "Retribution: Hammer of Wrath is now modeled as the empowered Judgment during Avenging Wrath (not a health execute) -- suggested only while Wings are up, using the clean off-cooldown read for 'a charge is available' instead of a drifting charge prediction. Reset lists to default to pick it up.",
        "Retribution: Avenging Wrath cooldown now tracked (fixed 60s), alongside Execution Sentence / Divine Toll / Wake of Ashes. /prio debug shows all four timers.",
    } },
    { "0.9.9", {
        "Outlaw: a Keep It Rolling prompt now masks the primary icon exactly when you roll a Triple Threat or Jackpot and Keep It Rolling is ready -- it reads the real roll (not a guess) and no longer nudges on weaker rolls. Replaces the old '2+ roll detected' banner. Toggle: Roll-keeper prompt.",
    } },
    { "0.9.8", {
        "Enable/disable the whole encounter planner with one toggle at the top of the Encounters tab -- when off, the engine ignores all plans (your plans are kept).",
        "Boss abilities now show on the timeline right away as a reference row instead of an empty 'pull first' message; exact positions still snap in after a BigWigs pull.",
    } },
    { "0.9.7", {
        "Fix: bosses from other raids leaked into the list (Midnight Lairs showed 4 instead of just Nymrissa) -- the boss list is now exactly the selected raid's bosses. Boss is now a dropdown.",
        "Timeline redesigned like lorrgs: a fixed 10-minute pull clock, boss abilities along the top (populate after you pull with BigWigs), and your cooldowns on the bottom that you can DRAG to set their pull time.",
    } },
    { "0.9.6", {
        "Fix: MRT import skipped everything -- the parser now handles notes where your name comes before the spell tag, decimal seconds, and personal notes with no name (imports the whole list).",
    } },
    { "0.9.5", {
        "Encounters tab redesigned to the mockup: a Plan card (raid + difficulty, boss tabs, editor with real spell icons), a Timeline card placing timed cooldowns on a pull clock, and a 'What PRIO shows' card.",
        "Raid picker trimmed to current progression -- only The Venomous Abyss and Midnight Lairs (Nymrissa).",
    } },
    { "0.9.4", {
        "Fix: boss abilities weren't listing for the on-boss-cast trigger -- PRIO now reads a boss's abilities the same way BigWigs' options do (toggleOptions, falling back to GetOptions), matched by encounter ID. /prio bw prints each boss's ability count.",
    } },
    { "0.9.3", {
        "Fix: raids listed but their bosses didn't -- the encounter list now uses BigWigs' own zone->boss mapping (GetZoneMenus, same as its options panel), so picking a raid force-loads it and lists every boss and its abilities with no pull.",
    } },
    { "0.9.2", {
        "Fix: the Encounters \"Raid\" dropdown came up empty -- it now detects your installed BigWigs raid packs directly, so raids (e.g. The Venomous Abyss) list their bosses/abilities with no pull. New /prio bw command prints what BigWigs content PRIO can see.",
    } },
    { "0.9.1", {
        "New Encounters tab: the raid cooldown planner. Assign cooldowns to fight timings or boss abilities per encounter -- PRIO holds them out of the normal rotation and pushes a triggered cooldown to the primary slot on cue (the rest of the strip keeps your usual rotation).",
        "Triggers: at a pull time, on a BigWigs boss cast (matched by spell, with an occurrence count), or on a phase. Boss-cast / phase triggers need BigWigs; time triggers don't.",
        "Import MRT notes -- paste a lorrgs / guild note and PRIO extracts just YOUR cooldowns, decoding time / SCC / phase tags into triggers.",
        "Pick a raid and PRIO force-loads its BigWigs modules on demand -- browse every boss and its abilities without pulling or even entering the instance. Cached so they persist afterward.",
        "Fonts: Saira Condensed (headers) + Barlow (body); those plus Expressway and Fira Sans are selectable for the strip. Backdrop colors matched to the design mockup.",
    } },
    { "0.9.0", {
        "Options UI facelift: bundled UI fonts (with a safe fallback to the game font), and a redesigned grouped sidebar with an accent bar + dot on the active page, a two-tone PR\194\183IO wordmark, and your spec profile beneath it.",
    } },
    { "0.8.2", {
        "Retribution: Hammer of Wrath now reads its \"can be cast\" buff (execute / Avenging Wrath) as a clean signal instead of guessing from secret target health -- gates the HoW lines (usable flag as fallback), drives the proc-flash, and shows in debug. New \"Hammer of Wrath castable\" condition.",
        "Retribution: predicted cooldowns for Execution Sentence (60s), Divine Toll (60s), Wake of Ashes (30s) -- fixed (non-haste) CDs, so the timer stays accurate for cooldown-remaining conditions + queue placement. Divine Toll accounts for Quickened Invocation (-30s). Reset lists to default to pick up the HoW gating.",
    } },
    { "0.8.1", {
        "New spec: Retribution Paladin (Herald of the Sun) -- ST + AoE priorities from the guide, cross-checked against three top logs.",
        "Holy Power reads directly (discrete resource), so the 5-Holy-Power dumps and 3-HP spends are exact. Divine Arbiter / Art of War read from the Cooldown Manager with a proc-glow fallback (named editor conditions).",
        "Hammer of Wrath runs on 2 charges (predicted). Judgment + Blade of Justice woven in as on-cooldown builders; Crusading Strikes is the auto-attack replacement, so it's not in the list.",
        "Rotation Debug window (/prio rotdebug) and a configurable opener.",
    } },
    { "0.8.0", {
        "First stable of the 0.8 line: Windwalker Monk is now fully tuned for both hero trees (Shado-Pan + Conduit), ST and AoE.",
        "Shado-Pan: split ST/AoE lists (AoE pools Chi for Fists of Fury), cleave tier removed, aggressive glow-gated Blackout Kick! / Dance of Chi-Ji spending, Zenith on 2 charges or its lit-up glow.",
        "Conduit: Xuen -> Celestial Conduit -> Zenith burst; Celestial Conduit now also needs Whirling Dragon Punch on cooldown.",
        "New Rotation Debug window (/prio rotdebug), proc glows as named editor conditions, and hero-split configurable openers. Reset lists + openers to default to pick up the tuned defaults.",
    } },
    { "0.7.22", {
        "Conduit Celestial Conduit (line 5, ST + AoE) now also requires Whirling Dragon Punch to be on cooldown. Reset lists to default to pick it up.",
        "Windwalker default openers updated (all four): Shado-Pan = Tiger Palm, Zenith, Strike of the Windlord, Fists of Fury, Rising Sun Kick; Conduit = Tiger Palm, Invoke Xuen, Zenith, Strike of the Windlord, Fists of Fury, Rising Sun Kick. Hit \"Reset to default\" on an opener to pick it up.",
    } },
    { "0.7.21", {
        "Shado-Pan AoE line 4 (free Energy-Burst Blackout Kick) now gates on the Blackout Kick! PROC preset (glow) instead of the raw buff, so it fires even when the proc buff doesn't read. Reset lists to default to pick it up.",
    } },
    { "0.7.20", {
        "Shado-Pan finalized: separate ST and AoE lists again (cleave still hidden, aliases AoE). The AoE list is the user's Fists-pooling build -- Tiger Palm / free Energy-Burst BoK to bank Chi for Fists, spenders gate on Fists being on cooldown so they don't rob the pool. Reset lists to default to pick it up.",
    } },
    { "0.7.19", {
        "Windwalker no longer shows a Cleave tier: the ST/AoE editor tabs and the Live-mode selector drop Cleave, the \"Cleave at\" threshold slider is hidden, and auto mode never resolves to cleave (it uses the one shared list for everything). No reset needed.",
    } },
    { "0.7.18", {
        "Fixed Windwalker glow conditions showing as a blank \"-\" in the editor: the default lists now reference the named presets (Zenith lit up / Blackout Kick! proc / Dance of Chi-Ji proc) instead of a raw glow clause, so they display their label and the Shado-Pan proc lines are now flat, editable rows. Behavior is unchanged. Reset lists to default to pick it up.",
    } },
    { "0.7.17", {
        "Shado-Pan Windwalker now uses ONE tuned priority list for ST, cleave and AoE (Windwalker doesn't need a separate cleave shape) -- replaces the old split lists with the user's tuned rotation. Conduit ST/AoE untouched. Reset lists to default to pick it up.",
    } },
    { "0.7.16", {
        "Shado-Pan lists (ST + AoE) now dump Blackout Kick! and Dance of Chi-Ji procs aggressively -- glow-gated, right after Fists of Fury -- so unreadable proc stacks don't waste to timeout/overcap. Shado-Pan Zenith also dumps on its lit-up glow. Reset lists to default to pick it up.",
    } },
    { "0.7.15", {
        "Windwalker glow signals are now pickable conditions in the editor: 'Zenith lit up (20 Tigereye stacks)', 'Blackout Kick! proc', and 'Dance of Chi-Ji proc', plus 'Heart of the Jade Serpent up' and 'Zenith window active'.",
    } },
    { "0.7.14", {
        "New Rotation Debug window (/prio rotdebug) for Windwalker: tracks the Zenith glow (20 Tigereye stacks), Blackout Kick! and Dance of Chi-Ji proc glows, key buffs, and predicted Tigereye Brew stacks.",
        "Windwalker now spends Blackout Kick! and Dance of Chi-Ji procs more aggressively (glow-gated, high in both Conduit lists) since their stack counts aren't readable in combat. Reset lists to default to pick it up.",
    } },
    { "0.7.13", {
        "Windwalker openers are hero-split + configurable: Options -> Opener has a Shado-Pan / Conduit switch, each with its own ST and AoE sequence.",
    } },
    { "0.7.12", {
        "Zenith overcap dump now gates on Zenith's Cooldown-Manager glow (the real 20-Tigereye-stack signal) instead of predicted stacks.",
    } },
    { "0.7.11", {
        "Fixed 'dead' condition rows: nested groups (A OR (B AND C)) now show as a read-only summary instead of a blank dropdown. Conduit Zenith split into two editable rows.",
    } },
    { "0.7.10", {
        "Zenith's overcap dump now waits for 20 predicted Tigereye Brew stacks (Zenith consumes 20 for crit). Burst Zenith still fires. Debug shows predicted stacks.",
    } },
    { "0.7.9", {
        "Conduit Zenith timing matches the logs: cast right after Celestial Conduit in the burst, or at 2 charges to avoid overcap (no random mid-fight casts).",
    } },
    { "0.7.8", {
        "Conduit now recommends casting Zenith (was missing) -- placed with the burst cooldowns, gated at 2 charges so the 2nd is never wasted.",
    } },
    { "0.7.7", {
        "Conduit now recommends casting Invoke Xuen (was missing) -- gated to fire when Celestial Conduit is ready, to open its window.",
    } },
    { "0.7.6", {
        "Conduit single-target: restored Strike of the Windlord (Xuen window) and Slicing Winds -- now matches the Icy Veins guide line-for-line.",
    } },
    { "0.7.5", {
        "Conduit Windwalker ST + AoE rebuilt to match top-player logs / Icy Veins (RSK on cooldown, Rushing Wind Kick added to AoE). Reset lists to default.",
    } },
    { "0.7.4", {
        "Keybind nudge -- 'Don't remind me' now resets on each PRIO update that has changelog notes, so the nudge returns once per new version (a new version can add abilities worth binding). Per-ability Ignore still sticks.",
    } },
    { "0.7.3", {
        "Keybind nudge -- reworded the Ignore / Don't remind me confirmation prompt.",
    } },
    { "0.7.2", {
        "Keybind nudge -- Ignore and 'Don't remind me' now ask you to confirm first, so you can't silence the nudge by accident.",
    } },
    { "0.7.1", {
        "Keybind nudge. On login, if the active spec has abilities PRIO can recommend that you have no key for, a small panel lists them -- bind each on your bars and its row turns green. Open anytime with /prio binds.",
        "Honors override abilities (e.g. Moonlight Chakram shares Trueshot's key) so they're not false-flagged; skips passives and abilities you don't know.",
        "Macro users: hit Ignore on a row to silence it for that spec, or 'Don't remind me' to mute the panel per spec. Shows at most once per session, never nags.",
    } },
    { "0.7.0", {
        "Marksmanship Hunter added -- full Sentinel and Dark Ranger support (auto-selected from your hero talent), built to the same bar as the other specs.",
        "Sentinel default rotation: hold Trueshot to line up with Explosive Shot, the Explosive Shot double-cast (Unstable Trigger), Moonlight Chakram inside Trueshot, Precise Shots spending (Kill Shot / Arcane), and Aimed Shot on charges.",
        "Trueshot predicted cooldown + duration, talent-aware (Can't Miss +2s, Calling the Shots -30s). Moonlight Chakram tracked through the Trueshot-button override (once per Trueshot).",
        "Target Switch action node you can drop anywhere with your own condition; Focus-affordability dimming; Aimed Shot charge+haste model; pet check gated on Unbreakable Bond.",
        "Hunter's Mark upkeep is included but still being finalized (see Rotation Debug) -- it stays inert until the right per-target read is confirmed, so it won't misfire.",
    } },
    { "0.6.20", {
        "Marksmanship -- Hunter's Mark diagnostic. Target auras are likely secret in combat, so Rotation Debug now shows the Hunter's Mark read TWO ways -- the CDM buff frame and the target unit aura -- side by side. With a marked target, note which reads up; then swap to an unmarked target and watch which one clears. Whichever follows the swap is the per-target signal, and the upkeep line will be wired to it. Until then the line stays inert (it won't misfire).",
    } },
    { "0.6.19", {
        "Marksmanship -- Hunter's Mark now tracked per-target. It's read as the debuff on your CURRENT TARGET (UnitAuraID 257284), not the Cooldown Manager buff -- so it correctly re-prompts when you swap to an unmarked target, and never nags when you have no target or the read is unavailable. The Hunter's Mark upkeep line is back in the Sentinel and Dark Ranger defaults, and Rotation Debug shows the live 'Hunter's Mark (target)' read. Two new conditions -- 'Hunter's Mark missing (target)' and 'Hunter's Mark on target' -- are available in the editor.",
    } },
    { "0.6.18", {
        "Marksmanship -- Moonlight Chakram tracking fixed properly. Its button glow doesn't read (not a proc overlay) and its cooldown always reads ready, so PRIO now gates it on Trueshot being active plus a once-per-window flag that correctly handles the override -- a Trueshot-key press while Trueshot is active is counted as the Chakram cast. So it's suggested once during Trueshot and doesn't come back after you use it. Added a 'Chakram available' condition you can drop on any line.",
    } },
    { "0.6.17", {
        "Marksmanship -- 'Chakram glowing' is now a selectable condition. You can add it (plus the individual Chakram / Trueshot icon-glow reads) to any priority line in the condition editor, to tune the Moonlight Chakram timing yourself.",
    } },
    { "0.6.16", {
        "Marksmanship -- Moonlight Chakram now tracked by its glow, and shows the Trueshot keybind. Chakram replaces the Trueshot button, so its own cooldown read is unreliable. PRIO now reads its 'castable' state from the icon glow (which clears once you use it), so it's suggested only while actually available and only once per Trueshot. Its keybind now mirrors Trueshot's, and Rotation Debug shows the Chakram/Trueshot glow.",
    } },
    { "0.6.15", {
        "Marksmanship -- Moonlight Chakram no longer double-recommended. After you use it in Trueshot the button keeps reading 'ready', so it was suggested a second time. Both Chakram lines now also gate on a 'used this window' flag (reset when you press Trueshot), so it shows once per Trueshot. Rotation Debug shows the flag.",
    } },
    { "0.6.14", {
        "Marksmanship -- Sentinel default finalized (ST + AoE). The tuned Sentinel priority now ships for both single-target and AoE -- the Aspect of the Hydra Multi-Shot line self-gates on 2+ targets, so one list covers both -- replacing the separate AoE list.",
    } },
    { "0.6.13", {
        "Action nodes are now addable in the priority editor. The '+ Add ability' picker lists action nodes (like Marksmanship's Target Switch) alongside spells, so you can drop one anywhere in a list and set its condition like any other row. Action rows show their label + icon and open the condition editor on click.",
    } },
    { "0.6.12", {
        "New: action nodes -- 'Target Switch' for Marksmanship. A priority row can now be a spell-less instruction that shows a labeled icon whenever its condition passes (always 'off cooldown'). Marksmanship uses it for Target Switch -- the desaturated arrows icon with a 'Target Switch' label -- placed before Trueshot to prompt swapping off an already-marked target. It's a general building block any spec can use.",
    } },
    { "0.6.11", {
        "Marksmanship -- Sentinel AoE handles Trick Shots / Aspect of the Hydra. The two AoE-defining talents (the Trick Shots vs Aspect of the Hydra choice node) are now talent-gated lines in the Sentinel AoE list: Trick Shots activates the Aimed / Rapid Fire ricochet via Multi-Shot on 3+; Aspect of the Hydra spends Precise Shots on Multi-Shot at 2+. On a pure single-target build both stay inert (AoE plays like ST).",
    } },
    { "0.6.10", {
        "Marksmanship -- Sentinel / Dark Ranger variant split. Added the hero-style variant system (auto-selected from Black Arrow): your tuned Sentinel lists plus a first-pass Dark Ranger single-target priority (Black Arrow as the Precise spender + core cooldown, Wailing Arrow, Aimed-in-Trueshot). Also fixed variant auto-detection, which was always falling back to Sentinel.",
    } },
    { "0.6.9", {
        "Marksmanship -- tuned Sentinel ST/AoE as the default. Shipped the hand-tuned single-target priority: Explosive Shot / Volley on cooldown, Trueshot held until Explosive is 15s+ out (then popped right after Explosive), Moonlight Chakram inside Trueshot, Precise Shots spent on Kill / Arcane Shot, Aimed Shot on cooldown, Steady Shot filler. Without Trick Shots the AoE list is identical (a Trick Shots AoE variant is coming).",
    } },
    { "0.6.8", {
        "Marksmanship -- Moonlight Chakram no longer over-recommended. During Trueshot the button becomes Moonlight Chakram, usable once. PRIO now suggests it a single time near the end of the Trueshot window (~5s left) -- tracked so it won't re-appear every global cooldown until you press it.",
    } },
    { "0.6.7", {
        "Marksmanship -- pet lines gate on Unbreakable Bond. MM is petless (Lone Wolf) without the Unbreakable Bond talent, so the Call Pet / Revive Pet lines now only appear when you've taken it -- no stray pet suggestions on a Lone Wolf build.",
    } },
    { "0.6.6", {
        "Marksmanship -- Trueshot duration and cooldown-reduction tracking. PRIO now times Trueshot's buff (15s, +2s with Can't Miss, Won't Miss) so 'seconds left on Trueshot' gates read (e.g. Moonlight Chakram near the end), and its predicted cooldown accounts for Calling the Shots (120s -> 90s). Rotation Debug shows both the duration and cooldown left.",
    } },
    { "0.6.5", {
        "Marksmanship -- Hunter's Mark is now a first-class tracked buff, so the setup and condition editor recognise it, with a 'Hunter's Mark' row in Rotation Debug to watch the read. PRIO reads it from your Cooldown Manager's Tracked Buffs.",
    } },
    { "0.6.4", {
        "Marksmanship -- Explosive Shot cooldown tracking (Unstable Trigger aware). Added a predicted 30s cooldown for Explosive Shot. Unstable Trigger lets you fire it a second time within 3 seconds, and the 30s runs from the first press -- so the second cast no longer restarts the timer. Rotation Debug shows the Explosive Shot cooldown alongside Trueshot.",
    } },
    { "0.6.3", {
        "Marksmanship -- tracking leans on booleans + charges. Dropped predicted-cooldown tracking for everything except Trueshot (2 min, for the hold/delay logic). Short cooldowns just read the live ready flag, and the rotation gates on buffs (Precise Shots, the mark, Trick Shots, Unstable Trigger, Bullseye) and Aimed Shot charges.",
    } },
    { "0.6.2", {
        "Marksmanship -- tracked IDs corrected from the live Cooldown Viewer. Lock and Load (194595), Bullseye (204089), and the target mark is now Spotter's Mark (1219616), which becomes Sentinel's Mark once you take the Sentinel hero talent. Added Unstable Trigger (the Explosive Shot double-cast) and Bulletstorm tracking; dropped the Streamline / Lunar Storm guesses (not present without the talent/hero). While levelling, lines for abilities you haven't learned yet (Kill Shot, Black Arrow, Wailing Arrow) stay inert and light up as you get them.",
    } },
    { "0.6.1", {
        "Marksmanship Hunter -- tracking rebuilt (Sentinel). Corrected the abilities, buffs, and predicted cooldowns for 12.1 (Precise Shots, Trick Shots, Sentinel's Mark, Moonlight Chakram, the Aimed Shot charge/haste model, Trueshot / Rapid Fire / Volley cooldown tracking) and added a first-pass Sentinel rotation, the pet check, Hunter's Mark upkeep, and Focus-affordability dimming. A few buff IDs (Bullseye, Streamline, Lunar Storm) are still being verified -- work in progress.",
    } },
    { "0.6.0", {
        "Sixth stable release -- headlined by Beast Mastery Hunter, built and tuned end-to-end for 12.1 (Midnight). Everything since 0.5.0.",
        "Beast Mastery: full Pack Leader (default) and Dark Ranger single-target / AoE lists with verified IDs and the hand-tuned Pack Leader rotation as the default. Reads Howl from the Kill Command glow, Cobra Fang / Nature's Ally / Beast Cleave / Hunter's Mark / Bestial Wrath from the Cooldown Manager, and Focus affordability from the clean insufficient-power flag (the Focus number is secret).",
        "Beast Mastery: charges rebuilt -- exact 0/1/2 count via the charge-aware cooldown (fixes a 'reads 1 when it's 0' bug on every 2-charge spell) + haste-correct next-charge prediction. Pet check at the top of each list (Call Pet / Revive Pet), Hunter's Mark upkeep, Bestial Wrath cooldown tracking, cooldown-reduction modelling.",
        "All specs: unaffordable spenders are shown dimmed (desaturated) instead of hidden. New conditions -- Next charge <= / >= X sec, No pet / Pet dead, enemy target-debuff checks. Rotation Debug shows live charges + seconds and cooldown timers per ability.",
    } },
    { "0.5.17", {
        "Beast Mastery -- the pet check is now editable list lines at the top of both ST and AoE (Call Pet if you have no pet, Revive Pet if it's dead), instead of a hidden guardian. Same behavior -- shown before everything else -- but now you can see and reorder them in the condition editor. Added No pet / Pet dead as conditions you can use on any line.",
    } },
    { "0.5.16", {
        "Beast Mastery -- pet check. If your pet is dead or missing, PRIO now shows Revive Pet / Call Pet before anything else -- a guardian that runs in and out of combat and can't be edited away, since your whole rotation depends on having a pet.",
        "Empowered Kill Command now keys on the Nature's Ally buff (not the talent), with a plain Kill Command fallback beneath it so Kill Command still fires on cooldown when the buff isn't up.",
    } },
    { "0.5.15", {
        "Beast Mastery -- fixed the 'no Nature's Ally talent' Kill Command condition. It was pointing at the Nature's Ally buff ID instead of the talent node, so it showed '--' in the condition editor and didn't resolve. It now uses the correct talent (1273126) and reads as 'Nature's Ally', so the plain Kill Command line correctly applies only on builds that don't take Nature's Ally.",
    } },
    { "0.5.14", {
        "Beast Mastery -- Pack Leader default lists updated to the tuned in-game version. Single-target and AoE now ship the hand-tuned Pack Leader priority: Focus-gated spenders (shown only when affordable), the Howl / Nature's Ally Kill Command split with last-charge banking before Bestial Wrath, Wild Thrash right after Bestial Wrath and on cooldown, Bestial Wrath held for Wild Thrash / Beast Cleave, and Hunter's Mark upkeep. Reset a mode to default to pick these up if you've customized.",
    } },
    { "0.5.13", {
        "Beast Mastery -- Hunter's Mark is now maintained on your target. PRIO reapplies Hunter's Mark when the target is missing the 3% damage-taken debuff (e.g. after a target swap), reading it from your Cooldown Manager's Tracked Buffs.",
        "Fixed the Beast Cleave tracking ID (now 115939). The previous ID never matched what the game tracks, so the AoE 'keep Beast Cleave up' lines couldn't read it -- they work now. Make sure Beast Cleave is on your Cooldown Manager (it shows as a Tracked Bar) so Wild Thrash refreshes it.",
    } },
    { "0.5.12", {
        "Beast Mastery -- unaffordable spenders are shown dimmed, not hidden. When you can't yet afford Kill Command / Cobra Shot / Wild Thrash, the icon stays in place slightly desaturated (a 'press this once your Focus is up' cue) instead of vanishing. It uses the game's clean insufficient-power flag, so it's exact even though the Focus bar is secret in combat -- the dim clears the instant you have the Focus.",
    } },
    { "0.5.11", {
        "Beast Mastery -- Focus spenders are now gated on affordability. Kill Command, Cobra Shot, and Wild Thrash (plus the other Focus costs) only show when you can actually afford them. Focus is secret in combat, but the game exposes a clean 'insufficient power' flag even so -- so this is exact, with no guessing: the spender appears the instant you have the Focus and stays hidden when you don't.",
    } },
    { "0.5.10", {
        "Fixed the charge count reading 1 when it was actually 0. The count was derived from WoW's 'usable' flag, which ignores cooldown/charges and reads true even at 0 charges. It now uses the charge-aware cooldown -- the same signal that makes Lava Burst castable at 1/3 but not 0/3 -- so Barbed Shot / Kill Command show the true 0/1/2. Applies to every 2-charge spell.",
        "Beast Mastery charge maintenance now gates on the readable count, not a predicted timer. The recharge TIME is fully secret in combat (confirmed: both game reads come back blank), so 'about to cap' is simply 'at 2 charges' -- exact and drift-free. Rotation Debug shows the true count and, out of combat, the recharge; in combat it says 'recharge secret'.",
    } },
    { "0.5.9", {
        "Diagnostic build for charge-timer drift. The charge-spell rows in /prio rotdebug now show the count + its source (clean/secret) and both readable recharge candidates -- dur: (charge-duration object) and cd: (spell cooldown) -- so we can see which reads survive combat and fix the drift at the source. '--' means that read is currently secret/unavailable.",
    } },
    { "0.5.8", {
        "Rotation Debug (/prio rotdebug) now shows charges and cooldown seconds inline. The Abilities section reads e.g. 'on CD / unusable  1/2  next 3.2s (pred)' for charge spells (Barbed Shot, Kill Command) and '28s left' for tracked cooldowns (Bestial Wrath) -- tagged live/pred so you can see the recharge source and watch the 'about to cap' and Bestial Wrath timers where you're already looking.",
    } },
    { "0.5.7", {
        "Beast Mastery -- charge timer re-anchors on every charge gained. On top of the haste-correct prediction, the moment Barbed Shot / Kill Command actually gains a charge (a readable event even in combat) PRIO restarts the next-charge timer from that instant -- so any accumulated drift, including from effects it doesn't model (e.g. Pack Mentality's beast-summon reduction), is wiped clean each recharge cycle. The 'about to cap' call should now stay accurate all fight.",
    } },
    { "0.5.6", {
        "Beast Mastery -- Barbed Shot / Kill Command 'about to cap' is now haste-correct. The game's own charge-recharge read turns out to be secret in combat, so PRIO predicts the next-charge time from the recharge base and your LIVE haste (base / (1 + haste%)) rather than a fixed duration -- the timer no longer drifts as your haste changes.",
        "Barbed Scales and the other cast-triggered reductions are already folded in; Pack Mentality's occasional beast-summon -4s is the only remaining unmodeled nudge.",
    } },
    { "0.5.5", {
        "Beast Mastery -- fixed Barbed Shot / Kill Command charge-timer drift. 'Next charge in Xs' (and the 'about to cap' Barbed Shot check) now reads the game's own recharge -- which is correctly hasted -- instead of a fixed-duration prediction that drifted with haste and unmodeled cooldown reductions. The cast-based prediction stays only as a fallback.",
        "Rotation Debug tags each charge row (live) or (predicted) so you can see whether that readable recharge value stays available in combat or goes secret.",
    } },
    { "0.5.4", {
        "Beast Mastery -- cooldown-reduction modeling. The predicted Kill Command / Barbed Shot recharge (and so the 'Next charge <= X sec' gates and the Rotation Debug seconds) now account for the cast-triggered reductions: Cobra Shot -1s Kill Command, War Orders -3s Kill Command (on Barbed Shot), Barbed Scales -2s Barbed Shot (on Cobra Shot), and Killer Cobra's Kill Command reset during Bestial Wrath.",
        "'Next charge in Xs' now reflects how fast they actually come back. Pack Mentality's beast-summon and Master Handler's per-tick reductions are periodic, so they stay handled by the live charge read.",
    } },
    { "0.5.3", {
        "Beast Mastery -- quantified, tunable timing. New condition 'Next charge <= / >= X sec' for charge spells (Barbed Shot, Kill Command): the seconds until the next charge lands, which the plain Cooldown condition can't show (it reads 0 while a charge is banked).",
        "Bestial Wrath's cooldown now reads in combat, so 'Cooldown <= X sec' on Bestial Wrath is your editable 'Bestial Wrath in less than X seconds' gate. Barbed Shot now fires at 2 charges OR when the next charge is within ~1.5s (about to cap).",
        "Rotation Debug shows Kill Command / Barbed Shot as charges + seconds-to-next, and Bestial Wrath as cooldown seconds left. Cobra Fang is the 4-set tier bonus -- its tracking is now optional, so Setup won't flag it red without the set.",
    } },
    { "0.5.2", {
        "Beast Mastery: simplified to ST and AoE only. Dropped the separate Cleave tier -- the AoE list now covers 2+ targets, so there are just two mode tabs to tune.",
    } },
    { "0.5.1", {
        "Beast Mastery Hunter -- full rotation rebuild for 12.1 (Midnight). Replaces the placeholder lists with a complete, tuned build for both hero trees: Pack Leader (default) and Dark Ranger, each with its own single-target / cleave / AoE lists you can customize.",
        "Reads your real proc signals: Howl of the Pack Leader from the Kill Command glow (empowered KC suggested the instant it lights up), Cobra Shot at 4 stacks of Cobra Fang, and Nature's Ally empowered Kill Command.",
        "Bestial Wrath cooldown is tracked (30s with The Beast Within) so Barbed Shot refreshes right before it -- keeping Frenzy up through the burst without needing to see the pet buff. AoE builds/holds Beast Cleave via Wild Thrash (replaces Multi-Shot); Dark Ranger opens it with Black Arrow and uses the Withering Fire / Wailing Arrow window.",
    } },
    { "0.5.0", {
        "Fifth stable release -- headlined by a redesigned Setup and the finalized Outlaw Trickster lists. Everything since 0.4.11.",
        "Setup rebuilt: general checks up top (Cooldown Manager active, nameplates), then two columns -- Ability cooldowns (left, validation for your own display; PRIO reads cooldowns directly) and Auras to add (right, REQUIRED -- PRIO reads buffs only from the Cooldown Manager).",
        "Setup auto-derives the required auras from your real rotation (default AND custom conditions), so it can't miss one and doesn't list buffs the rotation never reads. Glow-driving abilities (e.g. Pistol Shot for Opportunity) are flagged required. Status updates live as you edit the CDM; re-opens after each update; rows no longer overlap; build-specific (4-set) auras show optional.",
        "Outlaw: finalized Trickster default lists; corrected two tracked-aura IDs (Loaded Dice, Flawless Form).",
    } },
    { "0.4.16", {
        "Setup: glow-driving abilities are now flagged as required. Some reads use an ability's proc glow (e.g. Outlaw reads Opportunity from Pistol Shot's glow), which only lights up when that spell is present -- so those show in the Abilities column tagged (glow) and turn red until added. Columns reframed: left 'ability cooldowns -- validation' (for your own cooldown display), right 'auras to add to your Cooldown Manager' (required).",
        "Setup dots update live as you edit the Cooldown Manager, and on an update the setup opens after you close the changelog instead of stacking on top of it.",
    } },
    { "0.4.14", {
        "Setup polish: intro text no longer overlaps the first row, and a build-specific aura like Fang Strike (4-set) shows amber 'optional' instead of red 'required' when you don't have the set.",
    } },
    { "0.4.13", {
        "Setup redesigned. /prio setup now shows general checks up top, then two columns: Abilities (left -- add to the Cooldown Manager's Essential/Utility, recommended) and Auras (right -- add to Tracked Buffs, REQUIRED, PRIO reads these). Rows grow to fit their text (no overlap), misleading entries dropped (e.g. the bogus 'Between the Eyes debuff window'), and it re-opens after each update so you re-verify (an update can add a newly-required aura).",
        "'Apply recommended settings' now enables the opener and the primary glow.",
    } },
    { "0.4.12", {
        "Setup (/prio setup) is now robust -- it can't miss a required aura. Added a 'Cooldown Manager active' check at the top (PRIO reads all buffs/debuffs from Blizzard's Cooldown Manager -- without it, it's blind in combat), and the checklist now AUTO-DERIVES every aura your rotation actually gates on from the priority lists and lists any that were missing (e.g. Outlaw's Adrenaline Rush, Elemental's Stormkeeper / Purging Flames). Nothing removed -- only missing items added.",
    } },
    { "0.4.11", {
        "Outlaw -- finalized Trickster default lists. Killing Spree during Adrenaline Rush now also requires AR on cooldown (fires inside the AR window); single-target Stealth only shows when you're NOT already stealthed (AoE keeps it always). Reset to default (per mode) to pick up if you've customized. Also fixed two tracked-aura IDs (Loaded Dice 256171, Flawless Form 441326 -- the buffs, not the talents).",
    } },
    { "0.4.10", {
        "Fourth stable release -- full Outlaw Fatebound support and a big round of Elemental & Outlaw fixes. Everything since 0.4.0.",
        "Outlaw: Fatebound hero tree (Trickster / Fatebound split, auto-selected from talents; both share tuned ST/AoE defaults, each customizable per hero). New tuned default lists -- Stealth opener, supercharge-aware finishers, Killing Spree during Adrenaline Rush, 4-set free Dispatch, and a self-gating Fatebound Deal Fate line.",
        "Outlaw: Supercharged Combo Points (Supercharger talent) tracked, with new 'Supercharged CP >= / <= / = N' conditions. Finishers now fire at the combo points you set, not only at max (the game reports a finisher's cost as its maximum, which was overriding your condition). Stealth added as an ability; new Stealthed / Not stealthed condition.",
        "Elemental: spenders gate on the game's readable insufficient-power flag instead of predicted Maelstrom (exact, no drift) -- fixes both showing too early and being held back while overcapping. Flame Shock's passive per-tick Maelstrom is now counted and Chain Lightning scales per target. The 4-set free spender is read from the CDM glow -- not withheld, not mispredicted as drained.",
        "Engine & editor: new '=' (equals) operator for count conditions (Combo Points, Opportunity, Supercharged CP, Buff stacks, Charges, Enemies); fixed the Rotation Debug window showing some '>=' / glowing / usable conditions' pass/fail inverted (display-only -- the rotation itself was always correct).",
    } },
    { "0.4.0", {
        "Third stable release -- headlined by full Outlaw Rogue (Trickster) support, plus engine improvements for every spec. Everything since 0.3.0.",
        "Outlaw: complete ST and AoE priorities and the opener. Roll the Bones is read EXACTLY from combo-point timing (a stage-2+ roll makes Sinister Strike give an extra combo point, an instant before a double-strike does), so it rerolls a stage-1 roll and never a good one.",
        "Opportunity tracked (0/3/6) by detecting Sinister Strike double-strikes; drives the Pistol Shot lines; new adjustable Opportunity >= N condition. Keep It Rolling is a movable advisory alert; the free Dispatch keys off the 4-set Fang Strike buff.",
        "Engine (all specs): the queue predicts combo-point generation so upcoming icons build toward a finisher; abilities unusable only for lack of a filling resource (Energy) keep showing instead of collapsing to the cheapest filler; fixed a cost check that compared Energy to combo points; the alert banner is draggable.",
    } },
    { "0.3.0", {
        "Second stable release -- full Arms Warrior and Windwalker Monk support, plus a much deeper engine.",
        "Arms rebuilt: auto hero-tree split (Slayer/Colossus); separate ST and AoE lists, each auto-swapping to an execute variant in execute range; the Cleave tier is dropped for a configurable AoE-at-N threshold; tuned Slayer defaults and ST/AoE openers.",
        "Windwalker rebuilt: Shado-Pan / Conduit hero split, accurate Chi + Energy prediction, Combo Strikes.",
        "Reads the game under the secret-value API: proc-glows stand in for hidden stacks, predicted counters where there is no signal, latched execute-range detection, secret-safe charges / cooldowns / buff timers, and it keeps predicting during channels like Bladestorm.",
        "New condition types (buff stacks, charges, resource, usable, buff time left, cooldown, energy, enemy has/missing debuff) and named presets that hide the raw mechanics.",
        "Configurable openers, split into ST and AoE, shown before the pull, with an \"all cooldowns ready\" gate and a gold OPENER badge.",
        "Clickable / movable mode buttons, a Rotation Debug window (minimap middle-click or /prio rotdebug), per-spec mode tabs, reworked Profiles, corrected Setup checklists, and an auto-opening changelog.",
        "Fixes: the queue never goes short or suggests an unusable ability, cooldown abilities no longer stack as fillers, untracked buffs fail their row.",
    } },
    { "0.2.0", {
        "First stable release: configurable priority & queue helper for 12.1. Specs: Elemental Shaman, Marksmanship, Beast Mastery, Arms Warrior. Priority editor, pandemic refresh, Setup, Profiles, and secret-value prediction.",
    } },
}

local win
function Changelog:Build()
    if win then return end
    win = UI.Window("PRIOChangelog", 470, 520, "PRIO  Changelog", "What's changed")
    win:SetFrameStrata("DIALOG")
    local scroll = CreateFrame("ScrollFrame", "PRIOChangelogScroll", win, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 18, -64); scroll:SetPoint("BOTTOMRIGHT", -34, 18)
    local body = CreateFrame("Frame", nil, scroll); body:SetSize(410, 10)
    scroll:SetScrollChild(body)

    local acc = UI.accentHex or "0cd29f"
    local parts = {}
    for _, entry in ipairs(ENTRIES) do
        parts[#parts + 1] = "|cff" .. acc .. entry[1] .. "|r"
        for _, line in ipairs(entry[2]) do
            parts[#parts + 1] = "  \226\128\162 " .. line
        end
        parts[#parts + 1] = " "
    end

    local fs = UI.Font(body, 12.5, C.text)
    fs:SetPoint("TOPLEFT", 4, -4); fs:SetPoint("RIGHT", body, "RIGHT", -4, 0)
    fs:SetJustifyH("LEFT"); fs:SetSpacing(4)
    fs:SetText(table.concat(parts, "\n"))
    body:SetHeight(math.max(fs:GetStringHeight() + 16, 10))
end

function Changelog:Toggle()
    self:Build()
    if win:IsShown() then win:Hide() else win:Show() end
end

function Changelog:Open()
    self:Build()
    win:Show()
end

-- The newest version we have notes for.
function Changelog:CurrentVersion()
    return ENTRIES[1] and ENTRIES[1][1]
end

-- Pop the changelog once when the addon's version changes from what was last seen.
function Changelog:MaybeAutoOpen()
    local db = PRIO.db
    if not db then return end
    local cur = self:CurrentVersion()
    if not cur then return end
    local seen = db.changelogSeenVersion
    db.changelogSeenVersion = cur
    if seen ~= cur then self:Open() end
end
