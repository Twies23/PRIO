-- Spec_Fire.lua ----------------------------------------------------------------
-- Fire Mage (spec 63), patch 12.2 (Midnight PTR).
-- BOTH hero trees scaffolded: Sunfury and Frostfire.
--
-- SIGNAL REALITY (from /prio tracked all on 12.2.0):
--   * HOT STREAK! (48108) and HEATING UP (48107) share one Cooldown Manager
--     entry (#44448 Pyroblast Clearcasting Driver). Because both link to the
--     same frame, `glow(Pyroblast)` / `glow(Flamestrike)` is the clean signal
--     for Hot Streak! / Hyperthermia, and `buffUp(48107) AND notGlowing(11366)`
--     cleanly separates Heating Up from Hot Streak!.
--   * 12.2 TIER SET (Fury of the Flights):
--       - 2pc: Ignite accumulates Void Corrosion (1329439) on target; Meteor
--         erupts it.
--       - 4pc: Meteor CD -10s; consuming Void Corrosion grants Void Empowerment
--         (1330222, +1% Mastery/stack up to 10% for 6s).
--------------------------------------------------------------------------------

local ADDON, PRIO = ...
local API = PRIO.API
PRIO.specs = PRIO.specs or {}

local MANA = (Enum and Enum.PowerType and Enum.PowerType.Mana) or 0

-- Verified 12.2.0 IDs (from /prio tracked all).
local ID_FIREBALL          = 133      -- Fireball (Sunfury filler)
local ID_FROSTFIRE_BOLT    = 431044   -- Frostfire Bolt (Frostfire filler / keystone)
local ID_FIRE_BLAST        = 108853   -- Fire Blast (Essential; 3 charges, off-GCD)
local ID_PYROBLAST         = 11366    -- Pyroblast (Essential; glows on Hot Streak! / Hyperthermia)
local ID_FLAMESTRIKE       = 2120     -- Flamestrike (Essential; AoE Hot Streak! spender)
local ID_COMBUSTION        = 190319   -- Combustion (Essential + TrackedBar #190319)
local ID_METEOR            = 153561   -- Meteor (Essential; 45s CD, -10s with 12.2 4pc)
local ID_SCORCH            = 2948     -- Scorch (Essential; glows <30% HP / Heat Shimmer)
local ID_ARCANE_INTELLECT  = 1459     -- Arcane Intellect (pre-combat)

-- TrackedBuff / TrackedBar aura IDs from /prio tracked all.
local ID_HEATING_UP        = 48107    -- Heating Up (CDM #44448 linked=48107)
local ID_HOT_STREAK        = 48108    -- Hot Streak! (CDM #44448 linked=48108)
local ID_HYPERTHERMIA      = 383874   -- Hyperthermia (TrackedBar #383874)
local ID_FEEL_THE_BURN     = 383395   -- Feel the Burn (TrackedBuff #383391 linked=383395)
local ID_FROSTFIRE_EMP     = 431177   -- Frostfire Empowerment (Frostfire, #431176 linked=431177)
local ID_SPELLFIRE_SPHERE  = 448604   -- Spellfire Sphere (Sunfury, #448601 linked=448604)
local ID_GLORIOUS_INCAND   = 451073   -- Glorious Incandescence (Sunfury, #449394 linked=451073)
local ID_PYROCLASM         = 269651   -- Pyroclasm (#269650 linked=269651)
local ID_HEAT_SHIMMER      = 458964   -- Heat Shimmer (#457735 linked=458964)
local ID_FIRED_UP          = 1257350  -- Fired Up (#1257343 linked=1257350)
local ID_IGNITE            = 12654    -- Mastery: Ignite (#12846 linked=12654)
local ID_VOID_CORROSION    = 1329439  -- Void Corrosion (12.2 2pc target debuff; erupted by Meteor)
local ID_VOID_EMPOWERMENT  = 1330222  -- Void Empowerment (12.2 4pc buff; +1% Mastery/stack, 6s)

-- Condition builders -----------------------------------------------------------
local function AND(...)        return { op = "and", clauses = { ... } } end
local function OR(...)         return { op = "or",  clauses = { ... } } end
local function buffUp(id)      return { type = "buffActive",  spell = id } end
local function glow(id)        return { type = "glowing",     spell = id } end
local function notGlow(id)     return { type = "notGlowing",  spell = id } end
local function preset(k)       return { type = "preset:" .. k } end

--------------------------------------------------------------------------------
-- SUNFURY (rough-in ST / AoE — tune in /prio options once 12.2 settles)
--------------------------------------------------------------------------------
local sunfury_st = {
    { spell = "Combustion" },
    { spell = "Meteor" },
    { spell = "Pyroblast",  cond = preset("hotStreak") },
    { spell = "FireBlast",  cond = preset("heatingUp") },
    { spell = "Scorch",     cond = preset("scorchProc") },
    { spell = "Fireball" },
}

local sunfury_aoe = {
    { spell = "Combustion" },
    { spell = "Meteor" },
    { spell = "Flamestrike", cond = preset("hotStreak") },
    { spell = "FireBlast",   cond = preset("heatingUp") },
    { spell = "Scorch",      cond = preset("scorchProc") },
    { spell = "Fireball" },
}

--------------------------------------------------------------------------------
-- FROSTFIRE (rough-in ST / AoE — tune in /prio options once 12.2 settles)
--------------------------------------------------------------------------------
local frostfire_st = {
    { spell = "Combustion" },
    { spell = "Meteor" },
    { spell = "Pyroblast",     cond = preset("hotStreak") },
    { spell = "FireBlast",     cond = preset("heatingUp") },
    { spell = "FrostfireBolt", cond = preset("frostfireEmp") },
    { spell = "Scorch",        cond = preset("scorchProc") },
    { spell = "FrostfireBolt" },
}

local frostfire_aoe = {
    { spell = "Combustion" },
    { spell = "Meteor" },
    { spell = "Flamestrike",   cond = preset("hotStreak") },
    { spell = "FireBlast",     cond = preset("heatingUp") },
    { spell = "FrostfireBolt", cond = preset("frostfireEmp") },
    { spell = "Scorch",        cond = preset("scorchProc") },
    { spell = "FrostfireBolt" },
}

local heroLists = {
    sunfury   = { st = sunfury_st,   aoe = sunfury_aoe },
    frostfire = { st = frostfire_st, aoe = frostfire_aoe },
}

local function activeHero()
    if API and API.IsKnownStrict and API.IsKnownStrict(ID_FROSTFIRE_BOLT) then
        return "frostfire"
    end
    return "sunfury"
end

local spec = {
    key           = "MAGE_FIRE",
    label         = "Fire",
    className     = "Mage",
    specID        = 63,
    resource      = MANA,
    resourceLabel = "Mana",
    defaultsRevision = 1,

    cleaveAt = 3,
    aoeAt    = 3,
    modes = {
        { value = "st",  text = "ST" },
        { value = "aoe", text = "AoE" },
    },

    activeHero        = activeHero,
    priorityByVariant = heroLists,
    priorityVariants  = {
        { key = "sunfury",   label = "Sunfury" },
        { key = "frostfire", label = "Frostfire" },
    },

    -- Fire does not gate on Mana.
    condHide = { resourceMin = true, resourceMax = true, resourceEq = true },

    spells = {
        Fireball        = ID_FIREBALL,
        FrostfireBolt   = ID_FROSTFIRE_BOLT,
        FireBlast       = ID_FIRE_BLAST,
        Pyroblast       = ID_PYROBLAST,
        Flamestrike     = ID_FLAMESTRIKE,
        Combustion      = ID_COMBUSTION,
        Meteor          = ID_METEOR,
        Scorch          = ID_SCORCH,
        ArcaneIntellect = ID_ARCANE_INTELLECT,
    },

    pickable = {
        "Combustion", "Meteor", "Pyroblast", "Flamestrike",
        "FireBlast", "FrostfireBolt", "Scorch", "Fireball",
    },

    auras = {
        HotStreak             = ID_HOT_STREAK,
        HeatingUp             = ID_HEATING_UP,
        Combustion            = ID_COMBUSTION,
        Hyperthermia          = ID_HYPERTHERMIA,
        FeelTheBurn           = ID_FEEL_THE_BURN,
        FrostfireEmpowerment  = ID_FROSTFIRE_EMP,
        SpellfireSphere       = ID_SPELLFIRE_SPHERE,
        GloriousIncandescence = ID_GLORIOUS_INCAND,
        Pyroclasm             = ID_PYROCLASM,
        HeatShimmer           = ID_HEAT_SHIMMER,
        FiredUp               = ID_FIRED_UP,
        Ignite                = ID_IGNITE,
        VoidCorrosion         = ID_VOID_CORROSION,
        VoidEmpowerment       = ID_VOID_EMPOWERMENT,
        ArcaneIntellect       = ID_ARCANE_INTELLECT,
    },

    condPresets = {
        { key = "hotStreak",      label = "Hot Streak! / Hyperthermia (Pyro glow)",
          clause = OR(glow(ID_PYROBLAST), buffUp(ID_HYPERTHERMIA)) },
        { key = "heatingUp",      label = "Heating Up (without Hot Streak!)",
          clause = AND(buffUp(ID_HEATING_UP), notGlow(ID_PYROBLAST)) },
        { key = "combustionUp",   label = "Combustion active",
          clause = buffUp(ID_COMBUSTION) },
        { key = "hyperthermiaUp", label = "Hyperthermia active",
          clause = buffUp(ID_HYPERTHERMIA) },
        { key = "frostfireEmp",   label = "Frostfire Empowerment (Frostfire)",
          clause = buffUp(ID_FROSTFIRE_EMP) },
        { key = "scorchProc",     label = "Scorch proc (Heat Shimmer / <30% glow)",
          clause = OR(buffUp(ID_HEAT_SHIMMER), glow(ID_SCORCH)) },
        { key = "pyroclasmUp",    label = "Pyroclasm active",
          clause = buffUp(ID_PYROCLASM) },
        { key = "voidCorrosion",  label = "Void Corrosion on target (12.2 2pc)",
          clause = buffUp(ID_VOID_CORROSION) },
        { key = "voidEmpowerment", label = "Void Empowerment up (12.2 4pc)",
          clause = buffUp(ID_VOID_EMPOWERMENT) },
    },

    setup = {
        { kind = "trackedAura", label = "Hot Streak / Heating Up tracked", spell = ID_HOT_STREAK,
          hint = "Keep Hot Streak! / Heating Up (#44448) in Tracked Buffs so PRIO can separate Heating Up from Hot Streak! (via the Pyroblast glow)." },
        { kind = "trackedAura", label = "Combustion tracked", spell = ID_COMBUSTION,
          hint = "Keep Combustion in Tracked Bars so PRIO knows when you are in your Combustion window." },
        { kind = "trackedAura", label = "Hyperthermia tracked", spell = ID_HYPERTHERMIA, optional = true,
          hint = "Track Hyperthermia in Tracked Bars for instant Pyroblast / Flamestrike spam windows." },
        { kind = "trackedAura", label = "Frostfire Empowerment tracked", spell = ID_FROSTFIRE_EMP, optional = true,
          hint = "Frostfire: track Frostfire Empowerment in Tracked Buffs." },
        { kind = "trackedAura", label = "Void Corrosion tracked (12.2 2pc)", spell = ID_VOID_CORROSION, optional = true,
          hint = "12.2 2-set: track Void Corrosion in Tracked Buffs if you want to gate Meteor on it." },
        { kind = "trackedAura", label = "Void Empowerment tracked (12.2 4pc)", spell = ID_VOID_EMPOWERMENT, optional = true,
          hint = "12.2 4-set: track Void Empowerment in Tracked Buffs." },
    },

    precombat = {
        { spell = "ArcaneIntellect", aura = ID_ARCANE_INTELLECT },
    },

    fillers = {
        [ID_FIREBALL]       = true,
        [ID_FROSTFIRE_BOLT] = true,
        [ID_SCORCH]         = true,
    },
    repeatable = {
        [ID_PYROBLAST]   = true,
        [ID_FLAMESTRIKE] = true,
    },

    timeAwareQueue = true,

    chargeTrack = {
        FireBlast = { max = 3, recharge = 12, hasted = true },
    },
    cooldownTrack = {
        Combustion = { base = 120 },
        Meteor     = { base = 45 },
    },

    spellEffects = {
        Combustion = { grant   = { ID_COMBUSTION } },
        Meteor     = { consume = { ID_VOID_CORROSION } },
    },

    assumeOnCast = {
        Combustion = { aura = ID_COMBUSTION, dur = 12 },
    },

    flash = {
        Pyroblast     = preset("hotStreak"),
        Flamestrike   = preset("hotStreak"),
        FireBlast     = preset("heatingUp"),
        FrostfireBolt = preset("frostfireEmp"),
        Scorch        = preset("scorchProc"),
    },

    debug = {
        { label = "Combustion",            kind = "buff",    spell = ID_COMBUSTION },
        { label = "Hyperthermia",          kind = "buff",    spell = ID_HYPERTHERMIA },
        { label = "Hot Streak / Heat Up",  kind = "buff",    spell = ID_HOT_STREAK },
        { label = "Pyroblast glow",        kind = "glow",    spell = ID_PYROBLAST },
        { label = "Fire Blast charges",    kind = "charges", key = "FireBlast" },
        { label = "Frostfire Empowerment", kind = "buff",    spell = ID_FROSTFIRE_EMP },
        { label = "Heat Shimmer",          kind = "buff",    spell = ID_HEAT_SHIMMER },
        { label = "Void Corrosion (2pc)",  kind = "buff",    spell = ID_VOID_CORROSION },
        { label = "Void Empowerment (4pc)",kind = "buff",    spell = ID_VOID_EMPOWERMENT },
    },

    rotationDebug = {
        { label = "Pyroblast glow (HS!)",  kind = "glow",    spell = ID_PYROBLAST },
        { label = "Scorch glow",           kind = "glow",    spell = ID_SCORCH },
        { label = "Fire Blast charges",    kind = "charges", key = "FireBlast" },
        { label = "Combustion",            kind = "buff",    spell = ID_COMBUSTION },
        { label = "Hyperthermia",          kind = "buff",    spell = ID_HYPERTHERMIA },
        { label = "Hot Streak / Heat Up",  kind = "buff",    spell = ID_HOT_STREAK },
        { label = "Frostfire Empowerment", kind = "buff",    spell = ID_FROSTFIRE_EMP },
        { label = "Void Corrosion (2pc)",  kind = "buff",    spell = ID_VOID_CORROSION },
        { label = "Void Empowerment (4pc)",kind = "buff",    spell = ID_VOID_EMPOWERMENT },
    },
}

spec.priority = setmetatable({}, {
    __index = function(_, mode)
        local h = heroLists[activeHero()] or heroLists.sunfury
        return h[mode] or h.st
    end,
})

PRIO.specs[spec.specID] = spec
