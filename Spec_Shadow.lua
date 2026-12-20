-- Spec_Shadow.lua --------------------------------------------------------------
-- Shadow Priest (spec 258), patch 12.1 (Midnight). Archon first.
--
-- SIGNAL REALITY (verified in game via /prio tracked and /prio power):
--   * INSANITY is SECRET in combat (filling bar, same as Maelstrom / Runic Power).
--     Leave `softPowerUsable` OFF and gate Shadow Word: Madness on the clean
--     `insufficientPower` boolean (`affordGate`). Top 12.1 Raid and M+ logs show
--     pros spend SW:M around 50-70 Insanity and almost never cap, so clean
--     affordability handles spending without drifting prediction.
--   * TARGET DOTS (Vampiric Touch 34914, Shadow Word: Pain 589, Shadow Word:
--     Madness 335467) read from the Cooldown Manager (Essential + TrackedBuff)
--     with pandemic hooks (`refreshable`).
--   * OVERRIDES (`overrideReads` + `overrideDisplay`):
--       - Voidform (228260) overrides to Void Volley (1242173) during Voidform
--         (and on 4-piece Tentacle Slam proc).
--       - Mind Flay (15407) overrides to Mind Flay: Insanity (391403) when
--         proc 391401 is active (and glows).
--   * EXECUTE: Shadow Word: Death (32379) glows via IsSpellOverlayed below 20%
--     target health -> clean `swdExecute` preset.
--   * CHARGES: Mind Blast (2) and Tentacle Slam (2) use ChargeState /
--     chargesFull + chargeTrack for look-ahead.
--------------------------------------------------------------------------------

local ADDON, PRIO = ...
PRIO.specs = PRIO.specs or {}

local INSANITY = (Enum and Enum.PowerType and Enum.PowerType.Insanity) or 13

-- Verified live 12.1 IDs (from /prio tracked + WCL 12.1 logs).
local ID_VT             = 34914    -- Vampiric Touch (Essential + TrackedBuff)
local ID_SWP            = 589      -- Shadow Word: Pain (Essential + TrackedBuff)
local ID_SWM            = 335467   -- Shadow Word: Madness (Essential + TrackedBuff)
local ID_TENTACLE       = 1227280  -- Tentacle Slam (2 charges, Essential)
local ID_HALO           = 120644   -- Halo (Archon, Essential)
local ID_VOIDFORM       = 228260   -- Voidform (Essential; overrides to Void Volley)
local ID_VOIDFORM_BUFF  = 194249   -- Voidform buff (TrackedBar #228264 linked=194249)
local ID_VOIDVOLLEY     = 1242173  -- Void Volley (override of Voidform 228260)
local ID_PI             = 10060    -- Power Infusion (Essential + TrackedBuff)
local ID_MINDBLAST      = 8092     -- Mind Blast (2 charges, Essential)
local ID_MINDFLAY       = 15407    -- Mind Flay (Essential; overrides to Mind Flay: Insanity)
local ID_MFI            = 391403   -- Mind Flay: Insanity (override of Mind Flay 15407)
local ID_MFI_BUFF       = 391401   -- Mind Flay: Insanity buff (TrackedBuff #453783 linked=391401)
local ID_SWD            = 32379    -- Shadow Word: Death (Essential; glows <20% HP)
local ID_SHADOWFORM     = 232698   -- Shadowform (TrackedBuff, pre-combat)
local ID_FORTITUDE      = 21562    -- Power Word: Fortitude (pre-combat)

-- Archon / Shadow TrackedBuffs from /prio tracked (linked aura IDs).
local ID_RESONANT       = 453850   -- Resonant Energy (TrackedBuff #453845 linked=453850)
local ID_POWERSURGE     = 453113   -- Power Surge (TrackedBuff #453109 linked=453113)
local ID_CRUSHINGVOID   = 1279437  -- Crushing Void (TrackedBuff #1279354 linked=1279437)
local ID_INSIDIOUSIRE   = 373213   -- Insidious Ire (TrackedBuff #373212 linked=373213)
local ID_SCREAMS        = 393919   -- Screams of the Void (TrackedBuff #375767 linked=393919)
local ID_DISTORTED_REAL = 409044   -- Distorted Reality talent: doubles SW:M duration (6s -> 12s)

-- Condition builders -----------------------------------------------------------
local function AND(...) return { op = "and", clauses = { ... } } end
local function OR(...)  return { op = "or",  clauses = { ... } } end
local function buffUp(id)       return { type = "buffActive",     spell = id } end
local function buffDown(id)     return { type = "buffMissing",    spell = id } end
local function refreshable(id)  return { type = "refreshable",    spell = id } end
local function glow(id)         return { type = "glowing",        spell = id } end
local function ovrActive(b, o)  return { type = "overrideActive", spell = b, v = o } end
local function chargesFull()    return { type = "chargesFull" } end
local function preset(key)      return { type = "preset:" .. key } end

--------------------------------------------------------------------------------
-- SINGLE TARGET (Archon, Patch 12.1 — user's tuned export verbatim).
--------------------------------------------------------------------------------
local st = {
    { spell = "TentacleSlam",      cond = refreshable(ID_VT) },
    { spell = "VampiricTouch",     cond = refreshable(ID_VT) },
    { spell = "ShadowWordPain",    cond = refreshable(ID_SWP) },
    { spell = "Halo" },
    { spell = "Voidform",          cond = buffDown(ID_VOIDFORM_BUFF) },
    { spell = "PowerInfusion" },
    { spell = "ShadowWordMadness", cond = OR(refreshable(ID_SWM), preset("voidformUp")) },
    { spell = "MindBlast" },
    { spell = "TentacleSlam",      cond = chargesFull() },
    { spell = "MindFlayInsanity",  cond = AND(preset("mfiProc"), buffUp(ID_SWM)) },
    { spell = "ShadowWordMadness" },
    { spell = "ShadowWordDeath",   cond = preset("swdExecute") },
    { spell = "VoidVolley",        cond = preset("voidVolleyUp") },
    { spell = "TentacleSlam" },
    { spell = "MindFlay" },
}

--------------------------------------------------------------------------------
-- AoE (Archon, 2+ targets, Patch 12.1)
-- Same flow as ST, minus the unconditional Tentacle Slam dump at #14 so 1 charge
-- stays banked for upcoming packs / VT refreshes.
--------------------------------------------------------------------------------
local aoe = {
    { spell = "TentacleSlam",      cond = refreshable(ID_VT) },
    { spell = "VampiricTouch",     cond = refreshable(ID_VT) },
    { spell = "ShadowWordPain",    cond = refreshable(ID_SWP) },
    { spell = "Halo" },
    { spell = "Voidform",          cond = buffDown(ID_VOIDFORM_BUFF) },
    { spell = "PowerInfusion" },
    { spell = "ShadowWordMadness", cond = OR(refreshable(ID_SWM), preset("voidformUp")) },
    { spell = "MindBlast" },
    { spell = "TentacleSlam",      cond = chargesFull() },
    { spell = "MindFlayInsanity",  cond = AND(preset("mfiProc"), buffUp(ID_SWM)) },
    { spell = "ShadowWordMadness" },
    { spell = "ShadowWordDeath",   cond = preset("swdExecute") },
    { spell = "VoidVolley",        cond = preset("voidVolleyUp") },
    { spell = "MindFlay" },
}

local spec = {
    key           = "PRIEST_SHADOW",
    label         = "Shadow",
    className     = "Priest",
    specID        = 258,
    resource      = INSANITY,
    resourceLabel = "Insanity",
    defaultsRevision = 2,

    -- Psychic Link cleaves at 2+ targets; collapse cleave into AoE so only ST / AoE show.
    cleaveAt = 2,
    aoeAt    = 2,
    modes = {
        { value = "st",  text = "ST" },
        { value = "aoe", text = "AoE" },
    },

    priority = { st = st, cleave = aoe, aoe = aoe },

    usesPandemic = true,
    condTags = { nopower = true },
    -- Insanity is secret in combat and not predicted here: hide raw numeric resource gates.
    condHide = { resourceMin = true, resourceMax = true, resourceEq = true },

    spells = {
        VampiricTouch      = ID_VT,
        ShadowWordPain     = ID_SWP,
        ShadowWordMadness  = ID_SWM,
        TentacleSlam       = ID_TENTACLE,
        Halo               = ID_HALO,
        Voidform           = ID_VOIDFORM,
        VoidVolley         = ID_VOIDVOLLEY,
        PowerInfusion      = ID_PI,
        MindBlast          = ID_MINDBLAST,
        MindFlay           = ID_MINDFLAY,
        MindFlayInsanity   = ID_MFI,
        ShadowWordDeath    = ID_SWD,
        Shadowform         = ID_SHADOWFORM,
        PowerWordFortitude = ID_FORTITUDE,
    },

    pickable = {
        "TentacleSlam", "VampiricTouch", "ShadowWordPain", "ShadowWordMadness",
        "Halo", "Voidform", "VoidVolley", "PowerInfusion",
        "MindBlast", "MindFlayInsanity", "ShadowWordDeath", "MindFlay",
    },

    auras = {
        VampiricTouch     = ID_VT,
        ShadowWordPain    = ID_SWP,
        ShadowWordMadness = ID_SWM,
        Voidform          = ID_VOIDFORM_BUFF,
        MindFlayInsanity  = ID_MFI_BUFF,
        ResonantEnergy    = ID_RESONANT,
        PowerSurge        = ID_POWERSURGE,
        CrushingVoid      = ID_CRUSHINGVOID,
        InsidiousIre      = ID_INSIDIOUSIRE,
        ScreamsOfTheVoid  = ID_SCREAMS,
        PowerInfusion     = ID_PI,
        Shadowform        = ID_SHADOWFORM,
    },

    -- Named presets surfaced in the condition editor (never raw glow/override clauses).
    condPresets = {
        { key = "mfiProc", label = "Mind Flay: Insanity proc",
          clause = OR(buffUp(ID_MFI_BUFF), ovrActive(ID_MINDFLAY, ID_MFI), glow(ID_MINDFLAY)) },
        { key = "voidVolleyUp", label = "Void Volley available",
          clause = ovrActive(ID_VOIDFORM, ID_VOIDVOLLEY) },
        { key = "swdExecute", label = "Shadow Word: Death (<20% glow)",
          clause = glow(ID_SWD) },
        { key = "voidformUp", label = "Voidform active",
          clause = buffUp(ID_VOIDFORM_BUFF) },
        { key = "resonantUp", label = "Resonant Energy active",
          clause = buffUp(ID_RESONANT) },
    },

    setup = {
        { kind = "trackedAura", label = "Vampiric Touch tracked", spell = ID_VT,
          hint = "Keep Vampiric Touch in your Cooldown Manager (Essential / Tracked Buffs) so PRIO can read DoT presence and pandemic." },
        { kind = "trackedAura", label = "Shadow Word: Pain tracked", spell = ID_SWP,
          hint = "Keep Shadow Word: Pain in your Cooldown Manager so PRIO knows when to refresh it (especially in Raid builds without Misery)." },
        { kind = "trackedAura", label = "Shadow Word: Madness tracked", spell = ID_SWM,
          hint = "Keep Shadow Word: Madness in your Cooldown Manager so PRIO can refresh it cleanly and gate Mind Flay: Insanity." },
        { kind = "trackedAura", label = "Voidform tracked", spell = ID_VOIDFORM_BUFF,
          hint = "Keep Voidform in your Tracked Bars / Buffs so PRIO knows when you are in Voidform." },
        { kind = "trackedAura", label = "Mind Flay: Insanity tracked", spell = ID_MFI_BUFF,
          hint = "Track Manifested Power / Mind Flay: Insanity in Tracked Buffs (PRIO also checks the Mind Flay override and proc glow)." },
        { kind = "trackedAura", label = "Resonant Energy tracked", spell = ID_RESONANT, optional = true,
          hint = "Optional (Archon): track Resonant Energy if you want to gate Void Volley dumps on it in your custom list." },
        { kind = "pandemic", label = "Vampiric Touch pandemic alert", spell = ID_VT,
          hint = "Optional: enable Pandemic Time alerts on your DoTs in Edit Mode -> Cooldown Manager for no-clip refreshes." },
    },

    -- Archon opener (Icy Veins 12.1 + live logs).
    openerReady = { "Voidform" },
    opener    = { "MindBlast", "TentacleSlam", "ShadowWordPain", "Halo", "Voidform", "PowerInfusion", "ShadowWordMadness" },
    openerAoe = { "TentacleSlam", "Halo", "Voidform", "PowerInfusion", "ShadowWordMadness" },

    precombat = {
        { spell = "Shadowform",         aura = ID_SHADOWFORM },
        { spell = "PowerWordFortitude", aura = ID_FORTITUDE },
    },

    -- Clean affordability gate on the Insanity spender (slot 1 uses insufficientPower).
    affordGate = { ShadowWordMadness = true },

    -- Plain Mind Flay is the only spammable filler.
    fillers = {
        [ID_MINDFLAY] = true,
    },

    -- Voidform -> Void Volley and Mind Flay -> Mind Flay: Insanity share buttons & live reads.
    overrideReads   = true,
    overrideDisplay = true,
    knownAlias = {
        [ID_VOIDVOLLEY] = ID_VOIDFORM,
        [ID_MFI]        = ID_MINDFLAY,
    },
    keybindAlias = {
        [ID_VOIDVOLLEY] = ID_VOIDFORM,
        [ID_MFI]        = ID_MINDFLAY,
    },

    -- Don't re-suggest Voidform in look-ahead once it's simulated up.
    unusableWhile = {
        Voidform = ID_VOIDFORM_BUFF,
    },

    -- Time-aware look-ahead: slots 2 & 3 see Tentacle Slam (15s), Mind Blast (9s hasted),
    -- CDs, and expiring DoTs (auraDurations) coming up 1-2 GCDs ahead.
    timeAwareQueue = true,

    -- Plain Mind Flay (not Mind Flay: Insanity) is a clippable filler channel: when a
    -- higher-priority spell takes slot 1 mid-channel, drop the channel swipe and flash.
    clippableChannels = {
        [ID_MINDFLAY] = true,
    },

    -- Charge & fixed-cooldown tracking for look-ahead and conditions.
    chargeTrack = {
        MindBlast    = { max = 2, recharge = 9, hasted = true },
        TentacleSlam = { max = 2, recharge = 15 },
    },
    cooldownTrack = {
        Halo            = { base = 60 },
        Voidform        = { base = 120 },
        PowerInfusion   = { base = 120 },
        ShadowWordDeath = { base = 10 },
    },

    -- Cast-seeded DoT timers so time-aware look-ahead knows when SW:M / VT / SW:P are
    -- about to hit their 30% pandemic window (auto-extends SW:M 6s -> 12s with Distorted Reality).
    auraDurations = {
        ShadowWordMadness = { spell = ID_SWM, base = 6, extend = { [ID_DISTORTED_REAL] = 6 } },
        VampiricTouch     = { spell = ID_VT,  base = 21 },
        TentacleSlam      = { spell = ID_VT,  base = 21 },
        ShadowWordPain    = { spell = ID_SWP, base = 16 },
    },

    -- Look-ahead aura transitions.
    spellEffects = {
        VampiricTouch     = { grant   = { ID_VT } },
        TentacleSlam      = { grant   = { ID_VT } },
        ShadowWordPain    = { grant   = { ID_SWP } },
        ShadowWordMadness = { grant   = { ID_SWM } },
        Voidform          = { grant   = { ID_VOIDFORM_BUFF } },
        MindFlayInsanity  = { consume = { ID_MFI_BUFF } },
    },

    -- Cover brief CDM frame-update lag right after applying a DoT or entering Voidform.
    assumeOnCast = {
        VampiricTouch     = { aura = ID_VT, dur = 4 },
        TentacleSlam      = { aura = ID_VT, dur = 4 },
        ShadowWordPain    = { aura = ID_SWP, dur = 4 },
        ShadowWordMadness = { aura = ID_SWM, dur = 4 },
        Voidform          = { aura = ID_VOIDFORM_BUFF, dur = 15 },
    },

    -- Proc flash on empowered / execute icons.
    flash = {
        MindFlayInsanity = preset("mfiProc"),
        ShadowWordDeath  = preset("swdExecute"),
        VoidVolley       = preset("voidVolleyUp"),
        MindBlast        = glow(ID_MINDBLAST),
    },

    --------------------------------------------------------------------------------
    -- Debug & Rotation Debug metadata (see Debug.lua).
    --------------------------------------------------------------------------------
    debug = {
        { label = "Vampiric Touch",       kind = "buff",     spell = ID_VT },
        { label = "VT pandemic",          kind = "pandemic", spell = ID_VT },
        { label = "Shadow Word: Pain",    kind = "buff",     spell = ID_SWP },
        { label = "Shadow Word: Madness", kind = "buff",     spell = ID_SWM },
        { label = "SW:M pandemic",        kind = "pandemic", spell = ID_SWM },
        { label = "Voidform",             kind = "buff",     spell = ID_VOIDFORM_BUFF },
        { label = "Mind Flay: Insanity",  kind = "buff",     spell = ID_MFI_BUFF },
        { label = "Resonant Energy",      kind = "buff",     spell = ID_RESONANT },
        { label = "Mind Blast charges",   kind = "charges",  key = "MindBlast" },
        { label = "Tentacle Slam charges",kind = "charges",  key = "TentacleSlam" },
    },

    rotationDebug = {
        { label = "Mind Flay: Insanity (buff)", kind = "buff",    spell = ID_MFI_BUFF },
        { label = "Mind Flay glow",             kind = "glow",    spell = ID_MINDFLAY },
        { label = "Mind Blast glow (SI)",       kind = "glow",    spell = ID_MINDBLAST },
        { label = "SW: Death glow (<20%)",      kind = "glow",    spell = ID_SWD },
        { label = "Mind Blast charges",         kind = "charges", key = "MindBlast" },
        { label = "Tentacle Slam charges",      kind = "charges", key = "TentacleSlam" },
        { label = "Vampiric Touch",             kind = "buff",    spell = ID_VT },
        { label = "Shadow Word: Pain",          kind = "buff",    spell = ID_SWP },
        { label = "Shadow Word: Madness",       kind = "buff",    spell = ID_SWM },
        { label = "Voidform",                   kind = "buff",    spell = ID_VOIDFORM_BUFF },
        { label = "Resonant Energy",            kind = "buff",    spell = ID_RESONANT },
    },
}

PRIO.specs[spec.specID] = spec
