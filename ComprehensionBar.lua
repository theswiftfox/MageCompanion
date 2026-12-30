local _, ns = ...
if not ns.isMage then return end

local SKILL_NAME = "Comprehension"
local COMPREHEND_SPELL = 1296017
local WIDTH, HEIGHT = 220, 16

-- Arcane palette
local FILL_TOP = { 0.62, 0.36, 1.00 }
local FILL_BOT = { 0.25, 0.10, 0.60 }
local RIM      = { 0.55, 0.40, 0.95 }

-------------------------------------------------------------------------------
--  Skill lookup
-------------------------------------------------------------------------------
local function Matches(name)
    return type(name) == "string" and name:lower():find(SKILL_NAME:lower(), 1, true)
end

-- Classic-style skill list.
local function FromSkillLines()
    if not (C_SkillInfo and C_SkillInfo.GetNumSkillLines) then return end
    for i = 1, C_SkillInfo.GetNumSkillLines() do
        local s = C_SkillInfo.GetSkillLineInfo(i)
        if s and not s.isHeader and Matches(s.name) then
            return s.rank or 0, s.maxRank or 300, (s.tempPoints or 0) + (s.modifier or 0)
        end
    end
end

-- Retail-style profession slots.
local function FromProfessions()
    if not (GetProfessions and GetProfessionInfo) then return end
    local slots = { GetProfessions() }
    for i = 1, 10 do
        local idx = slots[i]
        if idx then
            local name, _, rank, maxRank, _, _, _, modifier = GetProfessionInfo(idx)
            if Matches(name) then
                return rank or 0, maxRank or 300, modifier or 0
            end
        end
    end
end

local SKILL_LINE_ID = 3012

-- Child profession info, keyed by skill line.
local function FromTradeSkillAPI()
    local id = SKILL_LINE_ID
    if not (C_TradeSkillUI and C_TradeSkillUI.GetProfessionInfoBySkillLineID) then return end
    local info = C_TradeSkillUI.GetProfessionInfoBySkillLineID(id)
    if info and info.maxSkillLevel and info.maxSkillLevel > 0 then
        return info.skillLevel or 0, info.maxSkillLevel, info.skillModifier or 0
    end
end

-- The cap is 5 x character level (300 at 60); it rises on level-up without
-- any skill event, so the cached maximum can be stale.
local function LevelCap()
    local lvl = UnitLevel and UnitLevel("player")
    if type(lvl) == "number" and lvl > 0 then return math.min(lvl * 5, 300) end
end

-- Last real reading, kept per character so the bar survives the API
-- reporting 0/0 until the profession's data has been loaded.
local function Cached()
    local c = MageCompanionDB and MageCompanionDB.compCache
    if c and c.max and c.max > 0 then
        local m = math.max(LevelCap() or c.max, c.rank or 0)
        return c.rank, m, 0
    end
end

local function Store(r, m)
    MageCompanionDB.compCache = { rank = r, max = m }
end

local function GetComprehension()
    local r, m, b = FromSkillLines()
    if r then Store(r, m) return r, m, b, "skilllines" end
    r, m, b = FromProfessions()
    if r then Store(r, m) return r, m, b, "professions" end
    r, m, b = FromTradeSkillAPI()
    if r then Store(r, m) return r, m, b, "tradeskill" end
    r, m, b = Cached()
    if r then return r, m, b, "cache" end
end

-- "Your skill in Comprehension has increased to 63."
local SKILL_UP_PATTERN
if ERR_SKILL_UP_SI then
    SKILL_UP_PATTERN = ERR_SKILL_UP_SI:gsub("%%%d?%$?s", "(.+)"):gsub("%%%d?%$?d", "(%%d+)")
    SKILL_UP_PATTERN = "^" .. SKILL_UP_PATTERN:gsub("%.$", "%%.") .. "$"
end

local function FromSkillUpMessage(msg)
    if not (SKILL_UP_PATTERN and type(msg) == "string") then return end
    if issecretvalue and issecretvalue(msg) then return end
    local name, value = msg:match(SKILL_UP_PATTERN)
    if Matches(name) then return tonumber(value) end
end

function ns.DebugComprehension()
    local P = ns.PREFIX
    print(P .. "debug")
    print("  C_SkillInfo: " .. tostring(C_SkillInfo ~= nil)
        .. ", GetProfessions: " .. tostring(GetProfessions ~= nil)
        .. ", C_TradeSkillUI: " .. tostring(C_TradeSkillUI ~= nil))
    if C_SkillInfo and C_SkillInfo.GetNumSkillLines then
        for i = 1, C_SkillInfo.GetNumSkillLines() do
            local s = C_SkillInfo.GetSkillLineInfo(i) or {}
            print(("  skill %d: %s%s %s/%s"):format(i, tostring(s.name),
                s.isHeader and " [header]" or "", tostring(s.rank), tostring(s.maxRank)))
        end
    end
    if GetProfessions and GetProfessionInfo then
        local slots = { GetProfessions() }
        for i = 1, 10 do
            if slots[i] then
                local name, _, rank, maxRank, _, _, skillLine = GetProfessionInfo(slots[i])
                print(("  prof slot %d: %s %s/%s (skill line %s)"):format(i, tostring(name),
                    tostring(rank), tostring(maxRank), tostring(skillLine)))
            end
        end
    end
    if C_TradeSkillUI and C_TradeSkillUI.GetProfessionInfoBySkillLineID then
        local info = C_TradeSkillUI.GetProfessionInfoBySkillLineID(SKILL_LINE_ID)
        if info then
            print(("  skill line %d: %s %s/%s +%s"):format(SKILL_LINE_ID, tostring(info.professionName),
                tostring(info.skillLevel), tostring(info.maxSkillLevel), tostring(info.skillModifier)))
        else
            print("  skill line " .. SKILL_LINE_ID .. ": no info")
        end
    end
    local c = MageCompanionDB.compCache
    print("  cache: " .. (c and (tostring(c.rank) .. "/" .. tostring(c.max)) or "none"))
    local r, m, b, src = GetComprehension()
    print("  result: " .. (r and (r .. "/" .. m .. " +" .. b .. " via " .. src) or "not found"))
    print("  bar enabled: " .. tostring(MageCompanionDB.compBar) .. ", shown: " .. tostring(MageCompanionCompBar and MageCompanionCompBar:IsShown()))
end

-------------------------------------------------------------------------------
--  Frame
-------------------------------------------------------------------------------
local bar = CreateFrame("StatusBar", "MageCompanionCompBar", UIParent, "BackdropTemplate")
bar:SetSize(WIDTH, HEIGHT)
bar:SetPoint("TOP", UIParent, "TOP", 0, -120)
bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
bar:SetMinMaxValues(0, 300)
bar:SetValue(0)
bar:SetClampedToScreen(true)
bar:SetMovable(true)
bar:EnableMouse(true)
bar:RegisterForDrag("LeftButton")
bar:Hide()

local fill = bar:GetStatusBarTexture()
if fill.SetGradient and CreateColor then
    fill:SetGradient("VERTICAL",
        CreateColor(FILL_BOT[1], FILL_BOT[2], FILL_BOT[3], 1),
        CreateColor(FILL_TOP[1], FILL_TOP[2], FILL_TOP[3], 1))
else
    bar:SetStatusBarColor(FILL_TOP[1], FILL_TOP[2], FILL_TOP[3])
end

local bg = bar:CreateTexture(nil, "BACKGROUND")
bg:SetAllPoints()
bg:SetColorTexture(0.04, 0.02, 0.10, 0.85)

bar:SetBackdrop({
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    edgeSize = 10,
    insets = { left = 2, right = 2, top = 2, bottom = 2 },
})
bar:SetBackdropBorderColor(RIM[1], RIM[2], RIM[3], 1)

-- Soft arcane glow round a frame: four strips fading outwards plus rounded
-- corners (quarters of glow.tga's radial fade), so it follows the frame's size.
local GLOW_SIZE = 6
local GLOW_A = 0.45
local GLOW_C = { 0.55, 0.30, 1.0 }
local GLOW_TEX = "Interface\\AddOns\\MageCompanion\\glow.tga"

function ns.AddGlow(frame, size, alpha, color)
    if not CreateColor then return end
    size, alpha = size or GLOW_SIZE, alpha or GLOW_A
    local c = color or GLOW_C

    local function Strip(p1, p2, w, h, orient, inner, outer)
        local t = frame:CreateTexture(nil, "BACKGROUND", nil, -1)
        t:SetColorTexture(1, 1, 1, 1)
        t:SetPoint(p1[1], frame, p1[2], 0, 0)
        t:SetPoint(p2[1], frame, p2[2], 0, 0)
        if w then t:SetWidth(w) end
        if h then t:SetHeight(h) end
        t:SetGradient(orient, CreateColor(c[1], c[2], c[3], inner), CreateColor(c[1], c[2], c[3], outer))
        t:SetBlendMode("ADD")
    end
    -- above / below (VERTICAL gradient goes bottom -> top)
    Strip({ "BOTTOMLEFT", "TOPLEFT" }, { "BOTTOMRIGHT", "TOPRIGHT" }, nil, size, "VERTICAL", alpha, 0)
    Strip({ "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" }, nil, size, "VERTICAL", 0, alpha)
    -- left / right (HORIZONTAL gradient goes left -> right)
    Strip({ "TOPRIGHT", "TOPLEFT" }, { "BOTTOMRIGHT", "BOTTOMLEFT" }, size, nil, "HORIZONTAL", 0, alpha)
    Strip({ "TOPLEFT", "TOPRIGHT" }, { "BOTTOMLEFT", "BOTTOMRIGHT" }, size, nil, "HORIZONTAL", alpha, 0)

    local corners = {
        { "BOTTOMRIGHT", "TOPLEFT",     0,   0.5, 0,   0.5 },
        { "BOTTOMLEFT",  "TOPRIGHT",    0.5, 1,   0,   0.5 },
        { "TOPRIGHT",    "BOTTOMLEFT",  0,   0.5, 0.5, 1   },
        { "TOPLEFT",     "BOTTOMRIGHT", 0.5, 1,   0.5, 1   },
    }
    for _, k in ipairs(corners) do
        local t = frame:CreateTexture(nil, "BACKGROUND", nil, -1)
        t:SetTexture(GLOW_TEX)
        t:SetTexCoord(k[3], k[4], k[5], k[6])
        t:SetSize(size, size)
        t:SetPoint(k[1], frame, k[2], 0, 0)
        t:SetVertexColor(c[1], c[2], c[3], alpha)
        t:SetBlendMode("ADD")
    end
end

-- Rimmed, dark-backed icon slot in the same style as the bar.
function ns.NewIconSlot(parent, size)
    local f = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    f:SetSize(size, size)
    f:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8x8",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        edgeSize = 10,
        insets = { left = 2, right = 2, top = 2, bottom = 2 },
    })
    f:SetBackdropColor(0.04, 0.02, 0.10, 0.85)
    f:SetBackdropBorderColor(RIM[1], RIM[2], RIM[3], 1)
    local icon = f:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("TOPLEFT", 3, -3)
    icon:SetPoint("BOTTOMRIGHT", -3, 3)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    f.icon = icon
    return f
end

ns.AddGlow(bar)

-- Spark at the fill edge.
local spark = bar:CreateTexture(nil, "OVERLAY")
spark:SetTexture("Interface\\CastingBar\\UI-CastingBar-Spark")
spark:SetBlendMode("ADD")
spark:SetVertexColor(0.85, 0.70, 1.0, 0.9)
spark:SetSize(16, HEIGHT * 2.2)

-- Scroll icon on the left.
local iconFrame = CreateFrame("Frame", nil, bar, "BackdropTemplate")
iconFrame:SetSize(HEIGHT + 8, HEIGHT + 8)
iconFrame:SetPoint("RIGHT", bar, "LEFT", -3, 0)
iconFrame:SetBackdrop({
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    edgeSize = 10,
    insets = { left = 2, right = 2, top = 2, bottom = 2 },
})
iconFrame:SetBackdropBorderColor(RIM[1], RIM[2], RIM[3], 1)
local icon = iconFrame:CreateTexture(nil, "ARTWORK")
icon:SetPoint("TOPLEFT", 3, -3)
icon:SetPoint("BOTTOMRIGHT", -3, 3)
icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
local tex = C_Spell.GetSpellTexture(COMPREHEND_SPELL)
icon:SetTexture(tex or "Interface\\Icons\\INV_Scroll_03")

local text = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
text:SetPoint("CENTER", 0, 0)
text:SetShadowOffset(1, -1)

local function SavePosition()
    local point, _, relPoint, x, y = bar:GetPoint(1)
    MageCompanionDB.compBarPos = { point, relPoint, x, y }
end

local function RestorePosition()
    local p = MageCompanionDB.compBarPos
    bar:ClearAllPoints()
    if p then
        bar:SetPoint(p[1], UIParent, p[2], p[3], p[4])
    else
        bar:SetPoint("TOP", UIParent, "TOP", 0, -120)
    end
end

bar:SetScript("OnDragStart", function(self)
    if not MageCompanionDB.compBarLocked then self:StartMoving() end
end)
bar:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    SavePosition()
end)

local rank, maxRank, bonus = 0, 300, 0

bar:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    GameTooltip:AddLine(SKILL_NAME, FILL_TOP[1], FILL_TOP[2], FILL_TOP[3])
    GameTooltip:AddDoubleLine("Skill", rank .. " / " .. maxRank, 1, 1, 1, 1, 1, 1)
    if bonus ~= 0 then
        GameTooltip:AddDoubleLine("Bonus", (bonus > 0 and "+" or "") .. bonus, 1, 1, 1, 0.4, 1, 0.4)
    end
    if not MageCompanionDB.compBarLocked then
        GameTooltip:AddLine("Drag to move.", 0.6, 0.6, 0.6)
    end
    GameTooltip:Show()
end)
bar:SetScript("OnLeave", function() GameTooltip:Hide() end)

-------------------------------------------------------------------------------
--  Update
-------------------------------------------------------------------------------
local function Refresh()
    if not MageCompanionDB or not MageCompanionDB.compBar then
        bar:Hide()
        return
    end
    local r, m, b = GetComprehension()
    if not r then
        local known = C_SpellBook.IsSpellKnown(COMPREHEND_SPELL)
        if not known then
            bar:Hide()
            return
        end
        -- Skill known but no numbers yet: show an empty bar until the game
        -- sends them (skill-up message or profession window).
        rank, maxRank, bonus = 0, 0, 0
        bar:SetMinMaxValues(0, 1)
        bar:SetValue(0)
        text:SetFormattedText("%s  ? / ?", SKILL_NAME)
        spark:Hide()
        bar:Show()
        return
    end
    rank, maxRank, bonus = r, m, b

    bar:SetMinMaxValues(0, math.max(maxRank, 1))
    bar:SetValue(rank)
    if bonus ~= 0 then
        text:SetFormattedText("%s  %d |cff66ff66(+%d)|r / %d", SKILL_NAME, rank, bonus, maxRank)
    else
        text:SetFormattedText("%s  %d / %d", SKILL_NAME, rank, maxRank)
    end

    local pct = maxRank > 0 and rank / maxRank or 0
    spark:ClearAllPoints()
    spark:SetPoint("CENTER", bar, "LEFT", WIDTH * pct, 0)
    spark:SetShown(pct > 0 and pct < 1)

    bar:Show()
end

function ns.SetCompBarEnabled(on)
    MageCompanionDB.compBar = on and true or false
    Refresh()
end

function ns.SetCompBarLocked(on)
    MageCompanionDB.compBarLocked = on and true or false
end

function ns.ResetCompBar()
    MageCompanionDB.compBarPos = nil
    RestorePosition()
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:RegisterEvent("SKILL_LINES_CHANGED")
ev:RegisterEvent("CHAT_MSG_SKILL")
ev:RegisterEvent("PLAYER_LEVEL_UP")
for _, e in ipairs({ "TRADE_SKILL_SHOW", "TRADE_SKILL_LIST_UPDATE", "TRADE_SKILL_DATA_SOURCE_CHANGED", "LEARNED_SPELL_IN_SKILL_LINE", "SPELLS_CHANGED" }) do
    pcall(ev.RegisterEvent, ev, e)
end
-- Spell and trade skill events come in bursts.
local QueueRefresh = ns.Debounce(0.5, function() Refresh() end)

ev:SetScript("OnEvent", function(_, event, arg1)
    if event == "PLAYER_LOGIN" then
        RestorePosition()
        if C_Timer then C_Timer.After(3, Refresh) end
    elseif event == "PLAYER_LEVEL_UP" then
        if C_Timer then C_Timer.After(1, Refresh) end
    elseif event == "CHAT_MSG_SKILL" then
        local value = FromSkillUpMessage(arg1)
        if value then
            local c = MageCompanionDB.compCache
            Store(value, LevelCap() or (c and c.max and c.max > 0 and c.max) or 300)
        end
    end
    QueueRefresh()
end)
