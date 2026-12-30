-- PandaAuth | self-written key-system UI library
-- Load: local session = loadstring(game:HttpGet("<raw-url>"))()
-- Edit CONFIG below (Product / Keys / ApiURL / GetKeyURL) and upload to GitHub raw.

local CONFIG = {
    Product = "Blox Fruits | Panda Hub",
    Version = "0020",
    GetKeyURL = "https://example.com/getkey",
    -- Локальные ключи (регистр и пробелы не важны)
    Keys = {
        "PANDA-7F3K-9QX2", "PANDA-M4T8-2ZR6", "PANDA-X9P2-5VW1", "PANDA-Q6N3-8JHD",
        "PANDA-B2C7-4LKY", "PANDA-H5W1-3NFP", "PANDA-Z8R4-6TGC", "PANDA-V3J9-7MXD",
        "PANDA-D6Y2-1KSQ", "PANDA-N9G5-8BHP", "PANDA-K4L2-6WRT", "PANDA-T7S1-9XZC",
        "PANDA-F2Q8-4VNM", "PANDA-C5X3-7BJD", "PANDA-P8K6-2HGY", "PANDA-R1Z4-5TWL",
        "PANDA-W6V9-3FNQ", "PANDA-G3M7-8XKS", "PANDA-J9D2-4CPR", "PANDA-L5B8-6ZHV",
    },
    ApiURL = nil,          -- напр. "https://flowauth.net/api/checkkey" (POST JSON: key, hwid, product)
    ApiMethod = "POST",
    Remember = true,       -- сохранять принятый ключ в файл (writefile/readfile)
    AutoLogin = true,      -- автоматически пробовать сохранённый ключ при запуске
    OnSuccess = nil,       -- function(session) ... вызывается после принятия ключа
}

local function PandaAuth(cfg)
    cfg = cfg or {}
    local Players = game:GetService("Players")
    local TweenService = game:GetService("TweenService")
    local LP = Players.LocalPlayer
    local PlayerGui = LP:WaitForChild("PlayerGui")

    local C = {
        bg = Color3.fromRGB(11, 14, 20),
        panel = Color3.fromRGB(19, 24, 34),
        panel2 = Color3.fromRGB(27, 34, 48),
        stroke = Color3.fromRGB(48, 60, 82),
        text = Color3.fromRGB(240, 244, 250),
        dim = Color3.fromRGB(150, 162, 182),
        accent = Color3.fromRGB(130, 180, 255),
        green = Color3.fromRGB(90, 220, 140),
        red = Color3.fromRGB(240, 95, 105),
    }

    local product = tostring(cfg.Product or "PandaAuth")
    local version = tostring(cfg.Version or "1.0")
    local getKeyURL = cfg.GetKeyURL
    local remember = cfg.Remember
    if remember == nil then remember = true end
    local autoLogin = cfg.AutoLogin
    if autoLogin == nil then autoLogin = true end
    local apiURL = cfg.ApiURL
    local onSuccess = cfg.OnSuccess

    -- ===== ХЕЛПЕРЫ =====
    local function normalizeKey(s)
        return (tostring(s or ""):gsub("%s+", "")):upper()
    end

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

    local function copyText(t)
        local ok = pcall(function()
            if type(setclipboard) == "function" then
                setclipboard(t)
                return
            end
            if type(toclipboard) == "function" then
                toclipboard(t)
                return
            end
            error("no clipboard function")
        end)
        return ok
    end

    -- ===== HWID =====
    local function getHWID()
        if type(gethwid) == "function" then
            local ok, v = pcall(gethwid)
            if ok and v ~= nil and tostring(v) ~= "" then return tostring(v) end
        end
        if type(syn) == "table" and type(syn.get_hwid) == "function" then
            local ok, v = pcall(syn.get_hwid)
            if ok and v ~= nil and tostring(v) ~= "" then return tostring(v) end
        end
        if type(get_hwid) == "function" then
            local ok, v = pcall(get_hwid)
            if ok and v ~= nil and tostring(v) ~= "" then return tostring(v) end
        end
        local uid = 0
        pcall(function() uid = LP.UserId end)
        local job = "0"
        pcall(function() job = tostring(game.JobId or "0") end)
        return string.format("RBLX-%d-%s", uid, string.sub(job, 1, 8))
    end
    local hwid = getHWID()

    -- ===== КЛЮЧИ =====
    local keyLookup = {}
    for _, k in ipairs(cfg.Keys or {}) do
        keyLookup[normalizeKey(k)] = true
    end

    local function fileSafe(s)
        return (tostring(s):gsub("[^%w]", "_"))
    end
    local fileName = "pandaauth_" .. fileSafe(product) .. ".txt"

    local function loadSavedKey()
        if not remember then return nil end
        if type(readfile) ~= "function" then return nil end
        local ok, data = pcall(readfile, fileName)
        if ok and type(data) == "string" then
            local k = normalizeKey(data)
            if k ~= "" then return k end
        end
        return nil
    end

    local function saveKey(k)
        if not remember then return end
        if type(writefile) ~= "function" then return end
        pcall(writefile, fileName, k)
    end

    local function responseIsOk(resp)
        if resp == true then return true end
        if type(resp) ~= "table" then return false end
        local success = resp.Success
        if success == nil then success = resp.success end
        if success == false then return false end
        local body = resp.Body
        if body == nil then body = resp.body end
        if type(body) == "string" then
            local lb = body:lower()
            if lb:find("invalid") or lb:find("incorrect") or lb:find("expired")
                or lb:find('"valid":false') or lb:find('"success":false') or lb:find("not found") then
                return false
            end
        end
        local status = resp.StatusCode
        if status == nil then status = resp.Status end
        if status == nil then status = resp.status end
        if type(status) == "number" then
            if status >= 200 and status < 300 then return true end
            return false
        end
        if success == true or resp.valid == true then return true end
        if type(body) == "string" then
            local lb = body:lower()
            if lb:find("valid") or lb:find("success") or lb:find("ok") then return true end
        end
        return false
    end

    local function httpCheck(key)
        if type(apiURL) ~= "string" or apiURL == "" then return false, "Неверный ключ" end

        local payload = { key = key, hwid = hwid, product = product }
        local jsonBody
        local okHS, HttpService = pcall(function() return game:GetService("HttpService") end)
        if okHS and HttpService then
            local okEnc, enc = pcall(function() return HttpService:JSONEncode(payload) end)
            if okEnc then jsonBody = enc end
        end
        if not jsonBody then
            local function esc(s)
                return (tostring(s):gsub('\\', '\\\\'):gsub('"', '\\"'))
            end
            jsonBody = string.format('{"key":"%s","hwid":"%s","product":"%s"}', esc(key), esc(hwid), esc(product))
        end

        local req = nil
        if type(request) == "function" then
            req = request
        elseif type(http_request) == "function" then
            req = http_request
        elseif type(syn) == "table" and type(syn.request) == "function" then
            req = syn.request
        end

        local resp
        if req then
            local okReq, r = pcall(req, {
                Url = apiURL,
                Method = cfg.ApiMethod or "POST",
                Headers = { ["Content-Type"] = "application/json" },
                Body = jsonBody,
            })
            if not okReq then
                return false, "Ошибка запроса: " .. tostring(r)
            end
            resp = r
        else
            local sep = apiURL:find("?") and "&" or "?"
            local full = apiURL .. sep .. "key=" .. key .. "&hwid=" .. hwid .. "&product=" .. product
            local okGet, body = pcall(function() return game:HttpGet(full) end)
            if not okGet then
                return false, "Ошибка запроса: " .. tostring(body)
            end
            resp = { StatusCode = 200, Body = body }
        end

        if responseIsOk(resp) then return true end
        return false, "Неверный ключ"
    end

    local function validateKey(key)
        if keyLookup[key] then return true end
        if type(apiURL) == "string" and apiURL ~= "" then
            return httpCheck(key)
        end
        return false, "Неверный ключ"
    end

    -- ===== GUI =====
    local old = PlayerGui:FindFirstChild("PandaAuth_UI")
    if old then old:Destroy() end

    local ScreenGui = mk("ScreenGui", {
        Name = "PandaAuth_UI",
        ResetOnSpawn = false,
        IgnoreGuiInset = true,
        DisplayOrder = 999,
        ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
    }, PlayerGui)

    local Win = mk("Frame", {
        Name = "Window",
        Size = UDim2.new(0, 460, 0, 424),
        Position = UDim2.new(0.5, 0, 0.5, 0),
        AnchorPoint = Vector2.new(0.5, 0.5),
        BackgroundColor3 = C.bg,
        BackgroundTransparency = 0.02,
        BorderSizePixel = 0,
        Active = true,
        Draggable = true,
        ClipsDescendants = true,
    }, ScreenGui)
    corner(Win, 12)
    stroke(Win, C.stroke, 0.4, 1)

    -- Шапка
    local Logo = mk("Frame", {
        Position = UDim2.new(0, 18, 0, 16),
        Size = UDim2.new(0, 36, 0, 36),
        BackgroundColor3 = C.panel2,
        BorderSizePixel = 0,
    }, Win)
    corner(Logo, 9)
    stroke(Logo, C.stroke, 0.5, 1)
    mk("TextLabel", {
        Size = UDim2.new(1, 0, 1, 0),
        BackgroundTransparency = 1,
        Text = "P",
        Font = Enum.Font.GothamBlack,
        TextSize = 20,
        TextColor3 = C.text,
    }, Logo)

    local Title = mk("TextLabel", {
        Position = UDim2.new(0, 64, 0, 14),
        Size = UDim2.new(1, -230, 0, 20),
        BackgroundTransparency = 1,
        Text = product,
        Font = Enum.Font.GothamBold,
        TextSize = 15,
        TextColor3 = C.text,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
    }, Win)
    mk("TextLabel", {
        Position = UDim2.new(0, 64, 0, 34),
        Size = UDim2.new(1, -230, 0, 16),
        BackgroundTransparency = 1,
        Text = "Key System  •  v" .. version,
        Font = Enum.Font.Gotham,
        TextSize = 11,
        TextColor3 = C.dim,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, Win)

    local Pill = mk("Frame", {
        Position = UDim2.new(1, -150, 0, 19),
        Size = UDim2.new(0, 132, 0, 26),
        BackgroundColor3 = C.panel2,
        BorderSizePixel = 0,
    }, Win)
    corner(Pill, 13)
    local PillDot = mk("Frame", {
        Position = UDim2.new(0, 11, 0.5, -4),
        Size = UDim2.new(0, 8, 0, 8),
        BackgroundColor3 = C.dim,
        BorderSizePixel = 0,
    }, Pill)
    corner(PillDot, 4)
    local PillText = mk("TextLabel", {
        Position = UDim2.new(0, 25, 0, 0),
        Size = UDim2.new(1, -33, 1, 0),
        BackgroundTransparency = 1,
        Text = "Не активировано",
        Font = Enum.Font.GothamMedium,
        TextSize = 10,
        TextColor3 = C.dim,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, Pill)

    -- HWID
    local HwidCard = mk("Frame", {
        Position = UDim2.new(0, 18, 0, 64),
        Size = UDim2.new(1, -36, 0, 56),
        BackgroundColor3 = C.panel,
        BackgroundTransparency = 0.08,
        BorderSizePixel = 0,
    }, Win)
    corner(HwidCard, 8)
    stroke(HwidCard, C.stroke, 0.55, 1)
    mk("TextLabel", {
        Position = UDim2.new(0, 12, 0, 7),
        Size = UDim2.new(1, -24, 0, 14),
        BackgroundTransparency = 1,
        Text = "HWID (ID устройства)",
        Font = Enum.Font.Gotham,
        TextSize = 10,
        TextColor3 = C.dim,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, HwidCard)
    mk("TextLabel", {
        Position = UDim2.new(0, 12, 0, 26),
        Size = UDim2.new(1, -108, 0, 20),
        BackgroundTransparency = 1,
        Text = hwid,
        Font = Enum.Font.GothamMedium,
        TextSize = 12,
        TextColor3 = C.text,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
    }, HwidCard)
    local CopyHwidBtn = mk("TextButton", {
        Position = UDim2.new(1, -90, 0, 15),
        Size = UDim2.new(0, 78, 0, 26),
        BackgroundColor3 = C.panel2,
        BorderSizePixel = 0,
        Text = "Копировать",
        Font = Enum.Font.GothamMedium,
        TextSize = 10,
        TextColor3 = C.accent,
        AutoButtonColor = false,
    }, HwidCard)
    corner(CopyHwidBtn, 7)
    stroke(CopyHwidBtn, C.stroke, 0.45, 1)

    -- Поле ключа
    mk("TextLabel", {
        Position = UDim2.new(0, 18, 0, 132),
        Size = UDim2.new(1, -36, 0, 16),
        BackgroundTransparency = 1,
        Text = "Лицензионный ключ",
        Font = Enum.Font.Gotham,
        TextSize = 11,
        TextColor3 = C.dim,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, Win)

    local KeyBox = mk("TextBox", {
        Position = UDim2.new(0, 18, 0, 154),
        Size = UDim2.new(1, -36, 0, 42),
        BackgroundColor3 = C.panel,
        BorderSizePixel = 0,
        Text = "",
        PlaceholderText = "XXXX-XXXX-XXXX-XXXX",
        PlaceholderColor3 = C.dim,
        ClearTextOnFocus = false,
        Font = Enum.Font.GothamMedium,
        TextSize = 14,
        TextColor3 = C.text,
        TextXAlignment = Enum.TextXAlignment.Center,
    }, Win)
    corner(KeyBox, 8)
    local keyBoxStroke = stroke(KeyBox, C.stroke, 0.3, 1)

    -- Кнопки
    local btnW = 207
    local GetKeyBtn = mk("TextButton", {
        Position = UDim2.new(0, 18, 0, 210),
        Size = UDim2.new(0, btnW, 0, 40),
        BackgroundColor3 = C.panel,
        BackgroundTransparency = 0.05,
        BorderSizePixel = 0,
        Text = "Получить ключ",
        Font = Enum.Font.GothamBold,
        TextSize = 12,
        TextColor3 = C.accent,
        AutoButtonColor = false,
    }, Win)
    corner(GetKeyBtn, 8)
    stroke(GetKeyBtn, C.accent, 0.55, 1)

    local ActivateBtn = mk("TextButton", {
        Position = UDim2.new(0, 235, 0, 210),
        Size = UDim2.new(0, btnW, 0, 40),
        BackgroundColor3 = C.accent,
        BorderSizePixel = 0,
        Text = "Активировать",
        Font = Enum.Font.GothamBold,
        TextSize = 12,
        TextColor3 = Color3.fromRGB(10, 14, 20),
        AutoButtonColor = false,
    }, Win)
    corner(ActivateBtn, 8)

    GetKeyBtn.MouseEnter:Connect(function()
        TweenService:Create(GetKeyBtn, TweenInfo.new(0.12), {BackgroundColor3 = C.panel2}):Play()
    end)
    GetKeyBtn.MouseLeave:Connect(function()
        TweenService:Create(GetKeyBtn, TweenInfo.new(0.12), {BackgroundColor3 = C.panel}):Play()
    end)
    ActivateBtn.MouseEnter:Connect(function()
        TweenService:Create(ActivateBtn, TweenInfo.new(0.12), {BackgroundColor3 = Color3.fromRGB(165, 205, 255)}):Play()
    end)
    ActivateBtn.MouseLeave:Connect(function()
        TweenService:Create(ActivateBtn, TweenInfo.new(0.12), {BackgroundColor3 = C.accent}):Play()
    end)

    -- Статус
    local Status = mk("TextLabel", {
        Position = UDim2.new(0, 18, 0, 258),
        Size = UDim2.new(1, -36, 0, 34),
        BackgroundTransparency = 1,
        Text = "",
        Font = Enum.Font.Gotham,
        TextSize = 11,
        TextColor3 = C.dim,
        TextWrapped = true,
        TextYAlignment = Enum.TextYAlignment.Top,
    }, Win)

    -- Подсказка
    local Help = mk("Frame", {
        Position = UDim2.new(0, 18, 0, 300),
        Size = UDim2.new(1, -36, 0, 106),
        BackgroundColor3 = C.panel,
        BackgroundTransparency = 0.1,
        BorderSizePixel = 0,
    }, Win)
    corner(Help, 8)
    stroke(Help, C.stroke, 0.6, 1)
    local helpLines = {
        "1.  Нажми «Получить ключ» — ссылка скопируется в буфер.",
        "2.  Введи ключ и нажми «Активировать» (или Enter).",
        "3.  После проверки окно закроется автоматически.",
    }
    for i, line in ipairs(helpLines) do
        mk("TextLabel", {
            Position = UDim2.new(0, 12, 0, 8 + (i - 1) * 18),
            Size = UDim2.new(1, -24, 0, 16),
            BackgroundTransparency = 1,
            Text = line,
            Font = Enum.Font.Gotham,
            TextSize = 11,
            TextColor3 = C.text,
            TextXAlignment = Enum.TextXAlignment.Left,
        }, Help)
    end
    mk("TextLabel", {
        Position = UDim2.new(0, 12, 0, 70),
        Size = UDim2.new(1, -24, 0, 16),
        BackgroundTransparency = 1,
        Text = "PandaAuth  •  self-written key UI  •  v1.0",
        Font = Enum.Font.Gotham,
        TextSize = 10,
        TextColor3 = C.dim,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, Help)

    -- ===== ЛОГИКА =====
    local result = nil
    local closed = false
    local busy = false
    local wrongCount = 0
    local cooldownUntil = 0
    local shaking = false

    local function setStatus(text, kind)
        Status.Text = text
        if kind == "ok" then
            Status.TextColor3 = C.green
        elseif kind == "err" then
            Status.TextColor3 = C.red
        elseif kind == "load" then
            Status.TextColor3 = C.accent
        else
            Status.TextColor3 = C.dim
        end
    end

    local function setPill(text, active)
        PillText.Text = text
        PillText.TextColor3 = active and C.green or C.dim
        TweenService:Create(PillDot, TweenInfo.new(0.15), {BackgroundColor3 = active and C.green or C.dim}):Play()
    end

    local function shake()
        if shaking then return end
        shaking = true
        local base = Win.Position
        for i = 1, 4 do
            local off = (i % 2 == 1) and 10 or -10
            TweenService:Create(Win, TweenInfo.new(0.05), {Position = base + UDim2.new(0, off, 0, 0)}):Play()
            task.wait(0.05)
        end
        TweenService:Create(Win, TweenInfo.new(0.05), {Position = base}):Play()
        shaking = false
    end

    local function finish(session)
        result = session
        setPill("Активировано", true)
        setStatus("Ключ принят ✓", "ok")
        task.wait(0.35)
        if ScreenGui then ScreenGui:Destroy() end
        if type(onSuccess) == "function" then
            pcall(onSuccess, session)
        end
    end

    local function tryActivate(silent)
        if busy or result or closed then return end
        if tick() < cooldownUntil then
            if not silent then
                setStatus(string.format("Слишком много попыток. Подожди %d сек.", math.ceil(cooldownUntil - tick())), "err")
            end
            return
        end
        local key = normalizeKey(KeyBox.Text)
        if key == "" then
            if not silent then setStatus("Введи ключ", "err") end
            return
        end
        busy = true
        ActivateBtn.Text = "Проверка..."
        setPill("Проверка...", false)
        setStatus("Проверка ключа...", "load")
        local ok, err = validateKey(key)
        busy = false
        if result or closed then return end
        ActivateBtn.Text = "Активировать"
        if ok then
            wrongCount = 0
            saveKey(key)
            finish({ Key = key, HWID = hwid, Product = product, Version = version })
        else
            setPill("Не активировано", false)
            wrongCount = wrongCount + 1
            if wrongCount >= 3 then
                wrongCount = 0
                cooldownUntil = tick() + 15
                setStatus("3 неверных ключа. Блокировка на 15 сек.", "err")
            else
                setStatus(err or "Неверный ключ", "err")
            end
            shake()
        end
    end

    CopyHwidBtn.MouseButton1Click:Connect(function()
        if copyText(hwid) then
            setStatus("HWID скопирован в буфер обмена", "ok")
        else
            setStatus("Не удалось скопировать HWID", "err")
        end
    end)

    GetKeyBtn.MouseButton1Click:Connect(function()
        if type(getKeyURL) == "string" and getKeyURL ~= "" then
            if copyText(getKeyURL) then
                setStatus("Ссылка на ключ скопирована в буфер обмена", "ok")
            else
                setStatus("Ссылка: " .. getKeyURL, "info")
            end
        else
            setStatus("GetKeyURL не настроен", "err")
        end
    end)

    ActivateBtn.MouseButton1Click:Connect(function()
        tryActivate(false)
    end)

    KeyBox.Focused:Connect(function()
        keyBoxStroke.Color = C.accent
        keyBoxStroke.Transparency = 0.1
    end)
    KeyBox.FocusLost:Connect(function(enterPressed)
        keyBoxStroke.Color = C.stroke
        keyBoxStroke.Transparency = 0.3
        if enterPressed then tryActivate(false) end
    end)

    setStatus("Введи ключ, чтобы продолжить.", "info")

    -- автологин сохранённым ключом
    local saved = loadSavedKey()
    if saved and saved ~= "" then
        KeyBox.Text = saved
        if autoLogin then
            task.spawn(function()
                task.wait(0.35)
                tryActivate(true)
            end)
        end
    end

    -- ждём активации (блокирует вызывающий поток)
    while not result and not closed do
        task.wait(0.05)
    end
    if not result then
        if ScreenGui then ScreenGui:Destroy() end
        return nil
    end
    return result
end

return PandaAuth(CONFIG)
