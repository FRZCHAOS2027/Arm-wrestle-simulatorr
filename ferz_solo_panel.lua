-- ================================
--  FERZ_SOLO PANEL v9.8
--  - Без орба
--  - Вся панель RGB
--  - Асинхронный Auto Roll (не блокирует поток)
--  - Логирование времени ответа ауры
--  - Защита от перегрузки (не спамит, если вызов ещё идёт)
-- ================================

-- Удаляем старую панель
local pguiCheck = game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui")
for _, d in ipairs(pguiCheck:GetChildren()) do
    if d.Name == "FerzSoloPanel" then d:Destroy() end
end

local Players   = game:GetService("Players")
local UIS       = game:GetService("UserInputService")
local RS        = game:GetService("ReplicatedStorage")
local Lighting  = game:GetService("Lighting")
local RunService= game:GetService("RunService")
local Stats     = game:GetService("Stats")
local Tween     = game:GetService("TweenService")
local VirtualUser = game:GetService("VirtualUser")
local player    = Players.LocalPlayer
local pgui      = player:WaitForChild("PlayerGui")

-- ==== Remotes (безопасно) ====
local SERVICES = RS:WaitForChild("Packages"):WaitForChild("Knit"):WaitForChild("Services")
local toolOnClick = SERVICES:FindFirstChild("ToolService")
toolOnClick = toolOnClick and toolOnClick:FindFirstChild("RE") and toolOnClick.RE:FindFirstChild("onClick")
local auraRoll = SERVICES:FindFirstChild("AuraService")
auraRoll = auraRoll and auraRoll:FindFirstChild("RF") and auraRoll.RF:FindFirstChild("Roll")

local eggService = SERVICES:FindFirstChild("EggService")
local eggRE, eggRF
local onOpenEgg, changeDeleteState, onVisualEgg
local setAutoHatchState, purchaseEgg

if eggService then
    eggRE = eggService:FindFirstChild("RE")
    eggRF = eggService:FindFirstChild("RF")
    onOpenEgg = eggRE and eggRE:FindFirstChild("onOpenEgg")
    changeDeleteState = eggRE and eggRE:FindFirstChild("changeDeleteState")
    onVisualEgg = eggRE and eggRE:FindFirstChild("onVisualEgg")
    setAutoHatchState = eggRF and eggRF:FindFirstChild("SetAutoHatchState")
    purchaseEgg = eggRF and eggRF:FindFirstChild("purchaseEgg")
end

-- ==== Config ====
local cfg = {
    onClick   = false,
    roll      = false,
    intervalClick = 0.1,
    intervalRoll  = 0.1,
    collapsed = false,
    maxFps = false,
    antiAfk = false,
    autoHatch = false,
    hatchInterval = 0.02,
    eggName = "Earth",
    auraCount = 0,
    bestAura = nil,
    bestChance = math.huge,
    eggsOpened = 0,
    sessionStart = tick(),
}

-- ==== THEME ====
local THEME = {
    accent = Color3.fromRGB(160, 110, 255),
    accent2 = Color3.fromRGB(90, 60, 200),
    bgTop = Color3.fromRGB(18, 16, 28),
    bgBottom = Color3.fromRGB(8, 7, 14),
    text = Color3.fromRGB(220, 220, 240),
    textDim = Color3.fromRGB(140, 140, 170),
    ok = Color3.fromRGB(80, 220, 120),
    err = Color3.fromRGB(255, 90, 90),
}

local FONTS = {
    Arcade = Enum.Font.Arcade,
    Code = Enum.Font.Code,
    Fantasy = Enum.Font.Fantasy,
    GothamBold = Enum.Font.GothamBold,
    Roboto = Enum.Font.Roboto,
}
local currentFont = "GothamBold"
local function getFont() return FONTS[currentFont] or Enum.Font.GothamBold end

-- ==== Загрузка шансов аур ====
local auraChances = {}
task.spawn(function()
    local ok, data = pcall(function()
        return require(game:GetService("ReplicatedStorage").Data.Auras)
    end)
    if ok and data and data.Auras then
        for name, info in pairs(data.Auras) do
            if type(info) == "table" and info.Chance then
                auraChances[name] = info.Chance
            end
        end
    end
end)

local function formatChance(v)
    if not v or v <= 0 then return "?" end
    local pct = v * 100
    if pct >= 1 then return string.format("%.2f%%", pct)
    elseif pct >= 0.01 then return string.format("%.4f%%", pct)
    else return "1 in " .. math.floor(1 / v + 0.5) end
end

-- ==== GUI ====
local screenGui = Instance.new("ScreenGui")
screenGui.Name = "FerzSoloPanel"
screenGui.ResetOnSpawn = false
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screenGui.Parent = pgui

-- ===== HUD (FPS/PING/Time) =====
local hud = Instance.new("Frame")
hud.Name = "FerzHUD"
hud.Size = UDim2.new(0, 150, 0, 68)
hud.Position = UDim2.new(0, 12, 0, 4)
hud.BackgroundColor3 = Color3.fromRGB(8, 7, 14)
hud.BackgroundTransparency = 0.55
hud.BorderSizePixel = 0
hud.Active = false
hud.Parent = screenGui
Instance.new("UICorner", hud).CornerRadius = UDim.new(0, 8)

local hudStroke = Instance.new("UIStroke")
hudStroke.Thickness = 1.5
hudStroke.Color = Color3.fromRGB(255, 0, 0)
hudStroke.Transparency = 0.1
hudStroke.Parent = hud

local hudLayout = Instance.new("UIListLayout")
hudLayout.Padding = UDim.new(0, 2)
hudLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
hudLayout.VerticalAlignment = Enum.VerticalAlignment.Center
hudLayout.SortOrder = Enum.SortOrder.LayoutOrder
hudLayout.Parent = hud

local function makeHudLabel(order, text)
    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1, -8, 0, 15)
    lbl.BackgroundTransparency = 1
    lbl.Text = text
    lbl.TextColor3 = Color3.fromRGB(255, 255, 255)
    lbl.Font = Enum.Font.Code
    lbl.TextSize = 11
    lbl.TextXAlignment = Enum.TextXAlignment.Center
    lbl.LayoutOrder = order
    lbl.Parent = hud
    return lbl
end

local fpsLabel   = makeHudLabel(1, "FPS: --")
local pingLabel  = makeHudLabel(2, "PING: --ms")
local timeLabel  = makeHudLabel(3, "Time: 00:00")

local rgbHue = 0
RunService.RenderStepped:Connect(function(dt)
    rgbHue = (rgbHue + dt * 0.35) % 1
    local c = Color3.fromHSV(rgbHue, 1, 1)
    hudStroke.Color = c
    for i, lbl in ipairs({fpsLabel, pingLabel, timeLabel}) do
        local hue = (rgbHue + i * 0.08) % 1
        lbl.TextColor3 = Color3.fromHSV(hue, 1, 1)
    end
end)

-- ===== BEST STATS (справа сверху) =====
local bestFrame = Instance.new("Frame")
bestFrame.Name = "FerzBestStats"
bestFrame.Size = UDim2.new(0, 180, 0, 70)
bestFrame.Position = UDim2.new(1, -190, 0, 8)
bestFrame.BackgroundColor3 = Color3.fromRGB(8, 7, 14)
bestFrame.BackgroundTransparency = 0.55
bestFrame.BorderSizePixel = 0
bestFrame.Active = false
bestFrame.Parent = screenGui
Instance.new("UICorner", bestFrame).CornerRadius = UDim.new(0, 8)

local bestStroke = Instance.new("UIStroke")
bestStroke.Thickness = 1.5
bestStroke.Color = Color3.fromRGB(255, 0, 0)
bestStroke.Transparency = 0.1
bestStroke.Parent = bestFrame

local bestLayout = Instance.new("UIListLayout")
bestLayout.Padding = UDim.new(0, 2)
bestLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
bestLayout.VerticalAlignment = Enum.VerticalAlignment.Center
bestLayout.SortOrder = Enum.SortOrder.LayoutOrder
bestLayout.Parent = bestFrame

local function makeBestLabel(order, text)
    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1, -8, 0, 18)
    lbl.BackgroundTransparency = 1
    lbl.Text = text
    lbl.TextColor3 = Color3.fromRGB(255, 255, 255)
    lbl.Font = Enum.Font.Code
    lbl.TextSize = 11
    lbl.TextXAlignment = Enum.TextXAlignment.Center
    lbl.LayoutOrder = order
    lbl.Parent = bestFrame
    return lbl
end

local bestAuraTop   = makeBestLabel(1, "Best Aura: —")
local aurasOpenedTop = makeBestLabel(2, "Auras: 0")
local eggsOpenedTop = makeBestLabel(3, "Eggs: 0")

RunService.RenderStepped:Connect(function(dt)
    local c = Color3.fromHSV(rgbHue, 1, 1)
    bestStroke.Color = c
end)

local function refreshBestStats()
    if cfg.bestAura then
        local ch = auraChances[cfg.bestAura]
        local chText = ch and (" (" .. formatChance(ch) .. ")") or ""
        bestAuraTop.Text = "Best Aura: " .. cfg.bestAura .. chText
    else
        bestAuraTop.Text = "Best Aura: —"
    end
    aurasOpenedTop.Text = "Auras: " .. cfg.auraCount
    eggsOpenedTop.Text = "Eggs: " .. cfg.eggsOpened
end
refreshBestStats()

local fpsFrames, fpsAccum = 0, 0
RunService.RenderStepped:Connect(function(dt)
    fpsFrames = fpsFrames + 1
    fpsAccum = fpsAccum + dt
    if fpsAccum >= 0.5 then
        fpsLabel.Text = "FPS: " .. math.floor(fpsFrames / fpsAccum)
        fpsFrames, fpsAccum = 0, 0
    end
end)

task.spawn(function()
    while true do
        local ping = 0
        pcall(function()
            local item = Stats.Network.ServerStatsItem["Data Ping"]
            if item then ping = math.floor(item:GetValue()) end
        end)
        pingLabel.Text = "PING: " .. ping .. "ms"
        task.wait(1)
    end
end)

task.spawn(function()
    while true do
        local elapsed = tick() - cfg.sessionStart
        timeLabel.Text = string.format("Time: %02d:%02d", math.floor(elapsed / 60), math.floor(elapsed % 60))
        task.wait(1)
    end
end)

-- Toast
local toastHolder = Instance.new("Frame")
toastHolder.Name = "ToastHolder"
toastHolder.Size = UDim2.new(0, 200, 1, -40)
toastHolder.Position = UDim2.new(1, -210, 0, 20)
toastHolder.BackgroundTransparency = 1
toastHolder.Parent = screenGui

local toastLayout = Instance.new("UIListLayout")
toastLayout.Padding = UDim.new(0, 6)
toastLayout.VerticalAlignment = Enum.VerticalAlignment.Bottom
toastLayout.SortOrder = Enum.SortOrder.LayoutOrder
toastLayout.Parent = toastHolder

local function showToast(text, color)
    local toast = Instance.new("Frame")
    toast.Size = UDim2.new(1, 0, 0, 26)
    toast.BackgroundColor3 = color or Color3.fromRGB(40, 30, 70)
    toast.BackgroundTransparency = 0.1
    toast.BorderSizePixel = 0
    toast.Parent = toastHolder
    Instance.new("UICorner", toast).CornerRadius = UDim.new(0, 8)
    local stroke = Instance.new("UIStroke")
    stroke.Color = THEME.accent
    stroke.Thickness = 1.5
    stroke.Transparency = 0.3
    stroke.Parent = toast
    local label = Instance.new("TextLabel")
    label.Size = UDim2.new(1, -10, 1, 0)
    label.Position = UDim2.new(0, 5, 0, 0)
    label.BackgroundTransparency = 1
    label.Text = text
    label.TextColor3 = Color3.fromRGB(255, 255, 255)
    label.Font = getFont()
    label.TextSize = 10
    label.TextXAlignment = Enum.TextXAlignment.Left
    label.Parent = toast
    task.delay(2.5, function() toast:Destroy() end)
end

local function makeDraggable(guiObject, dragHandle)
    dragHandle = dragHandle or guiObject
    local dragging, dragStart, startPos = false, nil, nil
    dragHandle.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = input.Position
            startPos = guiObject.Position
            input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then dragging = false end
            end)
        end
    end)
    UIS.InputChanged:Connect(function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            local delta = input.Position - dragStart
            guiObject.Position = UDim2.new(
                startPos.X.Scale, startPos.X.Offset + delta.X,
                startPos.Y.Scale, startPos.Y.Offset + delta.Y
            )
        end
    end)
end

-- Панель
local panel = Instance.new("Frame")
panel.Name = "Panel"
panel.Size = UDim2.new(0, 380, 0, 250)
panel.Position = UDim2.new(0.5, -190, 0.5, -125)
panel.BackgroundColor3 = Color3.fromRGB(14, 12, 24)
panel.BackgroundTransparency = 0.04
panel.BorderSizePixel = 0
panel.Active = true
panel.Parent = screenGui
Instance.new("UICorner", panel).CornerRadius = UDim.new(0, 16)

local panelStroke = Instance.new("UIStroke")
panelStroke.Color = THEME.accent
panelStroke.Thickness = 2
panelStroke.Transparency = 0.15
panelStroke.Parent = panel

local panelGlow = Instance.new("UIStroke")
panelGlow.Color = Color3.fromRGB(120, 80, 220)
panelGlow.Thickness = 4
panelGlow.Transparency = 0.7
panelGlow.Parent = panel

local panelGrad = Instance.new("UIGradient")
panelGrad.Color = ColorSequence.new{
    ColorSequenceKeypoint.new(0, Color3.fromRGB(22, 18, 38)),
    ColorSequenceKeypoint.new(0.5, Color3.fromRGB(14, 12, 24)),
    ColorSequenceKeypoint.new(1, Color3.fromRGB(8, 6, 16)),
}
panelGrad.Rotation = 90
panelGrad.Parent = panel

-- ===== RGB для всей панели =====
local strokeHue = 0
task.spawn(function()
    while true do
        task.wait(0.1)
        strokeHue = (strokeHue + 0.01) % 1
        local color = Color3.fromHSV(strokeHue, 1, 1)
        panelStroke.Color = color
        panelGlow.Color = color
        if headerTitle then headerTitle.TextColor3 = color end
        panel.BackgroundColor3 = Color3.fromHSV(strokeHue, 0.25, 0.12)
        for _, tab in pairs(tabButtons) do
            local s = tab:FindFirstChildOfClass("UIStroke")
            if s then s.Color = color end
            if tab == tabButtons[activeTab] then
                tab.BackgroundColor3 = Color3.fromHSV(strokeHue, 0.6, 0.4)
            end
        end
        for _, btn in ipairs(mainContent:GetDescendants()) do
            if btn:IsA("TextButton") then
                local s = btn:FindFirstChildOfClass("UIStroke")
                if s then s.Color = color end
            end
        end
    end
end)

-- Частицы
local particles = Instance.new("ParticleEmitter")
particles.Texture = "rbxassetid://243660364"
particles.Size = NumberSequence.new({NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 0)})
particles.Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1)})
particles.Lifetime = NumberRange.new(1.5, 2.5)
particles.Rate = 12
particles.Speed = NumberRange.new(6, 12)
particles.SpreadAngle = Vector2.new(180, 180)
particles.Color = ColorSequence.new(Color3.fromRGB(180, 120, 255))
particles.Parent = panel

local header = Instance.new("Frame")
header.Name = "Header"
header.Size = UDim2.new(1, 0, 0, 30)
header.BackgroundColor3 = Color3.fromRGB(28, 26, 44)
header.BorderSizePixel = 0
header.Parent = panel
Instance.new("UICorner", header).CornerRadius = UDim.new(0, 14)

local headerTitle = Instance.new("TextLabel")
headerTitle.Size = UDim2.new(1, -40, 1, 0)
headerTitle.Position = UDim2.new(0, 10, 0, 0)
headerTitle.BackgroundTransparency = 1
headerTitle.Text = "★ FERZ_SOLO PANEL"
headerTitle.TextColor3 = THEME.accent
headerTitle.Font = getFont()
headerTitle.TextSize = 14
headerTitle.TextXAlignment = Enum.TextXAlignment.Left
headerTitle.Parent = header

local collapseBtn = Instance.new("TextButton")
collapseBtn.Size = UDim2.new(0, 26, 0, 26)
collapseBtn.Position = UDim2.new(1, -32, 0, 2)
collapseBtn.BackgroundColor3 = Color3.fromRGB(50, 40, 80)
collapseBtn.Text = "−"
collapseBtn.TextColor3 = THEME.accent
collapseBtn.Font = getFont()
collapseBtn.TextSize = 16
collapseBtn.BorderSizePixel = 0
collapseBtn.AutoButtonColor = false
collapseBtn.Parent = header
Instance.new("UICorner", collapseBtn).CornerRadius = UDim.new(0, 6)

-- Tabs
local tabBar = Instance.new("Frame")
tabBar.Size = UDim2.new(1, -16, 0, 24)
tabBar.Position = UDim2.new(0, 8, 0, 34)
tabBar.BackgroundTransparency = 1
tabBar.Parent = panel

local tabButtons = {}
local activeTab = "main"

local function setTabActive(name)
    activeTab = name
    for n, btn in pairs(tabButtons) do
        if n == name then
            btn.BackgroundColor3 = THEME.accent2
            btn.TextColor3 = Color3.fromRGB(255, 255, 255)
        else
            btn.BackgroundColor3 = Color3.fromRGB(28, 26, 44)
            btn.TextColor3 = THEME.textDim
        end
    end
end

local function makeTab(labelText, name, order)
    local tab = Instance.new("TextButton")
    tab.Size = UDim2.new(0, 88, 0, 24)
    tab.Position = UDim2.new(0, (order - 1) * 90, 0, 0)
    tab.BackgroundColor3 = Color3.fromRGB(28, 26, 44)
    tab.Text = labelText
    tab.TextColor3 = THEME.textDim
    tab.Font = getFont()
    tab.TextSize = 10
    tab.BorderSizePixel = 0
    tab.AutoButtonColor = false
    tab.Parent = tabBar
    Instance.new("UICorner", tab).CornerRadius = UDim.new(0, 6)
    local s = Instance.new("UIStroke")
    s.Color = THEME.accent
    s.Thickness = 1
    s.Transparency = 0.6
    s.Parent = tab
    tabButtons[name] = tab
    return tab
end

local tabMain = makeTab("⚡ Main", "main", 1)
local tabLog = makeTab("📜 Log", "log", 2)
local tabOpt = makeTab("⚙ Optimize", "opt", 3)
local tabEgg = makeTab("🥚 Eggs", "egg", 4)

-- Main
local mainContent = Instance.new("Frame")
mainContent.Size = UDim2.new(1, -16, 1, -66)
mainContent.Position = UDim2.new(0, 8, 0, 62)
mainContent.BackgroundTransparency = 1
mainContent.Parent = panel

local function makeIntervalRow(labelText, key, yPos)
    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1, 0, 0, 16)
    lbl.Position = UDim2.new(0, 0, 0, yPos)
    lbl.BackgroundTransparency = 1
    lbl.Text = string.format("%s: %.2f sec", labelText, cfg[key])
    lbl.TextColor3 = THEME.text
    lbl.Font = getFont()
    lbl.TextSize = 11
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.Parent = mainContent

    local minus = Instance.new("TextButton")
    minus.Size = UDim2.new(0, 36, 0, 22)
    minus.Position = UDim2.new(0, 0, 0, yPos + 18)
    minus.BackgroundColor3 = Color3.fromRGB(28, 26, 44)
    minus.Text = "−"
    minus.TextColor3 = THEME.accent
    minus.Font = getFont()
    minus.TextSize = 14
    minus.BorderSizePixel = 0
    minus.Parent = mainContent
    Instance.new("UICorner", minus).CornerRadius = UDim.new(0, 6)

    local plus = Instance.new("TextButton")
    plus.Size = UDim2.new(0, 36, 0, 22)
    plus.Position = UDim2.new(0, 42, 0, yPos + 18)
    plus.BackgroundColor3 = Color3.fromRGB(28, 26, 44)
    plus.Text = "+"
    plus.TextColor3 = THEME.accent
    plus.Font = getFont()
    plus.TextSize = 14
    plus.BorderSizePixel = 0
    plus.Parent = mainContent
    Instance.new("UICorner", plus).CornerRadius = UDim.new(0, 6)

    local function refresh()
        lbl.Text = string.format("%s: %.2f sec", labelText, cfg[key])
    end
    minus.MouseButton1Click:Connect(function()
        cfg[key] = math.max(0.01, cfg[key] - 0.01)
        refresh()
    end)
    plus.MouseButton1Click:Connect(function()
        cfg[key] = math.min(10, cfg[key] + 0.01)
        refresh()
    end)
    refresh()
end

makeIntervalRow("Click interval", "intervalClick", 0)
makeIntervalRow("Roll interval", "intervalRoll", 46)

-- addLog
local logs = {}
local logCounter = 0
local logContent

local function addLog(text, color)
    local t = os.date("%H:%M:%S")
    local line = string.format("[%s] %s", t, text)
    table.insert(logs, 1, {text = line, color = color or THEME.text})
    if #logs > 60 then table.remove(logs) end

    for _, c in ipairs(logContent:GetChildren()) do
        if c:IsA("TextLabel") then c:Destroy() end
    end
    logCounter = 0
    for _, entry in ipairs(logs) do
        logCounter = logCounter + 1
        local lbl = Instance.new("TextLabel")
        lbl.Size = UDim2.new(1, -4, 0, 14)
        lbl.BackgroundTransparency = 1
        lbl.Text = entry.text
        lbl.TextColor3 = entry.color
        lbl.Font = getFont()
        lbl.TextSize = 10
        lbl.TextXAlignment = Enum.TextXAlignment.Left
        lbl.LayoutOrder = logCounter
        lbl.Parent = logContent
    end
    logContent.CanvasPosition = Vector2.new(0, 0)
end

-- Toggle-кнопки
local toggleButtons = {}

local function makeToggleButton(parent, labelText, key, xPos, yPos, width, onChanged)
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(0, width, 0, 24)
    btn.Position = UDim2.new(0, xPos, 0, yPos)
    btn.BackgroundColor3 = Color3.fromRGB(28, 26, 44)
    btn.TextColor3 = Color3.fromRGB(255, 255, 255)
    btn.Font = getFont()
    btn.TextSize = 10
    btn.BorderSizePixel = 0
    btn.AutoButtonColor = false
    btn.Parent = parent
    Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 8)
    local stroke = Instance.new("UIStroke")
    stroke.Color = THEME.accent
    stroke.Thickness = 1
    stroke.Transparency = 0.6
    stroke.Parent = btn
    local function refresh()
        btn.Text = labelText .. ": " .. (cfg[key] and "ON" or "OFF")
        if cfg[key] then
            btn.BackgroundColor3 = Color3.fromRGB(50, 120, 70)
            stroke.Color = Color3.fromRGB(100, 220, 130)
        else
            btn.BackgroundColor3 = Color3.fromRGB(28, 26, 44)
            stroke.Color = THEME.accent
        end
    end
    btn.MouseButton1Click:Connect(function()
        cfg[key] = not cfg[key]
        refresh()
        if onChanged then onChanged(cfg[key]) end
    end)
    refresh()
    table.insert(toggleButtons, {key = key, refresh = refresh, btn = btn})
    return btn
end

makeToggleButton(mainContent, "⚡ Auto onClick", "onClick", 0, 100, 175)
makeToggleButton(mainContent, "🎲 Auto Roll", "roll", 181, 100, 175)

local stopBtn = Instance.new("TextButton")
stopBtn.Size = UDim2.new(1, 0, 0, 30)
stopBtn.Position = UDim2.new(0, 0, 0, 138)
stopBtn.BackgroundColor3 = Color3.fromRGB(160, 40, 40)
stopBtn.Text = "⛔ STOP ALL"
stopBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
stopBtn.Font = getFont()
stopBtn.TextSize = 12
stopBtn.BorderSizePixel = 0
stopBtn.AutoButtonColor = false
stopBtn.Parent = mainContent
Instance.new("UICorner", stopBtn).CornerRadius = UDim.new(0, 8)
local stopStroke = Instance.new("UIStroke")
stopStroke.Color = Color3.fromRGB(255, 90, 90)
stopStroke.Thickness = 1.5
stopStroke.Parent = stopBtn

local function resetMainToggles()
    for _, info in ipairs(toggleButtons) do
        if info.key == "onClick" or info.key == "roll" then
            cfg[info.key] = false
            if info.refresh then info.refresh() end
        end
    end
end

stopBtn.MouseButton1Click:Connect(function()
    resetMainToggles()
    addLog("⛔ STOP ALL", THEME.err)
end)

-- Log
logContent = Instance.new("ScrollingFrame")
logContent.Size = UDim2.new(1, -16, 1, -66)
logContent.Position = UDim2.new(0, 8, 0, 62)
logContent.BackgroundTransparency = 1
logContent.BorderSizePixel = 0
logContent.ScrollBarThickness = 3
logContent.ScrollBarImageColor3 = THEME.accent
logContent.CanvasSize = UDim2.new(0, 0, 0, 0)
logContent.AutomaticCanvasSize = Enum.AutomaticSize.Y
logContent.Visible = false
logContent.Parent = panel

local logLayout = Instance.new("UIListLayout")
logLayout.Padding = UDim.new(0, 2)
logLayout.SortOrder = Enum.SortOrder.LayoutOrder
logLayout.Parent = logContent

-- ===== OPTIMIZE =====
local optContent = Instance.new("Frame")
optContent.Size = UDim2.new(1, -16, 1, -66)
optContent.Position = UDim2.new(0, 8, 0, 62)
optContent.BackgroundColor3 = Color3.fromRGB(10, 8, 16)
optContent.BackgroundTransparency = 0.25
optContent.Visible = false
optContent.Parent = panel
Instance.new("UICorner", optContent).CornerRadius = UDim.new(0, 8)

local saved = { lighting = {}, parts = {}, effects = {}, textures = {}, quality = nil }

local function applyLowGraphics(on)
    if on then
        saved.lighting = {
            GlobalShadows = Lighting.GlobalShadows,
            FogEnd = Lighting.FogEnd,
            Brightness = Lighting.Brightness,
            EnvironmentDiffuseScale = Lighting.EnvironmentDiffuseScale,
            EnvironmentSpecularScale = Lighting.EnvironmentSpecularScale,
        }
        Lighting.GlobalShadows = false
        Lighting.FogEnd = 100000
        Lighting.Brightness = 2
        Lighting.EnvironmentDiffuseScale = 0
        Lighting.EnvironmentSpecularScale = 0
    else
        for k, v in pairs(saved.lighting) do Lighting[k] = v end
        saved.lighting = {}
    end
end

local EFFECT_CLASSES = {
    "ParticleEmitter", "Trail", "Beam", "Smoke", "Fire", "Sparkles",
    "PointLight", "SpotLight", "SurfaceLight",
}

local function scanAndToggleEffects(on)
    if on then
        for _, desc in ipairs(workspace:GetDescendants()) do
            for _, cls in ipairs(EFFECT_CLASSES) do
                if desc:IsA(cls) then
                    if desc.Enabled then
                        table.insert(saved.effects, {obj = desc, wasEnabled = true})
                        desc.Enabled = false
                    end
                    break
                end
            end
        end
    else
        for _, e in ipairs(saved.effects) do
            if e.obj and e.obj.Parent then e.obj.Enabled = e.wasEnabled end
        end
        saved.effects = {}
    end
end

local function scanAndToggleShadows(on)
    if on then
        for _, desc in ipairs(workspace:GetDescendants()) do
            if desc:IsA("BasePart") and desc.CastShadow then
                table.insert(saved.parts, {part = desc, castShadow = true})
                desc.CastShadow = false
            end
        end
    else
        for _, p in ipairs(saved.parts) do
            if p.part and p.part.Parent then p.part.CastShadow = p.castShadow end
        end
        saved.parts = {}
    end
end

local function scanAndToggleTextures(on)
    if on then
        for _, desc in ipairs(workspace:GetDescendants()) do
            if desc:IsA("Decal") or desc:IsA("Texture") then
                if desc.Transparency < 1 then
                    table.insert(saved.textures, {obj = desc, tr = desc.Transparency})
                    desc.Transparency = 1
                end
            end
        end
    else
        for _, t in ipairs(saved.textures) do
            if t.obj and t.obj.Parent then t.obj.Transparency = t.tr end
        end
        saved.textures = {}
    end
end

local function scanAndToggleOthersFX(on)
    if on then
        for _, plr in ipairs(Players:GetPlayers()) do
            if plr ~= player and plr.Character then
                for _, desc in ipairs(plr.Character:GetDescendants()) do
                    for _, cls in ipairs(EFFECT_CLASSES) do
                        if desc:IsA(cls) then
                            if desc.Enabled then
                                table.insert(saved.effects, {obj = desc, wasEnabled = true})
                                desc.Enabled = false
                            end
                            break
                        end
                    end
                end
            end
        end
    else
        for i = #saved.effects, 1, -1 do
            local e = saved.effects[i]
            if e.obj and e.obj.Parent then e.obj.Enabled = e.wasEnabled end
            table.remove(saved.effects, i)
        end
    end
end

local function applyQualityLow(on)
    local ok, Settings = pcall(function() return UserSettings() end)
    if not ok or not Settings then return end
    if on then
        saved.quality = Settings.Rendering.QualityLevel
        Settings.Rendering.QualityLevel = 1
    else
        if saved.quality then Settings.Rendering.QualityLevel = saved.quality end
    end
end

local maxFpsBtn, maxFpsStroke
local function refreshMaxFpsBtn()
    if not maxFpsBtn then return end
    maxFpsBtn.Text = "🔥 Max FPS: " .. (cfg.maxFps and "ON" or "OFF")
    maxFpsBtn.BackgroundColor3 = Color3.fromRGB(28, 26, 44)
    maxFpsStroke.Color = THEME.accent
end

local function setMaxFps(on)
    cfg.maxFps = on
    if on then
        applyLowGraphics(true)
        scanAndToggleEffects(true)
        scanAndToggleShadows(true)
        scanAndToggleTextures(true)
        scanAndToggleOthersFX(true)
        applyQualityLow(true)
        addLog("🔥 Max FPS: ON", THEME.ok)
    else
        applyLowGraphics(false)
        scanAndToggleEffects(false)
        scanAndToggleShadows(false)
        scanAndToggleTextures(false)
        scanAndToggleOthersFX(false)
        applyQualityLow(false)
        addLog("🔥 Max FPS: OFF", THEME.err)
    end
    refreshMaxFpsBtn()
end

maxFpsBtn = Instance.new("TextButton")
maxFpsBtn.Size = UDim2.new(1, 0, 0, 34)
maxFpsBtn.Position = UDim2.new(0, 0, 0, 0)
maxFpsBtn.BackgroundColor3 = Color3.fromRGB(28, 26, 44)
maxFpsBtn.Text = "🔥 Max FPS: OFF"
maxFpsBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
maxFpsBtn.Font = getFont()
maxFpsBtn.TextSize = 13
maxFpsBtn.BorderSizePixel = 0
maxFpsBtn.AutoButtonColor = false
maxFpsBtn.Parent = optContent
Instance.new("UICorner", maxFpsBtn).CornerRadius = UDim.new(0, 8)
maxFpsStroke = Instance.new("UIStroke")
maxFpsStroke.Color = THEME.accent
maxFpsStroke.Thickness = 1.5
maxFpsStroke.Transparency = 0.3
maxFpsStroke.Parent = maxFpsBtn

maxFpsBtn.MouseButton1Click:Connect(function()
    setMaxFps(not cfg.maxFps)
end)

-- Anti-AFK
local antiAfkBtn = Instance.new("TextButton")
antiAfkBtn.Size = UDim2.new(1, 0, 0, 34)
antiAfkBtn.Position = UDim2.new(0, 0, 0, 40)
antiAfkBtn.BackgroundColor3 = Color3.fromRGB(28, 26, 44)
antiAfkBtn.Text = "🛡 Anti-AFK: OFF"
antiAfkBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
antiAfkBtn.Font = getFont()
antiAfkBtn.TextSize = 13
antiAfkBtn.BorderSizePixel = 0
antiAfkBtn.AutoButtonColor = false
antiAfkBtn.Parent = optContent
Instance.new("UICorner", antiAfkBtn).CornerRadius = UDim.new(0, 8)
local antiAfkStroke = Instance.new("UIStroke")
antiAfkStroke.Color = THEME.accent
antiAfkStroke.Thickness = 1.5
antiAfkStroke.Transparency = 0.3
antiAfkStroke.Parent = antiAfkBtn

local antiAfkConn = nil
local function refreshAntiAfkBtn()
    antiAfkBtn.Text = "🛡 Anti-AFK: " .. (cfg.antiAfk and "ON" or "OFF")
    antiAfkBtn.BackgroundColor3 = Color3.fromRGB(28, 26, 44)
    antiAfkStroke.Color = THEME.accent
end

antiAfkBtn.MouseButton1Click:Connect(function()
    cfg.antiAfk = not cfg.antiAfk
    refreshAntiAfkBtn()
    if cfg.antiAfk then
        antiAfkConn = player.Idled:Connect(function()
            VirtualUser:CaptureController()
            VirtualUser:ClickButton2(Vector2.new())
        end)
        addLog("🛡 Anti-AFK: ON", THEME.ok)
    else
        if antiAfkConn then antiAfkConn:Disconnect(); antiAfkConn = nil end
        addLog("🛡 Anti-AFK: OFF", THEME.err)
    end
end)

local restoreBtn = Instance.new("TextButton")
restoreBtn.Size = UDim2.new(1, 0, 0, 30)
restoreBtn.Position = UDim2.new(0, 0, 0, 82)
restoreBtn.BackgroundColor3 = Color3.fromRGB(160, 120, 40)
restoreBtn.Text = "♻ Restore All"
restoreBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
restoreBtn.Font = getFont()
restoreBtn.TextSize = 12
restoreBtn.BorderSizePixel = 0
restoreBtn.AutoButtonColor = false
restoreBtn.Parent = optContent
Instance.new("UICorner", restoreBtn).CornerRadius = UDim.new(0, 8)
local restoreStroke = Instance.new("UIStroke")
restoreStroke.Color = Color3.fromRGB(255, 200, 90)
restoreStroke.Thickness = 1.5
restoreStroke.Parent = restoreBtn

restoreBtn.MouseButton1Click:Connect(function()
    cfg.maxFps = false
    cfg.antiAfk = false
    if antiAfkConn then antiAfkConn:Disconnect(); antiAfkConn = nil end
    refreshMaxFpsBtn()
    refreshAntiAfkBtn()
    applyLowGraphics(false)
    scanAndToggleEffects(false)
    scanAndToggleShadows(false)
    scanAndToggleTextures(false)
    scanAndToggleOthersFX(false)
    applyQualityLow(false)
    addLog("♻ Restore All", THEME.ok)
end)

-- ===== EGGS =====
local eggContent = Instance.new("Frame")
eggContent.Size = UDim2.new(1, -16, 1, -66)
eggContent.Position = UDim2.new(0, 8, 0, 62)
eggContent.BackgroundColor3 = Color3.fromRGB(10, 8, 16)
eggContent.BackgroundTransparency = 0.25
eggContent.Visible = false
eggContent.Parent = panel
Instance.new("UICorner", eggContent).CornerRadius = UDim.new(0, 8)

local eggCounter = Instance.new("TextLabel")
eggCounter.Size = UDim2.new(1, 0, 0, 20)
eggCounter.Position = UDim2.new(0, 0, 0, 0)
eggCounter.BackgroundTransparency = 1
eggCounter.Text = "Eggs: 0"
eggCounter.TextColor3 = THEME.accent
eggCounter.Font = getFont()
eggCounter.TextSize = 12
eggCounter.TextXAlignment = Enum.TextXAlignment.Left
eggCounter.Parent = eggContent

local hatchedCount = 0

local EGG_LIST = {
    { name = "Earth",            label = "Earth",            price = "1 🏆" },
    { name = "Camo",             label = "Camo",             price = "3.6ocdc" },
    { name = "Airfield",         label = "Airfield",         price = "5.5ocdc" },
    { name = "ElfWorkshopMapEgg", label = "Elf Workshop Map Egg", price = "150 🍭" },
    { name = "Sugarplum",        label = "Sugarplum Winter Wilderness Egg", price = "150 🍭" },
}

cfg.eggName = EGG_LIST[1].name

local eggDropdown = Instance.new("TextButton")
eggDropdown.Size = UDim2.new(1, 0, 0, 26)
eggDropdown.Position = UDim2.new(0, 0, 0, 24)
eggDropdown.BackgroundColor3 = Color3.fromRGB(28, 26, 44)
eggDropdown.Text = string.format("Egg: %s (%s) ▼", EGG_LIST[1].label, EGG_LIST[1].price)
eggDropdown.TextColor3 = Color3.fromRGB(255, 255, 255)
eggDropdown.Font = getFont()
eggDropdown.TextSize = 10
eggDropdown.TextXAlignment = Enum.TextXAlignment.Left
eggDropdown.BorderSizePixel = 0
eggDropdown.AutoButtonColor = false
eggDropdown.Parent = eggContent
Instance.new("UICorner", eggDropdown).CornerRadius = UDim.new(0, 6)
local eggDropdownStroke = Instance.new("UIStroke")
eggDropdownStroke.Color = THEME.accent
eggDropdownStroke.Thickness = 1.5
eggDropdownStroke.Parent = eggDropdown

local eggList = Instance.new("ScrollingFrame")
eggList.Size = UDim2.new(1, 0, 0, 0)
eggList.Position = UDim2.new(0, 0, 0, 52)
eggList.BackgroundColor3 = Color3.fromRGB(14, 12, 22)
eggList.BackgroundTransparency = 0.1
eggList.BorderSizePixel = 0
eggList.ScrollBarThickness = 3
eggList.ScrollBarImageColor3 = THEME.accent
eggList.CanvasSize = UDim2.new(0, 0, 0, 0)
eggList.AutomaticCanvasSize = Enum.AutomaticSize.Y
eggList.Visible = false
eggList.ZIndex = 10
eggList.Parent = eggContent
Instance.new("UICorner", eggList).CornerRadius = UDim.new(0, 6)

local eggListLayout = Instance.new("UIListLayout")
eggListLayout.Padding = UDim.new(0, 2)
eggListLayout.SortOrder = Enum.SortOrder.LayoutOrder
eggListLayout.Parent = eggList

local function rebuildEggList()
    for _, c in ipairs(eggList:GetChildren()) do
        if c:IsA("TextButton") then c:Destroy() end
    end
    for i, egg in ipairs(EGG_LIST) do
        local btn = Instance.new("TextButton")
        btn.Size = UDim2.new(1, -4, 0, 22)
        btn.BackgroundColor3 = Color3.fromRGB(28, 26, 44)
        btn.Text = string.format("%s (%s)", egg.label, egg.price)
        btn.TextColor3 = Color3.fromRGB(255, 255, 255)
        btn.Font = getFont()
        btn.TextSize = 10
        btn.BorderSizePixel = 0
        btn.AutoButtonColor = false
        btn.Parent = eggList
        btn.LayoutOrder = i
        btn.MouseButton1Click:Connect(function()
            cfg.eggName = egg.name
            eggDropdown.Text = string.format("Egg: %s (%s) ▼", egg.label, egg.price)
            eggList.Visible = false
            eggList.Size = UDim2.new(1, 0, 0, 0)
            addLog("🥚 Egg selected: " .. egg.label .. " (" .. egg.price .. ")", THEME.ok)
        end)
    end
    eggList.Size = UDim2.new(1, 0, 0, math.min(#EGG_LIST * 24 + 4, 140))
end

eggDropdown.MouseButton1Click:Connect(function()
    if eggList.Visible then
        eggList.Visible = false
        eggList.Size = UDim2.new(1, 0, 0, 0)
    else
        rebuildEggList()
        eggList.Visible = true
    end
end)

local autoHatchBtn = Instance.new("TextButton")
autoHatchBtn.Size = UDim2.new(1, 0, 0, 34)
autoHatchBtn.Position = UDim2.new(0, 0, 0, 56)
autoHatchBtn.BackgroundColor3 = Color3.fromRGB(28, 26, 44)
autoHatchBtn.Text = "🥚 Auto Hatch: OFF"
autoHatchBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
autoHatchBtn.Font = getFont()
autoHatchBtn.TextSize = 13
autoHatchBtn.BorderSizePixel = 0
autoHatchBtn.AutoButtonColor = false
autoHatchBtn.Parent = eggContent
Instance.new("UICorner", autoHatchBtn).CornerRadius = UDim.new(0, 8)
local autoHatchStroke = Instance.new("UIStroke")
autoHatchStroke.Color = THEME.accent
autoHatchStroke.Thickness = 1.5
autoHatchStroke.Transparency = 0.3
autoHatchStroke.Parent = autoHatchBtn

local function refreshAutoHatchBtn()
    autoHatchBtn.Text = "🥚 Auto Hatch: " .. (cfg.autoHatch and "ON" or "OFF")
    autoHatchBtn.BackgroundColor3 = Color3.fromRGB(28, 26, 44)
    autoHatchStroke.Color = THEME.accent
end
refreshAutoHatchBtn()

autoHatchBtn.MouseButton1Click:Connect(function()
    cfg.autoHatch = not cfg.autoHatch
    refreshAutoHatchBtn()
    if setAutoHatchState then
        pcall(function()
            setAutoHatchState:InvokeServer(cfg.autoHatch)
        end)
    end
    addLog("🥚 Auto Hatch: " .. (cfg.autoHatch and "ON" or "OFF"), cfg.autoHatch and THEME.ok or THEME.err)
end)

local hatchIntLbl = Instance.new("TextLabel")
hatchIntLbl.Size = UDim2.new(1, 0, 0, 16)
hatchIntLbl.Position = UDim2.new(0, 0, 0, 100)
hatchIntLbl.BackgroundTransparency = 1
hatchIntLbl.Text = string.format("Hatch interval: %.2f sec", cfg.hatchInterval)
hatchIntLbl.TextColor3 = THEME.text
hatchIntLbl.Font = getFont()
hatchIntLbl.TextSize = 10
hatchIntLbl.TextXAlignment = Enum.TextXAlignment.Left
hatchIntLbl.Parent = eggContent

local hatchMinus = Instance.new("TextButton")
hatchMinus.Size = UDim2.new(0, 30, 0, 20)
hatchMinus.Position = UDim2.new(0, 0, 0, 118)
hatchMinus.BackgroundColor3 = Color3.fromRGB(28, 26, 44)
hatchMinus.Text = "−"
hatchMinus.TextColor3 = THEME.accent
hatchMinus.Font = getFont()
hatchMinus.TextSize = 13
hatchMinus.BorderSizePixel = 0
hatchMinus.Parent = eggContent
Instance.new("UICorner", hatchMinus).CornerRadius = UDim.new(0, 5)

local hatchPlus = Instance.new("TextButton")
hatchPlus.Size = UDim2.new(0, 30, 0, 20)
hatchPlus.Position = UDim2.new(0, 36, 0, 118)
hatchPlus.BackgroundColor3 = Color3.fromRGB(28, 26, 44)
hatchPlus.Text = "+"
hatchPlus.TextColor3 = THEME.accent
hatchPlus.Font = getFont()
hatchPlus.TextSize = 13
hatchPlus.BorderSizePixel = 0
hatchPlus.Parent = eggContent
Instance.new("UICorner", hatchPlus).CornerRadius = UDim.new(0, 5)

local function refreshHatchInt()
    hatchIntLbl.Text = string.format("Hatch interval: %.2f sec", cfg.hatchInterval)
end
hatchMinus.MouseButton1Click:Connect(function()
    cfg.hatchInterval = math.max(0.01, cfg.hatchInterval - 0.01)
    refreshHatchInt()
end)
hatchPlus.MouseButton1Click:Connect(function()
    cfg.hatchInterval = math.min(5, cfg.hatchInterval + 0.01)
    refreshHatchInt()
end)
refreshHatchInt()

-- ==== АВТО-ХАТЧ + АСИНХРОННЫЙ СЧЁТЧИК v9.8 ====
local hatchBusy = false
task.spawn(function()
    while true do
        task.wait(cfg.hatchInterval)
        if cfg.autoHatch and purchaseEgg and not hatchBusy then
            hatchBusy = true
            task.spawn(function()
                local ok, res = pcall(function()
                    return purchaseEgg:InvokeServer(cfg.eggName, nil, nil, false, nil, true, nil)
                end)

                if ok and res then
                    local isCooldown = false
                    if type(res) == "string" and res == "Cooldown" then
                        isCooldown = true
                    elseif type(res) == "table" and res[1] == "Cooldown" then
                        isCooldown = true
                    end

                    if not isCooldown then
                        local totalOpened = 0
                        local lastPet = "?"

                        if type(res) == "table" then
                            for i, item in ipairs(res) do
                                if item ~= "Cooldown" then
                                    totalOpened = totalOpened + 1
                                    if type(item) == "table" then
                                        lastPet = tostring(item[1] or "?")
                                    elseif type(item) == "string" then
                                        lastPet = item
                                    end
                                end
                            end
                        elseif type(res) == "string" then
                            totalOpened = 1
                            lastPet = res
                        end

                        if totalOpened > 0 then
                            cfg.eggsOpened = cfg.eggsOpened + totalOpened
                            eggCounter.Text = "Eggs: " .. cfg.eggsOpened
                            refreshBestStats()
                            addLog("🥚 " .. lastPet .. " x" .. totalOpened, THEME.ok)
                        end
                    end
                end

                hatchBusy = false
            end)
        end
    end
end)

-- ===== showTab =====
local function showTab(which)
    mainContent.Visible = false
    logContent.Visible = false
    optContent.Visible = false
    eggContent.Visible = false
    if which == "main" then mainContent.Visible = true
    elseif which == "log" then logContent.Visible = true
    elseif which == "opt" then optContent.Visible = true
    elseif which == "egg" then eggContent.Visible = true
    end
end

tabMain.MouseButton1Click:Connect(function() setTabActive("main"); showTab("main") end)
tabLog.MouseButton1Click:Connect(function() setTabActive("log"); showTab("log") end)
tabOpt.MouseButton1Click:Connect(function() setTabActive("opt"); showTab("opt") end)
tabEgg.MouseButton1Click:Connect(function() setTabActive("egg"); showTab("egg") end)

setTabActive("main")
makeDraggable(panel, header)

-- ==== Сворачивание ====
local expandedSize = UDim2.new(0, 380, 0, 250)
local collapsedSize = UDim2.new(0, 380, 0, 30)

local function setCollapsed(v)
    cfg.collapsed = v
    if v then
        tabBar.Visible = false
        mainContent.Visible = false
        logContent.Visible = false
        optContent.Visible = false
        eggContent.Visible = false
        collapseBtn.Text = "+"
        local tween = Tween:Create(panel, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
            Size = collapsedSize
        })
        tween:Play()
    else
        collapseBtn.Text = "−"
        local tween = Tween:Create(panel, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
            Size = expandedSize
        })
        tween:Play()
        tween.Completed:Wait()
        tabBar.Visible = true
        showTab(activeTab)
    end
end

collapseBtn.MouseButton1Click:Connect(function()
    setCollapsed(not cfg.collapsed)
end)

-- ==== Auto loops ====
task.spawn(function()
    while true do
        if cfg.onClick and toolOnClick then
            pcall(function() toolOnClick:FireServer() end)
        end
        task.wait(cfg.intervalClick)
    end
end)

-- Асинхронный Auto Roll + логирование времени ответа
local rollBusy = false
task.spawn(function()
    while true do
        task.wait(cfg.intervalRoll)
        if cfg.roll and auraRoll and not rollBusy then
            rollBusy = true
            task.spawn(function()
                local t0 = tick()
                local ok, res = pcall(function() return table.pack(auraRoll:InvokeServer()) end)
                local elapsedMs = math.floor((tick() - t0) * 1000)

                if ok and res and res[1] ~= nil then
                    local auraName = tostring(res[1])
                    cfg.auraCount = cfg.auraCount + 1
                    local ch = auraChances[auraName]
                    if ch and ch > 0 and ch < cfg.bestChance then
                        cfg.bestChance = ch
                        cfg.bestAura = auraName
                    end
                    refreshBestStats()
                    local chText = ch and (" (" .. formatChance(ch) .. ")") or ""
                    addLog("🎲 " .. auraName .. chText .. " [" .. elapsedMs .. "ms]", THEME.ok)
                    showToast(auraName .. chText, Color3.fromRGB(40, 80, 50))
                end

                rollBusy = false
            end)
        end
    end
end)
