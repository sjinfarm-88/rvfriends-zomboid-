require "RVFHandheld/Draw"

local H = RVFHandheld
local Draw, Look = H.Draw, H.Look
local C = Draw.color
if H.List then return end

local List = {}
List.__index = List
H.List = List

local PAD, GAP, BAR = 12, 6, 6

function List.new()
    return setmetatable({ scroll = 0, room = 0, full = 0 }, List)
end

function List.rowHeight()
    return Look.fontHeight() * 2 + PAD * 2
end

-- rows: { icon, title, note, right, below, isOn, isDim, color, action }
function List:draw(panel, rows, x, y, w, h)
    local rowH = List.rowHeight()
    self.room, self.full = h, #rows * (rowH + GAP) - GAP
    self.scroll = H.clamp(self.scroll, 0, math.max(0, self.full - h))
    local inner = self.full > h and w - BAR - GAP or w
    panel:setStencilRect(x, y, w, h)
    for i, row in ipairs(rows) do
        local top = y + (i - 1) * (rowH + GAP) - self.scroll
        if top + rowH > y and top < y + h then self:drawRow(panel, row, x, top, inner, rowH, y, y + h) end
    end
    panel:clearStencilRect()
    if self.full > h then
        local size = math.max(20, h * h / self.full)
        Draw.rect(panel, x + w - BAR, y, BAR, h, C.ink)
        Draw.rect(panel, x + w - BAR, y + (h - size) * self.scroll / (self.full - h), BAR, size, C.half)
    end
end

function List:drawRow(panel, row, x, y, w, h, top, bottom)
    local clickTop, clickBottom = math.max(y, top), math.min(y + h, bottom)
    local over = Draw.isOver(panel, x, clickTop, w, clickBottom - clickTop)
    local font, size = Look.fontHeight(), h - PAD * 2
    Draw.rect(panel, x, y, w, h, row.isOn and C.lit or C.panel)
    Draw.frame(panel, x, y, w, h, over and C.key or row.isOn and C.bright or C.line)
    Draw.icon(panel, row.icon, x + PAD + size / 2, y + h / 2, size, row.color or row.isDim and C.faint or C.bright)
    local left, right = x + PAD * 2 + size, x + w - PAD
    local taken = math.max(Look.textWidth(row.right or ""), Look.textWidth(row.below or "")) + PAD
    Draw.text(panel, Look.fit(row.title, right - left - taken), left, y + PAD, row.isDim and C.dim or C.text)
    Draw.text(panel, Look.fit(row.note, right - left - taken), left, y + PAD + font, row.isDim and C.faint or C.dim)
    if row.right then Draw.right(panel, row.right, right, y + PAD, row.isDim and C.dim or C.bright) end
    if row.below then Draw.right(panel, row.below, right, y + PAD + font, row.belowColor or C.dim) end
    Draw.Hits.add(panel, x, clickTop, w, clickBottom - clickTop, row.action)
end

function List:wheel(del)
    self.scroll = H.clamp(self.scroll + del * List.rowHeight(), 0, math.max(0, self.full - self.room))
end
