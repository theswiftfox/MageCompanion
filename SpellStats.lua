local _, ns = ...
if not ns.isMage then return end

-- Adds damage per mana and damage per second of cast time to damage spell
-- tooltips. Everything comes from the spell's own description, cost and cast
-- time; anything secret (instances, combat restrictions) is skipped.

local GCD = 1.5
local LABEL = { 0.62, 0.36, 1.0 }

local function IsSecret(v)
    return issecretvalue and issecretvalue(v) or false
end

local function Num(s)
    return s and tonumber((s:gsub(",", "")))
end

-- Returns total damage and, for channels / pure DoTs, their duration.
--   "causes 16 to 25 Fire damage and an additional 2 Fire damage over 4 sec"
--   "causing 24 Arcane damage each second for 3 sec"
--   "doing 200 Frost damage over 8 sec"
--   "Blasts the enemy for 27 Fire damage"
local function ParseDamage(desc)
    local lo, hi = desc:match("(%d[%d,%.]*)%s+to%s+(%d[%d,%.]*)%s+%a*%s*damage")
    local direct = lo and (Num(lo) + Num(hi)) / 2
    if not direct then direct = Num(desc:match("for%s+(%d[%d,%.]*)%s+%a*%s*damage")) end

    local tick, ticks = desc:match("(%d[%d,%.]*)%s+%a*%s*damage%s+each%s+second%s+for%s+(%d[%d%.]*)%s+sec")
    if tick and not direct then
        local t = tonumber(ticks)
        return Num(tick) * t, t
    end

    local dot, dur = desc:match("(%d[%d,%.]*)%s+%a*%s*damage%s+over%s+(%d[%d%.]*)%s+sec")
    if dot then
        if direct then return direct + Num(dot) end
        return Num(dot), tonumber(dur)
    end
    return direct
end

local function ManaCost(spellID)
    if not (C_Spell and C_Spell.GetSpellPowerCost) then return end
    local ok, costs = pcall(C_Spell.GetSpellPowerCost, spellID)
    if not ok or type(costs) ~= "table" then return end
    local mana = Enum and Enum.PowerType and Enum.PowerType.Mana or 0
    for _, c in ipairs(costs) do
        if c.type == mana and not IsSecret(c.cost) then return c.cost end
    end
end

local function CastTime(spellID)
    if not (C_Spell and C_Spell.GetSpellInfo) then return end
    local ok, info = pcall(C_Spell.GetSpellInfo, spellID)
    if not ok or type(info) ~= "table" or IsSecret(info.castTime) then return end
    return (info.castTime or 0) / 1000
end

local function Stats(spellID)
    if not spellID or IsSecret(spellID) then return end
    if not (C_Spell and C_Spell.GetSpellDescription) then return end
    local ok, desc = pcall(C_Spell.GetSpellDescription, spellID)
    if not ok or type(desc) ~= "string" or IsSecret(desc) then return end

    local dmg, channel = ParseDamage(desc)
    if not dmg or dmg <= 0 then return end

    local cast = CastTime(spellID)
    if not cast then return end
    -- Instants and short casts still cost a global cooldown.
    local time, note = cast, nil
    if cast <= 0 and channel then time = channel end
    if time < GCD then time, note = GCD, "GCD" end
    return dmg, ManaCost(spellID), time, note
end

local function AddLines(tooltip, spellID)
    if not MageCompanionDB.spellStats then return end
    if tooltip.IsForbidden and tooltip:IsForbidden() then return end
    local dmg, mana, time, note = Stats(spellID)
    if not dmg then return end

    local r, g, b = LABEL[1], LABEL[2], LABEL[3]
    if mana and mana > 0 then
        tooltip:AddDoubleLine("Damage per mana", ("%.2f"):format(dmg / mana), r, g, b, 1, 1, 1)
    end
    local perSec = ("%.1f"):format(dmg / time)
    if note then perSec = perSec .. " (" .. note .. ")" end
    tooltip:AddDoubleLine("Damage per sec of cast", perSec, r, g, b, 1, 1, 1)
    tooltip:Show()
end

if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall
    and Enum and Enum.TooltipDataType and Enum.TooltipDataType.Spell then
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Spell, function(tooltip, data)
        if tooltip ~= GameTooltip or not data then return end
        AddLines(tooltip, data.id)
    end)
elseif TooltipUtil and TooltipUtil.GetDisplayedSpell then
    local function Hook()
        local _, spellID = TooltipUtil.GetDisplayedSpell(GameTooltip)
        AddLines(GameTooltip, spellID)
    end
    for _, method in ipairs({ "SetSpellByID", "SetSpellBookItem", "SetAction" }) do
        if GameTooltip[method] then hooksecurefunc(GameTooltip, method, Hook) end
    end
end
