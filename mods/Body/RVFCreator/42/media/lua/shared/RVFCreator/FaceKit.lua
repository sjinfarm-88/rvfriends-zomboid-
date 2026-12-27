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

FK.AGES = { "Thirties", "Forties", "Fifties", "Sixties", "Old" }
FK.FRECKLES = { "Light", "Some", "Lots" }
FK.MOLES = { "Cheek", "Lip", "ChinJaw" }
FK.SCARS = { "BrowCut", "CheekSlash", "LipSplit", "JawLine", "ClawMarks", "Burn" }
FK.STRENGTHS = { "Light", "Medium", "Bold" }
FK.MARKS = { "HighElfFiligree", "WoodElfVines", "DarkElfLines", "BrowDots" }
FK.AGE_TINTS = {
    { r = 0.72, g = 0.55, b = 0.47 }, { r = 0.64, g = 0.46, b = 0.37 }, { r = 0.52, g = 0.36, b = 0.27 },
    { r = 0.36, g = 0.23, b = 0.16 }, { r = 0.24, g = 0.15, b = 0.10 },
}
FK.RAISED_TINTS = {
    { r = 1, g = 0.86, b = 0.74 }, { r = 1, g = 0.8, b = 0.64 }, { r = 0.87, g = 0.64, b = 0.47 },
    { r = 0.64, g = 0.44, b = 0.32 }, { r = 0.46, g = 0.31, b = 0.24 },
}
FK.MOLE_TINT = { r = 0.32, g = 0.2, b = 0.14 }

FK.DETAILS = {
    { field = "age", item = "RVFFace_Age", max = #FK.AGES },
    { field = "freckles", item = "RVFFace_Freckles", max = #FK.FRECKLES, colour = "freckleColour", default = { r = 0.62, g = 0.38, b = 0.22 } },
    { field = "moles", item = "RVFFace_Moles", max = #FK.MOLES },
    { field = "scarA", item = "RVFFace_ScarA", max = #FK.SCARS, colour = "scarColour", default = { r = 0.85, g = 0.62, b = 0.58 } },
    { field = "scarB", item = "RVFFace_ScarB", max = #FK.SCARS, colour = "scarColour", default = { r = 0.85, g = 0.62, b = 0.58 } },
    { field = "shadow", item = "RVFFace_Shadow", max = #FK.STRENGTHS, colour = "shadowColour", default = { r = 0.45, g = 0.3, b = 0.35 } },
    { field = "liner", item = "RVFFace_Liner", max = #FK.STRENGTHS, colour = "linerColour", default = { r = 0.08, g = 0.06, b = 0.06 } },
    { field = "blush", item = "RVFFace_Blush", max = #FK.STRENGTHS, colour = "blushColour", default = { r = 0.85, g = 0.45, b = 0.45 } },
    { field = "lips", item = "RVFFace_Lips", max = #FK.STRENGTHS, colour = "lipsColour", default = { r = 0.6, g = 0.15, b = 0.18 } },
    { field = "mark", item = "RVFFace_Mark", max = #FK.MARKS, colour = "markColour", default = { r = 0.7, g = 0.5, b = 0.18 } },
    { field = "headEyes", item = "RVFFace_HeadEyes", max = 1, colour = "headEyesColour", default = FK.EYE_COLOURS[2] },
}

FK.ELVEN_TONES = { "HighElfMoon", "HighElfRose", "HighElfGold", "WoodElfFawn", "WoodElfOlive", "WoodElfCopper", "WoodElfBark",
    "DarkElfMoonpale", "DarkElfAsh", "DarkElfSlate", "DarkElfObsidian" }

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
    for _, d in ipairs(FK.DETAILS) do
        out[d.field] = index(look[d.field], d.max) or 0
        if d.colour then out[d.colour] = colour(look[d.colour]) end
    end
    out.freckleSpread = look.freckleSpread == 1 and 1 or 0
    return out
end

function FK.hasDetails(look)
    if not look then return false end
    for _, d in ipairs(FK.DETAILS) do
        if (look[d.field] or 0) > 0 then return true end
    end
    return false
end

function FK.isEmpty(look)
    return not look or (look.face == 0 and not FK.hasDetails(look))
end

local function detailTexture(look, d, female)
    local v = look[d.field]
    if d.field == "lips" and not female then return v - 1 + #FK.STRENGTHS end
    if d.field == "freckles" then return (v - 1) * 2 + (look.freckleSpread or 0) end
    return v - 1
end

local function detailTint(look, d, skin)
    if d.field == "age" then
        local c = skin.colour
        return c and { r = c.r * 0.68, g = c.g * 0.6, b = c.b * 0.58 } or FK.AGE_TINTS[skin.tone + 1] or FK.AGE_TINTS[1]
    end
    if d.field == "moles" then return FK.MOLE_TINT end
    return look[d.colour] or d.default
end

local function raisedTint(skin)
    local c = skin.colour
    return c and { r = math.min(1, c.r * 1.08), g = math.min(1, c.g * 1.08), b = math.min(1, c.b * 1.08) } or FK.RAISED_TINTS[skin.tone + 1] or FK.RAISED_TINTS[1]
end

function FK.toneOf(humanVisual)
    local i = humanVisual and humanVisual:getSkinTextureIndex() or 0
    return math.max(0, math.min(FK.TONES - 1, i))
end

function FK.hasOwnSkin(body)
    if not body then return false end
    return getScriptManager():getModelScript("RVFBodyModel_" .. body) ~= nil
end

function FK.wearsOwnSkin(humanVisual)
    local visuals = humanVisual:getBodyVisuals()
    for i = 0, visuals:size() - 1 do
        local visual = visuals:get(i)
        if visual:getItemType() == "RVFBodyModel.Body" then
            return FK.hasOwnSkin(tostring(visual:getAlternateModelName()):match("^([%w_]+)"))
        end
    end
    return false
end

function FK.skin(humanVisual, ownSkin, elvenTone)
    local skin = { tone = FK.toneOf(humanVisual), own = ownSkin == true }
    local toneColour = RVFBodyModel and RVFBodyModel.toneColour
    if skin.own and elvenTone and toneColour then
        local r, g, b = toneColour(elvenTone)
        if r then
            skin.colour = { r = r / 255, g = g / 255, b = b / 255 }
            for i, id in ipairs(FK.ELVEN_TONES) do
                if id == elvenTone then skin.elven = i end
            end
        end
    end
    return skin
end

function FK.wornSkin(humanVisual)
    local wornTone = RVFBodyModel and RVFBodyModel.wornTone
    return FK.skin(humanVisual, FK.wearsOwnSkin(humanVisual), wornTone and wornTone(humanVisual))
end

function FK.base(face, skin)
    local faces = #FK.FACES.M
    if skin.elven then return (2 * FK.TONES + skin.elven - 1) * faces + face - 1 end
    return (face - 1) * FK.TONES + skin.tone + (skin.own and faces * FK.TONES or 0)
end

FK.WHITE = { r = 1, g = 1, b = 1 }

function FK.pieces(look, female, skin)
    local out = {}
    if not look then return out end
    if look.face > 0 then
        table.insert(out, { type = FK.fullType("base", female), texture = FK.base(look.face, skin), tint = FK.WHITE })
        if look.eyeL then table.insert(out, { type = FK.fullType("eyeL", female), texture = look.face - 1, tint = look.eyeL }) end
        if look.eyeR then table.insert(out, { type = FK.fullType("eyeR", female), texture = look.face - 1, tint = look.eyeR }) end
        if look.brows > 0 then table.insert(out, { type = FK.fullType("brows", female), texture = look.brows - 1, tint = look.browColour or { r = 0.25, g = 0.18, b = 0.12 } }) end
    end
    if skin.own and look.face == 0 and (look.age or 0) > 0 then
        table.insert(out, { type = "RVFCreator.RVFFace_Relief", texture = look.age - 1, tint = raisedTint(skin) })
    end
    for _, d in ipairs(FK.DETAILS) do
        if (look[d.field] or 0) > 0 then
            table.insert(out, { type = "RVFCreator." .. d.item, texture = detailTexture(look, d, female), tint = detailTint(look, d, skin) })
        end
    end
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

function FK.dressDesc(desc, look, ownSkin, elvenTone)
    local worn = desc:getWornItems()
    for _, item in ipairs(FK.wornKitItems(worn)) do worn:remove(item) end
    for _, piece in ipairs(FK.pieces(look, desc:isFemale(), FK.skin(desc:getHumanVisual(), ownSkin, elvenTone))) do
        local item = FK.makeItem(piece)
        if item then desc:setWornItem(item:getBodyLocation(), item) end
    end
end

return FK
