--[[
    Blox Fruits Pro Hub - Modern UI edition
    Features: Auto Farm, Auto Quest, Enemy ESP, Boss Farm, Noclip.

    Notes:
    - This client-side helper depends on the game's current object hierarchy.
    - Auto Quest chooses a quest from the player's level and current sea.
    - Auto Farm and Boss Farm are mutually exclusive.
    - Tool:Activate() is only a local activation request; it does not guarantee
      that the game server accepts an attack.
    - Game updates may change object names, remotes, and quest requirements.
]]

-- Services
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

-- Shared cleanup: stop an older copy before creating a new one.
local sharedEnvironment = _G
if type(getgenv) == "function" then
    local ok, environment = pcall(getgenv)
    if ok and type(environment) == "table" then
        sharedEnvironment = environment
    end
end

local previousCleanup = sharedEnvironment.__BloxFruitsProHubCleanup
if type(previousCleanup) == "function" then
    pcall(previousCleanup)
end

-- State
local State = {
    AutoFarm = false,
    AutoQuest = false,
    ESP = false,
    BossFarm = false,
}

local running = true
local statusLabel = nil
local questSummary = nil
local activeQuestMob = nil
local espItems = {}
local connections = {}
local originalCollision = setmetatable({}, { __mode = "k" })
local noclipApplied = false
local screenGui = nil

-- Basic helpers
local function getCharacter()
    return LocalPlayer.Character
end

local function getRoot(character)
    character = character or getCharacter()
    return character and character:FindFirstChild("HumanoidRootPart")
end

local function getEnemiesFolder()
    return workspace:FindFirstChild("Enemies")
end

local function getQuestRemote()
    local remotes = ReplicatedStorage:FindFirstChild("Remotes")
    return remotes and remotes:FindFirstChild("CommF_")
end

local function setStatus(message)
    if statusLabel and statusLabel.Parent then
        statusLabel.Text = "Status: " .. tostring(message)
    end
end

-- Target selection
local function getNearestEnemy(bossOnly, wantedName)
    local root = getRoot()
    local enemies = getEnemiesFolder()
    if not root or not enemies then
        return nil
    end

    local nearest, nearestDistance = nil, math.huge
    for _, model in ipairs(enemies:GetChildren()) do
        if model:IsA("Model") then
            local humanoid = model:FindFirstChildOfClass("Humanoid")
            local enemyRoot = model:FindFirstChild("HumanoidRootPart")
            if humanoid and enemyRoot and humanoid.Health > 0 then
                local lowerName = string.lower(model.Name)
                local isBoss = model:GetAttribute("IsBoss") == true
                    or string.find(lowerName, "boss", 1, true) ~= nil
                    or string.find(lowerName, "[boss]", 1, true) ~= nil
                local nameMatches = not wantedName
                    or lowerName == string.lower(wantedName)
                if nameMatches and (not bossOnly or isBoss) then
                    local distance = (root.Position - enemyRoot.Position).Magnitude
                    if distance < nearestDistance then
                        nearest, nearestDistance = model, distance
                    end
                end
            end
        end
    end
    return nearest
end

-- Weapon helpers
local function equipAvailableTool()
    local character = getCharacter()
    local humanoid = character and character:FindFirstChildOfClass("Humanoid")
    if not character or not humanoid then
        return nil, "Character or Humanoid is unavailable"
    end

    local equipped = character:FindFirstChildOfClass("Tool")
    if equipped then
        return equipped
    end

    local backpack = LocalPlayer:FindFirstChildOfClass("Backpack")
    if not backpack then
        return nil, "Backpack is unavailable"
    end

    local tool = backpack:FindFirstChildOfClass("Tool")
    if not tool then
        return nil, "No Tool found; equip a weapon or fighting style first"
    end

    local ok, err = pcall(function()
        humanoid:EquipTool(tool)
    end)
    if not ok then
        return nil, "Could not equip tool: " .. tostring(err)
    end

    local deadline = os.clock() + 0.75
    while running and os.clock() < deadline and tool.Parent ~= character do
        task.wait(0.03)
    end

    if tool.Parent ~= character then
        return nil, "Tool did not equip: " .. tool.Name
    end
    return tool
end

local function attackOnce()
    local tool, reason = equipAvailableTool()
    if not tool then
        return false, reason or "No weapon available"
    end
    if tool.Enabled == false then
        return false, "Weapon is cooling down: " .. tool.Name
    end

    local ok, err = pcall(function()
        tool:Activate()
    end)
    if not ok then
        return false, "Attack activation failed: " .. tostring(err)
    end
    return true, "Attack activated with " .. tool.Name
end

-- Noclip helpers
local function applyNoclip()
    local character = getCharacter()
    if not character then
        return
    end

    noclipApplied = true
    for _, part in ipairs(character:GetDescendants()) do
        if part:IsA("BasePart") then
            if originalCollision[part] == nil then
                originalCollision[part] = part.CanCollide
            end
            part.CanCollide = false
        end
    end
end

local function restoreCollision()
    for part, oldValue in pairs(originalCollision) do
        if part and part.Parent then
            pcall(function()
                part.CanCollide = oldValue
            end)
        end
        originalCollision[part] = nil
    end
    noclipApplied = false
end

-- Level / sea / quest data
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
        {2050, "HauntedQuest2", 2, "Possessed Mummy"},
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

local SEA_BY_PLACE_ID = {
    [2753915549] = "Sea1",
    [4442272183] = "Sea2",
    [7449423635] = "Sea3",
}

local function getPlayerLevel()
    local data = LocalPlayer:FindFirstChild("Data")
    local levelValue = data and data:FindFirstChild("Level")
    return levelValue and tonumber(levelValue.Value) or nil
end

local function getCurrentSea()
    local knownSea = SEA_BY_PLACE_ID[game.PlaceId]
    if knownSea then
        return knownSea
    end
    local level = getPlayerLevel() or 1
    if level >= 1500 then return "Sea3" end
    if level >= 700 then return "Sea2" end
    return "Sea1"
end

local function getBestQuestForLevel(level)
    local seaQuests = QuestData[getCurrentSea()]
    if not level or not seaQuests then
        return nil
    end

    local best = nil
    for _, entry in ipairs(seaQuests) do
        if level >= entry[1] then
            best = {
                minLevel = entry[1],
                id = entry[2],
                stage = entry[3],
                mob = entry[4],
            }
        else
            break
        end
    end
    return best
end

-- Modern UI setup
local guiParent = PlayerGui
if type(gethui) == "function" then
    local ok, hui = pcall(gethui)
    if ok and hui then
        guiParent = hui
    end
end

local oldGui = guiParent:FindFirstChild("BloxFruitsProHub")
if oldGui then
    oldGui:Destroy()
end

screenGui = Instance.new("ScreenGui")
screenGui.Name = "BloxFruitsProHub"
screenGui.ResetOnSpawn = false
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screenGui.Parent = guiParent

local frame = Instance.new("Frame")
frame.Name = "Window"
frame.Size = UDim2.fromOffset(370, 466)
frame.Position = UDim2.new(0.5, -185, 0.5, -233)
frame.BackgroundColor3 = Color3.fromRGB(15, 17, 26)
frame.BorderSizePixel = 0
frame.Parent = screenGui

local frameCorner = Instance.new("UICorner")
frameCorner.CornerRadius = UDim.new(0, 14)
frameCorner.Parent = frame

local frameStroke = Instance.new("UIStroke")
frameStroke.Color = Color3.fromRGB(72, 65, 110)
frameStroke.Transparency = 0.25
frameStroke.Thickness = 1.3
frameStroke.Parent = frame

local topbar = Instance.new("Frame")
topbar.Name = "Topbar"
topbar.Size = UDim2.new(1, 0, 0, 60)
topbar.BackgroundColor3 = Color3.fromRGB(35, 29, 65)
topbar.BorderSizePixel = 0
topbar.Parent = frame

local topCorner = Instance.new("UICorner")
topCorner.CornerRadius = UDim.new(0, 14)
topCorner.Parent = topbar

local gradient = Instance.new("UIGradient")
gradient.Color = ColorSequence.new({
    ColorSequenceKeypoint.new(0, Color3.fromRGB(91, 63, 180)),
    ColorSequenceKeypoint.new(1, Color3.fromRGB(37, 45, 93)),
})
gradient.Rotation = 0
gradient.Parent = topbar

local logo = Instance.new("Frame")
logo.Size = UDim2.fromOffset(38, 38)
logo.Position = UDim2.fromOffset(13, 11)
logo.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
logo.BackgroundTransparency = 0.82
logo.BorderSizePixel = 0
logo.Parent = topbar

local logoCorner = Instance.new("UICorner")
logoCorner.CornerRadius = UDim.new(0, 10)
logoCorner.Parent = logo

local logoText = Instance.new("TextLabel")
logoText.BackgroundTransparency = 1
logoText.Size = UDim2.fromScale(1, 1)
logoText.Font = Enum.Font.GothamBlack
logoText.Text = "P"
logoText.TextSize = 23
logoText.TextColor3 = Color3.new(1, 1, 1)
logoText.Parent = logo

local title = Instance.new("TextLabel")
title.BackgroundTransparency = 1
title.Position = UDim2.fromOffset(61, 8)
title.Size = UDim2.new(1, -115, 0, 27)
title.Font = Enum.Font.GothamBold
title.Text = "BLOX FRUITS"
title.TextSize = 16
title.TextColor3 = Color3.fromRGB(255, 255, 255)
title.TextXAlignment = Enum.TextXAlignment.Left
title.Parent = topbar

local subtitle = Instance.new("TextLabel")
subtitle.BackgroundTransparency = 1
subtitle.Position = UDim2.fromOffset(62, 33)
subtitle.Size = UDim2.new(1, -120, 0, 15)
subtitle.Font = Enum.Font.Gotham
subtitle.Text = "PRO HUB  •  CONTROL PANEL"
subtitle.TextSize = 9
subtitle.TextColor3 = Color3.fromRGB(208, 197, 255)
subtitle.TextXAlignment = Enum.TextXAlignment.Left
subtitle.Parent = topbar

local closeButton = Instance.new("TextButton")
closeButton.Size = UDim2.fromOffset(30, 30)
closeButton.Position = UDim2.new(1, -42, 0, 15)
closeButton.BackgroundColor3 = Color3.fromRGB(190, 65, 85)
closeButton.BorderSizePixel = 0
closeButton.Font = Enum.Font.GothamBold
closeButton.Text = "×"
closeButton.TextSize = 22
closeButton.TextColor3 = Color3.new(1, 1, 1)
closeButton.Parent = topbar

local closeCorner = Instance.new("UICorner")
closeCorner.CornerRadius = UDim.new(0, 9)
closeCorner.Parent = closeButton

local info = Instance.new("TextLabel")
info.BackgroundTransparency = 1
info.Position = UDim2.fromOffset(17, 69)
info.Size = UDim2.new(1, -34, 0, 17)
info.Font = Enum.Font.Gotham
info.Text = "AUTOMATION  /  QUESTS  /  VISUALS"
info.TextColor3 = Color3.fromRGB(135, 140, 165)
info.TextSize = 10
info.TextXAlignment = Enum.TextXAlignment.Left
info.Parent = frame

local summaryCard = Instance.new("Frame")
summaryCard.Position = UDim2.fromOffset(12, 96)
summaryCard.Size = UDim2.new(1, -24, 0, 48)
summaryCard.BackgroundColor3 = Color3.fromRGB(25, 28, 42)
summaryCard.BorderSizePixel = 0
summaryCard.Parent = frame

local summaryCorner = Instance.new("UICorner")
summaryCorner.CornerRadius = UDim.new(0, 9)
summaryCorner.Parent = summaryCard

questSummary = Instance.new("TextLabel")
questSummary.Name = "QuestSummary"
questSummary.BackgroundTransparency = 1
questSummary.Position = UDim2.fromOffset(12, 5)
questSummary.Size = UDim2.new(1, -24, 1, -10)
questSummary.Font = Enum.Font.GothamSemibold
questSummary.Text = "Level: detecting... | Auto Quest: OFF"
questSummary.TextColor3 = Color3.fromRGB(220, 220, 240)
questSummary.TextSize = 11
questSummary.TextWrapped = true
questSummary.TextXAlignment = Enum.TextXAlignment.Left
questSummary.Parent = summaryCard

local sectionTitle = Instance.new("TextLabel")
sectionTitle.BackgroundTransparency = 1
sectionTitle.Position = UDim2.fromOffset(16, 155)
sectionTitle.Size = UDim2.new(1, -32, 0, 18)
sectionTitle.Font = Enum.Font.GothamBold
sectionTitle.Text = "FEATURES"
sectionTitle.TextColor3 = Color3.fromRGB(180, 161, 255)
sectionTitle.TextSize = 11
sectionTitle.TextXAlignment = Enum.TextXAlignment.Left
sectionTitle.Parent = frame

local toggleRefreshers = {}

local function makeToggle(key, buttonText, y)
    local button = Instance.new("TextButton")
    button.Name = key .. "Toggle"
    button.Position = UDim2.fromOffset(12, y)
    button.Size = UDim2.new(1, -24, 0, 40)
    button.BackgroundColor3 = Color3.fromRGB(27, 30, 44)
    button.BorderSizePixel = 0
    button.Text = ""
    button.AutoButtonColor = false
    button.Parent = frame

    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 9)
    corner.Parent = button

    local stroke = Instance.new("UIStroke")
    stroke.Color = Color3.fromRGB(55, 59, 78)
    stroke.Thickness = 1
    stroke.Transparency = 0.3
    stroke.Parent = button

    local icon = Instance.new("Frame")
    icon.Position = UDim2.fromOffset(9, 7)
    icon.Size = UDim2.fromOffset(26, 26)
    icon.BackgroundColor3 = Color3.fromRGB(47, 43, 76)
    icon.BorderSizePixel = 0
    icon.Parent = button

    local iconCorner = Instance.new("UICorner")
    iconCorner.CornerRadius = UDim.new(0, 7)
    iconCorner.Parent = icon

    local iconText = Instance.new("TextLabel")
    iconText.BackgroundTransparency = 1
    iconText.Size = UDim2.fromScale(1, 1)
    iconText.Font = Enum.Font.GothamBold
    iconText.Text = string.sub(buttonText, 1, 1)
    iconText.TextColor3 = Color3.fromRGB(190, 170, 255)
    iconText.TextSize = 13
    iconText.Parent = icon

    local nameLabel = Instance.new("TextLabel")
    nameLabel.BackgroundTransparency = 1
    nameLabel.Position = UDim2.fromOffset(45, 0)
    nameLabel.Size = UDim2.new(1, -112, 1, 0)
    nameLabel.Font = Enum.Font.GothamSemibold
    nameLabel.Text = buttonText
    nameLabel.TextColor3 = Color3.fromRGB(235, 236, 245)
    nameLabel.TextSize = 12
    nameLabel.TextXAlignment = Enum.TextXAlignment.Left
    nameLabel.Parent = button

    local badge = Instance.new("Frame")
    badge.Position = UDim2.new(1, -59, 0.5, -12)
    badge.Size = UDim2.fromOffset(48, 24)
    badge.BackgroundColor3 = Color3.fromRGB(49, 53, 68)
    badge.BorderSizePixel = 0
    badge.Parent = button

    local badgeCorner = Instance.new("UICorner")
    badgeCorner.CornerRadius = UDim.new(1, 0)
    badgeCorner.Parent = badge

    local badgeText = Instance.new("TextLabel")
    badgeText.BackgroundTransparency = 1
    badgeText.Size = UDim2.fromScale(1, 1)
    badgeText.Font = Enum.Font.GothamBold
    badgeText.TextSize = 10
    badgeText.TextColor3 = Color3.fromRGB(175, 179, 194)
    badgeText.Parent = badge

    local function refresh()
        if State[key] then
            button.BackgroundColor3 = Color3.fromRGB(31, 43, 53)
            stroke.Color = Color3.fromRGB(105, 212, 162)
            icon.BackgroundColor3 = Color3.fromRGB(42, 104, 79)
            iconText.TextColor3 = Color3.fromRGB(160, 255, 201)
            badge.BackgroundColor3 = Color3.fromRGB(39, 125, 86)
            badgeText.TextColor3 = Color3.fromRGB(255, 255, 255)
            badgeText.Text = "ON"
        else
            button.BackgroundColor3 = Color3.fromRGB(27, 30, 44)
            stroke.Color = Color3.fromRGB(55, 59, 78)
            icon.BackgroundColor3 = Color3.fromRGB(47, 43, 76)
            iconText.TextColor3 = Color3.fromRGB(190, 170, 255)
            badge.BackgroundColor3 = Color3.fromRGB(49, 53, 68)
            badgeText.TextColor3 = Color3.fromRGB(175, 179, 194)
            badgeText.Text = "OFF"
        end
    end

    toggleRefreshers[key] = refresh

    connections[#connections + 1] = button.MouseButton1Click:Connect(function()
        State[key] = not State[key]

        -- Auto Farm and Boss Farm should not run together.
        if key == "AutoFarm" and State.AutoFarm then
            State.BossFarm = false
            if toggleRefreshers.BossFarm then
                toggleRefreshers.BossFarm()
            end
        elseif key == "BossFarm" and State.BossFarm then
            State.AutoFarm = false
            if toggleRefreshers.AutoFarm then
                toggleRefreshers.AutoFarm()
            end
        end

        refresh()
        if key == "AutoFarm" or key == "BossFarm" then
            setStatus(buttonText .. (State[key] and " enabled" or " disabled"))
        end
    end)

    refresh()
    return button
end

makeToggle("AutoFarm", "Auto Farm", 180)
makeToggle("AutoQuest", "Auto Quest", 226)
makeToggle("ESP", "Enemy ESP", 272)
makeToggle("BossFarm", "Boss Farm", 318)

local statusCard = Instance.new("Frame")
statusCard.Position = UDim2.fromOffset(12, 374)
statusCard.Size = UDim2.new(1, -24, 0, 63)
statusCard.BackgroundColor3 = Color3.fromRGB(24, 27, 40)
statusCard.BorderSizePixel = 0
statusCard.Parent = frame

local statusCorner = Instance.new("UICorner")
statusCorner.CornerRadius = UDim.new(0, 9)
statusCorner.Parent = statusCard

local statusTitle = Instance.new("TextLabel")
statusTitle.BackgroundTransparency = 1
statusTitle.Position = UDim2.fromOffset(12, 5)
statusTitle.Size = UDim2.new(1, -24, 0, 17)
statusTitle.Font = Enum.Font.GothamBold
statusTitle.Text = "SYSTEM STATUS"
statusTitle.TextColor3 = Color3.fromRGB(180, 161, 255)
statusTitle.TextSize = 10
statusTitle.TextXAlignment = Enum.TextXAlignment.Left
statusTitle.Parent = statusCard

statusLabel = Instance.new("TextLabel")
statusLabel.Name = "Status"
statusLabel.BackgroundTransparency = 1
statusLabel.Position = UDim2.fromOffset(12, 24)
statusLabel.Size = UDim2.new(1, -24, 0, 32)
statusLabel.Font = Enum.Font.Gotham
statusLabel.Text = "Status: Ready"
statusLabel.TextColor3 = Color3.fromRGB(190, 197, 215)
statusLabel.TextSize = 10
statusLabel.TextWrapped = true
statusLabel.TextXAlignment = Enum.TextXAlignment.Left
statusLabel.Parent = statusCard

local footer = Instance.new("TextLabel")
footer.BackgroundTransparency = 1
footer.Position = UDim2.fromOffset(0, 441)
footer.Size = UDim2.new(1, 0, 0, 16)
footer.Font = Enum.Font.Gotham
footer.Text = "PRO HUB  •  PREMIUM INTERFACE"
footer.TextColor3 = Color3.fromRGB(100, 105, 130)
footer.TextSize = 9
footer.Parent = frame

-- Drag window with mouse or touch.
local dragging = false
local dragStart = nil
local startPosition = nil

connections[#connections + 1] = topbar.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then
        dragging = true
        dragStart = input.Position
        startPosition = frame.Position

        local endConnection
        endConnection = input.Changed:Connect(function()
            if input.UserInputState == Enum.UserInputState.End then
                dragging = false
                if endConnection then
                    endConnection:Disconnect()
                end
            end
        end)
    end
end)

connections[#connections + 1] = UserInputService.InputChanged:Connect(function(input)
    if dragging and (
        input.UserInputType == Enum.UserInputType.MouseMovement
        or input.UserInputType == Enum.UserInputType.Touch
    ) then
        local delta = input.Position - dragStart
        frame.Position = UDim2.new(
            startPosition.X.Scale,
            startPosition.X.Offset + delta.X,
            startPosition.Y.Scale,
            startPosition.Y.Offset + delta.Y
        )
    end
end)

-- Noclip while either farming mode is enabled.
local noclipConnection = RunService.Stepped:Connect(function()
    if State.AutoFarm or State.BossFarm then
        applyNoclip()
    elseif noclipApplied then
        restoreCollision()
    end
end)
connections[#connections + 1] = noclipConnection

-- Auto Farm / Boss Farm worker.
task.spawn(function()
    while running do
        if State.AutoFarm or State.BossFarm then
            local root = getRoot()
            if root then
                local bossOnly = State.BossFarm
                local wantedMob = (not bossOnly and State.AutoQuest) and activeQuestMob or nil
                local target = getNearestEnemy(bossOnly, wantedMob)

                if target then
                    local targetRoot = target:FindFirstChild("HumanoidRootPart")
                    local humanoid = target:FindFirstChildOfClass("Humanoid")
                    if targetRoot and humanoid and humanoid.Health > 0 then
                        pcall(function()
                            local destination = targetRoot.CFrame * CFrame.new(0, 0, 4)
                            root.CFrame = CFrame.lookAt(destination.Position, targetRoot.Position)
                        end)

                        local attacked, attackInfo = attackOnce()
                        if attacked then
                            setStatus("Target: " .. target.Name .. " | " .. attackInfo)
                        else
                            setStatus("Target: " .. target.Name .. " | " .. tostring(attackInfo))
                        end
                    end
                else
                    setStatus(bossOnly and "No live boss found in Enemies" or "No live enemy found")
                end
            else
                setStatus("Waiting for character")
            end
        end
        task.wait(0.25)
    end
end)

-- Auto Quest worker.
task.spawn(function()
    local lastAttempt = 0
    local selectedQuestKey = nil

    while running do
        if State.AutoQuest then
            local level = getPlayerLevel()
            local quest = getBestQuestForLevel(level)
            local questRemote = getQuestRemote()

            if not level then
                activeQuestMob = nil
                questSummary.Text = "Level: unavailable | check Player.Data.Level"
                setStatus("Could not read your level")
            elseif not quest then
                activeQuestMob = nil
                questSummary.Text = ("Level %d | no regular quest for this sea"):format(level)
                setStatus("No matching quest found for this sea / level")
            elseif getCurrentSea() == "Sea3" and level >= 2800 then
                activeQuestMob = nil
                questSummary.Text = ("Lv.%d | special progression"):format(level)
                setStatus("Regular leveling quest table ends at Lv. 2800")
            elseif not questRemote then
                activeQuestMob = quest.mob
                questSummary.Text = ("Lv.%d → %s | quest Lv.%d"):format(level, quest.mob, quest.minLevel)
                setStatus("CommF_ remote not found")
            else
                activeQuestMob = quest.mob
                questSummary.Text = ("Lv.%d → %s | %s #%d"):format(level, quest.mob, quest.id, quest.stage)

                local playerGui = LocalPlayer:FindFirstChild("PlayerGui")
                local mainGui = playerGui and playerGui:FindFirstChild("Main")
                local questGui = mainGui and mainGui:FindFirstChild("Quest")
                local questVisible = questGui and questGui:IsA("GuiObject") and questGui.Visible or false

                local questKey = quest.id .. ":" .. tostring(quest.stage)
                if selectedQuestKey ~= questKey then
                    if questVisible then
                        pcall(function()
                            questRemote:InvokeServer("AbandonQuest")
                        end)
                        task.wait(0.3)
                        questVisible = false
                    end
                    selectedQuestKey = questKey
                    lastAttempt = 0
                end

                if not questVisible and (os.clock() - lastAttempt) >= 5 then
                    lastAttempt = os.clock()
                    local ok, result = pcall(function()
                        return questRemote:InvokeServer("StartQuest", quest.id, quest.stage)
                    end)
                    if not ok then
                        setStatus("Quest call failed: " .. tostring(result))
                    elseif result == false then
                        setStatus("Server rejected quest: " .. quest.id)
                    else
                        setStatus(("StartQuest requested: %s (Lv.%d+)"):format(quest.mob, quest.minLevel))
                    end
                elseif questVisible then
                    setStatus("Quest active: " .. quest.mob)
                end
            end
        else
            activeQuestMob = nil
            selectedQuestKey = nil
            local level = getPlayerLevel()
            if questSummary and questSummary.Parent then
                questSummary.Text = level
                    and ("Level: %d | Auto Quest: OFF"):format(level)
                    or "Level: unavailable | Auto Quest: OFF"
            end
        end
        task.wait(1)
    end
end)

-- Enemy ESP
local function addESP(model)
    if espItems[model] then
        return
    end

    local root = model:FindFirstChild("HumanoidRootPart")
    local humanoid = model:FindFirstChildOfClass("Humanoid")
    if not root or not humanoid then
        return
    end

    local billboard = Instance.new("BillboardGui")
    billboard.Name = "BloxFruitsProESP"
    billboard.Adornee = root
    billboard.Size = UDim2.fromOffset(190, 28)
    billboard.StudsOffset = Vector3.new(0, 3.5, 0)
    billboard.AlwaysOnTop = true
    billboard.Parent = root

    local label = Instance.new("TextLabel")
    label.BackgroundColor3 = Color3.fromRGB(18, 20, 25)
    label.BackgroundTransparency = 0.2
    label.BorderSizePixel = 0
    label.Size = UDim2.fromScale(1, 1)
    label.Font = Enum.Font.GothamSemibold
    label.TextColor3 = Color3.fromRGB(255, 230, 120)
    label.TextStrokeTransparency = 0.5
    label.TextSize = 11
    label.Parent = billboard

    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 5)
    corner.Parent = label

    espItems[model] = { Billboard = billboard, Label = label }
end

local function clearESP()
    for model, item in pairs(espItems) do
        if item.Billboard then
            item.Billboard:Destroy()
        end
        espItems[model] = nil
    end
end

task.spawn(function()
    while running do
        if State.ESP then
            local enemies = getEnemiesFolder()
            if enemies then
                for _, model in ipairs(enemies:GetChildren()) do
                    if model:IsA("Model") then
                        addESP(model)
                    end
                end
            end

            for model, item in pairs(espItems) do
                local humanoid = model and model:FindFirstChildOfClass("Humanoid")
                if not model or not model.Parent or not humanoid
                    or not item.Billboard or not item.Billboard.Parent then
                    if item.Billboard then
                        item.Billboard:Destroy()
                    end
                    espItems[model] = nil
                else
                    item.Label.Text = model.Name .. " | HP: "
                        .. tostring(math.max(0, math.floor(humanoid.Health)))
                        .. "/" .. tostring(math.floor(humanoid.MaxHealth))
                end
            end
        elseif next(espItems) then
            clearESP()
        end
        task.wait(0.35)
    end
    clearESP()
end)

-- Shutdown / cleanup
local function shutdown()
    if not running then
        return
    end

    running = false
    for key in pairs(State) do
        State[key] = false
    end

    for _, connection in ipairs(connections) do
        if connection and connection.Connected then
            connection:Disconnect()
        end
    end
    table.clear(connections)

    restoreCollision()
    clearESP()

    if sharedEnvironment.__BloxFruitsProHubCleanup == shutdown then
        sharedEnvironment.__BloxFruitsProHubCleanup = nil
    end

    if screenGui then
        screenGui:Destroy()
    end
end

sharedEnvironment.__BloxFruitsProHubCleanup = shutdown
connections[#connections + 1] = closeButton.MouseButton1Click:Connect(shutdown)
connections[#connections + 1] = LocalPlayer.CharacterAdded:Connect(function()
    originalCollision = setmetatable({}, { __mode = "k" })
    noclipApplied = false
end)

setStatus("Loaded. Enable Auto Quest to select quests by your level.")
print("Blox Fruits Pro Hub - Modern UI loaded")
