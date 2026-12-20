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
    local panel = CreateFrame("Frame")
    panel.name = "Mage Companion"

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

    local shieldReset = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    shieldReset:SetSize(160, 22)
    shieldReset:SetText("Reset shield bar position")
    shieldReset:SetPoint("TOPLEFT", shieldLock, "BOTTOMLEFT", 4, -8)
    shieldReset:SetScript("OnClick", function() ns.ResetShieldBar() end)

    local stats = NewCheck(panel, "Spell stats in tooltips",
        "Adds damage per mana and damage per second of cast time to damage spell tooltips (not shown where spell data is secret, e.g. in instances).",
        function() return MageCompanionDB.spellStats end,
        function(on) MageCompanionDB.spellStats = on and true or false end)
    stats:SetPoint("TOPLEFT", shieldReset, "BOTTOMLEFT", -20, -16)

    panel:SetScript("OnShow", function() ns.PreviewShieldBar(true) end)
    panel:SetScript("OnHide", function() ns.PreviewShieldBar(false) end)

    if Settings and Settings.RegisterCanvasLayoutCategory then
        category = Settings.RegisterCanvasLayoutCategory(panel, panel.name)
        Settings.RegisterAddOnCategory(category)
    elseif InterfaceOptions_AddCategory then
        InterfaceOptions_AddCategory(panel)
        category = panel
    end
end

function ns.OpenOptions()
    if not category then return end
    if Settings and Settings.OpenToCategory and category.GetID then
        Settings.OpenToCategory(category:GetID())
    elseif InterfaceOptionsFrame_OpenToCategory then
        InterfaceOptionsFrame_OpenToCategory(category)
        InterfaceOptionsFrame_OpenToCategory(category)
    end
end
