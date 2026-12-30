local ADDON, ns = ...

local _, class = UnitClass("player")
ns.isMage = class == "MAGE"
if not ns.isMage then return end

ns.PREFIX = "|cff69ccf0Mage Companion:|r "

-- Returns a function that runs `fn` once, `delay` seconds after the last of a
-- burst of calls has started it (events like SPELLS_CHANGED, BAG_UPDATE and
-- GET_ITEM_INFO_RECEIVED fire many times in a row).
function ns.Debounce(delay, fn)
    local queued = false
    return function()
        if queued then return end
        queued = true
        C_Timer.After(delay, function()
            queued = false
            fn()
        end)
    end
end

local DEFAULTS = {
    foodMacro = true,
    scrollMacro = true,
    compBar = true,
    compBarLocked = false,
    compBarPos = nil,
    conjured = true,
    conjuredLocked = false,
    shieldBar = true,
    shieldBarLocked = false,
    shieldStyle = "bar",
    screenFrost = true,
    screenArcane = true,
    screenIceBlock = true,
    shieldScreenStrength = 0.6,
    spellStats = true,
    travel = true,
    travelLocked = false,
}

-------------------------------------------------------------------------------
--  Food / drink macro
-------------------------------------------------------------------------------
local MACRO_NAME = "MC Food"
local MACRO_ICON = "INV_Misc_QuestionMark"

-- Spell ID per rank, lowest to highest, with the item that rank conjures.
local WATER = {
    { spell = 5504,  item = "Conjured Water" },
    { spell = 5505,  item = "Conjured Fresh Water" },
    { spell = 5506,  item = "Conjured Purified Water" },
    { spell = 6127,  item = "Conjured Spring Water" },
    { spell = 10138, item = "Conjured Mineral Water" },
    { spell = 10139, item = "Conjured Sparkling Water" },
    { spell = 10140, item = "Conjured Crystal Water" },
}

local FOOD = {
    { spell = 587,   item = "Conjured Muffin" },
    { spell = 597,   item = "Conjured Bread" },
    { spell = 990,   item = "Conjured Rye" },
    { spell = 6129,  item = "Conjured Pumpernickel" },
    { spell = 10144, item = "Conjured Sourdough" },
    { spell = 10145, item = "Conjured Sweet Roll" },
    { spell = 28612, item = "Conjured Cinnamon Roll" },
}

local function Known(spellID)
    return C_SpellBook.IsSpellKnown(spellID)
end

local function Highest(list)
    for i = #list, 1, -1 do
        if Known(list[i].spell) then return list[i].item end
    end
end

local function BuildBody()
    local water, food = Highest(WATER), Highest(FOOD)
    if not water and not food then return end
    local lines = { "#showtooltip" }
    if water then lines[#lines + 1] = "/cast [mod:alt] Conjure Water" end
    if food then lines[#lines + 1] = "/cast [mod:shift] Conjure Food" end
    if water then lines[#lines + 1] = "/use [nomod:alt,nomod:shift] " .. water end
    if food then lines[#lines + 1] = "/use [nomod:alt,nomod:shift] " .. food end
    return table.concat(lines, "\n")
end

local pending = false

function ns.UpdateFoodMacro()
    if not MageCompanionDB.foodMacro then return end
    if InCombatLockdown() then pending = true return end
    pending = false

    local body = BuildBody()
    if not body then return end

    local index = GetMacroIndexByName(MACRO_NAME)
    if index and index > 0 then
        local _, _, oldBody = GetMacroInfo(index)
        if oldBody ~= body then EditMacro(index, MACRO_NAME, MACRO_ICON, body) end
        return
    end

    local _, numPerChar = GetNumMacros()
    local maxPerChar = MAX_CHARACTER_MACROS or 18
    if numPerChar >= maxPerChar then
        print(ns.PREFIX .. "no free character macro slot for '" .. MACRO_NAME .. "'.")
        return
    end
    CreateMacro(MACRO_NAME, MACRO_ICON, body, true)
    print(ns.PREFIX .. "created macro '" .. MACRO_NAME .. "' (character macros).")
end

-------------------------------------------------------------------------------
--  Scroll macro
-------------------------------------------------------------------------------
local SCROLL_MACRO = "MC Scroll"
local SCROLL_ICON = "INV_Misc_QuestionMark"

-- Every item Comprehend Scroll can be used on.
local SCROLLS = {
    [211780] = true, [211784] = true, [211785] = true,
    [211786] = true, [211787] = true, [211853] = true,
    [211854] = true, [211855] = true, [213543] = true,
    [213544] = true, [213545] = true, [213546] = true,
    [213547] = true, [230904] = true, [230946] = true,
    [231304] = true, [281015] = true, [281016] = true,
    [281017] = true, [281018] = true
}

-- The spell only targets one item per cast, so the macro just needs the
-- first scroll found in the bags.
local function FirstScroll()
    for bag = 0, NUM_BAG_SLOTS or 4 do
        for slot = 1, (C_Container.GetContainerNumSlots(bag) or 0) do
            local id = C_Container.GetContainerItemID(bag, slot)
            if id and SCROLLS[id] then return id end
        end
    end
end

local function BuildScrollBody()
    local lines = { "#showtooltip Comprehend Scroll", "/cast Comprehend Scroll" }
    local id = FirstScroll()
    if id then lines[#lines + 1] = "/use item:" .. id end
    return table.concat(lines, "\n")
end

local scrollPending = false

-- Bag events fire in bursts and bag contents may not be ready at login.
local QueueScrollMacro = ns.Debounce(0.2, function() ns.UpdateScrollMacro() end)
local QueueFoodMacro = ns.Debounce(0.5, function() ns.UpdateFoodMacro() end)

function ns.UpdateScrollMacro()
    if not MageCompanionDB.scrollMacro then return end
    if InCombatLockdown() then scrollPending = true return end
    scrollPending = false

    local body = BuildScrollBody()
    local index = GetMacroIndexByName(SCROLL_MACRO)
    if index and index > 0 then
        local _, _, oldBody = GetMacroInfo(index)
        if oldBody ~= body then EditMacro(index, SCROLL_MACRO, SCROLL_ICON, body) end
        return
    end

    local _, numPerChar = GetNumMacros()
    if numPerChar >= (MAX_CHARACTER_MACROS or 18) then
        print(ns.PREFIX .. "no free character macro slot for '" .. SCROLL_MACRO .. "'.")
        return
    end
    CreateMacro(SCROLL_MACRO, SCROLL_ICON, body, true)
    print(ns.PREFIX .. "created macro '" .. SCROLL_MACRO .. "' (character macros).")
end

-------------------------------------------------------------------------------
--  Setup
-------------------------------------------------------------------------------
local f = CreateFrame("Frame")
f:RegisterEvent("ADDON_LOADED")
f:RegisterEvent("PLAYER_LOGIN")
f:RegisterEvent("SPELLS_CHANGED")
f:RegisterEvent("PLAYER_REGEN_ENABLED")
f:RegisterEvent("BAG_UPDATE_DELAYED")
f:RegisterEvent("PLAYER_ENTERING_WORLD")
f:SetScript("OnEvent", function(_, event, arg1)
    if event == "ADDON_LOADED" then
        if arg1 ~= ADDON then return end
        MageCompanionDB = MageCompanionDB or {}
        for k, v in pairs(DEFAULTS) do
            if MageCompanionDB[k] == nil then MageCompanionDB[k] = v end
        end
        if ns.CreateOptions then ns.CreateOptions() end
    elseif not MageCompanionDB then
        return
    elseif event == "PLAYER_LOGIN" then
        ns.UpdateFoodMacro()
        QueueScrollMacro()
    elseif event == "PLAYER_REGEN_ENABLED" then
        if pending then ns.UpdateFoodMacro() end
        if scrollPending then ns.UpdateScrollMacro() end
    elseif event == "BAG_UPDATE_DELAYED" or event == "PLAYER_ENTERING_WORLD" then
        QueueScrollMacro()
    else
        QueueFoodMacro()
    end
end)

SLASH_MAGECOMPANION1 = "/mc"
SLASH_MAGECOMPANION2 = "/magecompanion"
SlashCmdList.MAGECOMPANION = function(msg)
    msg = (msg or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
    if msg == "food on" then
        MageCompanionDB.foodMacro = true
        ns.UpdateFoodMacro()
        print(ns.PREFIX .. "food/drink macro on.")
    elseif msg == "food off" then
        MageCompanionDB.foodMacro = false
        print(ns.PREFIX .. "food/drink macro off (existing macro is left alone).")
    elseif msg == "scroll on" then
        MageCompanionDB.scrollMacro = true
        ns.UpdateScrollMacro()
        print(ns.PREFIX .. "scroll macro on.")
    elseif msg == "scroll off" then
        MageCompanionDB.scrollMacro = false
        print(ns.PREFIX .. "scroll macro off (existing macro is left alone).")
    elseif msg == "bar on" or msg == "bar off" then
        ns.SetCompBarEnabled(msg == "bar on")
        print(ns.PREFIX .. "comprehension bar " .. (msg == "bar on" and "on" or "off") .. ".")
    elseif msg == "bar reset" then
        ns.ResetCompBar()
        print(ns.PREFIX .. "comprehension bar position reset.")
    elseif msg == "conjured on" or msg == "conjured off" then
        ns.SetConjuredEnabled(msg == "conjured on")
        print(ns.PREFIX .. "conjured tracker " .. (msg == "conjured on" and "on" or "off") .. ".")
    elseif msg == "conjured reset" then
        ns.ResetConjured()
        print(ns.PREFIX .. "conjured tracker position reset.")
    elseif msg == "shield on" or msg == "shield off" then
        ns.SetShieldBarEnabled(msg == "shield on")
        print(ns.PREFIX .. "shield bar " .. (msg == "shield on" and "on" or "off") .. ".")
    elseif msg == "shield bar" or msg == "shield effects" then
        ns.SetShieldStyle(msg:sub(8))
        print(ns.PREFIX .. "shields shown as " .. (msg == "shield bar" and "a bar" or "effects") .. ".")
    elseif msg == "shield reset" then
        ns.ResetShieldBar()
        print(ns.PREFIX .. "shield bar position reset.")
    elseif msg == "travel on" or msg == "travel off" then
        ns.SetTravelEnabled(msg == "travel on")
        print(ns.PREFIX .. "travel wheel " .. (msg == "travel on" and "on" or "off") .. ".")
    elseif msg == "travel reset" then
        ns.ResetTravel()
        print(ns.PREFIX .. "travel wheel position reset.")
    elseif msg == "stats on" or msg == "stats off" then
        MageCompanionDB.spellStats = msg == "stats on"
        print(ns.PREFIX .. "spell stats in tooltips " .. (msg == "stats on" and "on" or "off") .. ".")
    elseif msg == "debug" then
        ns.DebugComprehension()
    elseif ns.OpenOptions then
        ns.OpenOptions()
    end
end
