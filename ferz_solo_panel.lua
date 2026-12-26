-- ================================
--  FERZ_SOLO PANEL v13.37
--  - STOP ALL moved to BOTTOM of Main
--  - Only Auto Knuckles
--  - Log: Shows ONLY real inventory drops
--  - No Virtual Clicks, No Teleport
-- ================================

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
local VirtualUser = game:GetService("VirtualUser")
local player    = Players.LocalPlayer
local character = player.Character or player.CharacterAdded:Wait()
local humanoid  = character:WaitForChild("Humanoid")
local rootPart  = character:WaitForChild("HumanoidRootPart")
local pgui      = player:WaitForChild("PlayerGui")

-- ==== Remotes ====
local SERVICES = RS:WaitForChild("Packages"):WaitForChild("Knit"):WaitForChild("Services")

local auraService = SERVICES:FindFirstChild("AuraService")
local auraRoll = auraService and auraService:FindFirstChild("RF") and auraService.RF:FindFirstChild("Roll")

local eggService = SERVICES:FindFirstChild("EggService")
local setAutoHatchState, purchaseEgg
if eggService then
    local eggRF = eggService:FindFirstChild("RF")
    setAutoHatchState = eggRF and eggRF:FindFirstChild("SetAutoHatchState")
    purchaseEgg = eggRF and eggRF:FindFirstChild("purchaseEgg")
end

local elfWorkshopService = SERVICES:FindFirstChild("ElfWorkshopService")
local giftCollect = elfWorkshopService and elfWorkshopService:FindFirstChild("RF") and elfWorkshopService.RF:FindFirstChild("Collect")

local limitedMerchantService = SERVICES:FindFirstChild("LimitedMerchantService")
local buyMerchantItem = limitedMerchantService
    and limitedMerchantService:FindFirstChild("RF")
    and limitedMerchantService.RF:FindFirstChild("BuyItem")

local punchBagService = SERVICES:FindFirstChild("PunchBagService")
local punchBagOnGiveStats = punchBagService and punchBagService:FindFirstChild("RE") and punchBagService.RE:FindFirstChild("onGiveStats")

-- ==== Config ====
local cfg = {
    roll = false,
    intervalRoll = 0.01, 
    strengthInterval = 0.05,

    autoKnuckles = false,

    menuOpen = false,
    maxFps = false, antiAfk = false,
    autoHatch = false, hatchInterval = 0.02,
    eggName = "Earth",
    auraCount = 0, bestAura = nil, bestChance = math.huge,
    eggsOpened = 0, sessionStart = tick(),
    
    autoGifts = false,
    giftsInterval = 0.3,
    giftTotal = 0,
    eventPause = 1,

    autoSanta = false, santaInterval = 0.25, santaSlot = 1, santaBuys = 0,
    autoKrampus = false, krampusInterval = 0.25, krampusSlot = 1, krampusBuys = 0,
    autoMilitary = false, militaryInterval = 0.25, militarySlot = 1, militaryBuys = 0,
}

-- ==== THEME ====
local THEME = {
    bg        = Color3.fromRGB(18, 10, 24),
    bgHeader  = Color3.fromRGB(28, 14, 38),
    bgSidebar = Color3.fromRGB(22, 12, 30),
    bgCard    = Color3.fromRGB(38, 20, 52),
    accent    = Color3.fromRGB(160, 80, 255),
    accent2   = Color3.fromRGB(230, 50, 80),
    text      = Color3.fromRGB(235, 225, 255),
    textDim   = Color3.fromRGB(160, 140, 190),
    ok        = Color3.fromRGB(80, 220, 120),
    err       = Color3.fromRGB(255, 80, 100),
    stroke    = Color3.fromRGB(90, 50, 130),
}
local function getFont() return Enum.Font.GothamBold end

-- ==== Auras ====
local auraChances = {}
task.spawn(function()
    local ok, data = pcall(function() return require(RS.Data.Auras) end)
    if ok and data and data.Auras then
        for name, info in pairs(data.Auras) do
            if type(info) == "table" and info.Chance then auraChances[name] = info.Chance end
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

-- ==== HUD ====
local hud = Instance.new("Frame")
hud.Name = "FerzHUD"
hud.Size = UDim2.new(0, 110, 0, 62)
hud.Position = UDim2.new(0, 8, 0, 4)
hud.BackgroundColor3 = Color3.fromRGB(15, 8, 22)
hud.BackgroundTransparency = 0.35
hud.BorderSizePixel = 0
hud.Active = true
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
hudLayout.Parent = hud

local function makeHudLabel(order, text)
    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1, -6, 0, 14)
    lbl.BackgroundTransparency = 1
    lbl.Text = text
    lbl.TextColor3 = Color3.fromRGB(255, 255, 255)
    lbl.Font = Enum.Font.Code
    lbl.TextSize = 10
    lbl.LayoutOrder = order
    lbl.Parent = hud
    return lbl
end
local fpsLabel = makeHudLabel(1, "FPS: --")
local pingLabel = makeHudLabel(2, "PING: --ms")
local timeLabel = makeHudLabel(3, "Time: 00:00")

local hudDragging, hudDragStart, hudStartPos = false, nil, nil
hud.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        hudDragging = true
        hudDragStart = input.Position
        hudStartPos = hud.Position
        input.Changed:Connect(function()
            if input.UserInputState == Enum.UserInputState.End then hudDragging = false end
        end)
    end
end)
UIS.InputChanged:Connect(function(input)
    if hudDragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
        local delta = input.Position - hudDragStart
        hud.Position = UDim2.new(
            hudStartPos.X.Scale, hudStartPos.X.Offset + delta.X,
            hudStartPos.Y.Scale, hudStartPos.Y.Offset + delta.Y
        )
    end
end)

local function clampHudToScreen()
    local viewport = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
    local pos = hud.Position
    local x = pos.X.Offset
    local y = pos.Y.Offset
    local maxX = math.max(0, viewport.X - hud.Size.X.Offset)
    local maxY = math.max(0, viewport.Y - hud.Size.Y.Offset)
    x = math.clamp(x, 0, maxX)
    y = math.clamp(y, 0, maxY)
    if x ~= pos.X.Offset or y ~= pos.Y.Offset then
        hud.Position = UDim2.new(0, x, 0, y)
    end
end
RunService.RenderStepped:Connect(clampHudToScreen)

local rgbHue = 0
RunService.RenderStepped:Connect(function(dt)
    rgbHue = (rgbHue + dt * 0.35) % 1
    local c = Color3.fromHSV(rgbHue, 1, 1)
    hudStroke.Color = c
    for i, lbl in ipairs({fpsLabel, pingLabel, timeLabel}) do
        lbl.TextColor3 = Color3.fromHSV((rgbHue + i * 0.08) % 1, 1, 1)
    end
end)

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

-- ==== Best stats ====
local bestFrame = Instance.new("Frame")
bestFrame.Name = "FerzBestStats"
bestFrame.Size = UDim2.new(0, 140, 0, 62)
bestFrame.Position = UDim2.new(1, -150, 0, 8)
bestFrame.BackgroundColor3 = Color3.fromRGB(15, 8, 22)
bestFrame.BackgroundTransparency = 0.35
bestFrame.BorderSizePixel = 0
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
bestLayout.Parent = bestFrame

local function makeBestLabel(order, text)
    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1, -6, 0, 16)
    lbl.BackgroundTransparency = 1
    lbl.Text = text
    lbl.TextColor3 = Color3.fromRGB(255, 255, 255)
    lbl.Font = Enum.Font.Code
    lbl.TextSize = 10
    lbl.LayoutOrder = order
    lbl.Parent = bestFrame
    return lbl
end
local bestAuraTop = makeBestLabel(1, "Best Aura: —")
local aurasOpenedTop = makeBestLabel(2, "Auras: 0")
local eggsOpenedTop = makeBestLabel(3, "Eggs: 0")

RunService.RenderStepped:Connect(function()
    local c = Color3.fromHSV(rgbHue, 1, 1)
    bestStroke.Color = c
    for i, lbl in ipairs({bestAuraTop, aurasOpenedTop, eggsOpenedTop}) do
        lbl.TextColor3 = Color3.fromHSV((rgbHue + i * 0.08) % 1, 1, 1)
    end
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

-- Toggle button
local toggleBtn = Instance.new("TextButton")
toggleBtn.Name = "FerzOpenBtn"
toggleBtn.Size = UDim2.new(0, 42, 0, 42)
toggleBtn.Position = UDim2.new(1, -210, 0, -10)
toggleBtn.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
toggleBtn.BackgroundTransparency = 1
toggleBtn.Text = "F"
toggleBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
toggleBtn.Font = Enum.Font.GothamBold
toggleBtn.TextSize = 24
toggleBtn.BorderSizePixel = 0
toggleBtn.AutoButtonColor = false
toggleBtn.Parent = screenGui

RunService.RenderStepped:Connect(function()
    toggleBtn.TextColor3 = Color3.fromHSV(rgbHue, 1, 1)
end)

-- Panel
local panel = Instance.new("Frame")
panel.Name = "Panel"
panel.Size = UDim2.new(0, 410, 0, 320)
panel.Position = UDim2.new(0.5, -205, 0.5, -160)
panel.BackgroundColor3 = THEME.bg
panel.BackgroundTransparency = 0.08
panel.BorderSizePixel = 0
panel.Visible = false
panel.Parent = screenGui
Instance.new("UICorner", panel).CornerRadius = UDim.new(0, 12)

local panelStroke = Instance.new("UIStroke")
panelStroke.Color = THEME.accent
panelStroke.Thickness = 1.5
panelStroke.Transparency = 0.2
panelStroke.Parent = panel

local header = Instance.new("Frame")
header.Name = "Header"
header.Size = UDim2.new(1, 0, 0, 34)
header.BackgroundColor3 = THEME.bgHeader
header.BackgroundTransparency = 0.05
header.BorderSizePixel = 0
header.Parent = panel
Instance.new("UICorner", header).CornerRadius = UDim.new(0, 12)

local headerF = Instance.new("TextLabel")
headerF.Size = UDim2.new(0, 26, 0, 26)
headerF.Position = UDim2.new(0, 8, 0, 4)
headerF.BackgroundColor3 = THEME.accent
headerF.BackgroundTransparency = 0.15
headerF.Text = "F"
headerF.TextColor3 = Color3.fromRGB(255, 255, 255)
headerF.Font = Enum.Font.GothamBold
headerF.TextSize = 17
headerF.Parent = header
Instance.new("UICorner", headerF).CornerRadius = UDim.new(0, 8)
local headerFStroke = Instance.new("UIStroke")
headerFStroke.Color = THEME.accent2
headerFStroke.Thickness = 1.5
headerFStroke.Transparency = 0.2
headerFStroke.Parent = headerF

local headerTitle = Instance.new("TextLabel")
headerTitle.Size = UDim2.new(1, -100, 1, 0)
headerTitle.Position = UDim2.new(0, 40, 0, 0)
headerTitle.BackgroundTransparency = 1
headerTitle.Text = "F E R Z _ S O L O"
headerTitle.TextColor3 = THEME.accent
headerTitle.Font = Enum.Font.GothamBold
headerTitle.TextSize = 13
headerTitle.TextXAlignment = Enum.TextXAlignment.Left
headerTitle.Parent = header

local headerUnderline = Instance.new("Frame")
headerUnderline.Size = UDim2.new(0, 110, 0, 2)
headerUnderline.Position = UDim2.new(0, 40, 1, -5)
headerUnderline.BackgroundColor3 = THEME.accent2
headerUnderline.BorderSizePixel = 0
headerUnderline.Parent = header

local sidebar = Instance.new("Frame")
sidebar.Name = "Sidebar"
sidebar.Size = UDim2.new(0, 78, 1, -44)
sidebar.Position = UDim2.new(0, 10, 0, 40)
sidebar.BackgroundColor3 = THEME.bgSidebar
sidebar.BackgroundTransparency = 0.05
sidebar.BorderSizePixel = 0
sidebar.Parent = panel
Instance.new("UICorner", sidebar).CornerRadius = UDim.new(0, 8)

local sideLayout = Instance.new("UIListLayout")
sideLayout.Padding = UDim.new(0, 4)
sideLayout.SortOrder = Enum.SortOrder.LayoutOrder
sideLayout.Parent = sidebar

-- Логотип
local YOUR_USER_ID = 3705446785
local sideLogo = Instance.new("Frame")
sideLogo.Size = UDim2.new(0, 34, 0, 34)
sideLogo.Position = UDim2.new(0, 5, 0, 2)
sideLogo.BackgroundColor3 = THEME.bgSidebar
sideLogo.BackgroundTransparency = 1
sideLogo.BorderSizePixel = 0
sideLogo.Parent = sidebar
Instance.new("UICorner", sideLogo).CornerRadius = UDim.new(0, 17)
sideLogo.LayoutOrder = 0

local sideLogoImg = Instance.new("ImageLabel")
sideLogoImg.Size = UDim2.new(1, -4, 1, -4)
sideLogoImg.Position = UDim2.new(0, 2, 0, 2)
sideLogoImg.BackgroundTransparency = 1
sideLogoImg.ScaleType = Enum.ScaleType.Crop
sideLogoImg.Parent = sideLogo
Instance.new("UICorner", sideLogoImg).CornerRadius = UDim.new(0, 15)

local sideLogoFallback = Instance.new("TextLabel")
sideLogoFallback.Size = UDim2.new(1, 0, 1, 0)
sideLogoFallback.BackgroundTransparency = 1
sideLogoFallback.Text = "F"
sideLogoFallback.TextColor3 = Color3.fromRGB(255, 255, 255)
sideLogoFallback.Font = getFont()
sideLogoFallback.TextSize = 15
sideLogoFallback.Visible = true
sideLogoFallback.Parent = sideLogo

task.spawn(function()
    local ok, content = pcall(function()
        return Players:GetUserThumbnailAsync(YOUR_USER_ID, Enum.ThumbnailType.AvatarHeadShot, Enum.ThumbnailSize.Size420x420)
    end)
    if ok and content then
        sideLogoImg.Image = content
        sideLogoFallback.Visible = false
    end
end)

local sideLogoStroke = Instance.new("UIStroke")
sideLogoStroke.Color = THEME.accent2
sideLogoStroke.Thickness = 2
sideLogoStroke.Transparency = 0
sideLogoStroke.Parent = sideLogo

RunService.RenderStepped:Connect(function()
    sideLogoStroke.Color = Color3.fromHSV(rgbHue, 1, 1)
end)

-- CONTENT
local contentHolder = Instance.new("Frame")
contentHolder.Size = UDim2.new(1, -98, 1, -44)
contentHolder.Position = UDim2.new(0, 94, 0, 40)
contentHolder.BackgroundColor3 = THEME.bgSidebar
contentHolder.BackgroundTransparency = 0.05
contentHolder.BorderSizePixel = 0
contentHolder.Parent = panel
Instance.new("UICorner", contentHolder).CornerRadius = UDim.new(0, 8)

local tabButtons = {}
local function makeSidebarTab(labelText, icon, name, order)
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(1, -10, 0, 28)
    btn.Position = UDim2.new(0, 5, 0, 6)
    btn.BackgroundColor3 = THEME.bgSidebar
    btn.Text = "  " .. icon .. "  " .. labelText
    btn.TextColor3 = THEME.text
    btn.Font = getFont()
    btn.TextSize = 10
    btn.TextXAlignment = Enum.TextXAlignment.Left
    btn.BorderSizePixel = 0
    btn.AutoButtonColor = false
    btn.LayoutOrder = order
    btn.Parent = sidebar
    Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 6)
    tabButtons[name] = btn
    return btn
end

local tabMain = makeSidebarTab("Main", "🏠", "main", 1)
local tabEgg = makeSidebarTab("Eggs", "🥚", "egg", 2)
local tabEvent = makeSidebarTab("Event", "🎁", "event", 3)
local tabLog = makeSidebarTab("Log", "📜", "log", 4)
local tabOpt = makeSidebarTab("Optimize", "⚙", "opt", 5)
local tabCredits = makeSidebarTab("Credits", "💎", "credits", 6)

local activeTab = "main"
local function setTabActive(name)
    activeTab = name
    for n, btn in pairs(tabButtons) do
        if n == name then
            btn.BackgroundColor3 = THEME.accent
            btn.BackgroundTransparency = 0.1
            btn.TextColor3 = Color3.fromRGB(255, 255, 255)
        else
            btn.BackgroundColor3 = THEME.bgSidebar
            btn.BackgroundTransparency = 0.1
            btn.TextColor3 = THEME.text
        end
    end
end

local function makeContentTitle(parent, text)
    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1, -20, 0, 26)
    lbl.Position = UDim2.new(0, 10, 0, 6)
    lbl.BackgroundTransparency = 1
    lbl.Text = text
    lbl.TextColor3 = THEME.text
    lbl.Font = getFont()
    lbl.TextSize = 15
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.Parent = parent
    return lbl
end

-- MAIN
local mainContent = Instance.new("Frame")
mainContent.Size = UDim2.new(1, 0, 1, 0)
mainContent.BackgroundTransparency = 1
mainContent.Parent = contentHolder
makeContentTitle(mainContent, "Main")

local toggleRefs = {}
local function makeToggle(parent, label, key, x, y, w)
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(0, w, 0, 24)
    btn.Position = UDim2.new(0, x, 0, y)
    btn.BackgroundColor3 = THEME.bgCard
    btn.BackgroundTransparency = 0.1
    btn.Text = label .. ": " .. (cfg[key] and "ON" or "OFF")
    btn.TextColor3 = THEME.text
    btn.Font = getFont()
    btn.TextSize = 9
    btn.BorderSizePixel = 0
    btn.AutoButtonColor = false
    btn.Parent = parent
    Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 6)
    local function refresh()
        btn.Text = label .. ": " .. (cfg[key] and "ON" or "OFF")
        btn.BackgroundColor3 = cfg[key] and THEME.accent or THEME.bgCard
        btn.BackgroundTransparency = 0.1
        btn.TextColor3 = cfg[key] and Color3.fromRGB(255, 255, 255) or THEME.text
    end
    btn.MouseButton1Click:Connect(function()
        cfg[key] = not cfg[key]
        refresh()
    end)
    refresh()
    toggleRefs[key] = refresh
    return btn
end

-- Auto Knuckles (Сверху)
makeToggle(mainContent, "Auto Knuckles", "autoKnuckles", 10, 40, 125)

-- Auto Roll Aura
makeToggle(mainContent, "Auto Roll Aura", "roll", 10, 70, 125)

-- Military Merchant
local militaryBtn
local function refreshMilitaryBtn()
    if not militaryBtn then return end
    militaryBtn.Text = "🎖 Auto Military: " .. (cfg.autoMilitary and "ON" or "OFF")
    militaryBtn.BackgroundColor3 = cfg.autoMilitary and THEME.accent or THEME.bgCard
    militaryBtn.BackgroundTransparency = 0.1
    militaryBtn.TextColor3 = cfg.autoMilitary and Color3.fromRGB(255, 255, 255) or THEME.text
end
militaryBtn = Instance.new("TextButton")
militaryBtn.Size = UDim2.new(1, -20, 0, 24)
militaryBtn.Position = UDim2.new(0, 10, 0, 100)
militaryBtn.BackgroundColor3 = THEME.bgCard
militaryBtn.BackgroundTransparency = 0.1
militaryBtn.Text = "🎖 Auto Military: OFF"
militaryBtn.TextColor3 = THEME.text
militaryBtn.Font = getFont()
militaryBtn.TextSize = 9
militaryBtn.BorderSizePixel = 0
militaryBtn.AutoButtonColor = false
militaryBtn.Parent = mainContent
Instance.new("UICorner", militaryBtn).CornerRadius = UDim.new(0, 6)
militaryBtn.MouseButton1Click:Connect(function() cfg.autoMilitary = not cfg.autoMilitary; refreshMilitaryBtn() end)

-- STOP ALL (В САМОМ НИЗУ)
local stopBtn = Instance.new("TextButton")
stopBtn.Size = UDim2.new(1, -20, 0, 24)
stopBtn.Position = UDim2.new(0, 10, 0, 130)
stopBtn.BackgroundColor3 = Color3.fromRGB(220, 70, 70)
stopBtn.BackgroundTransparency = 0.1
stopBtn.Text = "⛔ STOP ALL"
stopBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
stopBtn.Font = getFont()
stopBtn.TextSize = 10
stopBtn.BorderSizePixel = 0
stopBtn.AutoButtonColor = false
stopBtn.Parent = mainContent
Instance.new("UICorner", stopBtn).CornerRadius = UDim.new(0, 6)

stopBtn.MouseButton1Click:Connect(function()
    cfg.roll = false
    cfg.autoHatch = false
    cfg.autoGifts = false
    cfg.autoSanta = false
    cfg.autoKrampus = false
    cfg.autoMilitary = false
    cfg.autoKnuckles = false
    
    pcall(function() humanoid:UnequipTools() end)

    for _, k in ipairs({"roll","autoKnuckles"}) do
        if toggleRefs[k] then toggleRefs[k]() end
    end
    if refreshAutoHatchBtn then refreshAutoHatchBtn() end
    if refreshGiftsBtn then refreshGiftsBtn() end
    if refreshSantaBtn then refreshSantaBtn() end
    if refreshKrampusBtn then refreshKrampusBtn() end
    if refreshMilitaryBtn then refreshMilitaryBtn() end
end)

-- OPTIMIZE
local optContent = Instance.new("Frame")
optContent.Size = UDim2.new(1, 0, 1, 0)
optContent.BackgroundTransparency = 1
optContent.Visible = false
optContent.Parent = contentHolder
makeContentTitle(optContent, "Optimize")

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

local maxFpsBtn
local function refreshMaxFpsBtn()
    if not maxFpsBtn then return end
    maxFpsBtn.Text = "🔥 Max FPS: " .. (cfg.maxFps and "ON" or "OFF")
    maxFpsBtn.BackgroundColor3 = cfg.maxFps and THEME.accent or THEME.bgCard
    maxFpsBtn.BackgroundTransparency = 0.1
    maxFpsBtn.TextColor3 = cfg.maxFps and Color3.fromRGB(255, 255, 255) or THEME.text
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
    else
        applyLowGraphics(false)
        scanAndToggleEffects(false)
        scanAndToggleShadows(false)
        scanAndToggleTextures(false)
        scanAndToggleOthersFX(false)
        applyQualityLow(false)
    end
    refreshMaxFpsBtn()
end

maxFpsBtn = Instance.new("TextButton")
maxFpsBtn.Size = UDim2.new(1, -20, 0, 26)
maxFpsBtn.Position = UDim2.new(0, 10, 0, 40)
maxFpsBtn.BackgroundColor3 = THEME.bgCard
maxFpsBtn.BackgroundTransparency = 0.1
maxFpsBtn.Text = "🔥 Max FPS: OFF"
maxFpsBtn.TextColor3 = THEME.text
maxFpsBtn.Font = getFont()
maxFpsBtn.TextSize = 10
maxFpsBtn.BorderSizePixel = 0
maxFpsBtn.AutoButtonColor = false
maxFpsBtn.Parent = optContent
Instance.new("UICorner", maxFpsBtn).CornerRadius = UDim.new(0, 6)

maxFpsBtn.MouseButton1Click:Connect(function()
    setMaxFps(not cfg.maxFps)
end)

local antiAfkBtn
local antiAfkConn = nil
local function refreshAntiAfkBtn()
    if not antiAfkBtn then return end
    antiAfkBtn.Text = "🛡 Anti-AFK: " .. (cfg.antiAfk and "ON" or "OFF")
    antiAfkBtn.BackgroundColor3 = cfg.antiAfk and THEME.accent or THEME.bgCard
    antiAfkBtn.BackgroundTransparency = 0.1
    antiAfkBtn.TextColor3 = cfg.antiAfk and Color3.fromRGB(255, 255, 255) or THEME.text
end

antiAfkBtn = Instance.new("TextButton")
antiAfkBtn.Size = UDim2.new(1, -20, 0, 26)
antiAfkBtn.Position = UDim2.new(0, 10, 0, 74)
antiAfkBtn.BackgroundColor3 = THEME.bgCard
antiAfkBtn.BackgroundTransparency = 0.1
antiAfkBtn.Text = "🛡 Anti-AFK: OFF"
antiAfkBtn.TextColor3 = THEME.text
antiAfkBtn.Font = getFont()
antiAfkBtn.TextSize = 10
antiAfkBtn.BorderSizePixel = 0
antiAfkBtn.AutoButtonColor = false
antiAfkBtn.Parent = optContent
Instance.new("UICorner", antiAfkBtn).CornerRadius = UDim.new(0, 6)

antiAfkBtn.MouseButton1Click:Connect(function()
    cfg.antiAfk = not cfg.antiAfk
    refreshAntiAfkBtn()
    if cfg.antiAfk then
        antiAfkConn = player.Idled:Connect(function()
            VirtualUser:CaptureController()
            VirtualUser:ClickButton2(Vector2.new())
        end)
    else
        if antiAfkConn then antiAfkConn:Disconnect(); antiAfkConn = nil end
    end
end)

local restoreBtn = Instance.new("TextButton")
restoreBtn.Size = UDim2.new(1, -20, 0, 26)
restoreBtn.Position = UDim2.new(0, 10, 0, 108)
restoreBtn.BackgroundColor3 = Color3.fromRGB(160, 120, 40)
restoreBtn.BackgroundTransparency = 0.1
restoreBtn.Text = "♻ Restore All"
restoreBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
restoreBtn.Font = getFont()
restoreBtn.TextSize = 10
restoreBtn.BorderSizePixel = 0
restoreBtn.AutoButtonColor = false
restoreBtn.Parent = optContent
Instance.new("UICorner", restoreBtn).CornerRadius = UDim.new(0, 6)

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
end)

-- EGGS
local eggContent = Instance.new("Frame")
eggContent.Size = UDim2.new(1, 0, 1, 0)
eggContent.BackgroundTransparency = 1
eggContent.Visible = false
eggContent.Parent = contentHolder
makeContentTitle(eggContent, "Eggs")

local eggCounter = Instance.new("TextLabel")
eggCounter.Size = UDim2.new(0, 100, 0, 20)
eggCounter.Position = UDim2.new(1, -110, 0, 6)
eggCounter.BackgroundTransparency = 1
eggCounter.Text = "Eggs: 0"
eggCounter.TextColor3 = THEME.accent
eggCounter.Font = getFont()
eggCounter.TextSize = 12
eggCounter.TextXAlignment = Enum.TextXAlignment.Right
eggCounter.Parent = eggContent

local autoHatchBtn
local function refreshAutoHatchBtn()
    if not autoHatchBtn then return end
    autoHatchBtn.Text = "Auto Hatch: " .. (cfg.autoHatch and "ON" or "OFF")
    autoHatchBtn.BackgroundColor3 = cfg.autoHatch and THEME.accent or THEME.bgCard
    autoHatchBtn.BackgroundTransparency = 0.1
    autoHatchBtn.TextColor3 = cfg.autoHatch and Color3.fromRGB(255, 255, 255) or THEME.text
end

autoHatchBtn = Instance.new("TextButton")
autoHatchBtn.Size = UDim2.new(1, -20, 0, 26)
autoHatchBtn.Position = UDim2.new(0, 10, 0, 36)
autoHatchBtn.BackgroundColor3 = THEME.bgCard
autoHatchBtn.BackgroundTransparency = 0.1
autoHatchBtn.Text = "Auto Hatch: OFF"
autoHatchBtn.TextColor3 = THEME.text
autoHatchBtn.Font = getFont()
autoHatchBtn.TextSize = 10
autoHatchBtn.BorderSizePixel = 0
autoHatchBtn.AutoButtonColor = false
autoHatchBtn.Parent = eggContent
Instance.new("UICorner", autoHatchBtn).CornerRadius = UDim.new(0, 6)

autoHatchBtn.MouseButton1Click:Connect(function()
    cfg.autoHatch = not cfg.autoHatch
    refreshAutoHatchBtn()
    if setAutoHatchState then pcall(function() setAutoHatchState:InvokeServer(cfg.autoHatch) end) end
end)

local hatchLbl = Instance.new("TextLabel")
hatchLbl.Size = UDim2.new(1, 0, 0, 16)
hatchLbl.Position = UDim2.new(0, 10, 0, 68)
hatchLbl.BackgroundTransparency = 1
hatchLbl.Text = string.format("Hatch interval: %.2f sec", cfg.hatchInterval)
hatchLbl.TextColor3 = THEME.text
hatchLbl.Font = getFont()
hatchLbl.TextSize = 10
hatchLbl.TextXAlignment = Enum.TextXAlignment.Left
hatchLbl.Parent = eggContent
local hatchMinus = Instance.new("TextButton")
hatchMinus.Size = UDim2.new(0, 28, 0, 18)
hatchMinus.Position = UDim2.new(0, 10, 0, 86)
hatchMinus.BackgroundColor3 = THEME.bgCard
hatchMinus.BackgroundTransparency = 0.1
hatchMinus.Text = "−"
hatchMinus.TextColor3 = THEME.accent
hatchMinus.Font = getFont()
hatchMinus.TextSize = 12
hatchMinus.BorderSizePixel = 0
hatchMinus.AutoButtonColor = false
hatchMinus.Parent = eggContent
Instance.new("UICorner", hatchMinus).CornerRadius = UDim.new(0, 5)
local hatchPlus = Instance.new("TextButton")
hatchPlus.Size = UDim2.new(0, 28, 0, 18)
hatchPlus.Position = UDim2.new(0, 42, 0, 86)
hatchPlus.BackgroundColor3 = THEME.bgCard
hatchPlus.BackgroundTransparency = 0.1
hatchPlus.Text = "+"
hatchPlus.TextColor3 = THEME.accent
hatchPlus.Font = getFont()
hatchPlus.TextSize = 12
hatchPlus.BorderSizePixel = 0
hatchPlus.AutoButtonColor = false
hatchPlus.Parent = eggContent
Instance.new("UICorner", hatchPlus).CornerRadius = UDim.new(0, 5)
local function refreshHatchLbl() hatchLbl.Text = string.format("Hatch interval: %.2f sec", cfg.hatchInterval) end
hatchMinus.MouseButton1Click:Connect(function() cfg.hatchInterval = math.max(0.01, cfg.hatchInterval - 0.01); refreshHatchLbl() end)
hatchPlus.MouseButton1Click:Connect(function() cfg.hatchInterval = math.min(10, cfg.hatchInterval + 0.01); refreshHatchLbl() end)

local EGG_LIST = {
    { name = "Earth",            label = "Earth",            price = "1 🏆" },
    { name = "Camo",             label = "Camo",             price = "3.6ocdc" },
    { name = "Airfield",         label = "Airfield",         price = "5.5ocdc" },
    { name = "ElfWorkshopMapEgg", label = "Elf Workshop Map Egg", price = "150 🍭" },
    { name = "Sugarplum",        label = "Sugarplum Winter Wilderness Egg", price = "150 🍭" },
    { name = "WickedPresent",    label = "Wicked Present",   price = "Event" },
}
cfg.eggName = EGG_LIST[1].name

local eggDropdown = Instance.new("TextButton")
eggDropdown.Size = UDim2.new(1, -20, 0, 26)
eggDropdown.Position = UDim2.new(0, 10, 0, 112)
eggDropdown.BackgroundColor3 = THEME.bgCard
eggDropdown.BackgroundTransparency = 0.1
eggDropdown.Text = string.format("Egg: %s (%s) ▼", EGG_LIST[1].label, EGG_LIST[1].price)
eggDropdown.TextColor3 = THEME.text
eggDropdown.Font = getFont()
eggDropdown.TextSize = 10
eggDropdown.TextXAlignment = Enum.TextXAlignment.Left
eggDropdown.BorderSizePixel = 0
eggDropdown.AutoButtonColor = false
eggDropdown.Parent = eggContent
Instance.new("UICorner", eggDropdown).CornerRadius = UDim.new(0, 6)

local eggList = Instance.new("ScrollingFrame")
eggList.Size = UDim2.new(1, -20, 0, 120)
eggList.Position = UDim2.new(0, 10, 0, 144)
eggList.BackgroundColor3 = THEME.bg
eggList.BackgroundTransparency = 0.1
eggList.BorderSizePixel = 0
eggList.ScrollBarThickness = 3
eggList.ScrollBarImageColor3 = THEME.accent
eggList.CanvasSize = UDim2.new(0, 0, 0, 0)
eggList.AutomaticCanvasSize = Enum.AutomaticSize.Y
eggList.Visible = false
eggList.Parent = eggContent
Instance.new("UICorner", eggList).CornerRadius = UDim.new(0, 6)
Instance.new("UIListLayout", eggList).Padding = UDim.new(0, 2)

local function rebuildEggList()
    for _, c in ipairs(eggList:GetChildren()) do
        if c:IsA("TextButton") then c:Destroy() end
    end
    for i, egg in ipairs(EGG_LIST) do
        local btn = Instance.new("TextButton")
        btn.Size = UDim2.new(1, -4, 0, 20)
        btn.BackgroundColor3 = THEME.bgCard
        btn.BackgroundTransparency = 0.1
        btn.Text = "  " .. egg.label .. " (" .. egg.price .. ")"
        btn.TextColor3 = THEME.text
        btn.Font = getFont()
        btn.TextSize = 10
        btn.TextXAlignment = Enum.TextXAlignment.Left
        btn.BorderSizePixel = 0
        btn.AutoButtonColor = false
        btn.Parent = eggList
        btn.LayoutOrder = i
        btn.MouseButton1Click:Connect(function()
            cfg.eggName = egg.name
            eggDropdown.Text = string.format("Egg: %s (%s) ▼", egg.label, egg.price)
            eggList.Visible = false
        end)
    end
end

eggDropdown.MouseButton1Click:Connect(function()
    if eggList.Visible then eggList.Visible = false
    else rebuildEggList(); eggList.Visible = true end
end)

-- EVENT
local eventContent = Instance.new("Frame")
eventContent.Size = UDim2.new(1, 0, 1, 0)
eventContent.BackgroundTransparency = 1
eventContent.Visible = false
eventContent.Parent = contentHolder
makeContentTitle(eventContent, "Event")

local giftsBtn
local function refreshGiftsBtn()
    if not giftsBtn then return end
    giftsBtn.Text = "🎁 Auto Gifts: " .. (cfg.autoGifts and "ON" or "OFF")
    giftsBtn.BackgroundColor3 = cfg.autoGifts and THEME.accent or THEME.bgCard
    giftsBtn.BackgroundTransparency = 0.1
    giftsBtn.TextColor3 = cfg.autoGifts and Color3.fromRGB(255, 255, 255) or THEME.text
end

giftsBtn = Instance.new("TextButton")
giftsBtn.Size = UDim2.new(1, -20, 0, 26)
giftsBtn.Position = UDim2.new(0, 10, 0, 36)
giftsBtn.BackgroundColor3 = THEME.bgCard
giftsBtn.BackgroundTransparency = 0.1
giftsBtn.Text = "🎁 Auto Gifts: OFF"
giftsBtn.TextColor3 = THEME.text
giftsBtn.Font = getFont()
giftsBtn.TextSize = 10
giftsBtn.BorderSizePixel = 0
giftsBtn.AutoButtonColor = false
giftsBtn.Parent = eventContent
Instance.new("UICorner", giftsBtn).CornerRadius = UDim.new(0, 6)
giftsBtn.MouseButton1Click:Connect(function() cfg.autoGifts = not cfg.autoGifts; refreshGiftsBtn() end)

local santaBtn
local function refreshSantaBtn()
    if not santaBtn then return end
    santaBtn.Text = "🎅 Auto buy Santa Merchant: " .. (cfg.autoSanta and "ON" or "OFF")
    santaBtn.BackgroundColor3 = cfg.autoSanta and THEME.accent or THEME.bgCard
    santaBtn.BackgroundTransparency = 0.1
    santaBtn.TextColor3 = cfg.autoSanta and Color3.fromRGB(255, 255, 255) or THEME.text
end
santaBtn = Instance.new("TextButton")
santaBtn.Size = UDim2.new(1, -20, 0, 26)
santaBtn.Position = UDim2.new(0, 10, 0, 68)
santaBtn.BackgroundColor3 = THEME.bgCard
santaBtn.BackgroundTransparency = 0.1
santaBtn.Text = "🎅 Auto buy Santa Merchant: OFF"
santaBtn.TextColor3 = THEME.text
santaBtn.Font = getFont()
santaBtn.TextSize = 10
santaBtn.BorderSizePixel = 0
santaBtn.AutoButtonColor = false
santaBtn.Parent = eventContent
Instance.new("UICorner", santaBtn).CornerRadius = UDim.new(0, 6)
santaBtn.MouseButton1Click:Connect(function() cfg.autoSanta = not cfg.autoSanta; refreshSantaBtn() end)

local krampusBtn
local function refreshKrampusBtn()
    if not krampusBtn then return end
    krampusBtn.Text = "🎃 Auto buy Krampus Merchant: " .. (cfg.autoKrampus and "ON" or "OFF")
    krampusBtn.BackgroundColor3 = cfg.autoKrampus and THEME.accent or THEME.bgCard
    krampusBtn.BackgroundTransparency = 0.1
    krampusBtn.TextColor3 = cfg.autoKrampus and Color3.fromRGB(255, 255, 255) or THEME.text
end
krampusBtn = Instance.new("TextButton")
krampusBtn.Size = UDim2.new(1, -20, 0, 26)
krampusBtn.Position = UDim2.new(0, 10, 0, 100)
krampusBtn.BackgroundColor3 = THEME.bgCard
krampusBtn.BackgroundTransparency = 0.1
krampusBtn.Text = "🎃 Auto buy Krampus Merchant: OFF"
krampusBtn.TextColor3 = THEME.text
krampusBtn.Font = getFont()
krampusBtn.TextSize = 10
krampusBtn.BorderSizePixel = 0
krampusBtn.AutoButtonColor = false
krampusBtn.Parent = eventContent
Instance.new("UICorner", krampusBtn).CornerRadius = UDim.new(0, 6)
krampusBtn.MouseButton1Click:Connect(function() cfg.autoKrampus = not cfg.autoKrampus; refreshKrampusBtn() end)

-- LOG
local logContent = Instance.new("ScrollingFrame")
logContent.Size = UDim2.new(1, -20, 1, -40)
logContent.Position = UDim2.new(0, 10, 0, 38)
logContent.BackgroundTransparency = 1
logContent.BorderSizePixel = 0
logContent.ScrollBarThickness = 3
logContent.ScrollBarImageColor3 = THEME.accent
logContent.CanvasSize = UDim2.new(0, 0, 0, 0)
logContent.AutomaticCanvasSize = Enum.AutomaticSize.Y
logContent.Visible = false
logContent.Parent = contentHolder
Instance.new("UIListLayout", logContent).Padding = UDim.new(0, 2)
local logs = {}
local function addLog(text, color)
    local t = os.date("%H:%M:%S")
    table.insert(logs, 1, {text = string.format("[%s] %s", t, text), color = color or THEME.text})
    if #logs > 50 then table.remove(logs) end
    for _, c in ipairs(logContent:GetChildren()) do if c:IsA("TextLabel") then c:Destroy() end end
    for i, entry in ipairs(logs) do
        local lbl = Instance.new("TextLabel")
        lbl.Size = UDim2.new(1, -4, 0, 14)
        lbl.BackgroundTransparency = 1
        lbl.Text = entry.text
        lbl.TextColor3 = entry.color
        lbl.Font = getFont()
        lbl.TextSize = 10
        lbl.TextXAlignment = Enum.TextXAlignment.Left
        lbl.LayoutOrder = i
        lbl.Parent = logContent
    end
end

-- CREDITS
local creditsContent = Instance.new("Frame")
creditsContent.Size = UDim2.new(1, 0, 1, 0)
creditsContent.BackgroundTransparency = 1
creditsContent.Visible = false
creditsContent.Parent = contentHolder
makeContentTitle(creditsContent, "Credits")

local creditsCard = Instance.new("Frame")
creditsCard.Size = UDim2.new(1, -40, 0, 190)
creditsCard.Position = UDim2.new(0, 20, 0, 40)
creditsCard.BackgroundColor3 = THEME.bgCard
creditsCard.BackgroundTransparency = 0.08
creditsCard.BorderSizePixel = 0
creditsCard.Parent = creditsContent
Instance.new("UICorner", creditsCard).CornerRadius = UDim.new(0, 10)

local creditsStroke = Instance.new("UIStroke")
creditsStroke.Thickness = 1.5
creditsStroke.Color = THEME.accent
creditsStroke.Parent = creditsCard

local creditsAvatarFrame = Instance.new("Frame")
creditsAvatarFrame.Size = UDim2.new(0, 68, 0, 68)
creditsAvatarFrame.Position = UDim2.new(0.5, -34, 0, 10)
creditsAvatarFrame.BackgroundColor3 = THEME.bgSidebar
creditsAvatarFrame.BackgroundTransparency = 0.1
creditsAvatarFrame.BorderSizePixel = 0
creditsAvatarFrame.Parent = creditsCard
Instance.new("UICorner", creditsAvatarFrame).CornerRadius = UDim.new(0, 34)

local creditsAvatarImg = Instance.new("ImageLabel")
creditsAvatarImg.Size = UDim2.new(1, -4, 1, -4)
creditsAvatarImg.Position = UDim2.new(0, 2, 0, 2)
creditsAvatarImg.BackgroundTransparency = 1
creditsAvatarImg.ScaleType = Enum.ScaleType.Crop
creditsAvatarImg.Parent = creditsAvatarFrame
Instance.new("UICorner", creditsAvatarImg).CornerRadius = UDim.new(0, 32)

task.spawn(function()
    local ok, content = pcall(function()
        return Players:GetUserThumbnailAsync(YOUR_USER_ID, Enum.ThumbnailType.AvatarHeadShot, Enum.ThumbnailSize.Size420x420)
    end)
    if ok and content then
        creditsAvatarImg.Image = content
    end
end)

local ownerName = Instance.new("TextLabel")
ownerName.Size = UDim2.new(1, -20, 0, 22)
ownerName.Position = UDim2.new(0, 10, 0, 84)
ownerName.BackgroundTransparency = 1
ownerName.Text = "Mr_Danyal1"
ownerName.TextColor3 = THEME.accent
ownerName.Font = getFont()
ownerName.TextSize = 14
ownerName.Parent = creditsCard

local donateText = Instance.new("TextLabel")
donateText.Size = UDim2.new(1, -20, 0, 44)
donateText.Position = UDim2.new(0, 10, 0, 110)
donateText.BackgroundTransparency = 1
donateText.Text = "🎁 Можете подарить подарок,\nесли не жалко :)"
donateText.TextColor3 = THEME.textDim
donateText.Font = getFont()
donateText.TextSize = 11
donateText.Parent = creditsCard

RunService.RenderStepped:Connect(function()
    local c = Color3.fromHSV((rgbHue + 0.2) % 1, 1, 1)
    creditsStroke.Color = c
    ownerName.TextColor3 = c
end)

-- showTab
local function showTab(which)
    mainContent.Visible = which == "main"
    optContent.Visible = which == "opt"
    eggContent.Visible = which == "egg"
    eventContent.Visible = which == "event"
    logContent.Visible = which == "log"
    creditsContent.Visible = which == "credits"
    setTabActive(which)
end

tabMain.MouseButton1Click:Connect(function() showTab("main") end)
tabOpt.MouseButton1Click:Connect(function() showTab("opt") end)
tabEgg.MouseButton1Click:Connect(function() showTab("egg") end)
tabEvent.MouseButton1Click:Connect(function() showTab("event") end)
tabLog.MouseButton1Click:Connect(function() showTab("log") end)
tabCredits.MouseButton1Click:Connect(function() showTab("credits") end)

showTab("main")
makeDraggable(panel, header)

toggleBtn.MouseButton1Click:Connect(function()
    cfg.menuOpen = not cfg.menuOpen
    panel.Visible = cfg.menuOpen
end)

-- ==== AUTO LOOPS ====
-- Roll Aura (LOGS ONLY REAL DROPS)
local rollBusy = false
task.spawn(function()
    while true do
        task.wait(cfg.intervalRoll)
        if cfg.roll and auraRoll and not rollBusy then
            rollBusy = true
            task.spawn(function()
                local ok, res = pcall(function() return table.pack(auraRoll:InvokeServer()) end)
                if ok and res and res[1] ~= nil then
                    local auraName = tostring(res[1])
                    -- Проверка: это реальная аура или кулдаун?
                    if auraName ~= "Cooldown" and not auraName:lower():find("cooldown") and auraName ~= "" then
                        cfg.auraCount = cfg.auraCount + 1
                        local ch = auraChances[auraName]
                        if ch and ch > 0 and ch < cfg.bestChance then
                            cfg.bestChance = ch
                            cfg.bestAura = auraName
                        end
                        refreshBestStats()
                        local chText = ch and (" (" .. formatChance(ch) .. ")") or ""
                        -- Пишем в лог ТОЛЬКО если реально выпало
                        addLog("🎲 DROP: " .. auraName .. chText, THEME.ok)
                    end
                end
                rollBusy = false
            end)
        end
    end
end)

-- Strength: Knuckles ONLY (NO TELEPORT)
local knucklesBusy = false
task.spawn(function()
    while true do
        task.wait(cfg.strengthInterval)
        if cfg.autoKnuckles and punchBagOnGiveStats and not knucklesBusy then
            knucklesBusy = true
            task.spawn(function()
                pcall(function()
                    punchBagOnGiveStats:FireServer("29", "VIP", true)
                end)
                knucklesBusy = false
            end)
        end
    end
end)

-- Hatch (LOGS ONLY REAL EGGS)
local hatchBusy = false
task.spawn(function()
    while true do
        task.wait(cfg.hatchInterval)
        if cfg.autoHatch and purchaseEgg and not hatchBusy then
            hatchBusy = true
            task.spawn(function()
                local ok, res = pcall(function() return purchaseEgg:InvokeServer(cfg.eggName, nil, nil, false, nil, true, nil) end)
                if ok and res then
                    local totalOpened = 0
                    if type(res) == "table" then
                        for i, item in ipairs(res) do
                            -- Фильтр: считаем только реальные предметы, игнорируем Cooldown
                            if item ~= "Cooldown" and tostring(item) ~= "" then 
                                totalOpened = totalOpened + 1 
                            end
                        end
                    elseif type(res) == "string" and res ~= "Cooldown" and res ~= "" then
                        totalOpened = 1
                    end
                    
                    if totalOpened > 0 then
                        cfg.eggsOpened = cfg.eggsOpened + totalOpened
                        eggCounter.Text = "Eggs: " .. cfg.eggsOpened
                        refreshBestStats()
                        addLog("🥚 REAL DROP: x" .. totalOpened, THEME.ok)
                    end
                end
                hatchBusy = false
            end)
        end
    end
end)

-- Gifts
local giftBusy = false
task.spawn(function()
    while true do
        task.wait(cfg.giftsInterval)
        if cfg.autoGifts and giftCollect and not giftBusy then
            giftBusy = true
            task.spawn(function()
                local passTotal = 0
                for i = 1, 6 do
                    local ok, res = pcall(function() return table.pack(giftCollect:InvokeServer(i)) end)
                    if ok and res then
                        local success = res[1]
                        local count = res[2]
                        if success == true and type(count) == "number" and count > 0 then
                            passTotal = passTotal + count
                            addLog("🎁 Slot" .. i .. " +" .. count, THEME.ok)
                        end
                    end
                    task.wait(0.1)
                end
                if passTotal > 0 then
                    cfg.giftTotal = cfg.giftTotal + passTotal
                    addLog("🎁 Итого: +" .. passTotal .. " (всего: " .. cfg.giftTotal .. ")", THEME.ok)
                else
                    task.wait(cfg.eventPause)
                end
                giftBusy = false
            end)
        end
    end
end)

-- Merchants: Santa / Krampus
local function runMerchant(name, slotKey, busyKey)
    local slot = cfg[slotKey]
    cfg[slotKey] = (slot % 5) + 1
    local ok = pcall(function()
        buyMerchantItem:InvokeServer(name, slot)
    end)
    return ok, slot
end

local santaBusy = false
task.spawn(function()
    while true do
        task.wait(cfg.santaInterval)
        if cfg.autoSanta and buyMerchantItem and not santaBusy then
            santaBusy = true
            task.spawn(function()
                local ok, slot = runMerchant("Santa Merchant", "santaSlot", "santaBusy")
                if ok then
                    cfg.santaBuys = cfg.santaBuys + 1
                    addLog("🎅 Santa: slot " .. slot .. " (всего: " .. cfg.santaBuys .. ")", THEME.ok)
                else
                    addLog("🎅 Santa: ошибка slot " .. slot, THEME.err)
                end
                santaBusy = false
            end)
        end
    end
end)

local krampusBusy = false
task.spawn(function()
    while true do
        task.wait(cfg.krampusInterval)
        if cfg.autoKrampus and buyMerchantItem and not krampusBusy then
            krampusBusy = true
            task.spawn(function()
                local ok, slot = runMerchant("Krampus Merchant", "krampusSlot", "krampusBusy")
                if ok then
                    cfg.krampusBuys = cfg.krampusBuys + 1
                    addLog("🎃 Krampus: slot " .. slot .. " (всего: " .. cfg.krampusBuys .. ")", THEME.ok)
                else
                    addLog("🎃 Krampus: ошибка slot " .. slot, THEME.err)
                end
                krampusBusy = false
            end)
        end
    end
end)

-- Military Merchant
local militaryBusy = false
task.spawn(function()
    while true do
        task.wait(cfg.militaryInterval)
        if cfg.autoMilitary and buyMerchantItem and not militaryBusy then
            militaryBusy = true
            task.spawn(function()
                local ok, slot = runMerchant("Military Merchant", "militarySlot", "militaryBusy")
                if ok then
                    cfg.militaryBuys = cfg.militaryBuys + 1
                    addLog("🎖 Military: slot " .. slot .. " (всего: " .. cfg.militaryBuys .. ")", THEME.ok)
                else
                    addLog("🎖 Military: ошибка slot " .. slot, THEME.err)
                end
                militaryBusy = false
            end)
        end
    end
end)
