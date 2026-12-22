-- Spec_Discipline.lua ----------------------------------------------------------
-- Discipline Priest (spec 256), patch 12.1 (Midnight). Oracle first.
--
-- Scaffolded with verified 12.1 IDs from /prio tracked and a minimal placeholder
-- rotation so the user can build and tune their own lists in /prio options.
--------------------------------------------------------------------------------

local ADDON, PRIO = ...
PRIO.specs = PRIO.specs or {}

local MANA = (Enum and Enum.PowerType and Enum.PowerType.Mana) or 0

-- Verified live 12.1 IDs from /prio tracked (+ standard Priest baseline IDs).
local ID_PWS              = 17       -- Power Word: Shield (Essential; override=1253593 Void Shield)
local ID_VOID_SHIELD      = 1253593  -- Void Shield (Apex override of PW:S via Master the Darkness)
local ID_PENANCE          = 47540    -- Penance (Essential)
local ID_MINDBLAST        = 8092     -- Mind Blast (Essential)
local ID_EVANGELISM       = 472433   -- Evangelism (Essential + TrackedBuff)
local ID_PI               = 10060    -- Power Infusion (Essential + TrackedBuff)
local ID_ULT_PENITENCE    = 421453   -- Ultimate Penitence (Essential + TrackedBuff)
local ID_SWD              = 32379    -- Shadow Word: Death (Essential; glows <20% HP)
local ID_SWP              = 589      -- Shadow Word: Pain (Essential + TrackedBuff)
local ID_FLASH_HEAL       = 2061     -- Flash Heal (Essential; override=186263 Shadow Mend)
local ID_SHADOW_MEND      = 186263   -- Shadow Mend (override of Flash Heal)
local ID_SHADOWFIEND      = 34433    -- Shadowfiend (linked=1280172)
local ID_SMITE            = 585      -- Smite (filler)
local ID_RADIANCE         = 194509   -- Power Word: Radiance
local ID_HOLY_NOVA        = 132157   -- Holy Nova
local ID_FORTITUDE        = 21562    -- Power Word: Fortitude (pre-combat)

-- Verified TrackedBuff / TrackedBar linked aura IDs from /prio tracked.
local ID_SURGE_OF_LIGHT   = 114255   -- Surge of Light (TrackedBuff #109186 linked=114255)
local ID_WEAL_AND_WOE     = 390787   -- Weal and Woe (TrackedBuff #390786 linked=390787)
local ID_TWIST_OF_FATE    = 390978   -- Twist of Fate (TrackedBuff #390972 linked=390978)
local ID_POTDS            = 198069   -- Power of the Dark Side (TrackedBuff #198068 linked=198069)
local ID_BORROWED_TIME    = 390692   -- Borrowed Time (TrackedBuff #390691 linked=390692)
local ID_SHADOWFIEND_BUFF = 1280172  -- Shadowfiend (TrackedBuff #34433 linked=1280172)
local ID_MASTER_DARKNESS  = 1253591  -- Master the Darkness (Apex, TrackedBuff #1253590 linked=1253591)
local ID_ARCHANGEL        = 81700    -- Archangel (Oracle, TrackedBar #197862 linked=81700)

-- Condition builders -----------------------------------------------------------
local function AND(...)        return { op = "and", clauses = { ... } } end
local function OR(...)         return { op = "or",  clauses = { ... } } end
local function buffUp(id)      return { type = "buffActive",  spell = id } end
local function refreshable(id) return { type = "refreshable", spell = id } end
local function glow(id)        return { type = "glowing",     spell = id } end
local function lastCast(id)    return { type = "lastCast",    spell = id } end
local function chargesFull(id) return { type = "chargesFull", spell = id } end
local function groupMin(n)     return { type = "groupSizeMin", v = n } end
local function groupMax(n)     return { type = "groupSizeMax", v = n } end
local function preset(k)       return { type = "preset:" .. k } end

-- Oracle Discipline 12.1 core loop (Icy Veins / Wowhead / top WCL logs).
-- Reactive spot heals (Shadow Mend) and major CD triggers (Evangelism, UP)
-- are pressed on demand; pressing Evangelism or Ultimate Penitence kicks off
-- its ramp Strict Sequence automatically.
local oracleList = {
    { sequence = "evangelism" },
    { sequence = "ultPenitence" },
    { spell = "ShadowWordPain",    cond = refreshable(ID_SWP) },
    { spell = "PowerInfusion" },
    { spell = "MindBlast" },
    { spell = "Penance" },
    { spell = "PowerWordShield",   cond = preset("masterDarknessUp") },            -- Void Shield (Apex)
    { spell = "PowerWordRadiance", cond = AND(chargesFull(ID_RADIANCE), groupMin(5), groupMax(5)) },
    { spell = "ShadowWordDeath",   cond = preset("swdExecute") },
    { spell = "PowerWordShield",   cond = AND(preset("wealAndWoeUp"), groupMin(6)) }, -- Raid only (avoid clipping Void Shield in M+)
    { spell = "Smite" },
}
local st  = oracleList
local aoe = oracleList

local spec = {
    key           = "PRIEST_DISCIPLINE",
    label         = "Discipline",
    className     = "Priest",
    specID        = 256,
    resource      = MANA,
    resourceLabel = "Mana",
    resourceLines = { power = MANA, label = "Mana", defaultStep = 20 },
    defaultsRevision = 4,

    cleaveAt = 3,
    aoeAt    = 3,
    modes = {
        { value = "st",  text = "ST" },
        { value = "aoe", text = "AoE" },
    },

    priority = { st = st, cleave = aoe, aoe = aoe },

    sequences = {
        evangelism = {
            label = "Evangelism Ramp",
            icon  = ID_EVANGELISM,
            start = lastCast(ID_EVANGELISM),
            steps = {
                { spell = "PowerWordRadiance", cond = groupMin(2) },
                { spell = "PowerWordRadiance", cond = groupMin(6) },  -- 2nd instant Radiance in Raid
                { spell = "PowerInfusion" },                          -- auto-skips if on CD
                { spell = "MindBlast" },
                { spell = "Penance" },
                { spell = "PowerWordShield" },                        -- Void Shield
            },
        },
        ultPenitence = {
            label = "Ultimate Penitence Ramp",
            icon  = ID_ULT_PENITENCE,
            start = lastCast(ID_ULT_PENITENCE),
            steps = {
                { spell = "PowerWordShield" },                        -- spell-queue Void Shield while rising
                { spell = "Penance" },
                { spell = "PowerWordShield" },
                { spell = "Penance" },
            },
        },
    },

    usesPandemic = true,
    -- Mana is secret in combat: hide raw numeric resource gates (use Audio Assist lines).
    condHide = { resourceMin = true, resourceMax = true, resourceEq = true },

    spells = {
        PowerWordShield    = ID_PWS,
        Penance            = ID_PENANCE,
        MindBlast          = ID_MINDBLAST,
        Evangelism         = ID_EVANGELISM,
        PowerInfusion      = ID_PI,
        UltimatePenitence  = ID_ULT_PENITENCE,
        ShadowWordDeath    = ID_SWD,
        ShadowWordPain     = ID_SWP,
        FlashHeal          = ID_FLASH_HEAL,
        ShadowMend         = ID_SHADOW_MEND,
        Shadowfiend        = ID_SHADOWFIEND,
        Smite              = ID_SMITE,
        PowerWordRadiance  = ID_RADIANCE,
        HolyNova           = ID_HOLY_NOVA,
        PowerWordFortitude = ID_FORTITUDE,
    },

    pickable = {
        "ShadowWordPain", "PowerWordShield", "Penance", "MindBlast",
        "PowerWordRadiance", "Evangelism", "PowerInfusion", "UltimatePenitence",
        "Shadowfiend", "ShadowWordDeath", "FlashHeal", "HolyNova", "Smite",
    },

    auras = {
        ShadowWordPain     = ID_SWP,
        SurgeOfLight       = ID_SURGE_OF_LIGHT,
        WealAndWoe         = ID_WEAL_AND_WOE,
        PowerOfTheDarkSide = ID_POTDS,
        BorrowedTime       = ID_BORROWED_TIME,
        TwistOfFate        = ID_TWIST_OF_FATE,
        MasterTheDarkness  = ID_MASTER_DARKNESS,
        Archangel          = ID_ARCHANGEL,
        Evangelism         = ID_EVANGELISM,
        PowerInfusion      = ID_PI,
        UltimatePenitence  = ID_ULT_PENITENCE,
        Shadowfiend        = ID_SHADOWFIEND_BUFF,
        PowerWordFortitude = ID_FORTITUDE,
    },

    condPresets = {
        { key = "swdExecute",       label = "Shadow Word: Death (<20% glow)",
          clause = glow(ID_SWD) },
        { key = "potdsUp",          label = "Power of the Dark Side active",
          clause = OR(buffUp(ID_POTDS), glow(ID_PENANCE)) },
        { key = "surgeOfLightUp",   label = "Surge of Light active",
          clause = OR(buffUp(ID_SURGE_OF_LIGHT), glow(ID_FLASH_HEAL)) },
        { key = "wealAndWoeUp",     label = "Weal and Woe active",
          clause = buffUp(ID_WEAL_AND_WOE) },
        { key = "archangelUp",      label = "Archangel active (Oracle)",
          clause = buffUp(ID_ARCHANGEL) },
        { key = "masterDarknessUp", label = "Master the Darkness active (Apex)",
          clause = buffUp(ID_MASTER_DARKNESS) },
    },

    setup = {
        { kind = "trackedAura", label = "Shadow Word: Pain tracked", spell = ID_SWP,
          hint = "Keep Shadow Word: Pain in your Cooldown Manager for DoT upkeep & pandemic." },
        { kind = "trackedAura", label = "Power of the Dark Side tracked", spell = ID_POTDS, optional = true,
          hint = "Track Power of the Dark Side in Tracked Buffs for empowered Penance conditions." },
        { kind = "trackedAura", label = "Weal and Woe tracked", spell = ID_WEAL_AND_WOE, optional = true,
          hint = "Track Weal and Woe in Tracked Buffs for Smite / Shield weaving." },
        { kind = "trackedAura", label = "Archangel tracked", spell = ID_ARCHANGEL, optional = true,
          hint = "Oracle: track Archangel in Tracked Bars." },
        { kind = "trackedAura", label = "Master the Darkness tracked", spell = ID_MASTER_DARKNESS, optional = true,
          hint = "Apex: track Master the Darkness in Tracked Buffs." },
        { kind = "audioLine", label = "Audio Assist: Say Your Mana (Every 20%)", power = MANA, target = 20, optional = true,
          hint = "Optional: enable Options -> Accessibility -> Audio Assist -> Say Your Mana: Every 20% (volume 0 is fine)." },
    },

    precombat = {
        { spell = "PowerWordFortitude", aura = ID_FORTITUDE },
    },

    fillers = {
        [ID_SMITE]     = true,
        [ID_HOLY_NOVA] = true,
    },

    overrideReads   = true,
    overrideDisplay = true,
    knownAlias = {
        [ID_SHADOW_MEND] = ID_FLASH_HEAL,
        [ID_VOID_SHIELD] = ID_PWS,
    },
    keybindAlias = {
        [ID_SHADOW_MEND] = ID_FLASH_HEAL,
        [ID_VOID_SHIELD] = ID_PWS,
    },
    castAliases = {
        [ID_VOID_SHIELD] = "PowerWordShield",
    },

    timeAwareQueue = true,

    chargeTrack = {
        PowerWordRadiance = { max = 2, recharge = 18 },
        Penance           = { max = 2, recharge = 9, hasted = true },
    },

    cooldownTrack = {
        PowerWordShield   = { base = 7.5 },
        Penance           = { base = 9 },
        MindBlast         = { base = 24 },
        ShadowWordDeath   = { base = 10 },
        Evangelism        = { base = 90 },
        PowerInfusion     = { base = 120 },
        UltimatePenitence = { base = 240 },
    },

    auraDurations = {
        ShadowWordPain = { spell = ID_SWP, base = 16 },
    },

    spellEffects = {
        ShadowWordPain = { grant = { ID_SWP } },
    },

    assumeOnCast = {
        ShadowWordPain = { aura = ID_SWP, dur = 4 },
    },

    flash = {
        ShadowWordDeath = preset("swdExecute"),
        Penance         = preset("potdsUp"),
        FlashHeal       = preset("surgeOfLightUp"),
    },

    debug = {
        { label = "Shadow Word: Pain",      kind = "buff",     spell = ID_SWP },
        { label = "SW:P pandemic",          kind = "pandemic", spell = ID_SWP },
        { label = "Power of the Dark Side", kind = "buff",     spell = ID_POTDS },
        { label = "Weal and Woe",           kind = "buff",     spell = ID_WEAL_AND_WOE },
        { label = "Surge of Light",         kind = "buff",     spell = ID_SURGE_OF_LIGHT },
        { label = "Master the Darkness",    kind = "buff",     spell = ID_MASTER_DARKNESS },
        { label = "Archangel",              kind = "buff",     spell = ID_ARCHANGEL },
        { label = "Penance CD",             kind = "cdRemain", spell = ID_PENANCE },
        { label = "Mind Blast CD",          kind = "cdRemain", spell = ID_MINDBLAST },
    },

    rotationDebug = {
        { label = "Mana audio band",        kind = "resourceLines" },
        { label = "Penance glow",           kind = "glow", spell = ID_PENANCE },
        { label = "Flash Heal glow (SoL)",  kind = "glow", spell = ID_FLASH_HEAL },
        { label = "SW: Death glow (<20%)",  kind = "glow", spell = ID_SWD },
        { label = "Shadow Word: Pain",      kind = "buff", spell = ID_SWP },
        { label = "Power of the Dark Side", kind = "buff", spell = ID_POTDS },
        { label = "Weal and Woe",           kind = "buff", spell = ID_WEAL_AND_WOE },
        { label = "Archangel",              kind = "buff", spell = ID_ARCHANGEL },
        { label = "Master the Darkness",    kind = "buff", spell = ID_MASTER_DARKNESS },
    },
}

PRIO.specs[spec.specID] = spec
