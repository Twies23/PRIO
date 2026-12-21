-- test_shadow.lua -------------------------------------------------------------
-- Shadow Priest (258) tests: Archon vs. Voidweaver hero split, Misery look-ahead,
-- Thought Harvester Mind Blast charge scaling, and clippable Mind Flay advance.
--------------------------------------------------------------------------------

local VT            = 34914
local SWP           = 589
local SWM           = 335467
local TENTACLE      = 1227280
local HALO          = 120644
local VOIDTORRENT   = 263165
local VOIDFORM      = 228260
local VOIDFORM_BUFF = 194249
local PI            = 10060
local MINDBLAST     = 8092
local MINDFLAY      = 15407
local SWD           = 32379
local ENTROPIC_RIFT = 450193
local MISERY        = 238558

local function shadowSetup(opts)
    opts = opts or {}
    H.reset()
    H.S.specID = 258
    H.S.knownStrict[VOIDTORRENT] = opts.voidweaver and true or false
    H.S.known[VOIDTORRENT]       = opts.voidweaver and true or false
    H.S.known[HALO]              = not opts.voidweaver
    -- Default: DoTs tracked & up, CDs on cooldown, SW:M unaffordable unless overridden.
    H.S.tracked[VT]            = true
    H.S.tracked[SWP]           = true
    H.S.tracked[SWM]           = true
    H.S.tracked[VOIDFORM_BUFF] = true
    H.S.tracked[ENTROPIC_RIFT] = true
    H.S.auras[VT]  = opts.vt ~= false
    H.S.auras[SWP] = opts.swp ~= false
    H.S.auras[SWM] = opts.swm ~= false
    H.S.auras[VOIDFORM_BUFF] = opts.voidform or false
    H.S.auras[ENTROPIC_RIFT] = opts.rift or false
    H.S.ready[HALO]        = opts.haloReady or false
    H.S.ready[VOIDTORRENT] = opts.vtReady or false
    H.S.ready[VOIDFORM]    = opts.vfReady or false
    H.S.ready[PI]          = opts.piReady or false
    H.S.ready[TENTACLE]    = opts.tsReady or false
    H.S.ready[MINDBLAST]   = opts.mbReady or false
    H.S.ready[SWD]         = opts.swdReady or false
    H.S.insufficientPower[SWM] = not opts.swmAffordable
    if opts.mbCharges then H.S.chargeState[MINDBLAST] = opts.mbCharges end
    if opts.misery then H.S.talents[MISERY] = true end
    H.rebind()
end

test("Shadow spec registered under 258 with Archon + Voidweaver variants", function()
    local s = PRIO.specs[258]
    truthy(s, "Shadow spec should be registered")
    eq(s.className, "Priest")
    eq(s.label, "Shadow")
    truthy(s.priorityByVariant.archon.st, "archon ST list exists")
    truthy(s.priorityByVariant.voidweaver.st, "voidweaver ST list exists")
    truthy(s.priorityByVariant.voidweaver.aoe, "voidweaver AoE list exists")
end)

test("Shadow activeHero: Void Torrent known -> voidweaver, else archon", function()
    local s = PRIO.specs[258]
    shadowSetup({ voidweaver = false })
    eq(s.activeHero(), "archon")
    shadowSetup({ voidweaver = true })
    eq(s.activeHero(), "voidweaver")
end)

test("Voidweaver: Void Torrent fires on ST when DoTs are up", function()
    shadowSetup({ voidweaver = true, vtReady = true, mbReady = true })
    local r = H.Engine:Evaluate()
    eq(r.primary.id, VOIDTORRENT, "Void Torrent takes primary ahead of Mind Blast")
    eq(r.queue[1].id, MINDBLAST, "Mind Blast follows in slot 2")
end)

test("Voidweaver: Entropic Rift prioritizes Shadow Word: Madness when affordable", function()
    shadowSetup({ voidweaver = true, rift = true, swmAffordable = true, vtReady = true })
    local r = H.Engine:Evaluate()
    eq(r.primary.id, SWM, "SW:M fires ahead of Void Torrent while Entropic Rift is active")
end)

test("Misery look-ahead: VT skips SW:P in slot 2 when Misery is talented", function()
    -- Without Misery: VT missing, SW:P missing -> VT then SW:P.
    shadowSetup({ voidweaver = true, vt = false, swp = false, misery = false })
    local r1 = H.Engine:Evaluate()
    eq(r1.primary.id, VT)
    eq(r1.queue[1].id, SWP, "without Misery, SW:P queues after VT")

    -- With Misery: VT missing, SW:P missing -> VT grants SW:P in look-ahead, skips SW:P.
    shadowSetup({ voidweaver = true, vt = false, swp = false, misery = true, mbReady = true })
    local r2 = H.Engine:Evaluate()
    eq(r2.primary.id, VT)
    eq(r2.queue[1].id, MINDBLAST, "with Misery, SW:P is skipped after VT")
end)

test("Thought Harvester: Mind Blast respects 1 charge baseline vs 2 charges talented", function()
    -- Without Thought Harvester (no multi-charge info): only 1 Mind Blast in queue.
    shadowSetup({ voidweaver = true, mbReady = true })
    local r1 = H.Engine:Evaluate()
    eq(r1.primary.id, MINDBLAST)
    eq(r1.queue[1].id, MINDFLAY, "1-charge Mind Blast does not repeat in slot 2")

    -- With Thought Harvester (2 charges): Mind Blast can queue twice.
    shadowSetup({ voidweaver = true, mbReady = true, mbCharges = { max = 2, cur = 2, belowMax = false } })
    local r2 = H.Engine:Evaluate()
    eq(r2.primary.id, MINDBLAST)
    eq(r2.queue[1].id, MINDBLAST, "2-charge Mind Blast queues a second cast")
end)

test("Mind Flay advanceClippable: channeling advances slot 1 to coming-up Mind Blast (no clip flash)", function()
    shadowSetup({ voidweaver = true, mbReady = false })
    -- Mind Blast has 1.5s left on recharge.
    H.Engine.P.charges.MindBlast = { cur = 0, rechargeEnd = H.S.now + 1.5, dur = 9 }
    local origChan, origAdv = _G.UnitChannelInfo, PRIO.db.advanceWhileCasting
    PRIO.db.advanceWhileCasting = true
    _G.UnitChannelInfo = function() return "Mind Flay", nil, nil, H.S.now * 1000, (H.S.now + 3) * 1000, nil, nil, MINDFLAY end
    local r = H.Engine:Evaluate()
    _G.UnitChannelInfo, PRIO.db.advanceWhileCasting = origChan, origAdv
    eq(r.primary.id, MINDBLAST, "slot 1 advances past Mind Flay to coming-up Mind Blast")
    truthy(r.primary.notReady, "coming-up Mind Blast is flagged notReady so Display draws its CD swipe")
    falsy(r.primary.clipChannel, "do not flag clipChannel while Mind Blast is still on CD")
    falsy(r.primary.flash, "do not flash clip while Mind Blast is still on CD")
end)

test("Mind Flay advanceClippable: channeling flashes clip when Mind Blast IS ready", function()
    shadowSetup({ voidweaver = true, mbReady = true })
    local origChan, origAdv = _G.UnitChannelInfo, PRIO.db.advanceWhileCasting
    PRIO.db.advanceWhileCasting = true
    _G.UnitChannelInfo = function() return "Mind Flay", nil, nil, H.S.now * 1000, (H.S.now + 3) * 1000, nil, nil, MINDFLAY end
    local r = H.Engine:Evaluate()
    _G.UnitChannelInfo, PRIO.db.advanceWhileCasting = origChan, origAdv
    eq(r.primary.id, MINDBLAST, "slot 1 advances to ready Mind Blast")
    falsy(r.primary.notReady, "ready Mind Blast is not dimmed")
    truthy(r.primary.clipChannel, "clipChannel set so Display drops channel swipe")
    truthy(r.primary.flash, "flash set to signal clip now")
end)

test("Mind Flay advanceClippable: falls back to Mind Flay when nothing is coming up within 4s", function()
    shadowSetup({ voidweaver = true, mbReady = false })
    H.Engine.P.charges.MindBlast = { cur = 0, rechargeEnd = H.S.now + 7.0, dur = 9 }
    local origChan, origAdv = _G.UnitChannelInfo, PRIO.db.advanceWhileCasting
    PRIO.db.advanceWhileCasting = true
    _G.UnitChannelInfo = function() return "Mind Flay", nil, nil, H.S.now * 1000, (H.S.now + 3) * 1000, nil, nil, MINDFLAY end
    local r = H.Engine:Evaluate()
    _G.UnitChannelInfo, PRIO.db.advanceWhileCasting = origChan, origAdv
    eq(r.primary.id, MINDFLAY, "falls back to Mind Flay instead of blanking when nothing is within 4s")
end)

test("Opener advances while current step is casting and reverts if cast is cancelled", function()
    shadowSetup({ voidweaver = true, mbReady = true, tsReady = true, vfReady = true, piReady = true, vtReady = true })
    H.S.enemies = 1
    H.Engine.openerMode   = "st"
    H.Engine.openerActive = true
    H.Engine.openerIndex  = 1   -- MindBlast -> TentacleSlam -> ShadowWordPain ...
    H.Engine.openerStart  = H.S.now
    local origCast, origAdv = _G.UnitCastingInfo, PRIO.db.advanceWhileCasting
    PRIO.db.advanceWhileCasting = true
    local ok, err = pcall(function()
        -- Not casting yet -> shows step 1 (MindBlast) and step 2 (TentacleSlam).
        local r0 = H.Engine:Evaluate()
        eq(r0.primary.id, MINDBLAST, "before cast, opener shows step 1")
        eq(r0.queue[1].id, TENTACLE, "before cast, queue[1] shows step 2")

        -- Mid-cast on MindBlast -> advances immediately to TentacleSlam -> ShadowWordPain.
        _G.UnitCastingInfo = function() return "Mind Blast", nil, nil, H.S.now * 1000, (H.S.now + 1.5) * 1000, nil, nil, nil, MINDBLAST end
        local r1 = H.Engine:Evaluate()
        eq(r1.primary.id, TENTACLE, "while casting step 1, opener advances to step 2")
        eq(r1.queue[1].id, SWP, "while casting step 1, queue[1] advances to step 3")

        -- Cast cancelled (UnitCastingInfo -> nil) -> reverts cleanly to MindBlast.
        _G.UnitCastingInfo = origCast
        local r2 = H.Engine:Evaluate()
        eq(r2.primary.id, MINDBLAST, "after cancelling cast, opener reverts to step 1")
    end)
    _G.UnitCastingInfo, PRIO.db.advanceWhileCasting = origCast, origAdv
    H.Engine.openerActive = false
    if not ok then error(err, 0) end
end)
