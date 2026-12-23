if isClient() then return end
require "RVFHandheld/Records"
require "RVFHandheld/Combat"
require "Vehicles/Vehicles"

local H = RVFHandheld
local Server = H.Server

local FINDER_RANGE = 120
local SHARED_SWING_RANGE = 8
local POCKET_ITEMS = { "Base.Money", "Base.Money", "Base.CigaretteSingle", "Base.CigaretteSingle", "Base.Gum", "Base.Matches", "Base.Lighter",
    "Base.Pills", "Base.Battery", "Base.Bandaid", "Base.PenLight", "Base.Peppermint", "Base.Locket", "Base.Pocketwatch" }
local LARDER_ITEMS = { "Base.WildEggs", "Base.Comfrey", "Base.Plantain", "Base.CommonMallow", "Base.LemonGrass", "Base.BlackSage",
    "Base.Ginseng", "Base.WildGarlic2", "Base.CarrotSeed", "Base.TomatoSeed", "Base.PotatoSeed", "Base.CabbageSeed" }

local function rolls(chance)
    return chance > 0 and ZombRand(10000) < chance * 10000
end

local function oneOf(list)
    return list[ZombRand(#list) + 1]
end

local function finderNear(square)
    local finder, best = nil, FINDER_RANGE
    for _, player in ipairs(H.livingPlayers()) do
        local distance = math.max(math.abs(player:getX() - square:getX()), math.abs(player:getY() - square:getY()))
        if distance < best then finder, best = player, distance end
    end
    return finder
end

local function canDouble(item)
    return not (instanceof(item, "InventoryContainer") or instanceof(item, "Key") or instanceof(item, "Moveable"))
end

local function addMore(container, bonuses)
    local items, extra = container:getItems(), {}
    for i = 0, items:size() - 1 do
        local item = items:get(i)
        local chance = bonuses.loot or 0
        if item:getDisplayCategory() == "Ammo" then chance = chance + (bonuses.ammoFind or 0) end
        if canDouble(item) and rolls(chance) then extra[#extra + 1] = item:getFullType() end
    end
    for _, fullType in ipairs(extra) do container:AddItem(fullType) end
end

local function onFillContainer(roomName, _, container)
    if not instanceof(container, "ItemContainer") then return end
    local square = container:getSourceGrid() or (container:getParent() and container:getParent():getSquare())
    local finder = square and finderNear(square)
    if not finder then return end
    local bonuses = H.bonusesOf(finder)
    if roomName == "Zombie" then
        if rolls(bonuses.pockets or 0) then container:AddItem(oneOf(POCKET_ITEMS)) end
        addMore(container, { ammoFind = bonuses.ammoFind })
    else
        addMore(container, bonuses)
    end
end

local function give(player, fullType)
    local item = player:getInventory():AddItem(fullType)
    if item and isServer() then sendAddItemToContainer(player:getInventory(), item) end
end

local addOrDropItems = forageSystem.addOrDropItems
function forageSystem.addOrDropItems(character, inventory, items)
    local found = {}
    for i = 0, items:size() - 1 do found[i + 1] = items:get(i):getFullType() end
    local result = addOrDropItems(character, inventory, items)
    local bonuses = H.bonusesOf(character)
    for _, fullType in ipairs(found) do
        if rolls(bonuses.forage or 0) then give(character, fullType) end
    end
    if #found > 0 and rolls(bonuses.larder or 0) then give(character, oneOf(LARDER_ITEMS)) end
    return result
end

local getScrapItemsList = ISMoveableSpriteProps.getScrapItemsList
function ISMoveableSpriteProps:getScrapItemsList(character, returnItemsStatic)
    local list = getScrapItemsList(self, character, returnItemsStatic)
    local bonus = character and H.bonus(character, "salvage") or 0
    if list and list.usable and bonus > 0 then
        for i = 1, #list.usable do
            if rolls(bonus) then table.insert(list.usable, list.usable[i]) end
        end
    end
    return list
end

local animEvent = ISChopTreeAction.animEvent
function ISChopTreeAction:animEvent(event, parameter)
    local bonus = event == "ChopTree" and self.axe and H.bonus(self.character, "chop") or 0
    if bonus > 0 then
        local extra = math.floor(self.axe:getTreeDamage() * bonus)
        self.tree:setHealth(math.max(1, self.tree:getHealth() - extra))
    end
    return animEvent(self, event, parameter)
end

local burnFuel = Vehicles.Update.GasTank
function Vehicles.Update.GasTank(vehicle, part, elapsedMinutes)
    local driver = vehicle:getDriver()
    local saving = driver and H.bonus(driver, "fuel") or 0
    if saving <= 0 then return burnFuel(vehicle, part, elapsedMinutes) end
    local before = part:getContainerContentAmount()
    burnFuel(vehicle, part, elapsedMinutes)
    local burned = before - part:getContainerContentAmount()
    if burned > 0 then part:setContainerContentAmount(before - burned * (1 - saving), false, true) end
end

local checkMultiplier, completeReading = ISReadABook.checkMultiplier, ISReadABook.complete

local function withBookBonus(action, read)
    local bonuses, plain = H.bonusesOf(action.character), action.maxMultiplier
    if plain then action.maxMultiplier = plain * (1 + (bonuses.books or 0)) * (bonuses.openMind and 0.5 or 1) end
    local result = read(action)
    action.maxMultiplier = plain
    return result
end

ISReadABook.checkMultiplier = function(action) return withBookBonus(action, checkMultiplier) end
function ISReadABook:complete() return withBookBonus(self, completeReading) end

local function swingSaving(player)
    local saving = H.bonus(player, "swing")
    for _, other in ipairs(H.livingPlayers()) do
        if other ~= player and H.bonus(other, "shareSwing") > 0 and other:DistTo(player) <= SHARED_SWING_RANGE then
            saving = math.max(saving, H.bonus(other, "swing"))
        end
    end
    return saving
end

local swings = {}

local function beforeSwing(attacker, _, weapon)
    if not instanceof(attacker, "IsoPlayer") or not weapon or weapon:isRanged() then return end
    swings[H.nameOf(attacker)] = attacker:getStats():get(CharacterStat.ENDURANCE)
end

local function afterSwing(attacker)
    if not instanceof(attacker, "IsoPlayer") then return end
    local before = swings[H.nameOf(attacker)]
    swings[H.nameOf(attacker)] = nil
    local spent = before and before - attacker:getStats():get(CharacterStat.ENDURANCE) or 0
    local saving = spent > 0 and swingSaving(attacker) or 0
    if saving ~= 0 then Server.addStat(attacker, "ENDURANCE", spent * saving) end
end

Events.OnFillContainer.Add(onFillContainer)
Events.OnWeaponHitCharacter.Add(beforeSwing)
Events.OnWeaponHitXp.Add(afterSwing)
