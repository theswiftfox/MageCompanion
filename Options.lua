local ADDON, ns = ...
if not ns.isMage then return end

local category

local function NewCheck(parent, label, tooltip, get, set)
    local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    cb.Text = cb.Text or cb.text
    if cb.Text then
        cb.Text:SetText(label)
        cb.Text:SetFontObject("GameFontHighlight")
    end
    cb.tooltipText = tooltip
    cb:SetScript("OnShow", function(self) self:SetChecked(get()) end)
    cb:SetScript("OnClick", function(self) set(self:GetChecked()) end)
    cb:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(label, 1, 1, 1)
        GameTooltip:AddLine(tooltip, nil, nil, nil, true)
        GameTooltip:Show()
    end)
    cb:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return cb
end

function ns.CreateOptions()
    if category then return end
    -- The settings canvas has a fixed height, so the controls live on a
    -- scroll child.
    local outer = CreateFrame("Frame")
    outer.name = "Mage Companion"

    local scrollFrame = CreateFrame("ScrollFrame", nil, outer, "UIPanelScrollFrameTemplate")
    scrollFrame:SetPoint("TOPLEFT", 0, -4)
    scrollFrame:SetPoint("BOTTOMRIGHT", -26, 4)

    local panel = CreateFrame("Frame", nil, scrollFrame)
    panel:SetSize(1, 1)
    scrollFrame:SetScrollChild(panel)
    scrollFrame:SetScript("OnSizeChanged", function(self, w) panel:SetWidth(w) end)

    local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText("|cff69ccf0Mage Companion|r")

    local sub = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6)
    sub:SetText("Small helpers for mages.")

    local food = NewCheck(panel, "Food / drink macro",
        "Keeps the 'MC Food' character macro on your highest Conjure Water and Conjure Food rank.\nAlt: conjure water, Shift: conjure food, otherwise eat and drink.",
        function() return MageCompanionDB.foodMacro end,
        function(on)
            MageCompanionDB.foodMacro = on and true or false
            if on then ns.UpdateFoodMacro() end
        end)
    food:SetPoint("TOPLEFT", sub, "BOTTOMLEFT", -2, -16)

    local scroll = NewCheck(panel, "Comprehend Scroll macro",
        "Keeps the 'MC Scroll' character macro casting Comprehend Scroll on a scroll in your bags.",
        function() return MageCompanionDB.scrollMacro end,
        function(on)
            MageCompanionDB.scrollMacro = on and true or false
            if on then ns.UpdateScrollMacro() end
        end)
    scroll:SetPoint("TOPLEFT", food, "BOTTOMLEFT", 0, -8)

    local compBar = NewCheck(panel, "Comprehension bar",
        "Shows your Comprehension skill as a bar on screen.",
        function() return MageCompanionDB.compBar end,
        function(on) ns.SetCompBarEnabled(on) end)
    compBar:SetPoint("TOPLEFT", scroll, "BOTTOMLEFT", 0, -8)

    local lock = NewCheck(panel, "Lock comprehension bar",
        "Stops the bar from being dragged.",
        function() return MageCompanionDB.compBarLocked end,
        function(on) ns.SetCompBarLocked(on) end)
    lock:SetPoint("TOPLEFT", compBar, "BOTTOMLEFT", 16, -4)

    local reset = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    reset:SetSize(160, 22)
    reset:SetText("Reset bar position")
    reset:SetPoint("TOPLEFT", lock, "BOTTOMLEFT", 4, -8)
    reset:SetScript("OnClick", function() ns.ResetCompBar() end)

    local conj = NewCheck(panel, "Conjured food / water tracker",
        "Shows how much conjured water and food you carry, and in how many stacks.",
        function() return MageCompanionDB.conjured end,
        function(on) ns.SetConjuredEnabled(on) end)
    conj:SetPoint("TOPLEFT", reset, "BOTTOMLEFT", -20, -16)

    local conjLock = NewCheck(panel, "Lock tracker",
        "Stops the tracker from being dragged.",
        function() return MageCompanionDB.conjuredLocked end,
        function(on) ns.SetConjuredLocked(on) end)
    conjLock:SetPoint("TOPLEFT", conj, "BOTTOMLEFT", 16, -4)

    local conjReset = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    conjReset:SetSize(160, 22)
    conjReset:SetText("Reset tracker position")
    conjReset:SetPoint("TOPLEFT", conjLock, "BOTTOMLEFT", 4, -8)
    conjReset:SetScript("OnClick", function() ns.ResetConjured() end)

    local shield = NewCheck(panel, "Shield bar",
        "Shows the absorb left on Ice Barrier, Frost Ward and Fire Ward, and a timer for Mana Shield.",
        function() return MageCompanionDB.shieldBar end,
        function(on) ns.SetShieldBarEnabled(on) end)
    shield:SetPoint("TOPLEFT", conjReset, "BOTTOMLEFT", -20, -16)

    local shieldLock = NewCheck(panel, "Lock shield bar",
        "Stops the bar from being dragged. While unlocked, the bar shows a preview so it can be placed.",
        function() return MageCompanionDB.shieldBarLocked end,
        function(on) ns.SetShieldBarLocked(on) end)
    shieldLock:SetPoint("TOPLEFT", shield, "BOTTOMLEFT", 16, -4)

    local shieldFx = NewCheck(panel, "Shield effects instead of bar",
        "Ice Barrier / Frost Ward: an ice crystal that drains. Fire Ward: a flame. Several shields at once: a round arcane shield.",
        function() return MageCompanionDB.shieldStyle == "effects" end,
        function(on) ns.SetShieldStyle(on and "effects" or "bar") end)
    shieldFx:SetPoint("TOPLEFT", shieldLock, "BOTTOMLEFT", 0, -4)

    local screenChecks = {
        { "frost",    "Frost screen edge", "Frost around the screen while Ice Barrier or Frost Ward is the only shield up." },
        { "arcane",   "Arcane screen edge", "Arcane glow around the screen while several shields are up." },
        { "iceblock", "Ice Block freeze", "Heavy, darker frost over the screen while Ice Block is active." },
    }
    local prev, prevX = shieldFx, 16
    for _, c in ipairs(screenChecks) do
        local which = c[1]
        local cb = NewCheck(panel, c[2], c[3] .. " Needs shield effects.",
            function() return ns.ScreenEnabled(which) end,
            function(on) ns.SetShieldScreen(which, on) end)
        cb:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", prevX, -4)
        prev, prevX = cb, 0
    end
    local shieldScreen = prev

    local strength = CreateFrame("Slider", nil, panel, "OptionsSliderTemplate")
    strength:SetWidth(180)
    strength:SetMinMaxValues(0, 100)
    strength:SetValueStep(5)
    strength:SetObeyStepOnDrag(true)
    strength:SetPoint("TOPLEFT", shieldScreen, "BOTTOMLEFT", 8, -18)
    if strength.Low then strength.Low:SetText("0%") end
    if strength.High then strength.High:SetText("100%") end
    local function StrengthLabel(v)
        if strength.Text then strength.Text:SetFormattedText("Screen effect strength: %d%%", v) end
    end
    strength:SetScript("OnShow", function(self)
        local v = math.floor(ns.ScreenStrength() * 100 + 0.5)
        self:SetValue(v)
        StrengthLabel(v)
    end)
    strength:SetScript("OnValueChanged", function(_, v)
        v = math.floor(v + 0.5)
        MageCompanionDB.shieldScreenStrength = v / 100
        StrengthLabel(v)
    end)

    local shieldReset = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    shieldReset:SetSize(160, 22)
    shieldReset:SetText("Reset shield bar position")
    shieldReset:SetPoint("TOPLEFT", strength, "BOTTOMLEFT", -20, -20)
    shieldReset:SetScript("OnClick", function() ns.ResetShieldBar() end)

    local stats = NewCheck(panel, "Spell stats in tooltips",
        "Adds damage per mana and damage per second of cast time to damage spell tooltips (not shown where spell data is secret, e.g. in instances).",
        function() return MageCompanionDB.spellStats end,
        function(on) MageCompanionDB.spellStats = on and true or false end)
    stats:SetPoint("TOPLEFT", shieldReset, "BOTTOMLEFT", -20, -16)

    local travel = NewCheck(panel, "Travel wheel",
        "Shows a portal button that unfurls spiral arms, one per city: teleport halfway out, portal at the tip. Click a spell to cast it.",
        function() return MageCompanionDB.travel end,
        function(on) ns.SetTravelEnabled(on) end)
    travel:SetPoint("TOPLEFT", stats, "BOTTOMLEFT", 0, -8)

    local travelLock = NewCheck(panel, "Lock travel wheel",
        "Stops the travel button from being dragged.",
        function() return MageCompanionDB.travelLocked end,
        function(on) ns.SetTravelLocked(on) end)
    travelLock:SetPoint("TOPLEFT", travel, "BOTTOMLEFT", 16, -4)

    local travelReset = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    travelReset:SetSize(160, 22)
    travelReset:SetText("Reset travel position")
    travelReset:SetPoint("TOPLEFT", travelLock, "BOTTOMLEFT", 4, -8)
    travelReset:SetScript("OnClick", function() ns.ResetTravel() end)

    local function FitContent()
        local top, bottom = panel:GetTop(), travelReset:GetBottom()
        if top and bottom then panel:SetHeight(top - bottom + 16) end
    end

    outer:SetScript("OnShow", function()
        ns.PreviewShieldBar(true)
        FitContent()
        if C_Timer then C_Timer.After(0, FitContent) end
    end)
    outer:SetScript("OnHide", function() ns.PreviewShieldBar(false) end)

    category = Settings.RegisterCanvasLayoutCategory(outer, outer.name)
    Settings.RegisterAddOnCategory(category)
end

function ns.OpenOptions()
    if not category then return end
    Settings.OpenToCategory(category:GetID())
end
