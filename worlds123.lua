-- Blox Fruits | Worlds 1-2-3 (Overcast Edition)
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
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

-- ===== ДАННЫЕ МОРЕЙ =====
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

-- ===== UI =====
local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "BF_Worlds123"
ScreenGui.ResetOnSpawn = false
ScreenGui.IgnoreGuiInset = true
ScreenGui.Parent = LP:WaitForChild("PlayerGui")

local Main = Instance.new("Frame")
Main.Size = UDim2.new(0, 330, 0, 500)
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
Title.Size = UDim2.new(1, 0, 0, 40)
Title.BackgroundColor3 = C.panel
Title.BackgroundTransparency = 0.25
Title.BorderSizePixel = 0
Title.Text = "☁  BLOX FRUITS  •  WORLDS 1-2-3"
Title.TextColor3 = C.text
Title.Font = Enum.Font.GothamMedium
Title.TextSize = 14
Title.Parent = Main

-- Вкладки
local TabsFrame = Instance.new("Frame")
TabsFrame.Size = UDim2.new(1, -16, 0, 32)
TabsFrame.Position = UDim2.new(0, 8, 0, 46)
TabsFrame.BackgroundTransparency = 1
TabsFrame.Parent = Main

local tabNames = {"Острова", "Боссы", "Фарм"}
local tabButtons = {}
local tabFrames = {}

for i, name in ipairs(tabNames) do
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(0, 100, 1, 0)
    btn.Position = UDim2.new(0, (i-1)*104, 0, 0)
    btn.BackgroundColor3 = C.panelAlt
    btn.BackgroundTransparency = 0.15
    btn.BorderSizePixel = 0
    btn.Text = name
    btn.TextColor3 = C.text
    btn.Font = Enum.Font.Gotham
    btn.TextSize = 12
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
Content.Size = UDim2.new(1, -16, 1, -120)
Content.Position = UDim2.new(0, 8, 0, 84)
Content.BackgroundTransparency = 1
Content.Parent = Main

-- Фреймы вкладок
for i = 1, 3 do
    local f = Instance.new("Frame")
    f.Size = UDim2.new(1, 0, 1, 0)
    f.BackgroundTransparency = 1
    f.Visible = false
    f.Parent = Content
    tabFrames[i] = f
end

local function selectTab(idx)
    for i, f in ipairs(tabFrames) do
        f.Visible = (i == idx)
    end
    for i, b in ipairs(tabButtons) do
        b.BackgroundColor3 = (i == idx) and C.mist or C.panelAlt
        b.BackgroundTransparency = (i == idx) and 0.05 or 0.15
    end
end

for i, btn in ipairs(tabButtons) do
    btn.MouseButton1Click:Connect(function() selectTab(i) end)
end

-- Статус
local Status = Instance.new("TextLabel")
Status.Size = UDim2.new(1, -20, 0, 24)
Status.Position = UDim2.new(0, 10, 1, -30)
Status.BackgroundTransparency = 1
Status.Text = ""
Status.TextColor3 = C.rain
Status.Font = Enum.Font.Gotham
Status.TextSize = 12
Status.TextXAlignment = Enum.TextXAlignment.Left
Status.Parent = Main

local function setStatus(t)
    Status.Text = t
end

-- ===== УТИЛИТЫ ПОИСКА =====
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
            local lower = cand:lower()
            local v, part = findInContainer(container, lower)
            if v then return v, part end
        end
    end
    -- fallback: глубокий поиск
    for _, cand in ipairs(candidates) do
        local lower = cand:lower()
        for _, v in ipairs(Workspace:GetDescendants()) do
            if v:IsA("Model") and v.Name:lower():find(lower, 1, true) then
                local p = v.PrimaryPart or v:FindFirstChild("HumanoidRootPart") or v:FindFirstChildWhichIsA("BasePart")
                if p then return v, p end
            end
        end
    end
    return nil
end

local function findBossModel(displayName)
    local lower = displayName:lower()
    local enemies = Workspace:FindFirstChild("Enemies")
    if enemies then
        local v, part = findInContainer(enemies, lower)
        if v then return v, part end
    end
    for _, v in ipairs(Workspace:GetDescendants()) do
        if v:IsA("Model") and v.Name:lower():find(lower, 1, true) then
            local hrp = v:FindFirstChild("HumanoidRootPart")
            if hrp then return v, hrp end
        end
    end
    return nil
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

-- ===== ВКЛАДКА ОСТРОВА =====
local islandSea = 1
local islandList = Instance.new("ScrollingFrame")
islandList.Size = UDim2.new(1, 0, 1, -40)
islandList.Position = UDim2.new(0, 0, 0, 36)
islandList.BackgroundTransparency = 1
islandList.BorderSizePixel = 0
islandList.ScrollBarThickness = 4
islandList.CanvasSize = UDim2.new(0, 0, 0, 0)
islandList.Parent = tabFrames[1]

local islandLayout = Instance.new("UIListLayout")
islandLayout.Padding = UDim.new(0, 6)
islandLayout.SortOrder = Enum.SortOrder.LayoutOrder
islandLayout.Parent = islandList

local function makeListButton(parent, text, callback)
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(1, -12, 0, 32)
    btn.Position = UDim2.new(0, 6, 0, 0)
    btn.BackgroundColor3 = C.panelAlt
    btn.BackgroundTransparency = 0.15
    btn.BorderSizePixel = 0
    btn.Text = text
    btn.TextColor3 = C.text
    btn.Font = Enum.Font.Gotham
    btn.TextSize = 12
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

local function fillIslands(sea)
    for _, child in ipairs(islandList:GetChildren()) do
        if child:IsA("TextButton") then child:Destroy() end
    end
    local list = seas[sea].islands
    for _, name in ipairs(list) do
        makeListButton(islandList, name, function()
            local v, part = findIslandModel(name)
            if v and part then
                teleportTo(part.Position)
                setStatus("TP: " .. name)
            else
                setStatus("Не найден остров: " .. name)
            end
        end)
    end
    islandList.CanvasSize = UDim2.new(0, 0, 0, #list * 38)
end

local seaButtons = {}
for i = 1, 3 do
    local b = Instance.new("TextButton")
    b.Size = UDim2.new(0, 100, 0, 28)
    b.Position = UDim2.new(0, (i-1)*104, 0, 2)
    b.BackgroundColor3 = C.panelAlt
    b.BackgroundTransparency = 0.15
    b.BorderSizePixel = 0
    b.Text = i .. " Море"
    b.TextColor3 = C.text
    b.Font = Enum.Font.Gotham
    b.TextSize = 12
    b.AutoButtonColor = false
    b.Parent = tabFrames[1]
    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 6)
    corner.Parent = b
    seaButtons[i] = b
    b.MouseButton1Click:Connect(function()
        islandSea = i
        for j, btn in ipairs(seaButtons) do
            btn.BackgroundColor3 = (j == i) and C.mist or C.panelAlt
        end
        fillIslands(i)
    end)
end

-- ===== ВКЛАДКА БОССЫ =====
local bossSea = 1
local bossList = Instance.new("ScrollingFrame")
bossList.Size = UDim2.new(1, 0, 1, -40)
bossList.Position = UDim2.new(0, 0, 0, 36)
bossList.BackgroundTransparency = 1
bossList.BorderSizePixel = 0
bossList.ScrollBarThickness = 4
bossList.CanvasSize = UDim2.new(0, 0, 0, 0)
bossList.Parent = tabFrames[2]

local bossLayout = Instance.new("UIListLayout")
bossLayout.Padding = UDim.new(0, 6)
bossLayout.SortOrder = Enum.SortOrder.LayoutOrder
bossLayout.Parent = bossList

local function fillBosses(sea)
    for _, child in ipairs(bossList:GetChildren()) do
        if child:IsA("TextButton") then child:Destroy() end
    end
    local list = seas[sea].bosses
    for _, name in ipairs(list) do
        makeListButton(bossList, name, function()
            local v, hrp = findBossModel(name)
            if v and hrp then
                teleportTo(hrp.Position)
                setStatus("TP к боссу: " .. name)
            else
                setStatus("Босс не найден: " .. name)
            end
        end)
    end
    bossList.CanvasSize = UDim2.new(0, 0, 0, #list * 38)
end

local bossSeaButtons = {}
for i = 1, 3 do
    local b = Instance.new("TextButton")
    b.Size = UDim2.new(0, 100, 0, 28)
    b.Position = UDim2.new(0, (i-1)*104, 0, 2)
    b.BackgroundColor3 = C.panelAlt
    b.BackgroundTransparency = 0.15
    b.BorderSizePixel = 0
    b.Text = i .. " Море"
    b.TextColor3 = C.text
    b.Font = Enum.Font.Gotham
    b.TextSize = 12
    b.AutoButtonColor = false
    b.Parent = tabFrames[2]
    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 6)
    corner.Parent = b
    bossSeaButtons[i] = b
    b.MouseButton1Click:Connect(function()
        bossSea = i
        for j, btn in ipairs(bossSeaButtons) do
            btn.BackgroundColor3 = (j == i) and C.mist or C.panelAlt
        end
        fillBosses(i)
    end)
end

-- ===== ВКЛАДКА ФАРМ =====
local state = { autoFarm = false, esp = false, speed = 16, jump = 50 }
local farmFrame = tabFrames[3]

local farmBtn = makeListButton(farmFrame, "🌫  Автофарм: ВЫКЛ", function(btn)
    state.autoFarm = not state.autoFarm
    btn.Text = "🌫  Автофарм: " .. (state.autoFarm and "ВКЛ" or "ВЫКЛ")
end)
farmBtn.Position = UDim2.new(0, 6, 0, 6)

local espBtn = makeListButton(farmFrame, "👁  ESP: ВЫКЛ", function(btn)
    state.esp = not state.esp
    espFolder.Enabled = state.esp
    btn.Text = "👁  ESP: " .. (state.esp and "ВКЛ" or "ВЫКЛ")
end)
espBtn.Position = UDim2.new(0, 6, 0, 44)

local tpEnemyBtn = makeListButton(farmFrame, "➤  ТП к ближайшему врагу", function()
    local e = getNearestEnemy()
    if e and e:FindFirstChild("HumanoidRootPart") then
        teleportTo(e.HumanoidRootPart.Position)
        setStatus("ТП к врагу")
    else
        setStatus("Враги не найдены")
    end
end)
tpEnemyBtn.Position = UDim2.new(0, 6, 0, 82)

local spdPlus = makeListButton(farmFrame, "⛆  Speed +20", function()
    state.speed = math.min(state.speed + 20, 200)
end)
spdPlus.Position = UDim2.new(0, 6, 0, 120)

local spdMinus = makeListButton(farmFrame, "⛆  Speed -20", function()
    state.speed = math.max(state.speed - 20, 16)
end)
spdMinus.Position = UDim2.new(0, 6, 0, 158)

local jmpPlus = makeListButton(farmFrame, "☁  Jump +50", function()
    state.jump = math.min(state.jump + 50, 300)
end)
jmpPlus.Position = UDim2.new(0, 6, 0, 196)

local jmpMinus = makeListButton(farmFrame, "☁  Jump -50", function()
    state.jump = math.max(state.jump - 50, 50)
end)
jmpMinus.Position = UDim2.new(0, 6, 0, 234)

-- ===== ESP =====
local espFolder = Instance.new("Folder")
espFolder.Name = "BF_ESP"
espFolder.Parent = ScreenGui
espFolder.Enabled = false

local function createESP(player)
    if player == LP then return end
    local box = Instance.new("BillboardGui")
    box.Name = "ESP_" .. player.Name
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

-- ===== ФУНКЦИИ ФАРМА =====
function getNearestEnemy()
    local char = LP.Character
    if not char then return nil end
    local root = char:FindFirstChild("HumanoidRootPart")
    if not root then return nil end
    local enemies = Workspace:FindFirstChild("Enemies")
    if not enemies then return nil end
    local best, bestDist = nil, 250
    for _, e in ipairs(enemies:GetChildren()) do
        if e:IsA("Model") and e:FindFirstChild("HumanoidRootPart") and e:FindFirstChild("Humanoid") then
            if e.Humanoid.Health > 0 and e ~= char then
                local d = (e.HumanoidRootPart.Position - root.Position).Magnitude
                if d < bestDist then best, bestDist = e, d end
            end
        end
    end
    return best
end

local lastFarm = 0
RunService.Heartbeat:Connect(function()
    local now = tick()
    if state.autoFarm and now - lastFarm > 0.15 then
        lastFarm = now
        local enemy = getNearestEnemy()
        if enemy then
            local hrp = enemy:FindFirstChild("HumanoidRootPart")
            if hrp then
                teleportTo(hrp.Position)
                local char = LP.Character
                if char then
                    for _, tool in ipairs(char:GetChildren()) do
                        if tool:IsA("Tool") then tool:Activate() end
                    end
                end
            end
        end
    end
end)
-- ===== УЛУЧШЕННЫЙ АВТОФАРМ =====
local VIM = game:GetService("VirtualInputManager")

local function getEnemiesContainer()
    local e = Workspace:FindFirstChild("Enemies")
    if e then return e end
    local wo = Workspace:FindFirstChild("_WorldOrigin")
    if wo and wo:FindFirstChild("Enemies") then return wo.Enemies end
    return Workspace
end

function getNearestEnemy(maxDist)
    local char = LP.Character
    if not char then return nil end
    local root = char:FindFirstChild("HumanoidRootPart")
    if not root then return nil end

    local container = getEnemiesContainer()
    local best, bestDist = nil, maxDist or 1500

    local function checkModel(e)
        if not e or e == char then return end
        local hum = e:FindFirstChildOfClass("Humanoid")
        local hrp = e:FindFirstChild("HumanoidRootPart")
        if hum and hrp and hum.Health > 0 then
            local d = (hrp.Position - root.Position).Magnitude
            if d < bestDist then
                best, bestDist = e, d
            end
        end
    end

    for _, e in ipairs(container:GetChildren()) do
        if e:IsA("Model") then checkModel(e) end
    end

    if not best then
        for _, e in ipairs(Workspace:GetDescendants()) do
            if e:IsA("Model") and e:FindFirstChild("HumanoidRootPart") and e:FindFirstChildOfClass("Humanoid") then
                checkModel(e)
                if best and bestDist < 80 then break end
            end
        end
    end

    return best, bestDist
end

local function equipBestTool()
    local char = LP.Character
    if not char then return nil end
    local hum = char:FindFirstChildOfClass("Humanoid")
    if not hum then return nil end
    local current = char:FindFirstChildOfClass("Tool")
    if current then return current end
    local bp = LP:FindFirstChild("Backpack")
    if bp then
        for _, t in ipairs(bp:GetChildren()) do
            if t:IsA("Tool") then
                hum:EquipTool(t)
                return t
            end
        end
    end
    return nil
end

local function attackOnce()
    local tool = equipBestTool()
    if tool then
        pcall(function() tool:Activate() end)
    end
    pcall(function()
        VIM:SendMouseButtonEvent(0, 0, 0, true, game, 1)
        VIM:SendMouseButtonEvent(0, 0, 0, false, game, 1)
    end)
    for _, key in ipairs({"Z","X","C","V","F"}) do
        pcall(function()
            VIM:SendKeyEvent(true, key, false, game)
            task.wait(0.03)
            VIM:SendKeyEvent(false, key, false, game)
        end)
    end
end

local lastFarm = 0
local attackCounter = 0

RunService.Heartbeat:Connect(function()
    local now = tick()
    if state.autoFarm and now - lastFarm > 0.12 then
        lastFarm = now
        local enemy, dist = getNearestEnemy(1500)
        if enemy then
            local hrp = enemy:FindFirstChild("HumanoidRootPart")
            local root = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
            if hrp and root then
                root.CFrame = CFrame.new(hrp.Position + Vector3.new(0, 4, 4), hrp.Position)
                attackOnce()
                attackCounter = attackCounter + 1
                setStatus(string.format("Фарм: %s | дист %.0f | атак: %d", enemy.Name, dist or 0, attackCounter))
            end
        else
            setStatus("Фарм: враги не найдены (подойди к острову/мобам)")
        end
    end
end)
RunService.Heartbeat:Connect(function()
    local char = LP.Character
    if char and char:FindFirstChild("Humanoid") then
        char.Humanoid.WalkSpeed = state.speed
        char.Humanoid.JumpPower = state.jump
    end
end)

-- ===== СТАРТ =====
selectTab(1)
fillIslands(1)
fillBosses(1)
setStatus("Готово. Выбери остров или босса.")
