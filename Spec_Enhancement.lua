-- Spec_Enhancement.lua ---------------------------------------------------------
-- Enhancement Shaman (spec 263), patch 12.2 (Midnight PTR).
-- BOTH hero trees scaffolded: Stormbringer and Totemic.
--
-- SIGNAL REALITY (verified from /prio tracked all on 12.2.0):
--   * MAELSTROM WEAPON (344179, CDM #187880) is a stacking buff (0-10); stack
--     count is secret in combat, so spenders gate on buff presence / proc glows.
--   * OVERRIDES (`overrideReads` + `overrideDisplay`):
--       - Stormstrike (17364) -> Windstrike (115356) during Ascendance
--       - Flame Shock (470411) -> Voltaic Blaze (470057)
--       - Lightning Bolt (188196) -> Tempest (454009) when Tempest (454015) procs
--   * 12.2 TIER SET (Echoes of the Radiant Song):
--       - 2pc: Flametongue Weapon -> Shadowflame Weapon; Lava Lash can erupt
--         Void Flames (cleave).
--       - 4pc: Void Flames resets Stormstrike & Lava Lash cooldowns and grants
--         Elemental Infusion (1325669, linked=1327685: +45% SS/LL dmg for 8s).
--------------------------------------------------------------------------------

local ADDON, PRIO = ...
local API = PRIO.API
PRIO.specs = PRIO.specs or {}

local MANA = (Enum and Enum.PowerType and Enum.PowerType.Mana) or 0

-- Verified 12.2.0 castable IDs (from /prio tracked all).
local ID_STORMSTRIKE       = 17364    -- Essential (overrides to Windstrike 115356)
local ID_WINDSTRIKE        = 115356   -- Ascendance override of Stormstrike
local ID_LAVA_LASH         = 60103    -- Essential
local ID_FLAME_SHOCK       = 470411   -- Essential + TrackedBuff (override=470057 Voltaic Blaze)
local ID_VOLTAIC_BLAZE     = 470057   -- Override of Flame Shock
local ID_CRASH_LIGHTNING   = 187874   -- Essential + TrackedBuff (linked=187878 / 1252415)
local ID_SUNDERING         = 197214   -- Essential
local ID_SURGING_TOTEM     = 444995   -- Essential + TrackedBar (Totemic keystone)
local ID_DOOM_WINDS        = 384352   -- Essential (linked buff 466772)
local ID_ASCENDANCE        = 114051   -- TrackedBar #114051
local ID_LIGHTNING_BOLT    = 188196   -- Essential (overrides to Tempest)
local ID_CHAIN_LIGHTNING   = 188443   -- Essential
local ID_TEMPEST           = 454009   -- Stormbringer override of Lightning Bolt
local ID_PRIMORDIAL_STORM  = 1218047  -- Stormbringer spender (linked=1218125)
local ID_FROST_SHOCK       = 196840   -- Utility + TrackedBuff
local ID_LIGHTNING_SHIELD  = 192106   -- Pre-combat
local ID_SKYFURY           = 462854   -- Pre-combat

-- Verified TrackedBuff / TrackedBar aura IDs from /prio tracked all.
local ID_MAELSTROM_WEAPON  = 344179   -- Maelstrom Weapon (#187880 linked=344179)
local ID_HOT_HAND          = 215785   -- Hot Hand (TrackedBuff/Bar #201900 linked=215785)
local ID_DOOM_WINDS_BUFF   = 466772   -- Doom Winds (#384352 linked=466772)
local ID_CRASH_BUFF        = 187878   -- Crash Lightning cleave buff (#187874 linked=187878)
local ID_TEMPEST_BUFF      = 454015   -- Tempest ready (#454015)
local ID_PRIM_STORM_BUFF   = 1218125  -- Primordial Storm (#1218047 linked=1218125)
local ID_ARC_DISCHARGE     = 470532   -- Arc Discharge (Stormbringer, #455096 linked=470532)
local ID_STORMBLAST        = 470466   -- Stormblast (#319930 linked=470466)
local ID_CONVERGING_STORMS = 198300   -- Converging Storms (#384363 linked=198300)
local ID_WHIRLING_FIRE     = 453405   -- Whirling Fire (Totemic, #445024 linked=453405)
local ID_WHIRLING_AIR      = 453409   -- Whirling Air (Totemic, #445024 linked=453409)
local ID_WHIRLING_EARTH    = 453406   -- Whirling Earth (Totemic, #445024 linked=453406)
local ID_ELE_INFUSION      = 1325669  -- Elemental Infusion (12.2 4pc: +45% SS/LL dmg for 8s; linked=1327685)

-- Condition builders -----------------------------------------------------------
local function OR(...)         return { op = "or",  clauses = { ... } } end
local function buffUp(id)      return { type = "buffActive",  spell = id } end
local function buffDown(id)    return { type = "buffMissing", spell = id } end
local function refreshable(id) return { type = "refreshable", spell = id } end
local function glow(id)        return { type = "glowing",     spell = id } end
local function preset(k)       return { type = "preset:" .. k } end

--------------------------------------------------------------------------------
-- STORMBRINGER (rough-in ST / AoE — tune in /prio options once 12.2 settles)
--------------------------------------------------------------------------------
local sb_st = {
    { spell = "DoomWinds" },
    { spell = "Ascendance" },
    { spell = "FlameShock",      ignoreCD = true, cond = OR(buffDown(ID_FLAME_SHOCK), refreshable(ID_FLAME_SHOCK)) },
    { spell = "Sundering" },
    { spell = "LavaLash",        cond = preset("hotHand") },
    { spell = "LightningBolt",   cond = preset("tempestUp") },
    { spell = "Stormstrike" },
    { spell = "LavaLash" },
    { spell = "CrashLightning" },
    { spell = "LightningBolt",   cond = preset("maelstromWeapon") },
    { spell = "FrostShock" },
}

local sb_aoe = {
    { spell = "DoomWinds" },
    { spell = "Ascendance" },
    { spell = "CrashLightning",  cond = buffDown(ID_CRASH_BUFF) },
    { spell = "Sundering" },
    { spell = "FlameShock",      ignoreCD = true, cond = buffDown(ID_FLAME_SHOCK) },
    { spell = "LightningBolt",   cond = preset("tempestUp") },
    { spell = "ChainLightning",  cond = preset("maelstromWeapon") },
    { spell = "LavaLash",        cond = preset("hotHand") },
    { spell = "Stormstrike" },
    { spell = "CrashLightning" },
    { spell = "LavaLash" },
    { spell = "FrostShock" },
}

--------------------------------------------------------------------------------
-- TOTEMIC (rough-in ST / AoE — tune in /prio options once 12.2 settles)
--------------------------------------------------------------------------------
local tot_st = {
    { spell = "SurgingTotem" },
    { spell = "DoomWinds" },
    { spell = "Ascendance" },
    { spell = "FlameShock",      ignoreCD = true, cond = OR(buffDown(ID_FLAME_SHOCK), refreshable(ID_FLAME_SHOCK)) },
    { spell = "Sundering" },
    { spell = "LavaLash",        cond = preset("hotHand") },
    { spell = "LavaLash" },
    { spell = "Stormstrike" },
    { spell = "CrashLightning" },
    { spell = "LightningBolt",   cond = preset("maelstromWeapon") },
    { spell = "FrostShock" },
}

local tot_aoe = {
    { spell = "SurgingTotem" },
    { spell = "DoomWinds" },
    { spell = "Ascendance" },
    { spell = "CrashLightning",  cond = buffDown(ID_CRASH_BUFF) },
    { spell = "Sundering" },
    { spell = "FlameShock",      ignoreCD = true, cond = buffDown(ID_FLAME_SHOCK) },
    { spell = "LavaLash",        cond = preset("hotHand") },
    { spell = "ChainLightning",  cond = preset("maelstromWeapon") },
    { spell = "LavaLash" },
    { spell = "Stormstrike" },
    { spell = "CrashLightning" },
    { spell = "FrostShock" },
}

local heroLists = {
    stormbringer = { st = sb_st,  aoe = sb_aoe },
    totemic      = { st = tot_st, aoe = tot_aoe },
}

local function activeHero()
    if API and API.IsKnownStrict and API.IsKnownStrict(ID_SURGING_TOTEM) then
        return "totemic"
    end
    return "stormbringer"
end

local spec = {
    key           = "SHAMAN_ENHANCEMENT",
    label         = "Enhancement",
    className     = "Shaman",
    specID        = 263,
    resource      = MANA,
    resourceLabel = "Maelstrom Wpn",
    defaultsRevision = 2,

    cleaveAt = 2,
    aoeAt    = 2,
    modes = {
        { value = "st",  text = "ST" },
        { value = "aoe", text = "AoE" },
    },

    activeHero        = activeHero,
    priorityByVariant = heroLists,
    priorityVariants  = {
        { key = "stormbringer", label = "Stormbringer" },
        { key = "totemic",      label = "Totemic" },
    },

    usesPandemic = true,
    condHide = { resourceMin = true, resourceMax = true, resourceEq = true },

    spells = {
        Stormstrike     = ID_STORMSTRIKE,
        Windstrike      = ID_WINDSTRIKE,
        LavaLash        = ID_LAVA_LASH,
        FlameShock      = ID_FLAME_SHOCK,
        VoltaicBlaze    = ID_VOLTAIC_BLAZE,
        CrashLightning  = ID_CRASH_LIGHTNING,
        Sundering       = ID_SUNDERING,
        SurgingTotem    = ID_SURGING_TOTEM,
        DoomWinds       = ID_DOOM_WINDS,
        Ascendance      = ID_ASCENDANCE,
        LightningBolt   = ID_LIGHTNING_BOLT,
        ChainLightning  = ID_CHAIN_LIGHTNING,
        Tempest         = ID_TEMPEST,
        PrimordialStorm = ID_PRIMORDIAL_STORM,
        FrostShock      = ID_FROST_SHOCK,
        LightningShield = ID_LIGHTNING_SHIELD,
        Skyfury         = ID_SKYFURY,
    },

    pickable = {
        "SurgingTotem", "DoomWinds", "Ascendance", "Sundering",
        "FlameShock", "VoltaicBlaze", "Stormstrike", "LavaLash",
        "CrashLightning", "Tempest", "PrimordialStorm",
        "LightningBolt", "ChainLightning", "FrostShock",
    },

    auras = {
        MaelstromWeapon   = ID_MAELSTROM_WEAPON,
        HotHand           = ID_HOT_HAND,
        DoomWinds         = ID_DOOM_WINDS_BUFF,
        Ascendance        = ID_ASCENDANCE,
        CrashLightning    = ID_CRASH_BUFF,
        FlameShock        = ID_FLAME_SHOCK,
        Tempest           = ID_TEMPEST_BUFF,
        PrimordialStorm   = ID_PRIM_STORM_BUFF,
        SurgingTotem      = ID_SURGING_TOTEM,
        ArcDischarge      = ID_ARC_DISCHARGE,
        Stormblast        = ID_STORMBLAST,
        ConvergingStorms  = ID_CONVERGING_STORMS,
        WhirlingFire      = ID_WHIRLING_FIRE,
        WhirlingAir       = ID_WHIRLING_AIR,
        WhirlingEarth     = ID_WHIRLING_EARTH,
        ElementalInfusion = ID_ELE_INFUSION,
    },

    condPresets = {
        { key = "maelstromWeapon",   label = "Maelstrom Weapon active",
          clause = buffUp(ID_MAELSTROM_WEAPON) },
        { key = "hotHand",           label = "Hot Hand active (Lava Lash)",
          clause = OR(buffUp(ID_HOT_HAND), glow(ID_LAVA_LASH)) },
        { key = "doomWindsUp",       label = "Doom Winds active",
          clause = buffUp(ID_DOOM_WINDS_BUFF) },
        { key = "ascendanceUp",      label = "Ascendance active",
          clause = buffUp(ID_ASCENDANCE) },
        { key = "crashLightningUp",  label = "Crash Lightning cleave buff up",
          clause = buffUp(ID_CRASH_BUFF) },
        { key = "tempestUp",         label = "Tempest ready (Stormbringer)",
          clause = buffUp(ID_TEMPEST_BUFF) },
        { key = "primordialStormUp", label = "Primordial Storm ready",
          clause = buffUp(ID_PRIM_STORM_BUFF) },
        { key = "surgingTotemUp",    label = "Surging Totem active (Totemic)",
          clause = buffUp(ID_SURGING_TOTEM) },
        { key = "elementalInfusion", label = "Elemental Infusion up (12.2 4pc)",
          clause = buffUp(ID_ELE_INFUSION) },
    },

    setup = {
        { kind = "trackedAura", label = "Maelstrom Weapon tracked", spell = ID_MAELSTROM_WEAPON,
          hint = "Keep Maelstrom Weapon in Tracked Buffs so PRIO knows when spenders are ready." },
        { kind = "trackedAura", label = "Flame Shock tracked", spell = ID_FLAME_SHOCK,
          hint = "Keep Flame Shock in Tracked Buffs for DoT upkeep and pandemic." },
        { kind = "trackedAura", label = "Hot Hand tracked", spell = ID_HOT_HAND, optional = true,
          hint = "Track Hot Hand in Tracked Buffs / Bars for empowered Lava Lash." },
        { kind = "trackedAura", label = "Crash Lightning tracked", spell = ID_CRASH_BUFF, optional = true,
          hint = "Track Crash Lightning in Tracked Buffs for AoE cleave upkeep." },
        { kind = "trackedAura", label = "Tempest tracked (Stormbringer)", spell = ID_TEMPEST_BUFF, optional = true,
          hint = "Stormbringer: track Tempest in Tracked Buffs." },
        { kind = "trackedAura", label = "Surging Totem tracked (Totemic)", spell = ID_SURGING_TOTEM, optional = true,
          hint = "Totemic: track Surging Totem in Tracked Bars." },
        { kind = "trackedAura", label = "Elemental Infusion tracked (12.2 4pc)", spell = ID_ELE_INFUSION, optional = true,
          hint = "12.2 4-set: track Elemental Infusion (+45% Stormstrike / Lava Lash damage for 8s)." },
    },

    precombat = {
        { spell = "Skyfury",         aura = ID_SKYFURY },
        { spell = "LightningShield", aura = ID_LIGHTNING_SHIELD },
    },

    fillers = {
        [ID_FROST_SHOCK] = true,
    },

    overrideReads   = true,
    overrideDisplay = true,
    knownAlias = {
        [ID_WINDSTRIKE] = ID_STORMSTRIKE,
        [ID_TEMPEST]    = ID_LIGHTNING_BOLT,
    },
    keybindAlias = {
        [ID_WINDSTRIKE] = ID_STORMSTRIKE,
        [ID_TEMPEST]    = ID_LIGHTNING_BOLT,
    },

    timeAwareQueue = true,

    cooldownTrack = {
        DoomWinds    = { base = 60 },
        Ascendance   = { base = 180 },
        SurgingTotem = { base = 24 },
        Sundering    = { base = 40 },
    },

    spellEffects = {
        CrashLightning  = { grant   = { ID_CRASH_BUFF } },
        FlameShock      = { grant   = { ID_FLAME_SHOCK } },
        VoltaicBlaze    = { grant   = { ID_FLAME_SHOCK } },
        DoomWinds       = { grant   = { ID_DOOM_WINDS_BUFF } },
        Ascendance      = { grant   = { ID_ASCENDANCE } },
        SurgingTotem    = { grant   = { ID_SURGING_TOTEM } },
        LightningBolt   = { consume = { ID_MAELSTROM_WEAPON, ID_TEMPEST_BUFF } },
        ChainLightning  = { consume = { ID_MAELSTROM_WEAPON } },
        Tempest         = { consume = { ID_MAELSTROM_WEAPON, ID_TEMPEST_BUFF } },
        PrimordialStorm = { consume = { ID_MAELSTROM_WEAPON, ID_PRIM_STORM_BUFF } },
    },

    assumeOnCast = {
        FlameShock   = { aura = ID_FLAME_SHOCK, dur = 4 },
        VoltaicBlaze = { aura = ID_FLAME_SHOCK, dur = 4 },
    },

    flash = {
        LavaLash      = OR(preset("hotHand"), preset("elementalInfusion")),
        Stormstrike   = preset("elementalInfusion"),
        LightningBolt = preset("tempestUp"),
        Tempest       = preset("tempestUp"),
    },

    debug = {
        { label = "Maelstrom Weapon",       kind = "buff", spell = ID_MAELSTROM_WEAPON },
        { label = "Hot Hand",               kind = "buff", spell = ID_HOT_HAND },
        { label = "Doom Winds",             kind = "buff", spell = ID_DOOM_WINDS_BUFF },
        { label = "Ascendance",             kind = "buff", spell = ID_ASCENDANCE },
        { label = "Crash Lightning",        kind = "buff", spell = ID_CRASH_BUFF },
        { label = "Flame Shock (target)",   kind = "buff", spell = ID_FLAME_SHOCK },
        { label = "Tempest",                kind = "buff", spell = ID_TEMPEST_BUFF },
        { label = "Surging Totem",          kind = "buff", spell = ID_SURGING_TOTEM },
        { label = "Elemental Infusion (4pc)", kind = "buff", spell = ID_ELE_INFUSION },
    },

    rotationDebug = {
        { label = "Lava Lash glow (HH)",    kind = "glow", spell = ID_LAVA_LASH },
        { label = "Stormstrike glow",       kind = "glow", spell = ID_STORMSTRIKE },
        { label = "Maelstrom Weapon",       kind = "buff", spell = ID_MAELSTROM_WEAPON },
        { label = "Hot Hand",               kind = "buff", spell = ID_HOT_HAND },
        { label = "Doom Winds",             kind = "buff", spell = ID_DOOM_WINDS_BUFF },
        { label = "Ascendance",             kind = "buff", spell = ID_ASCENDANCE },
        { label = "Crash Lightning",        kind = "buff", spell = ID_CRASH_BUFF },
        { label = "Flame Shock (target)",   kind = "buff", spell = ID_FLAME_SHOCK },
        { label = "Tempest",                kind = "buff", spell = ID_TEMPEST_BUFF },
        { label = "Surging Totem",          kind = "buff", spell = ID_SURGING_TOTEM },
        { label = "Elemental Infusion (4pc)", kind = "buff", spell = ID_ELE_INFUSION },
    },
}

spec.priority = setmetatable({}, {
    __index = function(_, mode)
        local h = heroLists[activeHero()] or heroLists.stormbringer
        return h[mode] or h.st
    end,
})

PRIO.specs[spec.specID] = spec
