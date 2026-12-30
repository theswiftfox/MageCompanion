local _, ns = ...
if not ns.isMage then return end

-- On Forever the absorb total is a secret value, in and out of combat: it can
-- be handed to StatusBar:SetValue and FontString:SetText, but not compared or
-- used in maths. So the bar's maximum comes from the spell's tooltip (read out
-- of combat), the timer from our own cast, and the fill from the client.

local WIDTH, HEIGHT = 220, 16
local MEDIA = "Interface\\AddOns\\MageCompanion\\media\\"
local MANA_HEIGHT = 6

-- Spell IDs per rank. `absorb = false` means the shield isn't part of
-- UnitGetTotalAbsorbs (Mana Shield spends mana), so it only gets a timer.
local SHIELDS = {
    {
        key = "barrier", name = "Ice Barrier", duration = 60, absorb = true,
        ids = { 11426, 13031, 13032, 13033 },
        top = { 0.70, 0.92, 1.00 }, bot = { 0.15, 0.45, 0.80 }, rim = { 0.55, 0.80, 1.00 },
    },
    {
        key = "frostward", name = "Frost Ward", duration = 30, absorb = true,
        ids = { 6143, 8461, 8462, 10177, 28609 },
        top = { 0.55, 0.85, 1.00 }, bot = { 0.10, 0.35, 0.70 }, rim = { 0.45, 0.70, 1.00 },
    },
    {
        key = "fireward", name = "Fire Ward", duration = 30, absorb = true,
        ids = { 543, 8457, 8458, 10223, 10225 },
        top = { 1.00, 0.70, 0.25 }, bot = { 0.70, 0.20, 0.05 }, rim = { 1.00, 0.55, 0.20 },
    },
    {
        key = "manashield", name = "Mana Shield", duration = 60, absorb = false,
        ids = { 1463, 8494, 8495, 10191, 10192, 10193 },
        top = { 0.62, 0.36, 1.00 }, bot = { 0.25, 0.10, 0.60 }, rim = { 0.55, 0.40, 0.95 },
    },
}

local BY_ID, BY_NAME = {}, {}
for _, s in ipairs(SHIELDS) do
    for _, id in ipairs(s.ids) do BY_ID[id] = s end
    BY_NAME[s.name] = s
end

local function IsSecret(v)
    return issecretvalue and issecretvalue(v) or false
end

local function SpellName(id)
    return C_Spell.GetSpellName(id)
end

local function SpellIcon(id)
    return C_Spell.GetSpellTexture(id)
end

-- Rank IDs may differ on this client; fall back to the (localized) name.
local function ShieldFor(spellID)
    if IsSecret(spellID) then return end
    local s = BY_ID[spellID]
    if s then return s end
    local name = SpellName(spellID)
    if name and not IsSecret(name) then
        for _, sh in ipairs(SHIELDS) do
            if SpellName(sh.ids[1]) == name then return sh end
        end
        return BY_NAME[name]
    end
end

-------------------------------------------------------------------------------
--  Maximum absorb, from the spell description ("Absorbs 818 damage ...")
-------------------------------------------------------------------------------
local function ReadMax(spellID)
    if not (C_Spell and C_Spell.GetSpellDescription) then return end
    local ok, desc = pcall(C_Spell.GetSpellDescription, spellID)
    if not ok or type(desc) ~= "string" or IsSecret(desc) then return end
    local n = desc:match("[Aa]bsorb%a*%D-(%d[%d,%.]*)")
    n = n and tonumber((n:gsub("[,%.]", "")))
    if n and n > 0 then return n end
end

local function LearnMax(spellID)
    MageCompanionDB.shieldMax = MageCompanionDB.shieldMax or {}
    local n = ReadMax(spellID)
    if n then MageCompanionDB.shieldMax[spellID] = n end
    return MageCompanionDB.shieldMax[spellID]
end

local function LearnAllMax()
    if InCombatLockdown() then return end
    for id, s in pairs(BY_ID) do
        if s.absorb and C_SpellBook.IsSpellKnown(id) then LearnMax(id) end
    end
end

-------------------------------------------------------------------------------
--  Frames
-------------------------------------------------------------------------------
local bar = CreateFrame("StatusBar", "MageCompanionShieldBar", UIParent, "BackdropTemplate")
bar:SetSize(WIDTH, HEIGHT)
bar:SetPoint("TOP", UIParent, "TOP", 0, -160)
bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
bar:SetMinMaxValues(0, 1)
bar:SetValue(0)
bar:SetClampedToScreen(true)
bar:SetMovable(true)
bar:EnableMouse(true)
bar:RegisterForDrag("LeftButton")
bar:Hide()

local fill = bar:GetStatusBarTexture()

local bg = bar:CreateTexture(nil, "BACKGROUND")
bg:SetAllPoints()
bg:SetColorTexture(0.02, 0.05, 0.10, 0.85)

bar:SetBackdrop({
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    edgeSize = 10,
    insets = { left = 2, right = 2, top = 2, bottom = 2 },
})

ns.AddGlow(bar, nil, nil, { 0.45, 0.75, 1.0 })

-- The spark rides the fill texture's edge, so it follows a secret value too.
local spark = bar:CreateTexture(nil, "OVERLAY")
spark:SetTexture("Interface\\CastingBar\\UI-CastingBar-Spark")
spark:SetBlendMode("ADD")
spark:SetVertexColor(0.85, 0.95, 1.0, 0.9)
spark:SetSize(16, HEIGHT * 2.2)
spark:SetPoint("CENTER", fill, "RIGHT", 0, 0)

local iconSlot = ns.NewIconSlot(bar, HEIGHT + 8)
iconSlot:SetPoint("RIGHT", bar, "LEFT", -3, 0)

local label = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
label:SetPoint("LEFT", 6, 0)
label:SetShadowOffset(1, -1)

local amount = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
amount:SetPoint("CENTER", 10, 0)
amount:SetShadowOffset(1, -1)

local timer = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
timer:SetPoint("RIGHT", -6, 0)
timer:SetShadowOffset(1, -1)

-- Thin violet strip under the bar for Mana Shield's time left.
local mana = CreateFrame("StatusBar", nil, bar, "BackdropTemplate")
mana:SetHeight(MANA_HEIGHT)
mana:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", 0, -3)
mana:SetPoint("TOPRIGHT", bar, "BOTTOMRIGHT", 0, -3)
mana:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
mana:SetMinMaxValues(0, 1)
mana:Hide()
local manaBg = mana:CreateTexture(nil, "BACKGROUND")
manaBg:SetAllPoints()
manaBg:SetColorTexture(0.04, 0.02, 0.10, 0.85)

local function Paint(tex, s)
    if tex.SetGradient and CreateColor then
        tex:SetGradient("VERTICAL",
            CreateColor(s.bot[1], s.bot[2], s.bot[3], 1),
            CreateColor(s.top[1], s.top[2], s.top[3], 1))
    else
        tex:SetVertexColor(s.top[1], s.top[2], s.top[3])
    end
end
Paint(mana:GetStatusBarTexture(), BY_NAME["Mana Shield"])

-------------------------------------------------------------------------------
--  State
-------------------------------------------------------------------------------
-- Absorb shields up, by key: { shield, spellID, started, expires, duration }.
-- `active` is the newest one, which styles the bar.
local absorbs = {}
local active, manaActive

local function Style(s, spellID)
    Paint(fill, s)
    bar:SetBackdropBorderColor(s.rim[1], s.rim[2], s.rim[3], 1)
    iconSlot:SetBackdropBorderColor(s.rim[1], s.rim[2], s.rim[3], 1)
    iconSlot.icon:SetTexture(SpellIcon(spellID) or "Interface\\Icons\\Spell_Ice_Lament")
    label:SetText(s.name)
end

-- Sum of the known maxima of all absorb shields up; the client's total
-- covers all of them.
local function TotalMax()
    local total, known = 0, MageCompanionDB.shieldMax or {}
    for _, e in pairs(absorbs) do total = total + (known[e.spellID] or 1000) end
    return total > 0 and total or 1
end

local UpdateEffect, LayoutEffect

local function UpdateAbsorb()
    if not active then return end
    local ok, v = pcall(UnitGetTotalAbsorbs, "player")
    if not ok or v == nil then return end
    bar:SetValue(v)
    pcall(amount.SetText, amount, v)
    UpdateEffect(v)
end

local function UseEffects()
    return MageCompanionDB.shieldStyle == "effects"
end

local function Layout()
    local enabled = MageCompanionDB and MageCompanionDB.shieldBar
    local unlocked = enabled and not MageCompanionDB.shieldBarLocked and ns.shieldPreview
    LayoutEffect(enabled and UseEffects(), unlocked)
    if not enabled or UseEffects() or (not active and not manaActive and not unlocked) then
        bar:Hide()
        return
    end
    if active then
        bar:SetAlpha(1)
    elseif manaActive then
        -- Only Mana Shield: keep the frame for its strip, dim the empty bar.
        Style(manaActive.shield, manaActive.spellID)
        bar:SetMinMaxValues(0, 1)
        bar:SetValue(0)
        amount:SetText("")
        bar:SetAlpha(1)
    end
    mana:SetShown(manaActive ~= nil)
    bar:Show()
end

local function Start(s, spellID)
    local now = GetTime()
    local entry = { shield = s, spellID = spellID, started = now, expires = now + s.duration, duration = s.duration }
    if s.absorb then
        if not InCombatLockdown() then LearnMax(spellID) end
        absorbs[s.key] = entry
        active = entry
        Style(s, spellID)
        -- Without a known maximum, scale on a generous guess so it still
        -- drains; the number shown is exact either way.
        bar:SetMinMaxValues(0, TotalMax())
    else
        manaActive = entry
    end
    Layout()
    UpdateAbsorb()
end

local function Stop(entry)
    if entry.shield.absorb then
        absorbs[entry.shield.key] = nil
        active = nil
        for _, e in pairs(absorbs) do
            if not active or e.started > active.started then active = e end
        end
        if active then
            Style(active.shield, active.spellID)
            bar:SetMinMaxValues(0, TotalMax())
        end
    else
        manaActive = nil
    end
    if manaActive and not active then Style(manaActive.shield, manaActive.spellID) end
    Layout()
    UpdateAbsorb()
end

-- Out of combat the aura can be read; use it to end a shield that broke
-- early and to correct the duration. In combat nothing is concluded from it.
local function ReadAura(entry)
    if not (C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID) then return end
    if C_Secrets and C_Secrets.ShouldAurasBeSecret and C_Secrets.ShouldAurasBeSecret() then return end
    local ok, aura = pcall(C_UnitAuras.GetPlayerAuraBySpellID, entry.spellID)
    if not ok then return end
    if aura == nil then
        if GetTime() - entry.started < 1 then return end
        return "gone"
    end
    local exp, dur = aura.expirationTime, aura.duration
    if not IsSecret(exp) and type(exp) == "number" and exp > 0 then
        entry.expires = exp
        if not IsSecret(dur) and type(dur) == "number" and dur > 0 then entry.duration = dur end
    end
    return "up"
end

local function CheckAuras()
    for _, e in pairs(absorbs) do
        if ReadAura(e) == "gone" then Stop(e) end
    end
    if manaActive and ReadAura(manaActive) == "gone" then Stop(manaActive) end
end

-- Seconds left on the shield that runs out first, and whether any is up.
local function TimeLeft(now)
    for _, e in pairs(absorbs) do
        if e.expires - now <= 0 then Stop(e) return end
    end
    if manaActive and manaActive.expires - now <= 0 then Stop(manaActive) return end
    local left
    for _, e in pairs(absorbs) do
        local l = e.expires - now
        if not left or l < left then left = l end
    end
    if manaActive and not left then left = manaActive.expires - now end
    return left
end

-- Text and strip only change visibly a few times a second.
local barAcc = 0
bar:SetScript("OnUpdate", function(_, elapsed)
    barAcc = barAcc + elapsed
    if barAcc < 0.1 then return end
    barAcc = 0
    local now = GetTime()
    local left = TimeLeft(now)
    timer:SetText(left and string.format("%ds", math.ceil(left)) or "")
    if manaActive then
        mana:SetValue((manaActive.expires - now) / manaActive.duration)
    end
end)

-------------------------------------------------------------------------------
--  Effects: a shape that drains instead of the bar, and a screen tint
-------------------------------------------------------------------------------
-- frost: Ice Barrier / Frost Ward alone; fire: Fire Ward alone; arcane: more
-- than one shield up (or Mana Shield alone, without the screen tint).
local LOOKS = {
    frost  = { tex = "crystal", w = 96, h = 96, screen = "frost",  glow = { 0.55, 0.85, 1.00 } },
    fire   = { tex = "flame",   w = 96, h = 96, screen = nil,      glow = { 1.00, 0.55, 0.15 } },
    arcane = { tex = "shield",  w = 96, h = 96, screen = "arcane", glow = { 0.70, 0.40, 1.00 } },
}

local fx = CreateFrame("StatusBar", "MageCompanionShieldEffect", UIParent)
fx:SetOrientation("VERTICAL")
fx:SetMinMaxValues(0, 1)
fx:SetValue(0)
fx:SetClampedToScreen(true)
fx:SetMovable(true)
fx:EnableMouse(true)
fx:RegisterForDrag("LeftButton")
fx:SetPoint("TOP", UIParent, "TOP", 0, -160)
fx:Hide()

-- Empty silhouette behind the fill, and a soft pulse around it.
local fxBack = fx:CreateTexture(nil, "BACKGROUND")
fxBack:SetAllPoints()
fxBack:SetVertexColor(0.15, 0.15, 0.22, 0.75)
fxBack:SetDesaturated(true)

local fxGlow = fx:CreateTexture(nil, "BACKGROUND", nil, -1)
fxGlow:SetPoint("TOPLEFT", -10, 10)
fxGlow:SetPoint("BOTTOMRIGHT", 10, -10)
fxGlow:SetBlendMode("ADD")

local fxAmount = fx:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
fxAmount:SetPoint("CENTER")
fxAmount:SetShadowOffset(1, -1)

local fxTimer = fx:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
fxTimer:SetPoint("TOP", fx, "BOTTOM", 0, -2)
fxTimer:SetShadowOffset(1, -1)

-- Full-screen tint; never takes the mouse.
local screen = CreateFrame("Frame", nil, UIParent)
screen:SetAllPoints(UIParent)
screen:SetFrameStrata("BACKGROUND")
screen:EnableMouse(false)
screen:Hide()
local screenTex = screen:CreateTexture(nil, "BACKGROUND")
screenTex:SetAllPoints()
screenTex:SetBlendMode("BLEND")

-- Ice Block: a heavier, darker frozen-over screen while it lasts, on top of
-- the other tints. The aura can't be read in combat, so it runs on a timer.
local SCREEN_KEYS = { frost = "screenFrost", arcane = "screenArcane", iceblock = "screenIceBlock" }

function ns.ScreenEnabled(which)
    return MageCompanionDB[SCREEN_KEYS[which]] ~= false
end

-- 0..1 multiplier on all full-screen tints.
function ns.ScreenStrength()
    local v = MageCompanionDB.shieldScreenStrength
    return type(v) == "number" and math.max(0, math.min(1, v)) or 0.6
end

local ICE_BLOCK = { name = "Ice Block", duration = 10, ids = { 11958, 27619, 45438 } }
local ICE_BY_ID = {}
for _, id in ipairs(ICE_BLOCK.ids) do ICE_BY_ID[id] = true end

local function IsIceBlock(spellID)
    if IsSecret(spellID) then return false end
    if ICE_BY_ID[spellID] then return true end
    local name = SpellName(spellID)
    return name ~= nil and not IsSecret(name) and name == SpellName(ICE_BLOCK.ids[1])
end

local iceBlock

local ice = CreateFrame("Frame", nil, UIParent)
ice:SetAllPoints(UIParent)
ice:SetFrameStrata("BACKGROUND")
ice:SetFrameLevel(screen:GetFrameLevel() + 1)
ice:EnableMouse(false)
ice:Hide()
local iceTex = ice:CreateTexture(nil, "BACKGROUND")
iceTex:SetAllPoints()
iceTex:SetTexture(MEDIA .. "iceblock")

local function IceBlockAllowed()
    return MageCompanionDB.shieldBar and MageCompanionDB.shieldStyle == "effects"
        and ns.ScreenEnabled("iceblock")
end

local function StopIceBlock()
    iceBlock = nil
    ice:Hide()
end

local function StartIceBlock(spellID)
    if not IceBlockAllowed() then return end
    local now = GetTime()
    iceBlock = { spellID = spellID, started = now, expires = now + ICE_BLOCK.duration, duration = ICE_BLOCK.duration }
    ice:SetAlpha(0)
    ice:Show()
end

local function CheckIceBlock()
    if iceBlock and (not IceBlockAllowed() or ReadAura(iceBlock) == "gone") then StopIceBlock() end
end

local iceAcc = 0
ice:SetScript("OnUpdate", function(_, elapsed)
    if not iceBlock then ice:Hide() return end
    iceAcc = iceAcc + elapsed
    if iceAcc < 0.03 then return end
    iceAcc = 0
    local now = GetTime()
    local left = iceBlock.expires - now
    if left <= 0 then StopIceBlock() return end
    -- Freeze over fast, breathe while held, thaw over the last second.
    local a = math.min(1, (now - iceBlock.started) / 0.25, left)
    ice:SetAlpha(a * (0.9 + 0.1 * math.sin(now * 2)) * ns.ScreenStrength())
end)

local look, lookName

local function PickLook()
    local n, only = 0, nil
    for key in pairs(absorbs) do n, only = n + 1, key end
    if manaActive then n = n + 1 end
    if n == 0 then return nil end
    if n > 1 then return "arcane", true end
    if only == "fireward" then return "fire", true end
    if only then return "frost", true end
    return "arcane", false
end

local function ApplyLook(name, withScreen)
    if name ~= lookName then
        lookName, look = name, LOOKS[name]
        local tex = MEDIA .. look.tex
        fx:SetStatusBarTexture(tex)
        fxBack:SetTexture(tex)
        fxGlow:SetTexture(tex)
        fxGlow:SetVertexColor(look.glow[1], look.glow[2], look.glow[3], 0.5)
        fx:SetSize(look.w, look.h)
    end
    if withScreen and look.screen and ns.ScreenEnabled(look.screen) then
        screenTex:SetTexture(MEDIA .. look.screen)
        screen:Show()
    else
        screen:Hide()
    end
end

function UpdateEffect(v)
    if not fx:IsShown() then return end
    fx:SetMinMaxValues(0, TotalMax())
    fx:SetValue(v)
    pcall(fxAmount.SetText, fxAmount, v)
end

function LayoutEffect(on, unlocked)
    CheckIceBlock()
    local name, withScreen = PickLook()
    if not on or (not name and not unlocked) then
        fx:Hide()
        screen:Hide()
        return
    end
    if name then
        ApplyLook(name, withScreen)
        if not active then
            -- Mana Shield alone: the timer drains the shield.
            fx:SetMinMaxValues(0, 1)
            fxAmount:SetText("")
        end
    else
        ApplyLook("frost", false)
        fx:SetMinMaxValues(0, 1)
        fx:SetValue(0.6)
        fxAmount:SetText("")
        fxTimer:SetText("")
    end
    fx:Show()
end

local fxAcc = 0
fx:SetScript("OnUpdate", function(_, elapsed)
    fxAcc = fxAcc + elapsed
    if fxAcc < 0.05 then return end
    fxAcc = 0
    local now = GetTime()
    fxGlow:SetAlpha(0.35 + 0.25 * math.sin(now * 3))
    if screen:IsShown() then screen:SetAlpha((0.55 + 0.1 * math.sin(now * 1.5)) * ns.ScreenStrength()) end
    if not (active or manaActive) then return end
    local left = TimeLeft(now)
    fxTimer:SetText(left and string.format("%ds", math.ceil(left)) or "")
    if manaActive and not active then
        fx:SetValue((manaActive.expires - now) / manaActive.duration)
    end
end)

-------------------------------------------------------------------------------
--  Moving
-------------------------------------------------------------------------------
-- The bar and the effect share one saved position.
local function RestorePosition()
    local p = MageCompanionDB.shieldBarPos
    for _, f in ipairs({ bar, fx }) do
        f:ClearAllPoints()
        if p then
            f:SetPoint(p[1], UIParent, p[2], p[3], p[4])
        else
            f:SetPoint("TOP", UIParent, "TOP", 0, -160)
        end
    end
end

local function SavePosition(f)
    local point, _, relPoint, x, y = f:GetPoint(1)
    MageCompanionDB.shieldBarPos = { point, relPoint, x, y }
    RestorePosition()
end

local function OnDragStart(self)
    if not MageCompanionDB.shieldBarLocked and not InCombatLockdown() then self:StartMoving() end
end
local function OnDragStop(self)
    self:StopMovingOrSizing()
    SavePosition(self)
end

local function OnEnter(self)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    GameTooltip:AddLine("Shields", 0.55, 0.80, 1.0)
    for _, e in pairs(absorbs) do
        local max = MageCompanionDB.shieldMax and MageCompanionDB.shieldMax[e.spellID]
        GameTooltip:AddDoubleLine(e.shield.name, max and ("max " .. max) or "max unknown", 1, 1, 1, 0.7, 0.7, 0.7)
    end
    if manaActive then
        GameTooltip:AddDoubleLine("Mana Shield", "timer only", 1, 1, 1, 0.7, 0.7, 0.7)
    end
    if not MageCompanionDB.shieldBarLocked then
        GameTooltip:AddLine("Drag to move.", 0.6, 0.6, 0.6)
    end
    GameTooltip:Show()
end

for _, f in ipairs({ bar, fx }) do
    f:SetScript("OnDragStart", OnDragStart)
    f:SetScript("OnDragStop", OnDragStop)
    f:SetScript("OnEnter", OnEnter)
    f:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

-------------------------------------------------------------------------------
--  Public
-------------------------------------------------------------------------------
function ns.SetShieldBarEnabled(on)
    MageCompanionDB.shieldBar = on and true or false
    Layout()
end

function ns.SetShieldBarLocked(on)
    MageCompanionDB.shieldBarLocked = on and true or false
    Layout()
end

-- "bar" or "effects".
function ns.SetShieldStyle(style)
    MageCompanionDB.shieldStyle = style == "effects" and "effects" or "bar"
    Layout()
    UpdateAbsorb()
end

-- which: "frost", "arcane" or "iceblock".
function ns.SetShieldScreen(which, on)
    MageCompanionDB[SCREEN_KEYS[which]] = on and true or false
    Layout()
end

function ns.ResetShieldBar()
    MageCompanionDB.shieldBarPos = nil
    RestorePosition()
end

-- Shows the bar empty while unlocked, so it can be placed without a shield.
function ns.PreviewShieldBar(on)
    ns.shieldPreview = on and true or false
    if on and not active and not manaActive then
        local s = BY_NAME["Ice Barrier"]
        Style(s, s.ids[1])
        bar:SetMinMaxValues(0, 1)
        bar:SetValue(0.6)
        amount:SetText("")
        timer:SetText("")
        mana:Hide()
    end
    Layout()
end

-------------------------------------------------------------------------------
--  Events
-------------------------------------------------------------------------------
-- Reads ~20 spell descriptions; SPELLS_CHANGED comes in bursts.
local QueueLearnAllMax = ns.Debounce(1, LearnAllMax)

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:RegisterEvent("SPELLS_CHANGED")
ev:RegisterEvent("PLAYER_REGEN_ENABLED")
ev:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
ev:RegisterUnitEvent("UNIT_AURA", "player")
pcall(ev.RegisterUnitEvent, ev, "UNIT_ABSORB_AMOUNT_CHANGED", "player")
ev:SetScript("OnEvent", function(_, event, _, _, spellID)
    if event == "PLAYER_LOGIN" then
        RestorePosition()
        LearnAllMax()
        Layout()
    elseif event == "SPELLS_CHANGED" then
        QueueLearnAllMax()
    elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
        if not MageCompanionDB.shieldBar then return end
        if IsIceBlock(spellID) then StartIceBlock(spellID) return end
        local s = ShieldFor(spellID)
        if s then
            Start(s, spellID)
            -- The aura lands just after the cast event.
            if C_Timer then C_Timer.After(0.3, function() CheckAuras() UpdateAbsorb() end) end
        end
    elseif event == "UNIT_ABSORB_AMOUNT_CHANGED" then
        UpdateAbsorb()
    elseif event == "UNIT_AURA" then
        UpdateAbsorb()
        CheckAuras()
        CheckIceBlock()
    elseif event == "PLAYER_REGEN_ENABLED" then
        CheckAuras()
        CheckIceBlock()
        LearnAllMax()
    end
end)
