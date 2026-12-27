require "RVFHandheld/PageKit"
require "RVFHandheld/Bays"

local H = RVFHandheld
local Glass, Pages, State, Work = H.Glass, H.Pages, H.State, H.Work
local C = Glass.color

local LEAST_CASH = 100

local BOOK_LINE = 40

local function drawBook(panel, x, y, w, h)
    Glass.paper(panel, x, y, w, h, true)
    local left, right, total = x + 46, x + w - 46, Work.cash
    Glass.text(panel, "typed", 30, H.text("BookTitle"), left, y + 10, C.print, nil, w - 92)
    Glass.rect(panel, left, y + 56, w - 92, 2, C.print)
    local lines, fits = { { H.text("BookNow"), H.money(Work.cash) } }, math.floor((h - 66 - BOOK_LINE - 14) / BOOK_LINE)
    for _, job in ipairs(Work.mine) do
        total = total + job.pay
        if #lines < fits then lines[#lines + 1] = { H.text("BookJob", Work.title(job)), "+" .. H.money(job.pay) } end
    end
    for i, line in ipairs(lines) do
        local top = y + 64 + (i - 1) * BOOK_LINE
        Glass.text(panel, "typed", 25, line[2], right, top, C.print, "right")
        Glass.text(panel, "typed", 25, line[1], left, top, i == 1 and C.print or C.pen, nil, w - 240)
    end
    local top = y + 64 + #lines * BOOK_LINE
    Glass.rect(panel, left, top + 2, w - 92, 2, C.print)
    Glass.text(panel, "hand", 30, H.text(#Work.mine > 0 and "BookThen" or "NothingComes"), left, top + 8, C.pen, nil, #Work.mine > 0 and w - 260 or w - 92)
    if #Work.mine > 0 then Glass.text(panel, "hand", 30, H.money(total), right, top + 8, C.pen, "right") end
end

local function drawAccount(panel, x, y, w, h)
    local wide = math.min(390, w * 0.6)
    local high = wide * 322 / 512
    Glass.picture(panel, "media/ui/RVFHandheld/card.png", x, y, wide, high)
    local person = panel.player:getDescriptor()
    Glass.text(panel, "body", 25, (person:getForename():sub(1, 1) .. ". " .. person:getSurname()):upper(), x + 22, y + high - 46, C.ink, nil, wide - 40)
    local right = x + wide + 24
    Glass.text(panel, "head", 62, H.money(Work.cash), right, y - 14, C.ink, nil, w - wide - 24)
    Glass.text(panel, "body", 25, H.text("OnTheCard"), right, y + 72, C.sub, nil, w - wide - 24)
    Glass.paragraph(panel, "body", 21, H.text("BankHow", H.money(LEAST_CASH)), right, y + 122, w - wide - 24, C.sub, 4)
    drawBook(panel, x, y + high + 20, w, h - high - 20)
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
