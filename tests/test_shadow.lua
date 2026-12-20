-- test_shadow.lua --------------------------------------------------------------
-- Shadow Priest (258), Archon 12.1: DoT upkeep, affordGate on Shadow Word:
-- Madness, Voidform -> Void Volley override, Mind Flay -> Mind Flay: Insanity
-- override/proc, SW:D execute glow, and ST vs AoE Tentacle Slam charge holding.
--------------------------------------------------------------------------------

local VT            = 34914
local SWP           = 589
local SWM           = 335467
local TENTACLE      = 1227280
local HALO          = 120644
local VOIDFORM      = 228260
local VOIDFORM_BUFF = 194249
local VOIDVOLLEY    = 1242173
local PI            = 10060
local MINDBLAST     = 8092
local MINDFLAY      = 15407
local MFI           = 391403
local MFI_BUFF      = 391401
local SWD           = 32379

local shadow = H.shadowSpec

local function setupShadow(opts)
    opts = opts or {}
    H.reset()
    H.S.specID = 258
    H.S.inCombat = true
    H.S.enemies = opts.enemies or 1
    -- All tracked auras present in CDM by default.
    for _, id in ipairs({ VT, SWP, SWM, VOIDFORM_BUFF, MFI_BUFF }) do
        H.S.tracked[id] = true
    end
    -- Baseline: DoTs up, CDs on cooldown, unaffordable SW:M, 0 MB/TS charges unless set.
    H.S.auras[VT]  = (opts.vt ~= false)
    H.S.auras[SWP] = (opts.swp ~= false)
    H.S.auras[SWM] = (opts.swm ~= false)
    H.S.auras[VOIDFORM_BUFF] = (opts.vf == true)
    H.S.auras[MFI_BUFF]      = (opts.mfi == true)
    H.S.ready[HALO]     = (opts.halo == true)
    H.S.ready[VOIDFORM] = (opts.vfReady == true)
    H.S.ready[PI]       = (opts.pi == true)
    H.S.ready[MINDBLAST] = (opts.mb == true)
    H.S.ready[TENTACLE]  = (opts.ts == true)
    H.S.ready[SWD]       = (opts.swd ~= false)
    H.S.ready[VOIDVOLLEY] = (opts.vvReady ~= false)
    H.S.insufficientPower[SWM] = (opts.canSwm ~= true)
    if opts.tsMax then
        H.S.ready[TENTACLE] = true
        H.S.chargeState[TENTACLE] = { max = 2, cur = 2, belowMax = false }
    elseif opts.ts then
        H.S.chargeState[TENTACLE] = { max = 2, cur = 1, belowMax = true }
    end
    if opts.mb then
        H.S.chargeState[MINDBLAST] = { max = 2, cur = 1, belowMax = true }
    end
    H.S.overrides = {}
    if opts.vvOverride then
        H.S.overrides[VOIDFORM] = VOIDVOLLEY
    end
    if opts.mfiOverride then
        H.S.overrides[MINDFLAY] = MFI
    end
    if opts.swdGlow then
        H.S.glows[SWD] = true
    end
    H.rebind()
    H.Engine.openerActive = false
    return H.Engine:Evaluate()
end

test("shadow: every condition in shipped lists is valid in the editor", function()
    H.reset(); H.S.specID = 258; H.rebind()
    local bad = {}
    local function walk(c, where)
        if type(c) ~= "table" then return end
        if c.clauses then for _, x in ipairs(c.clauses) do walk(x, where) end return end
        if c.type and not H.Cond.TypeMeta(c.type) then bad[#bad + 1] = where .. ": " .. c.type end
    end
    for mode, list in pairs(shadow.priority) do
        for i, e in ipairs(list) do walk(e.cond, mode .. " #" .. i) end
    end
    eq(#bad, 0, table.concat(bad, ", "))
end)

test("shadow: VT missing prefers Tentacle Slam, falls back to hardcast VT", function()
    local r1 = setupShadow({ vt = false, ts = true })
    eq(r1.primary.id, TENTACLE, "Tentacle Slam applies VT first")
    local r2 = setupShadow({ vt = false, ts = false })
    eq(r2.primary.id, VT, "hardcast VT when Tentacle Slam is on CD")
end)

test("shadow: SW:P missing triggers Shadow Word: Pain", function()
    local r = setupShadow({ swp = false })
    eq(r.primary.id, SWP)
end)

test("shadow: major CDs fire Halo -> Voidform -> Power Infusion", function()
    local r = setupShadow({ halo = true, vfReady = true, pi = true })
    eq(r.primary.id, HALO)
    eq(r.queue[1].id, VOIDFORM)
    eq(r.queue[2].id, PI)
end)

test("shadow: Voidform does not fire while Voidform buff is active", function()
    local r = setupShadow({ vf = true, vfReady = true, mb = true })
    eq(r.primary.id, MINDBLAST, "Voidform skipped while active")
end)

test("shadow: affordGate withholds SW:M when insufficientPower, recommends when affordable", function()
    -- SW:M refreshable (#7) sits above Mind Blast (#8).
    local r1 = setupShadow({ swm = false, canSwm = false, mb = true })
    eq(r1.primary.id, MINDBLAST, "unaffordable SW:M skipped")
    local r2 = setupShadow({ swm = false, canSwm = true, mb = true })
    eq(r2.primary.id, SWM, "affordable refreshable SW:M takes priority over Mind Blast")
    -- With SW:M up and not in Voidform, Mind Blast (#8) leads unconditional SW:M (#11).
    local r3 = setupShadow({ swm = true, canSwm = true, mb = true })
    eq(r3.primary.id, MINDBLAST, "Mind Blast beats unconditional SW:M dump")
    eq(r3.queue[1].id, SWM, "unconditional SW:M follows in slot 2")
end)

test("shadow: Mind Flay: Insanity fires only when proc AND SW:M are active", function()
    local r1 = setupShadow({ mfi = true, swm = true })
    eq(r1.primary.id, MFI, "MF:I fires with proc + SW:M")
    local r2 = setupShadow({ mfi = true, swm = false })
    eq(r2.primary.id, MINDFLAY, "MF:I skipped without SW:M")
    local r3 = setupShadow({ mfiOverride = true, swm = true })
    eq(r3.primary.id, MFI, "MF:I fires via override alone")
end)

test("shadow: Shadow Word: Death fires only on execute glow (<20%)", function()
    local r1 = setupShadow({ swdGlow = true })
    eq(r1.primary.id, SWD, "SW:D fires on execute glow")
    local r2 = setupShadow({ swdGlow = false })
    eq(r2.primary.id, MINDFLAY, "SW:D skipped without glow")
end)

test("shadow: Void Volley fires when Voidform overrides to Void Volley", function()
    local r1 = setupShadow({ vf = true, vvOverride = true })
    eq(r1.primary.id, VOIDVOLLEY, "Void Volley fires when override active")
    local r2 = setupShadow({ vf = true, vvOverride = false })
    eq(r2.primary.id, MINDFLAY, "Void Volley skipped without override")
end)

test("shadow: ST consumes remaining Tentacle Slam charge, AoE holds 1 charge", function()
    local rSt = setupShadow({ enemies = 1, ts = true })
    eq(rSt.primary.id, TENTACLE, "ST consumes remaining Tentacle Slam charge")
    local rAoe = setupShadow({ enemies = 3, ts = true })
    eq(rAoe.primary.id, MINDFLAY, "AoE holds 1 Tentacle Slam charge when VT is up")
    local rAoeMax = setupShadow({ enemies = 3, tsMax = true })
    eq(rAoeMax.primary.id, TENTACLE, "AoE dumps Tentacle Slam at max charges")
end)

test("shadow: condHide hides raw numeric Insanity gates and exposes noPower", function()
    H.reset(); H.S.specID = 258; H.rebind()
    local types = {}
    for _, t in ipairs(H.Cond.TypesMenu(shadow)) do
        if t.value then types[t.value] = true end
    end
    falsy(types.resourceMin, "resourceMin hidden for secret Insanity")
    truthy(types.hasPower,   "hasPower offered via nopower tag")
    truthy(types.noPower,    "noPower offered via nopower tag")
end)

test("shadow: time-aware queue sees Tentacle Slam (15s) returning in slot 2", function()
    setupShadow({ ts = false, mb = false })
    -- Seed 0 charges in combat (raw cur=nil, cleanCur=0) with 1.0s left on the 15s recharge.
    H.S.ready[TENTACLE] = false
    H.S.chargeState[TENTACLE] = { max = 2, cur = nil, cleanCur = 0, belowMax = true }
    H.Engine.P.charges = H.Engine.P.charges or {}
    H.Engine.P.charges.TentacleSlam = { cur = 0, rechargeEnd = H.S.now + 1.0, dur = 15 }
    local r = H.Engine:Evaluate()
    eq(r.primary.id, MINDFLAY, "slot 1 is Mind Flay while Tentacle Slam is on CD")
    eq(r.queue[1].id, TENTACLE, "slot 2 surfaces Tentacle Slam returning in 1.0s")
end)

test("shadow: time-aware queue surfaces expiring SW:M (6s base vs 12s Distorted Reality)", function()
    -- Base (6s -> pandemic at <= 1.8s). Cast at t=1000, check at t=1003.2 (2.8s left).
    setupShadow({ swm = true, canSwm = true, mb = true })
    H.S.now = 1000
    H.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast1", SWM)
    H.S.now = 1003.2
    -- With SW:M not yet in pandemic, Mind Blast leads slot 1; in slot 2 (+1.5s -> 1.3s left <= 1.8s),
    -- SW:M refreshable (#7) triggers!
    local rBase = H.Engine:Evaluate()
    eq(rBase.primary.id, MINDBLAST, "Mind Blast leads before SW:M enters pandemic")
    eq(rBase.queue[1].id, SWM, "slot 2 surfaces SW:M entering pandemic")

    -- With Distorted Reality (409044): 12s duration -> pandemic at <= 3.6s.
    setupShadow({ swm = true, canSwm = true, mb = false, mfi = true })
    H.S.talents[409044] = true
    H.S.now = 1000
    H.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast2", SWM)
    H.S.now = 1003.2   -- 8.8s left (7.3s in slot 2 > 3.6s): MF:I (#10) should still beat SW:M (#11)
    local rDrEarly = H.Engine:Evaluate()
    eq(rDrEarly.primary.id, MFI, "MF:I leads when Distorted Reality SW:M has 8.8s left")
    H.S.now = 1007.5   -- 4.5s left (3.0s in slot 2 <= 3.6s pandemic!): SW:M (#7) surfaces in slot 2
    local rDrLate = H.Engine:Evaluate()
    eq(rDrLate.primary.id, MFI, "MF:I still leads slot 1 at 4.5s left")
    eq(rDrLate.queue[1].id, SWM, "slot 2 surfaces Distorted Reality SW:M hitting 3.6s pandemic")
end)

test("shadow: clippableChannels flags slot 1 on Mind Flay channel, not Mind Flay: Insanity", function()
    local origChan = UnitChannelInfo
    setupShadow({ mb = true })
    H.db.advanceWhileCasting = true
    UnitChannelInfo = function() return "Mind Flay", nil, nil, nil, nil, nil, nil, MINDFLAY end
    local rClip = H.Engine:Evaluate()
    eq(rClip.primary.id, MINDBLAST, "Mind Blast takes slot 1 mid-Mind Flay")
    truthy(rClip.primary.clipChannel, "clipChannel set to drop channel swipe")
    truthy(rClip.primary.flash, "primary flashes to signal clip")

    UnitChannelInfo = function() return "Mind Flay: Insanity", nil, nil, nil, nil, nil, nil, MFI end
    local rNoClip = H.Engine:Evaluate()
    eq(rNoClip.primary.id, MINDBLAST)
    falsy(rNoClip.primary.clipChannel, "Mind Flay: Insanity is NOT clipped")
    UnitChannelInfo = origChan
end)

test("shadow: time-aware queue sees Shadow Word: Death (10s CD) returning in slot 2", function()
    setupShadow({ swdGlow = true, mb = false, ts = false })
    H.S.now = 1000
    H.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "swd1", SWD)
    H.S.ready[SWD] = false
    H.S.now = 1009.0   -- 1.0s left on 10s CD -> returns by slot 2 (+1.5s)
    local r = H.Engine:Evaluate()
    eq(r.primary.id, MINDFLAY, "slot 1 is Mind Flay while SW:D is on CD")
    eq(r.queue[1].id, SWD, "slot 2 surfaces Shadow Word: Death returning in 1.0s")
end)
