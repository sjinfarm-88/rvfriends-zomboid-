local G = dofile("tools/lua-tests/game.lua")
local ROOT = "mods/Body/RVFCreator/42/media/lua/client/"
local SHARED = "mods/Body/RVFCreator/42/media/lua/shared/"
local SERVER = "mods/Body/RVFCreator/42/media/lua/server/"

local SPNCC = {}
local FM = {}
local loaded = {}
function require(name)
    if name == "CharacterCustomisation/SPNCC_Data" then return SPNCC end
    if name == "CharacterCustomisation/FaceManager/Main" then return FM end
    if loaded[name] then return end
    loaded[name] = true
    if name:find("^RVFCreator/") then
        local f = io.open(ROOT .. name .. ".lua")
        if f then f:close(); dofile(ROOT .. name .. ".lua") else dofile(SHARED .. name .. ".lua") end
    end
end

local Base = {}
Base.__index = Base
function Base:derive(name)
    local cls = setmetatable({}, self)
    cls.__index = cls
    cls.Type = name
    return cls
end
function Base.new(cls, x, y, w, h)
    local o = setmetatable({}, cls)
    o.x, o.y, o.width, o.height, o.visible, o.children = x or 0, y or 0, w or 0, h or 0, true, {}
    return o
end
function Base:initialise() end
function Base:instantiate() self.javaObject = {}; if self.createChildren then self:createChildren() end end
function Base:addChild(c) if not c.javaObject then c:instantiate() end table.insert(self.children, c) end
function Base:addToUIManager() G.count("shown") end
function Base:removeFromUIManager() G.count("removed") end
function Base:setAlwaysOnTop() end
function Base:setWantKeyEvents() end
function Base:setVisible(v) self.visible = v end
function Base:getMouseX() return G.mouseX or 0 end
function Base:getMouseY() return G.mouseY or 0 end
function Base:update() end
function Base:onMouseDown() return false end
for _, f in ipairs({ "drawRect", "drawRectBorder", "drawTextureScaledAspect", "setStencilRect", "clearStencilRect" }) do Base[f] = function() end end
function Base:drawText(t) G.drawn = (G.drawn or "") .. "|" .. t end
Base.drawTextRight = Base.drawText
Base.drawTextCentre = Base.drawText
ISPanel = Base:derive("ISPanel")
ISUI3DModel = Base:derive("ISUI3DModel")
local preview = {}
for _, f in ipairs({ "setState", "setIsometric", "setDoRandomExtAnimations", "setZoom", "setYOffset", "setX", "setY", "setWidth", "setHeight" }) do ISUI3DModel[f] = function() end end
function ISUI3DModel:setDirection(d) self.dir = d end
function ISUI3DModel:getDirection() return self.dir end
function ISUI3DModel:setSurvivorDesc(d) G.count("preview"); preview.desc = d end
IsoDirections = { S = { RotLeft = function(s) return s end, RotRight = function(s) return s end } }

UIFont = { Small = "S", Medium = "M", Large = "L" }
Keyboard = { KEY_ESCAPE = 1 }
function getTextManager() return { getFontHeight = function() return 14 end, MeasureStringX = function(_, _, t) return #t * 7 end } end
local now = 1000
function getTimestampMs() return now end
function getTextOrNull() return nil end
function getSoundManager() return { playUISound = function() end } end
function getCore() return { getScreenWidth = function() return 1920 end, getScreenHeight = function() return 1080 end } end
ItemTag = { SCISSORS = "scissors", RAZOR = "razor" }
ImmutableColor = { new = function(r, g, b) return { r = r, g = g, b = b, getRedFloat = function() return r end, getGreenFloat = function() return g end, getBlueFloat = function() return b end } end }
function getAllHairStyles() return G.list({ "", "Short", "Long", "Hidden" }) end
function getAllBeardStyles() return G.list({ "", "Full" }) end
function getHairStylesInstance()
    local function find(_, id)
        if id == "Short" or id == "Long" or id == "" then return { isNoChoose = function() return false end } end
        if id == "Hidden" or id == "RVFHair_Loose" then return { isNoChoose = function() return true end } end
    end
    return { FindFemaleStyle = find, FindMaleStyle = find }
end
function getBeardStylesInstance() return { FindStyle = function(_, id) return (id == "" or id == "Full") and {} or nil end } end
function getScriptManager() return { getModelScript = function() return nil end } end
ScriptManager = { instance = { getItem = function() return nil end } }
function getTexture() return nil end
function instanceItem(id)
    local visual = { setBaseTexture = function(s, t) s.base = t end, setTextureChoice = function(s, t) s.choice = t end,
        setTint = function(s, c) s.tint = c end, getTint = function(s) return s.tint end, getTextureChoice = function(s) return s.choice end }
    return { id = id, getContainer = function() end, synchWithVisual = function() end, getVisual = function() return visual end, getBodyLocation = function() return "spn:" .. id end, getFullType = function() return id end }
end

local function newDesc()
    local d = { worn = {}, hv = {} }
    local hv = d.hv
    function hv:copyFrom(o) self.hair, self.beard, self.colour = o.hair, o.beard, o.colour end
    function hv:setHairModel(v) self.hair = v end
    function hv:setBeardModel(v) self.beard = v end
    function hv:getHairModel() return self.hair end
    function hv:getBeardModel() return self.beard end
    function hv:setHairColor(c) self.colour = c end
    function hv:setBeardColor(c) self.beardColour = c end
    function hv:getHairColor() return self.colour end
    function hv:setForceModel(m) self.force = m end
    function hv:getSkinTextureIndex() return 2 end
    function hv:getBodyVisuals() return { size = function() return 0 end } end
    function d:getHumanVisual() return hv end
    function d:getWornItems()
        return { clear = function() d.worn = {} end, size = function() return #d.worn end, get = function(_, i) return d.worn[i + 1] end,
            getItemByIndex = function(_, i) return d.worn[i + 1] and d.worn[i + 1].item end,
            remove = function(_, item) d:removeWornItem(item) end }
    end
    function d:setWornItem(loc, item)
        for i, w in ipairs(d.worn) do if w.loc == loc then table.remove(d.worn, i) break end end
        table.insert(d.worn, { loc = loc, item = item, getLocation = function(s) return s.loc end, getItem = function(s) return s.item end })
    end
    function d:removeWornItem(item)
        for i, w in ipairs(d.worn) do if w.item == item then table.remove(d.worn, i) break end end
    end
    function d:getCommonHairColor() return G.list({ ImmutableColor.new(0.2, 0.1, 0.05) }) end
    return d
end
SurvivorType = { Neutral = 0 }
SurvivorFactory = { CreateSurvivor = function() return newDesc() end }

function SPNCC.GetFacesForCharacter()
    return { DefaultFace = { id = "", sort = "a", display = "Default" }, Scar = { id = "SPNCC.FaceScar", texture = 2, display = "Scarred" },
        Locked = { id = "SPNCC.FaceLocked", locked = true, display = "Locked" } }
end
function SPNCC.GetBodyDetailsForCharacter()
    return { Freckles = { id = "SPNCC.Freckles", texture = 0, display = "Freckles" }, Tattoo = { id = "SPNCC.Tattoo", texture = 1, display = "Tattoo" } }
end
local customised
function FM.SetCustomisation(_, data) customised = data end

SandboxVars = { RVFCreator = { MirrorEdit = false, MirrorNeedsTools = false } }

local items = {}
local player = newDesc()
player.hv.hair, player.hv.beard, player.hv.colour = "Short", "", ImmutableColor.new(0.2, 0.1, 0.05)
local md = { SPNCharCustom = { face = { name = "DefaultFace", id = "", texture = 0 }, bodyDetails = { { name = "Freckles", id = "SPNCC.Freckles", texture = 0 } } } }
local hoodie = { getFullType = function() return "Base.Hoodie" end }
player:setWornItem("Sweater", hoodie)
player:setWornItem("spn:SPNCC.Freckles", { getFullType = function() return "SPNCC.Freckles" end })
local square = { getX = function() return 10 end, getY = function() return 10 end, getZ = function() return 0 end }
function player:isFemale() return false end
function player:isDead() return false end
function player:getDescriptor() return self end
function player:getModData() return md end
function player:getUsername() return "ash" end
function player:getVehicle() return nil end
function player:getCurrentSquare() return square end
function player:resetModel() G.count("resetModel") end
function player:getInventory()
    return {
        contains = function(_, t) for _, i in ipairs(items) do if i.type == t then return true end end return false end,
        containsEvalRecurse = function(_, f) for _, i in ipairs(items) do if f(i) then return true end end return false end,
        AddItem = function(_, item) G.count("wornKit"); return item end,
        Remove = function() end,
    }
end
local function tool(t, tag)
    return { type = t, getType = function() return t end, hasTag = function(_, x) return x == tag end, getFluidContainer = function() return nil end }
end
G.players[1] = player
G.cell.getGridSquare = function() return nil end
function sendHumanVisual() G.count("sendHumanVisual") end
function player:getHoursSurvived() return 0 end
function player:resetModelNextFrame() end
function player:isAlive() return true end
IsoPlayer = { getPlayers = function() return G.list({ player }) end }
BloodBodyPartType = { MAX = { index = function() return 0 end } }
function triggerEvent(name, ...) G.fire(name, ...) end
local sent = {}
function sendClientCommand(_, module, command, args)
    table.insert(sent, { module = module, command = command, args = args })
    G.fire("OnClientCommand", module, command, player, args)
end
RVFBody = { Server = { setLook = function(_, look) G.bodyLook = look.body end } }

dofile(ROOT .. "RVFCreator/Core.lua")
dofile(SERVER .. "RVFCreator_Server.lua")
dofile(SERVER .. "RVFCreator_Faces.lua")
dofile(ROOT .. "RVFCreator/MirrorWindow.lua")
local C = RVFCreator
local Mw = C.MirrorWindow
local replies = {}
Events.OnServerCommand.Add(function(module, command, args) if command == "mirrorDone" then table.insert(replies, args) end end)
local function ask(args)
    G.fire("OnClientCommand", "RVFCreator", "mirror", player, args)
    return replies[#replies]
end

G.same(ask({ hair = "Long" }).reason, "off", "the mirror is off until the server turns it on")
SandboxVars.RVFCreator.MirrorEdit = true
G.same(ask({ hair = "Long" }).reason, "noMirror", "away from a mirror nothing changes")
G.same(player.hv.hair, "Short", "and the hair stays")
table.insert(items, tool("Mirror"))
G.same(ask({ hair = "Hidden" }).reason, "style", "styles the game hides from players are refused")
do
    local plain = getAllHairStyles
    getAllHairStyles = function() return G.list({ "", "Short", "Hidden", "RVFHair_Loose" }) end
    RVFBodyModel = { isOwnHair = function(id) return id:sub(1, 8) == "RVFHair_" end, ownHair = function() return { "RVFHair_Loose" } end, fitsOwnHair = function(body) return body == "F_ElfSlender" end }
    G.same(table.concat(C.Hair.list(true, "F_ElfSlender"), ","), ",RVFHair_Loose,Short", "our own hairstyles come first on a body they fit")
    G.same(table.concat(C.Hair.list(true, nil), ","), ",Short", "and stay away from the game's body")
    G.check(C.Hair.valid(true, "RVFHair_Loose") and not C.Hair.valid(true, "Hidden"), "the server takes our styles and still refuses hidden ones")
    RVFBodyModel, getAllHairStyles = nil, plain
end
G.same(ask({ beard = "Full", colour = { r = 2, g = 0, b = 0 } }).reason, "colour", "colours outside 0..1 are refused")
G.same(ask({ face = "Locked" }).reason, "face", "locked faces are refused")
G.same(ask({ body = "../x" }).reason, "body", "odd build ids are refused")
local r = ask({ hair = "Long", beard = "Full", colour = { r = 0.5, g = 0.4, b = 0.3 }, face = "Scar", details = { "Tattoo" }, body = "M_Heavy" })
G.check(r.ok, "a mirror next to the player lets the look change")
G.same(player.hv.hair, "Long", "hair is set on the server")
G.same(player.hv.beard, "Full", "beard is set on the server")
G.same(player.hv.colour.r, 0.5, "hair colour is set on the server")
G.check(customised and customised.face.name == "Scar" and customised.face.id == "SPNCC.FaceScar" and customised.face.texture == 2, "the face goes through Spongie's own server call with its name, item and texture")
G.check(customised.bodyDetails[1].name == "Tattoo" and #customised.bodyDetails == 1, "markings are replaced by the new set")
G.same(G.bodyLook, "M_Heavy", "the build goes to RVF Body")
G.same(G.calls.sendHumanVisual, 1, "the new look is sent to everyone")
G.same(ask({ hair = "Short" }).reason, "wait", "a second change straight after is held back")
now = now + 5000
SandboxVars.RVFCreator.MirrorNeedsTools = true
G.same(ask({ hair = "Short" }).reason, "scissors", "with tools on, a haircut needs scissors")
table.insert(items, tool("Scissors", "scissors"))
G.check(ask({ hair = "Short", beard = "" }).ok, "scissors also do for a beard")
now = now + 5000
G.same(ask({ colour = { r = 0.1, g = 0.1, b = 0.1 } }).reason, "dye", "a new colour needs hair dye")
SandboxVars.RVFCreator.MirrorNeedsTools = false

local menu = { options = {} }
function menu:addOption(label, target, fn) table.insert(self.options, { label = label, target = target, fn = fn }) end
SandboxVars.RVFCreator.MirrorEdit = false
G.fire("OnFillWorldObjectContextMenu", 0, menu, {}, false)
G.same(#menu.options, 0, "no mirror option while the server has it off")
SandboxVars.RVFCreator.MirrorEdit = true
G.fire("OnFillWorldObjectContextMenu", 0, menu, {}, false)
G.same(#menu.options, 1, "near a mirror the right-click menu offers it")

now = now + 5000
player.hv.hair = "Short"
md.SPNCharCustom = { face = { name = "DefaultFace" }, bodyDetails = { { name = "Freckles" } } }
local w = Mw.open(player)
G.check(w ~= nil and Mw.instance == w, "the mirror window opens")
local ids = {}
for _, t in ipairs(w.tabs) do ids[#ids + 1] = t.id end
G.same(table.concat(ids, ","), "hair,beard,colour,kit,skin,makeup,face,details", "a man gets hair, beard, colour, our faces, lines and scars, makeup, face and markings (no builds without the body model)")
local worn = {}
for _, x in ipairs(preview.desc.worn) do worn[x.item:getFullType()] = true end
G.check(worn["Base.Hoodie"] and worn["SPNCC.Freckles"], "the preview wears the player's clothes and markings")

for frame = 1, 8 do w:prerender(); w:render() end
local live = {}
for _, m in ipairs(w.livePool or {}) do if m.visible and m.liveKey then live[m.liveKey] = true end end
G.check(live["hair:Long#1"] and live["hair:Short#1"], "hair tiles show the real style, not a letter")
G.same(preview.desc.hv.hair, "Short", "drawing the tiles leaves the preview's own hair alone")
local out, rows = 0, {}
for _, r in ipairs(w:tabRects()) do
    rows[r.y] = true
    if r.x + r.w > w.width then out = out + 1 end
end
G.same(out, 0, "every tab stays inside the window")
local _, listTop = w:listArea()
for y in pairs(rows) do G.check(listTop > y + 20, "the list starts below the tab row at " .. y) end

local function clickTile(key)
    local lx, ly, lw = w:listArea()
    local y = ly - w.scroll
    for _, row in ipairs(w.rows) do
        if row.hit then
            for ry = 0, row.h - 1, 4 do
                for rx = 0, lw - 1, 4 do
                    local t = row.hit(rx, ry, lw)
                    if t and t.key == key then return w:onMouseDown(lx + rx, y + ry) end
                end
            end
        end
        y = y + row.h
    end
    error("no tile " .. key)
end
clickTile("hair:Long")
G.same(preview.desc.hv.hair, "Long", "picking a style shows it on the preview")
G.same(player.hv.hair, "Short", "the player is untouched until saving")
local change = w:changes()
G.check(change and change.hair == "Long" and change.beard == nil and change.face == nil, "only what changed is sent")
local function tabRect(id) for _, r in ipairs(w:tabRects()) do if r.tab == id then return r end end end
local tr = tabRect("face")
w:onMouseDown(tr.x + 2, tr.y + 2)
clickTile("face:Scar")
local hasScar = false
for _, x in ipairs(preview.desc.worn) do if x.item:getFullType() == "SPNCC.FaceScar" then hasScar = x.item:getVisual().choice == 2 end end
G.check(hasScar, "the preview wears the new face with its texture")
tr = tabRect("details")
w:onMouseDown(tr.x + 2, tr.y + 2)
clickTile("detail:Freckles")
clickTile("detail:Tattoo")
G.same(table.concat(w.look.details, ","), "Tattoo", "markings toggle on and off")
w:render()
local b = w:buttonRects()
w:onMouseDown(b.save.x + 2, b.save.y + 2)
G.same(sent[#sent].command, "mirror", "Keep sends the change to the server")
G.same(player.hv.hair, "Long", "the server applies it")
G.check(w.message and w.message.good, "the window says it worked")
G.check(w:changes() == nil, "after saving there is nothing left to send")
clickTile("detail:Freckles")
w:onMouseDown(b.reset.x + 2, b.reset.y + 2)
G.check(w:changes() == nil, "Start over goes back to the current look")
tr = tabRect("kit")
w:onMouseDown(tr.x + 2, tr.y + 2)
clickTile("kitface:3")
local base
for _, x in ipairs(preview.desc.worn) do if x.item:getFullType() == "RVFCreator.RVFFace_Base_M" then base = x.item:getVisual().base end end
G.same(base, 12, "our face 3 on skin tone 3 shows texture 12 on the preview")
change = w:changes()
G.check(change and change.faceKit and change.faceKit.face == 3 and change.faceKit.brows == 1, "picking our face sends it with default brows")
now = now + 5000
w:onMouseDown(b.save.x + 2, b.save.y + 2)
G.same(sent[#sent].command, "mirror", "Keep sends our face to the server")
G.check(md.RVFFace and md.RVFFace.face == 3, "the server stores our face on the player")
G.same(G.calls.wornKit, 4, "the server dresses base, both eyes and brows")
w:onMouseDown(b.reset.x + 2, b.reset.y + 2)
tr = tabRect("kit")
w:onMouseDown(tr.x + 2, tr.y + 2)
clickTile("kitface:0")
tr = tabRect("skin")
w:onMouseDown(tr.x + 2, tr.y + 2)
clickTile("freckles:2")
change = w:changes()
G.check(change and change.faceKit and change.faceKit.face == 0 and change.faceKit.freckles == 2, "freckles go on without one of our faces")
tr = tabRect("makeup")
w:onMouseDown(tr.x + 2, tr.y + 2)
clickTile("liner:3")
clickTile("linerColour:2")
change = w:changes()
G.check(change and change.faceKit.liner == 3 and change.faceKit.freckles == 2 and change.faceKit.linerColour, "makeup adds to the same face kit, with its colour")
w:onMouseDown(b.cancel.x + 2, b.cancel.y + 2)
G.check(Mw.instance == nil, "Close closes it")
do
    local FK = C.FaceKit
    C.ServerFaces.wear(player, FK.clean({ face = 0, age = 3 }))
    local function worn(name)
        for _, x in ipairs(player.worn) do if x.item:getFullType() == "RVFCreator.RVFFace_" .. name then return x.item:getVisual() end end
    end
    local before = { worn("Age"):getTint(), worn("Relief"):getTint() }
    local plain = FK.wornSkin
    FK.wornSkin = function() return { tone = 1, own = true, colour = { r = 0.4, g = 0.4, b = 0.5 } } end
    G.fire("EveryOneMinute")
    G.check(worn("Age"):getTint():getRedFloat() < before[1]:getRedFloat() and worn("Relief"):getTint():getRedFloat() < before[2]:getRedFloat(),
        "wrinkles follow a skin tone that comes on after the start")
    FK.wornSkin = plain
    C.ServerFaces.wear(player, nil)
end
G.same(G.logged("failed"), 0, "nothing failed inside the window")
G.same(G.logged("[RVFCreator] mirror window opened"), 1, "the log says when the mirror window opens")
G.same(G.logged("[RVFCreator] mirror window closed"), 1, "and when it closes")
G.finish()
