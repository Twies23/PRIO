-- ResourceDebug.lua ------------------------------------------------------------
-- /prio resourcedebug: a standalone window showing ONLY the resources -- what the game
-- lets us read right now, what the engine is actually running on, and a log of every
-- move of the estimate with its cause (cast, lone gain tick, audio line, anchor, clamp).
--------------------------------------------------------------------------------

local ADDON, PRIO = ...
local API = PRIO.API
local UI  = PRIO.UI
local C   = UI.C

local RD = {}
PRIO.ResourceDebug = RD

local W = 400
local win, elapsed = nil, 0
local rows, logLines = {}, {}

local GREEN, AMBER, RED, GREY, BLUE = "0cd29f", "e0a03a", "e0685a", "5a6a76", "9fb0be"
local function col(c, s) return ("|cff%s%s|r"):format(c, tostring(s)) end

local function curSpec()
    local id = API.GetSpecID()
    return id and PRIO.specs and PRIO.specs[id]
end

local y
local function head(text)
    local f = UI.Font(win, 10.5, C.faint)
    f:SetPoint("TOPLEFT", 18, -y)
    f:SetText(text:upper())
    y = y + 18
end
local function row(id, label)
    local l = UI.Font(win, 12, C.muted)
    l:SetPoint("TOPLEFT", 18, -y)
    l:SetText(label)
    local v = UI.Font(win, 12.5, C.head)
    v:SetPoint("TOPLEFT", 150, -y)
    v:SetWidth(W - 150 - 16); v:SetJustifyH("LEFT"); v:SetWordWrap(false)
    rows[id] = v
    y = y + 20
end

function RD:Build()
    if win then return end
    win = UI.Window("PRIOResourceDebug", W, 560, "PRIO  Resources", "What the engine runs on, and why it moved")
    win:SetFrameStrata("DIALOG")
    y = 74
    head("Runic Power / resource")
    row("use",   "Engine uses")
    row("unanc", "Casts + ticks only")
    row("raw",   "Real value")
    row("pct",   "Percent read")
    row("band",  "Audio band")
    row("flag",  "Spender flag")
    row("ticks", "Gain ticks")
    row("check", "Last pull check")
    y = y + 6
    head("Runes")
    row("rUse",  "Engine uses")
    row("rCd",   "Per-rune read")
    row("rPw",   "Power read")
    row("rRe",   "Recharging")
    y = y + 6
    head("What moved it  (newest first)")
    for i = 1, 14 do
        local l = UI.Font(win, 11.5, C.faint)
        l:SetPoint("TOPLEFT", 18, -y)
        l:SetWidth(W - 34); l:SetJustifyH("LEFT"); l:SetWordWrap(false)
        logLines[i] = l
        y = y + 16
    end
    win:SetHeight(y + 16)
    win:SetScript("OnUpdate", function(_, dt)
        elapsed = elapsed + dt
        if elapsed >= 0.1 then elapsed = 0; RD:Update() end
    end)
    win:SetScript("OnShow", function() if PRIO.Engine then PRIO.Engine.resLogOn = true end end)
    win:SetScript("OnHide", function() if PRIO.Engine then PRIO.Engine.resLogOn = false end end)
end

local function set(id, s) if rows[id] then rows[id]:SetText(s) end end

function RD:Update()
    local spec = curSpec()
    local E = PRIO.Engine
    local P = E and E.P or {}
    local pt = spec and spec.resource
    local now = GetTime()

    -- What the engine is running on, and where that number came from.
    if not pt then
        set("use", col(GREY, "no tracked resource for this spec"))
        for _, k in ipairs({ "unanc", "raw", "pct", "band", "flag", "ticks", "check" }) do set(k, "") end
    else
        local src = P.resourceSource or "estimate"
        local good = (src == "raw" or src == "percent")
        local mid = (src == "lines")
        local mx = P.maelstromMax or spec.maelstromMax or "?"
        set("use", ("%s %s  %s"):format(col(good and GREEN or mid and BLUE or AMBER, math.floor((P.maelstrom or 0) + 0.5)),
            col(GREY, "/ " .. tostring(mx)), col(good and GREEN or mid and BLUE or AMBER, src)))
        -- Unanchored twin: only your casts + lone gain ticks, never clamped.
        if P.rawEst == nil then
            set("unanc", col(AMBER, "?") .. col(GREY, "  starts at your next read or pull"))
        else
            local ra = math.floor(P.rawEst + 0.5)
            local diff = ra - math.floor((P.maelstrom or 0) + 0.5)
            set("unanc", ("%s %s"):format(col(BLUE, ra), col(GREY, ("from %s%s"):format(P.rawEstSrc or "?",
                diff ~= 0 and ("  (engine %+d)"):format(-diff) or "  (same)"))))
        end
        local v = API.Power(pt)
        set("raw", v ~= nil and col(GREEN, v) or col(RED, "secret"))
        local pct = API.PowerPercent and API.PowerPercent(pt)
        set("pct", pct ~= nil and col(GREEN, pct .. "%") or col(RED, "secret"))

        -- Audio band
        local cfg = spec.resourceLines
        if not cfg then
            set("band", col(GREY, "not used"))
        else
            local T = API.PowerLineThreshold and API.PowerLineThreshold(cfg.power)
            local rl = P.rl
            if T == nil then set("band", col(AMBER, "unreadable"))
            elseif T == 0 then set("band", col(AMBER, "audio alert off"))
            elseif not (rl and rl.b ~= nil and rl.L) then
                set("band", col(RED, "unknown") .. col(GREY, ("  every %d%%%s"):format(T,
                    (rl and (rl.missed or 0) > 0) and ("  missed " .. rl.missed) or "")))
            else
                local lo, hi = E.BandRange(rl.L, rl.b, rl.M)
                local extra = ("  +%d -%d"):format(rl.ups or 0, rl.downsSeen or 0)
                if rl.lastT then extra = extra .. ("  last %s %ds ago"):format(rl.lastDir or "?", math.floor(now - rl.lastT)) end
                if (rl.conflicts or 0) > 0 then extra = extra .. "  conflicts " .. rl.conflicts end
                if rl.seededRest then extra = extra .. "  (rest start)" end
                if rl.inferred then extra = extra .. "  (inferred)" end
                set("band", col(BLUE, lo .. "-" .. hi) .. col(GREY, extra))
            end
        end

        -- Spender afford flag (the anchor): clean in combat.
        local a = spec.resourceAnchors and spec.resourceAnchors[1]
        if a then
            local cost = type(a.cost) == "function" and a.cost() or a.cost
            local ip = API.InsufficientPower(a.spell)
            local name = API.SpellName(a.spell) or "spender"
            set("flag", (ip == true and col(RED, "can't afford") or ip == false and col(GREEN, "affordable") or col(AMBER, "secret"))
                .. col(GREY, ("  %s, %s"):format(name, tostring(cost))))
        else
            set("flag", col(GREY, "not used"))
        end

        if spec.energizeTick then
            set("ticks", ("%s %s"):format(col(BLUE, P.etTicks or 0), col(GREY, ("%d own cast, %d lone = +%d"):format(
                P.etOwned or 0, P.etLone or 0, (P.etLone or 0) * (spec.energizeTick.gain or 0)))))
        else
            set("ticks", col(GREY, "not used"))
        end

        -- End-of-combat score: the first clean read after the pull vs what we believed.
        local c = P.lastPullCheck
        if not c then
            set("check", col(GREY, "after your next pull"))
        else
            local function err(e)
                if e == nil then return col(GREY, "?") end
                local a = math.abs(e)
                return col(a <= 5 and GREEN or a <= 15 and AMBER or RED, ("%+d"):format(e))
            end
            local bandTxt = c.lo and col(c.bandOk and GREEN or RED, ("band %s"):format(c.bandOk and "ok" or "WRONG")) or col(GREY, "no band")
            set("check", ("%s %s  %s  %s %s  %s %s"):format(col(GREY, "real"), col(BLUE, c.real), bandTxt,
                col(GREY, "eng"), err(c.estErr), col(GREY, "c+t"), err(c.twinErr)))
        end
    end

    -- Runes
    if not (spec and spec.runeModel) then
        set("rUse", col(GREY, "no runes for this spec"))
        set("rCd", ""); set("rPw", ""); set("rRe", "")
    else
        local n, src
        if E and E.RuneCount then n, src = E:RuneCount() end
        set("rUse", n == nil and col(RED, "unknown")
            or (col(src == "probes" and AMBER or GREEN, (src == "probes" and n >= 2) and (n .. "+") or n) .. col(GREY, "  " .. tostring(src))))
        local power, cds
        if API.RuneReads then power, cds = API.RuneReads() end
        local lied = P.runeLied or {}
        local function one(v, key)
            if v == nil then return col(RED, "secret") end
            return col(lied[key] and RED or GREEN, v) .. (lied[key] and col(RED, "  lying, unused") or "")
        end
        set("rCd", one(cds, "cooldowns"))
        set("rPw", one(power, "power"))
        local list = API.RuneRecharge and API.RuneRecharge()
        if list == nil then set("rRe", col(RED, "secret") .. col(GREY, "  (estimated per GCD)"))
        elseif #list == 0 then set("rRe", col(GREEN, "all ready"))
        else
            local parts = {}
            for _, s in ipairs(list) do parts[#parts + 1] = ("%.1f"):format(s) end
            set("rRe", col(GREEN, table.concat(parts, "  ") .. "s"))
        end
    end

    -- Log, newest first
    local log = P.resLog or {}
    for i = 1, #logLines do
        local e = log[#log - i + 1]
        if e then
            logLines[i]:SetText(("%s  %s%s"):format(col(GREY, ("%5.1fs"):format(now - e.t)), e.s,
                (e.n and e.n > 1) and col(GREY, "  x" .. e.n) or ""))
        else
            logLines[i]:SetText(i == 1 and col(GREY, "nothing yet -- cast something") or "")
        end
    end
end

function RD:Toggle()
    self:Build()
    if win:IsShown() then win:Hide() else win:Show(); self:Update() end
end
