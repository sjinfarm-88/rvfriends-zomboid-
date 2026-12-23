require "RVFUI/Core"
require "RVFUI/InventoryDraw"

local UI = RVFUI
local Draw = UI.InventoryDraw
local px = Draw.px
if UI.ItemCard then return end

local Card = {}
UI.ItemCard = Card

local PICTURE = 128
local COLUMN = 104

local function comparer(item, other)
    return function(label, get, shape, lowerIsBetter)
        return { label = label, value = get(item), other = other and get(other), shape = shape, lowerIsBetter = lowerIsBetter }
    end
end

local function weight(i) return i:getUnequippedWeight() end

local function weaponLines(item, other)
    local row = comparer(item, other)
    return {
        row("Damage", function(i) return (i:getMinDamage() + i:getMaxDamage()) / 2 end, "%.2f"),
        row("Range", function(i) return i:getMaxRange() end, "%.1f"),
        row("Critical", function(i) return i:getCriticalChance() end, "%.0f%%"),
        row("Weight", weight, "%.1f kg", true),
    }
end

local function clothingLines(item, other)
    local row = comparer(item, other)
    return {
        row("Bite", function(i) return i:getBiteDefense() end, "%.0f%%"),
        row("Scratch", function(i) return i:getScratchDefense() end, "%.0f%%"),
        row("Bullet", function(i) return i:getBulletDefense() end, "%.0f%%"),
        row("Warmth", function(i) return i:getInsulation() * 100 end, "%.0f%%"),
        row("Weight", weight, "%.1f kg", true),
    }
end

-- The same rule as the game's own tooltip: read off a package, or known by a nutritionist
function Card.knowsCalories(player, item)
    if player:hasTrait(CharacterTrait.NUTRITIONIST) or player:isRecipeActuallyKnown("Nutritionist") then return true end
    return item:isPackaged() and not player:hasTrait(CharacterTrait.ILLITERATE)
end

local function foodState(item)
    if item:isFrozen() then return "Frozen" end
    if item:isRotten() then return "Rotten" end
    if item:getOffAgeMax() >= 1000000 then return "Keeps" end
    return item:isFresh() and "Fresh" or "Stale"
end

local function foodLines(item, player)
    local row = comparer(item)
    local out = {
        row("Hunger", function(i) return i:getHungerChange() * 100 end, "%.0f"),
        row("Thirst", function(i) return i:getThirstChange() * 100 end, "%.0f"),
    }
    if Card.knowsCalories(player, item) then out[#out + 1] = row("Calories", function(i) return i:getCalories() end, "%.0f") end
    out[#out + 1] = { label = "State", words = foodState(item) }
    out[#out + 1] = row("Weight", weight, "%.1f kg")
    return out
end

local function bagLines(item, player)
    local row = comparer(item)
    return {
        row("Holds", function(i) return i:getEffectiveCapacity(player) end, "%.0f kg"),
        row("Lighter by", function(i) return i:getWeightReduction() end, "%.0f%%"),
        row("Weight", weight, "%.1f kg"),
    }
end

local function plainLines(item)
    local out = {}
    if item:getMaxAmmo() > 0 then out[1] = { label = "Rounds", words = item:getCurrentAmmoCount() .. " / " .. item:getMaxAmmo() } end
    out[#out + 1] = { label = "Weight", words = Draw.kilos(weight(item)) }
    return out
end

function Card.lines(item, other, player)
    if instanceof(item, "HandWeapon") then return weaponLines(item, other) end
    if instanceof(item, "InventoryContainer") then return bagLines(item, player) end
    if instanceof(item, "Clothing") then return clothingLines(item, other) end
    if instanceof(item, "Food") then return foodLines(item, player) end
    return plainLines(item)
end

function Card.rival(gear, item, player)
    if instanceof(item, "HandWeapon") then
        local held = player:getPrimaryHandItem()
        return held and held ~= item and instanceof(held, "HandWeapon") and held or nil
    end
    if not instanceof(item, "Clothing") then return nil end
    local slot = ViewpointUI.Inventory.Gear.slotForItem(item)
    for _, cell in ipairs(slot and gear.cells or {}) do
        local worn = cell.kind == "wear" and cell.slot == slot and gear:shown(cell)
        if worn and worn ~= item and instanceof(worn, "Clothing") then return worn end
    end
    return nil
end

local odd = {}

local function safeLines(item, other, player)
    local kind = item:getFullType()
    if not odd[kind] then
        local ok, result = pcall(Card.lines, item, other, player)
        if ok then return result end
        odd[kind] = true
        UI.log("item card: no details for " .. kind .. ": " .. tostring(result))
    end
    return { { label = "Weight", words = Draw.kilos(weight(item)) } }
end

local function drawLine(ui, line, x, y, w, C)
    local small, medium = UIFont.Small, UIFont.Medium
    Draw.text(ui, line.label, x, y, C.dim, small)
    y = y + Draw.high(small)
    Draw.text(ui, line.words or string.format(line.shape, line.value), x, y, C.text, medium)
    local gain = line.other and line.value - line.other
    if not gain or math.abs(gain) <= 0.005 then return end
    local better = (gain > 0) ~= (line.lowerIsBetter == true)
    Draw.text(ui, (gain > 0 and "+" or "") .. string.format(line.shape, gain), x, y + Draw.high(medium), better and C.good or C.danger, small)
end

function Card.draw(ui, r, item, gear, player)
    local C = ViewpointUI.UI.Theme.color
    local small, medium, large = UIFont.Small, UIFont.Medium, UIFont.Large
    Draw.round(ui, r.x, r.y, r.w, r.h, 0.9, C.panelHi)
    ui:drawRect(r.x + px(8), r.y, r.w - px(16), 1, 0.5, C.accent.r, C.accent.g, C.accent.b)
    if not item then
        Draw.text(ui, "Point at an item to see it here", r.x + px(16), r.y + px(14), C.off, medium)
        return
    end
    local side, pad = r.h - px(28), px(14)
    local chip = Draw.chipOf(item)
    Draw.round(ui, r.x + pad, r.y + pad, side, side, 0.9, C.panel)
    Draw.art(ui, "glow", r.x + pad, r.y + pad, side, side, 0.45, chip and Draw.STRIPS[chip.id] or C.dim)
    local icon = math.min(PICTURE, side - px(8))
    ui:drawItemIcon(item, r.x + pad + (side - icon) / 2, r.y + pad + (side - icon) / 2, 1, icon, icon)
    local x, y = r.x + px(28) + side, r.y + px(10)
    Draw.text(ui, Draw.fit(item:getDisplayName(), r.x + r.w - x - pad, large), x, y, C.text, large)
    y = y + Draw.high(large)
    local other = Card.rival(gear, item, player)
    local kind = chip and ViewpointUI.Text[chip.text] or "Item"
    Draw.text(ui, kind .. (other and "   against  " .. other:getDisplayName() or ""), x, y, C.accent, small)
    y = y + Draw.high(small) + px(8)
    local fill = ViewpointUI.Inventory.Model.barOf(item)
    if fill then
        Draw.bar(ui, x, y, px(150), px(5), fill)
        Draw.text(ui, math.floor(fill * 100 + 0.5) .. "%", x + px(158), y - px(6), C.text, small)
    end
    y = y + px(14)
    local w = math.min(px(COLUMN), math.floor((r.x + r.w - x - pad) / 5))
    local lines = safeLines(item, other, player)
    for i, line in ipairs(lines) do drawLine(ui, line, x + (i - 1) * w, y, w, C) end
    Card.linesEnd = { x = x + #lines * w, y = y + Draw.high(small) * (other and 2 or 1) + Draw.high(medium) }
end

return Card
