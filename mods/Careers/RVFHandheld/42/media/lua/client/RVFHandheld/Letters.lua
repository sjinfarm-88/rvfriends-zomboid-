require "RVFHandheld/LetterList"

local H = RVFHandheld
if H.Letters then return end

local Letters = {}
H.Letters = Letters

local UNKNOWN = string.byte("?")
local sheets, sizes = {}, {}

local function sheet(face)
    local name = H.LETTERS[face].sheet
    sheets[name] = sheets[name] or getTexture("media/ui/RVFHandheld/letters-" .. name .. ".png")
    return sheets[name]
end

local function cellsOf(entry)
    if entry.glyphs then return entry.glyphs end
    entry.glyphs = {}
    for cell in entry.cells:gmatch("[^;]+") do
        local n = {}
        for number in cell:gmatch("%S+") do n[#n + 1] = tonumber(number) end
        entry.glyphs[n[1]] = { x = n[2], y = n[3], w = n[4], h = n[5], left = n[6], top = n[7], step = n[8] }
    end
    return entry.glyphs
end

local function nearest(face, size)
    local key = face .. math.floor(size * 4 + 0.5)
    if sizes[key] then return sizes[key] end
    local best
    for _, entry in ipairs(H.LETTERS[face]) do
        if not best or math.abs(math.log(entry.size / size)) < math.abs(math.log(best.size / size)) then best = entry end
    end
    local scale = size / best.size
    if math.abs(scale - 1) < 0.02 then scale = 1 end
    sizes[key] = { entry = best, scale = scale, rows = {}, count = 0 }
    return sizes[key]
end

local MOST_ROWS = 400

local function row(face, size, text)
    local fit = nearest(face, size)
    if fit.rows[text] then return fit.rows[text], fit end
    if fit.count >= MOST_ROWS then fit.rows, fit.count = {}, 0 end
    local glyphs, scale, at, out = cellsOf(fit.entry), fit.scale, 0, {}
    for i = 1, #text do
        local glyph = glyphs[text:byte(i)] or glyphs[UNKNOWN]
        if glyph.w > 0 then
            out[#out + 1] = { glyph.x, glyph.y, glyph.w, glyph.h, math.floor((at + glyph.left) * scale + 0.5), math.floor(glyph.top * scale + 0.5),
                glyph.w * scale, glyph.h * scale }
        end
        at = at + glyph.step
    end
    out.width = at * scale
    fit.rows[text], fit.count = out, fit.count + 1
    return out, fit
end

function Letters.width(face, size, text)
    return row(face, size, tostring(text)).width
end

function Letters.height(face, size)
    local fit = nearest(face, size)
    return fit.entry.height * fit.scale
end

function Letters.draw(ui, face, size, text, x, y, color, alpha)
    local cells, picture = row(face, size, tostring(text)), sheet(face)
    if not picture then return cells.width end
    x, y, alpha = math.floor(x + 0.5), math.floor(y + 0.5), alpha or 1
    local r, g, b = color.r, color.g, color.b
    for i = 1, #cells do
        local c = cells[i]
        ui:drawSubTexture(picture, c[1], c[2], c[3], c[4], x + c[5], y + c[6], c[7], c[8], alpha, r, g, b)
    end
    return cells.width
end

function Letters.fit(face, size, text, width)
    text = tostring(text)
    if Letters.width(face, size, text) <= width then return text end
    local short = #text
    while short > 0 and Letters.width(face, size, text:sub(1, short) .. "...") > width do short = short - 1 end
    return text:sub(1, short):gsub("%s+$", "") .. "..."
end

function Letters.lines(face, size, text, width)
    local lines, line = {}, ""
    for word in tostring(text):gmatch("%S+") do
        local longer = line == "" and word or line .. " " .. word
        if line ~= "" and Letters.width(face, size, longer) > width then
            lines[#lines + 1] = line
            line = word
        else
            line = longer
        end
    end
    if line ~= "" then lines[#lines + 1] = line end
    return lines
end
