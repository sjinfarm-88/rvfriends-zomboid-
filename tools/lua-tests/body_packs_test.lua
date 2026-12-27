local F = dofile("tools/lua-tests/body_server.lua")
local B = F.load()
local failed = 0
local function check(name, ok, got)
    print((ok and "ok    " or "FAIL  ") .. name .. (ok and "" or "  got " .. tostring(got)))
    if not ok then failed = failed + 1 end
end

local listed = 0
ISInventoryPane = { refreshContainer = function(self)
    listed = listed + 1
    self.itemslist = {}
    for _, item in ipairs(self.bag) do self.itemslist[#self.itemslist + 1] = { items = { item, item } } end
end }
dofile("mods/Body/RVFBody/42/media/lua/client/RVFBody_Packs.lua")

local function shown(item, index)
    item.idx = index
    local pane = setmetatable({ bag = { F.item("Base.Scalpel"), item } }, { __index = ISInventoryPane })
    pane:refreshContainer()
    return item.idx
end
local wrong = 0
for tier, pack in pairs(B.PACKS) do
    for index = 0, 5 do
        local item = F.item("RVFBody.SyntheticHeart")
        item.md[B.TIER_ITEM_KEY] = tier
        if shown(item, index) ~= pack then wrong = wrong + 1 end
    end
end
check("a part from an old save or a server shows its own grade as soon as the bag is open", wrong == 0, wrong)
check("  the game's own list is still made", listed == 30, listed)
local cut = F.item("RVFBody.SyntheticHeart")
B.dress(cut, true)
check("a part cut out of a body stays bare", shown(cut, 4) == 0, cut.idx)
check("other items are left alone", shown(F.item("Base.Scalpel"), 4) == 4)
print(failed == 0 and "all passed" or failed .. " failed")
os.exit(failed == 0 and 0 or 1)
