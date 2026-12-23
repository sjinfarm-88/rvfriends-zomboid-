local LUA = "mods/Weapons/RVFGuns/42/media/lua/"
local failed = 0
local function check(what, ok)
    if not ok then failed = failed + 1 end
    print((ok and "ok    " or "FAIL  ") .. what)
end

local loaded, handlers = {}, {}
function require(name)
    if not name:find("^RVFGuns/") then return true end
    loaded[name] = loaded[name] or dofile(LUA .. "shared/" .. name .. ".lua")
    return loaded[name]
end
Events = setmetatable({}, { __index = function(_, event)
    return { Add = function(handler)
        handlers[event] = handlers[event] or {}
        table.insert(handlers[event], handler)
    end }
end })
function instanceof(object, class) return object ~= nil and object.class == class end
function getText(key) return "text of " .. key end
function getItemNameFromFullType(fullType) return "name of " .. fullType end

local function newList(...)
    local list = { ... }
    function list:size() return #self end
    function list:get(i) return self[i + 1] end
    function list:clear() for i = #self, 1, -1 do self[i] = nil end end
    function list:add(value) table.insert(self, value) end
    return list
end
ArrayList = { new = newList }

local function newPart(mountOn, tooltip)
    local part = { class = "WeaponPart", modData = {}, mountOn = mountOn, tooltip = tooltip }
    function part:getMountOn() return self.mountOn end
    function part:setMountOn(list) self.mountOn = list end
    function part:getModData() return self.modData end
    function part:getTooltip() return self.modData.Tooltip or self.tooltip end
    function part:setTooltip(text) self.modData.Tooltip, self.tooltip = text, text end
    return part
end

local parts = {
    ["Base.x4Scope"] = newPart(newList("Base.AssaultRifle", "OtherMod.Rifle", "RVFGuns.SKS")),
    ["Base.RecoilPad"] = newPart(newList()),
}
local function newGun(...)
    local models = newList(...)
    return { getModelWeaponPart = function() return models end }
end
parts["Base.RVFGunsRearGlass"], parts["Base.RVFGunsRearGlassColt"] = newGun("glass4", "glass8"), newGun("glassColt")
parts["RVFGuns.AR15"], parts["Base.HuntingRifle"] = newGun("scope", "dot"), newGun("pad", "scope", "scope")
local written = {}
function instanceItem(fullType) return parts[fullType] end
ScriptManager = { instance = { getItem = function(_, fullType)
    return parts[fullType] and { DoParam = function(_, line) written[fullType] = line end }
end } }

local Catalog, Parts = require("RVFGuns/Catalog"), require("RVFGuns/Parts")
local unknown = {}
for _, groups in pairs(Parts.fits) do
    for _, group in ipairs(groups) do
        for _, id in ipairs(group) do
            if not Catalog.of(Parts.fullType(id)) then table.insert(unknown, id) end
        end
    end
end
check("every gun named for a part exists " .. table.concat(unknown, " "), #unknown == 0)

local function boot() for _, handler in ipairs(handlers.OnGameBoot) do handler() end end
boot()
local line = written["Base.x4Scope"]
check("guns of the game and of other mods stay on the list", line:find("^MountOn = Base%.AssaultRifle;OtherMod%.Rifle;RVFGuns%.SKS;") ~= nil)
check("ours are added", line:find(";RVFGuns%.AR15;") ~= nil and line:find("RVFGuns%.M336") ~= nil)
check("and none stands there twice", select(2, line:gsub("RVFGuns%.SKS", "")) == 1)
check("a gun can be taken off a list", Parts.mountOn(newPart(newList("Base.A", "Base.B")), { { "SKS" } }, "Base.A") == "Base.B;RVFGuns.SKS")
check("a part that fits everything stays that way", written["Base.RecoilPad"] == nil)

local function models(fullType) return table.concat(parts[fullType]:getModelWeaponPart(), " ") end
check("sights get their rear glass", models("RVFGuns.AR15") == "scope dot glassColt")
check("a model stands there once", models("Base.HuntingRifle") == "pad scope glass4 glass8")
boot()
check("also after a second start", models("Base.HuntingRifle") == "pad scope glass4 glass8")

local drawn
ISToolTipInv = { render = function(self) drawn = { guns = self.item.mountOn, text = self.item:getTooltip() } end }
dofile(LUA .. "client/RVFGuns_PartTooltip.lua")
local scope = newPart(newList("A.One", "A.Two", "A.Three", "A.Four", "A.Five"), "Tooltip_Scope")
local guns = scope.mountOn
ISToolTipInv.render({ item = scope })
check("the tooltip breaks the guns into lines", drawn.guns:size() == 0 and drawn.text:find("name of A.One, name of A.Two, name of A.Three, \nname of A.Four, name of A.Five\ntext of Tooltip_Scope", 1, true) ~= nil)
check("and leaves the part as it was", scope.mountOn:size() == #guns and scope.mountOn:get(4) == "A.Five" and scope.tooltip == "Tooltip_Scope" and scope.modData.Tooltip == nil)
ISToolTipInv.render({ item = { class = "HandWeapon", getTooltip = function() return "gun" end } })
check("other items are drawn as always", drawn.text == "gun")

print(failed == 0 and "RVF Guns parts: all passed" or "RVF Guns parts: " .. failed .. " failed")
if failed > 0 then os.exit(1) end
