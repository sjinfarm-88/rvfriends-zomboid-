local G = dofile("tools/lua-tests/game.lua")
local MOD = "mods/Weapons/RVFMarz/42/media/lua/"

local function javaList(t)
    return { size = function() return #t end, get = function(_, i) return t[i + 1] end,
        contains = function(_, v) for _, x in ipairs(t) do if x == v then return true end end return false end }
end
local items, models = {}, {}
local function item(fullType, mountOn)
    local script = { params = {}, mountOn = mountOn or {} }
    function script:DoParam(line)
        self.params[#self.params + 1] = line
        local list = line:match("^MountOn = (.*)")
        if list then
            self.mountOn = {}
            for id in list:gmatch("[^;%s]+") do self.mountOn[#self.mountOn + 1] = id end
        end
    end
    items[fullType] = script
end
local function vector() return { set = function(self, x, y, z) self.x, self.y, self.z = x, y, z end } end
local function model(name, existing)
    local points = {}
    local script = {}
    function script:getAttachmentById(id) return points[id] end
    function script:addAttachment(point) points[point.id] = point; return point end
    function script:point(id) return points[id] end
    for _, id in ipairs(existing or {}) do points[id] = { id = id, offset = vector(), rotate = vector() } end
    for _, p in pairs(points) do
        p.getOffset = function(self) return self.offset end
        p.getRotate = function(self) return self.rotate end
    end
    models[name] = script
end
ModelAttachment = { new = function(id)
    local p = { id = id, offset = vector(), rotate = vector() }
    p.getOffset = function(self) return self.offset end
    p.getRotate = function(self) return self.rotate end
    return p
end }

item("MarzGuns.Picatinny_Rail_Up", { "MarzGuns.M16A1" })
item("MarzGuns.ReflexS2_Sight", { "MarzGuns.M16A1" })
item("MarzGuns.LR4X_Scope", { "MarzGuns.M16A1" })
item("MarzGuns.M16A1")
item("Base.GFF_CAR")
item("ServiceRifle.ServiceRifle")
item("Base.GFF_127Pistol")
model("Base.CAR"); model("Base.CARNoMag")
model("ServiceRifle.ServiceRifleModel", { "scope" })

function getScriptManager()
    return { getItem = function(_, n) return items[n] end, getModelScript = function(_, n) return models[n] end }
end
function instanceItem(fullType)
    local script = items[fullType]
    return script and { getMountOn = function() return javaList(script.mountOn) end }
end
local Universal = { Registry = {} }
function Universal.RegisterWeapon(gun, entries) Universal.Registry[gun] = entries end
local modules = { ["WeaponSystems/Utils/UniversalAttachment"] = Universal }
function require(name)
    if name == "RVFMarz/Guns" or name == "RVFMarz/Sights" or name == "GunworksUtils/itemAdjustments" then
        local file = ({ ["RVFMarz/Guns"] = MOD .. "shared/RVFMarz/Guns.lua", ["RVFMarz/Sights"] = MOD .. "shared/RVFMarz/Sights.lua",
            ["GunworksUtils/itemAdjustments"] = "tools/lua-tests/stand-ins/itemAdjustments.lua" })[name]
        modules[name] = modules[name] or dofile(file)
    end
    return modules[name]
end

dofile(MOD .. "shared/RVFMarz_Rails.lua")
G.fire("OnInitGlobalModData")
G.fire("OnGameStart")
local function has(list, v) for _, x in ipairs(list) do if x == v then return true end end return false end
local function count(list, prefix) local n = 0 for _, x in ipairs(list) do if x:find(prefix, 1, true) == 1 then n = n + 1 end end return n end

local rail = models["Base.CAR"]:point("rail_up")
G.check(rail ~= nil and rail.offset.y == 0.13 and rail.offset.z == 0.0581, "the CAR's model gets its rail point on the receiver")
G.same(models["Base.CARNoMag"]:point("scope").offset.z, 0.0581 + 0.002, "its no-magazine model too, optics just above the rail")
G.same(models["ServiceRifle.ServiceRifleModel"]:point("scope").offset.y, 0.055, "a scope point the model had moves onto the rail")
G.check(has(items["MarzGuns.Picatinny_Rail_Up"].mountOn, "Base.GFF_CAR"), "the Marz rail mounts on the CAR")
G.check(has(items["MarzGuns.ReflexS2_Sight"].mountOn, "ServiceRifle.ServiceRifle"), "a Marz red dot mounts on the Service Rifle")
G.check(has(items["MarzGuns.LR4X_Scope"].mountOn, "MarzGuns.M16A1"), "Marz's own guns stay on the list")
G.check(not has(items["MarzGuns.LR4X_Scope"].mountOn, "Base.GFF_127Pistol"), "a pistol gets no rifle optics")
G.same(count(items["Base.GFF_CAR"].params, "ModelWeaponPart = MarzGuns.Picatinny_Rail_Up"), 1, "the CAR draws the rail, once")
G.same(count(items["Base.GFF_CAR"].params, "ModelWeaponPart = MarzGuns.ReflexS2_Sight MarzGuns.ReflexS2_Sight scope scope"), 1,
    "and the red dot on its scope point")
G.same(Universal.Registry["Base.GFF_CAR"]["MarzGuns.Picatinny_Rail"][1], "MarzGuns.Picatinny_Rail_Up",
    "a loose Marz rail becomes the top rail on it")
G.check(G.logged("guns that now take Guns of Marz rails and optics: 2") == 1, "the log counts the two installed guns once")

PVADS = { Weapons = { ["Base.GFF_AK112"] = { rear = { 0, 0, 0 } } } }
function PVADS.RegisterWeaponProfile(fullType, def) PVADS.Weapons[fullType] = def end
for _, gun in ipairs({ "Base.GFF_AK112", "Gunsmithing.SharpsRifle", "BobrMinigun.Minigun", "HeavyOrdnance.RPG7" }) do
    items[gun] = items["Base.GFF_127Pistol"]
end
dofile(MOD .. "client/RVFMarz_Sights.lua")
G.same(PVADS.Weapons["Base.GFF_127Pistol"], nil, "a handgun is left to Recoil & ADS, which turns its model over")
G.same(PVADS.Weapons["Base.GFF_AK112"].rear[2], 0, "sights someone else already set are left alone")
G.same(PVADS.Weapons["Base.GFF_CAR"].family, "assault", "the CAR aims as an assault rifle")
G.same(PVADS.Weapons["Gunsmithing.Musket1855"], nil, "a gun that isn't installed gets nothing")
G.same(PVADS.Weapons["Gunsmithing.SharpsRifle"].relief, 0.20, "the Sharps rifle is held far enough away to see past its hammer")
G.same(PVADS.Weapons["BobrMinigun.Minigun"].noIrons, true, "the minigun has no sights to raise")
G.check(PVADS.Weapons["HeavyOrdnance.RPG7"].rear[1] < -0.01, "the RPG-7 aims through the sights left of its tube")
local sights = require("RVFMarz/Sights")
for gun, s in pairs(sights) do
    G.check(s.noIrons or (s.rear[3] > 0 and s.front[3] > 0), gun .. ": its model is the right way up")
    G.check(s.noIrons or (s.front[2] > s.rear[2] and math.abs(s.front[3] - s.rear[3]) < 0.012),
        gun .. ": front sight ahead of the rear, about level")
end
G.finish()
