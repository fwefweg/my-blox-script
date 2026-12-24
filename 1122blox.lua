-- Blox Fruits | Event Gift & Candy Farm Console + Quest Farm + Noclip + Fruit&Melee
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local VirtualInputManager = game:GetService("VirtualInputManager")

local LP = Players.LocalPlayer
local PG = LP:WaitForChild("PlayerGui")

local State = {
    GiftFarm = false,      -- Авто-фарм подарков и вылезших из них мобов
    AutoQuest = false,
    AutoFarm = false,
    BossFarm = false,
    Noclip = false,
    UseFruit = true,
    UseMelee = true,
    Speed = 100,
    Jump = 50,
}

local running = true
local currentTarget = nil          -- { model = Model/Part, kind = "gift"/"candy"/"quest"/"boss" }
local activeQuestMob = nil
local currentQuestKey = nil
local lastQuestTry = 0
local lastGiftPos = nil
local handledGifts = {}
local lastAttack = 0
local lastSkill = 0
local stuckTime = 0
local lastPos = nil
local originalCollision = setmetatable({}, { __mode = "k" })

local SEA_BY_PLACE = { [2753915549]="Sea1", [4442272183]="Sea2", [7449423635]="Sea3" }

local QuestData = {
    Sea1 = {
        {1,"BanditQuest1",1,"Bandit"},{10,"JungleQuest",1,"Monkey"},{15,"JungleQuest",2,"Gorilla"},
        {30,"BuggyQuest1",1,"Pirate"},{40,"BuggyQuest1",2,"Brute"},{60,"DesertQuest",1,"Desert Bandit"},
        {75,"DesertQuest",2,"Desert Officer"},{90,"SnowQuest",1,"Snow Bandit"},{100,"SnowQuest",2,"Snowman"},
        {120,"MarineQuest2",1,"Chief Petty Officer"},{150,"SkyQuest",1,"Sky Bandit"},{175,"SkyQuest",2,"Dark Master"},
        {190,"PrisonerQuest",1,"Prisoner"},{210,"PrisonerQuest",2,"Dangerous Prisoner"},{225,"ImpelQuest",1,"Ruthless Prisoner"},
        {250,"ColosseumQuest",1,"Toga Warrior"},{275,"ColosseumQuest",2,"Gladiator"},{300,"MagmaQuest",1,"Military Soldier"},
        {325,"MagmaQuest",2,"Military Spy"},{375,"FishmanQuest",1,"Fishman Warrior"},{400,"FishmanQuest",2,"Fishman Commando"},
        {450,"SkyExp1Quest",1,"God's Guard"},{475,"SkyExp1Quest",2,"Shanda"},{525,"SkyExp2Quest",1,"Royal Squad"},
        {550,"SkyExp2Quest",2,"Royal Soldier"},{625,"FountainQuest",1,"Galley Pirate"},{650,"FountainQuest",2,"Galley Captain"},
    },
    Sea2 = {
        {700,"Area1Quest",1,"Raider"},{725,"Area1Quest",2,"Mercenary"},{775,"Area2Quest",1,"Swan Pirate"},
        {800,"Area2Quest",2,"Factory Staff"},{875,"MarineQuest3",1,"Marine Lieutenant"},{900,"MarineQuest3",2,"Marine Captain"},
        {950,"ZombieQuest",1,"Zombie"},{975,"ZombieQuest",2,"Vampire"},{1000,"SnowMountainQuest",1,"Snow Trooper"},
        {1050,"SnowMountainQuest",2,"Winter Warrior"},{1100,"IceSideQuest",1,"Lab Subordinate"},{1125,"IceSideQuest",2,"Horned Warrior"},
        {1175,"FireSideQuest",1,"Magma Ninja"},{1200,"FireSideQuest",2,"Lava Pirate"},{1250,"ShipQuest1",1,"Ship Deckhand"},
        {1275,"ShipQuest1",2,"Ship Engineer"},{1300,"ShipQuest2",1,"Ship Steward"},{1325,"ShipQuest2",2,"Ship Officer"},
        {1350,"FrostQuest",1,"Arctic Warrior"},{1375,"FrostQuest",2,"Snow Lurker"},{1425,"ForgottenQuest",1,"Sea Soldier"},
        {1450,"ForgottenQuest",2,"Water Fighter"},
    },
    Sea3 = {
        {1500,"PiratePortQuest",1,"Pirate Millionaire"},{1525,"PiratePortQuest",2,"Pistol Billionaire"},
        {1575,"DragonCrewQuest",1,"Dragon Crew Warrior"},{1600,"DragonCrewQuest",2,"Dragon Crew Archer"},
        {1625,"VenomCrewQuest",1,"Hydra Enforcer"},{1650,"VenomCrewQuest",2,"Venomous Assailant"},
        {1700,"MarineTreeIsland",1,"Marine Commodore"},{1725,"MarineTreeIsland",2,"Marine Rear Admiral"},
        {1775,"DeepForestIsland3",1,"Fishman Raider"},{1800,"DeepForestIsland3",2,"Fishman Captain"},
        {1825,"DeepForestIsland",1,"Forest Pirate"},{1850,"DeepForestIsland",2,"Mythological Pirate"},
        {1900,"DeepForestIsland2",1,"Jungle Pirate"},{1925,"DeepForestIsland2",2,"Musketeer Pirate"},
        {1975,"HauntedQuest1",1,"Reborn Skeleton"},{2000,"HauntedQuest1",2,"Living Zombie"},
        {2025,"HauntedQuest2",1,"Demonic Soul"},{2050,"HauntedQuest2",2,"Posessed Mummy"},
        {2075,"NutsIslandQuest",1,"Peanut Scout"},{2100,"NutsIslandQuest",2,"Peanut President"},
        {2125,"IceCreamIslandQuest",1,"Ice Cream Chef"},{2150,"IceCreamIslandQuest",2,"Ice Cream Commander"},
        {2200,"CakeQuest1",1,"Cookie Crafter"},{2225,"CakeQuest1",2,"Cake Guard"},
        {2250,"CakeQuest2",1,"Baking Staff"},{2275,"CakeQuest2",2,"Head Baker"},
        {2300,"ChocQuest1",1,"Cocoa Warrior"},{2325,"ChocQuest1",2,"Chocolate Bar Battler"},
        {2350,"ChocQuest2",1,"Sweet Thief"},{2375,"ChocQuest2",2,"Candy Rebel"},
        {2400,"CandyQuest1",1,"Candy Pirate"},{2425,"CandyQuest1",2,"Snow Demon"},
        {2450,"TikiQuest1",1,"Isle Outlaw"},{2475,"TikiQuest1",2,"Island Boy"},
        {2500,"TikiQuest2",1,"Sun-kissed Warrior"},{2525,"TikiQuest2",2,"Isle Champion"},
        {2550,"TikiQuest3",1,"Serpent Hunter"},{2575,"TikiQuest3",2,"Skull Slayer"},
        {2600,"SubmergedQuest1",1,"Reef Bandit"},{2625,"SubmergedQuest1",2,"Coral Pirate"},
        {2650,"SubmergedQuest2",1,"Sea Chanter"},{2675,"SubmergedQuest2",2,"Ocean Prophet"},
        {2700,"SubmergedQuest3",1,"High Disciple"},{2725,"SubmergedQuest3",2,"Grand Devotee"},
    },
}

local BossKeywords = {
    "gorilla king","bobby","yeti","vice admiral","greybeard","thunder god","wysper",
    "chief warden","swan","magma admiral","fishman lord","cyborg","diamond","jeremy",
    "fajita","don swan","smoke admiral","awakened ice admiral","tide keeper","stone",
    "island empress","kilo admiral","captain elephant","beautiful pirate","soul reaper","cake prince"
}

local NPCSkipKeywords = {
    "quest","dialogue","dialog","npc","elder","captain","detective","officer","trainer",
    "shop","merchant","blacksmith","bartender","barista","musketeer","bounty","hunter",
    "fighter","boss quest","castle","military detective","sword dealer","gun dealer"
}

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

local function isPlayerChar(model)
    return Players:GetPlayerFromCharacter(model) ~= nil
end

local function isNPCModel(model)
    if not model then return true end
    local lower = model.Name:lower()
    for _, kw in ipairs(NPCSkipKeywords) do
        if lower:find(kw, 1, true) then return true end
    end
    -- NPC обычно не находятся в папке Enemies и не имеют атрибута Enemy
    if model:GetAttribute("IsNPC") == true or model:GetAttribute("NPC") == true then return true end
    return false
end

local function isBossModel(model)
    if model:GetAttribute("IsBoss") == true then return true end
    local lower = model.Name:lower()
    for _, kw in ipairs(BossKeywords) do
        if lower:find(kw, 1, true) then return true end
    end
    return false
end

local function getPart(model)
    if not model then return nil end
    if model:IsA("BasePart") then return model end
    return model.PrimaryPart or model:FindFirstChild("HumanoidRootPart") or model:FindFirstChildWhichIsA("BasePart")
end

local function isAliveModel(model)
    if not model or not model.Parent then return false end
    local hum = model:FindFirstChildOfClass("Humanoid")
    if hum then return hum.Health > 0 end
    local part = getPart(model)
    if part then return part.Transparency < 0.9 end
    return false
end

local function getLevel()
    local data = LP:FindFirstChild("Data")
    local lvl = data and data:FindFirstChild("Level")
    if lvl then return tonumber(lvl.Value) or 1 end
    local attr = LP:GetAttribute("Level")
    if attr then return tonumber(attr) or 1 end
    local main = PG:FindFirstChild("Main")
    local lf = main and main:FindFirstChild("Level")
    local fr = lf and lf:FindFirstChild("Frame")
    local lb = fr and fr:FindFirstChild("Lv")
    if lb and lb.Text then
        local d = lb.Text:match("%d+")
        if d then return tonumber(d) or 1 end
    end
    return 1
end

local function getCurrentSea()
    local known = SEA_BY_PLACE[game.PlaceId]
    if known then return known end
    local l = getLevel()
    if l >= 1500 then return "Sea3" end
    if l >= 700 then return "Sea2" end
    return "Sea1"
end

local function getBestQuest(level)
    local list = QuestData[getCurrentSea()]
    if not list then return nil end
    local best = nil
    for _, e in ipairs(list) do
        if level >= e[1] then
            best = { id = e[2], stage = e[3], mob = e[4], minLevel = e[1] }
        else break end
    end
    return best
end

local function getQuestRemote()
    local r = ReplicatedStorage:FindFirstChild("Remotes")
    return r and r:FindFirstChild("CommF_")
end

-- ===== ПОИСК ПОДАРКОВ =====
local function isGiftObject(obj)
    if not obj or not obj.Parent then return false end
    if handledGifts[obj] then return false end
    if obj:IsDescendantOf(getChar() or LP) then return false end
    local name = obj.Name:lower()
    local isGiftName = name:find("present") or name:find("gift") or name:find("eventbox") or name:find("xmas") or name:find("christmas")
    if not isGiftName then return false end
    -- Исключаем огромные модели и интерфейсы
    local part = getPart(obj)
    if not part then return false end
    if part.Transparency >= 0.9 then return false end
    return true
end

local function findNearestGift()
    local hrp = getRoot()
    if not hrp then return nil end
    local myPos = hrp.Position
    local best, bestDist = nil, math.huge

    local roots = { workspace }
    local wo = workspace:FindFirstChild("_WorldOrigin")
    if wo then table.insert(roots, wo) end

    for _, root in ipairs(roots) do
        for _, obj in ipairs(root:GetDescendants()) do
            if (obj:IsA("Model") or obj:IsA("BasePart")) and isGiftObject(obj) then
                local part = getPart(obj)
                if part then
                    local d = (part.Position - myPos).Magnitude
                    if d < bestDist then
                        best, bestDist = { model = obj, part = part, kind = "gift" }, d
                    end
                end
            end
        end
    end
    return best
end

-- ===== ПОИСК МОБОВ ИЗ ПОДАРКОВ (КОНФЕТЫ) =====
local function findCandyMob()
    local hrp = getRoot()
    if not hrp then return nil end
    local myPos = hrp.Position
    local center = lastGiftPos or myPos
    local best, bestDist = nil, math.huge

    local function checkModel(model)
        if not model or model:IsA("Accessory") then return end
        if model == getChar() or isPlayerChar(model) or isNPCModel(model) then return end
        local hum = model:FindFirstChildOfClass("Humanoid")
        local root = model:FindFirstChild("HumanoidRootPart")
        if not hum or not root or hum.Health <= 0 then return end

        local dMe = (root.Position - myPos).Magnitude
        local dGift = (root.Position - center).Magnitude
        -- моб рядом с нами или рядом с последним разбитым подарком
        if dMe < 90 or dGift < 70 then
            if dMe < bestDist then
                bestDist = dMe
                best = { model = model, part = root, kind = "candy" }
            end
        end
    end

    -- сначала смотрим папки Enemies
    for _, folder in ipairs(getEnemiesFolders()) do
        for _, m in ipairs(folder:GetChildren()) do
            if m:IsA("Model") then checkModel(m) end
        end
    end

    -- затем смотрим объекты рядом с подарком/игроком в Workspace (если мобы спавнятся вне Enemies)
    for _, obj in ipairs(workspace:GetChildren()) do
        if obj:IsA("Model") then checkModel(obj) end
    end
    local wo = workspace:FindFirstChild("_WorldOrigin")
    if wo then
        for _, obj in ipairs(wo:GetChildren()) do
            if obj:IsA("Model") then checkModel(obj) end
        end
    end

    return best
end

-- ===== ПОИСК ЦЕЛИ ДЛЯ КВЕСТА / БОССА =====
local function findQuestOrBossTarget(bossOnly, wantedName)
    local root = getRoot()
    if not root then return nil end
    local best, bestDist = nil, math.huge
    local wantedLower = wantedName and wantedName:lower() or nil

    for _, folder in ipairs(getEnemiesFolders()) do
        for _, model in ipairs(folder:GetChildren()) do
            if model:IsA("Model") and not isPlayerChar(model) and not isNPCModel(model) then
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
                        if d < bestDist then
                            bestDist = d
                            best = { model = model, part = hrp, kind = bossOnly and "boss" or "quest" }
                        end
                    end
                end
            end
        end
    end
    return best
end

-- ===== АТАКА: ФРУКТ + РУКИ ОДНОВРЕМЕННО =====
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

local function facePos(pos)
    local hrp = getRoot()
    if not hrp then return end
    local flat = Vector3.new(pos.X, hrp.Position.Y, pos.Z)
    if (flat - hrp.Position).Magnitude > 0.1 then
        hrp.CFrame = CFrame.lookAt(hrp.Position, flat)
    end
end

local function attackTarget(target)
    if not target or not target.model or not target.part then return end
    local now = tick()
    if now - lastAttack < 0.14 then return end
    lastAttack = now

    facePos(target.part.Position)

    -- 1) Руки / оружие
    if State.UseMelee then
        local tool = equipTool()
        if tool then pcall(function() tool:Activate() end) end
        local cam = workspace.CurrentCamera
        local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
        local cx, cy = math.floor(vp.X/2), math.floor(vp.Y/2)
        pcall(function()
            VirtualInputManager:SendMouseButtonEvent(cx, cy, 0, true, game, 1)
            VirtualInputManager:SendMouseButtonEvent(cx, cy, 0, false, game, 1)
        end)
    end

    -- 2) Скиллы фрукта (параллельно, раз в ~0.4 сек, чтобы не мешать рукам)
    if State.UseFruit and now - lastSkill > 0.35 then
        lastSkill = now
        for _, key in ipairs({"Z","X","C","V","F"}) do
            pcall(function()
                VirtualInputManager:SendKeyEvent(true, key, false, game)
                task.wait(0.015)
                VirtualInputManager:SendKeyEvent(false, key, false, game)
            end)
        end
    end
end

-- ===== ДВИЖЕНИЕ (ПЛАВНО, БЕЗ ТП) =====
local function moveToPos(pos, dt)
    local c = getChar()
    if not c then return false end
    local hrp = c:FindFirstChild("HumanoidRootPart")
    local hum = c:FindFirstChildOfClass("Humanoid")
    if not hrp or not hum then return false end

    local flat = Vector3.new(pos.X, hrp.Position.Y, pos.Z)
    local dist = (flat - hrp.Position).Magnitude
    if dist <= 9 then
        hum:MoveTo(hrp.Position)
        return true
    end

    hum.WalkSpeed = State.Speed
    hum:MoveTo(flat)

    if lastPos and (hrp.Position - lastPos).Magnitude < 0.6 then
        stuckTime = stuckTime + dt
        if stuckTime > 0.7 then
            hum.Jump = true
            stuckTime = 0
        end
    else
        stuckTime = 0
    end
    lastPos = hrp.Position
    return false
end

-- ===== NOCLIP =====
local function applyNoclip()
    local c = getChar()
    if not c then return end
    for _, p in ipairs(c:GetDescendants()) do
        if p:IsA("BasePart") then
            if originalCollision[p] == nil then originalCollision[p] = p.CanCollide end
            p.CanCollide = false
        end
    end
end

local function restoreCollision()
    for p, old in pairs(originalCollision) do
        if p and p.Parent then pcall(function() p.CanCollide = old end) end
        originalCollision[p] = nil
    end
end

LP.CharacterAdded:Connect(function()
    originalCollision = setmetatable({}, { __mode = "k" })
    task.wait(0.3)
    if State.Noclip then applyNoclip() end
end)

RunService.Stepped:Connect(function()
    if not running then return end
    if State.Noclip then
        applyNoclip()
    elseif next(originalCollision) then
        restoreCollision()
    end
end)

-- ===== КОНСОЛЬ =====
local old = PG:FindFirstChild("FarmConsole")
if old then old:Destroy() end

local gui = Instance.new("ScreenGui")
gui.Name = "FarmConsole"
gui.ResetOnSpawn = false
gui.Parent = PG

local main = Instance.new("Frame")
main.Size = UDim2.fromOffset(310, 390)
main.Position = UDim2.new(0, 24, 0, 70)
main.BackgroundColor3 = Color3.fromRGB(16, 20, 28)
main.BackgroundTransparency = 0.08
main.BorderSizePixel = 0
main.Active = true
main.Draggable = true
main.Parent = gui
local mc = Instance.new("UICorner"); mc.CornerRadius = UDim.new(0, 12); mc.Parent = main

local title = Instance.new("TextLabel")
title.BackgroundTransparency = 1
title.Position = UDim2.fromOffset(14, 8)
title.Size = UDim2.new(1, -28, 0, 22)
title.Font = Enum.Font.GothamBold
title.Text = "EVENT & FARM CONSOLE"
title.TextColor3 = Color3.fromRGB(235, 242, 248)
title.TextSize = 14
title.TextXAlignment = Enum.TextXAlignment.Left
title.Parent = main

local function makeBtn(text, y, onClick)
    local b = Instance.new("TextButton")
    b.Size = UDim2.new(1, -28, 0, 28)
    b.Position = UDim2.fromOffset(14, y)
    b.BackgroundColor3 = Color3.fromRGB(30, 38, 50)
    b.BorderSizePixel = 0
    b.Text = text
    b.TextColor3 = Color3.fromRGB(225, 232, 240)
    b.Font = Enum.Font.GothamMedium
    b.TextSize = 12
    b.AutoButtonColor = false
    b.Parent = main
    local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 8); c.Parent = b
    b.MouseButton1Click:Connect(function() onClick(b) end)
    return b
end

local function refreshToggle(btn, label, state)
    btn.Text = label .. ": " .. (state and "ON" or "OFF")
    btn.BackgroundColor3 = state and Color3.fromRGB(42, 92, 74) or Color3.fromRGB(30, 38, 50)
end

local y = 36
local bGift = makeBtn("Gift & Candy Farm: OFF", y, function(b)
    State.GiftFarm = not State.GiftFarm
    currentTarget = nil
    refreshToggle(b, "Gift & Candy Farm", State.GiftFarm)
end); y = y + 32

local bQuest = makeBtn("Auto Quest: OFF", y, function(b)
    State.AutoQuest = not State.AutoQuest
    currentTarget = nil
    refreshToggle(b, "Auto Quest", State.AutoQuest)
end); y = y + 32

local bFarm = makeBtn("Auto Farm: OFF", y, function(b)
    State.AutoFarm = not State.AutoFarm
    currentTarget = nil
    refreshToggle(b, "Auto Farm", State.AutoFarm)
end); y = y + 32

local bBoss = makeBtn("Boss Farm: OFF", y, function(b)
    State.BossFarm = not State.BossFarm
    currentTarget = nil
    refreshToggle(b, "Boss Farm", State.BossFarm)
end); y = y + 32

local bNoclip = makeBtn("Noclip: OFF", y, function(b)
    State.Noclip = not State.Noclip
    refreshToggle(b, "Noclip", State.Noclip)
    if State.Noclip then applyNoclip() else restoreCollision() end
end); y = y + 32

local bFM = makeBtn("Fruit + Melee: ON", y, function(b)
    State.UseFruit = not State.UseFruit
    State.UseMelee = not State.UseMelee
    local on = State.UseFruit and State.UseMelee
    b.Text = "Fruit + Melee: " .. (on and "ON" or "OFF")
    b.BackgroundColor3 = on and Color3.fromRGB(42, 92, 74) or Color3.fromRGB(30, 38, 50)
end); y = y + 32

makeBtn("Speed +10", y, function() State.Speed = math.min(State.Speed + 10, 250) end)
makeBtn("Speed -10", y + 30, function() State.Speed = math.max(State.Speed - 10, 16) end)
makeBtn("Jump +50", y + 60, function() State.Jump = math.min(State.Jump + 50, 300) end)
makeBtn("Jump -50", y + 90, function() State.Jump = math.max(State.Jump - 50, 50) end)

local status = Instance.new("TextLabel")
status.BackgroundTransparency = 1
status.Position = UDim2.new(0, 14, 1, -28)
status.Size = UDim2.new(1, -28, 0, 22)
status.Font = Enum.Font.Gotham
status.Text = "Ready"
status.TextColor3 = Color3.fromRGB(150, 170, 185)
status.TextSize = 11
status.TextXAlignment = Enum.TextXAlignment.Left
status.Parent = main

local function setStatus(t) status.Text = tostring(t) end

-- ===== АВТО-КВЕСТ ЦИКЛ =====
task.spawn(function()
    while running do
        if State.AutoQuest then
            local lvl = getLevel()
            local quest = getBestQuest(lvl)
            local remote = getQuestRemote()
            if not quest then
                activeQuestMob = nil
                setStatus("No quest for Lv." .. tostring(lvl))
            elseif not remote then
                activeQuestMob = quest.mob
                setStatus("CommF_ not loaded")
            else
                activeQuestMob = quest.mob
                local mainGui = PG:FindFirstChild("Main")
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
                    pcall(function() remote:InvokeServer("StartQuest", quest.id, quest.stage) end)
                end
            end
        else
            activeQuestMob = nil
            currentQuestKey = nil
        end
        task.wait(1)
    end
end)

-- ===== ГЛАВНЫЙ ЦИКЛ ФАРМА =====
RunService.Heartbeat:Connect(function(dt)
    if not running then return end
    local c = getChar()
    if c then
        local hum = c:FindFirstChildOfClass("Humanoid")
        if hum then
            hum.WalkSpeed = State.Speed
            hum.JumpPower = State.Jump
        end
    end

    if not (State.GiftFarm or State.AutoFarm or State.BossFarm or State.AutoQuest) then return end

    -- 1. Если есть текущая цель — держим её, пока жива (никаких переключений!)
    if currentTarget then
        if not isAliveModel(currentTarget.model) then
            if currentTarget.kind == "gift" then
                handledGifts[currentTarget.model] = true
                lastGiftPos = currentTarget.part and currentTarget.part.Position or lastGiftPos
            end
            currentTarget = nil
        elseif currentTarget.kind == "gift" then
            local part = getPart(currentTarget.model)
            if not part or part.Transparency >= 0.9 then
                handledGifts[currentTarget.model] = true
                lastGiftPos = part and part.Position or lastGiftPos
                currentTarget = nil
            end
        elseif currentTarget.kind == "quest" and State.AutoQuest and activeQuestMob then
            if not currentTarget.model.Name:lower():find(activeQuestMob:lower(), 1, true) then
                currentTarget = nil
            end
        end
    end

    -- 2. Если цели нет — выбираем новую по приоритету
    if not currentTarget then
        if State.GiftFarm then
            -- Сначала добиваем вылезшего моба из подарка (конфеты)
            local mob = findCandyMob()
            if mob then
                currentTarget = mob
                setStatus("Candy mob: " .. mob.model.Name)
            else
                local gift = findNearestGift()
                if gift then
                    currentTarget = gift
                    lastGiftPos = gift.part.Position
                    setStatus("Gift: " .. gift.model.Name)
                else
                    setStatus("Waiting gifts...")
                end
            end
        elseif State.BossFarm then
            local boss = findQuestOrBossTarget(true, nil)
            if boss then
                currentTarget = boss
                setStatus("Boss: " .. boss.model.Name)
            else
                setStatus("Boss not found")
            end
        elseif State.AutoFarm or State.AutoQuest then
            local wanted = State.AutoQuest and activeQuestMob or nil
            local target = findQuestOrBossTarget(false, wanted)
            if target then
                currentTarget = target
                setStatus("Quest mob: " .. target.model.Name)
            else
                setStatus(wanted and ("Waiting: " .. wanted) or "No enemies")
            end
        end
    end

    -- 3. Двигаемся и бьём текущую цель
    if currentTarget and currentTarget.part then
        local pos = currentTarget.part.Position
        local arrived = moveToPos(pos, dt)
        if arrived then
            attackTarget(currentTarget)
            setStatus("Attacking: " .. currentTarget.model.Name)
        else
            setStatus("Moving to: " .. currentTarget.model.Name)
        end
    end
end)

-- ===== КЛАВИШИ =====
UserInputService.InputBegan:Connect(function(input, gp)
    if gp then return end
    if input.KeyCode == Enum.KeyCode.F9 then
        running = false
        restoreCollision()
        gui:Destroy()
        print("[FarmConsole] Unloaded")
    end
end)

setStatus("Loaded. Enable Gift & Candy Farm or Auto Quest.")
print("[FarmConsole] Loaded with Gift & Candy Farm")