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
    AttackMode = "Melee", -- "Melee" or "Fruit"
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

-- Combat mode / weapon helpers
local MELEE_TOOL_NAMES = {
    combat = true,
    darkstep = true,
    electric = true,
    waterkungfu = true,
    dragonbreath = true,
    superhuman = true,
    deathstep = true,
    sharkmankarate = true,
    electricclaw = true,
    dragontalon = true,
    godhuman = true,
    sanguineart = true,
    melee = true,
}

local function normalizeToolName(value)
    return string.lower(tostring(value or "")):gsub("[^%w]", "")
end

local function getEquippedFruitName()
    local data = LocalPlayer:FindFirstChild("Data")
    local fruitValue = data and data:FindFirstChild("DevilFruit")
    if fruitValue and fruitValue.Value ~= nil then
        local value = tostring(fruitValue.Value)
        if value ~= "" and string.lower(value) ~= "none" then
            return normalizeToolName(value)
        end
    end
    return nil
end

local function matchesAttackMode(tool, mode)
    if not tool or not tool:IsA("Tool") then
        return false
    end

    local toolName = normalizeToolName(tool.Name)
    if mode == "Melee" then
        return MELEE_TOOL_NAMES[toolName] == true
    end

    if mode == "Fruit" then
        local fruitName = getEquippedFruitName()
        if fruitName and (toolName == fruitName or string.find(toolName, fruitName, 1, true)) then
            return true
        end

        -- Fallback for clients where Data.DevilFruit is not replicated.
        local knownFruitNames = {
            "rocket", "spin", "chop", "spring", "bomb", "smoke", "spike",
            "flame", "falcon", "ice", "sand", "dark", "diamond", "light",
            "rubber", "barrier", "ghost", "magma", "quake", "buddha", "love",
            "spider", "sound", "phoenix", "portal", "rumble", "pain", "blizzard",
            "gravity", "mammoth", "trex", "dough", "shadow", "venom", "control",
            "spirit", "dragon", "leopard", "kitsune", "yeti", "gas", "tiger",
        }
        for _, fruitName in ipairs(knownFruitNames) do
            if toolName == fruitName or string.find(toolName, fruitName, 1, true) then
                return true
            end
        end
    end

    return false
end

local function findToolForMode(mode)
    local character = getCharacter()
    local backpack = LocalPlayer:FindFirstChildOfClass("Backpack")

    if character then
        for _, item in ipairs(character:GetChildren()) do
            if item:IsA("Tool") and matchesAttackMode(item, mode) then
                return item
            end
        end
    end

    if backpack then
        for _, item in ipairs(backpack:GetChildren()) do
            if item:IsA("Tool") and matchesAttackMode(item, mode) then
                return item
            end
        end
    end

    return nil
end

local function equipAvailableTool()
    local character = getCharacter()
    local humanoid = character and character:FindFirstChildOfClass("Humanoid")
    if not character or not humanoid then
        return nil, "Character or Humanoid is unavailable"
    end

    local mode = State.AttackMode or "Melee"
    local tool = findToolForMode(mode)
    if not tool then
        if mode == "Melee" then
            return nil, "Melee style not found; equip Combat / a fighting style"
        end
        return nil, "Fruit tool not found; equip your current fruit first"
    end

    if tool.Parent == character then
        return tool
    end

    local ok, err = pcall(function()
        humanoid:EquipTool(tool)
    end)
    if not ok then
        return nil, "Could not equip " .. tool.Name .. ": " .. tostring(err)
    end

    local deadline = os.clock() + 1
    while running and os.clock() < deadline and tool.Parent ~= character do
        task.wait(0.03)
    end

    if tool.Parent ~= character then
        return nil, "Tool did not equip: " .. tool.Name
    end
    return tool
end

local function attackOnce(targetHumanoid)
    local tool, reason = equipAvailableTool()
    if not tool then
        return false, reason or "No matching attack tool available"
    end
    if tool.Enabled == false then
        return false, "Weapon is cooling down: " .. tool.Name
    end

    local healthBefore = targetHumanoid and targetHumanoid.Health or nil
    local ok, err = pcall(function()
        tool:Activate()
        task.wait(0.12)
        if tool.Parent then
            tool:Deactivate()
        end
    end)
    if not ok then
        return false, "Activation failed: " .. tostring(err)
    end

    if targetHumanoid and targetHumanoid.Parent then
        local healthAfter = targetHumanoid.Health
        if healthBefore and healthAfter < healthBefore then
            return true, ("%s hit | -%.0f HP"):format(tool.Name, healthBefore - healthAfter)
        end
    end

    if State.AttackMode == "Fruit" then
        return false, "Fruit M1 sent; fruit skills need their own key mapping"
    end
    return false, "Melee activation sent, but no damage was confirmed"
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

-- Modern UI setup - redesigned compact dashboard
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
frame.Size = UDim2.fromOffset(410, 550)
frame.Position = UDim2.new(0.5, -205, 0.5, -275)
frame.BackgroundColor3 = Color3.fromRGB(9, 13, 24)
frame.BorderSizePixel = 0
frame.Parent = screenGui

local frameCorner = Instance.new("UICorner")
frameCorner.CornerRadius = UDim.new(0, 18)
frameCorner.Parent = frame

local frameStroke = Instance.new("UIStroke")
frameStroke.Color = Color3.fromRGB(66, 81, 125)
frameStroke.Transparency = 0.18
frameStroke.Thickness = 1.2
frameStroke.Parent = frame

local topbar = Instance.new("Frame")
topbar.Name = "Topbar"
topbar.Size = UDim2.new(1, 0, 0, 66)
topbar.BackgroundColor3 = Color3.fromRGB(34, 39, 82)
topbar.BorderSizePixel = 0
topbar.Parent = frame

local topCorner = Instance.new("UICorner")
topCorner.CornerRadius = UDim.new(0, 18)
topCorner.Parent = topbar

local topGradient = Instance.new("UIGradient")
topGradient.Color = ColorSequence.new({
    ColorSequenceKeypoint.new(0, Color3.fromRGB(90, 73, 190)),
    ColorSequenceKeypoint.new(0.55, Color3.fromRGB(51, 91, 166)),
    ColorSequenceKeypoint.new(1, Color3.fromRGB(34, 139, 151)),
})
topGradient.Rotation = 0
topGradient.Parent = topbar

local logo = Instance.new("Frame")
logo.Position = UDim2.fromOffset(15, 13)
logo.Size = UDim2.fromOffset(40, 40)
logo.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
logo.BackgroundTransparency = 0.82
logo.BorderSizePixel = 0
logo.Parent = topbar
local logoCorner = Instance.new("UICorner")
logoCorner.CornerRadius = UDim.new(0, 12)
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
title.Position = UDim2.fromOffset(67, 10)
title.Size = UDim2.new(1, -125, 0, 25)
title.Font = Enum.Font.GothamBold
title.Text = "BLOX FRUITS"
title.TextColor3 = Color3.fromRGB(255, 255, 255)
title.TextSize = 17
title.TextXAlignment = Enum.TextXAlignment.Left
title.Parent = topbar

local subtitle = Instance.new("TextLabel")
subtitle.BackgroundTransparency = 1
subtitle.Position = UDim2.fromOffset(68, 36)
subtitle.Size = UDim2.new(1, -130, 0, 15)
subtitle.Font = Enum.Font.GothamMedium
subtitle.Text = "PRO HUB  /  CONTROL CENTER"
subtitle.TextColor3 = Color3.fromRGB(220, 229, 255)
subtitle.TextSize = 9
subtitle.TextXAlignment = Enum.TextXAlignment.Left
subtitle.Parent = topbar

local closeButton = Instance.new("TextButton")
closeButton.Size = UDim2.fromOffset(31, 31)
closeButton.Position = UDim2.new(1, -45, 0, 17)
closeButton.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
closeButton.BackgroundTransparency = 0.83
closeButton.BorderSizePixel = 0
closeButton.Font = Enum.Font.GothamBold
closeButton.Text = "×"
closeButton.TextSize = 21
closeButton.TextColor3 = Color3.new(1, 1, 1)
closeButton.AutoButtonColor = true
closeButton.Parent = topbar
local closeCorner = Instance.new("UICorner")
closeCorner.CornerRadius = UDim.new(0, 10)
closeCorner.Parent = closeButton

local info = Instance.new("TextLabel")
info.BackgroundTransparency = 1
info.Position = UDim2.fromOffset(17, 74)
info.Size = UDim2.new(1, -34, 0, 14)
info.Font = Enum.Font.GothamMedium
info.Text = "AUTOMATION  •  COMBAT  •  VISUALS"
info.TextColor3 = Color3.fromRGB(124, 140, 171)
info.TextSize = 9
info.TextXAlignment = Enum.TextXAlignment.Left
info.Parent = frame

local summaryCard = Instance.new("Frame")
summaryCard.Position = UDim2.fromOffset(13, 96)
summaryCard.Size = UDim2.new(1, -26, 0, 48)
summaryCard.BackgroundColor3 = Color3.fromRGB(18, 25, 42)
summaryCard.BorderSizePixel = 0
summaryCard.Parent = frame
local summaryCorner = Instance.new("UICorner")
summaryCorner.CornerRadius = UDim.new(0, 12)
summaryCorner.Parent = summaryCard
local summaryStroke = Instance.new("UIStroke")
summaryStroke.Color = Color3.fromRGB(48, 65, 98)
summaryStroke.Transparency = 0.42
summaryStroke.Parent = summaryCard

questSummary = Instance.new("TextLabel")
questSummary.Name = "QuestSummary"
questSummary.BackgroundTransparency = 1
questSummary.Position = UDim2.fromOffset(13, 5)
questSummary.Size = UDim2.new(1, -26, 1, -10)
questSummary.Font = Enum.Font.GothamSemibold
questSummary.Text = "Level: detecting... | Auto Quest: OFF"
questSummary.TextColor3 = Color3.fromRGB(218, 228, 245)
questSummary.TextSize = 11
questSummary.TextWrapped = true
questSummary.TextXAlignment = Enum.TextXAlignment.Left
questSummary.Parent = summaryCard

local combatTitle = Instance.new("TextLabel")
combatTitle.BackgroundTransparency = 1
combatTitle.Position = UDim2.fromOffset(17, 154)
combatTitle.Size = UDim2.new(1, -34, 0, 16)
combatTitle.Font = Enum.Font.GothamBold
combatTitle.Text = "COMBAT MODE"
combatTitle.TextColor3 = Color3.fromRGB(153, 170, 214)
combatTitle.TextSize = 10
combatTitle.TextXAlignment = Enum.TextXAlignment.Left
combatTitle.Parent = frame

local combatCard = Instance.new("Frame")
combatCard.Position = UDim2.fromOffset(13, 175)
combatCard.Size = UDim2.new(1, -26, 0, 58)
combatCard.BackgroundColor3 = Color3.fromRGB(17, 24, 40)
combatCard.BorderSizePixel = 0
combatCard.Parent = frame
local combatCorner = Instance.new("UICorner")
combatCorner.CornerRadius = UDim.new(0, 12)
combatCorner.Parent = combatCard
local combatStroke = Instance.new("UIStroke")
combatStroke.Color = Color3.fromRGB(48, 65, 98)
combatStroke.Transparency = 0.42
combatStroke.Parent = combatCard

local modeHint = Instance.new("TextLabel")
modeHint.BackgroundTransparency = 1
modeHint.Position = UDim2.fromOffset(12, 4)
modeHint.Size = UDim2.new(1, -24, 0, 14)
modeHint.Font = Enum.Font.Gotham
modeHint.Text = "Choose what Auto Farm equips"
modeHint.TextColor3 = Color3.fromRGB(132, 147, 177)
modeHint.TextSize = 9
modeHint.TextXAlignment = Enum.TextXAlignment.Left
modeHint.Parent = combatCard

local modeButtons = {}
local function refreshAttackModeButtons()
    for modeName, button in pairs(modeButtons) do
        local selected = State.AttackMode == modeName
        button.BackgroundColor3 = selected
            and Color3.fromRGB(64, 91, 164)
            or Color3.fromRGB(29, 39, 61)
        local stroke = button:FindFirstChildOfClass("UIStroke")
        if stroke then
            stroke.Color = selected and Color3.fromRGB(130, 164, 255) or Color3.fromRGB(54, 70, 101)
            stroke.Transparency = selected and 0.05 or 0.42
        end
    end
end

local function makeModeButton(modeName, label, x)
    local button = Instance.new("TextButton")
    button.Name = modeName .. "Mode"
    button.Position = UDim2.fromOffset(x, 23)
    button.Size = UDim2.fromOffset(177, 29)
    button.BackgroundColor3 = Color3.fromRGB(29, 39, 61)
    button.BorderSizePixel = 0
    button.AutoButtonColor = true
    button.Font = Enum.Font.GothamBold
    button.Text = label
    button.TextColor3 = Color3.fromRGB(239, 244, 255)
    button.TextSize = 10
    button.Parent = combatCard
    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 8)
    corner.Parent = button
    local stroke = Instance.new("UIStroke")
    stroke.Color = Color3.fromRGB(54, 70, 101)
    stroke.Transparency = 0.42
    stroke.Parent = button
    modeButtons[modeName] = button
    connections[#connections + 1] = button.MouseButton1Click:Connect(function()
        State.AttackMode = modeName
        refreshAttackModeButtons()
        setStatus("Combat mode: " .. (modeName == "Melee" and "Fists / Melee" or "Fruit"))
    end)
end

makeModeButton("Melee", "FISTS  /  MELEE", 12)
makeModeButton("Fruit", "DEVIL FRUIT", 198)
refreshAttackModeButtons()

local sectionTitle = Instance.new("TextLabel")
sectionTitle.BackgroundTransparency = 1
sectionTitle.Position = UDim2.fromOffset(17, 244)
sectionTitle.Size = UDim2.new(1, -34, 0, 16)
sectionTitle.Font = Enum.Font.GothamBold
sectionTitle.Text = "MODULES"
sectionTitle.TextColor3 = Color3.fromRGB(153, 170, 214)
sectionTitle.TextSize = 10
sectionTitle.TextXAlignment = Enum.TextXAlignment.Left
sectionTitle.Parent = frame

local toggleRefreshers = {}
local function makeToggle(key, buttonText, y, iconText, detailText)
    local button = Instance.new("TextButton")
    button.Name = key .. "Toggle"
    button.Position = UDim2.fromOffset(13, y)
    button.Size = UDim2.new(1, -26, 0, 38)
    button.BackgroundColor3 = Color3.fromRGB(17, 24, 40)
    button.BorderSizePixel = 0
    button.Text = ""
    button.AutoButtonColor = false
    button.Parent = frame

    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 10)
    corner.Parent = button
    local stroke = Instance.new("UIStroke")
    stroke.Color = Color3.fromRGB(45, 60, 91)
    stroke.Transparency = 0.4
    stroke.Thickness = 1
    stroke.Parent = button

    local icon = Instance.new("Frame")
    icon.Position = UDim2.fromOffset(7, 6)
    icon.Size = UDim2.fromOffset(26, 26)
    icon.BackgroundColor3 = Color3.fromRGB(38, 48, 76)
    icon.BorderSizePixel = 0
    icon.Parent = button
    local iconCorner = Instance.new("UICorner")
    iconCorner.CornerRadius = UDim.new(0, 8)
    iconCorner.Parent = icon

    local iconLabel = Instance.new("TextLabel")
    iconLabel.BackgroundTransparency = 1
    iconLabel.Size = UDim2.fromScale(1, 1)
    iconLabel.Font = Enum.Font.GothamBold
    iconLabel.Text = iconText
    iconLabel.TextColor3 = Color3.fromRGB(190, 207, 255)
    iconLabel.TextSize = 11
    iconLabel.Parent = icon

    local nameLabel = Instance.new("TextLabel")
    nameLabel.BackgroundTransparency = 1
    nameLabel.Position = UDim2.fromOffset(43, 3)
    nameLabel.Size = UDim2.new(1, -119, 0, 16)
    nameLabel.Font = Enum.Font.GothamSemibold
    nameLabel.Text = buttonText
    nameLabel.TextColor3 = Color3.fromRGB(235, 241, 252)
    nameLabel.TextSize = 11
    nameLabel.TextXAlignment = Enum.TextXAlignment.Left
    nameLabel.Parent = button

    local detail = Instance.new("TextLabel")
    detail.BackgroundTransparency = 1
    detail.Position = UDim2.fromOffset(43, 19)
    detail.Size = UDim2.new(1, -119, 0, 13)
    detail.Font = Enum.Font.Gotham
    detail.Text = detailText
    detail.TextColor3 = Color3.fromRGB(119, 135, 165)
    detail.TextSize = 8
    detail.TextXAlignment = Enum.TextXAlignment.Left
    detail.Parent = button

    local badge = Instance.new("TextLabel")
    badge.Name = "StateBadge"
    badge.Position = UDim2.new(1, -58, 0.5, -11)
    badge.Size = UDim2.fromOffset(47, 22)
    badge.BackgroundColor3 = Color3.fromRGB(42, 51, 70)
    badge.BorderSizePixel = 0
    badge.Font = Enum.Font.GothamBold
    badge.Text = "OFF"
    badge.TextColor3 = Color3.fromRGB(167, 179, 199)
    badge.TextSize = 9
    badge.Parent = button
    local badgeCorner = Instance.new("UICorner")
    badgeCorner.CornerRadius = UDim.new(1, 0)
    badgeCorner.Parent = badge

    local function refresh()
        local enabled = State[key]
        button.BackgroundColor3 = enabled
            and Color3.fromRGB(19, 42, 48)
            or Color3.fromRGB(17, 24, 40)
        stroke.Color = enabled and Color3.fromRGB(63, 180, 160) or Color3.fromRGB(45, 60, 91)
        icon.BackgroundColor3 = enabled and Color3.fromRGB(27, 105, 91) or Color3.fromRGB(38, 48, 76)
        iconLabel.TextColor3 = enabled and Color3.fromRGB(180, 255, 236) or Color3.fromRGB(190, 207, 255)
        badge.BackgroundColor3 = enabled and Color3.fromRGB(35, 132, 107) or Color3.fromRGB(42, 51, 70)
        badge.TextColor3 = enabled and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(167, 179, 199)
        badge.Text = enabled and "ON" or "OFF"
    end

    toggleRefreshers[key] = refresh
    connections[#connections + 1] = button.MouseButton1Click:Connect(function()
        State[key] = not State[key]
        if key == "AutoFarm" and State.AutoFarm then
            State.BossFarm = false
            if toggleRefreshers.BossFarm then toggleRefreshers.BossFarm() end
        elseif key == "BossFarm" and State.BossFarm then
            State.AutoFarm = false
            if toggleRefreshers.AutoFarm then toggleRefreshers.AutoFarm() end
        end
        refresh()
        if key == "AutoFarm" or key == "BossFarm" then
            setStatus(buttonText .. (State[key] and " enabled" or " disabled"))
        end
    end)
    refresh()
    return button
end

makeToggle("AutoFarm", "Auto Farm", 266, "AF", "Farm selected quest targets")
makeToggle("AutoQuest", "Auto Quest", 310, "AQ", "Select quest from current level")
makeToggle("ESP", "Enemy ESP", 354, "ES", "Show enemy health and names")
makeToggle("BossFarm", "Boss Farm", 398, "BF", "Target bosses only")

local statusCard = Instance.new("Frame")
statusCard.Position = UDim2.fromOffset(13, 446)
statusCard.Size = UDim2.new(1, -26, 0, 62)
statusCard.BackgroundColor3 = Color3.fromRGB(17, 24, 40)
statusCard.BorderSizePixel = 0
statusCard.Parent = frame
local statusCorner = Instance.new("UICorner")
statusCorner.CornerRadius = UDim.new(0, 11)
statusCorner.Parent = statusCard
local statusStroke = Instance.new("UIStroke")
statusStroke.Color = Color3.fromRGB(45, 60, 91)
statusStroke.Transparency = 0.4
statusStroke.Parent = statusCard

local statusTitle = Instance.new("TextLabel")
statusTitle.BackgroundTransparency = 1
statusTitle.Position = UDim2.fromOffset(12, 6)
statusTitle.Size = UDim2.new(1, -24, 0, 14)
statusTitle.Font = Enum.Font.GothamBold
statusTitle.Text = "LIVE STATUS"
statusTitle.TextColor3 = Color3.fromRGB(131, 171, 214)
statusTitle.TextSize = 9
statusTitle.TextXAlignment = Enum.TextXAlignment.Left
statusTitle.Parent = statusCard

statusLabel = Instance.new("TextLabel")
statusLabel.Name = "Status"
statusLabel.BackgroundTransparency = 1
statusLabel.Position = UDim2.fromOffset(12, 23)
statusLabel.Size = UDim2.new(1, -24, 0, 30)
statusLabel.Font = Enum.Font.Gotham
statusLabel.Text = "Status: Ready"
statusLabel.TextColor3 = Color3.fromRGB(200, 213, 233)
statusLabel.TextSize = 9
statusLabel.TextWrapped = true
statusLabel.TextXAlignment = Enum.TextXAlignment.Left
statusLabel.Parent = statusCard

local footer = Instance.new("TextLabel")
footer.BackgroundTransparency = 1
footer.Position = UDim2.fromOffset(0, 522)
footer.Size = UDim2.new(1, 0, 0, 15)
footer.Font = Enum.Font.GothamMedium
footer.Text = "PRO HUB  •  MODERN BUILD"
footer.TextColor3 = Color3.fromRGB(91, 108, 139)
footer.TextSize = 8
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
                            local attackPosition = targetRoot.Position + targetRoot.CFrame.LookVector * 3
                            root.CFrame = CFrame.lookAt(attackPosition, targetRoot.Position)
                        end)

                        local attacked, attackInfo = attackOnce(humanoid)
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

setStatus("Ready | Combat mode: " .. State.AttackMode)
print("Blox Fruits Pro Hub - Modern UI v2 loaded")
