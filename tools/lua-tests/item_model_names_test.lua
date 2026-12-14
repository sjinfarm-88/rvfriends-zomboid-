local G = dofile("tools/lua-tests/game.lua")
local FIX = "installer/RVFriendsFixes/42/media/lua/shared/RVFriendsFixes_ItemModelNames.lua"

local function javaList(values)
    return { size = function() return #values end, get = function(_, index) return values[index + 1] end }
end

local models = {}
local function model(fullType)
    models[fullType] = { getScriptObjectFullType = function() return fullType end }
end

local function item(fullType, staticModel, worldStaticModel, ...)
    local entry = { static = staticModel, world = worldStaticModel, params = {}, bodies = { ... } }
    local pairsOfModAndBody = {}
    for _, body in ipairs(entry.bodies) do
        pairsOfModAndBody[#pairsOfModAndBody + 1] = "SomeMod"
        pairsOfModAndBody[#pairsOfModAndBody + 1] = body
    end
    function entry:getStaticModel() return self.static end
    function entry:getWorldStaticModel() return self.world end
    function entry:getLoadedScriptBodies() return javaList(pairsOfModAndBody) end
    function entry:getModuleName() return fullType:match("^([^.]+)") end
    function entry:getFullName() return fullType end
    function entry:DoParam(text)
        self.params[#self.params + 1] = text
        local key, value = text:match("^%s*(%S+)%s*=%s*(.-)%s*$")
        if key == "StaticModel" then self.static = value else self.world = value end
    end
    return entry
end

model("Base.FlashLight")
model("Base.FlashLightGround")
model("Base.WoodenSpoon")
model("Base.Gloves_Ground")

local torch = item("Base.Torch", "Base.null", "Base.null",
    "item Torch\n{\n    DisplayName = Flashlight,\n    StaticModel = FlashLight,\n    WorldStaticModel = FlashLightGround,\n}")
local spoon = item("SapphCooking.WoodenSpoon", nil, "Base.null",
    "item WoodenSpoon\n{\n    WorldStaticModel = WoodenSpoon,\n}")
local gloves = item("Base.Gloves_LeatherGloves", nil, "Base.null",
    "item Gloves_LeatherGloves\n{\n    WorldStaticModel = Gloves_Old,\n}",
    "item Gloves_LeatherGloves\n{\n    // WorldStaticModel = Gloves_Commented,\n    component FluidContainer\n    {\n        WorldStaticModel = Gloves_InABlock,\n    }\n    WorldStaticModel = Gloves_Ground,\n    WorldStaticModel = Gloves_NoComma\n}")
local hammer = item("Base.Hammer", "Base.Hammer", "Base.HammerGround",
    "item Hammer\n{\n    StaticModel = Hammer,\n}")
local lost = item("Base.Mystery", "Base.null", nil,
    "item Mystery\n{\n    StaticModel = NothingDefinesThis,\n}")

function getScriptManager()
    return {
        getAllItems = function() return javaList({ torch, spoon, gloves, hammer, lost }) end,
        getModelScript = function(_, name) return models[name] end,
    }
end

dofile(FIX)
G.same(torch.static, "Base.FlashLight", "an item left with Base.null gets the full name of the model its script names")
G.same(torch.world, "Base.FlashLightGround", "both of its model settings are repaired")
G.same(spoon.world, "Base.WoodenSpoon", "an item of another module gets the model the game reached for it")
G.same(gloves.world, "Base.Gloves_Ground", "the last value the game reads wins; a // line, a block's value and a value with no comma before } are not read")
G.same(#hammer.params, 0, "an item whose model the game found is left alone")
G.same(#lost.params, 0, "an item whose model nothing defines is left alone")
G.same(G.logged("[RVFriendsFixes] item model names restored: 4; not restored: Base.Mystery StaticModel"), 1,
    "the log says how many names came back and names the one that could not")

G.finish()
