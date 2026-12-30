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

local MANA           = (Enum and Enum.PowerType and Enum.PowerType.Mana) or 0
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
local ID_VOID_FOCUS        = 1322837  -- Void Focus (12.2 4pc: 5 charges on max Salvo consume, +2% crit/+2% Barrage per stack; linked=1328201)

-- Verified passive talent IDs (from in-game tooltips) modifying Arcane Salvo & Arcane Soul.
local ID_SPELLFIRE_SALVO   = 1260616  -- Spellfire Salvo: Arcane Salvo max 20 -> 25
local ID_EXPANDED_MIND     = 1243557  -- Expanded Mind: Blast/Pulse +2, Orb +1, Prismatic Bolt +4 Salvo
local ID_FOCUSING_CRYSTAL  = 461257   -- Focusing Crystal: 50%/wave extra Salvo (~7 avg vs 5 base)
local ID_POLISHED_FOCUS    = 1261082  -- Polished Focus: Barrage at >=20 Salvo refunds 3 Salvo
local ID_MEMORY_OF_ALAR    = 449619   -- Memory of Al'ar: Arcane Soul 4s when Arcane Phoenix expires (15s after Surge)

-- Helper: is Arcane Soul active right now OR predicted active at the current look-ahead slot?
local function ArcaneSoulUp(S)
    if S and S._sim and S._sim[ID_ARCANE_SOUL] ~= nil then return S._sim[ID_ARCANE_SOUL] end
    local win = PRIO.Engine and PRIO.Engine.WindowState and PRIO.Engine:WindowState(ID_ARCANE_SOUL, S)
    if win ~= nil then return win end
    return API.IsAuraActive(ID_ARCANE_SOUL) == true
end

-- Condition builders -----------------------------------------------------------
local function AND(...) return { op = "and", clauses = { ... } } end
local function OR(...)  return { op = "or",  clauses = { ... } } end
local function buffUp(id)        return { type = "buffActive",  spell = id } end
local function cdReady(id)       return { type = "cdReady",     spell = id } end
local function cdRemainMin(id,s) return { type = "cdRemainMin", spell = id, v = s } end
local function glow(id)          return { type = "glowing",     spell = id } end
local function talentNo(id)     return { type = "talentNo",    spell = id } end
local function acMin(n)         return { type = "resourceMin",     v = n } end
local function acMax(n)         return { type = "resourceMax",     v = n } end
local function manaMax(n)       return { type = "resourceLineMax", v = n } end
local function stacksMin(id, n) return { type = "stacksMin",   spell = id, v = n } end
local function stacksMax(id, n) return { type = "stacksMax",   spell = id, v = n } end
local function enemiesMin(n)    return { type = "enemiesMin",  v = n } end
local function preset(key)      return { type = "preset:" .. key } end

--------------------------------------------------------------------------------
-- SINGLE TARGET (Sunfury — exact Wowhead 12.1 priority + tooltip tips)
--   0. Sync Arcane Surge + pre-TotM Barrage (4 Charges, >=8 Salvo) + TotM.
--   1. Arcane Missiles with Clearcasting and <12 Arcane Salvo.
--   2. Arcane Barrage while Arcane Soul is active.
--   3. Prismatic Bolt (Arcane Blast override at 81+).
--   4. Arcane Barrage at 4 Charges + Clearcasting + >=12 Arcane Salvo.
--   5. Arcane Barrage at 4 Charges + max Arcane Salvo (20 / 25 / glow).
--   6. Arcane Orb at <3 Arcane Charges.
--   7. Arcane Blast filler.
--   8. Arcane Barrage OOM fallback (only reached if Arcane Blast is unusable).
--------------------------------------------------------------------------------
local st = {
    { spell = "ArcaneSurge" },
    { spell = "ArcaneBarrage",  cond = AND(acMin(4), cdReady(ID_TOTM), preset("totmSynced"), stacksMin(ID_ARCANE_SALVO, 8)) },
    { spell = "TouchOfTheMagi", cond = preset("totmSynced") },
    { spell = "ArcaneMissiles", cond = AND(preset("clearcastingUp"), stacksMax(ID_ARCANE_SALVO, 11)) },
    { spell = "ArcaneBarrage",  cond = preset("arcaneSoulUp") },
    { spell = "ArcaneBlast",    cond = preset("prismaticBoltUp") },
    { spell = "ArcaneBarrage",  cond = AND(acMin(4), preset("clearcastingUp"), stacksMin(ID_ARCANE_SALVO, 12)) },
    { spell = "ArcaneBarrage",  cond = AND(acMin(4), preset("salvoMax")) },
    { spell = "ArcaneOrb",      cond = acMax(2) },
    { spell = "ArcaneBarrage",  cond = AND(acMin(4), manaMax(20), cdRemainMin(ID_ARCANE_SURGE, 15)) },
    { spell = "ArcaneBlast" },
    { spell = "ArcaneBarrage" },
}

--------------------------------------------------------------------------------
-- AoE (Sunfury — 3+ targets, Patch 12.1)
-- Same core flow, plus the 5+ target Orb-ready Barrage dump (>=12 Salvo) and
-- Arcane Explosion when building Charges in melee range.
--------------------------------------------------------------------------------
local aoe = {
    { spell = "ArcaneSurge" },
    { spell = "ArcaneBarrage",   cond = AND(acMin(4), cdReady(ID_TOTM), preset("totmSynced"), stacksMin(ID_ARCANE_SALVO, 8)) },
    { spell = "TouchOfTheMagi",  cond = preset("totmSynced") },
    { spell = "ArcaneMissiles",  cond = AND(preset("clearcastingUp"), stacksMax(ID_ARCANE_SALVO, 11)) },
    { spell = "ArcaneBarrage",   cond = preset("arcaneSoulUp") },
    { spell = "ArcaneBlast",     cond = preset("prismaticBoltUp") },
    { spell = "ArcaneBarrage",   cond = AND(acMin(4), preset("clearcastingUp"), stacksMin(ID_ARCANE_SALVO, 12)) },
    { spell = "ArcaneBarrage",   cond = AND(acMin(4), preset("salvoMax")) },
    { spell = "ArcaneBarrage",   cond = AND(acMin(4), cdReady(ID_ARCANE_ORB), stacksMin(ID_ARCANE_SALVO, 12), enemiesMin(5)) },
    { spell = "ArcaneOrb",       cond = acMax(3) },
    { spell = "ArcaneExplosion", cond = acMax(3) },
    { spell = "ArcaneBarrage",   cond = AND(acMin(4), manaMax(20), cdRemainMin(ID_ARCANE_SURGE, 15)) },
    { spell = "ArcaneBlast" },
    { spell = "ArcaneBarrage" },
}

local spec = {
    key           = "MAGE_ARCANE",
    label         = "Arcane",
    className     = "Mage",
    specID        = 62,
    resource      = ARCANE_CHARGES,
    resourceLabel = "Arcane Charges",
    maelstromMax  = 4,
    -- Optional Combat Audio Alerts Mana band tracking (/prio audiosetup 20|30, /prio resourcedebug).
    resourceLines = { power = MANA, label = "Mana", defaultStep = 20, downKeys = { ArcaneBlast = true, ArcaneExplosion = true } },
    defaultsRevision = 5,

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
        VoidFocus             = ID_VOID_FOCUS,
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
        { key = "salvoMax", label = "Arcane Salvo at max (20 / 25 or Barrage glow)",
          clause = OR(glow(ID_ARCANE_BARRAGE), buffUp(ID_INTUITION),
                      AND(talentNo(ID_SPELLFIRE_SALVO), stacksMin(ID_ARCANE_SALVO, 20)),
                      stacksMin(ID_ARCANE_SALVO, 25)) },
        { key = "barrageProc", label = "Barrage proc (Glorious Incand. / Intuition)",
          clause = OR(buffUp(ID_GLORIOUS_INCAND), buffUp(ID_INTUITION)) },
        { key = "prismaticBoltUp", label = "Prismatic Bolt proc (81+)",
          clause = buffUp(ID_PRISMATIC_BOLT) },
        { key = "totmSynced", label = "TotM synced (Arcane Surge up or CD >= 15s)",
          clause = OR(buffUp(ID_ARCANE_SURGE_BUFF), cdRemainMin(ID_ARCANE_SURGE, 15)) },
        { key = "totmUp", label = "Touch of the Magi active",
          clause = buffUp(ID_TOTM_DEBUFF) },
        { key = "surgeUp", label = "Arcane Surge active",
          clause = buffUp(ID_ARCANE_SURGE_BUFF) },
        { key = "voidFocusUp", label = "Void Focus active (12.2 4pc)",
          clause = buffUp(ID_VOID_FOCUS) },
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
        { kind = "trackedAura", label = "Void Focus tracked (12.2 4pc)", spell = ID_VOID_FOCUS, optional = true,
          hint = "12.2 4-set: track Void Focus in Tracked Buffs so PRIO can read the +2% crit / +2% Barrage damage stacks." },
        { kind = "audioLine", label = "Audio Assist: Say Your Mana (Every 20%)", power = MANA, target = 20, optional = true,
          hint = "Optional (leveling / Mana conserve): enable Options -> Accessibility -> Audio Assist -> Say Your Mana: Every 20% (volume 0 is fine), or run /prio audiosetup 20." },
    },

    -- Sunfury opener (Wowhead 12.1): Arcane Surge -> Arcane Missiles -> Arcane Barrage -> Touch of the Magi.
    openerReady = { "ArcaneSurge", "TouchOfTheMagi" },
    opener      = { "ArcaneSurge", "ArcaneMissiles", "ArcaneBarrage", "TouchOfTheMagi" },
    openerAoe   = { "ArcaneSurge", "ArcaneMissiles", "ArcaneBarrage", "TouchOfTheMagi" },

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

    chargeTrack = {
        ArcaneOrb = { max = 1, recharge = 20 },   -- scales to 2 charges automatically via API.ChargeFull
    },
    cooldownTrack = {
        TouchOfTheMagi = { base = 45 },
        ArcaneSurge    = { base = 90 },
    },

    -- Arcane Charge simulation for look-ahead (clean 0-4 resource in combat).
    ResourceDelta = function(_, key, _, S)
        local cur = (S and S.maelstrom) or 0
        if key == "ArcaneBarrage" then
            if ArcaneSoulUp(S) then return 4 - cur end -- Arcane Soul Barrage refunds to 4 Charges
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

    -- Anchored cast-based Arcane Salvo stack tracker (since CDM stack count is secret in combat).
    -- Anchors: 0 on missing CDM buff or Barrage spend (3 with Polished Focus at >=20),
    --          max (20, or 25 with Spellfire Salvo) on Barrage glow / Intuition / Overpowered Missiles,
    --          exact real stack count out of combat.
    stackTrack = {
        [ID_ARCANE_SALVO] = {
            max = 20,
            maxFn = function()
                if API.IsAuraActive(ID_OVERPOWERED_MISS) == true and PRIO.Engine and PRIO.Engine.P then
                    PRIO.Engine.P.opmSeen = GetTime()
                end
                return API.IsTalentSelected(ID_SPELLFIRE_SALVO) and 25 or 20
            end,
            aura = ID_ARCANE_SALVO,
            maxGlow = ID_ARCANE_BARRAGE,
            maxAura = ID_INTUITION,
            delta = function(cur, key, S, cap)
                -- Track Overpowered Missiles right before the cast consumes the buff
                -- (UNIT_SPELLCAST_SUCCEEDED can fire a tick after 1277009 drops).
                local P = PRIO.Engine and PRIO.Engine.P
                local now = GetTime()
                if API.IsAuraActive(ID_OVERPOWERED_MISS) == true then
                    if P then P.opmSeen = now end
                end
                if key == "ArcaneBarrage" then
                    if ArcaneSoulUp(S) then return cur + 5 end -- Memory of Al'ar: +5 Salvo, doesn't consume
                    if API.IsTalentSelected(ID_POLISHED_FOCUS) and cur >= 20 then return 3 end
                    return 0
                elseif key == "ArcaneMissiles" then
                    local opm = (S and S._sim and S._sim[ID_OVERPOWERED_MISS])
                             or (API.IsAuraActive(ID_OVERPOWERED_MISS) == true)
                             or (not S and P and P.opmSeen and (now - P.opmSeen) <= 1.5)
                    if opm then
                        if not S and P then P.opmSeen = nil end
                        return cap                             -- Overpowered Missiles -> instant max Salvo
                    end
                    local add = API.IsTalentSelected(ID_FOCUSING_CRYSTAL) and 7 or 5
                    return cur + add
                elseif key == "ArcaneBlast" then
                    if not API.IsTalentSelected(ID_EXPANDED_MIND) then return nil end
                    local pbUp = (S and S._sim and S._sim[ID_PRISMATIC_BOLT])
                              or (API.IsAuraActive(ID_PRISMATIC_BOLT) == true)
                    return cur + (pbUp and 4 or 2)             -- Expanded Mind: Prismatic Bolt +4, Blast +2
                elseif key == "ArcaneOrb" then
                    if API.IsTalentSelected(ID_EXPANDED_MIND) then return cur + 1 end
                end
                return nil
            end,
        },
    },

    -- Predict Arcane Soul (4s window starting when Arcane Phoenix expires 15s after Arcane Surge).
    auraWindows = {
        ArcaneSurge = {
            { aura = ID_ARCANE_SOUL, delay = 15, dur = 4, requires = ID_MEMORY_OF_ALAR },
        },
    },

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
        ArcaneBarrage  = OR(preset("arcaneSoulUp"), preset("salvoMax"), preset("barrageProc")),
        ArcaneBlast    = preset("prismaticBoltUp"),
    },

    --------------------------------------------------------------------------------
    -- Debug & Rotation Debug metadata (see Debug.lua).
    --------------------------------------------------------------------------------
    debug = {
        { label = "Arcane Salvo (pred)",   kind = "predStacks", spell = ID_ARCANE_SALVO },
        { label = "Arcane Barrage glow",   kind = "glow",       spell = ID_ARCANE_BARRAGE },
        { label = "Touch of the Magi CD",  kind = "cdRemain",   spell = ID_TOTM },
        { label = "Arcane Surge CD",       kind = "cdRemain",   spell = ID_ARCANE_SURGE },
        { label = "Arcane Salvo",          kind = "buff",       spell = ID_ARCANE_SALVO },
        { label = "Clearcasting",          kind = "buff", spell = ID_CLEARCASTING },
        { label = "Overpowered Missiles",  kind = "buff", spell = ID_OVERPOWERED_MISS },
        { label = "Arcane Soul",           kind = "buff", spell = ID_ARCANE_SOUL },
        { label = "Glorious Incandescence",kind = "buff", spell = ID_GLORIOUS_INCAND },
        { label = "Intuition",             kind = "buff", spell = ID_INTUITION },
        { label = "Prismatic Bolt",        kind = "buff", spell = ID_PRISMATIC_BOLT },
        { label = "Touch of the Magi",     kind = "buff", spell = ID_TOTM_DEBUFF },
        { label = "Arcane Surge",          kind = "buff", spell = ID_ARCANE_SURGE_BUFF },
        { label = "Void Focus (12.2 4pc)", kind = "buff", spell = ID_VOID_FOCUS },
    },

    rotationDebug = {
        { label = "Arcane Charges",        kind = "resource" },
        { label = "Mana audio band",       kind = "resourceLines" },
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
        { label = "Void Focus (12.2 4pc)", kind = "buff", spell = ID_VOID_FOCUS },
    },
}

PRIO.specs[spec.specID] = spec
