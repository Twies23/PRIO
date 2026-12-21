-- Spec_Arcane.lua --------------------------------------------------------------
-- Arcane Mage (spec 62), patch 12.1 (Midnight). Sunfury (Complex) first.
--
-- SIGNAL REALITY (verified in game via /prio tracked and /prio power at lvl 80):
--   * ARCANE CHARGES (PowerType 16, 0-4) are CLEAN in combat! Mana is SECRET.
--     So `resourceMin` / `resourceMax` / `resourceEq` and `ResourceDelta` work
--     exactly in combat with zero prediction drift.
--   * PROCS & STACKS from Cooldown Manager (TrackedBuff / TrackedBar):
--       - Arcane Salvo (1242974) — stacking buff empowering Arcane Barrage
--       - Clearcasting (263725) — enables Arcane Missiles (also glows on 5143)
--       - Overpowered Missiles (1277009) — empowered Missiles proc
--       - Arcane Soul (451038, TrackedBar) — Sunfury Barrage-spam window
--       - Glorious Incandescence (451073) — Sunfury Barrage meteorite proc
--       - Intuition (1223797) — empowered Arcane Barrage proc
--       - Prismatic Bolt! (1295942) — Apex (81+) override on Arcane Blast (30451)
--         that generates 4 Arcane Charges; handled via `overrideReads` +
--         `overrideDisplay`.
--       - Touch of the Magi (210824) & Arcane Surge (365362) — burst windows.
--------------------------------------------------------------------------------

local ADDON, PRIO = ...
local API = PRIO.API
PRIO.specs = PRIO.specs or {}

local ARCANE_CHARGES = (Enum and Enum.PowerType and Enum.PowerType.ArcaneCharges) or 16

-- Verified live 12.1 IDs (from /prio tracked).
local ID_ARCANE_BLAST      = 30451    -- Arcane Blast (Essential; overrides to Prismatic Bolt at 81+)
local ID_ARCANE_MISSILES   = 5143     -- Arcane Missiles (Essential; glows on Clearcasting)
local ID_ARCANE_EXPLOSION  = 1449     -- Arcane Explosion (Essential)
local ID_ARCANE_BARRAGE    = 44425    -- Arcane Barrage (Essential)
local ID_ARCANE_ORB        = 153626   -- Arcane Orb (Essential)
local ID_TOTM              = 321507   -- Touch of the Magi (Essential, 45s CD)
local ID_ARCANE_SURGE      = 365350   -- Arcane Surge (Essential, 90s CD)
local ID_ARCANE_INTELLECT  = 1459     -- Arcane Intellect (pre-combat)

-- Verified TrackedBuff / TrackedBar linked aura IDs from /prio tracked.
local ID_ARCANE_SALVO      = 1242974  -- Arcane Salvo (TrackedBuff #384452 linked=1242974)
local ID_CLEARCASTING      = 263725   -- Clearcasting (TrackedBuff #79684 linked=263725)
local ID_OVERPOWERED_MISS  = 1277009  -- Overpowered Missiles (TrackedBuff #1244329 linked=1277009)
local ID_SPELLFIRE_SPHERE  = 448604   -- Spellfire Sphere (TrackedBuff #448601 linked=448604)
local ID_GLORIOUS_INCAND   = 451073   -- Glorious Incandescence (TrackedBuff #449394 linked=451073)
local ID_INTUITION         = 1223797  -- Intuition (TrackedBuff #1223798 linked=1223797)
local ID_TOTM_DEBUFF       = 210824   -- Touch of the Magi debuff (TrackedBuff #210824)
local ID_PRISMATIC_BOLT    = 1295942  -- Prismatic Bolt! (TrackedBuff #1295923 linked=1295942)
local ID_ARCANE_SOUL       = 451038   -- Arcane Soul (TrackedBar #451038)
local ID_ARCANE_SURGE_BUFF = 365362   -- Arcane Surge buff (TrackedBar #365350 linked=365362)

-- Condition builders -----------------------------------------------------------
local function AND(...) return { op = "and", clauses = { ... } } end
local function OR(...)  return { op = "or",  clauses = { ... } } end
local function buffUp(id)       return { type = "buffActive",  spell = id } end
local function cdReady(id)      return { type = "cdReady",     spell = id } end
local function glow(id)         return { type = "glowing",     spell = id } end
local function acMin(n)         return { type = "resourceMin", v = n } end
local function acMax(n)         return { type = "resourceMax", v = n } end
local function stacksMin(id, n) return { type = "stacksMin",   spell = id, v = n } end
local function preset(key)      return { type = "preset:" .. key } end

--------------------------------------------------------------------------------
-- SINGLE TARGET (Sunfury — Complex, Patch 12.1)
--   1. Sync Arcane Surge (90s) + Barrage -> Touch of the Magi (45s).
--   2. Spam Arcane Barrage during Arcane Soul (refunds 4 Charges + Clearcasting).
--   3. Send Prismatic Bolt (Arcane Blast override at 81+) immediately when low
--      on Charges so we snap back to 4 Charges without overcapping.
--   4. Prevent Arcane Salvo overcap (25 stacks -> Barrage at 4 Charges).
--   5. Channel Clearcasting / Overpowered Missiles to feed Arcane Salvo.
--   6. Complex Sunfury Barrage rules: Glorious Incandescence, Intuition, or
--      4 Charges + Clearcasting + >=12 Arcane Salvo.
--   7. Arcane Orb at <=2 Charges, Arcane Blast filler.
--------------------------------------------------------------------------------
local st = {
    { spell = "ArcaneSurge" },
    { spell = "ArcaneBarrage",  cond = AND(acMin(4), cdReady(ID_TOTM)) },
    { spell = "TouchOfTheMagi" },
    { spell = "ArcaneBarrage",  cond = preset("arcaneSoulUp") },
    { spell = "ArcaneBlast",    cond = AND(preset("prismaticBoltUp"), acMax(3)) },
    { spell = "ArcaneBarrage",  cond = AND(acMin(4), stacksMin(ID_ARCANE_SALVO, 25)) },
    { spell = "ArcaneMissiles", cond = preset("overpoweredMissilesUp") },
    { spell = "ArcaneMissiles", cond = preset("clearcastingUp") },
    { spell = "ArcaneBarrage",  cond = AND(acMin(4), preset("barrageProc")) },
    { spell = "ArcaneBarrage",  cond = AND(acMin(4), preset("clearcastingUp"), stacksMin(ID_ARCANE_SALVO, 12)) },
    { spell = "ArcaneOrb",      cond = acMax(2) },
    { spell = "ArcaneBlast" },
}

--------------------------------------------------------------------------------
-- AoE (Sunfury — Complex, 3+ targets, Patch 12.1)
-- Promotes Arcane Orb on CD when <4 Charges and weaves Arcane Explosion when
-- building Charges in melee range, with Arcane Blast as ranged fallback.
--------------------------------------------------------------------------------
local aoe = {
    { spell = "ArcaneSurge" },
    { spell = "ArcaneBarrage",   cond = AND(acMin(4), cdReady(ID_TOTM)) },
    { spell = "TouchOfTheMagi" },
    { spell = "ArcaneBarrage",   cond = preset("arcaneSoulUp") },
    { spell = "ArcaneBlast",     cond = AND(preset("prismaticBoltUp"), acMax(3)) },
    { spell = "ArcaneOrb",       cond = acMax(3) },
    { spell = "ArcaneBarrage",   cond = AND(acMin(4), stacksMin(ID_ARCANE_SALVO, 25)) },
    { spell = "ArcaneMissiles",  cond = preset("overpoweredMissilesUp") },
    { spell = "ArcaneMissiles",  cond = preset("clearcastingUp") },
    { spell = "ArcaneBarrage",   cond = AND(acMin(4), preset("barrageProc")) },
    { spell = "ArcaneBarrage",   cond = AND(acMin(4), stacksMin(ID_ARCANE_SALVO, 12)) },
    { spell = "ArcaneExplosion", cond = acMax(3) },
    { spell = "ArcaneBlast" },
}

local spec = {
    key           = "MAGE_ARCANE",
    label         = "Arcane",
    className     = "Mage",
    specID        = 62,
    resource      = ARCANE_CHARGES,
    resourceLabel = "Arcane Charges",
    defaultsRevision = 1,

    -- Collapse Cleave into AoE at 3+ targets so only ST / AoE show.
    cleaveAt = 3,
    aoeAt    = 3,
    modes = {
        { value = "st",  text = "ST" },
        { value = "aoe", text = "AoE" },
    },

    priority = { st = st, cleave = aoe, aoe = aoe },

    spells = {
        ArcaneBlast      = ID_ARCANE_BLAST,
        ArcaneMissiles   = ID_ARCANE_MISSILES,
        ArcaneExplosion  = ID_ARCANE_EXPLOSION,
        ArcaneBarrage    = ID_ARCANE_BARRAGE,
        ArcaneOrb        = ID_ARCANE_ORB,
        TouchOfTheMagi   = ID_TOTM,
        ArcaneSurge      = ID_ARCANE_SURGE,
        ArcaneIntellect  = ID_ARCANE_INTELLECT,
    },

    pickable = {
        "ArcaneSurge", "TouchOfTheMagi", "ArcaneBarrage", "ArcaneMissiles",
        "ArcaneOrb", "ArcaneExplosion", "ArcaneBlast",
    },

    auras = {
        ArcaneSalvo           = ID_ARCANE_SALVO,
        Clearcasting          = ID_CLEARCASTING,
        OverpoweredMissiles   = ID_OVERPOWERED_MISS,
        SpellfireSphere       = ID_SPELLFIRE_SPHERE,
        GloriousIncandescence = ID_GLORIOUS_INCAND,
        Intuition             = ID_INTUITION,
        TouchOfTheMagi        = ID_TOTM_DEBUFF,
        PrismaticBolt         = ID_PRISMATIC_BOLT,
        ArcaneSoul            = ID_ARCANE_SOUL,
        ArcaneSurge           = ID_ARCANE_SURGE_BUFF,
        ArcaneIntellect       = ID_ARCANE_INTELLECT,
    },

    -- Named presets surfaced in the condition editor (never raw glow clauses).
    condPresets = {
        { key = "clearcastingUp", label = "Clearcasting active",
          clause = OR(buffUp(ID_CLEARCASTING), glow(ID_ARCANE_MISSILES)) },
        { key = "overpoweredMissilesUp", label = "Overpowered Missiles active",
          clause = buffUp(ID_OVERPOWERED_MISS) },
        { key = "arcaneSoulUp", label = "Arcane Soul active (Sunfury)",
          clause = buffUp(ID_ARCANE_SOUL) },
        { key = "barrageProc", label = "Barrage proc (Glorious Incand. / Intuition)",
          clause = OR(buffUp(ID_GLORIOUS_INCAND), buffUp(ID_INTUITION)) },
        { key = "prismaticBoltUp", label = "Prismatic Bolt proc (81+)",
          clause = buffUp(ID_PRISMATIC_BOLT) },
        { key = "totmUp", label = "Touch of the Magi active",
          clause = buffUp(ID_TOTM_DEBUFF) },
        { key = "surgeUp", label = "Arcane Surge active",
          clause = buffUp(ID_ARCANE_SURGE_BUFF) },
    },

    setup = {
        { kind = "trackedAura", label = "Arcane Salvo tracked", spell = ID_ARCANE_SALVO,
          hint = "Keep Arcane Salvo in Tracked Buffs so PRIO can read your Salvo stack count for Arcane Barrage thresholds." },
        { kind = "trackedAura", label = "Clearcasting tracked", spell = ID_CLEARCASTING,
          hint = "Keep Clearcasting in Tracked Buffs (PRIO also reads the Arcane Missiles proc glow)." },
        { kind = "trackedAura", label = "Arcane Soul tracked", spell = ID_ARCANE_SOUL,
          hint = "Sunfury: keep Arcane Soul in Tracked Bars so PRIO prioritizes Barrage spam during your Arcane Soul window." },
        { kind = "trackedAura", label = "Overpowered Missiles tracked", spell = ID_OVERPOWERED_MISS, optional = true,
          hint = "Track Overpowered Missiles in Tracked Buffs to prioritize empowered Missiles casts." },
        { kind = "trackedAura", label = "Glorious Incandescence tracked", spell = ID_GLORIOUS_INCAND, optional = true,
          hint = "Sunfury: track Glorious Incandescence in Tracked Buffs for empowered Barrage procs." },
        { kind = "trackedAura", label = "Intuition tracked", spell = ID_INTUITION, optional = true,
          hint = "Track Intuition in Tracked Buffs for empowered Barrage procs." },
        { kind = "trackedAura", label = "Prismatic Bolt tracked", spell = ID_PRISMATIC_BOLT, optional = true,
          hint = "Apex (81+): track Prismatic Bolt in Tracked Buffs so PRIO immediately fires the Arcane Blast override." },
        { kind = "trackedAura", label = "Touch of the Magi tracked", spell = ID_TOTM_DEBUFF, optional = true,
          hint = "Optional: track Touch of the Magi in Tracked Buffs for burst-window conditions." },
    },

    -- Sunfury opener (12.1): Surge -> (Barrage if at 4 Charges) -> Touch of the Magi -> priority.
    openerReady = { "ArcaneSurge", "TouchOfTheMagi" },
    opener      = { "ArcaneSurge", "TouchOfTheMagi" },
    openerAoe   = { "ArcaneOrb", "ArcaneSurge", "TouchOfTheMagi" },

    precombat = {
        { spell = "ArcaneIntellect", aura = ID_ARCANE_INTELLECT },
    },

    -- Arcane Blast & Arcane Explosion are spammable fillers; Arcane Barrage has no CD
    -- and repeats freely during Arcane Soul.
    fillers = {
        [ID_ARCANE_BLAST]     = true,
        [ID_ARCANE_EXPLOSION] = true,
    },
    repeatable = {
        [ID_ARCANE_BARRAGE] = true,
    },

    -- Arcane Blast -> Prismatic Bolt (81+ Apex override) shares button & live reads.
    overrideReads   = true,
    overrideDisplay = true,

    -- Time-aware look-ahead for Arcane Orb (20s), Touch of the Magi (45s), Arcane Surge (90s).
    timeAwareQueue = true,

    cooldownTrack = {
        ArcaneOrb      = { base = 20 },
        TouchOfTheMagi = { base = 45 },
        ArcaneSurge    = { base = 90 },
    },

    -- Arcane Charge simulation for look-ahead (clean 0-4 resource in combat).
    ResourceDelta = function(_, key, _, S)
        local cur = (S and S.maelstrom) or 0
        if key == "ArcaneBarrage" then
            local soulUp = (S and S._sim and S._sim[ID_ARCANE_SOUL]) or (API.IsAuraActive(ID_ARCANE_SOUL) == true)
            if soulUp then return 4 - cur end          -- Arcane Soul Barrage refunds to 4 Charges
            return -cur                                -- normal Barrage spends all Charges -> 0
        elseif key == "TouchOfTheMagi" then
            return 4 - cur                             -- immediately grants 4 Arcane Charges
        elseif key == "ArcaneBlast" then
            local pbUp = (S and S._sim and S._sim[ID_PRISMATIC_BOLT]) or (API.IsAuraActive(ID_PRISMATIC_BOLT) == true)
            if pbUp then return 4 - cur end            -- Prismatic Bolt generates 4 Arcane Charges
            return 1
        elseif key == "ArcaneOrb" then
            local e = (S and S.enemies) or 1
            return math.min(4 - cur, math.max(1, e))
        elseif key == "ArcaneExplosion" then
            return 1
        end
        return 0
    end,

    -- Cast-seeded burst window durations for look-ahead.
    auraDurations = {
        TouchOfTheMagi = { spell = ID_TOTM_DEBUFF,       base = 12 },
        ArcaneSurge    = { spell = ID_ARCANE_SURGE_BUFF, base = 15 },
    },

    -- Look-ahead aura transitions.
    spellEffects = {
        ArcaneSurge    = { grant   = { ID_ARCANE_SURGE_BUFF } },
        TouchOfTheMagi = { grant   = { ID_TOTM_DEBUFF } },
        ArcaneMissiles = { consume = { ID_CLEARCASTING, ID_OVERPOWERED_MISS } },
        ArcaneBarrage  = { consume = { ID_GLORIOUS_INCAND, ID_INTUITION } },
        ArcaneBlast    = { consume = { ID_PRISMATIC_BOLT } },
    },

    -- Cover brief CDM frame-update lag right after popping burst CDs.
    assumeOnCast = {
        ArcaneSurge    = { aura = ID_ARCANE_SURGE_BUFF, dur = 15 },
        TouchOfTheMagi = { aura = ID_TOTM_DEBUFF,       dur = 12 },
    },

    -- Proc flash on empowered buttons.
    flash = {
        ArcaneMissiles = OR(preset("clearcastingUp"), preset("overpoweredMissilesUp")),
        ArcaneBarrage  = OR(preset("arcaneSoulUp"), preset("barrageProc")),
        ArcaneBlast    = preset("prismaticBoltUp"),
    },

    --------------------------------------------------------------------------------
    -- Debug & Rotation Debug metadata (see Debug.lua).
    --------------------------------------------------------------------------------
    debug = {
        { label = "Arcane Charges",        kind = "resource" },
        { label = "Arcane Salvo",          kind = "buff", spell = ID_ARCANE_SALVO },
        { label = "Clearcasting",          kind = "buff", spell = ID_CLEARCASTING },
        { label = "Overpowered Missiles",  kind = "buff", spell = ID_OVERPOWERED_MISS },
        { label = "Arcane Soul",           kind = "buff", spell = ID_ARCANE_SOUL },
        { label = "Glorious Incandescence",kind = "buff", spell = ID_GLORIOUS_INCAND },
        { label = "Intuition",             kind = "buff", spell = ID_INTUITION },
        { label = "Prismatic Bolt",        kind = "buff", spell = ID_PRISMATIC_BOLT },
        { label = "Touch of the Magi",     kind = "buff", spell = ID_TOTM_DEBUFF },
        { label = "Arcane Surge",          kind = "buff", spell = ID_ARCANE_SURGE_BUFF },
    },

    rotationDebug = {
        { label = "Arcane Charges",        kind = "resource" },
        { label = "Arcane Missiles glow",  kind = "glow", spell = ID_ARCANE_MISSILES },
        { label = "Arcane Salvo",          kind = "buff", spell = ID_ARCANE_SALVO },
        { label = "Clearcasting",          kind = "buff", spell = ID_CLEARCASTING },
        { label = "Overpowered Missiles",  kind = "buff", spell = ID_OVERPOWERED_MISS },
        { label = "Arcane Soul",           kind = "buff", spell = ID_ARCANE_SOUL },
        { label = "Glorious Incandescence",kind = "buff", spell = ID_GLORIOUS_INCAND },
        { label = "Intuition",             kind = "buff", spell = ID_INTUITION },
        { label = "Prismatic Bolt",        kind = "buff", spell = ID_PRISMATIC_BOLT },
        { label = "Touch of the Magi",     kind = "buff", spell = ID_TOTM_DEBUFF },
        { label = "Arcane Surge",          kind = "buff", spell = ID_ARCANE_SURGE_BUFF },
    },
}

PRIO.specs[spec.specID] = spec
