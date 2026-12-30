local _, ns = ...
if not ns.isMage then return end

local MEDIA = "Interface\\AddOns\\MageCompanion\\media\\"
local MASK, RING, RUNES, WISP = MEDIA .. "mask.tga", MEDIA .. "ring.tga", MEDIA .. "runes.tga", MEDIA .. "wisp.tga"
local LAUNCHER_ICON = "Interface\\Icons\\Spell_Arcane_PortalDarnassus"

local LAUNCHER = 44
local TELE_SIZE, PORTAL_SIZE = 30, 38
local R0, R1 = 30, 128      -- spiral arm start / end radius
local SWIRL = 1.1           -- radians each arm bends by its tip
local TELE_T = 0.5          -- teleport sits halfway out, portal at the tip
local DOTS = 14             -- wisps per arm
local OPEN_TIME = 0.35

local VIOLET = { 0.62, 0.36, 1.0 }
local CYAN = { 0.40, 0.78, 1.0 }

-- One arm per destination, clockwise from the top.
local DESTS = {
    { name = "Stormwind",     teleport = 3561, portal = 10059 },
    { name = "Ironforge",     teleport = 3562, portal = 11416 },
    { name = "Darnassus",     teleport = 3565, portal = 11419 },
    { name = "Orgrimmar",     teleport = 3567, portal = 11417 },
    { name = "Undercity",     teleport = 3563, portal = 11418 },
    { name = "Thunder Bluff", teleport = 3566, portal = 11420 },
}

local function Known(id)
    return C_SpellBook.IsSpellKnown(id)
end

local function Mix(a, b, t)
    return a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t, a[3] + (b[3] - a[3]) * t
end

-- Point on a spiral arm: t = 0 at the launcher's rim, 1 at the tip.
local function ArmPoint(base, t)
    local a = base - SWIRL * t
    local r = R0 + (R1 - R0) * t
    return math.cos(a) * r, math.sin(a) * r
end

-- A round, masked icon with the arcane rim and a soft halo.
local function NewRoundIcon(parent, size, rimColor)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(size, size)

    local mask = f:CreateMaskTexture()
    mask:SetTexture(MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetAllPoints(f)

    local halo = f:CreateTexture(nil, "BACKGROUND", nil, -1)
    halo:SetTexture(WISP)
    halo:SetPoint("CENTER")
    halo:SetSize(size * 1.9, size * 1.9)
    halo:SetBlendMode("ADD")
    halo:SetVertexColor(rimColor[1], rimColor[2], rimColor[3], 0.55)
    f.halo = halo

    local bg = f:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints(f)
    bg:SetColorTexture(0.04, 0.02, 0.10, 0.9)
    bg:AddMaskTexture(mask)

    local icon = f:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("TOPLEFT", 2, -2)
    icon:SetPoint("BOTTOMRIGHT", -2, 2)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    icon:AddMaskTexture(mask)
    f.icon = icon

    local rim = f:CreateTexture(nil, "OVERLAY")
    rim:SetTexture(RING)
    rim:SetPoint("CENTER")
    rim:SetSize(size * 1.3, size * 1.3)
    rim:SetVertexColor(rimColor[1] * 0.6 + 0.4, rimColor[2] * 0.6 + 0.4, rimColor[3] * 0.6 + 0.4)
    f.rim = rim

    local hl = f:CreateTexture(nil, "HIGHLIGHT")
    hl:SetTexture(WISP)
    hl:SetAllPoints(f)
    hl:SetBlendMode("ADD")
    hl:SetVertexColor(1, 1, 1, 0.45)
    f.hl = hl
    return f
end

-------------------------------------------------------------------------------
--  Launcher
-------------------------------------------------------------------------------
local holder = CreateFrame("Frame", "MageCompanionTravel", UIParent)
holder:SetSize(LAUNCHER, LAUNCHER)
holder:SetPoint("TOP", UIParent, "TOP", 0, -200)
holder:SetClampedToScreen(true)
holder:SetMovable(true)
holder:Hide()

-- Rune circle turning slowly behind the launcher; it flares up when open.
local runes = holder:CreateTexture(nil, "BACKGROUND", nil, -2)
runes:SetTexture(RUNES)
runes:SetPoint("CENTER")
runes:SetBlendMode("ADD")

local launcher = NewRoundIcon(holder, LAUNCHER, VIOLET)
launcher:SetPoint("CENTER")
launcher.icon:SetTexture(LAUNCHER_ICON)

local caption = holder:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
caption:SetPoint("TOP", holder, "BOTTOM", 0, -6)
caption:SetShadowOffset(1, -1)
caption:SetTextColor(0.80, 0.65, 1.0)

local wheel = CreateFrame("Frame", nil, holder)
wheel:SetSize((R1 + PORTAL_SIZE) * 2, (R1 + PORTAL_SIZE) * 2)
wheel:SetPoint("CENTER", holder, "CENTER")
wheel:SetFrameStrata("DIALOG")
wheel:Hide()

local function StartDrag()
    if InCombatLockdown() or MageCompanionDB.travelLocked then return end
    holder:StartMoving()
end
local function StopDrag()
    holder:StopMovingOrSizing()
    if InCombatLockdown() then return end
    local point, _, relPoint, x, y = holder:GetPoint(1)
    MageCompanionDB.travelPos = { point, relPoint, x, y }
end

local arms = {}
local openedAt

local function SetWheelShown(show)
    if InCombatLockdown() then return end
    if show and not wheel:IsShown() then openedAt = GetTime() end
    wheel:SetShown(show)
    if not show then caption:SetText("") end
end

local btn = CreateFrame("Button", nil, launcher)
btn:SetAllPoints(launcher)
btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
btn:RegisterForDrag("LeftButton")
btn:SetScript("OnDragStart", StartDrag)
btn:SetScript("OnDragStop", StopDrag)
btn:SetScript("OnClick", function() SetWheelShown(not wheel:IsShown()) end)
btn:SetScript("OnEnter", function(self)
    launcher.hover = true
    launcher.hl:Show()
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    GameTooltip:AddLine("Travel", VIOLET[1], VIOLET[2], VIOLET[3])
    GameTooltip:AddLine("Click to open the teleport / portal wheel (out of combat).", 0.6, 0.6, 0.6)
    if not MageCompanionDB.travelLocked then
        GameTooltip:AddLine("Drag to move.", 0.6, 0.6, 0.6)
    end
    GameTooltip:Show()
end)
btn:SetScript("OnLeave", function()
    launcher.hover = false
    GameTooltip:Hide()
end)
launcher.hl:Hide()
btn:HookScript("OnLeave", function() launcher.hl:Hide() end)

-------------------------------------------------------------------------------
--  Spiral arms
-------------------------------------------------------------------------------
local function NewSpellSlot(spellID, label, kind, size, color)
    local s = NewRoundIcon(wheel, size, color)
    s.icon:SetTexture(C_Spell.GetSpellTexture(spellID) or LAUNCHER_ICON)
    s.hl:Hide()

    local b = CreateFrame("Button", nil, s, "SecureActionButtonTemplate")
    b:SetAllPoints(s)
    b:RegisterForClicks("AnyUp", "AnyDown")
    b:SetAttribute("type", "spell")
    b:SetAttribute("spell", spellID)
    -- Registered for up and down, but the cast only happens on the edge
    -- matching ActionButtonUseKeyDown; closing on the other one eats the click.
    b:SetScript("PostClick", function(_, _, down)
        if (down and true or false) == GetCVarBool("ActionButtonUseKeyDown") then
            SetWheelShown(false)
        end
    end)
    b:SetScript("OnEnter", function(self)
        s.hl:Show()
        caption:SetText(kind .. ": " .. label)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetSpellByID(spellID)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function()
        s.hl:Hide()
        caption:SetText("")
        GameTooltip:Hide()
    end)
    return s
end

for _, d in ipairs(DESTS) do
    local arm = { dest = d, dots = {} }
    for i = 1, DOTS do
        local t = (i - 0.5) / DOTS
        local dot = wheel:CreateTexture(nil, "BACKGROUND")
        dot:SetTexture(WISP)
        dot:SetBlendMode("ADD")
        dot:SetVertexColor(Mix(VIOLET, CYAN, t))
        local sz = 14 - 6 * t
        dot:SetSize(sz, sz)
        dot.t = t
        arm.dots[i] = dot
    end
    arm.tele = NewSpellSlot(d.teleport, d.name, "Teleport", TELE_SIZE, VIOLET)
    arm.portal = NewSpellSlot(d.portal, d.name, "Portal", PORTAL_SIZE, CYAN)
    arms[#arms + 1] = arm
end

local function PlaceAt(region, base, t)
    local x, y = ArmPoint(base, t)
    region:ClearAllPoints()
    region:SetPoint("CENTER", wheel, "CENTER", x, y)
end

-- Gives each known destination an arm, evenly spaced from the top.
local function Layout()
    local n = 0
    for _, arm in ipairs(arms) do
        local d = arm.dest
        arm.hasTele, arm.hasPortal = Known(d.teleport), Known(d.portal)
        arm.active = arm.hasTele or arm.hasPortal
        if arm.active then n = n + 1 end
    end
    local i = 0
    for _, arm in ipairs(arms) do
        local show = arm.active
        if show then
            arm.base = math.pi / 2 - i * (math.pi * 2 / n)
            i = i + 1
            for _, dot in ipairs(arm.dots) do PlaceAt(dot, arm.base, dot.t) end
            PlaceAt(arm.tele, arm.base, TELE_T)
            PlaceAt(arm.portal, arm.base, 1)
        end
        arm.tele:SetShown(show and arm.hasTele)
        arm.portal:SetShown(show and arm.hasPortal)
        -- Arms with only a teleport stop short.
        for _, dot in ipairs(arm.dots) do
            dot:SetShown(show and (arm.hasPortal or dot.t <= TELE_T))
        end
    end
    return n
end

-- Unfurl the arms on open, then let light run along them.
wheel:SetScript("OnUpdate", function()
    local now = GetTime()
    local p = math.min(1, (now - (openedAt or now)) / OPEN_TIME)
    p = 1 - (1 - p) ^ 3
    for _, arm in ipairs(arms) do
        if arm.active then
            for _, dot in ipairs(arm.dots) do
                local pulse = 0.5 + 0.5 * math.sin(now * 4 - dot.t * 9)
                local visible = dot.t <= p and 1 or 0
                dot:SetAlpha(visible * (0.35 + 0.55 * pulse) * (1 - 0.4 * dot.t))
            end
            arm.tele:SetAlpha(p >= TELE_T and 1 or 0)
            arm.portal:SetAlpha(p >= 1 and 1 or 0)
            local glow = 0.45 + 0.25 * math.sin(now * 2.5)
            arm.tele.halo:SetAlpha(glow)
            arm.portal.halo:SetAlpha(glow)
        end
    end
end)

-- Runes turn always; while open they grow and brighten.
-- Runs every frame while the launcher is shown, so the size and alpha are
-- only touched while easing, and the slow idle spin is stepped at ~30 fps.
local spin, grow, acc = 0, 0, 0
local settled = false
holder:SetScript("OnUpdate", function(_, elapsed)
    acc = acc + elapsed
    local open = wheel:IsShown()
    local target = (open and 1) or (launcher.hover and 0.4) or 0
    local easing = math.abs(target - grow) > 0.002
    if not easing and not open and acc < 0.033 then return end
    elapsed, acc = acc, 0
    spin = (spin - elapsed * (0.25 + grow * 0.9)) % (math.pi * 2)
    runes:SetRotation(spin)
    if easing then
        grow = grow + (target - grow) * math.min(1, elapsed * 8)
        settled = false
    elseif settled then
        return
    else
        grow, settled = target, true
    end
    local sz = LAUNCHER * (1.7 + grow * 1.5)
    runes:SetSize(sz, sz)
    runes:SetAlpha(0.35 + grow * 0.6)
    launcher.halo:SetAlpha(0.45 + grow * 0.45)
end)

-------------------------------------------------------------------------------
--  Update
-------------------------------------------------------------------------------
local function RestorePosition()
    local p = MageCompanionDB.travelPos
    holder:ClearAllPoints()
    if p then
        holder:SetPoint(p[1], UIParent, p[2], p[3], p[4])
    else
        holder:SetPoint("TOP", UIParent, "TOP", 0, -200)
    end
end

local function Refresh()
    if InCombatLockdown() then return end -- retried on PLAYER_REGEN_ENABLED
    local n = Layout()
    local show = MageCompanionDB and MageCompanionDB.travel and n > 0
    holder:SetShown(show and true or false)
    if not show then SetWheelShown(false) end
end

function ns.SetTravelEnabled(on)
    MageCompanionDB.travel = on and true or false
    Refresh()
end

function ns.SetTravelLocked(on)
    MageCompanionDB.travelLocked = on and true or false
end

function ns.ResetTravel()
    MageCompanionDB.travelPos = nil
    if InCombatLockdown() then return end
    RestorePosition()
end

local QueueRefresh = ns.Debounce(0.5, function() Refresh() end)

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:RegisterEvent("SPELLS_CHANGED")
ev:RegisterEvent("PLAYER_REGEN_ENABLED")
ev:RegisterEvent("PLAYER_REGEN_DISABLED")
ev:SetScript("OnEvent", function(_, event)
    if not MageCompanionDB then return end
    if event == "PLAYER_REGEN_DISABLED" then
        -- Fires just before lockdown, so the wheel can still be closed.
        SetWheelShown(false)
        return
    end
    if event == "SPELLS_CHANGED" then QueueRefresh() return end
    RestorePosition()
    Refresh()
end)
