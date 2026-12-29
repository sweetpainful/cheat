-- =================================================================
-- DEATH NOTE HUB | ELITE SUITE v17.0 (RIVALS KIT: RESTORE, RULES, TRIGGER, CHAMS, FULL PRESETS)
-- =================================================================

local CoreGui = game:GetService("CoreGui")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local HttpService = game:GetService("HttpService")

local LocalPlayer = Players.LocalPlayer
local Camera = Workspace.CurrentCamera
local Mouse = LocalPlayer:GetMouse()


-- Si el script ya estaba cargado, se descarga la instancia anterior (evita bucles duplicados)
local Env = (getgenv and getgenv()) or _G
if type(Env.DeathNoteHub_Unload) == "function" then
    pcall(Env.DeathNoteHub_Unload)
end

if CoreGui:FindFirstChild("DeathNoteUI") then
    CoreGui.DeathNoteUI:Destroy()
end

-- =================================================================
-- CONFIGURACIÓN GLOBAL & ESTADOS
-- =================================================================
local Config = {
    MenuKey = Enum.KeyCode.Insert,
    AccentColor = Color3.fromRGB(115, 80, 160),

    -- Movement & Misc
    WalkSpeed = 16,
    SpeedEnabled = false,
    JumpPower = 50,
    JumpEnabled = false,
    Gravity = 196.2,
    GravityEnabled = false,
    Noclip = false,
    SpinBot = false,
    SpinSpeed = 20,
    FlyEnabled = false,
    FlySpeed = 50,
    RapidFire = false,
    FOV_Enabled = false,
    FOV_Value = 90,

    -- Orbit Settings
    OrbitEnabled = false,
    OrbitSpeed = 15,
    OrbitRadius = 5,

    -- Keybinds
    Keys = {
        ESP = Enum.KeyCode.E,
        Speed = Enum.KeyCode.Q,
        Fly = Enum.KeyCode.F,
        Jump = Enum.KeyCode.J,
        Gravity = Enum.KeyCode.G,
        SpinBot = Enum.KeyCode.Z,
        Orbit = Enum.KeyCode.X
    },

    -- Reglas de objetivo (las usan aimbot, triggerbot y hitbox)
    TeamCheck = true,
    WallCheck = true,
    MaxDistance = 1000,

    -- ESP Options
    ESP_Enabled = false,
    ESP_Boxes = false,
    ESP_Names = false,
    ESP_HealthBar = false,
    ESP_Tracers = false,
    ESP_Skeleton = false,
    ESP_Distance = false,
    ESP_Tool = false,
    ESP_Chams = false,
    ESP_HideTeammates = false,
    ESP_MaxDistance = 2000,
    ESP_Thickness = 1,
    ESP_BoxColor = Color3.fromRGB(255, 255, 255),
    ESP_NameColor = Color3.fromRGB(255, 255, 255),
    ESP_TracerColor = Color3.fromRGB(255, 255, 255),
    ESP_ChamsFillColor = Color3.fromRGB(255, 50, 50),
    ESP_ChamsOutlineColor = Color3.fromRGB(255, 255, 255),
    ESP_ChamsFillTransparency = 0.5,
    Fullbright = false,
    Watermark = true,

    -- Aimbot Options
    Aimbot_Enabled = false,
    Aimbot_Key = Enum.UserInputType.MouseButton2,
    Aimbot_Smoothness = 0.15,
    Aimbot_FOV = 90,
    Aimbot_ShowFOV = false,
    Aimbot_TargetPart = "Head",
    Aimbot_Prediction = false,
    Aimbot_PredictionTime = 0.1,

    -- Triggerbot
    Trigger_Enabled = false,
    Trigger_Delay = 0.05,

    -- Hitbox Expander
    Hitbox_Enabled = false,
    Hitbox_Size = 5,
    Hitbox_Preview = false,

    -- Registro de remotes (herramienta de análisis)
    RemoteLog = false,

    -- Listas (runtime, no se guardan en presets)
    Whitelist = {},
    Blacklist = {},
    LockedTarget = nil,
    OrbitTarget = nil,
    SpectatingPlayer = nil
}

-- Datos dependientes del build de Rivals. nil = SIN CARGAR (no es lo mismo que 0 o false).
-- Silent aim, skins y armas/munición se activan solo cuando estos campos tengan valores reales.
local RivalsData = {
    ShotRemote = nil,   -- remote que dispara el cliente al disparar: falta, usar el registro de remotes
    SkinData = nil,     -- tabla/módulo de skins equipadas: falta, usar el volcado de ReplicatedStorage
    WeaponModule = nil, -- módulo de armas (munición, cadencia): falta, usar el volcado de ReplicatedStorage
}

local Connections = {}
local ESP_Cache = {}
local ToggleCallbacks = {}

local FOVCircle = Drawing.new("Circle")
FOVCircle.Thickness = 1.5
FOVCircle.Filled = false
FOVCircle.Visible = false

-- Sistema de Archivos para Presets
local FolderName = "DeathNoteHub_Presets"
pcall(function()
    if not isfolder(FolderName) then
        makefolder(FolderName)
    end
end)

local Watermark = Drawing.new("Text")
Watermark.Size = 14
Watermark.Outline = true
Watermark.Position = Vector2.new(10, 10)
Watermark.Visible = false

local Registry = {} -- [clave de Config] = función que actualiza el control del menú (para cargar presets)

-- =================================================================
-- RESTAURACIÓN DE VALORES ORIGINALES
-- Cada función guarda el valor original la primera vez que se activa y lo devuelve al apagarla.
-- =================================================================
local function NewWeakTable()
    return setmetatable({}, {__mode = "k"})
end

local HitboxOriginals = NewWeakTable()  -- [BasePart] = {Size, Transparency, Color, CanCollide}
local NoclipOriginals = NewWeakTable()  -- [BasePart] = true (partes que colisionaban antes)
local SpeedOriginals = NewWeakTable()   -- [Humanoid] = WalkSpeed
local JumpOriginals = NewWeakTable()    -- [Humanoid] = {UseJumpPower, JumpPower}
local LightingOriginal = nil            -- tabla de propiedades de Lighting
local GravityOriginal = nil
local FOVOriginal = nil
local flyBodyVel, flyBodyGyro

local function RestoreHitbox(part)
    local original = HitboxOriginals[part]
    if original then
        pcall(function()
            part.Size = original.Size
            part.Transparency = original.Transparency
            part.Color = original.Color
            part.CanCollide = original.CanCollide
        end)
        HitboxOriginals[part] = nil
    end
end

local function RestoreHitboxes()
    for part in pairs(HitboxOriginals) do RestoreHitbox(part) end
end

local function RestoreHumanoids()
    for humanoid, speed in pairs(SpeedOriginals) do
        pcall(function() humanoid.WalkSpeed = speed end)
        SpeedOriginals[humanoid] = nil
    end
    for humanoid, original in pairs(JumpOriginals) do
        pcall(function()
            humanoid.UseJumpPower = original.UseJumpPower
            humanoid.JumpPower = original.JumpPower
        end)
        JumpOriginals[humanoid] = nil
    end
end

local function RestoreNoclip()
    for part in pairs(NoclipOriginals) do
        pcall(function() part.CanCollide = true end)
        NoclipOriginals[part] = nil
    end
end

local function RestoreLighting()
    if LightingOriginal then
        for property, value in pairs(LightingOriginal) do
            pcall(function() Lighting[property] = value end)
        end
        LightingOriginal = nil
    end
end

local function RestoreGravity()
    if GravityOriginal then
        Workspace.Gravity = GravityOriginal
        GravityOriginal = nil
    end
end

local function RestoreFOV()
    if FOVOriginal then
        Camera.FieldOfView = FOVOriginal
        FOVOriginal = nil
    end
end

local function StopFly()
    if flyBodyVel then flyBodyVel:Destroy(); flyBodyVel = nil end
    if flyBodyGyro then flyBodyGyro:Destroy(); flyBodyGyro = nil end
end

local function RestoreAll()
    RestoreHitboxes()
    RestoreHumanoids()
    RestoreNoclip()
    RestoreLighting()
    RestoreGravity()
    RestoreFOV()
    StopFly()
end

local function DestroyESPObjects(esp)
    for _, drawing in ipairs(esp.Drawings) do pcall(function() drawing:Remove() end) end
    for _, line in ipairs(esp.Skeleton) do pcall(function() line:Remove() end) end
    if esp.Highlight then pcall(function() esp.Highlight:Destroy() end) end
end

local function UnloadScript()
    -- Si el hook de remotes llegó a instalarse, no se puede quitar: queda en modo transparente.
    Config.RemoteLog = false

    for _, conn in ipairs(Connections) do
        if conn and conn.Connected then conn:Disconnect() end
    end

    pcall(RestoreAll)
    pcall(function() FOVCircle:Remove() end)
    pcall(function() Watermark:Remove() end)

    for player, esp in pairs(ESP_Cache) do
        DestroyESPObjects(esp)
        ESP_Cache[player] = nil
    end

    Camera.CameraSubject = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid") or Camera.CameraSubject

    if CoreGui:FindFirstChild("DeathNoteUI") then
        CoreGui.DeathNoteUI:Destroy()
    end
end

Env.DeathNoteHub_Unload = UnloadScript


-- =================================================================
-- SISTEMA DE LOGIN
-- =================================================================
local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "DeathNoteUI"
ScreenGui.Parent = CoreGui
ScreenGui.ResetOnSpawn = false

local LoginFrame = Instance.new("Frame")
LoginFrame.Name = "LoginFrame"
LoginFrame.Size = UDim2.new(0, 320, 0, 160)
LoginFrame.Position = UDim2.new(0.5, -160, 0.5, -80)
LoginFrame.BackgroundColor3 = Color3.fromRGB(22, 20, 28)
LoginFrame.BorderSizePixel = 0
LoginFrame.Active = true
LoginFrame.Draggable = true
LoginFrame.Parent = ScreenGui

local LoginStroke = Instance.new("UIStroke")
LoginStroke.Color = Color3.fromRGB(50, 45, 65)
LoginStroke.Thickness = 1
LoginStroke.Parent = LoginFrame

local LoginTopBar = Instance.new("Frame")
LoginTopBar.Size = UDim2.new(1, 0, 0, 24)
LoginTopBar.BackgroundColor3 = Color3.fromRGB(28, 25, 36)
LoginTopBar.BorderSizePixel = 0
LoginTopBar.Parent = LoginFrame

local LoginTitle = Instance.new("TextLabel")
LoginTitle.Size = UDim2.new(1, -10, 1, 0)
LoginTitle.Position = UDim2.new(0, 8, 0, 0)
LoginTitle.BackgroundTransparency = 1
LoginTitle.Text = "Misty - Autenticación"
LoginTitle.TextColor3 = Color3.fromRGB(200, 200, 210)
LoginTitle.Font = Enum.Font.Code
LoginTitle.TextSize = 11
LoginTitle.TextXAlignment = Enum.TextXAlignment.Left
LoginTitle.Parent = LoginTopBar

local PassBox = Instance.new("TextBox")
PassBox.Size = UDim2.new(0, 280, 0, 30)
PassBox.Position = UDim2.new(0.5, -140, 0, 45)
PassBox.BackgroundColor3 = Color3.fromRGB(15, 13, 20)
PassBox.BorderSizePixel = 0
PassBox.Text = ""
PassBox.PlaceholderText = "Contraseña (24)"
PassBox.PlaceholderColor3 = Color3.fromRGB(90, 85, 110)
PassBox.TextColor3 = Color3.fromRGB(220, 220, 230)
PassBox.Font = Enum.Font.Code
PassBox.TextSize = 11
PassBox.ClearTextOnFocus = false
PassBox.Parent = LoginFrame

local PassStroke = Instance.new("UIStroke")
PassStroke.Color = Color3.fromRGB(45, 40, 60)
PassStroke.Thickness = 1
PassStroke.Parent = PassBox

local LoginBtn = Instance.new("TextButton")
LoginBtn.Size = UDim2.new(0, 280, 0, 30)
LoginBtn.Position = UDim2.new(0.5, -140, 0, 95)
LoginBtn.BackgroundColor3 = Color3.fromRGB(115, 80, 160)
LoginBtn.BorderSizePixel = 0
LoginBtn.Text = "INGRESAR"
LoginBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
LoginBtn.Font = Enum.Font.Code
LoginBtn.TextSize = 11
LoginBtn.Parent = LoginFrame

local MainFrame = Instance.new("Frame")
MainFrame.Name = "MainFrame"
MainFrame.Size = UDim2.new(0, 720, 0, 480)
MainFrame.Position = UDim2.new(0.5, -360, 0.5, -240)
MainFrame.BackgroundColor3 = Color3.fromRGB(22, 20, 28)
MainFrame.BorderSizePixel = 0
MainFrame.Active = true
MainFrame.Draggable = true
MainFrame.Visible = false
MainFrame.Parent = ScreenGui

local MainStroke = Instance.new("UIStroke")
MainStroke.Color = Color3.fromRGB(50, 45, 65)
MainStroke.Thickness = 1
MainStroke.Parent = MainFrame

LoginBtn.MouseButton1Click:Connect(function()
    if PassBox.Text == "24" then
        TweenService:Create(LoginFrame, TweenInfo.new(0.3), {Position = UDim2.new(0.5, -160, 1.5, 0)}):Play()
        task.wait(0.3)
        LoginFrame:Destroy()
        MainFrame.Visible = true
    else
        PassBox.Text = ""
        PassBox.PlaceholderText = "Contraseña Incorrecta"
        PassBox.PlaceholderColor3 = Color3.fromRGB(255, 80, 80)
    end
end)

-- =================================================================
-- INTERFAZ PRINCIPAL
-- =================================================================
local Header = Instance.new("Frame")
Header.Size = UDim2.new(1, 0, 0, 30)
Header.BackgroundColor3 = Color3.fromRGB(28, 25, 36)
Header.BorderSizePixel = 0
Header.Parent = MainFrame

local BrandLabel = Instance.new("TextLabel")
BrandLabel.Size = UDim2.new(0, 200, 1, 0)
BrandLabel.Position = UDim2.new(0, 12, 0, 0)
BrandLabel.BackgroundTransparency = 1
BrandLabel.Text = "Misty // DEATH NOTE HUB"
BrandLabel.TextColor3 = Color3.fromRGB(220, 220, 220)
BrandLabel.Font = Enum.Font.Code
BrandLabel.TextSize = 11
BrandLabel.TextXAlignment = Enum.TextXAlignment.Left
BrandLabel.Parent = Header

local CloseBtn = Instance.new("TextButton")
CloseBtn.Size = UDim2.new(0, 30, 0, 30)
CloseBtn.Position = UDim2.new(1, -30, 0, 0)
CloseBtn.BackgroundColor3 = Color3.fromRGB(28, 25, 36)
CloseBtn.BorderSizePixel = 0
CloseBtn.Text = "✕"
CloseBtn.TextColor3 = Color3.fromRGB(255, 80, 80)
CloseBtn.Font = Enum.Font.Code
CloseBtn.TextSize = 11
CloseBtn.Parent = Header

CloseBtn.MouseButton1Click:Connect(function()
    MainFrame.Visible = false
end)

local MainTabsBar = Instance.new("ScrollingFrame")
MainTabsBar.Size = UDim2.new(1, -16, 0, 30)
MainTabsBar.Position = UDim2.new(0, 8, 0, 36)
MainTabsBar.BackgroundColor3 = Color3.fromRGB(15, 13, 20)
MainTabsBar.BorderSizePixel = 0
MainTabsBar.ScrollBarThickness = 1
MainTabsBar.CanvasSize = UDim2.new(0, 704, 0, 0)
MainTabsBar.Parent = MainFrame

local MainTabsLayout = Instance.new("UIListLayout")
MainTabsLayout.FillDirection = Enum.FillDirection.Horizontal
MainTabsLayout.Padding = UDim.new(0, 3)
MainTabsLayout.Parent = MainTabsBar

local Container = Instance.new("Frame")
Container.Size = UDim2.new(1, -16, 1, -78)
Container.Position = UDim2.new(0, 8, 0, 70)
Container.BackgroundColor3 = Color3.fromRGB(15, 13, 20)
Container.BorderSizePixel = 0
Container.Parent = MainFrame

local ContainerStroke = Instance.new("UIStroke")
ContainerStroke.Color = Color3.fromRGB(35, 30, 48)
ContainerStroke.Thickness = 1
ContainerStroke.Parent = Container

local Pages = {}

local function UpdateUIColors()
    LoginStroke.Color = Config.AccentColor
    LoginBtn.BackgroundColor3 = Config.AccentColor
    MainStroke.Color = Config.AccentColor
    for _, tab in pairs(Pages) do
        if tab.View.Visible then
            tab.Button.BackgroundColor3 = Config.AccentColor
        end
    end
end

local function CreateTab(name)
    local TabBtn = Instance.new("TextButton")
    TabBtn.Size = UDim2.new(0, 74, 1, 0)
    TabBtn.BackgroundColor3 = Color3.fromRGB(22, 20, 28)
    TabBtn.BorderSizePixel = 0
    TabBtn.Text = name
    TabBtn.TextColor3 = Color3.fromRGB(150, 150, 175)
    TabBtn.Font = Enum.Font.Code
    TabBtn.TextSize = 10
    TabBtn.Parent = MainTabsBar

    local Page = Instance.new("ScrollingFrame")
    Page.Size = UDim2.new(1, 0, 1, 0)
    Page.BackgroundTransparency = 1
    Page.ScrollBarThickness = 3
    Page.ScrollBarImageColor3 = Config.AccentColor
    Page.Visible = false
    Page.Parent = Container
    Page.CanvasSize = UDim2.new(0, 0, 0, 0)

    local PageLayout = Instance.new("UIListLayout")
    PageLayout.Padding = UDim.new(0, 8)
    PageLayout.Parent = Page

    local PagePadding = Instance.new("UIPadding")
    PagePadding.PaddingTop = UDim.new(0, 10)
    PagePadding.PaddingLeft = UDim.new(0, 10)
    PagePadding.PaddingRight = UDim.new(0, 10)
    PagePadding.Parent = Page

    PageLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
        Page.CanvasSize = UDim2.new(0, 0, 0, PageLayout.AbsoluteContentSize.Y + 15)
    end)

    Pages[name] = {Button = TabBtn, View = Page}

    TabBtn.MouseButton1Click:Connect(function()
        for _, tab in pairs(Pages) do
            tab.View.Visible = false
            tab.Button.BackgroundColor3 = Color3.fromRGB(22, 20, 28)
            tab.Button.TextColor3 = Color3.fromRGB(150, 150, 175)
        end
        Page.Visible = true
        TabBtn.BackgroundColor3 = Config.AccentColor
        TabBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
    end)

    return Page
end

local CombatTab   = CreateTab("Aimbot")
local VisualsTab  = CreateTab("Visuals")
local ColorsTab   = CreateTab("Colors")
local RageTab     = CreateTab("Rage")
local PlayerTab   = CreateTab("Player")
local PlayersTab  = CreateTab("Players")
local ConfigTab   = CreateTab("Config")
local PresetsTab  = CreateTab("Presets")
local RivalsTab   = CreateTab("Rivals")

Pages["Aimbot"].View.Visible = true
Pages["Aimbot"].Button.BackgroundColor3 = Config.AccentColor
Pages["Aimbot"].Button.TextColor3 = Color3.fromRGB(255, 255, 255)

local function AddToggle(parent, text, defaultState, callback)
    local Frame = Instance.new("Frame")
    Frame.Size = UDim2.new(1, -10, 0, 36)
    Frame.BackgroundColor3 = Color3.fromRGB(22, 20, 28)
    Frame.BorderSizePixel = 0
    Frame.Parent = parent

    local Stroke = Instance.new("UIStroke")
    Stroke.Color = Color3.fromRGB(35, 30, 48)
    Stroke.Thickness = 1
    Stroke.Parent = Frame

    local Label = Instance.new("TextLabel")
    Label.Size = UDim2.new(0.7, 0, 1, 0)
    Label.Position = UDim2.new(0, 12, 0, 0)
    Label.BackgroundTransparency = 1
    Label.Text = text
    Label.TextColor3 = Color3.fromRGB(220, 220, 235)
    Label.Font = Enum.Font.Code
    Label.TextSize = 11
    Label.TextXAlignment = Enum.TextXAlignment.Left
    Label.Parent = Frame

    local Btn = Instance.new("TextButton")
    Btn.Size = UDim2.new(0, 40, 0, 18)
    Btn.Position = UDim2.new(1, -50, 0.5, -9)
    Btn.BackgroundColor3 = defaultState and Config.AccentColor or Color3.fromRGB(35, 30, 48)
    Btn.BorderSizePixel = 0
    Btn.Text = ""
    Btn.Parent = Frame

    local state = defaultState
    local function SetState(newState)
        state = newState
        Btn.BackgroundColor3 = state and Config.AccentColor or Color3.fromRGB(35, 30, 48)
        callback(state)
    end

    Btn.MouseButton1Click:Connect(function()
        SetState(not state)
    end)

    return SetState
end

local function AddSlider(parent, text, min, max, default, decimals, callback)
    local Frame = Instance.new("Frame")
    Frame.Size = UDim2.new(1, -10, 0, 50)
    Frame.BackgroundColor3 = Color3.fromRGB(22, 20, 28)
    Frame.BorderSizePixel = 0
    Frame.Parent = parent

    local Stroke = Instance.new("UIStroke")
    Stroke.Color = Color3.fromRGB(35, 30, 48)
    Stroke.Thickness = 1
    Stroke.Parent = Frame

    local Label = Instance.new("TextLabel")
    Label.Size = UDim2.new(0.6, 0, 0, 20)
    Label.Position = UDim2.new(0, 12, 0, 6)
    Label.BackgroundTransparency = 1
    Label.Text = text
    Label.TextColor3 = Color3.fromRGB(220, 220, 235)
    Label.Font = Enum.Font.Code
    Label.TextSize = 11
    Label.TextXAlignment = Enum.TextXAlignment.Left
    Label.Parent = Frame

    local ValLabel = Instance.new("TextLabel")
    ValLabel.Size = UDim2.new(0.3, 0, 0, 20)
    ValLabel.Position = UDim2.new(0.7, -12, 0, 6)
    ValLabel.BackgroundTransparency = 1
    ValLabel.Text = tostring(default)
    ValLabel.TextColor3 = Config.AccentColor
    ValLabel.Font = Enum.Font.Code
    ValLabel.TextSize = 11
    ValLabel.TextXAlignment = Enum.TextXAlignment.Right
    ValLabel.Parent = Frame

    local SliderBar = Instance.new("Frame")
    SliderBar.Size = UDim2.new(1, -24, 0, 5)
    SliderBar.Position = UDim2.new(0, 12, 0, 34)
    SliderBar.BackgroundColor3 = Color3.fromRGB(35, 30, 48)
    SliderBar.BorderSizePixel = 0
    SliderBar.Parent = Frame

    local Fill = Instance.new("Frame")
    Fill.Size = UDim2.new((default - min) / (max - min), 0, 1, 0)
    Fill.BackgroundColor3 = Config.AccentColor
    Fill.BorderSizePixel = 0
    Fill.Parent = SliderBar

    local dragging = false
    local function UpdateInput(input)
        local pos = math.clamp((input.Position.X - SliderBar.AbsolutePosition.X) / SliderBar.AbsoluteSize.X, 0, 1)
        local value = min + (max - min) * pos
        if decimals then
            value = tonumber(string.format("%.2f", value))
        else
            value = math.floor(value)
        end
        Fill.Size = UDim2.new(pos, 0, 1, 0)
        ValLabel.Text = tostring(value)
        callback(value)
    end

    SliderBar.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 then
            dragging = true
            UpdateInput(input)
        end
    end)

    table.insert(Connections, UserInputService.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 then dragging = false end
    end))

    table.insert(Connections, UserInputService.InputChanged:Connect(function(input)
        if dragging and input.UserInputType == Enum.UserInputType.MouseMovement then
            UpdateInput(input)
        end
    end))

    -- Fija un valor desde código (por ejemplo al cargar un preset): limita al rango y actualiza el menú
    local function SetValue(value)
        value = math.clamp(value, min, max)
        if decimals then
            value = tonumber(string.format("%.2f", value))
        else
            value = math.floor(value)
        end
        Fill.Size = UDim2.new((value - min) / (max - min), 0, 1, 0)
        ValLabel.Text = tostring(value)
        callback(value)
    end

    return SetValue
end

local function AddButton(parent, text, callback)
    local Btn = Instance.new("TextButton")
    Btn.Size = UDim2.new(1, -10, 0, 36)
    Btn.BackgroundColor3 = Color3.fromRGB(26, 23, 34)
    Btn.BorderSizePixel = 0
    Btn.Text = text
    Btn.TextColor3 = Color3.fromRGB(255, 255, 255)
    Btn.Font = Enum.Font.Code
    Btn.TextSize = 11
    Btn.Parent = parent

    local Stroke = Instance.new("UIStroke")
    Stroke.Color = Color3.fromRGB(35, 30, 48)
    Stroke.Thickness = 1
    Stroke.Parent = Btn

    Btn.MouseButton1Click:Connect(callback)
    return Btn
end

local function AddKeybind(parent, text, defaultKey, callback)
    local Frame = Instance.new("Frame")
    Frame.Size = UDim2.new(1, -10, 0, 36)
    Frame.BackgroundColor3 = Color3.fromRGB(22, 20, 28)
    Frame.BorderSizePixel = 0
    Frame.Parent = parent

    local Stroke = Instance.new("UIStroke")
    Stroke.Color = Color3.fromRGB(35, 30, 48)
    Stroke.Thickness = 1
    Stroke.Parent = Frame

    local Label = Instance.new("TextLabel")
    Label.Size = UDim2.new(0.6, 0, 1, 0)
    Label.Position = UDim2.new(0, 12, 0, 0)
    Label.BackgroundTransparency = 1
    Label.Text = text
    Label.TextColor3 = Color3.fromRGB(220, 220, 235)
    Label.Font = Enum.Font.Code
    Label.TextSize = 11
    Label.TextXAlignment = Enum.TextXAlignment.Left
    Label.Parent = Frame

    local BindBtn = Instance.new("TextButton")
    BindBtn.Size = UDim2.new(0, 85, 0, 22)
    BindBtn.Position = UDim2.new(1, -95, 0.5, -11)
    BindBtn.BackgroundColor3 = Color3.fromRGB(30, 26, 40)
    BindBtn.BorderSizePixel = 0
    BindBtn.Text = typeof(defaultKey) == "EnumItem" and defaultKey.Name or tostring(defaultKey)
    BindBtn.TextColor3 = Config.AccentColor
    BindBtn.Font = Enum.Font.Code
    BindBtn.TextSize = 11
    BindBtn.Parent = Frame

    local listening = false
    BindBtn.MouseButton1Click:Connect(function()
        listening = true
        BindBtn.Text = "..."
        BindBtn.TextColor3 = Color3.fromRGB(255, 200, 0)
    end)

    table.insert(Connections, UserInputService.InputBegan:Connect(function(input)
        if listening then
            local key = nil
            if input.UserInputType == Enum.UserInputType.Keyboard then
                key = input.KeyCode
            elseif input.UserInputType == Enum.UserInputType.MouseButton1 or 
                   input.UserInputType == Enum.UserInputType.MouseButton2 or 
                   input.UserInputType == Enum.UserInputType.MouseButton3 then
                key = input.UserInputType
            end

            if key then
                listening = false
                BindBtn.Text = key.Name
                BindBtn.TextColor3 = Config.AccentColor
                callback(key)
            end
        end
    end))

    return function(key)
        BindBtn.Text = key.Name
        callback(key)
    end
end

local function AddDropdown(parent, text, options, defaultOption, callback)
    local Frame = Instance.new("Frame")
    Frame.Size = UDim2.new(1, -10, 0, 36)
    Frame.BackgroundColor3 = Color3.fromRGB(22, 20, 28)
    Frame.BorderSizePixel = 0
    Frame.Parent = parent

    local Stroke = Instance.new("UIStroke")
    Stroke.Color = Color3.fromRGB(35, 30, 48)
    Stroke.Thickness = 1
    Stroke.Parent = Frame

    local Label = Instance.new("TextLabel")
    Label.Size = UDim2.new(0.5, 0, 1, 0)
    Label.Position = UDim2.new(0, 12, 0, 0)
    Label.BackgroundTransparency = 1
    Label.Text = text
    Label.TextColor3 = Color3.fromRGB(220, 220, 235)
    Label.Font = Enum.Font.Code
    Label.TextSize = 11
    Label.TextXAlignment = Enum.TextXAlignment.Left
    Label.Parent = Frame

    local currentIndex = 1
    for i, opt in ipairs(options) do
        if opt == defaultOption then currentIndex = i end
    end

    local DropBtn = Instance.new("TextButton")
    DropBtn.Size = UDim2.new(0, 110, 0, 22)
    DropBtn.Position = UDim2.new(1, -120, 0.5, -11)
    DropBtn.BackgroundColor3 = Color3.fromRGB(30, 26, 40)
    DropBtn.BorderSizePixel = 0
    DropBtn.Text = options[currentIndex]
    DropBtn.TextColor3 = Config.AccentColor
    DropBtn.Font = Enum.Font.Code
    DropBtn.TextSize = 11
    DropBtn.Parent = Frame

    DropBtn.MouseButton1Click:Connect(function()
        currentIndex = (currentIndex % #options) + 1
        local selected = options[currentIndex]
        DropBtn.Text = selected
        callback(selected)
    end)

    return function(option)
        for i, opt in ipairs(options) do
            if opt == option then
                currentIndex = i
                DropBtn.Text = opt
                callback(opt)
                return
            end
        end
    end
end

-- =================================================================
-- COMPONENTES NUEVOS DEL MENÚ
-- =================================================================
local function Reg(key, setter)
    Registry[key] = setter
    return setter
end

local NotifyHolder = Instance.new("Frame")
NotifyHolder.Name = "NotifyHolder"
NotifyHolder.Size = UDim2.new(0, 280, 1, -20)
NotifyHolder.Position = UDim2.new(1, -290, 0, 10)
NotifyHolder.BackgroundTransparency = 1
NotifyHolder.Parent = ScreenGui

local NotifyLayout = Instance.new("UIListLayout")
NotifyLayout.Padding = UDim.new(0, 6)
NotifyLayout.VerticalAlignment = Enum.VerticalAlignment.Bottom
NotifyLayout.Parent = NotifyHolder

local function Notify(text)
    local Label = Instance.new("TextLabel")
    Label.Size = UDim2.new(1, 0, 0, 40)
    Label.BackgroundColor3 = Color3.fromRGB(22, 20, 28)
    Label.BorderSizePixel = 0
    Label.Text = text
    Label.TextColor3 = Color3.fromRGB(220, 220, 235)
    Label.Font = Enum.Font.Code
    Label.TextSize = 11
    Label.TextWrapped = true
    Label.Parent = NotifyHolder

    local Stroke = Instance.new("UIStroke")
    Stroke.Color = Config.AccentColor
    Stroke.Thickness = 1
    Stroke.Parent = Label

    task.delay(4, function()
        if Label.Parent then
            TweenService:Create(Label, TweenInfo.new(0.4), {BackgroundTransparency = 1, TextTransparency = 1}):Play()
            task.wait(0.4)
            Label:Destroy()
        end
    end)
end

local function AddLabel(parent, text, height)
    local Label = Instance.new("TextLabel")
    Label.Size = UDim2.new(1, -10, 0, height or 48)
    Label.BackgroundColor3 = Color3.fromRGB(22, 20, 28)
    Label.BorderSizePixel = 0
    Label.Text = text
    Label.TextColor3 = Color3.fromRGB(170, 170, 190)
    Label.Font = Enum.Font.Code
    Label.TextSize = 11
    Label.TextWrapped = true
    Label.TextXAlignment = Enum.TextXAlignment.Left
    Label.TextYAlignment = Enum.TextYAlignment.Top
    Label.Parent = parent

    local Padding = Instance.new("UIPadding")
    Padding.PaddingLeft = UDim.new(0, 12)
    Padding.PaddingTop = UDim.new(0, 8)
    Padding.PaddingRight = UDim.new(0, 8)
    Padding.Parent = Label

    local Stroke = Instance.new("UIStroke")
    Stroke.Color = Color3.fromRGB(35, 30, 48)
    Stroke.Thickness = 1
    Stroke.Parent = Label
    return Label
end

-- Selector de color con tres deslizadores (R, G, B). Devuelve una función que fija el color completo.
local function AddColorRGB(parent, text, key)
    local initial = Config[key]
    local channels = {}

    local function Update(channel, value)
        local current = Config[key]
        local r, g, b = current.R * 255, current.G * 255, current.B * 255
        if channel == "R" then r = value elseif channel == "G" then g = value else b = value end
        Config[key] = Color3.fromRGB(r, g, b)
    end

    channels.R = AddSlider(parent, text .. " (R)", 0, 255, math.floor(initial.R * 255 + 0.5), false, function(v) Update("R", v) end)
    channels.G = AddSlider(parent, text .. " (G)", 0, 255, math.floor(initial.G * 255 + 0.5), false, function(v) Update("G", v) end)
    channels.B = AddSlider(parent, text .. " (B)", 0, 255, math.floor(initial.B * 255 + 0.5), false, function(v) Update("B", v) end)

    return Reg(key, function(color)
        channels.R(color.R * 255)
        channels.G(color.G * 255)
        channels.B(color.B * 255)
    end)
end

-- =================================================================
-- LLENADO DE PESTAÑAS
-- =================================================================
-- Combate
Reg("Aimbot_Enabled", AddToggle(CombatTab, "Aimbot", Config.Aimbot_Enabled, function(s) Config.Aimbot_Enabled = s end))
Reg("Aimbot_Key", AddKeybind(CombatTab, "Tecla de Aimbot", Config.Aimbot_Key, function(k) Config.Aimbot_Key = k end))
Reg("Aimbot_TargetPart", AddDropdown(CombatTab, "Parte del cuerpo (Aimbot)", {"Head", "HumanoidRootPart", "UpperTorso", "Torso"}, Config.Aimbot_TargetPart, function(v) Config.Aimbot_TargetPart = v end))
Reg("Aimbot_Smoothness", AddSlider(CombatTab, "Suavidad", 0.01, 1.0, Config.Aimbot_Smoothness, true, function(v) Config.Aimbot_Smoothness = v end))
Reg("Aimbot_ShowFOV", AddToggle(CombatTab, "Mostrar FOV", Config.Aimbot_ShowFOV, function(s) Config.Aimbot_ShowFOV = s end))
Reg("Aimbot_FOV", AddSlider(CombatTab, "Radio FOV (píxeles)", 5, 800, Config.Aimbot_FOV, false, function(v) Config.Aimbot_FOV = v end))
Reg("Aimbot_Prediction", AddToggle(CombatTab, "Predicción de movimiento", Config.Aimbot_Prediction, function(s) Config.Aimbot_Prediction = s end))
Reg("Aimbot_PredictionTime", AddSlider(CombatTab, "Tiempo de predicción (s, sin calibrar)", 0.01, 0.5, Config.Aimbot_PredictionTime, true, function(v) Config.Aimbot_PredictionTime = v end))
Reg("TeamCheck", AddToggle(CombatTab, "Ignorar compañeros de equipo", Config.TeamCheck, function(s) Config.TeamCheck = s end))
Reg("WallCheck", AddToggle(CombatTab, "Chequeo de paredes (línea de visión)", Config.WallCheck, function(s) Config.WallCheck = s end))
Reg("MaxDistance", AddSlider(CombatTab, "Distancia máxima de objetivo (studs)", 50, 3000, Config.MaxDistance, false, function(v) Config.MaxDistance = v end))
Reg("Trigger_Enabled", AddToggle(CombatTab, "Triggerbot", Config.Trigger_Enabled, function(s) Config.Trigger_Enabled = s end))
Reg("Trigger_Delay", AddSlider(CombatTab, "Retardo del triggerbot (s)", 0, 0.5, Config.Trigger_Delay, true, function(v) Config.Trigger_Delay = v end))

-- Visuales
ToggleCallbacks.ESP = Reg("ESP_Enabled", AddToggle(VisualsTab, "ESP General", Config.ESP_Enabled, function(s) Config.ESP_Enabled = s end))
Reg("Keys.ESP", AddKeybind(VisualsTab, "Tecla ESP", Config.Keys.ESP, function(k) Config.Keys.ESP = k end))
Reg("ESP_Boxes", AddToggle(VisualsTab, "Cajas", Config.ESP_Boxes, function(s) Config.ESP_Boxes = s end))
Reg("ESP_Names", AddToggle(VisualsTab, "Nombres", Config.ESP_Names, function(s) Config.ESP_Names = s end))
Reg("ESP_HealthBar", AddToggle(VisualsTab, "Barra de vida", Config.ESP_HealthBar, function(s) Config.ESP_HealthBar = s end))
Reg("ESP_Tracers", AddToggle(VisualsTab, "Líneas de visión", Config.ESP_Tracers, function(s) Config.ESP_Tracers = s end))
Reg("ESP_Skeleton", AddToggle(VisualsTab, "Esqueleto", Config.ESP_Skeleton, function(s) Config.ESP_Skeleton = s end))
Reg("ESP_Distance", AddToggle(VisualsTab, "Distancia", Config.ESP_Distance, function(s) Config.ESP_Distance = s end))
Reg("ESP_Tool", AddToggle(VisualsTab, "Herramienta equipada (si es un Tool)", Config.ESP_Tool, function(s) Config.ESP_Tool = s end))
Reg("ESP_Chams", AddToggle(VisualsTab, "Chams (Highlight)", Config.ESP_Chams, function(s) Config.ESP_Chams = s end))
Reg("ESP_HideTeammates", AddToggle(VisualsTab, "Ocultar compañeros de equipo", Config.ESP_HideTeammates, function(s) Config.ESP_HideTeammates = s end))
Reg("ESP_MaxDistance", AddSlider(VisualsTab, "Distancia máxima ESP (studs)", 100, 5000, Config.ESP_MaxDistance, false, function(v) Config.ESP_MaxDistance = v end))
Reg("ESP_Thickness", AddSlider(VisualsTab, "Grosor de líneas", 1, 5, Config.ESP_Thickness, false, function(v) Config.ESP_Thickness = v end))
Reg("Fullbright", AddToggle(VisualsTab, "Iluminación total", Config.Fullbright, function(s) Config.Fullbright = s end))
Reg("FOV_Enabled", AddToggle(VisualsTab, "Campo de visión de la cámara", Config.FOV_Enabled, function(s) Config.FOV_Enabled = s end))
Reg("FOV_Value", AddSlider(VisualsTab, "Valor de FOV de cámara", 30, 120, Config.FOV_Value, false, function(v) Config.FOV_Value = v end))
Reg("Watermark", AddToggle(VisualsTab, "Marca de agua (FPS y ping)", Config.Watermark, function(s) Config.Watermark = s end))

-- Colores
AddColorRGB(ColorsTab, "Color de cajas y esqueleto", "ESP_BoxColor")
AddColorRGB(ColorsTab, "Color de nombres", "ESP_NameColor")
AddColorRGB(ColorsTab, "Color de líneas", "ESP_TracerColor")
AddColorRGB(ColorsTab, "Chams relleno", "ESP_ChamsFillColor")
AddColorRGB(ColorsTab, "Chams contorno", "ESP_ChamsOutlineColor")
Reg("ESP_ChamsFillTransparency", AddSlider(ColorsTab, "Transparencia del relleno de chams", 0, 1, Config.ESP_ChamsFillTransparency, true, function(v) Config.ESP_ChamsFillTransparency = v end))

-- Rage
Reg("Hitbox_Enabled", AddToggle(RageTab, "Ampliar hitboxes (Rage)", Config.Hitbox_Enabled, function(s) Config.Hitbox_Enabled = s end))
Reg("Hitbox_Preview", AddToggle(RageTab, "Previsualizar hitboxes", Config.Hitbox_Preview, function(s) Config.Hitbox_Preview = s end))
Reg("Hitbox_Size", AddSlider(RageTab, "Tamaño de hitbox", 1, 50, Config.Hitbox_Size, false, function(v) Config.Hitbox_Size = v end))
Reg("RapidFire", AddToggle(RageTab, "Disparo automático rápido", Config.RapidFire, function(s) Config.RapidFire = s end))

-- Jugador
ToggleCallbacks.Speed = Reg("SpeedEnabled", AddToggle(PlayerTab, "Velocidad de movimiento", Config.SpeedEnabled, function(s) Config.SpeedEnabled = s end))
Reg("Keys.Speed", AddKeybind(PlayerTab, "Tecla de velocidad", Config.Keys.Speed, function(k) Config.Keys.Speed = k end))
Reg("WalkSpeed", AddSlider(PlayerTab, "Valor de velocidad", 16, 800, Config.WalkSpeed, false, function(v) Config.WalkSpeed = v end))

ToggleCallbacks.Jump = Reg("JumpEnabled", AddToggle(PlayerTab, "Salto potenciado", Config.JumpEnabled, function(s) Config.JumpEnabled = s end))
Reg("Keys.Jump", AddKeybind(PlayerTab, "Tecla de salto", Config.Keys.Jump, function(k) Config.Keys.Jump = k end))
Reg("JumpPower", AddSlider(PlayerTab, "Valor de salto", 50, 300, Config.JumpPower, false, function(v) Config.JumpPower = v end))

Reg("Noclip", AddToggle(PlayerTab, "Atravesar paredes", Config.Noclip, function(s) Config.Noclip = s end))

ToggleCallbacks.Gravity = Reg("GravityEnabled", AddToggle(PlayerTab, "Modificar gravedad", Config.GravityEnabled, function(s) Config.GravityEnabled = s end))
Reg("Keys.Gravity", AddKeybind(PlayerTab, "Tecla de gravedad", Config.Keys.Gravity, function(k) Config.Keys.Gravity = k end))
Reg("Gravity", AddSlider(PlayerTab, "Valor de gravedad", 0, 196, Config.Gravity, false, function(v) Config.Gravity = v end))

ToggleCallbacks.SpinBot = Reg("SpinBot", AddToggle(PlayerTab, "Giro automático", Config.SpinBot, function(s) Config.SpinBot = s end))
Reg("Keys.SpinBot", AddKeybind(PlayerTab, "Tecla de giro", Config.Keys.SpinBot, function(k) Config.Keys.SpinBot = k end))
Reg("SpinSpeed", AddSlider(PlayerTab, "Velocidad de giro", 1, 100, Config.SpinSpeed, false, function(v) Config.SpinSpeed = v end))

ToggleCallbacks.Fly = Reg("FlyEnabled", AddToggle(PlayerTab, "Vuelo libre", Config.FlyEnabled, function(s) Config.FlyEnabled = s end))
Reg("Keys.Fly", AddKeybind(PlayerTab, "Tecla de vuelo", Config.Keys.Fly, function(k) Config.Keys.Fly = k end))
Reg("FlySpeed", AddSlider(PlayerTab, "Velocidad de vuelo", 10, 500, Config.FlySpeed, false, function(v) Config.FlySpeed = v end))

AddToggle(PlayerTab, "Orbit Target (Fijar con tecla)", Config.OrbitEnabled, function(s) Config.OrbitEnabled = s end)
Reg("Keys.Orbit", AddKeybind(PlayerTab, "Tecla de Orbit", Config.Keys.Orbit, function(k) Config.Keys.Orbit = k end))
Reg("OrbitSpeed", AddSlider(PlayerTab, "Velocidad de Orbit", 1, 50, Config.OrbitSpeed, false, function(v) Config.OrbitSpeed = v end))
Reg("OrbitRadius", AddSlider(PlayerTab, "Radio de Orbit (Cerca/Lejos)", 0.1, 15, Config.OrbitRadius, true, function(v) Config.OrbitRadius = v end))

local PlayersScroll = Instance.new("ScrollingFrame")
PlayersScroll.Size = UDim2.new(1, 0, 1, 0)
PlayersScroll.BackgroundTransparency = 1
PlayersScroll.ScrollBarThickness = 3
PlayersScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
PlayersScroll.Parent = PlayersTab

local PlayersLayout = Instance.new("UIListLayout")
PlayersLayout.Padding = UDim.new(0, 6)
PlayersLayout.Parent = PlayersScroll

PlayersLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
    PlayersScroll.CanvasSize = UDim2.new(0, 0, 0, PlayersLayout.AbsoluteContentSize.Y + 15)
end)

local function RefreshPlayerList()
    for _, child in ipairs(PlayersScroll:GetChildren()) do
        if child:IsA("Frame") then child:Destroy() end
    end

    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LocalPlayer then
            local PFrame = Instance.new("Frame")
            PFrame.Size = UDim2.new(1, -10, 0, 40)
            PFrame.BackgroundColor3 = Color3.fromRGB(22, 20, 28)
            PFrame.BorderSizePixel = 0
            PFrame.Parent = PlayersScroll

            local Stroke = Instance.new("UIStroke")
            Stroke.Color = Color3.fromRGB(35, 30, 48)
            Stroke.Thickness = 1
            Stroke.Parent = PFrame

            local PName = Instance.new("TextLabel")
            PName.Size = UDim2.new(0, 110, 1, 0)
            PName.Position = UDim2.new(0, 12, 0, 0)
            PName.BackgroundTransparency = 1
            PName.Text = p.Name
            PName.TextColor3 = Color3.fromRGB(220, 220, 235)
            PName.Font = Enum.Font.Code
            PName.TextSize = 11
            PName.TextXAlignment = Enum.TextXAlignment.Left
            PName.Parent = PFrame

            local TpBtn = Instance.new("TextButton")
            TpBtn.Size = UDim2.new(0, 36, 0, 24)
            TpBtn.Position = UDim2.new(1, -170, 0.5, -12)
            TpBtn.BackgroundColor3 = Color3.fromRGB(30, 26, 40)
            TpBtn.BorderSizePixel = 0
            TpBtn.Text = "TP"
            TpBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
            TpBtn.Font = Enum.Font.Code
            TpBtn.TextSize = 11
            TpBtn.Parent = PFrame

            TpBtn.MouseButton1Click:Connect(function()
                if p.Character and p.Character:FindFirstChild("HumanoidRootPart") and LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart") then
                    LocalPlayer.Character.HumanoidRootPart.CFrame = p.Character.HumanoidRootPart.CFrame + Vector3.new(0, 3, 0)
                end
            end)

            local SpecBtn = Instance.new("TextButton")
            SpecBtn.Size = UDim2.new(0, 44, 0, 24)
            SpecBtn.Position = UDim2.new(1, -130, 0.5, -12)
            SpecBtn.BackgroundColor3 = Config.SpectatingPlayer == p and Color3.fromRGB(255, 140, 40) or Color3.fromRGB(30, 26, 40)
            SpecBtn.BorderSizePixel = 0
            SpecBtn.Text = "SPEC"
            SpecBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
            SpecBtn.Font = Enum.Font.Code
            SpecBtn.TextSize = 10
            SpecBtn.Parent = PFrame

            SpecBtn.MouseButton1Click:Connect(function()
                if Config.SpectatingPlayer == p then
                    Config.SpectatingPlayer = nil
                    Camera.CameraSubject = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
                else
                    Config.SpectatingPlayer = p
                    if p.Character and p.Character:FindFirstChildOfClass("Humanoid") then
                        Camera.CameraSubject = p.Character:FindFirstChildOfClass("Humanoid")
                    end
                end
            end)

            local WlBtn = Instance.new("TextButton")
            WlBtn.Size = UDim2.new(0, 36, 0, 24)
            WlBtn.Position = UDim2.new(1, -82, 0.5, -12)
            WlBtn.BackgroundColor3 = Config.Whitelist[p] and Color3.fromRGB(0, 255, 0) or Color3.fromRGB(30, 26, 40)
            WlBtn.BorderSizePixel = 0
            WlBtn.Text = "WL"
            WlBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
            WlBtn.Font = Enum.Font.Code
            WlBtn.TextSize = 11
            WlBtn.Parent = PFrame

            WlBtn.MouseButton1Click:Connect(function()
                if Config.Whitelist[p] then
                    Config.Whitelist[p] = nil
                    WlBtn.BackgroundColor3 = Color3.fromRGB(30, 26, 40)
                else
                    Config.Whitelist[p] = true
                    Config.Blacklist[p] = nil
                    WlBtn.BackgroundColor3 = Color3.fromRGB(0, 255, 0)
                end
            end)

            local BlBtn = Instance.new("TextButton")
            BlBtn.Size = UDim2.new(0, 36, 0, 24)
            BlBtn.Position = UDim2.new(1, -42, 0.5, -12)
            BlBtn.BackgroundColor3 = Config.Blacklist[p] and Color3.fromRGB(150, 150, 150) or Color3.fromRGB(30, 26, 40)
            BlBtn.BorderSizePixel = 0
            BlBtn.Text = "BL"
            BlBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
            BlBtn.Font = Enum.Font.Code
            BlBtn.TextSize = 11
            BlBtn.Parent = PFrame

            BlBtn.MouseButton1Click:Connect(function()
                if Config.Blacklist[p] then
                    Config.Blacklist[p] = nil
                    BlBtn.BackgroundColor3 = Color3.fromRGB(30, 26, 40)
                else
                    Config.Blacklist[p] = true
                    Config.Whitelist[p] = nil
                    BlBtn.BackgroundColor3 = Color3.fromRGB(150, 150, 150)
                end
            end)
        end
    end
end

RefreshPlayerList()
table.insert(Connections, Players.PlayerAdded:Connect(RefreshPlayerList))
table.insert(Connections, Players.PlayerRemoving:Connect(RefreshPlayerList))


Reg("MenuKey", AddKeybind(ConfigTab, "Tecla del menú", Config.MenuKey, function(k) Config.MenuKey = k end))
AddButton(ConfigTab, "Cerrar / Destruir script", function()
    UnloadScript()
end)

-- =================================================================
-- PESTAÑA PRESETS (GUARDA Y CARGA TODAS LAS OPCIONES; EL MENÚ SE ACTUALIZA AL CARGAR)
-- =================================================================
local SelectedPresetName = "configuracion1"

-- Valores de ejecución que no tienen sentido guardar (jugadores, objetivos, herramientas de análisis)
local PresetExcluded = {
    Whitelist = true,
    Blacklist = true,
    LockedTarget = true,
    OrbitTarget = true,
    SpectatingPlayer = true,
    OrbitEnabled = true,
    RemoteLog = true,
}

local function SanitizePresetName(name)
    local clean = (string.gsub(name, "[^%w_%- ]", ""))
    return string.match(clean, "^%s*(.-)%s*$")
end

local function EncodeValue(value)
    local kind = typeof(value)
    if kind == "number" or kind == "boolean" or kind == "string" then
        return value
    elseif kind == "Color3" then
        return {
            kind = "Color3",
            r = math.floor(value.R * 255 + 0.5),
            g = math.floor(value.G * 255 + 0.5),
            b = math.floor(value.B * 255 + 0.5),
        }
    elseif kind == "EnumItem" then
        return {kind = "Enum", enum = tostring(value.EnumType), name = value.Name}
    end
    return nil
end

local function DecodeValue(encoded)
    if type(encoded) ~= "table" then return encoded end
    if encoded.kind == "Color3" and type(encoded.r) == "number" and type(encoded.g) == "number" and type(encoded.b) == "number" then
        return Color3.fromRGB(math.clamp(encoded.r, 0, 255), math.clamp(encoded.g, 0, 255), math.clamp(encoded.b, 0, 255))
    elseif encoded.kind == "Enum" and type(encoded.enum) == "string" and type(encoded.name) == "string" then
        local ok, item = pcall(function() return Enum[encoded.enum][encoded.name] end)
        if ok then return item end
    end
    return nil
end

local function GetConfigValue(key)
    local keyName = string.match(key, "^Keys%.(.+)$")
    if keyName then return Config.Keys[keyName] end
    return Config[key]
end

local function SetConfigValue(key, value)
    local keyName = string.match(key, "^Keys%.(.+)$")
    if keyName then Config.Keys[keyName] = value else Config[key] = value end
end

local function CollectPresetValues()
    local values = {}
    for key, value in pairs(Config) do
        if key == "Keys" then
            for keyName, keyValue in pairs(value) do
                local encoded = EncodeValue(keyValue)
                if encoded ~= nil then values["Keys." .. keyName] = encoded end
            end
        elseif not PresetExcluded[key] then
            local encoded = EncodeValue(value)
            if encoded ~= nil then values[key] = encoded end
        end
    end
    return values
end

local function ApplyPresetValues(values)
    local applied, skipped = 0, 0
    for key, encoded in pairs(values) do
        local decoded = DecodeValue(encoded)
        local current = GetConfigValue(key)
        local valid = decoded ~= nil and current ~= nil and typeof(decoded) == typeof(current) and not PresetExcluded[key]
        if valid and typeof(decoded) == "number" and (decoded ~= decoded or math.abs(decoded) == math.huge) then
            valid = false
        end
        if valid then
            local setter = Registry[key]
            if setter then setter(decoded) else SetConfigValue(key, decoded) end
            applied = applied + 1
        else
            skipped = skipped + 1
        end
    end
    return applied, skipped
end

local ConfigNameBox = Instance.new("TextBox")
ConfigNameBox.Size = UDim2.new(1, -10, 0, 36)
ConfigNameBox.BackgroundColor3 = Color3.fromRGB(22, 20, 28)
ConfigNameBox.BorderSizePixel = 0
ConfigNameBox.Text = SelectedPresetName
ConfigNameBox.PlaceholderText = "Nombre del preset..."
ConfigNameBox.TextColor3 = Color3.fromRGB(220, 220, 235)
ConfigNameBox.PlaceholderColor3 = Color3.fromRGB(90, 85, 110)
ConfigNameBox.Font = Enum.Font.Code
ConfigNameBox.TextSize = 11
ConfigNameBox.Parent = PresetsTab

local BoxStroke = Instance.new("UIStroke")
BoxStroke.Color = Color3.fromRGB(35, 30, 48)
BoxStroke.Thickness = 1
BoxStroke.Parent = ConfigNameBox

ConfigNameBox:GetPropertyChangedSignal("Text"):Connect(function()
    SelectedPresetName = ConfigNameBox.Text
end)

local FilesScroll = Instance.new("ScrollingFrame")
FilesScroll.Size = UDim2.new(1, -10, 0, 150)
FilesScroll.BackgroundColor3 = Color3.fromRGB(18, 16, 23)
FilesScroll.BorderSizePixel = 0
FilesScroll.ScrollBarThickness = 3
FilesScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
FilesScroll.Parent = PresetsTab

local FilesLayout = Instance.new("UIListLayout")
FilesLayout.Padding = UDim.new(0, 4)
FilesLayout.Parent = FilesScroll

FilesLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
    FilesScroll.CanvasSize = UDim2.new(0, 0, 0, FilesLayout.AbsoluteContentSize.Y + 10)
end)

local function RefreshPresetList()
    for _, child in ipairs(FilesScroll:GetChildren()) do
        if child:IsA("TextButton") then child:Destroy() end
    end

    local success, files = pcall(function() return listfiles(FolderName) end)
    if success and files then
        for _, file in ipairs(files) do
            local name = file:match("([^/\\]+)%.json$")
            if name then
                local FileBtn = Instance.new("TextButton")
                FileBtn.Size = UDim2.new(1, -6, 0, 30)
                FileBtn.BackgroundColor3 = Color3.fromRGB(25, 22, 32)
                FileBtn.BorderSizePixel = 0
                FileBtn.Text = name
                FileBtn.TextColor3 = Color3.fromRGB(200, 200, 215)
                FileBtn.Font = Enum.Font.Code
                FileBtn.TextSize = 11
                FileBtn.Parent = FilesScroll

                FileBtn.MouseButton1Click:Connect(function()
                    SelectedPresetName = name
                    ConfigNameBox.Text = name
                end)
            end
        end
    end
end

RefreshPresetList()

AddButton(PresetsTab, "Guardar Configuración", function()
    local name = SanitizePresetName(SelectedPresetName or "")
    if name == "" then
        Notify("Nombre de preset vacío o inválido")
        return
    end
    local ok, err = pcall(function()
        local data = {version = 1, values = CollectPresetValues()}
        writefile(FolderName .. "/" .. name .. ".json", HttpService:JSONEncode(data))
    end)
    if ok then
        RefreshPresetList()
        Notify("Preset guardado: " .. name)
    else
        Notify("No se pudo guardar el preset: " .. tostring(err))
    end
end)

AddButton(PresetsTab, "Cargar Configuración", function()
    local name = SanitizePresetName(SelectedPresetName or "")
    local path = FolderName .. "/" .. name .. ".json"
    local ok, err = pcall(function()
        if name == "" or not isfile(path) then error("el preset no existe", 0) end
        local decoded = HttpService:JSONDecode(readfile(path))
        if type(decoded) ~= "table" then error("formato de preset no válido", 0) end
        -- Los presets antiguos (v16) guardaban los valores sueltos, sin el campo "values"
        local values = type(decoded.values) == "table" and decoded.values or decoded
        local applied, skipped = ApplyPresetValues(values)
        Notify(string.format("Preset cargado: %d valores aplicados, %d omitidos", applied, skipped))
    end)
    if not ok then
        Notify("No se pudo cargar el preset: " .. tostring(err))
    end
end)

-- =================================================================
-- BUCLE PRINCIPAL & MOVIMIENTO
-- =================================================================
local windowFocused = true
table.insert(Connections, UserInputService.WindowFocused:Connect(function() windowFocused = true end))
table.insert(Connections, UserInputService.WindowFocusReleased:Connect(function() windowFocused = false end))

local flyKeys = {W = false, S = false, A = false, D = false, Space = false, Shift = false}
table.insert(Connections, UserInputService.InputBegan:Connect(function(input, gp)
    if not gp then
        if input.KeyCode == Enum.KeyCode.W then flyKeys.W = true end
        if input.KeyCode == Enum.KeyCode.S then flyKeys.S = true end
        if input.KeyCode == Enum.KeyCode.A then flyKeys.A = true end
        if input.KeyCode == Enum.KeyCode.D then flyKeys.D = true end
        if input.KeyCode == Enum.KeyCode.Space then flyKeys.Space = true end
        if input.KeyCode == Enum.KeyCode.LeftShift then flyKeys.Shift = true end
    end
end))

table.insert(Connections, UserInputService.InputEnded:Connect(function(input)
    if input.KeyCode == Enum.KeyCode.W then flyKeys.W = false end
    if input.KeyCode == Enum.KeyCode.S then flyKeys.S = false end
    if input.KeyCode == Enum.KeyCode.A then flyKeys.A = false end
    if input.KeyCode == Enum.KeyCode.D then flyKeys.D = false end
    if input.KeyCode == Enum.KeyCode.Space then flyKeys.Space = false end
    if input.KeyCode == Enum.KeyCode.LeftShift then flyKeys.Shift = false end
end))

-- Los errores de cada módulo se avisan una sola vez por consola (antes un pcall los tragaba en silencio)
local ReportedErrors = {}
local function SafeStep(name, fn, ...)
    local ok, err = pcall(fn, ...)
    if not ok and not ReportedErrors[name] then
        ReportedErrors[name] = true
        warn("[DeathNoteHub] error en " .. name .. ": " .. tostring(err))
    end
end

-- =================================================================
-- REGLAS DE OBJETIVO (compartidas por aimbot, triggerbot y hitbox)
-- =================================================================
local function IsAlive(character)
    local humanoid = character and character:FindFirstChildOfClass("Humanoid")
    return humanoid ~= nil and humanoid.Health > 0
end

-- Compañero según Player.Team. Si alguno de los dos no tiene equipo, no se considera compañero.
local function SameTeam(player)
    local mine, theirs = LocalPlayer.Team, player.Team
    if mine == nil or theirs == nil then return false end
    return mine == theirs
end

local function IsTeammate(player)
    return Config.TeamCheck and SameTeam(player)
end

local function IsValidTarget(player)
    if player == LocalPlayer or Config.Whitelist[player] or IsTeammate(player) then return false end
    return IsAlive(player.Character)
end

local WallParams = RaycastParams.new()
WallParams.FilterType = Enum.RaycastFilterType.Exclude
WallParams.IgnoreWater = true

-- Línea de visión desde la cámara hasta la parte; el personaje objetivo y el propio se excluyen del rayo.
local function IsVisible(part)
    if not Config.WallCheck then return true end
    local filter = {part.Parent}
    if LocalPlayer.Character then table.insert(filter, LocalPlayer.Character) end
    WallParams.FilterDescendantsInstances = filter
    local origin = Camera.CFrame.Position
    return Workspace:Raycast(origin, part.Position - origin, WallParams) == nil
end

local function GetClosestPlayerToMouse()
    local mousePos = UserInputService:GetMouseLocation()
    local closestPlayer = nil
    local shortestDistance = math.huge

    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= LocalPlayer and player.Character and player.Character:FindFirstChild("HumanoidRootPart") then
            local hrp = player.Character.HumanoidRootPart
            local screenPos, onScreen = Camera:WorldToViewportPoint(hrp.Position)
            if onScreen then
                local dist = (Vector2.new(screenPos.X, screenPos.Y) - mousePos).Magnitude
                if dist < shortestDistance then
                    shortestDistance = dist
                    closestPlayer = player
                end
            end
        end
    end
    return closestPlayer
end

-- =================================================================
-- MOVIMIENTO Y AJUSTES DEL JUGADOR
-- =================================================================
local orbitAngle = 0

local function UpdateMovement(dt)
    local character = LocalPlayer.Character
    local humanoid = character and character:FindFirstChildOfClass("Humanoid")
    local rootPart = character and character:FindFirstChild("HumanoidRootPart")

    if humanoid then
        if Config.SpeedEnabled then
            if SpeedOriginals[humanoid] == nil then SpeedOriginals[humanoid] = humanoid.WalkSpeed end
            humanoid.WalkSpeed = Config.WalkSpeed
        elseif SpeedOriginals[humanoid] ~= nil then
            humanoid.WalkSpeed = SpeedOriginals[humanoid]
            SpeedOriginals[humanoid] = nil
        end

        if Config.JumpEnabled then
            if JumpOriginals[humanoid] == nil then
                JumpOriginals[humanoid] = {UseJumpPower = humanoid.UseJumpPower, JumpPower = humanoid.JumpPower}
            end
            humanoid.UseJumpPower = true
            humanoid.JumpPower = Config.JumpPower
        elseif JumpOriginals[humanoid] ~= nil then
            humanoid.UseJumpPower = JumpOriginals[humanoid].UseJumpPower
            humanoid.JumpPower = JumpOriginals[humanoid].JumpPower
            JumpOriginals[humanoid] = nil
        end
    end

    if character then
        if Config.Noclip then
            for _, part in ipairs(character:GetDescendants()) do
                if part:IsA("BasePart") and part.CanCollide then
                    NoclipOriginals[part] = true
                    part.CanCollide = false
                end
            end
        elseif next(NoclipOriginals) ~= nil then
            RestoreNoclip()
        end
    end

    if Config.OrbitEnabled and Config.OrbitTarget and Config.OrbitTarget.Character and Config.OrbitTarget.Character:FindFirstChild("HumanoidRootPart") and rootPart then
        local targetHrp = Config.OrbitTarget.Character.HumanoidRootPart
        orbitAngle = orbitAngle + (Config.OrbitSpeed * dt)
        local x = targetHrp.Position.X + math.cos(orbitAngle) * Config.OrbitRadius
        local z = targetHrp.Position.Z + math.sin(orbitAngle) * Config.OrbitRadius
        local y = targetHrp.Position.Y
        rootPart.CFrame = CFrame.new(Vector3.new(x, y, z), targetHrp.Position)
        rootPart.Velocity = Vector3.new(0, 0, 0)
    end

    if Config.SpinBot and rootPart and not Config.OrbitEnabled then
        rootPart.CFrame = rootPart.CFrame * CFrame.Angles(0, math.rad(Config.SpinSpeed), 0)
    end

    if Config.FlyEnabled and rootPart and not Config.OrbitEnabled then
        if not flyBodyVel then
            flyBodyVel = Instance.new("BodyVelocity", rootPart)
            flyBodyVel.MaxForce = Vector3.new(math.huge, math.huge, math.huge)
            flyBodyGyro = Instance.new("BodyGyro", rootPart)
            flyBodyGyro.MaxTorque = Vector3.new(math.huge, math.huge, math.huge)
        end
        flyBodyGyro.CFrame = Camera.CFrame
        local moveDir = Vector3.new(0, 0, 0)
        if flyKeys.W then moveDir = moveDir + Camera.CFrame.LookVector end
        if flyKeys.S then moveDir = moveDir - Camera.CFrame.LookVector end
        if flyKeys.A then moveDir = moveDir - Camera.CFrame.RightVector end
        if flyKeys.D then moveDir = moveDir + Camera.CFrame.RightVector end
        if flyKeys.Space then moveDir = moveDir + Vector3.new(0, 1, 0) end
        if flyKeys.Shift then moveDir = moveDir - Vector3.new(0, 1, 0) end
        flyBodyVel.Velocity = moveDir * Config.FlySpeed
    else
        StopFly()
    end

    if Config.GravityEnabled then
        if GravityOriginal == nil then GravityOriginal = Workspace.Gravity end
        Workspace.Gravity = Config.Gravity
    else
        RestoreGravity()
    end

    if Config.FOV_Enabled then
        if FOVOriginal == nil then FOVOriginal = Camera.FieldOfView end
        Camera.FieldOfView = Config.FOV_Value
    else
        RestoreFOV()
    end

    if Config.Fullbright then
        if LightingOriginal == nil then
            LightingOriginal = {
                Ambient = Lighting.Ambient,
                OutdoorAmbient = Lighting.OutdoorAmbient,
                Brightness = Lighting.Brightness,
                GlobalShadows = Lighting.GlobalShadows,
            }
        end
        Lighting.Ambient = Color3.fromRGB(255, 255, 255)
        Lighting.OutdoorAmbient = Color3.fromRGB(255, 255, 255)
        Lighting.Brightness = 2
        Lighting.GlobalShadows = false
    else
        RestoreLighting()
    end

    if Config.RapidFire and character then
        local tool = character:FindFirstChildOfClass("Tool")
        if tool then
            pcall(function() tool:Activate() end)
        end
    end
end

-- =================================================================
-- HITBOX EXPANDER (respeta lista blanca y compañeros; restaura al apagar)
-- =================================================================
local function UpdateHitboxes()
    if not Config.Hitbox_Enabled and next(HitboxOriginals) == nil then return end

    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= LocalPlayer and player.Character then
            local hrp = player.Character:FindFirstChild("HumanoidRootPart")
            if hrp and hrp:IsA("BasePart") then
                local eligible = Config.Hitbox_Enabled and not Config.Whitelist[player] and not IsTeammate(player)
                if eligible then
                    if HitboxOriginals[hrp] == nil then
                        HitboxOriginals[hrp] = {
                            Size = hrp.Size,
                            Transparency = hrp.Transparency,
                            Color = hrp.Color,
                            CanCollide = hrp.CanCollide,
                        }
                    end
                    local size = Config.Hitbox_Size * 2
                    hrp.Size = Vector3.new(size, size, size)
                    hrp.CanCollide = false
                    hrp.Transparency = Config.Hitbox_Preview and 0.5 or 1
                    hrp.Color = Color3.fromRGB(255, 50, 50)
                else
                    RestoreHitbox(hrp)
                end
            end
        end
    end
end

-- =================================================================
-- AIMBOT (STICKY TARGET LOCK, SUAVIDAD INDEPENDIENTE DE LOS FPS, PREDICCIÓN OPCIONAL)
-- =================================================================
local function GetAimPart(player)
    return player.Character and player.Character:FindFirstChild(Config.Aimbot_TargetPart)
end

-- Distancia en píxeles entre la parte y el cursor; nil si está fuera de pantalla o detrás de la cámara.
local function ScreenDistance(part, mousePos)
    local screenPos, onScreen = Camera:WorldToViewportPoint(part.Position)
    if not onScreen or screenPos.Z <= 0 then return nil end
    return (Vector2.new(screenPos.X, screenPos.Y) - mousePos).Magnitude
end

local function GetTarget()
    local mousePos = UserInputService:GetMouseLocation()

    -- Mantener el blanco bloqueado si sigue siendo válido y visible
    local locked = Config.LockedTarget
    if locked and IsValidTarget(locked) then
        local part = GetAimPart(locked)
        if part then
            local dist = ScreenDistance(part, mousePos)
            -- Ampliamos el rango de retención para evitar que se suelte al moverse rápido
            if dist and dist <= Config.Aimbot_FOV * 2.5 and IsVisible(part) then
                return locked
            end
        end
    end

    local closestPlayer = nil
    local shortestDistance = Config.Aimbot_FOV
    local cameraPos = Camera.CFrame.Position

    for _, player in ipairs(Players:GetPlayers()) do
        if IsValidTarget(player) then
            local part = GetAimPart(player)
            if part and (part.Position - cameraPos).Magnitude <= Config.MaxDistance then
                local distance = ScreenDistance(part, mousePos)
                if distance then
                    if Config.Blacklist[player] then distance = 0 end
                    if distance < shortestDistance and IsVisible(part) then
                        shortestDistance = distance
                        closestPlayer = player
                    end
                end
            end
        end
    end

    Config.LockedTarget = closestPlayer
    return closestPlayer
end

local function IsKeyPressed(key)
    if typeof(key) == "EnumItem" then
        if key.EnumType == Enum.KeyCode then
            return UserInputService:IsKeyDown(key)
        elseif key.EnumType == Enum.UserInputType then
            return UserInputService:IsMouseButtonPressed(key)
        end
    end
    return false
end

local function GetAimPosition(part)
    local position = part.Position
    if Config.Aimbot_Prediction then
        position = position + part.AssemblyLinearVelocity * Config.Aimbot_PredictionTime
    end
    return position
end

local function UpdateAimbot(dt)
    local mousePos = UserInputService:GetMouseLocation()

    FOVCircle.Position = mousePos
    FOVCircle.Radius = Config.Aimbot_FOV
    FOVCircle.Color = Config.AccentColor
    FOVCircle.Visible = Config.Aimbot_ShowFOV and Config.Aimbot_Enabled

    local active = Config.Aimbot_Enabled and windowFocused and IsKeyPressed(Config.Aimbot_Key)
    if not active then
        Config.LockedTarget = nil
        return
    end

    local target = GetTarget()
    if target then
        local part = GetAimPart(target)
        if part then
            local targetCFrame = CFrame.new(Camera.CFrame.Position, GetAimPosition(part))
            -- Con dt = 1/60 equivale a Lerp(targetCFrame, Aimbot_Smoothness) por frame
            local alpha = 1 - (1 - Config.Aimbot_Smoothness) ^ (dt * 60)
            Camera.CFrame = Camera.CFrame:Lerp(targetCFrame, math.clamp(alpha, 0, 1))
        end
    end
end

-- =================================================================
-- TRIGGERBOT (dispara cuando el cursor apunta a un objetivo válido)
-- =================================================================
local TriggerParams = RaycastParams.new()
TriggerParams.FilterType = Enum.RaycastFilterType.Exclude
TriggerParams.IgnoreWater = true

local triggerTarget = nil
local triggerAcquiredAt = 0
local triggerLastShot = 0

local function FireWeapon()
    if typeof(mouse1click) == "function" then
        mouse1click()
        return true
    end
    local character = LocalPlayer.Character
    local tool = character and character:FindFirstChildOfClass("Tool")
    if tool then
        tool:Activate()
        return true
    end
    return false
end

local function UpdateTriggerbot()
    if not Config.Trigger_Enabled or not windowFocused or MainFrame.Visible or UserInputService:GetFocusedTextBox() then
        triggerTarget = nil
        return
    end

    local mousePos = UserInputService:GetMouseLocation()
    local ray = Camera:ViewportPointToRay(mousePos.X, mousePos.Y)
    TriggerParams.FilterDescendantsInstances = LocalPlayer.Character and {LocalPlayer.Character} or {}
    local hit = Workspace:Raycast(ray.Origin, ray.Direction * Config.MaxDistance, TriggerParams)

    local player = nil
    if hit then
        local model = hit.Instance:FindFirstAncestorOfClass("Model")
        player = model and Players:GetPlayerFromCharacter(model)
    end

    if not player or not IsValidTarget(player) then
        triggerTarget = nil
        return
    end

    local now = os.clock()
    if triggerTarget ~= player then
        triggerTarget = player
        triggerAcquiredAt = now
    end

    -- Retardo de reacción desde que el objetivo entra bajo el cursor, y el mismo intervalo entre disparos
    if now - triggerAcquiredAt >= Config.Trigger_Delay and now - triggerLastShot >= math.max(Config.Trigger_Delay, 0.05) then
        triggerLastShot = now
        FireWeapon()
    end
end

-- =================================================================
-- ESP
-- =================================================================
local R15_BONES = {
    {"Head", "UpperTorso"}, {"UpperTorso", "LowerTorso"},
    {"UpperTorso", "LeftUpperArm"}, {"LeftUpperArm", "LeftLowerArm"}, {"LeftLowerArm", "LeftHand"},
    {"UpperTorso", "RightUpperArm"}, {"RightUpperArm", "RightLowerArm"}, {"RightLowerArm", "RightHand"},
    {"LowerTorso", "LeftUpperLeg"}, {"LeftUpperLeg", "LeftLowerLeg"}, {"LeftLowerLeg", "LeftFoot"},
    {"LowerTorso", "RightUpperLeg"}, {"RightUpperLeg", "RightLowerLeg"}, {"RightLowerLeg", "RightFoot"},
}
local R6_BONES = {
    {"Head", "Torso"}, {"Torso", "Left Arm"}, {"Torso", "Right Arm"}, {"Torso", "Left Leg"}, {"Torso", "Right Leg"},
}
local MAX_BONES = #R15_BONES

local function CreateESP(player)
    local box = Drawing.new("Square")
    box.Filled = false
    box.Visible = false

    local healthOutline = Drawing.new("Square")
    healthOutline.Filled = true
    healthOutline.Color = Color3.fromRGB(0, 0, 0)
    healthOutline.Visible = false

    local healthBar = Drawing.new("Square")
    healthBar.Filled = true
    healthBar.Color = Color3.fromRGB(255, 255, 255)
    healthBar.Visible = false

    local name = Drawing.new("Text")
    name.Text = player.Name
    name.Size = 13
    name.Center = true
    name.Outline = true
    name.Visible = false

    local tracer = Drawing.new("Line")
    tracer.Visible = false

    local distanceText = Drawing.new("Text")
    distanceText.Size = 12
    distanceText.Center = true
    distanceText.Outline = true
    distanceText.Visible = false

    local toolText = Drawing.new("Text")
    toolText.Size = 12
    toolText.Center = true
    toolText.Outline = true
    toolText.Visible = false

    local skeleton = {}
    for i = 1, MAX_BONES do
        local line = Drawing.new("Line")
        line.Visible = false
        skeleton[i] = line
    end

    ESP_Cache[player] = {
        Box = box,
        HealthOutline = healthOutline,
        HealthBar = healthBar,
        Name = name,
        Tracer = tracer,
        Distance = distanceText,
        Tool = toolText,
        Skeleton = skeleton,
        Highlight = nil,
        Drawings = {box, healthOutline, healthBar, name, tracer, distanceText, toolText},
    }
end

local function RemoveESP(player)
    local esp = ESP_Cache[player]
    if esp then
        DestroyESPObjects(esp)
        ESP_Cache[player] = nil
    end
end

local function HideDrawings(esp)
    for _, drawing in ipairs(esp.Drawings) do drawing.Visible = false end
    for _, line in ipairs(esp.Skeleton) do line.Visible = false end
end

local function HideESP(esp)
    HideDrawings(esp)
    if esp.Highlight then esp.Highlight.Enabled = false end
end

for _, player in ipairs(Players:GetPlayers()) do
    if player ~= LocalPlayer then CreateESP(player) end
end

table.insert(Connections, Players.PlayerAdded:Connect(function(p) if p ~= LocalPlayer then CreateESP(p) end end))
table.insert(Connections, Players.PlayerRemoving:Connect(RemoveESP))

local function UpdatePlayerESP(player, esp, cameraPos)
    local character = player.Character
    local humanoid = character and character:FindFirstChildOfClass("Humanoid")
    local hrp = character and character:FindFirstChild("HumanoidRootPart")

    if not (Config.ESP_Enabled and humanoid and hrp and humanoid.Health > 0) then
        HideESP(esp)
        return
    end
    if Config.ESP_HideTeammates and SameTeam(player) then
        HideESP(esp)
        return
    end

    local distance = (hrp.Position - cameraPos).Magnitude
    if distance > Config.ESP_MaxDistance then
        HideESP(esp)
        return
    end

    -- Chams (Highlight de Roblox: el motor dibuja como máximo 31 a la vez)
    if Config.ESP_Chams then
        local highlight = esp.Highlight
        if not highlight then
            highlight = Instance.new("Highlight")
            highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
            highlight.Parent = ScreenGui
            esp.Highlight = highlight
        end
        highlight.Adornee = character
        highlight.FillColor = Config.ESP_ChamsFillColor
        highlight.OutlineColor = Config.ESP_ChamsOutlineColor
        highlight.FillTransparency = Config.ESP_ChamsFillTransparency
        highlight.OutlineTransparency = 0
        highlight.Enabled = true
    elseif esp.Highlight then
        esp.Highlight.Enabled = false
    end

    local currentNameColor = Config.ESP_NameColor
    if player == Config.LockedTarget or Config.Whitelist[player] or Config.Blacklist[player] or player == Config.OrbitTarget then
        currentNameColor = Color3.fromRGB(0, 255, 0)
    end

    local vector, onScreen = Camera:WorldToViewportPoint(hrp.Position)
    if not onScreen then
        HideDrawings(esp)
        return
    end

    local head = character:FindFirstChild("Head")
    local headPos = head and Camera:WorldToViewportPoint(head.Position + Vector3.new(0, 0.5, 0)) or vector
    local legPos = Camera:WorldToViewportPoint(hrp.Position - Vector3.new(0, 3, 0))

    local height = math.abs(headPos.Y - legPos.Y)
    local width = height / 2
    local t = Config.ESP_Thickness

    if Config.ESP_Boxes then
        esp.Box.Size = Vector2.new(width, height)
        esp.Box.Position = Vector2.new(vector.X - width / 2, vector.Y - height / 2)
        esp.Box.Color = Config.ESP_BoxColor
        esp.Box.Thickness = t
        esp.Box.Visible = true
    else
        esp.Box.Visible = false
    end

    if Config.ESP_HealthBar then
        local healthPct = math.clamp(humanoid.Health / math.max(humanoid.MaxHealth, 1), 0, 1)
        esp.HealthOutline.Size = Vector2.new(4, height)
        esp.HealthOutline.Position = Vector2.new(vector.X - width / 2 - 6, vector.Y - height / 2)
        esp.HealthOutline.Visible = true

        esp.HealthBar.Size = Vector2.new(2, height * healthPct)
        esp.HealthBar.Position = Vector2.new(vector.X - width / 2 - 5, vector.Y + height / 2 - (height * healthPct))
        esp.HealthBar.Color = Color3.new(1 - healthPct, healthPct, 0)
        esp.HealthBar.Visible = true
    else
        esp.HealthOutline.Visible = false
        esp.HealthBar.Visible = false
    end

    if Config.ESP_Names then
        esp.Name.Position = Vector2.new(vector.X, vector.Y - height / 2 - 16)
        esp.Name.Color = currentNameColor
        esp.Name.Visible = true
    else
        esp.Name.Visible = false
    end

    local textY = vector.Y + height / 2 + 2
    if Config.ESP_Distance then
        esp.Distance.Text = string.format("%d studs", math.floor(distance))
        esp.Distance.Position = Vector2.new(vector.X, textY)
        esp.Distance.Color = Config.ESP_NameColor
        esp.Distance.Visible = true
        textY = textY + 14
    else
        esp.Distance.Visible = false
    end

    local tool = Config.ESP_Tool and character:FindFirstChildOfClass("Tool")
    if tool then
        esp.Tool.Text = tool.Name
        esp.Tool.Position = Vector2.new(vector.X, textY)
        esp.Tool.Color = Config.ESP_NameColor
        esp.Tool.Visible = true
    else
        esp.Tool.Visible = false
    end

    if Config.ESP_Tracers then
        esp.Tracer.From = Vector2.new(Camera.ViewportSize.X / 2, Camera.ViewportSize.Y)
        esp.Tracer.To = Vector2.new(vector.X, vector.Y + height / 2)
        esp.Tracer.Color = Config.ESP_TracerColor
        esp.Tracer.Thickness = t
        esp.Tracer.Visible = true
    else
        esp.Tracer.Visible = false
    end

    if Config.ESP_Skeleton then
        local bones = character:FindFirstChild("UpperTorso") and R15_BONES or R6_BONES
        for i = 1, MAX_BONES do
            local line = esp.Skeleton[i]
            local bone = bones[i]
            local drawn = false
            if bone then
                local p1 = character:FindFirstChild(bone[1])
                local p2 = character:FindFirstChild(bone[2])
                if p1 and p2 then
                    local v1, s1 = Camera:WorldToViewportPoint(p1.Position)
                    local v2, s2 = Camera:WorldToViewportPoint(p2.Position)
                    if s1 and s2 then
                        line.From = Vector2.new(v1.X, v1.Y)
                        line.To = Vector2.new(v2.X, v2.Y)
                        line.Color = Config.ESP_BoxColor
                        line.Thickness = t
                        line.Visible = true
                        drawn = true
                    end
                end
            end
            if not drawn then line.Visible = false end
        end
    else
        for _, line in ipairs(esp.Skeleton) do line.Visible = false end
    end
end

local function UpdateESP()
    local cameraPos = Camera.CFrame.Position
    for player, esp in pairs(ESP_Cache) do
        SafeStep("esp", UpdatePlayerESP, player, esp, cameraPos)
    end
end

-- =================================================================
-- MARCA DE AGUA (FPS y ping)
-- =================================================================
Watermark.Text = "Death Note Hub"
local hudElapsed, hudFrames = 0, 0

local function GetPing()
    local ok, value = pcall(function()
        return game:GetService("Stats").Network.ServerStatsItem["Data Ping"]:GetValue()
    end)
    if ok and type(value) == "number" then return math.floor(value) end
    return nil
end

local function UpdateHud(dt)
    Watermark.Visible = Config.Watermark
    if not Config.Watermark then return end
    Watermark.Color = Config.AccentColor

    hudElapsed = hudElapsed + dt
    hudFrames = hudFrames + 1
    if hudElapsed >= 0.5 then
        local fps = math.floor(hudFrames / hudElapsed + 0.5)
        local ping = GetPing()
        Watermark.Text = string.format("Death Note Hub | %d fps | %s", fps, ping and (tostring(ping) .. " ms") or "ping n/d")
        hudElapsed, hudFrames = 0, 0
    end
end

-- =================================================================
-- HERRAMIENTAS DE ANÁLISIS PARA RIVALS (volcado de datos y registro de remotes)
-- Sirven para obtener los datos del build que RivalsData necesita.
-- =================================================================
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local function SaveTextFile(prefix, lines)
    local path = string.format("%s/%s_%d.txt", FolderName, prefix, os.time())
    writefile(path, table.concat(lines, "\n"))
    return path
end

local function DumpGameData()
    local lines = {
        "# volcado " .. os.date("%Y-%m-%d %H:%M:%S"),
        "# PlaceId=" .. tostring(game.PlaceId),
        "# formato: Clase<TAB>Ruta",
    }

    local count = 0
    for _, descendant in ipairs(ReplicatedStorage:GetDescendants()) do
        count = count + 1
        if count > 40000 then
            lines[#lines + 1] = "# recortado a 40000 entradas"
            break
        end
        lines[#lines + 1] = descendant.ClassName .. "\t" .. descendant:GetFullName()
    end

    local function AddContainer(container, label)
        if not container then return end
        for _, child in ipairs(container:GetChildren()) do
            lines[#lines + 1] = label .. "\t" .. child.ClassName .. "\t" .. child:GetFullName()
            for attributeName, attributeValue in pairs(child:GetAttributes()) do
                lines[#lines + 1] = "  atributo\t" .. attributeName .. "=" .. tostring(attributeValue)
            end
        end
    end
    AddContainer(LocalPlayer:FindFirstChildOfClass("Backpack"), "Backpack")
    AddContainer(LocalPlayer.Character, "Character")

    for attributeName, attributeValue in pairs(LocalPlayer:GetAttributes()) do
        lines[#lines + 1] = "LocalPlayer atributo\t" .. attributeName .. "=" .. tostring(attributeValue)
    end

    return SaveTextFile("rivals_dump", lines)
end

local function DescribeArg(value, depth)
    local kind = typeof(value)
    if kind == "string" then
        return string.format("%q", string.sub(value, 1, 80))
    elseif kind == "number" or kind == "boolean" or kind == "nil" then
        return tostring(value)
    elseif kind == "Instance" then
        local ok, name = pcall(function() return value:GetFullName() end)
        return "Instance(" .. (ok and name or "?") .. ")"
    elseif kind == "table" then
        if depth >= 2 then return "{...}" end
        local parts, count = {}, 0
        for key, inner in pairs(value) do
            count = count + 1
            if count > 8 then
                parts[#parts + 1] = "..."
                break
            end
            parts[#parts + 1] = tostring(key) .. "=" .. DescribeArg(inner, depth + 1)
        end
        return "{" .. table.concat(parts, ", ") .. "}"
    end
    return kind .. "(" .. tostring(value) .. ")"
end

local RemoteQueue, RemoteLogLines = {}, {}
local REMOTE_QUEUE_MAX, REMOTE_LOG_MAX = 200, 3000
local remoteHookInstalled = false

-- El hook solo encola (self, método, argumentos); el formateo se hace fuera del hook, en el bucle principal.
local function InstallRemoteLogger()
    if remoteHookInstalled then return true end
    if typeof(hookmetamethod) ~= "function" or typeof(getnamecallmethod) ~= "function" then return false end

    local oldNamecall
    local function hook(self, ...)
        if Config.RemoteLog then
            local method = getnamecallmethod()
            if (method == "FireServer" or method == "InvokeServer") and #RemoteQueue < REMOTE_QUEUE_MAX then
                RemoteQueue[#RemoteQueue + 1] = {remote = self, method = method, args = table.pack(...)}
            end
        end
        return oldNamecall(self, ...)
    end
    if typeof(newcclosure) == "function" then hook = newcclosure(hook) end

    oldNamecall = hookmetamethod(game, "__namecall", hook)
    remoteHookInstalled = true
    return true
end

local function DrainRemoteQueue()
    for _ = 1, 20 do
        local entry = table.remove(RemoteQueue, 1)
        if not entry then return end
        local ok, line = pcall(function()
            local parts = {}
            for i = 1, entry.args.n do parts[i] = DescribeArg(entry.args[i], 0) end
            return string.format("%.2f\t%s\t%s\t%s(%s)", os.clock(), entry.remote.ClassName, entry.remote:GetFullName(), entry.method, table.concat(parts, ", "))
        end)
        if ok and #RemoteLogLines < REMOTE_LOG_MAX then
            RemoteLogLines[#RemoteLogLines + 1] = line
        end
    end
end

-- =================================================================
-- PESTAÑA RIVALS
-- =================================================================
local function BuildRivalsStatus()
    local lines = {"Datos del build de Rivals (RivalsData):"}
    for _, key in ipairs({"ShotRemote", "SkinData", "WeaponModule"}) do
        lines[#lines + 1] = key .. ": " .. (RivalsData[key] == nil and "SIN CARGAR" or "cargado")
    end
    return table.concat(lines, "\n")
end

AddLabel(RivalsTab, BuildRivalsStatus(), 70)

local function AddGatedToggle(parent, text, reason)
    local setState
    setState = AddToggle(parent, text .. " (bloqueado)", false, function(state)
        if state then
            Notify(text .. " bloqueado: " .. reason)
            task.defer(function() setState(false) end)
        end
    end)
end

AddGatedToggle(RivalsTab, "Silent Aim", "falta RivalsData.ShotRemote (capturarlo con el registro de remotes)")
AddGatedToggle(RivalsTab, "Cambiador de skins", "falta RivalsData.SkinData (ver el volcado de ReplicatedStorage)")
AddGatedToggle(RivalsTab, "Control de munición / armas", "falta RivalsData.WeaponModule (ver el volcado de ReplicatedStorage)")

AddButton(RivalsTab, "Volcar ReplicatedStorage y herramientas a archivo", function()
    local ok, result = pcall(DumpGameData)
    if ok then
        Notify("Volcado guardado en: " .. result)
    else
        Notify("No se pudo volcar: " .. tostring(result))
    end
end)

local setRemoteLog
setRemoteLog = AddToggle(RivalsTab, "Registrar remotes (FireServer / InvokeServer)", false, function(state)
    if state then
        local ok, installed = pcall(InstallRemoteLogger)
        if ok and installed then
            Config.RemoteLog = true
            Notify("Registro de remotes activo")
        else
            Notify("Tu executor no ofrece hookmetamethod / getnamecallmethod")
            task.defer(function() setRemoteLog(false) end)
        end
    else
        Config.RemoteLog = false
    end
end)

AddButton(RivalsTab, "Guardar registro de remotes a archivo", function()
    if #RemoteLogLines == 0 then
        Notify("El registro de remotes está vacío")
        return
    end
    local ok, result = pcall(SaveTextFile, "remote_log", RemoteLogLines)
    if ok then
        Notify("Registro guardado en: " .. result)
    else
        Notify("No se pudo guardar el registro: " .. tostring(result))
    end
end)

AddButton(RivalsTab, "Limpiar registro de remotes", function()
    RemoteLogLines = {}
    RemoteQueue = {}
    Notify("Registro de remotes limpiado")
end)

-- =================================================================
-- BUCLE ÚNICO POR FRAME
-- =================================================================
table.insert(Connections, RunService.RenderStepped:Connect(function(dt)
    if Workspace.CurrentCamera and Workspace.CurrentCamera ~= Camera then
        Camera = Workspace.CurrentCamera
    end
    SafeStep("movimiento", UpdateMovement, dt)
    SafeStep("hitbox", UpdateHitboxes)
    SafeStep("aimbot", UpdateAimbot, dt)
    SafeStep("triggerbot", UpdateTriggerbot)
    SafeStep("esp-general", UpdateESP)
    SafeStep("marca de agua", UpdateHud, dt)
    SafeStep("registro de remotes", DrainRemoteQueue)
end))

table.insert(Connections, UserInputService.InputBegan:Connect(function(input, gp)
    if not gp then
        if (typeof(Config.MenuKey) == "EnumItem" and input.KeyCode == Config.MenuKey) or (input.UserInputType == Config.MenuKey) then
            MainFrame.Visible = not MainFrame.Visible
        elseif input.KeyCode == Config.Keys.Orbit then
            Config.OrbitEnabled = not Config.OrbitEnabled
            if Config.OrbitEnabled then
                Config.OrbitTarget = GetClosestPlayerToMouse()
            else
                Config.OrbitTarget = nil
            end
        elseif input.KeyCode == Config.Keys.ESP then
            Config.ESP_Enabled = not Config.ESP_Enabled
            if ToggleCallbacks.ESP then ToggleCallbacks.ESP(Config.ESP_Enabled) end
        elseif input.KeyCode == Config.Keys.Speed then
            Config.SpeedEnabled = not Config.SpeedEnabled
            if ToggleCallbacks.Speed then ToggleCallbacks.Speed(Config.SpeedEnabled) end
        elseif input.KeyCode == Config.Keys.Fly then
            Config.FlyEnabled = not Config.FlyEnabled
            if ToggleCallbacks.Fly then ToggleCallbacks.Fly(Config.FlyEnabled) end
        elseif input.KeyCode == Config.Keys.Jump then
            Config.JumpEnabled = not Config.JumpEnabled
            if ToggleCallbacks.Jump then ToggleCallbacks.Jump(Config.JumpEnabled) end
        elseif input.KeyCode == Config.Keys.Gravity then
            Config.GravityEnabled = not Config.GravityEnabled
            if ToggleCallbacks.Gravity then ToggleCallbacks.Gravity(Config.GravityEnabled) end
        elseif input.KeyCode == Config.Keys.SpinBot then
            Config.SpinBot = not Config.SpinBot
            if ToggleCallbacks.SpinBot then ToggleCallbacks.SpinBot(Config.SpinBot) end
        end
    end
end))
