require "RVFUI/Core"

local UI = RVFUI
if UI.OrganMap then return end

-- Made with the pictures: the box (x, y, w, h) of each organ in the 512 x 1024 picture of the body
UI.OrganMap = {
    m = { kidneys = { 198, 336, 118, 156 }, stomach = { 236, 168, 90, 196 }, lungs = { 170, 164, 170, 178 }, liver = { 172, 286, 136, 84 }, heart = { 216, 218, 92, 76 }, brain = { 218, 30, 74, 88 } },
    f = { kidneys = { 202, 346, 110, 166 }, stomach = { 238, 170, 82, 206 }, lungs = { 178, 166, 154, 186 }, liver = { 178, 294, 124, 88 }, heart = { 220, 222, 84, 80 }, brain = { 218, 30, 76, 90 } },
}
