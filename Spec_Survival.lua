-- Spec_Survival.lua ------------------------------------------------------------
-- Survival Hunter (spec 255), patch 12.2 (Midnight PTR).
-- BOTH hero trees scaffolded: Pack Leader and Sentinel.
--
-- SIGNAL REALITY (from /prio tracked all on 12.2.0):
--   * FOCUS is SECRET in combat (same as BM / MM) -> `softPowerUsable = true`
--     so spenders show dimmed when unaffordable rather than collapsing.
--   * Core Midnight Survival signals live cleanly in TrackedBuff / TrackedBar:
--       - Tip of the Spear (260286), Raptor Swipe! (1273155), Mongoose Fury (259388)
--       - Wildfire Bomb debuff (1253171), Takedown (1250646)
--       - Pack Leader: Howl of the Pack Leader (471876 / KC glow)
--       - Sentinel: Sentinel's Mark (1253601), Moonlight Chakram (1264902)
--   * 12.2 TIER SET (Trappings of the Lightless Tracker):
--       - 2pc: Boomstick & Takedown +30% dmg and inflict Twilight Rot (1327054,
--         16s DoT, TrackedBar).
--       - 4pc: Kill Command +50% dmg; Raptor Swipe spreads Twilight Rot; KC /
--         Raptor Swipe into Twilight Rot cleave Shadow damage to up to 5 nearby.
--------------------------------------------------------------------------------

local ADDON, PRIO = ...
local API = PRIO.API
PRIO.specs = PRIO.specs or {}

local FOCUS = (Enum and Enum.PowerType and Enum.PowerType.Focus) or 2

-- Verified 12.2.0 IDs (from /prio tracked all).
local ID_RAPTOR_STRIKE     = 186270   -- Raptor Strike (Essential; overrides to Mongoose Bite / Raptor Swipe)
local ID_KILL_COMMAND      = 259489   -- Kill Command (Essential; Focus + Tip of the Spear generator)
local ID_WILDFIRE_BOMB     = 259495   -- Wildfire Bomb (Essential; 2 charges)
local ID_TAKEDOWN          = 1250646  -- Takedown (Essential + TrackedBar; applies Twilight Rot w/ 2pc)
local ID_BOOMSTICK         = 1261193  -- Boomstick (Essential; applies Twilight Rot w/ 2pc)
local ID_MOONLIGHT_CHAKRAM = 1264902  -- Moonlight Chakram (Sentinel, #1264902 linked=1264946)
local ID_HUNTERS_MARK      = 257284   -- Hunter's Mark

-- TrackedBuff / TrackedBar aura IDs from /prio tracked all.
local ID_TIP_OF_SPEAR      = 260286   -- Tip of the Spear (#260285 linked=260286)
local ID_RAPTOR_SWIPE      = 1273155  -- Raptor Swipe! (#1259003 linked=1273155 / 1275630)
local ID_MONGOOSE_FURY     = 259388   -- Mongoose Fury (TrackedBar #1252708 linked=259388)
local ID_WFB_DEBUFF        = 1253171  -- Wildfire Bomb debuff (TrackedBar #269747 linked=1253171)
local ID_HOWL              = 471876   -- Howl of the Pack Leader (Pack Leader keystone, linked=471877)
local ID_SENTINEL_MARK     = 1253601  -- Sentinel's Mark (Sentinel, #1253599 linked=1253601)
local ID_WILDFIRE_IMBUE    = 1252947  -- Wildfire Imbuement (#1252943 linked=1252947)
local ID_GRENADE_JUGGLER   = 470488   -- Grenade Juggler (#459843 linked=470488)
local ID_SIC_EM            = 1253138  -- Sic 'Em (#1253137 linked=1253138)
local ID_WALLOP            = 1252741  -- Wallop (#1252738 linked=1252741)
local ID_BLOODSEEKER       = 260249   -- Bloodseeker (#260248 linked=260249)
local ID_TWILIGHT_ROT      = 1327054  -- Twilight Rot (12.2 2pc/4pc target debuff, 16s; TrackedBar #1327054 linked=1327237)

-- Condition builders -----------------------------------------------------------
local function OR(...)         return { op = "or",  clauses = { ... } } end
local function buffUp(id)      return { type = "buffActive",    spell = id } end
local function debuffDown(id)  return { type = "debuffMissing", spell = id } end
local function glow(id)        return { type = "glowing",       spell = id } end
local function chargesMin(n)   return { type = "chargesMin",    v = n } end
local function petMissing()    return { type = "petMissing" } end
local function petDead()       return { type = "petDead" } end
local function preset(k)       return { type = "preset:" .. k } end

--------------------------------------------------------------------------------
-- PACK LEADER (rough-in ST / AoE — tune in /prio options once 12.2 settles)
--------------------------------------------------------------------------------
local pl_st = {
    { spell = "CallPet",      cond = petMissing() },
    { spell = "RevivePet",    cond = petDead() },
    { spell = "HuntersMark",  cond = debuffDown(ID_HUNTERS_MARK) },
    { spell = "Takedown" },
    { spell = "Boomstick" },
    { spell = "WildfireBomb", cond = chargesMin(2) },
    { spell = "KillCommand",  cond = preset("howlReady") },
    { spell = "WildfireBomb" },
    { spell = "RaptorStrike", cond = preset("raptorSwipe") },
    { spell = "KillCommand" },
    { spell = "RaptorStrike" },
}

local pl_aoe = {
    { spell = "CallPet",      cond = petMissing() },
    { spell = "RevivePet",    cond = petDead() },
    { spell = "HuntersMark",  cond = debuffDown(ID_HUNTERS_MARK) },
    { spell = "Takedown" },
    { spell = "Boomstick" },
    { spell = "WildfireBomb" },
    { spell = "RaptorStrike", cond = preset("raptorSwipe") },
    { spell = "KillCommand",  cond = preset("howlReady") },
    { spell = "KillCommand" },
    { spell = "RaptorStrike" },
}

--------------------------------------------------------------------------------
-- SENTINEL (rough-in ST / AoE — tune in /prio options once 12.2 settles)
--------------------------------------------------------------------------------
local sent_st = {
    { spell = "CallPet",          cond = petMissing() },
    { spell = "RevivePet",        cond = petDead() },
    { spell = "HuntersMark",      cond = debuffDown(ID_HUNTERS_MARK) },
    { spell = "Takedown" },
    { spell = "Boomstick" },
    { spell = "MoonlightChakram" },
    { spell = "WildfireBomb",     cond = chargesMin(2) },
    { spell = "WildfireBomb" },
    { spell = "RaptorStrike",     cond = preset("raptorSwipe") },
    { spell = "KillCommand" },
    { spell = "RaptorStrike" },
}

local sent_aoe = {
    { spell = "CallPet",          cond = petMissing() },
    { spell = "RevivePet",        cond = petDead() },
    { spell = "HuntersMark",      cond = debuffDown(ID_HUNTERS_MARK) },
    { spell = "Takedown" },
    { spell = "Boomstick" },
    { spell = "MoonlightChakram" },
    { spell = "WildfireBomb" },
    { spell = "RaptorStrike",     cond = preset("raptorSwipe") },
    { spell = "KillCommand" },
    { spell = "RaptorStrike" },
}

local heroLists = {
    pack_leader = { st = pl_st,   aoe = pl_aoe },
    sentinel    = { st = sent_st, aoe = sent_aoe },
}

local function activeHero()
    if API and API.IsKnownStrict and API.IsKnownStrict(ID_HOWL) then
        return "pack_leader"
    end
    return "sentinel"
end

local spec = {
    key           = "HUNTER_SURVIVAL",
    label         = "Survival",
    className     = "Hunter",
    specID        = 255,
    resource      = FOCUS,
    resourceLabel = "Focus",
    maelstromMax  = 100,
    softPowerUsable = true,
    defaultsRevision = 1,

    cleaveAt = 2,
    aoeAt    = 2,
    modes = {
        { value = "st",  text = "ST" },
        { value = "aoe", text = "AoE" },
    },

    condTags = { pet = true },

    activeHero        = activeHero,
    priorityByVariant = heroLists,
    priorityVariants  = {
        { key = "pack_leader", label = "Pack Leader" },
        { key = "sentinel",    label = "Sentinel" },
    },

    spells = {
        RaptorStrike     = ID_RAPTOR_STRIKE,
        KillCommand      = ID_KILL_COMMAND,
        WildfireBomb     = ID_WILDFIRE_BOMB,
        Takedown         = ID_TAKEDOWN,
        Boomstick        = ID_BOOMSTICK,
        MoonlightChakram = ID_MOONLIGHT_CHAKRAM,
        HuntersMark      = ID_HUNTERS_MARK,
        CallPet          = 883,
        RevivePet        = 982,
        MendPet          = 136,
    },

    pickable = {
        "Takedown", "Boomstick", "MoonlightChakram", "WildfireBomb",
        "KillCommand", "RaptorStrike", "HuntersMark",
        "CallPet", "RevivePet", "MendPet",
    },

    auras = {
        TipOfTheSpear     = ID_TIP_OF_SPEAR,
        RaptorSwipe       = ID_RAPTOR_SWIPE,
        MongooseFury      = ID_MONGOOSE_FURY,
        WildfireBomb      = ID_WFB_DEBUFF,
        Takedown          = ID_TAKEDOWN,
        Howl              = ID_HOWL,
        SentinelsMark     = ID_SENTINEL_MARK,
        WildfireImbuement = ID_WILDFIRE_IMBUE,
        GrenadeJuggler    = ID_GRENADE_JUGGLER,
        SicEm             = ID_SIC_EM,
        Wallop            = ID_WALLOP,
        Bloodseeker       = ID_BLOODSEEKER,
        TwilightRot       = ID_TWILIGHT_ROT,
        HuntersMark       = ID_HUNTERS_MARK,
    },

    condPresets = {
        { key = "tipOfSpear",    label = "Tip of the Spear active",
          clause = buffUp(ID_TIP_OF_SPEAR) },
        { key = "raptorSwipe",   label = "Raptor Swipe! proc",
          clause = OR(buffUp(ID_RAPTOR_SWIPE), glow(ID_RAPTOR_STRIKE)) },
        { key = "howlReady",     label = "Howl ready (KC glow)",
          clause = glow(ID_KILL_COMMAND) },
        { key = "takedownUp",    label = "Takedown active",
          clause = buffUp(ID_TAKEDOWN) },
        { key = "mongooseFury",  label = "Mongoose Fury active",
          clause = buffUp(ID_MONGOOSE_FURY) },
        { key = "sentinelsMark", label = "Sentinel's Mark on target",
          clause = buffUp(ID_SENTINEL_MARK) },
        { key = "twilightRot",   label = "Twilight Rot on target (12.2 2pc)",
          clause = buffUp(ID_TWILIGHT_ROT) },
    },

    setup = {
        { kind = "trackedAura", label = "Tip of the Spear tracked", spell = ID_TIP_OF_SPEAR,
          hint = "Keep Tip of the Spear in Tracked Buffs." },
        { kind = "trackedAura", label = "Raptor Swipe! tracked", spell = ID_RAPTOR_SWIPE, optional = true,
          hint = "Track Raptor Swipe! in Tracked Buffs (PRIO also reads the Raptor Strike glow)." },
        { kind = "trackedAura", label = "Takedown tracked", spell = ID_TAKEDOWN, optional = true,
          hint = "Track Takedown in Tracked Bars for burst-window conditions." },
        { kind = "trackedAura", label = "Wildfire Bomb tracked", spell = ID_WFB_DEBUFF, optional = true,
          hint = "Track Wildfire Bomb in Tracked Bars." },
        { kind = "trackedAura", label = "Twilight Rot tracked (12.2 2pc/4pc)", spell = ID_TWILIGHT_ROT, optional = true,
          hint = "12.2 2-set/4-set: track Twilight Rot (Tracked Bars, 16s DoT from Boomstick & Takedown)." },
        { kind = "trackedAura", label = "Hunter's Mark tracked", spell = ID_HUNTERS_MARK,
          hint = "Track Hunter's Mark so PRIO reapplies it on target swaps." },
    },

    precombat = {
        { spell = "HuntersMark", aura = ID_HUNTERS_MARK },
    },

    fillers = {
        [ID_RAPTOR_STRIKE] = true,
    },

    overrideReads   = true,
    overrideDisplay = true,
    timeAwareQueue  = true,

    chargeTrack = {
        WildfireBomb = { max = 2, recharge = 18, hasted = true },
    },
    cooldownTrack = {
        KillCommand = { base = 6, hasted = true },
        Takedown    = { base = 90 },
        Boomstick   = { base = 45 },
    },

    auraDurations = {
        Takedown  = { spell = ID_TWILIGHT_ROT, base = 16 },
        Boomstick = { spell = ID_TWILIGHT_ROT, base = 16 },
    },

    spellEffects = {
        KillCommand  = { grant   = { ID_TIP_OF_SPEAR } },
        Takedown     = { grant   = { ID_TAKEDOWN, ID_TWILIGHT_ROT } },
        Boomstick    = { grant   = { ID_TWILIGHT_ROT } },
        WildfireBomb = { grant   = { ID_WFB_DEBUFF } },
    },

    assumeOnCast = {
        Takedown  = { aura = ID_TWILIGHT_ROT, dur = 4 },
        Boomstick = { aura = ID_TWILIGHT_ROT, dur = 4 },
    },

    flash = {
        RaptorStrike = preset("raptorSwipe"),
        KillCommand  = preset("howlReady"),
    },

    debug = {
        { label = "Tip of the Spear",      kind = "buff",    spell = ID_TIP_OF_SPEAR },
        { label = "Raptor Swipe!",         kind = "buff",    spell = ID_RAPTOR_SWIPE },
        { label = "Mongoose Fury",         kind = "buff",    spell = ID_MONGOOSE_FURY },
        { label = "Takedown",              kind = "buff",    spell = ID_TAKEDOWN },
        { label = "Wildfire Bomb (t)",     kind = "buff",    spell = ID_WFB_DEBUFF },
        { label = "Twilight Rot (2pc)",    kind = "buff",    spell = ID_TWILIGHT_ROT },
        { label = "Wildfire Bomb charges", kind = "charges", key = "WildfireBomb" },
    },

    rotationDebug = {
        { label = "Focus",                 kind = "resource" },
        { label = "Kill Command glow",     kind = "glow",    spell = ID_KILL_COMMAND },
        { label = "Raptor Strike glow",    kind = "glow",    spell = ID_RAPTOR_STRIKE },
        { label = "Wildfire Bomb charges", kind = "charges", key = "WildfireBomb" },
        { label = "Tip of the Spear",      kind = "buff",    spell = ID_TIP_OF_SPEAR },
        { label = "Raptor Swipe!",         kind = "buff",    spell = ID_RAPTOR_SWIPE },
        { label = "Takedown",              kind = "buff",    spell = ID_TAKEDOWN },
        { label = "Twilight Rot (2pc)",    kind = "buff",    spell = ID_TWILIGHT_ROT },
    },
}

spec.priority = setmetatable({}, {
    __index = function(_, mode)
        local h = heroLists[activeHero()] or heroLists.pack_leader
        return h[mode] or h.st
    end,
})

PRIO.specs[spec.specID] = spec
