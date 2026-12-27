local F = dofile("tools/lua-tests/body_server.lua")
local B, S = F.load()
local failed = 0
local function check(name, ok, got)
    print((ok and "ok    " or "FAIL  ") .. name .. (ok and "" or "  got " .. tostring(got)))
    if not ok then failed = failed + 1 end
end
local HEART, OLDER_HEART, EYE = "RVFBody.SyntheticHeart", "RVFBody.SecondHeart", "RVFBody.OpticImplant"
local function always(roll) F.rand = function(a) return math.min(roll, a - 1) end end
local GOOD, BAD = 0, 99

local function fitted(name, cond, more)
    F.online = {}
    local p = F.player(name)
    F.tools(p)
    local entry = { item = HEART, cond = cond, tier = "medical", power = 50, q = 1 }
    for k, v in pairs(more or {}) do entry[k] = v end
    S.record(p).slots.heart = entry
    return p, entry
end

for _, cond in ipairs({ 1, 0.5, 0 }) do
    local p = fitted("worn" .. cond, cond)
    always(GOOD)
    S.operate(p, p, nil, "heart", "remove")
    local part = p.inv:getFirstTypeRecurse("SyntheticHeart")
    check("a part at " .. cond .. " % that is taken out well comes back as a worn part", part and part.cond == 1, part and part.cond)
end
do
    local p = fitted("rough", 30)
    always(BAD)
    S.operate(p, p, nil, "heart", "remove")
    check("rough handling still destroys a part below 40 %", p.inv:count(HEART) == 0)
end
do
    local p, entry = fitted("ageing", 0.001)
    F.fire("EveryHours")
    check("a part that wears out says so", entry.cond == 0 and F.last() == "ageing msg UI_rvfbody_wornOut", F.last())
    local n = #F.msgs
    F.fire("EveryHours")
    local again = 0
    for i = n + 1, #F.msgs do if F.msgs[i].args.key == "UI_rvfbody_wornOut" then again = again + 1 end end
    check("  once", again == 0, again)
end

do
    local p = fitted("patient0", 80, { item = "Gone.Heart" })
    always(BAD)
    for _, event in ipairs({ "EveryOneMinute", "EveryTenMinutes", "EveryHours" }) do F.fire(event) end
    check("a part of a mod that is not loaded is set aside", #F.errors == 0 and S.record(p).slots.heart == nil, F.errors[1])
    check("  and can't be operated on", S.operate(p, p, nil, "heart", "remove") == false)
    B.implants["Gone.Heart"] = B.implants[HEART]
    F.fire("EveryOneMinute")
    local entry = F.rec(p).slots.heart
    check("  it works again when the mod is back", entry and entry.item == "Gone.Heart" and entry.cond == 80 and F.rec(p).waiting == nil)
    B.implants["Gone.Heart"] = nil
    F.fire("EveryOneMinute")
    F.rec(p).slots.heart = { item = HEART, cond = 50, tier = "medical" }
    B.implants["Gone.Heart"] = B.implants[HEART]
    F.fire("EveryOneMinute")
    check("  but never pushes out a part fitted meanwhile", F.rec(p).slots.heart.item == HEART and F.rec(p).waiting.heart.item == "Gone.Heart")
    F.rec(p).slots.heart = nil
    F.fire("EveryOneMinute")
    check("  it waits until the place is free", F.rec(p).slots.heart.item == "Gone.Heart" and F.rec(p).waiting == nil)
    B.implants["Gone.Heart"] = nil
end

do
    F.online, F.msgs = {}, {}
    local a, b, p = F.player("surgeonA"), F.player("surgeonB"), F.player("lying")
    F.tools(a)
    F.tools(b)
    local heart, eye = a.inv:AddItem(HEART), b.inv:AddItem(EYE)
    always(GOOD)
    F.cmd(a, "ask", { patient = p.id, mode = "install", item = HEART })
    F.cmd(b, "ask", { patient = p.id, mode = "install", item = EYE })
    check("a second surgeon hears that somebody is already asking", F.last() == "surgeonB msg UI_rvfbody_patientBusy", F.last())
    F.cmd(p, "answer", { from = a.id, yes = true })
    check("  the first one gets the answer", F.msgs[#F.msgs].to == "surgeonA" and F.msgs[#F.msgs].args.yes == true)
    F.ms = F.ms + 5000
    F.cmd(b, "ask", { patient = p.id, mode = "install", item = EYE })
    check("  and is not disturbed while at work", F.last() == "surgeonB msg UI_rvfbody_patientBusy", F.last())
    RVFBodySurgery:new(a, p, heart, nil, "install"):complete()
    check("  so the heart goes in", F.rec(p).slots.heart ~= nil, F.last())
    F.cmd(b, "ask", { patient = p.id, mode = "install", item = EYE })
    F.cmd(p, "answer", { from = b.id, yes = true })
    RVFBodySurgery:new(b, p, eye, nil, "install"):complete()
    check("  then it is the second surgeon's turn", F.rec(p).slots.eyes ~= nil, F.last())
    F.cmd(a, "ask", { patient = p.id, mode = "remove", slot = "eyes" })
    F.cmd(a, "ask", { patient = p.id, mode = "remove", slot = "heart" })
    F.cmd(p, "answer", { from = a.id, yes = true })
    RVFBodySurgery:new(a, p, nil, "heart", "remove"):complete()
    check("the same surgeon can ask for something else instead", F.rec(p).slots.heart == nil, F.last())
    F.cmd(a, "ask", { patient = p.id, mode = "remove", slot = "eyes" })
    F.ms = F.ms + B.CONSENT_MS + 1
    F.cmd(b, "ask", { patient = p.id, mode = "remove", slot = "eyes" })
    check("a question nobody answered runs out", F.msgs[#F.msgs].to == "lying" and F.msgs[#F.msgs].cmd == "ask")
    F.cmd(p, "answer", { from = b.id, yes = true })
    b.x = 40
    F.cmd(a, "ask", { patient = p.id, mode = "remove", slot = "eyes" })
    check("a surgeon who walked off no longer blocks the patient", F.msgs[#F.msgs].to == "lying" and F.msgs[#F.msgs].cmd == "ask", F.last())
end

for _, case in ipairs({ { skill = 3, cond = 100, key = "UI_rvfbody_faultSkill", used = 0 }, { skill = 3, cond = 60, key = "UI_rvfbody_repairedNotFault", used = 1 },
    { skill = 4, cond = 100, key = "UI_rvfbody_faultFixed", used = 1 } }) do
    local p, entry = fitted("mender" .. case.skill .. case.cond, case.cond, { fault = "glitch" })
    p.perks[Perks.Electricity] = case.skill
    local kit = p.inv:AddItem(B.REPAIR_KIT_TYPE)
    local before = kit:getCurrentUses()
    S.repair(p, "heart")
    local name = "a fault, Electrical " .. case.skill .. ", part at " .. case.cond .. " %"
    check(name .. ": says what happened", F.msgs[#F.msgs].args.key == case.key, F.last())
    check("  and uses the kit only if it helped", before - kit:getCurrentUses() == case.used, before - kit:getCurrentUses())
    check("  fault " .. (case.skill >= 4 and "gone" or "still there"), (entry.fault == nil) == (case.skill >= 4), entry.fault)
end

do
    F.online = {}
    local p = F.player("twice")
    F.tools(p)
    local one, two = p.inv:AddItem(HEART), p.inv:AddItem(OLDER_HEART)
    always(GOOD)
    local first, second = RVFBodySurgery:new(p, p, one, nil, "install"), RVFBodySurgery:new(p, p, two, nil, "install")
    first:complete()
    local n = #F.msgs
    second:complete()
    check("a second part for a taken slot stays in the bag and says why", #F.msgs == n + 1 and F.msgs[#F.msgs].args.key == "UI_rvfbody_slotTaken" and p.inv:count(OLDER_HEART) == 1, F.last())
end

do
    F.online = {}
    local p = F.player("elf", { traits = { "rvfbody:highelf" } })
    local rec = S.record(p)
    rec.genes.level = 5
    p.multipliers.LongBlade = 8
    S.chooseBranch(p, "bladesinger")
    check("choosing a path keeps a better book bonus", p.multipliers.LongBlade == 8 and p.multipliers.Nimble == 2, p.multipliers.LongBlade)
    p.multipliers.LongBlade = nil
    F.fire("EveryOneMinute")
    check("the path's double XP comes back when the book's bonus ends", p.multipliers.LongBlade == 2, p.multipliers.LongBlade)
    p.multipliers.LongBlade = 1.5
    F.fire("EveryOneMinute")
    check("  or was smaller", p.multipliers.LongBlade == 2, p.multipliers.LongBlade)
end

do
    F.online = {}
    local p = F.player("carrier")
    local wrong = 0
    for tier, pack in pairs(B.PACKS) do
        for index = 0, 5 do
            local part = p.inv:AddItem(HEART)
            part.md[B.TIER_ITEM_KEY], part.idx, part.want = tier, index, pack
        end
    end
    local cut, other = p.inv:AddItem(HEART), p.inv:AddItem("Base.Scalpel")
    B.dress(cut, true)
    cut.idx, cut.want, other.idx = 4, 0, 4
    F.fire("EveryOneMinute")
    for _, item in ipairs(p.inv.items) do if item.want and item.idx ~= item.want then wrong = wrong + 1 end end
    check("parts from an old save or a server's workbench get the picture of their grade", wrong == 0, wrong)
    check("  other things keep theirs", other.idx == 4, other.idx)
end

check("no Lua error", #F.errors == 0, F.errors[1])
print(failed == 0 and "all passed" or failed .. " failed")
os.exit(failed == 0 and 0 or 1)
