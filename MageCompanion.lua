local ADDON, ns = ...

local _, class = UnitClass("player")
ns.isMage = class == "MAGE"
if not ns.isMage then return end

ns.PREFIX = "|cff69ccf0Mage Companion:|r "

local DEFAULTS = {
    foodMacro = true,
    compBar = true,
    compBarLocked = false,
    compBarPos = nil,
    conjured = true,
    conjuredLocked = false,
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
    if IsPlayerSpell then return IsPlayerSpell(spellID) end
    if IsSpellKnown then return IsSpellKnown(spellID) end
    return C_SpellBook and C_SpellBook.IsSpellKnown and C_SpellBook.IsSpellKnown(spellID)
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
--  Setup
-------------------------------------------------------------------------------
local f = CreateFrame("Frame")
f:RegisterEvent("ADDON_LOADED")
f:RegisterEvent("PLAYER_LOGIN")
f:RegisterEvent("SPELLS_CHANGED")
f:RegisterEvent("PLAYER_REGEN_ENABLED")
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
    elseif event == "PLAYER_REGEN_ENABLED" then
        if pending then ns.UpdateFoodMacro() end
    else
        ns.UpdateFoodMacro()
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
    elseif msg == "debug" then
        ns.DebugComprehension()
    elseif ns.OpenOptions then
        ns.OpenOptions()
    end
end
