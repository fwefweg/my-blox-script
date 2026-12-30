-- Blox Fruits | Panda Hub (Key System + Wet Glass Edition UI)
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local VIM = game:GetService("VirtualInputManager")
local LP = Players.LocalPlayer
local PlayerGui = LP:WaitForChild("PlayerGui")

for _, guiName in ipairs({"PandaHub", "BF_AutoFarm"}) do
    local old = PlayerGui:FindFirstChild(guiName)
    if old then old:Destroy() end
end

-- ===== ЦВЕТА =====
local C = {
    bg = Color3.fromRGB(11, 14, 20),
    bgSide = Color3.fromRGB(8, 11, 16),
    panel = Color3.fromRGB(19, 24, 34),
    panel2 = Color3.fromRGB(27, 34, 48),
    hover = Color3.fromRGB(38, 48, 68),
    stroke = Color3.fromRGB(48, 60, 82),
    text = Color3.fromRGB(240, 244, 250),
    dim = Color3.fromRGB(150, 162, 182),
    accent = Color3.fromRGB(130, 180, 255),
    green = Color3.fromRGB(90, 220, 140),
    red = Color3.fromRGB(240, 95, 105),
    rain = Color3.fromRGB(150, 200, 235),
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

-- ===== 20 КЛЮЧЕЙ =====
local KEYS = {
    ["PANDA-7F3K-9QX2"] = true,
    ["PANDA-M4T8-2ZR6"] = true,
    ["PANDA-X9P2-5VW1"] = true,
    ["PANDA-Q6N3-8JHD"] = true,
    ["PANDA-B2C7-4LKY"] = true,
    ["PANDA-H5W1-3NFP"] = true,
    ["PANDA-Z8R4-6TGC"] = true,
    ["PANDA-V3J9-7MXD"] = true,
    ["PANDA-D6Y2-1KSQ"] = true,
    ["PANDA-N9G5-8BHP"] = true,
    ["PANDA-K4L2-6WRT"] = true,
    ["PANDA-T7S1-9XZC"] = true,
    ["PANDA-F2Q8-4VNM"] = true,
    ["PANDA-C5X3-7BJD"] = true,
    ["PANDA-P8K6-2HGY"] = true,
    ["PANDA-R1Z4-5TWL"] = true,
    ["PANDA-W6V9-3FNQ"] = true,
    ["PANDA-G3M7-8XKS"] = true,
    ["PANDA-J9D2-4CPR"] = true,
    ["PANDA-L5B8-6ZHV"] = true,
}

-- ===== ХЕЛПЕРЫ =====
local function mk(class, props, parent)
    local o = Instance.new(class)
    for k, v in pairs(props) do
        o[k] = v
    end
    if parent then o.Parent = parent end
    return o
end

local function corner(o, r)
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, r or 8)
    c.Parent = o
    return c
end

local function stroke(o, col, trans, thick)
    local s = Instance.new("UIStroke")
    s.Color = col or C.stroke
    s.Transparency = trans or 0.4
    s.Thickness = thick or 1
    s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    s.Parent = o
    return s
end

local function hex(c)
    return string.format("%02X%02X%02X",
        math.floor(c.R * 255 + 0.5),
        math.floor(c.G * 255 + 0.5),
        math.floor(c.B * 255 + 0.5))
end

local function fmtNum(n)
    if type(n) ~= "number" then return "—" end
    if n ~= n or n == math.huge or n == -math.huge then return tostring(n) end
    local s = tostring(math.floor(n + 0.5)):reverse():gsub("(%d%d%d)", "%1 "):reverse()
    return (s:gsub("^%s+", ""))
end

local ScreenGui = mk("ScreenGui", {
    Name = "PandaHub",
    ResetOnSpawn = false,
    IgnoreGuiInset = true,
    DisplayOrder = 999,
    ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
}, PlayerGui)

-- ===== ПОИСК / ТЕЛЕПОРТ / АТАКА =====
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

local MATERIAL_KEYWORDS = {"Material","Leather","Iron","Wood","Obsidian","Magma Ore","Fish Tail","Angel Wings","Dragon Scale","Gun Powder","String","Pirate Belt","Demonic Wisp","Conjured Cocoa","Mini Tushita","Rainbow Reindeer"}

-- ===== АВТО-РЫБАЛКА =====
local fishRunning = false
local function startFishLoop()
    if fishRunning then return end
    fishRunning = true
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
        fishRunning = false
    end)
end

-- ===== ESP =====
local espFolder = mk("Folder", {Name = "PandaHub_ESP"}, ScreenGui)
local espBoxes = {}

local function setESPEnabled(on)
    state.esp = on
    for _, box in pairs(espBoxes) do
        if box and box.Parent then
            box.Enabled = on
        end
    end
end

local function createESP(player)
    if player == LP then return end
    if espBoxes[player] then
        espBoxes[player]:Destroy()
    end
    local box = Instance.new("BillboardGui")
    box.Name = "ESP_" .. player.Name
    box.Size = UDim2.new(0, 110, 0, 32)
    box.AlwaysOnTop = true
    box.Enabled = state.esp
    box.Parent = espFolder
    mk("TextLabel", {
        Size = UDim2.new(1, 0, 1, 0),
        BackgroundTransparency = 1,
        Text = player.Name,
        TextColor3 = C.rain,
        TextStrokeColor3 = Color3.fromRGB(40, 44, 54),
        TextStrokeTransparency = 0.3,
        Font = Enum.Font.GothamMedium,
        TextSize = 12,
    }, box)
    espBoxes[player] = box
    local function update()
        local char = player.Character
        local hrp = char and char:FindFirstChild("HumanoidRootPart")
        box.Adornee = hrp
    end
    update()
    player.CharacterAdded:Connect(update)
    player.CharacterRemoving:Connect(function()
        box.Adornee = nil
    end)
end

Players.PlayerAdded:Connect(createESP)
Players.PlayerRemoving:Connect(function(p)
    local box = espBoxes[p]
    if box then
        box:Destroy()
        espBoxes[p] = nil
    end
end)
for _, p in ipairs(Players:GetPlayers()) do createESP(p) end

-- ===== СТАТЫ ДЛЯ HOME =====
local function getStat(names)
    local ls = LP:FindFirstChild("leaderstats")
    if not ls then return nil end
    for _, n in ipairs(names) do
        local v = ls:FindFirstChild(n)
        if v and v:IsA("ValueBase") then return v.Value end
    end
    return nil
end

local function getFruitName()
    local function scan(container)
        if not container then return nil end
        for _, t in ipairs(container:GetChildren()) do
            if t:IsA("Tool") then
                local tip = tostring(t.ToolTip or "")
                if tip:lower():find("fruit") then return tip end
            end
        end
        return nil
    end
    local char = LP.Character
    local bp = LP:FindFirstChild("Backpack")
    local res = (char and scan(char)) or (bp and scan(bp))
    if res then return res end
    if char then
        local equipped = char:FindFirstChildOfClass("Tool")
        if equipped then return equipped.Name end
    end
    return "—"
end

local function getRace()
    local ok, res = pcall(function()
        local char = LP.Character
        if char then
            local v = char:FindFirstChild("Race")
            if v then
                if v:IsA("ValueBase") then return tostring(v.Value) end
                return tostring(v.Name)
            end
        end
        local v2 = LP:FindFirstChild("Race")
        if v2 and v2:IsA("ValueBase") then return tostring(v2.Value) end
        return nil
    end)
    if ok and res and res ~= "" then return res end
    return "—"
end

local function getSea()
    for _, attr in ipairs({"Sea", "CurrentSea", "sea"}) do
        local ok, v = pcall(function() return LP:GetAttribute(attr) end)
        if ok and v ~= nil then return tostring(v) end
    end
    return "1"
end

-- ===== ОКНО КЛЮЧА =====
local KeyFrame = mk("Frame", {
    Name = "KeyWindow",
    Size = UDim2.new(0, 420, 0, 262),
    Position = UDim2.new(0.5, 0, 0.5, 0),
    AnchorPoint = Vector2.new(0.5, 0.5),
    BackgroundColor3 = C.bg,
    BackgroundTransparency = 0.02,
    BorderSizePixel = 0,
    Active = true,
    Draggable = true,
}, ScreenGui)
corner(KeyFrame, 12)
stroke(KeyFrame, C.stroke, 0.4, 1)

local kLogo = mk("Frame", {Position = UDim2.new(0, 18, 0, 16), Size = UDim2.new(0, 36, 0, 36), BackgroundColor3 = C.panel2, BorderSizePixel = 0}, KeyFrame)
corner(kLogo, 9)
stroke(kLogo, C.stroke, 0.5, 1)
mk("TextLabel", {Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, Text = "P", Font = Enum.Font.GothamBlack, TextSize = 20, TextColor3 = C.text}, kLogo)

mk("TextLabel", {Position = UDim2.new(0, 64, 0, 14), Size = UDim2.new(1, -80, 0, 20), BackgroundTransparency = 1, Text = "Panda Hub", Font = Enum.Font.GothamBold, TextSize = 16, TextColor3 = C.text, TextXAlignment = Enum.TextXAlignment.Left}, KeyFrame)
mk("TextLabel", {Position = UDim2.new(0, 64, 0, 34), Size = UDim2.new(1, -80, 0, 16), BackgroundTransparency = 1, Text = "Key System  •  Blox Fruits", Font = Enum.Font.Gotham, TextSize = 11, TextColor3 = C.dim, TextXAlignment = Enum.TextXAlignment.Left}, KeyFrame)

mk("TextLabel", {Position = UDim2.new(0, 18, 0, 70), Size = UDim2.new(1, -36, 0, 18), BackgroundTransparency = 1, Text = "Введите ключ доступа", Font = Enum.Font.Gotham, TextSize = 12, TextColor3 = C.dim, TextXAlignment = Enum.TextXAlignment.Left}, KeyFrame)

local KeyBox = mk("TextBox", {
    Position = UDim2.new(0, 18, 0, 94),
    Size = UDim2.new(1, -36, 0, 40),
    BackgroundColor3 = C.panel,
    BorderSizePixel = 0,
    Text = "",
    PlaceholderText = "PANDA-XXXX-XXXX",
    PlaceholderColor3 = C.dim,
    ClearTextOnFocus = false,
    Font = Enum.Font.GothamMedium,
    TextSize = 14,
    TextColor3 = C.text,
    TextXAlignment = Enum.TextXAlignment.Center,
}, KeyFrame)
corner(KeyBox, 8)
local keyBoxStroke = stroke(KeyBox, C.stroke, 0.3, 1)

local ActivateBtn = mk("TextButton", {
    Position = UDim2.new(0, 18, 0, 144),
    Size = UDim2.new(1, -36, 0, 40),
    BackgroundColor3 = C.accent,
    BorderSizePixel = 0,
    Text = "Активировать",
    Font = Enum.Font.GothamBold,
    TextSize = 13,
    TextColor3 = Color3.fromRGB(10, 14, 20),
    AutoButtonColor = false,
}, KeyFrame)
corner(ActivateBtn, 8)
ActivateBtn.MouseEnter:Connect(function()
    TweenService:Create(ActivateBtn, TweenInfo.new(0.15), {BackgroundColor3 = Color3.fromRGB(245, 245, 245)}):Play()
end)
ActivateBtn.MouseLeave:Connect(function()
    TweenService:Create(ActivateBtn, TweenInfo.new(0.15), {BackgroundColor3 = Color3.fromRGB(215, 215, 215)}):Play()
end)

local KeyStatus = mk("TextLabel", {
    Position = UDim2.new(0, 18, 0, 192),
    Size = UDim2.new(1, -36, 0, 18),
    BackgroundTransparency = 1,
    Text = "Введите один из 20 ключей",
    Font = Enum.Font.Gotham,
    TextSize = 11,
    TextColor3 = C.dim,
    TextXAlignment = Enum.TextXAlignment.Center,
}, KeyFrame)

mk("TextLabel", {
    Position = UDim2.new(0, 0, 0, 226),
    Size = UDim2.new(1, 0, 0, 16),
    BackgroundTransparency = 1,
    Text = "Panda Hub  •  private build 0020",
    Font = Enum.Font.Gotham,
    TextSize = 10,
    TextColor3 = C.dim,
    TextXAlignment = Enum.TextXAlignment.Center,
}, KeyFrame)

-- ============================================
-- PANDA HUB | WET GLASS EDITION
-- ============================================
do
    local f = KeyFrame
    local rng = Random.new(823)

    local function gray(n)
        return Color3.fromRGB(n, n, n)
    end

    local function create(class, props, parent)
        local obj = Instance.new(class)
        for k, v in pairs(props) do
            obj[k] = v
        end
        obj.Parent = parent
        return obj
    end

    local function round(obj, radius)
        create("UICorner", {
            CornerRadius = UDim.new(0, radius)
        }, obj)
    end

    f.BackgroundColor3 = gray(25)
    f.BackgroundTransparency = 0

    for _, obj in ipairs(f:GetChildren()) do
        if obj:IsA("GuiObject") then
            obj.ZIndex = 10
        end
    end

    local glass = create("CanvasGroup", {
        Name = "WetGlass",
        Size = UDim2.fromScale(1, 1),
        BackgroundColor3 = gray(255),
        BorderSizePixel = 0,
        ClipsDescendants = true,
        ZIndex = 1
    }, f)

    round(glass, 12)

    local function box(parent, x, y, w, h, color, alpha, z)
        return create("Frame", {
            Position = UDim2.fromOffset(x, y),
            Size = UDim2.fromOffset(w, h),
            BackgroundColor3 = gray(color),
            BackgroundTransparency = alpha,
            BorderSizePixel = 0,
            ZIndex = z
        }, parent)
    end

    local sky = box(glass, 0, 0, 420, 262, 255, 0, 1)

    create("UIGradient", {
        Rotation = 84,
        Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0, gray(250)),
            ColorSequenceKeypoint.new(.15, gray(235)),
            ColorSequenceKeypoint.new(.28, gray(194)),
            ColorSequenceKeypoint.new(.39, gray(110)),
            ColorSequenceKeypoint.new(.48, gray(54)),
            ColorSequenceKeypoint.new(.65, gray(85)),
            ColorSequenceKeypoint.new(.82, gray(48)),
            ColorSequenceKeypoint.new(1, gray(22))
        })
    }, sky)

    for i = 1, 70 do
        local x = rng:NextNumber(-100, 420)
        local y = rng:NextNumber(75, 215)
        local w = rng:NextNumber(45, 150)
        local h = rng:NextNumber(35, 110)

        local shadow = box(
            glass, x, y, w, h,
            rng:NextInteger(15, 100),
            .94, 2
        )

        round(shadow, 100)

        create("UIGradient", {
            Rotation = rng:NextNumber(65, 115),
            Transparency = NumberSequence.new({
                NumberSequenceKeypoint.new(0, 1),
                NumberSequenceKeypoint.new(.5, .1),
                NumberSequenceKeypoint.new(1, 1)
            })
        }, shadow)
    end

    local fogLayers = {}

    for i = 1, 4 do
        local fog = box(
            glass, -100, 0, 620, 100 + i * 15,
            195, .82, 3
        )

        create("UIGradient", {
            Rotation = 90,
            Transparency = NumberSequence.new({
                NumberSequenceKeypoint.new(0, 1),
                NumberSequenceKeypoint.new(.5, .2),
                NumberSequenceKeypoint.new(1, 1)
            })
        }, fog)

        fogLayers[i] = fog
    end

    local function waterDrop(x, y, w, h)
        local drop = box(
            glass, x, y, w, h,
            255, .08, 4
        )

        round(drop, 20)

        create("UIGradient", {
            Rotation = 105,
            Color = ColorSequence.new({
                ColorSequenceKeypoint.new(0, gray(25)),
                ColorSequenceKeypoint.new(.28, gray(48)),
                ColorSequenceKeypoint.new(.55, gray(115)),
                ColorSequenceKeypoint.new(.8, gray(235)),
                ColorSequenceKeypoint.new(1, gray(80))
            }),
            Transparency = NumberSequence.new({
                NumberSequenceKeypoint.new(0, .15),
                NumberSequenceKeypoint.new(.35, .38),
                NumberSequenceKeypoint.new(.65, .65),
                NumberSequenceKeypoint.new(1, .12)
            })
        }, drop)

        if w >= 3 then
            local shine = box(
                drop,
                w * .13,
                h * .65,
                w * .65,
                math.max(1, h * .18),
                255, .15, 5
            )

            round(shine, 8)
            shine.Rotation = -20
        end

        if w >= 5 then
            local reflection = box(
                drop,
                w * .6,
                h * .12,
                1.5, 1.3,
                255, .25, 5
            )

            round(reflection, 5)
        end

        return drop
    end

    for i = 1, 320 do
        local x = rng:NextNumber(0, 420)
        local y = rng:NextNumber(0, 262)

        local size = 1 + rng:NextNumber()^4 * 4

        waterDrop(
            x, y,
            size,
            size * rng:NextNumber(.85, 1.4)
        )
    end

    for i = 1, 24 do
        local size = rng:NextNumber(4, 8)

        waterDrop(
            rng:NextNumber(0, 412),
            rng:NextNumber(0, 255),
            size,
            size * rng:NextNumber(1, 1.55)
        )
    end

    local movingDrops = {}

    for i = 1, 12 do
        local size = rng:NextNumber(3, 6)

        local drop = waterDrop(
            0, 0, size, size * 1.65
        )

        local length = rng:NextNumber(25, 85)

        local trail = box(
            glass, 0, 0,
            rng:NextNumber(1, 2),
            length,
            225, .68, 4
        )

        round(trail, 3)

        create("UIGradient", {
            Rotation = 90,
            Transparency = NumberSequence.new({
                NumberSequenceKeypoint.new(0, 1),
                NumberSequenceKeypoint.new(.45, .7),
                NumberSequenceKeypoint.new(1, .1)
            })
        }, trail)

        movingDrops[i] = {
            ui = drop,
            trail = trail,
            x = rng:NextNumber(5, 410),
            y = rng:NextNumber(-30, 262),
            size = size,
            length = length,
            speed = rng:NextNumber(8, 35),
            phase = rng:NextNumber(0, 6.28),
            drift = rng:NextNumber(.5, 2.4)
        }
    end

    local darkness = box(
        glass, 0, 0, 420, 262,
        0, 0, 7
    )

    create("UIGradient", {
        Rotation = 90,
        Transparency = NumberSequence.new({
            NumberSequenceKeypoint.new(0, .98),
            NumberSequenceKeypoint.new(.2, .93),
            NumberSequenceKeypoint.new(.32, .25),
            NumberSequenceKeypoint.new(.55, .65),
            NumberSequenceKeypoint.new(.8, .38),
            NumberSequenceKeypoint.new(1, .18)
        })
    }, darkness)

    kLogo.BackgroundColor3 = gray(23)
    kLogo.BackgroundTransparency = .12

    KeyBox.BackgroundColor3 = gray(14)
    KeyBox.BackgroundTransparency = .15
    KeyBox.TextColor3 = gray(250)
    KeyBox.PlaceholderColor3 = gray(180)
    KeyBox.Font = Enum.Font.GothamMedium

    keyBoxStroke.Color = gray(200)
    keyBoxStroke.Transparency = .65

    ActivateBtn.BackgroundColor3 = gray(215)
    ActivateBtn.TextColor3 = gray(20)
    ActivateBtn.BackgroundTransparency = .08
    ActivateBtn.Font = Enum.Font.GothamBold
    ActivateBtn.Text = "АКТИВИРОВАТЬ"

    KeyStatus.TextColor3 = gray(235)

    local border = f:FindFirstChildOfClass("UIStroke")

    if border then
        border.Color = gray(215)
        border.Transparency = .55
        border.Thickness = 1
    end

    -- Поднимаем ZIndex вложенных элементов (например, текста в kLogo) выше CanvasGroup
    for _, obj in ipairs(f:GetDescendants()) do
        if obj:IsA("GuiObject") and obj ~= glass and not obj:IsDescendantOf(glass) then
            obj.ZIndex = math.max(obj.ZIndex, 10)
        end
    end

    for _, obj in ipairs(f:GetChildren()) do
        if obj:IsA("TextLabel") then
            if obj.Position.Y.Offset < 60 then
                obj.TextColor3 = gray(15)
                obj.TextStrokeColor3 = gray(255)
                obj.TextStrokeTransparency = .72

                if obj.Text == "Panda Hub" then
                    obj.Text = "PANDA HUB"
                    obj.TextSize = 19
                    obj.Font = Enum.Font.GothamBlack
                end
            else
                obj.TextColor3 = gray(245)
                obj.TextStrokeColor3 = gray(0)
                obj.TextStrokeTransparency = .4
            end

            if obj.Text:find("private build", 1, true) then
                obj.Text = "PANDA HUB   /   RAIN EDITION"
                obj.TextSize = 10
            end
        end
    end

    local scale = create("UIScale", {
        Scale = .92
    }, f)

    TweenService:Create(
        scale,
        TweenInfo.new(
            .65,
            Enum.EasingStyle.Quint,
            Enum.EasingDirection.Out
        ),
        {Scale = 1}
    ):Play()

    local elapsed = 0
    local connection

    connection = RunService.RenderStepped:Connect(function(dt)
        if not f.Parent then
            connection:Disconnect()
            return
        end

        if not f.Visible or not ScreenGui.Enabled then
            return
        end

        elapsed += dt
        dt = math.min(dt, .08)

        for i, fog in ipairs(fogLayers) do
            local offsetX = math.sin(elapsed * .12 + i) * 35
            local offsetY = math.sin(elapsed * .22 + i * 1.8) * 12

            fog.Position = UDim2.fromOffset(
                -100 + offsetX,
                15 + i * 24 + offsetY
            )
        end

        for _, d in ipairs(movingDrops) do
            local velocity = math.max(
                0,
                .42 + math.sin(elapsed * 1.27 + d.phase)
            )

            d.y += dt * d.speed * velocity

            local drift = math.sin(d.y * .045 + d.phase) * d.drift
            local x = d.x + drift

            d.ui.Position = UDim2.fromOffset(x, d.y)

            d.trail.Position = UDim2.fromOffset(
                x + d.size * .5,
                d.y - d.length + 2
            )

            if d.y > 262 + d.length then
                d.y = -15
                d.x = rng:NextNumber(5, 410)
                d.speed = rng:NextNumber(8, 35)
                d.phase = rng:NextNumber(0, 6.28)
            end
        end
    end)

    f.Destroying:Connect(function()
        if connection then
            connection:Disconnect()
        end
    end)
end

-- ===== ГЛАВНОЕ ОКНО (HUB) =====
local Hub = mk("Frame", {
    Name = "Hub",
    Size = UDim2.new(0, 760, 0, 480),
    Position = UDim2.new(0.5, 0, 0.5, 0),
    AnchorPoint = Vector2.new(0.5, 0.5),
    BackgroundColor3 = C.bg,
    BackgroundTransparency = 0.03,
    BorderSizePixel = 0,
    Active = true,
    Draggable = true,
    ClipsDescendants = true,
    Visible = false,
}, ScreenGui)
corner(Hub, 12)
stroke(Hub, C.stroke, 0.4, 1)

local Side = mk("Frame", {Size = UDim2.new(0, 52, 1, 0), BackgroundColor3 = C.bgSide, BackgroundTransparency = 0, BorderSizePixel = 0}, Hub)
corner(Side, 12)
mk("TextLabel", {Position = UDim2.new(0, 0, 0, 2), Size = UDim2.new(0, 52, 0, 52), BackgroundTransparency = 1, Text = "P", Font = Enum.Font.GothamBlack, TextSize = 30, TextColor3 = C.text}, Side)

local pageTitles = {"Home", "Фарм", "Ресурсы", "Телепорты", "Настройки"}
local pageIcons = {"⌂", "⚔", "▣", "➤", "⚙"}
local sideIcons = {}
local currentPage = 0
local selectPage = function(idx) end

for i = 1, #pageTitles do
    local b = mk("TextButton", {
        Position = UDim2.new(0, 8, 0, 62 + (i - 1) * 44),
        Size = UDim2.new(0, 36, 0, 36),
        BackgroundColor3 = C.panel2,
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Text = pageIcons[i],
        Font = Enum.Font.GothamBold,
        TextSize = 18,
        TextColor3 = C.dim,
        AutoButtonColor = false,
    }, Side)
    corner(b, 10)
    b.MouseEnter:Connect(function()
        if currentPage ~= i then
            b.BackgroundTransparency = 0.45
            b.BackgroundColor3 = C.hover
            b.TextColor3 = C.text
        end
    end)
    b.MouseLeave:Connect(function()
        if currentPage ~= i then
            b.BackgroundTransparency = 1
            b.BackgroundColor3 = C.panel2
            b.TextColor3 = C.dim
        end
    end)
    b.MouseButton1Click:Connect(function() selectPage(i) end)
    sideIcons[i] = b
end

local TopTitle = mk("TextLabel", {
    Position = UDim2.new(0, 68, 0, 10),
    Size = UDim2.new(0, 320, 0, 28),
    BackgroundTransparency = 1,
    Text = "Panda Hub  /  Home",
    Font = Enum.Font.GothamBold,
    TextSize = 15,
    TextColor3 = C.text,
    TextXAlignment = Enum.TextXAlignment.Left,
}, Hub)

local FloatBtn = mk("TextButton", {
    Name = "FloatIcon",
    Size = UDim2.new(0, 46, 0, 46),
    Position = UDim2.new(1, -66, 0, 96),
    BackgroundColor3 = C.panel,
    BackgroundTransparency = 0.04,
    BorderSizePixel = 0,
    Text = "P",
    Font = Enum.Font.GothamBlack,
    TextSize = 20,
    TextColor3 = C.text,
    AutoButtonColor = false,
    Visible = false,
}, ScreenGui)
corner(FloatBtn, 14)
stroke(FloatBtn, C.accent, 0.35, 1.5)
FloatBtn.MouseEnter:Connect(function()
    TweenService:Create(FloatBtn, TweenInfo.new(0.15), {BackgroundColor3 = C.panel2}):Play()
end)
FloatBtn.MouseLeave:Connect(function()
    TweenService:Create(FloatBtn, TweenInfo.new(0.15), {BackgroundColor3 = C.panel}):Play()
end)

local function showHub()
    FloatBtn.Visible = false
    Hub.Visible = true
end

local function hideHub()
    Hub.Visible = false
    FloatBtn.Visible = true
end

FloatBtn.MouseButton1Click:Connect(showHub)

local function topBtn(text, xoff, col, cb)
    local b = mk("TextButton", {
        Position = UDim2.new(1, xoff, 0, 10),
        Size = UDim2.new(0, 26, 0, 26),
        BackgroundColor3 = C.panel2,
        BackgroundTransparency = 0.25,
        BorderSizePixel = 0,
        Text = text,
        TextColor3 = col or C.dim,
        Font = Enum.Font.GothamBold,
        TextSize = 13,
        AutoButtonColor = false,
    }, Hub)
    corner(b, 6)
    b.MouseEnter:Connect(function()
        b.BackgroundTransparency = 0
        b.TextColor3 = C.text
    end)
    b.MouseLeave:Connect(function()
        b.BackgroundTransparency = 0.25
        b.TextColor3 = col or C.dim
    end)
    b.MouseButton1Click:Connect(cb)
    return b
end
topBtn("—", -72, C.dim, hideHub)
topBtn("✕", -40, C.dim, hideHub)

local HubStatus = mk("TextLabel", {
    Position = UDim2.new(0, 66, 1, -30),
    Size = UDim2.new(1, -132, 0, 20),
    BackgroundTransparency = 1,
    Text = "",
    Font = Enum.Font.Gotham,
    TextSize = 11,
    TextColor3 = C.rain,
    TextXAlignment = Enum.TextXAlignment.Left,
}, Hub)

local function setStatus(t)
    HubStatus.Text = tostring(t or "")
end

local PagesHost = mk("Frame", {
    Position = UDim2.new(0, 58, 0, 48),
    Size = UDim2.new(1, -70, 1, -86),
    BackgroundTransparency = 1,
}, Hub)

local PageFrames = {}
for i = 1, #pageTitles do
    local f = mk("Frame", {Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, Visible = false}, PagesHost)
    PageFrames[i] = f
end

selectPage = function(idx)
    currentPage = idx
    for i, f in ipairs(PageFrames) do f.Visible = (i == idx) end
    for i, b in ipairs(sideIcons) do
        if i == idx then
            b.BackgroundTransparency = 0.05
            b.BackgroundColor3 = C.panel2
            b.TextColor3 = C.accent
        else
            b.BackgroundTransparency = 1
            b.BackgroundColor3 = C.panel2
            b.TextColor3 = C.dim
        end
    end
    TopTitle.Text = "Panda Hub  /  " .. pageTitles[idx]
end

local function panel(parent, pos, size)
    local f = mk("Frame", {
        Position = pos,
        Size = size,
        BackgroundColor3 = C.panel,
        BackgroundTransparency = 0.08,
        BorderSizePixel = 0,
    }, parent)
    corner(f, 8)
    stroke(f, C.stroke, 0.55, 1)
    return f
end

local function panelHeader(p, text)
    mk("TextLabel", {
        Position = UDim2.new(0, 12, 0, 8),
        Size = UDim2.new(1, -48, 0, 20),
        BackgroundTransparency = 1,
        Text = text,
        Font = Enum.Font.GothamBold,
        TextSize = 12,
        TextColor3 = C.text,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, p)
    mk("TextLabel", {
        Position = UDim2.new(1, -28, 0, 7),
        Size = UDim2.new(0, 18, 0, 20),
        BackgroundTransparency = 1,
        Text = "⌄",
        Font = Enum.Font.GothamBold,
        TextSize = 13,
        TextColor3 = C.dim,
        TextXAlignment = Enum.TextXAlignment.Center,
    }, p)
end

local function panelLine(p, y, text, col)
    return mk("TextLabel", {
        Position = UDim2.new(0, 12, 0, y),
        Size = UDim2.new(1, -24, 0, 16),
        BackgroundTransparency = 1,
        Text = text,
        Font = Enum.Font.Gotham,
        TextSize = 11,
        TextColor3 = col or C.text,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, p)
end

local function richLine(parent, y, key, value)
    return mk("TextLabel", {
        Position = UDim2.new(0, 14, 0, y),
        Size = UDim2.new(1, -28, 0, 16),
        BackgroundTransparency = 1,
        RichText = true,
        Text = string.format("<font color='#%s'>%s:</font> <font color='#%s'>%s</font>",
            hex(C.accent), key, hex(Color3.fromRGB(205, 215, 230)), value),
        Font = Enum.Font.Gotham,
        TextSize = 12,
        TextColor3 = C.text,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, parent)
end

local function makeScrollPage(parent)
    local s = mk("ScrollingFrame", {
        Size = UDim2.new(1, 0, 1, 0),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ScrollBarThickness = 4,
        ScrollBarImageColor3 = C.accent,
        CanvasSize = UDim2.new(0, 0, 0, 0),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
        ScrollingDirection = Enum.ScrollingDirection.Y,
    }, parent)
    mk("UIListLayout", {Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder}, s)
    return s
end

local function makeSwitch(parent, title, key, onChange)
    local row = mk("TextButton", {
        Size = UDim2.new(1, -8, 0, 42),
        BackgroundColor3 = C.panel,
        BackgroundTransparency = 0.08,
        BorderSizePixel = 0,
        Text = "",
        AutoButtonColor = false,
    }, parent)
    corner(row, 8)
    stroke(row, C.stroke, 0.55, 1)
    mk("TextLabel", {
        Position = UDim2.new(0, 12, 0, 0),
        Size = UDim2.new(1, -104, 1, 0),
        BackgroundTransparency = 1,
        Text = title,
        Font = Enum.Font.GothamMedium,
        TextSize = 12,
        TextColor3 = C.text,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, row)
    local stateLbl = mk("TextLabel", {
        Position = UDim2.new(1, -108, 0, 0),
        Size = UDim2.new(0, 40, 1, 0),
        BackgroundTransparency = 1,
        Text = "ВЫКЛ",
        Font = Enum.Font.GothamBold,
        TextSize = 9,
        TextColor3 = C.dim,
        TextXAlignment = Enum.TextXAlignment.Right,
    }, row)
    local pill = mk("Frame", {
        Position = UDim2.new(1, -60, 0.5, -11),
        Size = UDim2.new(0, 44, 0, 22),
        BackgroundColor3 = C.panel2,
        BorderSizePixel = 0,
    }, row)
    corner(pill, 11)
    local knob = mk("Frame", {
        Size = UDim2.new(0, 16, 0, 16),
        Position = UDim2.new(0, 3, 0.5, -8),
        BackgroundColor3 = C.dim,
        BorderSizePixel = 0,
    }, pill)
    corner(knob, 8)

    local function refresh()
        local on = state[key] == true
        stateLbl.Text = on and "ВКЛ" or "ВЫКЛ"
        stateLbl.TextColor3 = on and C.green or C.dim
        TweenService:Create(pill, TweenInfo.new(0.15), {BackgroundColor3 = on and C.green or C.panel2}):Play()
        TweenService:Create(knob, TweenInfo.new(0.15), {
            Position = on and UDim2.new(1, -19, 0.5, -8) or UDim2.new(0, 3, 0.5, -8),
            BackgroundColor3 = on and Color3.fromRGB(15, 25, 20) or C.dim,
        }):Play()
    end

    row.MouseEnter:Connect(function()
        TweenService:Create(row, TweenInfo.new(0.12), {BackgroundColor3 = C.panel2}):Play()
    end)
    row.MouseLeave:Connect(function()
        TweenService:Create(row, TweenInfo.new(0.12), {BackgroundColor3 = C.panel}):Play()
    end)
    row.MouseButton1Click:Connect(function()
        state[key] = not state[key]
        refresh()
        if onChange then onChange(state[key]) end
    end)
    refresh()
    return row
end

local function makeAction(parent, title, cb, accentCol)
    local row = mk("TextButton", {
        Size = UDim2.new(1, -8, 0, 40),
        BackgroundColor3 = C.panel,
        BackgroundTransparency = 0.08,
        BorderSizePixel = 0,
        Text = "",
        AutoButtonColor = false,
    }, parent)
    corner(row, 8)
    stroke(row, accentCol or C.stroke, accentCol and 0.25 or 0.55, 1)
    local lbl = mk("TextLabel", {
        Position = UDim2.new(0, 12, 0, 0),
        Size = UDim2.new(1, -24, 1, 0),
        BackgroundTransparency = 1,
        Text = title,
        Font = Enum.Font.GothamMedium,
        TextSize = 12,
        TextColor3 = accentCol or C.text,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, row)
    row.MouseEnter:Connect(function()
        TweenService:Create(row, TweenInfo.new(0.12), {BackgroundColor3 = C.panel2}):Play()
    end)
    row.MouseLeave:Connect(function()
        TweenService:Create(row, TweenInfo.new(0.12), {BackgroundColor3 = C.panel}):Play()
    end)
    row.MouseButton1Click:Connect(function()
        if cb then cb(row, lbl) end
    end)
    return row, lbl
end

-- ===== СТРАНИЦА 1: HOME =====
local Home = PageFrames[1]

local Banner = panel(Home, UDim2.new(0, 0, 0, 0), UDim2.new(1, 0, 0, 88))
mk("TextLabel", {
    Position = UDim2.new(0, 14, 0, 9),
    Size = UDim2.new(1, -28, 0, 22),
    BackgroundTransparency = 1,
    Text = "Welcome To Panda Hub, @" .. LP.Name .. "!",
    Font = Enum.Font.GothamBold,
    TextSize = 15,
    TextColor3 = C.text,
    TextXAlignment = Enum.TextXAlignment.Left,
}, Banner)

richLine(Banner, 35, "Game", "Blox Fruits")
local SeaLine = richLine(Banner, 51, "Sea", "1")
richLine(Banner, 67, "Version", "0020")

local colW = 339
local colL = 0
local colR = 351

local Cred = panel(Home, UDim2.new(0, colL, 0, 100), UDim2.new(0, colW, 0, 140))
panelHeader(Cred, "✦  Credits")
panelLine(Cred, 36, "Made by the Panda Hub team.")
panelLine(Cred, 53, "Thanks for using Panda Hub :p")
panelLine(Cred, 70, "20 keys  •  private build 0020", C.dim)
panelLine(Cred, 92, "Blox Fruits AutoFarm", C.accent)

local GameP = panel(Home, UDim2.new(0, colR, 0, 100), UDim2.new(0, colW, 0, 140))
panelHeader(GameP, "▣  Game")
panelLine(GameP, 36, "Place Version: " .. tostring(game.PlaceVersion))
local LPlayers = panelLine(GameP, 53, "Players: " .. tostring(#Players:GetPlayers()) .. " / " .. tostring(Players.MaxPlayers))
local LTime = panelLine(GameP, 70, "In this server: 00:00")
panelLine(GameP, 92, "Status: Keyed ✓", C.green)

local StatsP = panel(Home, UDim2.new(0, colL, 0, 250), UDim2.new(0, colW, 0, 140))
panelHeader(StatsP, "☺  Your Stats")
local LLevel = panelLine(StatsP, 36, "Level: —")
local LBeli = panelLine(StatsP, 52, "Beli: —")
local LFrag = panelLine(StatsP, 68, "Fragments: —")
local LFruit = panelLine(StatsP, 84, "Fruit: —")
local LRace = panelLine(StatsP, 100, "Race: —")

local FeatP = panel(Home, UDim2.new(0, colR, 0, 250), UDim2.new(0, colW, 0, 140))
panelHeader(FeatP, "◈  Blox Fruits")
mk("TextLabel", {
    Position = UDim2.new(0, 12, 0, 32),
    Size = UDim2.new(1, -24, 0, 16),
    BackgroundTransparency = 1,
    RichText = true,
    Text = string.format("<font color='#%s'>●</font> <font color='#%s'>Working & Updated</font>", hex(C.green), hex(C.dim)),
    Font = Enum.Font.Gotham,
    TextSize = 11,
    TextXAlignment = Enum.TextXAlignment.Left,
}, FeatP)
local featNames = {"Auto Farm", "Auto Boss", "Auto Mastery", "Auto Fish", "Teleports / ESP"}
for i, nm in ipairs(featNames) do
    mk("TextLabel", {
        Position = UDim2.new(0, 16, 0, 50 + (i - 1) * 16),
        Size = UDim2.new(1, -32, 0, 16),
        BackgroundTransparency = 1,
        RichText = true,
        Text = string.format("<font color='#%s'>●</font>  %s", hex(C.green), nm),
        Font = Enum.Font.Gotham,
        TextSize = 11,
        TextColor3 = C.text,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, FeatP)
end

-- ===== СТРАНИЦА 2: ФАРМ =====
local Farm = PageFrames[2]
local farmScroll = makeScrollPage(Farm)
makeSwitch(farmScroll, "🌫  Автофарм", "autoFarm")
makeSwitch(farmScroll, "👹  Авто-босс", "autoBoss")
makeSwitch(farmScroll, "⚔  Авто-мастерство", "autoMastery")

local weaponTypes = {"Melee", "Sword", "Gun", "Fruit"}
makeAction(farmScroll, "🗡  Тип оружия: " .. state.masteryType, function(row, lbl)
    local idx = 1
    for i, t in ipairs(weaponTypes) do
        if t == state.masteryType then idx = i break end
    end
    idx = idx % #weaponTypes + 1
    state.masteryType = weaponTypes[idx]
    lbl.Text = "🗡  Тип оружия: " .. state.masteryType
end)

makeSwitch(farmScroll, "🐟  Авто-рыбалка", "autoFish", function(on)
    if on then startFishLoop() end
end)

makeAction(farmScroll, "➤  TP Factory Raid", function()
    local v, part = findIslandModel("Factory")
    if v and part then
        teleportTo(part.Position)
        setStatus("TP: Factory")
    else
        setStatus("Factory не найден")
    end
end)
makeAction(farmScroll, "➤  TP Pirate Village", function()
    local v, part = findIslandModel("Pirate Village")
    if v and part then
        teleportTo(part.Position)
        setStatus("TP: Pirate Village")
    else
        setStatus("Pirate Village не найден")
    end
end)

-- ===== СТРАНИЦА 3: РЕСУРСЫ =====
local Res = PageFrames[3]
local resScroll = makeScrollPage(Res)
makeSwitch(resScroll, "📦  Сундуки", "autoChest")
makeSwitch(resScroll, "🍓  Ягоды", "autoBerry")
makeSwitch(resScroll, "🦴  Кости", "autoBone")
makeSwitch(resScroll, "🧱  Материалы", "autoMaterial")

-- ===== СТРАНИЦА 4: ТЕЛЕПОРТЫ =====
local TP = PageFrames[4]
local tpSea = 1
local seaButtons = {}

local function refreshSeaButtons()
    for i, b in ipairs(seaButtons) do
        if i == tpSea then
            b.BackgroundColor3 = C.panel2
            b.BackgroundTransparency = 0.05
            b.TextColor3 = C.accent
        else
            b.BackgroundColor3 = C.panel
            b.BackgroundTransparency = 0.15
            b.TextColor3 = C.dim
        end
    end
end

local tpList = mk("ScrollingFrame", {
    Position = UDim2.new(0, 0, 0, 40),
    Size = UDim2.new(1, 0, 1, -40),
    BackgroundTransparency = 1,
    BorderSizePixel = 0,
    ScrollBarThickness = 4,
    ScrollBarImageColor3 = C.accent,
    CanvasSize = UDim2.new(0, 0, 0, 0),
    AutomaticCanvasSize = Enum.AutomaticSize.Y,
    ScrollingDirection = Enum.ScrollingDirection.Y,
}, TP)
mk("UIListLayout", {Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder}, tpList)

local function fillTP(sea)
    for _, ch in ipairs(tpList:GetChildren()) do
        if ch:IsA("TextButton") then ch:Destroy() end
    end
    local list = seas[sea].islands
    for _, name in ipairs(list) do
        makeAction(tpList, "➤  " .. name, function()
            local v, part = findIslandModel(name)
            if v and part then
                teleportTo(part.Position)
                setStatus("TP: " .. name)
            else
                setStatus("Не найден: " .. name)
            end
        end)
    end
end

for i = 1, 3 do
    local b = mk("TextButton", {
        Position = UDim2.new(0, (i - 1) * 108, 0, 0),
        Size = UDim2.new(0, 100, 0, 30),
        BackgroundColor3 = C.panel,
        BackgroundTransparency = 0.15,
        BorderSizePixel = 0,
        Text = i .. " Море",
        Font = Enum.Font.GothamMedium,
        TextSize = 12,
        TextColor3 = C.dim,
        AutoButtonColor = false,
    }, TP)
    corner(b, 8)
    stroke(b, C.stroke, 0.6, 1)
    b.MouseButton1Click:Connect(function()
        tpSea = i
        refreshSeaButtons()
        fillTP(i)
    end)
    seaButtons[i] = b
end

-- ===== СТРАНИЦА 5: НАСТРОЙКИ =====
local Set = PageFrames[5]
local setScroll = makeScrollPage(Set)

makeSwitch(setScroll, "👁  ESP игроков", "esp", function(on)
    setESPEnabled(on)
end)

local infoRow, infoLbl = makeAction(setScroll, "⛆  Скорость: 16   •   ☁ Прыжок: 50", function() end)
local function refreshMove()
    if infoLbl then
        infoLbl.Text = string.format("⛆  Скорость: %d   •   ☁ Прыжок: %d", state.speed, state.jump)
    end
end
makeAction(setScroll, "⛆  Speed +20", function()
    state.speed = math.min(state.speed + 20, 200)
    refreshMove()
end)
makeAction(setScroll, "⛆  Speed -20", function()
    state.speed = math.max(state.speed - 20, 16)
    refreshMove()
end)
makeAction(setScroll, "☁  Jump +50", function()
    state.jump = math.min(state.jump + 50, 300)
    refreshMove()
end)
makeAction(setScroll, "☁  Jump -50", function()
    state.jump = math.max(state.jump - 50, 50)
    refreshMove()
end)
makeSwitch(setScroll, "✨  Auto Skill", "autoSkill")

-- ===== ОТКРЫТИЕ ХАБА ПОСЛЕ КЛЮЧА =====
local function openHub()
    if KeyFrame then
        local kf = KeyFrame
        KeyFrame = nil
        kf:Destroy()
    end
    showHub()
    selectPage(1)
    setStatus("Ключ активирован. Добро пожаловать, " .. LP.Name .. "!")
end

local function normalizeKey(s)
    return (tostring(s or ""):gsub("%s+", "")):upper()
end

local shaking = false
local function shakeKey()
    if shaking or not KeyFrame then return end
    shaking = true
    local base = KeyFrame.Position
    for i = 1, 4 do
        local off = (i % 2 == 1) and 10 or -10
        TweenService:Create(KeyFrame, TweenInfo.new(0.05), {Position = base + UDim2.new(0, off, 0, 0)}):Play()
        task.wait(0.05)
    end
    TweenService:Create(KeyFrame, TweenInfo.new(0.05), {Position = base}):Play()
    shaking = false
end

local function tryActivate()
    if not KeyFrame then return end
    local key = normalizeKey(KeyBox.Text)
    if key == "" then
        KeyStatus.Text = "Введи ключ"
        KeyStatus.TextColor3 = C.red
        return
    end
    if KEYS[key] then
        KeyStatus.Text = "Ключ принят ✓ Загрузка..."
        KeyStatus.TextColor3 = C.green
        ActivateBtn.Text = "Доступ разрешён"
        task.wait(0.45)
        openHub()
    else
        KeyStatus.Text = "Неверный ключ"
        KeyStatus.TextColor3 = C.red
        shakeKey()
    end
end

ActivateBtn.MouseButton1Click:Connect(tryActivate)
KeyBox.Focused:Connect(function()
    keyBoxStroke.Color = Color3.fromRGB(245, 245, 245)
    keyBoxStroke.Transparency = 0.1
end)
KeyBox.FocusLost:Connect(function(enterPressed)
    keyBoxStroke.Color = Color3.fromRGB(200, 200, 200)
    keyBoxStroke.Transparency = 0.3
    if enterPressed then tryActivate() end
end)

-- ===== ЦИКЛЫ ФАРМА =====
local lastFarm = 0
local lastBoss = 0
local lastMastery = 0
local lastRes = 0
local attackCounter = 0

RunService.Heartbeat:Connect(function()
    local now = tick()
    local char = LP.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if hum then
        hum.WalkSpeed = state.speed
        hum.JumpPower = state.jump
    end

    if state.autoFarm and now - lastFarm > 0.12 then
        lastFarm = now
        local enemy, dist = getNearestEnemy(1500)
        if enemy then
            local hrp = enemy:FindFirstChild("HumanoidRootPart")
            local root = char and char:FindFirstChild("HumanoidRootPart")
            if hrp and root then
                root.CFrame = CFrame.new(hrp.Position + Vector3.new(0, 4, 4), hrp.Position)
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
                root.CFrame = CFrame.new(hrp.Position + Vector3.new(0, 4, 4), hrp.Position)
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
                root.CFrame = CFrame.new(hrp.Position + Vector3.new(0, 4, 4), hrp.Position)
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
        if not res and state.autoMaterial then res, dist = findResource(MATERIAL_KEYWORDS, 800) end
        if res then
            local p = res.PrimaryPart or res:FindFirstChild("HumanoidRootPart") or res:FindFirstChildWhichIsA("BasePart")
            if p then
                teleportTo(p.Position)
                pcall(function()
                    VIM:SendKeyEvent(true, "E", false, game)
                    task.wait(0.03)
                    VIM:SendKeyEvent(false, "E", false, game)
                end)
                setStatus("Ресурс: " .. res.Name)
            end
        end
    end
end)

-- ===== ОБНОВЛЕНИЕ HOME =====
task.spawn(function()
    local started = tick()
    while ScreenGui.Parent do
        local elapsed = math.floor(tick() - started)
        local mins = math.floor(elapsed / 60)
        local secs = elapsed % 60
        LTime.Text = string.format("In this server: %02d:%02d", mins, secs)
        LPlayers.Text = string.format("Players: %d / %d", #Players:GetPlayers(), Players.MaxPlayers)

        local lvl = getStat({"Level"})
        LLevel.Text = "Level: " .. (lvl ~= nil and tostring(lvl) or "—")
        LBeli.Text = "Beli: " .. fmtNum(getStat({"Beli", "Money"}))
        LFrag.Text = "Fragments: " .. fmtNum(getStat({"Fragments"}))
        LFruit.Text = "Fruit: " .. getFruitName()
        LRace.Text = "Race: " .. getRace()

        SeaLine.Text = string.format("<font color='#%s'>Sea:</font> <font color='#%s'>%s</font>",
            hex(C.accent), hex(Color3.fromRGB(205, 215, 230)), getSea())

        task.wait(1)
    end
end)

-- ===== СТАРТ =====
refreshSeaButtons()
fillTP(1)
selectPage(1)
setStatus("Готово. Выбери режим.")
pcall(function()
    task.wait(0.2)
    KeyBox:CaptureFocus()
end)