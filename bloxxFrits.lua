-- Blox Fruits | Auto Break Gifts & Candy Mobs (No Teleport)
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local VirtualInputManager = game:GetService("VirtualInputManager")
local UserInputService = game:GetService("UserInputService")

local LP = Players.LocalPlayer

local State = {
    Enabled = true,
    Running = true,
    Speed = 110,          -- скорость ходьбы к цели
    AttackRange = 12,     -- с какой дистанции начинаем бить
    MobRadius = 80,       -- радиус поиска вылезших мобов
    AttackDelay = 0.14,   -- задержка между атаками
}

local handledGifts = {}
local currentTarget = nil   -- { kind = "gift"/"mob", model = Model, part = BasePart }
local lastAttack = 0
local stuckTime = 0
local lastPos = nil
local lastGiftPos = nil

-- ===== UI СТАТУСА =====
local old = LP:WaitForChild("PlayerGui"):FindFirstChild("AutoGiftsUI")
if old then old:Destroy() end

local gui = Instance.new("ScreenGui")
gui.Name = "AutoGiftsUI"
gui.ResetOnSpawn = false
gui.Parent = LP:WaitForChild("PlayerGui")

local frame = Instance.new("Frame")
frame.Size = UDim2.fromOffset(260, 64)
frame.Position = UDim2.new(0, 20, 0, 120)
frame.BackgroundColor3 = Color3.fromRGB(16, 20, 28)
frame.BackgroundTransparency = 0.15
frame.BorderSizePixel = 0
frame.Active = true
frame.Draggable = true
frame.Parent = gui

local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 10)
corner.Parent = frame

local stroke = Instance.new("UIStroke")
stroke.Color = Color3.fromRGB(120, 150, 170)
stroke.Thickness = 1
stroke.Transparency = 0.6
stroke.Parent = frame

local title = Instance.new("TextLabel")
title.BackgroundTransparency = 1
title.Position = UDim2.fromOffset(12, 6)
title.Size = UDim2.new(1, -24, 0, 18)
title.Font = Enum.Font.GothamBold
title.Text = "AUTO GIFTS [F7 ON/OFF]"
title.TextColor3 = Color3.fromRGB(235, 242, 248)
title.TextSize = 12
title.TextXAlignment = Enum.TextXAlignment.Left
title.Parent = frame

local status = Instance.new("TextLabel")
status.BackgroundTransparency = 1
status.Position = UDim2.fromOffset(12, 26)
status.Size = UDim2.new(1, -24, 0, 30)
status.Font = Enum.Font.Gotham
status.Text = "Поиск подарков..."
status.TextColor3 = Color3.fromRGB(150, 200, 180)
status.TextSize = 11
status.TextWrapped = true
status.TextXAlignment = Enum.TextXAlignment.Left
status.Parent = frame

local function setStatus(text)
    status.Text = tostring(text)
end

-- ===== УТИЛИТЫ =====
local function getChar() return LP.Character end

local function getRootAndHum()
    local c = getChar()
    if not c then return nil, nil end
    return c:FindFirstChild("HumanoidRootPart"), c:FindFirstChildOfClass("Humanoid")
end

local function isPlayerCharacter(model)
    return Players:GetPlayerFromCharacter(model) ~= nil
end

local function hasAliveHumanoid(model)
    local hum = model:FindFirstChildOfClass("Humanoid")
    return hum ~= nil and hum.Health > 0, hum
end

local function getPart(model)
    return model.PrimaryPart or model:FindFirstChild("HumanoidRootPart") or model:FindFirstChildWhichIsA("BasePart")
end

-- ===== ПОИСК ПОДАРКОВ =====
local function isGiftModel(obj)
    if not obj or obj.Parent == nil then return false end
    if handledGifts[obj] then return false end
    local name = obj.Name:lower()
    return name:find("present") ~= nil
        or name:find("gift") ~= nil
        or name:find("christmas") ~= nil
        or name:find("eventbox") ~= nil
end

local function findNearestGift()
    local hrp = getRootAndHum()
    if not hrp then return nil end
    local myPos = hrp.Position

    local best, bestDist = nil, math.huge
    for _, obj in ipairs(Workspace:GetDescendants()) do
        if (obj:IsA("Model") or obj:IsA("BasePart")) and isGiftModel(obj) then
            local part = obj:IsA("BasePart") and obj or getPart(obj)
            if part then
                -- если у подарка есть Humanoid и он уже мёртв — пропускаем
                local alive = true
                if obj:IsA("Model") then
                    local ok, hum = hasAliveHumanoid(obj)
                    if hum and not ok then alive = false end
                end
                if alive and part.Transparency < 0.9 then
                    local d = (part.Position - myPos).Magnitude
                    if d < bestDist then
                        best, bestDist = { kind = "gift", model = obj, part = part }, d
                    end
                end
            end
        end
    end
    return best
end

-- ===== ПОИСК МОБОВ, ВЫЛЕЗШИХ ИЗ ПОДАРКОВ =====
local function findNearbyCandyMob()
    local hrp = getRootAndHum()
    if not hrp then return nil end
    local myPos = hrp.Position
    local center = lastGiftPos or myPos

    local best, bestDist = nil, State.MobRadius
    for _, model in ipairs(Workspace:GetDescendants()) do
        if model:IsA("Model") and not isPlayerCharacter(model) and model ~= getChar() then
            local hum = model:FindFirstChildOfClass("Humanoid")
            local root = model:FindFirstChild("HumanoidRootPart")
            if hum and root and hum.Health > 0 then
                local dFromMe = (root.Position - myPos).Magnitude
                local dFromGift = (root.Position - center).Magnitude
                -- моб должен быть либо рядом с нами, либо рядом с последним подарком
                if (dFromMe < 50 or dFromGift < 45) and dFromMe < bestDist then
                    best, bestDist = { kind = "mob", model = model, part = root }, dFromMe
                end
            end
        end
    end
    return best
end

-- ===== ЭКИПИРОВКА И АТАКА =====
local function equipWeapon()
    local char = getChar()
    if not char then return nil end
    local hum = char:FindFirstChildOfClass("Humanoid")
    if not hum then return nil end
    local current = char:FindFirstChildOfClass("Tool")
    if current then return current end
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

local function facePosition(pos)
    local hrp = getRootAndHum()
    if not hrp then return end
    local flatTarget = Vector3.new(pos.X, hrp.Position.Y, pos.Z)
    if (flatTarget - hrp.Position).Magnitude > 0.1 then
        hrp.CFrame = CFrame.lookAt(hrp.Position, flatTarget)
    end
end

local function attackTarget(target)
    if not target or not target.part or not target.part.Parent then return end
    local now = tick()
    if now - lastAttack < State.AttackDelay then return end
    lastAttack = now

    facePosition(target.part.Position)

    local tool = equipWeapon()
    if tool then
        pcall(function() tool:Activate() end)
    end

    -- Клик мыши в ЦЕНТР экрана (исправлено с 0,0)
    local cam = Workspace.CurrentCamera
    local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
    local cx, cy = math.floor(vp.X / 2), math.floor(vp.Y / 2)
    pcall(function()
        VirtualInputManager:SendMouseButtonEvent(cx, cy, 0, true, game, 1)
        VirtualInputManager:SendMouseButtonEvent(cx, cy, 0, false, game, 1)
    end)

    -- Скиллы
    for _, key in ipairs({"Z", "X", "C", "V", "F"}) do
        pcall(function()
            VirtualInputManager:SendKeyEvent(true, key, false, game)
            task.wait(0.015)
            VirtualInputManager:SendKeyEvent(false, key, false, game)
        end)
    end
end

-- ===== ПЛАВНОЕ ДВИЖЕНИЕ (БЕЗ ТП) =====
local function moveToPosition(pos, dt)
    local hrp, hum = getRootAndHum()
    if not hrp or not hum then return end

    local flat = Vector3.new(pos.X, hrp.Position.Y, pos.Z)
    local dist = (flat - hrp.Position).Magnitude
    if dist <= State.AttackRange then
        hum:MoveTo(hrp.Position) -- стоп
        return true
    end

    hum.WalkSpeed = State.Speed
    hum:MoveTo(flat)

    -- Анти-застревание
    if lastPos and (hrp.Position - lastPos).Magnitude < 0.6 then
        stuckTime = stuckTime + dt
        if stuckTime > 0.8 then
            hum.Jump = true
            stuckTime = 0
        end
    else
        stuckTime = 0
    end
    lastPos = hrp.Position
    return false
end

-- ===== ОСНОВНАЯ ЛОГИКА =====
RunService.Heartbeat:Connect(function(dt)
    if not State.Running or not State.Enabled then return end
    local hrp, hum = getRootAndHum()
    if not hrp or not hum then return end

    -- 1. Проверяем, не сломался ли текущий подарок
    if currentTarget and currentTarget.kind == "gift" then
        local m = currentTarget.model
        local gone = (not m) or (not m.Parent)
        if not gone and m:IsA("Model") then
            local ok, h = hasAliveHumanoid(m)
            if h and not ok then gone = true end
        end
        if not gone and currentTarget.part and currentTarget.part.Transparency >= 0.9 then
            gone = true
        end
        if gone then
            handledGifts[m or currentTarget.model] = true
            currentTarget = nil
            setStatus("Подарок разбит! Ищем следующий...")
        end
    elseif currentTarget and currentTarget.kind == "mob" then
        local m = currentTarget.model
        local ok, h = hasAliveHumanoid(m)
        if not m or not m.Parent or not ok then
            currentTarget = nil
        end
    end

    -- 2. Если нет цели — ищем мобов рядом, потом подарки
    if not currentTarget then
        local mob = findNearbyCandyMob()
        if mob then
            currentTarget = mob
            setStatus("Моб: " .. mob.model.Name)
        else
            local gift = findNearestGift()
            if gift then
                currentTarget = gift
                lastGiftPos = gift.part.Position
                setStatus("Идём к подарку: " .. gift.model.Name)
            else
                setStatus("Подарки не найдены. Ожидание...")
                hum:MoveTo(hrp.Position)
            end
        end
    end

    -- 3. Если есть цель — двигаемся и бьём
    if currentTarget and currentTarget.part then
        local targetPos = currentTarget.part.Position
        local arrived = moveToPosition(targetPos, dt)

        -- Если вылез моб рядом с подарком — переключаемся на него
        if currentTarget.kind == "gift" then
            local mob = findNearbyCandyMob()
            if mob then
                currentTarget = mob
                setStatus("Вылез моб: " .. mob.model.Name)
            end
        end

        if arrived then
            local label = currentTarget.kind == "gift" and "Бьём подарок: " or "Бьём моба: "
            setStatus(label .. currentTarget.model.Name)
            attackTarget(currentTarget)
        else
            setStatus((currentTarget.kind == "gift" and "Бежим к " or "Бежим к мобу ") .. currentTarget.model.Name)
        end
    end
end)

-- ===== КЛАВИШИ =====
UserInputService.InputBegan:Connect(function(input, gp)
    if gp then return end
    if input.KeyCode == Enum.KeyCode.F7 then
        State.Enabled = not State.Enabled
        setStatus(State.Enabled and "Включено" or "Выключено (F7)")
    elseif input.KeyCode == Enum.KeyCode.F9 then
        State.Running = false
        gui:Destroy()
        print("[AutoGifts] Выгружено")
    end
end)

setStatus("Загружено. F7 — вкл/выкл, F9 — выгрузить.")
print("[AutoGifts] Loaded: auto break gifts + candy mobs, no teleport.")