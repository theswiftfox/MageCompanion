local _, ns = ...
if not ns.isMage then return end

-- On Forever the absorb total is a secret value, in and out of combat: it can
-- be handed to StatusBar:SetValue and FontString:SetText, but not compared or
-- used in maths. So the bar's maximum comes from the spell's tooltip (read out
-- of combat), the timer from our own cast, and the fill from the client.

local WIDTH, HEIGHT = 220, 16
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
    if C_Spell and C_Spell.GetSpellName then return C_Spell.GetSpellName(id) end
    if GetSpellInfo then return (GetSpellInfo(id)) end
end

local function SpellIcon(id)
    return (C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(id))
        or (GetSpellTexture and GetSpellTexture(id))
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
        if s.absorb and IsPlayerSpell and IsPlayerSpell(id) then LearnMax(id) end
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
-- active = { shield, spellID, expires, duration }
local active, manaActive

local function Style(s, spellID)
    Paint(fill, s)
    bar:SetBackdropBorderColor(s.rim[1], s.rim[2], s.rim[3], 1)
    iconSlot:SetBackdropBorderColor(s.rim[1], s.rim[2], s.rim[3], 1)
    iconSlot.icon:SetTexture(SpellIcon(spellID) or "Interface\\Icons\\Spell_Ice_Lament")
    label:SetText(s.name)
end

local function UpdateAbsorb()
    if not active then return end
    local ok, v = pcall(UnitGetTotalAbsorbs, "player")
    if not ok or v == nil then return end
    bar:SetValue(v)
    pcall(amount.SetText, amount, v)
end

local function Layout()
    local enabled = MageCompanionDB and MageCompanionDB.shieldBar
    local unlocked = enabled and not MageCompanionDB.shieldBarLocked and ns.shieldPreview
    if not enabled or (not active and not manaActive and not unlocked) then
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
        active = entry
        Style(s, spellID)
        local max = (not InCombatLockdown() and LearnMax(spellID))
            or (MageCompanionDB.shieldMax and MageCompanionDB.shieldMax[spellID])
        -- Without a known maximum, scale the bar on a generous guess so it
        -- still drains; the number shown is exact either way.
        bar:SetMinMaxValues(0, max or 1000)
        UpdateAbsorb()
    else
        manaActive = entry
    end
    Layout()
end

local function Stop(which)
    if which == "absorb" then active = nil else manaActive = nil end
    if manaActive and not active then Style(manaActive.shield, manaActive.spellID) end
    Layout()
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
    if active and ReadAura(active) == "gone" then Stop("absorb") end
    if manaActive and ReadAura(manaActive) == "gone" then Stop("mana") end
end

bar:SetScript("OnUpdate", function()
    local now = GetTime()
    if active then
        local left = active.expires - now
        if left <= 0 then Stop("absorb") return end
        timer:SetFormattedText("%ds", math.ceil(left))
    else
        timer:SetText("")
    end
    if manaActive then
        local left = manaActive.expires - now
        if left <= 0 then Stop("mana") return end
        mana:SetValue(left / manaActive.duration)
        if not active then timer:SetFormattedText("%ds", math.ceil(left)) end
    end
end)

-------------------------------------------------------------------------------
--  Moving
-------------------------------------------------------------------------------
local function SavePosition()
    local point, _, relPoint, x, y = bar:GetPoint(1)
    MageCompanionDB.shieldBarPos = { point, relPoint, x, y }
end

local function RestorePosition()
    local p = MageCompanionDB.shieldBarPos
    bar:ClearAllPoints()
    if p then
        bar:SetPoint(p[1], UIParent, p[2], p[3], p[4])
    else
        bar:SetPoint("TOP", UIParent, "TOP", 0, -160)
    end
end

bar:SetScript("OnDragStart", function(self)
    if not MageCompanionDB.shieldBarLocked and not InCombatLockdown() then self:StartMoving() end
end)
bar:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    SavePosition()
end)

bar:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    GameTooltip:AddLine("Shields", 0.55, 0.80, 1.0)
    if active then
        local max = MageCompanionDB.shieldMax and MageCompanionDB.shieldMax[active.spellID]
        GameTooltip:AddDoubleLine(active.shield.name, max and ("max " .. max) or "max unknown", 1, 1, 1, 0.7, 0.7, 0.7)
    end
    if manaActive then
        GameTooltip:AddDoubleLine("Mana Shield", "timer only", 1, 1, 1, 0.7, 0.7, 0.7)
    end
    if not MageCompanionDB.shieldBarLocked then
        GameTooltip:AddLine("Drag to move.", 0.6, 0.6, 0.6)
    end
    GameTooltip:Show()
end)
bar:SetScript("OnLeave", function() GameTooltip:Hide() end)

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
        LearnAllMax()
    elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
        if not MageCompanionDB.shieldBar then return end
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
    elseif event == "PLAYER_REGEN_ENABLED" then
        CheckAuras()
        LearnAllMax()
    end
end)
