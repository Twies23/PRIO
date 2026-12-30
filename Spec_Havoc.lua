-- Spec_Havoc.lua ---------------------------------------------------------------
-- Havoc Demon Hunter (spec 577), patch 12.2 (Midnight PTR).
-- BOTH hero trees scaffolded: Aldrachi Reaver and Fel-Scarred.
--
-- SIGNAL REALITY (from /prio tracked all on 12.2.0):
--   * FURY is SECRET in combat (same as Devourer) -> `softPowerUsable = true`
--     so Chaos Strike / Blade Dance stay visible (dimmed while unaffordable).
--   * OVERRIDES (`overrideReads` + `overrideDisplay`):
--       - Chaos Strike (162794) -> Annihilation during Metamorphosis
--       - Blade Dance (188499) -> Death Sweep during Metamorphosis
--       - Throw Glaive (185123) -> Reaver's Glaive (Aldrachi Reaver proc)
--   * 12.2 TIER SET (Dance of the Shivarra):
--       - 2pc: Eye Beam CD -5s and +65% damage.
--       - 4pc: Eye Beam summons a Demon Hunter spirit casting Void Beam + strike.
--       Both are passive riders on Eye Beam (live off-CD flag re-anchors Eye Beam).
--------------------------------------------------------------------------------

local ADDON, PRIO = ...
local API = PRIO.API
PRIO.specs = PRIO.specs or {}

local FURY = (Enum and Enum.PowerType and Enum.PowerType.Fury) or 17

-- Verified 12.2.0 castable IDs (from /prio tracked all).
local ID_CHAOS_STRIKE      = 162794   -- Essential (overrides to Annihilation in Meta)
local ID_BLADE_DANCE       = 188499   -- Essential (overrides to Death Sweep in Meta)
local ID_IMMOLATION_AURA   = 258920   -- Essential + TrackedBuff
local ID_EYE_BEAM          = 198013   -- Essential (40s base, -5s w/ 12.2 2pc)
local ID_THROW_GLAIVE      = 185123   -- Essential (overrides to Reaver's Glaive on Aldrachi)
local ID_FEL_RUSH          = 195072   -- Essential (2 charges)
local ID_FELBLADE          = 232893   -- Utility (Fury generator)
local ID_VENGEFUL_RETREAT  = 198793   -- Utility (Initiative trigger)
local ID_THE_HUNT          = 370965   -- Essential (90s CD)
local ID_METAMORPHOSIS     = 191427   -- Essential (120s CD; linked buff 162264)
local ID_ESSENCE_BREAK     = 258860   -- Essential (40s CD)

-- TrackedBuff / TrackedBar aura IDs from /prio tracked all.
local ID_META_BUFF         = 162264   -- Metamorphosis (#191427 linked=162264)
local ID_INERTIA           = 427641   -- Inertia (TrackedBar #427640 linked=427641)
local ID_UNBOUND_CHAOS     = 347462   -- Unbound Chaos (#347461 linked=347462)
local ID_INITIATIVE        = 391215   -- Initiative (TrackedBar #388108 linked=391215)
local ID_EXERGY            = 208628   -- Exergy (#206476 linked=208628)
local ID_FURIOUS_GAZE      = 343312   -- Furious Gaze (#343311 linked=343312)
local ID_CHAOS_THEORY      = 390195   -- Chaos Theory (#389687 linked=390195)
-- Aldrachi Reaver
local ID_ART_OF_GLAIVE     = 442290   -- Aldrachi keystone (linked buff 444661)
local ID_ART_OF_GLAIVE_BUF = 444661   -- Art of the Glaive / Reaver's Glaive ready
local ID_THRILL_OF_FIGHT   = 442688   -- Thrill of the Fight (TrackedBar #442686 linked=442688)
local ID_REAVERS_MARK      = 442624   -- Reaver's Mark (#442679 linked=442624)
local ID_GLAIVE_FLURRY     = 442435   -- Glaive Flurry (#442718 linked=442435)
-- Fel-Scarred
local ID_DEMONSURGE        = 452416   -- Demonsurge (#452402 linked=452416)
local ID_STUDENT_SUFFER    = 453239   -- Student of Suffering (#452412 linked=453239)
local ID_MONSTER_RISING    = 452550   -- Monster Rising (#452414 linked=452550)

-- Condition builders -----------------------------------------------------------
local function OR(...)     return { op = "or",  clauses = { ... } } end
local function buffUp(id)  return { type = "buffActive", spell = id } end
local function glow(id)    return { type = "glowing",    spell = id } end
local function preset(k)   return { type = "preset:" .. k } end

--------------------------------------------------------------------------------
-- ALDRACHI REAVER (rough-in ST / AoE — tune in /prio options once 12.2 settles)
--------------------------------------------------------------------------------
local aldrachi_st = {
    { spell = "TheHunt" },
    { spell = "ThrowGlaive",   cond = preset("reaversGlaive") },
    { spell = "EyeBeam" },
    { spell = "EssenceBreak" },
    { spell = "Metamorphosis" },
    { spell = "BladeDance" },
    { spell = "ImmolationAura" },
    { spell = "Felblade" },
    { spell = "ChaosStrike" },
    { spell = "ThrowGlaive" },
}

local aldrachi_aoe = {
    { spell = "TheHunt" },
    { spell = "ThrowGlaive",   cond = preset("reaversGlaive") },
    { spell = "EyeBeam" },
    { spell = "EssenceBreak" },
    { spell = "Metamorphosis" },
    { spell = "BladeDance" },
    { spell = "ImmolationAura" },
    { spell = "FelRush",       cond = preset("unboundChaos") },
    { spell = "Felblade" },
    { spell = "ChaosStrike" },
    { spell = "ThrowGlaive" },
}

--------------------------------------------------------------------------------
-- FEL-SCARRED (rough-in ST / AoE — tune in /prio options once 12.2 settles)
--------------------------------------------------------------------------------
local felscarred_st = {
    { spell = "ImmolationAura" },
    { spell = "TheHunt" },
    { spell = "EyeBeam" },
    { spell = "EssenceBreak" },
    { spell = "Metamorphosis" },
    { spell = "BladeDance" },
    { spell = "Felblade" },
    { spell = "ChaosStrike" },
    { spell = "ThrowGlaive" },
}

local felscarred_aoe = {
    { spell = "ImmolationAura" },
    { spell = "TheHunt" },
    { spell = "EyeBeam" },
    { spell = "EssenceBreak" },
    { spell = "Metamorphosis" },
    { spell = "BladeDance" },
    { spell = "FelRush",       cond = preset("unboundChaos") },
    { spell = "Felblade" },
    { spell = "ChaosStrike" },
    { spell = "ThrowGlaive" },
}

local heroLists = {
    aldrachi   = { st = aldrachi_st,   aoe = aldrachi_aoe },
    felscarred = { st = felscarred_st, aoe = felscarred_aoe },
}

local function activeHero()
    if API and API.IsKnownStrict and API.IsKnownStrict(ID_ART_OF_GLAIVE) then
        return "aldrachi"
    end
    return "felscarred"
end

local spec = {
    key             = "DEMONHUNTER_HAVOC",
    label           = "Havoc",
    className       = "Demon Hunter",
    specID          = 577,
    resource        = FURY,
    resourceLabel   = "Fury",
    maelstromMax    = 120,
    softPowerUsable = true,
    defaultsRevision = 1,

    cleaveAt = 2,
    aoeAt    = 2,
    modes = {
        { value = "st",  text = "ST" },
        { value = "aoe", text = "AoE" },
    },

    activeHero        = activeHero,
    priorityByVariant = heroLists,
    priorityVariants  = {
        { key = "aldrachi",   label = "Aldrachi Reaver" },
        { key = "felscarred", label = "Fel-Scarred" },
    },

    condHide = { resourceMin = true, resourceMax = true, resourceEq = true },

    spells = {
        ChaosStrike     = ID_CHAOS_STRIKE,
        BladeDance      = ID_BLADE_DANCE,
        ImmolationAura  = ID_IMMOLATION_AURA,
        EyeBeam         = ID_EYE_BEAM,
        ThrowGlaive     = ID_THROW_GLAIVE,
        FelRush         = ID_FEL_RUSH,
        Felblade        = ID_FELBLADE,
        VengefulRetreat = ID_VENGEFUL_RETREAT,
        TheHunt         = ID_THE_HUNT,
        Metamorphosis   = ID_METAMORPHOSIS,
        EssenceBreak    = ID_ESSENCE_BREAK,
    },

    pickable = {
        "Metamorphosis", "EyeBeam", "EssenceBreak", "TheHunt",
        "BladeDance", "ImmolationAura", "ChaosStrike", "Felblade",
        "ThrowGlaive", "FelRush", "VengefulRetreat",
    },

    auras = {
        Metamorphosis      = ID_META_BUFF,
        ImmolationAura     = ID_IMMOLATION_AURA,
        Inertia            = ID_INERTIA,
        UnboundChaos       = ID_UNBOUND_CHAOS,
        Initiative         = ID_INITIATIVE,
        Exergy             = ID_EXERGY,
        FuriousGaze        = ID_FURIOUS_GAZE,
        ChaosTheory        = ID_CHAOS_THEORY,
        ArtOfTheGlaive     = ID_ART_OF_GLAIVE_BUF,
        ThrillOfTheFight   = ID_THRILL_OF_FIGHT,
        ReaversMark        = ID_REAVERS_MARK,
        GlaiveFlurry       = ID_GLAIVE_FLURRY,
        Demonsurge         = ID_DEMONSURGE,
        StudentOfSuffering = ID_STUDENT_SUFFER,
        MonsterRising      = ID_MONSTER_RISING,
    },

    condPresets = {
        { key = "metaUp",        label = "Metamorphosis active",
          clause = buffUp(ID_META_BUFF) },
        { key = "reaversGlaive", label = "Reaver's Glaive ready (Aldrachi)",
          clause = OR(buffUp(ID_ART_OF_GLAIVE_BUF), glow(ID_THROW_GLAIVE)) },
        { key = "inertiaUp",     label = "Inertia active",
          clause = buffUp(ID_INERTIA) },
        { key = "unboundChaos",  label = "Unbound Chaos active",
          clause = OR(buffUp(ID_UNBOUND_CHAOS), glow(ID_FEL_RUSH)) },
        { key = "initiativeUp",  label = "Initiative active",
          clause = buffUp(ID_INITIATIVE) },
        { key = "thrillUp",      label = "Thrill of the Fight active",
          clause = buffUp(ID_THRILL_OF_FIGHT) },
        { key = "demonsurgeUp",  label = "Demonsurge active (Fel-Scarred)",
          clause = buffUp(ID_DEMONSURGE) },
    },

    setup = {
        { kind = "trackedAura", label = "Metamorphosis tracked", spell = ID_META_BUFF,
          hint = "Keep Metamorphosis in Tracked Buffs." },
        { kind = "trackedAura", label = "Art of the Glaive tracked (Aldrachi)", spell = ID_ART_OF_GLAIVE_BUF, optional = true,
          hint = "Aldrachi Reaver: track Art of the Glaive in Tracked Buffs for Reaver's Glaive procs." },
        { kind = "trackedAura", label = "Inertia tracked", spell = ID_INERTIA, optional = true,
          hint = "Track Inertia in Tracked Bars / Buffs." },
        { kind = "trackedAura", label = "Unbound Chaos tracked", spell = ID_UNBOUND_CHAOS, optional = true,
          hint = "Track Unbound Chaos in Tracked Buffs for empowered Fel Rush." },
        { kind = "trackedAura", label = "Demonsurge tracked (Fel-Scarred)", spell = ID_DEMONSURGE, optional = true,
          hint = "Fel-Scarred: track Demonsurge in Tracked Buffs." },
    },

    precombat = {},

    fillers = {
        [ID_CHAOS_STRIKE] = true,
    },

    overrideReads   = true,
    overrideDisplay = true,
    timeAwareQueue  = true,

    chargeTrack = {
        FelRush = { max = 2, recharge = 10 },
    },
    cooldownTrack = {
        EyeBeam       = { base = 40 },
        EssenceBreak  = { base = 40 },
        BladeDance    = { base = 9, hasted = true },
        ImmolationAura = { base = 30 },
        TheHunt       = { base = 90 },
        Metamorphosis = { base = 120 },
    },

    spellEffects = {
        Metamorphosis  = { grant   = { ID_META_BUFF } },
        EyeBeam        = { grant   = { ID_META_BUFF } },
        ImmolationAura = { grant   = { ID_IMMOLATION_AURA } },
        FelRush        = { consume = { ID_UNBOUND_CHAOS } },
    },

    assumeOnCast = {
        Metamorphosis = { aura = ID_META_BUFF, dur = 20 },
        EyeBeam       = { aura = ID_META_BUFF, dur = 6 },
    },

    flash = {
        ThrowGlaive = preset("reaversGlaive"),
        FelRush     = preset("unboundChaos"),
    },

    debug = {
        { label = "Metamorphosis",        kind = "buff",    spell = ID_META_BUFF },
        { label = "Art of the Glaive",    kind = "buff",    spell = ID_ART_OF_GLAIVE_BUF },
        { label = "Inertia",              kind = "buff",    spell = ID_INERTIA },
        { label = "Unbound Chaos",        kind = "buff",    spell = ID_UNBOUND_CHAOS },
        { label = "Thrill of the Fight",  kind = "buff",    spell = ID_THRILL_OF_FIGHT },
        { label = "Demonsurge",           kind = "buff",    spell = ID_DEMONSURGE },
        { label = "Fel Rush charges",     kind = "charges", key = "FelRush" },
    },

    rotationDebug = {
        { label = "Fury",                 kind = "resource" },
        { label = "Throw Glaive glow",    kind = "glow",    spell = ID_THROW_GLAIVE },
        { label = "Fel Rush glow",        kind = "glow",    spell = ID_FEL_RUSH },
        { label = "Metamorphosis",        kind = "buff",    spell = ID_META_BUFF },
        { label = "Art of the Glaive",    kind = "buff",    spell = ID_ART_OF_GLAIVE_BUF },
        { label = "Inertia",              kind = "buff",    spell = ID_INERTIA },
        { label = "Unbound Chaos",        kind = "buff",    spell = ID_UNBOUND_CHAOS },
        { label = "Demonsurge",           kind = "buff",    spell = ID_DEMONSURGE },
    },
}

spec.priority = setmetatable({}, {
    __index = function(_, mode)
        local h = heroLists[activeHero()] or heroLists.aldrachi
        return h[mode] or h.st
    end,
})

PRIO.specs[spec.specID] = spec
