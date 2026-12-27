require "RVFHandheld/PageKit"

local H = RVFHandheld
local Draw, Glass, Pages, Me = H.Draw, H.Glass, H.Pages, H.Me
local C = Glass.color

local BLOCKS = 16
local SUPPLIES = { { id = "bandages", icon = "want-bandages", types = { "Base.Bandage", "Base.AlcoholBandage", "Base.RippedSheets", "Base.AlcoholRippedSheets" } },
    { id = "sutures", icon = "want-stitches", types = { "Base.SutureNeedle", "Base.SutureNeedleHolder" } }, { id = "painkillers", icon = "want-antibiotics", types = { "Base.Pills" } },
    { id = "germs", icon = "want-germs", types = { "Base.Disinfectant", "Base.AlcoholWipes" } }, { id = "antibiotics", icon = "want-antibiotics", types = { "Base.Antibiotics" } },
    { id = "splints", icon = "want-lumber", types = { "Base.Splint" } } }

local FIGURE_W, FIGURE_H = 512, 1024
local SPOTS = { Head = { 256, 85 }, Neck = { 256, 165 }, Torso_Upper = { 256, 240 }, Torso_Lower = { 256, 385 }, Groin = { 256, 500 }, UpperArm_L = { 343, 260 }, UpperArm_R = { 169, 260 },
    ForeArm_L = { 380, 425 }, ForeArm_R = { 130, 425 }, Hand_L = { 388, 555 }, Hand_R = { 124, 555 }, UpperLeg_L = { 326, 620 }, UpperLeg_R = { 188, 620 }, LowerLeg_L = { 320, 850 }, LowerLeg_R = { 190, 850 },
    Foot_L = { 325, 980 }, Foot_R = { 187, 980 } }

local pictures = {}

local function drawFigure(panel, x, y, w, h)
    local name = panel.player:isFemale() and "f" or "m"
    pictures[name] = pictures[name] or getTexture("media/ui/RVFHandheld/figure-" .. name .. ".png")
    if not pictures[name] then return end
    local left, top, wide, high = Glass.real(panel, x, y, w, h)
    panel:drawTextureScaled(pictures[name], left, top, wide, high, 1, 1, 1, 1)
end

local function sideOf(part)
    local spot = SPOTS[part]
    return spot and spot[1] > FIGURE_W / 2 and "right" or "left"
end

local LABEL_STEP, LABEL_W = 78, 190

local function drawWounds(wounds)
    return function(panel, x, y, w, h)
        local k = (h - 6) / FIGURE_H
        local wide = FIGURE_W * k
        local left, top, taken = x + (w - wide) / 2, y + 3, { left = -math.huge, right = -math.huge }
        drawFigure(panel, left, top, wide, h - 6)
        local shown = {}
        for i, wound in ipairs(wounds) do shown[i] = wound end
        table.sort(shown, function(a, b) return (SPOTS[a.part] or SPOTS.Torso_Upper)[2] < (SPOTS[b.part] or SPOTS.Torso_Upper)[2] end)
        for _, wound in ipairs(shown) do
            local spot, side = SPOTS[wound.part] or SPOTS.Torso_Upper, sideOf(wound.part)
            local cx, cy = left + spot[1] * k, top + spot[2] * k
            local at = math.max(cy - 32, taken[side] + LABEL_STEP)
            Glass.disc(panel, cx, cy, 13, C.ink)
            Glass.disc(panel, cx, cy, 10, wound.isBandaged and C.high or C.bad)
            if at + 60 <= y + h then
                taken[side] = at
                local edge = side == "right" and x + w - LABEL_W or x + LABEL_W
                Glass.line(panel, cx, cy, edge, at + 30, 2, C.ink)
                Glass.text(panel, "head", 23, wound.name:upper(), side == "right" and edge + 6 or edge - 6, at, C.ink, side == "left" and "right" or nil, LABEL_W - 10)
                Glass.text(panel, "body", 21, H.text("wound_" .. wound.id):upper(), side == "right" and edge + 6 or edge - 6, at + 30, wound.isUrgent and C.bad or C.high, side == "left" and "right" or nil, LABEL_W - 10)
            end
        end
        if #wounds == 0 then Glass.text(panel, "head", 25, H.text("AllWell"), x + w - 10, y, C.good, "right") end
    end
end

local WOUND_ICONS = { bleeding = "blood", bullet = "want-shells", glass = "glass", deep = "want-stitches", bite = "danger", dirty = "want-bandages", infected = "want-germs", fracture = "bone", burn = "burn", cut = "cut", scratch = "cut",
    sore = "need-wind" }

local function rows(wounds)
    local out = {}
    for i, wound in ipairs(wounds) do
        out[i] = { icon = WOUND_ICONS[wound.id], iconInk = wound.isUrgent and C.bad or nil, name = wound.name:upper(), note = H.text("wound_" .. wound.id):upper(), state = H.text("cure_" .. wound.id),
            stateInk = wound.isUrgent and C.bad or C.high, isOn = i == 1 }
    end
    return out
end

local function supplies(player)
    local out, bag = {}, player:getInventory()
    for i, supply in ipairs(SUPPLIES) do
        local count = 0
        for _, fullType in ipairs(supply.types) do count = count + bag:getItemCountRecurse(fullType) end
        out[i] = { icon = supply.icon, name = H.text("supply_" .. supply.id), note = tostring(count), ink = count == 0 and C.line or nil, count = count }
    end
    return out
end

local function openHealth(panel)
    return function()
        local info = getPlayerInfoPanel(panel.player:getPlayerNum())
        if panel.onClose then panel.onClose() end
        if info then info:toggleView(xpSystemText.health) end
    end
end

local function base(panel, draw)
    local wounds = Me.wounds(panel.player)
    local side = supplies(panel.player)
    return { note = H.text("PulseIs", tostring(Me.pulse(panel.player))), rows = rows(wounds), sideTitle = H.text("YouHave"), side = { side[1], side[2], side[3], side[4] },
        actions = { { text = H.text("TreatThem"), run = openHealth(panel) }, { text = H.text("SeeNeeds"), run = function() panel:showTab("needs") end } }, draw = draw(wounds) }
end

local function drawNeeds()
    return function(panel, x, y, w, h)
        local needs = Me.needs(panel.player)
        local step = h / #needs
        for i, need in ipairs(needs) do
            local top, ink = y + (i - 1) * step, Pages.shareInk(need.share)
            Glass.icon(panel, need.icon, x + 30, top + step / 2, 48, ink)
            Glass.text(panel, "head", 25, H.text("need_" .. need.id), x + 72, top + step / 2 - 40, C.ink)
            Glass.text(panel, "head", 25, math.floor(need.share * 100 + 0.5) .. " %", x + w, top + step / 2 - 40, ink, "right")
            Glass.blocks(panel, x + 72, top + step / 2 + 2, w - 72, 20, BLOCKS, need.share, ink)
        end
    end
end

local function drawSupplies(player)
    return function(panel, x, y, w, h)
        local lines = {}
        for i, supply in ipairs(supplies(player)) do lines[i] = { icon = supply.icon, left = supply.name, right = supply.note, ink = supply.count > 0 and C.good or C.bad } end
        Pages.drawLines(H.text("Medicine"), lines, "")(panel, x, y, w, h)
    end
end

local function drawClothes(player)
    local lines, worn = {}, player:getWornItems()
    for i = 0, worn:size() - 1 do
        local item = worn:get(i):getItem()
        if instanceof(item, "Clothing") and not item:isHidden() then
            local share = item:getCondition() / math.max(1, item:getConditionMax())
            lines[#lines + 1] = { icon = "tab-card", left = item:getDisplayName(), right = math.floor(share * 100) .. " %", ink = Pages.shareInk(share) }
        end
    end
    return Pages.drawLines(H.text("Wearing"), lines, H.text("WearingNothing"))
end

Pages.add("body", { icon = "page-body", keys = {
    { id = "wounds", view = function(panel) return base(panel, drawWounds) end }, { id = "needs", view = function(panel) return base(panel, drawNeeds) end },
    { id = "medicine", view = function(panel) return base(panel, function() return drawSupplies(panel.player) end) end },
    { id = "clothes", view = function(panel) return base(panel, function() return drawClothes(panel.player) end) end }, { id = "organs", later = "organs", icon = "organs" },
    { id = "treatall", later = "treatall", icon = "want-bandages" }, { id = "history", later = "history", icon = "log" }, { id = "slips", later = "slips", icon = "print" } } })
