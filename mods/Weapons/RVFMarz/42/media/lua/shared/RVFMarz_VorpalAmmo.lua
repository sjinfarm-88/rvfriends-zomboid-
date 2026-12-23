-- Vorpally Sauced puts a perk gun's damage back to its plain-ammo value on every equip, dropping a special round's
-- bonus; Gunworks now re-applies right after, and Vorpally's own Gunworks layer adds the perks on top of the round.
local okFactory, StatsFactory = pcall(require, "WeaponSystems/Utils/StatsFactory")
if not okFactory or type(StatsFactory) ~= "table" or not StatsFactory.ReapplyAllModifiers then return end

local PERK_ONLY_STATS = { "SoundRadius", "ConditionLowerChanceOneIn" }
local perkFactors = {}

local function vorpallyLayerRegistered()
    for _, layer in ipairs(StatsFactory.ModifierLayers or {}) do
        if layer.id == "VorpallySauced" then return true end
    end
    return false
end

local function rememberPerkFactors(weapon)
    local base = StatsFactory.GetBaseStatsWithAttachments(weapon)
    local factors = {}
    for _, name in ipairs(PERK_ONLY_STATS) do
        local stat = StatsFactory.Registry[name]
        if stat then
            local plain, withPerk = base[stat.get](base), weapon[stat.get](weapon)
            if plain and withPerk and plain > 0 and withPerk ~= plain then
                factors[name] = { factor = withPerk / plain, last = withPerk }
            end
        end
    end
    perkFactors[weapon:getID()] = not table.isempty(factors) and factors or nil
end

local function putPerkFactorsBack(weapon)
    local factors = weapon and weapon.getID and perkFactors[weapon:getID()]
    if not factors then return end
    for name, perk in pairs(factors) do
        local stat = StatsFactory.Registry[name]
        local now = weapon[stat.get](weapon)
        if now ~= perk.last then
            perk.last = math.floor(now * perk.factor + 0.5)
            weapon[stat.set](weapon, perk.last)
        end
    end
end

local function forgetGunsPutAway()
    local inHands = {}
    for i = 0, getNumActivePlayers() - 1 do
        local player = getSpecificPlayer(i)
        if player then
            local primary, secondary = player:getPrimaryHandItem(), player:getSecondaryHandItem()
            if primary then inHands[primary:getID()] = true end
            if secondary then inHands[secondary:getID()] = true end
        end
    end
    for id in pairs(perkFactors) do
        if not inHands[id] then perkFactors[id] = nil end
    end
end

local wrapped = false
local function followVorpally()
    local StatModifiers = VorpallySauced and VorpallySauced.StatModifiers
    if wrapped or type(StatModifiers) ~= "table" or type(StatModifiers.reapplyUpgrades) ~= "function" then return end
    wrapped = true
    local reapplyUpgrades = StatModifiers.reapplyUpgrades
    StatModifiers.reapplyUpgrades = function(weapon)
        local result = reapplyUpgrades(weapon)
        if instanceof(weapon, "HandWeapon") and weapon:isRanged() and vorpallyLayerRegistered() then
            rememberPerkFactors(weapon)
            StatsFactory.ReapplyAllModifiers(weapon)
        end
        return result
    end
    if StatsFactory.RegisterRestoreHandler then
        StatsFactory.RegisterRestoreHandler("RVFMarz_VorpallyPerks", putPerkFactorsBack)
    end
    print("[RVFMarz] special rounds keep their bonus on Vorpally Sauced perk guns")
end

followVorpally()
Events.OnGameBoot.Add(followVorpally)
Events.OnGameStart.Add(followVorpally)
Events.OnEquipPrimary.Add(forgetGunsPutAway)
Events.OnEquipSecondary.Add(forgetGunsPutAway)
