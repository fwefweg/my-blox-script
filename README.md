-- Blox Fruits | Self-written AutoFarm (Overcast Edition)
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local VIM = game:GetService("VirtualInputManager")
local LP = Players.LocalPlayer

local C = {
    bgTop = Color3.fromRGB(72,78,92),
    bgBottom = Color3.fromRGB(120,130,148),
    panel = Color3.fromRGB(88,96,112),
    panelAlt = Color3.fromRGB(104,113,130),
    mist = Color3.fromRGB(180,190,205),
    text = Color3.fromRGB(235,240,248),
    rain = Color3.fromRGB(150,200,235),
    border = Color3.fromRGB(140,150,170),
}

local seas = {
    [1] = {
        islands = {"Starter Island","Jungle Island","Pirate Village","Desert","Frozen Village","Marine Fortress","Skylands","Prison","Colosseum","Magma Village","Underwater City","Upper Skylands","Fountain City"},
        bosses = {"Gorilla King","Bobby the Clown","Yeti","Vice Admiral","Greybeard","Thunder God","Wysper","Chief Warden","Swan","Magma Admiral","Fishman Lord","Cyborg"}
    },
    [2] = {
        islands = {"Kingdom of Rose","Green Zone","Graveyard","Snow Mountain","Hot and Cold","Cursed Ship","Ice Castle","Forgotten Island"},
        bosses = {"Diamond","Jeremy","Fajita","Don Swan","Smoke Admiral","Awakened Ice Admiral","Tide Keeper"}
    },
    [3] = {
        islands = {"Port Town","Hydra Island","Great Tree","Floating Turtle","Haunted Castle","Sea of Treats","Tiki Outpost"},
        bosses = {"Stone","Island Empress","Kilo Admiral","Captain Elephant","Beautiful Pirate","Soul Reaper","Cake Prince"}
    }
}

local state = {
    autoFarm = false,
    autoBoss = false,
    autoMastery = false,
    autoChest = false,
    autoBerry = false,
    autoBone = false,
    autoMaterial = false,
    autoFish = false,
    autoSkill = true,
    esp = false,
    speed = 16,
    jump = 50,
    masteryType = "Melee",
    bossSea = 1,
    islandSea = 1,
}

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "BF_AutoFarm"
ScreenGui.ResetOnSpawn = false
ScreenGui.IgnoreGuiInset = true
ScreenGui.Parent = LP:WaitForChild("PlayerGui")

local Main = Instance.new("Frame")
Main.Size = UDim2.new(0, 340, 0, 540)
Main.Position = UDim2.new(0, 24, 0, 60)
Main.BackgroundColor3 = C.bgBottom
Main.BorderSizePixel = 0
Main.Active = true
Main.Draggable = true
Main.ClipsDescendants = true
Main.Parent = ScreenGui

local grad = Instance.new("UIGradient")
grad.Rotation = 90
grad.Color = ColorSequence.new({
    ColorSequenceKeypoint.new(0, C.bgTop),
    ColorSequenceKeypoint.new(0.55, C.panel),
    ColorSequenceKeypoint.new(1, C.bgBottom)
})
grad.Parent = Main

local Title = Instance.new("TextLabel")
Title.Size = UDim2.new(1, 0, 0, 38)
Title.BackgroundColor3 = C.panel
Title.BackgroundTransparency = 0.25
Title.BorderSizePixel = 0
Title.Text = "☁  BLOX FRUITS  •  AUTOFARM"
Title.TextColor3 = C.text
Title.Font = Enum.Font.GothamMedium
Title.TextSize = 14
Title.Parent = Main

local TabsFrame = Instance.new("Frame")
TabsFrame.Size = UDim2.new(1, -16, 0, 30)
TabsFrame.Position = UDim2.new(0, 8, 0, 44)
TabsFrame.BackgroundTransparency = 1
TabsFrame.Parent = Main

local tabNames = {"Фарм", "Ресурсы", "Телепорты", "Настройки"}
local tabButtons = {}
local tabFrames = {}

for i, name in ipairs(tabNames) do
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(0, 78, 1, 0)
    btn.Position = UDim2.new(0, (i-1)*80, 0, 0)
    btn.BackgroundColor3 = C.panelAlt
    btn.BackgroundTransparency = 0.15
    btn.BorderSizePixel = 0
    btn.Text = name
    btn.TextColor3 = C.text
    btn.Font = Enum.Font.Gotham
    btn.TextSize = 11
    btn.AutoButtonColor = false
    btn.Parent = TabsFrame
    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 6)
    corner.Parent = btn
    tabButtons[i] = btn
    btn.MouseEnter:Connect(function()
        TweenService:Create(btn, TweenInfo.new(0.15), {BackgroundTransparency = 0.02, BackgroundColor3 = C.mist}):Play()
    end)
    btn.MouseLeave:Connect(function()
        TweenService:Create(btn, TweenInfo.new(0.15), {BackgroundTransparency = 0.15, BackgroundColor3 = C.panelAlt}):Play()
    end)
end

local Content = Instance.new("Frame")
Content.Size = UDim2.new(1, -16, 1, -110)
Content.Position = UDim2.new(0, 8, 0, 80)
Content.BackgroundTransparency = 1
Content.Parent = Main

for i = 1, 4 do
    local f = Instance.new("Frame")
    f.Size = UDim2.new(1, 0, 1, 0)
    f.BackgroundTransparency = 1
    f.Visible = false
    f.Parent = Content
    tabFrames[i] = f
end

local function selectTab(idx)
    for i, f in ipairs(tabFrames) do f.Visible = (i == idx) end
    for i, b in ipairs(tabButtons) do
        b.BackgroundColor3 = (i == idx) and C.mist or C.panelAlt
        b.BackgroundTransparency = (i == idx) and 0.05 or 0.15
    end
end

for i, btn in ipairs(tabButtons) do
    btn.MouseButton1Click:Connect(function() selectTab(i) end)
end

local Status = Instance.new("TextLabel")
Status.Size = UDim2.new(1, -20, 0, 24)
Status.Position = UDim2.new(0, 10, 1, -28)
Status.BackgroundTransparency = 1
Status.Text = ""
Status.TextColor3 = C.rain
Status.Font = Enum.Font.Gotham
Status.TextSize = 11
Status.TextXAlignment = Enum.TextXAlignment.Left
Status.Parent = Main

local function setStatus(t) Status.Text = t end

local function makeButton(parent, text, callback, y)
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(1, -12, 0, 30)
    btn.Position = UDim2.new(0, 6, 0, y or 0)
    btn.BackgroundColor3 = C.panelAlt
    btn.BackgroundTransparency = 0.15
    btn.BorderSizePixel = 0
    btn.Text = text
    btn.TextColor3 = C.text
    btn.Font = Enum.Font.Gotham
    btn.TextSize = 11
    btn.AutoButtonColor = false
    btn.Parent = parent
    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 6)
    corner.Parent = btn
    local stroke = Instance.new("UIStroke")
    stroke.Color = C.border
    stroke.Thickness = 1
    stroke.Transparency = 0.6
    stroke.Parent = btn
    btn.MouseEnter:Connect(function()
        TweenService:Create(btn, TweenInfo.new(0.15), {BackgroundTransparency = 0.02, BackgroundColor3 = C.mist}):Play()
    end)
    btn.MouseLeave:Connect(function()
        TweenService:Create(btn, TweenInfo.new(0.15), {BackgroundTransparency = 0.15, BackgroundColor3 = C.panelAlt}):Play()
    end)
    btn.MouseButton1Click:Connect(function() callback(btn) end)
    return btn
end

-- ===== ПОИСК =====
local function getEnemiesContainer()
    local e = Workspace:FindFirstChild("Enemies")
    if e then return e end
    local wo = Workspace:FindFirstChild("_WorldOrigin")
    if wo and wo:FindFirstChild("Enemies") then return wo.Enemies end
    return Workspace
end

local function findInContainer(container, lowerName)
    for _, v in ipairs(container:GetChildren()) do
        if v:IsA("Model") and v.Name:lower():find(lowerName, 1, true) then
            local part = v.PrimaryPart or v:FindFirstChild("HumanoidRootPart") or v:FindFirstChildWhichIsA("BasePart")
            if part then return v, part end
        end
    end
    return nil
end

local function findIslandModel(displayName)
    local candidates = {displayName}
    local firstWord = displayName:match("^(%S+)")
    if firstWord and firstWord ~= displayName then table.insert(candidates, firstWord) end
    local containers = {}
    local map = Workspace:FindFirstChild("Map") or Workspace:FindFirstChild("Islands")
    if map then table.insert(containers, map) end
    table.insert(containers, Workspace)
    for _, container in ipairs(containers) do
        for _, cand in ipairs(candidates) do
            local v, part = findInContainer(container, cand:lower())
            if v then return v, part end
        end
    end
    for _, cand in ipairs(candidates) do
        for _, v in ipairs(Workspace:GetDescendants()) do
            if v:IsA("Model") and v.Name:lower():find(cand:lower(), 1, true) then
                local p = v.PrimaryPart or v:FindFirstChild("HumanoidRootPart") or v:FindFirstChildWhichIsA("BasePart")
                if p then return v, p end
            end
        end
    end
    return nil
end

local function findBossModel(displayName)
    local lower = displayName:lower()
    local enemies = getEnemiesContainer()
    local v, part = findInContainer(enemies, lower)
    if v then return v, part end
    for _, v in ipairs(Workspace:GetDescendants()) do
        if v:IsA("Model") and v.Name:lower():find(lower, 1, true) then
            local hrp = v:FindFirstChild("HumanoidRootPart")
            if hrp then return v, hrp end
        end
    end
    return nil
end

local function findResource(keywords, maxDist)
    local char = LP.Character
    if not char then return nil end
    local root = char:FindFirstChild("HumanoidRootPart")
    if not root then return nil end
    local best, bestDist = nil, maxDist or 800
    for _, v in ipairs(Workspace:GetDescendants()) do
        if v:IsA("Model") then
            local n = v.Name:lower()
            for _, kw in ipairs(keywords) do
                if n:find(kw:lower(), 1, true) then
                    local p = v.PrimaryPart or v:FindFirstChild("HumanoidRootPart") or v:FindFirstChildWhichIsA("BasePart")
                    if p then
                        local d = (p.Position - root.Position).Magnitude
                        if d < bestDist then best, bestDist = v, d end
                    end
                    break
                end
            end
        end
    end
    return best, bestDist
end

local function teleportTo(pos)
    local char = LP.Character
    if char then
        local hrp = char:FindFirstChild("HumanoidRootPart")
        if hrp then
            hrp.CFrame = CFrame.new(pos + Vector3.new(0, 5, 0))
            return true
        end
    end
    return false
end

-- ===== АТАКА =====
local function getToolByType(t)
    local bp = LP:FindFirstChild("Backpack")
    if not bp then return nil end
    local keywords = {}
    if t == "Melee" then keywords = {"Melee","Combat","Black Leg","Electro","Fishman Karate","Superhuman"}
    elseif t == "Sword" then keywords = {"Sword","Blade","Cutlass","Saber","Katana","Trident","Staff","Scythe","Axe"}
    elseif t == "Gun" then keywords = {"Gun","Pistol","Rifle","Shotgun","Bazooka","Bow","Cannon"}
    end
    for _, tool in ipairs(bp:GetChildren()) do
        if tool:IsA("Tool") then
            local n = tool.Name:lower()
            for _, kw in ipairs(keywords) do
                if n:find(kw:lower(), 1, true) then return tool end
            end
        end
    end
    return nil
end

local function attackOnce(useType)
    local char = LP.Character
    if not char then return end
    local hum = char:FindFirstChildOfClass("Humanoid")
    if not hum then return end
    local tool = nil
    if useType and state.masteryType ~= "Fruit" then
        tool = getToolByType(state.masteryType)
    end
    if not tool then
        tool = char:FindFirstChildOfClass("Tool") or getToolByType("Melee") or getToolByType("Sword")
    end
    if tool then
        pcall(function() hum:EquipTool(tool) end)
        pcall(function() tool:Activate() end)
    end
    pcall(function()
        VIM:SendMouseButtonEvent(0, 0, 0, true, game, 1)
        VIM:SendMouseButtonEvent(0, 0, 0, false, game, 1)
    end)
    if state.autoSkill then
        for _, key in ipairs({"Z","X","C","V","F"}) do
            pcall(function()
                VIM:SendKeyEvent(true, key, false, game)
                task.wait(0.03)
                VIM:SendKeyEvent(false, key, false, game)
            end)
        end
    end
end

local function getNearestEnemy(maxDist)
    local char = LP.Character
    if not char then return nil end
    local root = char:FindFirstChild("HumanoidRootPart")
    if not root then return nil end
    local container = getEnemiesContainer()
    local best, bestDist = nil, maxDist or 1500
    local function check(e)
        if not e or e == char then return end
        local hum = e:FindFirstChildOfClass("Humanoid")
        local hrp = e:FindFirstChild("HumanoidRootPart")
        if hum and hrp and hum.Health > 0 then
            local d = (hrp.Position - root.Position).Magnitude
            if d < bestDist then best, bestDist = e, d end
        end
    end
    for _, e in ipairs(container:GetChildren()) do
        if e:IsA("Model") then check(e) end
    end
    if not best then
        for _, e in ipairs(Workspace:GetDescendants()) do
            if e:IsA("Model") and e:FindFirstChild("HumanoidRootPart") and e:FindFirstChildOfClass("Humanoid") then
                check(e)
                if best and bestDist < 80 then break end
            end
        end
    end
    return best, bestDist
end

local function getNearestBoss(maxDist)
    local char = LP.Character
    if not char then return nil end
    local root = char:FindFirstChild("HumanoidRootPart")
    if not root then return nil end
    local list = seas[state.bossSea].bosses
    local best, bestDist = nil, maxDist or 3000
    for _, name in ipairs(list) do
        local v, hrp = findBossModel(name)
        if v and hrp then
            local d = (hrp.Position - root.Position).Magnitude
            if d < bestDist then best, bestDist = v, d end
        end
    end
    return best, bestDist
end

-- ===== ВКЛАДКА ФАРМ =====
local farmFrame = tabFrames[1]
local y = 4
local function addFarmToggle(text, key, callback)
    local btn = makeButton(farmFrame, text, function(b)
        state[key] = not state[key]
        b.Text = text .. (state[key] and " ВКЛ" or " ВЫКЛ")
        if callback then callback() end
    end, y)
    btn.Text = text .. " ВЫКЛ"
    y = y + 34
end

addFarmToggle("🌫 Автофарм", "autoFarm")
addFarmToggle("👹 Авто-босс", "autoBoss")
addFarmToggle("⚔ Авто-мастерство", "autoMastery")
makeButton(farmFrame, "Тип: Melee", function(b)
    local types = {"Melee","Sword","Gun","Fruit"}
    local idx = 1
    for i, t in ipairs(types) do if t == state.masteryType then idx = i break end end
    idx = idx % #types + 1
    state.masteryType = types[idx]
    b.Text = "Тип: " .. state.masteryType
end, y)
y = y + 34
addFarmToggle("🐟 Авто-рыбалка", "autoFish", function()
    if state.autoFish then
        task.spawn(function()
            while state.autoFish do
                pcall(function()
                    VIM:SendKeyEvent(true, "E", false, game)
                    task.wait(0.05)
                    VIM:SendKeyEvent(false, "E", false, game)
                end)
                task.wait(0.8)
                pcall(function()
                    VIM:SendKeyEvent(true, "A", false, game)
                    task.wait(0.15)
                    VIM:SendKeyEvent(false, "A", false, game)
                end)
                pcall(function()
                    VIM:SendKeyEvent(true, "D", false, game)
                    task.wait(0.15)
                    VIM:SendKeyEvent(false, "D", false, game)
                end)
                task.wait(0.4)
            end
        end)
    end
end)
makeButton(farmFrame, "➤ TP Factory Raid", function()
    local v, part = findIslandModel("Factory")
    if v and part then teleportTo(part.Position); setStatus("TP Factory") else setStatus("Factory не найден") end
end, y)
y = y + 34
makeButton(farmFrame, "➤ TP Pirate Village", function()
    local v, part = findIslandModel("Pirate Village")
    if v and part then teleportTo(part.Position); setStatus("TP Pirate Village") else setStatus("Pirate Village не найден") end
end, y)

-- ===== ВКЛАДКА РЕСУРСЫ =====
local resFrame = tabFrames[2]
local ry = 4
local function addResToggle(text, key, keywords)
    local btn = makeButton(resFrame, text, function(b)
        state[key] = not state[key]
        b.Text = text .. (state[key] and " ВКЛ" or " ВЫКЛ")
    end, ry)
    btn.Text = text .. " ВЫКЛ"
    ry = ry + 34
end
addResToggle("📦 Сундуки", "autoChest", {"Chest"})
addResToggle("🍓 Ягоды", "autoBerry", {"Berry"})
addResToggle("🦴 Кости", "autoBone", {"Bone"})
addResToggle("🧱 Материалы", "autoMaterial", {"Material","Leather","Iron","Wood","Obsidian","Magma Ore","Fish Tail","Angel Wings","Dragon Scale","Gun Powder","String","Pirate Belt","Demonic Wisp","Conjured Cocoa","Mini Tushita","Rainbow Reindeer"})

-- ===== ВКЛАДКА ТЕЛЕПОРТЫ =====
local tpFrame = tabFrames[3]
local tpSea = 1
local tpList = Instance.new("ScrollingFrame")
tpList.Size = UDim2.new(1, 0, 1, -70)
tpList.Position = UDim2.new(0, 0, 0, 34)
tpList.BackgroundTransparency = 1
tpList.BorderSizePixel = 0
tpList.ScrollBarThickness = 4
tpList.CanvasSize = UDim2.new(0, 0, 0, 0)
tpList.Parent = tpFrame

local tpLayout = Instance.new("UIListLayout")
tpLayout.Padding = UDim.new(0, 5)
tpLayout.SortOrder = Enum.SortOrder.LayoutOrder
tpLayout.Parent = tpList

local function fillTP(sea)
    for _, ch in ipairs(tpList:GetChildren()) do if ch:IsA("TextButton") then ch:Destroy() end end
    local list = seas[sea].islands
    for _, name in ipairs(list) do
        local b = makeButton(tpList, name, function()
            local v, part = findIslandModel(name)
            if v and part then teleportTo(part.Position); setStatus("TP: "..name) else setStatus("Не найден: "..name) end
        end, 0)
        b.Size = UDim2.new(1, -12, 0, 28)
    end
    tpList.CanvasSize = UDim2.new(0, 0, 0, #list * 33)
end

for i = 1, 3 do
    local b = Instance.new("TextButton")
    b.Size = UDim2.new(0, 96, 0, 26)
    b.Position = UDim2.new(0, (i-1)*100, 0, 2)
    b.BackgroundColor3 = C.panelAlt
    b.BackgroundTransparency = 0.15
    b.BorderSizePixel = 0
    b.Text = i.." Море"
    b.TextColor3 = C.text
    b.Font = Enum.Font.Gotham
    b.TextSize = 11
    b.AutoButtonColor = false
    b.Parent = tpFrame
    local corner = Instance.new("UICorner"); corner.CornerRadius = UDim.new(0, 6); corner.Parent = b
    b.MouseButton1Click:Connect(function()
        tpSea = i
        fillTP(i)
    end)
end

-- ===== ВКЛАДКА НАСТРОЙКИ =====
local setFrame = tabFrames[4]
local sy = 4
local function addSetting(text, callback)
    local b = makeButton(setFrame, text, callback, sy)
    sy = sy + 34
    return b
end
local espBtn = addSetting("👁 ESP: ВЫКЛ", function(b)
    state.esp = not state.esp
    espFolder.Enabled = state.esp
    b.Text = "👁 ESP: " .. (state.esp and "ВКЛ" or "ВЫКЛ")
end)
addSetting("⛆ Speed +20", function() state.speed = math.min(state.speed + 20, 200) end)
addSetting("⛆ Speed -20", function() state.speed = math.max(state.speed - 20, 16) end)
addSetting("☁ Jump +50", function() state.jump = math.min(state.jump + 50, 300) end)
addSetting("☁ Jump -50", function() state.jump = math.max(state.jump - 50, 50) end)
addSetting("✨ Auto Skill: ВКЛ", function(b)
    state.autoSkill = not state.autoSkill
    b.Text = "✨ Auto Skill: " .. (state.autoSkill and "ВКЛ" or "ВЫКЛ")
end)

-- ===== ESP =====
local espFolder = Instance.new("Folder")
espFolder.Name = "BF_AutoFarm_ESP"
espFolder.Parent = ScreenGui
espFolder.Enabled = false

local function createESP(player)
    if player == LP then return end
    local box = Instance.new("BillboardGui")
    box.Name = "ESP_"..player.Name
    box.Size = UDim2.new(0, 110, 0, 32)
    box.AlwaysOnTop = true
    box.Parent = espFolder
    local label = Instance.new("TextLabel")
    label.Size = UDim2.new(1, 0, 1, 0)
    label.BackgroundTransparency = 1
    label.Text = player.Name
    label.TextColor3 = C.rain
    label.TextStrokeColor3 = Color3.fromRGB(40,44,54)
    label.TextStrokeTransparency = 0.3
    label.Font = Enum.Font.GothamMedium
    label.TextSize = 12
    label.Parent = box
    local function update()
        local char = player.Character
        local hrp = char and char:FindFirstChild("HumanoidRootPart")
        box.Adornee = hrp or nil
    end
    update()
    player.CharacterAdded:Connect(update)
end

Players.PlayerAdded:Connect(createESP)
for _, p in ipairs(Players:GetPlayers()) do createESP(p) end

-- ===== ЦИКЛЫ =====
local lastFarm = 0
local lastBoss = 0
local lastMastery = 0
local lastRes = 0
local attackCounter = 0

RunService.Heartbeat:Connect(function()
    local now = tick()
    local char = LP.Character
    if char and char:FindFirstChild("Humanoid") then
        char.Humanoid.WalkSpeed = state.speed
        char.Humanoid.JumpPower = state.jump
    end

    if state.autoFarm and now - lastFarm > 0.12 then
        lastFarm = now
        local enemy, dist = getNearestEnemy(1500)
        if enemy then
            local hrp = enemy:FindFirstChild("HumanoidRootPart")
            local root = char and char:FindFirstChild("HumanoidRootPart")
            if hrp and root then
                root.CFrame = CFrame.new(hrp.Position + Vector3.new(0,4,4), hrp.Position)
                attackOnce(false)
                attackCounter = attackCounter + 1
                setStatus(string.format("Фарм: %s | %.0f | атак %d", enemy.Name, dist or 0, attackCounter))
            end
        else
            setStatus("Фарм: враги не найдены")
        end
    end

    if state.autoBoss and now - lastBoss > 0.25 then
        lastBoss = now
        local boss, dist = getNearestBoss(3000)
        if boss then
            local hrp = boss:FindFirstChild("HumanoidRootPart")
            local root = char and char:FindFirstChild("HumanoidRootPart")
            if hrp and root then
                root.CFrame = CFrame.new(hrp.Position + Vector3.new(0,4,4), hrp.Position)
                attackOnce(false)
                setStatus(string.format("Босс: %s | %.0f", boss.Name, dist or 0))
            end
        else
            setStatus("Босс не найден в этом море")
        end
    end

    if state.autoMastery and now - lastMastery > 0.15 then
        lastMastery = now
        local enemy, dist = getNearestEnemy(1500)
        if enemy then
            local hrp = enemy:FindFirstChild("HumanoidRootPart")
            local root = char and char:FindFirstChild("HumanoidRootPart")
            if hrp and root then
                root.CFrame = CFrame.new(hrp.Position + Vector3.new(0,4,4), hrp.Position)
                attackOnce(true)
                setStatus(string.format("Мастерство (%s): %s", state.masteryType, enemy.Name))
            end
        else
            setStatus("Мастерство: враги не найдены")
        end
    end

    if now - lastRes > 0.4 then
        lastRes = now
        local res, dist
        if state.autoChest then res, dist = findResource({"Chest"}, 800) end
        if not res and state.autoBerry then res, dist = findResource({"Berry"}, 800) end
        if not res and state.autoBone then res, dist = findResource({"Bone"}, 800) end
        if not res and state.autoMaterial then res, dist = findResource({"Material","Leather","Iron","Wood","Obsidian","Magma Ore","Fish Tail","Angel Wings","Dragon Scale","Gun Powder","String","Pirate Belt","Demonic Wisp","Conjured Cocoa","Mini Tushita","Rainbow Reindeer"}, 800) end
        if res then
            local p = res.PrimaryPart or res:FindFirstChild("HumanoidRootPart") or res:FindFirstChildWhichIsA("BasePart")
            if p then
                teleportTo(p.Position)
                pcall(function()
                    VIM:SendKeyEvent(true, "E", false, game)
                    task.wait(0.03)
                    VIM:SendKeyEvent(false, "E", false, game)
                end)
                setStatus("Ресурс: "..res.Name)
            end
        end
    end
end)

-- ===== СТАРТ =====
selectTab(1)
fillTP(1)
setStatus("Готово. Выбери режим.")
