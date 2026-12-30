-- Core.lua ---------------------------------------------------------------------
-- Bootstrap: namespace, saved variables, a tiny event dispatcher, and the update
-- ticker that drives the engine + display.
--------------------------------------------------------------------------------

local ADDON, PRIO = ...
_G.PRIO = PRIO

PRIO.name    = ADDON
PRIO.version = C_AddOns and C_AddOns.GetAddOnMetadata(ADDON, "Version") or "0.1.0"

-- LEGACY global revision. The reset prompt is now PER SPEC: bump `defaultsRevision` on the
-- spec table whose default list changed (see PRIO:ChangedDefaultSpecs). Bumping this one no
-- longer prompts anyone -- it used to reset every spec's custom lists at once.
PRIO.defaultsRevision = 74

-- Settings a saved profile captures (everything except the display position).
PRIO.PROFILE_KEYS = {
    "enabled", "locked", "showOOC", "scale", "numQueue", "primarySize", "queueSize",
    "spacing", "growth", "showKeybinds", "showNames", "showGlow", "showTitle",
    "showCooldown", "showFlash", "showRollKeeper", "mode", "useOpener", "showPrecombat",
    "advanceWhileCasting", "enemyDetect", "manageNameplates", "cleaveAt", "aoeAt",
    "combatRate", "idleRate", "minimapShow", "classColor",
    "font", "titleSize", "keybindSize", "nameSize", "showModeButtons",
    "encountersEnabled",
}

-- Colors reused across the UI (EllesmereUI-style accent).
PRIO.color = {
    accent = { 0.047, 0.824, 0.616 },   -- #0CD29D
    gold   = { 1.00, 0.886, 0.294 },    -- keybind
    text   = { 0.79, 0.83, 0.86 },
    faint  = { 0.42, 0.48, 0.53 },
    panel  = { 0.051, 0.071, 0.090 },
}

--------------------------------------------------------------------------------
-- Defaults
--------------------------------------------------------------------------------
PRIO.defaults = {
    enabled       = true,
    locked        = true,
    showOOC       = false,      -- show the strip when out of combat
    scale         = 1.0,
    numQueue      = 3,          -- icons AFTER the primary
    primarySize   = 64,
    queueSize     = 40,
    spacing       = 10,
    growth        = "RIGHT",    -- RIGHT | LEFT | UP | DOWN
    showKeybinds  = true,
    showNames     = false,
    showGlow      = true,
    showTitle     = true,
    showCooldown  = true,
    showFlash     = true,
    showRollKeeper = true,      -- Outlaw: mask the primary icon with a Keep It Rolling
                                -- prompt when a Triple Threat / Jackpot roll is up (native
                                -- AuraContainer, Blizzard-driven -- exact, no secret read)
    debug         = false,
    mode          = "auto",     -- auto | st | cleave | aoe
    showModeButtons = false,    -- clickable Auto/ST/AoE buttons under the display
    useOpener     = true,       -- play the hardcoded opener at pull
    showPrecombat = true,       -- pre-combat reminders out of combat
    advanceWhileCasting = true, -- while hard-casting, advance the primary to the next GCD
    enemyDetect   = "engaged",  -- engaged (threat/combat/target) | nameplates (all attackable)
    manageNameplates = true,    -- auto-enable enemy nameplates (EnemyCount needs them)
    cleaveAt      = 3,          -- >= this many enemies -> cleave (AoE rotation starts at 3)
    aoeAt         = 4,          -- >= this many enemies -> aoe (Earthquake at 4+)
    aoeThreshold  = {},         -- per-spec AoE-at-N override (by spec key); {} = use spec default
    combatRate    = 0.15,
    idleRate      = 0.5,
    point         = { "CENTER", "CENTER", 0, -180 },
    -- Minimap button
    minimapShow   = true,
    minimapAngle  = 205,
    classColor    = true,       -- tint the UI accent with the player's class color
    -- Fonts (display text)
    font          = "Fonts\\FRIZQT__.TTF",
    titleSize     = 12,
    keybindSize   = 14,
    nameSize      = 11,
    -- Custom priority lists: customPriorities[specKey][mode] = { {spell=id, cond=, off=}, ... }
    -- When present for a spec/mode, it replaces the built-in default entirely.
    customPriorities = {},
    -- Custom openers: customOpeners[specKey] = { st = {"Key",...}, aoe = {...} }. Per-mode;
    -- a legacy flat array is read as the ST opener. Replaces spec.opener / spec.openerAoe.
    customOpeners = {},
    -- Keybind overrides (Options > Keybinds): keybindOverrides[specKey][spellID] = "text".
    -- Shown instead of the action-bar bind -- for stance/stealth bars, macros, mouse binds.
    keybindOverrides = {},
    -- Opener gate: openerRequireAll[specKey] = true -> only open when ALL signature
    -- cooldowns are ready (default: any one is enough).
    openerRequireAll = {},
    -- Encounter planner (see Encounter.lua / docs/encounter-planner.md):
    --   encounterPlans[specKey][encounterID][difficultyID] = { enabled, entries = {...} }
    -- plus learn-from-pull scratch the editor reads (abilities BigWigs timed, by encounter).
    encountersEnabled = true,   -- master on/off for the encounter planner overlay
    encounterPlans   = {},
    encounterLearned = {},
    encounterNames   = {},
}

--------------------------------------------------------------------------------
-- Tiny event dispatcher
--------------------------------------------------------------------------------
local handlers = {}   -- event -> { fn, fn, ... }
local frame = CreateFrame("Frame", "PRIOEventFrame", UIParent)

function PRIO:On(event, fn)
    if not handlers[event] then
        handlers[event] = {}
        pcall(frame.RegisterEvent, frame, event)
    end
    handlers[event][#handlers[event] + 1] = fn
end

frame:SetScript("OnEvent", function(_, event, ...)
    local list = handlers[event]
    if not list then return end
    for i = 1, #list do
        local ok, err = pcall(list[i], ...)
        if not ok then
            geterrorhandler()(err)
        end
    end
end)

--------------------------------------------------------------------------------
-- Saved variables
--------------------------------------------------------------------------------
local function DeepFill(dst, src)
    for k, v in pairs(src) do
        if type(v) == "table" then
            if type(dst[k]) ~= "table" then dst[k] = {} end
            DeepFill(dst[k], v)
        elseif dst[k] == nil then
            dst[k] = v
        end
    end
end

PRIO:On("ADDON_LOADED", function(name)
    if name ~= ADDON then return end
    PRIODB = PRIODB or {}
    DeepFill(PRIODB, PRIO.defaults)
    PRIODB.profiles = PRIODB.profiles or {}
    -- First run after this key was added: start "up to date" so we don't prompt on
    -- the very first login; only prompt when the revision actually increases later.
    if PRIODB.defaultsRevisionSeen == nil then PRIODB.defaultsRevisionSeen = PRIO.defaultsRevision end
    PRIO.db = PRIODB
end)

--------------------------------------------------------------------------------
-- Profiles: save/apply/delete named bundles of settings (+ custom priority lists).
--------------------------------------------------------------------------------
function PRIO:SaveProfile(name)
    if not (self.db and name and name:gsub("%s", "") ~= "") then return end
    local p = {}
    for _, k in ipairs(self.PROFILE_KEYS) do p[k] = self.db[k] end
    p.customPriorities = CopyTable(self.db.customPriorities or {})
    p.customOpeners = CopyTable(self.db.customOpeners or {})
    p.openerRequireAll = CopyTable(self.db.openerRequireAll or {})
    p.keybindOverrides = CopyTable(self.db.keybindOverrides or {})
    self.db.profiles[name] = p
    print("|cff" .. (self.UI and self.UI.accentHex or "0cd29f") .. "PRIO|r: saved profile \"" .. name .. "\".")
end

function PRIO:ApplyProfile(name)
    local p = self.db and self.db.profiles and self.db.profiles[name]
    if not p then return end
    for _, k in ipairs(self.PROFILE_KEYS) do if p[k] ~= nil then self.db[k] = p[k] end end
    if p.customPriorities then self.db.customPriorities = CopyTable(p.customPriorities) end
    if p.customOpeners then self.db.customOpeners = CopyTable(p.customOpeners) end
    if p.openerRequireAll then self.db.openerRequireAll = CopyTable(p.openerRequireAll) end
    if p.keybindOverrides then self.db.keybindOverrides = CopyTable(p.keybindOverrides) end
    if self.UI then self.UI.ApplyAccent() end
    if self.RecolorMinimapButton then self.RecolorMinimapButton() end
    if self.Display and self.Display.Refresh then self.Display:Refresh() end
    if self.UpdateMinimapButton then self.UpdateMinimapButton() end
    if self.Options and self.Options.RefreshOpen then self.Options:RefreshOpen() end
    self:StartTicker()
    print("|cff" .. (self.UI and self.UI.accentHex or "0cd29f") .. "PRIO|r: applied profile \"" .. name .. "\".")
end

function PRIO:DeleteProfile(name)
    if self.db and self.db.profiles then self.db.profiles[name] = nil end
end

--------------------------------------------------------------------------------
-- "Defaults changed" prompt: shown once when a release updates default priorities.
--------------------------------------------------------------------------------
-- SCOPED PER SPEC: the prompt names only the specs whose defaults changed (and that you've
-- customized), and "Reset" clears only THOSE specs' custom lists. It used to wipe every
-- spec's customPriorities -- one spec's update reset every other class you'd tuned.
StaticPopupDialogs["PRIO_DEFAULTS_CHANGED"] = {
    text = "|cff0cd29fPRIO|r's default rotation priorities were updated for:\n|cffffffff%s|r\n\n"
        .. "Reset those specs' customized lists to the new defaults?\n"
        .. "|cffe0a03aOnly the specs listed are touched -- every other spec keeps its edits.|r",
    button1 = "Reset these",
    button2 = "Keep mine",
    OnAccept = function(self, data)
        local keys = data or (self and self.data)
        if not (PRIO.db and PRIO.db.customPriorities and type(keys) == "table") then return end
        for _, key in ipairs(keys) do PRIO.db.customPriorities[key] = nil end
        if PRIO.Options and PRIO.Options.RefreshOpen then PRIO.Options:RefreshOpen() end
        print("|cff" .. (PRIO.UI and PRIO.UI.accentHex or "0cd29f") .. "PRIO|r: reset to defaults: "
            .. table.concat(keys, ", ") .. " (other specs untouched).")
    end,
    OnCancel = function() end,
    timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
}

-- Name-entry popup for saving a profile (a modal edit box handles focus cleanly,
-- unlike an inline one). The edit box accessor differs across client versions, so
-- resolve it defensively.
local function popupEditBox(dialog)
    if not dialog then return nil end
    return dialog.editBox or dialog.EditBox
        or (dialog.GetEditBox and dialog:GetEditBox())
        or (dialog.GetName and dialog:GetName() and _G[dialog:GetName() .. "EditBox"])
end
local function doSaveProfileFrom(dialog)
    local eb = popupEditBox(dialog)
    local n = eb and eb:GetText()
    if n and n:gsub("%s", "") ~= "" then
        PRIO:SaveProfile(n)
        if PRIO.Options and PRIO.Options.RefreshOpen then PRIO.Options:RefreshOpen() end
        return true
    end
    return false
end
StaticPopupDialogs["PRIO_NEW_PROFILE"] = {
    text = "Save current settings + priority lists as a profile named:",
    button1 = "Save", button2 = "Cancel",
    hasEditBox = true, maxLetters = 32,
    OnShow = function(self) local eb = popupEditBox(self); if eb then eb:SetText(""); eb:SetFocus() end end,
    OnAccept = function(self) doSaveProfileFrom(self) end,
    EditBoxOnEnterPressed = function(self)
        local dialog = self:GetParent()
        doSaveProfileFrom(dialog)
        dialog:Hide()
    end,
    EditBoxOnEscapePressed = function(self) self:GetParent():Hide() end,
    timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
}

-- Per-spec default revisions. A spec sets `defaultsRevision = N` and bumps it when its
-- DEFAULT lists change in a way worth re-adopting. db.defaultsSeenBySpec[key] remembers the
-- last revision seen; a spec seen for the first time is recorded silently (no prompt).
-- Returns the spec keys (and display names) whose revision went up AND that have custom
-- lists -- the only ones a reset may touch. Marks every spec seen either way.
function PRIO:ChangedDefaultSpecs()
    local keys, names = {}, {}
    if not (self.db and self.specs) then return keys, names end
    self.db.defaultsSeenBySpec = self.db.defaultsSeenBySpec or {}
    local seen = self.db.defaultsSeenBySpec
    local cp = self.db.customPriorities or {}
    for _, spec in pairs(self.specs) do
        local key, rev = spec.key, spec.defaultsRevision or 0
        if key then
            if seen[key] == nil then
                seen[key] = rev                                   -- first sighting: no prompt
            elseif rev > seen[key] then
                seen[key] = rev
                if cp[key] and next(cp[key]) ~= nil then
                    keys[#keys + 1] = key
                    names[#names + 1] = ((spec.label or key) .. (spec.className and (" " .. spec.className) or ""))
                end
            end
        end
    end
    return keys, names
end

function PRIO:MaybePromptDefaults()
    if not self.db then return end
    self.db.defaultsRevisionSeen = self.defaultsRevision   -- legacy global marker (no longer drives the prompt)
    local keys, names = self:ChangedDefaultSpecs()
    if #keys > 0 then
        StaticPopup_Show("PRIO_DEFAULTS_CHANGED", table.concat(names, ", "), nil, keys)
    end
end

--------------------------------------------------------------------------------
-- Presets: named bundles of display/behavior settings the user can one-click apply
-- (does not touch priority lists, keybinds, or the display position).
--------------------------------------------------------------------------------
PRIO.presets = {
    -- The author's tuned layout: compact strip, left growth, faster polling.
    Recommended = {
        numQueue = 2, primarySize = 50, queueSize = 50, spacing = 5, growth = "LEFT",
        showKeybinds = true, showNames = false, showGlow = true, showTitle = true,
        showCooldown = true, showFlash = true,
        showOOC = true, useOpener = true, showPrecombat = false, advanceWhileCasting = true,
        enemyDetect = "engaged", cleaveAt = 2, aoeAt = 4, combatRate = 0.05, idleRate = 0.1,
        font = "Fonts\\ARIALN.TTF", titleSize = 12, keybindSize = 15, nameSize = 11,
    },
}

function PRIO:ApplyPreset(name)
    local p = self.presets and self.presets[name]
    if not (p and self.db) then return end
    for k, v in pairs(p) do self.db[k] = v end
    if self.Display and self.Display.Refresh then self.Display:Refresh() end
    if self.Options and self.Options.RefreshOpen then self.Options:RefreshOpen() end
    self:StartTicker()
    print("|cff" .. (PRIO.UI and PRIO.UI.accentHex or "0cd29f") .. "PRIO|r: applied the \"" .. name .. "\" preset.")
end

--------------------------------------------------------------------------------
-- Ticker
--------------------------------------------------------------------------------
local ticker
function PRIO:StartTicker()
    if ticker then ticker:Cancel(); ticker = nil end
    if not (self.db and self.db.enabled) then return end
    local rate = InCombatLockdown() and self.db.combatRate or self.db.idleRate
    ticker = C_Timer.NewTicker(rate, function() PRIO:Tick() end)
end

function PRIO:Tick()
    if not (self.db and self.db.enabled and self.Display and self.Engine) then return end
    if not self.API.IsActiveSpec() then
        self.Display:Hide()
        return
    end
    local inCombat = InCombatLockdown()
    if not inCombat then
        if self.API.PollTalentConfig then self.API.PollTalentConfig() end   -- catch loadout swaps
        -- Out of combat: pre-combat reminders take precedence, then optional rotation.
        local pre = self.Engine:PrecombatResult()
        if pre then self.Display:Render(pre); return end
        -- Arm the opener before the pull so it's shown while out of combat.
        if self.db.useOpener and not self.Engine.openerActive then self.Engine:StartOpener() end
        -- Show the strip out of combat if enabled OR the opener is armed (pre-pull view).
        if not (self.db.showOOC or self.Engine.openerActive) then self.Display:Hide(); return end
    end
    local result = self.Engine:Evaluate()
    self.Display:Render(result)
end

--------------------------------------------------------------------------------
-- One-time tip: how to enable pandemic-window tracking via the Cooldown Manager.
-- Only shown for specs that actually use a pandemic (refreshable) condition.
--------------------------------------------------------------------------------
StaticPopupDialogs["PRIO_PANDEMIC_TIP"] = {
    text = "|cff0cd29fPRIO|r can track DoT |cffffffffpandemic windows|r (e.g. Flame Shock) so it "
        .. "tells you to refresh at the right time, without clipping duration.\n\n"
        .. "To enable it: open |cffffffffEdit Mode \226\134\146 Cooldown Manager|r and turn on the "
        .. "|cffffffffPandemic Time|r alert for that DoT.\n\n"
        .. "This is optional \226\128\148 without it, PRIO still refreshes DoTs when they drop off.",
    button1 = "Got it",
    button2 = "Remind me later",
    OnAccept = function() if PRIO.db then PRIO.db.pandemicTipSeen = true end end,
    OnCancel = function() end,   -- remind me later: leave the flag unset
    timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
}

--------------------------------------------------------------------------------
-- Probe log window: a small movable box that probes append to, so long output can be
-- selected and copied (chat can't). Color codes are stripped. Keeps the last 500 lines.
-- PRIO:ProbeLog(line) appends (and opens the window); /prio log toggles it.
--------------------------------------------------------------------------------
local probeLines, probeWin = {}, nil
local function ProbeWindow()
    if probeWin then return probeWin end
    local f = CreateFrame("Frame", "PRIOProbeLog", UIParent, "BackdropTemplate")
    f:SetSize(620, 320); f:SetPoint("CENTER", 0, 120)
    f:SetFrameStrata("DIALOG"); f:SetClampedToScreen(true)
    f:SetMovable(true); f:SetResizable(true); f:EnableMouse(true)
    if f.SetResizeBounds then f:SetResizeBounds(360, 160) end
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
    f:SetBackdropColor(0.05, 0.06, 0.08, 0.94); f:SetBackdropBorderColor(0.25, 0.3, 0.36, 1)
    local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("TOPLEFT", 10, -8); title:SetText("PRIO probe log")
    local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", 2, 2)
    local function btn(label, x, fn)
        local b = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
        b:SetSize(80, 20); b:SetPoint("TOPRIGHT", x, -6); b:SetText(label); b:SetScript("OnClick", fn)
        return b
    end
    local scroll = CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 10, -32); scroll:SetPoint("BOTTOMRIGHT", -30, 22)
    local eb = CreateFrame("EditBox", nil, scroll)
    eb:SetMultiLine(true); eb:SetAutoFocus(false); eb:SetFontObject(ChatFontNormal)
    eb:SetMaxLetters(0)                              -- no length cap (default can truncate)
    eb:EnableMouse(true); eb:SetTextInsets(2, 2, 2, 2)
    eb:SetSize(570, 260)                             -- a multi-line scroll child needs a real size
    eb:SetScript("OnEscapePressed", eb.ClearFocus)
    eb:SetScript("OnTextChanged", function(self) self:SetHeight(math.max(260, self:GetHeight())) end)
    scroll:SetScrollChild(eb)
    scroll:SetScript("OnSizeChanged", function(_, w) eb:SetWidth(math.max(100, w)) end)
    f.eb, f.scroll = eb, scroll
    btn("Select all", -30, function() eb:SetFocus(); eb:HighlightText() end)
    btn("Clear", -114, function() wipe(probeLines); eb:SetText("") end)
    local hint = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    hint:SetPoint("BOTTOMLEFT", 10, 6)
    hint:SetText("Select all, then Ctrl+C. Drag to move; drag the corner to resize.")
    local grip = CreateFrame("Button", nil, f)
    grip:SetSize(14, 14); grip:SetPoint("BOTTOMRIGHT", -2, 2)
    grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    grip:SetScript("OnMouseDown", function() f:StartSizing("BOTTOMRIGHT") end)
    grip:SetScript("OnMouseUp", function() f:StopMovingOrSizing() end)
    probeWin = f
    return f
end

local function stripCodes(t)
    return (tostring(t):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
end

function PRIO:ProbeLog(line)
    probeLines[#probeLines + 1] = ("%s  %s"):format(date("%H:%M:%S"), stripCodes(line))
    while #probeLines > 500 do table.remove(probeLines, 1) end
    local ok, f = pcall(ProbeWindow)
    if not ok or not f then
        -- Window failed to build: say why once, and keep the probe visible in chat.
        if not PRIO._probeWinErr then
            PRIO._probeWinErr = true
            print("|cffe0685aPRIO probe log window failed:|r " .. tostring(f))
        end
        print(line)
        return
    end
    if not f:IsShown() then f:Show() end
    if f.eb:HasFocus() then return end            -- don't yank the text out from under a copy
    f.eb:SetText(table.concat(probeLines, "\n"))
    C_Timer.After(0, function() f.scroll:SetVerticalScroll(f.scroll:GetVerticalScrollRange()) end)
end

-- /prio audiosetup [N]: set Audio Assist "Say Your Runic Power" to Every N% (default 30: a
-- line at 87.5 RP, the Death Strike point). Blizzard's setting name isn't documented, so find
-- it: among the console variables whose name mentions audio/power, the one whose value x10
-- equals the threshold the alert manager reports right now. Then set it and read it back.
function PRIO:AudioSetup(target)
    local API = PRIO.API
    local specID = API.GetSpecID()
    local spec = specID and PRIO.specs and PRIO.specs[specID]
    local pt = (spec and spec.resourceLines and spec.resourceLines.power)
            or (Enum and Enum.PowerType and Enum.PowerType.RunicPower) or 6
    local rlabel = (spec and spec.resourceLines and spec.resourceLines.label) or "Runic Power"
    local tag = "|cff0cd29fPRIO|r audio setup: "
    if InCombatLockdown() then print(tag .. "leave combat first."); return end
    if target < 10 or target > 100 or target % 10 ~= 0 then print(tag .. "use 10, 20, ... 100."); return end
    local cur = API.PowerLineThreshold and API.PowerLineThreshold(pt)
    if cur == nil then print(tag .. "|cffe0685aAudio Assist isn't loaded|r (Options > Accessibility > Audio Assist)."); return end
    if cur == 0 then
        print(tag .. "|cffe0a03aturn on|r Options > Accessibility > Audio Assist > |cffffd200Say Your " .. rlabel .. "|r first (volume 0 is fine), then run this again.")
        return
    end
    if cur == target then print(tag .. ("already Every %d%% -- nothing to do."):format(target)); return end
    local cmds
    if C_Console and C_Console.GetAllCommands then cmds = C_Console.GetAllCommands()
    elseif ConsoleGetAllCommands then cmds = ConsoleGetAllCommands() end
    if type(cmds) ~= "table" then print(tag .. "|cffe0685acan't list game settings|r -- set it by hand: Every " .. target .. "%."); return end
    local hits, related = {}, {}
    for _, c in ipairs(cmds) do
        local name = c.command or c.name
        local ln = type(name) == "string" and name:lower() or ""
        if ln ~= "" and (ln:find("audio") or ln:find("caa") or ln:find("alert")) and (ln:find("power") or ln:find("threshold") or ln:find("percent")) then
            local okv, raw = pcall(GetCVar, name)
            local v = okv and tonumber(raw) or nil
            related[#related + 1] = name .. "=" .. tostring(v)
            if v and v * 10 == cur then hits[#hits + 1] = name end
        end
    end
    if #hits ~= 1 then
        print(tag .. ("|cffe0685acouldn't pick the setting|r (%d matches). Set Every %d%% by hand; candidates: %s")
            :format(#hits, target, #related > 0 and table.concat(related, ", ") or "none"))
        return
    end
    SetCVar(hits[1], target / 10)
    local now = API.PowerLineThreshold(RP)
    if now == target then
        print(tag .. ("|cff0cd29fdone|r -- Say Your Runic Power is now Every %d%% (%s). Lines: %s RP."):format(target, hits[1],
            (function()
                local L = PRIO.Engine and PRIO.Engine.ResourceLines and PRIO.Engine.ResourceLines(target, API.PowerMax(RP) or 125)
                local t = {}
                for _, x in ipairs(L or {}) do if x > 0 then t[#t + 1] = ("%g"):format(x) end end
                return #t > 0 and table.concat(t, " / ") or "?"
            end)()))
    else
        print(tag .. ("|cffe0a03aset %s=%d but the alert still reports %s|r -- check Audio Assist by hand."):format(hits[1], target / 10, tostring(now)))
    end
end

function PRIO:ToggleProbeLog()
    local f = ProbeWindow()
    if f:IsShown() then f:Hide() else
        f.eb:SetText(table.concat(probeLines, "\n")); f:Show()
    end
end

function PRIO:MaybeShowPandemicTip()
    if self._pandemicTipTried then return end            -- at most once per session
    if not (self.db and not self.db.pandemicTipSeen) then return end
    local id   = self.API and self.API.GetSpecID and self.API.GetSpecID()
    local spec = id and self.specs and self.specs[id]
    if not (spec and spec.usesPandemic) then return end  -- only pandemic-using specs
    self._pandemicTipTried = true
    StaticPopup_Show("PRIO_PANDEMIC_TIP")
end

--------------------------------------------------------------------------------
-- Lifecycle wiring
--------------------------------------------------------------------------------
PRIO:On("PLAYER_LOGIN", function()
    if PRIO.UI then PRIO.UI.ApplyAccent() end   -- class-color the accent before frames build
    if PRIO.RecolorMinimapButton then PRIO.RecolorMinimapButton() end
end)

PRIO:On("PLAYER_ENTERING_WORLD", function()
    if PRIO.Display then PRIO.Display:EnsureCreated() end
    if PRIO.Engine  then PRIO.Engine:OnSpecChanged() end
    PRIO:StartTicker()
    PRIO:Tick()
    C_Timer.After(4, function()                                    -- after spec data loads
        PRIO:MaybePromptDefaults()
        if PRIO.Changelog then PRIO.Changelog:MaybeAutoOpen() end   -- "what's new" first
        if PRIO.Setup then PRIO.Setup:MaybeAutoOpen() end           -- then verify setup (defers behind the changelog)
        if PRIO.Binds then PRIO.Binds:MaybeAutoOpen() end           -- then nudge unbound abilities (defers behind both)
    end)
end)

PRIO:On("PLAYER_REGEN_DISABLED", function() PRIO:StartTicker() end)   -- entered combat
PRIO:On("PLAYER_REGEN_ENABLED",  function() PRIO:StartTicker() end)   -- left combat
PRIO:On("PLAYER_SPECIALIZATION_CHANGED", function()
    if PRIO.Engine then PRIO.Engine:OnSpecChanged() end
end)

--------------------------------------------------------------------------------
-- Slash command
--------------------------------------------------------------------------------
SLASH_PRIO1 = "/prio"
SlashCmdList.PRIO = function(msg)
    local raw = msg or ""                      -- keep the raw text for arg parsing
    msg = raw:lower():gsub("%s+", "")
    if msg == "lock" then
        PRIO.db.locked = true;  if PRIO.Display then PRIO.Display:ApplyLock() end
        print("|cff0cd29fPRIO|r: locked.")
    elseif msg == "unlock" then
        PRIO.db.locked = false; if PRIO.Display then PRIO.Display:ApplyLock() end
        print("|cff0cd29fPRIO|r: unlocked — drag to move.")
    elseif msg == "toggle" then
        PRIO.db.enabled = not PRIO.db.enabled
        PRIO:StartTicker(); PRIO:Tick()
        print("|cff0cd29fPRIO|r: " .. (PRIO.db.enabled and "enabled" or "disabled") .. ".")
    elseif msg == "debug" then
        if PRIO.Debug then PRIO.Debug:Toggle() end
    elseif msg == "rotdebug" or msg == "rotation" then
        if PRIO.RotationDebug then PRIO.RotationDebug:Toggle() end
    elseif msg == "condtest" then
        -- EXPERIMENTAL: which conditions actually read in combat (CondTest.lua).
        if PRIO.CondTest then PRIO.CondTest:Toggle() end
    elseif msg:match("^iconcount") then
        -- What a spell's Cooldown Manager icon exposes about the number drawn on it
        -- (default: Execute 163201 -> Sudden Death stacks). Run with 1 and with 2 stacks,
        -- in AND out of combat.
        local API = PRIO.API
        local sid = tonumber(msg:match("(%d+)")) or 163201
        print(("|cff0cd29fPRIO|r icon count probe (%s):")
            :format(InCombatLockdown() and "|cff0cd29fIN COMBAT|r" or "|cffe0a03aout of combat|r"))
        local ok, lines = pcall(API.IconCountProbe, sid)
        if ok and lines then for _, l in ipairs(lines) do print(l) end
        else print("  |cffe0685aprobe failed:|r " .. tostring(lines)) end
    elseif msg == "stackprobe" then
        -- Diagnose stack-count reads: for each buff in the spec's rotationDebug (else
        -- its auras), dump raw .applications + rendered FontStrings. Run IN COMBAT with
        -- the stacks actually up.
        local API = PRIO.API
        local id = API.GetSpecID()
        local spec = id and PRIO.specs and PRIO.specs[id]
        if not (spec and API.StackProbe) then
            print("|cff0cd29fPRIO|r: no supported spec / probe unavailable.")
            return
        end
        local list = {}
        if spec.rotationDebug and spec.rotationDebug.buffs then
            for _, b in ipairs(spec.rotationDebug.buffs) do
                list[#list + 1] = { b.label or "?", b.spell }
            end
        elseif spec.auras then
            for name, sid in pairs(spec.auras) do list[#list + 1] = { name, sid } end
        end
        print(("|cff0cd29fPRIO|r stack probe (%s):")
            :format(InCombatLockdown() and "|cff0cd29fin combat|r" or "|cffe0a03aOUT of combat|r"))
        for _, b in ipairs(list) do
            print(("|cffffffff%s|r #%s"):format(b[1], tostring(b[2])))
            print(API.StackProbe(b[2]))
        end
    elseif msg == "souls" then
        -- Can the Soul Fragment COUNT be read? Two possible carriers:
        --   (1) a secondary POWER  -> would read clean like combo points (best case),
        --   (2) a stacking BUFF    -> readable in combat IF tracked in the Cooldown
        --       Manager (API.AuraStackCount reads the rendered count). Vengeance's is
        --       aura 203981; Devourer may use its own -- the enumeration below reveals it.
        -- Run with fragments UP: OOC first (always readable), then IN COMBAT to confirm.
        local API = PRIO.API
        print(("|cff0cd29fPRIO|r soul-fragment probe (%s):")
            :format(InCombatLockdown() and "|cff0cd29fin combat|r" or "|cffe0a03aOOC - values always readable here|r"))
        -- 1) Power scan: every power type, current / max, with secret status. A soul-
        -- fragment secondary power would show a nonzero max here and read clean.
        print("|cff6fb3ffPower types (name (id): cur / max):|r")
        if Enum and Enum.PowerType then
            local names = {}
            for name, val in pairs(Enum.PowerType) do
                if type(val) == "number" then names[#names + 1] = { name, val } end
            end
            table.sort(names, function(a, b) return a[2] < b[2] end)
            for _, nv in ipairs(names) do
                local okc, cur = pcall(UnitPower, "player", nv[2])
                local okm, mx  = pcall(UnitPowerMax, "player", nv[2])
                local curOK = okc and not API.IsSecret(cur)
                local mxOK  = okm and type(mx) == "number" and not API.IsSecret(mx)
                -- Only list powers that actually exist for this unit (max > 0) or that
                -- read a live value -- keeps the noise down.
                if (mxOK and mx > 0) or curOK then
                    print(("   %s (%d): %s / %s"):format(nv[1], nv[2],
                        curOK and tostring(cur) or "<secret>", mxOK and tostring(mx) or "?"))
                end
            end
        end
        -- 2) Candidate soul auras. 1245577 = Devourer "Soul Fragments" (from the in-game
        -- tooltip, in the spec's spell-ID cluster) -- the prime suspect for the count.
        -- 203981 is Vengeance's classic counter (fallback). Section 1 of the dump also
        -- ENUMERATES every player buff (OOC) so you can spot the real ID + its stack.
        local SOULS = { 1245577, 203981, 1227619, 1237270, 1227702 }
        print("|cff6fb3ffCandidate soul auras (enumerate + direct probe):|r")
        print(API.DumpPlayerAuras(SOULS))
        -- 3) Stack read per candidate: tracked? .applications (clean?)? rendered count?
        -- This is the real test of whether the fragment COUNT is readable in combat --
        -- track the aura in the Cooldown Manager and its rendered stack reads clean.
        print("|cff6fb3ffStack reads (track the aura to read its count in combat):|r")
        for _, sid in ipairs(SOULS) do
            print(("|cffffffff%s|r #%s"):format(API.SpellName(sid) or "?", tostring(sid)))
            local ok, res = pcall(API.StackProbe, sid)   -- guard: one bad read can't abort the rest
            print(ok and res or ("  |cffe0685aStackProbe error:|r " .. tostring(res)))
        end
    elseif msg == "spells" then
        local API = PRIO.API
        local id = API.GetSpecID()
        local spec = id and PRIO.specs and PRIO.specs[id]
        if not spec then
            print("|cff0cd29fPRIO|r: no supported spec active.")
            return
        end
        print("|cff0cd29fPRIO|r spell check for |cffffffff" .. spec.label .. "|r (verify names match; red = unknown ID):")
        local keys = spec.pickable or {}
        for _, key in ipairs(keys) do
            local sid = spec.spells[key]
            local known = sid and API.IsKnown(sid)
            local name = sid and API.SpellName(sid) or "?"
            local tracked = sid and API.IsTracked(sid)
            print(string.format("  |cffbbbbbb%s|r  #%s  |cff%s%s|r  %s%s",
                key, tostring(sid),
                known and "0cd29f" or "e0685a", name,
                known and "" or "|cffe0685a[UNKNOWN]|r",
                tracked and "  |cff6fb3ff[tracked]|r" or ""))
        end
    elseif msg == "tracked" or msg == "trackedall" or msg == "auras" or msg == "aurasall" then
        -- The Cooldown Viewer is the runtime lookup for both cooldown AND aura IDs.
        -- TrackedBuff/TrackedBar categories are the buff/DoT (aura) spell IDs.
        -- Pass "all" (/prio tracked all) to include unlearned/unequipped entries.
        local API = PRIO.API
        if not (C_CooldownViewer and C_CooldownViewer.GetCooldownViewerCategorySet) then
            print("|cff0cd29fPRIO|r: Cooldown Viewer API unavailable.")
            return
        end
        local allowUnlearned = (msg == "trackedall" or msg == "aurasall")
        local CATS = {
            [0] = "Essential", [1] = "Utility", [2] = "TrackedBuff", [3] = "TrackedBar",
            [4] = "GroupBuff", [5] = "SpecEssential", [6] = "SpecTracked",
            [7] = "EquipEssential", [8] = "EquipTracked",
        }
        print("|cff0cd29fPRIO|r Cooldown Viewer contents"
            .. (allowUnlearned and " (including unlearned)" or "")
            .. " (aura IDs live under TrackedBuff / TrackedBar):")
        for cat = 0, 8 do
            local ok, ids = pcall(C_CooldownViewer.GetCooldownViewerCategorySet, cat, allowUnlearned)
            if ok and type(ids) == "table" and #ids > 0 then
                print("|cff6fb3ff" .. (CATS[cat] or ("cat " .. cat)) .. "|r:")
                for _, cdID in ipairs(ids) do
                    local infoOk, info = pcall(C_CooldownViewer.GetCooldownViewerCooldownInfo, cdID)
                    if infoOk and type(info) == "table" and info.spellID then
                        -- Show EVERY id on the entry, not just spellID. An aura entry often
                        -- carries a DIFFERENT id for the aura than the castable spell -- Flame
                        -- Shock is cast as 188389 but its Cooldown Viewer aura is 470411, and
                        -- that aura id is the one PRIO must read. Printing only spellID hid
                        -- this and sent us chasing the wrong number for Garrote.
                        local extra = {}
                        local function note(label, v)
                            v = tonumber(v)
                            if v and v > 0 and v ~= info.spellID then
                                extra[#extra + 1] = ("%s=%d (%s)"):format(label, v, API.SpellName(v) or "?")
                            end
                        end
                        note("override", info.overrideSpellID)
                        note("tooltip", info.overrideTooltipSpellID)
                        if type(info.linkedSpellIDs) == "table" then
                            for _, lid in ipairs(info.linkedSpellIDs) do note("linked", lid) end
                        end
                        print(string.format("   #%s  %s%s", tostring(info.spellID),
                            API.SpellName(info.spellID) or "?",
                            #extra > 0 and ("   |cffe0a03a" .. table.concat(extra, "  ") .. "|r") or ""))
                    end
                end
            end
        end
    elseif msg:match("^myauras") or msg:match("^buffs") or msg:match("^rtb") then
        -- Dump player buffs. Two sections: (1) enumerate all buffs (works OOC only), and
        -- (2) probe specific IDs via GetPlayerAuraBySpellID (a path that can survive
        -- combat). Grab IDs OOC, then test in-combat readability of those IDs.
        --   /prio myauras                -> enumerate only
        --   /prio myauras 193356 193358  -> enumerate + probe those IDs
        --   /prio rtb                    -> probe the candidate Roll the Bones IDs
        local API = PRIO.API
        local probe = {}
        if msg:match("^rtb") then
            -- 12.1 named Roll the Bones stage buffs (One of a Kind / Double Trouble /
            -- Triple Threat) + the tracked RtB bar / Loaded Dice, so one in-combat run
            -- shows which RtB signal is actually readable.
            probe = { 1214933, 1214934, 1214935, 1214909, 256170, 279876, 315496 }
        else
            for d in raw:gmatch("%d+") do probe[#probe + 1] = tonumber(d) end
        end
        print(("|cff0cd29fPRIO|r player buffs (%s):")
            :format(InCombatLockdown() and "|cff0cd29fin combat|r" or "|cffe0a03aOUT of combat - values always readable here|r"))
        print(API.DumpPlayerAuras(probe))
    elseif msg == "rtbframe" then
        -- Dump the Roll the Bones bar frame: its icon, spellID-like fields, and rendered
        -- text (the active stage NAME, e.g. "Double Trouble"), next to each stage spell's
        -- icon/name. Run IN COMBAT with a roll active to confirm the name reads clean.
        local API = PRIO.API
        print(("|cff0cd29fPRIO|r RtB frame probe (%s):")
            :format(InCombatLockdown() and "|cff0cd29fin combat|r" or "|cffe0a03aOOC|r"))
        print(API.FrameProbe(1214909, { 1214933, 1214934, 1214935 }))
    elseif msg == "ssdelay" then
        -- Time combo-point arrivals after each Sinister Strike, to separate the INSTANT
        -- yield (first strike + Roll the Bones stage bonus) from the DELAYED double-strike
        -- hit. Arm it, cast Sinister Strike on a dummy, and read the ms timings. This tells
        -- us the threshold that splits "instant (stage)" from "delayed (double = Opportunity)".
        local API = PRIO.API
        if not PRIO._ssLogger then
            local f = CreateFrame("Frame")
            local COMBO = (Enum and Enum.PowerType and Enum.PowerType.ComboPoints) or 4
            local SS = 193315
            f.t0, f.prevCP = 0, 0
            f:SetScript("OnEvent", function(self, event, a1, a2, a3)
                if not self.armed then return end
                if event == "UNIT_SPELLCAST_SUCCEEDED" then
                    if a1 ~= "player" or API.SafeNum(a3) ~= SS then return end
                    self.t0 = GetTime()
                    local ok, cp = pcall(UnitPower, "player", COMBO)
                    self.prevCP = (ok and not API.IsSecret(cp)) and cp or 0
                    print(("|cff6fb3ffSinister Strike|r (CP=%s)"):format(tostring(self.prevCP)))
                elseif event == "UNIT_POWER_UPDATE" then
                    if a1 ~= "player" or a2 ~= "COMBO_POINTS" then return end
                    if self.t0 == 0 or GetTime() - self.t0 > 1.5 then return end
                    local ok, cp = pcall(UnitPower, "player", COMBO)
                    if not ok or API.IsSecret(cp) then return end
                    local d = cp - self.prevCP
                    if d ~= 0 then
                        print(("   |cff0cd29f%+d CP|r @ |cffffd200%d ms|r (now %d)")
                            :format(d, math.floor((GetTime() - self.t0) * 1000), cp))
                        self.prevCP = cp
                    end
                end
            end)
            f:RegisterEvent("UNIT_SPELLCAST_SUCCEEDED")
            f:RegisterEvent("UNIT_POWER_UPDATE")
            PRIO._ssLogger = f
        end
        local f = PRIO._ssLogger
        f.armed = not f.armed; f.t0 = 0
        print("|cff0cd29fPRIO|r ssdelay: " .. (f.armed
            and "|cff0cd29fARMED|r -- cast Sinister Strike on a dummy; watch the ms timings"
            or "off"))
    elseif msg == "usable" then
        -- For each rotation ability: the game's IsSpellUsable (usable + insufficientPower)
        -- and PRIO's recommend decision. If an ability you expect is usable=false with
        -- noPower=false, it's a HARD block (range/form) -- not energy. Run IN COMBAT.
        local API = PRIO.API
        local id = API.GetSpecID(); local spec = id and PRIO.specs and PRIO.specs[id]
        if not spec then print("|cff0cd29fPRIO|r: no supported spec active."); return end
        print(("|cff0cd29fPRIO|r usable check (%s):")
            :format(InCombatLockdown() and "|cff0cd29fin combat|r" or "|cffe0a03aOOC|r"))
        for _, key in ipairs(spec.pickable or {}) do
            local sid = spec.spells[key]
            if sid and C_Spell and C_Spell.IsSpellUsable then
                local ok, u, np = pcall(C_Spell.IsSpellUsable, sid)
                if type(u) == "table" then np = u.insufficientPower; u = u.isUsable end
                local rec = API.UsableOrNoPower(sid)
                print(("  |cffbbbbbb%-16s|r usable=%s noPower=%s  |cff%s recommend=%s|r")
                    :format(key, tostring(u), tostring(np), rec and "0cd29f" or "e0685a", tostring(rec)))
            end
        end
    elseif msg == "bw" then
        -- Diagnose BigWigs detection for the Encounter planner.
        local E = PRIO.Encounter
        print("|cff0cd29fPRIO|r BigWigs check:")
        print("  BigWigs core loaded: " .. tostring(_G.BigWigs ~= nil))
        print("  BigWigsLoader present: " .. tostring(_G.BigWigsLoader ~= nil))
        if E then
            local raids = E.RaidZones and E.RaidZones() or {}
            local inst = GetInstanceInfo and select(8, GetInstanceInfo())
            print("  Current instanceID: " .. tostring(inst))
            print("  Raid packs found: " .. #raids .. " (loading each, listing bosses):")
            for _, z in ipairs(raids) do
                local bosses = E.EncounterList and E.EncounterList(z.id) or {}
                print(("    [%s] |cffffffff%s|r -- %d boss(es)"):format(tostring(z.id), tostring(z.name), #bosses))
                for _, b in ipairs(bosses) do
                    local ab = E.AbilitiesFor and E.AbilitiesFor(b.id) or {}
                    local names = {}
                    for i = 1, math.min(3, #ab) do names[i] = ab[i].name end
                    print(("        #%s %s -- %d abilities%s"):format(tostring(b.id), tostring(b.name), #ab,
                        #names > 0 and (": " .. table.concat(names, ", ") .. (#ab > 3 and " ..." or "")) or ""))
                end
            end
        else
            print("  |cffe0685aPRIO.Encounter missing|r")
        end
    elseif msg == "setup" then
        if PRIO.Setup then PRIO.Setup:Toggle() end
    elseif msg == "binds" or msg == "keybinds" then
        if PRIO.Binds then PRIO.Binds:Toggle() end
    elseif msg == "changelog" or msg == "changes" then
        if PRIO.Changelog then PRIO.Changelog:Toggle() end
    elseif msg == "export" then
        if PRIO.Options then PRIO.Options:ExportCurrent() end
    elseif msg:match("^aura") and msg ~= "auras" and msg ~= "aurawatch" then
        -- /prio aura [spellID ...] -- dump what the Cooldown Manager frames actually expose
        -- for an aura. With no ids, probes the current spec's gated auras.
        local API = PRIO.API
        pcall(API.RefreshTracked)
        local ids = {}
        for n in raw:gmatch("%d+") do ids[#ids + 1] = tonumber(n) end
        if #ids == 0 then
            local spec = PRIO.specs and PRIO.specs[API.GetSpecID()]
            for _, b in ipairs(spec and spec.rotationDebug and spec.rotationDebug.buffs or {}) do
                if b.spell then ids[#ids + 1] = b.spell end
            end
            if #ids == 0 then ids = { 703, 1943 } end   -- Garrote / Rupture
        end
        print(("|cff0cd29fPRIO|r aura frame probe (%s):")
            :format(InCombatLockdown() and "|cff0cd29fIN COMBAT|r" or "|cffe0a03aout of combat|r"))
        for _, id in ipairs(ids) do
            if not API.AuraFrameProbe then
                print("  |cffe0685aAuraFrameProbe missing -- reload the UI|r")
            else
                local ok, lines = pcall(API.AuraFrameProbe, id)
                if ok and lines then for _, l in ipairs(lines) do print(l) end
                else print(("  |cffe0685a%d: probe failed:|r %s"):format(id, tostring(lines))) end
            end
        end
    elseif msg == "health" then
        -- Player health probe: which carrier (if any) reads clean in combat? Run it out of
        -- combat (all should read), then IN combat via a macro: /prio health
        local API = PRIO.API
        print(("|cff0cd29fPRIO|r player health probe (%s):")
            :format(InCombatLockdown() and "|cff0cd29fIN COMBAT|r" or "|cffe0a03aout of combat|r"))
        local ok, rows = pcall(API.PlayerHealthProbe)
        if not ok then print("  |cffe0685aprobe failed:|r " .. tostring(rows)); return end
        for _, r in ipairs(rows) do
            local v = r[2] == "SECRET" and "|cffe0685aSECRET|r" or r[2]
            print(("  %-34s %s%s"):format(r[1], v,
                r[3] and ("  |cff0cd29f-> %.1f%%|r"):format(r[3]) or ""))
        end
    elseif msg == "aurawatch" then
        -- Does Bone Shield's aura UPDATE fire on every charge gained / lost? Logs each player
        -- UNIT_AURA next to the max-health change (Foul Bulwark: 1% per charge = ground truth),
        -- whether Bone Shield's instance id is in the update, and the CDM frame's state.
        local API = PRIO.API
        local BS = 195181
        if not PRIO._auraLogger then
            local f = CreateFrame("Frame")
            local function fmt(v)
                if v == nil then return "nil" end
                if API.IsSecret(v) then return "|cffe0685aSECRET|r" end
                return tostring(v)
            end
            local function bsInstance()
                local fn = C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID
                if not fn then return nil end
                local ok, d = pcall(fn, BS)
                if not ok or d == nil then return nil end
                if API.IsSecret(d) then return "secret-data" end
                local okI, id = pcall(function() return d.auraInstanceID end)
                return okI and id or nil
            end
            local function listHas(list, id)
                if list == nil then return "nil" end
                if API.IsSecret(list) then return "SECRET" end
                if id == nil or API.IsSecret(id) or type(id) ~= "number" then
                    local okN, n = pcall(function() return #list end)
                    return okN and ("n=" .. fmt(n)) or "?"
                end
                local okL, hit = pcall(function()
                    for _, v in ipairs(list) do
                        local x = (type(v) == "table") and v.auraInstanceID or v
                        if x == id then return true end
                    end
                    return false
                end)
                local okN, n = pcall(function() return #list end)
                return (okL and (hit and "|cff0cd29fBS|r" or "-") or "cmp-secret") .. "/" .. (okN and fmt(n) or "?")
            end
            f.t0 = GetTime()
            f:SetScript("OnEvent", function(self, event, unit, info)
                if not self.armed then return end
                if event == "UNIT_MAXHEALTH" then
                    if unit ~= "player" then return end
                    local m = API.MaxHealth and API.MaxHealth()
                    local d = (m and self.lastMax) and (m - self.lastMax) or 0
                    local pct = (m and self.lastMax and self.lastMax > 0) and (d / self.lastMax * 100) or 0
                    PRIO:ProbeLog(("   |cffc79c6eMAXHP|r %s  (%+d, %+.2f%%)  @%.2f"):format(tostring(m), d, pct, GetTime() - self.t0))
                    self.lastMax = m
                    return
                end
                if unit ~= "player" then return end
                if not self.bsID or self.bsID == "secret-data" then self.bsID = bsInstance() end
                local full = info and info.isFullUpdate
                local hc = PRIO.Engine and PRIO.Engine.HealthStacks and PRIO.Engine:HealthStacks(BS)
                PRIO:ProbeLog(("UNIT_AURA @%.2f full=%s  added=%s  updated=%s  removed=%s  BSid=%s  count(maxHP)=%s %s"):format(
                    GetTime() - self.t0, fmt(full),
                    listHas(info and info.addedAuras, self.bsID),
                    listHas(info and info.updatedAuraInstanceIDs, self.bsID),
                    listHas(info and info.removedAuraInstanceIDs, self.bsID),
                    fmt(self.bsID), tostring(hc),
                    InCombatLockdown() and "|cff0cd29f[combat]|r" or "|cffe0a03a[ooc]|r"))
            end)
            f:RegisterEvent("UNIT_AURA")
            f:RegisterEvent("UNIT_MAXHEALTH")
            PRIO._auraLogger = f
        end
        local f = PRIO._auraLogger
        f.armed = not f.armed; f.t0 = GetTime(); f.bsID = nil
        f.lastMax = API.MaxHealth and API.MaxHealth()
        if f.armed then PRIO:ProbeLog("---- aura watch ARMED ----") else PRIO:ProbeLog("---- aura watch off ----") end
        print("|cff0cd29fPRIO|r aura watch: " .. (f.armed
            and "|cff0cd29fARMED|r -- logging to the PRIO probe log window; /prio aurawatch to stop"
            or "off"))
    elseif msg == "ttswatch" then
        -- AUDIO ASSIST probe. Combat Audio Alerts (12.x) can speak your health at a % threshold.
        -- If that speech goes through Lua we can see WHEN it fires (and maybe what it says), which
        -- would be a clean "you just crossed X% health" signal. Logs to the probe window:
        --   * every C_VoiceChat.SpeakText call (text / secret?),
        --   * TTS playback start / finish events,
        --   * calls into any C_CombatAudioAlert* namespace function,
        -- and on arming, dumps what audio-alert globals / addons exist.
        local API = PRIO.API
        local function fmt(v)
            if v == nil then return "nil" end
            if API.IsSecret(v) then return "SECRET" end
            if type(v) == "number" then return ("%.2f"):format(v) end
            return tostring(v)
        end
        local function stamp(f) return ("@%.2f %s"):format(GetTime() - f.t0, InCombatLockdown() and "[combat]" or "[ooc]") end
        if not PRIO._ttsLogger then
            local f = CreateFrame("Frame")
            PRIO._ttsLogger = f
            f:SetScript("OnEvent", function(self, event, ...)
                if not self.armed then return end
                local parts = {}
                for i = 1, select("#", ...) do parts[#parts + 1] = fmt((select(i, ...))) end
                PRIO:ProbeLog(("%s  %s  %s"):format(event, table.concat(parts, ","), stamp(self)))
            end)
            for _, ev in ipairs({ "VOICE_CHAT_TTS_PLAYBACK_STARTED", "VOICE_CHAT_TTS_PLAYBACK_FINISHED",
                "VOICE_CHAT_TTS_PLAYBACK_FAILED", "VOICE_CHAT_TTS_SPEAK_TEXT_UPDATE" }) do
                pcall(f.RegisterEvent, f, ev)
            end
            local function hookTable(tblName, tbl)
                for k, v in pairs(tbl) do
                    if type(v) == "function" then
                        pcall(hooksecurefunc, tbl, k, function(...)
                            if not f.armed then return end
                            local parts = {}
                            for i = 1, math.min(select("#", ...), 6) do parts[#parts + 1] = fmt((select(i, ...))) end
                            PRIO:ProbeLog(("%s.%s(%s)  %s"):format(tblName, k, table.concat(parts, ", "), stamp(f)))
                        end)
                    end
                end
            end
            if C_VoiceChat and C_VoiceChat.SpeakText then
                pcall(hooksecurefunc, C_VoiceChat, "SpeakText", function(voiceID, text, dest, rate, volume)
                    if not f.armed then return end
                    PRIO:ProbeLog(("SpeakText  text=%s  dest=%s  %s"):format(fmt(text), fmt(dest), stamp(f)))
                end)
            end
            f.hookTable = hookTable
        end
        local f = PRIO._ttsLogger
        f.armed = not f.armed; f.t0 = GetTime()
        if f.armed then
            PRIO:ProbeLog("---- tts watch ARMED ----")
            -- what audio-alert APIs exist? hook any new namespaces we find (once each)
            f.hooked = f.hooked or {}
            local found = {}
            for name, v in pairs(_G) do
                if type(name) == "string" and (name:find("AudioAlert") or name:find("CombatAudio") or name:find("AudioAssist")) then
                    found[#found + 1] = name .. "(" .. type(v) .. ")"
                    if type(v) == "table" and name:find("^C_") and not f.hooked[name] then
                        f.hooked[name] = true
                        local keys = {}
                        for k, fn in pairs(v) do if type(fn) == "function" then keys[#keys + 1] = k end end
                        table.sort(keys)
                        PRIO:ProbeLog(name .. " functions: " .. table.concat(keys, ", "))
                        f.hookTable(name, v)
                    end
                end
            end
            table.sort(found)
            PRIO:ProbeLog("audio-alert globals: " .. (#found > 0 and table.concat(found, ", ") or "none"))
            -- The manager is LUA: hook its methods (on the live instance) so we see WHICH alert
            -- fires (health vs resource vs target), even when the spoken numbers are secret.
            -- Also dump the constants/enums so GetSpecSetting(0)/(1) can be decoded.
            local function dumpTable(label, t, depth)
                if type(t) ~= "table" then return end
                local keys = {}
                for k in pairs(t) do keys[#keys + 1] = tostring(k) end
                table.sort(keys)
                for _, k in ipairs(keys) do
                    local v = t[k]; if v == nil then v = t[tonumber(k)] end
                    if type(v) == "table" and depth > 0 then
                        dumpTable(label .. "." .. k, v, depth - 1)
                    elseif type(v) ~= "function" then
                        PRIO:ProbeLog(("  %s.%s = %s"):format(label, k, fmt(v)))
                    end
                end
            end
            if not f.constDumped then
                f.constDumped = true
                pcall(dumpTable, "CombatAudioAlertConstants", CombatAudioAlertConstants, 2)
                if Enum then
                    for en, et in pairs(Enum) do
                        if type(en) == "string" and en:find("CombatAudio") then pcall(dumpTable, "Enum." .. en, et, 0) end
                    end
                end
            end
            local mgr = CombatAudioAlertManager
            if type(mgr) == "table" and not f.hooked.manager then
                f.hooked.manager = true
                local names, seen = {}, {}
                local function collect(t)
                    for k, v in pairs(t) do
                        if type(k) == "string" and type(v) == "function" and not seen[k] then seen[k] = true; names[#names + 1] = k end
                    end
                end
                collect(mgr)
                if type(CombatAudioAlertManagerMixin) == "table" then collect(CombatAudioAlertManagerMixin) end
                table.sort(names)
                PRIO:ProbeLog("CombatAudioAlertManager methods: " .. table.concat(names, ", "))
                local noisy = { OnUpdate = true, OnEvent = false }
                for _, k in ipairs(names) do
                    if not noisy[k] and type(mgr[k]) == "function" then
                        pcall(hooksecurefunc, mgr, k, function(self, ...)
                            if not f.armed then return end
                            -- skip other units (nameplates / target spam): player + power only
                            local a1 = ...
                            if type(a1) == "string" and a1 ~= "player" and not a1:find("^[A-Z_]+$") then return end
                            if k == "IsWatchingUnitHealth" or k == "ShouldConsiderUnitHealth" or k == "IsSayPartyHealthEnabled"
                                or k == "IsInPartyHealthMode" or k == "CancelHealthPulseSampleTimer" or k == "IsWatchingPowerToken" then return end
                            -- after an update, show what the manager STORED (raw % and last announced %)
                            if k == "ProcessPlayerPowerUpdate" or k == "ProcessUnitHealthChange" then
                                local raw, ann
                                if k == "ProcessPlayerPowerUpdate" then
                                    local pt = Enum and Enum.PowerType and Enum.PowerType[a1] or 6
                                    raw = self.lastPlayerPowerPercent and self.lastPlayerPowerPercent[pt]
                                    ann = self.lastPlayerPowerAnnouncePercent and self.lastPlayerPowerAnnouncePercent[pt]
                                else
                                    raw = self.lastUnitHealthPercent and self.lastUnitHealthPercent[a1]
                                    ann = self.lastUnitHealthAnnouncePercent and self.lastUnitHealthAnnouncePercent[a1]
                                end
                                PRIO:ProbeLog(("MGR:%s(%s)  stored raw=%s announced=%s  %s"):format(k, fmt(a1), fmt(raw), fmt(ann), stamp(f)))
                                return
                            end
                            local parts = {}
                            for i = 1, math.min(select("#", ...), 5) do parts[#parts + 1] = fmt((select(i, ...))) end
                            PRIO:ProbeLog(("MGR:%s(%s)  %s"):format(k, table.concat(parts, ", "), stamp(f)))
                        end)
                    end
                end
            end
            if C_AddOns and C_AddOns.GetNumAddOns then
                local addons = {}
                for i = 1, C_AddOns.GetNumAddOns() do
                    local name = C_AddOns.GetAddOnInfo(i)
                    if name and (name:find("Audio") or name:find("TextToSpeech") or name:find("Accessib")) then
                        addons[#addons + 1] = name .. (C_AddOns.IsAddOnLoaded(name) and "(loaded)" or "")
                    end
                end
                PRIO:ProbeLog("audio addons: " .. (#addons > 0 and table.concat(addons, ", ") or "none listed"))
            end
        else
            PRIO:ProbeLog("---- tts watch off ----")
        end
        print("|cff0cd29fPRIO|r tts watch: " .. (f.armed
            and "|cff0cd29fARMED|r -- turn on the health audio alert, drop below its %, then /prio ttswatch"
            or "off"))
    elseif msg == "lowhpwatch" then
        -- LOW HEALTH probe. Health is secret, but Blizzard's own UI still reacts to it. Logs
        -- (to the probe log window) every change of:
        --   * COMBAT_TEXT_UPDATE types (the "Low Health" floating text = HEALTH_LOW),
        --   * LowHealthFrame shown / alpha (the red screen-edge warning),
        --   * the Player Frame / Personal Resource health bar COLOR,
        -- each next to the time, so we can see which (if any) flips when you get low.
        local API = PRIO.API
        local function fmt(v)
            if v == nil then return "nil" end
            if API.IsSecret(v) then return "SECRET" end
            if type(v) == "number" then return ("%.2f"):format(v) end
            return tostring(v)
        end
        local function barColor(bar)
            if not (bar and bar.GetStatusBarColor) then return "no bar" end
            local ok, r, g, b = pcall(bar.GetStatusBarColor, bar)
            if not ok then return "threw" end
            return fmt(r) .. "," .. fmt(g) .. "," .. fmt(b)
        end
        local function bars()
            local pf = PlayerFrame
            local hb = pf and pf.PlayerFrameContent and pf.PlayerFrameContent.PlayerFrameContentMain
                and pf.PlayerFrameContent.PlayerFrameContentMain.HealthBarsContainer
                and pf.PlayerFrameContent.PlayerFrameContentMain.HealthBarsContainer.HealthBar
            local prd = PersonalResourceDisplayFrame
            local pb = prd and ((prd.HealthBarsContainer and (prd.HealthBarsContainer.healthBar or prd.HealthBarsContainer.HealthBar))
                or prd.healthbar or prd.HealthBar)
            return hb, pb
        end
        local function snapshot()
            local lh = LowHealthFrame
            local shown, alpha = "no frame", ""
            if lh then
                local okS, s = pcall(lh.IsShown, lh); shown = okS and fmt(s) or "threw"
                local okA, a = pcall(lh.GetAlpha, lh); alpha = okA and fmt(a) or "threw"
            end
            local hb, pb = bars()
            return ("LowHealthFrame=%s/%s  PlayerBar=%s  PRDBar=%s"):format(shown, alpha, barColor(hb), barColor(pb))
        end
        if not PRIO._lowHpLogger then
            local f = CreateFrame("Frame")
            f:SetScript("OnEvent", function(self, event, a1, a2)
                if not self.armed then return end
                if event == "COMBAT_TEXT_UPDATE" then
                    PRIO:ProbeLog(("COMBAT_TEXT_UPDATE  type=%s  arg2=%s  @%.2f"):format(fmt(a1), fmt(a2), GetTime() - self.t0))
                end
            end)
            f:RegisterEvent("COMBAT_TEXT_UPDATE")
            f:SetScript("OnUpdate", function(self, el)
                if not self.armed then return end
                self.acc = (self.acc or 0) + el
                if self.acc < 0.1 then return end
                self.acc = 0
                local snap = snapshot()
                if snap ~= self.last then
                    self.last = snap
                    PRIO:ProbeLog(("%s  @%.2f %s"):format(snap, GetTime() - self.t0,
                        InCombatLockdown() and "[combat]" or "[ooc]"))
                end
            end)
            PRIO._lowHpLogger = f
        end
        local f = PRIO._lowHpLogger
        f.armed = not f.armed; f.t0 = GetTime(); f.last = nil
        PRIO:ProbeLog(f.armed and "---- low health watch ARMED: get below ~30% and back ----" or "---- low health watch off ----")
        print("|cff0cd29fPRIO|r low health watch: " .. (f.armed
            and "|cff0cd29fARMED|r -- take damage to under 30% (dummy pack / fall damage), then /prio lowhpwatch"
            or "off"))
    elseif msg == "cltwatch" then
        -- COMBAT LOG TEXT probe. The chat Combat Log tab prints "Your X energized You N (Runic
        -- Power)". Can an addon see that text in combat? Those lines don't go through
        -- ChatFrame:AddMessage (the hook saw nothing), so this polls every chat frame's message
        -- buffer (GetNumMessages / GetMessageInfo) and logs, per new line: SECRET or readable,
        -- and for readable Runic Power lines the parsed amount. (Registering the raw combat log
        -- event is Blizzard-only now -- it pops "PRIO has been blocked" -- so we don't.)
        local API = PRIO.API
        local W = PRIO._cltWatch2
        local function frames()
            local list = {}
            for i = 1, (NUM_CHAT_WINDOWS or 10) do
                local cf = _G["ChatFrame" .. i]
                if cf and cf.GetNumMessages then list[#list + 1] = cf end
            end
            if COMBATLOG and COMBATLOG.GetNumMessages then list[#list + 1] = COMBATLOG end
            return list
        end
        local function plainOf(text)
            return (text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|H.-|h(.-)|h", "%1"))
        end
        if not W then
            W = CreateFrame("Frame")
            PRIO._cltWatch2 = W
            W:SetScript("OnUpdate", function(self, el)
                if not self.armed then return end
                self.acc = (self.acc or 0) + el
                if self.acc < 0.1 then return end
                self.acc = 0
                local tag = InCombatLockdown() and "[combat]" or "[ooc]"
                for _, cf in ipairs(frames()) do
                    local name = cf:GetName() or "?"
                    local okN, n = pcall(cf.GetNumMessages, cf)
                    if not okN or n == nil or API.IsSecret(n) then
                        if not self.nWarned then self.nWarned = true
                            PRIO:ProbeLog(name .. " GetNumMessages " .. (okN and "SECRET/nil" or ("threw: " .. tostring(n)))) end
                    else
                        local last = self.seen[name]
                        if last == nil or n < last then last = n end   -- first look / buffer trimmed
                        for i = last + 1, n do
                            local okI, text = pcall(cf.GetMessageInfo, cf, i)
                            if not okI then
                                self.secret = self.secret + 1
                                if self.secret <= 3 then PRIO:ProbeLog(name .. " GetMessageInfo threw: " .. tostring(text)) end
                            elseif text == nil then
                                -- nothing
                            elseif API.IsSecret(text) then
                                self.secret = self.secret + 1
                                if self.secret <= 5 or self.secret % 25 == 0 then
                                    PRIO:ProbeLog(("%s  line SECRET (#%d)  %s  @%.2f"):format(name, self.secret, tag, GetTime() - self.t0))
                                end
                            elseif type(text) == "string" then
                                self.clean = self.clean + 1
                                local plain = plainOf(text)
                                if plain:find("Runic Power", 1, true) or plain:find("energiz", 1, true) then
                                    local amt = plain:match("(%d+) %(Runic Power%)") or plain:match("(%d+) Runic Power")
                                    local over = plain:match("%((%d+) Overenergized%)")
                                    PRIO:ProbeLog(("%s  RP +%s%s  %s  @%.2f  | %s"):format(name, amt or "?",
                                        over and (" (over " .. over .. ")") or "", tag, GetTime() - self.t0, plain))
                                elseif self.clean <= 3 then
                                    PRIO:ProbeLog(("%s  readable line  %s | %s"):format(name, tag, plain:sub(1, 80)))
                                end
                            end
                        end
                        self.seen[name] = n
                    end
                end
            end)
        end
        W.armed = not W.armed; W.t0 = GetTime(); W.secret = 0; W.clean = 0; W.seen = {}; W.nWarned = nil
        if W.armed then
            local names = {}
            for _, cf in ipairs(frames()) do names[#names + 1] = cf:GetName() or "?" end
            PRIO:ProbeLog("---- combat log text watch ARMED  frames: " .. table.concat(names, ", ") .. " ----")
        else
            PRIO:ProbeLog(("---- combat log text watch off  (readable lines %d, secret %d) ----"):format(W.clean, W.secret))
        end
        print("|cff0cd29fPRIO|r combat log text watch: " .. (W.armed
            and "|cff0cd29fARMED|r -- keep the Combat Log tab open, hit the dummy ~15s, then /prio cltwatch"
            or "off"))
    elseif msg == "ctwatch" then
        -- FLOATING COMBAT TEXT probe (how MidnightFCT shows power gains). On COMBAT_TEXT_UPDATE
        -- ENERGIZE / PERIODIC_ENERGIZE, calls C_CombatText.GetCurrentEventInfo() and logs each
        -- return as a number, a string, or SECRET. A clean number = exact RP gains.
        local API = PRIO.API
        local function fmt(v)
            if v == nil then return "nil" end
            if API.IsSecret(v) then return "SECRET" end
            return tostring(v)
        end
        local W = PRIO._ctWatch
        if not W then
            W = CreateFrame("Frame")
            PRIO._ctWatch = W
            W:RegisterEvent("COMBAT_TEXT_UPDATE")
            W:SetScript("OnEvent", function(self, _, mtype, e2, e3, e4)
                if not self.armed then return end
                local t = fmt(mtype)
                if t ~= "ENERGIZE" and t ~= "PERIODIC_ENERGIZE" then
                    self.other[t] = (self.other[t] or 0) + 1
                    return
                end
                local get = (C_CombatText and C_CombatText.GetCurrentEventInfo) or GetCurrentCombatTextEventInfo
                local r = { n = 0 }
                if get then r = { n = select("#", pcall(get)), pcall(get) } end
                local parts = {}
                for i = 2, math.max(r.n, 2) do parts[#parts + 1] = fmt(r[i]) end
                PRIO:ProbeLog(("%s  event(%s, %s, %s)  info(%s)  %s @%.2f"):format(t, fmt(e2), fmt(e3), fmt(e4),
                    get and (tostring(r[1]) .. ": " .. table.concat(parts, ", ")) or "no getter",
                    InCombatLockdown() and "[combat]" or "[ooc]", GetTime() - self.t0))
            end)
        end
        W.armed = not W.armed; W.t0 = GetTime()
        if W.armed then
            W.other = {}
            if C_CombatText and C_CombatText.SetActiveUnit then pcall(C_CombatText.SetActiveUnit, "player") end
            PRIO:ProbeLog(("---- combat text watch ARMED  (enableFloatingCombatText=%s, floatingCombatTextEnergyGains=%s) ----")
                :format(tostring(GetCVar and GetCVar("enableFloatingCombatText")), tostring(GetCVar and GetCVar("floatingCombatTextEnergyGains"))))
        else
            local o = {}
            for k, v in pairs(W.other or {}) do o[#o + 1] = k .. "=" .. v end
            PRIO:ProbeLog("---- combat text watch off  other types: " .. (#o > 0 and table.concat(o, ", ") or "none") .. " ----")
        end
        print("|cff0cd29fPRIO|r combat text watch: " .. (W.armed
            and "|cff0cd29fARMED|r -- hit the dummy ~15s (Heart Strike, Death Strike), then /prio ctwatch"
            or "off"))
    elseif msg == "log" then
        PRIO:ToggleProbeLog()
    elseif msg == "cdprobe" then
        -- Dump raw cooldown/override/charge reads for the current spec's cooldown-tracked
        -- spells straight to /prio log (run IN COMBAT while a spell is on CD).
        local API = PRIO.API
        local id = API.GetSpecID(); local spec = id and PRIO.specs and PRIO.specs[id]
        if not spec then print("|cff0cd29fPRIO|r: no supported spec active."); return end
        local function fmt(v)
            if v == nil then return "nil" end
            if issecretvalue and issecretvalue(v) then return "<SECRET>" end
            return tostring(v)
        end
        PRIO:ProbeLog(("---- cdprobe (%s, %s) ----"):format(spec.key or "?", InCombatLockdown() and "combat" or "ooc"))
        for key in pairs(spec.cooldownTrack or {}) do
            local sid = spec.spells and spec.spells[key]
            if sid then
                local ovr = C_Spell and C_Spell.GetOverrideSpell and select(2, pcall(C_Spell.GetOverrideSpell, sid))
                local info = C_Spell and C_Spell.GetSpellCooldown and select(2, pcall(C_Spell.GetSpellCooldown, sid))
                local isAct = type(info) == "table" and fmt(info.isActive) or "no-tbl"
                local isGcd = type(info) == "table" and fmt(info.isOnGCD) or "no-tbl"
                local st    = type(info) == "table" and fmt(info.startTime) or "no-tbl"
                local dur   = type(info) == "table" and fmt(info.duration) or "no-tbl"
                local rem   = PRIO.Engine and PRIO.Engine.CooldownRemaining and PRIO.Engine:CooldownRemaining(sid)
                local exp   = PRIO.Engine and PRIO.Engine.P and PRIO.Engine.P.cdExpire and PRIO.Engine.P.cdExpire[sid]
                local chg   = C_Spell and C_Spell.GetSpellCharges and select(2, pcall(C_Spell.GetSpellCharges, sid))
                local chgS  = type(chg) == "table" and (fmt(chg.currentCharges) .. "/" .. fmt(chg.maxCharges)) or "nil"
                PRIO:ProbeLog(("%-16s sid=%d ovr=%s ready=%s usable=%s chg=%s rem=%s exp=%s | isActive=%s isOnGCD=%s start=%s dur=%s"):format(
                    key, sid, fmt(ovr), fmt(API.IsReady(sid)), fmt(API.IsUsable(sid)), chgS,
                    fmt(rem), exp and string.format("%.1fs", exp - GetTime()) or "nil",
                    isAct, isGcd, st, dur))
            end
        end
        local ev = PRIO.Engine and PRIO.Engine.Evaluate and PRIO.Engine:Evaluate()
        if ev then
            local q = {}
            for _, x in ipairs(ev.queue or {}) do q[#q + 1] = (x.name or "?") .. (x.notReady and "(dim)" or "") end
            PRIO:ProbeLog(("EVAL mode=%s primary=%s%s  queue=[%s]"):format(
                tostring(ev.modeLabel), ev.primary and ev.primary.name or "nil",
                ev.primary and ev.primary.notReady and "(dim)" or "", table.concat(q, ", ")))
        end
        PRIO:ToggleProbeLog()
    elseif msg == "salvoprobe" then
        -- Arcane Salvo event probe: logs UNIT_AURA updateInfo, COMBAT_TEXT_UPDATE,
        -- casts/channels, and live Salvo/OPM/Barrage-glow state to /prio log.
        PRIO._salvoProbe = PRIO._salvoProbe or {}
        local W = PRIO._salvoProbe
        if not W.frame then
            W.frame = CreateFrame("Frame")
            W.frame:RegisterUnitEvent("UNIT_AURA", "player")
            W.frame:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
            W.frame:RegisterUnitEvent("UNIT_SPELLCAST_CHANNEL_START", "player")
            W.frame:RegisterEvent("COMBAT_TEXT_UPDATE")
            W.frame:SetScript("OnEvent", function(_, ev, a1, a2, a3)
                if not W.armed then return end
                local dt = GetTime() - (W.t0 or GetTime())
                local tag = InCombatLockdown() and "[combat]" or "[ooc]"
                local API = PRIO.API
                local sUp = API.IsAuraActive(1242974)
                local sCnt = API.AuraStackCount(1242974)
                local opm = API.IsAuraActive(1277009)
                local bGlow = API.SpellGlowing(44425)
                local state = ("salvo=%s(%s) opm=%s glow=%s"):format(
                    tostring(sUp), tostring(sCnt), tostring(opm), tostring(bGlow))
                if ev == "UNIT_AURA" then
                    local info = type(a2) == "table" and a2 or {}
                    local nAdd = info.addedAuras and #info.addedAuras or 0
                    local nUpd = info.updatedAuraInstanceIDs and #info.updatedAuraInstanceIDs or 0
                    local nRem = info.removedAuraInstanceIDs and #info.removedAuraInstanceIDs or 0
                    if nAdd > 0 or nUpd > 0 or nRem > 0 then
                        PRIO:ProbeLog(("UNIT_AURA +%d ~%d -%d  %s  %s @%.2f"):format(nAdd, nUpd, nRem, state, tag, dt))
                    end
                elseif ev == "COMBAT_TEXT_UPDATE" then
                    PRIO:ProbeLog(("CTU(%s)  %s  %s @%.2f"):format(tostring(a1), state, tag, dt))
                else
                    local name = API.SpellName(a3) or tostring(a3)
                    PRIO:ProbeLog(("%s %s(%s)  %s  %s @%.2f"):format(ev, name, tostring(a3), state, tag, dt))
                end
            end)
        end
        W.armed = not W.armed; W.t0 = GetTime()
        PRIO:ProbeLog(W.armed and "---- salvoprobe ARMED ----" or "---- salvoprobe off ----")
        print("|cff0cd29fPRIO|r salvoprobe: " .. (W.armed
            and "|cff0cd29fARMED|r -- cast Blast/Missiles/OPM/Barrage on dummy, then /prio salvoprobe & /prio log"
            or "off"))
    elseif msg == "audiosetup" or msg:match("^audiosetup %d+$") then
        PRIO:AudioSetup(tonumber(msg:match("%d+")) or 30)
    elseif msg == "resourcedebug" or msg == "resdebug" or msg == "res" then
        if PRIO.ResourceDebug then PRIO.ResourceDebug:Toggle() end
    elseif msg == "rpwatch" then
        -- Runic Power probe (Blood). The value is secret in combat, but does the CHANGE event
        -- still fire? Logs every RUNIC_POWER event with ms since our last cast, the value (or
        -- SECRET), Death Strike's clean can't-afford flag, and Blizzard's Assisted Combat
        -- suggestion. What we want to learn:
        --   * do events fire in combat at all (UNIT_POWER_FREQUENT vs UNIT_POWER_UPDATE)?
        --   * one event per Heartbreaker target hit, or one per Heart Strike?
        --   * events with no cast near them = Runic Attenuation (+3 from auto attacks)?
        local API = PRIO.API
        local RP = (Enum and Enum.PowerType and Enum.PowerType.RunicPower) or 6
        if not PRIO._rpLogger then
            local f = CreateFrame("Frame")
            f.t0, f.castName, f.n, f.lastAssist = 0, nil, 0, nil
            local function fmt(v)
                if API.IsSecret(v) then return "|cffe0685aSECRET|r" end
                return tostring(v)
            end
            local function assist()
                local n = API.AssistNext and API.AssistNext()
                return n, n and (API.SpellName(n) or ("#" .. n)) or "off/secret"
            end
            f:SetScript("OnEvent", function(self, event, a1, a2, a3)
                if not self.armed then return end
                if event == "UNIT_SPELLCAST_SUCCEEDED" then
                    if a1 ~= "player" then return end
                    local sid = API.SafeNum(a3)
                    if self.castName and self.n > 0 then
                        print(("   |cff5a6a76-> %d RP event(s) after %s|r"):format(self.n, self.castName))
                    end
                    self.t0, self.n = GetTime(), 0
                    self.castName = sid and API.SpellName(sid) or "?"
                    print(("|cff6fb3ff%s|r"):format(self.castName))
                    return
                end
                if a1 ~= "player" or a2 ~= "RUNIC_POWER" then return end
                self.n = self.n + 1
                local ok, v = pcall(UnitPower, "player", RP)
                local ms = self.t0 > 0 and math.floor((GetTime() - self.t0) * 1000) or -1
                local ds = API.InsufficientPower and API.InsufficientPower(49998)
                local _, aName = assist()
                print(("   %s @ |cffffd200%s|r  RP=%s  DS:%s  Blizzard:%s  %s"):format(
                    event == "UNIT_POWER_FREQUENT" and "FREQ" or "UPD",
                    ms >= 0 and (ms .. "ms") or "no cast",
                    ok and fmt(v) or "threw",
                    ds == true and "|cffe0685acan't afford|r" or ds == false and "|cff0cd29fok|r" or "?",
                    aName,
                    InCombatLockdown() and "|cff0cd29f[combat]|r" or "|cffe0a03a[ooc]|r"))
            end)
            f:RegisterEvent("UNIT_SPELLCAST_SUCCEEDED")
            f:RegisterEvent("UNIT_POWER_FREQUENT")
            f:RegisterEvent("UNIT_POWER_UPDATE")
            -- Assisted Combat suggestion changes, polled (no event to hang it on).
            f:SetScript("OnUpdate", function(self, el)
                if not self.armed then return end
                self.acc = (self.acc or 0) + el
                if self.acc < 0.1 then return end
                self.acc = 0
                local n, name = assist()
                if n ~= self.lastAssist then
                    self.lastAssist = n
                    print(("   |cffc79c6eBlizzard now suggests: %s|r"):format(name))
                end
            end)
            PRIO._rpLogger = f
        end
        local f = PRIO._rpLogger
        f.armed = not f.armed; f.t0, f.n, f.castName, f.lastAssist = 0, 0, nil, nil
        print("|cff0cd29fPRIO|r rp watch: " .. (f.armed
            and "|cff0cd29fARMED|r -- fight a dummy pack for ~30s, then /prio rpwatch again and screenshot chat"
            or "off"))
    elseif msg == "pandemic" then
        StaticPopup_Show("PRIO_PANDEMIC_TIP")
    elseif msg == "runes" or msg == "runeswatch" then
        -- Can Death Knight runes be read in combat the way combo points are? Three carriers:
        --   (1) UnitPower(Runes)   -> ready-rune count as a power (the combo-point path),
        --   (2) GetRuneCooldown(i) -> per-rune start/duration/ready (lets us time the NEXT rune),
        --   (3) IsSpellUsable      -> insufficientPower on a rune spender (yes/no fallback).
        -- Run OOC first (always readable), then IN COMBAT. "/prio runes watch" toggles a
        -- live logger that prints both counts on every rune change.
        local API = PRIO.API
        local RUNES = (Enum and Enum.PowerType and Enum.PowerType.Runes) or 5
        local function fmt(v)
            if API.IsSecret(v) then return "|cffe0685aSECRET|r" end
            if type(v) == "number" then return (("%.2f"):format(v):gsub("%.00$", "")) end
            return tostring(v)
        end
        -- Ready count from the per-rune API, or nil if any field is secret/unavailable.
        local function readyFromCooldowns()
            if not GetRuneCooldown then return nil end
            local n = 0
            for i = 1, 6 do
                local ok, _, _, ready = pcall(GetRuneCooldown, i)
                if not ok or API.IsSecret(ready) then return nil end
                if ready then n = n + 1 end
            end
            return n
        end
        if msg == "runeswatch" then
            if not PRIO._runeLogger then
                local f = CreateFrame("Frame")
                f:SetScript("OnEvent", function(self, event, a1, a2)
                    if not self.armed then return end
                    if event == "UNIT_POWER_UPDATE" and (a1 ~= "player" or a2 ~= "RUNES") then return end
                    local ok, p = pcall(UnitPower, "player", RUNES)
                    local cd = readyFromCooldowns()
                    print(("   |cff6fb3ff%s|r%s  UnitPower=%s  cooldowns=%s  %s"):format(event,
                        event == "RUNE_POWER_UPDATE" and (" #" .. fmt(a1) .. " added=" .. fmt(a2)) or "",
                        ok and fmt(p) or "threw", cd and tostring(cd) or "|cffe0685asecret/nil|r",
                        InCombatLockdown() and "|cff0cd29f[combat]|r" or "|cffe0a03a[ooc]|r"))
                end)
                f:RegisterEvent("RUNE_POWER_UPDATE")
                f:RegisterEvent("UNIT_POWER_UPDATE")
                PRIO._runeLogger = f
            end
            local f = PRIO._runeLogger
            f.armed = not f.armed
            print("|cff0cd29fPRIO|r runes watch: " .. (f.armed
                and "|cff0cd29fARMED|r -- spend runes on a dummy, in and out of combat"
                or "off"))
            return
        end
        print(("|cff0cd29fPRIO|r rune probe (%s):")
            :format(InCombatLockdown() and "|cff0cd29fIN COMBAT|r" or "|cffe0a03aOOC - values always readable here|r"))
        -- 1) Power path
        local okc, cur = pcall(UnitPower, "player", RUNES)
        local okm, mx  = pcall(UnitPowerMax, "player", RUNES)
        print(("|cff6fb3ffUnitPower(Runes=%d):|r %s / %s   pct=%s"):format(RUNES,
            okc and fmt(cur) or "threw", okm and fmt(mx) or "threw", fmt(API.PowerPercent(RUNES))))
        -- 2) Per-rune cooldowns
        if GetRuneCooldown then
            print("|cff6fb3ffGetRuneCooldown(i):|r  start / duration / ready  (remaining)")
            local now = GetTime()
            for i = 1, 6 do
                local ok, start, dur, ready = pcall(GetRuneCooldown, i)
                if not ok then
                    print(("   #%d |cffe0685athrew:|r %s"):format(i, tostring(start)))
                else
                    local rem = ""
                    if not (API.IsSecret(start) or API.IsSecret(dur)) and type(start) == "number"
                        and type(dur) == "number" and start > 0 then
                        rem = ("  (%.1fs)"):format(math.max(0, start + dur - now))
                    end
                    print(("   #%d  %s / %s / %s%s"):format(i, fmt(start), fmt(dur), fmt(ready), rem))
                end
            end
            local cd = readyFromCooldowns()
            print("   ready (counted): " .. (cd and ("|cff0cd29f" .. cd .. "|r") or "|cffe0685asecret/nil|r"))
        else
            print("|cffe0685aGetRuneCooldown missing|r")
        end
        -- 3) Usability fallback on known rune spenders
        print("|cff6fb3ffIsSpellUsable on rune spenders:|r")
        local SPENDERS = { 49020, 49184, 206930, 50842, 85948, 55090, 207311 }  -- Obliterate, Howling Blast, Heart Strike, Blood Boil, Festering/Scourge Strike, Clawing Shadows
        for _, sid in ipairs(SPENDERS) do
            if API.IsKnown(sid) and C_Spell and C_Spell.IsSpellUsable then
                local ok, u, np = pcall(C_Spell.IsSpellUsable, sid)
                if type(u) == "table" then np = u.insufficientPower; u = u.isUsable end
                print(("   %-18s usable=%s noPower=%s"):format(API.SpellName(sid) or tostring(sid),
                    ok and fmt(u) or "threw", ok and fmt(np) or "threw"))
            end
        end
    elseif msg == "power" then
        -- Validate which class resources read clean vs. secret. Run IN COMBAT on the
        -- class you care about -- everything is readable out of combat.
        local API = PRIO.API
        local E = Enum and Enum.PowerType or {}
        local LIST = {
            { "Mana", E.Mana or 0 }, { "Rage", E.Rage or 1 }, { "Focus", E.Focus or 2 },
            { "Energy", E.Energy or 3 }, { "ComboPoints", E.ComboPoints or 4 },
            { "Runes", E.Runes or 5 }, { "RunicPower", E.RunicPower or 6 },
            { "SoulShards", E.SoulShards or 7 }, { "AstralPower", E.LunarPower or 8 },
            { "HolyPower", E.HolyPower or 9 }, { "Maelstrom", E.Maelstrom or 11 },
            { "Chi", E.Chi or 12 }, { "Insanity", E.Insanity or 13 },
            { "ArcaneCharges", E.ArcaneCharges or 16 }, { "Fury", E.Fury or 17 },
            { "Pain", E.Pain or 18 }, { "Essence", E.Essence or 19 },
        }
        print(("|cff0cd29fPRIO|r power readability (%s):")
            :format(InCombatLockdown() and "|cff0cd29fin combat|r" or "|cffe0a03aOUT of combat - values are always readable here|r"))
        for _, p in ipairs(LIST) do
            local ok, v = pcall(UnitPower, "player", p[2])
            local mx = select(2, pcall(UnitPowerMax, "player", p[2]))
            local secret = ok and API.IsSecret(v)
            local maxN = (not API.IsSecret(mx)) and tonumber(mx) or nil
            if maxN and maxN > 0 then                       -- only classes-relevant resources
                local shown = secret and "|cffe0685aSECRET|r"
                    or ("|cff0cd29f" .. tostring(tonumber(v) or "?") .. "|r / " .. maxN)
                print(string.format("   %-14s %s", p[1], shown))
            end
        end
        print("|cff5a6a76(only resources your class has a max for are shown)|r")
    else
        if PRIO.Options then PRIO.Options:Toggle() end
    end
end
