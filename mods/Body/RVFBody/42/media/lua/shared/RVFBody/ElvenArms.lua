require "RVFBody/Content"

local B = RVFBody

B.ELVEN_LORE = {
    full = {
        { 1, "recipe", "RVF_BakeWaybread" },
        { 2, "technique", "elven_eye" },
        { 2, "recipe", "RVF_SewElvenCloak" },
        { 3, "recipe", "RVF_SewElvenRobe" },
        { 3, "recipe", "RVF_ForgeMoonsteel" },
        { 3, "recipe", "RVF_ForgeElvenDagger" },
        { 4, "recipe", "RVF_ForgeElvenShortsword" },
        { 4, "sing", "sunbark" },
        { 4, "recipe", "RVF_ForgeElvenMail" },
        { 4, "recipe", "RVF_ForgeElvenBoots" },
        { 5, "recipe", "RVF_ForgeElvenLongsword" },
        { 5, "recipe", "RVF_ForgeElvenGlaive" },
        { 5, "recipe", "RVF_ForgeElvenVambrace" },
        { 5, "recipe", "RVF_ForgeElvenGreave" },
        { 5, "recipe", "RVF_ForgeElvenGorget" },
        { 6, "technique", "elven_hush" },
        { 6, "recipe", "RVF_ForgeElvenPauldron" },
        { 6, "recipe", "RVF_ForgeElvenCuisse" },
        { 6, "recipe", "RVF_ForgeElvenGauntlets" },
        { 6, "recipe", "RVF_ForgeElvenHelm" },
        { 7, "recipe", "RVF_ForgeElvenCuirass" },
        { 8, "recipe", "RVF_TemperHeirloom" },
    },
    half = {
        { 1, "recipe", "RVF_BakeWaybread" },
        { 3, "technique", "elven_eye" },
        { 3, "recipe", "RVF_SewElvenCloak" },
        { 4, "recipe", "RVF_SewElvenRobe" },
        { 4, "recipe", "RVF_ForgeMoonsteel" },
        { 4, "recipe", "RVF_ForgeElvenDagger" },
        { 5, "recipe", "RVF_ForgeElvenShortsword" },
        { 5, "recipe", "RVF_ForgeElvenMail" },
        { 5, "recipe", "RVF_ForgeElvenBoots" },
        { 5, "recipe", "RVF_ForgeElvenVambrace" },
        { 5, "recipe", "RVF_ForgeElvenGreave" },
    },
}
B.ELVEN_EXTRA_SONG = { woodelf = { 4, "ironbark" } }

B.ELVEN_STAVES = {
    ["Fletcher.BowStave"] = true, ["Fletcher.BowStaveSeasoned"] = true,
    ["Fletcher.LongbowStave"] = true, ["Fletcher.LongbowStaveSeasoned"] = true,
}

function B.isElvenHood(fullType)
    return fullType ~= nil and fullType:find("^RVFBody%.ElvenCloakHood") ~= nil
end

function B.loreOf(rec)
    local h = rec and B.heritages[rec.heritage]
    if not (h and h.elven) then return {} end
    local level = rec.genes and rec.genes.level or 1
    local out = {}
    for _, e in ipairs(h.noImplants and B.ELVEN_LORE.full or B.ELVEN_LORE.half) do
        if level >= e[1] then table.insert(out, { kind = e[2], id = e[3] }) end
    end
    local extra = B.ELVEN_EXTRA_SONG[rec.heritage]
    if extra and level >= extra[1] then table.insert(out, { kind = "sing", id = extra[2] }) end
    return out
end

function B.songsOf(rec)
    local songs = {}
    for _, e in ipairs(B.loreOf(rec)) do
        if e.kind == "sing" then table.insert(songs, e.id) end
    end
    return songs
end

function B.fletcher()
    return Fletcher and (Fletcher.API_VERSION or 0) >= 2 and Fletcher or nil
end

local function registerWithFletcher()
    local F = B.fletcher()
    if not F or B.fletcherDone then return end
    B.fletcherDone = true
    F.registerWood("sunbark", { order = 0, damage = 1.14, range = 3, wear = 0.7, rare = true })
    F.registerWood("ironbark", { order = 0, damage = 1.06, range = 1, wear = 0.45, rare = true })
    F.registerTechnique("elven_eye", { order = 20, mul = { spreadMul = 0.8 } })
    F.registerTechnique("elven_hush", { order = 21, sound = 0.5 })
end

registerWithFletcher()
Events.OnGameBoot.Add(registerWithFletcher)
