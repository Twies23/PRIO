-- Setup.lua --------------------------------------------------------------------
-- A per-spec first-time setup checklist. Shows what the active spec needs for PRIO
-- to read the game correctly (nameplates, tracked auras, optional pandemic alerts),
-- with a LIVE status per item so the user watches each turn green as they fix it.
-- Auto-opens once per spec; re-openable with /prio setup.
--------------------------------------------------------------------------------

local ADDON, PRIO = ...
local API = PRIO.API
local UI  = PRIO.UI
local C   = UI.C
local Setup = {}
PRIO.Setup = Setup

Setup.confirmed = {}          -- [spell] = true once a pandemic window is seen this session
local win, body, elapsed, introFS = nil, nil, 0, nil
local rows, pool, builtKey = {}, {}, nil
local cpool, heads = {}, {}   -- compact column rows; column-header fontstrings
local mpool = {}              -- macro rows (icon + name + note + Copy button)

--------------------------------------------------------------------------------
-- Auto-derive the auras the rotation ACTUALLY gates on, so the checklist can never
-- silently miss one. We collect the spell IDs from every aura-PRESENCE clause across
-- all of the spec's priority lists (every hero variant + mode), its alerts, and any
-- named presets those reference. Cooldown / charge / glow / predicted clauses need no
-- Cooldown-Manager tracking, so they're intentionally excluded.
--------------------------------------------------------------------------------
local AURA_CLAUSES = {
    buffActive = true, buffMissing = true, refreshable = true,
    stacksMin = true, stacksMax = true, stacksEq = true,
    auraRemainMin = true, auraRemainMax = true,
}

local function presetClause(spec, t)
    local key = type(t) == "string" and t:match("^preset:(.+)$")
    if not (key and spec.condPresets) then return nil end
    for _, p in ipairs(spec.condPresets) do if p.key == key then return p.clause end end
    return nil
end

local function collectFromCond(cond, out, spec, depth)
    depth = depth or 0
    if type(cond) ~= "table" or depth > 8 then return end
    if cond.clauses then
        for _, c in ipairs(cond.clauses) do collectFromCond(c, out, spec, depth + 1) end
        return
    end
    local t = cond.type
    if type(t) == "string" and t:find("^preset:") then
        collectFromCond(presetClause(spec, t), out, spec, depth + 1)
    elseif t and AURA_CLAUSES[t] and type(cond.spell) == "number" then
        out.auras[cond.spell] = true
    elseif (t == "glowing" or t == "notGlowing") and type(cond.spell) == "number" then
        out.glows[cond.spell] = true   -- proc-glow reads need the spell's overlay to register
    end
end

-- Returns { auras = <set>, glows = <set> }: auras the rotation reads via buff tracking, and
-- spells whose proc GLOW it reads (those need the spell present for the overlay to light up).
local function requiredSpells(spec)
    local out = { auras = {}, glows = {} }
    if not spec then return out end
    local function walk(list)
        if type(list) ~= "table" then return end
        for _, e in ipairs(list) do collectFromCond(e.cond, out, spec) end
    end
    if spec.priorityByVariant then
        for _, lists in pairs(spec.priorityByVariant) do
            for _, list in pairs(lists) do walk(list) end
        end
    elseif type(spec.priority) == "table" then
        for _, list in pairs(spec.priority) do walk(list) end
    end
    if spec.alerts then
        for _, a in ipairs(spec.alerts) do collectFromCond(a.when, out, spec) end
    end
    -- Also the player's CUSTOM lists, so a custom condition on an untracked buff is caught.
    local cp = PRIO.db and PRIO.db.customPriorities and PRIO.db.customPriorities[spec.key]
    if type(cp) == "table" then
        for k, v in pairs(cp) do
            if k == "variants" and type(v) == "table" then
                for _, lists in pairs(v) do
                    if type(lists) == "table" then for _, l in pairs(lists) do walk(l) end end
                end
            elseif type(v) == "table" then
                walk(v)
            end
        end
    end
    return out
end

-- Distinct rotational abilities, in order of first appearance across the spec's lists.
-- Recommended (not required) for the Cooldown Manager's cooldown display -- PRIO reads
-- cooldowns DIRECTLY (GetSpellCooldown), so these don't have to be tracked for it to work.
local function priorityAbilities(spec)
    local out, seen = {}, {}
    if not spec then return out end
    local function walk(list)
        if type(list) ~= "table" then return end
        for _, e in ipairs(list) do
            local id = (type(e.spell) == "number") and e.spell or (spec.spells and spec.spells[e.spell])
            if id and not seen[id] then seen[id] = true; out[#out + 1] = id end
        end
    end
    if spec.priorityByVariant then
        local v = spec.priorityVariants and spec.priorityVariants[1] and spec.priorityVariants[1].key
        local lists = v and spec.priorityByVariant[v]
        if lists then walk(lists.st); walk(lists.aoe); walk(lists.cleave) end
    elseif type(spec.priority) == "table" then
        walk(spec.priority.st); walk(spec.priority.aoe); walk(spec.priority.cleave)
    end
    return out
end

--------------------------------------------------------------------------------
-- The setup model: GENERAL checks + two columns.
--   * Abilities (recommended): add to the Cooldown Manager's Essential / Utility so your
--     cooldowns show. Not required by PRIO -- it reads cooldowns directly.
--   * Auras (required): PRIO reads these from the Cooldown Manager's buff tracking, so they
--     MUST be added there or it can't see them in combat. Derived from the real conditions.
--------------------------------------------------------------------------------
local function modelFor(spec)
    local general = {
        { kind = "cdm", label = "Cooldown Manager active",
          hint = "PRIO reads your buffs from Blizzard's Cooldown Manager -- without it, it's blind to them in combat. Enable it in Edit Mode." },
        { kind = "nameplates", label = "Enemy nameplates",
          hint = "Needed to count targets for AoE -- PRIO turns these on for you." },
    }
    local abilities, auras = {}, {}
    if spec then
        if spec.setup then
            for _, it in ipairs(spec.setup) do
                if it.kind == "audioLine" then general[#general + 1] = it end
            end
        end
        local req = requiredSpells(spec)

        -- Abilities column. Priority spells (recommended, for your cooldown display), plus
        -- glow-driving spells marked REQUIRED -- PRIO reads their proc glow, which only lights
        -- up when the spell is present, so those must be added.
        local seenAb = {}
        local function addAbility(id)
            if seenAb[id] then return end
            -- Abilities the Cooldown Manager doesn't offer at all (spec.cdmUnavailable) can't
            -- be added, so listing them would leave a dot that can never turn green. Glow
            -- reads still need the spell, so a glow-driving one is kept regardless.
            if spec.cdmUnavailable and spec.cdmUnavailable[id] and not req.glows[id] then return end
            local nm = API.SpellName(id)
            if not (nm and nm ~= "") then return end
            seenAb[id] = true
            local glow = req.glows[id]
            abilities[#abilities + 1] = { kind = "ability", spell = id, required = glow,
                label = nm .. (glow and " (glow)" or "") }
        end
        for _, id in ipairs(priorityAbilities(spec)) do addAbility(id) end
        for id in pairs(req.glows) do addAbility(id) end   -- ensure glow spells appear even if not a priority ability

        -- Auras column (required). spec.setup entries flagged optional (e.g. a 4-set buff)
        -- stay amber, not red, when untracked.
        local handOpt = {}
        if spec.setup then
            for _, it in ipairs(spec.setup) do
                if it.kind == "trackedAura" and it.spell and it.optional then handOpt[it.spell] = true end
            end
        end
        -- Auras a spec lists in its own setup (e.g. a tier-set proc it reads directly)
        -- appear even when no list condition references them.
        if spec.setup then
            for _, it in ipairs(spec.setup) do
                if it.kind == "trackedAura" and it.spell then req.auras[it.spell] = true end
            end
        end
        local ids = {}
        for id in pairs(req.auras) do ids[#ids + 1] = id end
        table.sort(ids)
        for _, id in ipairs(ids) do
            local nm = API.SpellName(id)
            if nm and nm ~= "" then
                local opt = handOpt[id]
                auras[#auras + 1] = { kind = "trackedAura", spell = id, optional = opt,
                    label = nm .. (opt and " (optional)" or "") }
            end
        end
    end
    return general, abilities, auras
end

-- Returns "ok" / "bad" / "warn" and a short status word.
local function statusOf(it)
    if it.kind == "cdm" then
        local ok, t = pcall(API.EnumerateTracked)
        return (ok and type(t) == "table" and #t > 0) and "ok" or "bad"
    elseif it.kind == "nameplates" then
        return API.NameplatesEnabled() and "ok" or "bad"
    elseif it.kind == "trackedAura" then
        if API.IsTracked(it.spell) then return "ok" end
        return it.optional and "warn" or "bad"
    elseif it.kind == "ability" then
        if API.IsTracked(it.spell) then return "ok" end
        return it.required and "bad" or "warn"   -- glow-driving abilities are required
    elseif it.kind == "pandemic" then
        if API.InPandemic and API.InPandemic(it.spell) == true then Setup.confirmed[it.spell] = true end
        return Setup.confirmed[it.spell] and "ok" or "warn"
    elseif it.kind == "audioLine" then
        local cur = API.PowerLineThreshold and API.PowerLineThreshold(it.power)
        if cur and cur == (it.target or 20) then return "ok" end
        return it.optional and "warn" or "bad"
    elseif it.kind == "info" then
        return "info"
    end
    return "warn"
end

local STATE = {
    ok   = { txt = "Ready",         col = { 0.047, 0.824, 0.616 } },
    bad  = { txt = "Action needed", col = { 0.88,  0.41,  0.35  } },
    warn = { txt = "Optional",      col = { 0.878, 0.627, 0.227 } },
    info = { txt = "Automatic",     col = { 0.62,  0.72,  0.82  } },
}

--------------------------------------------------------------------------------
-- Row pool (rebuilt when the spec changes)
--------------------------------------------------------------------------------
local function acquireRow()
    for _, f in ipairs(pool) do if not f._used then f._used = true; f:Show(); return f end end
    local f = CreateFrame("Frame", nil, body)
    f:SetSize(452, 44)
    f.dot = UI.Solid(f, "ARTWORK", C.accent); f.dot:SetSize(10, 10)
    f.dot:SetPoint("TOPLEFT", 2, -6)
    f.name = UI.Font(f, 14, C.head);  f.name:SetPoint("TOPLEFT", 22, -3)
    f.state = UI.Font(f, 12, C.muted); f.state:SetPoint("TOPRIGHT", -2, -4); f.state:SetJustifyH("RIGHT")
    local b = CreateFrame("Button", nil, f)
    b:SetSize(72, 20); b:SetPoint("TOPRIGHT", -2, -2)
    local bg = UI.Solid(b, "BACKGROUND", C.accent, 0.16); bg:SetAllPoints()
    local t = UI.Font(b, 11.5, C.accent); t:SetPoint("CENTER"); t:SetText("Fix")
    b:SetScript("OnEnter", function() bg:SetColorTexture(C.accent[1], C.accent[2], C.accent[3], 0.30) end)
    b:SetScript("OnLeave", function() bg:SetColorTexture(C.accent[1], C.accent[2], C.accent[3], 0.16) end)
    b._text = t
    b:Hide()
    f.fix = b
    f.hint = UI.Font(f, 11.5, C.muted); f.hint:SetPoint("TOPLEFT", 22, -22)
    f.hint:SetWidth(430); f.hint:SetJustifyH("LEFT"); f.hint:SetWordWrap(true)
    f._used = true
    pool[#pool + 1] = f
    return f
end

-- Compact row for the columns: status dot + single-line name (colour carries status).
local function acquireCompact()
    for _, f in ipairs(cpool) do if not f._used then f._used = true; f:Show(); return f end end
    local f = CreateFrame("Frame", nil, body)
    f:SetSize(220, 20)
    f.dot = UI.Solid(f, "ARTWORK", C.accent); f.dot:SetSize(9, 9); f.dot:SetPoint("LEFT", 2, 0)
    f.name = UI.Font(f, 12.5, C.text); f.name:SetPoint("LEFT", 18, 0)
    f.name:SetPoint("RIGHT", f, "RIGHT", -2, 0); f.name:SetJustifyH("LEFT")
    f._used = true; cpool[#cpool + 1] = f
    return f
end

-- Macro row: spell icon, macro name, one-line note, and a Copy button that opens the
-- shared copy box with the body selected (addons can't write the clipboard -- Ctrl+C).
local function acquireMacroRow()
    for _, f in ipairs(mpool) do if not f._used then f._used = true; f:Show(); return f end end
    local f = CreateFrame("Frame", nil, body)
    f:SetSize(452, 34)
    f.icon = f:CreateTexture(nil, "ARTWORK"); f.icon:SetSize(26, 26); f.icon:SetPoint("LEFT", 2, 0)
    f.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    f.name = UI.Font(f, 13, C.head); f.name:SetPoint("TOPLEFT", 36, -1)
    f.note = UI.Font(f, 11, C.muted); f.note:SetPoint("TOPLEFT", 36, -18)
    f.note:SetPoint("RIGHT", f, "RIGHT", -84, 0); f.note:SetJustifyH("LEFT"); f.note:SetWordWrap(false)
    local b = CreateFrame("Button", nil, f)
    b:SetSize(72, 24); b:SetPoint("RIGHT", -2, 0)
    local bg = UI.Solid(b, "BACKGROUND", C.accent, 0.16); bg:SetAllPoints()
    local t = UI.Font(b, 12.5, C.accent); t:SetPoint("CENTER"); t:SetText("Copy")
    b:SetScript("OnEnter", function() bg:SetColorTexture(C.accent[1], C.accent[2], C.accent[3], 0.30) end)
    b:SetScript("OnLeave", function() bg:SetColorTexture(C.accent[1], C.accent[2], C.accent[3], 0.16) end)
    b:SetScript("OnClick", function()
        local m = f._macro
        if m then UI.CopyBox("Macro: " .. (m.name or "?"), "Ctrl+C to copy, then paste into a new macro (/macro)", m.body or "") end
    end)
    f.copy = b
    f._used = true; mpool[#mpool + 1] = f
    return f
end

local function acquireHeader()
    for _, h in ipairs(heads) do if not h._used then h._used = true; h:Show(); return h end end
    local h = UI.Font(body, 12, C.accent); h:SetJustifyH("LEFT"); h:SetWidth(230); h:SetWordWrap(true)
    h._used = true; heads[#heads + 1] = h
    return h
end

function Setup:Rebuild(spec)
    for _, f in ipairs(pool) do f._used = false; f:Hide() end
    for _, f in ipairs(cpool) do f._used = false; f:Hide() end
    for _, h in ipairs(heads) do h._used = false; h:Hide() end
    for _, f in ipairs(mpool) do f._used = false; f._macro = nil; f:Hide() end
    wipe(rows)

    local general, abilities, auras = modelFor(spec)

    -- General checks (full-width rows with hints). Start below the (2-3 line) intro.
    local y = 74 + math.ceil((introFS and introFS:GetStringHeight()) or 40) + 14
    for _, it in ipairs(general) do
        local r = acquireRow()
        r:ClearAllPoints(); r:SetPoint("TOPLEFT", 22, -y)
        r.name:SetText(it.label or "?"); r.hint:SetText(it.hint or "")
        local hintH = (it.hint and it.hint ~= "") and math.ceil(r.hint:GetStringHeight() or 0) or 0
        local rowH = math.max(34, 22 + hintH + 8)
        r:SetSize(452, rowH)
        rows[#rows + 1] = { frame = r, item = it }
        y = y + rowH + 6
    end

    -- Two columns: Abilities (left) | Auras (right).
    y = y + 8
    local LX, RX = 22, 262
    local ha = acquireHeader(); ha:SetWidth(230); ha:ClearAllPoints(); ha:SetPoint("TOPLEFT", LX, -y)
    ha:SetText("Ability cooldowns \226\128\148 validation\n(check they're in Essential / Utility)")
    local hb = acquireHeader(); hb:SetWidth(230); hb:ClearAllPoints(); hb:SetPoint("TOPLEFT", RX, -y)
    hb:SetText("Auras to add to your Cooldown Manager\n(Tracked Buffs) \226\128\148 required")
    y = y + 34

    local colY = { y, y }
    local function addCol(colIndex, x, item)
        local r = acquireCompact()
        r:ClearAllPoints(); r:SetPoint("TOPLEFT", x, -colY[colIndex])
        r.name:SetText(item.label or "?")
        rows[#rows + 1] = { frame = r, item = item }
        colY[colIndex] = colY[colIndex] + 22
    end
    for _, a in ipairs(abilities) do addCol(1, LX, a) end
    for _, a in ipairs(auras) do addCol(2, RX, a) end
    y = math.max(colY[1], colY[2])

    -- Recommended macros (spec.macros): full-width rows with a Copy button each.
    if spec and spec.macros and #spec.macros > 0 then
        y = y + 12
        local hm = acquireHeader(); hm:SetWidth(452); hm:ClearAllPoints(); hm:SetPoint("TOPLEFT", LX, -y)
        hm:SetText("Recommended macros \226\128\148 click Copy, then Ctrl+C")
        y = y + 22
        for _, m in ipairs(spec.macros) do
            local r = acquireMacroRow()
            r._macro = m
            r:ClearAllPoints(); r:SetPoint("TOPLEFT", LX, -y)
            r.icon:SetTexture(m.icon and API.SpellTexture(m.icon) or 134400)
            r.name:SetText(m.name or "?")
            r.note:SetText(m.note or "")
            y = y + 38
        end
    end

    builtKey = spec and spec.key or "none"
    if win then win:SetHeight(y + 58) end
end

function Setup:Build()
    if win then return end
    win = UI.Window("PRIOSetup", 500, 400, "PRIO  Setup", "Get this spec reading the game correctly")
    win:SetFrameStrata("DIALOG")
    body = CreateFrame("Frame", nil, win); body:SetAllPoints(win)

    local intro = UI.Font(body, 12.5, C.muted)
    intro:SetPoint("TOPLEFT", 22, -68); intro:SetPoint("RIGHT", body, "RIGHT", -22, 0)
    intro:SetJustifyH("LEFT"); intro:SetWordWrap(true)
    intro:SetText("Each dot turns green once it's set. Add the spells below to your Cooldown Manager (Edit Mode). |cffe0685aAuras are required|r -- PRIO reads them from buff tracking. |cffe0a03aAbilities are recommended|r for your cooldown display. Default lists assume the current meta talent build for your spec.")
    introFS = intro

    -- Footer buttons.
    local function mkButton(text, w, onClick, filled)
        local b = CreateFrame("Button", nil, win)
        b:SetSize(w, 28)
        local col = filled and C.accent or C.control
        local a0 = filled and 0.16 or 0.10
        local bg = UI.Solid(b, "BACKGROUND", col, a0); bg:SetAllPoints()
        local t = UI.Font(b, 13, filled and C.accent or C.text); t:SetPoint("CENTER"); t:SetText(text)
        b:SetScript("OnEnter", function() bg:SetColorTexture(col[1], col[2], col[3], a0 + 0.14) end)
        b:SetScript("OnLeave", function() bg:SetColorTexture(col[1], col[2], col[3], a0) end)
        b:SetScript("OnClick", onClick)
        return b
    end

    local apply = mkButton("Apply recommended settings", 210, function()
        PRIO:ApplyPreset("Recommended")
    end, true)
    local custom = mkButton("Customize\226\128\166", 120, function()
        if PRIO.Options then PRIO.Options:Toggle() end
    end)
    local done = mkButton("Done", 90, function() win:Hide() end)

    apply:SetPoint("BOTTOMLEFT", 22, 16)
    done:SetPoint("BOTTOMRIGHT", -22, 16)
    custom:SetPoint("RIGHT", done, "LEFT", -10, 0)

    win:SetScript("OnUpdate", function(_, dt2)
        elapsed = elapsed + dt2
        if elapsed >= 0.2 then elapsed = 0; Setup:Update() end
    end)
end

function Setup:Update()
    if not (win and win:IsShown()) then return end
    pcall(API.RefreshTracked)   -- re-scan the Cooldown Manager so dots update live as you edit it
    local specID = API.GetSpecID()
    local spec = specID and PRIO.specs and PRIO.specs[specID]
    if (spec and spec.key or "none") ~= builtKey then self:Rebuild(spec) end
    for _, row in ipairs(rows) do
        local stKey = statusOf(row.item)
        local st = STATE[stKey] or STATE.warn
        row.frame.dot:SetColorTexture(st.col[1], st.col[2], st.col[3], 1)
        if row.frame.fix then
            local it = row.item
            if it.kind == "audioLine" and stKey ~= "ok" and PRIO.AudioSetup then
                row.frame.fix._text:SetText("Fix")
                row.frame.fix:SetScript("OnClick", function()
                    PRIO:AudioSetup(it.target or 20)
                    Setup:Update()
                end)
                row.frame.fix:Show()
                if row.frame.state then row.frame.state:Hide() end
            elseif it.kind == "cdm" and _G.CooldownViewerSettings and not InCombatLockdown() then
                row.frame.fix._text:SetText("Open CDM")
                row.frame.fix:SetScript("OnClick", function()
                    if not InCombatLockdown() and _G.CooldownViewerSettings then
                        pcall(_G.CooldownViewerSettings.Show, _G.CooldownViewerSettings)
                    end
                end)
                row.frame.fix:Show()
                if row.frame.state then row.frame.state:Hide() end
            else
                row.frame.fix:Hide()
                if row.frame.state then
                    row.frame.state:Show()
                    row.frame.state:SetText(st.txt)
                    row.frame.state:SetTextColor(st.col[1], st.col[2], st.col[3], 1)
                end
            end
        elseif row.frame.state then   -- full rows only; compact column rows carry status via the dot
            row.frame.state:SetText(st.txt)
            row.frame.state:SetTextColor(st.col[1], st.col[2], st.col[3], 1)
        end
    end
end

function Setup:Open()
    self:Build()
    self:Rebuild(API.GetSpecID() and PRIO.specs[API.GetSpecID()])
    win:Show(); self:Update()
end

function Setup:Toggle()
    self:Build()
    if win:IsShown() then win:Hide() else self:Open() end
end

-- Auto-open per spec whenever the addon VERSION changes (so people re-verify setup after
-- an update -- new versions can add newly-required auras). Tracked per spec in saved vars.
function Setup:MaybeAutoOpen()
    local db = PRIO.db
    if not db then return end
    local specID = API.GetSpecID()
    local spec = specID and PRIO.specs and PRIO.specs[specID]
    if not spec then return end
    local ver = (C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(ADDON, "Version"))
             or (GetAddOnMetadata and GetAddOnMetadata(ADDON, "Version")) or "dev"
    db.setupSeenVer = db.setupSeenVer or {}
    if db.setupSeenVer[spec.key] == ver then return end   -- already verified on this version
    db.setupSeenVer[spec.key] = ver
    -- If the changelog auto-opened for this same update, wait until it's closed so the two
    -- windows don't stack on top of each other.
    local cw = _G.PRIOChangelog
    if cw and cw:IsShown() then
        self._deferred = true
        if not cw._prioSetupHook then
            cw._prioSetupHook = true
            cw:HookScript("OnHide", function()
                if Setup._deferred then Setup._deferred = false; Setup:Open() end
            end)
        end
    else
        self:Open()
    end
end
