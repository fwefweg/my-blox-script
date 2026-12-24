-- Blox Fruits | No-Lag Style UI (self-contained)
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local VirtualInputManager = game:GetService("VirtualInputManager")
local TweenService = game:GetService("TweenService")

local LP = Players.LocalPlayer
local PlayerGui = LP:WaitForChild("PlayerGui")

-- ===== ПАЛИТРА =====
local C = {
    bg        = Color3.fromRGB(16, 18, 24),
    sidebar   = Color3.fromRGB(22, 25, 33),
    header    = Color3.fromRGB(20, 23, 30),
    card      = Color3.fromRGB(28, 32, 42),
    cardHover = Color3.fromRGB(34, 39, 52),
    stroke    = Color3.fromRGB(45, 51, 68),
    text      = Color3.fromRGB(240, 243, 250),
    textDim   = Color3.fromRGB(150, 158, 175),
    accent    = Color3.fromRGB(72, 200, 140),
    accentDim = Color3.fromRGB(40, 110, 80),
    sliderBg  = Color3.fromRGB(45, 51, 68),
    danger    = Color3.fromRGB(200, 70, 80),
}

-- ===== СОСТОЯНИЕ =====
local State = {
    AutoFarm = false,
    AutoQuest = false,
    BossFarm = false,
    ESP = false,
    AutoFish = false,
    Noclip = false,
    Speed = 16,
    Jump = 50,
    Sea = 1,
}

local running = true
local espItems = {}
local originalCollision = setmetatable({}, { __mode = "k" })
local activeQuestMob = nil

-- ===== УТИЛИТЫ =====
local function getChar() return LP.Character end
local function getRoot() local c = getChar(); return c and c:FindFirstChild("HumanoidRootPart") end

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

local BossKeywords = {
    "gorilla king","bobby","yeti","vice admiral","greybeard","thunder god","wysper",
    "chief warden","swan","magma admiral","fishman lord","cyborg","diamond","jeremy",
    "fajita","don swan","smoke admiral","awakened ice admiral","tide keeper","stone",
    "island empress","kilo admiral","captain elephant","beautiful pirate","soul reaper","cake prince"
}

local function isBossModel(model)
    if model:GetAttribute("IsBoss") == true then return true end
    local lower = string.lower(model.Name)
    for _, kw in ipairs(BossKeywords) do
        if string.find(lower, kw, 1, true) then return true end
    end
    return false
end

local function getNearestEnemy(bossOnly, wantedName)
    local root = getRoot()
    if not root then return nil end
    local folders = getEnemiesFolders()
    local best, bestDist = nil, math.huge
    local wantedLower = wantedName and string.lower(wantedName) or nil
    for _, folder in ipairs(folders) do
        for _, model in ipairs(folder:GetChildren()) do
            if model:IsA("Model") then
                local hum = model:FindFirstChildOfClass("Humanoid")
                local er = model:FindFirstChild("HumanoidRootPart")
                if hum and er and hum.Health > 0 then
                    local lower = string.lower(model.Name)
                    local boss = isBossModel(model)
                    local nameOk = true
                    if wantedLower then
                        nameOk = string.find(lower, wantedLower, 1, true) ~= nil
                    end
                    if nameOk and (not bossOnly or boss) then
                        local d = (root.Position - er.Position).Magnitude
                        if d < bestDist then best, bestDist = model, d end
                    end
                end
            end
        end
    end
    return best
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
        local t = bp:FindFirstChildOfClass("Tool")
        if t then pcall(function() hum:EquipTool(t) end); return t end
    end
    return nil
end

local function attackOnce()
    local tool = equipTool()
    if tool then pcall(function() tool:Activate() end) end
    pcall(function()
        VirtualInputManager:SendMouseButtonEvent(0, 0, 0, true, game, 1)
        VirtualInputManager:SendMouseButtonEvent(0, 0, 0, false, game, 1)
    end)
    for _, key in ipairs({"Z","X","C","V","F"}) do
        pcall(function()
            VirtualInputManager:SendKeyEvent(true, key, false, game)
            task.wait(0.02)
            VirtualInputManager:SendKeyEvent(false, key, false, game)
        end)
    end
end

local function teleportTo(pos)
    local r = getRoot()
    if r then r.CFrame = CFrame.new(pos + Vector3.new(0, 5, 0)); return true end
    return false
end

-- ===== ДАННЫЕ ОСТРОВОВ =====
local Seas = {
    [1] = {"Starter Island","Jungle Island","Pirate Village","Desert","Frozen Village","Marine Fortress","Skylands","Prison","Colosseum","Magma Village","Underwater City","Upper Skylands","Fountain City"},
    [2] = {"Kingdom of Rose","Green Zone","Graveyard","Snow Mountain","Hot and Cold","Cursed Ship","Ice Castle","Forgotten Island"},
    [3] = {"Port Town","Hydra Island","Great Tree","Floating Turtle","Haunted Castle","Sea of Treats","Tiki Outpost"},
}

local function findIsland(name)
    local first = name:match("^(%S+)")
    local cands = {name}
    if first and first ~= name then table.insert(cands, first) end
    for _, cand in ipairs(cands) do
        local lower = cand:lower()
        for _, v in ipairs(workspace:GetDescendants()) do
            if v:IsA("Model") and v.Name:lower():find(lower, 1, true) then
                local p = v.PrimaryPart or v:FindFirstChild("HumanoidRootPart") or v:FindFirstChildWhichIsA("BasePart")
                if p then return v, p end
            end
        end
    end
    return nil
end

-- ===== UI =====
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
main.Size = UDim2.fromOffset(620, 430)
main.Position = UDim2.new(0.5, -310, 0.5, -215)
main.BackgroundColor3 = C.bg
main.BorderSizePixel = 0
main.Parent = gui
local mainCorner = Instance.new("UICorner")
mainCorner.CornerRadius = UDim.new(0, 12)
mainCorner.Parent = main
local mainStroke = Instance.new("UIStroke")
mainStroke.Color = C.stroke
mainStroke.Thickness = 1
mainStroke.Transparency = 0.3
mainStroke.Parent = main

-- Заголовок
local header = Instance.new("Frame")
header.Size = UDim2.new(1, 0, 0, 42)
header.BackgroundColor3 = C.header
header.BorderSizePixel = 0
header.Parent = main
local headerCorner = Instance.new("UICorner")
headerCorner.CornerRadius = UDim.new(0, 12)
headerCorner.Parent = header

local title = Instance.new("TextLabel")
title.BackgroundTransparency = 1
title.Position = UDim2.fromOffset(16, 0)
title.Size = UDim2.new(0.6, 0, 1, 0)
title.Font = Enum.Font.GothamBold
title.Text = "Blox Fruits  /  Main"
title.TextColor3 = C.text
title.TextSize = 15
title.TextXAlignment = Enum.TextXAlignment.Left
title.Parent = header

local btnClose = Instance.new("TextButton")
btnClose.Size = UDim2.fromOffset(28, 28)
btnClose.Position = UDim2.new(1, -36, 0, 7)
btnClose.BackgroundColor3 = C.danger
btnClose.BackgroundTransparency = 0.1
btnClose.BorderSizePixel = 0
btnClose.Text = "✕"
btnClose.TextColor3 = C.text
btnClose.Font = Enum.Font.GothamBold
btnClose.TextSize = 12
btnClose.Parent = header
local cCorner = Instance.new("UICorner"); cCorner.CornerRadius = UDim.new(0, 6); cCorner.Parent = btnClose

local btnMin = Instance.new("TextButton")
btnMin.Size = UDim2.fromOffset(28, 28)
btnMin.Position = UDim2.new(1, -70, 0, 7)
btnMin.BackgroundColor3 = C.card
btnMin.BorderSizePixel = 0
btnMin.Text = "–"
btnMin.TextColor3 = C.text
btnMin.Font = Enum.Font.GothamBold
btnMin.TextSize = 14
btnMin.Parent = header
local mCorner = Instance.new("UICorner"); mCorner.CornerRadius = UDim.new(0, 6); mCorner.Parent = btnMin

-- Сайдбар
local sidebar = Instance.new("Frame")
sidebar.Size = UDim2.new(0, 56, 1, -42)
sidebar.Position = UDim2.new(0, 0, 0, 42)
sidebar.BackgroundColor3 = C.sidebar
sidebar.BorderSizePixel = 0
sidebar.Parent = main

local tabNames = {"🏠","⚔","🗺","⚙"}
local tabFrames = {}
local tabButtons = {}

for i, icon in ipairs(tabNames) do
    local b = Instance.new("TextButton")
    b.Size = UDim2.fromOffset(40, 40)
    b.Position = UDim2.new(0, 8, 0, 10 + (i-1)*48)
    b.BackgroundColor3 = (i == 1) and C.card or C.sidebar
    b.BorderSizePixel = 0
    b.Text = icon
    b.TextColor3 = C.text
    b.Font = Enum.Font.GothamBold
    b.TextSize = 18
    b.AutoButtonColor = false
    b.Parent = sidebar
    local cc = Instance.new("UICorner"); cc.CornerRadius = UDim.new(0, 10); cc.Parent = b
    tabButtons[i] = b
end

local content = Instance.new("Frame")
content.Size = UDim2.new(1, -56, 1, -42)
content.Position = UDim2.new(0, 56, 0, 42)
content.BackgroundTransparency = 1
content.Parent = main

for i = 1, 4 do
    local f = Instance.new("Frame")
    f.Size = UDim2.new(1, 0, 1, 0)
    f.BackgroundTransparency = 1
    f.Visible = (i == 1)
    f.Parent = content
    tabFrames[i] = f
end

-- ===== КОНТРОЛЫ =====
local function createCard(parent, titleText, x, y, w, h)
    local card = Instance.new("Frame")
    card.Size = UDim2.fromOffset(w or 260, h or 190)
    card.Position = UDim2.fromOffset(x or 12, y or 12)
    card.BackgroundColor3 = C.card
    card.BorderSizePixel = 0
    card.Parent = parent
    local corner = Instance.new("UICorner"); corner.CornerRadius = UDim.new(0, 10); corner.Parent = card
    local stroke = Instance.new("UIStroke"); stroke.Color = C.stroke; stroke.Thickness = 1; stroke.Transparency = 0.5; stroke.Parent = card

    local head = Instance.new("TextLabel")
    head.BackgroundTransparency = 1
    head.Position = UDim2.fromOffset(14, 8)
    head.Size = UDim2.new(1, -40, 0, 22)
    head.Font = Enum.Font.GothamBold
    head.Text = titleText
    head.TextColor3 = C.text
    head.TextSize = 13
    head.TextXAlignment = Enum.TextXAlignment.Left
    head.Parent = card

    local arrow = Instance.new("TextLabel")
    arrow.BackgroundTransparency = 1
    arrow.Position = UDim2.new(1, -30, 0, 8)
    arrow.Size = UDim2.fromOffset(20, 22)
    arrow.Font = Enum.Font.GothamBold
    arrow.Text = "⌄"
    arrow.TextColor3 = C.textDim
    arrow.TextSize = 14
    arrow.Parent = card

    return card
end

local function createToggle(parent, text, y, key, onChange)
    local row = Instance.new("TextButton")
    row.Size = UDim2.new(1, -28, 0, 28)
    row.Position = UDim2.fromOffset(14, y)
    row.BackgroundTransparency = 1
    row.Text = ""
    row.AutoButtonColor = false
    row.Parent = parent

    local box = Instance.new("Frame")
    box.Size = UDim2.fromOffset(18, 18)
    box.Position = UDim2.fromOffset(0, 5)
    box.BackgroundColor3 = C.sliderBg
    box.BorderSizePixel = 0
    box.Parent = row
    local bc = Instance.new("UICorner"); bc.CornerRadius = UDim.new(0, 4); bc.Parent = box

    local check = Instance.new("TextLabel")
    check.BackgroundTransparency = 1
    check.Size = UDim2.new(1, 0, 1, 0)
    check.Font = Enum.Font.GothamBold
    check.Text = "✓"
    check.TextColor3 = C.accent
    check.TextSize = 13
    check.TextTransparency = State[key] and 0 or 1
    check.Parent = box

    local label = Instance.new("TextLabel")
    label.BackgroundTransparency = 1
    label.Position = UDim2.fromOffset(28, 0)
    label.Size = UDim2.new(1, -28, 1, 0)
    label.Font = Enum.Font.Gotham
    label.Text = text
    label.TextColor3 = C.textDim
    label.TextSize = 12
    label.TextXAlignment = Enum.TextXAlignment.Left
    label.Parent = row

    row.MouseEnter:Connect(function()
        TweenService:Create(label, TweenInfo.new(0.12), {TextColor3 = C.text}):Play()
    end)
    row.MouseLeave:Connect(function()
        TweenService:Create(label, TweenInfo.new(0.12), {TextColor3 = C.textDim}):Play()
    end)
    row.MouseButton1Click:Connect(function()
        State[key] = not State[key]
        check.TextTransparency = State[key] and 0 or 1
        box.BackgroundColor3 = State[key] and C.accentDim or C.sliderBg
        if onChange then onChange(State[key]) end
    end)
    return row
end

local function createSlider(parent, text, y, key, minV, maxV, step, onChange)
    local holder = Instance.new("Frame")
    holder.Size = UDim2.new(1, -28, 0, 42)
    holder.Position = UDim2.fromOffset(14, y)
    holder.BackgroundTransparency = 1
    holder.Parent = parent

    local label = Instance.new("TextLabel")
    label.BackgroundTransparency = 1
    label.Size = UDim2.new(0.7, 0, 0, 18)
    label.Font = Enum.Font.Gotham
    label.Text = text
    label.TextColor3 = C.textDim
    label.TextSize = 12
    label.TextXAlignment = Enum.TextXAlignment.Left
    label.Parent = holder

    local valLabel = Instance.new("TextLabel")
    valLabel.BackgroundTransparency = 1
    valLabel.Position = UDim2.new(1, -50, 0, 0)
    valLabel.Size = UDim2.fromOffset(50, 18)
    valLabel.Font = Enum.Font.GothamBold
    valLabel.Text = tostring(State[key])
    valLabel.TextColor3 = C.text
    valLabel.TextSize = 12
    valLabel.TextXAlignment = Enum.TextXAlignment.Right
    valLabel.Parent = holder

    local track = Instance.new("Frame")
    track.Size = UDim2.new(1, 0, 0, 6)
    track.Position = UDim2.fromOffset(0, 24)
    track.BackgroundColor3 = C.sliderBg
    track.BorderSizePixel = 0
    track.Parent = holder
    local tc = Instance.new("UICorner"); tc.CornerRadius = UDim.new(1, 0); tc.Parent = track

    local fill = Instance.new("Frame")
    fill.Size = UDim2.new(0, 0, 1, 0)
    fill.BackgroundColor3 = C.accent
    fill.BorderSizePixel = 0
    fill.Parent = track
    local fc = Instance.new("UICorner"); fc.CornerRadius = UDim.new(1, 0); fc.Parent = fill

    local knob = Instance.new("Frame")
    knob.Size = UDim2.fromOffset(14, 14)
    knob.Position = UDim2.new(0, 0, 0.5, -7)
    knob.BackgroundColor3 = C.text
    knob.BorderSizePixel = 0
    knob.Parent = track
    local kc = Instance.new("UICorner"); kc.CornerRadius = UDim.new(1, 0); kc.Parent = knob

    local function update(v)
        State[key] = v
        local alpha = (v - minV) / (maxV - minV)
        fill.Size = UDim2.new(alpha, 0, 1, 0)
        knob.Position = UDim2.new(alpha, 0, 0.5, -7)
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
local card1 = createCard(farmTab, "Movement", 12, 12, 280, 190)
createToggle(card1, "Auto Farm", 38, "AutoFarm")
createToggle(card1, "Auto Quest", 70, "AutoQuest")
createToggle(card1, "Boss Farm", 102, "BossFarm")
createToggle(card1, "Noclip", 134, "Noclip")

local card2 = createCard(farmTab, "Combat", 304, 12, 280, 190)
createToggle(card2, "Enemy ESP", 38, "ESP")
createToggle(card2, "Auto Fish", 70, "AutoFish")
createSlider(card2, "Speed", 104, "Speed", 16, 200, 2)
createSlider(card2, "Jump", 146, "Jump", 50, 300, 5)

-- ===== ВКЛАДКА 2: ТЕЛЕПОРТЫ =====
local tpTab = tabFrames[2]
local tpScroll = Instance.new("ScrollingFrame")
tpScroll.Size = UDim2.new(1, -24, 1, -80)
tpScroll.Position = UDim2.fromOffset(12, 52)
tpScroll.BackgroundTransparency = 1
tpScroll.BorderSizePixel = 0
tpScroll.ScrollBarThickness = 4
tpScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
tpScroll.Parent = tpTab
local tpLayout = Instance.new("UIListLayout")
tpLayout.Padding = UDim.new(0, 6)
tpLayout.SortOrder = Enum.SortOrder.LayoutOrder
tpLayout.Parent = tpScroll

local seaButtons = {}
for i = 1, 3 do
    local b = Instance.new("TextButton")
    b.Size = UDim2.fromOffset(120, 28)
    b.Position = UDim2.fromOffset(12 + (i-1)*128, 12)
    b.BackgroundColor3 = (i == 1) and C.accentDim or C.card
    b.BorderSizePixel = 0
    b.Text = i .. " Море"
    b.TextColor3 = C.text
    b.Font = Enum.Font.GothamBold
    b.TextSize = 12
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
        b.BackgroundColor3 = C.card
        b.BorderSizePixel = 0
        b.Text = "➤  " .. name
        b.TextColor3 = C.text
        b.Font = Enum.Font.Gotham
        b.TextSize = 12
        b.TextXAlignment = Enum.TextXAlignment.Left
        b.Parent = tpScroll
        local cc = Instance.new("UICorner"); cc.CornerRadius = UDim.new(0, 8); cc.Parent = b
        b.MouseButton1Click:Connect(function()
            local v, p = findIsland(name)
            if p then teleportTo(p.Position) end
        end)
    end
    tpScroll.CanvasSize = UDim2.new(0, 0, 0, #Seas[sea] * 36)
end

for i, b in ipairs(seaButtons) do
    b.MouseButton1Click:Connect(function()
        for j, bb in ipairs(seaButtons) do
            bb.BackgroundColor3 = (j == i) and C.accentDim or C.card
        end
        fillTP(i)
    end)
end

-- ===== ВКЛАДКА 3/4 (пустые заготовки) =====
local infoTab = tabFrames[3]
local infoLabel = Instance.new("TextLabel")
infoLabel.Size = UDim2.new(1, -24, 1, -24)
infoLabel.Position = UDim2.fromOffset(12, 12)
infoLabel.BackgroundTransparency = 1
infoLabel.Font = Enum.Font.Gotham
infoLabel.Text = "Здесь можно разместить боссов, рейды, рыбалку и т.д."
infoLabel.TextColor3 = C.textDim
infoLabel.TextSize = 13
infoLabel.TextWrapped = true
infoLabel.TextXAlignment = Enum.TextXAlignment.Left
infoLabel.TextYAlignment = Enum.TextYAlignment.Top
infoLabel.Parent = infoTab

local setTab = tabFrames[4]
createToggle(setTab, "Auto Skill (Z/X/C/V/F)", 20, "AutoSkill")

-- ===== ПЕРЕКЛЮЧЕНИЕ ВКЛАДОК =====
for i, b in ipairs(tabButtons) do
    b.MouseButton1Click:Connect(function()
        for j, f in ipairs(tabFrames) do f.Visible = (j == i) end
        for j, bb in ipairs(tabButtons) do
            bb.BackgroundColor3 = (j == i) and C.card or C.sidebar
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
    bb.Name = "NoLagESP"
    bb.Adornee = root
    bb.Size = UDim2.fromOffset(170, 26)
    bb.StudsOffset = Vector3.new(0, 3.5, 0)
    bb.AlwaysOnTop = true
    bb.Parent = root
    local label = Instance.new("TextLabel")
    label.BackgroundColor3 = Color3.fromRGB(18,20,25)
    label.BackgroundTransparency = 0.2
    label.Size = UDim2.fromScale(1, 1)
    label.Font = Enum.Font.GothamBold
    label.TextColor3 = C.accent
    label.TextSize = 11
    label.Text = model.Name
    label.Parent = bb
    local cc = Instance.new("UICorner"); cc.CornerRadius = UDim.new(0, 5); cc.Parent = label
    espItems[model] = bb
end

local function clearESP()
    for m, bb in pairs(espItems) do
        if bb then bb:Destroy() end
        espItems[m] = nil
    end
end

-- ===== ЦИКЛЫ =====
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

task.spawn(function()
    while running do
        if State.AutoFarm or State.BossFarm or State.AutoQuest then
            local root = getRoot()
            if root then
                local bossOnly = State.BossFarm and not State.AutoFarm
                local target = getNearestEnemy(bossOnly, State.AutoQuest and activeQuestMob or nil)
                if target then
                    local tr = target:FindFirstChild("HumanoidRootPart")
                    if tr then
                        root.CFrame = tr.CFrame * CFrame.new(0, 7, 2)
                        attackOnce()
                    end
                end
            end
        end
        task.wait(0.2)
    end
end)

task.spawn(function()
    while running do
        if State.ESP then
            for _, folder in ipairs(getEnemiesFolders()) do
                for _, model in ipairs(folder:GetChildren()) do
                    if model:IsA("Model") then addESP(model) end
                end
            end
            for m, bb in pairs(espItems) do
                local hum = m and m:FindFirstChildOfClass("Humanoid")
                if not m or not m.Parent or not hum or not bb.Parent then
                    if bb then bb:Destroy() end
                    espItems[m] = nil
                end
            end
        elseif next(espItems) then
            clearESP()
        end
        task.wait(0.3)
    end
    clearESP()
end)

-- Noclip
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

-- Auto Fish (E + A/D)
task.spawn(function()
    while running do
        if State.AutoFish then
            pcall(function()
                VirtualInputManager:SendKeyEvent(true, "E", false, game)
                task.wait(0.05)
                VirtualInputManager:SendKeyEvent(false, "E", false, game)
            end)
            task.wait(0.8)
            pcall(function()
                VirtualInputManager:SendKeyEvent(true, "A", false, game)
                task.wait(0.15)
                VirtualInputManager:SendKeyEvent(false, "A", false, game)
            end)
            task.wait(0.1)
            pcall(function()
                VirtualInputManager:SendKeyEvent(true, "D", false, game)
                task.wait(0.15)
                VirtualInputManager:SendKeyEvent(false, "D", false, game)
            end)
        end
        task.wait(0.1)
    end
end)

fillTP(1)