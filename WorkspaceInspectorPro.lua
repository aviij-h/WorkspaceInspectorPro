--[=[
    ============================================================================
      Workspace Inspector Pro v3.0 — Mobile-First Glassmorphic Edition
      مصمم خصيصًا ليعمل بسلاسة فائقة على الجوال (Touch) والكمبيوتر (Desktop)
    ============================================================================
      المزايا التصميمية والعملية:
        • واجهة زجاجية داكنة حديثة (Dark Glassmorphism + Neon Gradients).
        • تخطيط متجاوب تلقائيًا: شريط تنقل سفلي (Bottom Nav) للجوال في منطقة الإبهام،
          ومقاسات مرنة مع UISizeConstraint تناسب أي شاشة (طولية أو عرضية).
        • أزرار لمس مريحة (44px+ Touch Targets) مع .Activated واهتزاز بصري لطيف.
        • سحب ذكي مقيد بحدود الشاشة (لا يمكن ضياع النافذة خارج الشاشة).
        • التقاط ثلاثي الأبعاد باللمس أو الماوس (3D Tap/Click Picker).
        • فحص متعدد الجذور (Workspace, Players, ReplicatedStorage, Lighting, StarterGui, Nil).
        • تعديل فوري للخصائص، Highlight ثلاثي الأبعاد، Decompile، وتصدير Text/JSON/Lua.
    ============================================================================
]=]

--// =========================================================================
--// 1. طبقة التوافق والأمان (Environment & Compatibility Layer)
--// =========================================================================
local Env = {}

Env.cloneref = (typeof(cloneref) == "function" and cloneref) or function(obj) return obj end
Env.gethui = (typeof(gethui) == "function" and gethui)
    or (typeof(get_hidden_gui) == "function" and get_hidden_gui)
    or nil

Env.getnilinstances = (typeof(getnilinstances) == "function" and getnilinstances) or nil
Env.decompile = (typeof(decompile) == "function" and decompile) or nil
Env.fireclickdetector = (typeof(fireclickdetector) == "function" and fireclickdetector) or nil
Env.fireproximityprompt = (typeof(fireproximityprompt) == "function" and fireproximityprompt) or nil
Env.firetouchinterest = (typeof(firetouchinterest) == "function" and firetouchinterest) or nil

function Env.getService(name)
    return Env.cloneref(game:GetService(name))
end

function Env.safeStr(value)
    local ok, res = pcall(tostring, value)
    return ok and res or "<unreadable>"
end

function Env.copyToClipboard(text)
    local str = tostring(text or "")
    local backends = {
        function() if typeof(setclipboard) == "function" then setclipboard(str) return true end end,
        function() if typeof(toclipboard) == "function" then toclipboard(str) return true end end,
        function() if syn and typeof(syn.write_clipboard) == "function" then syn.write_clipboard(str) return true end end,
        function() if Clipboard and typeof(Clipboard.set) == "function" then Clipboard.set(str) return true end end,
    }
    for _, fn in ipairs(backends) do
        local ok, success = pcall(fn)
        if ok and success then
            return true, "تم النسخ إلى الحافظة بنجاح"
        end
    end
    return false, "البيئة الحالية لا تدعم النسخ التلقائي للحافظة"
end

--// الخدمات الأساسية
local Players = Env.getService("Players")
local UserInputService = Env.getService("UserInputService")
local TweenService = Env.getService("TweenService")
local RunService = Env.getService("RunService")
local CoreGui = Env.getService("CoreGui")
local HttpService = Env.getService("HttpService")
local ReplicatedStorage = Env.getService("ReplicatedStorage")
local Lighting = Env.getService("Lighting")
local StarterGui = Env.getService("StarterGui")

local LocalPlayer = Players.LocalPlayer
local APP_NAME = "WorkspaceInspectorProV3"

local function getGuiContainer()
    if Env.gethui then
        local ok, hui = pcall(Env.gethui)
        if ok and hui then return hui end
    end
    local okCore = pcall(function() local _ = CoreGui.Name end)
    if okCore and CoreGui then return CoreGui end
    local okPG, pGui = pcall(function() return LocalPlayer:FindFirstChildOfClass("PlayerGui") end)
    if okPG and pGui then return pGui end
    return CoreGui
end

local GuiParent = getGuiContainer()
pcall(function()
    local existing = GuiParent:FindFirstChild(APP_NAME)
    if existing then existing:Destroy() end
end)

--// =========================================================================
--// 2. مدير التنظيف والاتصالات (Maid)
--// =========================================================================
local Maid = {}
Maid.__index = Maid

function Maid.new()
    return setmetatable({ _tasks = {} }, Maid)
end

function Maid:add(item)
    table.insert(self._tasks, item)
    return item
end

function Maid:connect(signal, callback)
    local conn = signal:Connect(callback)
    table.insert(self._tasks, conn)
    return conn
end

function Maid:clean()
    for i = #self._tasks, 1, -1 do
        local item = self._tasks[i]
        self._tasks[i] = nil
        local t = typeof(item)
        if t == "RBXScriptConnection" then
            pcall(function() item:Disconnect() end)
        elseif t == "Instance" then
            pcall(function() item:Destroy() end)
        elseif t == "function" then
            pcall(item)
        end
    end
end

local AppMaid = Maid.new()

--// =========================================================================
--// 3. الهوية البصرية والحالة (Glassmorphic Neon Theme & State)
--// =========================================================================
local THEME = {
    bg          = Color3.fromRGB(13, 15, 22),
    glass       = Color3.fromRGB(20, 24, 35),
    card        = Color3.fromRGB(27, 32, 46),
    cardHover   = Color3.fromRGB(36, 42, 60),
    input       = Color3.fromRGB(10, 12, 18),
    border      = Color3.fromRGB(64, 74, 102),
    cyan        = Color3.fromRGB(56, 189, 248),
    violet      = Color3.fromRGB(139, 92, 246),
    success     = Color3.fromRGB(34, 211, 153),
    warning     = Color3.fromRGB(251, 191, 36),
    danger      = Color3.fromRGB(244, 63, 94),
    text        = Color3.fromRGB(244, 247, 255),
    muted       = Color3.fromRGB(148, 163, 184),
}

local CLASS_COLORS = {
    Workspace       = THEME.cyan,
    Folder          = THEME.warning,
    Model           = Color3.fromRGB(103, 232, 249),
    Part            = THEME.text,
    MeshPart        = THEME.success,
    UnionOperation  = THEME.success,
    LocalScript     = THEME.violet,
    ModuleScript    = Color3.fromRGB(196, 181, 253),
    Script          = THEME.danger,
    RemoteEvent     = Color3.fromRGB(251, 146, 60),
    RemoteFunction  = Color3.fromRGB(251, 146, 60),
    ClickDetector   = THEME.success,
    ProximityPrompt = THEME.success,
}

local State = {
    destroyed       = false,
    hidden          = false,
    isScanning      = false,
    pickerActive    = false,
    autoRefresh     = false,
    autoInterval    = 15,
    highlightOnTop  = true,
    showHighlight   = true,
    includeProps    = true,
    includeAttrs    = true,
    includeTags     = true,
    usePattern      = false,
    maxDepth        = 0,
    pageSize        = 200,
    currentPage     = 1,
    rootKey         = "Workspace",
    classFilter     = "All",
    searchQuery     = "",
    activeTab       = "explorer",
    selectedInst    = nil,
    expanded        = { [workspace] = true },
    allNodes        = {},
    filteredNodes   = {},
    spectating      = false,
    oldCamSubject   = nil,
}

--// =========================================================================
--// 4. دوال مساعدة للأنيميشن وبناء العناصر (UI Helpers)
--// =========================================================================
local activeTweens = {}
local function playTween(obj, props, dur, style)
    if activeTweens[obj] then
        pcall(function() activeTweens[obj]:Cancel() end)
    end
    local ok, tw = pcall(function()
        return TweenService:Create(obj, TweenInfo.new(dur or 0.18, style or Enum.EasingStyle.Quint, Enum.EasingDirection.Out), props)
    end)
    if ok and tw then
        activeTweens[obj] = tw
        tw:Play()
    end
end

local function create(className, props, parent)
    local inst = Instance.new(className)
    for k, v in pairs(props or {}) do
        pcall(function() inst[k] = v end)
    end
    if parent then inst.Parent = parent end
    return inst
end

local function corner(parent, radius)
    return create("UICorner", { CornerRadius = UDim.new(0, radius or 10) }, parent)
end

local function stroke(parent, color, thickness, transparency)
    return create("UIStroke", {
        Color = color or THEME.border,
        Thickness = thickness or 1,
        Transparency = transparency or 0.25,
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
    }, parent)
end

local function gradient(parent, c1, c2, rot)
    return create("UIGradient", {
        Color = ColorSequence.new(c1, c2),
        Rotation = rot or 45,
    }, parent)
end

local function pad(parent, t, r, b, l)
    return create("UIPadding", {
        PaddingTop = UDim.new(0, t or 0),
        PaddingRight = UDim.new(0, r or 0),
        PaddingBottom = UDim.new(0, b or 0),
        PaddingLeft = UDim.new(0, l or 0),
    }, parent)
end

--// =========================================================================
--// 5. محرك الفحص والبيانات (Inspector Engine)
--// =========================================================================
local PROPERTY_GROUPS = {
    {
        name = "Identity",
        props = {
            { "Name", "string" },
            { "ClassName", "string", true },
            { "Archivable", "boolean" },
        },
    },
    {
        name = "Transform",
        props = {
            { "Position", "Vector3" },
            { "Orientation", "Vector3" },
            { "Size", "Vector3" },
            { "CFrame", "CFrame" },
        },
    },
    {
        name = "Appearance & Physics",
        props = {
            { "Color", "Color3" },
            { "Material", "EnumItem" },
            { "Transparency", "number" },
            { "CastShadow", "boolean" },
            { "Anchored", "boolean" },
            { "CanCollide", "boolean" },
            { "CanTouch", "boolean" },
            { "Massless", "boolean" },
        },
    },
    {
        name = "UI & Display",
        props = {
            { "Visible", "boolean" },
            { "Enabled", "boolean" },
            { "Text", "string" },
            { "TextSize", "number" },
            { "BackgroundTransparency", "number" },
            { "Image", "string" },
        },
    },
    {
        name = "Interaction & Audio",
        props = {
            { "Value", "any" },
            { "MaxActivationDistance", "number" },
            { "HoldDuration", "number" },
            { "ActionText", "string" },
            { "ObjectText", "string" },
            { "SoundId", "string" },
            { "Volume", "number" },
            { "Playing", "boolean" },
        },
    },
}

local function formatValue(val)
    local t = typeof(val)
    if t == "Instance" then
        local ok, full = pcall(function() return val:GetFullName() end)
        return ok and full or Env.safeStr(val)
    elseif t == "Vector3" then
        return string.format("%.2f, %.2f, %.2f", val.X, val.Y, val.Z)
    elseif t == "Color3" then
        return string.format("%d, %d, %d", math.round(val.R * 255), math.round(val.G * 255), math.round(val.B * 255))
    elseif t == "CFrame" then
        local p = val.Position
        return string.format("Pos(%.1f, %.1f, %.1f)", p.X, p.Y, p.Z)
    elseif t == "EnumItem" then
        return tostring(val)
    end
    return Env.safeStr(val)
end

local function getLuaPath(inst)
    if not inst then return "nil" end
    if inst == game then return "game" end
    if inst == workspace then return "workspace" end

    local parts = {}
    local curr = inst
    local guard = 0
    while curr and curr ~= game and guard < 64 do
        guard += 1
        local parent = curr.Parent
        if parent == game then
            local ok, className = pcall(function() return curr.ClassName end)
            if ok and className == "Workspace" then
                table.insert(parts, 1, "workspace")
            else
                table.insert(parts, 1, string.format('game:GetService("%s")', curr.Name))
            end
            break
        elseif not parent then
            table.insert(parts, 1, string.format("--[[nil]] %q", curr.Name))
            break
        else
            local name = curr.Name
            if name:match("^[%a_][%w_]*$") then
                table.insert(parts, 1, "." .. name)
            else
                table.insert(parts, 1, string.format("[%q]", name))
            end
        end
        curr = parent
    end
    return (table.concat(parts, ""):gsub("^%.", ""))
end

local function matchesFilter(inst)
    local f = State.classFilter
    if f ~= "All" then
        local ok, cn = pcall(function() return inst.ClassName end)
        if not ok then return false end
        if f == "Models" and not (inst:IsA("Model") or inst:IsA("Folder")) then return false end
        if f == "Parts" and not inst:IsA("BasePart") then return false end
        if f == "Scripts" and not (inst:IsA("LuaSourceContainer") or cn:find("Remote")) then return false end
        if f == "Interactive" and not (inst:IsA("ClickDetector") or inst:IsA("ProximityPrompt") or inst:IsA("Tool")) then return false end
        if f == "UI" and not (inst:IsA("GuiObject") or inst:IsA("LayerCollector")) then return false end
    end

    local q = State.searchQuery
    if q == "" then return true end
    local okN, n = pcall(function() return inst.Name end)
    local okC, c = pcall(function() return inst.ClassName end)
    local okP, p = pcall(function() return inst:GetFullName() end)
    n, c, p = okN and n or "", okC and c or "", okP and p or ""

    if State.usePattern then
        local o1, m1 = pcall(string.find, n, q)
        local o2, m2 = pcall(string.find, c, q)
        local o3, m3 = pcall(string.find, p, q)
        return (o1 and m1 ~= nil) or (o2 and m2 ~= nil) or (o3 and m3 ~= nil)
    else
        local lq = q:lower()
        return n:lower():find(lq, 1, true) ~= nil
            or c:lower():find(lq, 1, true) ~= nil
            or p:lower():find(lq, 1, true) ~= nil
    end
end

local function getRoots()
    local k = State.rootKey
    if k == "Workspace" then return { workspace }
    elseif k == "Players" then return { Players }
    elseif k == "ReplicatedStorage" then return { ReplicatedStorage }
    elseif k == "Lighting" then return { Lighting }
    elseif k == "StarterGui" then return { StarterGui }
    elseif k == "Nil" and Env.getnilinstances then
        local ok, list = pcall(Env.getnilinstances)
        return (ok and typeof(list) == "table") and list or {}
    end
    return { workspace }
end

--// =========================================================================
--// 6. بناء الواجهة المتجاوبة للجوال والكمبيوتر (Responsive Mobile-First UI)
--// =========================================================================
local ScreenGui = AppMaid:add(create("ScreenGui", {
    Name = APP_NAME,
    ResetOnSpawn = false,
    ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
    IgnoreGuiInset = true,
}, GuiParent))

local WorldHighlight = AppMaid:add(create("Highlight", {
    FillColor = THEME.cyan,
    OutlineColor = Color3.fromRGB(255, 255, 255),
    FillTransparency = 0.6,
    OutlineTransparency = 0,
    DepthMode = Enum.HighlightDepthMode.AlwaysOnTop,
    Enabled = false,
}, ScreenGui))

local WorldBox = AppMaid:add(create("SelectionBox", {
    Color3 = THEME.cyan,
    LineThickness = 0.04,
    SurfaceTransparency = 1,
    Visible = false,
}, ScreenGui))

--// النافذة الرئيسية: مقاس نسبي مرن يناسب الجوال والتابلت والكمبيوتر
local Main = create("Frame", {
    Name = "MainGlass",
    AnchorPoint = Vector2.new(0.5, 0.5),
    Size = UDim2.fromScale(0.92, 0.84),
    Position = UDim2.fromScale(0.5, 0.5),
    BackgroundColor3 = THEME.bg,
    BackgroundTransparency = 0.06,
    BorderSizePixel = 0,
    Active = true,
    ClipsDescendants = true,
}, ScreenGui)
corner(Main, 16)
local MainStroke = stroke(Main, THEME.cyan, 1.5, 0.35)
gradient(MainStroke, THEME.cyan, THEME.violet, 30)

create("UISizeConstraint", {
    MinSize = Vector2.new(310, 420),
    MaxSize = Vector2.new(960, 680),
}, Main)

local MainScale = create("UIScale", { Scale = 1 }, Main)

--// خلفية زجاجية خفيفة متدرجة
local BgGlow = create("Frame", {
    Size = UDim2.fromScale(1, 1),
    BackgroundColor3 = Color3.fromRGB(255, 255, 255),
    BackgroundTransparency = 0.96,
    BorderSizePixel = 0,
    ZIndex = 0,
}, Main)
gradient(BgGlow, THEME.cyan, THEME.violet, 135)

--// الشريط العلوي (Draggable Header - 52px ارتفاع مريح للمس)
local Header = create("Frame", {
    Size = UDim2.new(1, 0, 0, 52),
    BackgroundColor3 = THEME.glass,
    BackgroundTransparency = 0.15,
    BorderSizePixel = 0,
    ZIndex = 3,
}, Main)
create("Frame", {
    Size = UDim2.new(1, 0, 0, 1),
    Position = UDim2.new(0, 0, 1, -1),
    BackgroundColor3 = THEME.border,
    BackgroundTransparency = 0.4,
    BorderSizePixel = 0,
}, Header)

-- نقطة نيون جمالية بجانب العنوان
local Dot = create("Frame", {
    Size = UDim2.new(0, 10, 0, 10),
    Position = UDim2.new(0, 14, 0.5, -5),
    BackgroundColor3 = THEME.cyan,
    BorderSizePixel = 0,
}, Header)
corner(Dot, 99)
gradient(Dot, THEME.cyan, THEME.violet, 45)

local TitleLbl = create("TextLabel", {
    Size = UDim2.new(1, -210, 0, 22),
    Position = UDim2.new(0, 32, 0, 7),
    BackgroundTransparency = 1,
    Text = "INSPECTOR PRO",
    TextColor3 = THEME.text,
    Font = Enum.Font.GothamBold,
    TextSize = 15,
    TextXAlignment = Enum.TextXAlignment.Left,
    TextTruncate = Enum.TextTruncate.AtEnd,
}, Header)

local SubLbl = create("TextLabel", {
    Size = UDim2.new(1, -210, 0, 14),
    Position = UDim2.new(0, 32, 0, 29),
    BackgroundTransparency = 1,
    Text = "جاهز • Touch & Desktop",
    TextColor3 = THEME.muted,
    Font = Enum.Font.Gotham,
    TextSize = 11,
    TextXAlignment = Enum.TextXAlignment.Left,
    TextTruncate = Enum.TextTruncate.AtEnd,
}, Header)

--// أزرار التحكم العلوية (40x36 مريحة للإصبع)
local function makeHeaderPill(text, bg, rightOffset, width)
    local b = create("TextButton", {
        Size = UDim2.new(0, width, 0, 36),
        Position = UDim2.new(1, rightOffset, 0.5, -18),
        BackgroundColor3 = bg,
        Text = text,
        TextColor3 = THEME.text,
        Font = Enum.Font.GothamBold,
        TextSize = 13,
        AutoButtonColor = false,
    }, Header)
    corner(b, 10)
    return b
end

local CloseBtn = makeHeaderPill("✕", THEME.danger, -46, 36)
local HideBtn = makeHeaderPill("—", THEME.card, -88, 36)
local PickerBtn = makeHeaderPill("⌖ التقاط", THEME.violet, -186, 90)
stroke(PickerBtn, THEME.cyan, 1, 0.4)

--// الزر العائم (Draggable Floating Pill) لإعادة فتح الواجهة على الجوال
local ReopenBtn = create("TextButton", {
    Size = UDim2.new(0, 150, 0, 44),
    Position = UDim2.new(0.5, -75, 0, 56),
    BackgroundColor3 = THEME.glass,
    Text = "◈ Inspector Pro",
    TextColor3 = THEME.text,
    Font = Enum.Font.GothamBold,
    TextSize = 13,
    Visible = false,
    ZIndex = 50,
    AutoButtonColor = false,
}, ScreenGui)
corner(ReopenBtn, 22)
local ReopenStroke = stroke(ReopenBtn, THEME.cyan, 1.8, 0.1)
gradient(ReopenStroke, THEME.cyan, THEME.violet, 45)

--// شريط التنقل السفلي (Bottom Nav Bar — مثالي للجوال في منطقة الإبهام)
local BottomNav = create("Frame", {
    Size = UDim2.new(1, -16, 0, 56),
    Position = UDim2.new(0, 8, 1, -64),
    BackgroundColor3 = THEME.glass,
    BackgroundTransparency = 0.1,
    BorderSizePixel = 0,
    ZIndex = 4,
}, Main)
corner(BottomNav, 14)
stroke(BottomNav, THEME.border, 1, 0.35)
pad(BottomNav, 5, 6, 5, 6)

create("UIListLayout", {
    FillDirection = Enum.FillDirection.Horizontal,
    HorizontalAlignment = Enum.HorizontalAlignment.Center,
    VerticalAlignment = Enum.VerticalAlignment.Center,
    Padding = UDim.new(0, 6),
}, BottomNav)

--// منطقة المحتوى الرئيسية
local Content = create("Frame", {
    Size = UDim2.new(1, -16, 1, -128),
    Position = UDim2.new(0, 8, 0, 58),
    BackgroundTransparency = 1,
    ZIndex = 2,
}, Main)

--// إشعار Toast أنيق
local Toast = create("TextLabel", {
    AnchorPoint = Vector2.new(0.5, 0),
    Size = UDim2.new(0.86, 0, 0, 38),
    Position = UDim2.new(0.5, 0, 0, 60),
    BackgroundColor3 = THEME.card,
    Text = "",
    TextColor3 = THEME.text,
    Font = Enum.Font.GothamBold,
    TextSize = 12,
    Visible = false,
    ZIndex = 30,
}, Main)
create("UISizeConstraint", { MaxSize = Vector2.new(360, 42) }, Toast)
corner(Toast, 10)
local ToastStroke = stroke(Toast, THEME.cyan, 1.5, 0.1)

local toastSeq = 0
local function notify(msg, color)
    toastSeq += 1
    local id = toastSeq
    Toast.Text = msg
    Toast.TextColor3 = color or THEME.text
    ToastStroke.Color = color or THEME.cyan
    Toast.Visible = true
    task.delay(2.4, function()
        if id == toastSeq and not State.destroyed then
            Toast.Visible = false
        end
    end)
end

--// بناء التبويبات السفلية
local Tabs = {}
local Pages = {}

local navDefs = {
    { id = "explorer",  icon = "▦", label = "الشجرة" },
    { id = "inspector", icon = "◈", label = "الخصائص" },
    { id = "export",    icon = "▤", label = "التقرير" },
    { id = "settings",  icon = "⚙", label = "الإعدادات" },
}

for _, def in ipairs(navDefs) do
    local btn = create("TextButton", {
        Size = UDim2.new(0.24, -4, 1, 0),
        BackgroundColor3 = THEME.card,
        BackgroundTransparency = 0.4,
        Text = def.icon .. "\n" .. def.label,
        TextColor3 = THEME.muted,
        Font = Enum.Font.GothamBold,
        TextSize = 11,
        AutoButtonColor = false,
    }, BottomNav)
    corner(btn, 10)

    local page = create("Frame", {
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        Visible = false,
    }, Content)

    Tabs[def.id] = btn
    Pages[def.id] = page
end

local function selectTab(id)
    State.activeTab = id
    for k, page in pairs(Pages) do
        page.Visible = (k == id)
    end
    for k, btn in pairs(Tabs) do
        local active = (k == id)
        playTween(btn, {
            BackgroundColor3 = active and THEME.cyan or THEME.card,
            BackgroundTransparency = active and 0.15 or 0.55,
            TextColor3 = active and THEME.text or THEME.muted,
        }, 0.16)
    end
end

--// =========================================================================
--// 7. صفحة الشجرة (Mobile-Friendly Explorer)
--// =========================================================================
local ExplorerPage = Pages.explorer

-- صف البحث + زر التحديث
local SearchRow = create("Frame", {
    Size = UDim2.new(1, 0, 0, 44),
    BackgroundTransparency = 1,
}, ExplorerPage)

local SearchBox = create("TextBox", {
    Size = UDim2.new(1, -104, 1, 0),
    BackgroundColor3 = THEME.input,
    PlaceholderText = "ابحث بالاسم أو النوع...",
    PlaceholderColor3 = THEME.muted,
    Text = "",
    TextColor3 = THEME.text,
    Font = Enum.Font.Gotham,
    TextSize = 14,
    ClearTextOnFocus = false,
    TextXAlignment = Enum.TextXAlignment.Left,
}, SearchRow)
corner(SearchBox, 10)
stroke(SearchBox, THEME.border, 1, 0.3)
pad(SearchBox, 0, 12, 0, 12)

local RefreshBtn = create("TextButton", {
    Size = UDim2.new(0, 96, 1, 0),
    Position = UDim2.new(1, -96, 0, 0),
    BackgroundColor3 = THEME.cyan,
    Text = "⟳ تحديث",
    TextColor3 = THEME.bg,
    Font = Enum.Font.GothamBold,
    TextSize = 13,
    AutoButtonColor = false,
}, SearchRow)
corner(RefreshBtn, 10)

-- شريط أفقي قابل للتمرير للجذر والفلاتر (مثالي لشاشات الجوال الضيقة!)
local FilterStrip = create("ScrollingFrame", {
    Size = UDim2.new(1, 0, 0, 38),
    Position = UDim2.new(0, 0, 0, 50),
    BackgroundTransparency = 1,
    ScrollBarThickness = 0,
    ScrollingDirection = Enum.ScrollingDirection.X,
    CanvasSize = UDim2.new(0, 0, 0, 0),
    AutomaticCanvasSize = Enum.AutomaticSize.X,
}, ExplorerPage)

create("UIListLayout", {
    FillDirection = Enum.FillDirection.Horizontal,
    VerticalAlignment = Enum.VerticalAlignment.Center,
    Padding = UDim.new(0, 6),
}, FilterStrip)

local RootBtn = create("TextButton", {
    Size = UDim2.new(0, 132, 0, 34),
    BackgroundColor3 = THEME.violet,
    Text = "الجذر: Workspace",
    TextColor3 = THEME.text,
    Font = Enum.Font.GothamBold,
    TextSize = 12,
    AutoButtonColor = false,
    LayoutOrder = 0,
}, FilterStrip)
corner(RootBtn, 17)

local filterDefs = {
    { id = "All", label = "الكل" },
    { id = "Models", label = "Models" },
    { id = "Parts", label = "Parts" },
    { id = "Scripts", label = "Scripts" },
    { id = "Interactive", label = "تفاعل" },
    { id = "UI", label = "UI" },
}

local filterBtns = {}
for idx, def in ipairs(filterDefs) do
    local b = create("TextButton", {
        Size = UDim2.new(0, math.max(64, #def.label * 8 + 24), 0, 34),
        BackgroundColor3 = (def.id == "All") and THEME.cyan or THEME.card,
        Text = def.label,
        TextColor3 = (def.id == "All") and THEME.bg or THEME.text,
        Font = Enum.Font.GothamBold,
        TextSize = 12,
        AutoButtonColor = false,
        LayoutOrder = idx,
    }, FilterStrip)
    corner(b, 17)
    filterBtns[def.id] = b
end

-- قائمة الشجرة
local TreeScroll = create("ScrollingFrame", {
    Size = UDim2.new(1, 0, 1, -138),
    Position = UDim2.new(0, 0, 0, 94),
    BackgroundColor3 = THEME.glass,
    BackgroundTransparency = 0.2,
    BorderSizePixel = 0,
    ScrollBarThickness = 5,
    ScrollBarImageColor3 = THEME.cyan,
    CanvasSize = UDim2.new(0, 0, 0, 0),
    AutomaticCanvasSize = Enum.AutomaticSize.Y,
}, ExplorerPage)
corner(TreeScroll, 12)
stroke(TreeScroll, THEME.border, 1, 0.35)
pad(TreeScroll, 6, 6, 6, 6)

create("UIListLayout", {
    Padding = UDim.new(0, 4),
    SortOrder = Enum.SortOrder.LayoutOrder,
}, TreeScroll)

-- شريط الصفحات (40px ارتفاع مناسب للإصبع)
local PageBar = create("Frame", {
    Size = UDim2.new(1, 0, 0, 38),
    Position = UDim2.new(0, 0, 1, -38),
    BackgroundTransparency = 1,
}, ExplorerPage)

local PrevBtn = create("TextButton", {
    Size = UDim2.new(0, 88, 1, 0),
    BackgroundColor3 = THEME.card,
    Text = "◂ السابق",
    TextColor3 = THEME.text,
    Font = Enum.Font.GothamBold,
    TextSize = 12,
    AutoButtonColor = false,
}, PageBar)
corner(PrevBtn, 8)

local PageLbl = create("TextLabel", {
    Size = UDim2.new(1, -184, 1, 0),
    Position = UDim2.new(0, 92, 0, 0),
    BackgroundTransparency = 1,
    Text = "1 / 1 (0)",
    TextColor3 = THEME.muted,
    Font = Enum.Font.GothamBold,
    TextSize = 12,
}, PageBar)

local NextBtn = create("TextButton", {
    Size = UDim2.new(0, 88, 1, 0),
    Position = UDim2.new(1, -88, 0, 0),
    BackgroundColor3 = THEME.card,
    Text = "التالي ▸",
    TextColor3 = THEME.text,
    Font = Enum.Font.GothamBold,
    TextSize = 12,
    AutoButtonColor = false,
}, PageBar)
corner(NextBtn, 8)

--// =========================================================================
--// 8. صفحة الخصائص والأفعال السريعة (Inspector Page)
--// =========================================================================
local InspectorPage = Pages.inspector

local InspHeader = create("Frame", {
    Size = UDim2.new(1, 0, 0, 44),
    BackgroundColor3 = THEME.card,
    BorderSizePixel = 0,
}, InspectorPage)
corner(InspHeader, 10)
stroke(InspHeader, THEME.border, 1, 0.35)
pad(InspHeader, 0, 12, 0, 12)

local InspTitle = create("TextLabel", {
    Size = UDim2.new(1, 0, 1, 0),
    BackgroundTransparency = 1,
    Text = "اختر عنصرًا من الشجرة أو العالم",
    TextColor3 = THEME.text,
    Font = Enum.Font.GothamBold,
    TextSize = 14,
    TextXAlignment = Enum.TextXAlignment.Left,
    TextTruncate = Enum.TextTruncate.AtEnd,
}, InspHeader)

-- شريط أفعال أفقية قابلة للتمرير (TP, Spectate, Copy, Trigger, Decompile, Clone, Delete)
local ActionStrip = create("ScrollingFrame", {
    Size = UDim2.new(1, 0, 0, 42),
    Position = UDim2.new(0, 0, 0, 50),
    BackgroundTransparency = 1,
    ScrollBarThickness = 0,
    ScrollingDirection = Enum.ScrollingDirection.X,
    CanvasSize = UDim2.new(0, 0, 0, 0),
    AutomaticCanvasSize = Enum.AutomaticSize.X,
}, InspectorPage)

create("UIListLayout", {
    FillDirection = Enum.FillDirection.Horizontal,
    VerticalAlignment = Enum.VerticalAlignment.Center,
    Padding = UDim.new(0, 6),
}, ActionStrip)

local function makeActionChip(text, color)
    local b = create("TextButton", {
        Size = UDim2.new(0, math.max(82, #text * 7 + 26), 0, 36),
        BackgroundColor3 = color,
        Text = text,
        TextColor3 = THEME.text,
        Font = Enum.Font.GothamBold,
        TextSize = 12,
        AutoButtonColor = false,
    }, ActionStrip)
    corner(b, 9)
    return b
end

local ActTP        = makeActionChip("➹ انتقال TP", THEME.cyan)
local ActSpectate  = makeActionChip("◎ كاميرا", THEME.card)
local ActCopyPath  = makeActionChip("⧉ نسخ المسار", THEME.card)
local ActInteract  = makeActionChip("⚡ تفاعل", THEME.success)
local ActDecompile = makeActionChip("</> سكربت", THEME.violet)
local ActClone     = makeActionChip("❐ نسخ", THEME.card)
local ActDelete    = makeActionChip("✕ حذف", THEME.danger)

ActTP.TextColor3 = THEME.bg

local InspScroll = create("ScrollingFrame", {
    Size = UDim2.new(1, 0, 1, -98),
    Position = UDim2.new(0, 0, 0, 98),
    BackgroundColor3 = THEME.glass,
    BackgroundTransparency = 0.2,
    BorderSizePixel = 0,
    ScrollBarThickness = 5,
    ScrollBarImageColor3 = THEME.cyan,
    CanvasSize = UDim2.new(0, 0, 0, 0),
    AutomaticCanvasSize = Enum.AutomaticSize.Y,
}, InspectorPage)
corner(InspScroll, 12)
stroke(InspScroll, THEME.border, 1, 0.35)
pad(InspScroll, 8, 8, 8, 8)

create("UIListLayout", {
    Padding = UDim.new(0, 5),
    SortOrder = Enum.SortOrder.LayoutOrder,
}, InspScroll)

--// =========================================================================
--// 9. صفحة التقرير والتصدير (Export Page)
--// =========================================================================
local ExportPage = Pages.export

local ExportBar = create("ScrollingFrame", {
    Size = UDim2.new(1, 0, 0, 42),
    BackgroundTransparency = 1,
    ScrollBarThickness = 0,
    ScrollingDirection = Enum.ScrollingDirection.X,
    CanvasSize = UDim2.new(0, 0, 0, 0),
    AutomaticCanvasSize = Enum.AutomaticSize.X,
}, ExportPage)

create("UIListLayout", {
    FillDirection = Enum.FillDirection.Horizontal,
    VerticalAlignment = Enum.VerticalAlignment.Center,
    Padding = UDim.new(0, 6),
}, ExportBar)

local function makeExportChip(text, bg)
    local b = create("TextButton", {
        Size = UDim2.new(0, math.max(95, #text * 7 + 28), 0, 36),
        BackgroundColor3 = bg,
        Text = text,
        TextColor3 = THEME.text,
        Font = Enum.Font.GothamBold,
        TextSize = 12,
        AutoButtonColor = false,
    }, ExportBar)
    corner(b, 9)
    return b
end

local GenTextBtn    = makeExportChip("تقرير شجري", THEME.cyan)
local GenJsonBtn    = makeExportChip("تصدير JSON", THEME.card)
local GenPathsBtn   = makeExportChip("مسارات Lua", THEME.card)
local GenSubtreeBtn = makeExportChip("الفرع المحدد", THEME.violet)
local CopyExpBtn    = makeExportChip("⧉ نسخ الكل", THEME.success)
GenTextBtn.TextColor3 = THEME.bg

local ExportScroll = create("ScrollingFrame", {
    Size = UDim2.new(1, 0, 1, -48),
    Position = UDim2.new(0, 0, 0, 48),
    BackgroundColor3 = THEME.input,
    BorderSizePixel = 0,
    ScrollBarThickness = 5,
    ScrollBarImageColor3 = THEME.cyan,
    CanvasSize = UDim2.new(0, 0, 0, 0),
    AutomaticCanvasSize = Enum.AutomaticSize.XY,
}, ExportPage)
corner(ExportScroll, 12)
stroke(ExportScroll, THEME.border, 1, 0.35)
pad(ExportScroll, 10, 10, 10, 10)

local ExportBox = create("TextBox", {
    Size = UDim2.new(1, 0, 0, 0),
    AutomaticSize = Enum.AutomaticSize.XY,
    BackgroundTransparency = 1,
    Text = "-- اضغط أحد أزرار التقرير بالأعلى لعرضه أو نسخه.",
    TextColor3 = THEME.text,
    Font = Enum.Font.Code,
    TextSize = 13,
    TextXAlignment = Enum.TextXAlignment.Left,
    TextYAlignment = Enum.TextYAlignment.Top,
    MultiLine = true,
    TextEditable = false,
    ClearTextOnFocus = false,
    TextWrapped = false,
}, ExportScroll)

local lastFullReport = ""

--// =========================================================================
--// 10. صفحة الإعدادات (Settings Page)
--// =========================================================================
local SettingsPage = Pages.settings

local SettingsScroll = create("ScrollingFrame", {
    Size = UDim2.fromScale(1, 1),
    BackgroundColor3 = THEME.glass,
    BackgroundTransparency = 0.2,
    BorderSizePixel = 0,
    ScrollBarThickness = 5,
    ScrollBarImageColor3 = THEME.cyan,
    CanvasSize = UDim2.new(0, 0, 0, 0),
    AutomaticCanvasSize = Enum.AutomaticSize.Y,
}, SettingsPage)
corner(SettingsScroll, 12)
stroke(SettingsScroll, THEME.border, 1, 0.35)
pad(SettingsScroll, 10, 10, 10, 10)

create("UIListLayout", {
    Padding = UDim.new(0, 8),
    SortOrder = Enum.SortOrder.LayoutOrder,
}, SettingsScroll)

local function addSettingToggle(title, desc, initial, onChange)
    local row = create("Frame", {
        Size = UDim2.new(1, 0, 0, 56),
        BackgroundColor3 = THEME.card,
        BorderSizePixel = 0,
    }, SettingsScroll)
    corner(row, 10)
    pad(row, 6, 12, 6, 12)

    create("TextLabel", {
        Size = UDim2.new(1, -104, 0, 22),
        BackgroundTransparency = 1,
        Text = title,
        TextColor3 = THEME.text,
        Font = Enum.Font.GothamBold,
        TextSize = 13,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
    }, row)

    create("TextLabel", {
        Size = UDim2.new(1, -104, 0, 18),
        Position = UDim2.new(0, 0, 0, 22),
        BackgroundTransparency = 1,
        Text = desc,
        TextColor3 = THEME.muted,
        Font = Enum.Font.Gotham,
        TextSize = 11,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
    }, row)

    local val = initial
    local btn = create("TextButton", {
        Size = UDim2.new(0, 92, 0, 34),
        Position = UDim2.new(1, -92, 0.5, -17),
        BackgroundColor3 = val and THEME.success or THEME.input,
        Text = val and "مفعّل" or "معطّل",
        TextColor3 = THEME.text,
        Font = Enum.Font.GothamBold,
        TextSize = 12,
        AutoButtonColor = false,
    }, row)
    corner(btn, 8)

    btn.Activated:Connect(function()
        val = not val
        btn.Text = val and "مفعّل" or "معطّل"
        playTween(btn, { BackgroundColor3 = val and THEME.success or THEME.input }, 0.15)
        onChange(val)
    end)
end

local function addSettingNumber(title, desc, initial, minV, maxV, onChange)
    local row = create("Frame", {
        Size = UDim2.new(1, 0, 0, 56),
        BackgroundColor3 = THEME.card,
        BorderSizePixel = 0,
    }, SettingsScroll)
    corner(row, 10)
    pad(row, 6, 12, 6, 12)

    create("TextLabel", {
        Size = UDim2.new(1, -104, 0, 22),
        BackgroundTransparency = 1,
        Text = title,
        TextColor3 = THEME.text,
        Font = Enum.Font.GothamBold,
        TextSize = 13,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, row)

    create("TextLabel", {
        Size = UDim2.new(1, -104, 0, 18),
        Position = UDim2.new(0, 0, 0, 22),
        BackgroundTransparency = 1,
        Text = desc,
        TextColor3 = THEME.muted,
        Font = Enum.Font.Gotham,
        TextSize = 11,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, row)

    local box = create("TextBox", {
        Size = UDim2.new(0, 92, 0, 34),
        Position = UDim2.new(1, -92, 0.5, -17),
        BackgroundColor3 = THEME.input,
        Text = tostring(initial),
        TextColor3 = THEME.text,
        Font = Enum.Font.Code,
        TextSize = 13,
        ClearTextOnFocus = false,
    }, row)
    corner(box, 8)
    stroke(box, THEME.border, 1, 0.3)

    box.FocusLost:Connect(function()
        local n = tonumber(box.Text) or initial
        n = math.clamp(math.floor(n), minV, maxV)
        box.Text = tostring(n)
        onChange(n)
    end)
end

addSettingToggle("تمييز ثلاثي الأبعاد (Highlight)", "إبراز العنصر المحدد بإطار مضيء داخل اللعبة", true, function(v)
    State.showHighlight = v
    if not v then
        WorldHighlight.Enabled = false
        WorldBox.Visible = false
    end
end)

addSettingToggle("رؤية التمييز خلف الجدران", "AlwaysOnTop لإظهار العنصر من أي مسافة", true, function(v)
    State.highlightOnTop = v
    WorldHighlight.DepthMode = v and Enum.HighlightDepthMode.AlwaysOnTop or Enum.HighlightDepthMode.Occluded
end)

addSettingToggle("تضمين الخصائص في التقرير", "إضافة القيم التفصيلية عند التصدير النصي", true, function(v)
    State.includeProps = v
end)

addSettingToggle("تضمين Attributes و Tags", "قراءة الخصائص المخصصة والوسوم", true, function(v)
    State.includeAttrs = v
    State.includeTags = v
end)

addSettingToggle("البحث بنمط Lua Patterns", "تفعيل تعبيرات البحث المتقدمة", false, function(v)
    State.usePattern = v
end)

addSettingToggle("تحديث تلقائي كل 15 ثانية", "إعادة الفحص دوريًا بشكل تلقائي", false, function(v)
    State.autoRefresh = v
end)

addSettingNumber("العمق الأقصى (0 = بلا حد)", "لتسريع الفحص في المابات الكبيرة", 0, 0, 100, function(n)
    State.maxDepth = n
end)

addSettingNumber("حجم الصفحة", "عدد العناصر المعروضة في كل صفحة (50–500)", 200, 50, 500, function(n)
    State.pageSize = n
    State.currentPage = 1
end)

--// =========================================================================
--// 11. منطق العرض والتحديث (Rendering & Scanning)
--// =========================================================================
local function clearContainer(c)
    for _, ch in ipairs(c:GetChildren()) do
        if not ch:IsA("UIListLayout") and not ch:IsA("UIPadding") then
            ch:Destroy()
        end
    end
end

local function updateHighlight(inst)
    if not State.showHighlight or not inst then
        WorldHighlight.Enabled = false
        WorldBox.Visible = false
        return
    end
    local ok = pcall(function()
        if inst:IsA("BasePart") or inst:IsA("Model") then
            WorldHighlight.Adornee = inst
            WorldHighlight.Enabled = true
            WorldBox.Adornee = inst
            WorldBox.Visible = true
        else
            WorldHighlight.Enabled = false
            WorldBox.Visible = false
        end
    end)
    if not ok then
        WorldHighlight.Enabled = false
        WorldBox.Visible = false
    end
end

local function renderInspector(inst)
    clearContainer(InspScroll)
    if not inst or (not inst.Parent and State.rootKey ~= "Nil" and inst ~= game) then
        InspTitle.Text = "اختر عنصرًا من الشجرة أو العالم"
        updateHighlight(nil)
        return
    end

    local okN, name = pcall(function() return inst.Name end)
    local okC, className = pcall(function() return inst.ClassName end)
    InspTitle.Text = string.format("%s  <%s>", okN and name or "?", okC and className or "?")
    updateHighlight(inst)

    local order = 0
    local function addGroupTitle(title)
        order += 1
        local lbl = create("TextLabel", {
            Size = UDim2.new(1, 0, 0, 28),
            BackgroundColor3 = THEME.input,
            Text = "  ▾  " .. title,
            TextColor3 = THEME.cyan,
            Font = Enum.Font.GothamBold,
            TextSize = 12,
            TextXAlignment = Enum.TextXAlignment.Left,
            LayoutOrder = order,
        }, InspScroll)
        corner(lbl, 7)
    end

    local function addPropRow(pName, valStr, valType, rawVal, readOnly)
        order += 1
        local row = create("Frame", {
            Size = UDim2.new(1, 0, 0, 38),
            BackgroundColor3 = THEME.card,
            BorderSizePixel = 0,
            LayoutOrder = order,
        }, InspScroll)
        corner(row, 8)

        create("TextLabel", {
            Size = UDim2.new(0.38, -8, 1, 0),
            Position = UDim2.new(0, 10, 0, 0),
            BackgroundTransparency = 1,
            Text = pName,
            TextColor3 = THEME.text,
            Font = Enum.Font.GothamBold,
            TextSize = 12,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd,
        }, row)

        if valType == "boolean" and not readOnly then
            local curr = (rawVal == true)
            local btn = create("TextButton", {
                Size = UDim2.new(0, 84, 0, 28),
                Position = UDim2.new(1, -92, 0.5, -14),
                BackgroundColor3 = curr and THEME.success or THEME.input,
                Text = tostring(curr),
                TextColor3 = THEME.text,
                Font = Enum.Font.Code,
                TextSize = 12,
                AutoButtonColor = false,
            }, row)
            corner(btn, 7)
            btn.Activated:Connect(function()
                local ok = pcall(function() inst[pName] = not curr end)
                if ok then
                    curr = not curr
                    btn.Text = tostring(curr)
                    playTween(btn, { BackgroundColor3 = curr and THEME.success or THEME.input }, 0.14)
                    notify("تم تعديل " .. pName, THEME.success)
                else
                    notify("الخاصية محمية", THEME.danger)
                end
            end)
        elseif not readOnly and (valType == "string" or valType == "number") then
            local box = create("TextBox", {
                Size = UDim2.new(0.58, -8, 0, 28),
                Position = UDim2.new(0.40, 0, 0.5, -14),
                BackgroundColor3 = THEME.input,
                Text = valStr,
                TextColor3 = THEME.cyan,
                Font = Enum.Font.Code,
                TextSize = 12,
                TextXAlignment = Enum.TextXAlignment.Left,
                ClearTextOnFocus = false,
            }, row)
            corner(box, 7)
            pad(box, 0, 8, 0, 8)
            box.FocusLost:Connect(function(enter)
                if not enter then return end
                local nv = (valType == "number") and tonumber(box.Text) or box.Text
                if nv == nil then box.Text = valStr return end
                local ok = pcall(function() inst[pName] = nv end)
                if ok then
                    valStr = tostring(nv)
                    notify("تم تحديث " .. pName, THEME.success)
                else
                    box.Text = valStr
                    notify("تعذر التعديل", THEME.danger)
                end
            end)
        else
            create("TextBox", {
                Size = UDim2.new(0.58, -8, 1, 0),
                Position = UDim2.new(0.40, 0, 0, 0),
                BackgroundTransparency = 1,
                Text = valStr,
                TextColor3 = THEME.muted,
                Font = Enum.Font.Code,
                TextSize = 12,
                TextXAlignment = Enum.TextXAlignment.Left,
                TextEditable = false,
                ClearTextOnFocus = false,
            }, row)
        end
    end

    addGroupTitle("General")
    addPropRow("Lua Path", getLuaPath(inst), "string", nil, true)
    local okF, full = pcall(function() return inst:GetFullName() end)
    addPropRow("FullName", okF and full or "?", "string", nil, true)
    local okCh, chCount = pcall(function() return #inst:GetChildren() end)
    addPropRow("Children", okCh and tostring(chCount) or "0", "number", nil, true)

    for _, group in ipairs(PROPERTY_GROUPS) do
        local list = {}
        for _, p in ipairs(group.props) do
            local ok, v = pcall(function() return inst[p[1]] end)
            if ok and v ~= nil then
                table.insert(list, { p[1], formatValue(v), p[2], v, p[3] })
            end
        end
        if #list > 0 then
            addGroupTitle(group.name)
            for _, item in ipairs(list) do
                addPropRow(item[1], item[2], item[3], item[4], item[5])
            end
        end
    end

    if State.includeAttrs then
        local okA, attrs = pcall(function() return inst:GetAttributes() end)
        if okA and next(attrs) then
            addGroupTitle("Attributes")
            for k, v in pairs(attrs) do
                addPropRow(k, formatValue(v), "string", nil, true)
            end
        end
    end

    if State.includeTags then
        local okT, tags = pcall(function() return inst:GetTags() end)
        if okT and #tags > 0 then
            addGroupTitle("Tags")
            addPropRow("Tags", table.concat(tags, ", "), "string", nil, true)
        end
    end
end

local function selectInstance(inst, openTab)
    State.selectedInst = inst
    renderInspector(inst)
    if openTab then selectTab("inspector") end
end

local function rebuildFiltered()
    local res = {}
    local flatMode = (State.searchQuery ~= "") or (State.classFilter ~= "All")

    if flatMode then
        for _, node in ipairs(State.allNodes) do
            if matchesFilter(node.inst) then
                table.insert(res, { inst = node.inst, depth = 0, hasChildren = node.hasChildren, flat = true })
            end
        end
    else
        local function walk(inst, depth)
            if State.maxDepth > 0 and depth > State.maxDepth then return end
            local ok, ch = pcall(function() return inst:GetChildren() end)
            ch = ok and ch or {}
            local hasCh = #ch > 0
            table.insert(res, { inst = inst, depth = depth, hasChildren = hasCh, flat = false })
            if hasCh and State.expanded[inst] then
                table.sort(ch, function(a, b)
                    local o1, n1 = pcall(function() return a.Name:lower() end)
                    local o2, n2 = pcall(function() return b.Name:lower() end)
                    return (o1 and n1 or "") < (o2 and n2 or "")
                end)
                for _, child in ipairs(ch) do
                    walk(child, depth + 1)
                end
            end
        end
        for _, r in ipairs(getRoots()) do
            walk(r, 0)
        end
    end

    State.filteredNodes = res
    local totalPages = math.max(1, math.ceil(#res / State.pageSize))
    State.currentPage = math.clamp(State.currentPage, 1, totalPages)
end

local function renderTreePage()
    clearContainer(TreeScroll)
    local list = State.filteredNodes
    local total = #list
    local totalPages = math.max(1, math.ceil(total / State.pageSize))
    State.currentPage = math.clamp(State.currentPage, 1, totalPages)

    local s = (State.currentPage - 1) * State.pageSize + 1
    local e = math.min(total, s + State.pageSize - 1)

    for i = s, e do
        local entry = list[i]
        local inst = entry.inst
        local okN, name = pcall(function() return inst.Name end)
        local okC, className = pcall(function() return inst.ClassName end)
        name = okN and name or "?"
        className = okC and className or "?"

        local selected = (State.selectedInst == inst)
        local row = create("Frame", {
            Size = UDim2.new(1, -4, 0, 40), -- 40px مريح للمس على الجوال
            BackgroundColor3 = selected and THEME.violet or THEME.card,
            BackgroundTransparency = selected and 0.25 or 0.15,
            BorderSizePixel = 0,
            LayoutOrder = i,
        }, TreeScroll)
        corner(row, 8)

        local indent = entry.flat and 8 or (8 + math.min(entry.depth, 10) * 14)

        if entry.hasChildren and not entry.flat then
            local isExp = State.expanded[inst] == true
            local expBtn = create("TextButton", {
                Size = UDim2.new(0, 32, 1, 0),
                Position = UDim2.new(0, indent - 4, 0, 0),
                BackgroundTransparency = 1,
                Text = isExp and "▾" or "▸",
                TextColor3 = THEME.cyan,
                Font = Enum.Font.GothamBold,
                TextSize = 16,
            }, row)
            expBtn.Activated:Connect(function()
                State.expanded[inst] = not isExp
                rebuildFiltered()
                renderTreePage()
            end)
        end

        local textX = indent + (entry.flat and 4 or 28)
        local itemBtn = create("TextButton", {
            Size = UDim2.new(1, -textX - 46, 1, 0),
            Position = UDim2.new(0, textX, 0, 0),
            BackgroundTransparency = 1,
            Text = string.format("%s  <%s>", name, className),
            TextColor3 = CLASS_COLORS[className] or THEME.text,
            Font = Enum.Font.Code,
            TextSize = 13,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd,
        }, row)

        itemBtn.Activated:Connect(function()
            selectInstance(inst, false)
            renderTreePage()
        end)

        -- زر سريع للانتقال لتبويب الخصائص بضغطة واحدة على الجوال
        local infoBtn = create("TextButton", {
            Size = UDim2.new(0, 36, 0, 30),
            Position = UDim2.new(1, -40, 0.5, -15),
            BackgroundColor3 = THEME.input,
            Text = "◈",
            TextColor3 = THEME.cyan,
            Font = Enum.Font.GothamBold,
            TextSize = 14,
            AutoButtonColor = false,
        }, row)
        corner(infoBtn, 7)
        infoBtn.Activated:Connect(function()
            selectInstance(inst, true)
        end)
    end

    PageLbl.Text = string.format("%d / %d (%d)", State.currentPage, totalPages, total)
end

local function scanRootAsync()
    if State.isScanning or State.destroyed then return end
    State.isScanning = true
    SubLbl.Text = "جارٍ فحص " .. State.rootKey .. "..."
    SubLbl.TextColor3 = THEME.warning

    task.spawn(function()
        local collected = {}
        local count = 0
        for _, root in ipairs(getRoots()) do
            local okC, ch = pcall(function() return #root:GetChildren() > 0 end)
            table.insert(collected, { inst = root, hasChildren = okC and ch or false })
            local okD, desc = pcall(function() return root:GetDescendants() end)
            if okD and desc then
                for _, inst in ipairs(desc) do
                    count += 1
                    local o, c = pcall(function() return #inst:GetChildren() > 0 end)
                    table.insert(collected, { inst = inst, hasChildren = o and c or false })
                    if count % 400 == 0 then
                        task.wait()
                        if State.destroyed then State.isScanning = false return end
                    end
                end
            end
        end
        State.allNodes = collected
        rebuildFiltered()
        renderTreePage()
        State.isScanning = false
        SubLbl.Text = string.format("%s: %d عنصر", State.rootKey, #collected)
        SubLbl.TextColor3 = THEME.success
    end)
end

--// =========================================================================
--// 12. الالتقاط باللمس أو الماوس (Touch & Mouse 3D Picker)
--// =========================================================================
local function togglePicker(force)
    State.pickerActive = (force ~= nil) and force or (not State.pickerActive)
    playTween(PickerBtn, {
        BackgroundColor3 = State.pickerActive and THEME.success or THEME.violet,
    }, 0.15)
    PickerBtn.Text = State.pickerActive and "⌖ المس المجسم" or "⌖ التقاط"
    if State.pickerActive then
        notify("اضغط على أي مجسم داخل اللعبة لتحديده", THEME.cyan)
    end
end

PickerBtn.Activated:Connect(function()
    togglePicker()
end)

AppMaid:connect(UserInputService.InputBegan, function(input, processed)
    if State.destroyed or not State.pickerActive or processed then return end
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        local cam = workspace.CurrentCamera
        if not cam then return end
        local pos = input.Position
        local ray = cam:ViewportPointToRay(pos.X, pos.Y)
        local params = RaycastParams.new()
        params.FilterType = Enum.RaycastFilterType.Exclude
        local char = LocalPlayer and LocalPlayer.Character
        params.FilterDescendantsInstances = char and { char } or {}

        local res = workspace:Raycast(ray.Origin, ray.Direction * 2500, params)
        if res and res.Instance then
            local hit = res.Instance
            local curr = hit.Parent
            while curr and curr ~= game do
                State.expanded[curr] = true
                curr = curr.Parent
            end
            togglePicker(false)
            selectInstance(hit, true)
            rebuildFiltered()
            renderTreePage()
            notify("تم التقاط: " .. hit.Name, THEME.success)
        else
            notify("لم يتم لمس مجسم", THEME.warning)
        end
    end
end)

--// =========================================================================
--// 13. أفعال العنصر والتصدير (Actions & Export)
--// =========================================================================
ActTP.Activated:Connect(function()
    local inst = State.selectedInst
    if not inst then return notify("اختر عنصرًا أولاً", THEME.warning) end
    local hrp = LocalPlayer and LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
    if not hrp then return notify("لا توجد شخصية", THEME.danger) end
    local cf
    if inst:IsA("BasePart") then
        cf = inst.CFrame + Vector3.new(0, inst.Size.Y / 2 + 4, 0)
    elseif inst:IsA("Model") then
        local ok, p = pcall(function() return inst:GetPivot() end)
        if ok and p then cf = p + Vector3.new(0, 5, 0) end
    end
    if cf then
        hrp.CFrame = cf
        notify("تم الانتقال إلى " .. inst.Name, THEME.success)
    else
        notify("العنصر لا يملك موقعًا ثلاثي الأبعاد", THEME.warning)
    end
end)

ActCopyPath.Activated:Connect(function()
    if not State.selectedInst then return notify("اختر عنصرًا أولاً", THEME.warning) end
    local ok, msg = Env.copyToClipboard(getLuaPath(State.selectedInst))
    notify(msg, ok and THEME.success or THEME.warning)
end)

ActSpectate.Activated:Connect(function()
    local cam = workspace.CurrentCamera
    if not cam then return end
    if State.spectating then
        State.spectating = false
        cam.CameraSubject = State.oldCamSubject or (LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid"))
        ActSpectate.Text = "◎ كاميرا"
        playTween(ActSpectate, { BackgroundColor3 = THEME.card }, 0.15)
        notify("عادت الكاميرا لشخصيتك", THEME.cyan)
    else
        local inst = State.selectedInst
        if not inst or not (inst:IsA("BasePart") or inst:IsA("Model") or inst:IsA("Humanoid")) then
            return notify("اختر Part أو Model", THEME.warning)
        end
        State.oldCamSubject = cam.CameraSubject
        cam.CameraSubject = inst
        State.spectating = true
        ActSpectate.Text = "✕ إلغاء الكاميرا"
        playTween(ActSpectate, { BackgroundColor3 = THEME.warning }, 0.15)
        notify("الكاميرا تراقب: " .. inst.Name, THEME.success)
    end
end)

ActInteract.Activated:Connect(function()
    local inst = State.selectedInst
    if not inst then return end
    if inst:IsA("ClickDetector") and Env.fireclickdetector then
        pcall(Env.fireclickdetector, inst)
        notify("تم تفعيل ClickDetector", THEME.success)
    elseif inst:IsA("ProximityPrompt") and Env.fireproximityprompt then
        pcall(Env.fireproximityprompt, inst)
        notify("تم تفعيل ProximityPrompt", THEME.success)
    elseif inst:IsA("BasePart") and Env.firetouchinterest and LocalPlayer.Character then
        local hrp = LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
        if hrp then
            pcall(Env.firetouchinterest, hrp, inst, 0)
            task.delay(0.05, function() pcall(Env.firetouchinterest, hrp, inst, 1) end)
            notify("تم إرسال Touch", THEME.success)
        end
    else
        notify("التفاعل غير مدعوم لهذا العنصر", THEME.warning)
    end
end)

ActDecompile.Activated:Connect(function()
    local inst = State.selectedInst
    if not inst or not inst:IsA("LuaSourceContainer") then
        return notify("اختر LocalScript أو ModuleScript", THEME.warning)
    end
    if not Env.decompile then
        return notify("الـ Executor لا يدعم decompile", THEME.danger)
    end
    notify("جارٍ فك السكربت...", THEME.cyan)
    task.spawn(function()
        local ok, src = pcall(Env.decompile, inst)
        if ok and src then
            lastFullReport = tostring(src)
            ExportBox.Text = lastFullReport:sub(1, 100000)
            selectTab("export")
            notify("تم فك السكربت", THEME.success)
        else
            notify("فشل فك السكربت", THEME.danger)
        end
    end)
end)

ActClone.Activated:Connect(function()
    local inst = State.selectedInst
    if not inst or not inst.Parent then return end
    local ok, clone = pcall(function()
        local c = inst:Clone()
        c.Parent = inst.Parent
        return c
    end)
    if ok and clone then
        notify("تم النسخ محليًا", THEME.success)
        scanRootAsync()
    else
        notify("تعذر النسخ", THEME.warning)
    end
end)

ActDelete.Activated:Connect(function()
    local inst = State.selectedInst
    if not inst or inst == workspace or inst == game then return end
    local ok = pcall(function() inst:Destroy() end)
    if ok then
        State.selectedInst = nil
        renderInspector(nil)
        scanRootAsync()
        notify("تم الحذف محليًا", THEME.danger)
    end
end)

--// التصدير
local function showExport(txt)
    lastFullReport = txt
    ExportBox.Text = (#txt > 100000) and (txt:sub(1, 100000) .. "\n\n... [تم اختصار العرض؛ النسخ ينسخ الكل]") or txt
end

GenTextBtn.Activated:Connect(function()
    local lines = { "=== INSPECTOR PRO REPORT ===", "Root: " .. State.rootKey, "" }
    for i = 1, math.min(#State.filteredNodes, 800) do
        local e = State.filteredNodes[i]
        table.insert(lines, string.format("%s[%s] %s -> %s", string.rep("  ", e.depth), e.inst.ClassName, e.inst.Name, getLuaPath(e.inst)))
    end
    showExport(table.concat(lines, "\n"))
    notify("تم إنشاء التقرير", THEME.cyan)
end)

GenJsonBtn.Activated:Connect(function()
    local arr = {}
    for i = 1, math.min(#State.filteredNodes, 800) do
        local inst = State.filteredNodes[i].inst
        table.insert(arr, { Name = inst.Name, ClassName = inst.ClassName, Path = getLuaPath(inst) })
    end
    local ok, json = pcall(function() return HttpService:JSONEncode(arr) end)
    showExport(ok and json or "[]")
    notify("تم إنشاء JSON", THEME.cyan)
end)

GenPathsBtn.Activated:Connect(function()
    local lines = {}
    for i = 1, math.min(#State.filteredNodes, 1500) do
        table.insert(lines, getLuaPath(State.filteredNodes[i].inst))
    end
    showExport(table.concat(lines, "\n"))
    notify("تم استخراج المسارات", THEME.cyan)
end)

GenSubtreeBtn.Activated:Connect(function()
    local inst = State.selectedInst
    if not inst then return notify("اختر عنصرًا أولاً", THEME.warning) end
    local lines = {}
    local function dump(obj, d)
        if State.maxDepth > 0 and d > State.maxDepth then return end
        table.insert(lines, string.format("%s[%s] %s (%s)", string.rep("  ", d), obj.ClassName, obj.Name, getLuaPath(obj)))
        for _, ch in ipairs(obj:GetChildren()) do dump(ch, d + 1) end
    end
    dump(inst, 0)
    showExport(table.concat(lines, "\n"))
    notify("تم تصدير الفرع المحدد", THEME.violet)
end)

CopyExpBtn.Activated:Connect(function()
    local content = (lastFullReport ~= "") and lastFullReport or ExportBox.Text
    local ok, msg = Env.copyToClipboard(content)
    notify(msg, ok and THEME.success or THEME.warning)
end)

--// =========================================================================
--// 14. الأحداث، السحب المقيد، والإغلاق الآمن (Lifecycle)
--// =========================================================================
for id, btn in pairs(Tabs) do
    btn.Activated:Connect(function() selectTab(id) end)
end

for id, btn in pairs(filterBtns) do
    btn.Activated:Connect(function()
        State.classFilter = id
        State.currentPage = 1
        for k, b in pairs(filterBtns) do
            local active = (k == id)
            playTween(b, {
                BackgroundColor3 = active and THEME.cyan or THEME.card,
                TextColor3 = active and THEME.bg or THEME.text,
            }, 0.12)
        end
        rebuildFiltered()
        renderTreePage()
    end)
end

local rootOrder = { "Workspace", "Players", "ReplicatedStorage", "Lighting", "StarterGui", "Nil" }
RootBtn.Activated:Connect(function()
    local idx = table.find(rootOrder, State.rootKey) or 1
    State.rootKey = rootOrder[(idx % #rootOrder) + 1]
    RootBtn.Text = "الجذر: " .. State.rootKey
    State.currentPage = 1
    scanRootAsync()
end)

SearchBox:GetPropertyChangedSignal("Text"):Connect(function()
    State.searchQuery = SearchBox.Text
    State.currentPage = 1
    rebuildFiltered()
    renderTreePage()
end)

RefreshBtn.Activated:Connect(scanRootAsync)
PrevBtn.Activated:Connect(function()
    if State.currentPage > 1 then State.currentPage -= 1; renderTreePage() end
end)
NextBtn.Activated:Connect(function()
    local tp = math.max(1, math.ceil(#State.filteredNodes / State.pageSize))
    if State.currentPage < tp then State.currentPage += 1; renderTreePage() end
end)

local function setHidden(hide)
    State.hidden = hide
    if hide then
        Main.Visible = false
        ReopenBtn.Visible = true
    else
        Main.Visible = true
        ReopenBtn.Visible = false
        MainScale.Scale = 0.94
        playTween(MainScale, { Scale = 1 }, 0.18, Enum.EasingStyle.Back)
    end
end

HideBtn.Activated:Connect(function() setHidden(true) end)
ReopenBtn.Activated:Connect(function() setHidden(false) end)

CloseBtn.Activated:Connect(function()
    State.destroyed = true
    if State.spectating and workspace.CurrentCamera and LocalPlayer.Character then
        workspace.CurrentCamera.CameraSubject = LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
    end
    AppMaid:clean()
end)

--// سحب النافذة باللمس أو الماوس مع تقييد الحدود حتى لا تخرج عن شاشة الجوال
local function makeDraggable(handle, target)
    local dragging, dragInput, startPos, startInputPos = false, nil, nil, nil

    handle.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragInput = input
            startInputPos = input.Position
            startPos = target.Position
        end
    end)

    AppMaid:connect(UserInputService.InputChanged, function(input)
        if not dragging then return end
        if input == dragInput or input.UserInputType == Enum.UserInputType.MouseMovement then
            local delta = input.Position - startInputPos
            local cam = workspace.CurrentCamera
            local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
            local newX = startPos.X.Scale * vp.X + startPos.X.Offset + delta.X
            local newY = startPos.Y.Scale * vp.Y + startPos.Y.Offset + delta.Y
            newX = math.clamp(newX, 40, vp.X - 40)
            newY = math.clamp(newY, 30, vp.Y - 30)
            target.Position = UDim2.fromOffset(newX, newY)
        end
    end)

    AppMaid:connect(UserInputService.InputEnded, function(input)
        if input == dragInput or input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = false
            dragInput = nil
        end
    end)
end

makeDraggable(Header, Main)
makeDraggable(ReopenBtn, ReopenBtn)

AppMaid:connect(UserInputService.InputBegan, function(input, processed)
    if processed or State.destroyed then return end
    if input.KeyCode == Enum.KeyCode.RightShift then
        setHidden(not State.hidden)
    elseif input.KeyCode == Enum.KeyCode.F5 then
        scanRootAsync()
    end
end)

local elapsed = 0
AppMaid:connect(RunService.Heartbeat, function(dt)
    if State.destroyed or not State.autoRefresh then return end
    elapsed += dt
    if elapsed >= State.autoInterval then
        elapsed = 0
        scanRootAsync()
    end
end)

AppMaid:connect(Players.PlayerRemoving, function(player)
    if player == LocalPlayer then
        State.destroyed = true
        AppMaid:clean()
    end
end)

--// تشغيل أولي مع حركة دخول ناعمة
MainScale.Scale = 0.92
playTween(MainScale, { Scale = 1 }, 0.22, Enum.EasingStyle.Back)
selectTab("explorer")
scanRootAsync()
