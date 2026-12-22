-- Options.lua ------------------------------------------------------------------
-- Standalone options window built to the EllesmereUI-style mockup: a grouped
-- sidebar on the left, a header band with an accent underline, and pages of
-- hand-built widgets (from UI.lua) on the right.
--------------------------------------------------------------------------------

local ADDON, PRIO = ...
local API = PRIO.API
local UI  = PRIO.UI
local C   = UI.C
local Options = {}
PRIO.Options = Options

local win, sidebar, header, scroll, content
local navButtons = {}
local kids = {}          -- content widgets, rebuilt per page
local statusRows = {}    -- priority rows w/ live condition dots, rebuilt per page
local currentPage = "display"
local editMode = "st"    -- which list the Priorities page is EDITING (independent of db.mode)

local DOTCOL = {
    pass = { 0.047, 0.824, 0.616 }, fail = { 0.88, 0.41, 0.35 }, open = { 0.878, 0.627, 0.227 },
    unknown = { 0.35, 0.40, 0.46 },   -- spell not known / not talented -> won't fire
}

local SIDEBAR_W = 192

local function AfterChange()
    if PRIO.Display then PRIO.Display:Refresh() end
    PRIO:StartTicker(); PRIO:Tick()
end

--------------------------------------------------------------------------------
-- Content layout helpers (a running Y cursor)
--------------------------------------------------------------------------------
local cursorY, contentW

local function Track(f) kids[#kids + 1] = f; return f end

local function Section(text)
    cursorY = cursorY + 10
    local r = Track(CreateFrame("Frame", nil, content))
    r:SetSize(contentW, 20)
    r:SetPoint("TOPLEFT", 0, -cursorY)
    local fs = UI.FontD(r, 11.5, C.faint)
    fs:SetPoint("LEFT", 0, 0)
    fs:SetText(text:upper())
    local line = UI.Solid(r, "ARTWORK", { 1, 1, 1 }, 0.06)
    line:SetPoint("LEFT", fs, "RIGHT", 10, 0)
    line:SetPoint("RIGHT", 0, 0); line:SetHeight(1)
    cursorY = cursorY + 26
end

-- Labeled setting row; build(widgetParent, row) anchors the control to the RIGHT.
local function SettingRow(label, h, build)
    local r = Track(CreateFrame("Frame", nil, content))
    r:SetSize(contentW, h or 30)
    r:SetPoint("TOPLEFT", 0, -cursorY)
    local fs = UI.Font(r, 13, C.text)
    fs:SetPoint("LEFT", 0, 0)
    fs:SetText(label)
    build(r)
    cursorY = cursorY + (h or 30) + 6
    return r
end

--------------------------------------------------------------------------------
-- Pages
--------------------------------------------------------------------------------
local Pages = {}

function Pages.display()
    local db = PRIO.db
    Section("Icons")
    SettingRow("Icons in queue", 26, function(r)
        local s = UI.Slider(r, 200, 0, 5, 1, function() return db.numQueue end,
            function(v) db.numQueue = v end, AfterChange)
        s:SetPoint("RIGHT", 0, 0)
    end)
    SettingRow("Primary size", 26, function(r)
        local s = UI.Slider(r, 200, 32, 96, 2, function() return db.primarySize end,
            function(v) db.primarySize = v end, AfterChange, " px")
        s:SetPoint("RIGHT", 0, 0)
    end)
    SettingRow("Queue size", 26, function(r)
        local s = UI.Slider(r, 200, 24, 80, 2, function() return db.queueSize end,
            function(v) db.queueSize = v end, AfterChange, " px")
        s:SetPoint("RIGHT", 0, 0)
    end)
    SettingRow("Spacing", 26, function(r)
        local s = UI.Slider(r, 200, 0, 30, 1, function() return db.spacing end,
            function(v) db.spacing = v end, AfterChange, " px")
        s:SetPoint("RIGHT", 0, 0)
    end)
    SettingRow("Growth direction", 30, function(r)
        local seg = UI.Segmented(r, {
            { value = "RIGHT", text = "Right" }, { value = "LEFT", text = "Left" },
            { value = "UP", text = "Up" },       { value = "DOWN", text = "Down" },
        }, function() return db.growth end, function(v) db.growth = v end, AfterChange)
        seg:SetPoint("RIGHT", 0, 0)
    end)

    Section("Text & Style")
    local function tog(label, key)
        SettingRow(label, 24, function(r)
            local t = UI.Toggle(r, function() return db[key] end, function(v) db[key] = v end, AfterChange)
            t:SetPoint("RIGHT", 0, 0)
        end)
    end
    tog("Show keybinds", "showKeybinds")
    tog("Show spell names", "showNames")
    tog("Show title", "showTitle")
    tog("Primary glow", "showGlow")
    tog("Cooldown swipe", "showCooldown")
    tog("Proc flash", "showFlash")

    Section("Fonts")
    SettingRow("Font", 30, function(r)
        -- Stock game fonts first, then PRIO's bundled faces (Saira Condensed / Barlow /
        -- Expressway / Fira Sans) so the strip can use the same faces as the options UI.
        local fontOpts = {
            { value = "Fonts\\FRIZQT__.TTF", text = "Friz Quadrata" },
            { value = "Fonts\\ARIALN.TTF",   text = "Arial Narrow" },
            { value = "Fonts\\MORPHEUS.TTF", text = "Morpheus" },
            { value = "Fonts\\SKURRI.TTF",   text = "Skurri" },
            { value = "Fonts\\2002.TTF",     text = "2002" },
        }
        for _, f in ipairs(UI.BUNDLED_FONTS or {}) do
            fontOpts[#fontOpts + 1] = { value = f.path, text = f.name }
        end
        local dd = UI.Dropdown(r, 200, fontOpts,
            function() return db.font end, function(v) db.font = v end, AfterChange)
        dd:SetPoint("RIGHT", 0, 0)
    end)
    SettingRow("Title size", 26, function(r)
        local s = UI.Slider(r, 200, 8, 24, 1, function() return db.titleSize end,
            function(v) db.titleSize = v end, AfterChange, " px")
        s:SetPoint("RIGHT", 0, 0)
    end)
    SettingRow("Keybind size", 26, function(r)
        local s = UI.Slider(r, 200, 8, 28, 1, function() return db.keybindSize end,
            function(v) db.keybindSize = v end, AfterChange, " px")
        s:SetPoint("RIGHT", 0, 0)
    end)
    SettingRow("Name size", 26, function(r)
        local s = UI.Slider(r, 200, 8, 24, 1, function() return db.nameSize end,
            function(v) db.nameSize = v end, AfterChange, " px")
        s:SetPoint("RIGHT", 0, 0)
    end)
end

--------------------------------------------------------------------------------
-- Priority editing helpers
--------------------------------------------------------------------------------
local WHITE = "Interface\\Buttons\\WHITE8x8"
local Cond  = PRIO.Cond
local chipColor = { buff = C.accent, tgt = { 0.54, 0.71, 1 }, res = { 0.88, 0.63, 0.23 } }
local picker

local function CurrentSpec() local id = API.GetSpecID(); return id and PRIO.specs and PRIO.specs[id] end
local function CurrentMode() return editMode end   -- the list being edited (not the live mode)
local editVariant
local encRaid                -- selected raid instanceID on the Encounters page
local encSel                 -- selected encounterID on the Encounters page
local encDiff = 16           -- difficulty being edited (16=Mythic, 15=Heroic, 14=Normal)

local function ActiveVariant(spec)
    if not (spec and spec.priorityVariants and spec.activeHero) then return nil end
    local ok, key = pcall(spec.activeHero)
    return ok and key or nil
end

local function VariantIsValid(spec, key)
    if not (spec and spec.priorityVariants and key) then return false end
    for _, v in ipairs(spec.priorityVariants) do
        if v.key == key then return true end
    end
    return false
end

local function CurrentVariant(spec)
    if not (spec and spec.priorityVariants) then return nil end
    if not VariantIsValid(spec, editVariant) then
        editVariant = ActiveVariant(spec) or (spec.priorityVariants[1] and spec.priorityVariants[1].key)
    end
    return editVariant
end

local function VariantLabel(spec, key)
    if not (spec and spec.priorityVariants and key) then return nil end
    for _, v in ipairs(spec.priorityVariants) do
        if v.key == key then return v.label or v.key end
    end
    return key
end

local function IsCustom(spec, mode, variant)
    local cp = PRIO.db.customPriorities
    if variant then
        return ((cp and cp[spec.key] and cp[spec.key].variants
            and cp[spec.key].variants[variant] and cp[spec.key].variants[variant][mode])
            or (cp and cp[spec.key] and cp[spec.key][mode])) and true or false
    end
    return (cp and cp[spec.key] and cp[spec.key][mode]) and true or false
end

-- Build a plain-text breakdown of a spec/mode priority list (for the copy box).
local function BuildExportText(spec, mode, variant)
    if not spec then return "No supported spec is active." end
    local L = { }
    local variantText = variant and ("  |  " .. VariantLabel(spec, variant)) or ""
    L[#L+1] = ("PRIO v%s  |  %s %s%s  |  %s  (%s)"):format(
        PRIO.version or "?", spec.label or "", spec.className or "",
        variantText, mode:upper(), IsCustom(spec, mode, variant) and "customized" or "default")
    L[#L+1] = ("enemies=%d  mode(auto->)=%s"):format(API.EnemyCount(),
        PRIO.Engine and PRIO.Engine:ResolveMode(API.EnemyCount()) or "?")
    L[#L+1] = string.rep("-", 60)
    local list = PRIO.Engine:EffectiveList(spec.key, mode, variant)
    local S = PRIO.Engine and PRIO.Engine:CurrentState()
    for i, e in ipairs(list) do
        local sid  = PRIO.Engine:EntrySpellID(e)
        local name = (sid and API.SpellName(sid)) or tostring(e.spell)
        -- Same known-check as the engine: follow spec.knownAlias (an override like Blood's
        -- Vampiric Strike 433895 reads not-known outside its proc; the engine checks Heart
        -- Strike instead). Without this, live rows showed as "not known".
        local knownSid = (sid and spec.knownAlias and spec.knownAlias[sid]) or sid
        local known = knownSid and API.IsKnown(knownSid)
        local status = (not known) and "not known"
            or (S and PRIO.Cond.RowStatus(e.cond, S, sid) or "?")
        L[#L+1] = ("%2d. %s (#%s)%s%s\n      when: %s"):format(
            i, name, tostring(sid or "?"),
            e.off and "  [DISABLED]" or "",
            known and "" or "  [not known/talented]",
            PRIO.Cond.Describe(e.cond, sid) .. "   -> " .. status)
    end
    L[#L+1] = string.rep("-", 60)
    L[#L+1] = "Notes (add yours below):"
    L[#L+1] = ""
    return table.concat(L, "\n")
end

function Options:ExportCurrent()
    local spec = CurrentSpec()
    local mode = CurrentMode()
    local variant = CurrentVariant(spec)
    UI.CopyBox("PRIO  Export",
        (spec and (spec.label .. (variant and (" / " .. VariantLabel(spec, variant)) or "") .. " / " .. mode:upper()) or "")
            .. "   —   Ctrl+A, Ctrl+C to copy",
        BuildExportText(spec, mode, variant))
end

-- Copy-on-write: materialize an editable custom list for spec/mode from the default.
local function BuiltInList(spec, mode, variant)
    if variant and spec.priorityByVariant and spec.priorityByVariant[variant] then
        local lists = spec.priorityByVariant[variant]
        return lists[mode] or lists.st
    end
    return spec.priority[mode] or spec.priority.st
end

local function EnsureCustom(spec, mode, variant)
    local cp = PRIO.db.customPriorities
    cp[spec.key] = cp[spec.key] or {}
    local owner = cp[spec.key]
    if variant then
        owner.variants = owner.variants or {}
        owner.variants[variant] = owner.variants[variant] or {}
        owner = owner.variants[variant]
    end
    if not owner[mode] then
        local copy = {}
        local source = (variant and cp[spec.key][mode]) or BuiltInList(spec, mode, variant)
        for i, e in ipairs(source or {}) do
            copy[i] = {
                spell    = e.spell and ((type(e.spell) == "number") and e.spell or spec.spells[e.spell]) or nil,
                sequence = e.sequence or nil,
                action   = e.action or nil,
                cond     = Cond.Copy(e.cond),
                ignoreCD = e.ignoreCD or nil,
                off      = e.off or nil,
            }
        end
        owner[mode] = copy
    end
    return owner[mode]
end

local function IconButton(parent, glyph, enabled, onClick)
    local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
    b:SetSize(18, 16)
    b:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    b:SetBackdropColor(C.control[1], C.control[2], C.control[3], enabled and 1 or 0.5)
    b:SetBackdropBorderColor(1, 1, 1, 0.08)
    local fs = UI.Font(b, 12, enabled and C.accent or C.faint)
    fs:SetPoint("CENTER"); fs:SetText(glyph)
    if enabled then b:SetScript("OnClick", onClick) end
    return b
end

local function ShowSpellPicker(anchor, spec, onPick, includeActions)
    if not picker then
        picker = UI.Card(win, C.sidebar, 0.18)
        picker:SetFrameStrata("DIALOG")
        picker.buttons = {}
    end
    for _, b in ipairs(picker.buttons) do b:Hide() end
    wipe(picker.buttons)
    local W, RH, y = 210, 24, 6
    for _, key in ipairs(spec.pickable or {}) do
        local sid = spec.spells[key]
        if sid then
            local b = CreateFrame("Button", nil, picker)
            b:SetSize(W - 8, RH); b:SetPoint("TOPLEFT", 4, -y); y = y + RH
            local hl = UI.Solid(b, "BACKGROUND", C.accent, 0.14); hl:SetAllPoints(); hl:Hide()
            b:SetScript("OnEnter", function() hl:Show() end)
            b:SetScript("OnLeave", function() hl:Hide() end)
            local ic = b:CreateTexture(nil, "ARTWORK"); ic:SetSize(18, 18); ic:SetPoint("LEFT", 4, 0)
            ic:SetTexture(API.SpellTexture(sid)); ic:SetTexCoord(0.1, 0.9, 0.1, 0.9)
            local nm = UI.Font(b, 12, C.text); nm:SetPoint("LEFT", ic, "RIGHT", 8, 0)
            nm:SetText(API.SpellName(sid))
            b:SetScript("OnClick", function() picker:Hide(); onPick(sid) end)
            picker.buttons[#picker.buttons + 1] = b
        end
    end
    -- Action nodes (spell-less instructions, e.g. "Target Switch"): pass the action key.
    if includeActions then
        for key, a in pairs(spec.actions or {}) do
            local b = CreateFrame("Button", nil, picker)
            b:SetSize(W - 8, RH); b:SetPoint("TOPLEFT", 4, -y); y = y + RH
            local hl = UI.Solid(b, "BACKGROUND", C.accent, 0.14); hl:SetAllPoints(); hl:Hide()
            b:SetScript("OnEnter", function() hl:Show() end)
            b:SetScript("OnLeave", function() hl:Hide() end)
            local ic = b:CreateTexture(nil, "ARTWORK"); ic:SetSize(18, 18); ic:SetPoint("LEFT", 4, 0)
            ic:SetTexture(a.texture); ic:SetTexCoord(0.1, 0.9, 0.1, 0.9); ic:SetDesaturated(a.desaturate and true or false)
            local nm = UI.Font(b, 12, C.text); nm:SetPoint("LEFT", ic, "RIGHT", 8, 0)
            nm:SetText(a.label or key)
            b:SetScript("OnClick", function() picker:Hide(); onPick(nil, key) end)
            picker.buttons[#picker.buttons + 1] = b
        end
    end
    picker:SetSize(W, y + 6)
    picker:ClearAllPoints()
    picker:SetPoint("TOPRIGHT", anchor, "BOTTOMRIGHT", 0, -2)
    picker:Show()
end

function Pages.rotation()
    local db = PRIO.db
    if picker then picker:Hide() end
    wipe(statusRows)
    local spec = CurrentSpec()
    -- Clamp the edited list to a mode this spec actually offers (specs vary: some drop
    -- Cleave, some add execute variants).
    if spec then
        local modes = Cond.SpecModes(spec)
        local ok = false
        for _, m in ipairs(modes) do if m.value == editMode then ok = true; break end end
        if not ok then editMode = modes[1] and modes[1].value or "st" end
    end
    local mode = CurrentMode()
    local variant = CurrentVariant(spec)

    do
        local note = Track(CreateFrame("Frame", nil, content))
        note:SetSize(contentW, 30); note:SetPoint("TOPLEFT", 0, -cursorY)
        local nfs = UI.Font(note, 12, C.muted)
        nfs:SetPoint("TOPLEFT", 0, 0); nfs:SetPoint("RIGHT", 0, 0)
        nfs:SetJustifyH("LEFT"); nfs:SetWordWrap(true)
        nfs:SetText("|cffe0a03aNote:|r the default lists assume you're playing the current meta talent build for your spec. On another build, adjust the list to fit your talents.")
        cursorY = cursorY + 34
    end
    Section("Spec & Mode")
    SettingRow("Specialization", 30, function(r)
        local box = UI.Card(r, C.control, 0.08)
        box:SetSize(200, 26); box:SetPoint("RIGHT", 0, 0)
        local sw = UI.Solid(box, "ARTWORK", { 0.11, 0.44, 0.84 })
        sw:SetSize(16, 16); sw:SetPoint("LEFT", 7, 0)
        local fs = UI.Font(box, 13, C.head)
        fs:SetPoint("LEFT", sw, "RIGHT", 8, 0)
        fs:SetText(spec and (spec.label .. " " .. (spec.className or "")) or "Unsupported spec")
    end)
    SettingRow("Live mode (what's shown)", 30, function(r)
        local choices = { { value = "auto", text = "Auto" } }
        for _, m in ipairs(Cond.SpecModes(spec)) do choices[#choices + 1] = m end
        local seg = UI.Segmented(r, choices,
            function() return db.mode end, function(v) db.mode = v end, AfterChange)
        seg:SetPoint("RIGHT", 0, 0)
    end)
    if spec and spec.priorityVariants then
        SettingRow("Hero list to edit", 30, function(r)
            local choices = {}
            for _, v in ipairs(spec.priorityVariants) do
                choices[#choices + 1] = { value = v.key, text = v.label or v.key }
            end
            local seg = UI.Segmented(r, choices,
                function() return CurrentVariant(spec) end,
                function(v) editVariant = v end,
                function() Options:ShowPage("rotation") end)
            seg:SetPoint("RIGHT", 0, 0)
        end)
    end
    SettingRow("Editing list", 30, function(r)
        local seg = UI.Segmented(r, Cond.SpecModes(spec),
            function() return editMode end, function(v) editMode = v end, function()
            Options:ShowPage("rotation")
        end)
        seg:SetPoint("RIGHT", 0, 0)
    end)

    if not spec then
        Section("Priority")
        local none = Track(UI.Font(content, 13, C.faint))
        none:SetPoint("TOPLEFT", 0, -cursorY)
        none:SetText("Log in on a supported spec to edit the priority list.")
        cursorY = cursorY + 30
        return
    end

    -- Header row: list status + reset
    Section("Priority  ·  "
        .. (variant and (VariantLabel(spec, variant) .. " / ") or "")
        .. mode:upper()
        .. (IsCustom(spec, mode, variant) and "   (custom)" or "   (default)"))
    SettingRow("Export this list as text", 26, function(r)
        local b = UI.Card(r, C.control, 0.1); b:SetSize(110, 24); b:SetPoint("RIGHT", 0, 0)
        local bb = CreateFrame("Button", nil, b); bb:SetAllPoints()
        local fs = UI.Font(b, 12, C.accent); fs:SetPoint("CENTER"); fs:SetText("Export")
        bb:SetScript("OnClick", function() Options:ExportCurrent() end)
    end)
    if IsCustom(spec, mode, variant) then
        SettingRow("This list is customized", 26, function(r)
            local b = UI.Card(r, C.control, 0.1); b:SetSize(130, 24); b:SetPoint("RIGHT", 0, 0)
            local bb = CreateFrame("Button", nil, b); bb:SetAllPoints()
            local fs = UI.Font(b, 12, C.accent); fs:SetPoint("CENTER"); fs:SetText("Reset to default")
            bb:SetScript("OnClick", function()
                if variant then
                    local vstore = PRIO.db.customPriorities[spec.key].variants
                    if vstore and vstore[variant] and vstore[variant][mode] then
                        vstore[variant][mode] = nil
                    else
                        PRIO.db.customPriorities[spec.key][mode] = nil
                    end
                else
                    PRIO.db.customPriorities[spec.key][mode] = nil
                end
                AfterChange(); Options:ShowPage("rotation")
            end)
        end)
    end

    local function refresh() AfterChange(); Options:ShowPage("rotation") end
    local list = PRIO.Engine:EffectiveList(spec.key, mode, variant)

    for i, e in ipairs(list) do
        local row = Track(UI.Card(content, C.surface, 0.07))
        row:SetSize(contentW, 42)
        row:SetPoint("TOPLEFT", 0, -cursorY)
        cursorY = cursorY + 48

        -- reorder up/down (materialize custom on use) -- common to all row kinds
        local up = IconButton(row, "\226\150\178", i > 1, function()
            local L = EnsureCustom(spec, mode, variant); L[i], L[i - 1] = L[i - 1], L[i]; refresh()
        end)
        up:SetPoint("TOPLEFT", 6, -3)
        local dn = IconButton(row, "\226\150\188", i < #list, function()
            local L = EnsureCustom(spec, mode, variant); L[i], L[i + 1] = L[i + 1], L[i]; refresh()
        end)
        dn:SetPoint("BOTTOMLEFT", 6, 3)
        local idx = UI.Font(row, 11, C.faint); idx:SetPoint("LEFT", 30, 0); idx:SetText(tostring(i))

        -- remove + enable toggle -- common
        local rm = IconButton(row, "\195\151", true, function()
            local L = EnsureCustom(spec, mode, variant); table.remove(L, i); refresh()
        end)
        rm:SetSize(18, 18); rm:SetPoint("RIGHT", -8, 0)
        local t = UI.Toggle(row, function() return not e.off end, function(v)
            local L = EnsureCustom(spec, mode, variant); L[i].off = (not v) and true or nil
        end, refresh)
        t:SetPoint("RIGHT", rm, "LEFT", -10, 0)

        if e.sequence then
            -- Strict-sequence row: chain icon, name + step count, and an Edit chip that
            -- opens the sequence editor (reuses the builder UI).
            local seq = PRIO.Engine:SeqDef(e.sequence)
            local nsteps = seq and #seq.steps or 0
            local ic = row:CreateTexture(nil, "ARTWORK")
            ic:SetSize(28, 28); ic:SetPoint("LEFT", 44, 0)
            local seqTex = (seq and seq.icon and PRIO.API.SpellTexture(seq.icon)) or "Interface\\Icons\\spell_shadow_soulgem"
            ic:SetTexture(seqTex); ic:SetTexCoord(0.1, 0.9, 0.1, 0.9)
            ic:SetDesaturated(e.off and true or false)
            local nm = UI.Font(row, 13, e.off and C.faint or C.head)
            nm:SetPoint("LEFT", ic, "RIGHT", 10, 6); nm:SetText((seq and seq.label) or "Strict Sequence")
            local pid = UI.Font(row, 10, C.faint); pid:SetPoint("LEFT", ic, "RIGHT", 10, -8)
            pid:SetText(nsteps .. (nsteps == 1 and " step" or " steps"))

            local chip = CreateFrame("Button", nil, row, "BackdropTemplate")
            chip:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
            chip:SetBackdropColor(C.accent[1], C.accent[2], C.accent[3], 0.14)
            chip:SetBackdropBorderColor(C.accent[1], C.accent[2], C.accent[3], 0.3)
            local ct = UI.Font(chip, 11, C.accent); ct:SetPoint("CENTER"); ct:SetText("Edit steps")
            chip:SetSize(math.max(60, ct:GetStringWidth() + 18), 18)
            chip:SetPoint("RIGHT", t, "LEFT", -10, 0)
            chip:SetScript("OnClick", function() Options:OpenSequenceEditor(spec, e.sequence) end)
        else
            local sid = PRIO.Engine:EntrySpellID(e)
            local act = e.action and spec.actions and spec.actions[e.action]
            local ic = row:CreateTexture(nil, "ARTWORK")
            ic:SetSize(28, 28); ic:SetPoint("LEFT", 44, 0)
            ic:SetTexture(act and act.texture or (sid and API.SpellTexture(sid))); ic:SetTexCoord(0.1, 0.9, 0.1, 0.9)
            ic:SetDesaturated((e.off or (act and act.desaturate)) and true or false)
            local nm = UI.Font(row, 13, e.off and C.faint or C.head)
            nm:SetPoint("LEFT", ic, "RIGHT", 10, 6); nm:SetWidth(120); nm:SetJustifyH("LEFT")
            nm:SetWordWrap(false); nm:SetText(act and act.label or (sid and API.SpellName(sid)) or tostring(e.spell))
            local pid = UI.Font(row, 10, C.faint); pid:SetPoint("LEFT", ic, "RIGHT", 10, -8)
            pid:SetText(act and "action" or (sid and ("#" .. sid) or ""))

            -- live pass/fail dot for this row's condition
            local dot = UI.Solid(row, "OVERLAY", C.muted); dot:SetSize(9, 9)
            statusRows[#statusRows + 1] = { dot = dot, cond = e.cond, sid = sid }

            -- condition chip (click to open the editor)
            local summary = Cond.Summary(e.cond, sid)
            local isAlways = (summary == "always")
            local cc = isAlways and C.muted or C.accent
            local chip = CreateFrame("Button", nil, row, "BackdropTemplate")
            chip:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
            chip:SetBackdropColor(cc[1], cc[2], cc[3], isAlways and 0.06 or 0.14)
            chip:SetBackdropBorderColor(cc[1], cc[2], cc[3], 0.3)
            local ct = UI.Font(chip, 11, cc); ct:SetPoint("CENTER", 0, 0)
            ct:SetWidth(150); ct:SetJustifyH("CENTER"); ct:SetWordWrap(false); ct:SetText(summary)
            chip:SetSize(math.min(164, math.max(50, ct:GetStringWidth() + 18)), 18)
            chip:SetPoint("RIGHT", t, "LEFT", -10, 0)
            chip:SetScript("OnClick", function() Options:OpenCondEditor(spec, mode, i, variant) end)
            dot:SetPoint("RIGHT", chip, "LEFT", -7, 0)
        end
    end

    -- Add ability
    local addRow = Track(CreateFrame("Button", nil, content, "BackdropTemplate"))
    addRow:SetSize(contentW, 30); addRow:SetPoint("TOPLEFT", 0, -cursorY)
    addRow:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    addRow:SetBackdropColor(C.accent[1], C.accent[2], C.accent[3], 0.06)
    addRow:SetBackdropBorderColor(C.accent[1], C.accent[2], C.accent[3], 0.3)
    local al = UI.Font(addRow, 13, C.accent); al:SetPoint("CENTER"); al:SetText("+  Add ability")
    addRow:SetScript("OnClick", function()
        ShowSpellPicker(addRow, spec, function(sid, action)
            local L = EnsureCustom(spec, mode, variant)
            if action then L[#L + 1] = { action = action, cond = nil }
            else L[#L + 1] = { spell = sid, cond = nil } end
            refresh()
        end, true)   -- includeActions
    end)
    cursorY = cursorY + 36

    -- Add strict sequence
    local addSeq = Track(CreateFrame("Button", nil, content, "BackdropTemplate"))
    addSeq:SetSize(contentW, 30); addSeq:SetPoint("TOPLEFT", 0, -cursorY)
    addSeq:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    addSeq:SetBackdropColor(C.accent[1], C.accent[2], C.accent[3], 0.06)
    addSeq:SetBackdropBorderColor(C.accent[1], C.accent[2], C.accent[3], 0.3)
    local sl = UI.Font(addSeq, 13, C.accent); sl:SetPoint("CENTER"); sl:SetText("+  Add strict sequence")
    addSeq:SetScript("OnClick", function()
        local id = Options:NewSequence(spec)
        local L = EnsureCustom(spec, mode, variant)
        L[#L + 1] = { sequence = id }
        AfterChange(); Options:ShowPage("rotation")
        Options:OpenSequenceEditor(spec, id)
    end)
    cursorY = cursorY + 38
end

--------------------------------------------------------------------------------
-- Condition editor popup: AND/OR groups of clauses, each with dropdowns and an
-- optional spell reference (cross-spell cooldown/buff checks).
--------------------------------------------------------------------------------
local editor
local function NormalizeCond(c)
    if not c then return { op = "and", clauses = {} } end
    if not c.clauses then return { op = "and", clauses = { { type = c.type, spell = c.spell, v = c.v } } } end
    return c
end

function Options:OpenCondEditor(spec, mode, index, variant)
    local L = EnsureCustom(spec, mode, variant)
    local e = L[index]
    local sid = PRIO.Engine:EntrySpellID(e)
    Options:OpenCondEditorCore(spec, e, "cond", sid, function()
        AfterChange()
        if currentPage == "rotation" then Options:ShowPage("rotation") end
    end)
end

-- Generalized condition editor: edits holder[field] (a cond table) for any owner -- a
-- priority row, or a sequence's start/stop/step -- with `selfSid` as the "Self" spell and
-- `onChange` fired on every edit. OpenCondEditor above is the priority-row wrapper.
function Options:OpenCondEditorCore(spec, holder, field, selfSid, onChange)
    holder[field] = NormalizeCond(holder[field])
    local cond = holder[field]
    local sid  = selfSid

    if not editor then
        editor = UI.Window("PRIOCondEditor", 372, 300, "Conditions", "\226\128\148")
        editor:SetFrameStrata("DIALOG")
        editor:HookScript("OnHide", function() UI.CloseMenu() end)
        editor.rows = {}
        editor.statusFns = {}
        editor.matchLbl = UI.Font(editor, 12, C.muted)
        editor.matchLbl:SetPoint("TOPLEFT", 20, -64)
        editor.matchLbl:SetText("Match")
        editor.hint = UI.Font(editor, 11, C.faint)
        editor.hint:SetText("\226\151\143 pass   \226\151\143 fail   \226\151\143 not readable (ignored)")
        -- Live status ticker.
        local acc = 0
        editor:SetScript("OnUpdate", function(_, dt)
            acc = acc + dt
            if acc < 0.15 then return end
            acc = 0
            local S = PRIO.Engine and PRIO.Engine:CurrentState()
            for _, fn in ipairs(editor.statusFns) do fn(S) end
        end)
    end
    local act = holder and holder.action and spec and spec.actions and spec.actions[holder.action]
    editor.sub:SetText(act and act.label or (sid and API.SpellName(sid)) or "")
    -- Colour the hint legend dots (pass / fail / open).
    editor.hint:SetText(
        ("|cff0cd29f\226\151\143|r pass   |cffe0685a\226\151\143|r fail   |cffe0a03a\226\151\143|r not readable (ignored)"))

    -- Target option lists, chosen per condition type so the dropdown only offers things
    -- that actually work: ABILITIES for cooldown/usable/just-cast, BUFFS for has-buff/
    -- stacks/pandemic, and only DURATION-tracked buffs for "buff time left".
    local SELF = { value = 0, text = "Self (this ability)" }
    local abilityOpts  = { SELF }
    local buffOpts     = { SELF }
    local durationOpts = { SELF }
    local seenA, seenB = {}, {}
    for _, key in ipairs(spec.pickable or {}) do
        local s = spec.spells[key]
        if s and not seenA[s] then
            seenA[s] = true
            abilityOpts[#abilityOpts + 1] = { value = s, text = API.SpellName(s), icon = API.SpellTexture(s) }
        end
    end
    -- Buffs the spec reasons about (always selectable even when untalented/untracked)...
    local function addBuff(s)
        if s and s ~= 0 and not seenB[s] then
            seenB[s] = true
            buffOpts[#buffOpts + 1] = { value = s, text = API.SpellName(s) or ("#" .. s), icon = API.SpellTexture(s) }
        end
    end
    for _, s in pairs(spec.auras or {}) do addBuff(s) end
    -- ...plus any buff referenced by a buff/duration condition in this spec's lists
    -- (build-specific procs like Purging Flames), so their name shows in the dropdown.
    local function collectCond(c)
        if not c then return end
        if c.clauses then for _, cl in ipairs(c.clauses) do collectCond(cl) end
        else
            local m = c.type and Cond.TypeMeta(c.type)
            if c.spell and (not m or m.target == "buff" or m.target == "duration") then addBuff(c.spell) end
        end
    end
    collectCond(cond)
    if spec.priorityByVariant then
        for _, lists in pairs(spec.priorityByVariant) do
            for _, m in ipairs({ "st", "cleave", "aoe" }) do
                local L = lists[m]
                if L then for _, en in ipairs(L) do collectCond(en.cond) end end
            end
        end
    else
        for _, m in ipairs({ "st", "cleave", "aoe" }) do
            local L = spec.priority and spec.priority[m]
            if L then for _, en in ipairs(L) do collectCond(en.cond) end end
        end
    end
    -- Duration list: only buffs the spec tracks a duration for (e.g. Zenith, HoJS), plus
    -- rising-edge timed buffs (spec.auraGainTimers, e.g. Devourer's Moment of Craving).
    local seenD = {}
    local function addDuration(s)
        if s and not seenD[s] then
            seenD[s] = true
            durationOpts[#durationOpts + 1] =
                { value = s, text = API.SpellName(s) or ("#" .. s), icon = API.SpellTexture(s) }
        end
    end
    for _, entry in pairs(spec.auraDurations or {}) do
        local grants = entry.spell and { entry } or entry
        for _, g in ipairs(grants) do addDuration(g.spell) end
    end
    for aid in pairs(spec.auraGainTimers or {}) do addDuration(aid) end
    local function optsFor(target)
        if target == "ability" then return abilityOpts
        elseif target == "duration" then return durationOpts end
        return buffOpts
    end
    -- Talent options (for "Talent selected / not selected" clauses).
    local talentOpts = { { value = 0, text = "\226\128\148 pick talent \226\128\148" } }
    for _, o in ipairs(API.GetTalentList()) do talentOpts[#talentOpts + 1] = o end

    local editorChanged = onChange or function() end

    -- Match ALL / ANY (rebuilt each open so it captures this cond).
    if editor.seg then editor.seg:Hide() end
    editor.seg = UI.Segmented(editor, {
        { value = "and", text = "ALL" }, { value = "or", text = "ANY" },
    }, function() return cond.op or "and" end, function(v) cond.op = v end, editorChanged)
    editor.seg:SetPoint("TOPLEFT", 72, -60)

    local rebuild
    rebuild = function()
        for _, f in ipairs(editor.rows) do f:Hide() end
        wipe(editor.rows)
        wipe(editor.statusFns)
        local y = 100

        for ci, cl in ipairs(cond.clauses) do
            local rowf = CreateFrame("Frame", nil, editor)
            rowf:SetSize(340, 26); rowf:SetPoint("TOPLEFT", 16, -y); y = y + 32
            editor.rows[#editor.rows + 1] = rowf

            -- live status dot
            local dot = UI.Font(rowf, 12, C.faint); dot:SetPoint("LEFT", 0, 0); dot:SetText("\226\151\143")
            editor.statusFns[#editor.statusFns + 1] = function(S)
                if not S then return end
                local st = Cond.ClauseStatus(cl, S, sid)
                -- Fixed status palette (DOTCOL), never the accent: the accent follows the class
                -- colour, so on a Death Knight "pass" rendered red -- the same as "fail".
                local col = DOTCOL[st] or DOTCOL.open
                dot:SetTextColor(col[1], col[2], col[3])
            end

            if cl.clauses then
                -- A nested group (e.g. AND inside an OR). The flat editor can't edit it
                -- inline, so show it read-only as a summary instead of a broken dropdown.
                local sum = UI.Font(rowf, 12, C.muted)
                sum:SetPoint("LEFT", 16, 0); sum:SetPoint("RIGHT", -26, 0)
                sum:SetJustifyH("LEFT"); sum:SetWordWrap(false)
                sum:SetText("( " .. (Cond.Summary(cl, sid) or "group") .. " )")
            else
            local typeDD = UI.Dropdown(rowf, 120, (Cond.TypesMenu or Cond.TypesForSpec)(spec, cl.type),
                function() return cl.type end,
                function(v)
                    cl.type = v
                    local m = Cond.TypeMeta(v)
                    local vo = Cond.ValueOptions and Cond.ValueOptions(v, spec)
                    if vo and vo[1] then cl.v = vo[1].value             -- the top real line
                    elseif m and m.needsValue and not cl.v then cl.v = m.def or 1 end
                    if not (m and m.needsSpell) then cl.spell = nil end
                    rebuild(); editorChanged()
                end)
            typeDD.menuWidth = 300               -- room for the long named conditions
            typeDD:SetPoint("LEFT", 16, 0)

            local meta = Cond.TypeMeta(cl.type)
            -- Tracked-only types (time left / stacks / charges / cooldown left) only read for
            -- spells the spec deliberately tracks. With none to offer, say so instead of a
            -- picker whose every choice would silently never fire.
            local trackedList, trackedSet = Cond.TrackedSpells(spec, cl.type)
            local untrackedMsg
            if trackedList then
                if #trackedList == 0 then
                    untrackedMsg = "none are tracked for this spec"
                elseif not (meta and meta.needsSpell) and not (sid and trackedSet[sid]) then
                    untrackedMsg = "not tracked for this ability"
                end
            end
            -- A condition may need a spell/talent picker AND a value stepper (e.g. Buff
            -- stacks >= N). Render each control that applies, chaining left to right.
            local anchor = typeDD
            if untrackedMsg then
                local nt = UI.Font(rowf, 11.5, C.faint)
                nt:SetPoint("LEFT", typeDD, "RIGHT", 8, 0)
                nt:SetText(untrackedMsg)
                meta = nil                       -- no picker / stepper for it
            end
            if meta and (meta.needsSpell or meta.needsTalent) then
                local opts = meta.needsTalent and talentOpts or optsFor(meta.target)
                if trackedList then
                    -- Only the tracked targets (+ Self when this row's own spell is one).
                    opts = {}
                    if sid and trackedSet[sid] then opts[1] = SELF end
                    for _, ts in ipairs(trackedList) do
                        opts[#opts + 1] = { value = ts, text = API.SpellName(ts) or ("#" .. ts), icon = API.SpellTexture(ts) }
                    end
                end
                local ddW = meta.needsValue and 108 or 150
                local dd = UI.Dropdown(rowf, ddW, opts,
                    function() return cl.spell or 0 end,
                    function(v) cl.spell = (v ~= 0) and v or nil; editorChanged() end)
                dd:SetPoint("LEFT", anchor, "RIGHT", 6, 0)
                anchor = dd
            end
            local valueOpts = meta and meta.needsValue and Cond.ValueOptions and Cond.ValueOptions(cl.type, spec, cl.v)
            if valueOpts then
                -- prebuilt choices (e.g. RP above: only the real audio lines)
                local vdd = UI.Dropdown(rowf, 150, valueOpts,
                    function() return cl.v end,
                    function(v) cl.v = v; rebuild(); editorChanged() end)
                vdd:SetPoint("LEFT", anchor, "RIGHT", 6, 0)
            elseif meta and meta.needsValue then
                local st = UI.Stepper(rowf, 74, meta.min or 1, meta.max or 10,
                    function() return cl.v or meta.def or 1 end,
                    function(v) cl.v = v; editorChanged() end)
                st:SetPoint("LEFT", anchor, "RIGHT", 6, 0)
            end
            end

            local rm = IconButton(rowf, "\195\151", true, function()
                table.remove(cond.clauses, ci); rebuild(); editorChanged()
            end)
            rm:SetSize(18, 18); rm:SetPoint("RIGHT", 0, 0)
        end

        if #cond.clauses == 0 then
            local none = CreateFrame("Frame", nil, editor)
            none:SetSize(332, 22); none:SetPoint("TOPLEFT", 20, -y); y = y + 26
            editor.rows[#editor.rows + 1] = none
            local fs = UI.Font(none, 12, C.faint); fs:SetPoint("LEFT", 0, 0)
            fs:SetText("No conditions \226\128\148 always recommended.")
        end

        local addb = CreateFrame("Button", nil, editor, "BackdropTemplate")
        addb:SetSize(332, 26); addb:SetPoint("TOPLEFT", 20, -y); y = y + 34
        addb:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
        addb:SetBackdropColor(C.accent[1], C.accent[2], C.accent[3], 0.06)
        addb:SetBackdropBorderColor(C.accent[1], C.accent[2], C.accent[3], 0.3)
        local af = UI.Font(addb, 12, C.accent); af:SetPoint("CENTER"); af:SetText("+  Add condition")
        addb:SetScript("OnClick", function()
            cond.clauses[#cond.clauses + 1] = { type = "cdReady", spell = nil }
            rebuild(); editorChanged()
        end)
        editor.rows[#editor.rows + 1] = addb

        editor.hint:ClearAllPoints()
        editor.hint:SetPoint("TOPLEFT", 20, -(y + 4))
        editor:SetHeight(y + 40)
    end

    rebuild()
    editor:Show()
    editor:Raise()
end

--------------------------------------------------------------------------------
-- Strict-sequence editor. User sequences live in db.customSequences[specKey][id] =
-- { start=<cond>, stop=<cond>, deviations=N|nil, steps={ {spell=<key>, cond=<cond>} } }.
-- The engine's SeqDef resolves these over the spec defaults. Reuses the spell picker and
-- the generalized condition editor for start/stop/per-step triggers.
--------------------------------------------------------------------------------
local function EnsureCustomSequences(spec)
    PRIO.db.customSequences = PRIO.db.customSequences or {}
    PRIO.db.customSequences[spec.key] = PRIO.db.customSequences[spec.key] or {}
    return PRIO.db.customSequences[spec.key]
end

function Options:NewSequence(spec)
    local store = EnsureCustomSequences(spec)
    local n = 1; while store["seq" .. n] do n = n + 1 end
    local id = "seq" .. n
    store[id] = { start = { op = "and", clauses = {} }, stop = { op = "and", clauses = {} }, steps = {} }
    return id
end

local seqEditor
function Options:OpenSequenceEditor(spec, id)
    local store = EnsureCustomSequences(spec)
    local seq = store[id]
    if not seq and spec and spec.sequences and spec.sequences[id] then
        local src = spec.sequences[id]
        local steps = {}
        for i, st in ipairs(src.steps or {}) do
            steps[i] = { spell = st.spell, cond = Cond.Copy(st.cond) }
        end
        seq = {
            label      = src.label,
            icon       = src.icon,
            start      = type(src.start) == "table" and Cond.Copy(src.start) or nil,
            stop       = type(src.stop)  == "table" and Cond.Copy(src.stop)  or nil,
            deviations = src.deviations,
            steps      = steps,
        }
        store[id] = seq
    end
    if not seq then return end
    if not seqEditor then
        seqEditor = UI.Window("PRIOSeqEditor", 384, 360, "Strict Sequence", "\226\128\148")
        seqEditor:SetFrameStrata("DIALOG")
        seqEditor.rows = {}
    end
    local rebuild
    rebuild = function()
        for _, f in ipairs(seqEditor.rows) do f:Hide() end
        wipe(seqEditor.rows)
        local y = 58
        local function Row(h)
            local f = CreateFrame("Frame", nil, seqEditor)
            f:SetSize(352, h); f:SetPoint("TOPLEFT", 16, -y); y = y + h + 6
            seqEditor.rows[#seqEditor.rows + 1] = f
            return f
        end
        local function condChip(parent, holder, field, selfSid, maxW)
            local sum = Cond.Summary(holder[field], selfSid)
            local isA = (sum == "always")
            local cc = isA and C.muted or C.accent
            local chip = CreateFrame("Button", nil, parent, "BackdropTemplate")
            chip:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
            chip:SetBackdropColor(cc[1], cc[2], cc[3], isA and 0.06 or 0.14)
            chip:SetBackdropBorderColor(cc[1], cc[2], cc[3], 0.3)
            local ct = UI.Font(chip, 11, cc); ct:SetPoint("CENTER")
            ct:SetWidth(maxW - 18); ct:SetJustifyH("CENTER"); ct:SetWordWrap(false); ct:SetText(sum)
            chip:SetSize(math.min(maxW, math.max(56, ct:GetStringWidth() + 18)), 18)
            chip:SetScript("OnClick", function()
                Options:OpenCondEditorCore(spec, holder, field, selfSid, function() AfterChange(); rebuild() end)
            end)
            return chip
        end

        -- Start / Stop triggers
        for _, def in ipairs({ { "Start when", "start" }, { "Stop when", "stop" } }) do
            local r = Row(24)
            local lb = UI.Font(r, 12, C.muted); lb:SetPoint("LEFT", 0, 0); lb:SetText(def[1])
            condChip(r, seq, def[2], nil, 220):SetPoint("RIGHT", 0, 0)
        end

        -- End after N off-sequence casts (0 = never)
        local dr = Row(24)
        local dl = UI.Font(dr, 12, C.muted); dl:SetPoint("LEFT", 0, 0)
        dl:SetText("End after off-seq casts (0=never)")
        local sp = UI.Stepper(dr, 74, 0, 3, function() return seq.deviations or 0 end,
            function(v) seq.deviations = (v > 0) and v or nil; AfterChange() end)
        sp:SetPoint("RIGHT", 0, 0)

        local hr = Row(16); local hl = UI.Font(hr, 11, C.faint); hl:SetPoint("LEFT", 0, 0); hl:SetText("STEPS")

        for i, stp in ipairs(seq.steps) do
            local r = Row(30)
            local up = IconButton(r, "\226\150\178", i > 1, function()
                seq.steps[i], seq.steps[i - 1] = seq.steps[i - 1], seq.steps[i]; AfterChange(); rebuild()
            end); up:SetPoint("TOPLEFT", 0, -2)
            local dn = IconButton(r, "\226\150\188", i < #seq.steps, function()
                seq.steps[i], seq.steps[i + 1] = seq.steps[i + 1], seq.steps[i]; AfterChange(); rebuild()
            end); dn:SetPoint("BOTTOMLEFT", 0, 2)
            local sid = stp.spell and spec.spells[stp.spell]
            local nm = UI.Font(r, 12, C.head); nm:SetPoint("LEFT", 24, 0)
            nm:SetWidth(120); nm:SetJustifyH("LEFT"); nm:SetWordWrap(false)
            nm:SetText(sid and API.SpellName(sid) or tostring(stp.spell))
            local rm = IconButton(r, "\195\151", true, function()
                table.remove(seq.steps, i); AfterChange(); rebuild()
            end); rm:SetSize(18, 18); rm:SetPoint("RIGHT", 0, 0)
            condChip(r, stp, "cond", sid, 140):SetPoint("RIGHT", rm, "LEFT", -10, 0)
        end

        -- Add step
        local ar = Row(26)
        local ab = CreateFrame("Button", nil, ar, "BackdropTemplate"); ab:SetAllPoints()
        ab:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
        ab:SetBackdropColor(C.accent[1], C.accent[2], C.accent[3], 0.06)
        ab:SetBackdropBorderColor(C.accent[1], C.accent[2], C.accent[3], 0.3)
        local af = UI.Font(ab, 12, C.accent); af:SetPoint("CENTER"); af:SetText("+  Add step")
        ab:SetScript("OnClick", function()
            ShowSpellPicker(ab, spec, function(sid)
                local key; for k, s in pairs(spec.spells) do if s == sid then key = k; break end end
                if key then seq.steps[#seq.steps + 1] = { spell = key }; AfterChange(); rebuild() end
            end)
        end)

        seqEditor:SetHeight(math.max(200, y + 16))
    end
    rebuild()
    seqEditor:Show(); seqEditor:Raise()
end

--------------------------------------------------------------------------------
-- Opener editor: a plain ordered list of ability steps (no conditions). Stored per
-- spec in db.customOpeners[specKey] as a list of spell KEYS; copy-on-write from the
-- spec default on first edit.
--------------------------------------------------------------------------------
local editOpenerMode = "st"   -- which opener (ST / AoE) the page is editing

local function KeyForSid(spec, sid)
    for k, s in pairs(spec.spells) do if s == sid then return k end end
    return nil
end
local function IsCustomOpener(spec, mode, variant)
    local co = PRIO.db.customOpeners and PRIO.db.customOpeners[spec.key]
    if not co then return false end
    if variant then return (co.variants and co.variants[variant] and co.variants[variant][mode]) ~= nil end
    if co[1] ~= nil then return mode == "st" end       -- legacy flat array = ST
    return co[mode] ~= nil
end
local function EnsureCustomOpener(spec, mode, variant)
    PRIO.db.customOpeners = PRIO.db.customOpeners or {}
    local co = PRIO.db.customOpeners[spec.key]
    if co and co[1] ~= nil then co = { st = co }; PRIO.db.customOpeners[spec.key] = co end  -- migrate legacy
    if not co then co = {}; PRIO.db.customOpeners[spec.key] = co end
    local owner = co
    if variant then
        co.variants = co.variants or {}
        co.variants[variant] = co.variants[variant] or {}
        owner = co.variants[variant]
    end
    if not owner[mode] then
        local src = PRIO.Engine:ActiveOpener(mode, variant) or {}
        local copy = {}; for _, k in ipairs(src) do copy[#copy + 1] = k end
        owner[mode] = copy
    end
    return owner[mode]
end

function Pages.opener()
    local db = PRIO.db
    if picker then picker:Hide() end
    local spec = CurrentSpec()

    Section("Opener")
    SettingRow("Play the opener at pull", 30, function(r)
        local t = UI.Toggle(r, function() return db.useOpener ~= false end,
            function(v) db.useOpener = v and true or false end, AfterChange)
        t:SetPoint("RIGHT", 0, 0)
    end)
    if spec then
        SettingRow("Only when all cooldowns are ready", 30, function(r)
            db.openerRequireAll = db.openerRequireAll or {}
            local t = UI.Toggle(r, function() return db.openerRequireAll[spec.key] and true or false end,
                function(v) db.openerRequireAll[spec.key] = v and true or nil end, AfterChange)
            t:SetPoint("RIGHT", 0, 0)
        end)
    end

    if not spec then
        local none = Track(UI.Font(content, 13, C.faint))
        none:SetPoint("TOPLEFT", 0, -cursorY); none:SetText("Log in on a supported spec to edit its opener.")
        cursorY = cursorY + 30
        return
    end

    local mode = editOpenerMode
    -- Hero switch (only for specs with hero-split openers, e.g. Windwalker).
    local variant = spec.openerByVariant and CurrentVariant(spec) or nil
    if variant and spec.priorityVariants then
        SettingRow("Hero opener to edit", 30, function(r)
            local opts = {}
            for _, v in ipairs(spec.priorityVariants) do opts[#opts + 1] = { value = v.key, text = v.label or v.key } end
            local seg = UI.Segmented(r, opts, function() return CurrentVariant(spec) end,
                function(v) editVariant = v end, function() Options:ShowPage("opener") end)
            seg:SetPoint("RIGHT", 0, 0)
        end)
    end
    SettingRow("Editing opener", 30, function(r)
        local seg = UI.Segmented(r, { { value = "st", text = "ST" }, { value = "aoe", text = "AoE" } },
            function() return editOpenerMode end,
            function(v) editOpenerMode = v end, function() Options:ShowPage("opener") end)
        seg:SetPoint("RIGHT", 0, 0)
    end)

    local op = PRIO.Engine:ActiveOpener(mode, variant) or {}
    local custom = IsCustomOpener(spec, mode, variant)
    local function refresh() AfterChange(); Options:ShowPage("opener") end

    Section("Sequence  ·  " .. mode:upper() .. (custom and "   (custom)" or "   (default)"))
    if custom then
        SettingRow("This opener is customized", 26, function(r)
            local b = UI.Card(r, C.control, 0.1); b:SetSize(130, 24); b:SetPoint("RIGHT", 0, 0)
            local bb = CreateFrame("Button", nil, b); bb:SetAllPoints()
            local fs = UI.Font(b, 12, C.accent); fs:SetPoint("CENTER"); fs:SetText("Reset to default")
            bb:SetScript("OnClick", function()
                local co = PRIO.db.customOpeners and PRIO.db.customOpeners[spec.key]
                if co then
                    if variant and co.variants and co.variants[variant] then
                        co.variants[variant][mode] = nil
                        if not next(co.variants[variant]) then co.variants[variant] = nil end
                        if not next(co.variants) and not next(co) then PRIO.db.customOpeners[spec.key] = nil end
                    elseif co[1] ~= nil then PRIO.db.customOpeners[spec.key] = nil  -- legacy = ST only
                    else co[mode] = nil; if not next(co) then PRIO.db.customOpeners[spec.key] = nil end end
                end
                refresh()
            end)
        end)
    end

    for i, key in ipairs(op) do
        local sid = spec.spells[key]
        -- Same known-check as the engine: follow spec.knownAlias (an override like Blood's
        -- Vampiric Strike 433895 reads not-known outside its proc; the engine checks Heart
        -- Strike instead). Without this, live rows showed as "not known".
        local knownSid = (sid and spec.knownAlias and spec.knownAlias[sid]) or sid
        local known = knownSid and API.IsKnown(knownSid)
        local row = Track(UI.Card(content, C.surface, 0.07))
        row:SetSize(contentW, 42); row:SetPoint("TOPLEFT", 0, -cursorY); cursorY = cursorY + 48

        local up = IconButton(row, "\226\150\178", i > 1, function()
            local L = EnsureCustomOpener(spec, mode, variant); L[i], L[i - 1] = L[i - 1], L[i]; refresh()
        end); up:SetPoint("TOPLEFT", 6, -3)
        local dn = IconButton(row, "\226\150\188", i < #op, function()
            local L = EnsureCustomOpener(spec, mode, variant); L[i], L[i + 1] = L[i + 1], L[i]; refresh()
        end); dn:SetPoint("BOTTOMLEFT", 6, 3)

        local idx = UI.Font(row, 11, C.faint); idx:SetPoint("LEFT", 30, 0); idx:SetText(tostring(i))
        local ic = row:CreateTexture(nil, "ARTWORK"); ic:SetSize(28, 28); ic:SetPoint("LEFT", 44, 0)
        ic:SetTexture(sid and API.SpellTexture(sid)); ic:SetTexCoord(0.1, 0.9, 0.1, 0.9); ic:SetDesaturated(not known)
        local nm = UI.Font(row, 13, known and C.head or C.faint)
        nm:SetPoint("LEFT", ic, "RIGHT", 10, 6); nm:SetWidth(150); nm:SetJustifyH("LEFT"); nm:SetWordWrap(false)
        nm:SetText(sid and API.SpellName(sid) or tostring(key))
        local pid = UI.Font(row, 10, C.faint); pid:SetPoint("LEFT", ic, "RIGHT", 10, -8)
        pid:SetText((sid and ("#" .. sid) or tostring(key)) .. (known and "" or "  |cffe0685anot known|r"))

        local rm = IconButton(row, "\195\151", true, function()
            local L = EnsureCustomOpener(spec, mode, variant); table.remove(L, i); refresh()
        end); rm:SetSize(18, 18); rm:SetPoint("RIGHT", -8, 0)
    end

    local addRow = Track(CreateFrame("Button", nil, content, "BackdropTemplate"))
    addRow:SetSize(contentW, 30); addRow:SetPoint("TOPLEFT", 0, -cursorY)
    addRow:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    addRow:SetBackdropColor(C.accent[1], C.accent[2], C.accent[3], 0.06)
    addRow:SetBackdropBorderColor(C.accent[1], C.accent[2], C.accent[3], 0.3)
    local al = UI.Font(addRow, 13, C.accent); al:SetPoint("CENTER"); al:SetText("+  Add step")
    addRow:SetScript("OnClick", function()
        ShowSpellPicker(addRow, spec, function(sid)
            local key = KeyForSid(spec, sid)
            if key then local L = EnsureCustomOpener(spec, mode, variant); L[#L + 1] = key; refresh() end
        end)
    end)
    cursorY = cursorY + 38
end

-- Ordered list of encounters to offer in the picker: saved plans + learned pulls +
-- the last-seen encounter, de-duplicated, named from db.encounterNames.
local function EncCandidates(specKey)
    local db, E = PRIO.db, PRIO.Encounter
    local seen, out = {}, {}
    local function add(id, name)
        id = tonumber(id) or id
        if id and not seen[id] then
            seen[id] = true
            out[#out + 1] = { id = id, name = name or (db.encounterNames and db.encounterNames[id]) or ("Encounter " .. tostring(id)) }
        end
    end
    -- Authoritative: exactly the bosses of the SELECTED raid, from BigWigs (force-loaded).
    -- Anything else in db.encounterLearned belongs to other raids and must not leak in.
    if E and E.EncounterList and encRaid then
        local list = E.EncounterList(encRaid)
        if #list > 0 then
            for _, c in ipairs(list) do add(c.id, c.name) end
            return out
        end
    end
    -- Fallback only when BigWigs can't list the raid: current instance, saved plans, last seen.
    if E and E.EncounterList then for _, c in ipairs(E.EncounterList(true)) do add(c.id, c.name) end end
    local plans = db.encounterPlans and db.encounterPlans[specKey]
    if plans then for id in pairs(plans) do add(id) end end
    if E and E.lastEnc then add(E.lastEnc.id, E.lastEnc.name) end
    table.sort(out, function(a, b) return tostring(a.name) < tostring(b.name) end)
    return out
end

local function fmtMMSS(s) s = math.floor(s or 0); return ("%d:%02d"):format(math.floor(s / 60), s % 60) end
local function defaultTrig(t)
    if t == "cast" then return { type = "cast", spell = 0, occ = 1, off = 0 }
    elseif t == "phase" then return { type = "phase", stage = 1 }
    else return { type = "time", at = 5 } end
end

-- Small styled button (card + click overlay).
local function EncBtn(parent, label, w, primary, onClick)
    local b = UI.Card(parent, primary and C.accent or C.control, 0.12); b:SetSize(w, 26)
    if primary then b:SetBackdropColor(C.accent[1], C.accent[2], C.accent[3], 0.9) end
    local bb = CreateFrame("Button", nil, b); bb:SetAllPoints()
    local fs = UI.FontD(b, 12, primary and { 0.02, 0.13, 0.10 } or C.accent); fs:SetPoint("CENTER"); fs:SetText(label)
    bb:SetScript("OnClick", onClick)
    return b
end
-- A framed real spell icon.
local function EncIcon(parent, sid, size)
    local f = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    f:SetSize(size, size)
    f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
    f:SetBackdropColor(0, 0, 0, 0.6); f:SetBackdropBorderColor(1, 1, 1, 0.15)
    local t = f:CreateTexture(nil, "ARTWORK"); t:SetPoint("TOPLEFT", 1, -1); t:SetPoint("BOTTOMRIGHT", -1, 1)
    t:SetTexture((sid and API.SpellTexture and API.SpellTexture(sid)) or 134400)
    t:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    return f
end

function Pages.encounters()
    local db = PRIO.db
    if picker then picker:Hide() end
    local spec = CurrentSpec()
    local E = PRIO.Encounter
    local CARD_PAD = 16
    local cardW = math.max(240, (contentW or 400) - 2)
    local innerW = cardW - CARD_PAD * 2

    -- Card container: a surface panel with an uppercase title; caller fills it then
    -- calls EndCard with the measured inner height.
    local function StartCard(title)
        local card = Track(UI.Card(content, C.surface, 0.10))
        card:SetPoint("TOPLEFT", 0, -cursorY); card:SetWidth(cardW)
        if title then
            local t = UI.FontD(card, 11.5, C.faint); t:SetPoint("TOPLEFT", CARD_PAD, -14); t:SetText(title:upper())
        end
        return card
    end
    local function EndCard(card, innerH) card:SetHeight(innerH); cursorY = cursorY + innerH + 12 end

    -- Master on/off for the whole module.
    do
        local r = Track(CreateFrame("Frame", nil, content)); r:SetSize(contentW, 26); r:SetPoint("TOPLEFT", 0, -cursorY)
        local lbl = UI.Font(r, 13, C.text); lbl:SetPoint("LEFT", 0, 0); lbl:SetText("Enable encounter plans")
        local t = UI.Toggle(r, function() return db.encountersEnabled ~= false end,
            function(v) db.encountersEnabled = v and true or false end,
            function() AfterChange(); Options:ShowPage("encounters") end)
        t:SetPoint("LEFT", 200, 0)
        if db.encountersEnabled == false then
            local off = UI.Font(r, 11.5, C.faint); off:SetPoint("LEFT", t, "RIGHT", 10, 0)
            off:SetText("paused \226\128\148 the engine won't recommend plans")
        end
        cursorY = cursorY + 34
    end

    if not spec then
        local none = Track(UI.Font(content, 13, C.faint)); none:SetPoint("TOPLEFT", 0, -cursorY)
        none:SetText("Log in on a supported spec to build encounter plans.")
        cursorY = cursorY + 30
        return
    end

    -- Resolve raid + candidates + plan up front.
    local raids = E.RaidZones and E.RaidZones() or {}
    if #raids > 0 and not encRaid then
        local hereInst = GetInstanceInfo and select(8, GetInstanceInfo())
        for _, z in ipairs(raids) do if z.id == hereInst then encRaid = z.id break end end
        encRaid = encRaid or raids[1].id
    end
    if encRaid then E.LoadZone(encRaid) end
    local cands = EncCandidates(spec.key)
    local valid = false
    for _, c in ipairs(cands) do if c.id == encSel then valid = true break end end
    if not valid then encSel = cands[1] and cands[1].id or nil end
    local plan = encSel and E:GetPlan(spec.key, encSel, encDiff, false) or nil

    local hasBW = E and E.HasBigWigs and E.HasBigWigs()
    local function doImport(text)
        if not (encSel and text and text:gsub("%s", "") ~= "") then return end
        local p = E:GetPlan(spec.key, encSel, encDiff, true)
        local entries, skipped = E.ParseMRT(text, E.PlayerName(), E.SidToKey(spec))
        for _, e in ipairs(entries) do p.entries[#p.entries + 1] = e end
        print(("|cff%sPRIO|r: imported %d cooldown(s)%s."):format(UI.accentHex or "0cd29f", #entries,
            (#skipped > 0) and (", skipped " .. #skipped) or ""))
        AfterChange(); Options:ShowPage("encounters")
    end

    --------------------------------------------------------------------------
    -- CARD: PLAN  (raid + difficulty, boss tabs, entry editor, buttons)
    --------------------------------------------------------------------------
    do
        local card = StartCard("Plan")
        -- Difficulty pills, top-right, on the title row.
        do
            local opts = {}
            for _, d in ipairs(E.DIFF_ORDER) do opts[#opts + 1] = { value = d.id, text = d.label } end
            local seg = UI.Segmented(card, opts, function() return encDiff end,
                function(v) encDiff = v end, function() Options:ShowPage("encounters") end)
            seg:SetPoint("TOPRIGHT", -CARD_PAD, -9)
        end
        local iy = 40
        -- Raid dropdown.
        if #raids > 0 then
            local rl = UI.Font(card, 12, C.muted); rl:SetPoint("TOPLEFT", CARD_PAD, -iy - 5); rl:SetText("Raid")
            local opts = {}
            for _, z in ipairs(raids) do opts[#opts + 1] = { value = z.id, text = z.name } end
            local dd = UI.Dropdown(card, math.min(260, innerW - 60), opts, function() return encRaid end,
                function(v) encRaid = v; encSel = nil; E.LoadZone(v) end,
                function() Options:ShowPage("encounters") end)
            dd:SetPoint("TOPLEFT", CARD_PAD + 44, -iy)
            iy = iy + 36
        end
        -- Boss dropdown.
        if #cands == 0 then
            local none = UI.Font(card, 12.5, C.faint); none:SetPoint("TOPLEFT", CARD_PAD, -iy)
            none:SetWidth(innerW); none:SetJustifyH("LEFT"); none:SetWordWrap(true)
            none:SetText(hasBW and "No bosses for this raid yet \226\128\148 pick another raid, or import an MRT note."
                or "Install BigWigs to list raid bosses (no pull needed), or import an MRT note.")
            iy = iy + 40
        else
            local bl = UI.Font(card, 12, C.muted); bl:SetPoint("TOPLEFT", CARD_PAD, -iy - 5); bl:SetText("Boss")
            local opts = {}
            for _, c in ipairs(cands) do opts[#opts + 1] = { value = c.id, text = c.name } end
            local dd = UI.Dropdown(card, math.min(260, innerW - 60), opts, function() return encSel end,
                function(v) encSel = v end, function() Options:ShowPage("encounters") end)
            dd:SetPoint("TOPLEFT", CARD_PAD + 44, -iy)
            iy = iy + 36
        end

        -- Divider.
        if #cands > 0 then
            local div = UI.Solid(card, "ARTWORK", { 1, 1, 1 }, 0.06)
            div:SetPoint("TOPLEFT", CARD_PAD, -iy); div:SetPoint("RIGHT", card, "RIGHT", -CARD_PAD, 0); div:SetHeight(1)
            iy = iy + 12
        end

        if encSel and not plan then
            local none = UI.Font(card, 12.5, C.faint); none:SetPoint("TOPLEFT", CARD_PAD, -iy)
            none:SetText("No plan for this boss/difficulty yet.")
            iy = iy + 26
            local cr = EncBtn(card, "Create plan", 130, true, function()
                E:GetPlan(spec.key, encSel, encDiff, true); AfterChange(); Options:ShowPage("encounters") end)
            cr:SetPoint("TOPLEFT", CARD_PAD, -iy)
            local imp = EncBtn(card, "Import MRT note", 150, false, function()
                UI.PasteBox("Import MRT note", "Paste a lorrgs / guild MRT note \226\128\148 PRIO keeps only your cooldowns", doImport) end)
            imp:SetPoint("LEFT", cr, "RIGHT", 10, 0)
            iy = iy + 34
        elseif plan then
            -- Plan-enabled toggle on its own row.
            local el = UI.Font(card, 12.5, C.text); el:SetPoint("TOPLEFT", CARD_PAD, -iy - 3); el:SetText("Plan enabled")
            local et = UI.Toggle(card, function() return plan.enabled ~= false end,
                function(v) plan.enabled = v and true or false end, AfterChange)
            et:SetPoint("TOPLEFT", CARD_PAD + 100, -iy)
            iy = iy + 32

            local spellOpts = {}
            for _, k in ipairs(spec.pickable or {}) do
                local sid = spec.spells[k]
                if sid then spellOpts[#spellOpts + 1] = { value = k, text = API.SpellName(sid) } end
            end
            local ROWH = 34
            for i, entry in ipairs(plan.entries) do
                entry.trig = entry.trig or defaultTrig("time")
                local sid = spec.spells[entry.spell]
                local ic = EncIcon(card, sid, 26); ic:SetPoint("TOPLEFT", CARD_PAD, -iy - 2)
                local sdd = UI.Dropdown(card, 128, spellOpts, function() return entry.spell end,
                    function(v) entry.spell = v; AfterChange(); Options:ShowPage("encounters") end)
                sdd:SetPoint("TOPLEFT", CARD_PAD + 34, -iy)
                local tdd = UI.Dropdown(card, 92, {
                    { value = "time", text = "At time" }, { value = "cast", text = "On cast" }, { value = "phase", text = "On phase" },
                }, function() return entry.trig.type end,
                   function(v) entry.trig = defaultTrig(v); AfterChange(); Options:ShowPage("encounters") end)
                tdd:SetPoint("LEFT", sdd, "RIGHT", 6, 0)
                if entry.trig.type == "time" then
                    local st = UI.Stepper(card, 92, 0, 900, function() return entry.trig.at or 0 end,
                        function(v) entry.trig.at = v end, AfterChange, 5, fmtMMSS)
                    st:SetPoint("LEFT", tdd, "RIGHT", 6, 0)
                elseif entry.trig.type == "cast" then
                    local copts = {}
                    for _, a in ipairs(E.AbilitiesFor(encSel)) do copts[#copts + 1] = { value = a.spell, text = a.name } end
                    if #copts == 0 then copts[1] = { value = entry.trig.spell or 0, text = "(enter the raid to list)" } end
                    local cdd = UI.Dropdown(card, 128, copts, function() return entry.trig.spell end,
                        function(v) entry.trig.spell = tonumber(v) or v end, AfterChange)
                    cdd:SetPoint("LEFT", tdd, "RIGHT", 6, 0)
                    local occ = UI.Stepper(card, 50, 1, 8, function() return entry.trig.occ or 1 end,
                        function(v) entry.trig.occ = v end, AfterChange, 1, function(n) return "#" .. n end)
                    occ:SetPoint("LEFT", cdd, "RIGHT", 6, 0)
                elseif entry.trig.type == "phase" then
                    local st = UI.Stepper(card, 96, 1, 8, function() return entry.trig.stage or 1 end,
                        function(v) entry.trig.stage = v end, AfterChange, 1, function(n) return "phase " .. n end)
                    st:SetPoint("LEFT", tdd, "RIGHT", 6, 0)
                end
                local x = CreateFrame("Button", nil, card); x:SetSize(22, 22); x:SetPoint("TOPRIGHT", -CARD_PAD, -iy - 2)
                local xf = UI.Font(x, 15, C.faint); xf:SetPoint("CENTER"); xf:SetText("\195\151")
                x:SetScript("OnEnter", function() xf:SetTextColor(0.88, 0.41, 0.35) end)
                x:SetScript("OnLeave", function() xf:SetTextColor(C.faint[1], C.faint[2], C.faint[3]) end)
                x:SetScript("OnClick", function() table.remove(plan.entries, i); AfterChange(); Options:ShowPage("encounters") end)
                iy = iy + ROWH
            end
            iy = iy + 6
            local add = EncBtn(card, "+  Assign cooldown", 150, false, function()
                local firstKey = spellOpts[1] and spellOpts[1].value
                plan.entries[#plan.entries + 1] = { spell = firstKey, trig = defaultTrig("time") }
                AfterChange(); Options:ShowPage("encounters") end)
            add:SetPoint("TOPLEFT", CARD_PAD, -iy)
            local imp = EncBtn(card, "Import MRT", 110, false, function()
                UI.PasteBox("Import MRT note", "Paste a lorrgs / guild MRT note \226\128\148 PRIO keeps only your cooldowns", doImport) end)
            imp:SetPoint("LEFT", add, "RIGHT", 8, 0)
            local clr = EncBtn(card, "Clear", 80, false, function()
                local byEnc = db.encounterPlans and db.encounterPlans[spec.key]
                if byEnc and byEnc[encSel] then byEnc[encSel][encDiff] = nil end
                AfterChange(); Options:ShowPage("encounters") end)
            clr:SetPoint("LEFT", imp, "RIGHT", 8, 0)
            iy = iy + 36
        end
        EndCard(card, iy + 8)
    end

    if not plan then return end

    --------------------------------------------------------------------------
    -- CARD: TIMELINE  (lorrgs-style: boss abilities up top, your cooldowns below,
    -- draggable along a fixed 10-minute pull clock)
    --------------------------------------------------------------------------
    do
        local card = StartCard("Timeline")
        local iy = 40
        local SPAN = 600                     -- always show 0:00 - 10:00
        local trackW = innerW
        local TOP_H, MID_H, BOT_H = 34, 18, 52
        local trackH = TOP_H + MID_H + BOT_H
        local function tx(sec) return (math.max(0, math.min(SPAN, sec)) / SPAN) * trackW end

        local track = CreateFrame("Frame", nil, card)
        track:SetPoint("TOPLEFT", CARD_PAD, -iy); track:SetSize(trackW, trackH)
        -- Lane backgrounds.
        local top = UI.Solid(track, "BACKGROUND", C.panel, 1); top:SetPoint("TOPLEFT", 0, 0); top:SetPoint("TOPRIGHT", 0, 0); top:SetHeight(TOP_H)
        local bot = UI.Solid(track, "BACKGROUND", C.panel, 1); bot:SetPoint("BOTTOMLEFT", 0, 0); bot:SetPoint("BOTTOMRIGHT", 0, 0); bot:SetHeight(BOT_H)
        -- Minute grid + labels (down the middle band).
        for m = 0, 10 do
            local sec = m * 60
            local ln = UI.Solid(track, "ARTWORK", { 1, 1, 1 }, m % 5 == 0 and 0.12 or 0.05)
            ln:SetPoint("TOP", track, "TOPLEFT", tx(sec), 0); ln:SetPoint("BOTTOM", track, "BOTTOMLEFT", tx(sec), 0); ln:SetWidth(1)
            local tick = UI.Font(track, 10, C.faint); tick:SetWidth(30); tick:SetJustifyH("CENTER")
            tick:SetPoint("TOP", track, "TOPLEFT", tx(sec), -TOP_H - 3); tick:SetText(m .. ":00")
        end

        -- TOP lane: boss abilities. If a pull has been recorded (learn-from-pull), place each
        -- at its real time; otherwise show the boss's ability icons as an evenly-spaced
        -- reference (Blizzard only exposes exact timings during a pull -- they snap into place
        -- once you've pulled the boss with BigWigs).
        local VIOLET = C.violet or { 0.71, 0.5, 0.91 }
        local learned = db.encounterLearned and db.encounterLearned[encSel]
        local timed = {}
        if type(learned) == "table" then
            for sid, info in pairs(learned) do
                local fireAt = (tonumber(info and info.at) or 0) + (tonumber(info and info.fireIn) or 0)
                if fireAt > 0 and fireAt <= SPAN then timed[#timed + 1] = { sid = sid, at = fireAt } end
            end
        end
        if #timed > 0 then
            for _, m in ipairs(timed) do
                local mk = UI.Solid(track, "ARTWORK", VIOLET, 0.9)
                mk:SetPoint("TOP", track, "TOPLEFT", tx(m.at), -2); mk:SetWidth(2); mk:SetHeight(TOP_H - 4)
                local ic = EncIcon(track, m.sid, 18); ic:SetPoint("CENTER", track, "TOPLEFT", tx(m.at), -TOP_H / 2)
            end
        else
            local abils = (E.AbilitiesFor and E.AbilitiesFor(encSel)) or {}
            local n = #abils
            if n > 0 then
                for i, a in ipairs(abils) do
                    local ax = ((i - 0.5) / n) * trackW
                    local ic = EncIcon(track, a.spell, 18); ic:SetPoint("CENTER", track, "TOPLEFT", ax, -TOP_H / 2)
                end
            else
                local bl = UI.Font(track, 10.5, C.faint); bl:SetPoint("LEFT", track, "TOPLEFT", 8, -TOP_H / 2)
                bl:SetText(hasBW and "Pick a boss to show its abilities" or "Install BigWigs to show boss abilities")
            end
        end

        -- BOTTOM lane: your cooldowns. Time triggers are DRAGGABLE; cast/phase sit at the
        -- left edge (they fire on their event, not the clock).
        local eventN = 0
        for _, e in ipairs(plan.entries) do
            local sid = spec.spells[e.spell]
            if e.trig.type == "time" then
                local ic = EncIcon(track, sid, 30)
                ic:EnableMouse(true)
                local tl = UI.Font(ic, 10, C.head); tl:SetPoint("TOP", ic, "BOTTOM", 0, -1)
                local function place() ic:ClearAllPoints(); ic:SetPoint("CENTER", track, "TOPLEFT", tx(e.trig.at or 0), -TOP_H - MID_H - BOT_H / 2); tl:SetText(fmtMMSS(e.trig.at or 0)) end
                place()
                local dragging = false
                ic:SetScript("OnMouseDown", function() dragging = true end)
                ic:SetScript("OnMouseUp", function() dragging = false; AfterChange(); Options:ShowPage("encounters") end)
                ic:SetScript("OnUpdate", function()
                    if not dragging then return end
                    local left, scale = track:GetLeft(), track:GetEffectiveScale()
                    if not (left and scale and scale > 0 and trackW > 0) then return end
                    local mx = GetCursorPosition() / scale
                    local f = math.max(0, math.min(1, (mx - left) / trackW))
                    e.trig.at = math.floor((f * SPAN) / 5 + 0.5) * 5
                    place()
                end)
            else
                local ic = EncIcon(track, sid, 24)
                ic:SetPoint("BOTTOMLEFT", track, "BOTTOMLEFT", 4 + eventN * 28, 4)
                eventN = eventN + 1
            end
        end
        iy = iy + trackH + 16

        local leg = UI.Font(card, 11, C.faint); leg:SetPoint("TOPLEFT", CARD_PAD, -iy)
        leg:SetWidth(innerW); leg:SetJustifyH("LEFT"); leg:SetWordWrap(true)
        leg:SetText("Top row = the boss's abilities (exact times fill in once you've pulled with BigWigs). Drag your cooldowns along the bottom to set their pull time." ..
            (eventN > 0 and "  Boss-cast / phase cooldowns (bottom-left) fire on their event, so they aren't on the clock." or ""))
        iy = iy + 28
        EndCard(card, iy)
    end

    --------------------------------------------------------------------------
    -- CARD: WHAT PRIO SHOWS  (assigned cooldowns, held out of the auto rotation)
    --------------------------------------------------------------------------
    do
        local card = StartCard("What PRIO shows")
        local iy = 40
        local sub = UI.Font(card, 11.5, C.muted); sub:SetPoint("TOPLEFT", CARD_PAD, -iy)
        sub:SetWidth(innerW); sub:SetJustifyH("LEFT"); sub:SetWordWrap(true)
        sub:SetText("These cooldowns are held out of your normal rotation and pushed to the primary slot when their trigger fires:")
        iy = iy + 30
        if #plan.entries == 0 then
            local none = UI.Font(card, 12, C.faint); none:SetPoint("TOPLEFT", CARD_PAD, -iy); none:SetText("Nothing assigned yet.")
            iy = iy + 24
        else
            for _, e in ipairs(plan.entries) do
                local sid = spec.spells[e.spell]
                local ic = EncIcon(card, sid, 30); ic:SetPoint("TOPLEFT", CARD_PAD, -iy)
                local nm = UI.Font(card, 13, C.head); nm:SetPoint("TOPLEFT", CARD_PAD + 40, -iy + 1)
                nm:SetText((sid and API.SpellName(sid)) or tostring(e.spell))
                local tg = UI.Font(card, 11.5, C.accent); tg:SetPoint("TOPLEFT", CARD_PAD + 40, -iy + 17)
                tg:SetText(E.TriggerLabel and E.TriggerLabel(e.trig) or "")
                iy = iy + 38
            end
        end
        EndCard(card, iy + 4)
    end
end

function Pages.general()
    local db = PRIO.db
    Section("Behavior")
    local function tog(label, key, extra)
        SettingRow(label, 24, function(r)
            local t = UI.Toggle(r, function() return db[key] end, function(v) db[key] = v end,
                function() if extra then extra() end AfterChange() end)
            t:SetPoint("RIGHT", 0, 0)
        end)
    end
    tog("Enabled", "enabled")
    tog("Lock frame", "locked", function() if PRIO.Display then PRIO.Display:ApplyLock() end end)
    tog("Show out of combat", "showOOC")
    tog("Mode buttons under display", "showModeButtons", function() if PRIO.Display then PRIO.Display:Refresh() end end)
    tog("Opener at pull", "useOpener")
    tog("Pre-combat reminders", "showPrecombat")
    tog("Advance primary while casting", "advanceWhileCasting")
    tog("Minimap button", "minimapShow", function() if PRIO.UpdateMinimapButton then PRIO.UpdateMinimapButton() end end)
    tog("Auto-enable enemy nameplates", "manageNameplates", function() if API.EnsureNameplates then API.EnsureNameplates() end end)
    tog("Class-colored accent", "classColor", function()
        if PRIO.UI then PRIO.UI.ApplyAccent() end
        if PRIO.RecolorMinimapButton then PRIO.RecolorMinimapButton() end
        print("|cff" .. (PRIO.UI and PRIO.UI.accentHex or "0cd29f") .. "PRIO|r: accent updated \226\128\148 /reload to recolor already-open windows.")
    end)

    Section("Enemy detection")
    SettingRow("Count method", 30, function(r)
        local seg = UI.Segmented(r, {
            { value = "engaged", text = "Engaged" }, { value = "nameplates", text = "Nameplates" },
        }, function() return db.enemyDetect end, function(v) db.enemyDetect = v end, AfterChange)
        seg:SetPoint("RIGHT", 0, 0)
    end)

    Section("Auto mode thresholds")
    -- Only show the cleave threshold for specs that actually offer a cleave tier
    -- (e.g. Windwalker collapses cleave into AoE and hides the tab).
    local thSpec = CurrentSpec()
    local offersCleave = true
    if thSpec then
        offersCleave = false
        for _, m in ipairs(Cond.SpecModes(thSpec)) do
            if m.value == "cleave" then offersCleave = true; break end
        end
    end
    if offersCleave then
        SettingRow("Cleave at (enemies)", 26, function(r)
            local s = UI.Slider(r, 200, 2, 6, 1, function() return db.cleaveAt end,
                function(v) db.cleaveAt = v end, AfterChange)
            s:SetPoint("RIGHT", 0, 0)
        end)
    end
    SettingRow("AoE at (enemies)", 26, function(r)
        -- Per-spec threshold (specs like Arms default to 2 and drop the cleave tier);
        -- falls back to the global for the current spec.
        local sp = CurrentSpec()
        local s = UI.Slider(r, 200, 2, 10, 1,
            function() return (sp and db.aoeThreshold and db.aoeThreshold[sp.key])
                or (sp and sp.aoeAt) or db.aoeAt end,
            function(v)
                if sp then db.aoeThreshold = db.aoeThreshold or {}; db.aoeThreshold[sp.key] = v
                else db.aoeAt = v end
            end, AfterChange)
        s:SetPoint("RIGHT", 0, 0)
    end)

    Section("Update rate")
    SettingRow("In combat", 26, function(r)
        local s = UI.Slider(r, 200, 50, 500, 10,
            function() return math.floor((db.combatRate or 0.15) * 1000 + 0.5) end,
            function(v) db.combatRate = v / 1000 end, AfterChange, " ms")
        s:SetPoint("RIGHT", 0, 0)
    end)
    SettingRow("Out of combat", 26, function(r)
        local s = UI.Slider(r, 200, 100, 1000, 50,
            function() return math.floor((db.idleRate or 0.5) * 1000 + 0.5) end,
            function(v) db.idleRate = v / 1000 end, AfterChange, " ms")
        s:SetPoint("RIGHT", 0, 0)
    end)

    Section("Tools")
    SettingRow("Debug window", 30, function(r)
        local b = UI.Card(r, C.control, 0.1)
        b:SetSize(120, 26); b:SetPoint("RIGHT", 0, 0)
        local bb = CreateFrame("Button", nil, b); bb:SetAllPoints()
        local fs = UI.Font(b, 12, C.accent); fs:SetPoint("CENTER"); fs:SetText("Open")
        bb:SetScript("OnClick", function() if PRIO.Debug then PRIO.Debug:Toggle() end end)
    end)
    SettingRow("Display position", 30, function(r)
        local b = UI.Card(r, C.control, 0.1)
        b:SetSize(120, 26); b:SetPoint("RIGHT", 0, 0)
        local bb = CreateFrame("Button", nil, b); bb:SetAllPoints()
        local fs = UI.Font(b, 12, C.accent); fs:SetPoint("CENTER"); fs:SetText("Reset")
        bb:SetScript("OnClick", function()
            db.point = { "CENTER", "CENTER", 0, -180 }
            if PRIO.Display then PRIO.Display:Refresh() end
        end)
    end)
end

local RED = { 0.88, 0.41, 0.35 }
local function textButton(parent, w, label, color, onClick)
    -- faint tinted fill (alpha via the color's 4th element) + accent border + text
    local b = UI.Card(parent, { color[1], color[2], color[3], 0.14 }, 0.4); b:SetSize(w, 24)
    local bb = CreateFrame("Button", nil, b); bb:SetAllPoints()
    local fs = UI.Font(b, 12, color); fs:SetPoint("CENTER"); fs:SetText(label)
    bb:SetScript("OnEnter", function() b:SetBackdropColor(color[1], color[2], color[3], 0.30) end)
    bb:SetScript("OnLeave", function() b:SetBackdropColor(color[1], color[2], color[3], 0.14) end)
    bb:SetScript("OnClick", onClick)
    return b
end

local selectedProfile = ""
function Pages.profiles()
    local db = PRIO.db

    Section("Preset")
    SettingRow("Author's recommended layout", 28, function(r)
        local b = textButton(r, 160, "Apply recommended", C.accent,
            function() PRIO:ApplyPreset("Recommended") end)
        b:SetPoint("RIGHT", 0, 0)
    end)

    local names = {}
    for n in pairs(db.profiles or {}) do names[#names + 1] = n end
    table.sort(names)
    if selectedProfile ~= "" and not (db.profiles and db.profiles[selectedProfile]) then
        selectedProfile = ""   -- was deleted
    end

    Section("Profiles")
    SettingRow("Load a profile", 30, function(r)
        local opts = {}
        for _, n in ipairs(names) do opts[#opts + 1] = { value = n, text = n } end
        if #opts == 0 then opts[1] = { value = "", text = "(no profiles saved)" } end
        local dd = UI.Dropdown(r, 200, opts,
            function() return selectedProfile end,
            function(v) selectedProfile = v end,
            function() if selectedProfile ~= "" then PRIO:ApplyProfile(selectedProfile) end end)
        dd:SetPoint("RIGHT", 0, 0)
    end)
    SettingRow("Manage", 30, function(r)
        local del = textButton(r, 80, "Delete", RED, function()
            if selectedProfile ~= "" then PRIO:DeleteProfile(selectedProfile); selectedProfile = ""; Options:ShowPage("profiles") end
        end)
        del:SetPoint("RIGHT", 0, 0)
        local save = textButton(r, 150, "Save current as\226\128\166", C.accent,
            function() StaticPopup_Show("PRIO_NEW_PROFILE") end)
        save:SetPoint("RIGHT", del, "LEFT", -8, 0)
    end)

    local hint = Track(UI.Font(content, 11.5, C.faint))
    hint:SetPoint("TOPLEFT", 0, -cursorY); hint:SetPoint("RIGHT", content, "RIGHT", -8, 0)
    hint:SetJustifyH("LEFT"); hint:SetWordWrap(true)
    hint:SetText("Selecting a profile applies it immediately. A profile stores your settings and all custom priority lists.")
    cursorY = cursorY + 34
end

--------------------------------------------------------------------------------
-- Sidebar navigation
--------------------------------------------------------------------------------
--------------------------------------------------------------------------------
-- Keybinds: per-spec keybind overrides. db.keybindOverrides[specKey][spellID] = text.
-- API.Keybind returns the override first, so the strip, the bind nudge and alerts all
-- pick it up. An empty text keeps the row but falls back to the action-bar bind.
--------------------------------------------------------------------------------
local function KeybindStore(spec, create)
    local db = PRIO.db
    if create then
        db.keybindOverrides = db.keybindOverrides or {}
        db.keybindOverrides[spec.key] = db.keybindOverrides[spec.key] or {}
    end
    return db.keybindOverrides and db.keybindOverrides[spec.key]
end

local function KeybindBox(parent, text, onChange)
    local box = UI.Card(parent, C.control, 0.12)
    box:SetSize(84, 24)
    local eb = CreateFrame("EditBox", nil, box)
    eb:SetPoint("TOPLEFT", 6, 0); eb:SetPoint("BOTTOMRIGHT", -6, 0)
    eb:SetFontObject(ChatFontNormal); eb:SetAutoFocus(false); eb:SetMaxLetters(8)
    eb:SetJustifyH("CENTER")
    eb:SetText(text or "")
    eb:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    eb:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    eb:SetScript("OnTextChanged", function(self, user) if user then onChange(self:GetText() or "") end end)
    box.eb = eb
    return box
end

function Pages.keybinds()
    local spec = CurrentSpec()
    if not spec then
        Section("Keybinds")
        SettingRow("No spec profile for your current specialization.", 26, function() end)
        return
    end
    local store = KeybindStore(spec, false) or {}

    Section("Overrides \226\128\148 " .. (spec.label or spec.key))
    local intro = Track(CreateFrame("Frame", nil, content))
    intro:SetSize(contentW, 34); intro:SetPoint("TOPLEFT", 0, -cursorY)
    local ifs = UI.Font(intro, 12, C.muted); ifs:SetPoint("TOPLEFT", 0, 0); ifs:SetPoint("RIGHT", 0, 0)
    ifs:SetJustifyH("LEFT"); ifs:SetWordWrap(true)
    ifs:SetText("Add an ability and type the key to show for it. Overrides are per spec and win over whatever PRIO finds on your bars. Clear the text to go back to the bar bind.")
    cursorY = cursorY + 40

    -- Rows, sorted by ability name.
    local ids = {}
    for sid in pairs(store) do ids[#ids + 1] = sid end
    table.sort(ids, function(a, b) return (API.SpellName(a) or "") < (API.SpellName(b) or "") end)
    for _, sid in ipairs(ids) do
        local r = Track(CreateFrame("Frame", nil, content))
        r:SetSize(contentW, 30); r:SetPoint("TOPLEFT", 0, -cursorY)
        local ic = r:CreateTexture(nil, "ARTWORK"); ic:SetSize(22, 22); ic:SetPoint("LEFT", 0, 0)
        ic:SetTexture(API.SpellTexture(sid)); ic:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        local nm = UI.Font(r, 13, C.text); nm:SetPoint("LEFT", ic, "RIGHT", 10, 0)
        nm:SetText(API.SpellName(sid) or ("#" .. sid))
        local del = IconButton(r, "\195\151", true, function()
            local t = KeybindStore(spec, false)
            if t then t[sid] = nil end
            AfterChange(); Options:ShowPage("keybinds")
        end)
        del:SetPoint("RIGHT", 0, 0)
        local box = KeybindBox(r, store[sid], function(txt)
            KeybindStore(spec, true)[sid] = txt
            AfterChange()
        end)
        box:SetPoint("RIGHT", del, "LEFT", -10, 0)
        local bar = API.BarKeybind(sid)
        local hint = UI.Font(r, 11.5, C.faint); hint:SetPoint("RIGHT", box, "LEFT", -10, 0)
        hint:SetText((bar and bar ~= "") and ("on bars: " .. bar) or "not found on bars")
        cursorY = cursorY + 34
    end
    if #ids == 0 then
        local e = Track(CreateFrame("Frame", nil, content))
        e:SetSize(contentW, 24); e:SetPoint("TOPLEFT", 0, -cursorY)
        local efs = UI.Font(e, 12.5, C.faint); efs:SetPoint("LEFT", 0, 0)
        efs:SetText("No overrides yet.")
        cursorY = cursorY + 28
    end

    cursorY = cursorY + 6
    SettingRow("", 28, function(r)
        local add
        add = textButton(r, 150, "+ Add ability", C.accent, function()
            ShowSpellPicker(add, spec, function(sid)
                if not sid then return end
                local t = KeybindStore(spec, true)
                if t[sid] == nil then t[sid] = "" end
                Options:ShowPage("keybinds")
            end)
        end)
        add:SetPoint("RIGHT", 0, 0)
    end)
end

local NAV = {
    { header = "DISPLAY",  items = { { label = "Icons & Layout", page = "display" },
                                     { label = "Keybinds",       page = "keybinds", new = true } } },
    { header = "ROTATION", items = { { label = "Priorities",     page = "rotation" },
                                     { label = "Opener",         page = "opener" } } },
    -- Encounter planner (docs/encounter-planner.md): assign cooldowns to fight timings /
    -- boss abilities; the engine suppresses them from auto and injects on cue.
    { header = "RAID",     items = { { label = "Encounters",     page = "encounters", new = true } } },
    { header = "GENERAL",  items = { { label = "Behavior",       page = "general" },
                                     { label = "Profiles",       page = "profiles" } } },
}

local PAGE_META = {
    display  = { title = "Display",    desc = "Size, layout, and what the strip draws on each icon." },
    keybinds = { title = "Keybinds",   desc = "Set the key PRIO shows for an ability when it can't find it on your action bars (stealth / stance bars, macros, mouse binds)." },
    rotation = { title = "Priorities", desc = "Order abilities highest to lowest. PRIO shows the first one that's ready and passes its condition." },
    opener   = { title = "Opener",     desc = "The exact sequence PRIO shows at the pull, in order. Steps that aren't known or ready are skipped." },
    encounters = { title = "Encounters", desc = "Assign cooldowns to fight timings or boss abilities. PRIO holds them out of the normal rotation and recommends them on cue (needs BigWigs for live triggers)." },
    general  = { title = "Behavior",   desc = "Enable, lock, out-of-combat visibility, and auto-mode thresholds." },
    profiles = { title = "Profiles",   desc = "Save your settings and priority lists as named profiles, or apply the recommended preset." },
}

function Options:ShowPage(key)
    -- Preserve the scroll position when re-rendering the SAME page (adding/moving/
    -- removing a priority row rebuilds the page -- don't yank the user back to the top).
    -- Reset to the top only when switching to a different page.
    local samePage = (key == currentPage)
    local prevScroll = (samePage and scroll) and scroll:GetVerticalScroll() or 0
    currentPage = key

    -- Brand spec context (mirrors the active spec profile, or a neutral note).
    if win and win.specLabel then
        local id = API.GetSpecID and API.GetSpecID()
        local sp = id and PRIO.specs and PRIO.specs[id]
        win.specLabel:SetText(sp and sp.label or "No spec profile")
    end
    -- clear old content (hide; new widgets overlay at the same positions)
    if picker then picker:Hide() end
    if editor and key ~= "rotation" then editor:Hide() end
    for _, f in ipairs(kids) do f:Hide() end
    wipe(kids)

    -- header text
    local meta = PAGE_META[key]
    header.title:SetText(meta.title)
    header.desc:SetText(meta.desc)

    -- nav highlight
    for _, b in ipairs(navButtons) do b:SetActive(b.page == key) end

    -- build
    cursorY = 4
    Pages[key]()
    content:SetHeight(math.max(cursorY + 20, 360))
    -- Restore scroll on an in-place refresh. Adding a row grows the content, and the
    -- ScrollFrame recomputes its scroll RANGE a frame later -- so setting the offset now
    -- can get clamped to the stale (smaller) range and snap to the top. Reassert on the
    -- next frame once the range has updated.
    if samePage then
        local function restore()
            local maxScroll = math.max(0, content:GetHeight() - scroll:GetHeight())
            scroll:SetVerticalScroll(math.min(prevScroll, maxScroll))
        end
        restore()
        C_Timer.After(0, restore)
    else
        scroll:SetVerticalScroll(0)
    end
end

-- Rebuild the current page if the window is open (e.g. after an external change).
function Options:RefreshOpen()
    if win and win:IsShown() then self:ShowPage(currentPage) end
end

--------------------------------------------------------------------------------
-- Build the window once
--------------------------------------------------------------------------------
function Options:Build()
    if win then return end
    win = UI.Window("PRIOOptions", 720, 524, "PRIO")
    win:HookScript("OnHide", function()
        UI.CloseMenu()
        if picker then picker:Hide() end
        if editor then editor:Hide() end
    end)
    win.title:ClearAllPoints()
    win.title:SetPoint("TOPLEFT", 18, -16)
    local ver = UI.Font(win, 11, C.faint)
    ver:SetPoint("TOPLEFT", win.title, "BOTTOMLEFT", 1, -1)
    ver:SetText("v" .. PRIO.version)

    -- Live condition dots on the priority page.
    local acc = 0
    win:SetScript("OnUpdate", function(_, dt)
        acc = acc + dt
        if acc < 0.15 or currentPage ~= "rotation" or #statusRows == 0 then return end
        acc = 0
        local S = PRIO.Engine and PRIO.Engine:CurrentState()
        if not S then return end
        for _, sr in ipairs(statusRows) do
            local col
            if sr.sid and not API.IsKnown(sr.sid) then
                col = DOTCOL.unknown        -- not talented -> the row can't fire
            else
                col = DOTCOL[PRIO.Cond.RowStatus(sr.cond, S, sr.sid)] or DOTCOL.open
            end
            sr.dot:SetColorTexture(col[1], col[2], col[3], 1)
        end
    end)

    -- Sidebar background + divider
    sidebar = UI.Solid(win, "BACKGROUND", C.sidebar)
    sidebar:SetPoint("TOPLEFT", 1, -1)
    sidebar:SetPoint("BOTTOMLEFT", 1, 1)
    sidebar:SetWidth(SIDEBAR_W)
    local divider = UI.Solid(win, "BORDER", { 1, 1, 1 }, 0.07)
    divider:SetPoint("TOPLEFT", SIDEBAR_W, -1); divider:SetPoint("BOTTOMLEFT", SIDEBAR_W, 1)
    divider:SetWidth(1)

    -- Brand wordmark: PR in white, IO in accent (matches the mockup); spec context below.
    win.title:ClearAllPoints(); win.title:SetPoint("TOPLEFT", 18, -16)
    win.title:SetTextColor(C.head[1], C.head[2], C.head[3])
    win.title:SetText("PR|cff" .. UI.accentHex .. "IO|r")
    ver:ClearAllPoints(); ver:SetPoint("TOPLEFT", win.title, "BOTTOMLEFT", 1, -3)
    win.specLabel = UI.Font(win, 11.5, C.muted)
    win.specLabel:SetPoint("TOPLEFT", ver, "BOTTOMLEFT", 0, -3)
    win.specLabel:SetPoint("RIGHT", win, "LEFT", SIDEBAR_W - 10, 0)
    win.specLabel:SetJustifyH("LEFT"); win.specLabel:SetWordWrap(false)
    local brandLine = UI.Solid(win, "BORDER", { 1, 1, 1 }, 0.06)
    brandLine:SetPoint("TOPLEFT", 12, -74); brandLine:SetWidth(SIDEBAR_W - 24); brandLine:SetHeight(1)

    -- Nav
    local y = 88
    for _, group in ipairs(NAV) do
        local gh = UI.FontD(win, 11, C.faint)
        gh:SetPoint("TOPLEFT", 18, -y); gh:SetText(group.header)
        y = y + 22
        for _, item in ipairs(group.items) do
            local disabled = item.soon
            local b = CreateFrame("Button", nil, win)
            b:SetSize(SIDEBAR_W - 8, 30)
            b:SetPoint("TOPLEFT", 0, -y)
            b.page = item.page
            local activeBg = UI.Solid(b, "BACKGROUND", C.accent, 0.09); activeBg:SetAllPoints(); activeBg:Hide()
            local bar = UI.Solid(b, "ARTWORK", C.accent, 1)
            bar:SetPoint("TOPLEFT", 0, -5); bar:SetPoint("BOTTOMLEFT", 0, 5); bar:SetWidth(3); bar:Hide()
            local dot = UI.Solid(b, "OVERLAY", C.accent, 1); dot:SetSize(5, 5); dot:SetPoint("LEFT", 11, 0); dot:Hide()
            local hover = UI.Solid(b, "BACKGROUND", { 1, 1, 1 }, 0.04); hover:SetAllPoints(); hover:Hide()
            local baseCol = disabled and C.faint or C.muted
            local fs = UI.Font(b, 13.5, baseCol); fs:SetPoint("LEFT", 22, 0); fs:SetText(item.label)

            -- Optional pill (NEW / SOON), right-aligned.
            local pill = item.soon and "SOON" or item.new and "NEW" or nil
            if pill then
                local accentPill = item.new
                local pf = UI.FontD(b, 9.5, accentPill and C.accent or C.faint)
                pf:SetPoint("RIGHT", -8, 0); pf:SetText(pill)
                local pw = math.ceil(pf:GetStringWidth() + 0.5) + 10
                local pillBg = CreateFrame("Frame", nil, b, "BackdropTemplate")
                pillBg:SetPoint("RIGHT", -3, 0); pillBg:SetSize(pw, 15)
                pillBg:SetBackdrop({ edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
                local pc = accentPill and C.accent or C.faint
                pillBg:SetBackdropBorderColor(pc[1], pc[2], pc[3], 0.5)
                pf:SetParent(pillBg); pf:ClearAllPoints(); pf:SetPoint("CENTER", 0, 0)
            end

            if disabled then
                b:EnableMouse(false)   -- greyed, non-interactive
                b.SetActive = function() end
            else
                b.SetActive = function(_, on)
                    activeBg:SetShown(on); bar:SetShown(on); dot:SetShown(on)
                    fs:SetTextColor(on and C.head[1] or C.muted[1],
                                    on and C.head[2] or C.muted[2],
                                    on and C.head[3] or C.muted[3])
                end
                b:SetScript("OnEnter", function() if b.page ~= currentPage then hover:Show() end end)
                b:SetScript("OnLeave", function() hover:Hide() end)
                b:SetScript("OnClick", function() Options:ShowPage(b.page) end)
                navButtons[#navButtons + 1] = b
            end
            y = y + 32
        end
        y = y + 12
    end

    -- Header band (content side)
    header = CreateFrame("Frame", nil, win)
    header:SetPoint("TOPLEFT", SIDEBAR_W + 1, -1)
    header:SetPoint("TOPRIGHT", -1, -1)
    header:SetHeight(84)
    header.title = UI.FontD(header, 26, C.head, true)
    header.title:SetPoint("TOPLEFT", 22, -22)
    header.desc = UI.Font(header, 12.5, C.muted)
    header.desc:SetPoint("TOPLEFT", 22, -52)
    header.desc:SetPoint("RIGHT", -22, 0)
    header.desc:SetJustifyH("LEFT")
    local underline = UI.Solid(header, "ARTWORK", C.accent, 0.55)
    underline:SetPoint("BOTTOMLEFT", 22, 0); underline:SetPoint("BOTTOMRIGHT", -22, 0)
    underline:SetHeight(2)

    -- Scroll content
    scroll = CreateFrame("ScrollFrame", "PRIOOptionsScroll", win, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", SIDEBAR_W + 22, -94)
    scroll:SetPoint("BOTTOMRIGHT", -30, 16)
    content = CreateFrame("Frame", nil, scroll)
    contentW = 720 - SIDEBAR_W - 22 - 30 - 6
    content:SetSize(contentW, 500)
    scroll:SetScrollChild(content)

    -- Resizable + responsive: reflow the current page to the new width.
    win:SetResizable(true)
    if win.SetResizeBounds then
        win:SetResizeBounds(560, 380, 1200, 1000)
    elseif win.SetMinResize then
        win:SetMinResize(560, 380)
    end
    local grip = CreateFrame("Button", nil, win)
    grip:SetSize(16, 16); grip:SetPoint("BOTTOMRIGHT", -3, 3)
    local gt = grip:CreateTexture(nil, "OVERLAY")
    gt:SetAllPoints(); gt:SetTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    gt:SetVertexColor(C.accent[1], C.accent[2], C.accent[3], 0.8)
    grip:SetScript("OnMouseDown", function() win:StartSizing("BOTTOMRIGHT") end)
    grip:SetScript("OnMouseUp", function() win:StopMovingOrSizing() end)

    local resizePending
    local function reflow()
        contentW = math.max(300, math.floor(scroll:GetWidth() - 2))
        content:SetWidth(contentW)
    end
    win:SetScript("OnSizeChanged", function()
        reflow()
        if not resizePending then
            resizePending = true
            C_Timer.After(0.05, function()
                resizePending = false
                if win:IsShown() then Options:ShowPage(currentPage) end
            end)
        end
    end)

    self:ShowPage("display")
    C_Timer.After(0, reflow)   -- capture the real scroll width once laid out
end

function Options:Toggle()
    self:Build()
    if win:IsShown() then win:Hide()
    else win:Show(); self:ShowPage(currentPage) end
end
