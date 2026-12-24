-- Blox Fruits / Storm Overcast UI — Auto Quest, Farm, ESP, Teleports
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local VirtualInputManager = game:GetService("VirtualInputManager")
local TweenService = game:GetService("TweenService")

local LP = Players.LocalPlayer
local PlayerGui = LP:WaitForChild("PlayerGui")

-- ===== ПАЛИТРА ПАСМУРНОЙ ПОГОДЫ =====
local C = {
    windowBg   = Color3.fromRGB(18, 22, 28),
    skyTop     = Color3.fromRGB(34, 40, 50),
    skyMid     = Color3.fromRGB(92, 104, 116),
    skyHorizon = Color3.fromRGB(176, 184, 190),
    hillFar    = Color3.fromRGB(62, 84, 74),
    hillNear   = Color3.fromRGB(24, 42, 34),
    forest     = Color3.fromRGB(15, 28, 22),
    fog        = Color3.fromRGB(198, 206, 214),
    rain       = Color3.fromRGB(200, 220, 235),
    droplet    = Color3.fromRGB(210, 226, 236),
    panel      = Color3.fromRGB(24, 30, 38),
    panelHover = Color3.fromRGB(36, 46, 58),
    stroke     = Color3.fromRGB(150, 168, 182),
    text       = Color3.fromRGB(236, 242, 246),
    textDim    = Color3.fromRGB(160, 174, 186),
    accent     = Color3.fromRGB(118, 178, 140),
    accentDim  = Color3.fromRGB(64, 108, 84),
    sliderBg   = Color3.fromRGB(54, 64, 76),
    danger     = Color3.fromRGB(188, 82, 90),
}

-- ===== СОСТОЯНИЕ =====
local State = {
    AutoFarm = false,
    AutoQuest = false,
    BossFarm = false,
    ESP = false,
    AutoFish = false,
    Noclip = false,
    AutoSkill = true,
    Speed = 64,
    Jump = 50,
}

local running = true
local espItems = {}
local originalCollision = setmetatable({}, { __mode = "k" })
local activeQuestMob = nil
local currentQuestKey = nil
local lastQuestTry = 0

-- ===== УТИЛИТЫ =====
local function getChar() return LP.Character end
local function getRoot()
    local c = getChar()
    return c and c:FindFirstChild("HumanoidRootPart")
end

local function getEnemiesFolders()
    local list = {}
    local e = workspace:FindFirstChild("Enemies")
    if e then table.insert(list, e) end
    local wo = workspace:FindFirstChild("_WorldOrigin")
    if wo then
        local e2 = wo:FindFirstChild("Enemies")
        if e2 then table.insert(list, e2) end
    end
    return list
end

local SEA_BY_PLACE = {
    [2753915549] = "Sea1",
    [4442272183] = "Sea2",
    [7449423635] = "Sea3",
}

local QuestData = {
    Sea1 = {
        {1, "BanditQuest1", 1, "Bandit"},
        {10, "JungleQuest", 1, "Monkey"},
        {15, "JungleQuest", 2, "Gorilla"},
        {30, "BuggyQuest1", 1, "Pirate"},
        {40, "BuggyQuest1", 2, "Brute"},
        {60, "DesertQuest", 1, "Desert Bandit"},
        {75, "DesertQuest", 2, "Desert Officer"},
        {90, "SnowQuest", 1, "Snow Bandit"},
        {100, "SnowQuest", 2, "Snowman"},
        {120, "MarineQuest2", 1, "Chief Petty Officer"},
        {150, "SkyQuest", 1, "Sky Bandit"},
        {175, "SkyQuest", 2, "Dark Master"},
        {190, "PrisonerQuest", 1, "Prisoner"},
        {210, "PrisonerQuest", 2, "Dangerous Prisoner"},
        {225, "ImpelQuest", 1, "Ruthless Prisoner"},
        {250, "ColosseumQuest", 1, "Toga Warrior"},
        {275, "ColosseumQuest", 2, "Gladiator"},
        {300, "MagmaQuest", 1, "Military Soldier"},
        {325, "MagmaQuest", 2, "Military Spy"},
        {375, "FishmanQuest", 1, "Fishman Warrior"},
        {400, "FishmanQuest", 2, "Fishman Commando"},
        {450, "SkyExp1Quest", 1, "God's Guard"},
        {475, "SkyExp1Quest", 2, "Shanda"},
        {525, "SkyExp2Quest", 1, "Royal Squad"},
        {550, "SkyExp2Quest", 2, "Royal Soldier"},
        {625, "FountainQuest", 1, "Galley Pirate"},
        {650, "FountainQuest", 2, "Galley Captain"},
    },
    Sea2 = {
        {700, "Area1Quest", 1, "Raider"},
        {725, "Area1Quest", 2, "Mercenary"},
        {775, "Area2Quest", 1, "Swan Pirate"},
        {800, "Area2Quest", 2, "Factory Staff"},
        {875, "MarineQuest3", 1, "Marine Lieutenant"},
        {900, "MarineQuest3", 2, "Marine Captain"},
        {950, "ZombieQuest", 1, "Zombie"},
        {975, "ZombieQuest", 2, "Vampire"},
        {1000, "SnowMountainQuest", 1, "Snow Trooper"},
        {1050, "SnowMountainQuest", 2, "Winter Warrior"},
        {1100, "IceSideQuest", 1, "Lab Subordinate"},
        {1125, "IceSideQuest", 2, "Horned Warrior"},
        {1175, "FireSideQuest", 1, "Magma Ninja"},
        {1200, "FireSideQuest", 2, "Lava Pirate"},
        {1250, "ShipQuest1", 1, "Ship Deckhand"},
        {1275, "ShipQuest1", 2, "Ship Engineer"},
        {1300, "ShipQuest2", 1, "Ship Steward"},
        {1325, "ShipQuest2", 2, "Ship Officer"},
        {1350, "FrostQuest", 1, "Arctic Warrior"},
        {1375, "FrostQuest", 2, "Snow Lurker"},
        {1425, "ForgottenQuest", 1, "Sea Soldier"},
        {1450, "ForgottenQuest", 2, "Water Fighter"},
    },
    Sea3 = {
        {1500, "PiratePortQuest", 1, "Pirate Millionaire"},
        {1525, "PiratePortQuest", 2, "Pistol Billionaire"},
        {1575, "DragonCrewQuest", 1, "Dragon Crew Warrior"},
        {1600, "DragonCrewQuest", 2, "Dragon Crew Archer"},
        {1625, "VenomCrewQuest", 1, "Hydra Enforcer"},
        {1650, "VenomCrewQuest", 2, "Venomous Assailant"},
        {1700, "MarineTreeIsland", 1, "Marine Commodore"},
        {1725, "MarineTreeIsland", 2, "Marine Rear Admiral"},
        {1775, "DeepForestIsland3", 1, "Fishman Raider"},
        {1800, "DeepForestIsland3", 2, "Fishman Captain"},
        {1825, "DeepForestIsland", 1, "Forest Pirate"},
        {1850, "DeepForestIsland", 2, "Mythological Pirate"},
        {1900, "DeepForestIsland2", 1, "Jungle Pirate"},
        {1925, "DeepForestIsland2", 2, "Musketeer Pirate"},
        {1975, "HauntedQuest1", 1, "Reborn Skeleton"},
        {2000, "HauntedQuest1", 2, "Living Zombie"},
        {2025, "HauntedQuest2", 1, "Demonic Soul"},
        {2050, "HauntedQuest2", 2, "Posessed Mummy"},
        {2075, "NutsIslandQuest", 1, "Peanut Scout"},
        {2100, "NutsIslandQuest", 2, "Peanut President"},
        {2125, "IceCreamIslandQuest", 1, "Ice Cream Chef"},
        {2150, "IceCreamIslandQuest", 2, "Ice Cream Commander"},
        {2200, "CakeQuest1", 1, "Cookie Crafter"},
        {2225, "CakeQuest1", 2, "Cake Guard"},
        {2250, "CakeQuest2", 1, "Baking Staff"},
        {2275, "CakeQuest2", 2, "Head Baker"},
        {2300, "ChocQuest1", 1, "Cocoa Warrior"},
        {2325, "ChocQuest1", 2, "Chocolate Bar Battler"},
        {2350, "ChocQuest2", 1, "Sweet Thief"},
        {2375, "ChocQuest2", 2, "Candy Rebel"},
        {2400, "CandyQuest1", 1, "Candy Pirate"},
        {2425, "CandyQuest1", 2, "Snow Demon"},
        {2450, "TikiQuest1", 1, "Isle Outlaw"},
        {2475, "TikiQuest1", 2, "Island Boy"},
        {2500, "TikiQuest2", 1, "Sun-kissed Warrior"},
        {2525, "TikiQuest2", 2, "Isle Champion"},
        {2550, "TikiQuest3", 1, "Serpent Hunter"},
        {2575, "TikiQuest3", 2, "Skull Slayer"},
        {2600, "SubmergedQuest1", 1, "Reef Bandit"},
        {2625, "SubmergedQuest1", 2, "Coral Pirate"},
        {2650, "SubmergedQuest2", 1, "Sea Chanter"},
        {2675, "SubmergedQuest2", 2, "Ocean Prophet"},
        {2700, "SubmergedQuest3", 1, "High Disciple"},
        {2725, "SubmergedQuest3", 2, "Grand Devotee"},
    },
}

local function getLevel()
    local data = LP:FindFirstChild("Data")
    local lvl = data and data:FindFirstChild("Level")
    if lvl then return tonumber(lvl.Value) or 1 end

    local attr = LP:GetAttribute("Level")
    if attr then return tonumber(attr) or 1 end

    local pg = LP:FindFirstChild("PlayerGui")
    local main = pg and pg:FindFirstChild("Main")
    local levelFrame = main and main:FindFirstChild("Level")
    local frame = levelFrame and levelFrame:FindFirstChild("Frame")
    local label = frame and frame:FindFirstChild("Lv")
    if label and label.Text then
        local digits = label.Text:match("%d+")
        if digits then return tonumber(digits) or 1 end
    end
    return 1
end

local function getCurrentSea()
    local known = SEA_BY_PLACE[game.PlaceId]
    if known then return known end
    local lvl = getLevel()
    if lvl >= 1500 then return "Sea3" end
    if lvl >= 700 then return "Sea2" end
    return "Sea1"
end

local function getBestQuest(level)
    local sea = getCurrentSea()
    local list = QuestData[sea]
    if not list then return nil end
    local best = nil
    for _, e in ipairs(list) do
        if level >= e[1] then
            best = { id = e[2], stage = e[3], mob = e[4], minLevel = e[1] }
        else
            break
        end
    end
    return best
end

local function getQuestRemote()
    local remotes = ReplicatedStorage:FindFirstChild("Remotes")
    return remotes and remotes:FindFirstChild("CommF_")
end

local BossKeywords = {
    "gorilla king","bobby","yeti","vice admiral","greybeard","thunder god","wysper",
    "chief warden","swan","magma admiral","fishman lord","cyborg","diamond","jeremy",
    "fajita","don swan","smoke admiral","awakened ice admiral","tide keeper","stone",
    "island empress","kilo admiral","captain elephant","beautiful pirate","soul reaper","cake prince"
}

local function isBossModel(model)
    if model:GetAttribute("IsBoss") == true then return true end
    local lower = model.Name:lower()
    for _, kw in ipairs(BossKeywords) do
        if lower:find(kw, 1, true) then return true end
    end
    return false
end

local function getNearestEnemy(bossOnly, wantedName)
    local root = getRoot()
    if not root then return nil end
    local folders = getEnemiesFolders()
    if #folders == 0 then return nil end

    local best, bestDist = nil, math.huge
    local wantedLower = wantedName and wantedName:lower() or nil

    for _, folder in ipairs(folders) do
        for _, model in ipairs(folder:GetChildren()) do
            if model:IsA("Model") then
                local hum = model:FindFirstChildOfClass("Humanoid")
                local hrp = model:FindFirstChild("HumanoidRootPart")
                if hum and hrp and hum.Health > 0 then
                    local lower = model.Name:lower()
                    local boss = isBossModel(model)
                    local nameOk = true
                    if wantedLower then
                        nameOk = lower:find(wantedLower, 1, true) ~= nil
                    end
                    if nameOk and (not bossOnly or boss) then
                        local d = (root.Position - hrp.Position).Magnitude
                        if d < bestDist then best, bestDist = model, d end
                    end
                end
            end
        end
    end
    return best, bestDist
end

local function equipTool()
    local c = getChar()
    if not c then return nil end
    local hum = c:FindFirstChildOfClass("Humanoid")
    if not hum then return nil end

    local cur = c:FindFirstChildOfClass("Tool")
    if cur then return cur end

    local bp = LP:FindFirstChildOfClass("Backpack")
    if bp then
        for _, t in ipairs(bp:GetChildren()) do
            if t:IsA("Tool") then
                pcall(function() hum:EquipTool(t) end)
                return t
            end
        end
    end
    return nil
end

local lastAttack = 0
local function attackOnce()
    local now = tick()
    if now - lastAttack < 0.18 then return end
    lastAttack = now

    local tool = equipTool()
    if tool then pcall(function() tool:Activate() end) end

    pcall(function()
        VirtualInputManager:SendMouseButtonEvent(0, 0, 0, true, game, 1)
        VirtualInputManager:SendMouseButtonEvent(0, 0, 0, false, game, 1)
    end)

    if State.AutoSkill then
        for _, key in ipairs({"Z", "X", "C", "V", "F"}) do
            pcall(function()
                VirtualInputManager:SendKeyEvent(true, key, false, game)
                task.wait(0.015)
                VirtualInputManager:SendKeyEvent(false, key, false, game)
            end)
        end
    end
end

-- ===== УДАЛЕНИЕ СТАРОГО GUI =====
local old = PlayerGui:FindFirstChild("NoLagUI")
if old then old:Destroy() end

local gui = Instance.new("ScreenGui")
gui.Name = "NoLagUI"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = PlayerGui

local main = Instance.new("Frame")
main.Name = "Main"
main.Size = UDim2.fromOffset(660, 460)
main.Position = UDim2.new(0.5, -330, 0.5, -230)
main.BackgroundColor3 = C.windowBg
main.BackgroundTransparency = 0.12
main.BorderSizePixel = 0
main.ClipsDescendants = true
main.Parent = gui

local mainCorner = Instance.new("UICorner")
mainCorner.CornerRadius = UDim.new(0, 14)
mainCorner.Parent = main

local mainStroke = Instance.new("UIStroke")
mainStroke.Color = C.stroke
mainStroke.Thickness = 1
mainStroke.Transparency = 0.55
mainStroke.Parent = main

-- ===== АТМОСФЕРНЫЙ СЛОЙ (НЕБО, ГОРЫ, ТУМАН, ДОЖДЬ, КАПЛИ) =====
local atmosphere = Instance.new("Frame")
atmosphere.Name = "Atmosphere"
atmosphere.Size = UDim2.new(1, 0, 1, 0)
atmosphere.BackgroundTransparency = 1
atmosphere.ClipsDescendants = true
atmosphere.ZIndex = 1
atmosphere.Parent = main

-- Небо: градиент
local sky = Instance.new("Frame")
sky.Size = UDim2.new(1, 0, 1, 0)
sky.BackgroundColor3 = C.skyMid
sky.BorderSizePixel = 0
sky.ZIndex = 1
sky.Parent = atmosphere
local skyGrad = Instance.new("UIGradient")
skyGrad.Rotation = 90
skyGrad.Color = ColorSequence.new({
    ColorSequenceKeypoint.new(0.0, C.skyTop),
    ColorSequenceKeypoint.new(0.45, C.skyMid),
    ColorSequenceKeypoint.new(0.68, C.skyHorizon),
    ColorSequenceKeypoint.new(0.82, Color3.fromRGB(118, 132, 126)),
    ColorSequenceKeypoint.new(1.0, C.forest),
})
skyGrad.Parent = sky

-- Свечение у горизонта (как в просвете между тучами)
local glow = Instance.new("Frame")
glow.Name = "Glow"
glow.Size = UDim2.fromOffset(360, 110)
glow.Position = UDim2.new(0.5, -180, 0.36, 0)
glow.BackgroundColor3 = Color3.fromRGB(238, 232, 218)
glow.BackgroundTransparency = 0.78
glow.BorderSizePixel = 0
glow.ZIndex = 2
glow.Parent = atmosphere
local glowCorner = Instance.new("UICorner")
glowCorner.CornerRadius = UDim.new(1, 0)
glowCorner.Parent = glow

TweenService:Create(glow, TweenInfo.new(5.5, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), {
    BackgroundTransparency = 0.88,
    Size = UDim2.fromOffset(400, 125),
    Position = UDim2.new(0.5, -200, 0.35, 0),
}):Play()

-- Дальние холмы
local function makeHill(size, pos, rot, color, trans, z)
    local f = Instance.new("Frame")
    f.Size = size
    f.Position = pos
    f.BackgroundColor3 = color
    f.BackgroundTransparency = trans
    f.BorderSizePixel = 0
    f.Rotation = rot
    f.ZIndex = z
    f.Parent = atmosphere
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(1, 0)
    c.Parent = f
    return f
end

makeHill(UDim2.fromOffset(240, 130), UDim2.new(0.28, -120, 0.44, 0), 0, C.hillFar, 0.55, 3)
makeHill(UDim2.fromOffset(260, 150), UDim2.new(0.68, -130, 0.42, 0), 0, C.hillFar, 0.55, 3)
makeHill(UDim2.fromOffset(300, 260), UDim2.new(-0.12, 0, 0.28, 0), -24, C.hillNear, 0.25, 4)
makeHill(UDim2.fromOffset(310, 280), UDim2.new(0.78, 0, 0.26, 0), 24, C.hillNear, 0.25, 4)

-- Лесная долина внизу
local valley = Instance.new("Frame")
valley.Size = UDim2.new(1, 0, 0.42, 0)
valley.Position = UDim2.new(0, 0, 0.58, 0)
valley.BackgroundColor3 = C.forest
valley.BackgroundTransparency = 0.15
valley.BorderSizePixel = 0
valley.ZIndex = 5
valley.Parent = atmosphere
local valleyGrad = Instance.new("UIGradient")
valleyGrad.Rotation = 90
valleyGrad.Transparency = NumberSequence.new({
    NumberSequenceKeypoint.new(0, 1),
    NumberSequenceKeypoint.new(0.35, 0.35),
    NumberSequenceKeypoint.new(1, 0),
})
valleyGrad.Parent = valley

-- Туман (плывущие полупрозрачные полосы)
local fogs = {}
for i = 1, 4 do
    local fog = Instance.new("Frame")
    fog.Size = UDim2.fromOffset(220 + i * 30, 46 + i * 8)
    fog.Position = UDim2.new(-0.3, i * 80, 0.32 + i * 0.055, 0)
    fog.BackgroundColor3 = C.fog
    fog.BackgroundTransparency = 0.82
    fog.BorderSizePixel = 0
    fog.ZIndex = 6
    fog.Parent = atmosphere
    local fc = Instance.new("UICorner")
    fc.CornerRadius = UDim.new(1, 0)
    fc.Parent = fog
    fogs[i] = fog

    local targetX = 1.2
    local startX = -0.35
    local duration = 10 + i * 3
    if i % 2 == 0 then
        fog.Position = UDim2.new(0.9, -i * 80, 0.32 + i * 0.055, 0)
        startX = 1.15
        targetX = -0.35
    end
    TweenService:Create(fog, TweenInfo.new(duration, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), {
        Position = UDim2.new(targetX, 0, fog.Position.Y.Scale, 0)
    }):Play()
end

-- Дождь: массив линий
local rainDrops = {}
for i = 1, 34 do
    local drop = Instance.new("Frame")
    local h = math.random(10, 22)
    drop.Size = UDim2.fromOffset(1, h)
    drop.BackgroundColor3 = C.rain
    drop.BackgroundTransparency = math.random(55, 80) / 100
    drop.BorderSizePixel = 0
    drop.Rotation = math.random(6, 14)
    drop.ZIndex = 7
    drop.Position = UDim2.new(math.random(), 0, math.random(-20, 100) / 100, 0)
    drop.Parent = atmosphere
    rainDrops[i] = {
        frame = drop,
        x = math.random() * 660,
        y = math.random(-60, 460),
        speed = math.random(260, 480) / 100,
        drift = math.random(-12, 18) / 100,
    }
end

-- Капли на стекле
local droplets = {}
for i = 1, 16 do
    local d = Instance.new("Frame")
    local r = math.random(5, 11)
    d.Size = UDim2.fromOffset(r, r)
    d.BackgroundColor3 = C.droplet
    d.BackgroundTransparency = 0.52
    d.BorderSizePixel = 0
    d.ZIndex = 8
    d.Position = UDim2.new(math.random(), 0, math.random(), 0)
    d.Parent = atmosphere

    local dc = Instance.new("UICorner")
    dc.CornerRadius = UDim.new(1, 0)
    dc.Parent = d

    local shine = Instance.new("Frame")
    shine.Size = UDim2.fromOffset(2, 2)
    shine.Position = UDim2.fromOffset(2, 2)
    shine.BackgroundColor3 = Color3.fromRGB(250, 252, 255)
    shine.BackgroundTransparency = 0.15
    shine.BorderSizePixel = 0
    shine.ZIndex = 9
    shine.Parent = d
    local sc = Instance.new("UICorner")
    sc.CornerRadius = UDim.new(1, 0)
    sc.Parent = shine

    droplets[i] = {
        frame = d,
        x = math.random() * 640,
        y = math.random() * 420,
        vy = math.random(4, 12) / 100, -- медленное стекание (некоторые почти статичны)
        r = r,
    }
end

-- ===== ЗАГОЛОВОК =====
local header = Instance.new("Frame")
header.Name = "Header"
header.Size = UDim2.new(1, 0, 0, 44)
header.BackgroundColor3 = Color3.fromRGB(22, 28, 36)
header.BackgroundTransparency = 0.28
header.BorderSizePixel = 0
header.ZIndex = 10
header.Parent = main
local headerCorner = Instance.new("UICorner")
headerCorner.CornerRadius = UDim.new(0, 14)
headerCorner.Parent = header

local title = Instance.new("TextLabel")
title.BackgroundTransparency = 1
title.Position = UDim2.fromOffset(16, 0)
title.Size = UDim2.new(0.6, 0, 1, 0)
title.Font = Enum.Font.GothamMedium
title.Text = "☁  Blox Fruits  /  Storm"
title.TextColor3 = C.text
title.TextSize = 15
title.TextXAlignment = Enum.TextXAlignment.Left
title.ZIndex = 11
title.Parent = header

local btnMin = Instance.new("TextButton")
btnMin.Size = UDim2.fromOffset(28, 28)
btnMin.Position = UDim2.new(1, -72, 0, 8)
btnMin.BackgroundColor3 = C.panel
btnMin.BackgroundTransparency = 0.25
btnMin.BorderSizePixel = 0
btnMin.Text = "–"
btnMin.TextColor3 = C.text
btnMin.Font = Enum.Font.GothamBold
btnMin.TextSize = 14
btnMin.AutoButtonColor = false
btnMin.ZIndex = 11
btnMin.Parent = header
local mCorner = Instance.new("UICorner"); mCorner.CornerRadius = UDim.new(0, 7); mCorner.Parent = btnMin

local btnClose = Instance.new("TextButton")
btnClose.Size = UDim2.fromOffset(28, 28)
btnClose.Position = UDim2.new(1, -38, 0, 8)
btnClose.BackgroundColor3 = C.danger
btnClose.BackgroundTransparency = 0.15
btnClose.BorderSizePixel = 0
btnClose.Text = "✕"
btnClose.TextColor3 = C.text
btnClose.Font = Enum.Font.GothamBold
btnClose.TextSize = 12
btnClose.AutoButtonColor = false
btnClose.ZIndex = 11
btnClose.Parent = header
local cCorner = Instance.new("UICorner"); cCorner.CornerRadius = UDim.new(0, 7); cCorner.Parent = btnClose

-- ===== САЙДБАР =====
local sidebar = Instance.new("Frame")
sidebar.Size = UDim2.new(0, 58, 1, -44)
sidebar.Position = UDim2.new(0, 0, 0, 44)
sidebar.BackgroundColor3 = Color3.fromRGB(18, 24, 32)
sidebar.BackgroundTransparency = 0.35
sidebar.BorderSizePixel = 0
sidebar.ZIndex = 10
sidebar.Parent = main

local tabNames = {"🏠", "⚔", "🗺", "⚙"}
local tabFrames = {}
local tabButtons = {}

for i, icon in ipairs(tabNames) do
    local b = Instance.new("TextButton")
    b.Size = UDim2.fromOffset(42, 42)
    b.Position = UDim2.new(0, 8, 0, 12 + (i - 1) * 50)
    b.BackgroundColor3 = (i == 1) and C.panelHover or C.panel
    b.BackgroundTransparency = (i == 1) and 0.1 or 0.35
    b.BorderSizePixel = 0
    b.Text = icon
    b.TextColor3 = C.text
    b.Font = Enum.Font.GothamBold
    b.TextSize = 18
    b.AutoButtonColor = false
    b.ZIndex = 11
    b.Parent = sidebar
    local cc = Instance.new("UICorner"); cc.CornerRadius = UDim.new(0, 11); cc.Parent = b
    tabButtons[i] = b
end

local content = Instance.new("Frame")
content.Size = UDim2.new(1, -58, 1, -44)
content.Position = UDim2.new(0, 58, 0, 44)
content.BackgroundTransparency = 1
content.ZIndex = 10
content.Parent = main

for i = 1, 4 do
    local f = Instance.new("Frame")
    f.Size = UDim2.new(1, 0, 1, 0)
    f.BackgroundTransparency = 1
    f.Visible = (i == 1)
    f.ZIndex = 10
    f.Parent = content
    tabFrames[i] = f
end

local statusLabel = Instance.new("TextLabel")
statusLabel.BackgroundTransparency = 1
statusLabel.Position = UDim2.new(0, 14, 1, -28)
statusLabel.Size = UDim2.new(1, -28, 0, 20)
statusLabel.Font = Enum.Font.Gotham
statusLabel.Text = "Statut: prêt"
statusLabel.TextColor3 = C.textDim
statusLabel.TextSize = 11
statusLabel.TextXAlignment = Enum.TextXAlignment.Left
statusLabel.ZIndex = 12
statusLabel.Parent = main

local function setStatus(t)
    statusLabel.Text = "Statut: " .. tostring(t)
end

-- Ripple-капля при клике
local function spawnRipple(parent, x, y)
    local ripple = Instance.new("Frame")
    ripple.Size = UDim2.fromOffset(8, 8)
    ripple.Position = UDim2.new(0, x - 4, 0, y - 4)
    ripple.BackgroundColor3 = C.rain
    ripple.BackgroundTransparency = 0.35
    ripple.BorderSizePixel = 0
    ripple.ZIndex = 20
    ripple.Parent = parent
    local rc = Instance.new("UICorner"); rc.CornerRadius = UDim.new(1, 0); rc.Parent = ripple
    TweenService:Create(ripple, TweenInfo.new(0.45, Enum.EasingStyle.Quad), {
        Size = UDim2.fromOffset(64, 64),
        Position = UDim2.new(0, x - 32, 0, y - 32),
        BackgroundTransparency = 1,
    }):Play()
    task.delay(0.5, function() ripple:Destroy() end)
end

-- Стеклянные карточки
local function createCard(parent, titleText, x, y, w, h)
    local card = Instance.new("Frame")
    card.Size = UDim2.fromOffset(w or 280, h or 196)
    card.Position = UDim2.fromOffset(x or 14, y or 14)
    card.BackgroundColor3 = C.panel
    card.BackgroundTransparency = 0.32
    card.BorderSizePixel = 0
    card.ZIndex = 12
    card.Parent = parent

    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 12)
    corner.Parent = card

    local stroke = Instance.new("UIStroke")
    stroke.Color = C.stroke
    stroke.Thickness = 1
    stroke.Transparency = 0.68
    stroke.Parent = card

    local glass = Instance.new("UIGradient")
    glass.Rotation = 90
    glass.Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 0.86),
        NumberSequenceKeypoint.new(0.2, 0.96),
        NumberSequenceKeypoint.new(1, 0.9),
    })
    glass.Parent = card

    local head = Instance.new("TextLabel")
    head.BackgroundTransparency = 1
    head.Position = UDim2.fromOffset(16, 10)
    head.Size = UDim2.new(1, -48, 0, 22)
    head.Font = Enum.Font.GothamMedium
    head.Text = titleText
    head.TextColor3 = C.text
    head.TextSize = 13
    head.TextXAlignment = Enum.TextXAlignment.Left
    head.ZIndex = 13
    head.Parent = card

    local arrow = Instance.new("TextLabel")
    arrow.BackgroundTransparency = 1
    arrow.Position = UDim2.new(1, -30, 0, 10)
    arrow.Size = UDim2.fromOffset(20, 22)
    arrow.Font = Enum.Font.GothamBold
    arrow.Text = "v"
    arrow.TextColor3 = C.textDim
    arrow.TextSize = 12
    arrow.ZIndex = 13
    arrow.Parent = card

    return card
end

local function createToggle(parent, text, y, key, onChange)
    local row = Instance.new("TextButton")
    row.Size = UDim2.new(1, -32, 0, 30)
    row.Position = UDim2.fromOffset(16, y)
    row.BackgroundTransparency = 1
    row.Text = ""
    row.AutoButtonColor = false
    row.ZIndex = 13
    row.Parent = parent

    local box = Instance.new("Frame")
    box.Size = UDim2.fromOffset(18, 18)
    box.Position = UDim2.fromOffset(0, 6)
    box.BackgroundColor3 = State[key] and C.accentDim or C.sliderBg
    box.BackgroundTransparency = 0.25
    box.BorderSizePixel = 0
    box.ZIndex = 13
    box.Parent = row
    local bc = Instance.new("UICorner"); bc.CornerRadius = UDim.new(0, 5); bc.Parent = box

    local check = Instance.new("TextLabel")
    check.BackgroundTransparency = 1
    check.Size = UDim2.new(1, 0, 1, 0)
    check.Font = Enum.Font.GothamBold
    check.Text = "✓"
    check.TextColor3 = C.accent
    check.TextSize = 13
    check.TextTransparency = State[key] and 0 or 1
    check.ZIndex = 14
    check.Parent = box

    local label = Instance.new("TextLabel")
    label.BackgroundTransparency = 1
    label.Position = UDim2.fromOffset(30, 0)
    label.Size = UDim2.new(1, -30, 1, 0)
    label.Font = Enum.Font.Gotham
    label.Text = text
    label.TextColor3 = C.textDim
    label.TextSize = 12
    label.TextXAlignment = Enum.TextXAlignment.Left
    label.ZIndex = 13
    label.Parent = row

    row.MouseEnter:Connect(function()
        TweenService:Create(label, TweenInfo.new(0.14), { TextColor3 = C.text }):Play()
    end)
    row.MouseLeave:Connect(function()
        TweenService:Create(label, TweenInfo.new(0.14), { TextColor3 = C.textDim }):Play()
    end)
    row.MouseButton1Click:Connect(function()
        State[key] = not State[key]
        check.TextTransparency = State[key] and 0 or 1
        TweenService:Create(box, TweenInfo.new(0.16), {
            BackgroundColor3 = State[key] and C.accentDim or C.sliderBg,
        }):Play()
        spawnRipple(row, row.AbsoluteSize.X * 0.5, row.AbsoluteSize.Y * 0.5)
        if onChange then onChange(State[key]) end
    end)
    return row
end

local function createSlider(parent, text, y, key, minV, maxV, step, onChange)
    local holder = Instance.new("Frame")
    holder.Size = UDim2.new(1, -32, 0, 46)
    holder.Position = UDim2.fromOffset(16, y)
    holder.BackgroundTransparency = 1
    holder.ZIndex = 13
    holder.Parent = parent

    local label = Instance.new("TextLabel")
    label.BackgroundTransparency = 1
    label.Size = UDim2.new(0.7, 0, 0, 18)
    label.Font = Enum.Font.Gotham
    label.Text = text
    label.TextColor3 = C.textDim
    label.TextSize = 12
    label.TextXAlignment = Enum.TextXAlignment.Left
    label.ZIndex = 13
    label.Parent = holder

    local valLabel = Instance.new("TextLabel")
    valLabel.BackgroundTransparency = 1
    valLabel.Position = UDim2.new(1, -56, 0, 0)
    valLabel.Size = UDim2.fromOffset(56, 18)
    valLabel.Font = Enum.Font.GothamBold
    valLabel.Text = tostring(math.floor(State[key]))
    valLabel.TextColor3 = C.text
    valLabel.TextSize = 12
    valLabel.TextXAlignment = Enum.TextXAlignment.Right
    valLabel.ZIndex = 13
    valLabel.Parent = holder

    local track = Instance.new("Frame")
    track.Size = UDim2.new(1, 0, 0, 6)
    track.Position = UDim2.fromOffset(0, 26)
    track.BackgroundColor3 = C.sliderBg
    track.BackgroundTransparency = 0.25
    track.BorderSizePixel = 0
    track.ZIndex = 13
    track.Parent = holder
    local tc = Instance.new("UICorner"); tc.CornerRadius = UDim.new(1, 0); tc.Parent = track

    local fill = Instance.new("Frame")
    fill.Size = UDim2.new(0, 0, 1, 0)
    fill.BackgroundColor3 = C.accent
    fill.BackgroundTransparency = 0.1
    fill.BorderSizePixel = 0
    fill.ZIndex = 14
    fill.Parent = track
    local fc = Instance.new("UICorner"); fc.CornerRadius = UDim.new(1, 0); fc.Parent = fill

    local knob = Instance.new("Frame")
    knob.Size = UDim2.fromOffset(15, 15)
    knob.Position = UDim2.new(0, 0, 0.5, -7.5)
    knob.BackgroundColor3 = Color3.fromRGB(228, 238, 244)
    knob.BorderSizePixel = 0
    knob.ZIndex = 15
    knob.Parent = track
    local kc = Instance.new("UICorner"); kc.CornerRadius = UDim.new(1, 0); kc.Parent = knob

    local knobShine = Instance.new("Frame")
    knobShine.Size = UDim2.fromOffset(4, 4)
    knobShine.Position = UDim2.fromOffset(3, 3)
    knobShine.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
    knobShine.BackgroundTransparency = 0.1
    knobShine.BorderSizePixel = 0
    knobShine.ZIndex = 16
    knobShine.Parent = knob
    local ksc = Instance.new("UICorner"); ksc.CornerRadius = UDim.new(1, 0); ksc.Parent = knobShine

    local function update(v)
        State[key] = v
        local alpha = (v - minV) / (maxV - minV)
        fill.Size = UDim2.new(alpha, 0, 1, 0)
        knob.Position = UDim2.new(alpha, 0, 0.5, -7.5)
        valLabel.Text = tostring(math.floor(v))
        if onChange then onChange(v) end
    end

    update(State[key])

    local dragging = false
    track.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
        end
    end)
    UserInputService.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = false
        end
    end)
    UserInputService.InputChanged:Connect(function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            local rel = (input.Position.X - track.AbsolutePosition.X) / track.AbsoluteSize.X
            rel = math.clamp(rel, 0, 1)
            local v = math.floor((minV + (maxV - minV) * rel) / step) * step
            update(v)
        end
    end)
end

-- ===== ВКЛАДКА 1: ФАРМ =====
local farmTab = tabFrames[1]

local card1 = createCard(farmTab, "Movement", 14, 14, 290, 196)
createToggle(card1, "Auto Farm", 40, "AutoFarm")
createToggle(card1, "Auto Quest", 72, "AutoQuest")
createToggle(card1, "Boss Farm", 104, "BossFarm")
createToggle(card1, "Noclip", 136, "Noclip")

local card2 = createCard(farmTab, "Combat", 318, 14, 290, 196)
createToggle(card2, "Enemy ESP", 40, "ESP")
createToggle(card2, "Poisson Auto", 72, "AutoFish")
createSlider(card2, "Vitesse", 106, "Speed", 16, 250, 2)
createSlider(card2, "Jump", 150, "Jump", 50, 300, 5)

-- ===== ВКЛАДКА 2: ТЕЛЕПОРТЫ =====
local tpTab = tabFrames[2]
local Seas = {
    [1] = {"Starter Island","Jungle Island","Pirate Village","Desert","Frozen Village","Marine Fortress","Skylands","Prison","Colosseum","Magma Village","Underwater City","Upper Skylands","Fountain City"},
    [2] = {"Kingdom of Rose","Green Zone","Graveyard","Snow Mountain","Hot and Cold","Cursed Ship","Ice Castle","Forgotten Island"},
    [3] = {"Port Town","Hydra Island","Great Tree","Floating Turtle","Haunted Castle","Sea of Treats","Tiki Outpost"},
}

local tpScroll = Instance.new("ScrollingFrame")
tpScroll.Size = UDim2.new(1, -28, 1, -130)
tpScroll.Position = UDim2.fromOffset(14, 54)
tpScroll.BackgroundTransparency = 1
tpScroll.BorderSizePixel = 0
tpScroll.ScrollBarThickness = 4
tpScroll.ZIndex = 12
tpScroll.Parent = tpTab

local tpLayout = Instance.new("UIListLayout")
tpLayout.Padding = UDim.new(0, 6)
tpLayout.SortOrder = Enum.SortOrder.LayoutOrder
tpLayout.Parent = tpScroll

local islandCache = {}
local function findIsland(name)
    if islandCache[name] and islandCache[name].Parent then return islandCache[name] end
    local first = name:match("^(%S+)")
    local cands = {name}
    if first and first ~= name then table.insert(cands, first) end
    for _, cand in ipairs(cands) do
        local lower = cand:lower()
        for _, v in ipairs(workspace:GetChildren()) do
            if v:IsA("Model") and v.Name:lower():find(lower, 1, true) then
                local p = v.PrimaryPart or v:FindFirstChild("HumanoidRootPart") or v:FindFirstChildWhichIsA("BasePart")
                if p then islandCache[name] = p; return p end
            end
        end
    end
    return nil
end

local function teleportTo(pos)
    local r = getRoot()
    if r then
        r.CFrame = CFrame.new(pos + Vector3.new(0, 5, 0))
        return true
    end
    return false
end

local seaButtons = {}
for i = 1, 3 do
    local b = Instance.new("TextButton")
    b.Size = UDim2.fromOffset(122, 28)
    b.Position = UDim2.fromOffset(14 + (i - 1) * 130, 14)
    b.BackgroundColor3 = (i == 1) and C.accentDim or C.panel
    b.BackgroundTransparency = 0.25
    b.BorderSizePixel = 0
    b.Text = i .. " Mer"
    b.TextColor3 = C.text
    b.Font = Enum.Font.GothamMedium
    b.TextSize = 12
    b.AutoButtonColor = false
    b.ZIndex = 12
    b.Parent = tpTab
    local cc = Instance.new("UICorner"); cc.CornerRadius = UDim.new(0, 8); cc.Parent = b
    seaButtons[i] = b
end

local function fillTP(sea)
    for _, ch in ipairs(tpScroll:GetChildren()) do
        if ch:IsA("TextButton") then ch:Destroy() end
    end
    for _, name in ipairs(Seas[sea]) do
        local b = Instance.new("TextButton")
        b.Size = UDim2.new(1, -8, 0, 30)
        b.BackgroundColor3 = C.panel
        b.BackgroundTransparency = 0.35
        b.BorderSizePixel = 0
        b.Text = ">  " .. name
        b.TextColor3 = C.text
        b.Font = Enum.Font.Gotham
        b.TextSize = 12
        b.TextXAlignment = Enum.TextXAlignment.Left
        b.AutoButtonColor = false
        b.ZIndex = 13
        b.Parent = tpScroll
        local cc = Instance.new("UICorner"); cc.CornerRadius = UDim.new(0, 8); cc.Parent = b
        b.MouseEnter:Connect(function()
            TweenService:Create(b, TweenInfo.new(0.15), {
                BackgroundColor3 = C.panelHover,
                BackgroundTransparency = 0.2,
            }):Play()
        end)
        b.MouseLeave:Connect(function()
            TweenService:Create(b, TweenInfo.new(0.15), {
                BackgroundColor3 = C.panel,
                BackgroundTransparency = 0.35,
            }):Play()
        end)
        b.MouseButton1Click:Connect(function()
            spawnRipple(b, b.AbsoluteSize.X * 0.5, b.AbsoluteSize.Y * 0.5)
            local p = findIsland(name)
            if p then
                teleportTo(p.Position)
                setStatus("TP: " .. name)
            else
                setStatus("Île introuvable: " .. name)
            end
        end)
    end
    tpScroll.CanvasSize = UDim2.new(0, 0, 0, #Seas[sea] * 36)
end

for i, b in ipairs(seaButtons) do
    b.MouseButton1Click:Connect(function()
        spawnRipple(b, b.AbsoluteSize.X * 0.5, b.AbsoluteSize.Y * 0.5)
        for j, bb in ipairs(seaButtons) do
            TweenService:Create(bb, TweenInfo.new(0.15), {
                BackgroundColor3 = (j == i) and C.accentDim or C.panel,
            }):Play()
        end
        fillTP(i)
    end)
end

-- ===== ВКЛАДКА 3: ИНФО =====
local infoTab = tabFrames[3]
local infoLabel = Instance.new("TextLabel")
infoLabel.Size = UDim2.new(1, -28, 1, -28)
infoLabel.Position = UDim2.fromOffset(14, 14)
infoLabel.BackgroundTransparency = 1
infoLabel.Font = Enum.Font.Gotham
infoLabel.Text = "Auto Quest сам берёт квест по уровню и морю.\nAuto Farm бьёт моба из квеста или ближайшего врага.\nДля боссов включи Boss Farm."
infoLabel.TextColor3 = C.textDim
infoLabel.TextSize = 13
infoLabel.TextWrapped = true
infoLabel.TextXAlignment = Enum.TextXAlignment.Left
infoLabel.TextYAlignment = Enum.TextYAlignment.Top
infoLabel.ZIndex = 12
infoLabel.Parent = infoTab

-- ===== ВКЛАДКА 4: НАСТРОЙКИ =====
local setTab = tabFrames[4]
createToggle(setTab, "Auto Skill (Z/X/C/V/F)", 20, "AutoSkill")

-- ===== ПЕРЕКЛЮЧЕНИЕ ВКЛАДОК =====
for i, b in ipairs(tabButtons) do
    b.MouseButton1Click:Connect(function()
        spawnRipple(b, b.AbsoluteSize.X * 0.5, b.AbsoluteSize.Y * 0.5)
        for j, f in ipairs(tabFrames) do
            f.Visible = (j == i)
            if j == i then
                f.BackgroundTransparency = 1
            end
        end
        for j, bb in ipairs(tabButtons) do
            TweenService:Create(bb, TweenInfo.new(0.15), {
                BackgroundColor3 = (j == i) and C.panelHover or C.panel,
                BackgroundTransparency = (j == i) and 0.1 or 0.35,
            }):Play()
        end
    end)
end

-- ===== ПЕРЕТАСКИВАНИЕ ОКНА =====
local dragging, dragStart, startPos
header.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        dragging = true
        dragStart = input.Position
        startPos = main.Position
        input.Changed:Connect(function()
            if input.UserInputState == Enum.UserInputState.End then dragging = false end
        end)
    end
end)

UserInputService.InputChanged:Connect(function(input)
    if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
        local delta = input.Position - dragStart
        main.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
    end
end)

btnMin.MouseButton1Click:Connect(function()
    main.Visible = not main.Visible
end)

btnClose.MouseButton1Click:Connect(function()
    running = false
    gui:Destroy()
end)

-- ===== ESP =====
local function addESP(model)
    if espItems[model] then return end
    local root = model:FindFirstChild("HumanoidRootPart")
    local hum = model:FindFirstChildOfClass("Humanoid")
    if not root or not hum then return end

    local bb = Instance.new("BillboardGui")
    bb.Name = "StormESP"
    bb.Adornee = root
    bb.Size = UDim2.fromOffset(170, 26)
    bb.StudsOffset = Vector3.new(0, 3.5, 0)
    bb.AlwaysOnTop = true
    bb.Parent = root

    local label = Instance.new("TextLabel")
    label.BackgroundColor3 = Color3.fromRGB(18, 24, 30)
    label.BackgroundTransparency = 0.25
    label.Size = UDim2.fromScale(1, 1)
    label.Font = Enum.Font.GothamMedium
    label.TextColor3 = C.accent
    label.TextSize = 11
    label.Text = model.Name .. " | " .. math.floor(hum.Health)
    label.Parent = bb

    local cc = Instance.new("UICorner")
    cc.CornerRadius = UDim.new(0, 5)
    cc.Parent = label

    espItems[model] = { bb = bb, label = label }
end

local function clearESP()
    for m, item in pairs(espItems) do
        if item.bb then item.bb:Destroy() end
        espItems[m] = nil
    end
end

-- ===== ЦИКЛ СКОРОСТИ / ПРЫЖКА =====
RunService.Heartbeat:Connect(function()
    if not running then return end
    local char = getChar()
    if char then
        local hum = char:FindFirstChildOfClass("Humanoid")
        if hum then
            hum.WalkSpeed = State.Speed
            hum.JumpPower = State.Jump
        end
    end
end)

-- ===== АВТО-КВЕСТ =====
task.spawn(function()
    while running do
        if State.AutoQuest then
            local lvl = getLevel()
            local quest = getBestQuest(lvl)
            local remote = getQuestRemote()

            if not quest then
                activeQuestMob = nil
                setStatus("Aucune quête pour Lv." .. tostring(lvl))
            elseif not remote then
                activeQuestMob = quest.mob
                setStatus("CommF_ introuvable (attendre le chargement)")
            else
                activeQuestMob = quest.mob
                local pg = LP:FindFirstChild("PlayerGui")
                local mainGui = pg and pg:FindFirstChild("Main")
                local questGui = mainGui and mainGui:FindFirstChild("Quest")
                local visible = questGui and questGui:IsA("GuiObject") and questGui.Visible or false

                local key = quest.id .. ":" .. tostring(quest.stage)
                if currentQuestKey ~= key then
                    if visible then
                        pcall(function() remote:InvokeServer("AbandonQuest") end)
                        task.wait(0.25)
                        visible = false
                    end
                    currentQuestKey = key
                    lastQuestTry = 0
                end

                local now = tick()
                if not visible and now - lastQuestTry > 2 then
                    lastQuestTry = now
                    pcall(function()
                        remote:InvokeServer("StartQuest", quest.id, quest.stage)
                    end)
                    setStatus(("Quête: %s (Lv.%d+)"):format(quest.mob, quest.minLevel))
                elseif visible then
                    setStatus("Quête active: " .. tostring(activeQuestMob))
                end
            end
        else
            activeQuestMob = nil
            currentQuestKey = nil
            setStatus("Lv." .. tostring(getLevel()))
        end
        task.wait(1)
    end
end)

-- ===== АВТО-ФАРМ / БОСС-ФАРМ =====
task.spawn(function()
    while running do
        if State.AutoFarm or State.BossFarm then
            local root = getRoot()
            if root then
                local bossOnly = State.BossFarm and not State.AutoFarm
                local wanted = State.AutoQuest and activeQuestMob or nil
                local target = getNearestEnemy(bossOnly, wanted)

                if target then
                    local tr = target:FindFirstChild("HumanoidRootPart")
                    if tr then
                        root.CFrame = CFrame.new(tr.Position + Vector3.new(0, 4, 3), tr.Position)
                        attackOnce()
                        setStatus("Cible: " .. target.Name)
                    end
                else
                    setStatus(State.BossFarm and "Boss introuvable" or "Aucun ennemi proche")
                end
            else
                setStatus("Personnage non chargé")
            end
        end
        task.wait(0.2)
    end
end)

-- ===== ESP LOOP =====
task.spawn(function()
    while running do
        if State.ESP then
            for _, folder in ipairs(getEnemiesFolders()) do
                for _, model in ipairs(folder:GetChildren()) do
                    if model:IsA("Model") then addESP(model) end
                end
            end
            for m, item in pairs(espItems) do
                local hum = m and m:FindFirstChildOfClass("Humanoid")
                if not m or not m.Parent or not hum or not item.bb.Parent then
                    if item.bb then item.bb:Destroy() end
                    espItems[m] = nil
                else
                    item.label.Text = m.Name .. " | " .. math.max(0, math.floor(hum.Health))
                end
            end
        elseif next(espItems) then
            clearESP()
        end
        task.wait(0.3)
    end
    clearESP()
end)

-- ===== NOCLIP =====
RunService.Stepped:Connect(function()
    if State.Noclip then
        local char = getChar()
        if char then
            for _, p in ipairs(char:GetDescendants()) do
                if p:IsA("BasePart") then
                    if originalCollision[p] == nil then originalCollision[p] = p.CanCollide end
                    p.CanCollide = false
                end
            end
        end
    else
        for p, oldv in pairs(originalCollision) do
            if p and p.Parent then pcall(function() p.CanCollide = oldv end) end
            originalCollision[p] = nil
        end
    end
end)

-- ===== POISSON AUTO =====
task.spawn(function()
    while running do
        if State.AutoFish then
            pcall(function()
                VirtualInputManager:SendKeyEvent(true, "E", false, game)
                task.wait(0.05)
                VirtualInputManager:SendKeyEvent(false, "E", false, game)
            end)
            task.wait(1.5)
            pcall(function()
                VirtualInputManager:SendKeyEvent(true, "Space", false, game)
                task.wait(0.05)
                VirtualInputManager:SendKeyEvent(false, "Space", false, game)
            end)
            for _ = 1, 6 do
                pcall(function()
                    VirtualInputManager:SendKeyEvent(true, "A", false, game)
                    task.wait(0.15)
                    VirtualInputManager:SendKeyEvent(false, "A", false, game)
                    VirtualInputManager:SendKeyEvent(true, "D", false, game)
                    task.wait(0.15)
                    VirtualInputManager:SendKeyEvent(false, "D", false, game)
                end)
            end
        end
        task.wait(0.1)
    end
end)

-- ===== АНИМАЦИЯ ДОЖДЯ И КАПЕЛЬ =====
task.spawn(function()
    while running do
        if main.Visible then
            -- дождь
            for _, r in ipairs(rainDrops) do
                r.y = r.y + r.speed * 2.2
                r.x = r.x + r.drift
                if r.y > 480 then
                    r.y = math.random(-80, -10)
                    r.x = math.random(0, 660)
                end
                if r.x < -20 then r.x = 660 end
                if r.x > 680 then r.x = 0 end
                r.frame.Position = UDim2.new(0, math.floor(r.x), 0, math.floor(r.y))
            end

            -- капли на стекле
            for _, d in ipairs(droplets) do
                if d.vy > 0.08 then
                    d.y = d.y + d.vy
                    if d.y > 460 then
                        d.y = math.random(-20, 10)
                        d.x = math.random(10, 640)
                    end
                    d.frame.Position = UDim2.new(0, math.floor(d.x), 0, math.floor(d.y))
                end
            end
        end
        task.wait(0.03)
    end
end)

-- ===== ПОЯВЛЕНИЕ ОКНА =====
main.Size = UDim2.fromOffset(620, 430)
main.BackgroundTransparency = 1
TweenService:Create(main, TweenInfo.new(0.45, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
    Size = UDim2.fromOffset(660, 460),
    BackgroundTransparency = 0.12,
}):Play()

fillTP(1)
setStatus("Chargé. Active Auto Quest.")
print("Blox Fruits Storm UI loaded")