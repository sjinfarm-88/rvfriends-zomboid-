require "Items/ProceduralDistributions"

local SETS = { "Soldier", "Guard" }
local PIECES = { "Helm", "Gorget", "Cuirass", "PauldronLeft", "VambraceLeft", "Gauntlets", "CuisseLeft", "GreaveLeft", "Boots", "Mail", "Kilt", "Robe", "Cape" }
local CHANCE = { MedievalWeapons = 0.8, StudioPropShelf = 0.15, CrateCostume = 0.08, Antiques = 0.04, PawnShopCases = 0.02 }

local function addLoot()
    local amount = SandboxVars and SandboxVars.RVFKingdoms and SandboxVars.RVFKingdoms.LootAmount or 1
    if amount <= 0 then return end
    for listName, chance in pairs(CHANCE) do
        local list = ProceduralDistributions.list[listName]
        if list and list.items then
            for _, set in ipairs(SETS) do
                for _, piece in ipairs(PIECES) do
                    local fullType = "RVFKingdoms." .. set .. piece
                    if getScriptManager():FindItem(fullType) then
                        table.insert(list.items, fullType)
                        table.insert(list.items, chance * amount / #SETS)
                    end
                end
            end
        else
            print("[RVFKingdoms] loot list not found: " .. listName)
        end
    end
end

Events.OnPreDistributionMerge.Add(addLoot)
