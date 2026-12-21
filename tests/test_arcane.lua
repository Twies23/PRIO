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

local function arcaneSetup(opts)
    opts = opts or {}
    H.reset()
    H.S.specID  = 62
    H.S.enemies = opts.enemies or 1
    H.S.power[16] = opts.charges ~= nil and opts.charges or 0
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
    H.S.ready[SURGE]          = opts.surgeReady or false
    H.S.ready[TOTM]           = opts.totmReady or false
    H.S.ready[ORB]            = opts.orbReady or false
    H.rebind()
end

test("Arcane spec registered under 62 with ST and AoE modes", function()
    local s = PRIO.specs[62]
    truthy(s, "Arcane spec should be registered")
    eq(s.className, "Mage")
    eq(s.label, "Arcane")
    eq(s.key, "MAGE_ARCANE")
    eq(#s.modes, 2)
end)

test("Pre-TotM Barrage: 4 Charges + TotM ready -> Barrage then Touch of the Magi", function()
    arcaneSetup({ charges = 4, totmReady = true })
    local r = H.Engine:Evaluate()
    eq(r.primary.id, BARRAGE, "4 Charges + TotM ready fires Barrage first")
    eq(r.queue[1].id, TOTM, "Touch of the Magi immediately follows Barrage")

    -- Below 4 Charges + TotM ready -> Touch of the Magi directly.
    arcaneSetup({ charges = 2, totmReady = true })
    local r2 = H.Engine:Evaluate()
    eq(r2.primary.id, TOTM, "below 4 Charges fires Touch of the Magi directly")
end)

test("Arcane Soul: queues back-to-back Arcane Barrage and flashes", function()
    arcaneSetup({ charges = 4, soul = true })
    local r = H.Engine:Evaluate()
    eq(r.primary.id, BARRAGE, "Arcane Barrage takes primary during Arcane Soul")
    truthy(r.primary.flash, "Arcane Barrage flashes during Arcane Soul")
    eq(r.queue[1].id, BARRAGE, "Arcane Barrage repeats in slot 2 during Arcane Soul")
end)

test("Prismatic Bolt proc: prioritizes Arcane Blast override at <=3 Charges and flashes", function()
    arcaneSetup({ charges = 0, prismatic = true, cc = true, orbReady = true })
    local r = H.Engine:Evaluate()
    eq(r.primary.id, BLAST, "Prismatic Bolt (Arcane Blast override) takes primary ahead of Missiles/Orb")
    truthy(r.primary.flash, "Arcane Blast flashes when Prismatic Bolt is up")
    eq(r.queue[1].id, MISSILES, "Clearcasting Missiles follows after Prismatic Bolt")
end)

test("Arcane Salvo cap (25): Barrage fires ahead of Clearcasting Missiles at 4 Charges", function()
    arcaneSetup({ charges = 4, salvo = 25, cc = true })
    local r = H.Engine:Evaluate()
    eq(r.primary.id, BARRAGE, "max Salvo (25) dumps Barrage before Missiles")
end)

test("Sunfury Barrage procs: Glorious Incandescence / Intuition trigger Barrage at 4 Charges", function()
    arcaneSetup({ charges = 4, glorious = true })
    local r1 = H.Engine:Evaluate()
    eq(r1.primary.id, BARRAGE, "Glorious Incandescence triggers Barrage at 4 Charges")
    truthy(r1.primary.flash, "Barrage flashes on Glorious Incandescence")

    arcaneSetup({ charges = 4, intuition = true })
    local r2 = H.Engine:Evaluate()
    eq(r2.primary.id, BARRAGE, "Intuition triggers Barrage at 4 Charges")
    truthy(r2.primary.flash, "Barrage flashes on Intuition")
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
