-- RVFriendsFixes_ServiceRifleMounts.lua
-- Makes Vanilla Friendly Service Rifle's attachment patch work on 42.22.
--
-- That mod (Workshop 3852650312, ServiceRifle_Attachments.lua) walks every
-- item script and calls item:getMountOn() to find the parts that fit the
-- vanilla M16, then adds its rifle to their list. Item scripts in 42.22
-- have no getMountOn() (only a part's inventory item has it), so each of
-- the ~2,265 scripts threw a caught error at every game and server start
-- (about 29,000 log lines, ~0.4 s) and the patch ended "attachments added: 0":
-- no part fit the Service Rifle.
--
-- This file gives item scripts that one method before the mod's file runs
-- (shared Lua loads before server Lua). For anything that is not a weapon
-- part it returns nil, which the mod skips without an error. For a weapon
-- part it returns the part's real mount list, read from a fresh copy of
-- the part; when the mod adds its rifle, the part's script gets the new
-- list (MountOn), so parts made from then on fit the rifle.
-- Does nothing if the game ever gets its own getMountOn(), or if the class
-- table can't be reached. Changes no other item and no game rule.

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
  -- A small stand-in for the Java list the mod expects: size(), get(i), add(v).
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
