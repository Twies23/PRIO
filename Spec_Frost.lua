-- Spec_Frost.lua ---------------------------------------------------------------
-- Frost Mage (spec 64), patch 12.2 (Midnight PTR).
-- BOTH hero trees scaffolded: Spellslinger and Frostfire.
--
-- SIGNAL REALITY (from /prio tracked all on 12.2.0):
--   * Core Midnight Frost procs all live cleanly in TrackedBuff / TrackedBar:
--       - Brain Freeze (190446, also glows Flurry 44614)
--       - Fingers of Frost (44544, also glows Ice Lance 30455)
--       - Freezing / Shatter (1221389, target debuff)
--       - Glacial Spike! (1222865), Comet Storm! (1247778), Freezing Rain (270232)
--       - Thermal Void (1247730), Frostfire Empowerment (431177),
--         Splinterstorm (1247908, TrackedBar)
--   * 12.2 TIER SET (Fury of the Flights):
--       - 2pc: Frozen Orb fires Void Bolts and grants Thermal Void (1247730).
--       - 4pc: Frozen Orb CD -15s; Void Bolts proc icy comets shattering 1 Freezing.
--------------------------------------------------------------------------------

local ADDON, PRIO = ...
local API = PRIO.API
PRIO.specs = PRIO.specs or {}

local MANA = (Enum and Enum.PowerType and Enum.PowerType.Mana) or 0

-- Verified 12.2.0 IDs (from /prio tracked all).
local ID_FROSTBOLT         = 116      -- Frostbolt (Spellslinger filler)
local ID_FROSTFIRE_BOLT    = 431044   -- Frostfire Bolt (Frostfire filler / keystone)
local ID_ICE_LANCE         = 30455    -- Ice Lance (Essential; glows on Fingers of Frost)
local ID_FROZEN_ORB        = 84714    -- Frozen Orb (Essential; 60s CD, -15s with 12.2 4pc)
local ID_FLURRY            = 44614    -- Flurry (Essential; 2 charges; glows on Brain Freeze)
local ID_BLIZZARD          = 190356   -- Blizzard (Essential; AoE, instant with Freezing Rain)
local ID_RAY_OF_FROST      = 205021   -- Ray of Frost (Essential; 60s CD)
local ID_CONE_OF_COLD      = 120      -- Cone of Cold (Essential; 45s CD)
local ID_FROST_BOMB        = 390612   -- Frost Bomb (Essential; optional talent)
local ID_ARCANE_INTELLECT  = 1459     -- Arcane Intellect (pre-combat)

-- TrackedBuff / TrackedBar aura IDs from /prio tracked all.
local ID_BRAIN_FREEZE      = 190446   -- Brain Freeze (#190447 linked=190446)
local ID_FINGERS_OF_FROST  = 44544    -- Fingers of Frost (#112965 linked=44544)
local ID_FREEZING          = 1221389  -- Freezing / Shatter (#1246769 linked=1221389)
local ID_ICICLES           = 205473   -- Icicles (#1246832 linked=205473)
local ID_GLACIAL_SPIKE     = 1222865  -- Glacial Spike! (#1222865)
local ID_COMET_STORM       = 1247778  -- Comet Storm! (#1247777 linked=1247778)
local ID_FREEZING_RAIN     = 270232   -- Freezing Rain (#270233 linked=270232)
local ID_THERMAL_VOID      = 1247730  -- Thermal Void (#1247729 linked=1247730; also granted by 12.2 2pc Frozen Orb)
local ID_FROSTFIRE_EMP     = 431177   -- Frostfire Empowerment (Frostfire, #431176 linked=431177)
local ID_SPLINTERSTORM     = 1247908  -- Splinterstorm (Spellslinger, TrackedBar #443783 linked=1247908)
local ID_HAND_OF_FROST     = 1263263  -- Hand of Frost (#1262981 linked=1263263)
local ID_PERMAFROST_LANCES = 455122   -- Permafrost Lances (#460590 linked=455122)
local ID_RAPID_REFREEZING  = 1310248  -- Rapid Refreezing (#1310248)

-- Condition builders -----------------------------------------------------------
local function OR(...)         return { op = "or",  clauses = { ... } } end
local function buffUp(id)      return { type = "buffActive", spell = id } end
local function glow(id)        return { type = "glowing",    spell = id } end
local function preset(k)       return { type = "preset:" .. k } end

--------------------------------------------------------------------------------
-- SPELLSLINGER (rough-in ST / AoE — tune in /prio options once 12.2 settles)
--------------------------------------------------------------------------------
local spellslinger_st = {
    { spell = "FrozenOrb" },
    { spell = "RayOfFrost" },
    { spell = "Flurry",    cond = preset("brainFreeze") },
    { spell = "IceLance",  cond = preset("fingersOfFrost") },
    { spell = "IceLance",  cond = preset("freezingUp") },
    { spell = "Flurry" },
    { spell = "Frostbolt" },
}

local spellslinger_aoe = {
    { spell = "FrozenOrb" },
    { spell = "Blizzard",  cond = preset("freezingRain") },
    { spell = "ConeOfCold" },
    { spell = "Blizzard" },
    { spell = "RayOfFrost" },
    { spell = "Flurry",    cond = preset("brainFreeze") },
    { spell = "IceLance",  cond = preset("fingersOfFrost") },
    { spell = "IceLance",  cond = preset("freezingUp") },
    { spell = "Frostbolt" },
}

--------------------------------------------------------------------------------
-- FROSTFIRE (rough-in ST / AoE — tune in /prio options once 12.2 settles)
--------------------------------------------------------------------------------
local frostfire_st = {
    { spell = "FrozenOrb" },
    { spell = "RayOfFrost" },
    { spell = "Flurry",        cond = preset("brainFreeze") },
    { spell = "IceLance",      cond = preset("fingersOfFrost") },
    { spell = "IceLance",      cond = preset("freezingUp") },
    { spell = "FrostfireBolt", cond = preset("frostfireEmp") },
    { spell = "Flurry" },
    { spell = "FrostfireBolt" },
}

local frostfire_aoe = {
    { spell = "FrozenOrb" },
    { spell = "Blizzard",      cond = preset("freezingRain") },
    { spell = "ConeOfCold" },
    { spell = "Blizzard" },
    { spell = "RayOfFrost" },
    { spell = "Flurry",        cond = preset("brainFreeze") },
    { spell = "IceLance",      cond = preset("fingersOfFrost") },
    { spell = "IceLance",      cond = preset("freezingUp") },
    { spell = "FrostfireBolt", cond = preset("frostfireEmp") },
    { spell = "FrostfireBolt" },
}

local heroLists = {
    spellslinger = { st = spellslinger_st, aoe = spellslinger_aoe },
    frostfire    = { st = frostfire_st,    aoe = frostfire_aoe },
}

local function activeHero()
    if API and API.IsKnownStrict and API.IsKnownStrict(ID_FROSTFIRE_BOLT) then
        return "frostfire"
    end
    return "spellslinger"
end

local spec = {
    key           = "MAGE_FROST",
    label         = "Frost",
    className     = "Mage",
    specID        = 64,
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
        { key = "spellslinger", label = "Spellslinger" },
        { key = "frostfire",    label = "Frostfire" },
    },

    -- Frost does not gate on Mana.
    condHide = { resourceMin = true, resourceMax = true, resourceEq = true },

    spells = {
        Frostbolt       = ID_FROSTBOLT,
        FrostfireBolt   = ID_FROSTFIRE_BOLT,
        IceLance        = ID_ICE_LANCE,
        FrozenOrb       = ID_FROZEN_ORB,
        Flurry          = ID_FLURRY,
        Blizzard        = ID_BLIZZARD,
        RayOfFrost      = ID_RAY_OF_FROST,
        ConeOfCold      = ID_CONE_OF_COLD,
        FrostBomb       = ID_FROST_BOMB,
        ArcaneIntellect = ID_ARCANE_INTELLECT,
    },

    pickable = {
        "FrozenOrb", "RayOfFrost", "Flurry", "IceLance", "Blizzard",
        "ConeOfCold", "FrostBomb", "FrostfireBolt", "Frostbolt",
    },

    auras = {
        BrainFreeze          = ID_BRAIN_FREEZE,
        FingersOfFrost       = ID_FINGERS_OF_FROST,
        Freezing             = ID_FREEZING,
        Icicles              = ID_ICICLES,
        GlacialSpike         = ID_GLACIAL_SPIKE,
        CometStorm           = ID_COMET_STORM,
        FreezingRain         = ID_FREEZING_RAIN,
        ThermalVoid          = ID_THERMAL_VOID,
        FrostfireEmpowerment = ID_FROSTFIRE_EMP,
        Splinterstorm        = ID_SPLINTERSTORM,
        HandOfFrost          = ID_HAND_OF_FROST,
        PermafrostLances     = ID_PERMAFROST_LANCES,
        RapidRefreezing      = ID_RAPID_REFREEZING,
        ArcaneIntellect      = ID_ARCANE_INTELLECT,
    },

    condPresets = {
        { key = "brainFreeze",     label = "Brain Freeze proc",
          clause = OR(buffUp(ID_BRAIN_FREEZE), glow(ID_FLURRY)) },
        { key = "fingersOfFrost",  label = "Fingers of Frost proc",
          clause = OR(buffUp(ID_FINGERS_OF_FROST), glow(ID_ICE_LANCE)) },
        { key = "freezingUp",      label = "Freezing / Shatter on target",
          clause = buffUp(ID_FREEZING) },
        { key = "freezingRain",    label = "Freezing Rain (instant Blizzard)",
          clause = OR(buffUp(ID_FREEZING_RAIN), glow(ID_BLIZZARD)) },
        { key = "glacialSpikeUp",  label = "Glacial Spike! proc",
          clause = buffUp(ID_GLACIAL_SPIKE) },
        { key = "cometStormUp",    label = "Comet Storm! proc",
          clause = buffUp(ID_COMET_STORM) },
        { key = "thermalVoidUp",   label = "Thermal Void active (12.2 2pc)",
          clause = buffUp(ID_THERMAL_VOID) },
        { key = "frostfireEmp",    label = "Frostfire Empowerment (Frostfire)",
          clause = buffUp(ID_FROSTFIRE_EMP) },
        { key = "splinterstormUp", label = "Splinterstorm active (Spellslinger)",
          clause = buffUp(ID_SPLINTERSTORM) },
    },

    setup = {
        { kind = "trackedAura", label = "Brain Freeze tracked", spell = ID_BRAIN_FREEZE,
          hint = "Keep Brain Freeze in Tracked Buffs (PRIO also reads the Flurry proc glow)." },
        { kind = "trackedAura", label = "Fingers of Frost tracked", spell = ID_FINGERS_OF_FROST,
          hint = "Keep Fingers of Frost in Tracked Buffs (PRIO also reads the Ice Lance proc glow)." },
        { kind = "trackedAura", label = "Freezing / Shatter tracked", spell = ID_FREEZING,
          hint = "Keep Shatter / Freezing in Tracked Buffs so PRIO sees Shatter targets." },
        { kind = "trackedAura", label = "Freezing Rain tracked", spell = ID_FREEZING_RAIN, optional = true,
          hint = "Track Freezing Rain in Tracked Buffs for instant Blizzard in AoE." },
        { kind = "trackedAura", label = "Thermal Void tracked (12.2 2pc)", spell = ID_THERMAL_VOID, optional = true,
          hint = "12.2 2-set: Frozen Orb grants Thermal Void. Track it in Tracked Buffs." },
        { kind = "trackedAura", label = "Frostfire Empowerment tracked", spell = ID_FROSTFIRE_EMP, optional = true,
          hint = "Frostfire: track Frostfire Empowerment in Tracked Buffs." },
        { kind = "trackedAura", label = "Splinterstorm tracked", spell = ID_SPLINTERSTORM, optional = true,
          hint = "Spellslinger: track Splinterstorm in Tracked Bars." },
    },

    precombat = {
        { spell = "ArcaneIntellect", aura = ID_ARCANE_INTELLECT },
    },

    fillers = {
        [ID_FROSTBOLT]      = true,
        [ID_FROSTFIRE_BOLT] = true,
        [ID_ICE_LANCE]      = true,
    },

    overrideReads   = true,
    overrideDisplay = true,
    timeAwareQueue  = true,

    chargeTrack = {
        Flurry = { max = 2, recharge = 30, hasted = true },
    },
    cooldownTrack = {
        FrozenOrb  = { base = 60 },
        RayOfFrost = { base = 60 },
        ConeOfCold = { base = 45 },
        Blizzard   = { base = 8, hasted = true },
    },

    spellEffects = {
        FrozenOrb = { grant   = { ID_THERMAL_VOID } },
        Flurry    = { consume = { ID_BRAIN_FREEZE } },
        Blizzard  = { consume = { ID_FREEZING_RAIN } },
    },

    flash = {
        Flurry        = preset("brainFreeze"),
        IceLance      = preset("fingersOfFrost"),
        Blizzard      = preset("freezingRain"),
        FrostfireBolt = preset("frostfireEmp"),
    },

    debug = {
        { label = "Brain Freeze",          kind = "buff",    spell = ID_BRAIN_FREEZE },
        { label = "Fingers of Frost",      kind = "buff",    spell = ID_FINGERS_OF_FROST },
        { label = "Freezing (target)",     kind = "buff",    spell = ID_FREEZING },
        { label = "Freezing Rain",         kind = "buff",    spell = ID_FREEZING_RAIN },
        { label = "Glacial Spike!",        kind = "buff",    spell = ID_GLACIAL_SPIKE },
        { label = "Comet Storm!",          kind = "buff",    spell = ID_COMET_STORM },
        { label = "Thermal Void (2pc)",    kind = "buff",    spell = ID_THERMAL_VOID },
        { label = "Frostfire Empowerment", kind = "buff",    spell = ID_FROSTFIRE_EMP },
        { label = "Splinterstorm",         kind = "buff",    spell = ID_SPLINTERSTORM },
        { label = "Flurry charges",        kind = "charges", key = "Flurry" },
    },

    rotationDebug = {
        { label = "Flurry glow (BF)",      kind = "glow",    spell = ID_FLURRY },
        { label = "Ice Lance glow (FoF)",  kind = "glow",    spell = ID_ICE_LANCE },
        { label = "Blizzard glow (FR)",    kind = "glow",    spell = ID_BLIZZARD },
        { label = "Flurry charges",        kind = "charges", key = "Flurry" },
        { label = "Brain Freeze",          kind = "buff",    spell = ID_BRAIN_FREEZE },
        { label = "Fingers of Frost",      kind = "buff",    spell = ID_FINGERS_OF_FROST },
        { label = "Freezing (target)",     kind = "buff",    spell = ID_FREEZING },
        { label = "Thermal Void (2pc)",    kind = "buff",    spell = ID_THERMAL_VOID },
        { label = "Frostfire Empowerment", kind = "buff",    spell = ID_FROSTFIRE_EMP },
        { label = "Splinterstorm",         kind = "buff",    spell = ID_SPLINTERSTORM },
    },
}

spec.priority = setmetatable({}, {
    __index = function(_, mode)
        local h = heroLists[activeHero()] or heroLists.spellslinger
        return h[mode] or h.st
    end,
})

PRIO.specs[spec.specID] = spec
