-- test_arcane.lua -------------------------------------------------------------
-- Arcane Mage (62) tests: Sunfury complex rules (pre-TotM Barrage, Arcane Soul
-- spam, Prismatic Bolt override, Arcane Salvo cap, Clearcasting, and AoE).
--------------------------------------------------------------------------------

local BLAST        = 30451
local MISSILES     = 5143
local EXPLOSION    = 1449
local BARRAGE      = 44425
local ORB          = 153626
local TOTM         = 321507
local SURGE        = 365350
local SALVO        = 1242974
local CLEARCASTING = 263725
local OPMISSILES   = 1277009
local GLORIOUS     = 451073
local INTUITION    = 1223797
local PRISMATIC    = 1295942
local SOUL         = 451038
local SPELLFIRE    = 1260616
local EXPANDED     = 1243557
local FOCUSING     = 461257
local POLISHED     = 1261082
local MEMORY_ALAR  = 449619

local function arcaneSetup(opts)
    opts = opts or {}
    H.reset()
    H.S.specID  = 62
    H.S.enemies = opts.enemies or 1
    H.S.power[16]    = opts.charges ~= nil and opts.charges or 0
    H.S.powerMax[16] = 4
    H.S.tracked[SALVO]        = true
    H.S.tracked[CLEARCASTING] = true
    H.S.tracked[OPMISSILES]   = true
    H.S.tracked[GLORIOUS]     = true
    H.S.tracked[INTUITION]    = true
    H.S.tracked[PRISMATIC]    = true
    H.S.tracked[SOUL]         = true
    H.S.auras[CLEARCASTING]   = opts.cc or false
    H.S.auras[OPMISSILES]     = opts.opm or false
    H.S.auras[GLORIOUS]       = opts.glorious or false
    H.S.auras[INTUITION]      = opts.intuition or false
    H.S.auras[PRISMATIC]      = opts.prismatic or false
    H.S.auras[SOUL]           = opts.soul or false
    H.S.stacks[SALVO]         = opts.salvo or 0
    if opts.spellfire then H.S.talents[SPELLFIRE]   = true end
    if opts.expanded  then H.S.talents[EXPANDED]    = true end
    if opts.focusing  then H.S.talents[FOCUSING]    = true end
    if opts.polished  then H.S.talents[POLISHED]    = true end
    if opts.alar      then H.S.talents[MEMORY_ALAR] = true end
    if opts.barrageGlow then H.S.glows[BARRAGE]     = true end
    H.S.ready[SURGE]          = opts.surgeReady or false
    H.S.ready[TOTM]           = opts.totmReady or false
    H.S.ready[ORB]            = opts.orbReady or false
    H.rebind()
    if opts.salvo and opts.salvo > 0 then
        H.Engine.P.stacks[SALVO] = opts.salvo
        H.Engine.P.stackTouched = H.Engine.P.stackTouched or {}
        H.Engine.P.stackTouched[SALVO] = H.S.now
    end
end

test("Arcane spec registered under 62 with ST and AoE modes", function()
    local s = PRIO.specs[62]
    truthy(s, "Arcane spec should be registered")
    eq(s.className, "Mage")
    eq(s.label, "Arcane")
    eq(s.key, "MAGE_ARCANE")
    eq(#s.modes, 2)
end)

test("Pre-TotM Barrage: 4 Charges + >=8 Salvo + TotM ready -> Barrage then Touch of the Magi", function()
    arcaneSetup({ charges = 4, salvo = 8, totmReady = true })
    local r = H.Engine:Evaluate()
    eq(r.primary.id, BARRAGE, "4 Charges + >=8 Salvo + TotM ready fires Barrage first")
    eq(r.queue[1].id, TOTM, "Touch of the Magi immediately follows Barrage")

    -- Below 8 Salvo + TotM ready -> Touch of the Magi directly.
    arcaneSetup({ charges = 4, salvo = 4, totmReady = true })
    local r2 = H.Engine:Evaluate()
    eq(r2.primary.id, TOTM, "below 8 Salvo fires Touch of the Magi directly")
end)

test("Arcane Soul: queues back-to-back Arcane Barrage and flashes", function()
    arcaneSetup({ charges = 4, soul = true })
    local r = H.Engine:Evaluate()
    eq(r.primary.id, BARRAGE, "Arcane Barrage takes primary during Arcane Soul")
    truthy(r.primary.flash, "Arcane Barrage flashes during Arcane Soul")
    eq(r.queue[1].id, BARRAGE, "Arcane Barrage repeats in slot 2 during Arcane Soul")
end)

test("Prismatic Bolt proc: fires ahead of Orb and flashes (and Missiles with <12 Salvo comes first)", function()
    arcaneSetup({ charges = 0, prismatic = true, cc = false, orbReady = true })
    local r = H.Engine:Evaluate()
    eq(r.primary.id, BLAST, "Prismatic Bolt (Arcane Blast override) takes primary ahead of Orb")
    truthy(r.primary.flash, "Arcane Blast flashes when Prismatic Bolt is up")
end)

test("Wowhead ST Salvo split: Missiles at <12 Salvo, Barrage at >=12 Salvo with Clearcasting", function()
    arcaneSetup({ charges = 4, salvo = 10, cc = true })
    local r1 = H.Engine:Evaluate()
    eq(r1.primary.id, MISSILES, "Clearcasting + <12 Salvo fires Arcane Missiles")

    arcaneSetup({ charges = 4, salvo = 12, cc = true })
    local r2 = H.Engine:Evaluate()
    eq(r2.primary.id, BARRAGE, "4 Charges + Clearcasting + >=12 Salvo fires Arcane Barrage")
end)

test("Arcane Salvo cap (25): Barrage fires at max Salvo even without Clearcasting", function()
    arcaneSetup({ charges = 4, salvo = 25, spellfire = true, cc = false })
    local r = H.Engine:Evaluate()
    eq(r.primary.id, BARRAGE, "max Salvo (25) dumps Barrage")
end)

test("Sunfury Barrage: Intuition triggers max-Salvo Barrage at 4 Charges", function()
    arcaneSetup({ charges = 4, intuition = true })
    local r2 = H.Engine:Evaluate()
    eq(r2.primary.id, BARRAGE, "Intuition triggers Barrage at 4 Charges")
    truthy(r2.primary.flash, "Barrage flashes on Intuition")
end)

test("OOM fallback: Arcane Barrage fires when Arcane Blast is unusable", function()
    arcaneSetup({ charges = 4, salvo = 0 })
    H.S.usable[BLAST] = false
    local r = H.Engine:Evaluate()
    eq(r.primary.id, BARRAGE, "OOM Arcane Blast falls through to Arcane Barrage")
end)

test("Clearcasting Missiles -> Arcane Orb (<=2 Charges) -> Arcane Blast filler", function()
    arcaneSetup({ charges = 1, cc = true, orbReady = true })
    local r = H.Engine:Evaluate()
    eq(r.primary.id, MISSILES, "Clearcasting fires Arcane Missiles")
    truthy(r.primary.flash, "Arcane Missiles flashes on Clearcasting")
    eq(r.queue[1].id, ORB, "Arcane Orb follows at 1 Charge (Clearcasting consumed in look-ahead)")
    eq(r.queue[2].id, BLAST, "Arcane Blast fills after Orb")
end)

test("AoE (3+ targets): prioritizes Arcane Orb then Arcane Explosion when building Charges", function()
    arcaneSetup({ enemies = 4, charges = 0, orbReady = true })
    local r1 = H.Engine:Evaluate()
    eq(r1.primary.id, ORB, "AoE opens with Arcane Orb when <4 Charges")

    arcaneSetup({ enemies = 4, charges = 1, orbReady = false })
    local r2 = H.Engine:Evaluate()
    eq(r2.primary.id, EXPLOSION, "AoE uses Arcane Explosion to build Charges when Orb is on CD")
end)

test("Arcane Salvo tracker: Overpowered Missiles queues max-Salvo Barrage in slot 2", function()
    arcaneSetup({ charges = 4, opm = true, cc = true, salvo = 0 })
    local r = H.Engine:Evaluate()
    eq(r.primary.id, MISSILES, "Overpowered Missiles takes slot 1")
    eq(r.queue[1].id, BARRAGE, "Overpowered Missiles projects max Salvo -> Barrage queues in slot 2")
end)

test("Arcane Salvo tracker: Barrage glow snaps predicted Salvo to cap (20 / 25)", function()
    arcaneSetup({ charges = 4, salvo = 0, barrageGlow = true, cc = false })
    local r = H.Engine:Evaluate()
    eq(r.primary.id, BARRAGE, "Barrage glow fires Barrage")
    eq(H.Engine.P.stacks[SALVO], 20, "without Spellfire Salvo, glow snaps predicted Salvo to 20")

    arcaneSetup({ charges = 4, salvo = 0, barrageGlow = true, spellfire = true, cc = false })
    H.Engine:Evaluate()
    eq(H.Engine.P.stacks[SALVO], 25, "with Spellfire Salvo, glow snaps predicted Salvo to 25")
end)

test("Arcane Salvo tracker: Expanded Mind, Focusing Crystal & Polished Focus yields", function()
    arcaneSetup({ charges = 4, expanded = true, focusing = true, polished = true, spellfire = true })
    H.fire("UNIT_SPELLCAST_SUCCEEDED", "player", nil, BLAST)    -- +2
    eq(H.Engine.P.stacks[SALVO], 2, "Expanded Mind Blast adds 2 Salvo")
    H.fire("UNIT_SPELLCAST_SUCCEEDED", "player", nil, ORB)      -- +1 -> 3
    eq(H.Engine.P.stacks[SALVO], 3, "Expanded Mind Orb adds 1 Salvo")
    H.fire("UNIT_SPELLCAST_SUCCEEDED", "player", nil, MISSILES) -- +7 -> 10
    eq(H.Engine.P.stacks[SALVO], 10, "Focusing Crystal Missiles adds 7 Salvo")
    H.Engine.P.stacks[SALVO] = 22
    H.fire("UNIT_SPELLCAST_SUCCEEDED", "player", nil, BARRAGE)  -- Polished Focus >=20 -> 3
    eq(H.Engine.P.stacks[SALVO], 3, "Polished Focus refunds 3 Salvo on Barrage at >=20")
end)

test("Arcane Soul prediction: queues Arcane Barrage right before Arcane Phoenix expires (15s after Surge)", function()
    arcaneSetup({ charges = 4, alar = true })
    H.fire("UNIT_SPELLCAST_SUCCEEDED", "player", nil, SURGE)   -- schedules Arcane Soul at [now+15, now+19)
    -- 14s into Arcane Surge (1s before Phoenix expires): slot 1 = Blast, slot 2 (+1.5s = 15.5s) = Barrage!
    H.S.now = H.S.now + 14.0
    local r = H.Engine:Evaluate()
    eq(r.primary.id, BLAST, "before Phoenix expires, slot 1 is still Arcane Blast")
    eq(r.queue[1].id, BARRAGE, "slot 2 crosses 15s -> predicts Arcane Soul and queues Arcane Barrage")
    eq(r.queue[2].id, BARRAGE, "slot 3 stays inside Arcane Soul -> queues second Arcane Barrage")

    -- 18s into Surge (1s left on Arcane Soul, live buff active): slot 1 = Barrage, slot 2 (+1.5s = 19.5s) exits Soul!
    H.S.now = H.S.now + 4.0
    H.S.auras[SOUL] = true
    local r2 = H.Engine:Evaluate()
    eq(r2.primary.id, BARRAGE, "during last second of Arcane Soul, slot 1 is still Barrage")
    eq(r2.queue[1].id, BLAST, "slot 2 crosses 19s -> knows Arcane Soul ended and stops spamming Barrage")
end)

test("Stale CooldownRemaining does not promote on-CD Touch of the Magi into slot 2", function()
    arcaneSetup({ charges = 2, totmReady = false })
    -- Simulate stale/expired cast-seeded timer while IsReady is still false.
    H.Engine.P.cdExpire[TOTM] = H.S.now - 1.0
    eq(H.Engine:CooldownRemaining(TOTM), nil, "stale cdExpire while not ready returns nil, not 0")
    local r = H.Engine:Evaluate()
    eq(r.primary.id, BLAST, "slot 1 is Arcane Blast")
    eq(r.queue[1].id, BLAST, "slot 2 does NOT falsely promote still-on-CD Touch of the Magi")
end)

test("Overpowered Missiles latch: Salvo still snaps to cap if OPM buff drops before cast event", function()
    arcaneSetup({ charges = 4, opm = true, cc = true, salvo = 0 })
    H.Engine:Evaluate()                           -- latches P.opmSeen while 1277009 is active
    H.S.auras[OPMISSILES] = false                 -- buff consumed before UNIT_SPELLCAST_SUCCEEDED
    H.S.now = H.S.now + 0.3
    H.fire("UNIT_SPELLCAST_SUCCEEDED", "player", nil, MISSILES)
    eq(H.Engine.P.stacks[SALVO], 20, "Overpowered Missiles latch snaps Salvo to cap (20)")
end)

test("TotM sync: holds Touch of the Magi when Arcane Surge has <15s CD left, fires when synced", function()
    -- Surge has 8s left on CD -> hold Touch of the Magi so they re-sync.
    arcaneSetup({ charges = 4, salvo = 10, totmReady = true, surgeReady = false })
    H.Engine.P.cdExpire[SURGE] = H.S.now + 8.0
    local r1 = H.Engine:Evaluate()
    eq(r1.primary.id, BLAST, "holds TotM (and pre-TotM Barrage) when Arcane Surge is <15s away")

    -- Surge has 40s left on CD (mini-burn) -> fires pre-TotM Barrage then TotM.
    H.Engine.P.cdExpire[SURGE] = H.S.now + 40.0
    local r2 = H.Engine:Evaluate()
    eq(r2.primary.id, BARRAGE, "mini-burn (>=15s Surge CD) fires pre-TotM Barrage")
    eq(r2.queue[1].id, TOTM, "mini-burn queues Touch of the Magi")

    -- Surge buff active (full burn) -> fires immediately even if Surge CD is 0/short.
    H.S.tracked[365362] = true
    H.S.auras[365362]   = true
    H.Engine.P.cdExpire[SURGE] = H.S.now + 5.0
    local r3 = H.Engine:Evaluate()
    eq(r3.primary.id, BARRAGE, "full-burn (Surge active) fires pre-TotM Barrage")
    eq(r3.queue[1].id, TOTM, "full-burn queues Touch of the Magi")
end)

test("1-charge GetSpellCharges (Touch of the Magi 0/1 secret in combat) never leaks into slot 2 while on CD", function()
    arcaneSetup({ charges = 4, salvo = 20, totmReady = false, surgeReady = false })
    -- Reproduce exact live 12.1 combat read: chg=<SECRET>/1, ready=false, rem=23s.
    H.S.chargeState[TOTM] = { max = 1, cur = nil, belowMax = true }
    H.Engine.P.cdExpire[TOTM]  = H.S.now + 23.0
    H.Engine.P.cdExpire[SURGE] = H.S.now + 40.0
    local r = H.Engine:Evaluate()
    eq(r.primary.id, BARRAGE, "slot 1 is max-Salvo Barrage")
    truthy(r.queue[1].id ~= TOTM, "slot 2 must NOT recommend Touch of the Magi with 23s left on CD")
end)
