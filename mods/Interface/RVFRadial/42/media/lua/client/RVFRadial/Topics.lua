require "RVFRadial/Core"

-- What an action is about: its picture, and through the picture its place among the eight categories.

local R = RVFRadial
local Topics = {}
R.Topics = Topics

-- getTexture gives a picture of the game's texture packs with the same file name first, so ours start with rvf_.
local PICTURES = "media/ui/RVFUI/actions/rvf_"

-- Clockwise from the top. A category never changes its place, so the hand can learn it.
Topics.categories = {
    { id = "rest", picture = "bed", color = { r = 0.70, g = 0.60, b = 0.94 } },
    { id = "water", picture = "faucet", color = { r = 0.36, g = 0.78, b = 0.84 } },
    { id = "cook", picture = "pot", color = { r = 0.45, g = 0.78, b = 0.39 } },
    { id = "power", picture = "lamp", color = { r = 0.94, g = 0.77, b = 0.28 } },
    { id = "build", picture = "repair", color = { r = 0.42, g = 0.61, b = 0.91 } },
    { id = "ground", picture = "hand", color = { r = 0.87, g = 0.54, b = 0.38 } },
    { id = "doors", picture = "door", color = { r = 0.79, g = 0.78, b = 0.74 } },
    { id = "more", picture = "more", unknown = "mod", color = { r = 0.60, g = 0.63, b = 0.65 } },
}

local HOLDS = {
    rest = "bed sleep ground sofa chair meditate stand",
    water = "drink fill wash clothes shower toilet washer dryer faucet water pour pipe",
    cook = "pot stove microwave fridge campfire match extinguisher grill fireplace settings",
    power = "lamp lampoff lamps tv radio thermometer engine battery panel plug headlight horn",
    build = "hammer repair wrench saw barricade remodel mechanics tire fuel carwash shield crafting roof antenna",
    ground = "search searchoff hand grab place corpse shovel axe plant grass fish trap broom glass paw compost pickaxe hook package",
    doors = "door doorclosed lock key window curtain blinds awning ladder climb walk cardoor exit seat trailer slideout slidein bay rope",
    more = "medical people trade home info list more mod",
}

local categoryOf = {}
for id, pictures in pairs(HOLDS) do
    for picture in pictures:gmatch("%S+") do categoryOf[picture] = id end
end

-- The game's own actions, by the function each one runs.
local FUNCTIONS = {
    ISWorldObjectContextMenu = {
        bed = "onRest onGetOnBed",
        sleep = "onSleep",
        ground = "onSitOnGround",
        drink = "onDrink",
        fill = "onTakeWater onAddFluidFromItem onFluidTransfer onWaterDispenserBottle",
        wash = "onWashYourself",
        clothes = "onWashClothing",
        washer = "onToggleClothingWasher onToggleComboWasherDryer onSetComboWasherDryerMode",
        dryer = "onToggleClothingDryer",
        water = "onFluidInfo",
        pour = "onFluidEmpty",
        pipe = "onPlumbItem",
        stove = "onToggleStove",
        settings = "onStoveSetting onMicrowaveSetting",
        extinguisher = "onRemoveFire",
        fireplace = "onClearAshes",
        lamp = "onToggleLight onToggleThumpableLight onLightBulb onLightModify",
        battery = "onLightBattery",
        radio = "activateRadio",
        plug = "onPlugUnplug onPlugGenerator",
        engine = "onActivateGenerator onFixGenerator onInfoGenerator onTakeGenerator",
        fuel = "onAddFuelGenerator onTakeFuelNew onInsertFuel onRemoveFuel",
        barricade = "onBarricade onUnbarricade onUnbarricadeMetal onUnbarricadeMetalBar",
        hammer = "onDestroy",
        grab = "onGrabWItem onGrabHalfWItems onGrabAllWItems onGrabCorpseItem handleGrabWorldItem",
        place = "onExtendedPlacement",
        corpse = "onBuryCorpse onBurnCorpse onThrowCorpseOverFence onThrowCorpseThroughWindow",
        shovel = "onDigGraves onFillGrave onExcavateStairs",
        axe = "onChopTree onRemoveGroundCoverItemStump",
        pickaxe = "onRemoveGroundCoverItemPickAxe onRemoveGroundCoverItemHammerOrPickAxe onPickupGroundCoverItem",
        grass = "onRemoveGrass onScytheGrass onRemovePlant onRakeDung",
        fish = "onFishingNet onCheckFishingNet onRemoveFishingNet onAddBaitToFishingNet onAddBaitToWater openFishWindow doCreateChumOptions",
        trap = "onTakeTrap",
        broom = "onCleanBlood onCleanGraffiti",
        glass = "onPickupBrokenGlass onRemoveBrokenGlass",
        paw = "onAttachAnimalToTree",
        compost = "onGetCompost onAddCompost",
        hook = "onButcherHook",
        door = "onOpenCloseDoor onForceOpen",
        lock = "onLockDoor onUnLockDoor onPutPadlock onRemovePadlock onPutDigitalPadlock onRemoveDigitalPadlock onSetDigitalCode onCheckDigitalCode",
        key = "onGetDoorKey",
        window = "onOpenCloseWindow onSmashWindow",
        curtain = "onOpenCloseCurtain onAddSheet onRemoveCurtain",
        ladder = "onClimbLadder",
        climb = "onClimbOverFence onClimbThroughWindow",
        rope = "onAddSheetRope onRemoveSheetRope onClimbSheetRope",
        walk = "onWalkTo",
        medical = "onMedicalCheck",
        people = "onCheckStats onWakeOther",
        trade = "onTrade",
        home = "onViewSafeHouse onTakeSafeHouse onClaimWar",
    },
    ISVehicleMenu = {
        sleep = "onSleep",
        engine = "onStartEngine onShutOff",
        key = "onHotwire",
        headlight = "onToggleHeadlights onLightbar",
        thermometer = "onToggleHeater",
        horn = "onHorn onHornStart",
        radio = "onSignalDevice",
        mechanics = "onMechanic onInfo",
        saw = "onRemoveBurntVehicle",
        carwash = "onWash",
        cardoor = "onEnter onEnterAux onOpenDoor onCloseDoor",
        exit = "onExit onExitAux",
        seat = "onSwitchSeat onShowSeatUI",
        lock = "onLockDoor onUnlockDoor onToggleTrunkLocked onEnableAlarm onDisableAlarm",
        trailer = "onAttachTrailer onDetachTrailer",
        paw = "onAddAnimalFromHandsInTrailer onAddAnimalInTrailer onCheckAnimalInside onRemoveAnimalFromTrailer",
        walk = "onRoadtrip",
    },
    ISVehiclePartMenu = {
        fuel = "onAddFuelNew onTakeFuelNew onAddGasoline onTakeGasoline onPumpGasoline",
        tire = "onInflateTire onDeflateTire",
        wrench = "onInstallPart onUninstallPart",
        window = "onOpenCloseWindow onSmashWindow",
        lock = "onLockDoor onUnlockDoor onLockDoors",
        radio = "onDeviceOptions",
    },
    ISFarmingMenu = {
        plant = "onAphidsCure onCompost onFertilize onFliesCure onHarvest onInfo onMildewCure onSeed onSlugsCure onWater",
        shovel = "onPlow onShovel",
    },
    AnimalContextMenu = {
        paw = "onAddBucketMilk onAnimalInfo onAttachAnimal onButcherAnimal onDetachAnimal onDetachAnimalTree onFeedAnimalFood onGetAnimalBones onGiveWater onKillAnimal onLure onMilkAnimal onPetAnimal onPickupAnimal onShearAnimal",
    },
    ISAnimalTracksMenu = { paw = "onGrab inspect inspectIsoTrack" },
    ISHutchMenu = { paw = "onInfo onPutAnimalInsideHutch onToggleDoor onToggleEggHatchDoor" },
    ISFeedingTroughMenu = { paw = "onAddWater onEmptyWater onInfo" },
    ISCampingMenu = {
        campfire = "onAddAllFuel onAddFuel onAddMultipleFuel onDisplayInfo onRemoveCampfire",
        match = "onLightFromKindle onLightFromLiterature onLightFromPetrol",
        extinguisher = "onPutOutCampfire",
        corpse = "onDropCorpse",
    },
    ISBBQMenu = { grill = "onDisplayInfo onInsertPropaneTank onRemovePropaneTank onToggle", extinguisher = "onExtinguish" },
    ISTrapMenu = { trap = "onAddBait onCheckTrap onPlaceTrap onRemoveBait onRemoveTrap" },
    ISEntityBuildMenu = { hammer = "onBuildEntity" },
    ISBuildMenu = { shovel = "onCreateRamp" },
    ISDisassembleMenu = { saw = "disassemble" },
    ISMoveableContextMenu = { place = "openMovableCursor" },
}

-- The tour coach's actions, by the name of the picture the coach gives them.
local COACH_PICTURES = {
    door = "door", lock = "lock", aboard = "walk", stepOff = "exit", getIn = "cardoor", repair = "wrench", bay = "bay",
    sit = "sofa", getUp = "stand", lie = "bed", sleep = "sleep", slideOut = "slideout", slideIn = "slidein",
    remodel = "remodel", light = "lamp", shade = "blinds", climate = "thermometer", armour = "shield", shutter = "blinds",
    cutOff = "saw", powerPanel = "panel", shoreCord = "plug", drink = "drink", wash = "wash", bottle = "fill",
    addFuel = "campfire", lightFire = "match", putOut = "extinguisher", roof = "roof", mast = "antenna", brush = "broom",
    water = { sink = "faucet", shower = "shower", toilet = "toilet", dispenser = "water", barrel = "water" },
    knobs = { oven = "settings", microwave = "settings" },
    device = { tv = "tv", radio = "radio" },
}

local MACHINE_PICTURES = {
    stove = "stove", microwave = "microwave", clothingwasher = "washer", clothingdryer = "dryer", fridge = "fridge",
}

-- For actions of other mods and our own, by the English words they are known by. The first line that fits counts.
local WORDS = {
    { "meditate", "meditate" }, { "^sleep", "sleep" }, { "enough to sleep", "sleep" }, { "^lie ", "bed" }, { "^rest$", "bed" }, { "^get up", "stand" },
    { "^sit on ground", "ground" }, { "^sit on the ground", "ground" }, { "^sit in the driver", "seat" }, { "^sit in the passenger", "seat" },
    { "^sit at", "chair" }, { "^sit ", "sofa" },
    { "^drink", "drink" }, { "^wash yourself", "wash" }, { "vehicle windows", "carwash" }, { "windshield", "carwash" }, { "^wipers", "carwash" },
    { "^wash ", "clothes" },
    { "washer", "washer" }, { "dryer", "dryer" }, { "^take a shower", "shower" },
    { "oven settings", "settings" }, { "microwave settings", "settings" }, { "microwave", "microwave" }, { "oven", "stove" },
    { "^light the", "match" }, { "^put out the", "extinguisher" },
    { "^turn off the .*light", "lampoff" }, { "^turn off every light", "lampoff" }, { "^turn on .*light", "lamp" }, { "^lights$", "lamps" },
    { "tv", "tv" }, { "television", "tv" }, { "radio", "radio" }, { "heating", "thermometer" },
    { "battery charger", "battery" }, { "power panel", "panel" }, { "generator", "engine" },
    { "tires", "tire" }, { "tyres", "tire" }, { "mechanics", "mechanics" }, { "salvage vehicle", "saw" }, { "refuel", "fuel" }, { "^push vehicle", "walk" },
    { "^build$", "hammer" }, { "^building craft", "hammer" }, { "^more builds", "crafting" }, { "^remodel", "remodel" }, { "^disassemble", "saw" }, { "knox buildworks", "remodel" },
    { "^search for items", "search" }, { "^stop searching", "searchoff" },
    { "^check door", "info", "doors" }, { "^check window", "info", "doors" }, { "^do not re%-equip", "settings", "more" },
    { "awning", "awning" }, { "shade", "blinds" }, { "windscreen curtain", "curtain" }, { "^slide", "slideout" }, { "luggage bay", "bay" }, { "trunk", "bay" }, { "^enter ", "cardoor" }, { "^exit ", "exit" },
    { "^step aboard", "walk" }, { "^step off", "exit" }, { "^get in", "cardoor" },
    { "^open door", "door" }, { "^close door", "door" }, { "^open the door", "door" }, { "^close the door", "door" },
    { "^lock ", "lock" }, { "^unlock ", "key" }, { "^walk to", "walk" },
    { "body and implants", "medical" }, { "^bases$", "home" }, { "connected base", "home" }, { "^%[a%-life", "people" },
    { "fish tank", "fish", "more" },
    { "^wet bath laundry", "washer", "build" }, { "^wet bath med", "medical", "build" }, { "^armory", "shield", "build" }, { "^guard post", "shield", "build" },
    { "^workshop", "hammer", "build" }, { "^workbench", "hammer", "build" }, { "^storage hold", "package", "build" }, { "^lockers", "package", "build" },
    { "^bunk", "bed", "build" }, { "^crew bunks", "bed", "build" }, { "^drop down bunks", "bed", "build" }, { "^twin beds", "bed", "build" },
    { "^canning", "pot", "build" }, { "^pantry", "fridge", "build" }, { "^party lounge", "sofa", "build" }, { " coach$", "home", "build" },
    { "^bath", "shower", "build" }, { "^bedroom", "bed", "build" }, { "^galley", "pot", "build" }, { "^hall$", "door", "build" }, { "^lounge", "sofa", "build" },
}

function Topics.pictures()
    local names = {}
    for picture in pairs(categoryOf) do names[#names + 1] = picture end
    return names
end

function Topics.holds(picture)
    return categoryOf[picture]
end

local byFunction, byTexture

local function readFunctions()
    byFunction = {}
    for owner, pictures in pairs(FUNCTIONS) do
        local functions = _G[owner]
        for picture, names in pairs(pictures) do
            for name in names:gmatch("%S+") do
                local fn = type(functions) == "table" and functions[name]
                if fn then byFunction[fn] = picture end
            end
        end
    end
end

local function readTextures()
    byTexture = {}
    local function learn(texture, picture)
        if type(texture) == "string" then texture = getTexture(texture) end
        if texture then byTexture[texture] = picture end
    end
    local coach = TRV_TourCoach and TRV_TourCoach.Icons or {}
    for name, picture in pairs(COACH_PICTURES) do
        if type(picture) == "table" then
            for kind, own in pairs(picture) do learn(coach[name] and coach[name][kind], own) end
        else
            learn(coach[name], picture)
        end
    end
    for name, picture in pairs(MACHINE_PICTURES) do learn(ContainerButtonIcons and ContainerButtonIcons[name], picture) end
end

-- Other mods replace the game's functions at any time, so what they are is read again for every menu.
function Topics.refresh()
    readFunctions()
    readTextures()
end

local function byWords(name)
    name = tostring(name):lower()
    for _, line in ipairs(WORDS) do
        if name:find(line[1]) then return line[2], line[3] end
    end
    return nil
end

local function runs(entry)
    local standing = ISContextMenu and entry.fn ~= nil and entry.fn == ISContextMenu.onGetUpAndThen
    return standing and entry.args[2] or entry.fn
end
Topics.runs = runs

function Topics.ofGame(entry)
    local fn = runs(entry)
    return fn and byFunction[fn] or nil
end

-- The picture and category of an entry, nil when nothing tells what it is about.
function Topics.of(entry)
    if entry.picture then return entry.picture, entry.category or categoryOf[entry.picture] end
    local picture, category = Topics.ofGame(entry), nil
    if not picture then picture, category = byWords(entry.name) end
    if not picture and entry.icon then
        local icon = entry.icon
        if type(icon) == "string" then icon = getTexture(icon) end
        picture = icon and byTexture[icon]
    end
    if not picture then return nil end
    return picture, category or categoryOf[picture]
end

function Topics.describe(entry, from)
    local picture, category = Topics.of(entry)
    entry.picture = picture or (from and from.picture)
    entry.category = category or (from and from.category) or "more"
    return entry
end

function Topics.texture(picture)
    return picture and getTexture(PICTURES .. picture .. ".png") or nil
end

function Topics.category(id)
    for _, category in ipairs(Topics.categories) do
        if category.id == id then return category end
    end
    return nil
end
