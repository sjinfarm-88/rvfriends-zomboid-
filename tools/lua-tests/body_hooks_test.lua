local ROOT = "mods/Body/RVFBody/42/media/lua/"
local failed = 0
local function check(ok, name)
    print((ok and "ok    " or "FAIL  ") .. name)
    if not ok then failed = failed + 1 end
end
if not table.isempty then
    function table.isempty(t) for _ in pairs(t) do return false end return true end
end
function getModInfoByID() return nil end
SandboxVars = { RVFBody = {} }
local loaded = {}
function require(name)
    if loaded[name] then return loaded[name] end
    loaded[name] = true
    dofile(ROOT .. "shared/" .. name .. ".lua")
    return RVFBody
end
require "RVFBody/Content"
local B = RVFBody

B.registerSlot("arm_l", { group = "limbs", part = "UpperArm_L", order = 20, limb = { cap = "manipulation", side = "L" } })
B.registerImplant("RVFLimbs.ShellArm_L", { slot = "arm_l", limb = true, load = 3, effects = { painMul = 0.9 } })
local entry = { item = "RVFLimbs.ShellArm_L", tier = "replacement", cond = 100, power = 100, q = 1 }
local rec = { heritage = "human", slots = {}, organs = {}, genes = { level = 1, xp = 0 } }
BodyPartType = setmetatable({}, { __index = function(_, k) return k end })
local wholePart = setmetatable({}, { __index = function(_, k) return function() return k == "getHealth" and 100 or 0 end end })
local body = { getBodyDamage = function() return { getBodyPart = function() return wholePart end } end }
local function arms() return math.floor(B.capacities(body, rec).manipulation + 0.5) end

local ok, why = B.canInstall(rec, "RVFLimbs.ShellArm_L")
check(not ok and why == "UI_rvfbody_limbThere", "no arm fits while the own one is there")
check(io.open(ROOT .. "shared/Translate/EN/UI.json"):read("*a"):find('"' .. why .. '":', 1, true) ~= nil, "and the reason has a text")
check(arms() == 100, "two own arms are 100")

local calls = {}
B.onSlotChange(function(username, slotId, r) table.insert(calls, username .. ":" .. slotId .. ":" .. tostring(r and r.slots[slotId] and r.slots[slotId].tier)) end)
B.onSlotChange(function() error("a broken listener") end)
rec.gone = { arm_l = true }
B.noteSlots("ann", rec)
check(#calls == 1 and calls[1] == "ann:arm_l:nil", "losing the arm is told once, past a broken listener")
check(arms() == 50 and B.canInstall(rec, "RVFLimbs.ShellArm_L"), "one arm is 50, and now a new one fits")

rec.slots.arm_l = entry
B.noteSlots("ann", rec)
B.noteSlots("ann", rec)
check(#calls == 2 and calls[2] == "ann:arm_l:replacement", "fitting is told once")
check(arms() == 100, "a replacement arm is as good as the lost one")
entry.tier = "prototype"
check(arms() == 120, "a prototype arm adds its half of 140")
entry.power = 0
check(arms() == 50, "without power it hangs dead")
entry.power = 100
check(B.tierOf(B.implants["RVFLimbs.ShellArm_L"], "crude") == "crude" and #B.giftsOf(B.implants["RVFLimbs.ShellArm_L"], "crude") == 0, "a makeshift limb exists and has no gift")
B.noteSlots("ann", nil)
check(calls[#calls] == "ann:arm_l:nil", "a new life clears the slot")
rec.heritage = "highelf"
rec.slots = {}
ok, why = B.canInstall(rec, "RVFLimbs.ShellArm_L")
check(not ok and why == "UI_rvfbody_noImplants", "a full elf is refused")

if failed > 0 then print(failed .. " failed") os.exit(1) end
local stump = { heritage = "human", slots = {}, gone = { arm_l = true } }
B.slots.arm_l.notYet = function(_, patient) return patient == "fresh" and "UI_test_stumpHeals" or nil end
local can, wait = B.canInstall(stump, "RVFLimbs.ShellArm_L", "fresh")
check(not can and wait == "UI_test_stumpHeals", "a slot can say that it is too early, and why")
check(B.canInstall(stump, "RVFLimbs.ShellArm_L", "healed"), "once healed, the arm fits")

print("all passed")
