--[[
    Blox Fruits Pro Hub (client-side helper)
    Features: Auto Farm, Auto Quest, Enemy ESP, Boss Farm

    Notes:
    - This script relies on the current client structure: workspace.Enemies and
      ReplicatedStorage.Remotes.CommF_. Game updates may change these paths.
    - Auto Quest selects a regular quest from the player's level and current sea,
      then looks for and approaches its Quest Giver before sending StartQuest.
    - Boss detection uses a known-name list plus the IsBoss attribute / name heuristic.
    - Auto Farm and Boss Farm are mutually exclusive.
    - Attack status checks for observed target HP loss; Tool:Activate() alone does
      not prove that the server accepted a hit.
    - Client-side movement / automated attacks may be blocked by server checks and
      may violate the game's rules. Use at your own risk.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

-- Stop an older copy if the user executes the hub again.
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

local State = {
    AutoFarm = false,
    AutoQuest = false,
    ESP = false,
    BossFarm = false,
}

local running = true
local statusLabel = nil
local espItems = {}
local connections = {}
local originalCollision = setmetatable({}, { __mode = "k" })
local noclipApplied = false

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

local activeQuestMob = nil

local KnownBossNames = {
    ["gorilla king"] = true,
    ["the saw"] = true,
    ["yeti"] = true,
    ["mob leader"] = true,
    ["warden"] = true,
    ["magma admiral"] = true,
    ["fishman lord"] = true,
    ["wysper"] = true,
    ["thunder god"] = true,
    ["cyborg"] = true,
    ["greybeard"] = true,
    ["ice admiral"] = true,
    ["diamond"] = true,
    ["jeremy"] = true,
    ["fajita"] = true,
    ["smoke admiral"] = true,
    ["awakened ice admiral"] = true,
    ["tide keeper"] = true,
    ["stone"] = true,
    ["island empress"] = true,
    ["kilo admiral"] = true,
    ["captain elephant"] = true,
    ["beautiful pirate"] = true,
    ["longma"] = true,
    ["soul reaper"] = true,
    ["cake queen"] = true,
    ["cake prince"] = true,
    ["dough king"] = true,
    ["rip_indra"] = true,
    ["rip indra"] = true,
}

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
                    or KnownBossNames[lowerName] == true
                    or string.find(lowerName, "boss", 1, true) ~= nil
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

-- Use the currently equipped tool first. If none is equipped, equip one tool
-- from the Backpack and wait until Roblox actually parents it to the character.
-- For predictable results, manually equip the sword/fighting style you want to use.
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
        return nil, "No Tool found. Equip a sword or fighting style first"
    end

    local ok, err = pcall(function()
        humanoid:EquipTool(tool)
    end)
    if not ok then
        return nil, "Could not equip " .. tool.Name .. ": " .. tostring(err)
    end

    local deadline = os.clock() + 0.75
    while os.clock() < deadline and tool.Parent ~= character do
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
        return false, reason or "No weapon available"
    end
    if not tool.Enabled then
        return false, "Weapon is cooling down: " .. tool.Name
    end

    local healthBefore = targetHumanoid and targetHumanoid.Health or nil

    -- This triggers the local Tool activation only. The game server still decides
    -- whether a hit is valid; health loss below is the practical confirmation.
    local ok, err = pcall(function()
        tool:Activate()
        task.wait(0.18)
        if tool.Parent then
            tool:Deactivate()
        end
    end)

    if not ok then
        return false, "Attack call failed with " .. tool.Name .. ": " .. tostring(err)
    end

    if targetHumanoid and targetHumanoid.Parent then
        local healthAfter = targetHumanoid.Health
        local damage = (healthBefore or healthAfter) - healthAfter
        if damage > 0 then
            return true, ("%s | observed %.0f damage"):format(tool.Name, damage)
        end
        return false, "Attack sent with " .. tool.Name .. ", but no HP loss was observed"
    end

    return false, "Target disappeared before hit could be confirmed"
end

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

-- UI setup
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

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "BloxFruitsProHub"
screenGui.ResetOnSpawn = false
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screenGui.Parent = guiParent

local frame = Instance.new("Frame")
frame.Name = "Window"
frame.Size = UDim2.fromOffset(330, 390)
frame.Position = UDim2.new(0.5, -165, 0.5, -195)
frame.BackgroundColor3 = Color3.fromRGB(20, 22, 29)
frame.BorderSizePixel = 0
frame.Parent = screenGui

local frameCorner = Instance.new("UICorner")
frameCorner.CornerRadius = UDim.new(0, 10)
frameCorner.Parent = frame

local topbar = Instance.new("Frame")
topbar.Size = UDim2.new(1, 0, 0, 38)
topbar.BackgroundColor3 = Color3.fromRGB(31, 35, 46)
topbar.BorderSizePixel = 0
topbar.Parent = frame
local topCorner = Instance.new("UICorner")
topCorner.CornerRadius = UDim.new(0, 10)
topCorner.Parent = topbar

local title = Instance.new("TextLabel")
title.BackgroundTransparency = 1
title.Position = UDim2.fromOffset(12, 0)
title.Size = UDim2.new(1, -52, 1, 0)
title.Font = Enum.Font.GothamBold
title.Text = "Blox Fruits | PRO HUB"
title.TextColor3 = Color3.fromRGB(245, 246, 250)
title.TextSize = 15
title.TextXAlignment = Enum.TextXAlignment.Left
title.Parent = topbar

local closeButton = Instance.new("TextButton")
closeButton.Size = UDim2.fromOffset(30, 26)
closeButton.Position = UDim2.new(1, -35, 0, 6)
closeButton.BackgroundColor3 = Color3.fromRGB(170, 55, 65)
closeButton.BorderSizePixel = 0
closeButton.Font = Enum.Font.GothamBold
closeButton.Text = "X"
closeButton.TextColor3 = Color3.new(1, 1, 1)
closeButton.TextSize = 13
closeButton.Parent = topbar
local closeCorner = Instance.new("UICorner")
closeCorner.CornerRadius = UDim.new(0, 6)
closeCorner.Parent = closeButton

local info = Instance.new("TextLabel")
info.BackgroundTransparency = 1
info.Position = UDim2.fromOffset(12, 43)
info.Size = UDim2.new(1, -24, 0, 22)
info.Font = Enum.Font.Gotham
info.Text = "Auto Quest chooses the best available quest for your level."
info.TextColor3 = Color3.fromRGB(170, 177, 192)
info.TextSize = 11
info.TextXAlignment = Enum.TextXAlignment.Left
info.Parent = frame

local questSummary = Instance.new("TextLabel")
questSummary.Name = "QuestSummary"
questSummary.BackgroundTransparency = 1
questSummary.Position = UDim2.fromOffset(12, 70)
questSummary.Size = UDim2.new(1, -24, 0, 34)
questSummary.Font = Enum.Font.GothamSemibold
questSummary.Text = "Level: detecting... | Auto Quest: OFF"
questSummary.TextColor3 = Color3.fromRGB(205, 211, 224)
questSummary.TextSize = 11
questSummary.TextWrapped = true
questSummary.TextXAlignment = Enum.TextXAlignment.Left
questSummary.Parent = frame

local toggleRefreshers = {}

local function makeToggle(key, text, y)
    local button = Instance.new("TextButton")
    button.Name = key .. "Toggle"
    button.Position = UDim2.fromOffset(12, y)
    button.Size = UDim2.new(1, -24, 0, 38)
    button.BackgroundColor3 = Color3.fromRGB(43, 48, 62)
    button.BorderSizePixel = 0
    button.Font = Enum.Font.GothamSemibold
    button.TextColor3 = Color3.fromRGB(245, 246, 250)
    button.TextSize = 13
    button.Parent = frame

    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 7)
    corner.Parent = button

    local function refresh()
        button.Text = text .. ": " .. (State[key] and "ON" or "OFF")
        button.BackgroundColor3 = State[key]
            and Color3.fromRGB(43, 112, 83)
            or Color3.fromRGB(43, 48, 62)
    end

    toggleRefreshers[key] = refresh

    button.MouseButton1Click:Connect(function()
        State[key] = not State[key]

        -- Auto Farm and Boss Farm are mutually exclusive to prevent ambiguous targets.
        if key == "AutoFarm" and State.AutoFarm then
            State.BossFarm = false
            if toggleRefreshers.BossFarm then toggleRefreshers.BossFarm() end
        elseif key == "BossFarm" and State.BossFarm then
            State.AutoFarm = false
            if toggleRefreshers.AutoFarm then toggleRefreshers.AutoFarm() end
        end

        refresh()
        if key == "AutoFarm" or key == "BossFarm" then
            if State[key] then
                setStatus(text .. " enabled")
            else
                setStatus(text .. " disabled")
            end
        end
    end)
    refresh()
    return button
end

makeToggle("AutoFarm", "Auto Farm (selected quest target)", 112)
makeToggle("AutoQuest", "Auto Quest (automatic by level)", 156)
makeToggle("ESP", "Enemy ESP", 200)
makeToggle("BossFarm", "Boss Farm", 244)

statusLabel = Instance.new("TextLabel")
statusLabel.Name = "Status"
statusLabel.BackgroundTransparency = 1
statusLabel.Position = UDim2.fromOffset(12, 292)
statusLabel.Size = UDim2.new(1, -24, 0, 58)
statusLabel.Font = Enum.Font.Gotham
statusLabel.Text = "Status: Ready"
statusLabel.TextColor3 = Color3.fromRGB(185, 192, 207)
statusLabel.TextSize = 11
statusLabel.TextWrapped = true
statusLabel.TextXAlignment = Enum.TextXAlignment.Left
statusLabel.Parent = frame

-- Drag window on mouse or touch
local dragging = false
local dragStart, startPosition

topbar.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        dragging = true
        dragStart = input.Position
        startPosition = frame.Position
        input.Changed:Connect(function()
            if input.UserInputState == Enum.UserInputState.End then
                dragging = false
            end
        end)
    end
end)

connections[#connections + 1] = UserInputService.InputChanged:Connect(function(input)
    if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
        local delta = input.Position - dragStart
        frame.Position = UDim2.new(
            startPosition.X.Scale,
            startPosition.X.Offset + delta.X,
            startPosition.Y.Scale,
            startPosition.Y.Offset + delta.Y
        )
    end
end)

-- Keep noclip limited to active farming toggles and restore original values afterwards.
local noclipConnection = RunService.Stepped:Connect(function()
    if State.AutoFarm or State.BossFarm then
        applyNoclip()
    elseif noclipApplied then
        restoreCollision()
    end
end)

-- Level-based quest database. Entries are regular enemy quests (boss-only steps are skipped).
-- Quest IDs / tiers are the values sent to the game's StartQuest remote.
local QuestData = {
    Sea1 = {
        {0, "BanditQuest1", 1, "Bandit"},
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
        {2675, "SubmergedQuest3", 1, "High Disciple"},
        {2700, "SubmergedQuest3", 2, "Grand Devotee"},
    },
}

local QuestGiverNames = {
    BanditQuest1 = "Bandit Quest Giver",
    JungleQuest = "Adventurer",
    BuggyQuest1 = "Pirate Adventurer",
    DesertQuest = "Desert Adventurer",
    SnowQuest = "Villager",
    MarineQuest = "Marine Leader",
    MarineQuest2 = "Marine",
    SkyQuest = "Sky Adventurer",
    PrisonerQuest = "Jail Keeper",
    ImpelQuest = "Head Jailer",
    ColosseumQuest = "Colosseum Quest Giver",
    MagmaQuest = "The Mayor",
    FishmanQuest = "King Neptune",
    SkyExp1Quest = "Mole",
    SkyExp2Quest = "Sky Quest Giver 2",
    FountainQuest = "Freezeburg Quest Giver",
    Area1Quest = "Area 1 Quest Giver",
    Area2Quest = "Area 2 Quest Giver",
    MarineQuest3 = "Marine Quest Giver",
    ZombieQuest = "Graveyard Quest Giver",
    SnowMountainQuest = "Snow Quest Giver",
    IceSideQuest = "Ice Quest Giver",
    FireSideQuest = "Fire Quest Giver",
    ShipQuest1 = "Rear Crew Quest Giver",
    ShipQuest2 = "Front Crew Quest Giver",
    FrostQuest = "Frost Quest Giver",
    ForgottenQuest = "Forgotten Quest Giver",
    PiratePortQuest = "Pirate Port Quest Giver",
    DragonCrewQuest = "Dragon Crew Quest Giver",
    VenomCrewQuest = "Hydra Town Quest Giver",
    MarineTreeIsland = "Marine Tree Quest Giver",
    DeepForestIsland3 = "Turtle Adventure Quest Giver",
    DeepForestIsland = "Deep Forest Quest Giver",
    DeepForestIsland2 = "Deep Forest Area 2 Quest Giver",
    HauntedQuest1 = "Haunted Castle Quest Giver 1",
    HauntedQuest2 = "Haunted Castle Quest Giver 2",
    NutsIslandQuest = "Peanut Quest Giver",
    IceCreamIslandQuest = "Ice Cream Quest Giver",
    CakeQuest1 = "Cake Quest Giver 1",
    CakeQuest2 = "Cake Quest Giver 2",
    ChocQuest1 = "Chocolate Quest Giver 1",
    ChocQuest2 = "Chocolate Quest Giver 2",
    CandyQuest1 = "Candy Cane Quest Giver",
    TikiQuest1 = "Tiki Quest Giver 1",
    TikiQuest2 = "Tiki Quest Giver 2",
    TikiQuest3 = "Tiki Quest Giver 3",
    SubmergedQuest1 = "Submerged Quest Giver 1",
    SubmergedQuest2 = "Submerged Quest Giver 2",
    SubmergedQuest3 = "Submerged Quest Giver 3",
}

local function findQuestGiverRoot(questId)
    local giverName = QuestGiverNames[questId]
    if not giverName then
        return nil, "No Quest Giver mapping for " .. tostring(questId)
    end

    local npcFolder = workspace:FindFirstChild("NPCs")
    local searchRoot = npcFolder or workspace
    local giverModel = searchRoot:FindFirstChild(giverName, true)
    if not giverModel and searchRoot ~= workspace then
        giverModel = workspace:FindFirstChild(giverName, true)
    end

    if not giverModel then
        return nil, "Quest Giver is not loaded: " .. giverName
    end

    if not giverModel:IsA("Model") and giverModel.Parent and giverModel.Parent:IsA("Model") then
        giverModel = giverModel.Parent
    end

    local giverRoot = giverModel:IsA("Model")
        and (giverModel:FindFirstChild("HumanoidRootPart")
            or giverModel.PrimaryPart
            or giverModel:FindFirstChild("Head"))
        or nil

    if not giverRoot or not giverRoot:IsA("BasePart") then
        return nil, "Quest Giver has no usable root part: " .. giverName
    end

    return giverRoot, giverName
end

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
    if not level then return nil end

    -- The Marine faction starts with Trainee instead of Bandit.
    local team = LocalPlayer.Team
    if getCurrentSea() == "Sea1"
        and level < 10
        and team
        and string.find(string.lower(team.Name), "marine", 1, true) then
        return {
            minLevel = 0,
            id = "MarineQuest",
            stage = 1,
            mob = "Trainee",
        }
    end

    local seaQuests = QuestData[getCurrentSea()]
    if not seaQuests then return nil end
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

-- Auto Farm / Boss Farm worker
 task.spawn(function()
    while running do
        if State.AutoFarm or State.BossFarm then
            local character = getCharacter()
            local root = getRoot(character)
            if root then
                local bossOnly = State.BossFarm
                local wantedMob = (not bossOnly and State.AutoQuest) and activeQuestMob or nil
                local target = getNearestEnemy(bossOnly, wantedMob)
                if target then
                    local targetRoot = target:FindFirstChild("HumanoidRootPart")
                    local humanoid = target:FindFirstChildOfClass("Humanoid")
                    if targetRoot and humanoid and humanoid.Health > 0 then
                        -- Stay close to the target and face it; the old 7-stud
                        -- vertical offset could leave some weapons out of range.
                        pcall(function()
                            local attackPosition = (targetRoot.CFrame * CFrame.new(0, 0, 4)).Position
                            attackPosition = attackPosition + Vector3.new(0, 0.5, 0)
                            root.CFrame = CFrame.lookAt(attackPosition, targetRoot.Position)
                        end)

                        local attacked, attackInfo = attackOnce(humanoid)
                        if attacked then
                            setStatus("Target: " .. target.Name .. " | " .. attackInfo)
                        else
                            setStatus("Target: " .. target.Name .. " | " .. attackInfo)
                        end
                    end
                else
                    setStatus(State.BossFarm and "No boss found nearby/in Enemies" or "No live enemies found")
                end
            else
                setStatus("Waiting for character")
            end
        end
        task.wait(0.25)
    end
end)

-- Auto Quest worker: selects the highest regular quest allowed by the player's current level.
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
                questSummary.Text = ("Lv.%d | Island Secrets progression"):format(level)
                setStatus("Regular leveling ends at Lv. 2800; use Island Secrets for further levels")
            elseif not questRemote then
                activeQuestMob = quest.mob
                questSummary.Text = ("Lv.%d → %s (quest Lv.%d)"):format(level, quest.mob, quest.minLevel)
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
                    local playerRoot = getRoot()
                    local giverRoot, giverInfo = findQuestGiverRoot(quest.id)

                    if not playerRoot then
                        setStatus("Waiting for character before starting quest")
                    elseif not giverRoot then
                        setStatus(giverInfo .. " | move near the Quest Giver manually")
                    elseif (playerRoot.Position - giverRoot.Position).Magnitude > 3.5 then
                        local moved, moveError = pcall(function()
                            local approachPosition = (giverRoot.CFrame * CFrame.new(0, 0, 2)).Position
                            playerRoot.CFrame = CFrame.lookAt(approachPosition, giverRoot.Position)
                        end)
                        if moved then
                            setStatus("Moving to Quest Giver: " .. tostring(giverInfo))
                        else
                            setStatus("Could not approach Quest Giver: " .. tostring(moveError))
                        end
                    else
                        lastAttempt = os.clock()
                        local ok, result = pcall(function()
                            return questRemote:InvokeServer("StartQuest", quest.id, quest.stage)
                        end)
                        if not ok then
                            setStatus("Quest call failed: " .. tostring(result))
                        elseif result == false then
                            setStatus("Server rejected quest: " .. quest.id)
                        else
                            setStatus(("StartQuest sent: %s (Lv.%d+)"):format(quest.mob, quest.minLevel))
                        end
                    end
                elseif questVisible then
                    setStatus("Quest active: " .. quest.mob)
                end
            end
        else
            activeQuestMob = nil
            selectedQuestKey = nil
            local level = getPlayerLevel()
            questSummary.Text = level and ("Level: %d | Auto Quest: OFF"):format(level) or "Level: unavailable | Auto Quest: OFF"
        end
        task.wait(1)
    end
end)

-- Enemy ESP worker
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
                if not model or not model.Parent or not humanoid or not item.Billboard.Parent then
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

local function shutdown()
    if not running then
        return
    end
    running = false
    for key in pairs(State) do
        State[key] = false
    end
    if noclipConnection then
        noclipConnection:Disconnect()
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
closeButton.MouseButton1Click:Connect(shutdown)

connections[#connections + 1] = LocalPlayer.CharacterAdded:Connect(function()
    originalCollision = setmetatable({}, { __mode = "k" })
    noclipApplied = false
end)

setStatus("Loaded. Enable Auto Quest to select quests by your level.")
print("Blox Fruits Pro Hub loaded")