require "RVFHandheld/Core"

local H = RVFHandheld
if H.Look then return end

local Look = {}
H.Look = Look
H.options = { openKey = 0, showCard = true, textSize = 1 }

local BIG_SCREEN_H = 1300
local LADDER = { "Small", "Medium", "Large" }
local STEP = { small = 1, medium = 2, large = 3 }
local PICKS = { [2] = "small", [3] = "medium", [4] = "large" }

function H.player()
    return getSpecificPlayer(0)
end

local stopped = {}

function H.guard(what, fn)
    if stopped[what] then return nil end
    local ok, result = pcall(fn)
    if ok then return result end
    stopped[what] = true
    H.log(what .. " stopped until the next start after an error: " .. tostring(result))
    return nil
end

function Look.screen()
    return getCore():getScreenWidth(), getCore():getScreenHeight()
end

local function sizeName()
    if PICKS[H.options.textSize] then return PICKS[H.options.textSize] end
    if RVFUI and RVFUI.Theme then return RVFUI.Theme.sizeName() end
    return getCore():getScreenHeight() >= BIG_SCREEN_H and "medium" or "small"
end

function Look.font(shift)
    return UIFont[LADDER[H.clamp(STEP[sizeName()] + (shift or 0), 1, #LADDER)]]
end

function Look.fontHeight(font)
    return getTextManager():getFontHeight(font or Look.font())
end

function Look.scale()
    return Look.fontHeight() / math.max(1, Look.fontHeight(UIFont.Small))
end

function Look.textWidth(text, font)
    return getTextManager():MeasureStringX(font or Look.font(), tostring(text))
end

local remembered, count = {}, 0
local MOST_REMEMBERED = 900

local function remember(kind, text, width, font, make)
    font, width = font or Look.font(), math.floor(width)
    local key = kind .. tostring(font) .. "|" .. width .. "|" .. text
    if remembered[key] == nil then
        if count >= MOST_REMEMBERED then remembered, count = {}, 0 end
        remembered[key] = make(text, width, font)
        count = count + 1
    end
    return remembered[key]
end

local function cut(text, width, font)
    if Look.textWidth(text, font) <= width then return text end
    local short = #text
    while short > 0 and Look.textWidth(text:sub(1, short) .. "...", font) > width do short = short - 1 end
    return text:sub(1, short) .. "..."
end

local function split(text, width, font)
    local lines, line = {}, ""
    for word in text:gmatch("%S+") do
        local longer = line == "" and word or (line .. " " .. word)
        if line ~= "" and Look.textWidth(longer, font) > width then
            lines[#lines + 1] = line
            line = word
        else
            line = longer
        end
    end
    if line ~= "" then lines[#lines + 1] = line end
    return lines
end

function Look.fit(text, width, font)
    return remember("fit", tostring(text), width, font, cut)
end

function Look.wrap(text, width, font)
    return remember("wrap", tostring(text), width, font, split)
end

function H.groupDigits(number)
    local digits = string.format("%d", math.floor(number))
    local out = digits:reverse():gsub("(%d%d%d)", "%1,"):reverse()
    return (out:gsub("^,", ""))
end
