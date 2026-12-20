-- test_blood.lua --------------------------------------------------------------
-- Blood Death Knight (250). San'layn = the user's tuned list (ST and AoE share it); the
-- shared machinery (confirmed Bone Shield rows, read-only RP gate, rune cap / pooling, rune
-- look-ahead) is exercised on the DEATHBRINGER list, which still carries those rows.
--------------------------------------------------------------------------------

local HS, VS, MR, BB, DND, DRW, DS, DC = 206930, 433895, 195182, 50842, 43265, 49028, 49998, 195292
local CONSUMPTION, REAPERSMARK, VB = 1263824, 439843, 55233
local BONESHIELD, DND_BUFF, DRW_BUFF, CRIMSON = 195181, 188290, 81256, 81141
local RP = 6
local OSSUARY = 219788

-- Steady state mid-fight (San'layn): Bone Shield + Ossuary up, standing in DnD, DRW / VB /
-- DnD / Blood Boil all on cooldown, no procs, Death Strike unaffordable. Expected primary:
-- Heart Strike.
local function blood()
    H.reset()
    H.S.specID = 250
    H.S.enemies = 1
    H.S.power[RP] = nil                     -- Runic Power: secret in combat
    H.S.powerMax[RP] = 125
    H.S.known[CONSUMPTION] = false          -- not in the user's build
    H.S.tracked[BONESHIELD] = true; H.S.auras[BONESHIELD] = true; H.S.stacks[BONESHIELD] = 8
    H.S.tracked[OSSUARY] = true;    H.S.auras[OSSUARY] = true    -- 5+ Bone Shield
    H.S.tracked[DND_BUFF] = true;   H.S.auras[DND_BUFF] = true
    H.S.tracked[DRW_BUFF] = true;   H.S.auras[DRW_BUFF] = false
    H.S.tracked[CRIMSON] = true;    H.S.auras[CRIMSON] = false
    H.S.ready[DRW] = false
    H.S.ready[VB] = false
    H.S.tracked[VB] = true;         H.S.auras[VB] = false
    H.S.chargeState[BB] = { max = 2, cur = 0, belowMax = true }; H.S.ready[BB] = false
    H.S.ready[DND] = false
    H.S.insufficientPower[DS] = true
    -- Vampiric Strike (433895) only exists while the proc / Gift is up: in-game it reads
    -- "on CD / unusable" otherwise, which is what gates the user's Ossuary-only VS row.
    H.S.ready[VS] = false; H.S.usable[VS] = false
    H.rebind()
    H.Engine.openerActive = false
    H.Engine.P.maelstrom = 0
    H.db.numQueue = 2
end

-- Same steady state on the DEATHBRINGER list (Reaper's Mark known, on cooldown).
local function dbr()
    blood()
    H.S.knownStrict[REAPERSMARK] = true
    H.S.ready[REAPERSMARK] = false
    H.rebind()
    H.Engine.openerActive = false
    H.Engine.P.maelstrom = 0
end

local function primary() local r = H.Engine:Evaluate(); return r.primary and r.primary.id end

test("Blood spec registered under 250, San'layn by default", function()
    truthy(H.bloodSpec, "Blood spec should be registered")
    eq(H.bloodSpec.className, "Death Knight")
    eq(H.bloodSpec.resource, RP, "resource is Runic Power (6)")
    H.reset(); H.S.specID = 250; H.rebind()
    eq(H.bloodSpec.activeHero(), "sanlayn", "no Reaper's Mark -> San'layn")
    truthy(H.bloodSpec.priority.st[1], "ST list resolves")
end)

test("every Blood priority row names a spell in spec.spells (both heroes)", function()
    for hero, lists in pairs(H.bloodSpec.priorityByVariant) do
        for mode, list in pairs(lists) do
            for i, row in ipairs(list) do
                truthy(H.bloodSpec.spells[row.spell],
                    ("%s.%s[%d]: '%s' must be a spec spell"):format(hero, mode, i, tostring(row.spell)))
            end
        end
    end
end)

test("steady state: Heart Strike is the filler", function()
    blood()
    eq(primary(), HS, "nothing urgent -> Heart Strike")
end)

test("San'layn: Bone Shield gone (Ossuary gone) -> Death's Caress, then Marrowrend once it's on CD", function()
    blood()
    H.S.auras[BONESHIELD] = false; H.S.auras[OSSUARY] = false
    H.S.ready[DC] = true
    eq(primary(), DC, "row 3: Death's Caress first")
    H.S.ready[DC] = false
    eq(primary(), MR, "row 4: Marrowrend once Death's Caress is on cooldown")
end)

test("San'layn: one tuned list serves both ST and AoE", function()
    local s = H.bloodSpec.priorityByVariant.sanlayn
    truthy(s.st == s.aoe, "same list")
    eq(#s.st, 15, "the user's 15 rows (v5)")
    truthy(s.st[13].off and s.st[13].spell == "VampiricStrike", "row 13 Vampiric Strike ships disabled")
    eq(s.st[3].cond.clauses[1].type, "preset:bsRefill", "row 3 refills Bone Shield at 5")
    eq(s.st[4].cond.clauses[1].type, "preset:bsRefill", "row 4 too")
    eq(H.bloodSpec.defaultsRevision, 7, "Blood defaults revision bumped (v5 list)")
end)

test("San'layn: Death Strike whenever affordable (above the fillers)", function()
    blood()
    H.S.insufficientPower[DS] = false
    eq(primary(), DS, "row 9: spend RP as soon as the game says it's affordable")
end)

test("San'layn: free Crimson Scourge Death and Decay (row 5)", function()
    blood()
    H.S.ready[DND] = true; H.S.auras[CRIMSON] = true
    eq(primary(), DND, "free DnD")
    H.S.auras[OSSUARY] = false; H.S.ready[DC] = true
    eq(primary(), DC, "below 5 Bone Shield: Death's Caress (row 3) comes first")
end)

test("REGRESSION (over-recommend): a fake stack count of 1 with Ossuary up -> no Marrowrend", function()
    blood()
    H.S.stacks[BONESHIELD] = 1              -- in-game: "x1 assumed", not a real count
    eq(primary(), HS, "the stack number must not drive Marrowrend; Ossuary says 5+")
end)

test("REGRESSION (over-recommend): Bone Shield bar UNREADABLE -> no Marrowrend (Deathbringer rows)", function()
    dbr()
    H.S.auras[BONESHIELD] = nil             -- tracked bar briefly reads nothing
    eq(primary(), HS, "only a clean 'absent' rebuilds Bone Shield")
end)

test("Bone Shield untracked -> the confirmed-missing line never fires (Deathbringer rows)", function()
    dbr()
    H.S.tracked[BONESHIELD] = false; H.S.auras[BONESHIELD] = nil
    eq(primary(), HS, "strict: can't confirm absence -> no Marrowrend")
end)

test("Bone Shield up but stack count UNREADABLE -> no Marrowrend spam", function()
    blood()
    H.S.stacks[BONESHIELD] = nil            -- secret count: reads as nothing
    eq(primary(), HS, "unreadable count must not satisfy the <= 4 line")
end)

test("Ossuary drops (Bone Shield < 5), count unreadable -> Bone Shield rebuild", function()
    blood()
    H.S.stacks[BONESHIELD] = nil            -- the number itself is secret...
    H.S.auras[OSSUARY] = false              -- ...but Ossuary going away says "below 5"
    H.S.ready[DC] = false                   -- Death's Caress on cooldown
    eq(primary(), MR, "Ossuary is the clean below-5 signal")
end)

test("Ossuary UNREADABLE + count unreadable -> no Marrowrend spam (Deathbringer rows)", function()
    dbr()
    H.S.stacks[BONESHIELD] = nil
    H.S.tracked[OSSUARY] = false; H.S.auras[OSSUARY] = nil
    eq(primary(), HS, "strict missing: an untracked Ossuary never fires")
end)

test("predicted Bone Shield about to expire -> Marrowrend refresh (Deathbringer rows)", function()
    dbr()
    H.Engine.P.auraExpire = { [BONESHIELD] = H.S.now + 4 }
    eq(primary(), MR, "refresh with <= 5s left on the cast-seeded timer")
end)

test("RP READ via percent >= 75 -> Death Strike before anything else (Deathbringer rows)", function()
    dbr()
    H.S.auras[BONESHIELD] = false           -- even over a missing Bone Shield
    H.S.powerPercent[RP] = 64               -- 64% of 125 = 80 RP, a real read
    H.S.insufficientPower[DS] = false       -- ...so Death Strike is affordable
    eq(primary(), DS, "anti-cap Death Strike is row 1")
    eq(H.Engine.P.maelstrom, 80, "percent x max is the engine's RP")
    eq(H.Engine.P.resourceSource, "percent")
end)

test("RP NOT readable: an estimated 80 never fires the anti-cap (fails closed, Deathbringer rows)", function()
    dbr()
    H.S.powerPercent[RP] = nil              -- secret
    H.Engine.P.maelstrom = 80               -- cast-based estimate only
    eq(primary(), HS, "no Death Strike on a guess")
end)

test("RP anchors: Death Strike unaffordable clamps the estimate below its cost", function()
    blood()
    H.Engine.P.maelstrom = 90
    H.S.insufficientPower[DS] = true        -- clean flag: can't afford 35 (Ossuary up)
    H.Engine:Evaluate()
    eq(H.Engine.P.maelstrom, 90, "a fresh flip isn't trusted yet")
    H.S.now = H.S.now + 0.3; H.Engine:Evaluate()
    eq(H.Engine.P.maelstrom, 34, "estimate pulled under the cost (35 with Ossuary)")
    eq(H.Engine.P.resourceSource, "anchored")
end)

test("RP anchors: a stale flag right after a cast doesn't snap the estimate back (the drift bug)", function()
    blood()
    H.S.known[221536] = false; H.S.talents[221536] = false   -- no Heartbreaker: HS +15
    H.Engine.P.maelstrom = 30
    H.S.insufficientPower[DS] = true                          -- true at 30 (cost 35)
    H.Engine:Evaluate(); H.S.now = H.S.now + 1; H.Engine:Evaluate()
    eq(H.Engine.P.maelstrom, 30, "settled: 30 is consistent")
    H.fire("UNIT_SPELLCAST_SUCCEEDED", "player", nil, HS)     -- 45; flag still says can't afford
    H.S.now = H.S.now + 0.2; H.Engine:Evaluate()
    eq(H.Engine.P.maelstrom, 45, "flag hasn't caught up: estimate kept")
    H.S.insufficientPower[DS] = false                         -- the flag catches up
    H.S.now = H.S.now + 0.5; H.Engine:Evaluate(); H.S.now = H.S.now + 0.3; H.Engine:Evaluate()
    eq(H.Engine.P.maelstrom, 45, "now consistent: nothing to clamp")
end)

test("unanchored twin: casts + lone ticks only, anchors don't move it, real reads and rest reset it", function()
    blood()
    H.S.known[221536] = false; H.S.talents[221536] = false   -- HS +15
    H.S.power[RP] = 50; H.Engine:Evaluate()
    eq(H.Engine.P.rawEst, 50, "synced to the real read")
    H.S.power[RP] = nil
    H.fire("UNIT_SPELLCAST_SUCCEEDED", "player", nil, HS)
    eq(H.Engine.P.rawEst, 65, "Heart Strike +15")
    H.S.insufficientPower[DS] = true                          -- says < 35: anchor clamps the engine
    for _ = 1, 4 do H.S.now = H.S.now + 0.3; H.Engine:Evaluate() end
    eq(H.Engine.P.maelstrom, 34, "engine anchored")
    eq(H.Engine.P.rawEst, 65, "twin untouched")
    H.fire("COMBAT_TEXT_UPDATE", "ENERGIZE"); H.S.now = H.S.now + 0.3; H.Engine:Evaluate()
    eq(H.Engine.P.rawEst, 68, "lone tick +3")
    H.fire("PLAYER_REGEN_ENABLED"); H.S.now = H.S.now + 31; H.fire("PLAYER_REGEN_DISABLED")
    eq(H.Engine.P.rawEst, 0, "pull after rest: 0"); eq(H.Engine.P.rawEstSrc, "rest")
end)

test("Heartbreaker: a Heart Strike's tick count gives the targets hit, replacing the enemy-count guess", function()
    blood(); H.S.powerLineT = 0
    local function step(dt) H.S.now = H.S.now + dt; H.Engine:Evaluate() end
    H.S.knownStrict[221536] = true; H.S.known[221536] = true; H.S.enemies = 1
    H.S.insufficientPower[DS] = nil        -- no anchor
    H.Engine.P.maelstrom = 10; H.Engine.P.rawEst = 10
    H.fire("UNIT_SPELLCAST_SUCCEEDED", "player", nil, HS)    -- modelled 15 + 2x1 = 17
    eq(H.Engine.P.maelstrom, 27, "enemy-count guess: 1 target")
    for _ = 1, 6 do H.fire("COMBAT_TEXT_UPDATE", "ENERGIZE") end   -- base + 5 targets
    step(0.2); step(0.5)
    eq(H.Engine.P.maelstrom, 35, "6 ticks = 5 targets -> 15 + 10")
    eq(H.Engine.P.rawEst, 35, "unanchored twin corrected too")
    eq(H.Engine.P.etLone or 0, 0, "all ticks owned by the cast")
    -- one merged tick: no evidence -> keep the guess
    H.fire("UNIT_SPELLCAST_SUCCEEDED", "player", nil, HS)
    H.fire("COMBAT_TEXT_UPDATE", "ENERGIZE")
    step(0.2); step(0.5)
    eq(H.Engine.P.maelstrom, 60, "1 tick: no new evidence -> last measured 5 kept (+25)")
end)

test("RP anchors: Death Strike affordable lifts the estimate to at least its cost", function()
    blood()
    H.Engine.P.maelstrom = 10
    H.S.insufficientPower[DS] = false
    H.Engine:Evaluate(); H.S.now = H.S.now + 0.3; H.Engine:Evaluate()
    eq(H.Engine.P.maelstrom, 35, "estimate raised to the cost (35 with Ossuary)")
    H.S.auras[OSSUARY] = false; H.S.now = H.S.now + 0.3; H.Engine:Evaluate()
    eq(H.Engine.P.maelstrom, 40, "no Ossuary: 40")
end)

test("San'layn: Vampiric Strike row is disabled; the Heart Strike row casts it via the override", function()
    blood()
    H.S.overrides = { [HS] = VS }; H.S.ready[VS] = true; H.S.usable[VS] = true
    eq(primary(), HS, "Heart Strike row (button shows Vampiric Strike), not the disabled VS row")
end)

test("Crimson Scourge glow -> free Death and Decay (Deathbringer rows)", function()
    dbr()
    H.S.ready[DND] = true
    H.S.glows[DND] = true
    eq(primary(), DND, "free DnD proc")
end)

test("left Death and Decay -> recast it (maintenance buff, Deathbringer rows)", function()
    dbr()
    H.S.ready[DND] = true
    H.S.auras[DND_BUFF] = false
    eq(primary(), DND, "stand back in DnD")
end)

test("San'layn: Ossuary-up Heart Strike comes before the filler Blood Boil", function()
    blood()
    H.S.chargeState[BB] = { max = 2, cur = 1, belowMax = true }; H.S.ready[BB] = true
    eq(primary(), HS, "row 12 above row 13")
    H.S.auras[OSSUARY] = false; H.S.ready[DC] = false; H.S.usable[MR] = false; H.S.ready[MR] = false
    eq(primary(), BB, "Heart Strike held for Bone Shield -> Blood Boil filler")
end)

test("Dancing Rune Weapon fires when ready", function()
    blood()
    H.S.ready[DRW] = true
    eq(primary(), DRW, "DRW on cooldown")
end)

test("San'layn v5: Vampiric Blood is back on cooldown (row 9)", function()
    eq(H.bloodSpec.priorityByVariant.sanlayn.st[9].spell, "VampiricBlood")
    blood(); H.S.ready[VB] = true
    eq(primary(), VB, "suggested when ready")
end)

test("Deathbringer: Vampiric Blood stays the player's (not in the list)", function()
    blood()
    H.S.knownStrict[REAPERSMARK] = true
    H.S.ready[REAPERSMARK] = false
    H.S.ready[VB] = true
    H.rebind(); H.Engine.openerActive = false; H.Engine.P.maelstrom = 0
    local r = H.Engine:Evaluate()
    truthy(r.primary and r.primary.id ~= VB, "no VB primary on Deathbringer")
    for _, e in ipairs(r.queue or {}) do truthy(e.id ~= VB, "no VB queued on Deathbringer") end
end)

test("rune-starved with no Blood Boil -> Death Strike dump", function()
    blood()
    H.S.usable[HS] = false; H.S.usable[MR] = false; H.S.usable[DND] = false
    H.S.chargeState[BB] = { max = 2, cur = 0, belowMax = true }
    H.S.ready[BB] = false
    H.S.insufficientPower[DS] = false       -- the game says Death Strike is affordable
    eq(primary(), DS, "nothing else castable -> Death Strike")
end)

test("Death Strike withheld when the game says it's unaffordable", function()
    blood()
    H.S.usable[HS] = false; H.S.usable[MR] = false; H.S.usable[DND] = false
    H.S.chargeState[BB] = { max = 2, cur = 0, belowMax = true }
    H.S.ready[BB] = false
    H.S.insufficientPower[DS] = true
    -- Nothing qualifies, so the never-blank safety net shows the first known row as a
    -- PLACEHOLDER -- which must carry the dim flag, never read as a castable "press now".
    local r = H.Engine:Evaluate()
    if r.primary and r.primary.id == DS then
        truthy(r.primary.noResource, "an unaffordable Death Strike may only appear dimmed")
    end
end)

test("RP model: Heart Strike +15, Marrowrend +20, Death Strike -35 with Ossuary / -40 without", function()
    blood()
    H.S.known[221536] = false; H.S.talents[221536] = false   -- no Heartbreaker
    H.fire("UNIT_SPELLCAST_SUCCEEDED", "player", nil, HS)
    eq(H.Engine.P.maelstrom, 15, "Heart Strike +15 (WCL)")
    H.fire("UNIT_SPELLCAST_SUCCEEDED", "player", nil, MR)
    eq(H.Engine.P.maelstrom, 35, "Marrowrend +20")
    H.Engine.P.maelstrom = 60
    H.fire("UNIT_SPELLCAST_SUCCEEDED", "player", nil, DS)
    eq(H.Engine.P.maelstrom, 25, "Death Strike -35 (Ossuary)")
    H.S.auras[OSSUARY] = false; H.Engine.P.maelstrom = 60
    H.fire("UNIT_SPELLCAST_SUCCEEDED", "player", nil, DS)
    eq(H.Engine.P.maelstrom, 20, "Death Strike -40 without Ossuary")
end)

test("RP model: Heartbreaker adds 2 RP per target hit by Heart Strike (cap 5)", function()
    blood()
    H.S.known[221536] = true
    H.S.enemies = 3
    H.fire("UNIT_SPELLCAST_SUCCEEDED", "player", nil, HS)
    eq(H.Engine.P.maelstrom, 21, "15 + 2x3")
    H.Engine.P.maelstrom = 0
    H.S.enemies = 8
    H.fire("UNIT_SPELLCAST_SUCCEEDED", "player", nil, HS)
    eq(H.Engine.P.maelstrom, 25, "15 + 2x5 (capped)")
end)

test("runes condition reads the count and fails closed when secret", function()
    blood()
    H.S.runes = 3; H.rebind()
    truthy(evalClause({ type = "runesMin", v = 2 }), "3 runes >= 2")
    falsy(evalClause({ type = "runesMax", v = 2 }), "3 runes not <= 2")
    -- Raw secret: the spell probes still answer (both spenders ready -> at least 2).
    H.S.runes = nil
    truthy(evalClause({ type = "runesMin", v = 2 }), "probes: Marrowrend ready -> 2+")
    falsy(evalClause({ type = "runesMin", v = 3 }), "probes alone can't claim 3")
end)

test("rune probes: 0 / 1 / 2+ from Heart Strike + Marrowrend readiness", function()
    blood(); H.S.runes = nil
    H.S.ready[HS] = false; H.S.ready[MR] = false
    eq(H.Engine:RuneCount(), 0, "neither spender ready -> 0")
    H.S.ready[HS] = true
    eq(H.Engine:RuneCount(), 1, "1-rune spender only -> exactly 1")
    H.S.ready[MR] = true
    eq(H.Engine:RuneCount(), 2, "2-rune spender ready -> 2 (at least)")
end)

test("runes: a direct read that said 6 at 0 runes is caught and dropped", function()
    blood()
    H.S.runes = 6                           -- UnitPower: 6/6...
    H.S.ready[HS] = false; H.S.ready[MR] = false   -- ...with every spender down
    eq(H.Engine:RuneCount(), 0, "probes win: 0 runes")
    H.S.now = H.S.now + 0.6                 -- disagreement persists past the grace
    eq(H.Engine:RuneCount(), 0)
    truthy(H.Engine.P.runeLied.power, "power read flagged as lying")
    H.S.ready[HS] = true; H.S.ready[MR] = true
    local n, src = H.Engine:RuneCount()
    eq(n, 2, "lying read stays dropped -> probe floor 2")
    eq(src, "probes")
end)

test("runes: per-rune cooldown read is used when UnitPower lies", function()
    blood()
    H.S.runes = 6; H.S.runesCd = 0
    H.S.ready[HS] = false; H.S.ready[MR] = false
    local n, src = H.Engine:RuneCount()
    eq(n, 0); eq(src, "cooldowns", "the honest per-rune read answers")
    falsy(H.Engine.P.runeLied.cooldowns, "cooldowns read not flagged")
    H.S.ready[HS] = true; H.S.ready[MR] = true; H.S.runesCd = 5
    n, src = H.Engine:RuneCount()
    eq(n, 5, "exact count from the direct read"); eq(src, "cooldowns")
end)

test("runes: a one-frame blip (rune lands, spell CD catches up) is NOT a lie", function()
    blood()
    H.S.runesCd = 1
    H.S.ready[HS] = false; H.S.ready[MR] = false   -- spell CD still says 0 for a moment
    H.Engine:RuneCount()
    H.S.now = H.S.now + 0.2
    H.S.ready[HS] = true                    -- caught up: 1 = 1
    local n, src = H.Engine:RuneCount()
    eq(n, 1); eq(src, "cooldowns", "honest read kept")
    falsy(H.Engine.P.runeLied.cooldowns, "blip under the grace isn't flagged")
end)

test("runes: a flagged read is trusted again after 3s of agreeing", function()
    blood()
    H.S.runesCd = 3
    H.S.ready[HS] = false; H.S.ready[MR] = false
    H.Engine:RuneCount(); H.S.now = H.S.now + 0.6; H.Engine:RuneCount()
    truthy(H.Engine.P.runeLied.cooldowns, "flagged")
    H.S.ready[HS] = true; H.S.ready[MR] = true   -- now agrees (3 >= 2+)
    H.Engine:RuneCount()
    H.S.now = H.S.now + 3
    local n, src = H.Engine:RuneCount()
    eq(n, 3); eq(src, "cooldowns", "forgiven after 3s of agreement")
end)

test("look-ahead uses real recharge timers: a rune landing in 1s funds the next Heart Strike", function()
    dbr()
    H.db.numQueue = 2
    H.S.auras[OSSUARY] = false              -- Marrowrend first (spends both runes)
    H.S.runesCd = 2
    H.S.runeRecharge = { 1.0, 7.0 }         -- one rune back within the next GCD
    H.Engine.P.maelstrom = 30
    local r = H.Engine:Evaluate()
    eq(r.primary and r.primary.id, MR)
    eq(r.queue[1] and r.queue[1].id, HS, "the rune landing at 1.0s pays for Heart Strike")
end)

test("look-ahead with real timers: nothing landing -> no Heart Strike next", function()
    dbr()
    H.db.numQueue = 2
    H.S.auras[OSSUARY] = false
    H.S.runesCd = 2
    H.S.runeRecharge = { 4.0, 7.0 }         -- nothing back within the GCD
    H.Engine.P.maelstrom = 30
    local r = H.Engine:Evaluate()
    eq(r.queue[1] and r.queue[1].id, DS, "out of runes -> Death Strike")
end)

test("runes: an honest direct read is the count, exactly like combo points", function()
    blood(); H.S.runes = 4
    local n, src = H.Engine:RuneCount()
    eq(n, 4); eq(src, "power")
    H.S.ready[HS] = true; H.S.ready[MR] = false; H.S.runes = 1
    n, src = H.Engine:RuneCount()
    eq(n, 1, "agrees with the probes at 1 -> still trusted"); eq(src, "power")
end)

test("0 runes in combat: no rune spender is the primary", function()
    blood()
    H.S.runes = 6
    for _, id in ipairs({ HS, MR, DND, DC, VS }) do H.S.ready[id] = false; H.S.usable[id] = false end
    H.S.insufficientPower[DS] = false
    local p = primary()
    truthy(p ~= HS and p ~= MR and p ~= DND, "rune-starved -> no rune spender up front")
end)

test("look-ahead spends runes: Marrowrend on 2 runes isn't followed by a Heart Strike", function()
    dbr()
    H.db.numQueue = 2
    H.S.auras[OSSUARY] = false              -- Marrowrend is the primary
    H.S.runes = 2
    H.Engine.P.maelstrom = 30               -- Marrowrend +20 -> 50: Death Strike affordable next
    local r = H.Engine:Evaluate()
    eq(r.primary and r.primary.id, MR, "Marrowrend now")
    eq(r.queue[1] and r.queue[1].id, DS, "out of runes after it -> Death Strike, not Heart Strike")
end)

test("look-ahead with runes to spare keeps Heart Strike next", function()
    dbr()
    H.db.numQueue = 2
    H.S.auras[OSSUARY] = false
    H.S.runes = 5
    H.Engine.P.maelstrom = 30
    local r = H.Engine:Evaluate()
    eq(r.primary and r.primary.id, MR)
    eq(r.queue[1] and r.queue[1].id, HS, "3 runes left -> Heart Strike")
end)

test("cooldowns: DRW 90s, Reaper's Mark 45s / 30s with Reaper's Onslaught", function()
    blood(); H.S.now = 1000
    H.fire("UNIT_SPELLCAST_SUCCEEDED", "player", nil, DRW)
    eq(H.Engine.P.cdExpire[DRW], 1090, "DRW 90s")
    blood(); H.S.known[469870] = false; H.rebind(); H.S.now = 1000
    H.fire("UNIT_SPELLCAST_SUCCEEDED", "player", nil, REAPERSMARK)
    eq(H.Engine.P.cdExpire[REAPERSMARK], 1045, "Reaper's Mark 45s")
    blood(); H.S.known[469870] = true; H.rebind(); H.S.now = 1000
    H.fire("UNIT_SPELLCAST_SUCCEEDED", "player", nil, REAPERSMARK)
    eq(H.Engine.P.cdExpire[REAPERSMARK], 1030, "Reaper's Onslaught -15s")
end)

test("Red Thirst: each Death Strike takes 8s off the predicted Vampiric Blood timer", function()
    blood(); H.S.now = 1000
    H.fire("UNIT_SPELLCAST_SUCCEEDED", "player", nil, VB)
    eq(H.Engine.P.cdExpire[VB], 1090, "VB 90s base")
    H.Engine.P.maelstrom = 100
    H.fire("UNIT_SPELLCAST_SUCCEEDED", "player", nil, DS)
    eq(H.Engine.P.cdExpire[VB], 1083, "35 RP spent (Ossuary) -> -7s")
    -- Without Red Thirst nothing moves.
    blood(); H.S.known[205723] = false; H.S.talents[205723] = false; H.rebind(); H.S.now = 1000
    H.fire("UNIT_SPELLCAST_SUCCEEDED", "player", nil, VB)
    H.fire("UNIT_SPELLCAST_SUCCEEDED", "player", nil, DS)
    eq(H.Engine.P.cdExpire[VB], 1090, "no Red Thirst -> unchanged")
end)

test("Marrowrend seeds the predicted 30s Bone Shield timer", function()
    blood()
    H.fire("UNIT_SPELLCAST_SUCCEEDED", "player", nil, MR)
    eq(H.Engine.P.auraExpire[BONESHIELD], H.S.now + 30, "Bone Shield 30s from Marrowrend")
end)

test("Deathbringer: Reaper's Mark known -> Deathbringer list, Reaper's Mark on cooldown", function()
    blood()
    H.S.knownStrict[REAPERSMARK] = true
    H.rebind(); H.Engine.openerActive = false; H.Engine.P.maelstrom = 0
    eq(H.bloodSpec.activeHero(), "deathbringer")
    eq(primary(), REAPERSMARK, "Reaper's Mark when ready")
end)

test("rune probe reads through the override: Gift up, 1 rune -> per-rune read not branded a liar", function()
    blood()
    H.S.overrides = { [HS] = VS }           -- Heart Strike button is Vampiric Strike
    H.S.ready[HS] = false                   -- base Heart Strike reads "on cooldown"...
    H.S.ready[VS] = true                    -- ...but the active Vampiric Strike is castable
    H.S.ready[MR] = false
    H.S.runesCd = 1
    H.Engine:RuneCount(); H.S.now = H.S.now + 1
    local n, src = H.Engine:RuneCount()
    eq(n, 1); eq(src, "cooldowns", "honest per-rune read kept during Gift")
    falsy(H.Engine.P.runeLied.cooldowns, "not flagged")
end)

--------------------------------------------------------------------------------
-- List refactor: ST + AoE only (DRW rows gated inside San'layn), rune rows, pruned rows.
--------------------------------------------------------------------------------
test("just ST and AoE: no DRW phase lists or tabs", function()
    eq(#H.bloodSpec.modes, 2, "two editor tabs")
    falsy(H.bloodSpec.phaseMode, "no DRW phase swap")
    for hero, lists in pairs(H.bloodSpec.priorityByVariant) do
        local n = 0
        for _ in pairs(lists) do n = n + 1 end
        eq(n, 2, hero .. ": st + aoe only")
    end
end)

test("DRW-gated rows exist only on San'layn", function()
    local function drwRows(lst)
        local n = 0
        for _, row in ipairs(lst) do
            local found = false
            local function walk(x) if type(x) ~= "table" then return end
                if x.spell == DRW_BUFF then found = true end
                for _, v in ipairs(x.clauses or {}) do walk(v) end end
            walk(row.cond)
            if found then n = n + 1 end
        end
        return n
    end
    truthy(drwRows(H.bloodSpec.priorityByVariant.sanlayn.st) > 0, "San'layn ST has DRW rows")
    eq(drwRows(H.bloodSpec.priorityByVariant.deathbringer.st), 0, "Deathbringer has none")
end)

test("San'layn defaults are pruned: no Consumption / Blood Debt rows", function()
    for mode, lst in pairs(H.bloodSpec.priorityByVariant.sanlayn) do
        for i, row in ipairs(lst) do
            truthy(row.spell ~= "Consumption", ("%s[%d] is Consumption"):format(mode, i))
            local c = row.cond
            local ids = {}
            local function walk(x) if type(x) ~= "table" then return end
                if x.spell then ids[x.spell] = true end
                for _, v in ipairs(x.clauses or {}) do walk(v) end end
            walk(c)
            falsy(ids[1310372], ("%s[%d] gates on Blood Debt"):format(mode, i))
        end
    end
end)

test("DRW up, just pressed: one Blood Boil on entry (same ST list)", function()
    blood()
    H.S.chargeState[BB] = { max = 2, cur = 2, belowMax = false }; H.S.ready[BB] = true
    H.S.auras[DRW_BUFF] = true
    H.Engine.P.lastCast = DRW; H.Engine.P.lastCastKey = "DancingRuneWeapon"
    local r = H.Engine:Evaluate()
    eq(r.debug.mode, "st", "no phase swap")
    eq(r.primary and r.primary.id, BB, "one Blood Boil on DRW entry")
end)

test("San'layn: Vampiric Strike / DnD / Heart Strike all wait for Ossuary", function()
    blood()
    H.S.overrides = { [HS] = VS }; H.S.ready[VS] = true; H.S.usable[VS] = true
    H.S.ready[DND] = true
    H.S.auras[OSSUARY] = false
    H.S.usable[MR] = false                  -- can't pay Marrowrend yet
    local p = primary()
    truthy(p ~= VS and p ~= DND and p ~= HS, "runes are saved for Bone Shield")
end)

test("rune cap (Deathbringer rows): 5+ runes -> Heart Strike ahead of the Blood Boil filler", function()
    dbr()
    H.S.chargeState[BB] = { max = 2, cur = 1, belowMax = true }; H.S.ready[BB] = true
    H.S.runesCd = 5
    eq(primary(), HS, "idle rune regen is the bigger waste")
    H.S.runesCd = 3
    eq(primary(), BB, "under the rune cap, Blood Boil filler first")
end)

test("Heart Strike pools for Marrowrend: Bone Shield below 5 on 1 rune -> no Heart Strike", function()
    blood()
    H.S.auras[OSSUARY] = false             -- below 5
    H.S.runesCd = 1
    H.S.ready[MR] = false; H.S.usable[MR] = false   -- Marrowrend can't be paid yet
    local p = primary()
    truthy(p ~= HS, "the last rune is saved for Marrowrend")
end)

test("look-ahead: a Bone Shield rebuild isn't queued twice", function()
    blood()
    H.db.numQueue = 3
    H.S.auras[OSSUARY] = false; H.S.ready[DC] = true
    H.S.runesCd = 6
    local r = H.Engine:Evaluate()
    eq(r.primary and r.primary.id, DC)
    for _, e in ipairs(r.queue) do truthy(e.id ~= DC and e.id ~= MR, "no second rebuild in the queue") end
end)

--------------------------------------------------------------------------------
-- Reset prompt is scoped per spec (it used to wipe every spec's custom lists).
--------------------------------------------------------------------------------
test("defaults prompt: only the spec whose revision rose (and is customized) is offered", function()
    -- Load Core.lua into its OWN sandboxed addon table (stub frames / slash / popups), so its
    -- event wiring never touches the harness engine.
    -- Core.lua also publishes `_G.PRIO = PRIO`, so the real global is saved and restored BY
    -- NAME (a pairs() loop would skip globals that were nil and leave the stubs behind).
    local noop = setmetatable({}, { __index = function() return function() end end })
    local NAMES = { "PRIO", "CreateFrame", "UIParent", "SlashCmdList", "StaticPopupDialogs" }
    local saved = {}
    for _, n in ipairs(NAMES) do saved[n] = _G[n] end
    CreateFrame = function() return noop end
    UIParent = noop; SlashCmdList = {}; StaticPopupDialogs = {}
    local P = { specs = {} }
    local okLoad, loadErr = pcall(function() assert(loadfile(ADDON_DIR .. "/Core.lua"))("PRIO", P) end)
    local popup = StaticPopupDialogs.PRIO_DEFAULTS_CHANGED
    for _, n in ipairs(NAMES) do _G[n] = saved[n] end
    if not okLoad then error("Core.lua failed to load in the sandbox: " .. tostring(loadErr), 0) end
    local ok, err = pcall(function()
        P.db = { customPriorities = {
            DEATHKNIGHT_BLOOD = { st = { { spell = "HeartStrike" } } },
            WARRIOR_ARMS      = { st = { { spell = "MortalStrike" } } },
        }, defaultsSeenBySpec = { DEATHKNIGHT_BLOOD = 1, WARRIOR_ARMS = 0 } }
        P.specs = {
            [250] = { key = "DEATHKNIGHT_BLOOD", label = "Blood", className = "Death Knight", defaultsRevision = 2 },
            [71]  = { key = "WARRIOR_ARMS",      label = "Arms",  className = "Warrior",      defaultsRevision = 0 },
            [70]  = { key = "PALADIN_RETRIBUTION", label = "Retribution", defaultsRevision = 5 },   -- first sighting
        }
        local keys, names = P:ChangedDefaultSpecs()
        eq(#keys, 1, "one spec changed")
        eq(keys[1], "DEATHKNIGHT_BLOOD")
        eq(names[1], "Blood Death Knight")
        eq(P.db.defaultsSeenBySpec.PALADIN_RETRIBUTION, 5, "first sighting recorded silently")
        -- Accepting resets ONLY Blood; Arms keeps its custom list.
        popup.OnAccept(nil, keys)
        falsy(P.db.customPriorities.DEATHKNIGHT_BLOOD, "Blood reset")
        truthy(P.db.customPriorities.WARRIOR_ARMS, "Arms untouched")
        local again = P:ChangedDefaultSpecs()
        eq(#again, 0, "no re-prompt once seen")
    end)
    if not ok then error(err, 0) end
end)

test("REGRESSION (in-game): Bone Shield gone with its CDM bar hidden -> Marrowrend (Deathbringer rows)", function()
    dbr()
    H.S.tracked[BONESHIELD] = false         -- bar set to hide while inactive: no frame now
    H.S.auras[BONESHIELD] = false           -- ...but the game's aura lookup says cleanly absent
    eq(primary(), MR, "a confirmed-absent Bone Shield must rebuild, frame or not")
end)

test("confirmed missing: unreadable stays silent even with the frame present (Deathbringer rows)", function()
    dbr()
    H.S.tracked[BONESHIELD] = true; H.S.auras[BONESHIELD] = nil
    eq(primary(), HS, "nil is not 'absent'")
end)

--------------------------------------------------------------------------------
-- San'layn list v2 (user's second export).
--------------------------------------------------------------------------------
test("REGRESSION (in-game): row 8 'Blood Boil 1 charge + next <= 2s' fires in combat", function()
    -- The charge tracker used to restart the recharge from full on EVERY tick whenever the
    -- count read clean (Blood Boil does, in combat), so "next charge" sat at 7.5s forever,
    -- row 8 never passed, and Heart Strike / Death Strike took the GCD instead.
    blood()
    H.S.insufficientPower[DS] = false; H.S.runesCd = 4
    H.S.ready[BB] = true
    H.S.chargeState[BB] = { max = 2, cur = 2, belowMax = false }
    H.Engine:Evaluate()                                    -- tick at full
    H.fire("UNIT_SPELLCAST_SUCCEEDED", "player", nil, BB)  -- spend one
    H.S.chargeState[BB] = { max = 2, cur = 1, belowMax = true }
    H.Engine:Evaluate()
    truthy(primary() ~= BB, "just cast: next charge ~7.5s out -> not yet")
    H.S.now = H.S.now + 3
    local rem = H.Engine:ChargeTimeRemaining(BB)
    truthy(rem and rem > 4 and rem < 5, "the timer counts down (~4.5s), got " .. tostring(rem))
    H.S.now = H.S.now + 3
    eq(primary(), BB, "6s later (~1.5s left): Blood Boil before it caps")
end)

test("San'layn: Death and Decay when confirmed out of it (row 6)", function()
    blood()
    H.S.ready[DND] = true; H.S.auras[DND_BUFF] = false
    eq(primary(), DND, "stepped out -> recast")
    H.S.auras[DND_BUFF] = nil               -- unreadable
    truthy(primary() ~= DND, "unreadable is not 'out of DnD'")
end)

--------------------------------------------------------------------------------
-- Log-backed rows (2026-11-28): Bone Shield timer refresh + keep 3 runes recharging.
--------------------------------------------------------------------------------
test("San'layn: 4+ runes -> Heart Strike ahead of an affordable Death Strike", function()
    blood()
    H.S.insufficientPower[DS] = false       -- Death Strike affordable
    H.S.runesCd = 4
    eq(primary(), HS, "4 ready = regen idling -> spend a rune first")
    H.S.runesCd = 3
    eq(primary(), DS, "3 ready (3 recharging) -> Death Strike as before")
end)

test("San'layn: rune-cap row casts Vampiric Strike through the override", function()
    blood()
    H.S.insufficientPower[DS] = false
    H.S.runesCd = 5
    H.S.overrides = { [HS] = VS }           -- Gift / proc: the Heart Strike button is VS
    H.S.ready[VS] = true; H.S.usable[VS] = true   -- ...and Vampiric Strike is castable
    local r = H.Engine:Evaluate()
    -- The row is Heart Strike (same button); readiness is read through the VS override and
    -- the icon follows it (overrideDisplay), so this is "press Vampiric Strike now".
    eq(r.primary and r.primary.id, HS, "rune-cap row fires on the Heart Strike / VS button")
end)

test("San'layn: no timer seeded -> the timeout row stays silent", function()
    blood()
    H.Engine.P.auraExpire = {}
    eq(primary(), HS, "unknown time left never fires a refresh")
end)

test("Bone Shield timer restarts on every visible stack source", function()
    for _, id in ipairs({ MR, DC, 49576, 108199, DRW, VB }) do
        blood(); H.S.now = 1000
        H.fire("UNIT_SPELLCAST_SUCCEEDED", "player", nil, id)
        eq(H.Engine.P.auraExpire[BONESHIELD], 1030, "cast " .. id .. " -> Bone Shield 30s")
    end
end)

test("Gift of the San'layn condition follows Dancing Rune Weapon, not Vampiric Blood", function()
    blood()
    H.S.tracked[434153] = false             -- Gift untracked -> falls back to DRW
    H.S.auras[VB] = true; H.S.auras[DRW_BUFF] = false
    falsy(evalClause({ type = "preset:giftUp" }), "Vampiric Blood alone is not Gift")
    H.S.auras[DRW_BUFF] = true
    truthy(evalClause({ type = "preset:giftUp" }), "DRW up -> Gift")
end)

--------------------------------------------------------------------------------
-- Blood Boil charge tracking: "At max charges" / "Recharging" (clean recharge flag).
--------------------------------------------------------------------------------
local function full(sid)      return evalClause({ type = "chargesFull", spell = sid }) end
local function recharging(sid) return evalClause({ type = "chargesRecharging", spell = sid }) end

test("At max charges reads the clean recharge flag (count not needed)", function()
    blood()
    H.S.chargeState[BB] = { max = 2, cur = nil, cleanCur = nil, belowMax = false }   -- count secret, not recharging
    truthy(full(BB), "not recharging -> at max")
    falsy(recharging(BB))
    H.S.chargeState[BB] = { max = 2, cur = nil, cleanCur = nil, belowMax = true }
    falsy(full(BB), "recharging -> not at max")
    truthy(recharging(BB))
end)

test("At max charges: unknown read fires neither condition", function()
    blood()
    H.S.chargeState[BB] = nil               -- no charge info at all
    H.rebind()
    H.Engine.P.charges = {}                  -- and no prediction
    falsy(full(BB), "unknown -> not 'at max'")
    falsy(recharging(BB), "unknown -> not 'recharging'")
end)

test("At max charges is look-ahead aware: no Blood Boil stacked behind Blood Boil", function()
    blood()
    H.db.numQueue = 3
    H.S.chargeState[BB] = { max = 2, cur = 2, belowMax = false }; H.S.ready[BB] = true
    -- A list that only Blood Boils at max charges, then Heart Strikes.
    local spec = H.bloodSpec
    H.db.customPriorities[spec.key] = { variants = { sanlayn = { st = {
        { spell = "BloodBoil", cond = { type = "chargesFull" } },
        { spell = "HeartStrike" },
    } } } }
    local ok, err = pcall(function()
        local r = H.Engine:Evaluate()
        eq(r.primary and r.primary.id, BB, "at max -> Blood Boil now")
        for _, e in ipairs(r.queue) do truthy(e.id ~= BB, "spent a charge -> no second 'at max' Blood Boil") end
    end)
    H.db.customPriorities[spec.key] = nil
    if not ok then error(err, 0) end
end)

test("Blood Boil is charge-tracked (offered to charge conditions in the editor)", function()
    truthy(H.bloodSpec.chargeTrack and H.bloodSpec.chargeTrack.BloodBoil, "chargeTrack.BloodBoil")
    local list, set = H.Cond.TrackedSpells(H.bloodSpec, "chargesFull")
    truthy(set and set[BB], "Blood Boil is a target for 'At max charges'")
    eq(H.Cond.TrackedKind("chargesRecharging"), "charges")
end)

test("Death and Decay active / not active from the Cooldown Manager", function()
    blood()
    H.S.auras[DND_BUFF] = true
    truthy(evalClause({ type = "preset:inDnD" }), "in DnD")
    falsy(evalClause({ type = "preset:notInDnD" }))
    H.S.auras[DND_BUFF] = false
    falsy(evalClause({ type = "preset:inDnD" }))
    truthy(evalClause({ type = "preset:notInDnD" }), "confirmed out of DnD")
    H.S.auras[DND_BUFF] = nil               -- unreadable
    falsy(evalClause({ type = "preset:notInDnD" }), "unreadable never counts as 'not in DnD'")
end)

test("Boiling Point (row 7): Blood Boil glow fires it even when the buff isn't tracked", function()
    blood()
    H.S.insufficientPower[DS] = false; H.S.runesCd = 2
    H.S.ready[BB] = true; H.S.usable[BB] = true
    H.S.chargeState[BB] = { max = 2, cur = 1, belowMax = true }
    truthy(primary() ~= BB, "no proc -> Blood Boil waits")
    H.S.glows[BB] = true
    eq(primary(), BB, "Blood Boil glowing (Boiling Point) -> row 7")
end)

test("Boiling Point (row 7): tracked buff 1265968 fires it", function()
    blood()
    H.S.insufficientPower[DS] = false; H.S.runesCd = 2
    H.S.ready[BB] = true; H.S.usable[BB] = true
    H.S.tracked[1265968] = true; H.S.auras[1265968] = true
    eq(primary(), BB, "buff up -> row 7")
end)

test("San'layn v4: Death's Caress when Bone Shield is about to time out (Ossuary still up)", function()
    blood()
    H.S.ready[DC] = true; H.S.insufficientPower[DS] = false; H.S.runesCd = 2
    truthy(primary() ~= DC, "fresh Bone Shield -> no Caress")
    H.fire("UNIT_SPELLCAST_SUCCEEDED", "player", nil, MR)   -- seeds the 30s Bone Shield timer
    H.S.now = H.S.now + 26
    eq(primary(), DC, "<= 5s left -> Death's Caress refreshes it")
end)

test("San'layn v4: Blood Boil at max charges (row 7) beats Heart Strike", function()
    blood()
    H.S.ready[BB] = true; H.S.usable[BB] = true
    H.S.chargeState[BB] = { max = 2, cur = 2, belowMax = false }
    eq(primary(), BB, "capped -> spend a charge")
end)

test("Essence of the Blood Queen: +1 per Vampiric Strike, caps at 7, resets when the buff is cleanly gone", function()
    blood()
    local ESS = 433925
    H.S.tracked[ESS] = true; H.S.auras[ESS] = true
    eq(H.Engine.P.stacks[ESS] or 0, 0, "starts at 0")
    for i = 1, 9 do
        H.fire("UNIT_SPELLCAST_SUCCEEDED", "player", nil, VS)
        H.S.now = H.S.now + 1.5
        H.Engine:Evaluate()
    end
    eq(H.Engine.P.stacks[ESS], 7, "capped at 7")
    local S = H.Engine:CurrentState()
    truthy(H.Cond.Eval({ type = "preset:essenceMax" }, S, nil), "essenceMax passes")
    truthy(not H.Cond.Eval({ type = "preset:essenceBuilding" }, S, nil), "essenceBuilding fails")
    H.S.auras[ESS] = false; H.S.now = H.S.now + 2
    H.Engine:Evaluate()
    eq(H.Engine.P.stacks[ESS], 0, "buff gone -> 0")
end)

test("Essence timer: Vampiric Strike seeds ~20s; 'expiring' fires in the last 5s", function()
    blood()
    local ESS = 433925
    H.S.tracked[ESS] = true; H.S.auras[ESS] = true
    H.fire("UNIT_SPELLCAST_SUCCEEDED", "player", nil, VS)
    local S = H.Engine:CurrentState()
    truthy(not H.Cond.Eval({ type = "preset:essenceExpiring" }, S, nil), "fresh -> not expiring")
    H.S.now = H.S.now + 16
    S = H.Engine:CurrentState()
    truthy(H.Cond.Eval({ type = "preset:essenceExpiring" }, S, nil), "4s left -> expiring")
end)

test("'Health under audio pulse %': primary only, fails closed when the pulse is off", function()
    blood()
    H.S.insufficientPower[DS] = false; H.S.runesCd = 2
    H.S.chargeState[BB] = { max = 2, cur = 2, belowMax = false }; H.S.ready[BB] = true
    H.db.customPriorities.DEATHKNIGHT_BLOOD = { variants = { sanlayn = { st = {
        { spell = "DeathStrike", cond = { type = "healthPulse" } },
        { spell = "BloodBoil" },
    } } } }
    H.rebind(); H.Engine.openerActive = false
    H.S.healthPulse = nil
    local r = H.Engine:Evaluate()
    truthy(r.primary and r.primary.id ~= DS, "pulse off -> fails closed")
    H.S.healthPulse = false
    r = H.Engine:Evaluate()
    truthy(r.primary and r.primary.id ~= DS, "above threshold -> no DS")
    H.S.healthPulse = true
    r = H.Engine:Evaluate()
    eq(r.primary and r.primary.id, DS, "under threshold -> Death Strike")
    local S = H.Engine:CurrentState(); S._slot = 2
    truthy(not H.Cond.Eval({ type = "healthPulse" }, S, nil), "queued slots never fire on a live read")
end)

test("'Low health (screen flash)': latches for N sec, primary only, fails closed", function()
    blood()
    H.Engine.lowHealthAt = nil
    H.S.insufficientPower[DS] = false; H.S.runesCd = 2
    H.S.chargeState[BB] = { max = 2, cur = 2, belowMax = false }; H.S.ready[BB] = true
    H.db.customPriorities.DEATHKNIGHT_BLOOD = { variants = { sanlayn = { st = {
        { spell = "DeathStrike", cond = { type = "lowHealth", v = 3 } },
        { spell = "BloodBoil" },
    } } } }
    H.rebind(); H.Engine.openerActive = false
    H.S.lowHealth = nil
    local r = H.Engine:Evaluate()
    truthy(r.primary and r.primary.id ~= DS, "unreadable flash -> fails closed")
    H.S.lowHealth = false
    r = H.Engine:Evaluate()
    truthy(r.primary and r.primary.id ~= DS, "no flash -> no emergency DS")
    H.S.lowHealth = true
    r = H.Engine:Evaluate()
    eq(r.primary and r.primary.id, DS, "flashing -> Death Strike")
    H.S.lowHealth = false; H.S.now = H.S.now + 2
    r = H.Engine:Evaluate()
    eq(r.primary and r.primary.id, DS, "flash gone 2s ago -> still low (latch)")
    H.S.now = H.S.now + 2
    r = H.Engine:Evaluate()
    truthy(r.primary and r.primary.id ~= DS, "4s since flash -> latch expired")
    local S = H.Engine:CurrentState(); S._slot = 2; H.S.lowHealth = true
    truthy(not H.Cond.Eval({ type = "lowHealth", v = 3 }, S, nil), "queued slots never fire on a live read")
end)

--------------------------------------------------------------------------------
-- Runic Power from clean signals: Audio Assist lines + energize ticks.
--------------------------------------------------------------------------------
local function rlSetup(seed, opts)
    opts = opts or {}
    blood()
    H.S.powerLineT = opts.T or 20
    H.S.insufficientPower[DS] = opts.dsBroke and true or false
    H.S.chargeState[BB] = { max = 2, cur = 2, belowMax = false }; H.S.ready[BB] = true
    H.db.customPriorities.DEATHKNIGHT_BLOOD = { variants = { sanlayn = { st = {
        { spell = "DeathStrike", cond = { type = "resourceLineMin", v = 100 } },
        { spell = "BloodBoil" },
    } } } }
    H.rebind(); H.Engine.openerActive = false
    if seed then
        H.S.power[RP] = seed; H.Engine:Evaluate()   -- out of combat: real read seeds the band
    end
    H.S.power[RP] = nil                              -- pull: secret from here on
end
local function band() local rl = H.Engine.P.rl; if not (rl and rl.b) then return nil end
    return H.Engine.BandRange(rl.L, rl.b, rl.M) end
local function step(dt) H.S.now = H.S.now + (dt or 0.2); return H.Engine:Evaluate() end
local function above(v) return H.Engine:ResourceAboveLine(v, H.Engine:CurrentState()) end

test("audio lines: Every 20% = 0/25/50/75/100 RP, Every 40% = 25/75 (bands count down from 100%)", function()
    local function j(t) local o = {}; for i, v in ipairs(t) do o[i] = ("%g"):format(v) end; return table.concat(o, ",") end
    local L = H.Engine.ResourceLines(20, 125)
    eq(j(L), "0,25,50,75,100", "Every 20%")
    eq(j(H.Engine.ResourceLines(40, 125)), "25,75", "Every 40%")
    local lo, hi = H.Engine.BandRange(L, H.Engine.BandOf(L, 100), 125)
    eq(lo .. "-" .. hi, "76-100", "100 RP is not above the 100 line (80% = ceil(100/125))")
    lo, hi = H.Engine.BandRange(L, H.Engine.BandOf(L, 101), 125)
    eq(lo .. "-" .. hi, "101-125", "101 RP is above it")
    eq(H.Engine.BandOf(L, 0), 0, "0 RP: bottom band")
    eq(H.Engine.ResourceLines(0, 125), nil, "off -> no lines")
end)

test("audio lines: seeded out of combat, up crossings walk the band, RP > 100 fires Death Strike", function()
    rlSetup(60)
    local lo, hi = band(); eq(lo .. "-" .. hi, "51-75", "seeded from the real 60")
    local r = step()
    truthy(r.primary and r.primary.id ~= DS, "60 RP: no DS")
    H.crossLine(); r = step()
    lo, hi = band(); eq(lo .. "-" .. hi, "76-100", "one crossing up")
    truthy(H.Engine.P.maelstrom >= 76 and H.Engine.P.maelstrom <= 100, "estimate pinned into 76-100")
    eq(above(100), false, "not above 100 yet")
    truthy(r.primary and r.primary.id ~= DS, "76-100: no DS")
    H.crossLine(); r = step()
    lo, hi = band(); eq(lo .. "-" .. hi, "101-125", "second crossing up")
    eq(above(100), true, "above 100: a fact")
    eq(r.primary and r.primary.id, DS, "RP > 100 -> Death Strike")
    eq(H.Engine.P.resourceSource, "lines", "engine runs on the lines")
end)

test("audio lines: a crossing at a Death Strike is DOWN; one spend can drop one or two bands", function()
    rlSetup(110)
    step()
    eq(above(100), true, "seeded above 100")
    H.Engine.P.maelstrom = 110
    H.fire("UNIT_SPELLCAST_SUCCEEDED", "player", nil, DS)   -- est 110 -> 70
    H.crossLine()
    step(0.05)
    local lo, hi = band(); eq(lo .. "-" .. hi, "51-75", "110 - 40 = 70: crossed 100 and 75 in one update")
    eq(above(100), false, "no longer above 100")
    -- 120 - 40 = 80: only one line
    rlSetup(120); step(); H.Engine.P.maelstrom = 120
    H.fire("UNIT_SPELLCAST_SUCCEEDED", "player", nil, DS)
    H.crossLine(); step(0.05)
    lo, hi = band(); eq(lo .. "-" .. hi, "76-100", "120 - 40 = 80: one band down")
end)

test("audio lines: no clean read -> a pull after 30s at rest starts in the bottom band", function()
    rlSetup(nil, { dsBroke = true })
    H.fire("PLAYER_REGEN_ENABLED")
    H.S.now = H.S.now + 10
    H.fire("PLAYER_REGEN_DISABLED")
    eq(band(), nil, "only 10s at rest: RP may not have drained -> unknown")
    H.fire("PLAYER_REGEN_ENABLED")
    H.S.now = H.S.now + 31
    H.fire("UNIT_SPELLCAST_SUCCEEDED", "player", nil, HS)    -- pre-pull generator
    H.fire("PLAYER_REGEN_DISABLED")
    eq(band(), nil, "generator cast just before the pull -> unknown")
    H.fire("PLAYER_REGEN_ENABLED")
    H.S.now = H.S.now + 31
    H.fire("PLAYER_REGEN_DISABLED")
    local lo, hi = band(); eq(lo .. "-" .. hi, "0-0", "rested: starts at 0")
    H.crossLine(); step()
    lo, hi = band(); eq(lo .. "-" .. hi, "1-25", "first crossing walks up")
end)

test("resource log (/prio resourcedebug): casts, anchors and band moves are logged with their cause", function()
    rlSetup(60)
    H.Engine.resLogOn = true
    H.Engine.P.resLog = nil
    H.fire("UNIT_SPELLCAST_SUCCEEDED", "player", nil, HS); step()
    H.crossLine(); step()
    local all = {}
    for _, e in ipairs(H.Engine.P.resLog or {}) do all[#all + 1] = e.s end
    local s = table.concat(all, " | ")
    truthy(s:find("cast .- %+17", 1) ~= nil, "Heart Strike logged: " .. s)
    truthy(s:find("line up %-> band 76%-100") ~= nil, "crossing logged: " .. s)
    H.Engine.resLogOn = false
end)

test("audio lines: a cast over a line isn't clamped back before its crossing arrives (99 -> 116 bug)", function()
    rlSetup(90)
    H.S.known[221536] = false; H.S.talents[221536] = false   -- HS +15
    step(); step(1)
    H.Engine.P.maelstrom = 99
    H.fire("UNIT_SPELLCAST_SUCCEEDED", "player", nil, HS)    -- 114, still in 76-100 until the crossing
    step(0.05)
    eq(H.Engine.P.maelstrom, 114, "no clamp in the gap")
    H.crossLine(); step(0.2); step(0.2)
    local lo, hi = band(); eq(lo .. "-" .. hi, "101-125", "crossing arrived")
    step(1)
    eq(H.Engine.P.maelstrom, 114, "gain kept")
    -- a real overshoot still gets clamped once settled
    H.Engine.P.maelstrom = 140 - 15
    H.fire("UNIT_SPELLCAST_SUCCEEDED", "player", nil, HS)
    step(1)
    eq(H.Engine.P.maelstrom, 125, "settled: clamped to the band top")
end)

test("audio lines Every 10%: one alert for a multi-line jump lands in the band the estimate is in", function()
    local t = {}; for i, x in ipairs(H.Engine.ResourceLines(10, 125)) do t[i] = ("%g"):format(x) end
    eq(table.concat(t, ","), "0,12.5,25,37.5,50,62.5,75,87.5,100,112.5", "10% lines")
    rlSetup(60, { T = 10 })
    H.S.known[221536] = false; H.S.talents[221536] = false
    step(); step(1)
    local lo, hi = band(); eq(lo .. "-" .. hi, "51-62", "seeded 60")
    H.Engine.P.maelstrom = 60
    H.fire("UNIT_SPELLCAST_SUCCEEDED", "player", nil, HS)    -- +15 -> 75: clears 62.5 only
    H.crossLine(); step(0.2); step(1)
    lo, hi = band(); eq(lo .. "-" .. hi, "63-75", "one line up")
    H.Engine.P.maelstrom = 75 + 25                            -- a big gain: 100, clears 87.5 (not 100)
    H.crossLine(); step(0.2); step(1)
    lo, hi = band(); eq(lo .. "-" .. hi, "88-100", "two lines in one alert")
    H.Engine.P.maelstrom = 100
    H.fire("UNIT_SPELLCAST_SUCCEEDED", "player", nil, DS)    -- -35 -> 65: clears 87.5 and 75
    H.crossLine(); step(0.05); step(1)
    lo, hi = band(); eq(lo .. "-" .. hi, "63-75", "Death Strike: two lines down")
end)

test("Heartbreaker: the next cast uses the last measured target count", function()
    blood(); H.S.powerLineT = 0
    local function step(dt) H.S.now = H.S.now + dt; H.Engine:Evaluate() end
    H.S.knownStrict[221536] = true; H.S.known[221536] = true; H.S.enemies = 1
    H.S.insufficientPower[DS] = nil
    H.Engine.P.maelstrom = 10
    H.fire("UNIT_SPELLCAST_SUCCEEDED", "player", nil, HS)
    for _ = 1, 6 do H.fire("COMBAT_TEXT_UPDATE", "ENERGIZE") end
    step(0.2); step(0.5)
    eq(H.Engine.P.maelstrom, 35, "measured 5")
    H.S.now = H.S.now + 1
    H.fire("UNIT_SPELLCAST_SUCCEEDED", "player", nil, HS)
    eq(H.Engine.P.maelstrom, 60, "next Heart Strike predicted +25 right away")
    H.S.now = H.S.now + 30
    H.fire("UNIT_SPELLCAST_SUCCEEDED", "player", nil, HS)
    eq(H.Engine.P.maelstrom, 77, "stale measurement -> enemy count again (+17)")
end)

test("pull check: the first clean read after combat scores the band and both estimates", function()
    rlSetup(90)
    step(); step(1)
    H.Engine.P.maelstrom = 95; H.Engine.P.rawEst = 104
    H.fire("PLAYER_REGEN_ENABLED")                 -- snapshot: band 76-100, est 95, twin 104
    H.S.power[RP] = 98; step(0.3)
    local c = H.Engine.P.lastPullCheck
    truthy(c ~= nil, "scored")
    eq(c.real, 98); eq(c.bandOk, true, "98 in 76-100"); eq(c.estErr, -3); eq(c.twinErr, 6)
    -- a late read (RP drained) doesn't count
    H.S.power[RP] = nil; H.Engine.P.lastPullCheck = nil
    H.fire("PLAYER_REGEN_ENABLED"); H.S.now = H.S.now + 5
    H.S.power[RP] = 60; step(0.1)
    eq(H.Engine.P.lastPullCheck, nil, "stale read skipped")
end)

test("RP above (audio line): the editor offers only the real lines for the current setting", function()
    blood()
    local function texts(o) local t = {}; for i, x in ipairs(o) do t[i] = x.text end; return table.concat(t, " | ") end
    H.S.powerLineT = 30
    eq(texts(H.Cond.ValueOptions("resourceLineMin", H.bloodSpec)), "> 87 | > 50 | > 12", "Every 30%")
    H.S.powerLineT = 20
    eq(texts(H.Cond.ValueOptions("resourceLineMin", H.bloodSpec)), "> 100 | > 75 | > 50 | > 25", "Every 20%")
    H.S.powerLineT = 30
    eq(texts(H.Cond.ValueOptions("resourceLineMin", H.bloodSpec, 100)), "> 87 | > 50 | > 12 | > 100 (not a line now)", "old 100 kept, flagged")
    H.S.powerLineT = 0
    eq(texts(H.Cond.ValueOptions("resourceLineMin", H.bloodSpec)), "> 87 (needs Every 30%) | > 50 (needs Every 30%) | > 12 (needs Every 30%)", "alert off: the 30% lines")
    eq(H.Cond.ValueOptions("resourceMin", H.bloodSpec), nil, "other types keep the stepper")
    local named
    for _, m in ipairs(H.Cond.TypesForSpec(H.bloodSpec)) do if m.value == "resourceLineMin" then named = m.text end end
    eq(named, "RP above (audio line)", "picker label")
    -- and it fires at 30%: band above the 87.5 line
    H.S.powerLineT = 30
    H.S.power[RP] = 95; H.Engine:Evaluate(); H.S.power[RP] = nil
    eq(H.Engine:ResourceAboveLine(87, H.Engine:CurrentState()), true, "95 RP: above 87")
end)

test("audio lines: fail closed when off, unseeded, or contradicted by Death Strike's clean flag", function()
    rlSetup(110, { T = 0 })
    step()
    eq(above(100), nil, "alert off -> unknown")
    local r = step()
    truthy(r.primary and r.primary.id ~= DS, "unknown -> no DS from this row")
    local S = H.Engine:CurrentState(); S._slot = 2; S.maelstrom = 120
    truthy(not H.Cond.Eval({ type = "resourceLineMin", v = 100 }, S, nil), "queued slot: band not live -> no")
    -- reload in combat: never readable -> band unknown until a crossing; then RP is AT a line:
    -- take the line nearest the estimate (that the afford flag allows)
    rlSetup(nil)
    step(); step()
    eq(above(100), nil, "no seed -> unknown")
    H.Engine.P.maelstrom = 70
    H.crossLine(); step()
    local lo, hi = band(); eq(lo .. "-" .. hi, "76-100", "up crossing nearest 70 = the 75 line")
    truthy(H.Engine.P.rl.inferred, "marked inferred")
    rlSetup(nil, { dsBroke = true })
    step(); step()
    H.Engine.P.maelstrom = 45              -- nearest line 50, but can't afford 35 -> must be the 25 line
    H.crossLine(); step()
    lo, hi = band(); eq(lo .. "-" .. hi, "26-50", "flag rules out the 50 line")
    -- band says 101+ but the game says Death Strike is unaffordable -> the band is wrong
    rlSetup(110)
    step()
    H.S.insufficientPower[DS] = true
    step()
    eq(above(100), true, "fresh flag flip: not trusted yet")
    step()
    eq(above(100), nil, "contradiction -> band dropped")
    eq(H.Engine.P.rl.conflicts, 1, "conflict counted")
end)

test("audio lines: queued slots read the look-ahead estimate while the band is live", function()
    rlSetup(90)
    step()
    local S = H.Engine:CurrentState(); S._slot = 2
    S.maelstrom = 105
    truthy(H.Cond.Eval({ type = "resourceLineMin", v = 100 }, S, nil), "queued: estimate 105 > 100")
    S.maelstrom = 95
    truthy(not H.Cond.Eval({ type = "resourceLineMin", v = 100 }, S, nil), "queued: estimate 95")
end)

test("energize ticks: lone ticks add Runic Attenuation, ticks at a generator cast are its own", function()
    rlSetup(nil, { T = nil })
    H.S.powerLineT = nil
    H.S.insufficientPower[DS] = true
    H.Engine.P.maelstrom = 10
    H.fire("COMBAT_TEXT_UPDATE", "ENERGIZE")
    step()
    eq(H.Engine.P.maelstrom, 13, "lone tick: +3")
    H.fire("COMBAT_TEXT_UPDATE", "HEAL")
    step()
    eq(H.Engine.P.maelstrom, 13, "other combat text ignored")
    H.fire("UNIT_SPELLCAST_SUCCEEDED", "player", nil, HS)    -- +15 +2 (Heartbreaker, 1 target)
    H.fire("COMBAT_TEXT_UPDATE", "ENERGIZE")
    H.fire("COMBAT_TEXT_UPDATE", "ENERGIZE")
    step()
    eq(H.Engine.P.maelstrom, 30, "Heart Strike's own ticks add nothing extra")
    eq(H.Engine.P.etLone, 1, "one lone tick"); eq(H.Engine.P.etOwned, 2, "two owned")
    -- out of combat: readable -> ticks ignored
    H.S.power[RP] = 50
    H.fire("COMBAT_TEXT_UPDATE", "ENERGIZE")
    step()
    eq(H.Engine.P.maelstrom, 50, "readable: synced, tick ignored")
end)

test("'Blizzard suggests' (assistSuggests): primary only, fails closed when unreadable", function()
    blood()
    H.S.insufficientPower[DS] = false; H.S.runesCd = 2
    H.db.customPriorities.DEATHKNIGHT_BLOOD = { variants = { sanlayn = { st = {
        { spell = "DeathStrike", cond = { type = "preset:dsBlizzard" } },
        { spell = "BloodBoil" },
    } } } }
    H.rebind(); H.Engine.openerActive = false
    H.S.ready[BB] = true; H.S.usable[BB] = true
    H.db.numQueue = 3
    H.S.assist = nil
    truthy(primary() ~= DS, "unreadable -> no Death Strike")
    H.S.assist = HS
    truthy(primary() ~= DS, "Blizzard suggests something else -> no")
    H.S.assist = DS
    local r = H.Engine:Evaluate()
    eq(r.primary and r.primary.id, DS, "Blizzard suggests Death Strike -> Death Strike")
    for _, e in ipairs(r.queue) do truthy(e.id ~= DS, "not repeated in later slots") end
end)

-- Bone Shield count from max health (Foul Bulwark: +1% max health per charge).
local BS, OSS, FB = 195181, 219788, 206974
local BASE = 196600
local function hsSetup()
    blood()
    H.S.talents[FB] = true
    H.S.tracked[BS] = true; H.S.auras[BS] = false   -- start with no Bone Shield: anchors 0
    H.S.tracked[OSS] = true; H.S.auras[OSS] = false
    H.S.maxHealth = BASE
    H.Engine:Evaluate()
    H.S.auras[BS] = true
end
local function setMax(m) H.S.maxHealth = m; H.fire("UNIT_MAXHEALTH", "player") end
local function hs() return H.Engine:HealthStacks(BS) end
-- climb/fall one charge at a time (mult = any foreign multiplier currently up)
local function walk(from, to, mult)
    mult = mult or 1
    local d = (to > from) and 1 or -1
    for n = from + d, to, d do setMax(BASE * (1 + n / 100) * mult) end
end

test("healthStacks: follows Bone Shield charges through max health (your in-game numbers)", function()
    hsSetup()
    eq(hs(), 0, "anchored at 0 while Bone Shield was cleanly gone")
    setMax(198566); eq(hs(), 1, "198,566 = 1 charge")
    setMax(200532); eq(hs(), 2, "200,532 = 2")
    H.fire("UNIT_SPELLCAST_SUCCEEDED", "player", nil, MR)
    setMax(206430); eq(hs(), 5, "+3 (Marrowrend) = 5")
    H.fire("UNIT_SPELLCAST_SUCCEEDED", "player", nil, MR)
    setMax(212328); eq(hs(), 8, "+3 = 8")
    setMax(216260); eq(hs(), 10, "216,260 = 10")
    setMax(214294); eq(hs(), 9, "214,294 = 9 (a charge consumed)")
    walk(9, 4); H.S.now = H.S.now + 5
    H.fire("UNIT_SPELLCAST_SUCCEEDED", "player", nil, DRW)
    setMax(BASE * 1.09); eq(hs(), 9, "+5 in one change (Dancing Rune Weapon cast)")
    walk(9, 3); H.S.now = H.S.now + 5
    H.fire("UNIT_SPELLCAST_SUCCEEDED", "player", nil, MR)
    setMax(BASE * 1.09); eq(hs(), 3, "+6 off one Marrowrend with no rune weapon out: not Bone Shield")
end)

test("healthStacks: Vampiric Blood (+30%, multiplicative) and Rallying Cry don't move the count", function()
    hsSetup(); walk(0, 7)
    eq(hs(), 7)
    setMax(BASE * 1.07 * 1.30); eq(hs(), 7, "VB absorbed")
    setMax(BASE * 1.08 * 1.30); eq(hs(), 8, "a charge gained under VB still counts")
    setMax(BASE * 1.08 * 1.30 * 1.15); eq(hs(), 8, "Rallying Cry absorbed")
    setMax(BASE * 1.07 * 1.30 * 1.15); eq(hs(), 7, "a charge lost under VB + Rallying Cry")
    setMax(BASE * 1.07); eq(hs(), 7, "both drop off together: absorbed")
end)

test("healthStacks: additive Vampiric Blood also works", function()
    hsSetup(); walk(0, 6)
    setMax(BASE * 1.36); eq(hs(), 6, "+30% of base absorbed")
    setMax(BASE * 1.35); eq(hs(), 5, "one charge lost (smaller step than expected, inside tolerance)")
    setMax(BASE * 1.33); eq(hs(), 3, "two lost")
end)

test("healthStacks: Ossuary dropping re-anchors to 4; not talented -> unknown", function()
    hsSetup(); walk(0, 6)
    H.S.auras[OSS] = true; H.Engine:Evaluate()
    H.S.auras[OSS] = false; H.Engine:Evaluate()
    eq(hs(), 4, "Ossuary fell off -> exactly 4")
    H.S.talents[FB] = false; H.Engine:Evaluate()
    eq(hs(), nil, "no Foul Bulwark -> no count")
end)

test("healthStacks: Bone Shield stack conditions read the count and fail closed when unknown", function()
    blood()
    H.S.tracked[BS] = true; H.S.auras[BS] = true; H.S.talents[FB] = true
    H.S.maxHealth = 200000; H.S.stacks[BS] = 1      -- the bogus "x1 assumed" live read
    H.Engine:Evaluate()
    local le6 = { type = "stacksMax", spell = BS, v = 6 }
    truthy(not H.Cond.Eval(le6, H.Engine:CurrentState(), nil), "unanchored: 'Bone Shield <= 6' fails closed")
    hsSetup(); walk(0, 5)
    truthy(H.Cond.Eval(le6, H.Engine:CurrentState(), nil), "5 charges -> <= 6 passes")
    walk(5, 8)
    truthy(not H.Cond.Eval(le6, H.Engine:CurrentState(), nil), "8 charges -> fails")
end)

test("Bone Shield consumption: charges lost in 5s = melee pressure", function()
    hsSetup(); walk(0, 10)
    local S = function() return H.Engine:CurrentState() end
    local heavy = { type = "preset:meleeHeavy" }
    eq(H.Engine:HealthStacksLost(BS), 0, "nothing consumed yet")
    for n = 9, 6, -1 do H.S.now = H.S.now + 1; setMax(BASE * (1 + n / 100)) end
    eq(H.Engine:HealthStacksLost(BS), 4, "4 hits in 4s")
    truthy(H.Cond.Eval(heavy, S(), nil), "heavy melee fires")
    H.S.now = H.S.now + 4.5
    eq(H.Engine:HealthStacksLost(BS), 1, "older hits age out of the 5s window")
    truthy(not H.Cond.Eval(heavy, S(), nil), "pressure gone")
    truthy(H.Cond.Eval({ type = "preset:meleeLight" }, S(), nil), "light melee")
    setMax(BASE * 1.09); eq(H.Engine:HealthStacksLost(BS), 1, "gains aren't losses")
end)

test("Bone Shield consumption: timing out isn't counted as hits; unknown fails closed", function()
    hsSetup(); walk(0, 4)
    H.S.now = H.S.now + 1
    setMax(BASE)                                   -- 4 charges gone at once = the shield expired
    eq(H.Engine:HealthStacksLost(BS), 0, "expiry is not melee")
    blood(); H.S.talents[FB] = true; H.S.tracked[BS] = true; H.S.auras[BS] = true
    H.S.maxHealth = 200000; H.Engine:Evaluate()
    eq(H.Engine:HealthStacksLost(BS), nil, "unanchored -> unknown")
    truthy(not H.Cond.Eval({ type = "hsLostMax", spell = BS, v = 1 }, H.Engine:CurrentState(), nil),
        "'lost <= 1' fails closed while unknown")
end)

test("Bone Shield gains: big jumps need a gain cast or a rune weapon out", function()
    local DRWB = 81256
    hsSetup(); walk(0, 2)
    H.S.tracked[DRWB] = true; H.S.auras[DRWB] = false; H.Engine:Evaluate()
    H.S.now = H.S.now + 5
    setMax(BASE * 1.05); eq(hs(), 2, "+3 with no cast: a stamina proc, not charges")
    H.fire("UNIT_SPELLCAST_SUCCEEDED", "player", nil, MR)
    eq(hs(), 5, "...but Marrowrend landing a frame later claims it (+3)")
    H.S.now = H.S.now + 5
    H.fire("UNIT_SPELLCAST_SUCCEEDED", "player", nil, DC)
    setMax(BASE * 1.07); eq(hs(), 7, "Death's Caress +2")
end)

test("Bone Shield gains: rune weapons (cast or Dance of Midnight proc, several at once)", function()
    local DRWB = 81256
    hsSetup(); walk(0, 1)
    H.S.tracked[DRWB] = true; H.S.auras[DRWB] = false; H.Engine:Evaluate()
    H.S.now = H.S.now + 5
    setMax(BASE * 1.06)                               -- proc'd weapon: +5, no cast, buff not seen yet
    eq(hs(), 1, "held")
    H.S.auras[DRWB] = true; H.Engine:Evaluate()       -- the buff appears on the next tick
    eq(hs(), 6, "the weapon appearing claims the +5")
    H.S.now = H.S.now + 3
    setMax(BASE * 1.12); eq(hs(), 12, "Marrowrend copied by a second weapon: +6 counts while they're out (cap 12)")
    H.S.now = H.S.now + 3
    H.S.auras[DRWB] = false; H.Engine:Evaluate()
    H.S.now = H.S.now + 3
    setMax(BASE * 1.08); eq(hs(), 8, "four hits landing together still count")
end)

test("REGRESSION (in-game aurawatch log 2026-11-29): DRW +5, Marrowrend in DRW +6, hits, Vampiric Blood x1.30", function()
    local DRWB = 81256
    hsSetup()
    H.S.tracked[DRWB] = true; H.S.auras[DRWB] = false; H.Engine:Evaluate()
    local function mh(v) setMax(v); setMax(v) end         -- every change also fires a +0 duplicate
    H.fire("UNIT_SPELLCAST_SUCCEEDED", "player", nil, DRW)
    H.S.auras[DRWB] = true
    for _, v in ipairs({ 198566, 200532, 202498, 204464, 206430 }) do mh(v) end
    eq(hs(), 5, "@8.09 Dancing Rune Weapon +5 (five +1966 events)")
    H.S.now = H.S.now + 1.4
    H.fire("UNIT_SPELLCAST_SUCCEEDED", "player", nil, MR)
    for _, v in ipairs({ 210362, 214294, 218226 }) do mh(v) end
    eq(hs(), 11, "@9.47 Marrowrend inside DRW +6 (three +3932 events)")
    H.S.now = H.S.now + 2.9; mh(220192); eq(hs(), 12, "@12.37 +1")
    H.S.now = H.S.now + 5;   mh(218226); eq(hs(), 11, "@17.45 hit")
    H.S.now = H.S.now + 2.7; mh(216260); eq(hs(), 10, "@20.19 hit")
    eq(H.Engine:HealthStacksLost(BS), 2, "two melee hits in the last 5s")
    H.S.now = H.S.now + 1.8; mh(220192); eq(hs(), 12, "@21.98 +2")
    H.S.now = H.S.now + 2.1; mh(286250); eq(hs(), 12, "@24.05 Vampiric Blood (+30% of current max) absorbed")
    H.S.now = H.S.now + 2;   mh(286250 - 2556); eq(hs(), 11, "a hit under Vampiric Blood (step 1966 x 1.30)")
end)

test("cap inference: a generator that gains less than its yield means Bone Shield is capped", function()
    hsSetup(); walk(0, 9)
    H.S.now = H.S.now + 5
    H.fire("UNIT_SPELLCAST_SUCCEEDED", "player", nil, MR)
    setMax(BASE * 1.10)                                -- +1 then nothing: hit the cap mid-way
    H.S.now = H.S.now + 1.2; H.Engine:Evaluate()
    eq(hs(), 12, "Marrowrend gave +1 of 3 -> capped at 12")
    -- drift: the tracker believes 10 but you're really capped
    hsSetup(); walk(0, 10)
    H.S.now = H.S.now + 5
    H.fire("UNIT_SPELLCAST_SUCCEEDED", "player", nil, DC)
    H.S.now = H.S.now + 1.2; H.Engine:Evaluate()
    eq(hs(), 12, "Death's Caress, no increase -> capped (corrects drift)")
end)

test("cap inference: full yield doesn't cap; Death Grip counts too; anchors an unknown count", function()
    hsSetup(); walk(0, 4)
    H.S.now = H.S.now + 5
    H.fire("UNIT_SPELLCAST_SUCCEEDED", "player", nil, MR)
    walk(4, 7)
    H.S.now = H.S.now + 1.2; H.Engine:Evaluate()
    eq(hs(), 7, "Marrowrend +3 in full -> not capped")
    H.S.now = H.S.now + 5
    H.fire("UNIT_SPELLCAST_SUCCEEDED", "player", nil, 49576)   -- Death Grip: always +1
    setMax(BASE * 1.08)
    H.S.now = H.S.now + 1.2; H.Engine:Evaluate()
    eq(hs(), 8, "Death Grip +1 -> not capped")
    H.S.now = H.S.now + 5
    H.fire("UNIT_SPELLCAST_SUCCEEDED", "player", nil, 49576)
    H.S.now = H.S.now + 1.2; H.Engine:Evaluate()
    eq(hs(), 12, "Death Grip with no gain -> capped")
    -- unknown count (never anchored), Marrowrend with no increase at all -> 12
    blood(); H.S.talents[FB] = true; H.S.tracked[BS] = true; H.S.auras[BS] = true
    H.S.tracked[OSS] = true; H.S.auras[OSS] = true
    H.S.maxHealth = 220192; H.Engine:Evaluate()
    eq(hs(), nil, "unanchored")
    H.fire("UNIT_SPELLCAST_SUCCEEDED", "player", nil, MR)
    H.S.now = H.S.now + 1.2; H.Engine:Evaluate()
    eq(hs(), 12, "Marrowrend, no increase -> anchored at the cap")
    setMax(220192 - 1966); eq(hs(), 11, "and it tracks from there")
end)

--------------------------------------------------------------------------------
-- TIME-AWARE LOOK-AHEAD (rune-starved). The user's list (2026-11-29). Before: with no
-- runes the strip went empty (queued slots used "usable / ready RIGHT NOW", Heart Strike
-- and Death Strike were single-use) and the primary fell back to an on-cooldown DRW.
--------------------------------------------------------------------------------
local DRW_BUFF_ID, CRIMSON_ID = 81256, 81141
local starvedList = {
    { spell = "DancingRuneWeapon" },
    { spell = "BloodBoil", cond = { op="and", clauses = { {type="buffActive", spell=DRW_BUFF_ID}, {type="lastCast", spell=DRW} } } },
    { spell = "DeathsCaress", cond = { op="or", clauses = { {type="buffMissing", spell=OSS}, {type="preset:boneShieldExpiring"} } } },
    { spell = "Marrowrend", cond = { op="and", clauses = { {type="buffMissing", spell=OSS}, {type="cdNotReady", spell=DC} } } },
    { spell = "DeathAndDecay", cond = { type="preset:crimsonScourge" } },
    { spell = "DeathAndDecay", cond = { type="preset:notInDnD" } },
    { spell = "BloodBoil", cond = { op="or", clauses = { {type="preset:boilingPoint"}, {type="chargesFull", spell=BB} } } },
    { spell = "BloodBoil", cond = { op="and", clauses = { {type="chargesEq", v=1}, {type="chargeTimeMax", v=2} } } },
    { spell = "VampiricBlood" },
    { spell = "DeathStrike", cond = { type="preset:dsBlizzard" } },
    { spell = "HeartStrike", cond = { type="runesMin", v=4 } },
    { spell = "DeathStrike" },
    { spell = "VampiricStrike", off = true, cond = { op="and", clauses = { {type="preset:vampiricStrike"}, {type="buffActive", spell=OSS} } } },
    { spell = "HeartStrike", cond = { type="buffActive", spell=OSS } },
    { spell = "BloodBoil" },
}

-- ready runes + seconds until each recharging rune returns (ready + recharging = 6). Rune
-- spenders read on-cooldown + insufficient power when you can't pay, like the game.
local function starved(ready, recharge, opts)
    opts = opts or {}
    blood()
    H.S.ready[DC] = false; H.S.ready[DND] = false
    H.S.runesCd = ready; H.S.runeRecharge = recharge
    H.S.usableNoPower = {}
    if ready < 1 then H.S.ready[HS] = false; H.S.usable[HS] = false; H.S.insufficientPower[HS] = true; H.S.usableNoPower[HS] = true end
    if ready < 2 then H.S.ready[MR] = false; H.S.usable[MR] = false; H.S.insufficientPower[MR] = true; H.S.usableNoPower[MR] = true end
    local dsOk = opts.ds or false
    H.S.insufficientPower[DS] = not dsOk; H.S.usable[DS] = dsOk; H.S.usableNoPower[DS] = true
    local bb = opts.bb or 0
    H.S.chargeState[BB] = { max = 2, cur = bb, belowMax = bb < 2 }; H.S.ready[BB] = bb > 0
    H.db.customPriorities.DEATHKNIGHT_BLOOD = { variants = { sanlayn = { st = starvedList } } }
    H.rebind(); H.Engine.openerActive = false; H.Engine.P.maelstrom = opts.rp or 0
    H.Engine:Evaluate()
    if opts.bbNext then local c = H.Engine.P.charges.BloodBoil; c.cur = bb; c.rechargeEnd = H.S.now + opts.bbNext end
    H.db.numQueue = 4
    return H.Engine:Evaluate()
end
local function ids(r) local t = {}; for _, e in ipairs(r.queue or {}) do t[#t + 1] = e.id end; return t end

test("starved look-ahead: 0 runes -> 'coming up' Heart Strike, then Blood Boil's returning charge", function()
    local r = starved(0, { 1.2, 3.5, 6.0, 8.0, 9.5, 10.0 }, { bbNext = 2.0 })
    eq(r.primary and r.primary.id, HS, "not the on-cooldown DRW fallback")
    truthy(r.primary.comingUp and (r.primary.notReady or r.primary.noResource), "shown dimmed")
    local q = ids(r)
    eq(q[1], BB, "Blood Boil: its charge is back by the second slot")
    eq(q[2], HS, "Heart Strike again when the 3.5s rune returns")
end)

test("starved look-ahead: Heart Strikes build RP until Death Strike fits", function()
    local r = starved(1, { 0.8, 2.5, 5.0, 8.0, 9.5 }, { bbNext = 4.0 })
    eq(r.primary and r.primary.id, HS)
    local q = ids(r)
    eq(#q, 4, "the strip is full (was empty)")
    eq(q[1], HS); eq(q[2], HS)
    eq(q[3], DS, "3 Heart Strikes (~51 RP) -> Death Strike")
end)

test("starved look-ahead: Death Strike now doesn't repeat until RP is rebuilt", function()
    local r = starved(2, { 1.0, 3.0, 6.0, 9.0 }, { ds = true, rp = 45, bb = 1, bbNext = 5.0 })
    eq(r.primary and r.primary.id, DS)
    local q = ids(r)
    truthy(q[1] ~= DS, "45 RP -> one Death Strike, not two in a row")
    local dsAt
    for i, id in ipairs(q) do if id == DS then dsAt = i; break end end
    truthy(dsAt and dsAt >= 3, "the next Death Strike waits for Heart Strikes to rebuild RP")
end)

test("starved look-ahead: never more Heart Strikes than runes (strict rune gate)", function()
    local r = starved(1, { 7.0, 8.0, 9.0, 9.5, 10.0 }, {})   -- 1 rune, nothing back soon
    eq(r.primary and r.primary.id, HS)
    for _, id in ipairs(ids(r)) do truthy(id ~= HS and id ~= MR, "no rune left for another spender") end
end)

--------------------------------------------------------------------------------
-- "Never below 5": refill Bone Shield AT 5 (counted from max health).
--------------------------------------------------------------------------------
local refillList = {
    { spell = "DeathsCaress", cond = { op = "or", clauses = { { type = "preset:bsRefill" }, { type = "preset:boneShieldExpiring" } } } },
    { spell = "Marrowrend",   cond = { op = "and", clauses = { { type = "preset:bsRefill" }, { type = "cdNotReady", spell = DC } } } },
    { spell = "HeartStrike" },
    { spell = "BloodBoil" },
}
local function refillAt(n, opts)
    opts = opts or {}
    hsSetup()
    H.S.auras[OSS] = n >= 5
    H.db.customPriorities.DEATHKNIGHT_BLOOD = { variants = { sanlayn = { st = refillList } } }
    H.rebind(); H.Engine.openerActive = false
    H.S.talents[FB] = true; H.S.tracked[BS] = true; H.S.auras[BS] = false; H.S.maxHealth = BASE
    H.Engine:Evaluate(); H.S.auras[BS] = true
    walk(0, n)
    H.S.ready[DC] = opts.dc ~= false
    H.S.ready[BB] = true; H.S.chargeState[BB] = { max = 2, cur = 1, belowMax = true }
    H.S.runesCd = 6
    H.db.numQueue = 4
    return H.Engine:Evaluate()
end

test("refill at 5: Death's Caress at exactly 5, nothing at 6", function()
    eq(refillAt(5).primary.id, DC, "5 charges -> Death's Caress before a hit drops you to 4")
    truthy(refillAt(6).primary.id ~= DC, "6 charges -> no refill yet")
    eq(refillAt(5, { dc = false }).primary.id, MR, "5 with Death's Caress on CD -> Marrowrend")
end)

test("refill at 5: the look-ahead counts the queued refill (no double refill)", function()
    local r = refillAt(5)
    eq(r.primary.id, DC)
    for _, e in ipairs(r.queue) do truthy(e.id ~= MR and e.id ~= DC, "5 + 2 = 7: no second refill queued") end
end)

test("refill at 5: under heavy melee the queue plans the refill ahead", function()
    refillAt(6)
    -- back up to 10, then 4 hits in 4s (0.8 charges/s) -> 6
    walk(6, 10)
    for n = 9, 6, -1 do H.S.now = H.S.now + 1; setMax(BASE * (1 + n / 100)) end
    H.S.ready[DC] = false
    local r = H.Engine:Evaluate()
    truthy(r.primary.id ~= MR, "6 now: no refill yet")
    local q, at = r.queue, nil
    for i, e in ipairs(q) do if e.id == MR then at = i; break end end
    truthy(at ~= nil, "Marrowrend is planned in the queue: ~1.2 charges eaten per GCD at this rate")
end)

test("Bone Shield stack conditions go up to 12 in the editor", function()
    for _, t in ipairs(H.Cond.types) do
        if t.value == "stacksMin" or t.value == "stacksMax" or t.value == "stacksEq" then
            eq(t.max, 12, t.value .. " range")
        end
    end
end)

test("condition menu: grouped under headers, Blood hides the RP types that can't work, Death Pact pickable", function()
    local function has(list, v) for _, m in ipairs(list) do if m.value == v then return true end end return false end
    local menu = H.Cond.TypesMenu(H.bloodSpec)
    truthy(menu[1].header, "starts with a section header")
    local heads = {}
    for _, m in ipairs(menu) do if m.header then heads[#heads + 1] = m.text end end
    eq(table.concat(heads, " | "), "Buffs & debuffs | Cooldowns & charges | Resources | Health & damage taken | Enemies | Other | Blood specials", "sections")
    truthy(has(menu, "resourceLineMin"), "RP above (audio line) offered")
    truthy(has(menu, "runesMin"), "Runes offered")
    for _, v in ipairs({ "resourceMin", "resourceMax", "resourceEq", "resourceReadMin", "preset:runes2", "preset:rpHigh",
                         "energyNearCap", "moteUp" }) do
        truthy(not has(menu, v), v .. " hidden")
    end
    truthy(has(H.Cond.TypesMenu(H.bloodSpec, "resourceReadMin"), "resourceReadMin"), "a saved row's hidden type stays listed")
    truthy(has(H.Cond.TypesMenu(H.bloodSpec, "preset:rpHigh"), "preset:rpHigh"), "a saved row's hidden preset stays listed")
    -- every non-preset type the spec offers lands in exactly one place
    local n = 0
    for _, m in ipairs(menu) do if not m.header then n = n + 1 end end
    local want = 0
    for _, m in ipairs(H.Cond.TypesForSpec(H.bloodSpec)) do
        local hiddenPreset = false
        for _, p in ipairs(H.bloodSpec.condPresets) do if m.value == "preset:" .. p.key and p.hidden then hiddenPreset = true end end
        if not (H.bloodSpec.condHide[m.value] or hiddenPreset) then want = want + 1 end
    end
    eq(n, want, "no type lost or duplicated")
    -- hidden still evaluates (saved rows keep working)
    local found = false
    for _, k in ipairs(H.bloodSpec.pickable) do if k == "DeathPact" then found = true end end
    truthy(found, "Death Pact in the ability picker")
    eq(H.bloodSpec.spells.DeathPact, 48743, "Death Pact id")
end)
