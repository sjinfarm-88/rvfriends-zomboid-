RVFCreator = RVFCreator or {}
local FK = {}
RVFCreator.FaceKit = FK

FK.KEY = "RVFFace"
FK.TONES = 5
FK.FACES = {
    M = { "Steady", "Narrow", "Broad", "Hawk", "Soft", "Hooded", "Weathered", "Youthful" },
    F = { "Steady", "Almond", "Round", "Strong", "Hooded", "Full", "Sharp", "Weathered" },
}
FK.BROWS = { "Straight", "Arched", "Thick", "Thin", "Soft", "Angry", "Worried", "Bushy", "Groomed", "Sparse" }
FK.EYE_COLOURS = {
    { id = "darkbrown", r = 0.30, g = 0.18, b = 0.10 },
    { id = "brown", r = 0.50, g = 0.31, b = 0.16 },
    { id = "hazel", r = 0.56, g = 0.47, b = 0.24 },
    { id = "amber", r = 0.80, g = 0.55, b = 0.18 },
    { id = "green", r = 0.36, g = 0.58, b = 0.30 },
    { id = "grey", r = 0.58, g = 0.62, b = 0.66 },
    { id = "blue", r = 0.32, g = 0.52, b = 0.82 },
    { id = "lightblue", r = 0.56, g = 0.76, b = 0.94 },
    { id = "teal", r = 0.20, g = 0.70, b = 0.66 },
    { id = "violet", r = 0.52, g = 0.38, b = 0.78 },
}
FK.LAYERS = { base = "RVFFace_Base_", eyeL = "RVFFace_EyeL_", eyeR = "RVFFace_EyeR_", brows = "RVFFace_Brows_" }

local function sex(female)
    return female and "F" or "M"
end

function FK.fullType(layer, female)
    return "RVFCreator." .. FK.LAYERS[layer] .. sex(female)
end

function FK.isKitItem(fullType)
    return type(fullType) == "string" and fullType:find("^RVFCreator%.RVFFace_") ~= nil
end

local function colour(c)
    if type(c) ~= "table" then return nil end
    local out = {}
    for _, k in ipairs({ "r", "g", "b" }) do
        local v = tonumber(c[k])
        if not v or v < 0 or v > 1 then return nil end
        out[k] = v
    end
    return out
end

local function index(v, max)
    v = tonumber(v)
    if not v or v ~= math.floor(v) or v < 0 or v > max then return nil end
    return v
end

function FK.clean(look)
    if type(look) ~= "table" then return nil end
    local face = index(look.face, #FK.FACES.M)
    if face == nil then return nil end
    local out = { face = face, brows = index(look.brows, #FK.BROWS) or 0 }
    out.eyeL = colour(look.eyeL)
    out.eyeR = colour(look.eyeR) or out.eyeL
    out.browColour = colour(look.browColour)
    return out
end

function FK.toneOf(humanVisual)
    local i = humanVisual and humanVisual:getSkinTextureIndex() or 0
    return math.max(0, math.min(FK.TONES - 1, i))
end

function FK.pieces(look, female, tone)
    local out = {}
    if not look or look.face == 0 then return out end
    table.insert(out, { type = FK.fullType("base", female), texture = (look.face - 1) * FK.TONES + tone })
    if look.eyeL then table.insert(out, { type = FK.fullType("eyeL", female), texture = look.face - 1, tint = look.eyeL }) end
    if look.eyeR then table.insert(out, { type = FK.fullType("eyeR", female), texture = look.face - 1, tint = look.eyeR }) end
    if look.brows > 0 then table.insert(out, { type = FK.fullType("brows", female), texture = look.brows - 1, tint = look.browColour or { r = 0.25, g = 0.18, b = 0.12 } }) end
    return out
end

function FK.makeItem(piece)
    local item = instanceItem(piece.type)
    if not item then return nil end
    local visual = item:getVisual()
    if visual then
        visual:setBaseTexture(piece.texture)
        visual:setTextureChoice(piece.texture)
        if piece.tint then visual:setTint(ImmutableColor.new(piece.tint.r, piece.tint.g, piece.tint.b, 1)) end
    end
    if item.synchWithVisual then item:synchWithVisual() end
    return item
end

function FK.wornKitItems(wornItems)
    local out = {}
    for i = 0, wornItems:size() - 1 do
        local item = wornItems:getItemByIndex(i)
        if item and FK.isKitItem(item:getFullType()) then table.insert(out, item) end
    end
    return out
end

function FK.dressDesc(desc, look)
    local worn = desc:getWornItems()
    for _, item in ipairs(FK.wornKitItems(worn)) do worn:remove(item) end
    for _, piece in ipairs(FK.pieces(look, desc:isFemale(), FK.toneOf(desc:getHumanVisual()))) do
        local item = FK.makeItem(piece)
        if item then desc:setWornItem(item:getBodyLocation(), item) end
    end
end

return FK
