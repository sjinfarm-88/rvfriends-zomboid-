if not ISRadialMenu then
    ISRadialMenu = ISPanelJoypad:derive("ISRadialMenu")
end
if ViewpointInteract then return end

ViewpointInteract = { actions = {} }
local VI = ViewpointInteract
local skip = {}

function VI.build(playerNum, worldobjects, sq)
    return pcall(ISWorldObjectContextMenu.createMenu, playerNum, worldobjects, 0, 0)
end

local function mine(o, object)
    for _, v in pairs({ o.param1, o.param2, o.param3 }) do
        if v == object then return true end
    end
    return false
end

function VI.harvest(player, object)
    local open = getPlayerContextMenu(0)
    local ok, context = VI.build(0, { object }, object:getSquare())
    local list = {}
    for i = 1, context.numOptions - 1 do
        local o = context.options[i]
        if o.onSelect and mine(o, object) then
            list[#list + 1] = { name = o.name, fn = o.onSelect, args = { o.target, o.param1, o.param2, o.param3 }, n = 4,
                                enabled = not o.notAvailable, menu = true }
        end
    end
    getPlayerContextMenu(0):hideAndChildren()
    VI.actions = list
    VI.target = { square = object:getSquare(), object = object }
    return { title = "Door", labels = {}, icons = {} }
end

function VI.run(player, index)
    local a = VI.actions[index]
    if not a or not a.enabled or not a.fn then return end
    a.fn(unpack(a.args, 1, a.n))
end
