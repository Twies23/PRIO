-- Engine.lua -------------------------------------------------------------------
-- The priority evaluator + local prediction model.
--
-- Readable signals (cooldown-ready, Maelstrom, enemy count, spell known) are read
-- live each tick. The unreadable layer (procs, buff windows, stacks, Flame Shock
-- timing) is *predicted* from a state table P that is advanced by the player's own
-- UNIT_SPELLCAST_SUCCEEDED events and reset when leaving combat.
--------------------------------------------------------------------------------

local ADDON, PRIO = ...
local API = PRIO.API
local Engine = { P = {} }
PRIO.Engine = Engine

local spec          -- active spec definition (from PRIO.specs[specID])
local idToKey = {}  -- resolved spellID -> spec key (incl. base/override)
local Entry         -- forward decl: builds a display entry from a spellID

--------------------------------------------------------------------------------
-- Shared declarative conditions (used by built-in lists, custom lists, and the
-- options editor).
--
--   cond = nil                                        -> always
--   cond = { op="and"|"or", clauses = { clause... } } -> group
--   cond = <clause>                                    -> single (legacy)
--
-- A clause = { type=, spell=<spellID or nil=self>, v=<number> }. Buff/cooldown
-- clauses can reference ANY spell (cross-spell), so e.g. "Ascendance if
-- Stormkeeper is off cooldown OR Stormkeeper buff is up" is expressible.
-- Everything fails OPEN (unreadable -> passes) so a secret value never blanks
-- the strip.
--------------------------------------------------------------------------------
local Cond = {}
PRIO.Cond = Cond

-- Clause type metadata, in editor-dropdown order.
-- `target` = which option list the spell dropdown draws from: "buff" (auras only),
-- "ability" (castables only), "duration" (only auras with a tracked duration). `tag` =
-- a spec-specific concept; the type only appears when the spec opts in via spec.condTags.
Cond.types = {
    { value = "buffActive",  text = "Has buff",       needsSpell = true, target = "buff" },
    { value = "buffMissing", text = "Missing buff",   needsSpell = true, target = "buff" },
    -- CONFIRMED missing: true only on a CLEAN "absent" read. "Missing buff" also passes when
    -- the read is unreadable/untracked (right for "a buff I don't have"), which is wrong when
    -- the line means "a threshold buff dropped" (Ossuary = 5+ Bone Shield, Bone Shield gone):
    -- a blank read would spam. Unreadable -> never fires.
    { value = "buffMissingConfirmed", text = "Missing buff (confirmed)", needsSpell = true, target = "buff" },
    { value = "debuffActive",  text = "Enemy has debuff",     needsSpell = true, target = "buff" },
    { value = "debuffMissing", text = "Enemy missing debuff", needsSpell = true, target = "buff" },
    { value = "cdReady",     text = "Off cooldown",   needsSpell = true, target = "ability" },
    { value = "cdNotReady",  text = "On cooldown",    needsSpell = true, target = "ability" },
    { value = "talentYes",   text = "Talent selected",     needsTalent = true },
    { value = "talentNo",    text = "Talent not selected", needsTalent = true },
    { value = "lastCast",    text = "Just cast",       needsSpell = true, target = "ability" },
    { value = "lastCastNot", text = "Didn't just cast", needsSpell = true, target = "ability" },
    { value = "refreshable", text = "Is refreshable (missing or pandemic)", needsSpell = true, target = "buff" },
    { value = "moteUp",      text = "MotE up",   tag = "ele" },
    { value = "moteDown",    text = "MotE down", tag = "ele" },
    { value = "skStacks",    text = "SK stacks \226\137\165", needsValue = true, min = 1, max = 4, def = 1, tag = "ele" },
    { value = "stacksMin",   text = "Buff stacks \226\137\165", needsSpell = true, needsValue = true, min = 1, max = 12, def = 2, target = "buff" },
    { value = "stacksMax",   text = "Buff stacks \226\137\164", needsSpell = true, needsValue = true, min = 0, max = 12, def = 1, target = "buff" },
    { value = "stacksEq",    text = "Buff stacks =", needsSpell = true, needsValue = true, min = 0, max = 12, def = 1, target = "buff" },
    -- NOTE: proc-glow (glowing/notGlowing) and predicted-stack (predStackMin/Max) clause
    -- types are still evaluated below, but are NOT offered as raw picker options -- they
    -- are surfaced only as named spec.condPresets (e.g. "Sudden Death up"), so the user
    -- never has to know "Execute glow == Sudden Death".
    { value = "chargesMin",  text = "Charges \226\137\165", needsValue = true, min = 1, max = 5, def = 2 },
    { value = "chargesMax",  text = "Charges \226\137\164", needsValue = true, min = 0, max = 5, def = 1 },
    { value = "chargesEq",   text = "Charges =", needsValue = true, min = 0, max = 5, def = 1 },
    -- At max charges = NOT recharging. Read from the game's clean recharge flag (isActive),
    -- so it's exact even when the charge COUNT is secret. Look-ahead aware: a charge spent
    -- earlier in the queue means "recharging" for the later slots.
    { value = "chargesFull",       text = "At max charges", needsSpell = true, target = "ability" },
    { value = "chargesRecharging", text = "Recharging",     needsSpell = true, target = "ability" },
    { value = "auraRemainMin", text = "Buff time left \226\137\165", needsSpell = true, needsValue = true, min = 0, max = 30, def = 3, target = "duration" },
    { value = "auraRemainMax", text = "Buff time left \226\137\164", needsSpell = true, needsValue = true, min = 0, max = 30, def = 3, target = "duration" },
    { value = "cdRemainMin", text = "Cooldown \226\137\165", needsSpell = true, needsValue = true, min = 0, max = 180, def = 10, target = "ability" },
    { value = "cdRemainMax", text = "Cooldown \226\137\164", needsSpell = true, needsValue = true, min = 0, max = 180, def = 10, target = "ability" },
    -- Time until the NEXT charge lands, for charge spells (Barbed Shot / Kill Command).
    -- Distinct from cdRemain, which reads 0 while any charge is banked.
    { value = "chargeTimeMin", text = "Next charge \226\137\165 (s)", needsSpell = true, needsValue = true, min = 0, max = 30, def = 2, target = "ability" },
    { value = "chargeTimeMax", text = "Next charge \226\137\164 (s)", needsSpell = true, needsValue = true, min = 0, max = 30, def = 2, target = "ability" },
    { value = "resourceMin", text = "Resource \226\137\165", needsValue = true, min = 0, max = 12, def = 2 },
    { value = "resourceMax", text = "Resource \226\137\164", needsValue = true, min = 0, max = 12, def = 2 },
    { value = "resourceEq",  text = "Resource =", needsValue = true, min = 0, max = 12, def = 2 },
    -- Resource >= N, but ONLY on a real read (raw or clean percent) -- never on a prediction.
    -- Fails CLOSED when the value can't be read, so an estimate can't fire a spend gate.
    { value = "resourceReadMin", text = "Resource \226\137\165 (read only)", needsValue = true, min = 0, max = 150, def = 75 },
    -- Resource ABOVE N, known from Audio Assist's "Say Your <Power>: Every N%" lines (volume 0
    -- is fine): the alert fires exactly when the real value crosses a line, so an upward
    -- crossing of the line at N is a fact, not an estimate. Primary: the tracked band; queued
    -- slots: the look-ahead estimate (which the lines keep honest). Fails closed when the
    -- alert is off or the band isn't known (reload in combat -> known again out of combat).
    { value = "resourceLineMin", text = "Resource above (audio line)", needsValue = true, min = 0, max = 150, def = 100 },
    { value = "resourceLineMax", text = "Resource below (audio line)", needsValue = true, min = 0, max = 150, def = 30 },
    { value = "usable",      text = "Usable",       needsSpell = true, target = "ability" },
    -- Blizzard's Assisted Combat (Single-Button Assistant) is suggesting this spell right now.
    -- It is computed from values we can't read (Blood: Death Strike at ~90 Runic Power), so it
    -- stands in for them. Primary slot only (it describes NOW); fails closed when unreadable.
    { value = "assistSuggests", text = "Blizzard suggests", needsSpell = true, target = "ability" },
    { value = "notUsable",   text = "Not usable",   needsSpell = true, target = "ability" },
    -- Blizzard's red low-health screen flash showed within the last N seconds (it pulses, so
    -- a short memory bridges the gaps). Primary slot only; fails closed when the flash can't
    -- be read (option off / frame missing).
    -- Audio Assist "Pulse Your Health: Under N%" (volume 0 is fine): Blizzard's own pulse
    -- decides from your real health. Primary slot only; fails closed when the pulse is off.
    { value = "healthPulse", text = "Health under audio pulse %" },
    { value = "lowHealth",   text = "Low health (screen flash) within N sec", needsValue = true, min = 0, max = 10, def = 3 },
    -- A READABLE low-resource proxy for specs whose resource is a secret filling bar
    -- (Energy/Focus/Rage). The raw value is unreadable in combat, but the game's own
    -- insufficient-power FLAG is clean -- so "can't afford <a spell of known cost>"
    -- stands in for "below that much resource" (e.g. Mutilate costs 50 Energy, so
    -- noPower(Mutilate) means Energy < 50). Both fail CLOSED: an unreadable flag
    -- never fires the clause, so a bad read can't spam a resource cooldown.
    { value = "noPower",     text = "Can't afford",   needsSpell = true, target = "ability", tag = "nopower" },
    { value = "hasPower",    text = "Can afford",     needsSpell = true, target = "ability", tag = "nopower" },
    { value = "enemiesMin",  text = "Enemies \226\137\165",   needsValue = true, min = 1, max = 10, def = 2 },
    { value = "enemiesMax",  text = "Enemies \226\137\164",   needsValue = true, min = 1, max = 10, def = 1 },
    { value = "enemiesEq",   text = "Enemies =",   needsValue = true, min = 1, max = 10, def = 1 },
    { value = "groupSizeMin", text = "Group size \226\137\165", needsValue = true, min = 1, max = 40, def = 5 },
    { value = "groupSizeMax", text = "Group size \226\137\164", needsValue = true, min = 1, max = 40, def = 5 },
    { value = "energyNearCap",    text = "Energy near cap",     tag = "energy" },
    { value = "energyNotNearCap", text = "Energy not near cap", tag = "energy" },
    { value = "energyPctMin", text = "Energy % \226\137\165", needsValue = true, min = 0, max = 100, def = 80, tag = "energy" },
    { value = "energyPctMax", text = "Energy % \226\137\164", needsValue = true, min = 0, max = 100, def = 20, tag = "energy" },
    -- Outlaw: Opportunity charges (PRIO's tracked count, 0/3/6), not the Cooldown Manager's
    -- max-charges read. Only offered when the spec opts in (condTags.outlaw).
    { value = "oppStacksMin", text = "Opportunity \226\137\165", needsValue = true, min = 0, max = 6, def = 6, tag = "outlaw" },
    { value = "oppStacksMax", text = "Opportunity \226\137\164", needsValue = true, min = 0, max = 6, def = 3, tag = "outlaw" },
    { value = "oppStacksEq",  text = "Opportunity =",  needsValue = true, min = 0, max = 6, def = 3, tag = "outlaw" },
    -- Supercharged combo points (Supercharger talent, Outlaw + Subtlety) -- predicted 0-2.
    { value = "superChargeMin", text = "Supercharged CP \226\137\165", needsValue = true, min = 0, max = 2, def = 1, tag = "supercharge" },
    { value = "superChargeMax", text = "Supercharged CP \226\137\164", needsValue = true, min = 0, max = 2, def = 1, tag = "supercharge" },
    { value = "superChargeEq",  text = "Supercharged CP =",  needsValue = true, min = 0, max = 2, def = 1, tag = "supercharge" },
    -- Player is stealthed (Stealth / Vanish / Shadow Dance) -- reads IsStealthed() clean.
    { value = "stealthed",    text = "Stealthed",     tag = "stealth" },
    -- Charges of the max-health-tracked buff (Blood: Bone Shield) CONSUMED in the last 5s --
    -- one per melee attack against you, so it reads incoming melee pressure. Fails closed.
    { value = "hsLostMin", text = "Bone Shield lost (5s) \226\137\165", needsValue = true, min = 1, max = 12, def = 4, tag = "healthstacks" },
    { value = "hsLostMax", text = "Bone Shield lost (5s) \226\137\164", needsValue = true, min = 0, max = 12, def = 1, tag = "healthstacks" },
    -- Death Knight runes ready (0-6), read like combo points (API.Runes). Fail CLOSED when
    -- unreadable. In the look-ahead it's the simulated count (spent per pick, regen credited).
    { value = "runesMin", text = "Runes \226\137\165", needsValue = true, min = 0, max = 6, def = 2, tag = "runes" },
    { value = "runesMax", text = "Runes \226\137\164", needsValue = true, min = 0, max = 6, def = 1, tag = "runes" },
    { value = "notStealthed", text = "Not stealthed", tag = "stealth" },
    -- Hunter pet state (readable in combat): no pet / pet dead / pet up.
    { value = "petMissing", text = "No pet",     tag = "pet" },
    { value = "petDead",    text = "Pet dead",   tag = "pet" },
    { value = "petActive",  text = "Pet active", tag = "pet" },
    -- Devourer: souls on the GROUND (uncollected). The count is SECRET in combat, so this
    -- is PRIO's dead-reckoned ESTIMATE (spawns from casts, swept by Reap/Cull) -- see
    -- Spec_Devourer OnCast. Drives the Reap-at-4 / Eradicate-at-10 breakpoints.
    { value = "soulsGroundMin", text = "Ground souls \226\137\165", needsValue = true, min = 0, max = 10, def = 4, tag = "devourer" },
    { value = "soulsGroundMax", text = "Ground souls \226\137\164", needsValue = true, min = 0, max = 10, def = 4, tag = "devourer" },
    -- Devourer: COLLECTED souls (0-50, progress to Void Metamorphosis). Reads CLEAN in
    -- combat from the soul-count aura's applications (spec.soulTrack.countAura).
    { value = "soulsHeldMin", text = "Collected souls \226\137\165", needsValue = true, min = 0, max = 50, def = 30, tag = "devourer" },
    { value = "soulsHeldMax", text = "Collected souls \226\137\164", needsValue = true, min = 0, max = 50, def = 30, tag = "devourer" },
}

-- A spec.condPresets entry -> a picker option. Presets are NAMED boolean conditions
-- (e.g. "Sudden Death up") that resolve to an underlying clause (a glow or predicted-
-- stack read) the user never has to see. Clause form: { type = "preset:<key>" }.
local function resolvePreset(t)
    if type(t) ~= "string" then return nil end
    local key = t:match("^preset:(.+)$")
    if not (key and spec and spec.condPresets) then return nil end
    for _, p in ipairs(spec.condPresets) do if p.key == key then return p end end
    return nil
end
Cond.ResolvePreset = resolvePreset

-- The condition types a spec should offer: generic ones always, tagged ones only when
-- the spec opts in (spec.condTags[tag]); plus the spec's named presets. Keeps Shaman-
-- only MotE/SK stacks off Monk, etc.
-- Prebuilt value choices for a condition type (a dropdown instead of a number stepper), or
-- nil. "RP above (audio line)": only the values that ARE lines for the current Audio Assist
-- setting (Every 30% at 125 RP -> 87 / 50 / 12), highest first -- any other number would
-- never fire. A saved value that isn't a line now is kept and flagged.
function Cond.ValueOptions(t, specArg, cur)
    if (t ~= "resourceLineMin" and t ~= "resourceLineMax") or not (specArg and specArg.resourceLines) then return nil end
    local pt = specArg.resourceLines.power
    local T = API.PowerLineThreshold and API.PowerLineThreshold(pt)
    local note = ""
    local defT = (specArg.resourceLines and specArg.resourceLines.defaultStep) or 30
    if not (T and T > 0) then T = defT; note = (" (needs Every %d%%)"):format(defT) end
    local M = API.SafeNum(API.PowerMax(pt)) or specArg.maelstromMax or 100
    local L = Engine.ResourceLines and Engine.ResourceLines(T, M) or {}
    local out, seen = {}, {}
    for i = #L, 1, -1 do
        local v = math.floor(L[i])
        if v > 0 and not seen[v] then
            seen[v] = true
            out[#out + 1] = { value = v, text = "> " .. v .. note }
        end
    end
    if cur and not seen[cur] then
        out[#out + 1] = { value = cur, text = "> " .. cur .. " (not a line now)" }
    end
    return out
end

function Cond.TypesForSpec(specArg)
    local tags = specArg and specArg.condTags
    local out = {}
    for _, m in ipairs(Cond.types) do
        if not m.tag or (tags and tags[m.tag]) then
            if (m.value == "resourceLineMin" or m.value == "resourceLineMax") and specArg and specArg.resourceLines then
                -- "RP/Mana above/below" + a dropdown of the real lines (Cond.ValueOptions)
                local c = {}
                for k, v in pairs(m) do c[k] = v end
                local rname = specArg.resourceLines.label or specArg.resourceShort or specArg.resourceLabel or "Resource"
                c.text = rname .. (m.value == "resourceLineMin" and " above (audio line)" or " below (audio line)")
                m = c
            end
            out[#out + 1] = m
        end
    end
    if specArg and specArg.condPresets then
        for _, p in ipairs(specArg.condPresets) do
            out[#out + 1] = { value = "preset:" .. p.key, text = p.label or p.key }
        end
    end
    return out
end

-- The editor's condition-type MENU: the same types, grouped under headers, minus what the
-- spec hides (spec.condHide, presets with hidden = true -- still evaluated for saved rows).
-- `cur` (the clause's current type) is always kept so an existing row keeps its label.
local MENU_GROUPS = {
    { "Buffs & debuffs", { "buffActive", "buffMissing", "buffMissingConfirmed", "debuffActive",
        "debuffMissing", "refreshable", "stacksMin", "stacksMax", "stacksEq", "auraRemainMin", "auraRemainMax" } },
    { "Cooldowns & charges", { "cdReady", "cdNotReady", "cdRemainMin", "cdRemainMax", "usable", "notUsable",
        "assistSuggests", "chargesMin", "chargesMax", "chargesEq", "chargesFull", "chargesRecharging",
        "chargeTimeMin", "chargeTimeMax", "lastCast", "lastCastNot" } },
    { "Resources", { "resourceLineMin", "resourceLineMax", "resourceMin", "resourceMax", "resourceEq", "resourceReadMin",
        "runesMin", "runesMax", "noPower", "hasPower", "energyNearCap", "energyNotNearCap", "energyPctMin",
        "energyPctMax", "oppStacksMin", "oppStacksMax", "oppStacksEq", "superChargeMin", "superChargeMax",
        "superChargeEq", "soulsGroundMin", "soulsGroundMax", "soulsHeldMin", "soulsHeldMax",
        "moteUp", "moteDown", "skStacks" } },
    { "Health & damage taken", { "healthPulse", "lowHealth", "hsLostMin", "hsLostMax" } },
    { "Enemies", { "enemiesMin", "enemiesMax", "enemiesEq" } },
    { "Other", { "groupSizeMin", "groupSizeMax", "stealthed", "notStealthed", "petMissing", "petDead", "petActive", "talentYes", "talentNo" } },
}
function Cond.TypesMenu(specArg, cur)
    local hide = (specArg and specArg.condHide) or {}
    local byValue, placed = {}, {}
    local types = Cond.TypesForSpec(specArg)
    for _, m in ipairs(types) do byValue[m.value] = m end
    local out = {}
    local function section(title, items)
        if #items == 0 then return end
        out[#out + 1] = { value = "__hdr:" .. title, text = title, header = true }
        for _, m in ipairs(items) do out[#out + 1] = m end
    end
    for _, g in ipairs(MENU_GROUPS) do
        local items = {}
        for _, v in ipairs(g[2]) do
            local m = byValue[v]
            if m and (not hide[v] or v == cur) then items[#items + 1] = m end
            placed[v] = true
        end
        section(g[1], items)
    end
    -- Anything new that isn't grouped yet still shows (under Other).
    local rest = {}
    for _, m in ipairs(types) do
        if not placed[m.value] and not tostring(m.value):find("^preset:") and (not hide[m.value] or m.value == cur) then
            rest[#rest + 1] = m
        end
    end
    section("More", rest)
    -- The spec's named conditions, last and under the spec's own name.
    local presets = {}
    for _, p in ipairs((specArg and specArg.condPresets) or {}) do
        local v = "preset:" .. p.key
        if not p.hidden or v == cur then presets[#presets + 1] = byValue[v] end
    end
    section(((specArg and specArg.label) or "Spec") .. " specials", presets)
    return out
end
-- TRACKED-ONLY condition types. Buff time left, buff stacks, charges, next-charge time and
-- cooldown left are SECRET in 12.1 combat for an arbitrary spell -- they only read for
-- spells a spec DELIBERATELY models (a cast-seeded timer, a predicted counter, a charge or
-- cooldown tracker) or deliberately uses in its shipped lists. The Condition Test (1.3.3)
-- confirmed it: everything else read "always false" / "always true" in combat. The editor
-- therefore only offers these targets; with none it says so.
local TRACKED_ONLY = {
    auraRemainMin = "duration", auraRemainMax = "duration",
    stacksMin = "stacks", stacksMax = "stacks", stacksEq = "stacks",
    chargesMin = "charges", chargesMax = "charges", chargesEq = "charges",
    chargeTimeMin = "charges", chargeTimeMax = "charges",
    chargesFull = "charges", chargesRecharging = "charges",
    cdRemainMin = "cooldown", cdRemainMax = "cooldown",
}
function Cond.TrackedKind(t) return TRACKED_ONLY[t] end

local trackedCache = setmetatable({}, { __mode = "k" })
-- Ordered list + set of spell ids that `kind` ("duration"/"stacks"/"charges"/"cooldown")
-- works for on spec `s`.
local function TrackedFor(s, kind)
    if not s then return {}, {} end
    trackedCache[s] = trackedCache[s] or {}
    local hit = trackedCache[s][kind]
    if hit then return hit.list, hit.set end
    local list, set = {}, {}
    local function add(id)
        if type(id) == "number" and id ~= 0 and not set[id] then set[id] = true; list[#list + 1] = id end
    end
    local function addKey(key) add(s.spells and s.spells[key]) end
    -- 1. What the spec models.
    if kind == "duration" then
        for _, entry in pairs(s.auraDurations or {}) do
            local grants = entry.spell and { entry } or entry
            for _, g in ipairs(grants) do add(g.spell) end
        end
        for aid in pairs(s.auraGainTimers or {}) do add(aid) end
    elseif kind == "stacks" then
        if s.tigereye then add(s.tigereye.spell) end
        for counterID in pairs(s.stackTrack or {}) do add(counterID) end
    elseif kind == "charges" then
        for key in pairs(s.chargeTrack or {}) do addKey(key) end
    elseif kind == "cooldown" then
        for key in pairs(s.cooldownTrack or {}) do addKey(key) end
    end
    -- 2. What the spec deliberately uses with that condition kind in its shipped lists,
    --    presets and alerts (a charges clause with no spell reads its row's own spell).
    local function walk(c, rowSid)
        if type(c) ~= "table" then return end
        if c.clauses then for _, x in ipairs(c.clauses) do walk(x, rowSid) end return end
        if c.type and TRACKED_ONLY[c.type] == kind then add(c.spell or rowSid) end
    end
    local function walkList(L)
        for _, e in ipairs(L or {}) do
            local rowSid = (type(e.spell) == "number") and e.spell or (s.spells and s.spells[e.spell])
            walk(e.cond, rowSid)
        end
    end
    if s.priorityByVariant then
        for _, lists in pairs(s.priorityByVariant) do for _, L in pairs(lists) do walkList(L) end end
    elseif type(s.priority) == "table" then
        for _, L in pairs(s.priority) do walkList(L) end
    end
    for _, p in ipairs(s.condPresets or {}) do walk(p.clause) end
    for _, a in ipairs(s.alerts or {}) do walk(a.when) end
    trackedCache[s][kind] = { list = list, set = set }
    return list, set
end

-- Spell ids a tracked-only condition type works for on spec `s` (ordered), plus a set.
-- nil, nil for a type that isn't tracked-only (it works on anything).
function Cond.TrackedSpells(s, t)
    local kind = TRACKED_ONLY[t]
    if not kind then return nil, nil end
    return TrackedFor(s, kind)
end

function Cond.TypeMeta(t)
    for _, m in ipairs(Cond.types) do if m.value == t then return m end end
    -- Presets need no spell/value picker (the underlying clause carries them).
    local p = resolvePreset(t)
    if p then return { value = t, text = p.label or p.key } end
end

local function SpellShort(sid)
    if not sid then return "self" end
    return API.SpellName(sid)
end

function Cond.ClauseLabel(cl, selfSid)
    local t = cl.type
    local preset = resolvePreset(t)
    if preset then return preset.label or "?" end
    local name = SpellShort(cl.spell or selfSid)
    if t == "buffActive" then return name .. " buff"
    elseif t == "buffMissing" then return "no " .. name .. " buff"
    elseif t == "buffMissingConfirmed" then return "no " .. name .. " buff (confirmed)"
    elseif t == "assistSuggests" then return "Blizzard suggests " .. name
    elseif t == "healthPulse" then
        local p = API.HealthPulsePercent and API.HealthPulsePercent()
        return "Health < " .. (p and (p .. "%") or "pulse %")
    elseif t == "lowHealth" then return "Low health (flash, " .. (cl.v or 3) .. "s)"
    elseif t == "hsLostMin" then return "Bone Shield lost (5s) \226\137\165 " .. (cl.v or 0)
    elseif t == "hsLostMax" then return "Bone Shield lost (5s) \226\137\164 " .. (cl.v or 0)
    elseif t == "runesMin" then return "Runes \226\137\165 " .. (cl.v or 0)
    elseif t == "runesMax" then return "Runes \226\137\164 " .. (cl.v or 0)
    elseif t == "debuffActive" then return "enemy " .. name .. " debuff"
    elseif t == "debuffMissing" then return "enemy no " .. name .. " debuff"
    elseif t == "cdReady" then return name .. " ready"
    elseif t == "cdNotReady" then return name .. " on CD"
    elseif t == "talentYes" then return (cl.spell and SpellShort(cl.spell) or "talent") .. " talented"
    elseif t == "talentNo" then return "no " .. (cl.spell and SpellShort(cl.spell) or "talent") .. " talent"
    elseif t == "lastCast" then return "just cast " .. name
    elseif t == "lastCastNot" then return "not just " .. name
    elseif t == "refreshable" then return name .. " refreshable"
    elseif t == "stacksMin" then return name .. " \226\137\165 " .. (cl.v or 1) .. " stk"
    elseif t == "stacksMax" then return name .. " \226\137\164 " .. (cl.v or 1) .. " stk"
    elseif t == "stacksEq" then return name .. " = " .. (cl.v or 1) .. " stk"
    elseif t == "glowing" then return name .. " glowing"
    elseif t == "notGlowing" then return name .. " not glowing"
    elseif t == "predStackMin" then return name .. " \226\137\165 " .. (cl.v or 1) .. " stk~"
    elseif t == "predStackMax" then return name .. " \226\137\164 " .. (cl.v or 1) .. " stk~"
    elseif t == "chargesMin" then return name .. " \226\137\165 " .. (cl.v or 1) .. " chg"
    elseif t == "chargesMax" then return name .. " \226\137\164 " .. (cl.v or 1) .. " chg"
    elseif t == "chargesEq" then return name .. " = " .. (cl.v or 1) .. " chg"
    elseif t == "chargesFull" then return name .. " at max charges"
    elseif t == "chargesRecharging" then return name .. " recharging"
    elseif t == "auraRemainMin" then return name .. " \226\137\165 " .. (cl.v or 0) .. "s left"
    elseif t == "auraRemainMax" then return name .. " \226\137\164 " .. (cl.v or 0) .. "s left"
    elseif t == "cdRemainMin" then return name .. " CD \226\137\165 " .. (cl.v or 0) .. "s"
    elseif t == "cdRemainMax" then return name .. " CD \226\137\164 " .. (cl.v or 0) .. "s"
    elseif t == "chargeTimeMin" then return name .. " next chg \226\137\165 " .. (cl.v or 0) .. "s"
    elseif t == "chargeTimeMax" then return name .. " next chg \226\137\164 " .. (cl.v or 0) .. "s"
    elseif t == "resourceMin" then return (spec and spec.resourceLabel or "resource") .. " \226\137\165 " .. (cl.v or 0)
    elseif t == "resourceMax" then return (spec and spec.resourceLabel or "resource") .. " \226\137\164 " .. (cl.v or 0)
    elseif t == "resourceEq" then return (spec and spec.resourceLabel or "resource") .. " = " .. (cl.v or 0)
    elseif t == "resourceReadMin" then return (spec and spec.resourceLabel or "resource") .. " \226\137\165 " .. (cl.v or 0) .. " (read)"
    elseif t == "resourceLineMin" then
        local rname = (spec and spec.resourceLines and spec.resourceLines.label) or (spec and spec.resourceLabel) or "resource"
        return rname .. " > " .. (cl.v or 0) .. " (audio line)"
    elseif t == "resourceLineMax" then
        local rname = (spec and spec.resourceLines and spec.resourceLines.label) or (spec and spec.resourceLabel) or "resource"
        return rname .. " < " .. (cl.v or 0) .. " (audio line)"
    elseif t == "energyNearCap" then return "Energy near cap"
    elseif t == "energyNotNearCap" then return "Energy not near cap"
    elseif t == "energyPctMin" then return "Energy \226\137\165 " .. (cl.v or 0) .. "%"
    elseif t == "energyPctMax" then return "Energy \226\137\164 " .. (cl.v or 0) .. "%"
    elseif t == "usable" then return name .. " usable"
    elseif t == "notUsable" then return name .. " unusable"
    elseif t == "noPower" then return "can't afford " .. name
    elseif t == "hasPower" then return "can afford " .. name
    elseif t == "overrideActive" then return name .. " replaced" .. (cl.v and (" by " .. SpellShort(cl.v)) or "")
    elseif t == "moteUp" then return "MotE up"
    elseif t == "moteDown" then return "MotE down"
    elseif t == "skStacks" then return "SK \226\137\165 " .. (cl.v or 1)
    elseif t == "enemiesMin" then return "\226\137\165 " .. (cl.v or 1) .. " enemies"
    elseif t == "enemiesMax" then return "\226\137\164 " .. (cl.v or 1) .. " enemies"
    elseif t == "enemiesEq" then return "= " .. (cl.v or 1) .. " enemies"
    elseif t == "groupSizeMin" then return "group \226\137\165 " .. (cl.v or 1)
    elseif t == "groupSizeMax" then return "group \226\137\164 " .. (cl.v or 1)
    elseif t == "oppStacksMin" then return "Opportunity \226\137\165 " .. (cl.v or 0)
    elseif t == "oppStacksMax" then return "Opportunity \226\137\164 " .. (cl.v or 0)
    elseif t == "oppStacksEq" then return "Opportunity = " .. (cl.v or 0)
    elseif t == "superChargeMin" then return "Supercharged CP \226\137\165 " .. (cl.v or 0)
    elseif t == "superChargeMax" then return "Supercharged CP \226\137\164 " .. (cl.v or 0)
    elseif t == "superChargeEq" then return "Supercharged CP = " .. (cl.v or 0)
    elseif t == "soulsGroundMin" then return "Ground souls \226\137\165 " .. (cl.v or 0)
    elseif t == "soulsGroundMax" then return "Ground souls \226\137\164 " .. (cl.v or 0)
    elseif t == "soulsHeldMin" then return "Collected souls \226\137\165 " .. (cl.v or 0)
    elseif t == "soulsHeldMax" then return "Collected souls \226\137\164 " .. (cl.v or 0)
    elseif t == "stealthed" then return "Stealthed"
    elseif t == "notStealthed" then return "Not stealthed"
    elseif t == "petMissing" then return "no pet"
    elseif t == "petDead" then return "pet dead"
    elseif t == "petActive" then return "pet active"
    elseif t == "tgtAura" then return name .. " on target"
    elseif t == "tgtAuraMissing" then return "target no " .. name
    end
    return "?"
end

-- Compact summary for the priority-row chip.
function Cond.Summary(cond, selfSid)
    if not cond then return "always" end
    local cl = cond.clauses
    if not cl then return Cond.ClauseLabel(cond, selfSid) end
    if #cl == 0 then return "always" end
    if #cl == 1 then return Cond.ClauseLabel(cl[1], selfSid) end
    return #cl .. " conditions (" .. (cond.op == "or" and "ANY" or "ALL") .. ")"
end

-- Full readable description (for the text export). Expands every clause.
function Cond.Describe(cond, selfSid)
    if not cond then return "always" end
    local cl = cond.clauses
    if not cl then return Cond.ClauseLabel(cond, selfSid) end
    if #cl == 0 then return "always" end
    if #cl == 1 then return Cond.ClauseLabel(cl[1], selfSid) end
    local parts = {}
    for _, c in ipairs(cl) do parts[#parts + 1] = Cond.ClauseLabel(c, selfSid) end
    local head = (cond.op == "or") and "ANY" or "ALL"
    return head .. "( " .. table.concat(parts, (cond.op == "or") and " OR " or " AND ") .. " )"
end

function Cond.Copy(c)
    if not c then return nil end
    if c.clauses then
        local cl = {}
        for i, x in ipairs(c.clauses) do cl[i] = Cond.Copy(x) end   -- recurse (don't flatten groups to empty)
        return { op = c.op or "and", clauses = cl }
    end
    return { type = c.type, spell = c.spell, v = c.v }
end

-- Did the last cast match a referenced spell? Compares by spec key (override-aware)
-- when both resolve, else by raw spell ID.
-- SUPERCHARGER (spec.superchargeTrack): a talent that supercharges N combo points when a
-- trigger spell is cast; each DAMAGING finisher consumes one. The count isn't readable,
-- so it's predicted from our own casts -- live on Engine.P and per slot in the look-ahead.
--   superchargeTrack = { talent = id, charge = { Key = n, ... }, consume = { Key = true } }
-- Returns the new count, or nil when the cast doesn't touch it / not talented.
local function SuperchargeAfter(cur, key)
    local st = spec and spec.superchargeTrack
    if not (st and key and API.IsKnown(st.talent)) then return nil end
    local n = st.charge and st.charge[key]
    if n then return n end                                    -- re-supercharge (not additive)
    if st.consume and st.consume[key] then return math.max(0, (cur or 0) - 1) end
    return nil
end

local function LastCastMatch(ref, S)
    if not ref then return false end
    local refKey = idToKey[ref]
    if refKey and S.lastCastKey then return refKey == S.lastCastKey end
    return ref == S.lastCastID
end

-- Current charges of a spell: predicted for spec-tracked charge spells, else the
-- readable count. nil when the spell has no charges / can't tell.
-- Effective current charges for conditions and the Debug window. Clean read first
-- (EllesmereUI's method): GetSpellCharges().isActive is false ONLY at max, so at max we
-- know the exact count, and "below max" is a clean fact even while currentCharges is
-- secret -- combined with the usable flag this nails a 2-charge spell (Zenith) to 0/1/2.
-- When the clean count is unknowable (usable secret while recharging), fall back to the
-- spec prediction, clamped by the clean "below max" fact so it can't report full.
function Engine:EffectiveCharges(sid)
    local maxC, cleanCur, belowMax = nil, nil, nil
    if API.ChargeState then maxC, cleanCur, belowMax = API.ChargeState(sid) end
    if cleanCur ~= nil then return cleanCur end
    local pc = self:PredictedCharges(sid)
    if pc ~= nil then
        if belowMax and maxC then pc = math.min(pc, maxC - 1) end
        return pc
    end
    if maxC and belowMax == false then return maxC end
    local _, cur = API.Charges(sid)
    return cur
end

local function ChargeCount(sid)
    return Engine:EffectiveCharges(sid)
end

-- At max charges (not recharging)? true / false / nil (unknown). Primary signal: the game's
-- CLEAN recharge flag via API.ChargeState (belowMax = isActive) -- exact even when the count
-- is secret. Fallback: the predicted count vs max (spec.chargeTrack). In the look-ahead, a
-- charge spent earlier in this walk (S._simUsedCharges) means it's recharging.
local function ChargesFull(sid, S)
    if not sid then return nil end
    if S and S._simUsedCharges and (S._simUsedCharges[sid] or 0) > 0 then return false end
    local maxC, cur, belowMax
    if API.ChargeState then maxC, cur, belowMax = API.ChargeState(sid) end
    if belowMax ~= nil then return not belowMax end
    local n = Engine:EffectiveCharges(sid)
    if maxC and n ~= nil then return n >= maxC end
    return nil
end

-- Predicted aura stack count for specs that model a secret stack bar (Windwalker's
-- Tigereye Brew). nil for anything not modeled -> callers fall back to the live read.
function Engine:PredictedStacks(sid)
    local te = spec and spec.tigereye
    if te and sid == te.spell then
        return (self.P and self.P.tbStacks) or (te.oocStart or 0)
    end
    return nil
end

-- Stack count for conditions: predicted where the spec models it, else the live read.
local function StackCount(sid, S)
    -- Look-ahead: the max-health-tracked count advanced per queued pick (generator yields,
    -- minus the measured melee loss rate), so a queued Death's Caress counts for later slots.
    if S and S._simHS ~= nil and spec and spec.healthStacks and sid == spec.healthStacks.aura then
        return math.floor(S._simHS + 1e-6)
    end
    local p = Engine:PredictedStacks(sid)
    if p ~= nil then return p end
    if spec and spec.stackTrack and spec.stackTrack[sid] then
        if S and S._simStacks and S._simStacks[sid] ~= nil then return S._simStacks[sid] end
        return (Engine.P and Engine.P.stacks and Engine.P.stacks[sid]) or 0
    end
    local hs = Engine:HealthStacks(sid)          -- Bone Shield via Foul Bulwark (max health)
    if hs ~= nil then return hs end
    -- The modeled aura's live count is the unreliable "x1 assumed" read: don't fall back to it.
    if spec and spec.healthStacks and sid == spec.healthStacks.aura then return nil end
    return API.AuraStackCount(sid)
end

-- Effective recharge seconds for a charge-tracked spell's PREDICTION. For entries flagged
-- `hasted` (recharge scales with spell haste -- e.g. BM's Barbed Shot / Kill Command), the
-- game's own recharge read goes SECRET in combat, so we compute it from the unhasted base
-- and the live, readable haste: base / (1 + haste%). Non-hasted entries keep the prior
-- behavior (the OOC-learned real duration, else the base). `c` is the P.charges entry.
local function EffRecharge(cfg, c)
    local base = cfg and cfg.recharge or 0
    -- Talent reductions on the base (e.g. Zenith: Spiritual Focus -20s, Efficient Training
    -- -10s). A game-learned duration (c.dur) already includes them, so only the base is adjusted.
    if cfg and cfg.reduce and base > 0 then
        for tid, amt in pairs(cfg.reduce) do
            if API.IsTalentSelected(tid) then base = base - amt end
        end
    end
    if cfg and cfg.hasted and base > 0 then
        local h = (API.Haste and API.Haste()) or 0
        return base / (1 + h / 100)
    end
    -- c.dur starts as the raw config base (not learned); only a duration the game actually
    -- reported (differs from the config) overrides the talent-adjusted base.
    local learned = c and c.dur and cfg and c.dur ~= cfg.recharge and c.dur or nil
    return learned or base
end

-- Talent-adjusted Energy cost from a spec entry ({cost,...} probe or {base,...} spender).
local function EnergyCostOf(entry)
    if not entry then return nil end
    local cost = entry.base or entry.cost or 0
    if entry.reduce then
        for tid, amt in pairs(entry.reduce) do if API.IsKnown(tid) then cost = cost - amt end end
    end
    return cost
end

-- CHECKPOINT estimate of current Energy: the highest cost among energy-gated probe
-- abilities that are currently USABLE (clean flag) -- "usable" means Energy >= that
-- cost, so the max gives a safe floor. nil when the spec has no model / nothing clean.
function Engine:EnergyFloor()
    local m = spec and spec.energyModel
    if not (m and m.probes) then return nil end
    local floor
    for _, p in ipairs(m.probes) do
        if API.UsableClean(p.spell) == true then
            local cost = EnergyCostOf(p)
            if cost and (not floor or cost > floor) then floor = cost end
        end
    end
    return floor
end

-- Dead-reckon predicted Energy. The bar is secret in combat, so we integrate the fixed
-- regen (10/sec, +Ascension) against the readable max, re-anchor UP to the usable-flag
-- checkpoint floor, and -- whenever the real value IS readable (some clients out of
-- combat) -- sync to it exactly. Spends are subtracted on cast (UNIT_SPELLCAST_SUCCEEDED).
function Engine:UpdateEnergy(now)
    local m = spec and spec.energyModel
    if not (m and m.power) then return end
    local P = self.P
    local max = API.PowerMax(m.power) or 100
    P.energyMax = max
    local real = API.Power(m.power)                 -- clean number if readable, else nil
    if real ~= nil then
        P.energyEst, P.energyEstTime = math.min(max, real), now
        return
    end
    local rate = m.regenPerSec or 10
    if m.regenTalents then
        for tid, frac in pairs(m.regenTalents) do if API.IsKnown(tid) then rate = rate * (1 + frac) end end
    end
    if m.hasteScaled then rate = rate * (1 + (API.Haste() or 0) / 100) end
    rate = rate * (m.regenBias or 1)   -- lean the estimate high so we spend before capping
    local dt = now - (P.energyEstTime or now); if dt < 0 then dt = 0 end
    P.energyEstTime = now
    P.energyEst = math.min(max, (P.energyEst or max) + rate * dt)
    local floor = self:EnergyFloor()                -- usable => Energy >= that cost
    if floor and P.energyEst < floor then P.energyEst = floor end
end

-- Best absolute Energy estimate (the dead-reckoned prediction).
function Engine:EnergyEstimate()
    if not (spec and spec.energyModel) then return nil end
    return self.P and self.P.energyEst
end

-- Predicted Energy as a percent (0-100), or nil. The near-cap signal.
function Engine:EnergyPercent()
    local est = self:EnergyEstimate()
    local max = self.P and self.P.energyMax
    if est and max and max > 0 then return (est / max) * 100 end
    return nil
end

-- Predicted remaining COOLDOWN seconds, for "cooldown >= / <= N" conditions. Remaining
-- is secret in combat, so we seed a timer on cast (spec.cooldownTrack) and count down,
-- anchored to the clean off-cooldown flag: ready => 0. On cooldown but unseeded (cast
-- before we were watching) -> assume the full base, so "on a long cooldown" reads true.
-- nil only when the spell isn't cooldown-tracked and its readiness is unknown.
function Engine:CooldownRemaining(sid)
    if API.IsReady(sid) then return 0 end
    local e = self.P and self.P.cdExpire and self.P.cdExpire[sid]
    if e then
        local rem = e - GetTime()
        -- If our cast-seeded timer already ran out while IsReady is STILL false, the
        -- timer drifted early (stale) -- return nil rather than 0 so timeAwareQueue
        -- never falsely promotes a still-on-cooldown spell into slot 2.
        return rem > 0 and rem or nil
    end
    local key = idToKey[sid]
    local ct = spec and spec.cooldownTrack and key and spec.cooldownTrack[key]
    if ct then return ct.base or 0 end
    return nil
end

-- Remaining seconds on a buff, for "buff remaining <= / >= N" conditions. Prefers the
-- CLEAN expirationTime read (out of combat); in combat that's secret, so falls back to
-- the cast-seeded predicted timer (spec.auraDurations). nil = not up / unknown.
function Engine:AuraRemaining(sid)
    local r = API.AuraRemaining and API.AuraRemaining(sid)
    if r ~= nil then return r end
    local e = self.P and self.P.auraExpire and self.P.auraExpire[sid]
    if e then
        local rem = e - GetTime()
        if rem > 0 then return rem end
    end
    return nil
end

-- Was this aura just applied by our own cast (short assume window)? Covers the tick
-- or two before the Cooldown Viewer read catches up.
local function Assumed(sid, S)
    local a = Engine.P and Engine.P.assumeActive and Engine.P.assumeActive[sid]
    return a and a > (S.now or GetTime())
end

-- Player Energy percent for energy% conditions (the dead-reckoned prediction).
local function EnergyPct()
    return Engine:EnergyPercent()
end

-- "Near cap": predicted Energy >= the spec's nearCapAt threshold. true/false/nil.
local function EnergyNearCap()
    local m = spec and spec.energyModel
    local thr = m and m.nearCapAt
    local e = Engine:EnergyEstimate()
    if not (thr and e) then return nil end
    return e >= thr
end

-- Predicted stack count for an aura, advanced by our own casts (spec.stackTrack).
-- In the look-ahead sim S._simStacks holds the per-slot advanced copy; live eval
-- reads the real predicted table. nil/absent -> 0.
local function PredStacks(sid, S)
    if S and S._simStacks and S._simStacks[sid] ~= nil then return S._simStacks[sid] end
    return (Engine.P.stacks and Engine.P.stacks[sid]) or 0
end

local function EvalClause(cl, S, selfSid)
    if cl.clauses then return Cond.Eval(cl, S, selfSid) end   -- nested group -> recurse
    local t = cl.type
    -- Named preset -> evaluate its underlying clause (glow / predicted-stack read).
    local preset = resolvePreset(t)
    if preset then
        if preset.clause then return EvalClause(preset.clause, S, selfSid) end
        return true
    end
    -- Debuff variants share the tracked-aura read with their buff counterparts.
    if t == "debuffActive" then t = "buffActive"
    elseif t == "debuffMissing" then t = "buffMissing" end
    local sid = cl.spell or selfSid
    if t == "buffActive" then
        if S._sim and S._sim[sid] ~= nil then return S._sim[sid] end
        -- Delayed predicted aura windows (e.g. Arcane Soul starting when Arcane Phoenix
        -- expires 15s after Arcane Surge and ending 4s later): active in look-ahead
        -- slots (S._simT > 0) so the queue transitions into/out of the window on time.
        local win = Engine:WindowState(sid, S)
        if win ~= nil then return win end
        if Assumed(sid, S) then return true end
        -- Untracked (no Cooldown Viewer frame) -> we can't confirm the buff, so FAIL
        -- rather than ignore-pass: a proc/buff line you're not specced into (or haven't
        -- tracked) shouldn't silently pass. Tracked auras read a clean bool.
        if not API.IsTracked(sid) then return false end
        local a = API.IsAuraActive(sid); return a == true or a == nil
    elseif t == "buffMissing" then
        if S._sim and S._sim[sid] ~= nil then return not S._sim[sid] end
        if Assumed(sid, S) then return false end             -- just applied -> not missing
        -- Untracked/unreadable -> assume the buff is NOT up, so it IS missing (pass).
        -- Symmetric with "Has buff" (which fails when untracked): a buff you can't have
        -- (no 4pc / talent) reads as missing, which is correct.
        if not API.IsTracked(sid) then return true end
        local a = API.IsAuraActive(sid); return a == false or a == nil
    elseif t == "buffMissingConfirmed" then
        if S._sim and S._sim[sid] ~= nil then return not S._sim[sid] end
        if Assumed(sid, S) then return false end
        -- Only a CLEAN "absent" fires; unreadable (nil) never does. Deliberately NOT gated on
        -- the Cooldown Manager frame existing: bars set to hide while inactive release their
        -- frame exactly when the buff is gone, and IsAuraActive then answers from the game's
        -- own aura lookup. Requiring the frame blinded Marrowrend to a missing Bone Shield.
        return API.IsAuraActive(sid) == false
    elseif t == "hsLostMin" or t == "hsLostMax" then
        local aura = spec and spec.healthStacks and spec.healthStacks.aura
        local n = aura and Engine:HealthStacksLost(aura)
        if n == nil then return false end
        if t == "hsLostMin" then return n >= (cl.v or 0) end
        return n <= (cl.v or 0)
    elseif t == "healthPulse" then
        if S._slot and S._slot > 1 then return false end   -- a live read: describes NOW
        return API.HealthPulse() == true
    elseif t == "lowHealth" then
        if S._slot and S._slot > 1 then return false end   -- a live read: describes NOW
        return Engine:LowHealthRecent(cl.v or 3)
    elseif t == "assistSuggests" then
        if S._slot and S._slot > 1 then return false end   -- a live read: says nothing about later slots
        return API.AssistSuggests(sid) == true
    elseif t == "runesMin" then return S.runes ~= nil and S.runes >= (cl.v or 0)
    elseif t == "runesMax" then return S.runes ~= nil and S.runes <= (cl.v or 0)
    elseif t == "cdReady" then return API.IsReady(sid) and true or false
    elseif t == "cdNotReady" then return not API.IsReady(sid)
    elseif t == "talentYes" then return API.IsTalentSelected(cl.spell)
    elseif t == "talentNo" then return not API.IsTalentSelected(cl.spell)
    elseif t == "lastCast" then return LastCastMatch(cl.spell or selfSid, S)
    elseif t == "lastCastNot" then return not LastCastMatch(cl.spell or selfSid, S)
    -- "Is refreshable": the aura is MISSING, or it is up and inside its pandemic window --
    -- the one question a DoT-maintenance row actually asks. Missing follows "Missing buff"
    -- exactly (simulated / just-cast / untracked handling included), so a look-ahead that
    -- has already queued the refresh, or a cast that has not shown on the Cooldown Viewer
    -- yet, does not ask for it twice. The pandemic half only counts when Blizzard confirms it.
    elseif t == "refreshable" then
        if S._sim and S._sim[sid] ~= nil then return not S._sim[sid] end
        if Assumed(sid, S) then return false end
        if not API.IsTracked(sid) then return true end
        local a = API.IsAuraActive(sid)
        if a == false or a == nil then return true end
        if API.InPandemic(sid) == true then return true end
        -- Time-aware look-ahead (queued slots only): if the spec models this aura's
        -- duration via auraDurations, check whether it will hit its 30% pandemic window
        -- by sim.t seconds from now so expiring DoTs show up in the queue ahead of time.
        if S._slot and S._slot > 1 and S._simT and S._simT > 0 and spec and spec.timeAwareQueue then
            local rem = Engine:AuraRemaining(sid)
            local dur = Engine.P and Engine.P.auraDur and Engine.P.auraDur[sid]
            if rem ~= nil and dur and dur > 0 and (rem - S._simT) <= (dur * 0.3) then
                return true
            end
        end
        return false
    -- Buff stack thresholds (secret-safe via the Cooldown Viewer). Unreadable/untracked
    -- reads as 0 stacks -> below any min, within any max.
    elseif (t == "stacksMin" or t == "stacksMax" or t == "stacksEq")
        and spec and spec.healthStacks and sid == spec.healthStacks.aura
        and StackCount(sid, S) == nil then
        return false   -- max-health count not anchored yet: fail closed (never a fake 0 / "x1")
    elseif t == "stacksMin" then return (StackCount(sid, S) or 0) >= (cl.v or 1)
    elseif t == "stacksMax" then return (StackCount(sid, S) or 0) <= (cl.v or 1)
    elseif t == "stacksEq"  then return (StackCount(sid, S) or 0) == (cl.v or 1)
    -- Proc glow: clean boolean when readable; nil (API missing) -> treat as not glowing.
    -- In look-ahead (slot 2+), if that glowing spell was already picked earlier in the
    -- queue (e.g. max-Salvo Arcane Barrage in slot 1), don't echo the live glow again.
    elseif t == "glowing" then
        if S and S._slot and S._slot > 1 and S._simPickedSids and S._simPickedSids[sid] then
            return false
        end
        return API.SpellGlowing(sid) == true
    elseif t == "notGlowing" then return API.SpellGlowing(sid) == false
    -- Count drawn on the spell's Cooldown Manager icon (Sudden Death stacks on Execute).
    -- Exact when its text reads clean; unreadable (nil) fails CLOSED both ways.
    elseif t == "iconCountMin" or t == "iconCountMax" then
        local n = API.IconCount and API.IconCount(sid)
        if n == nil then return false end
        if t == "iconCountMin" then return n >= (cl.v or 1) end
        return n <= (cl.v or 1)
    -- Predicted stacks (our own cast counter). Always defined (0 when none).
    elseif t == "predStackMin" then return PredStacks(sid, S) >= (cl.v or 1)
    elseif t == "predStackMax" then return PredStacks(sid, S) <= (cl.v or 1)
    -- Opportunity charges: PRIO's tracked count (spec.oppInfer.aura), value-adjustable.
    elseif t == "oppStacksMin" then return PredStacks(spec and spec.oppInfer and spec.oppInfer.aura, S) >= (cl.v or 0)
    elseif t == "oppStacksMax" then return PredStacks(spec and spec.oppInfer and spec.oppInfer.aura, S) <= (cl.v or 0)
    elseif t == "oppStacksEq"  then return PredStacks(spec and spec.oppInfer and spec.oppInfer.aura, S) == (cl.v or 0)
    -- Supercharged combo points (Supercharger talent): PRIO's predicted 0-2 count (S.superCharge).
    elseif t == "superChargeMin" then return (S.superCharge or 0) >= (cl.v or 0)
    elseif t == "superChargeMax" then return (S.superCharge or 0) <= (cl.v or 0)
    elseif t == "superChargeEq"  then return (S.superCharge or 0) == (cl.v or 0)
    -- Devourer souls. Ground = PREDICTED (spawns - readable collected). "Ground souls >= N"
    -- fails CLOSED (withhold when unknown): the user would rather NOT cast a soul-gated
    -- spender below the threshold than fire it on an unreadable count. (The "<= N" and the
    -- readable "Collected souls" checks keep the usual fail-OPEN so they never blank.)
    elseif t == "soulsGroundMin" then return S.groundSouls ~= nil and S.groundSouls >= (cl.v or 0)
    elseif t == "soulsGroundMax" then return S.groundSouls == nil or S.groundSouls <= (cl.v or 0)
    -- Collected reads clean; Min still fails CLOSED (withhold when unreadable) to honor
    -- "never cast a soul-gated spender below its threshold".
    elseif t == "soulsHeldMin"   then return S.collectedSouls ~= nil and S.collectedSouls >= (cl.v or 0)
    elseif t == "soulsHeldMax"   then return S.collectedSouls == nil or S.collectedSouls <= (cl.v or 0)
    -- Stealthed: clean boolean (Stealth / Vanish / Shadow Dance), readable in combat.
    elseif t == "stealthed"    then return API.Stealthed() == true
    elseif t == "notStealthed" then return API.Stealthed() == false
    -- Hunter pet state (clean, readable in combat).
    elseif t == "petMissing" then return API.PetExists and (not API.PetExists())
    elseif t == "petDead"    then return API.PetExists and API.PetExists() and (API.PetAlive and not API.PetAlive())
    elseif t == "petActive"  then return (API.PetAlive and API.PetAlive()) == true
    -- Target unit-aura (e.g. your Hunter's Mark debuff): per-target, handles swaps.
    -- Fail-CLOSED on "missing": only true when the target is confirmed to LACK it
    -- (target exists, aura absent). No target / secret read -> nil -> not missing, so
    -- an untargeted or unreadable state never nags to re-apply.
    elseif t == "tgtAura"        then return (API.TargetHasAura and API.TargetHasAura(sid)) == true
    elseif t == "tgtAuraMissing" then return (API.TargetHasAura and API.TargetHasAura(sid)) == false
    -- Latched execute-range flag (secret-safe: usable-without-proc, debounced).
    elseif t == "inExecuteRange" then
        if S and S.execRange ~= nil then return S.execRange end
        return Engine:InExecuteRange()
    elseif t == "notExecuteRange" then
        if S and S.execRange ~= nil then return not S.execRange end
        return not Engine:InExecuteRange()
    elseif t == "chargesMin" then return (ChargeCount(sid) or 0) >= (cl.v or 1)
    elseif t == "chargesMax" then return (ChargeCount(sid) or 0) <= (cl.v or 1)
    elseif t == "chargesEq"  then return (ChargeCount(sid) or 0) == (cl.v or 1)
    elseif t == "chargesFull" or t == "chargesRecharging" then
        local full = ChargesFull(sid, S)
        if full == nil then return false end                 -- unknown: neither fires
        if t == "chargesFull" then return full end
        return not full
    -- Buff time-left (Zenith ending): predicted from the cast, since remaining is secret
    -- in combat. nil (buff not up / unknown) -> the threshold is not met.
    elseif t == "auraRemainMin" then local r = Engine:AuraRemaining(sid); return r ~= nil and r >= (cl.v or 0)
    elseif t == "auraRemainMax" then local r = Engine:AuraRemaining(sid); return r ~= nil and r <= (cl.v or 0)
    -- Predicted cooldown remaining (Xuen). nil -> unknown -> threshold not met.
    elseif t == "cdRemainMin" then local r = Engine:CooldownRemaining(sid); return r ~= nil and r >= (cl.v or 0)
    elseif t == "cdRemainMax" then local r = Engine:CooldownRemaining(sid); return r ~= nil and r <= (cl.v or 0)
    -- Predicted time to the next charge (charge spells). nil (at max / untracked) -> not met.
    elseif t == "chargeTimeMin" then local r = Engine:ChargeTimeRemaining(sid); return r ~= nil and r >= (cl.v or 0)
    elseif t == "chargeTimeMax" then local r = Engine:ChargeTimeRemaining(sid); return r ~= nil and r <= (cl.v or 0)
    -- Resource threshold on the spec's own power (Chi/Holy Power/... read clean;
    -- secret bars use the predicted value). S.maelstrom is the spec resource amount.
    elseif t == "resourceMin" then return (S.maelstrom or 0) >= (cl.v or 0)
    elseif t == "resourceMax" then return (S.maelstrom or 0) <= (cl.v or 0)
    elseif t == "resourceEq"  then return (S.maelstrom or 0) == (cl.v or 0)
    elseif t == "resourceReadMin" then return S.maelstromReadable == true and (S.maelstrom or 0) >= (cl.v or 0)
    elseif t == "resourceLineMin" then return Engine:ResourceAboveLine(cl.v or 0, S) == true
    elseif t == "resourceLineMax" then return Engine:ResourceAboveLine(cl.v or 0, S) == false
    -- Energy percent (secret-safe via UnitPowerPercent). Unknown -> threshold not met.
    elseif t == "energyNearCap" then return EnergyNearCap() == true
    elseif t == "energyNotNearCap" then return EnergyNearCap() == false
    elseif t == "energyPctMin" then local p = EnergyPct(); return p ~= nil and p >= (cl.v or 0)
    elseif t == "energyPctMax" then local p = EnergyPct(); return p ~= nil and p <= (cl.v or 0)
    elseif t == "usable" then return API.IsUsable(sid) and true or false
    elseif t == "notUsable" then return not API.IsUsable(sid)
    -- Fail CLOSED on both: nil (secret/unknown) must not fire the clause.
    elseif t == "noPower" then return API.InsufficientPower(sid) == true
    elseif t == "hasPower" then return API.InsufficientPower(sid) == false
    -- The game has re-skinned this button into another spell right now (Subtlety's
    -- Eviscerate -> Coup de Grace after 4 Unseen Blade strikes). Spell ids are not
    -- secret, but everything runs under pcall so an odd value fails CLOSED. cl.v pins
    -- the expected override id; without it any override counts.
    elseif t == "overrideActive" then
        if not (C_Spell and C_Spell.GetOverrideSpell and sid) then return false end
        local ok, hit = pcall(function()
            local o = C_Spell.GetOverrideSpell(sid)
            if not o or o == sid then return false end
            return cl.v == nil or o == cl.v
        end)
        return ok and hit == true
    -- MotE is predicted, not readable. Gate on the talent so these are correct on
    -- builds that don't take it (no talent -> never "up", always "down").
    elseif t == "moteUp" then return Engine.hasMote and S.mote and true or false
    elseif t == "moteDown" then return (not Engine.hasMote) or (not S.mote)
    elseif t == "mote" then return (S.mote and true or false) == (cl.v ~= false)   -- legacy compat
    elseif t == "skStacks" then return (S.skStacks or 0) >= (cl.v or 1)
    elseif t == "enemiesMin" then return (S.enemies or 1) >= (cl.v or 1)
    elseif t == "enemiesMax" then return (S.enemies or 1) <= (cl.v or 1)
    elseif t == "enemiesEq"  then return (S.enemies or 1) == (cl.v or 1)
    elseif t == "groupSizeMin" then return (API.GroupSize and API.GroupSize() or 1) >= (cl.v or 1)
    elseif t == "groupSizeMax" then return (API.GroupSize and API.GroupSize() or 1) <= (cl.v or 1)
    -- Inferred predicted flags (e.g. Outlaw's rtbStage2 from combo-point observation).
    -- false = proven low; true = proven high; nil = unknown (both read as "not that").
    elseif t == "predFalse" then return (S.predFlags and S.predFlags[cl.key]) == false
    elseif t == "predTrue"  then return (S.predFlags and S.predFlags[cl.key]) == true
    end
    return true
end
Cond.EvalClause = EvalClause

function Cond.Eval(cond, S, selfSid)
    if not cond then return true end
    local clauses = cond.clauses
    if not clauses then return EvalClause(cond, S, selfSid) end
    if #clauses == 0 then return true end
    if cond.op == "or" then
        for _, cl in ipairs(clauses) do if Cond.Eval(cl, S, selfSid) then return true end end
        return false
    end
    for _, cl in ipairs(clauses) do if not Cond.Eval(cl, S, selfSid) then return false end end
    return true
end

-- Live diagnostic for the editor: "pass" / "fail" / "open" (passes ONLY because
-- the value was unreadable -> the clause is effectively ignored right now).
function Cond.ClauseStatus(cl, S, selfSid)
    local t = cl.type
    local preset = resolvePreset(t)
    if preset and preset.clause then return Cond.ClauseStatus(preset.clause, S, selfSid) end
    if t == "debuffActive" then t = "buffActive"
    elseif t == "debuffMissing" then t = "buffMissing" end
    local sid = cl.spell or selfSid
    if t == "buffActive" then
        if not API.IsTracked(sid) then return "fail" end     -- untracked -> fail, not ignored
        local a = API.IsAuraActive(sid); if a == nil then return "open" end
        return a and "pass" or "fail"
    elseif t == "buffMissing" then
        if not API.IsTracked(sid) then return "pass" end     -- untracked -> assume missing
        local a = API.IsAuraActive(sid); if a == nil then return "open" end
        return (a == false) and "pass" or "fail"
    elseif t == "refreshable" then
        if not API.IsTracked(sid) then return "pass" end     -- untracked -> assume missing
        local a = API.IsAuraActive(sid); if a == nil then return "open" end
        if a == false then return "pass" end                 -- missing counts as refreshable
        local ip = API.InPandemic(sid); if ip == nil then return "open" end
        return ip and "pass" or "fail"
    elseif t == "stacksMin" or t == "stacksMax" then
        local s = StackCount(sid); if s == nil then return "open" end
        local ok; if t == "stacksMin" then ok = s >= (cl.v or 1) else ok = s <= (cl.v or 1) end
        return ok and "pass" or "fail"
    elseif t == "iconCountMin" or t == "iconCountMax" then
        local n = API.IconCount and API.IconCount(sid); if n == nil then return "open" end
        local ok; if t == "iconCountMin" then ok = n >= (cl.v or 1) else ok = n <= (cl.v or 1) end
        return ok and "pass" or "fail"
    elseif t == "glowing" or t == "notGlowing" then
        local g = API.SpellGlowing(sid); if g == nil then return "open" end
        local ok; if t == "glowing" then ok = g else ok = not g end
        return ok and "pass" or "fail"
    elseif t == "predStackMin" or t == "predStackMax" then
        local s = PredStacks(sid, S)
        local ok; if t == "predStackMin" then ok = s >= (cl.v or 1) else ok = s <= (cl.v or 1) end
        return ok and "pass" or "fail"
    elseif t == "oppStacksMin" or t == "oppStacksMax" then
        local s = PredStacks(spec and spec.oppInfer and spec.oppInfer.aura, S)
        local ok; if t == "oppStacksMin" then ok = s >= (cl.v or 0) else ok = s <= (cl.v or 0) end
        return ok and "pass" or "fail"
    elseif t == "chargesMin" or t == "chargesMax" then
        local c = ChargeCount(sid); if c == nil then return "open" end
        local ok; if t == "chargesMin" then ok = c >= (cl.v or 1) else ok = c <= (cl.v or 1) end
        return ok and "pass" or "fail"
    elseif t == "auraRemainMin" or t == "auraRemainMax" then
        local r = Engine:AuraRemaining(sid); if r == nil then return "fail" end
        local ok; if t == "auraRemainMin" then ok = r >= (cl.v or 0) else ok = r <= (cl.v or 0) end
        return ok and "pass" or "fail"
    elseif t == "cdRemainMin" or t == "cdRemainMax" then
        local r = Engine:CooldownRemaining(sid); if r == nil then return "open" end
        local ok; if t == "cdRemainMin" then ok = r >= (cl.v or 0) else ok = r <= (cl.v or 0) end
        return ok and "pass" or "fail"
    elseif t == "chargeTimeMin" or t == "chargeTimeMax" then
        local r = Engine:ChargeTimeRemaining(sid); if r == nil then return "fail" end
        local ok; if t == "chargeTimeMin" then ok = r >= (cl.v or 0) else ok = r <= (cl.v or 0) end
        return ok and "pass" or "fail"
    elseif t == "resourceMin" or t == "resourceMax" then
        local v = S and S.maelstrom; if v == nil then return "open" end
        local ok; if t == "resourceMin" then ok = v >= (cl.v or 0) else ok = v <= (cl.v or 0) end
        return ok and "pass" or "fail"
    elseif t == "energyNearCap" or t == "energyNotNearCap" then
        local n = EnergyNearCap(); if n == nil then return "open" end
        local ok; if t == "energyNearCap" then ok = n else ok = not n end
        return ok and "pass" or "fail"
    elseif t == "energyPctMin" or t == "energyPctMax" then
        local p = EnergyPct(); if p == nil then return "open" end
        local ok; if t == "energyPctMin" then ok = p >= (cl.v or 0) else ok = p <= (cl.v or 0) end
        return ok and "pass" or "fail"
    elseif t == "usable" or t == "notUsable" then
        local u = API.IsUsable(sid); if u == nil then return "open" end
        local ok; if t == "usable" then ok = u else ok = not u end
        return ok and "pass" or "fail"
    elseif t == "resourceLineMin" then
        local v = Engine:ResourceAboveLine(cl.v or 0, S); if v == nil then return "open" end
        return v and "pass" or "fail"
    elseif t == "resourceLineMax" then
        local v = Engine:ResourceAboveLine(cl.v or 0, S); if v == nil then return "open" end
        return (not v) and "pass" or "fail"
    elseif t == "healthPulse" then
        local h = API.HealthPulse(); if h == nil then return "open" end
        return h and "pass" or "fail"
    elseif t == "lowHealth" then
        if API.LowHealthWarning() == nil then return "open" end
        return Engine:LowHealthRecent(cl.v or 3) and "pass" or "fail"
    elseif t == "assistSuggests" then
        local a = API.AssistSuggests(sid); if a == nil then return "open" end
        return a and "pass" or "fail"
    elseif t == "noPower" or t == "hasPower" then
        -- Unreadable flag shows as "open" in the debug window, but EvalClause still
        -- fails these closed -- the row reads "can't tell", not "firing".
        local ip = API.InsufficientPower(sid); if ip == nil then return "open" end
        local ok; if t == "noPower" then ok = ip else ok = not ip end
        return ok and "pass" or "fail"
    end
    return EvalClause(cl, S, selfSid) and "pass" or "fail"
end

-- Whole-row status for the priority list dots: "pass" / "fail" / "open". A single
-- clause reports its own open state; groups collapse to pass/fail on the result.
function Cond.RowStatus(cond, S, selfSid)
    if not cond then return "pass" end                      -- no condition = always
    if not cond.clauses then return Cond.ClauseStatus(cond, S, selfSid) end
    if #cond.clauses == 0 then return "pass" end
    return Cond.Eval(cond, S, selfSid) and "pass" or "fail"
end

--------------------------------------------------------------------------------
-- Spec (re)binding
--------------------------------------------------------------------------------
function Engine:OnSpecChanged()
    local id = API.GetSpecID()
    spec = id and PRIO.specs and PRIO.specs[id] or nil
    wipe(idToKey)
    self.P = { fsExpire = 0, mote = false, skStacks = 0, maelstrom = 0, charges = {}, assumeActive = {}, auraExpire = {}, cdExpire = {}, stacks = {}, energyEst = nil, energyEstTime = nil, predFlags = {} }
    self:ResetExecuteRange()
    if not spec then return end
    if spec.chargeTrack then
        for key, cfg in pairs(spec.chargeTrack) do
            local sid = spec.spells[key]
            local maxC = sid and API.ChargeFull and API.ChargeFull(sid) or nil
            self.P.charges[key] = { cur = maxC or cfg.max, rechargeEnd = 0, dur = cfg.recharge }
        end
    end
    API.RefreshTracked()
    self:RefreshTalentFlags()

    for key, spellID in pairs(spec.spells) do
        idToKey[spellID] = key
        -- Map base/override IDs to the same key so cast events resolve.
        if C_Spell and C_Spell.GetOverrideSpell then
            local ok, ovr = pcall(C_Spell.GetOverrideSpell, spellID)
            if ok and ovr and ovr ~= spellID then idToKey[ovr] = key end
        end
        if C_Spell and C_Spell.GetBaseSpell then
            local ok, base = pcall(C_Spell.GetBaseSpell, spellID)
            if ok and base and base ~= spellID then idToKey[base] = key end
        end
    end
    -- Explicit cast-ID aliases: some spells SUCCEED under a different id than the one we
    -- list, and the game does not report it as an override (Arms Execute is cast as 281000,
    -- listed as 163201). Without this the cast never resolves to its key, so cast-driven
    -- predictions (stack counters, last cast, charges) silently never advance.
    if spec.castAliases then
        for aliasID, key in pairs(spec.castAliases) do
            if spec.spells[key] then idToKey[aliasID] = key end
        end
    end

    self:MigrateCustom()
end

-- Cache talent-derived flags used by conditions (e.g. Master of the Elements).
-- Prefer a stable spell-ID match (spec.moteTalentID); fall back to the name lookup,
-- which is brittle to localization / node naming.
function Engine:RefreshTalentFlags()
    local byID   = spec and spec.moteTalentID and API.IsTalentSelected(spec.moteTalentID)
    local byName = spec and spec.moteTalent   and API.IsTalentSelectedByName(spec.moteTalent)
    self.hasMote = (byID or byName) and true or false
end
PRIO:On("TRAIT_CONFIG_UPDATED", function() Engine:RefreshTalentFlags() end)
PRIO:On("PLAYER_TALENT_UPDATE", function() Engine:RefreshTalentFlags() end)

--------------------------------------------------------------------------------
-- Hardcoded opener
--------------------------------------------------------------------------------
-- Per-mode opener sequences (ST / AoE). Custom copy in db.customOpeners[specKey][mode]
-- wins; else the spec default (spec.openerAoe for aoe, spec.opener otherwise). A legacy
-- flat array in customOpeners[specKey] is treated as the ST opener.
-- Active hero variant for openers (mirrors the priority hero-split). nil unless the
-- spec ships hero openers (spec.openerByVariant) and its activeHero resolves.
local function OpenerVariant()
    if spec and spec.openerByVariant and spec.activeHero then
        local ok, key = pcall(spec.activeHero)
        if ok and key and spec.openerByVariant[key] then return key end
    end
    return nil
end
local function CustomOpener(key, mode, variant)
    local co = PRIO.db.customOpeners and PRIO.db.customOpeners[key]
    if not co then return nil end
    if variant and co.variants and co.variants[variant] and co.variants[variant][mode] then
        return co.variants[variant][mode]
    end
    if co[1] ~= nil then return (mode == "st") and co or nil end     -- legacy flat = ST
    return co[mode]   -- shared (non-hero) custom applies as a fallback for both heroes
end
local function DefaultOpener(mode, variant)
    if variant and spec.openerByVariant and spec.openerByVariant[variant] then
        local ov = spec.openerByVariant[variant]
        return ov[mode] or ov.st
    end
    if mode == "aoe" and spec.openerAoe then return spec.openerAoe end
    return spec.opener
end
function Engine:ActiveOpener(mode, variant)
    if not spec then return nil end
    mode = mode or self.openerMode or "st"
    if variant == nil then variant = OpenerVariant() end
    return CustomOpener(spec.key, mode, variant) or DefaultOpener(mode, variant)
end

-- Signature cooldowns whose readiness gates the opener, hero-aware.
function Engine:OpenerReady()
    if spec and spec.openerReadyByVariant then
        local v = OpenerVariant()
        if v and spec.openerReadyByVariant[v] then return spec.openerReadyByVariant[v] end
    end
    return (spec and spec.openerReady) or {}
end

-- Begin the opener at combat start. Picks the ST/AoE opener from the pull's enemy
-- count, and only plays it when a signature cooldown is ready (ANY by default, or ALL
-- when "require all" is set). Skips leading steps already pre-cast.
function Engine:StartOpener()
    self.openerActive = false
    if not (PRIO.db.useOpener and spec) then return end
    local enemies = API.EnemyCount()
    self.openerMode = (enemies >= self:AoeThreshold(spec)) and "aoe" or "st"
    local op = self:ActiveOpener()
    if not (op and #op > 0) then return end
    -- Fresh-pull gate on the spec's signature cooldowns (hero-aware).
    local ready = self:OpenerReady()
    local requireAll = PRIO.db.openerRequireAll and PRIO.db.openerRequireAll[spec.key]
    local ok
    if requireAll then
        ok = true
        for _, key in ipairs(ready) do
            local sid = spec.spells[key]
            if sid and API.IsKnown(sid) and not API.IsReady(sid) then ok = false; break end
        end
    else
        ok = false
        for _, key in ipairs(ready) do
            local sid = spec.spells[key]
            if sid and API.IsReady(sid) then ok = true; break end
        end
    end
    if not ok then return end
    local idx = 1
    while idx <= #op do
        local sid = spec.spells[op[idx]]
        if sid and API.IsKnown(sid) and API.IsReady(sid) then break end
        idx = idx + 1
    end
    if idx > #op then return end
    self.openerActive = true
    self.openerIndex  = idx
    self.openerStart  = GetTime()
end

-- Skip opener steps that aren't castable right now (already used / on cooldown),
-- so a long-CD step like Ascendance isn't shown when it's down.
function Engine:SkipOpenerSteps()
    local op = self:ActiveOpener() or {}
    while self.openerActive and self.openerIndex <= #op do
        local sid = spec.spells[op[self.openerIndex]]
        if sid and API.IsKnown(sid) and not API.IsReady(sid) then
            self.openerIndex = self.openerIndex + 1
        else
            break
        end
    end
    if self.openerActive and self.openerIndex > #op then self.openerActive = false end
end

-- Advance/abort the opener as the player casts.
function Engine:AdvanceOpener(key)
    if not self.openerActive then return end
    self:SkipOpenerSteps()
    if not self.openerActive then return end
    local op = self:ActiveOpener() or {}
    if key == op[self.openerIndex] then
        self.openerIndex = self.openerIndex + 1
        if self.openerIndex > #op then self.openerActive = false end
    elseif key then
        self.openerActive = false            -- deviated -> hand off to the priority
    end
end

PRIO:On("PLAYER_REGEN_DISABLED", function() Engine:StartOpener() end)

-- Pre-combat checks: out of combat, recommend the first missing item (weapon
-- imbue, group buff, shield).
function Engine:PrecombatResult(mode)
    if not (spec and spec.precombat and PRIO.db.showPrecombat) then return nil end
    for _, item in ipairs(spec.precombat) do
        local sid = spec.spells[item.spell]
        if sid and API.IsKnown(sid) then
            local missing = false
            if item.imbue then missing = not API.HasMainHandEnchant()
            elseif item.aura then missing = not API.HasAura(item.aura) end
            if missing then
                local e = Entry(sid)
                return {
                    specLabel = spec.label or "", modeLabel = "Pre-combat",
                    title = (spec.label or "") .. "  ·  Pre-combat",
                    primary = e, queue = {},
                    debug = { mode = "precombat", enemies = 0, primary = e.name },
                }
            end
        end
    end
    return nil
end

-- Repair saved custom lists whose stored spell IDs went stale (e.g. an entry
-- frozen at an old Earthquake/Flame Shock ID). If an entry's ID isn't known but
-- a spec spell with the SAME NAME is, remap it to the current ID.
function Engine:MigrateCustom()
    local cp = PRIO.db and PRIO.db.customPriorities
    if not (cp and spec and cp[spec.key]) then return end
    for _, list in pairs(cp[spec.key]) do
        for _, e in ipairs(list) do
            local sid = e.spell
            if type(sid) == "number" and not API.IsKnown(sid) then
                local name = API.SpellName(sid)
                for _, curID in pairs(spec.spells) do
                    if curID ~= sid and API.IsKnown(curID) and API.SpellName(curID) == name then
                        e.spell = curID
                        break
                    end
                end
            end
        end
    end
end

--------------------------------------------------------------------------------
-- Prediction: advance P on the player's own casts
--------------------------------------------------------------------------------

-- Opportunity charge amounts, talent-scaled: gain per proc, spend per Pistol Shot, cap.
-- Fan the Hammer -> +3 / -3 / cap 6 (so the count is 0/3/6); without it, a single charge.
local function OppAmounts(oi)
    local fth = oi.talent and API.IsTalentSelected(oi.talent)
    if fth then return (oi.gain or 3), (oi.spend or 3), (oi.cap or 6) end
    return (oi.gainBase or 1), (oi.spendBase or 1), (oi.capBase or 1)
end

PRIO:On("UNIT_SPELLCAST_SUCCEEDED", function(unit, _, spellID)
    if unit ~= "player" or not spec then return end
    spellID = API.SafeNum(spellID)
    if not spellID then return end
    local key = idToKey[spellID]
    if not key then return end
    Engine.P.lastCast     = spellID          -- for "previous cast" conditions
    Engine.P.lastCastKey  = key
    Engine.P.lastCastTime = GetTime()
    -- Lockout (spec.lockout): a cast after which NOTHING is pressable for a while but the
    -- game reports no cast/channel (Slayer's Bladestorm). Arm the window; Evaluate treats
    -- it like a channel and predicts past it.
    local lo = spec.lockout
    if lo and key == lo.key then
        Engine.P.lockoutStart = GetTime()
        Engine.P.lockoutUntil = GetTime() + (lo.dur or 4)
    end
    -- STAGE READ (Outlaw Roll the Bones): the "builder" (Sinister Strike) awards 1 CP per
    -- strike PLUS the RtB stage bonus, and the stage bonus arrives INSTANTLY while a
    -- double-strike lands ~200-330ms later. So the FIRST combo-point bump after the cast
    -- is (first strike + stage bonus): +1 => stage 1, +2 => stage 2+. We record the cast
    -- time + CP; the UNIT_POWER_UPDATE handler reads the instant bump. A "reset" cast
    -- (re-rolling) clears the flag until the next builder reads the new stage.
    local si = spec.stageInfer
    if si then
        if key == si.builder then
            Engine.P.ssT0     = GetTime()
            Engine.P.ssCP0    = spec.resource and API.Power(spec.resource) or nil
            Engine.P.ssBumps  = 0                -- 1st bump = stage, 2nd = double-strike proc
            Engine.P.ssLastCP = Engine.P.ssCP0
        elseif key == si.reset then
            Engine.P.predFlags = Engine.P.predFlags or {}
            Engine.P.predFlags[si.flag] = nil            -- fresh roll: stage unknown until next builder
            Engine.P.ssT0 = nil
        end
    end
    -- Opportunity spender (Pistol Shot) consumes charges on cast; the glow anchor in
    -- BuildState corrects to 0 next tick if that emptied it.
    local oiSpend = spec.oppInfer
    if oiSpend and key == oiSpend.spendKey then
        local _, spend = OppAmounts(oiSpend)
        Engine.P.oppStacks = math.max(0, (Engine.P.oppStacks or 0) - spend)
    end
    -- Spend a predicted charge and start its recharge.
    local cc = spec.chargeTrack and spec.chargeTrack[key] and Engine.P.charges[key]
    if cc then
        cc.cur = math.max(0, cc.cur - 1)
        if cc.rechargeEnd == 0 then cc.rechargeEnd = GetTime() + EffRecharge(spec.chargeTrack[key], cc) end
    end
    Engine:HealthStacksOnCast(key)   -- Bone Shield gains (max-health count)
    -- Advance predicted buff stacks (Executioner's Precision: +1 per Execute, reset on
    -- Mortal Strike) from our own cast.
    if spec.stackTrack then
        Engine.P.stacks = Engine.P.stacks or {}
        if Engine:AdvanceStacks(Engine.P.stacks, key) then
            Engine.P.stackTouched = Engine.P.stackTouched or {}
            for counterID in pairs(spec.stackTrack) do Engine.P.stackTouched[counterID] = GetTime() end
        end
    end
    local sc = SuperchargeAfter(Engine.P.superCharge, key)
    if sc then Engine.P.superCharge = sc end
    if spec.OnCast then
        pcall(spec.OnCast, Engine.P, key, GetTime())
    end
    -- Spend Energy from the predicted pool the instant we cast a spender (before the
    -- next tick's regen integration), so the estimate drops immediately.
    local em = spec.energyModel and spec.energyModel.costs and spec.energyModel.costs[key]
    if em and Engine.P.energyEst then
        Engine.P.energyEst = math.max(0, Engine.P.energyEst - (EnergyCostOf(em) or 0))
    end
    -- Seed a predicted buff-duration timer (Zenith): fixed window, secret in combat, so
    -- we time it from the cast. Duration = base + any talented extensions that are known.
    local ad = spec.auraDurations and spec.auraDurations[key]
    if ad then
        local grants = ad.spell and { ad } or ad   -- single entry or a list of grants
        Engine.P.auraExpire = Engine.P.auraExpire or {}
        for _, g in ipairs(grants) do
            if not g.requires or API.IsKnown(g.requires) or API.IsTalentSelected(g.requires) then
                local dur = g.base or 0
                if g.extend then
                    for tid, sec in pairs(g.extend) do
                        if API.IsKnown(tid) or API.IsTalentSelected(tid) then dur = dur + sec end
                    end
                end
                local asid = g.spell or spellID
                -- max: a fresh grant refreshes UP; a shorter overlapping grant never shortens.
                Engine.P.auraExpire[asid] = math.max(Engine.P.auraExpire[asid] or 0, GetTime() + dur)
                Engine.P.auraDur = Engine.P.auraDur or {}
                Engine.P.auraDur[asid] = dur
            end
        end
    end
    -- Seed a predicted cooldown timer (Invoke Xuen) so "cooldown > N" reads in combat.
    local ct = spec.cooldownTrack and spec.cooldownTrack[key]
    if ct then
        Engine.P.cdExpire = Engine.P.cdExpire or {}
        Engine.P.cdSeed = Engine.P.cdSeed or {}
        local now = GetTime()
        -- `window`: the cooldown starts on the FIRST press and a re-press within `window`
        -- seconds doesn't restart it (Explosive Shot + Unstable Trigger -- fire it twice, the
        -- 30s runs from the first). So skip re-seeding while inside that window.
        local last = Engine.P.cdSeed[spellID]
        if ct.window and last and (now - last) <= ct.window then
            -- second cast inside the window: leave the existing cdExpire alone
        else
            local cd = ct.base or 0
            if ct.reduce then
                for tid, sec in pairs(ct.reduce) do if API.IsKnown(tid) then cd = cd - sec end end
            end
            local canon = spec.spells and spec.spells[key] or spellID
            Engine.P.cdExpire[canon] = now + cd
            Engine.P.cdSeed[canon] = now
            if spellID ~= canon then
                Engine.P.cdExpire[spellID] = now + cd
                Engine.P.cdSeed[spellID] = now
            end
        end
    end
    -- Cast-triggered cooldown resets (spec.cdResets): casting `key` refreshes these targets
    -- (gated on the enabling talent). The live off-cooldown bool already reflects the reset,
    -- so this just keeps the PREDICTED remaining (cdExpire) in sync for cdRemain conditions.
    local resets = spec.cdResets and spec.cdResets[key]
    if resets then
        for _, r in ipairs(resets) do
            if (not r.talent) or API.IsTalentSelected(r.talent) then
                local tsid = r.target and spec.spells and spec.spells[r.target]
                if tsid then
                    Engine.P.cdExpire = Engine.P.cdExpire or {}
                    Engine.P.cdExpire[tsid] = GetTime()   -- ready now
                end
            end
        end
    end
    -- Cast-triggered CHARGE-recharge reductions (spec.chargeCdr): casting `key` shaves
    -- seconds off another charge spell's next-charge timer (e.g. BM's Cobra Shot -1s Kill
    -- Command, War Orders -3s Kill Command on Barbed Shot). Keeps the predicted next-charge
    -- time -- and the charge-time gates that read it -- honest. Each entry: { target, sec,
    -- talent?, whenBuff?, reset? }. talent gates it; whenBuff limits it to when that buff is
    -- up (Killer Cobra: only in Bestial Wrath); reset snaps the target to a full charge.
    local ccdr = spec.chargeCdr and spec.chargeCdr[key]
    if ccdr then
        local nowT = GetTime()
        for _, r in ipairs(ccdr) do
            local ok = (not r.talent) or API.IsTalentSelected(r.talent)
            if ok and r.whenBuff then ok = API.IsAuraActive(r.whenBuff) ~= false end
            local cfg = ok and r.target and spec.chargeTrack and spec.chargeTrack[r.target]
            local tc = cfg and Engine.P.charges[r.target]
            if tc then
                local cap = cfg.max or 1
                if r.reset then
                    tc.cur = cap; tc.rechargeEnd = 0
                elseif tc.rechargeEnd and tc.rechargeEnd > 0 then
                    tc.rechargeEnd = tc.rechargeEnd - (r.sec or 0)
                    while tc.cur < cap and tc.rechargeEnd > 0 and nowT >= tc.rechargeEnd do
                        tc.cur = tc.cur + 1
                        tc.rechargeEnd = (tc.cur < cap) and (tc.rechargeEnd + EffRecharge(cfg, tc)) or 0
                    end
                end
            end
        end
    end
    -- Predicted stack bar (Windwalker Tigereye Brew): every `perChi` Chi spent -> +1 stack
    -- (cap max); the consume ability (Zenith) eats up to `consume`. Stacks are secret, so
    -- this predicted count drives the "20 stacks before the Zenith dump" gate.
    local te = spec.tigereye
    if te then
        local P = Engine.P
        if P.tbStacks == nil then P.tbStacks = te.oocStart or 0 end
        if key == te.consumeKey then
            P.tbStacks = math.max(0, P.tbStacks - (te.consume or 0))
        else
            local ok, cost = pcall(spec.ResourceCost, spec, key, spellID, {})
            cost = (ok and type(cost) == "number") and cost or 0
            if cost > 0 then
                P.tbAccum = (P.tbAccum or 0) + cost
                while P.tbAccum >= (te.perChi or 3) do
                    P.tbAccum = P.tbAccum - te.perChi
                    P.tbStacks = math.min(te.max or 30, P.tbStacks + 1)
                end
            end
        end
    end
    -- Assume a just-applied aura is up briefly, since the Cooldown Viewer read can lag
    -- a tick or two after you apply it (e.g. Flame Shock via Voltaic Blaze). The short
    -- window means a genuine immune/miss corrects itself once it expires.
    local ao = spec.assumeOnCast and spec.assumeOnCast[key]
    if ao then
        Engine.P.assumeActive = Engine.P.assumeActive or {}
        local now = GetTime()
        Engine.P.assumeActive[ao.aura] = now + (ao.dur or 4)
        if ao.extra then
            for _, ex in ipairs(ao.extra) do
                if not ex.requires or API.IsTalentSelected(ex.requires) then
                    Engine.P.assumeActive[ex.aura] = now + (ex.dur or ao.dur or 4)
                end
            end
        end
    end
    local aw = spec.auraWindows and spec.auraWindows[key]
    if aw then
        Engine.P.auraWindows = Engine.P.auraWindows or {}
        local now = GetTime()
        for _, w in ipairs(aw) do
            if not w.requires or API.IsTalentSelected(w.requires) then
                local st = now + (w.delay or 0)
                Engine.P.auraWindows[w.aura] = { start = st, stop = st + (w.dur or 4) }
            end
        end
    end
    Engine:NoteResourceCast(key, spellID)          -- energize-tick / audio-line bookkeeping
    Engine:ApplyMaelstrom(Engine.P, spellID, key)   -- advance predicted Maelstrom
    Engine:AdvanceOpener(key)
    Engine:AdvanceSequence(key)
end)

-- Floating combat text: every resource gain fires ENERGIZE (amount secret, type clean).
PRIO:On("COMBAT_TEXT_UPDATE", function(mtype)
    if mtype ~= "ENERGIZE" and mtype ~= "PERIODIC_ENERGIZE" then return end
    if spec and spec.energizeTick then Engine:OnEnergizeTick(GetTime()) end
end)
-- Fresh per-pull counters for the debug rows (the band itself carries over from the seed).
PRIO:On("PLAYER_REGEN_DISABLED", function()
    local P = Engine.P
    if not P then return end
    P.etTicks, P.etOwned, P.etLone = 0, 0, 0
    local rl = P.rl
    if rl then rl.crossings, rl.ups, rl.downsSeen, rl.missed, rl.conflicts, rl.lastT, rl.lastDir = 0, 0, 0, 0, 0, nil, nil end
    if rl then rl.seededRest = nil end
    local now = GetTime()
    Engine:SeedRestingLines(now)
    -- Unanchored twin: start it at 0 after a rest (same rule as the band), else carry it
    -- (or copy the engine's value if it never had one).
    local rest = (spec and spec.resourceLines and spec.resourceLines.restSeconds) or 30
    local g = P.gainCasts
    local rested = now - (P.oocSince or Engine.loadT or now) >= rest and not (g and g[#g] and now - g[#g] < rest)
    if rested then P.rawEst, P.rawEstSrc = 0, "rest"
    elseif P.rawEst == nil then P.rawEst, P.rawEstSrc = P.maelstrom or 0, "engine at pull" end
end)
Engine.loadT = GetTime()

PRIO:On("PLAYER_REGEN_ENABLED", function()
    if Engine.P then Engine.P.oocSince = GetTime() end
    -- PULL CHECK: freeze what we believed at the end of combat; the first real read after it
    -- (RP reads clean again out of combat) scores the band and both estimates.
    local P = Engine.P
    if P and spec and spec.resource and API.Power(spec.resource) == nil then
        local rl = P.rl
        local snap = { t = GetTime(), est = P.maelstrom, twin = P.rawEst }
        if rl and rl.b ~= nil and rl.L then snap.lo, snap.hi = Engine.BandRange(rl.L, rl.b, rl.M) end
        P.pullSnap = snap
    end
    -- Combat ended: clear volatile procs; Maelstrom and charges keep syncing from
    -- the real values now that they're readable again.
    local P = Engine.P
    if P then P.fsExpire = 0; P.mote = false; P.skStacks = 0; P.ssT0 = nil; P.ssCP0 = nil; P.ssBumps = nil; P.ssLastCP = nil; P.oppStacks = 0; if not (spec and spec.superchargeTrack and spec.superchargeTrack.persist) then P.superCharge = 0 end; P.groundSouls = 0; P.seq = nil; P.tbStacks = spec and spec.tigereye and spec.tigereye.oocStart or nil; P.tbAccum = 0; if P.auraExpire then wipe(P.auraExpire) end; if P.auraWasActive then wipe(P.auraWasActive) end; if P.stacks then wipe(P.stacks) end; if P.predFlags then wipe(P.predFlags) end; P.lockoutUntil = 0 end
    Engine:ResetExecuteRange()
    Engine.openerActive = false
end)

-- A new target starts at full health -> drop the latched execute-range flag so it
-- can't carry over from the last mob.
PRIO:On("PLAYER_TARGET_CHANGED", function() Engine:ResetExecuteRange() end)

-- Predicted charge tracker. Real current charges are secret in combat, so we model
-- them and clamp to the readable castable state each tick.
function Engine:UpdateCharges(now)
    if not (spec and spec.chargeTrack) then return end
    local P = self.P
    for key, cfg in pairs(spec.chargeTrack) do
        local sid = spec.spells[key]
        local c = P.charges[key]
        if sid and c then
            local maxC, curC, dur = API.ChargeFull(sid)
            local cap = maxC or cfg.max
            if dur and dur > 0 then c.dur = dur end          -- learn real (haste'd) recharge OOC
            if curC ~= nil then                              -- count readable (OOC; some spells in combat too)
                -- The COUNT is exact, but it says nothing about how far the running recharge
                -- has got -- so only touch the timer when the count CHANGES. This used to
                -- restart the recharge from full on EVERY tick, which froze "next charge in"
                -- at the full recharge whenever the count read clean (Blood Boil reads clean
                -- in combat), so a "next charge <= Ns" gate could never pass in combat.
                local prev = c.readPrev
                if curC >= cap then
                    c.rechargeEnd = 0                        -- full: nothing recharging
                elseif prev == nil or curC > prev then
                    c.rechargeEnd = now + EffRecharge(cfg, c) -- first read, or a charge just landed
                elseif curC < prev and (c.rechargeEnd or 0) <= 0 then
                    c.rechargeEnd = now + EffRecharge(cfg, c) -- spent from full: recharge starts now
                elseif (c.rechargeEnd or 0) <= 0 then
                    c.rechargeEnd = now + EffRecharge(cfg, c) -- below max with no timer: seed it
                end
                -- (spent while already recharging, or unchanged: keep the running timer)
                c.cur = curC
                c.readPrev = curC
            else
                -- RE-ANCHOR on the readable charge-count RISING EDGE. ChargeState resolves the
                -- EXACT count for a 2-charge spell (not-usable=0, usable-below-max=1, at-max=2)
                -- and returns nil rather than guessing when it can't be exact -- so cleanCur,
                -- when present, is ground truth. A tick where it goes UP means a charge just
                -- landed, so restart the next charge's recharge from now (hasted). The recharge
                -- DURATION read is secret in combat, but this edge is not -- it caps drift at a
                -- single recharge cycle.
                local cleanCur
                if API.ChargeState then local _, cc = API.ChargeState(sid); cleanCur = cc end
                if cleanCur ~= nil then
                    if c.readPrev ~= nil and cleanCur > c.readPrev then
                        c.cur = cleanCur
                        c.rechargeEnd = (cleanCur < cap) and (now + EffRecharge(cfg, c)) or 0
                    end
                    c.readPrev = cleanCur
                end
                -- Recharge over time.
                while c.cur < cap and c.rechargeEnd > 0 and now >= c.rechargeEnd do
                    c.cur = c.cur + 1
                    c.rechargeEnd = (c.cur < cap) and (c.rechargeEnd + EffRecharge(cfg, c)) or 0
                end
                -- resetAura (Lava Surge / Void Surge) rising edge -> a full charge back.
                -- Accepts either a single spellID or a list of spellIDs.
                if cfg.resetAura then
                    local up = false
                    if type(cfg.resetAura) == "table" then
                        for _, aid in ipairs(cfg.resetAura) do
                            if API.IsAuraActive(aid) == true then up = true; break end
                        end
                    else
                        up = API.IsAuraActive(cfg.resetAura) == true
                    end
                    if up and not c.resetPrev then
                        c.cur = math.min(cap, c.cur + 1)
                        c.rechargeEnd = (c.cur < cap) and (now + EffRecharge(cfg, c)) or 0
                    end
                    c.resetPrev = up
                end
                -- Clamp to the readable castable state.
                if API.IsReady(sid) == false then
                    c.cur = 0
                    if c.rechargeEnd == 0 then c.rechargeEnd = now + EffRecharge(cfg, c) end
                elseif c.cur < 1 then
                    c.cur = 1
                end
            end
            c.cur = math.max(0, math.min(cap, c.cur))
        end
    end
end

-- Predicted seconds until the NEXT charge lands for a charge-tracked spell. Distinct
-- from CooldownRemaining, which returns 0 while any charge is banked. nil when the spell
-- isn't charge-tracked or is already at max (no recharge running). Reads the game's own
-- recharge remaining (readable even in combat, and correctly HASTED) as ground truth, and
-- only falls back to the cast-seeded prediction when that clean read isn't available. This
-- is what the "Barbed Shot about to cap" gate uses, so it must not drift.
function Engine:ChargeTimeRemaining(sid)
    if not (spec and spec.chargeTrack) then return nil end
    local key = idToKey[sid]
    local cfg = key and spec.chargeTrack[key]
    if not cfg then return nil end
    local c = self.P.charges[key]
    -- At max -> no pending recharge. Prefer the clean below-max fact; fall back to the
    -- predicted count when that's unreadable.
    local _, _, belowMax = API.ChargeState and API.ChargeState(sid)
    local maxC = API.ChargeFull and API.ChargeFull(sid) or nil
    local predFull = c and (c.cur or 0) >= (maxC or cfg.max or 1)
    if belowMax == false or (belowMax == nil and predFull) then return nil end
    -- ANCHOR: the charge duration object answers a readable remaining even in combat
    -- (EllesmereUI's recharge-bar handle), so this has NO drift when available. This is
    -- ground truth -- it already reflects every real cooldown reduction (haste, Barbed
    -- Scales, Pack Mentality, ...), so it supersedes the cast-seeded prediction below.
    local clean = API.ChargeRechargeRemaining and API.ChargeRechargeRemaining(sid)
    if clean ~= nil then return clean > 0 and clean or 0 end
    -- Fallback: the cast-seeded, chargeCdr-adjusted prediction (used only when the clean
    -- read isn't available on this client).
    if c and c.rechargeEnd and c.rechargeEnd > 0 then
        local rem = c.rechargeEnd - GetTime()
        return rem > 0 and rem or 0
    end
    return nil
end

-- Predicted current charges for a charge-tracked spell (else nil).
function Engine:PredictedCharges(sid)
    if not (spec and spec.chargeTrack) then return nil end
    local key = idToKey[sid]
    local cfg = key and spec.chargeTrack[key]
    if cfg then local c = self.P.charges[key]; return c and c.cur or nil end
    return nil
end

-- Sync predicted Maelstrom to the real value whenever it's readable (out of
-- combat / between pulls). In combat it reads secret -> we keep the prediction.
PRIO:On("UNIT_POWER_UPDATE", function(unit)
    if unit ~= "player" or not spec or not spec.resource then return end
    local ms = API.Power(spec.resource)
    if ms ~= nil then Engine.P.maelstrom = ms end

    -- Combo-point bumps after a builder (Sinister Strike) cast, split by ORDER (robust to
    -- timing jitter -- the exact ms varies, but the instant always lands before the double):
    --   * 1st positive bump = first strike + Roll the Bones stage bonus -> +1 = stage 1,
    --     +2 = stage 2+ (guarded against the CP cap so a clipped bump isn't misread).
    --   * 2nd positive bump = the DOUBLE-STRIKE (its second hit), which grants Opportunity
    --     -> count one proc. Only bumps within `window` count; a finisher (negative) or the
    --     next GCD's builder (>window later) is ignored.
    local si = spec.stageInfer
    local P = Engine.P
    if si and ms ~= nil and P.ssT0 and P.ssCP0 ~= nil then
        if (GetTime() - P.ssT0) <= (si.window or 0.6) then
            local delta = ms - (P.ssLastCP or P.ssCP0)
            if delta > 0 then
                P.ssBumps = (P.ssBumps or 0) + 1
                P.ssLastCP = ms
                if P.ssBumps == 1 then                    -- INSTANT: read the stage
                    local maxCP = (spec.resource and API.PowerMax(spec.resource)) or P.maelstromMax or 99
                    if P.ssCP0 <= maxCP - 2 then           -- room to see a +2 without clipping
                        P.predFlags = P.predFlags or {}
                        if delta >= 2 then P.predFlags[si.flag] = true       -- stage 2+ (bonus present)
                        elseif delta == 1 then P.predFlags[si.flag] = false end   -- stage 1 (no bonus)
                    end
                elseif P.ssBumps == 2 then                -- DOUBLE-STRIKE: one Opportunity proc
                    local oi = spec.oppInfer
                    if oi then
                        local gain, _, cap = OppAmounts(oi)
                        P.oppStacks = math.min(cap, (P.oppStacks or 0) + gain)
                    end
                end
            end
        end
    end
end)

-- Advance predicted Maelstrom for a cast: spend the real cost, add spec generation.
-- Resource change log for /prio resourcedebug: every move of the estimate and WHY. Off (free)
-- unless that window is open.
function Engine:ResLog(fmt, ...)
    if not self.resLogOn then return end
    local P = self.P
    if not P then return end
    local log = P.resLog or {}
    P.resLog = log
    local ok, s = pcall(string.format, fmt, ...)
    s = ok and s or fmt
    local last = log[#log]
    if last and last.s == s then last.n = (last.n or 1) + 1; last.t = GetTime(); return end
    log[#log + 1] = { t = GetTime(), s = s }
    if #log > 14 then table.remove(log, 1) end
end
local function rnd(v) return math.floor((v or 0) + 0.5) end

-- A spender's can-afford flag as an ANCHOR, but only once it can be trusted: the flag updates
-- a beat AFTER our cast lands, so right after a resource-changing cast it still describes the
-- OLD value (Heart Strike 30 -> 47 still reads "can't afford" -> the anchor would snap 47 back
-- to 39). Ignore it for ANCHOR_CAST_GRACE after a cast and until a flip has held ANCHOR_SETTLE.
local ANCHOR_CAST_GRACE, ANCHOR_SETTLE = 0.6, 0.2
local LINE_CLAMP_SETTLE = 0.6
function Engine:SettledFlag(spell, now)
    local P = self.P
    local ip = API.InsufficientPower(spell)
    P.anchorFlag = P.anchorFlag or {}
    local s = P.anchorFlag[spell]
    if not s or s.v ~= ip then s = { v = ip, since = now }; P.anchorFlag[spell] = s end
    if ip == nil then return nil end
    if now - s.since < ANCHOR_SETTLE then return nil end
    if now - (P.lastResCastT or -100) < ANCHOR_CAST_GRACE then return nil end
    return ip
end

function Engine:ApplyMaelstrom(P, sid, key)
    P.maelstrom = P.maelstrom or 0
    local cap = P.maelstromMax or (spec and spec.maelstromMax) or 150
    if spec and spec.ResourceDelta then
        local ok, delta = pcall(spec.ResourceDelta, spec, key, sid, { maelstrom = P.maelstrom })
        if ok and type(delta) == "number" then
            local before = P.maelstrom
            P.maelstrom = math.max(0, math.min(cap, P.maelstrom + delta))
            -- UNANCHORED twin (debug comparison): only your casts + lone gain ticks, never
            -- clamped by anchors or audio bands. Synced to the real value when it reads.
            if P.rawEst then P.rawEst = math.max(0, math.min(cap, P.rawEst + delta)) end
            if delta ~= 0 then
                P.lastResCastT = GetTime()
                self:ResLog("cast %s %+d: %d -> %d", (sid and API.SpellName(sid)) or tostring(key), delta, rnd(before), rnd(P.maelstrom))
            end
            return
        end
    end
    local cost = API.PowerCostAmount(sid)
    -- 4-set free spender: the proc (latched from the CDM glow) makes this cast cost no
    -- Maelstrom -- don't subtract, and consume the latch so only ONE cast is free.
    if cost and key and P.freeSpend and spec and spec.freeSpendGlow and spec.freeSpendGlow[key] then
        cost = 0
        P.freeSpend = false
    end
    if cost then P.maelstrom = math.max(0, P.maelstrom - cost) end
    local gen = spec and spec.maelstromGen and key and spec.maelstromGen[key]
    if type(gen) == "function" then                       -- per-target etc (e.g. Chain Lightning)
        local ok, g = pcall(gen, API.EnemyCount())
        gen = (ok and type(g) == "number") and g or nil
    end
    if gen then P.maelstrom = math.min(cap, P.maelstrom + gen) end
end

--------------------------------------------------------------------------------
-- SECRET RESOURCE TRACKING from two clean signals (Blood's Runic Power):
--   * ENERGIZE TICKS (spec.energizeTick): floating combat text fires COMBAT_TEXT_UPDATE
--     "ENERGIZE" on every gain. The amount is secret, but the tick isn't. A tick near one of
--     our own generator casts is that cast's gain (already modelled); a LONE tick is passive
--     income the cast model misses (Runic Attenuation from auto attacks) -> + gain.
--   * AUDIO LINES (spec.resourceLines): Audio Assist "Say Your <Power>: Every N%" calls
--     CheckShouldAnnouncePercent exactly when the real value crosses a line. Direction comes
--     from us: a spender cast (Death Strike) at that moment = down, otherwise up. We keep the
--     BAND (which pair of lines the value sits between) -- exact while no crossing is missed --
--     and clamp the estimate into it every tick, so drift never builds up.
-- Lines: bands count down from 100% (Blizzard's GetPercentageBand) and percent = ceil(v/max),
-- so a line sits at p = 100 - k*N (k = 1, 2, ...) and "above it" means value > p*max/100.
--------------------------------------------------------------------------------
local function ResourceLines(T, M)
    if not (T and T > 0 and M and M > 0) then return nil end
    local L, k = {}, 1
    while 100 - k * T >= 0 do L[#L + 1] = (100 - k * T) * M / 100; k = k + 1 end
    table.sort(L)
    return L
end
local function BandOf(L, v)
    local b = 0
    for i = 1, #L do if v > L[i] then b = i end end
    return b
end
-- band b holds values in (L[b], L[b+1]] -> integer range lo..hi
local function BandRange(L, b, M)
    local lo = (b >= 1) and (math.floor(L[b]) + 1) or 0
    local hi = (b < #L) and math.floor(L[b + 1]) or M
    return lo, hi
end
Engine.ResourceLines, Engine.BandOf, Engine.BandRange = ResourceLines, BandOf, BandRange

function Engine:LineState()
    local P = self.P
    P.rl = P.rl or { pending = {}, downs = {}, crossings = 0, ups = 0, downsSeen = 0, missed = 0 }
    return P.rl
end

-- Hooked from the audio alert manager (API.PowerLineHook): one call per band change.
function Engine:OnPowerLine(powerType, t)
    local cfg = spec and spec.resourceLines
    if not cfg or powerType ~= cfg.power then return end
    local rl = self:LineState()
    -- readable at that moment (out of combat) -> the sync covers it; don't replay it later
    local readable = API.Power(cfg.power) ~= nil
    rl.pending[#rl.pending + 1] = { t = t or GetTime(), skip = readable }
end

-- From UNIT_SPELLCAST_SUCCEEDED: remember generator casts (energize ticks near them are
-- theirs) and spender casts (an audio crossing near them is a DOWN crossing).
function Engine:NoteResourceCast(key, sid)
    if not spec then return end
    local now = GetTime()
    if spec.energizeTick and spec.ResourceDelta then
        local ok, d = pcall(spec.ResourceDelta, spec, key, sid, { maelstrom = self.P.maelstrom or 0 })
        if ok and type(d) == "number" and d > 0 then
            local g = self.P.gainCasts or {}
            self.P.gainCasts = g
            g[#g + 1] = now
            if #g > 6 then table.remove(g, 1) end
            -- Per-cast tick tally: how many energize ticks this cast produced. For a per-target
            -- gain (Heartbreaker: +2 per target hit, one energize each) the tick count IS the
            -- number of targets hit -> correct the enemy-count guess once the ticks are in.
            local ptc = spec.energizeTick.perTarget
            local ct = self.P.castTicks or {}
            self.P.castTicks = ct
            local entry = { t = now, key = key, sid = sid, n = 0 }
            if ptc and ptc.keys[key] and (not ptc.active or ptc.active()) then
                entry.perTarget = true
                entry.modeled = (ptc.gain or 0) * math.min(ptc.cap or 5, self:GuessTargets(key))
            end
            ct[#ct + 1] = entry
            if #ct > 8 then table.remove(ct, 1) end
        end
    end
    local cfg = spec.resourceLines
    if cfg and cfg.downKeys and cfg.downKeys[key] then
        local rl = self:LineState()
        rl.downs[#rl.downs + 1] = now
        if #rl.downs > 4 then table.remove(rl.downs, 1) end
    end
end

-- COMBAT_TEXT_UPDATE ENERGIZE: queue it; resolved in BuildState once the cast event that
-- may own it has had a moment to arrive (either can come first).
function Engine:OnEnergizeTick(t)
    local et = spec and spec.energizeTick
    if not et or not spec.resource then return end
    if API.Power(spec.resource) ~= nil then return end      -- readable: synced instead
    local P = self.P
    P.etPending = P.etPending or {}
    P.etPending[#P.etPending + 1] = t or GetTime()
    P.lastEnergizeT = t or GetTime()
end

function Engine:ResolveEnergizeTicks(now, cap)
    local et = spec and spec.energizeTick
    local P = self.P
    local q = P.etPending
    if not (et and q and #q > 0) then return end
    local win = et.castWindow or 0.4
    local keep = {}
    for _, t in ipairs(q) do
        if now - t < 0.1 then
            keep[#keep + 1] = t
        else
            local owned = false
            for _, c in ipairs(P.gainCasts or {}) do
                if t >= c - 0.1 and t <= c + win then owned = true; break end
            end
            if owned then
                -- credit the LATEST cast whose window holds it
                local ct = P.castTicks or {}
                for i = #ct, 1, -1 do
                    local e = ct[i]
                    if not e.done and t >= e.t - 0.1 and t <= e.t + win then e.n = e.n + 1; break end
                end
            end
            P.etTicks = (P.etTicks or 0) + 1
            if owned then
                P.etOwned = (P.etOwned or 0) + 1
            else
                P.etLone = (P.etLone or 0) + 1
                local before = P.maelstrom or 0
                P.maelstrom = math.min(cap, before + (et.gain or 0))
                if P.rawEst then P.rawEst = math.min(cap, P.rawEst + (et.gain or 0)) end
                self:ResLog("lone gain tick +%d: %d -> %d", et.gain or 0, rnd(before), rnd(P.maelstrom))
            end
        end
    end
    P.etPending = keep
end

-- Targets a per-target generator will hit: what its last cast MEASURED (tick count), if
-- recent, else the nameplate enemy count. The pack rarely changes between two Heart Strikes.
local MEASURED_TARGETS_MAX_AGE = 12
function Engine:GuessTargets(key)
    local m = self.P and self.P.measuredTargets and self.P.measuredTargets[key]
    if m and GetTime() - m.t <= MEASURED_TARGETS_MAX_AGE then return m.n end
    return math.max(1, API.EnemyCount() or 1)
end

-- Once a generator cast's tick window has closed: log how many ticks it made, and for a
-- per-target gain replace the enemy-count guess with the measured target count (ticks - 1:
-- one tick for the base gain, one per target hit).
function Engine:FinalizeCastTicks(now, cap)
    local et = spec and spec.energizeTick
    local P = self.P
    local ct = P.castTicks
    if not (et and ct) then return end
    local win = et.castWindow or 0.4
    for _, e in ipairs(ct) do
        if not e.done and now - e.t > win + 0.15 then
            e.done = true
            local name = (e.sid and API.SpellName(e.sid)) or tostring(e.key)
            local ptc = et.perTarget
            if e.perTarget and ptc and e.n >= 2 then
                local targets = math.min(ptc.cap or 5, math.max(1, e.n - 1))
                local actual = (ptc.gain or 0) * targets
                local fix = actual - (e.modeled or 0)
                P.measuredTargets = P.measuredTargets or {}
                P.measuredTargets[e.key] = { n = targets, t = now }
                if fix ~= 0 then
                    local before = P.maelstrom or 0
                    P.maelstrom = math.max(0, math.min(cap, before + fix))
                    if P.rawEst then P.rawEst = math.max(0, math.min(cap, P.rawEst + fix)) end
                    self:ResLog("%s: %d ticks = %d target(s) -> %+d: %d -> %d", name, e.n, targets, fix, rnd(before), rnd(P.maelstrom))
                else
                    self:ResLog("%s: %d ticks = %d target(s), as modelled", name, e.n, targets)
                end
            else
                self:ResLog("%s: %d tick(s)", name, e.n)
            end
        end
    end
    while ct[1] and ct[1].done do table.remove(ct, 1) end
end

-- A crossing moved the value from band b in direction dir (+1/-1) by at least one line, maybe
-- more (the alert fires once per update, however many lines it cleared). Candidates reach as
-- far as the biggest single change (MAX_RES_JUMP) can go; the one nearest v wins, ties to the
-- smallest jump.
local MAX_RES_JUMP = 45
function Engine:PickJumpBand(L, M, b, dir, v)
    local spacing = (#L >= 2) and (L[2] - L[1]) or M
    local jumps = math.max(1, math.ceil(MAX_RES_JUMP / math.max(1, spacing)))
    local best, bestD
    for k = 1, jumps do
        local nb = b + dir * k
        if nb < 0 or nb > #L then break end
        local lo, hi = BandRange(L, nb, M)
        local dist = (v < lo) and (lo - v) or ((v > hi) and (v - hi) or 0)
        if bestD == nil or dist < bestD then best, bestD = nb, dist end
    end
    return best
end

-- Resolve queued crossings, then clamp the estimate into the band. realV = a real read
-- (out of combat) -> re-seed the band exactly.
function Engine:ApplyResourceLines(now, realV, cap)
    local cfg = spec and spec.resourceLines
    local P = self.P
    if not cfg then return end
    local rl = self:LineState()
    local T = API.PowerLineThreshold and API.PowerLineThreshold(cfg.power)
    local M = P.maelstromMax or spec.maelstromMax
    if T ~= rl.T or M ~= rl.M then
        rl.T, rl.M, rl.L = T, M, ResourceLines(T, M)
        rl.b = nil
    end
    local L = rl.L
    if not L then rl.b = nil; rl.pending = {}; return end
    if realV ~= nil then
        local nb = BandOf(L, realV)
        if nb ~= rl.b then
            local lo, hi = BandRange(L, nb, M)
            self:ResLog("real read %d -> band %d-%d", rnd(realV), lo, hi)
        end
        rl.b = nb
        rl.inferred = nil
        rl.pending = {}
        return
    end
    local keep = {}
    for _, c in ipairs(rl.pending) do
        if c.skip then
            -- happened while readable: already in the seed
        else
            local down = false
            for i, d in ipairs(rl.downs) do
                if math.abs(d - c.t) <= 0.5 then down = true; table.remove(rl.downs, i); break end
            end
            if not down and now - c.t < 0.15 then
                keep[#keep + 1] = c                       -- wait a beat for a spender cast
            else
                rl.crossings = rl.crossings + 1
                rl.lastT, rl.lastDir = c.t, down and "down" or "up"
                local prevB = rl.b
                if rl.b == nil then
                    -- No band yet, but a crossing means RP is RIGHT AT a line now. Take the line
                    -- nearest the estimate, skipping any the settled afford flag rules out.
                    local v = P.maelstrom or 0
                    local a = spec.resourceAnchors and spec.resourceAnchors[1]
                    local cost = a and (type(a.cost) == "function" and a.cost() or a.cost)
                    local ip = a and self:SettledFlag(a.spell, now)
                    local best, bestD
                    for i = 1, #L do
                        local nb = down and (i - 1) or i
                        local lo, hi = BandRange(L, nb, M)
                        local okFlag = not (cost and ((ip == true and lo >= cost) or (ip == false and hi < cost)))
                        local d = math.abs(L[i] - v)
                        if okFlag and (bestD == nil or d < bestD) then best, bestD = nb, d end
                    end
                    if best then
                        rl.b, rl.inferred = best, true
                        local lo, hi = BandRange(L, best, M)
                        self:ResLog("line %s, no band: nearest to %d -> band %d-%d (inferred)", down and "down" or "up", rnd(v), lo, hi)
                    else
                        rl.missed = rl.missed + 1
                        self:ResLog("line %s, but no band yet -> ignored", down and "down" or "up")
                    end
                elseif down then
                    rl.downsSeen = rl.downsSeen + 1
                    -- one spend can cross several lines (one alert per update): pick the band the
                    -- estimate is in, nearest first
                    rl.b = self:PickJumpBand(L, M, rl.b, -1, P.maelstrom or 0)   -- nil at the bottom
                else
                    rl.ups = rl.ups + 1
                    -- same going up (a 5-target Vampiric Strike can clear two 10% lines)
                    if rl.b >= #L then rl.b = nil                               -- past the top: lost
                    else rl.b = self:PickJumpBand(L, M, rl.b, 1, P.maelstrom or 0) end
                end
                if prevB ~= nil then
                    if rl.b == nil then
                        self:ResLog("line %s past the end -> band lost", down and "down" or "up")
                    else
                        local lo, hi = BandRange(L, rl.b, M)
                        self:ResLog("line %s%s -> band %d-%d", down and "down" or "up", down and " (Death Strike)" or "", lo, hi)
                    end
                end
            end
        end
    end
    rl.pending = keep
    if rl.b == nil then return end
    local lo, hi = BandRange(L, rl.b, M)
    -- Self-check against Death Strike's CLEAN can-afford flag: a band that disagrees is wrong
    -- (a missed crossing) -> forget it until the next real read.
    if spec.resourceAnchors then
        for _, a in ipairs(spec.resourceAnchors) do
            local cost = type(a.cost) == "function" and a.cost() or a.cost
            local ip = self:SettledFlag(a.spell, now)
            if cost and ((ip == true and lo >= cost) or (ip == false and hi < cost)) then
                rl.b = nil; rl.conflicts = (rl.conflicts or 0) + 1
                self:ResLog("band %d-%d vs %s (%s %d) -> band dropped", lo, hi, API.SpellName(a.spell) or "spender",
                    ip and "can't afford" or "affordable", cost)
                return
            end
        end
    end
    -- Clamp only once things have SETTLED. A cast (or gain tick) that pushes the value over a
    -- line is seen BEFORE its crossing (which waits a beat for a spender) -- clamping in that gap
    -- threw the gain away (Heart Strike 99 -> 116 clamped to 100, then the crossing could only
    -- lift it to 101). Same for the per-target tick correction that lands ~0.5s after a cast.
    P.resourceSource = "lines"
    local lastEv = math.max(P.lastResCastT or -100, P.lastEnergizeT or -100)
    local busy = now - lastEv < LINE_CLAMP_SETTLE or #rl.pending > 0
        or (P.etPending and #P.etPending > 0)
    if not busy then
        for _, e in ipairs(P.castTicks or {}) do if not e.done then busy = true; break end end
    end
    if busy then return end
    local before = P.maelstrom or 0
    P.maelstrom = math.max(lo, math.min(hi, before))
    if rnd(before) ~= rnd(P.maelstrom) then
        self:ResLog("band %d-%d clamp: %d -> %d", lo, hi, rnd(before), rnd(P.maelstrom))
    end
end

-- Pull start with no band (RP never read clean): RP drains to 0 out of combat, so after
-- cfg.restSeconds out of combat with no generator cast, the pull starts in the bottom band.
function Engine:SeedRestingLines(now)
    local cfg = spec and spec.resourceLines
    local P = self.P
    if not (cfg and P) then return end
    local rl = self:LineState()
    if rl.b ~= nil then return end
    local rest = cfg.restSeconds or 30
    if now - (P.oocSince or self.loadT or now) < rest then return end
    local g = P.gainCasts
    if g and g[#g] and now - g[#g] < rest then return end
    local T = API.PowerLineThreshold and API.PowerLineThreshold(cfg.power)
    local M = P.maelstromMax or spec.maelstromMax or API.SafeNum(API.PowerMax(cfg.power))
    local L = ResourceLines(T, M)
    if not L then return end
    rl.T, rl.M, rl.L = T, M, L
    rl.b = BandOf(L, 0)
    rl.pending = {}
    rl.seededRest = true
    rl.inferred = nil
    P.maelstrom = 0
    P.rawEst, P.rawEstSrc = 0, "rest"
    self:ResLog("pull after %ds at rest -> start at 0", rest)
end

-- "Resource above N (audio line)": primary = the tracked band (a fact); queued slots = the
-- look-ahead estimate, but only while the band is live. nil = unknown (debug "open").
function Engine:ResourceAboveLine(v, S)
    local cfg = spec and spec.resourceLines
    if not cfg then return nil end
    local rl = self.P.rl
    local live = rl and rl.b ~= nil and rl.L ~= nil
    if S and S._slot and S._slot > 1 and cfg.power == spec.resource then
        if not live and not S.maelstromReadable then return nil end
        return (S.maelstrom or 0) > v
    end
    local real = API.Power(cfg.power)
    if real ~= nil then return real > v end
    if not live then return nil end
    return rl.b >= 1 and rl.L[rl.b] >= v
end

--------------------------------------------------------------------------------
-- Mode resolution
--------------------------------------------------------------------------------
local MODE_LABEL = {
    st = "Single Target", cleave = "Cleave", aoe = "AoE",
    st_execute = "ST (Execute)", aoe_execute = "AoE (Execute)", cleave_execute = "Cleave (Execute)",}

-- Per-spec AoE threshold: a user override (db.aoeThreshold[specKey]) wins, else the
-- spec default, else the global. Lets a spec drop the cleave tier and expose "AoE at N".
local function AoeThreshold(specDef)
    local db = PRIO.db
    if specDef and db.aoeThreshold and db.aoeThreshold[specDef.key] then
        return db.aoeThreshold[specDef.key]
    end
    return (specDef and specDef.aoeAt) or db.aoeAt or 4
end
Engine.AoeThreshold = function(_, s) return AoeThreshold(s or spec) end

function Engine:ResolveMode(enemies)
    local db = PRIO.db
    if db.mode ~= "auto" then return db.mode end
    local aoeAt   = AoeThreshold(spec)
    local cleaveAt = (spec and spec.cleaveAt) or db.cleaveAt or 2
    if enemies >= aoeAt then return "aoe" end
    if cleaveAt < aoeAt and enemies >= cleaveAt then return "cleave" end   -- skip when collapsed
    return "st"
end

-- The editor mode tabs a spec offers. spec.modes overrides; default is ST/Cleave/AoE.
function Cond.SpecModes(s)
    if s and s.modes then return s.modes end
    return { { value = "st", text = "ST" }, { value = "cleave", text = "Cleave" }, { value = "aoe", text = "AoE" } }
end

-- Execute-phase detection, LATCHED. Target health is a secret value, so we can't read
-- "< 35%" directly. But an execute ability (spec.executeSpell) becomes usable ONLY in
-- execute range or on a proc -- so "usable AND not glowing (no proc)" means we're
-- genuinely in range. Rage (secret) also gates usability, which makes the raw read
-- flicker, so we LATCH: hold the flag on through brief non-usable dips, drop it after
-- spec.executeHold seconds without a fresh true (or on target change / combat end).
Engine.execLatch = { active = false, lastRaw = 0 }

function Engine:UpdateExecuteRange()
    local L = self.execLatch
    local ex = spec and spec.executeSpell
    if not ex then L.active = false; return false end
    local usable = API.UsableClean(ex)      -- true/false/nil (clean read)
    local glow   = API.SpellGlowing(ex)     -- true = a proc (e.g. Sudden Death) is up
    local raw = (usable == true) and (glow == false)   -- castable for a reason other than a proc
    local now = GetTime()
    if raw then
        L.active = true; L.lastRaw = now
    elseif L.active and (now - L.lastRaw) > (spec.executeHold or 4) then
        L.active = false
    end
    return L.active
end

function Engine:InExecuteRange() return self.execLatch.active end
function Engine:ResetExecuteRange() self.execLatch.active = false; self.execLatch.lastRaw = 0 end

--------------------------------------------------------------------------------
-- State object handed to each priority predicate
--------------------------------------------------------------------------------
local function BuildState(self, mode, enemies)
    local P = self.P
    local now = GetTime()

    -- Maelstrom: sync from the real value when readable (out of combat); otherwise
    -- carry the prediction. S.maelstrom is therefore ALWAYS a number.
    local realMs = spec.resource and API.Power(spec.resource) or nil
    local realMax = spec.resource and API.PowerMax(spec.resource) or nil
    if realMax ~= nil then P.maelstromMax = realMax end
    -- PERCENT READ (spec.resourcePercentRead, e.g. Blood's Runic Power): the raw value is
    -- secret in combat, but UnitPowerPercent is the game's sanctioned clean percentage. When
    -- it reads, percent x max IS the value -- a real read, not a prediction.
    P.resourceSource = (realMs ~= nil) and "raw" or nil
    if realMs == nil and spec.resourcePercentRead and spec.resource and API.PowerPercent then
        local pct = API.PowerPercent(spec.resource)
        local mx = P.maelstromMax or spec.maelstromMax
        if pct ~= nil and mx and mx > 0 then
            realMs = math.floor(pct * mx / 100 + 0.5)
            P.resourceSource = "percent"
        end
    end
    if realMs ~= nil and P.pullSnap then
        local s = P.pullSnap
        P.pullSnap = nil
        -- only a prompt read counts (RP drains out of combat)
        if now - s.t <= 1.5 then
            local c = { real = realMs, t = now }
            if s.lo then c.lo, c.hi, c.bandOk = s.lo, s.hi, realMs >= s.lo and realMs <= s.hi end
            if s.est then c.estErr = rnd(s.est) - realMs end
            if s.twin then c.twinErr = rnd(s.twin) - realMs end
            P.lastPullCheck = c
            self:ResLog("PULL CHECK real %d | band %s | engine %s | casts+ticks %s", realMs,
                c.lo and (("%d-%d %s"):format(c.lo, c.hi, c.bandOk and "ok" or "WRONG")) or "none",
                c.estErr and ("%+d"):format(c.estErr) or "?", c.twinErr and ("%+d"):format(c.twinErr) or "?")
        end
    end
    if realMs ~= nil then P.maelstrom = realMs; P.rawEst = realMs; P.rawEstSrc = "read" end
    -- AFFORDABILITY ANCHORS (spec.resourceAnchors): with no read, clamp the prediction to the
    -- game's CLEAN insufficient-power flag on spenders of known cost -- "can't afford" means
    -- below the cost, "can afford" means at least the cost. Bounds the drift either way.
    if realMs == nil and spec.resourceAnchors then
        for _, a in ipairs(spec.resourceAnchors) do
            local cost = type(a.cost) == "function" and a.cost() or a.cost
            local ip = self:SettledFlag(a.spell, now)
            local before = P.maelstrom or 0
            if cost and ip == true then
                P.maelstrom = math.min(before, cost - 1)
                P.resourceSource = "anchored"
            elseif cost and ip == false then
                P.maelstrom = math.max(before, cost)
                P.resourceSource = "anchored"
            end
            if rnd(before) ~= rnd(P.maelstrom) then
                self:ResLog("anchor %s %s: %d -> %d", API.SpellName(a.spell) or "spender",
                    ip and ("can't afford (<" .. cost .. ")") or ("affordable (>=" .. cost .. ")"), rnd(before), rnd(P.maelstrom))
            end
        end
    end

    -- Energize ticks + audio lines (Blood RP): lone gain ticks add passive income, line
    -- crossings pin the estimate into its band. Out of combat the real read re-seeds.
    if spec.energizeTick or spec.resourceLines then
        local capT = P.maelstromMax or spec.maelstromMax or 150
        if realMs == nil then
            self:ResolveEnergizeTicks(now, capT)
            self:FinalizeCastTicks(now, capT)
        else
            P.etPending = nil; P.castTicks = nil
        end
        if spec.resourceLines and API.PowerLineHook then
            API.PowerLineHook(function(pt, t) Engine:OnPowerLine(pt, t) end)
        end
        self:ApplyResourceLines(now, realMs, capT)
    end

    -- PASSIVE Maelstrom accrual (spec.maelstromPassive, e.g. Flame Shock DoT ticks):
    -- continuous generation the on-cast model misses. Only while the real value is SECRET
    -- (in combat) -- out of combat we sync to the real value above, so just reset the
    -- accrual baseline. Haste speeds up ticks; dt is clamped so a paused UI / long frame
    -- can't leap the prediction. Accrues only while the source aura reads active.
    if spec.maelstromPassive and realMs == nil then
        local last = P.lastMaelAccrue or now
        local dt = now - last
        if dt > 2 then dt = 2 end
        if dt > 0 then
            local haste = 1 + (API.Haste() or 0) / 100
            local cap2  = P.maelstromMax or (spec and spec.maelstromMax) or 150
            for _, g in ipairs(spec.maelstromPassive) do
                local aid = spec.spells[g.aura] or (spec.auras and spec.auras[g.aura])
                if aid and API.IsAuraActive(aid) == true then
                    local perSec = (g.perTick or 0) * (haste / (g.tickBase or 2.0))
                    P.maelstrom = math.min(cap2, (P.maelstrom or 0) + perSec * dt)
                end
            end
        end
    end
    P.lastMaelAccrue = now

    -- (Roll the Bones stage is read from the instant combo-point bump in the
    -- UNIT_POWER_UPDATE handler -- see spec.stageInfer -- not here.)

    -- OPPORTUNITY charge count (Outlaw). Predicted, but ANCHORED to readable signals so
    -- it self-corrects: sync to the real stack count when it reads clean; otherwise the
    -- proc glow pins the low end (glow off => exactly 0, so drift can't accumulate past
    -- one empty; glow on while we thought 0 => snap to a proc's worth). The +proc step
    -- (3->6) is added on detected double-strikes above; Pistol Shot spends on cast. The
    -- result lands in P.stacks so predStackMin(aura) reads it.
    -- OPPORTUNITY presence (Outlaw). The live COUNT isn't reliably readable in combat
    -- (the Cooldown Manager renders its MAX charges, and the stack-delta marker is just
    -- as unreliable), so we don't try to resolve 3 vs 6 -- we anchor to the one clean
    -- signal: the Pistol Shot button GLOWS while Opportunity is up. Glow off => 0; glow
    -- on => a proc's worth (>=3 with Fan the Hammer). Never a phantom 6, so the rotation
    -- can't fire a cap-dump Pistol Shot that overcaps combo points.
    local oi = spec.oppInfer
    if oi and oi.glowSpell then
        local _, _, cap = OppAmounts(oi)
        P.oppStacks = P.oppStacks or 0
        -- The proc counter (double-strike detection) drives the climb; the glow is only a
        -- reset: glow off => Opportunity is empty => 0 (drift correction). We deliberately
        -- do NOT floor-to-a-proc on glow-on -- that would double-count against a proc that
        -- lands the same instant the button lights up (jumping straight to 6).
        if API.SpellGlowing(oi.glowSpell) == false then P.oppStacks = 0 end
        P.oppStacks = math.max(0, math.min(cap, P.oppStacks))
        P.stacks = P.stacks or {}
        P.stacks[oi.aura] = P.oppStacks
    end

    -- FREE-SPENDER latch (tier 4-set, e.g. Elemental's Ophidian Oracle): a proc makes the
    -- NEXT spender cost no primary resource, and the game lights that spender up on the
    -- Cooldown Manager. Read the glow each frame and LATCH it -- the buff (and its glow)
    -- clears the instant the spender is cast, so reading the glow at cast time would miss
    -- it and wrongly subtract the resource. The latch is consumed in ApplyMaelstrom.
    if spec.freeSpendGlow then
        local free = false
        for key in pairs(spec.freeSpendGlow) do
            local sid = spec.spells[key]
            if sid and API.SpellGlowing(sid) == true then free = true; break end
        end
        -- The proc's own buff, when tracked (spec.freeSpendAura, e.g. Overcharge!), counts too.
        local fa = spec.freeSpendAura
        if not free and fa and API.IsTracked(fa) and API.IsAuraActive(fa) == true then free = true end
        P.freeSpend = free
    end

    -- Expire a predicted MotE that was granted but never consumed.
    if P.mote and P.moteExpire and now >= P.moteExpire then P.mote = false end

    -- Anchor the predicted Flame Shock timer to the real Cooldown Viewer state
    -- when it's readable: definitively gone -> clear; up but our timer lapsed ->
    -- reseat it so we don't falsely report "expired".
    local fsID = spec.spells.FlameShock
    local fsActive = fsID and API.IsAuraActive(fsID) or nil
    if fsActive == false then
        P.fsExpire = 0
    elseif fsActive == true and (P.fsExpire or 0) <= now then
        P.fsExpire = now + 18
    end

    -- Devourer souls (spec.soulTrack). COLLECTED (0-50) reads clean from the soul-count
    -- aura's applications. GROUND (0-10, uncollected) is SECRET, so predict it: spawns
    -- (P.soulSpawn, advanced by the spec's OnCast) minus what's been collected (the read).
    -- Every pickup lands in the readable collected count, so passive pickup can't drift us;
    -- and the "souls nearby" boolean is a hard anchor (false => nothing on the ground).
    -- Rising-edge predicted buff timers (spec.auraGainTimers[auraID] = seconds): when a
    -- tracked buff is GAINED (false -> true), start a predicted countdown, since its
    -- remaining is secret in combat. Drives "Buff time left <= N" (dump-before-expiry).
    if spec.auraGainTimers then
        P.auraWasActive = P.auraWasActive or {}
        for aid, dur in pairs(spec.auraGainTimers) do
            local act = API.IsAuraActive(aid)
            if act == true then
                if not P.auraWasActive[aid] then P.auraExpire[aid] = now + dur end
            elseif act == false then
                P.auraExpire[aid] = nil
            end
            P.auraWasActive[aid] = (act == true)
        end
    end

    -- GROUND souls (0-10): a simple running counter. OnCast bumps P.groundSouls UP by what a
    -- cast drops on the floor and resets it to 0 when you Reap/Cull/Eradicate (they sweep the
    -- ground). Here we just anchor it to the readable "souls on ground" boolean (none out ->
    -- 0) and clamp to the 10 cap (souls made at cap are auto-collected instead, so ground
    -- never exceeds 10). The collected count is still read (for the "Collected souls"
    -- condition) but does NOT drive ground.
    local collectedSouls, groundSouls
    if spec.soulTrack then
        local stk = spec.soulTrack
        local inForm = stk.formAura and API.IsAuraActive(stk.formAura) == true
        local cAura = (inForm and stk.countAuraForm) or stk.countAura
        collectedSouls = cAura and API.AuraStackCount(cAura) or nil   -- readable count (soulsHeld condition)
        local gActive = stk.groundAura and API.IsAuraActive(stk.groundAura)   -- souls on ground? (clean bool)
        P.groundSouls = P.groundSouls or 0
        if gActive == false then P.groundSouls = 0 end                -- nothing on the ground
        if P.groundSouls < 0 then P.groundSouls = 0 end
        if P.groundSouls > 10 then P.groundSouls = 10 end             -- cap: souls made at 10 are absorbed
        groundSouls = P.groundSouls
    end

    return {
        collectedSouls = collectedSouls,               -- Devourer: 0-50, read clean
        groundSouls    = groundSouls,                  -- Devourer: 0-10 predicted (nil = unknown)
        now       = now,
        mode      = mode,
        enemies   = enemies,
        execRange = self:InExecuteRange(),             -- latched flag (refreshed in Evaluate)
        maelstrom = P.maelstrom or 0,                  -- predicted (synced when readable)
        maelstromMax = P.maelstromMax or (spec and spec.maelstromMax) or 0,
        maelstromReadable = realMs ~= nil,
        runes     = spec.runeModel and (self:RuneCount()) or nil,   -- DK: runes ready (nil = unknown)
        -- DK: seconds until each recharging rune is back (same API as the per-rune read, so
        -- only while that read is trusted). nil -> look-ahead uses the per-GCD estimate.
        runeRecharge = (spec.runeModel and API.RuneRecharge
                        and not (P.runeLied and P.runeLied.cooldowns)) and API.RuneRecharge() or nil,
        freeSpend = P.freeSpend and true or false,     -- 4-set: next spender costs nothing
        superCharge = P.superCharge or 0,              -- Supercharger: predicted 0-2 (superchargeTrack)
        mote      = P.mote and true or false,
        skStacks  = P.skStacks or 0,
        fsActive  = fsActive,                          -- true/false/nil (real read)
        fsRemaining = (P.fsExpire or 0) > now and (P.fsExpire - now) or 0,
        lastCastKey = P.lastCastKey,                   -- for "previous cast" conditions
        lastCastID  = P.lastCast,
        predFlags   = P.predFlags,                      -- inferred booleans (e.g. rtbStage2)
        talent     = function(key) local id = spec.spells[key]; return id and API.IsKnown(id) end,
        ready      = function(key) local id = spec.spells[key]; return id and API.IsReady(id) end,
        auraActive = function(key) local id = spec.spells[key]; return id and API.IsAuraActive(id) end,
    }
end

--------------------------------------------------------------------------------
-- Evaluate: returns { title=, primary=, queue={} }
--------------------------------------------------------------------------------
Entry = function(spellID)
    local kb = PRIO.db.showKeybinds and API.Keybind(spellID) or ""
    -- Override spells (e.g. Moonlight Chakram on the Trueshot key) have no bind of their
    -- own -- fall back to the aliased spell's keybind so the queue still shows one.
    if (kb == nil or kb == "") and PRIO.db.showKeybinds and spec and spec.keybindAlias and spec.keybindAlias[spellID] then
        kb = API.Keybind(spec.keybindAlias[spellID]) or ""
    end
    -- Override DISPLAY: some abilities are re-skinned by a game spell override in certain
    -- windows (e.g. Ret's Judgment -> Hammer of Wrath during Avenging Wrath). When the spec
    -- opts in, resolve the currently-active override for the ICON + NAME only, so the shown
    -- ability matches the action bar -- while id stays the base spell so cooldown/charge/
    -- cast/flash logic all read the real ability.
    local dispID = spellID
    if spec and spec.overrideDisplay and C_Spell and C_Spell.GetOverrideSpell then
        local ok, ovr = pcall(C_Spell.GetOverrideSpell, spellID)
        if ok and ovr and ovr ~= spellID then dispID = ovr end
    end
    return {
        id      = spellID,
        texture = API.SpellTexture(dispID),
        name    = API.SpellName(dispID),
        keybind = kb,
    }
end

-- Read the currently-ACTIVE spell id for a base id. Some abilities are re-skinned by a
-- game spell override in certain windows (Ret's Judgment -> Hammer of Wrath during Avenging
-- Wrath), and the game tracks the live cooldown/charges on the OVERRIDE id, not the base --
-- so reads (IsReady/Charges/usable) must follow the override or they read the inactive
-- spell as "ready" forever. Gated by spec.overrideReads so only opted-in specs pay for it.
local function ReadSid(sid)
    if sid and spec and spec.overrideReads and C_Spell and C_Spell.GetOverrideSpell then
        local ok, ovr = pcall(C_Spell.GetOverrideSpell, sid)
        if ok and ovr and ovr ~= sid then return ovr end
    end
    return sid
end

-- An ACTION node (spec.actions[key]) is a spell-less instruction (e.g. "Switch Targets"):
-- always available, gated only on its condition, rendered as a texture + label overlay.
local function ActionEntry(actionKey)
    local a = (spec and spec.actions and spec.actions[actionKey]) or {}
    return {
        isAction  = true,
        actionKey = actionKey,
        texture   = a.texture or 134400,          -- fallback: question mark
        name      = a.label or actionKey,
        desaturate = a.desaturate and true or false,
        keybind   = "",
    }
end

-- Resolve an entry's spell to a spellID (custom entries store a number, built-in
-- entries store a spec.spells key).
function Engine:EntrySpellID(e)
    if type(e.spell) == "number" then return e.spell end
    return spec and spec.spells[e.spell]
end

--------------------------------------------------------------------------------
-- SEQUENCE FOLLOWER. A spec.sequences[id] = { start=, stop=, steps={ {spell=,cond=} } }
-- referenced by a priority entry { sequence = id }. When its START trigger fires (and the
-- entry is in the active list) the sequence OVERRIDES the priority and steps through the
-- fixed order as you cast (like the opener), until STOP, completion, or a rotational
-- deviation. start/stop may be a condition table OR a plain function returning a boolean.
--------------------------------------------------------------------------------
local function seqTrig(t, S)
    if t == nil then return false end
    if type(t) == "function" then return t() and true or false end
    return PRIO.Cond.Eval(t, S, nil) and true or false
end

-- Sequence definition: a user-authored one (db.customSequences) wins over the spec default.
function Engine:SeqDef(id)
    local cs = PRIO.db and PRIO.db.customSequences and spec and PRIO.db.customSequences[spec.key]
    if cs and cs[id] then return cs[id] end
    return spec and spec.sequences and spec.sequences[id]
end

-- The next SHOWABLE step at/after `from`: skip steps that are unknown / on cooldown /
-- unusable / whose per-step cond is false (e.g. Vengeful Retreat without Voidstep).
function Engine:SeqStep(seq, S, from)
    local i = from or 1
    while i <= #seq.steps do
        local st  = seq.steps[i]
        local sid = st.spell and spec.spells[st.spell]
        if sid and API.IsKnown(sid) and API.IsReady(sid) and API.IsUsable(sid)
           and (not st.cond or PRIO.Cond.Eval(st.cond, S, sid)) then
            return i, sid, st.spell
        end
        i = i + 1
    end
    return nil
end

-- Advance the active sequence on cast. Casting the current showable step -> step forward
-- (complete at the end). An OFF-sequence cast does NOT end it by default (that could be a
-- defensive / interrupt / off-GCD); it only aborts if seq.deviations is set, after that many
-- CONSECUTIVE off-sequence casts. (Other end triggers: completion, the stop condition, and
-- combat end -- P.seq is cleared on PLAYER_REGEN_ENABLED.)
function Engine:AdvanceSequence(key)
    local s = self.P.seq; if not s then return end
    local seq = self:SeqDef(s.id); if not seq then self.P.seq = nil; return end
    local i, _, stepKey = self:SeqStep(seq, self:CurrentState(), s.index)
    if not stepKey then self.P.seq = nil; return end
    if key == stepKey then
        s.index = i + 1
        s.dev = 0
        if s.index > #seq.steps then self.P.seq = nil end          -- completed
    elseif key and seq.deviations then
        s.dev = (s.dev or 0) + 1
        if s.dev >= seq.deviations then self.P.seq = nil end        -- too many off-sequence casts
    end
end

-- Build the primary + queue from the sequence starting at `index`.
function Engine:SeqBuild(seq, index, S, want)
    local startIdx = index
    -- Advance displayed step while the current step is in flight (reverts if cancelled).
    if PRIO.db.advanceWhileCasting ~= false then
        local castKey = self:InFlightCast()
        if castKey then
            local ci, _, stepKey = self:SeqStep(seq, S, startIdx)
            if ci and stepKey == castKey then
                if self:SeqStep(seq, S, ci + 1) then
                    startIdx = ci + 1
                else
                    -- Last step is in flight: keep P.seq alive (for cancel-revert)
                    -- and let Evaluate() fill the strip from post-sequence priority.
                    return { inFlightLast = true }
                end
            end
        end
    end
    local picks, i = {}, startIdx
    for _ = 1, want do
        local ni, sid = self:SeqStep(seq, S, i)
        if not ni then break end
        picks[#picks + 1] = Entry(sid)
        i = ni + 1
    end
    if #picks == 0 then return nil end
    return {
        title = (spec.label or "") .. "  \194\183  Sequence",
        picks = picks,
        primary = picks[1], queue = { unpack(picks, 2) },
        debug = { mode = "sequence", enemies = API.EnemyCount(), primary = picks[1].name },
    }
end

-- If a sequence is active (or a listed one should START now), drive it and return picks.
function Engine:SequenceDrive(list, S, want)
    local P = self.P
    if P.seq then
        local seq = self:SeqDef(P.seq.id)
        local inList = false
        if seq then for _, e in ipairs(list) do if e.sequence == P.seq.id then inList = true; break end end end
        if not seq or not inList or seqTrig(seq.stop, S) then
            P.seq = nil                                    -- left the list / stopped / gone
        else
            local r = self:SeqBuild(seq, P.seq.index, S, want)
            if r then return r end
            P.seq = nil                                    -- no castable steps left -> end
        end
    end
    for _, e in ipairs(list) do
        if e.sequence and not e.off then
            local seq = self:SeqDef(e.sequence)
            if seq and (not e.cond or PRIO.Cond.Eval(e.cond, S, nil))
               and seqTrig(seq.start, S) and self:SeqStep(seq, S, 1) then
                P.seq = { id = e.sequence, index = 1, dev = 0 }
                return self:SeqBuild(seq, 1, S, want)
            end
        end
    end
    return nil
end

-- The effective list for a spec/mode: the user's custom copy if present, else the
-- built-in default.
local function ActivePriorityVariant(s)
    if not (s and s.priorityVariants and s.activeHero) then return nil end
    local ok, key = pcall(s.activeHero)
    return ok and key or nil
end

local function BuiltInList(s, mode, variantKey)
    if variantKey and s.priorityByVariant and s.priorityByVariant[variantKey] then
        local lists = s.priorityByVariant[variantKey]
        return lists[mode] or lists.st
    end
    return s.priority[mode] or s.priority.st
end

function Engine:EffectiveList(specKey, mode, variantKey)
    local cp = PRIO.db.customPriorities
    local curSpec = spec and spec.key == specKey and spec or nil
    local activeVariant = variantKey or ActivePriorityVariant(curSpec)
    if activeVariant and cp and cp[specKey] and cp[specKey].variants
        and cp[specKey].variants[activeVariant] and cp[specKey].variants[activeVariant][mode] then
        return cp[specKey].variants[activeVariant][mode], true
    end
    if activeVariant and cp and cp[specKey] and cp[specKey][mode] then
        return cp[specKey][mode], true
    end
    if not activeVariant and cp and cp[specKey] and cp[specKey][mode] then
        return cp[specKey][mode], true
    end
    return BuiltInList(curSpec or spec, mode, activeVariant), false
end

-- Current evaluation state (for the condition editor's live status).
function Engine:CurrentState()
    if not spec then return nil end
    local enemies = API.EnemyCount()
    return BuildState(self, self:ResolveMode(enemies), enemies)
end

-- Is this ability allowed to appear more than once in the queue?
--   * a charge spell -> up to its charge count (current if readable, else max), OR
--   * a pure filler: NOT a charge spell, no resource cost, no base cooldown
--     (Lightning Bolt / Chain Lightning) -> repeats freely to fill slots.
local function Repeatable(sid)
    -- Spec-tracked charge spell: use the PREDICTED current charges (Lava Burst).
    local pc = Engine:PredictedCharges(sid)
    if pc then return pc > 1, math.max(1, pc) end

    local maxC, curC = API.Charges(sid)
    if maxC and maxC > 1 then
        -- Cap at the CURRENT charge count. That's secret in combat, so assume 1
        -- rather than max -- otherwise a 1-charge Lava Burst gets recommended
        -- maxCharges times. The primary re-evaluates each tick and stays correct.
        local limit = (curC and curC > 0) and curC or 1
        return limit > 1, limit
    end
    if spec and spec.fillers and spec.fillers[sid] then
        return true, nil                 -- spec-declared spammable filler
    end
    -- No-cooldown spells that can legitimately repeat in the look-ahead (a finisher right
    -- after a refund, back-to-back Shadowstrikes in a Dance) but are NOT safety-net fillers.
    -- Their own conditions still decide whether the next slot takes them again.
    if spec and spec.repeatable and spec.repeatable[sid] then
        return true, nil
    end
    return false                         -- single-use
end

-- Apply a cast's declared effects to the look-ahead sim: consume/grant auras,
-- and adjust the predicted Master of the Elements / Stormkeeper stacks. This lets
-- the queue reflect a beat ahead (Lava Burst eats Purging Flames, etc.).
-- Is a stack counter's talent taken? No `talent` on the entry -> always counts.
local function StackTalented(cfg)
    if not cfg.talent then return true end
    return API.IsTalentSelected(cfg.talent) or API.IsKnown(cfg.talent) or false
end

-- Advance a predicted stack table (P.stacks live, or the sim copy) for a cast `key`.
-- spec.stackTrack is keyed by the counter ID: gen = cast keys that add a stack (capped at
-- max), reset = cast keys that zero it. reset wins if a key is in both. An entry with a
-- `talent` only counts while that talent is taken (otherwise it holds 0). Returns true if
-- any counter changed, so the live caller can stamp the time (see SyncStacks).
function Engine:WindowState(sid, S)
    if not (S and S._simT and S._simT > 0) then return nil end
    local w = self.P and self.P.auraWindows and self.P.auraWindows[sid]
    if not w then return nil end
    local now = S.now or GetTime()
    local tf = now + S._simT
    if tf >= w.start and tf < w.stop then return true end
    if now >= w.start and now < w.stop and tf >= w.stop then return false end
    return nil
end

function Engine:AdvanceStacks(stacks, key, S)
    if not (spec and spec.stackTrack and key and stacks) then return false end
    local touched = false
    for counterID, cfg in pairs(spec.stackTrack) do
        local cap = (cfg.maxFn and cfg.maxFn()) or cfg.max or 99
        if not StackTalented(cfg) then
            stacks[counterID] = 0
        elseif cfg.delta then
            local nv = cfg.delta(stacks[counterID] or 0, key, S, cap)
            if nv ~= nil then
                stacks[counterID] = math.max(0, math.min(cap, nv))
                touched = true
            end
        else
            local isReset, isGen = false, false
            for _, k in ipairs(cfg.reset or {}) do if k == key then isReset = true; break end end
            if not isReset then
                for _, k in ipairs(cfg.gen or {}) do if k == key then isGen = true; break end end
            end
            if isReset then
                stacks[counterID] = 0; touched = true
            elseif isGen then
                stacks[counterID] = math.min(cap, (stacks[counterID] or 0) + 1); touched = true
            end
        end
    end
    return touched
end

-- Live correction of the predicted counters from the real buff: if the entry names an
-- `aura` that is tracked in the Cooldown Manager and that aura reads MISSING, the buff
-- is gone (expired, or consumed by something we didn't model), so the counter is 0.
-- A short grace after our own counted cast skips the read, because the Cooldown Viewer
-- can lag a tick behind the cast that just applied the buff. Untracked / unreadable ->
-- no correction (the cast-driven count stands). Also zeroes untalented counters, syncs
-- exact OOC counts, and snaps to max when a max-stack glow/aura is active.
function Engine:SyncStacks(now)
    if not (spec and spec.stackTrack) then return end
    local P = self.P
    P.stacks = P.stacks or {}
    P.stackTouched = P.stackTouched or {}
    for counterID, cfg in pairs(spec.stackTrack) do
        local cap = (cfg.maxFn and cfg.maxFn()) or cfg.max or 99
        if not StackTalented(cfg) then
            P.stacks[counterID] = 0
        else
            if cfg.aura and not InCombatLockdown() then
                local real = API.AuraStackCount(cfg.aura)
                if real ~= nil then P.stacks[counterID] = math.max(0, math.min(cap, real)) end
            end
            if cfg.maxGlow and API.SpellGlowing(cfg.maxGlow) then
                P.stacks[counterID] = cap
            elseif cfg.maxAura and API.IsAuraActive(cfg.maxAura) == true then
                P.stacks[counterID] = cap
            elseif cfg.aura and (P.stacks[counterID] or 0) > 0 and API.IsTracked(cfg.aura) then
                local grace = cfg.grace or 1.0
                if now - (P.stackTouched[counterID] or -1e9) > grace
                    and API.IsAuraActive(cfg.aura) == false then
                    P.stacks[counterID] = 0
                end
            end
        end
    end
end

--------------------------------------------------------------------------------
-- STACKS FROM MAX HEALTH (spec.healthStacks). Some talents tie max health to a buff's
-- stack count (Blood's Foul Bulwark: +1% max health per Bone Shield charge). Current
-- health is secret, but MAX health reads clean in combat -- so the count can be followed
-- through max-health CHANGES:
--   * one charge = one step of max / (100 + count): a +-1..maxStep integer number of
--     steps (within tolerance) is a stack change;
--   * anything else (Vampiric Blood +30%, Rallying Cry, a stamina proc, Fortitude) is a
--     foreign modifier: absorbed, count unchanged. The step is recomputed from the CURRENT
--     max, so it stays right while a multiplicative modifier is up.
--   * clean anchors re-seat the count: the aura reading cleanly ABSENT = 0, and each
--     cfg.anchors[aura] = n fires on that aura's FALLING edge (Ossuary dropping = 4).
-- Unknown until the first anchor; nil whenever it can't be trusted.
--   cfg = { aura, talent, max, maxStep, tol, anchors = { [auraID] = n } }
--------------------------------------------------------------------------------
local function HSState() Engine.P.hs = Engine.P.hs or { anchorPrev = {} }; return Engine.P.hs end

local function HSTalented(cfg)
    if not cfg.talent then return true end
    local t = API.IsTalentSelected(cfg.talent)
    if t == nil then t = API.IsKnown(cfg.talent) end
    return t and true or false
end

function Engine:HealthStacks(sid)
    local cfg = spec and spec.healthStacks
    if not (cfg and sid == cfg.aura) then return nil end
    if not HSTalented(cfg) then return nil end
    local h = self.P and self.P.hs
    return h and h.count or nil
end

-- Fold one max-health reading into the count. `m` must be a clean number.
-- Two step-size hypotheses, because a foreign modifier can stack either way:
--   A) multiplicative (step scales with it): prev / (100 + count)
--   B) additive (step stays 1% of the unbuffed base): the last CONFIRMED step size
-- The one landing closer to a whole number of charges (within tol) wins.
-- How big a GAIN may count as stacks right now. Large gains only come from our own casts
-- (Blood: Marrowrend +3, Death's Caress +2, DRW +5, and more while the rune weapon mirrors),
-- so without a recent gain cast only a small step counts -- a stamina proc can't pose as
-- charges. cfg: maxStep (no cast), castStep (<= castWindow s after a gainCasts cast),
-- boostStep (also while boostAura is up).
local function HSGainLimit(cfg, h)
    -- Inside the boost aura (Blood: Dancing Rune Weapon -- including weapons Dance of Midnight
    -- summons with no cast, possibly several at once, each copying Bone Shield gains), big
    -- gains count with or without a cast of ours.
    if cfg.boostAura and API.IsAuraActive(cfg.boostAura) == true then
        return cfg.boostStep or cfg.castStep or 5
    end
    local now = GetTime()
    local recent = h.gainCastAt and (now - h.gainCastAt) <= (cfg.castWindow or 1.0)
    if recent then return cfg.castStep or 5 end
    return cfg.maxStep or 2
end

local function HSApply(cfg, h, n, step)
    local newC = h.count + n
    if n < 0 then
        -- Consumed by melee (one charge per attack) -- unless this is the shield TIMING
        -- OUT: everything left gone at once (more than 2) or the predicted timer ran out.
        local rem = Engine:AuraRemaining(cfg.aura)
        local expiry = newC == 0 and (-n > 2 or (rem ~= nil and rem < 1))
        if not expiry then
            h.losses = h.losses or {}
            local now = GetTime()
            for _ = 1, -n do h.losses[#h.losses + 1] = now end
        end
    end
    if n > 0 and h.expect then h.expect.got = h.expect.got + n end
    h.count = newC; h.lastStackAt = GetTime()
    if step then h.unit = step end
end

-- Fold one max-health reading into the count. `m` must be a clean number.
-- Two step-size hypotheses, because a foreign modifier can stack either way:
--   A) multiplicative (step scales with it): prev / (100 + count)
--   B) additive (step stays 1% of the unbuffed base): the last CONFIRMED step size
-- The one landing closer to a whole number of charges (within tol) wins.
function Engine:HealthStacksObserve(m)
    local cfg = spec and spec.healthStacks
    if not (cfg and m) then return end
    local h = HSState()
    local prev = h.max
    h.max = m
    if h.expect and prev and m > prev then h.expect.rose = true end
    if prev == nil or m == prev or h.count == nil then return end
    local maxGain = math.max(cfg.boostStep or 0, cfg.castStep or 0, cfg.maxStep or 2)
    local maxLoss = cfg.maxLoss or 5
    local best, bestErr, bestStep
    for _, step in ipairs({ prev / (100 + h.count), h.unit }) do
        if step and step > 0 then
            local k = (m - prev) / step
            local n = (k >= 0) and math.floor(k + 0.5) or -math.floor(-k + 0.5)
            local err = math.abs(k - n)
            local c = h.count + n
            if n ~= 0 and n <= maxGain and -n <= maxLoss and err <= (cfg.tol or 0.3)
                and c >= 0 and c <= (cfg.max or 10) and (bestErr == nil or err < bestErr) then
                best, bestErr, bestStep = n, err, math.abs(m - prev) / math.abs(n)
            end
        end
    end
    if best and (best < 0 or best <= HSGainLimit(cfg, h)) then
        h.pending = nil
        HSApply(cfg, h, best, bestStep)
        return
    end
    if best then
        -- A big gain with no gain cast seen yet: the max-health event can beat the cast
        -- event by a frame. Hold it; the cast hook applies it if the cast lands in time.
        h.pending = { n = best, at = GetTime(), step = bestStep }
        return
    end
    -- Foreign modifier (or an unexplainable jump): keep the count, rebase on the new max.
    h.foreignAt = GetTime()
end

-- Cast hook: our own Bone Shield-gaining cast. Opens the big-gain window and applies a
-- gain the max-health event reported a moment early.
function Engine:HealthStacksOnCast(key)
    local cfg = spec and spec.healthStacks
    if not (cfg and cfg.gainCasts and key and cfg.gainCasts[key]) then return end
    Engine:HealthStacksGainEvent(key)
end

-- A Bone Shield gain source just happened (our cast, or the boost aura appearing): open the
-- big-gain window and apply a gain the max-health event reported a moment early.
function Engine:HealthStacksGainEvent(key)
    local cfg = spec and spec.healthStacks
    if not cfg then return end
    local h = HSState()
    h.gainCastAt, h.gainCastKey = GetTime(), key
    -- Cap inference: a generator with a FIXED yield (cfg.capYield) that then gains less than
    -- that means Bone Shield hit its cap. Judged once the window closes (UpdateHealthStacks).
    local want = cfg.capYield and cfg.capYield[key]
    if want then h.expect = { want = want, got = 0, at = GetTime(), rose = false } end
    local p = h.pending
    if p and h.count and (GetTime() - p.at) <= (cfg.pendingWindow or 0.5) and p.n <= HSGainLimit(cfg, h) then
        h.pending = nil
        HSApply(cfg, h, p.n, p.step)
    end
end

-- Charges consumed in the last `window` seconds (default cfg.lossWindow). nil = the count
-- isn't anchored (we can't tell a loss from noise yet).
function Engine:HealthStacksLost(sid, window)
    local cfg = spec and spec.healthStacks
    if not (cfg and sid == cfg.aura) or self:HealthStacks(sid) == nil then return nil end
    local h = self.P.hs
    window = window or cfg.lossWindow or 5
    local now, n, keep = GetTime(), 0, {}
    for _, t in ipairs(h.losses or {}) do
        if now - t <= 30 then keep[#keep + 1] = t end
        if now - t <= window then n = n + 1 end
    end
    h.losses = keep
    return n
end

-- Per-tick: read max health, apply the clean anchors.
-- LOW HEALTH latch: remember the last time Blizzard's low-health flash was showing, so a
-- pulsing/briefly-hidden flash still reads as "low" for a few seconds.
function Engine:UpdateLowHealth()
    if API.HealthPulseHook then API.HealthPulseHook() end
    local w = API.LowHealthWarning()
    if w == true then self.lowHealthAt = GetTime() end
    self.lowHealthReadable = (w ~= nil)
end

-- true while the flash is up or was up within `window` seconds; false when it can't be read.
function Engine:LowHealthRecent(window)
    if not self.lowHealthReadable then
        if API.LowHealthWarning() == nil then return false end
    end
    if API.LowHealthWarning() == true then self.lowHealthAt = GetTime(); return true end
    return self.lowHealthAt ~= nil and (GetTime() - self.lowHealthAt) <= (window or 3)
end

function Engine:UpdateHealthStacks()
    local cfg = spec and spec.healthStacks
    if not cfg then return end
    if not HSTalented(cfg) then self.P.hs = nil; return end
    local h = HSState()
    local m = API.MaxHealth and API.MaxHealth()
    if m then self:HealthStacksObserve(m) end
    if cfg.boostAura then
        local b = API.IsAuraActive(cfg.boostAura)
        if b == true and h.boostPrev ~= true then self:HealthStacksGainEvent("boost") end
        if b ~= nil then h.boostPrev = b end
    end
    -- Cap inference (see HealthStacksGainEvent): the window after a fixed-yield generator
    -- closed with less gain than it gives -> we're at the cap. With no count yet, only "no
    -- increase at all" says so (a partial gain can't be measured without a count).
    local e = h.expect
    if e and (GetTime() - e.at) > (cfg.capWindow or 1.0) then
        h.expect = nil
        if h.pending == nil then
            if h.count ~= nil and e.got < e.want then
                h.count = cfg.max or 12; h.anchoredAt = GetTime(); h.cappedAt = GetTime()
            elseif h.count == nil and not e.rose then
                h.count = cfg.max or 12; h.anchoredAt = GetTime(); h.cappedAt = GetTime()
                if h.max then h.unit = h.max / (100 + h.count) end
            end
        end
    end
    local up = API.IsAuraActive(cfg.aura)
    if up == false then
        h.count = 0; h.anchoredAt = GetTime()
        if h.max then h.unit = h.max / 100 end    -- unbuffed 1% step (if nothing foreign is up)
    end
    for aid, n in pairs(cfg.anchors or {}) do
        local a = API.IsAuraActive(aid)
        if h.anchorPrev[aid] == true and a == false and up == true then
            h.count = n; h.anchoredAt = GetTime()
        end
        if a ~= nil then h.anchorPrev[aid] = a end
    end
end

PRIO:On("UNIT_MAXHEALTH", function(unit)
    if unit ~= "player" then return end
    local m = API.MaxHealth and API.MaxHealth()
    if m then Engine:HealthStacksObserve(m) end
end)

local function ApplyEffects(sim, key, S)
    -- Predicted stacks advance for every cast, independent of spellEffects.
    if sim.stacks then Engine:AdvanceStacks(sim.stacks, key, S) end
    local sc = SuperchargeAfter(sim.superCharge, key)
    if sc then sim.superCharge = sc end
    local fx = spec and spec.spellEffects and key and spec.spellEffects[key]
    if not fx then return end
    if fx.consume then for _, a in ipairs(fx.consume) do sim.aura[a] = false end end
    if fx.grant   then for _, a in ipairs(fx.grant)   do sim.aura[a] = true  end end
    if fx.grantIf then
        for _, g in ipairs(fx.grantIf) do
            if not g.requires or API.IsTalentSelected(g.requires) then
                sim.aura[g.aura] = true
            end
        end
    end
    if fx.mote ~= nil then sim.mote = fx.mote end
    if fx.skSet ~= nil then sim.sk = fx.skSet end
    if fx.skDelta then sim.sk = math.max(0, (sim.sk or 0) + fx.skDelta) end
end

local function ResourceCost(key, sid, S)
    if spec and spec.ResourceCost then
        local ok, cost = pcall(spec.ResourceCost, spec, key, sid, S)
        if ok and type(cost) == "number" then return cost end
    end
    -- Only the cost of the SPEC'S resource -- so an Energy cost isn't compared to Combo
    -- Points (which would block finishers/Roll the Bones that cost Energy, not CP).
    return API.PowerCostAmount(sid, spec and spec.resource)
end

-- Spend an Energy spender's cost from the look-ahead floor (no regen -- conservative).
-- Approx Energy regenerated in one look-ahead slot (~1 GCD). For an energy spec the GCD
-- shortens with haste at nearly the same rate Energy regen rises, so per-GCD gain is
-- roughly the un-hasted rate (base * talent * bias) -- no haste term needed.
local function EnergyPerSlot(m)
    local r = m.regenPerSec or 10
    if m.regenTalents then
        for tid, frac in pairs(m.regenTalents) do if API.IsKnown(tid) then r = r * (1 + frac) end end
    end
    return r * (m.regenBias or 1)
end

-- Advance the look-ahead Energy one slot: spend this cast's cost AND add ~1 GCD of regen,
-- so a spender isn't permanently locked out for the rest of the queue.
local function ApplyEnergy(sim, key)
    if sim.energy == nil then return end
    local m = spec and spec.energyModel
    if not m then return end
    local cost = EnergyCostOf(m.costs and m.costs[key]) or 0
    local max  = (Engine.P and Engine.P.energyMax) or 150
    sim.energy = math.max(0, math.min(max, sim.energy - cost + EnergyPerSlot(m)))
end

-- Death Knight runes ready, from spec.runeModel. GOAL: read them directly, like combo points
-- / Chi. Two direct reads exist (API.RuneReads): the per-rune GetRuneCooldown ready flags
-- ("cooldowns") and UnitPower(Runes) ("power"). One of them read 6/6 with every rune down in
-- 12.1, so each is checked against the spells: a rune spender reports "on cooldown" (GCD
-- excluded, clean in combat) when you can't pay it, so the probes {1-rune, 2-rune spender}
-- PROVE 0 or 1 exactly and "2+" otherwise. A direct read that DISAGREES with a proven 0/1
-- for longer than RUNE_LIE_GRACE is marked lying (P.runeLied[path] = when) and dropped. The
-- grace absorbs the frame or two where a rune lands and the spell cooldown catches up a beat
-- later (seen in-game: the honest per-rune read got flagged on one such blip). A flagged read
-- is trusted again after RUNE_LIE_FORGIVE seconds of agreeing. UnitPower(Runes) reads a flat
-- 6 in 12.1, so it disagrees continuously and stays dropped. First honest read wins
-- (cooldowns, then power); with none, the probe value stands.
-- Returns count, source ("cooldowns" | "power" | "probes") or nil.
local RUNE_LIE_GRACE, RUNE_LIE_FORGIVE = 0.5, 3
function Engine:RuneCount()
    local m = spec and spec.runeModel
    if not m then return nil end
    self.P = self.P or {}
    local P = self.P
    P.runeLied = P.runeLied or {}            -- path -> time it was flagged
    P.runeMismatch = P.runeMismatch or {}    -- path -> time the current disagreement began
    P.runeAgree = P.runeAgree or {}          -- path -> time the current agreement began
    local now = GetTime()
    local power, cds
    if API.RuneReads then power, cds = API.RuneReads()
    elseif API.Runes then local n, src = API.Runes(); if src == "power" then power = n else cds = n end end
    local reads = { { "cooldowns", cds }, { "power", power } }

    local floor, top
    if m.probes and m.probes[1] then
        floor, top = 0, 0
        for _, p in ipairs(m.probes) do
            local c = p.cost or 1
            if c > top then top = c end
            -- Read through the ACTIVE override (ReadSid): during Vampiric Strike / Gift of the
            -- San'layn the Heart Strike button IS Vampiric Strike, and base Heart Strike can
            -- read "on cooldown" with a rune in hand -- which wrongly branded the honest
            -- per-rune read a liar in-game. Same for Marrowrend -> Exterminate.
            if c > floor and API.IsReady(ReadSid(p.spell)) == true then floor = c end
        end
        for _, r in ipairs(reads) do
            local name, n = r[1], r[2]
            if n ~= nil then
                -- Contradiction: the probes PROVE an exact 0/1 and the read differs, or they
                -- prove 2+ and the read claims fewer.
                local bad = (floor < top and n ~= floor) or (floor >= top and n < top)
                if bad then
                    P.runeAgree[name] = nil
                    P.runeMismatch[name] = P.runeMismatch[name] or now
                    if now - P.runeMismatch[name] > RUNE_LIE_GRACE then P.runeLied[name] = now end
                else
                    P.runeMismatch[name] = nil
                    P.runeAgree[name] = P.runeAgree[name] or now
                    if P.runeLied[name] and now - P.runeAgree[name] >= RUNE_LIE_FORGIVE then
                        P.runeLied[name] = nil                -- agreed long enough: trust again
                    end
                end
            end
        end
    end
    for _, r in ipairs(reads) do
        local name, n = r[1], r[2]
        -- Skip a read that's lying OR disagreeing right now (inside the grace): for that
        -- moment the probes' proven value is the safer answer; the read isn't flagged yet.
        if n ~= nil and not P.runeLied[name] and not P.runeMismatch[name] then
            -- Honest so far. Below the probe ceiling it must match exactly (checked above);
            -- at/above it, it can't claim less than the probes prove.
            if not top or n >= math.min(floor, top) then return n, name end
        end
    end
    if top then return (floor < top) and floor or top, "probes" end
    return nil
end

-- Death Knight runes in the look-ahead (spec.runeModel): spend the pick's rune cost, then
-- credit the regen of one queue slot (fractional -- the gate floors it). Nil-safe: inert
-- when runes are unreadable or the spec has no model.
local function RuneCost(key)
    local m = spec and spec.runeModel
    local c = m and m.costs and key and m.costs[key]
    if type(c) == "function" then local ok, v = pcall(c); c = ok and v or nil end
    return tonumber(c) or 0
end

-- One GCD of sim time (hasted, floored at 0.75s), for the rune recharge timeline.
local function SimGCD(m)
    local h = (API.Haste and API.Haste()) or 0
    return math.max(0.75, (m.gcd or 1.5) / (1 + h / 100))
end

-- One GCD of sim time for specs without a rune model (same haste formula).
local function SlotGCD()
    local m = spec and spec.runeModel
    return SimGCD(m or {})
end

-- Advance the look-ahead CLOCK (sim.t = seconds from now at which the next slot is judged).
-- With a real rune timeline ApplyRunes already stepped runeElapsed by one GCD; follow it.
local function AdvanceClock(sim)
    if sim.runeRecharge and sim.runeElapsed then sim.t = sim.runeElapsed
    else sim.t = (sim.t or 0) + SlotGCD() end
end

local function ApplyRunes(sim, key)
    if sim.runes == nil then return end
    local m = spec and spec.runeModel
    if not m then return end
    local back
    if sim.runeRecharge then
        -- EXACT: advance one GCD and add the recharging runes that land inside it (read from
        -- GetRuneCooldown). Runes spent inside the look-ahead take ~10s to return -- beyond
        -- its horizon -- so they're simply not credited.
        local t0 = sim.runeElapsed or 0
        local t1 = t0 + SimGCD(m)
        back = 0
        for _, r in ipairs(sim.runeRecharge) do
            if r > t0 and r <= t1 then back = back + 1 end
        end
        sim.runeElapsed = t1
    else
        -- ESTIMATE: flat per-GCD regen (haste-neutral: it speeds regen AND the GCD).
        back = m.perSlot or 0
    end
    sim.runes = math.max(0, math.min(m.max or 6, sim.runes - RuneCost(key) + back))
end

local function ApplyResourceDelta(sim, key, sid, S)
    if not (spec and spec.ResourceDelta and sim.resource ~= nil) then return end
    S.maelstrom = sim.resource
    local ok, delta = pcall(spec.ResourceDelta, spec, key, sid, S)
    if ok and type(delta) == "number" then
        local cap = S.maelstromMax or (spec and spec.maelstromMax) or 150
        sim.resource = math.max(0, math.min(cap, sim.resource + delta))
    end
end

-- The spec spell the player is currently hard-casting or channeling (nil if instant
-- / not casting / not a rotational spell). Instants never appear here, so this only
-- fires for casts that actually occupy time -- exactly when we want the primary to
-- advance past the spell already in flight. Resolves the cast to a spec KEY by ID
-- first, then by base/override ID, then by name (Farseer/Echo variants can report a
-- spellID that isn't the spec's canonical one).
-- Inside a spec.lockout window? Armed on the lockout cast (see UNIT_SPELLCAST_SUCCEEDED).
-- If the lockout's aura is tracked in the Cooldown Manager, it ends the moment that aura
-- reads gone (after a short grace for the viewer to catch up); otherwise the timer runs out.
function Engine:InLockout(now)
    local lo = spec and spec.lockout
    if not lo then return false end
    now = now or GetTime()
    local P = self.P
    if now >= (P.lockoutUntil or 0) then return false end
    if lo.aura and API.IsTracked(lo.aura) and now - (P.lockoutStart or now) > (lo.grace or 0.5)
        and API.IsAuraActive(lo.aura) == false then
        P.lockoutUntil = 0
        return false
    end
    return true
end

function Engine:InFlightCast()
    local name, _, _, _, _, _, _, _, spellID = UnitCastingInfo("player")
    if type(spellID) ~= "number" then
        name, _, _, _, _, _, _, spellID = UnitChannelInfo("player")
    end
    if type(spellID) ~= "number" then return nil, nil, nil end

    local key = idToKey[spellID]
    if not key and C_Spell and C_Spell.GetBaseSpell then
        local ok, base = pcall(C_Spell.GetBaseSpell, spellID)
        if ok and base then key = idToKey[base] end
    end
    if not key and spec then                      -- last resort: match by name
        for k, sid in pairs(spec.spells) do
            if API.SpellName(sid) == name then key = k; break end
        end
    end
    return key, spellID, name
end

function Engine:Evaluate()
    if not spec then return nil end

    -- Opener: play the hardcoded sequence until it completes, times out, or the
    -- player deviates. When fewer than `want` steps remain, keep them as a prefix
    -- so the normal priority walk below fills the remaining queue slots seamlessly.
    local prefix = nil
    if self.openerActive and InCombatLockdown() then
        -- In combat, a stalled opener aborts after 15s. Out of combat we hold it (pre-pull).
        if GetTime() - (self.openerStart or 0) > 15 then self.openerActive = false end
    end
    if self.openerActive then self:SkipOpenerSteps() end
    local openerSeq = self:ActiveOpener()
    if self.openerActive and openerSeq then
        local want2 = 1 + (PRIO.db.numQueue or 3)
        local startIdx = self.openerIndex
        local advancedInFlight = false
        -- Advance the displayed opener step while the current step is in flight;
        -- if the player cancels the cast, InFlightCast() clears and it reverts cleanly.
        if PRIO.db.advanceWhileCasting ~= false then
            local castKey = self:InFlightCast()
            if castKey and castKey == openerSeq[startIdx] then
                startIdx = startIdx + 1
                advancedInFlight = true
            end
        end
        local opPicks, n = {}, 0
        for i = startIdx, #openerSeq do
            if n >= want2 then break end
            local sid = spec.spells[openerSeq[i]]
            -- Only show steps that are known AND currently castable.
            if sid and API.IsKnown(sid) and API.IsReady(sid) then n = n + 1; opPicks[n] = Entry(sid) end
        end
        if n >= want2 then
            return {
                specLabel = spec.label or "", modeLabel = "Opener", isOpener = true,
                title = (spec.label or "") .. "  \194\183  Opener",
                primary = opPicks[1], queue = { unpack(opPicks, 2) },
                debug = { mode = "opener", enemies = API.EnemyCount(), primary = opPicks[1].name },
            }
        elseif n > 0 then
            prefix = { picks = opPicks, modeLabel = "Opener", isOpener = true, debugMode = "opener" }
        elseif not advancedInFlight then
            self.openerActive = false
        end
    end

    local enemies = API.EnemyCount()
    local mode    = self:ResolveMode(enemies)
    -- Execute overlay: refresh the latch, then swap to the mode's execute variant
    -- (st -> st_execute, aoe -> aoe_execute) while we're in execute range.
    self:UpdateExecuteRange()
    -- Correct cast-predicted stack counters from the real buff BEFORE the state and the
    -- look-ahead copy them, so both the primary and the queue start from the same count.
    self:SyncStacks(GetTime())
    self:UpdateHealthStacks()
    self:UpdateLowHealth()
    local exMode = spec.executeMode and spec.executeMode[mode]
    if exMode and self:InExecuteRange() then mode = exMode end
    -- Phase overlay (generic): swap to the mode's phase variant (st -> st_meta, aoe ->
    -- aoe_meta) while spec.phaseActive() is true -- e.g. Devourer's Void Metamorphosis form.
    local phMode = spec.phaseMode and spec.phaseMode[mode]
    if phMode and spec.phaseActive and spec.phaseActive() then mode = phMode end
    local list    = self:EffectiveList(spec.key, mode)
    local S        = BuildState(self, mode, enemies)
    local db       = PRIO.db
    local want     = 1 + (db.numQueue or 3)
    self:UpdateCharges(S.now)
    self:UpdateEnergy(S.now)

    -- Boss plan overlay (Encounter planner): S.bossManaged = cooldowns the active plan
    -- owns (suppressed from the normal walk), S.bossInject = the cooldown to force as the
    -- primary right now (its trigger window is open and it's castable). Both nil when no
    -- plan is active -> the engine behaves exactly as without the module.
    if PRIO.Encounter and PRIO.Encounter.Resolve then
        local ok, managed, inject = pcall(PRIO.Encounter.Resolve, PRIO.Encounter, spec)
        if ok then S.bossManaged, S.bossInject = managed, inject end
    end

    -- Sequence follower: if a listed sequence is active or its start trigger fires, it
    -- drives the rotation (strict fixed order) until its stop trigger / completion.
    -- When fewer than `want` steps remain, keep them as a prefix so the priority walk
    -- fills the tail slots with what comes right after the sequence finishes.
    if not prefix then
        local seqPick = self:SequenceDrive(list, S, want)
        if seqPick and not seqPick.inFlightLast then
            if seqPick.picks and #seqPick.picks >= want then return seqPick end
            if seqPick.picks and #seqPick.picks > 0 then
                prefix = { picks = seqPick.picks, modeLabel = "Sequence", debugMode = "sequence" }
            end
        end
    end

    -- Simple, predictable model: walk the list top-to-bottom, take the first entry
    -- that evaluates true as the pick, then EXCLUDE that row and walk again for the
    -- next -- unless the ability is repeatable (charges left, or a no-cooldown
    -- filler), in which case its row stays eligible.
    local picks = {}
    local usedRow, usedCharges, usedSpell = {}, {}, {}
    -- Cast-triggered cooldown RESETS (spec.cdResets): when an earlier queue pick resets a
    -- target's cooldown, force it ready again for later slots. The sim has no virtual-CD
    -- timer -- it gates on live IsReady -- so this override is how a reset shows up in the
    -- queue (e.g. Devourer Void Ray resetting Reap). Inert unless the spec defines cdResets.
    local simReady = {}

    -- Look-ahead sim: aura overrides + predicted buffs advanced as we pick, so each
    -- queue slot evaluates against the state AFTER the earlier picks "cast".
    local realMote, realSk = S.mote, S.skStacks   -- for the debug window (S is mutated below)
    local sim = {
        aura = {}, mote = S.mote, sk = S.skStacks, resource = S.maelstrom,
        energy = self:EnergyEstimate(),   -- % * max (tracks to cap) or checkpoint floor; spent as we pick
        runes = S.runes,                  -- DK runes ready (nil = unreadable -> no rune gate)
        runeRecharge = S.runeRecharge, runeElapsed = 0,   -- DK: real recharge timeline (nil = estimate)
        lastCastKey = S.lastCastKey, lastCastID = S.lastCastID,
        stacks = {},   -- predicted buff-stack counters, advanced per simulated cast
        superCharge = S.superCharge,   -- Supercharger count, advanced per simulated finisher
    }
    if Engine.P.stacks then for k, v in pairs(Engine.P.stacks) do sim.stacks[k] = v end end
    S._sim = sim.aura
    S._simStacks = sim.stacks
    S._simUsedCharges = usedCharges   -- charges spent earlier in this look-ahead (chargesFull)
    local simPickedSids = {}
    S._simPickedSids = simPickedSids
    -- Max-health Bone Shield count for the look-ahead (nil = unknown -> conditions fail closed).
    local hsCfg = spec.healthStacks
    S._simHS = hsCfg and self:HealthStacks(hsCfg.aura) or nil
    -- Melee loss rate (charges/sec) measured over the last 5s, eaten per queued GCD.
    local hsLossRate = 0
    if S._simHS ~= nil then
        local lost = self:HealthStacksLost(hsCfg.aura, 5)
        hsLossRate = (lost or 0) / 5
    end
    local function AdvanceHS(key)
        if S._simHS == nil then return end
        local y = hsCfg.capYield and key and hsCfg.capYield[key]
        local v = S._simHS + (y or 0) - hsLossRate * SlotGCD()
        S._simHS = math.max(0, math.min(hsCfg.max or 12, v))
    end
    local simCastKeys = {}   -- spec keys 'cast' earlier in this look-ahead (in-flight cast + picked slots)

    -- If the player is mid-cast, treat that cast as already committed: fold its
    -- effects into the sim (so MotE/aura assumptions carry) and exclude it, so the
    -- PRIMARY advances to the next GCD instead of repeating the spell in flight.
    -- While a cast/channel is in flight (e.g. Bladestorm), EVERY spell reports "not
    -- usable" for the duration -- so we relax the usable gate below and predict the
    -- next actions from cooldowns + conditions instead of collapsing to the filler.
    local castingNow = false
    local clipChannelSid = nil
    if PRIO.db.advanceWhileCasting ~= false then
        local castKey, castSid = self:InFlightCast()
        if castKey and castSid then
            castingNow = true
            simCastKeys[castKey] = true
            ApplyEffects(sim, castKey, S)
            -- A CHANNEL (Fists of Fury, Celestial Conduit) pays its Chi/Energy at channel
            -- START, so the live resource read already reflects it -- re-applying the cost
            -- here double-spent it, starved every spender in the look-ahead, and left Tiger
            -- Palm as the only candidate (the "TP, TP, TP" queue). A hard CAST pays on
            -- completion, so its cost is still folded in.
            local chanSid
            if UnitChannelInfo then _, _, _, _, _, _, _, chanSid = UnitChannelInfo("player") end
            local isChannel = chanSid ~= nil
            if isChannel and spec.clippableChannels and spec.clippableChannels[chanSid] then
                clipChannelSid = chanSid
            end
            if not isChannel then
                ApplyResourceDelta(sim, castKey, castSid, S)
                ApplyEnergy(sim, castKey)
                ApplyRunes(sim, castKey)
            end
            AdvanceClock(sim)   -- the in-flight cast occupies the first GCD of the look-ahead
            sim.lastCastKey, sim.lastCastID = castKey, castSid
            local rep, maxC = Repeatable(castSid)
            if maxC then
                usedCharges[castSid] = (usedCharges[castSid] or 0) + 1   -- one charge spent
            elseif not rep then
                usedSpell[castSid] = true                                -- don't re-show it
            end
        end
    end

    -- Lockout (Bladestorm): nothing reports usable and no channel is reported, so do what
    -- the channel path does -- skip the usable gate, judge by cooldowns + conditions, and
    -- don't re-show the lockout spell itself.
    if not castingNow and PRIO.db.advanceWhileCasting ~= false and self:InLockout(S.now) then
        castingNow = true
        local lsid = spec.spells[spec.lockout.key]
        if lsid then usedSpell[lsid] = true end
    end

    -- Test one list row as a candidate. HARD gates (known, charges, dup, cooldown, usable,
    -- Chi affordability, the row's own condition) are ALWAYS enforced -- we never suggest a
    -- button that can't be pressed or whose condition is false. The two SOFT gates -- Combo
    -- Strikes and the Energy PREDICTION -- are relaxed only in a fallback pass (relaxSoft),
    -- used when the strict walk can't fill a slot. Combo is a preference and the Energy
    -- gate is a guess, so relaxing them to avoid a blank beats leaving the queue short;
    -- Chi and cooldown are real, so they never relax.
    local curSlot = 1   -- queue slot being filled (1 = primary); set by the fill loop below
    -- "Coming up" primary (spec.timeAwareQueue): when NOTHING is castable now, slot 1 is judged
    -- at the time the first thing frees up (a rune / charge / cooldown returning) -- like a
    -- queued slot -- and shown dimmed, instead of an empty strip or an unrelated fallback.
    local comingUp = false
    local skipClipOnSlot1 = false
    local function QueuedLike() return curSlot > 1 or comingUp end
    local runesNow = sim.runes   -- live rune count (sim.runes is mutated per slot)
    sim.t = sim.t or 0
    local function tryCandidate(i, relaxSoft)
        local e   = list[i]
        -- Action node (e.g. "Switch Targets"): no spell, always available (off CD),
        -- gated only on its condition. Shown once (marked used in the pick loop).
        if e.action then
            if e.off or usedRow[i] then return nil end
            if not PRIO.Cond.Eval(e.cond, S, nil) then return nil end
            return { action = e.action, i = i }
        end
        local sid = self:EntrySpellID(e)
        -- Advance past a clippable filler channel (e.g. Mind Flay) on slot 1 when opted in,
        -- so the primary progresses to the next ready or coming-up ability instead of
        -- repeating the filler you are already channeling.
        if skipClipOnSlot1 and curSlot == 1 and sid == clipChannelSid then return nil end
        -- Known-check may follow a spec alias: an override spell (Ret's Hammer of Wrath 24275)
        -- can read not-known outside its window, so check the aliased base (Judgment) instead.
        local knownSid = (spec and spec.knownAlias and spec.knownAlias[sid]) or sid
        if not (sid and not e.off and API.IsKnown(knownSid)) then return nil end
        -- Reads (cooldown/charges/usable) follow the active override when the spec opts in.
        local readSid = ReadSid(sid)
        -- Boss-plan suppression: a cooldown the active encounter plan owns is removed from
        -- the normal walk entirely -- it only returns via the plan's scheduled injection.
        if S.bossManaged and S.bossManaged[sid] then return nil end
        local rep, maxC = Repeatable(readSid)
        if maxC and (usedCharges[sid] or 0) >= maxC then return nil end   -- charges spent
        if usedSpell[sid] and not rep and not maxC then return nil end    -- single-use, already picked
        -- Combo Strikes (Windwalker mastery): never cast the same ability twice in a row.
        if not relaxSoft and spec.comboStrikes and sim.lastCastKey and idToKey[sid] == sim.lastCastKey then
            return nil
        end

        local ready = e.ignoreCD or simReady[sid] or API.IsReady(readSid)
        -- TIME-AWARE look-ahead (spec.timeAwareQueue): a queued slot is sim.t seconds out, so
        -- judge cooldowns and charges AT THAT TIME, not "right now". A cooldown / next charge
        -- that finishes by then is ready; a charge spell can't be picked more times than it
        -- will HAVE charges by then (it used to re-pick a 1-charge Blood Boil every slot).
        local timeQueued = spec.timeAwareQueue and QueuedLike()
        if timeQueued then
            local t = (sim.t or 0) + 0.05
            if maxC then
                local c = ChargeCount(readSid)
                if c ~= nil then
                    local avail = c
                    local rem = self:ChargeTimeRemaining(readSid)
                    if c < maxC and rem and rem <= t then
                        avail = avail + 1
                        local key = idToKey[readSid]
                        local cfg = key and spec.chargeTrack and spec.chargeTrack[key]
                        local dur = cfg and EffRecharge(cfg, self.P.charges[key]) or nil
                        if dur and dur > 0 then avail = avail + math.floor((t - rem) / dur) end
                    end
                    avail = math.min(maxC, avail)
                    if (usedCharges[sid] or 0) >= avail then return nil end
                    if avail > 0 then ready = true end
                end
            elseif not ready then
                local rem = self:CooldownRemaining(readSid)
                if rem and rem <= t then ready = true end
                -- Rune-locked, no real cooldown (Heart Strike / Marrowrend read "on cooldown"
                -- while you can't pay the runes): ready once the SIMULATED runes cover it.
                local key = idToKey[sid]
                local ro = spec.runeModel and spec.runeModel.runeOnly
                if not ready and ro and key and ro[key] and sim.runes ~= nil
                    and math.floor(sim.runes + 1e-6) >= RuneCost(key) then
                    ready = true
                end
            end
        end
        -- Primary-resource affordability gate.
        if ready and spec.affordGate and spec.affordGate[idToKey[sid]] then
            -- Preferred: the game's own insufficient-power flag. It reads CLEAN in combat
            -- even when the resource bar is secret (like Maelstrom), so it's EXACT with no
            -- prediction drift, and a proc-free cast reads as affordable automatically.
            --   true  -> can't afford it: withhold.
            --   false -> affordable: show.
            --   nil   -> the game hid the flag: fall back to the predicted-resource gate
            --            (below) so we never spam a spender we can't afford.
            local ip = API.InsufficientPower(sid)
            local hasResModel = S.maelstromReadable or spec.maelstromGen or spec.resourceAnchors or spec.ResourceDelta
            if timeQueued and hasResModel then
                -- A queued slot is in the FUTURE: the live flag describes now, before the picks
                -- ahead of it spent or built anything. Judge it on the simulated resource
                -- (anchored to the live flag at the start, then advanced per pick).
                local cost = ResourceCost(idToKey[sid], sid, S)
                if cost and cost > 0 and (S.maelstrom == nil or S.maelstrom < cost) then ready = false end
            elseif ip == true and (not QueuedLike() or not hasResModel) then
                -- Live flag = "can I press it NOW": governs slot 1, and also queued slots when
                -- the spec does not simulate this resource (e.g. Shadow Insanity).
                ready = false
            elseif (ip == nil or ip == true) and (API.HasPowerCost(sid) or spec.ResourceCost) then
                local cost = ResourceCost(idToKey[sid], sid, S)
                if cost and S.freeSpend and spec.freeSpendGlow and spec.freeSpendGlow[idToKey[sid]] then
                    cost = 0
                end
                if cost and S.maelstrom < cost then ready = false end
            end
        elseif ready and (S.maelstromReadable or spec.gatePredictedResource)
           and (API.HasPowerCost(sid) or spec.ResourceCost) then
            -- Fallback for specs without a clean insufficient-power read: gate on the
            -- resource value -- exact when it reads clean (Chi, Combo Points), else the
            -- predicted value (spec.gatePredictedResource). Specs that fail open on a
            -- secret resource (Arms rage) set neither and are unchanged.
            local cost = ResourceCost(idToKey[sid], sid, S)
            -- 4-set free spender: a proc has zeroed this spender's cost (read from the CDM
            -- glow), so don't withhold it for lack of the resource.
            if cost and S.freeSpend and spec.freeSpendGlow and spec.freeSpendGlow[idToKey[sid]] then
                cost = 0
            end
            -- FINISHERS spend ALL combo points and are castable at ANY amount >=1, but the
            -- game reports their cost as the MAX -- so the gate would withhold them below max
            -- and override the user's own combo-point condition. Clamp to the true minimum (1)
            -- so a "Dispatch at >=5 CP" line fires at 5, while 0 CP still (correctly) blocks it.
            if cost and spec.finishers and spec.finishers[idToKey[sid]] then cost = 1 end
            if cost and S.maelstrom < cost then ready = false end
        end
        -- Energy prediction gate (soft): the bar is secret, so this is a dead-reckoned
        -- guess -- enforce it strictly, but relax it in the fallback rather than blank.
        if ready and not relaxSoft and sim.energy ~= nil then
            local em = spec.energyModel and spec.energyModel.costs and spec.energyModel.costs[idToKey[sid]]
            local ecost = EnergyCostOf(em)
            if ecost and sim.energy < ecost then ready = false end
        end
        -- Rune look-ahead gate (soft, QUEUED slots only): the primary is already exact via
        -- the live usable flag (which also knows a Crimson Scourge DnD is free); later slots
        -- check the simulated rune count so the strip doesn't stack spenders on one rune.
        -- Time-aware specs keep it HARD (never relaxed): with repeatable rune spenders, a
        -- relaxed gate would stack Heart Strikes on runes that don't exist.
        if ready and (not relaxSoft or spec.timeAwareQueue) and QueuedLike() and sim.runes ~= nil then
            local rc = RuneCost(idToKey[sid])
            if rc > 0 and math.floor(sim.runes + 1e-6) < rc then ready = false end
        end
        if not ready then return nil end                                  -- hard: cooldown/resource
        -- Usability is a hard gate normally, but during a channel it's false for
        -- everything -- so skip it then and predict the post-channel action.
        -- Usability is a hard gate. Specs that OPT IN (spec.softPowerUsable, e.g. Outlaw)
        -- treat "unusable only because of insufficient power" as still recommendable -- the
        -- resource is a fast-regen secondary (Energy) you'll have in a moment. Every other
        -- spec keeps the strict check, so a spender that needs a BUILT resource (Maelstrom,
        -- Holy Power, ...) is correctly withheld until you can afford it.
        local usableFn = spec.softPowerUsable and API.UsableOrNoPower or API.IsUsable
        local usableNow = castingNow or usableFn(readSid)
        if not usableNow and timeQueued then
            -- Unusable NOW only for lack of resources (no runes / no Runic Power)? A queued slot
            -- is judged at sim.t: allow it when the SIMULATED runes and RP cover it then (rune
            -- returns credited, RP from runes spent earlier in the queue). Strict -- never
            -- relaxed -- because the live flag already said no. Anything else stays unusable.
            local key = idToKey[sid]
            local rc = RuneCost(key)
            local ro = spec.runeModel and spec.runeModel.runeOnly
            local runeShort = rc > 0 and ((runesNow ~= nil and math.floor(runesNow + 1e-6) < rc)
                or (ro and key and ro[key] and not API.IsReady(readSid)))
            if runeShort or API.UsableOrNoPower(readSid) then
                local ok = true
                if rc > 0 and (sim.runes == nil or math.floor(sim.runes + 1e-6) < rc) then ok = false end
                local cost = (API.HasPowerCost(sid) or spec.ResourceCost) and ResourceCost(key, sid, S) or 0
                if cost and cost > 0 and (sim.resource == nil or sim.resource < cost) then ok = false end
                if ok then usableNow = true end
            end
        end
        if not usableNow then
            -- "Just cast" awareness: the LIVE usable flag can't know that a pick earlier in this
            -- queue changes it (Whirling Dragon Punch becomes usable once Rising Sun Kick / Fists
            -- are on cooldown). spec.usableAfter[key] = { EnablerKey = true, ... } lets a QUEUED
            -- slot pass when one of its enablers was simulated-cast in this look-ahead; the row's
            -- own condition still has to hold (e.g. the other enabler really is on cooldown).
            local ua = curSlot > 1 and spec.usableAfter and spec.usableAfter[idToKey[sid]]
            local enabled = false
            if ua then for k in pairs(ua) do if simCastKeys[k] then enabled = true; break end end end
            if not enabled then return nil end
        end
        -- The reverse of usableAfter: spec.unusableWhile[key] = auraID -- the game makes this
        -- ability unusable while that aura is up (Shadow Dance can't be cast during Shadow
        -- Dance). The live usable gate above already knows; this tells the LOOK-AHEAD, so a
        -- banked second charge doesn't queue right behind the first.
        local uw = spec.unusableWhile and spec.unusableWhile[idToKey[sid]]
        if uw and S._sim and S._sim[uw] then return nil end
        if not PRIO.Cond.Eval(e.cond, S, sid) then return nil end
        return { sid = sid, i = i, rep = rep, maxC = maxC }
    end

    -- Opener / Sequence tail-fill: seed picks[1..k] with the remaining fixed steps
    -- and fold their effects/cooldowns/charges into `sim`, so slots k+1..want show
    -- what comes next in the normal priority once the opener or sequence completes.
    local startSlot, bossPlanActive = 1, false
    if prefix then
        for _, pe in ipairs(prefix.picks) do
            picks[#picks + 1] = pe
            local psid = pe.id
            local pk = psid and idToKey[psid]
            if pk then
                ApplyEffects(sim, pk, S)
                ApplyResourceDelta(sim, pk, psid, S)
                ApplyEnergy(sim, pk)
                ApplyRunes(sim, pk)
                AdvanceClock(sim)
                AdvanceHS(pk)
                sim.lastCastKey, sim.lastCastID = pk, psid
                simCastKeys[pk] = true
            end
            if psid then
                simPickedSids[psid] = true
                local rep, maxC = Repeatable(ReadSid(psid))
                if maxC then
                    usedCharges[psid] = (usedCharges[psid] or 0) + 1
                elseif not rep then
                    usedSpell[psid] = true
                end
            end
        end
        startSlot = #picks + 1
    else
        -- Boss-plan injection: a triggered, castable cooldown claims the PRIMARY slot; the
        -- normal walk then fills the rest (managed cooldowns still suppressed). Unlike the
        -- opener it doesn't take over the whole strip. On-cooldown drift -> not injected here
        -- (Resolve already gates on ready) and it stays suppressed, so the rotation flows.
        local injectSid = S.bossInject
        if injectSid and API.IsKnown(injectSid) and API.IsReady(injectSid) and API.IsUsable(injectSid) then
            local e = Entry(injectSid); e.bossPlan = true
            picks[1] = e
            local ik = idToKey[injectSid]
            if ik then
                ApplyEffects(sim, ik, S); ApplyResourceDelta(sim, ik, injectSid, S); ApplyEnergy(sim, ik); ApplyRunes(sim, ik)
                AdvanceClock(sim)
                sim.lastCastKey, sim.lastCastID = ik, injectSid
            end
            usedSpell[injectSid] = true
            startSlot, bossPlanActive = 2, true
        end
    end

    for slot = startSlot, want do
        curSlot = slot
        S._slot = slot
        S._simT = sim.t or 0
        S.mote        = sim.mote and true or false
        S.skStacks    = sim.sk or 0
        S.maelstrom   = sim.resource or S.maelstrom
        S.superCharge = sim.superCharge or 0
        S.runes       = sim.runes
        S.lastCastKey = sim.lastCastKey
        S.lastCastID  = sim.lastCastID
        skipClipOnSlot1 = (slot == 1 and clipChannelSid ~= nil and spec.advanceClippable == true)
        local pick
        -- Strict pass first; if nothing qualifies, a fallback pass relaxes only the soft
        -- gates (Combo Strikes, Energy prediction) so the queue still fills a castable
        -- ability instead of going short.
        for _, relaxSoft in ipairs({ false, true }) do
            for i = 1, #list do
                if not usedRow[i] then
                    pick = tryCandidate(i, relaxSoft)
                    if pick then break end
                end
            end
            if pick then break end
        end
        -- Starved primary (spec.timeAwareQueue): nothing castable NOW. Find the first moment
        -- something frees up (a rune returning, a charge, a cooldown -- within 4s) and judge
        -- slot 1 there, like a queued slot. The pick is shown dimmed ("coming up").
        local cameUp = false
        if not pick and slot == 1 and spec.timeAwareQueue then
            local times, seen = {}, {}
            local function addT(t)
                if t and t > 0 and t <= 4 then
                    local k = math.floor(t * 100 + 0.5)
                    if not seen[k] then seen[k] = true; times[#times + 1] = t end
                end
            end
            for _, r in ipairs(sim.runeRecharge or {}) do addT(r) end
            for i = 1, #list do
                local lsid = list[i].spell and self:EntrySpellID(list[i])
                if lsid and not list[i].off then
                    local rs = ReadSid(lsid)
                    local rem = self:ChargeTimeRemaining(rs)
                    if rem == nil and not API.IsReady(rs) then rem = self:CooldownRemaining(rs) end
                    addT(rem)
                end
            end
            if sim.runeRecharge == nil and runesNow ~= nil then
                addT(1.0); addT(2.0); addT(3.0)              -- no rune timeline: probe a few steps
            end
            table.sort(times)
            local t0Runes, t0Elapsed = sim.runes, sim.runeElapsed
            comingUp = true
            for _, t in ipairs(times) do
                sim.t, sim.runeElapsed = t, t
                if runesNow ~= nil then
                    local back = 0
                    if sim.runeRecharge then
                        for _, r in ipairs(sim.runeRecharge) do if r <= t then back = back + 1 end end
                    else
                        back = math.floor(t / SlotGCD() * ((spec.runeModel and spec.runeModel.perSlot) or 0))
                    end
                    sim.runes = math.min((spec.runeModel and spec.runeModel.max) or 6, runesNow + back)
                    S.runes = sim.runes
                end
                for _, relaxSoft in ipairs({ false, true }) do
                    for i = 1, #list do
                        if not usedRow[i] then
                            pick = tryCandidate(i, relaxSoft)
                            if pick then break end
                        end
                    end
                    if pick then break end
                end
                if pick then cameUp = true; break end
            end
            comingUp = false
            if not pick then
                sim.t, sim.runes, sim.runeElapsed = 0, t0Runes, t0Elapsed
                S.runes = sim.runes
            end
        end
        -- Safety fallback: if skipping the active clippable channel left slot 1 empty
        -- (nothing else ready or coming up within 4s), fall back to the filler itself.
        if not pick and skipClipOnSlot1 then
            skipClipOnSlot1 = false
            for _, relaxSoft in ipairs({ false, true }) do
                for i = 1, #list do
                    if not usedRow[i] then
                        pick = tryCandidate(i, relaxSoft)
                        if pick then break end
                    end
                end
                if pick then break end
            end
        end
        skipClipOnSlot1 = false
        if not pick then break end
        if pick.action then
            -- Action node (Switch Targets): render its icon/label, mark it shown once; it
            -- doesn't advance the look-ahead (it's an instruction, not a cast).
            picks[slot] = ActionEntry(pick.action)
            usedRow[pick.i] = true
        else
        picks[slot] = Entry(pick.sid)
        -- Proc flash: does this cast fire empowered/instant in the current state?
        local fkey = idToKey[pick.sid]
        local fcond = spec.flash and fkey and spec.flash[fkey]
        picks[slot].flash = fcond and PRIO.Cond.Eval(fcond, S, pick.sid) or false
        -- Clippable filler channel (e.g. plain Mind Flay): when something higher-priority
        -- is READY now and claims slot 1 mid-channel, drop the channel swipe and flash.
        -- (If it's only coming up on cooldown, leave flash off so Display shows its CD swipe.)
        if slot == 1 and clipChannelSid and pick.sid ~= clipChannelSid
            and not cameUp and API.IsReady(ReadSid(pick.sid)) ~= false then
            picks[slot].clipChannel = true
            picks[slot].flash = true
        end
        -- Can't afford it right now? The game's insufficient-power flag reads clean even
        -- when the resource bar is secret (Focus/Maelstrom). Flag it so the display can
        -- desaturate the icon -- shown but dimmed until you have the resource.
        picks[slot].noResource = (API.InsufficientPower(pick.sid) == true)
        -- Not castable RIGHT NOW? Queue look-ahead can surface an ability that's still on
        -- cooldown (it becomes ready after the earlier picks). Flag it (real cooldown read,
        -- not the sim) so the display can dim it -- "coming up, not up yet". The primary is
        -- hard-gated castable, so this is only ever true on the queued slots.
        picks[slot].notReady = (API.IsReady(ReadSid(pick.sid)) == false)
        if cameUp then
            -- Starved primary: nothing is castable yet -- always shown dimmed.
            picks[slot].comingUp = true
            if not (picks[slot].noResource or picks[slot].notReady) then picks[slot].notReady = true end
        end
        ApplyEffects(sim, fkey, S)                          -- advance the look-ahead
        ApplyResourceDelta(sim, fkey, pick.sid, S)
        ApplyEnergy(sim, fkey)                              -- spend the Energy floor
        ApplyRunes(sim, fkey)                               -- spend runes, credit one slot of regen
        AdvanceClock(sim)                                   -- the next slot is one GCD later
        AdvanceHS(fkey)                                     -- Bone Shield: + yield, - melee
        sim.lastCastKey, sim.lastCastID = fkey, pick.sid    -- "this slot cast" for the next
        if fkey then simCastKeys[fkey] = true end
        simPickedSids[pick.sid] = true
        -- Cast-triggered cooldown resets: make each (talent-enabled) target ready for the
        -- rest of the queue and clear its single-use dedup so it can be picked again.
        local resets = spec.cdResets and fkey and spec.cdResets[fkey]
        if resets then
            for _, r in ipairs(resets) do
                if (not r.talent) or API.IsTalentSelected(r.talent) then
                    local tsid = r.target and spec.spells and spec.spells[r.target]
                    if tsid then
                        simReady[tsid] = true
                        usedSpell[tsid] = nil
                        for ri = 1, #list do
                            if self:EntrySpellID(list[ri]) == tsid then usedRow[ri] = false end
                        end
                    end
                end
            end
        end
        if pick.maxC then                                   -- charge spell
            usedCharges[pick.sid] = (usedCharges[pick.sid] or 0) + 1
            if (usedCharges[pick.sid]) >= pick.maxC then usedRow[pick.i] = true end
        elseif not pick.rep then                            -- single-use
            usedRow[pick.i] = true
            usedSpell[pick.sid] = true                      -- and not again via another row
        end                                                 -- filler -> leave eligible
        end
    end
    S._sim = nil
    S._simStacks = nil
    S._simUsedCharges = nil
    S._simPickedSids = nil
    S._simHS = nil
    S._slot = nil

    -- Safety net: never go blank in combat. If nothing qualified (e.g. a custom
    -- list with no valid filler), show a known filler, else any known spell.
    if #picks == 0 then
        local fb
        for i = 1, #list do
            local e = list[i]
            local sid = self:EntrySpellID(e)
            if sid and not e.off and API.IsKnown(sid) then
                fb = fb or sid
                if spec.fillers and spec.fillers[sid] then
                    fb = sid; break     -- prefer a declared filler
                end
            end
        end
        if fb then
            picks[1] = Entry(fb)
            -- It's a placeholder, not a castable pick: carry the same dim flags the walk
            -- sets, so an unaffordable/cooling-down filler shows desaturated, not as "Now".
            picks[1].noResource = (API.InsufficientPower(fb) == true)
            picks[1].notReady   = (API.IsReady(ReadSid(fb)) == false)
        end
    end

    if #picks == 0 then return nil end

    -- ALERTS: advisory nudges for decisions PRIO can't make for you (e.g. Keep It
    -- Rolling is ready and we've CONFIRMED a good roll, but only you can see whether
    -- it's a stage 3 / Jackpot worth extending). Each spec.alert = { when=<cond>, text,
    -- spell }; evaluated against the live state. Conditions should use live signals
    -- (cooldown/buff/predicted flags), not the look-ahead resource which S now holds.
    local alerts
    if spec.alerts and PRIO.db.showAlerts ~= false then
        for _, a in ipairs(spec.alerts) do
            if a.when == nil or PRIO.Cond.Eval(a.when, S, nil) then
                alerts = alerts or {}
                local sid = a.spell and spec.spells[a.spell]
                alerts[#alerts + 1] = {
                    text = a.text,
                    texture = sid and API.SpellTexture(sid) or nil,
                    keybind = sid and API.Keybind(sid) or nil,
                }
            end
        end
    end

    local modeLabel = (prefix and prefix.modeLabel)
        or (bossPlanActive and "Boss plan")
        or (MODE_LABEL[mode] or mode)
    return {
        specLabel = spec.label or "",
        modeLabel = modeLabel,
        isOpener  = (prefix and prefix.isOpener) or nil,
        bossPlan  = bossPlanActive or nil,
        title     = (spec.label or "") .. "  \194\183  " .. modeLabel,
        primary   = picks[1],
        queue     = { unpack(picks, 2) },
        alerts    = alerts,
        debug     = {
            mode        = (prefix and prefix.debugMode) or mode,
            enemies     = enemies,
            maelstrom   = S.maelstrom,
            maelstromMax = S.maelstromMax,
            mote        = realMote,
            skStacks    = realSk,
            fsActive    = S.fsActive,
            fsRemaining = S.fsRemaining,
            primary     = picks[1] and picks[1].name or "-",
        },
    }
end
