-- 42.22 item scripts have no getMountOn() (only a part's inventory item has), so Vanilla Friendly Service
-- Rifle's patch fitted nothing. Shared Lua runs before its server file; the list below has size, get, add
local function itemClassIndex()
  local ok, idx = pcall(function()
    local cls = zombie.scripting.objects.Item.class
    local mt = __classmetatables[cls]
    return mt and mt.__index
  end)
  if ok and type(idx) == "table" then return idx end
  return nil
end

local idx = itemClassIndex()
local WEAPON_PART = ItemType and ItemType.WEAPON_PART

if idx ~= nil and WEAPON_PART ~= nil and rawget(idx, "getMountOn") == nil then
  local function mountList(script, names)
    local list = { names = names }
    function list:size() return #self.names end
    function list:get(i) return self.names[i + 1] end
    function list:add(value)
      for _, v in ipairs(self.names) do
        if v == value then return true end
      end
      self.names[#self.names + 1] = value
      script:DoParam("MountOn = " .. table.concat(self.names, ";"))
      return true
    end
    return list
  end

  idx.getMountOn = function(script)
    if not script:isItemType(WEAPON_PART) then return nil end
    local ok, part = pcall(instanceItem, script:getFullName())
    if not ok or part == nil or part.getMountOn == nil then return nil end
    local mounts = part:getMountOn()
    if mounts == nil then return nil end
    local names = {}
    for i = 0, mounts:size() - 1 do names[#names + 1] = mounts:get(i) end
    return mountList(script, names)
  end
  print("[RVFriendsFixes] Service Rifle attachment fix ready")
end
