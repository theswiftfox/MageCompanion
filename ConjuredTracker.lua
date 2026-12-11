local _, ns = ...
if not ns.isMage then return end

local SLOT = 36

-- Item IDs, lowest rank to highest.
local KINDS = {
    {
        key = "water", label = "Conjured Water", spell = "Conjure Water", fallback = "Interface\\Icons\\INV_Drink_06",
        items = { 5350, 2288, 2136, 3772, 8077, 8078, 8079 },
    },
    {
        key = "food", label = "Conjured Food", spell = "Conjure Food", fallback = "Interface\\Icons\\INV_Misc_Food_09",
        items = { 5349, 1113, 1114, 1487, 8075, 8076, 22895 },
    },
}
for _, kind in ipairs(KINDS) do
    kind.set = {}
    for _, id in ipairs(kind.items) do kind.set[id] = true end
end

-------------------------------------------------------------------------------
--  Bag scan
-------------------------------------------------------------------------------
local GetNumSlots = (C_Container and C_Container.GetContainerNumSlots) or GetContainerNumSlots
local NUM_BAGS = NUM_BAG_SLOTS or 4

local function SlotInfo(bag, slot)
    if C_Container and C_Container.GetContainerItemInfo then
        local info = C_Container.GetContainerItemInfo(bag, slot)
        if info then return info.itemID, info.stackCount end
        return
    end
    local _, count, _, _, _, _, link, _, _, id = GetContainerItemInfo(bag, slot)
    if not id and link then id = tonumber(link:match("item:(%d+)")) end
    return id, count
end

-- Returns, per kind: total count, stacks (bag slots), and per-item counts.
local function Scan()
    local result = {}
    for _, kind in ipairs(KINDS) do
        result[kind.key] = { total = 0, stacks = 0, per = {} }
    end
    for bag = 0, NUM_BAGS do
        for slot = 1, (GetNumSlots(bag) or 0) do
            local id, count = SlotInfo(bag, slot)
            if id then
                for _, kind in ipairs(KINDS) do
                    if kind.set[id] then
                        local r = result[kind.key]
                        r.total = r.total + (count or 1)
                        r.stacks = r.stacks + 1
                        r.per[id] = (r.per[id] or 0) + (count or 1)
                    end
                end
            end
        end
    end
    return result
end

local function ItemIcon(id)
    if C_Item and C_Item.GetItemIconByID then return C_Item.GetItemIconByID(id) end
    if GetItemIcon then return GetItemIcon(id) end
end

local function ItemName(id)
    local name = (C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(id))
        or (GetItemInfo and GetItemInfo(id))
    return name or ("item " .. id)
end

-------------------------------------------------------------------------------
--  Frame
-------------------------------------------------------------------------------
local holder = CreateFrame("Frame", "MageCompanionConjured", UIParent)
holder:SetSize(SLOT * 2 + 10, SLOT)
holder:SetPoint("TOP", UIParent, "TOP", 0, -150)
holder:SetClampedToScreen(true)
holder:SetMovable(true)
holder:Hide()

local last

-- The holder contains secure buttons, so it can't be moved in combat.
local function StartDrag(self)
    if InCombatLockdown() then return end
    if not MageCompanionDB.conjuredLocked then holder:StartMoving() end
end
local function StopDrag()
    holder:StopMovingOrSizing()
    if InCombatLockdown() then return end
    local point, _, relPoint, x, y = holder:GetPoint(1)
    MageCompanionDB.conjuredPos = { point, relPoint, x, y }
end

local slots = {}
for i, kind in ipairs(KINDS) do
    local s = ns.NewIconSlot(holder, SLOT)
    s:SetPoint("LEFT", holder, "LEFT", (i - 1) * (SLOT + 10), 0)
    ns.AddGlow(s, 5, 0.4)
    s.icon:SetTexture(kind.fallback)

    s.count = s:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
    s.count:SetPoint("BOTTOMRIGHT", -3, 3)

    s.stacks = s:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    s.stacks:SetPoint("TOPLEFT", 4, -3)
    s.stacks:SetTextColor(0.80, 0.65, 1.0)

    -- Secure click-to-conjure overlay; [nocombat] keeps it out-of-combat only.
    local btn = CreateFrame("Button", nil, s, "SecureActionButtonTemplate")
    btn:SetAllPoints(s)
    btn:RegisterForClicks("AnyUp", "AnyDown")
    btn:SetAttribute("type", "macro")
    btn:SetAttribute("macrotext", "/cast [nocombat] " .. kind.spell)
    btn:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    btn:RegisterForDrag("LeftButton")
    btn:SetScript("OnDragStart", StartDrag)
    btn:SetScript("OnDragStop", StopDrag)
    btn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:AddLine(kind.label, 0.62, 0.36, 1.0)
        local r = last and last[kind.key]
        if r and r.total > 0 then
            GameTooltip:AddDoubleLine("Total", r.total .. " in " .. r.stacks
                .. (r.stacks == 1 and " stack" or " stacks"), 1, 1, 1, 1, 1, 1)
            for j = #kind.items, 1, -1 do
                local id = kind.items[j]
                if r.per[id] then
                    GameTooltip:AddDoubleLine(ItemName(id), r.per[id], 0.8, 0.8, 0.8, 1, 1, 1)
                end
            end
        else
            GameTooltip:AddLine("None in your bags.", 0.8, 0.8, 0.8)
        end
        GameTooltip:AddLine("Click to cast " .. kind.spell .. " (out of combat).", 0.6, 0.6, 0.6)
        if not MageCompanionDB.conjuredLocked then
            GameTooltip:AddLine("Drag to move.", 0.6, 0.6, 0.6)
        end
        GameTooltip:Show()
    end)
    btn:SetScript("OnLeave", function() GameTooltip:Hide() end)

    slots[kind.key] = s
end

local function RestorePosition()
    local p = MageCompanionDB.conjuredPos
    holder:ClearAllPoints()
    if p then
        holder:SetPoint(p[1], UIParent, p[2], p[3], p[4])
    else
        holder:SetPoint("TOP", UIParent, "TOP", 0, -150)
    end
end

-------------------------------------------------------------------------------
--  Update
-------------------------------------------------------------------------------
local function SetShown(show)
    if holder:IsShown() == show then return end
    if InCombatLockdown() then return end -- retried on PLAYER_REGEN_ENABLED
    holder:SetShown(show)
end

local function Refresh()
    if not MageCompanionDB or not MageCompanionDB.conjured then
        SetShown(false)
        return
    end
    last = Scan()
    for _, kind in ipairs(KINDS) do
        local s, r = slots[kind.key], last[kind.key]

        -- Icon of the best rank you're carrying, else the kind's default.
        local best
        for j = #kind.items, 1, -1 do
            if r.per[kind.items[j]] then best = kind.items[j] break end
        end
        s.icon:SetTexture((best and ItemIcon(best)) or kind.fallback)

        s.count:SetText(r.total)
        s.stacks:SetText(r.stacks > 0 and (r.stacks .. "x") or "")
        if r.total > 0 then
            s.icon:SetDesaturated(false)
            s.icon:SetVertexColor(1, 1, 1)
            s.count:SetTextColor(1, 1, 1)
        else
            s.icon:SetDesaturated(true)
            s.icon:SetVertexColor(0.6, 0.6, 0.6)
            s.count:SetTextColor(1, 0.3, 0.3)
        end
    end
    SetShown(true)
end

-- Bag events can fire in bursts; refresh once per frame at most.
local queued = false
local function QueueRefresh()
    if queued then return end
    queued = true
    C_Timer.After(0, function()
        queued = false
        Refresh()
    end)
end

function ns.SetConjuredEnabled(on)
    MageCompanionDB.conjured = on and true or false
    Refresh()
end

function ns.SetConjuredLocked(on)
    MageCompanionDB.conjuredLocked = on and true or false
end

function ns.ResetConjured()
    MageCompanionDB.conjuredPos = nil
    if InCombatLockdown() then return end
    RestorePosition()
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:RegisterEvent("BAG_UPDATE")
ev:RegisterEvent("PLAYER_REGEN_ENABLED")
for _, e in ipairs({ "BAG_UPDATE_DELAYED", "GET_ITEM_INFO_RECEIVED" }) do
    pcall(ev.RegisterEvent, ev, e)
end
ev:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_LOGIN" or event == "PLAYER_REGEN_ENABLED" then RestorePosition() end
    QueueRefresh()
end)
