-- test_discipline.lua ---------------------------------------------------------
-- Unit tests for Discipline Priest (spec 256), groupSize conditions, Radiance
-- charge tracking, Void Shield castAliases, and Strict Sequence ramps.
--------------------------------------------------------------------------------

local PRIO = _G.PRIO
local Engine = PRIO.Engine
local Cond = PRIO.Cond

local function cast(sid)
    H.fire("UNIT_SPELLCAST_SUCCEEDED", "player", nil, sid)
end

local function setupDisc(opts)
    H.reset()
    opts = opts or {}
    H.S.specID = 256
    H.S.groupSize = opts.groupSize or 1
    PRIO.db.customPriorities = {}
    PRIO.db.customSequences = {}
    PRIO.db.advanceWhileCasting = opts.advanceWhileCasting or false
    Engine:OnSpecChanged()
end

test("groupSizeMin and groupSizeMax evaluate cleanly across solo/party/raid", function()
    setupDisc({ groupSize = 1 })
    local S = Engine:CurrentState()
    eq(Cond.Eval({ type = "groupSizeMin", v = 2 }, S), false, "solo fails >= 2")
    eq(Cond.Eval({ type = "groupSizeMax", v = 5 }, S), true,  "solo passes <= 5")

    H.S.groupSize = 5
    eq(Cond.Eval({ type = "groupSizeMin", v = 5 }, S), true,  "5-man passes >= 5")
    eq(Cond.Eval({ type = "groupSizeMin", v = 6 }, S), false, "5-man fails >= 6")
    eq(Cond.Eval({ type = "groupSizeMax", v = 5 }, S), true,  "5-man passes <= 5")

    H.S.groupSize = 20
    eq(Cond.Eval({ type = "groupSizeMin", v = 6 }, S), true,  "raid passes >= 6")
    eq(Cond.Eval({ type = "groupSizeMax", v = 5 }, S), false, "raid fails <= 5")
end)

test("Power Word: Radiance chargesFull unlocks via chargeTrack", function()
    setupDisc({ groupSize = 5 })
    local S = Engine:CurrentState()
    H.S.chargeState[194509] = { max = 2, cur = 2, belowMax = false }
    eq(Cond.Eval({ type = "chargesFull", spell = 194509 }, S), true, "at max charges")

    H.S.chargeState[194509] = { max = 2, cur = nil, belowMax = true }
    eq(Cond.Eval({ type = "chargesFull", spell = 194509 }, S), false, "recharging -> not full")
end)

test("Evangelism Strict Sequence adapts to groupSize and advances on Void Shield (1253593)", function()
    setupDisc({ groupSize = 5 })
    PRIO.db.customSequences.PRIEST_DISCIPLINE = {
        evang = {
            start = { type = "lastCast", spell = 472433 },
            steps = {
                { spell = "PowerWordRadiance" },
                { spell = "PowerWordRadiance", cond = { type = "groupSizeMin", v = 6 } },
                { spell = "MindBlast" },
                { spell = "Penance" },
                { spell = "PowerWordShield" },
            },
        },
    }
    PRIO.db.customPriorities.PRIEST_DISCIPLINE = {
        st = {
            { sequence = "evang" },
            { spell = "Smite" },
        },
    }

    -- Before Evangelism: normal priority (Smite)
    eq(Engine:Evaluate().primary.id, 585, "Smite before Evangelism")

    -- Cast Evangelism in 5-man -> 1x Radiance, skips 2nd Radiance (groupSize < 6), then Mind Blast -> Penance
    cast(472433)
    local r = Engine:Evaluate()
    eq(r.primary.id, 194509, "step 1: Radiance")
    eq(r.queue[1].id, 8092,  "step 3 (skipped 2nd Radiance in 5-man): Mind Blast")
    eq(r.queue[2].id, 47540, "step 4: Penance")

    -- Step through Radiance -> Mind Blast -> Penance -> Void Shield (1253593 alias!)
    cast(194509)
    eq(Engine:Evaluate().primary.id, 8092, "advanced to Mind Blast")
    cast(8092)
    eq(Engine:Evaluate().primary.id, 47540, "advanced to Penance")
    cast(47540)
    eq(Engine:Evaluate().primary.id, 17, "advanced to PW:S / Void Shield")
    cast(1253593) -- Void Shield cast ID!
    eq(Engine:Evaluate().primary.id, 585, "Void Shield completed sequence -> back to Smite")

    -- Now in 20-man Raid: 2nd Radiance step is included!
    H.S.groupSize = 20
    cast(472433)
    local rRaid = Engine:Evaluate()
    eq(rRaid.primary.id, 194509, "raid step 1: Radiance")
    eq(rRaid.queue[1].id, 194509, "raid step 2: 2nd Radiance")
    eq(rRaid.queue[2].id, 8092,   "raid step 3: Mind Blast")
end)

test("Strict Sequence previews next step while casting and reverts on cancel", function()
    setupDisc({ groupSize = 5, advanceWhileCasting = true })
    PRIO.db.customSequences.PRIEST_DISCIPLINE = {
        evang = {
            start = { type = "lastCast", spell = 472433 },
            steps = {
                { spell = "MindBlast" },
                { spell = "Penance" },
                { spell = "PowerWordShield" },
            },
        },
    }
    PRIO.db.customPriorities.PRIEST_DISCIPLINE = {
        st = {
            { sequence = "evang" },
            { spell = "Smite" },
        },
    }

    cast(472433)
    eq(Engine:Evaluate().primary.id, 8092, "Mind Blast ready")

    -- Start casting Mind Blast -> primary previews Penance
    local origCast = _G.UnitCastingInfo
    _G.UnitCastingInfo = function() return "Mind Blast", nil, nil, 0, 1500, false, nil, false, 8092 end
    eq(Engine:Evaluate().primary.id, 47540, "mid-cast Mind Blast -> previews Penance")

    -- Cancel cast -> reverts to Mind Blast
    _G.UnitCastingInfo = origCast
    eq(Engine:Evaluate().primary.id, 8092, "cancelled cast -> reverts to Mind Blast")
end)

test("Built-in Oracle default rotation: SW:P -> PI -> Mind Blast -> Penance -> Void Shield -> Radiance (5-man full) -> SW:D -> Smite", function()
    setupDisc({ groupSize = 5 })
    H.S.tracked[589] = true
    H.S.tracked[1253591] = true
    H.S.tracked[390787] = true
    H.S.auras[589] = false
    H.S.auras[1253591] = false
    H.S.auras[390787] = false
    H.S.chargeState[194509] = { max = 2, cur = 1, belowMax = true }

    -- 1. SW:P missing -> SW:P
    eq(Engine:Evaluate().primary.id, 589, "SW:P when missing")

    -- 2. SW:P up -> Power Infusion when ready
    H.S.auras[589] = true
    H.S.pandemic[589] = false
    eq(Engine:Evaluate().primary.id, 10060, "Power Infusion when ready")

    -- 3. PI on CD -> Mind Blast
    H.S.ready[10060] = false
    eq(Engine:Evaluate().primary.id, 8092, "Mind Blast on CD")

    -- 4. Mind Blast on CD -> Penance
    H.S.ready[8092] = false
    eq(Engine:Evaluate().primary.id, 47540, "Penance on CD")

    -- 5. Penance on CD + Master the Darkness up -> PW:S (Void Shield)
    H.S.ready[47540] = false
    H.S.auras[1253591] = true
    eq(Engine:Evaluate().primary.id, 17, "Void Shield when Master the Darkness up")

    -- 6. Master the Darkness down + Radiance at max charges in 5-man -> PW: Radiance
    H.S.auras[1253591] = false
    H.S.chargeState[194509] = { max = 2, cur = 2, belowMax = false }
    eq(Engine:Evaluate().primary.id, 194509, "Radiance at max charges in 5-man")

    -- Delve (2) and Raid (20) skip the 5-man Radiance dump -> Smite filler
    H.S.groupSize = 2
    eq(Engine:Evaluate().primary.id, 585, "Delve (2) skips 5-man Radiance dump -> Smite")
    H.S.groupSize = 20
    eq(Engine:Evaluate().primary.id, 585, "Raid (20) holds Radiance charges for ramps -> Smite")

    -- Weal and Woe normal PW:S: Raid (20) casts it, M+ (5) skips it (don't clip Void Shield)
    H.S.auras[390787] = true
    H.S.chargeState[194509] = { max = 2, cur = 1, belowMax = true }
    H.S.groupSize = 20
    eq(Engine:Evaluate().primary.id, 17,  "Raid (20) weaves PW:S with Weal and Woe")
    H.S.groupSize = 5
    eq(Engine:Evaluate().primary.id, 585, "M+ (5) skips unprocced PW:S -> Smite")

    -- Execute glow -> SW: Death
    H.S.glows[32379] = true
    eq(Engine:Evaluate().primary.id, 32379, "SW:D when glowing <20%")
end)

test("Built-in Evangelism and Ultimate Penitence ramps trigger on cast", function()
    setupDisc({ groupSize = 5 })
    H.S.tracked[589] = true
    H.S.auras[589] = true
    H.S.pandemic[589] = false
    H.S.ready[10060] = false -- PI on CD -> auto-skipped in ramp

    -- Built-in Evangelism ramp (5-man = 1x Radiance -> Mind Blast -> Penance -> PW:S)
    cast(472433)
    local r = Engine:Evaluate()
    eq(r.primary.id, 194509, "built-in Evang step 1: Radiance")
    eq(r.queue[1].id, 8092,  "built-in Evang step 2 (5-man, PI on CD): Mind Blast")
    eq(r.queue[2].id, 47540, "built-in Evang step 3: Penance")

    -- With PI ready, Evangelism ramp includes PI before Mind Blast
    setupDisc({ groupSize = 5 })
    H.S.ready[10060] = true
    cast(472433)
    local rPi = Engine:Evaluate()
    eq(rPi.primary.id, 194509, "built-in Evang+PI step 1: Radiance")
    eq(rPi.queue[1].id, 10060, "built-in Evang+PI step 2: Power Infusion")
    eq(rPi.queue[2].id, 8092,  "built-in Evang+PI step 3: Mind Blast")

    -- Built-in Ultimate Penitence ramp (PW:S -> Penance -> PW:S -> Penance)
    setupDisc({ groupSize = 5 })
    cast(421453)
    local up = Engine:Evaluate()
    eq(up.primary.id, 17,    "built-in UP step 1: PW:S / Void Shield")
    eq(up.queue[1].id, 47540, "built-in UP step 2: Penance")
    eq(up.queue[2].id, 17,    "built-in UP step 3: PW:S")
end)

test("Strict Sequence tail-fills remaining queue slots from post-sequence priority", function()
    setupDisc({ groupSize = 5 })
    H.S.tracked[589] = true
    H.S.auras[589] = true
    H.S.pandemic[589] = false
    H.S.ready[10060] = false -- PI on CD
    H.S.ready[8092] = false  -- Mind Blast on CD
    H.S.ready[47540] = false -- Penance on CD
    H.S.chargeState[194509] = { max = 2, cur = 1, belowMax = true }

    -- Advance Evangelism Ramp down to its final step (PowerWordShield)
    cast(472433)
    eq(Engine:Evaluate().primary.id, 194509, "Evang starts sequence at Radiance")
    cast(194509)
    local r = Engine:Evaluate()
    eq(r.primary.id, 17, "last step of sequence: PW:S")
    -- Queue slots 2 & 3 should NOT be empty -- filled by normal priority (Smite)
    eq(r.queue[1] and r.queue[1].id, 585, "queue[1] tail-filled with post-sequence Smite")
    eq(r.queue[2] and r.queue[2].id, 585, "queue[2] tail-filled with post-sequence Smite")
end)

test("Opener tail-fills remaining queue slots and handles last-step cast-in-flight cancel", function()
    H.reset()
    local origNumQueue = PRIO.db.numQueue
    H.S.specID = 62 -- Arcane Mage (has built-in opener)
    PRIO.db.customPriorities = {}
    PRIO.db.numQueue = 2
    PRIO.db.advanceWhileCasting = true
    Engine:OnSpecChanged()
    local opener = Engine:ActiveOpener()
    truthy(opener and #opener >= 2, "Arcane has opener")

    -- Position opener on its final step
    Engine.openerActive = true
    Engine.openerIndex = #opener
    local lastSid = PRIO.specs[62].spells[opener[#opener]]
    local r = Engine:Evaluate()
    eq(r.primary.id, lastSid, "primary is final opener step")
    eq(#r.queue, 2, "both queue slots tail-filled from post-opener priority")

    -- Casting the final opener step previews post-opener slot 1 without killing openerActive
    local origCast = _G.UnitCastingInfo
    _G.UnitCastingInfo = function() return "Cast", nil, nil, 0, 1500, false, nil, false, lastSid end
    local rCast = Engine:Evaluate()
    truthy(rCast and rCast.primary, "post-opener preview while last opener step in flight")
    eq(Engine.openerActive, true, "openerActive preserved during in-flight last step")

    -- Cancelling reverts cleanly to the final opener step
    _G.UnitCastingInfo = origCast
    eq(Engine:Evaluate().primary.id, lastSid, "cancelled last opener step reverts cleanly")

    -- Clean up shared test state
    Engine.openerActive = false
    PRIO.db.numQueue = origNumQueue
end)
