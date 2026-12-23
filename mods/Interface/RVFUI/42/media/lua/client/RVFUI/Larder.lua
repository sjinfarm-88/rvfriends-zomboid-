require "RVFUI/Core"
require "RVFUI/Health"

local UI = RVFUI
if UI.Larder then return end

-- What you can eat and drink from your bags and from what is near, by the game's own rules
local Larder = {}
UI.Larder = Larder

local KEEPS = 1000000000
local ROT_SPEED = { 1.7, 1.4, 1, 0.7, 0.4 }
local TOO_FULL = 3
local LARGEST_DRINK = 3
local OPEN_MS = 2000
local READY, OPENS, LATER = 1, 2, 3
local WATER = { Water = true, CarbonatedWater = true }

local opened = {}

local function recipeOf(item)
    local name = item:getOpeningRecipe()
    return name and getScriptManager():getCraftRecipe(name) or nil
end

local function opens(player, item, recipe)
    local logic = HandcraftLogic.new(player, nil, nil)
    logic:setContainers(ISInventoryPaneContextMenu.getContainers(player))
    logic:setRecipeFromContextClick(recipe, item)
    return logic:canPerformCurrentRecipe() == true
end

-- The same kind of can opens with the same tool, so one answer serves them all for a while
local function canOpen(player, item, recipe)
    local name, now = item:getOpeningRecipe(), getTimestampMs()
    local known = opened[name]
    if not known or now >= known.till then
        known = { yes = opens(player, item, recipe), till = now + OPEN_MS }
        opened[name] = known
    end
    return known.yes
end

local function daysLeft(item)
    if item:isFrozen() or item:getOffAgeMax() >= KEEPS then return nil end
    return (item:getOffAgeMax() - item:getAge()) / (ROT_SPEED[SandboxVars and SandboxVars.FoodRotSpeed] or 1)
end

function Larder.daysText(days)
    if not days then return "keeps" end
    if days < 1 then return "spoils today" end
    local whole = math.floor(days + 0.5)
    return whole <= 1 and "1 day left" or whole .. " days left"
end

local function knowsNutrition(player, item)
    return player:isRecipeActuallyKnown("Nutritionist") or item:isPackaged() and not player:hasTrait(CharacterTrait.ILLITERATE)
end

local function whole(v) return math.floor(math.abs(v) + 0.5) end

local function nutrition(player, item)
    if item:getCalories() == 0 or not knowsNutrition(player, item) then return "" end
    return whole(item:getCalories()) .. " kcal, " .. whole(item:getProteins()) .. " protein"
end

local function food(player, item)
    local script = item:getScriptItem()
    local recipe = recipeOf(item)
    if script:isCantEat() and not recipe or item:isSpice() or item:isBurnt() or item:isRotten() or player:isKnownPoison(item) then return nil end
    if item:isTainted() and SandboxVars and SandboxVars.EnableTaintedWaterText ~= false then return nil end
    local hunger, thirst = item:getHungerChange() * 100, item:getThirstChange() * 100
    if not recipe and hunger >= 0 and thirst >= 0 then return nil end
    local e = { item = item, rank = READY, days = daysLeft(item), verb = item:getCustomMenuOption() or "Eat", note = nutrition(player, item), stale = not item:isFresh() }
    e.keep = item:isFrozen() and "frozen" or Larder.daysText(e.days)
    if recipe then
        e.recipe = recipe
        e.rank = canOpen(player, item, recipe) and OPENS or LATER
        e.gives = e.rank == OPENS and "you can open it" or "needs something to open it"
        e.half = true
        return e
    end
    e.gives = hunger < 0 and "-" .. whole(hunger) .. " hunger" or "-" .. whole(thirst) .. " thirst"
    if hunger < 0 and thirst < -0.5 then e.gives = e.gives .. ", -" .. whole(thirst) .. " thirst" end
    if item:isbDangerousUncooked() and not item:isCooked() then e.rank, e.gives = LATER, "cook it first" end
    local base = math.abs(item:getBaseHunger() * 100)
    e.half = -hunger >= 2 and -hunger + 0.001 >= base / 2
    if e.note == "" and item:getUnhappyChange() > 0 then e.note = "tastes bad" end
    return e
end

local function drink(player, item, fluids)
    if fluids:isEmpty() or fluids:isTaintedStatusKnown() or fluids:isHiddenAmount() or fluids:getCapacity() > LARGEST_DRINK then return nil end
    local primary = fluids:getPrimaryFluid()
    local water = primary and WATER[primary:getFluidTypeString()] == true
    if not water and not (primary and primary:isCategory(FluidCategory.Beverage)) then return nil end
    local amount = fluids:getAmount()
    local e = { item = item, drink = true, water = water, rank = READY, amount = amount, verb = "Drink", keep = "", note = "", half = true,
        gives = string.format("%.1f l of ", amount) .. string.lower(primary:getTranslatedName()) }
    if item:isSealed() then
        e.recipe = recipeOf(item)
        e.rank = e.recipe and canOpen(player, item, e.recipe) and OPENS or LATER
        e.note = e.rank == OPENS and "you can open it" or "needs something to open it"
    end
    return e
end

function Larder.entry(player, item)
    if instanceof(item, "Food") then return food(player, item) end
    local fluids = item:getFluidContainer()
    return fluids and drink(player, item, fluids) or nil
end

local function soonest(a, b)
    if a.rank ~= b.rank then return a.rank < b.rank end
    local da, db = a.days or KEEPS, b.days or KEEPS
    if da ~= db then return da < db end
    if a.name ~= b.name then return a.name < b.name end
    return a.order < b.order
end

local function placeOf(container, player)
    if container:isInCharacterInventory(player) then return nil end
    local kind = container:getType()
    return (kind == "fridge" or kind == "freezer") and "in the " .. kind or kind == "floor" and "on the ground" or "near you"
end

function Larder.read(player)
    local foods, drinks, same, order = {}, {}, {}, 0
    local containers = ISInventoryPaneContextMenu.getContainers(player)
    for c = 0, containers:size() - 1 do
        local container = containers:get(c)
        local place, items = placeOf(container, player), container:getItems()
        for i = 0, items:size() - 1 do
            local e = Larder.entry(player, items:get(i))
            if e then
                e.name, e.place = e.item:getDisplayName(), place
                local key = table.concat({ e.name, e.keep, e.gives, e.rank, place or "" }, "|")
                if same[key] then
                    same[key].count = same[key].count + 1
                else
                    order = order + 1
                    e.count, e.order, same[key] = 1, order, e
                    local list = e.drink and drinks or foods
                    list[#list + 1] = e
                end
            end
        end
    end
    table.sort(foods, soonest)
    table.sort(drinks, soonest)
    return { foods = foods, drinks = drinks, full = player:getMoodles():getMoodleLevel(MoodleType.FOOD_EATEN) >= TOO_FULL }
end

-- Fills the places on the page: food first, but always something to drink, and drinks first for the thirsty
function Larder.pick(larder, places, thirsty)
    local out = {}
    local foods, drinks = larder.foods, larder.drinks
    local wet = math.min(#drinks, math.max(places - #foods, thirsty and 2 or 1))
    local dry = math.min(#foods, places - wet)
    local function add(list, n) for i = 1, n do out[#out + 1] = list[i] end end
    if thirsty then add(drinks, wet) end
    add(foods, dry)
    if not thirsty then add(drinks, wet) end
    return out
end

function Larder.usable(e, full) return e.rank ~= LATER and not full end

-- Water: as much as the thirst asks for, like the game's own menu
local function sip(player, e)
    if not e.water then return 1 end
    return math.min(1, math.max(0.1, player:getStats():get(CharacterStat.THIRST) * 2) / e.amount)
end

function Larder.use(player, e, half)
    if UI.Health.busy(player) then return false end
    local fresh = Larder.entry(player, e.item)
    if not fresh or fresh.rank == LATER then return false end
    if e.drink then
        ISInventoryPaneContextMenu.onDrinkFluid(e.item, half and 0.5 or sip(player, fresh), player, fresh.recipe, e.item)
    else
        ISInventoryPaneContextMenu.onEatItems({ e.item }, half and 0.5 or 1, player:getPlayerNum(), fresh.recipe, half and 50 or 100)
    end
    return true
end

return Larder
