require "RVFHandheld/PageKit"
require "RVFHandheld/Bays"

local H = RVFHandheld
local Glass, Pages, State, Work = H.Glass, H.Pages, H.State, H.Work
local C = Glass.color

local LEAST_CASH = 100

local function drawAccount(panel, x, y, w, h)
    local wide = math.min(390, w * 0.6)
    local high = wide * 322 / 512
    Glass.picture(panel, "media/ui/RVFHandheld/card.png", x, y, wide, high)
    local person = panel.player:getDescriptor()
    Glass.text(panel, "body", 25, (person:getForename():sub(1, 1) .. ". " .. person:getSurname()):upper(), x + 22, y + high - 46, C.ink, nil, wide - 40)
    Glass.text(panel, "head", 62, H.money(Work.cash), x, y + high + 4, C.ink)
    Glass.text(panel, "body", 25, H.text("OnTheCard"), x, y + high + 88, C.sub)
    Glass.rect(panel, x, y + high + 130, w, 2, C.line)
    Glass.paragraph(panel, "body", 25, H.text("BankHow", H.money(LEAST_CASH)), x, y + high + 142, w, C.sub)
    local right = x + wide + 24
    Glass.text(panel, "head", 23, H.text("ComesIn"), right, y - 4, C.high, nil, w - wide - 24)
    local top = y + 34
    for i, job in ipairs(Work.mine) do
        if i > 4 then break end
        Glass.rect(panel, right, top, w - wide - 24, 2, C.line)
        Glass.text(panel, "body", 21, Work.title(job), right, top + 6, C.ink, nil, w - wide - 24)
        Glass.text(panel, "head", 23, "+" .. H.money(job.pay), right, top + 30, C.good)
        top = top + 66
    end
    if #Work.mine == 0 then Glass.paragraph(panel, "body", 21, H.text("NothingComes"), right, top, w - wide - 24, C.sub) end
end

local function rows(panel)
    return { { icon = "cash", name = H.text("TakeOut"), note = H.text("ThereIs", H.money(Work.cash)), isOn = true, action = Work.cash >= LEAST_CASH and function() State.send("takeCash") end or nil },
        { icon = "page-jobs", name = H.text("Earn"), note = H.text("SeeBoard"), action = function() panel:showPage("jobs") end }, { icon = "shares", name = H.text("Key_shares"), note = H.text("SoonShort"), action = function() panel:showTab("shares") end },
        { icon = "vault", name = H.text("Key_vault"), note = H.text("SoonShort"), action = function() panel:showTab("vault") end } }
end

local function account(panel)
    return { note = H.text("BankName"), rows = rows(panel), sideTitle = H.text("YourName"), side = { { icon = "done", name = tostring(Work.done), note = H.text("JobsDoneShort") }, { icon = "cash", name = H.money(Work.cash), note = H.text("OnTheCard") } },
        actions = { { text = H.text("TakeCashShort"), run = Work.cash >= LEAST_CASH and function()
            State.send("takeCash")
            H.Bays.say(H.text("SlipCash"))
        end or nil } }, draw = drawAccount }
end

Pages.add("bank", { icon = "page-bank", asks = true, keys = { { id = "account", view = account }, { id = "shares", later = "shares", icon = "shares" }, { id = "send", later = "send", icon = "crew" }, { id = "vault", later = "vault", icon = "vault" },
    { id = "askfor", later = "askfor", icon = "cash" }, { id = "moves", later = "moves", icon = "log" }, { id = "loans", later = "loans", icon = "page-bank" }, { id = "lock", later = "lock", icon = "carkeys" } } })

Pages.add("shop", { icon = "page-shop", keys = { { id = "buy", later = "buy" }, { id = "sell", later = "sell", icon = "cash" }, { id = "wantedads", later = "wantedads", icon = "log" }, { id = "forge", later = "forge", icon = "forge" },
    { id = "orders", later = "orders", icon = "job-haul" }, { id = "talk", later = "talk", icon = "crew" }, { id = "market", later = "market", icon = "shares" }, { id = "pawn", later = "pawn", icon = "carkeys" } } })

Pages.add("play", { icon = "page-play", keys = { { id = "cards", later = "cards" }, { id = "dice", later = "dice", icon = "dice" }, { id = "slots", later = "slots", icon = "slots" }, { id = "boxes", later = "boxes", icon = "boxes" },
    { id = "wheel", later = "wheel", icon = "wheel" }, { id = "rooms", later = "rooms", icon = "crew" }, { id = "rules", later = "rules", icon = "log" }, { id = "stakes", later = "stakes", icon = "cash" } } })
