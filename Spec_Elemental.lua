-- Spec_Elemental.lua -----------------------------------------------------------
-- Elemental Shaman (spec 262), Farseer-first, patch 12.1.
--
-- The priority lists are DATA. Each entry names a spell key and an optional
-- `when(S)` predicate over the engine's state object. Predicates are written to
-- fail open (a nil/unreadable signal -> show the ability) so the strip never goes
-- blank because a value was secret. Spell IDs are validated at runtime by
-- IsKnown, so wrong/renamed IDs simply don't appear rather than erroring.
--------------------------------------------------------------------------------

local ADDON, PRIO = ...
PRIO.specs = PRIO.specs or {}

local MAELSTROM = (Enum and Enum.PowerType and Enum.PowerType.Maelstrom) or 11

-- Cross-spell IDs used in default conditions (verified from Cooldown Viewer).
local ID_STORMKEEPER = 191634   -- cooldown + buff
local ID_FLAMESHOCK  = 470411   -- Flame Shock aura (TrackedBar)
local ID_PURGING     = 1259471  -- Purging Flames buff (from Voltaic Blaze)
local ID_LAVASURGE   = 77762    -- Lava Surge BUFF aura (77756 is the passive/proc, not the buff)
local ID_VOLTAIC     = 470057   -- Voltaic Blaze (talent gate; shares an override with Flame Shock)
local ID_OVERCHARGE  = 1300222  -- Overcharge! (12.1 4-set): next Earth Shock / Elemental Blast /
                                -- Earthquake costs no Maelstrom. TrackedBuff in the Cooldown Manager.
local ID_VOIDSURGE   = 1326728  -- Void Surge (12.2 2-set): replaces Lava Surge; next 2 Lava Bursts
                                -- are instant + call Void Meteor. TrackedBuff #1326728 linked=1327461.
local ID_ELEVOID     = 1326788  -- Elemental Void (12.2 4-set): Void Meteors grant +2% damage for 6s
                                -- (overlapping). TrackedBuff #1326788 linked=1327477.

-- Condition helpers (keep the all-inclusive list readable).
local function AND(...) return { op = "and", clauses = { ... } } end
local function OR(...)  return { op = "or",  clauses = { ... } } end
local function buffUp(id)   return { type = "buffActive",  spell = id } end
local function buffDown(id) return { type = "buffMissing", spell = id } end
local function cdDown(id)   return { type = "cdNotReady",  spell = id } end
local function cdReady(id)  return { type = "cdReady",     spell = id } end
local function refreshable(id) return { type = "refreshable", spell = id } end
local function talent(id)      return { type = "talentYes", spell = id } end
local function talentNo(id)    return { type = "talentNo",  spell = id } end
local function usable(id)      return { type = "usable",    spell = id } end
local moteUp   = { type = "moteUp" }
local moteDown = { type = "moteDown" }

local spec = {
    key      = "SHAMAN_ELEMENTAL",
    label    = "Elemental",
    className = "Shaman",
    specID   = 262,
    resource = MAELSTROM,
    moteTalent   = "Master of the Elements", -- gates moteUp/moteDown (not readable)
    moteTalentID = 16166,                    -- stable ID match (preferred over the name)
    condTags = { ele = true },               -- offer MotE / SK stacks condition types
    usesPandemic = true,                     -- shows the pandemic setup item
    -- First-time setup checklist (see Setup.lua). Global checks (nameplates) are added
    -- automatically; these are the spec-specific ones.
    setup = {
        { kind = "trackedAura", label = "Flame Shock tracked", spell = 470411,
          hint = "Add Flame Shock to your Cooldown Manager tracked bars so PRIO can read its state." },
        { kind = "trackedAura", label = "Lava Surge tracked", spell = 77762,
          hint = "Track Lava Surge so instant Lava Burst procs are detected." },
        { kind = "trackedAura", label = "Overcharge! tracked", spell = ID_OVERCHARGE, optional = true,
          hint = "4-set only: track Overcharge! (Tracked Buffs). Your next Earth Shock / Elemental Blast / Earthquake is free -- PRIO stops holding it for Maelstrom and flashes it." },
        { kind = "trackedAura", label = "Void Surge tracked (12.2 2pc)", spell = ID_VOIDSURGE, optional = true,
          hint = "12.2 2-set: replaces Lava Surge. Track Void Surge in Tracked Buffs so PRIO detects instant Lava Burst procs." },
        { kind = "trackedAura", label = "Elemental Void tracked (12.2 4pc)", spell = ID_ELEVOID, optional = true,
          hint = "12.2 4-set: track Elemental Void in Tracked Buffs so PRIO can read the Void Meteor damage buff." },
        { kind = "pandemic", label = "Flame Shock pandemic alert", spell = 470411,
          hint = "Optional: enable the Pandemic Time alert on Flame Shock (Edit Mode -> Cooldown Manager) for no-clip refresh timing. Turns green once detected in combat." },
    },

    spells = {
        LightningBolt      = 188196,
        ChainLightning     = 188443,
        LavaBurst          = 51505,
        FlameShock         = 470411,   -- verified via Cooldown Viewer (was 188389)
        VoltaicBlaze       = 470057,
        EarthShock         = 8042,
        Earthquake         = 462620,   -- verified via Cooldown Viewer (was 61882)
        ElementalBlast     = 117014,
        Stormkeeper        = 191634,
        Ascendance         = 114050,
        Tempest            = 454009,
        AncestralSwiftness = 443454,
        FireElemental      = 198067,
        LightningShield    = 192106,
        FlametongueWeapon  = 318038,
        Skyfury            = 462854,
    },

    -- Hardcoded opener (all cooldowns up). Started at combat when a signature CD is
    -- ready, advancing as you cast each step, then handing off to the priority.
    openerReady = { "Stormkeeper", "Ascendance" },
    opener = { "Stormkeeper", "LavaBurst", "Ascendance", "AncestralSwiftness",
               "LavaBurst", "LightningBolt", "LightningBolt" },

    -- Pre-combat checks (shown out of combat when missing). `aura` = a self-buff to
    -- verify; `imbue` = a main-hand weapon enchant.
    precombat = {
        { spell = "FlametongueWeapon", imbue = true },
        { spell = "Skyfury",           aura = 462854 },
        { spell = "LightningShield",   aura = 192106 },
    },

    -- Readable aura IDs discovered from the Cooldown Viewer (TrackedBuff/TrackedBar).
    -- These are auras the game tracks, so IsAuraActive() reads them live in combat.
    auras = {
        LavaSurge      = 77756,
        PurgingFlames  = 1259471,
        AscendanceBuff = 1219480,
        Stormkeeper    = 191634,
        Overcharge     = ID_OVERCHARGE,
        VoidSurge      = ID_VOIDSURGE,
        ElementalVoid  = ID_ELEVOID,
    },

    -- Named editor conditions.
    condPresets = {
        { key = "overcharge",      label = "Overcharge! up (free spender)",   clause = buffUp(ID_OVERCHARGE) },
        { key = "voidSurge",       label = "Void Surge up (12.2 2pc)",        clause = buffUp(ID_VOIDSURGE) },
        { key = "lavaOrVoidSurge", label = "Lava Surge or Void Surge up",     clause = OR(buffUp(ID_LAVASURGE), buffUp(ID_VOIDSURGE)) },
        { key = "elementalVoid",   label = "Elemental Void up (12.2 4pc)",    clause = buffUp(ID_ELEVOID) },
    },

    -- Which spells appear in the "Add ability" picker (spec.spells order is
    -- unstable, so list them explicitly).
    pickable = {
        "Stormkeeper", "AncestralSwiftness", "Ascendance", "FlameShock",
        "VoltaicBlaze", "ElementalBlast", "LavaBurst", "EarthShock",
        "Earthquake", "Tempest", "LightningBolt", "ChainLightning", "FireElemental",
    },

    -- Maelstrom is SECRET in combat, so we predict it: synced to the real value
    -- out of combat, then advanced by casts. Generation is approximate (talent-
    -- dependent); spender cost comes from the real GetSpellPowerCost.
    -- Predicted charge tracking (current charges are secret in combat). Synced to
    -- the real count out of combat, decremented on cast, recharged on a timer, and
    -- a charge granted when resetAura procs (Lava Surge). Clamped by the readable
    -- castable state (not castable -> 0, castable -> >=1).
    chargeTrack = {
        LavaBurst = { max = 3, recharge = 8, resetAura = { ID_LAVASURGE, ID_VOIDSURGE } },
    },

    -- Proc flash: when a cast is empowered/instant right now, its icon flashes.
    -- Conditions use the same declarative form (read live off the Cooldown Viewer
    -- / predicted state).
    flash = {
        LavaBurst      = OR(buffUp(ID_LAVASURGE), buffUp(ID_VOIDSURGE)), -- Lava/Void Surge -> instant
        LightningBolt  = { type = "skStacks", v = 1 },                   -- Stormkeeper stack -> instant
        ChainLightning = { type = "skStacks", v = 1 },
        -- Overcharge! (4-set) -> the next spender is free.
        ElementalBlast = { type = "buffActive", spell = ID_OVERCHARGE },
        EarthShock     = { type = "buffActive", spell = ID_OVERCHARGE },
        Earthquake     = { type = "buffActive", spell = ID_OVERCHARGE },
    },

    -- Spells that may repeat freely in the queue (no cooldown, spammable). Only
    -- these are treated as fillers; everything else appears once (or up to its
    -- charge count). Auto-detecting this from the API is unreliable -- Lava Burst
    -- reads as no-cooldown because its recharge is charge-based.
    fillers = {
        [188196] = true,   -- Lightning Bolt
        [188443] = true,   -- Chain Lightning
    },

    -- Cast look-ahead: what casting each ability does to auras/buffs, so the QUEUE
    -- can predict a beat ahead (e.g. Lava Burst consumes Purging Flames, so it
    -- won't be suggested twice). `grant`/`consume` are aura spell IDs; `mote` sets
    -- the predicted Master of the Elements; `skSet`/`skDelta` adjust Stormkeeper stacks.
    spellEffects = {
        VoltaicBlaze   = { grant   = { ID_PURGING } },
        LavaBurst      = { consume = { ID_PURGING, ID_LAVASURGE }, mote = true },
        ElementalBlast = { mote = false },
        EarthShock     = { mote = false },
        Earthquake     = { mote = false },
        Tempest        = { mote = false },
        Stormkeeper    = { skSet = 2 },
        -- Lightning Bolt / Chain Lightning are also MotE consumers.
        LightningBolt  = { skDelta = -1, mote = false },
        ChainLightning = { skDelta = -1, mote = false },
    },

    -- Casting these applies Flame Shock, but the Cooldown Viewer read can lag a tick.
    -- Assume Flame Shock is up for a few seconds so we don't re-suggest it immediately
    -- (short window -> corrects itself if the target actually immuned it).
    assumeOnCast = {
        FlameShock   = { aura = ID_FLAMESHOCK, dur = 4 },
        VoltaicBlaze = { aura = ID_FLAMESHOCK, dur = 4 },
    },

    -- Maelstrom is secret in combat, so predicting it drifts. Instead, gate the spenders on
    -- the game's own insufficient-power flag (spec.affordGate -> API.InsufficientPower), which
    -- reads CLEAN in combat even with the bar secret: an EXACT "can I afford it right now?"
    -- boolean, no prediction. The spender shows the moment you actually have the Maelstrom
    -- (and stays down when you don't), and a proc-free cast reads as affordable automatically.
    affordGate = { EarthShock = true, ElementalBlast = true, Earthquake = true },
    -- 4-set (Ophidian Oracle): after Stormkeeper/Ascendance fade, the proc makes your next
    -- Earth Shock / Elemental Blast / Earthquake cost 100% less Maelstrom, and the game
    -- lights that spender up on the Cooldown Manager. PRIO reads that glow (spec.freeSpendGlow)
    -- so the free spender isn't withheld by the Maelstrom gate and isn't mispredicted as
    -- having drained Maelstrom when you cast it. Inert without the 4-set (nothing glows).
    freeSpendGlow = { EarthShock = true, ElementalBlast = true, Earthquake = true },
    -- The same proc as a tracked buff (Overcharge! 1300222). Read alongside the glow, so the
    -- free spender is caught even when a UI addon restyles or hides the glow.
    freeSpendAura = ID_OVERCHARGE,
    maelstromMax = 150,
    -- On-cast Maelstrom generation. A number is a flat gain; a function receives the enemy
    -- count and returns the gain (Chain Lightning generates 2 per target it hits). Flame
    -- Shock's generation is PERIODIC (DoT ticks), not on cast -- see maelstromPassive below.
    maelstromGen = {
        LightningBolt  = 8,
        ChainLightning = function(enemies) return 2 * math.max(1, enemies or 1) end,
        LavaBurst      = 8,
        Tempest        = 0,
        FlameShock     = 0,     -- generation is periodic (maelstromPassive), not on cast
        VoltaicBlaze   = 0,
    },

    -- PASSIVE (periodic) Maelstrom. Flame Shock is a DoT kept up ~100% of the time and its
    -- ticks generate Maelstrom continuously -- the on-cast model missed this entirely, which
    -- is why the prediction lagged real Maelstrom and let you overcap. ~3 per tick; ticks
    -- come faster with haste (tickBase = un-hasted period). The engine accrues this over
    -- time while the aura is active AND only in combat (out of combat Maelstrom syncs to the
    -- real value). If it now over-predicts (spends too early), lower perTick.
    maelstromPassive = {
        { aura = "FlameShock", perTick = 3, tickBase = 2.0 },
    },

    -- Advance the prediction model on the player's own casts.
    OnCast = function(P, key, now)
        -- Master of the Elements: GRANTED by Lava Burst, CONSUMED by the next
        -- damaging cast (Lightning Bolt, Chain Lightning, Elemental Blast, Earth
        -- Shock, Earthquake, Tempest).
        if key == "LavaBurst" then
            P.mote = true
            P.moteExpire = now + 15              -- MotE buff duration (safety net)
        elseif key == "LightningBolt" or key == "ChainLightning"
            or key == "ElementalBlast" or key == "EarthShock"
            or key == "Earthquake" or key == "Tempest" then
            P.mote = false
        end
        -- Stormkeeper stacks.
        if key == "Stormkeeper" then
            P.skStacks = 2
        elseif key == "LightningBolt" or key == "ChainLightning" then
            if (P.skStacks or 0) > 0 then P.skStacks = P.skStacks - 1 end
        end
        if key == "FlameShock" or key == "VoltaicBlaze" then
            P.fsExpire = now + 18                 -- assumed Flame Shock duration
        end
    end,

    --------------------------------------------------------------------------------
    -- Debug metadata (see Debug.lua). Rows shown live; economy is informational.
    --------------------------------------------------------------------------------
    debug = {
        { label = "MotE talent",            kind = "hasMote" },
        { label = "Master of the Elements", kind = "mote" },
        { label = "Stormkeeper stacks",     kind = "skStacks" },
        { label = "Lava Burst charges",     kind = "charges", key = "LavaBurst" },
        { label = "Flame Shock (target)",   kind = "buff", spell = ID_FLAMESHOCK },
        { label = "Flame Shock pandemic",   kind = "pandemic", spell = ID_FLAMESHOCK },
        { label = "Lava Surge",             kind = "buff", spell = ID_LAVASURGE },
        { label = "Purging Flames",         kind = "buff", spell = ID_PURGING },
        { label = "Overcharge! (4-set)",    kind = "buff", spell = ID_OVERCHARGE },
        { label = "Void Surge (12.2 2pc)",  kind = "buff", spell = ID_VOIDSURGE },
        { label = "Elemental Void (4pc)",   kind = "buff", spell = ID_ELEVOID },
    },
    economy = {
        gen   = { "Lightning Bolt", "Chain Lightning", "Lava Burst", "Tempest" },
        spend = { "Earth Shock", "Elemental Blast", "Earthquake" },
    },

    -- Priority lists as DATA. Each entry: { spell = <key>, cond = <declarative or
    -- nil>, ignoreCD = <bool> }. Conditions are self-referential where relevant
    -- (buffMissing/buffActive read the entry's OWN spell aura). The engine already
    -- gates every entry on known + off-cooldown + usable, so most need no condition.
    -- Defaults follow Wowhead's Farseer / Voltaic Blaze build. "Ascendance after
    -- Stormkeeper" = Stormkeeper on cooldown OR its buff up; Flame Shock is kept up
    -- by casting Voltaic Blaze when the DoT is missing; Lava Burst consumes Purging
    -- Flames in AoE. All conditions read live off the Cooldown Viewer.
    priority = {
        -- The user's tuned lists (1.3.6), shipped as the defaults. Built for the meta
        -- Farseer build; untalented abilities are filtered by IsKnown and MotE lines are
        -- talent-gated, so off-meta builds still run, just less precisely.
        st = {
            { spell = "Stormkeeper" },
            { spell = "AncestralSwiftness" },
            { spell = "FlameShock",     ignoreCD = true, cond = OR(buffDown(ID_FLAMESHOCK), refreshable(ID_FLAMESHOCK)) },
            { spell = "Ascendance" },
            { spell = "ElementalBlast", cond = moteUp },
            { spell = "LavaBurst",      cond = moteDown },
            { spell = "LightningBolt",  cond = moteUp },
            { spell = "ElementalBlast" },
            { spell = "LavaBurst",      cond = buffUp(ID_LAVASURGE) },
            { spell = "LavaBurst" },
            { spell = "LightningBolt" },
        },

        cleave = {
            { spell = "Stormkeeper" },
            { spell = "AncestralSwiftness" },
            { spell = "FlameShock",     ignoreCD = true, cond = AND(refreshable(ID_FLAMESHOCK), talentNo(ID_VOLTAIC), usable(ID_FLAMESHOCK)) },
            { spell = "VoltaicBlaze",   cond = AND(usable(ID_VOLTAIC), talent(ID_VOLTAIC), buffDown(ID_PURGING)) },
            { spell = "Ascendance" },
            { spell = "ElementalBlast", cond = moteUp },
            { spell = "ChainLightning", cond = moteUp },
            { spell = "ElementalBlast" },
            { spell = "LavaBurst",      cond = AND(buffUp(ID_PURGING), buffUp(ID_LAVASURGE)) },
            { spell = "LavaBurst",      cond = AND(buffUp(ID_PURGING), cdReady(ID_VOLTAIC)) },
            { spell = "ChainLightning" },
        },

        aoe = {
            { spell = "Stormkeeper" },
            { spell = "AncestralSwiftness" },
            { spell = "FlameShock",     ignoreCD = true, cond = AND(refreshable(ID_FLAMESHOCK), talentNo(ID_VOLTAIC)) },
            { spell = "VoltaicBlaze",   cond = AND(talent(ID_VOLTAIC), usable(ID_VOLTAIC), buffDown(ID_PURGING)) },
            { spell = "Ascendance" },
            { spell = "Earthquake",     cond = moteUp },
            { spell = "ChainLightning", cond = moteUp },
            { spell = "LavaBurst",      cond = AND(buffUp(ID_PURGING), buffUp(ID_LAVASURGE)) },
            { spell = "Earthquake" },
            { spell = "LavaBurst",      cond = AND(buffUp(ID_PURGING), cdReady(ID_VOLTAIC)) },
            { spell = "ChainLightning" },
        },
    },
}

PRIO.specs[spec.specID] = spec
