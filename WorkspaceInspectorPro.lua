--[=[
    ============================================================================
      Workspace Inspector Pro v2.0 (Client-Side Explorer & Analyzer)
      Built from scratch for Luau / Roblox Executors
    ============================================================================
      المزايا الأساسية:
        • مستعرض شجري تفاعلي (Expand / Collapse) مع ترقيم صفحات (Pagination) لمنع اللاج.
        • فحص متعدد الجذور: Workspace, Players, ReplicatedStorage, Lighting, StarterGui, Nil.
        • أداة التقاط ثلاثية الأبعاد (3D Picker) لتحديد أي مجسم في العالم بالماوس مباشرة.
        • تمييز بصري (Highlight + SelectionBox) للعنصر المحدد داخل اللعبة.
        • فحص عميق للخصائص مع إمكانية التعديل المباشر (Client-Side) + Attributes + Tags.
        • إجراءات سريعة: Teleport، Focus Camera، Copy Lua Path، Fire ClickDetector/Prompt.
        • فك تشفير السكربتات المحلية (Decompile) إذا كانت بيئة الـ Executor تدعم ذلك.
        • تصدير التقارير بصيغة Text أو JSON أو قائمة مسارات Lua مع نسخ تلقائي للحافظة.
        • إدارة اتصالات كاملة (Cleanup) عند الإغلاق بدون أي تسريب ذاكرة.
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
Env.gethiddenproperty = (typeof(gethiddenproperty) == "function" and gethiddenproperty)
    or (typeof(get_hidden_property) == "function" and get_hidden_property)
    or nil
Env.sethiddenproperty = (typeof(sethiddenproperty) == "function" and sethiddenproperty)
    or (typeof(set_hidden_property) == "function" and set_hidden_property)
    or nil
Env.decompile = (typeof(decompile) == "function" and decompile) or nil
Env.fireclickdetector = (typeof(fireclickdetector) == "function" and fireclickdetector) or nil
Env.fireproximityprompt = (typeof(fireproximityprompt) == "function" and fireproximityprompt) or nil
Env.firetouchinterest = (typeof(firetouchinterest) == "function" and firetouchinterest) or nil

function Env.getService(name)
    return Env.cloneref(game:GetService(name))
end

function Env.safeCall(fn, ...)
    local ok, res = pcall(fn, ...)
    if ok then
        return true, res
    end
    return false, res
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
local APP_NAME = "WorkspaceInspectorProV2"

--// إزالة أي نسخة سابقة قبل التشغيل
local function getGuiContainer()
    if Env.gethui then
        local ok, hui = pcall(Env.gethui)
        if ok and hui then return hui end
    end
    local ok, pGui = pcall(function() return LocalPlayer:FindFirstChildOfClass("PlayerGui") end)
    if CoreGui then
        local testOk = pcall(function() local _ = CoreGui.Name end)
        if testOk then return CoreGui end
    end
    if ok and pGui then return pGui end
    return CoreGui
end

local GuiParent = getGuiContainer()
pcall(function()
    local existing = GuiParent:FindFirstChild(APP_NAME)
    if existing then existing:Destroy() end
end)

--// =========================================================================
--// 2. مدير التنظيف والاتصالات (Cleanup / Maid Manager)
--// =========================================================================
local Maid = {}
Maid.__index = Maid

function Maid.new()
    return setmetatable({ _tasks = {} }, Maid)
end

function Maid:add(taskItem)
    table.insert(self._tasks, taskItem)
    return taskItem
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
--// 3. الإعدادات والحالة العامة (Theme & State)
--// =========================================================================
local THEME = {
    bg          = Color3.fromRGB(15, 17, 23),
    surface     = Color3.fromRGB(22, 25, 34),
    surfaceAlt  = Color3.fromRGB(29, 34, 46),
    surfaceHover= Color3.fromRGB(37, 43, 58),
    input       = Color3.fromRGB(11, 13, 19),
    border      = Color3.fromRGB(52, 60, 82),
    accent      = Color3.fromRGB(68, 138, 255),
    accentDark  = Color3.fromRGB(45, 98, 196),
    success     = Color3.fromRGB(46, 204, 145),
    warning     = Color3.fromRGB(245, 176, 65),
    danger      = Color3.fromRGB(239, 83, 98),
    purple      = Color3.fromRGB(168, 118, 255),
    text        = Color3.fromRGB(238, 242, 252),
    textMuted   = Color3.fromRGB(142, 152, 176),
}

local CLASS_COLORS = {
    Workspace         = THEME.accent,
    Folder            = THEME.warning,
    Model             = Color3.fromRGB(102, 204, 255),
    Part              = THEME.text,
    MeshPart          = Color3.fromRGB(130, 224, 170),
    UnionOperation    = Color3.fromRGB(130, 224, 170),
    LocalScript       = THEME.purple,
    ModuleScript      = Color3.fromRGB(205, 160, 255),
    Script            = THEME.danger,
    RemoteEvent       = Color3.fromRGB(255, 145, 77),
    RemoteFunction    = Color3.fromRGB(255, 145, 77),
    ClickDetector     = THEME.success,
    ProximityPrompt   = THEME.success,
    Sound             = Color3.fromRGB(255, 214, 102),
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
    pageSize        = 250,
    currentPage     = 1,
    rootKey         = "Workspace",
    classFilter     = "All", -- All | Models | Parts | Scripts | Interactive | UI
    searchQuery     = "",
    activeTab       = "explorer",
    selectedInst    = nil,
    expanded        = {}, -- [Instance] = true
    allNodes        = {}, -- cached flat list during scan
    filteredNodes   = {},
    spectating      = false,
    oldCamSubject   = nil,
}

State.expanded[workspace] = true

--// =========================================================================
--// 4. أدوات الفحص وقراءة البيانات (Inspector Engine)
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
            { "PivotOffset", "CFrame" },
        },
    },
    {
        name = "Appearance",
        props = {
            { "Color", "Color3" },
            { "BrickColor", "BrickColor" },
            { "Material", "EnumItem" },
            { "Transparency", "number" },
            { "Reflectance", "number" },
            { "CastShadow", "boolean" },
            { "CanCollide", "boolean" },
            { "CanTouch", "boolean" },
            { "CanQuery", "boolean" },
        },
    },
    {
        name = "Physics & Motion",
        props = {
            { "Anchored", "boolean" },
            { "Massless", "boolean" },
            { "AssemblyLinearVelocity", "Vector3" },
            { "AssemblyAngularVelocity", "Vector3" },
        },
    },
    {
        name = "UI & Display",
        props = {
            { "Visible", "boolean" },
            { "Enabled", "boolean" },
            { "Text", "string" },
            { "TextSize", "number" },
            { "TextColor3", "Color3" },
            { "BackgroundColor3", "Color3" },
            { "BackgroundTransparency", "number" },
            { "Image", "string" },
            { "LayoutOrder", "number" },
            { "ZIndex", "number" },
        },
    },
    {
        name = "Interaction & Behavior",
        props = {
            { "Value", "any" },
            { "MaxActivationDistance", "number" },
            { "HoldDuration", "number" },
            { "ActionText", "string" },
            { "ObjectText", "string" },
            { "KeyboardKeyCode", "EnumItem" },
            { "SoundId", "string" },
            { "Volume", "number" },
            { "PlaybackSpeed", "number" },
            { "Playing", "boolean" },
            { "Looped", "boolean" },
        },
    },
}

local function formatValue(val)
    local t = typeof(val)
    if t == "Instance" then
        local ok, full = pcall(function() return val:GetFullName() end)
        return ok and full or Env.safeStr(val)
    elseif t == "Vector3" then
        return string.format("%.3f, %.3f, %.3f", val.X, val.Y, val.Z)
    elseif t == "Vector2" then
        return string.format("%.3f, %.3f", val.X, val.Y)
    elseif t == "Color3" then
        return string.format("%d, %d, %d", math.round(val.R * 255), math.round(val.G * 255), math.round(val.B * 255))
    elseif t == "CFrame" then
        local p = val.Position
        return string.format("Pos(%.2f, %.2f, %.2f)", p.X, p.Y, p.Z)
    elseif t == "BrickColor" then
        return val.Name
    elseif t == "EnumItem" then
        return tostring(val)
    elseif t == "table" then
        return "<table:" .. tostring(#val) .. ">"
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

    local joined = table.concat(parts, "")
    joined = joined:gsub("^%.", "")
    return joined
end

local function matchesClassFilter(inst)
    local filter = State.classFilter
    if filter == "All" then return true end
    local ok, className = pcall(function() return inst.ClassName end)
    if not ok then return false end

    if filter == "Models" then
        return inst:IsA("Model") or inst:IsA("Folder")
    elseif filter == "Parts" then
        return inst:IsA("BasePart")
    elseif filter == "Scripts" then
        return inst:IsA("LuaSourceContainer") or className:find("Remote") ~= nil
    elseif filter == "Interactive" then
        return inst:IsA("ClickDetector") or inst:IsA("ProximityPrompt") or inst:IsA("Seat") or inst:IsA("Tool")
    elseif filter == "UI" then
        return inst:IsA("GuiObject") or inst:IsA("LayerCollector")
    end
    return true
end

local function matchesSearch(inst)
    local q = State.searchQuery
    if q == "" then return true end
    local okName, name = pcall(function() return inst.Name end)
    local okClass, className = pcall(function() return inst.ClassName end)
    local okPath, path = pcall(function() return inst:GetFullName() end)
    name = okName and name or ""
    className = okClass and className or ""
    path = okPath and path or ""

    if State.usePattern then
        local ok1, m1 = pcall(string.find, name, q)
        local ok2, m2 = pcall(string.find, className, q)
        local ok3, m3 = pcall(string.find, path, q)
        return (ok1 and m1 ~= nil) or (ok2 and m2 ~= nil) or (ok3 and m3 ~= nil)
    else
        local lq = q:lower()
        return name:lower():find(lq, 1, true) ~= nil
            or className:lower():find(lq, 1, true) ~= nil
            or path:lower():find(lq, 1, true) ~= nil
    end
end

local function getRootInstances()
    local key = State.rootKey
    if key == "Workspace" then
        return { workspace }
    elseif key == "Players" then
        return { Players }
    elseif key == "ReplicatedStorage" then
        return { ReplicatedStorage }
    elseif key == "Lighting" then
        return { Lighting }
    elseif key == "StarterGui" then
        return { StarterGui }
    elseif key == "Nil" then
        if Env.getnilinstances then
            local ok, list = pcall(Env.getnilinstances)
            if ok and typeof(list) == "table" then
                return list
            end
        end
        return {}
    end
    return { workspace }
end

--// =========================================================================
--// 5. بناء الواجهة الرسومية (UI Factory & Layout)
--// =========================================================================
local function create(className, props, parent)
    local inst = Instance.new(className)
    for k, v in pairs(props or {}) do
        pcall(function() inst[k] = v end)
    end
    if parent then inst.Parent = parent end
    return inst
end

local function addCorner(parent, radius)
    return create("UICorner", { CornerRadius = UDim.new(0, radius or 8) }, parent)
end

local function addStroke(parent, color, thickness, transparency)
    return create("UIStroke", {
        Color = color or THEME.border,
        Thickness = thickness or 1,
        Transparency = transparency or 0,
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
    }, parent)
end

local function addPadding(parent, top, right, bottom, left)
    return create("UIPadding", {
        PaddingTop = UDim.new(0, top or 0),
        PaddingRight = UDim.new(0, right or 0),
        PaddingBottom = UDim.new(0, bottom or 0),
        PaddingLeft = UDim.new(0, left or 0),
    }, parent)
end

local function tween(obj, props, duration)
    local ok, t = pcall(function()
        return TweenService:Create(obj, TweenInfo.new(duration or 0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props)
    end)
    if ok and t then t:Play() end
end

local ScreenGui = AppMaid:add(create("ScreenGui", {
    Name = APP_NAME,
    ResetOnSpawn = false,
    ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
    IgnoreGuiInset = true,
}, GuiParent))

--// التمييز البصري ثلاثي الأبعاد
local WorldHighlight = AppMaid:add(create("Highlight", {
    Name = "WIP_Highlight",
    FillColor = THEME.accent,
    OutlineColor = Color3.fromRGB(255, 255, 255),
    FillTransparency = 0.65,
    OutlineTransparency = 0.05,
    DepthMode = Enum.HighlightDepthMode.AlwaysOnTop,
    Enabled = false,
}, ScreenGui))

local WorldBox = AppMaid:add(create("SelectionBox", {
    Name = "WIP_SelectionBox",
    Color3 = THEME.accent,
    LineThickness = 0.04,
    SurfaceTransparency = 1,
    Visible = false,
}, ScreenGui))

--// النافذة الرئيسية
local Main = create("Frame", {
    Name = "MainWindow",
    Size = UDim2.new(0, 1020, 0, 660),
    Position = UDim2.new(0.5, -510, 0.5, -330),
    BackgroundColor3 = THEME.bg,
    BorderSizePixel = 0,
    Active = true,
}, ScreenGui)
addCorner(Main, 12)
addStroke(Main, THEME.border, 1.2)

--// الشريط العلوي (Header)
local Header = create("Frame", {
    Size = UDim2.new(1, 0, 0, 52),
    BackgroundColor3 = THEME.surface,
    BorderSizePixel = 0,
}, Main)
addCorner(Header, 12)
create("Frame", { -- تغطية الحواف السفلية للـ Header
    Size = UDim2.new(1, 0, 0, 12),
    Position = UDim2.new(0, 0, 1, -12),
    BackgroundColor3 = THEME.surface,
    BorderSizePixel = 0,
}, Header)
create("Frame", { -- خط فاصل سفلي
    Size = UDim2.new(1, 0, 0, 1),
    Position = UDim2.new(0, 0, 1, -1),
    BackgroundColor3 = THEME.border,
    BorderSizePixel = 0,
}, Header)

create("TextLabel", {
    Size = UDim2.new(0, 280, 0, 24),
    Position = UDim2.new(0, 16, 0, 6),
    BackgroundTransparency = 1,
    Text = "WORKSPACE INSPECTOR PRO",
    TextColor3 = THEME.text,
    Font = Enum.Font.GothamBold,
    TextSize = 16,
    TextXAlignment = Enum.TextXAlignment.Left,
}, Header)

local SubStatus = create("TextLabel", {
    Size = UDim2.new(0, 420, 0, 16),
    Position = UDim2.new(0, 16, 0, 30),
    BackgroundTransparency = 1,
    Text = "v2.0 • وضع القراءة والتحليل الفوري",
    TextColor3 = THEME.textMuted,
    Font = Enum.Font.Gotham,
    TextSize = 11,
    TextXAlignment = Enum.TextXAlignment.Left,
}, Header)

--// أزرار الشريط العلوي
local function makeHeaderBtn(text, bg, posOffset, width)
    local btn = create("TextButton", {
        Size = UDim2.new(0, width or 32, 0, 30),
        Position = UDim2.new(1, posOffset, 0, 11),
        BackgroundColor3 = bg,
        Text = text,
        TextColor3 = THEME.text,
        Font = Enum.Font.GothamBold,
        TextSize = 14,
        AutoButtonColor = false,
    }, Header)
    addCorner(btn, 7)
    return btn
end

local CloseBtn = makeHeaderBtn("×", THEME.danger, -42, 30)
local HideBtn = makeHeaderBtn("—", THEME.surfaceAlt, -78, 30)
local PickerBtn = makeHeaderBtn("⌖ تحديد من العالم", THEME.surfaceAlt, -225, 138)
addStroke(PickerBtn, THEME.border, 1)

--// الزر العائم لإعادة إظهار الواجهة
local ReopenBtn = create("TextButton", {
    Size = UDim2.new(0, 175, 0, 36),
    Position = UDim2.new(0, 20, 0, 60),
    BackgroundColor3 = THEME.accent,
    Text = "◈ إظهار Inspector Pro",
    TextColor3 = THEME.text,
    Font = Enum.Font.GothamBold,
    TextSize = 12,
    Visible = false,
    ZIndex = 50,
}, ScreenGui)
addCorner(ReopenBtn, 18)
addStroke(ReopenBtn, Color3.fromRGB(255, 255, 255), 1, 0.7)

--// الشريط الجانبي (Sidebar)
local Sidebar = create("Frame", {
    Size = UDim2.new(0, 185, 1, -82),
    Position = UDim2.new(0, 0, 0, 52),
    BackgroundColor3 = THEME.surface,
    BorderSizePixel = 0,
}, Main)
create("Frame", {
    Size = UDim2.new(0, 1, 1, 0),
    Position = UDim2.new(1, -1, 0, 0),
    BackgroundColor3 = THEME.border,
    BorderSizePixel = 0,
}, Sidebar)

--// منطقة المحتوى
local Body = create("Frame", {
    Size = UDim2.new(1, -185, 1, -82),
    Position = UDim2.new(0, 185, 0, 52),
    BackgroundColor3 = THEME.bg,
    BorderSizePixel = 0,
}, Main)

--// شريط الحالة السفلي (Footer)
local Footer = create("Frame", {
    Size = UDim2.new(1, 0, 0, 30),
    Position = UDim2.new(0, 0, 1, -30),
    BackgroundColor3 = THEME.surface,
    BorderSizePixel = 0,
}, Main)
create("Frame", {
    Size = UDim2.new(1, 0, 0, 1),
    BackgroundColor3 = THEME.border,
    BorderSizePixel = 0,
}, Footer)

local FooterStatus = create("TextLabel", {
    Size = UDim2.new(0.65, -16, 1, 0),
    Position = UDim2.new(0, 14, 0, 0),
    BackgroundTransparency = 1,
    Text = "جاهز للفحص",
    TextColor3 = THEME.textMuted,
    Font = Enum.Font.Gotham,
    TextSize = 11,
    TextXAlignment = Enum.TextXAlignment.Left,
}, Footer)

local FooterStats = create("TextLabel", {
    Size = UDim2.new(0.35, -14, 1, 0),
    Position = UDim2.new(0.65, 0, 0, 0),
    BackgroundTransparency = 1,
    Text = "RightShift: إخفاء | F5: تحديث",
    TextColor3 = THEME.textMuted,
    Font = Enum.Font.Code,
    TextSize = 11,
    TextXAlignment = Enum.TextXAlignment.Right,
}, Footer)

--// إشعار عائم (Toast)
local Toast = create("TextLabel", {
    Size = UDim2.new(0, 340, 0, 36),
    Position = UDim2.new(0.5, -170, 1, -76),
    BackgroundColor3 = THEME.surfaceAlt,
    Text = "",
    TextColor3 = THEME.text,
    Font = Enum.Font.GothamBold,
    TextSize = 12,
    Visible = false,
    ZIndex = 40,
}, Main)
addCorner(Toast, 8)
local ToastStroke = addStroke(Toast, THEME.accent, 1.2)

local toastSeq = 0
local function notify(msg, color)
    toastSeq += 1
    local id = toastSeq
    Toast.Text = msg
    Toast.TextColor3 = color or THEME.text
    ToastStroke.Color = color or THEME.accent
    Toast.Visible = true
    task.delay(2.5, function()
        if id == toastSeq and not State.destroyed then
            Toast.Visible = false
        end
    end)
end

local function setFooter(msg, color)
    FooterStatus.Text = msg
    FooterStatus.TextColor3 = color or THEME.textMuted
end

--// التبويبات (Tabs)
local Tabs = {}
local Pages = {}

local function createTab(id, title, order)
    local btn = create("TextButton", {
        Size = UDim2.new(1, -20, 0, 38),
        Position = UDim2.new(0, 10, 0, 14 + (order - 1) * 44),
        BackgroundColor3 = THEME.surfaceAlt,
        Text = title,
        TextColor3 = THEME.textMuted,
        Font = Enum.Font.GothamBold,
        TextSize = 13,
        TextXAlignment = Enum.TextXAlignment.Left,
        AutoButtonColor = false,
    }, Sidebar)
    addCorner(btn, 8)
    addPadding(btn, 0, 10, 0, 12)

    local page = create("Frame", {
        Size = UDim2.new(1, -24, 1, -20),
        Position = UDim2.new(0, 12, 0, 10),
        BackgroundTransparency = 1,
        Visible = false,
    }, Body)

    Tabs[id] = btn
    Pages[id] = page
    return btn, page
end

local function selectTab(id)
    State.activeTab = id
    for k, page in pairs(Pages) do
        page.Visible = (k == id)
    end
    for k, btn in pairs(Tabs) do
        local active = (k == id)
        tween(btn, {
            BackgroundColor3 = active and THEME.accent or THEME.surfaceAlt,
            TextColor3 = active and THEME.text or THEME.textMuted,
        }, 0.14)
    end
end

createTab("explorer", "▦  المستعرض الشجري", 1)
createTab("inspector", "◈  خصائص العنصر", 2)
createTab("export", "▤  التقرير والتصدير", 3)
createTab("settings", "⚙  الإعدادات", 4)

--// بطاقة مختصرة للعنصر المحدد في أسفل القائمة الجانبية
local SelectedCard = create("Frame", {
    Size = UDim2.new(1, -20, 0, 110),
    Position = UDim2.new(0, 10, 1, -120),
    BackgroundColor3 = THEME.input,
    BorderSizePixel = 0,
}, Sidebar)
addCorner(SelectedCard, 8)
addStroke(SelectedCard, THEME.border, 1)
addPadding(SelectedCard, 8, 8, 8, 8)

local CardTitle = create("TextLabel", {
    Size = UDim2.new(1, 0, 0, 18),
    BackgroundTransparency = 1,
    Text = "لا يوجد عنصر محدد",
    TextColor3 = THEME.text,
    Font = Enum.Font.GothamBold,
    TextSize = 12,
    TextXAlignment = Enum.TextXAlignment.Left,
    TextTruncate = Enum.TextTruncate.AtEnd,
}, SelectedCard)

local CardClass = create("TextLabel", {
    Size = UDim2.new(1, 0, 0, 16),
    Position = UDim2.new(0, 0, 0, 18),
    BackgroundTransparency = 1,
    Text = "اختر عنصرًا من الشجرة",
    TextColor3 = THEME.accent,
    Font = Enum.Font.Code,
    TextSize = 11,
    TextXAlignment = Enum.TextXAlignment.Left,
    TextTruncate = Enum.TextTruncate.AtEnd,
}, SelectedCard)

local CardActionRow = create("Frame", {
    Size = UDim2.new(1, 0, 0, 26),
    Position = UDim2.new(0, 0, 0, 42),
    BackgroundTransparency = 1,
}, SelectedCard)

local QuickTP = create("TextButton", {
    Size = UDim2.new(0.48, 0, 1, 0),
    BackgroundColor3 = THEME.surfaceAlt,
    Text = "انتقال TP",
    TextColor3 = THEME.text,
    Font = Enum.Font.GothamBold,
    TextSize = 11,
}, CardActionRow)
addCorner(QuickTP, 5)

local QuickCopy = create("TextButton", {
    Size = UDim2.new(0.48, 0, 1, 0),
    Position = UDim2.new(0.52, 0, 0, 0),
    BackgroundColor3 = THEME.surfaceAlt,
    Text = "نسخ المسار",
    TextColor3 = THEME.text,
    Font = Enum.Font.GothamBold,
    TextSize = 11,
}, CardActionRow)
addCorner(QuickCopy, 5)

local QuickSpectate = create("TextButton", {
    Size = UDim2.new(1, 0, 0, 24),
    Position = UDim2.new(0, 0, 0, 72),
    BackgroundColor3 = THEME.surfaceAlt,
    Text = "تركيز الكاميرا",
    TextColor3 = THEME.textMuted,
    Font = Enum.Font.GothamBold,
    TextSize = 11,
}, SelectedCard)
addCorner(QuickSpectate, 5)

--// =========================================================================
--// 6. صفحة المستعرض الشجري (Explorer Page)
--// =========================================================================
local ExplorerPage = Pages.explorer

-- شريط البحث والأدوات العلوي
local SearchBar = create("Frame", {
    Size = UDim2.new(1, 0, 0, 38),
    BackgroundTransparency = 1,
}, ExplorerPage)

local SearchBox = create("TextBox", {
    Size = UDim2.new(1, -290, 1, 0),
    BackgroundColor3 = THEME.input,
    PlaceholderText = "ابحث بالاسم، النوع، أو المسار...",
    PlaceholderColor3 = THEME.textMuted,
    Text = "",
    TextColor3 = THEME.text,
    Font = Enum.Font.Gotham,
    TextSize = 13,
    ClearTextOnFocus = false,
    TextXAlignment = Enum.TextXAlignment.Left,
}, SearchBar)
addCorner(SearchBox, 8)
addStroke(SearchBox, THEME.border, 1)
addPadding(SearchBox, 0, 10, 0, 10)

local RootBtn = create("TextButton", {
    Size = UDim2.new(0, 140, 1, 0),
    Position = UDim2.new(1, -280, 0, 0),
    BackgroundColor3 = THEME.surfaceAlt,
    Text = "الجذر: Workspace",
    TextColor3 = THEME.text,
    Font = Enum.Font.GothamBold,
    TextSize = 12,
}, SearchBar)
addCorner(RootBtn, 8)
addStroke(RootBtn, THEME.border, 1)

local RefreshBtn = create("TextButton", {
    Size = UDim2.new(0, 130, 1, 0),
    Position = UDim2.new(1, -130, 0, 0),
    BackgroundColor3 = THEME.accent,
    Text = "⟳ تحديث الفحص",
    TextColor3 = THEME.text,
    Font = Enum.Font.GothamBold,
    TextSize = 12,
}, SearchBar)
addCorner(RefreshBtn, 8)

-- شريط الفلاتر السريعة
local FilterRow = create("Frame", {
    Size = UDim2.new(1, 0, 0, 30),
    Position = UDim2.new(0, 0, 0, 44),
    BackgroundTransparency = 1,
}, ExplorerPage)

local filterDefs = {
    { id = "All", label = "الكل" },
    { id = "Models", label = "Models / Folders" },
    { id = "Parts", label = "Parts" },
    { id = "Scripts", label = "Scripts / Remotes" },
    { id = "Interactive", label = "تفاعلية" },
    { id = "UI", label = "UI" },
}

local filterBtns = {}
local fx = 0
for _, def in ipairs(filterDefs) do
    local w = math.max(66, #def.label * 7 + 22)
    local b = create("TextButton", {
        Size = UDim2.new(0, w, 1, 0),
        Position = UDim2.new(0, fx, 0, 0),
        BackgroundColor3 = (def.id == "All") and THEME.accent or THEME.surfaceAlt,
        Text = def.label,
        TextColor3 = THEME.text,
        Font = Enum.Font.GothamBold,
        TextSize = 11,
        AutoButtonColor = false,
    }, FilterRow)
    addCorner(b, 6)
    filterBtns[def.id] = b
    fx += w + 6
end

-- حاوية الشجرة
local TreeScroll = create("ScrollingFrame", {
    Size = UDim2.new(1, 0, 1, -118),
    Position = UDim2.new(0, 0, 0, 80),
    BackgroundColor3 = THEME.surface,
    BorderSizePixel = 0,
    ScrollBarThickness = 6,
    ScrollBarImageColor3 = THEME.border,
    CanvasSize = UDim2.new(0, 0, 0, 0),
    AutomaticCanvasSize = Enum.AutomaticSize.Y,
}, ExplorerPage)
addCorner(TreeScroll, 10)
addStroke(TreeScroll, THEME.border, 1)
addPadding(TreeScroll, 6, 6, 6, 6)

local TreeLayout = create("UIListLayout", {
    Padding = UDim.new(0, 3),
    SortOrder = Enum.SortOrder.LayoutOrder,
}, TreeScroll)

-- شريط الصفحات (Pagination) أسفل الشجرة
local PageBar = create("Frame", {
    Size = UDim2.new(1, 0, 0, 32),
    Position = UDim2.new(0, 0, 1, -32),
    BackgroundTransparency = 1,
}, ExplorerPage)

local PrevPageBtn = create("TextButton", {
    Size = UDim2.new(0, 90, 1, 0),
    BackgroundColor3 = THEME.surfaceAlt,
    Text = "◂ السابق",
    TextColor3 = THEME.text,
    Font = Enum.Font.GothamBold,
    TextSize = 12,
}, PageBar)
addCorner(PrevPageBtn, 6)

local PageLabel = create("TextLabel", {
    Size = UDim2.new(1, -200, 1, 0),
    Position = UDim2.new(0, 100, 0, 0),
    BackgroundTransparency = 1,
    Text = "صفحة 1 / 1 (0 عنصر)",
    TextColor3 = THEME.textMuted,
    Font = Enum.Font.Gotham,
    TextSize = 12,
}, PageBar)

local NextPageBtn = create("TextButton", {
    Size = UDim2.new(0, 90, 1, 0),
    Position = UDim2.new(1, -90, 0, 0),
    BackgroundColor3 = THEME.surfaceAlt,
    Text = "التالي ▸",
    TextColor3 = THEME.text,
    Font = Enum.Font.GothamBold,
    TextSize = 12,
}, PageBar)
addCorner(NextPageBtn, 6)

--// =========================================================================
--// 7. صفحة خصائص العنصر (Inspector Page)
--// =========================================================================
local InspectorPage = Pages.inspector

local InspTop = create("Frame", {
    Size = UDim2.new(1, 0, 0, 44),
    BackgroundColor3 = THEME.surface,
    BorderSizePixel = 0,
}, InspectorPage)
addCorner(InspTop, 8)
addStroke(InspTop, THEME.border, 1)
addPadding(InspTop, 0, 10, 0, 12)

local InspTitle = create("TextLabel", {
    Size = UDim2.new(1, -340, 1, 0),
    BackgroundTransparency = 1,
    Text = "لم يتم اختيار عنصر",
    TextColor3 = THEME.text,
    Font = Enum.Font.GothamBold,
    TextSize = 14,
    TextXAlignment = Enum.TextXAlignment.Left,
    TextTruncate = Enum.TextTruncate.AtEnd,
}, InspTop)

local function makeInspBtn(text, bg, posX, width)
    local b = create("TextButton", {
        Size = UDim2.new(0, width, 0, 28),
        Position = UDim2.new(1, posX, 0.5, -14),
        BackgroundColor3 = bg,
        Text = text,
        TextColor3 = THEME.text,
        Font = Enum.Font.GothamBold,
        TextSize = 11,
    }, InspTop)
    addCorner(b, 6)
    return b
end

local InspInteractBtn = makeInspBtn("⚡ تفاعل", THEME.success, -328, 76)
local InspDecompileBtn = makeInspBtn("</> سكربت", THEME.purple, -244, 82)
local InspCloneBtn = makeInspBtn("❐ نسخ", THEME.surfaceAlt, -154, 68)
local InspDelBtn = makeInspBtn("✕ حذف", THEME.danger, -78, 68)

local InspScroll = create("ScrollingFrame", {
    Size = UDim2.new(1, 0, 1, -52),
    Position = UDim2.new(0, 0, 0, 52),
    BackgroundColor3 = THEME.surface,
    BorderSizePixel = 0,
    ScrollBarThickness = 6,
    ScrollBarImageColor3 = THEME.border,
    CanvasSize = UDim2.new(0, 0, 0, 0),
    AutomaticCanvasSize = Enum.AutomaticSize.Y,
}, InspectorPage)
addCorner(InspScroll, 10)
addStroke(InspScroll, THEME.border, 1)
addPadding(InspScroll, 8, 8, 8, 8)

create("UIListLayout", {
    Padding = UDim.new(0, 4),
    SortOrder = Enum.SortOrder.LayoutOrder,
}, InspScroll)

--// =========================================================================
--// 8. صفحة التقرير والتصدير (Export Page)
--// =========================================================================
local ExportPage = Pages.export

local ExportTools = create("Frame", {
    Size = UDim2.new(1, 0, 0, 38),
    BackgroundTransparency = 1,
}, ExportPage)

local function makeExportBtn(text, bg, x, w)
    local b = create("TextButton", {
        Size = UDim2.new(0, w, 1, 0),
        Position = UDim2.new(0, x, 0, 0),
        BackgroundColor3 = bg,
        Text = text,
        TextColor3 = THEME.text,
        Font = Enum.Font.GothamBold,
        TextSize = 12,
    }, ExportTools)
    addCorner(b, 7)
    return b
end

local GenTextBtn = makeExportBtn("تقرير نصي (Tree)", THEME.accent, 0, 130)
local GenJsonBtn = makeExportBtn("تصدير JSON", THEME.surfaceAlt, 138, 110)
local GenPathsBtn = makeExportBtn("مسارات Lua", THEME.surfaceAlt, 256, 110)
local GenSubtreeBtn = makeExportBtn("الفرع المحدد فقط", THEME.purple, 374, 130)
local CopyExportBtn = makeExportBtn("⧉ نسخ التقرير", THEME.success, 512, 130)

local ExportScroll = create("ScrollingFrame", {
    Size = UDim2.new(1, 0, 1, -46),
    Position = UDim2.new(0, 0, 0, 46),
    BackgroundColor3 = THEME.input,
    BorderSizePixel = 0,
    ScrollBarThickness = 6,
    ScrollBarImageColor3 = THEME.border,
    CanvasSize = UDim2.new(0, 0, 0, 0),
    AutomaticCanvasSize = Enum.AutomaticSize.XY,
}, ExportPage)
addCorner(ExportScroll, 10)
addStroke(ExportScroll, THEME.border, 1)
addPadding(ExportScroll, 10, 10, 10, 10)

local ExportBox = create("TextBox", {
    Size = UDim2.new(1, 0, 0, 0),
    AutomaticSize = Enum.AutomaticSize.XY,
    BackgroundTransparency = 1,
    Text = "-- اختر نوع التقرير من الأزرار بالأعلى لإنشائه.",
    TextColor3 = THEME.text,
    Font = Enum.Font.Code,
    TextSize = 12,
    TextXAlignment = Enum.TextXAlignment.Left,
    TextYAlignment = Enum.TextYAlignment.Top,
    MultiLine = true,
    TextEditable = false,
    ClearTextOnFocus = false,
    TextWrapped = false,
}, ExportScroll)

local lastFullReport = ""

--// =========================================================================
--// 9. صفحة الإعدادات (Settings Page)
--// =========================================================================
local SettingsPage = Pages.settings

local SettingsScroll = create("ScrollingFrame", {
    Size = UDim2.new(1, 0, 1, 0),
    BackgroundColor3 = THEME.surface,
    BorderSizePixel = 0,
    ScrollBarThickness = 6,
    CanvasSize = UDim2.new(0, 0, 0, 0),
    AutomaticCanvasSize = Enum.AutomaticSize.Y,
}, SettingsPage)
addCorner(SettingsScroll, 10)
addStroke(SettingsScroll, THEME.border, 1)
addPadding(SettingsScroll, 12, 14, 12, 14)

create("UIListLayout", {
    Padding = UDim.new(0, 8),
    SortOrder = Enum.SortOrder.LayoutOrder,
}, SettingsScroll)

local function addToggleSetting(title, desc, initial, onChange)
    local row = create("Frame", {
        Size = UDim2.new(1, 0, 0, 50),
        BackgroundColor3 = THEME.surfaceAlt,
        BorderSizePixel = 0,
    }, SettingsScroll)
    addCorner(row, 8)
    addPadding(row, 6, 12, 6, 12)

    create("TextLabel", {
        Size = UDim2.new(1, -130, 0, 20),
        BackgroundTransparency = 1,
        Text = title,
        TextColor3 = THEME.text,
        Font = Enum.Font.GothamBold,
        TextSize = 13,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, row)

    create("TextLabel", {
        Size = UDim2.new(1, -130, 0, 16),
        Position = UDim2.new(0, 0, 0, 20),
        BackgroundTransparency = 1,
        Text = desc,
        TextColor3 = THEME.textMuted,
        Font = Enum.Font.Gotham,
        TextSize = 11,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, row)

    local val = initial
    local btn = create("TextButton", {
        Size = UDim2.new(0, 105, 0, 30),
        Position = UDim2.new(1, -105, 0.5, -15),
        BackgroundColor3 = val and THEME.success or THEME.input,
        Text = val and "مفعّل" or "معطّل",
        TextColor3 = THEME.text,
        Font = Enum.Font.GothamBold,
        TextSize = 12,
    }, row)
    addCorner(btn, 6)

    btn.MouseButton1Click:Connect(function()
        val = not val
        btn.Text = val and "مفعّل" or "معطّل"
        tween(btn, { BackgroundColor3 = val and THEME.success or THEME.input }, 0.14)
        onChange(val)
    end)
end

local function addNumberSetting(title, desc, initial, minVal, maxVal, onChange)
    local row = create("Frame", {
        Size = UDim2.new(1, 0, 0, 50),
        BackgroundColor3 = THEME.surfaceAlt,
        BorderSizePixel = 0,
    }, SettingsScroll)
    addCorner(row, 8)
    addPadding(row, 6, 12, 6, 12)

    create("TextLabel", {
        Size = UDim2.new(1, -130, 0, 20),
        BackgroundTransparency = 1,
        Text = title,
        TextColor3 = THEME.text,
        Font = Enum.Font.GothamBold,
        TextSize = 13,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, row)

    create("TextLabel", {
        Size = UDim2.new(1, -130, 0, 16),
        Position = UDim2.new(0, 0, 0, 20),
        BackgroundTransparency = 1,
        Text = desc,
        TextColor3 = THEME.textMuted,
        Font = Enum.Font.Gotham,
        TextSize = 11,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, row)

    local box = create("TextBox", {
        Size = UDim2.new(0, 105, 0, 30),
        Position = UDim2.new(1, -105, 0.5, -15),
        BackgroundColor3 = THEME.input,
        Text = tostring(initial),
        TextColor3 = THEME.text,
        Font = Enum.Font.Code,
        TextSize = 13,
        ClearTextOnFocus = false,
    }, row)
    addCorner(box, 6)
    addStroke(box, THEME.border, 1)

    box.FocusLost:Connect(function()
        local num = tonumber(box.Text)
        if not num then num = initial end
        num = math.clamp(math.floor(num), minVal, maxVal)
        box.Text = tostring(num)
        onChange(num)
    end)
end

addToggleSetting("تمييز ثلاثي الأبعاد (Highlight)", "إظهار إطار مضيء حول العنصر المحدد في اللعبة", true, function(v)
    State.showHighlight = v
    if not v then
        WorldHighlight.Enabled = false
        WorldBox.Visible = false
    end
end)

addToggleSetting("إظهار التمييز خلف الجدران (AlwaysOnTop)", "رؤية العنصر المحدد حتى لو كان خلف المباني", true, function(v)
    State.highlightOnTop = v
    WorldHighlight.DepthMode = v and Enum.HighlightDepthMode.AlwaysOnTop or Enum.HighlightDepthMode.Occluded
end)

addToggleSetting("تضمين الخصائص في التقرير", "إضافة القيم التفصيلية للخصائص عند التصدير", true, function(v)
    State.includeProps = v
end)

addToggleSetting("تضمين Attributes و Tags", "قراءة الخصائص المخصصة والوسوم (CollectionService)", true, function(v)
    State.includeAttrs = v
    State.includeTags = v
end)

addToggleSetting("البحث بنمط Lua Patterns", "استخدام تعبيرات Lua النمطية (مثل ^Part%d+) في البحث", false, function(v)
    State.usePattern = v
end)

addToggleSetting("تحديث تلقائي كل 15 ثانية", "إعادة فحص الشجرة تلقائيًا بشكل دوري", false, function(v)
    State.autoRefresh = v
end)

addNumberSetting("العمق الأقصى للفحص (0 = بلا حد)", "تحديد عمق المستويات لتسريع الفحص في المابات الضخمة", 0, 0, 100, function(n)
    State.maxDepth = n
end)

addNumberSetting("عدد العناصر في الصفحة", "تحسين الأداء بتقسيم العرض (من 50 إلى 600)", 250, 50, 600, function(n)
    State.pageSize = n
    State.currentPage = 1
end)

--// =========================================================================
--// 10. منطق العرض والتفاعل (Rendering, Inspector & Actions)
--// =========================================================================
local function updateWorldHighlight(inst)
    if not State.showHighlight or not inst then
        WorldHighlight.Enabled = false
        WorldBox.Visible = false
        return
    end
    local okAttach = pcall(function()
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
    if not okAttach then
        WorldHighlight.Enabled = false
        WorldBox.Visible = false
    end
end

local function clearContainer(container)
    for _, child in ipairs(container:GetChildren()) do
        if not child:IsA("UIListLayout") and not child:IsA("UIPadding") then
            child:Destroy()
        end
    end
end

local function renderInspector(inst)
    clearContainer(InspScroll)
    if not inst or not inst.Parent and State.rootKey ~= "Nil" and inst ~= game then
        InspTitle.Text = "لم يتم اختيار عنصر"
        CardTitle.Text = "لا يوجد عنصر محدد"
        CardClass.Text = "اختر عنصرًا من الشجرة"
        updateWorldHighlight(nil)
        return
    end

    local okName, name = pcall(function() return inst.Name end)
    local okClass, className = pcall(function() return inst.ClassName end)
    name = okName and name or "?"
    className = okClass and className or "?"

    InspTitle.Text = string.format("%s  <%s>", name, className)
    CardTitle.Text = name
    CardClass.Text = "<" .. className .. ">"
    updateWorldHighlight(inst)

    local order = 0
    local function addSectionHeader(title)
        order += 1
        local lbl = create("TextLabel", {
            Size = UDim2.new(1, 0, 0, 26),
            BackgroundColor3 = THEME.input,
            Text = "  ▾  " .. title,
            TextColor3 = THEME.warning,
            Font = Enum.Font.GothamBold,
            TextSize = 12,
            TextXAlignment = Enum.TextXAlignment.Left,
            LayoutOrder = order,
        }, InspScroll)
        addCorner(lbl, 6)
    end

    local function addPropRow(propName, valStr, valueType, rawValue, readOnly)
        order += 1
        local row = create("Frame", {
            Size = UDim2.new(1, 0, 0, 30),
            BackgroundColor3 = THEME.surfaceAlt,
            BorderSizePixel = 0,
            LayoutOrder = order,
        }, InspScroll)
        addCorner(row, 6)

        create("TextLabel", {
            Size = UDim2.new(0.36, -8, 1, 0),
            Position = UDim2.new(0, 10, 0, 0),
            BackgroundTransparency = 1,
            Text = propName,
            TextColor3 = THEME.accent,
            Font = Enum.Font.GothamBold,
            TextSize = 12,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd,
        }, row)

        if valueType == "boolean" and not readOnly then
            local curr = (rawValue == true)
            local toggle = create("TextButton", {
                Size = UDim2.new(0, 90, 0, 22),
                Position = UDim2.new(0.38, 0, 0.5, -11),
                BackgroundColor3 = curr and THEME.success or THEME.input,
                Text = tostring(curr),
                TextColor3 = THEME.text,
                Font = Enum.Font.Code,
                TextSize = 12,
            }, row)
            addCorner(toggle, 5)
            toggle.MouseButton1Click:Connect(function()
                local ok = pcall(function() inst[propName] = not curr end)
                if ok then
                    curr = not curr
                    toggle.Text = tostring(curr)
                    toggle.BackgroundColor3 = curr and THEME.success or THEME.input
                    notify("تم تعديل " .. propName .. " إلى " .. tostring(curr), THEME.success)
                else
                    notify("تعذر تعديل الخاصية (محمية)", THEME.danger)
                end
            end)
        elseif not readOnly and (valueType == "string" or valueType == "number") then
            local box = create("TextBox", {
                Size = UDim2.new(0.60, -8, 0, 22),
                Position = UDim2.new(0.38, 0, 0.5, -11),
                BackgroundColor3 = THEME.input,
                Text = valStr,
                TextColor3 = THEME.text,
                Font = Enum.Font.Code,
                TextSize = 12,
                TextXAlignment = Enum.TextXAlignment.Left,
                ClearTextOnFocus = false,
            }, row)
            addCorner(box, 5)
            addPadding(box, 0, 6, 0, 6)
            box.FocusLost:Connect(function(enterPressed)
                if not enterPressed then return end
                local newVal = box.Text
                if valueType == "number" then
                    newVal = tonumber(newVal)
                    if not newVal then
                        box.Text = valStr
                        return
                    end
                end
                local ok = pcall(function() inst[propName] = newVal end)
                if ok then
                    valStr = tostring(newVal)
                    notify("تم تحديث " .. propName, THEME.success)
                else
                    box.Text = valStr
                    notify("تعذر تعديل الخاصية", THEME.danger)
                end
            end)
        else
            create("TextBox", {
                Size = UDim2.new(0.60, -8, 1, 0),
                Position = UDim2.new(0.38, 0, 0, 0),
                BackgroundTransparency = 1,
                Text = valStr,
                TextColor3 = THEME.text,
                Font = Enum.Font.Code,
                TextSize = 12,
                TextXAlignment = Enum.TextXAlignment.Left,
                TextEditable = false,
                ClearTextOnFocus = false,
            }, row)
        end
    end

    addSectionHeader("General Info")
    addPropRow("Lua Path", getLuaPath(inst), "string", nil, true)
    local okFull, fullName = pcall(function() return inst:GetFullName() end)
    addPropRow("FullName", okFull and fullName or "?", "string", nil, true)
    local okCh, chList = pcall(function() return #inst:GetChildren() end)
    addPropRow("Children Count", okCh and tostring(chList) or "0", "number", nil, true)

    for _, group in ipairs(PROPERTY_GROUPS) do
        local found = {}
        for _, pInfo in ipairs(group.props) do
            local pName, pType, isReadOnly = pInfo[1], pInfo[2], pInfo[3]
            local ok, val = pcall(function() return inst[pName] end)
            if ok and val ~= nil then
                table.insert(found, { pName, formatValue(val), pType, val, isReadOnly })
            end
        end
        if #found > 0 then
            addSectionHeader(group.name)
            for _, item in ipairs(found) do
                addPropRow(item[1], item[2], item[3], item[4], item[5])
            end
        end
    end

    if State.includeAttrs then
        local okAttr, attrs = pcall(function() return inst:GetAttributes() end)
        if okAttr and next(attrs) then
            addSectionHeader("Attributes")
            local keys = {}
            for k in pairs(attrs) do table.insert(keys, k) end
            table.sort(keys)
            for _, k in ipairs(keys) do
                addPropRow(k, formatValue(attrs[k]), "string", nil, true)
            end
        end
    end

    if State.includeTags then
        local okTags, tags = pcall(function() return inst:GetTags() end)
        if okTags and #tags > 0 then
            addSectionHeader("CollectionService Tags")
            addPropRow("Tags", table.concat(tags, ", "), "string", nil, true)
        end
    end
end

local function selectInstance(inst, openTab)
    State.selectedInst = inst
    renderInspector(inst)
    if openTab then
        selectTab("inspector")
    end
end

--// بناء وعرض الشجرة
local function rebuildFilteredList()
    local results = {}
    local isSearching = (State.searchQuery ~= "") or (State.classFilter ~= "All")

    if isSearching then
        -- وضع البحث: عرض مسطح لكل ما يطابق الفلتر
        for _, node in ipairs(State.allNodes) do
            if matchesClassFilter(node.inst) and matchesSearch(node.inst) then
                table.insert(results, { inst = node.inst, depth = 0, hasChildren = node.hasChildren, flat = true })
            end
        end
    else
        -- وضع الشجرة الهرمية: عرض العقد التي آباؤها مفتوحة فقط
        local roots = getRootInstances()
        local function walk(inst, depth)
            if State.maxDepth > 0 and depth > State.maxDepth then return end
            local okCh, children = pcall(function() return inst:GetChildren() end)
            children = okCh and children or {}
            local hasChildren = #children > 0
            table.insert(results, { inst = inst, depth = depth, hasChildren = hasChildren, flat = false })
            if hasChildren and State.expanded[inst] then
                table.sort(children, function(a, b)
                    local ok1, n1 = pcall(function() return a.Name:lower() end)
                    local ok2, n2 = pcall(function() return b.Name:lower() end)
                    return (ok1 and n1 or "") < (ok2 and n2 or "")
                end)
                for _, child in ipairs(children) do
                    walk(child, depth + 1)
                end
            end
        end
        for _, root in ipairs(roots) do
            walk(root, 0)
        end
    end

    State.filteredNodes = results
    local totalPages = math.max(1, math.ceil(#results / State.pageSize))
    State.currentPage = math.clamp(State.currentPage, 1, totalPages)
end

local function renderTreePage()
    clearContainer(TreeScroll)
    local list = State.filteredNodes
    local total = #list
    local totalPages = math.max(1, math.ceil(total / State.pageSize))
    State.currentPage = math.clamp(State.currentPage, 1, totalPages)

    local startIdx = (State.currentPage - 1) * State.pageSize + 1
    local endIdx = math.min(total, startIdx + State.pageSize - 1)

    for i = startIdx, endIdx do
        local entry = list[i]
        local inst = entry.inst
        local okName, name = pcall(function() return inst.Name end)
        local okClass, className = pcall(function() return inst.ClassName end)
        name = okName and name or "?"
        className = okClass and className or "?"

        local row = create("Frame", {
            Size = UDim2.new(1, -6, 0, 28),
            BackgroundColor3 = (State.selectedInst == inst) and THEME.accentDark or THEME.surfaceAlt,
            BorderSizePixel = 0,
            LayoutOrder = i,
        }, TreeScroll)
        addCorner(row, 6)

        local indent = entry.flat and 8 or (8 + math.min(entry.depth, 14) * 16)

        -- زر التوسيع/الطي
        if entry.hasChildren and not entry.flat then
            local isExp = State.expanded[inst] == true
            local expBtn = create("TextButton", {
                Size = UDim2.new(0, 22, 1, 0),
                Position = UDim2.new(0, indent, 0, 0),
                BackgroundTransparency = 1,
                Text = isExp and "▾" or "▸",
                TextColor3 = THEME.textMuted,
                Font = Enum.Font.GothamBold,
                TextSize = 13,
            }, row)
            expBtn.MouseButton1Click:Connect(function()
                State.expanded[inst] = not isExp
                rebuildFilteredList()
                renderTreePage()
            end)
        end

        local textX = indent + (entry.flat and 4 or 22)
        local labelColor = CLASS_COLORS[className] or THEME.text

        local itemBtn = create("TextButton", {
            Size = UDim2.new(1, -textX - 6, 1, 0),
            Position = UDim2.new(0, textX, 0, 0),
            BackgroundTransparency = 1,
            Text = string.format("%s  <%s>", name, className),
            TextColor3 = labelColor,
            Font = Enum.Font.Code,
            TextSize = 12,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd,
        }, row)

        itemBtn.MouseButton1Click:Connect(function()
            selectInstance(inst, false)
            renderTreePage()
        end)

        -- نقرة مزدوجة لفتح صفحة الخصائص مباشرة
        local lastClick = 0
        itemBtn.MouseButton1Click:Connect(function()
            local now = os.clock()
            if now - lastClick < 0.32 then
                selectInstance(inst, true)
            end
            lastClick = now
        end)
    end

    PageLabel.Text = string.format("صفحة %d / %d  (%d عنصر)", State.currentPage, totalPages, total)
end

local function scanRootAsync()
    if State.isScanning or State.destroyed then return end
    State.isScanning = true
    setFooter("جارٍ فحص " .. State.rootKey .. "...", THEME.warning)

    task.spawn(function()
        local collected = {}
        local roots = getRootInstances()
        local count = 0

        for _, root in ipairs(roots) do
            table.insert(collected, { inst = root, hasChildren = #root:GetChildren() > 0 })
            local okDesc, desc = pcall(function() return root:GetDescendants() end)
            if okDesc and desc then
                for _, inst in ipairs(desc) do
                    count += 1
                    local okCh, ch = pcall(function() return #inst:GetChildren() > 0 end)
                    table.insert(collected, { inst = inst, hasChildren = okCh and ch or false })
                    if count % 400 == 0 then
                        task.wait()
                        if State.destroyed then
                            State.isScanning = false
                            return
                        end
                    end
                end
            end
        end

        State.allNodes = collected
        rebuildFilteredList()
        renderTreePage()
        State.isScanning = false
        setFooter(string.format("اكتمل الفحص: %d عنصر في %s", #collected, State.rootKey), THEME.success)
    end)
end

--// =========================================================================
--// 11. أداة الالتقاط ثلاثية الأبعاد (3D World Picker)
--// =========================================================================
local function togglePicker(forceState)
    if forceState ~= nil then
        State.pickerActive = forceState
    else
        State.pickerActive = not State.pickerActive
    end
    PickerBtn.BackgroundColor3 = State.pickerActive and THEME.success or THEME.surfaceAlt
    PickerBtn.Text = State.pickerActive and "⌖ اضغط على أي مجسم..." or "⌖ تحديد من العالم"
    if State.pickerActive then
        notify("انقر بالماوس على أي جزء داخل اللعبة لتحديده", THEME.accent)
    end
end

PickerBtn.MouseButton1Click:Connect(function()
    togglePicker()
end)

AppMaid:connect(UserInputService.InputBegan, function(input, gameProcessed)
    if State.destroyed then return end
    if State.pickerActive and input.UserInputType == Enum.UserInputType.MouseButton1 and not gameProcessed then
        local cam = workspace.CurrentCamera
        if not cam then return end
        local mousePos = UserInputService:GetMouseLocation()
        local ray = cam:ViewportPointToRay(mousePos.X, mousePos.Y)
        local params = RaycastParams.new()
        params.FilterType = Enum.RaycastFilterType.Exclude
        local char = LocalPlayer and LocalPlayer.Character
        params.FilterDescendantsInstances = char and { char } or {}

        local result = workspace:Raycast(ray.Origin, ray.Direction * 2500, params)
        if result and result.Instance then
            local hit = result.Instance
            -- توسيع المسار في الشجرة تلقائيًا
            local curr = hit.Parent
            while curr and curr ~= game do
                State.expanded[curr] = true
                curr = curr.Parent
            end
            togglePicker(false)
            selectInstance(hit, true)
            rebuildFilteredList()
            renderTreePage()
            notify("تم التقاط: " .. hit.Name, THEME.success)
        else
            notify("لم يتم العثور على مجسم عند المؤشر", THEME.warning)
        end
    end
end)

--// =========================================================================
--// 12. الإجراءات السريعة والتصدير (Actions & Export)
--// =========================================================================
local function teleportToInstance(inst)
    if not inst then return notify("اختر عنصرًا أولاً", THEME.warning) end
    local char = LocalPlayer and LocalPlayer.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    if not hrp then return notify("تعذر العثور على الشخصية", THEME.danger) end

    local targetCF
    if inst:IsA("BasePart") then
        targetCF = inst.CFrame + Vector3.new(0, inst.Size.Y / 2 + 4, 0)
    elseif inst:IsA("Model") then
        local ok, cf = pcall(function() return inst:GetPivot() end)
        if ok and cf then targetCF = cf + Vector3.new(0, 5, 0) end
    end

    if targetCF then
        hrp.CFrame = targetCF
        notify("تم الانتقال إلى " .. inst.Name, THEME.success)
    else
        notify("العنصر المحدد لا يملك موقعًا ثلاثي الأبعاد", THEME.warning)
    end
end

QuickTP.MouseButton1Click:Connect(function() teleportToInstance(State.selectedInst) end)

QuickCopy.MouseButton1Click:Connect(function()
    if not State.selectedInst then return notify("اختر عنصرًا أولاً", THEME.warning) end
    local ok, msg = Env.copyToClipboard(getLuaPath(State.selectedInst))
    notify(msg, ok and THEME.success or THEME.warning)
end)

QuickSpectate.MouseButton1Click:Connect(function()
    local cam = workspace.CurrentCamera
    if not cam then return end
    if State.spectating then
        State.spectating = false
        if State.oldCamSubject then
            cam.CameraSubject = State.oldCamSubject
        elseif LocalPlayer.Character then
            cam.CameraSubject = LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
        end
        QuickSpectate.Text = "تركيز الكاميرا"
        QuickSpectate.BackgroundColor3 = THEME.surfaceAlt
        notify("تمت إعادة الكاميرا للشخصية", THEME.accent)
    else
        local inst = State.selectedInst
        if not inst or not (inst:IsA("BasePart") or inst:IsA("Model") or inst:IsA("Humanoid")) then
            return notify("اختر Part أو Model لتركيز الكاميرا", THEME.warning)
        end
        State.oldCamSubject = cam.CameraSubject
        cam.CameraSubject = inst
        State.spectating = true
        QuickSpectate.Text = "إلغاء التركيز"
        QuickSpectate.BackgroundColor3 = THEME.warning
        notify("الكاميرا تتابع: " .. inst.Name, THEME.success)
    end
end)

InspInteractBtn.MouseButton1Click:Connect(function()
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
            notify("تم إرسال TouchInterest", THEME.success)
        end
    else
        notify("لا يوجد تفاعل مدعوم أو الدالة غير متوفرة في الـ Executor", THEME.warning)
    end
end)

InspDecompileBtn.MouseButton1Click:Connect(function()
    local inst = State.selectedInst
    if not inst or not inst:IsA("LuaSourceContainer") then
        return notify("اختر LocalScript أو ModuleScript أولاً", THEME.warning)
    end
    if not Env.decompile then
        return notify("البيئة الحالية لا تدعم دالة decompile", THEME.danger)
    end
    notify("جارٍ فك السكربت...", THEME.accent)
    task.spawn(function()
        local ok, src = pcall(Env.decompile, inst)
        if ok and src then
            lastFullReport = tostring(src)
            ExportBox.Text = lastFullReport:sub(1, 120000)
            selectTab("export")
            notify("تم فك السكربت بنجاح", THEME.success)
        else
            notify("فشل فك السكربت", THEME.danger)
        end
    end)
end)

InspCloneBtn.MouseButton1Click:Connect(function()
    local inst = State.selectedInst
    if not inst or not inst.Parent then return end
    local ok, clone = pcall(function()
        local c = inst:Clone()
        c.Parent = inst.Parent
        return c
    end)
    if ok and clone then
        notify("تم نسخ العنصر محليًا: " .. clone.Name, THEME.success)
        scanRootAsync()
    else
        notify("تعذر نسخ هذا العنصر (قد يكون Archivable = false)", THEME.warning)
    end
end)

InspDelBtn.MouseButton1Click:Connect(function()
    local inst = State.selectedInst
    if not inst or inst == workspace or inst == game then return end
    local name = inst.Name
    local ok = pcall(function() inst:Destroy() end)
    if ok then
        State.selectedInst = nil
        renderInspector(nil)
        scanRootAsync()
        notify("تم حذف " .. name .. " محليًا", THEME.danger)
    else
        notify("تعذر حذف العنصر", THEME.warning)
    end
end)

--// توليد التقارير
local function buildTextReport(rootOnlyInst)
    local lines = {
        "=== WORKSPACE INSPECTOR PRO v2 REPORT ===",
        "Date: " .. os.date("%Y-%m-%d %H:%M:%S"),
        "Root: " .. (rootOnlyInst and rootOnlyInst:GetFullName() or State.rootKey),
        string.rep("=", 60),
        "",
    }

    local function dumpInst(inst, depth)
        if State.maxDepth > 0 and depth > State.maxDepth then return end
        local indent = string.rep("  ", depth)
        table.insert(lines, string.format("%s[%s] %s", indent, inst.ClassName, inst.Name))
        table.insert(lines, string.format("%s  Path: %s", indent, getLuaPath(inst)))
        if State.includeProps then
            for _, group in ipairs(PROPERTY_GROUPS) do
                for _, pInfo in ipairs(group.props) do
                    local pName = pInfo[1]
                    if pName ~= "Name" and pName ~= "ClassName" then
                        local ok, val = pcall(function() return inst[pName] end)
                        if ok and val ~= nil then
                            table.insert(lines, string.format("%s  %s = %s", indent, pName, formatValue(val)))
                        end
                    end
                end
            end
        end
        if State.includeAttrs then
            local ok, attrs = pcall(function() return inst:GetAttributes() end)
            if ok and next(attrs) then
                for k, v in pairs(attrs) do
                    table.insert(lines, string.format("%s  @Attr.%s = %s", indent, k, formatValue(v)))
                end
            end
        end
        for _, child in ipairs(inst:GetChildren()) do
            dumpInst(child, depth + 1)
        end
    end

    if rootOnlyInst then
        dumpInst(rootOnlyInst, 0)
    else
        for i = 1, math.min(#State.filteredNodes, 800) do
            local entry = State.filteredNodes[i]
            table.insert(lines, string.format("%s[%s] %s -> %s", string.rep("  ", entry.depth), entry.inst.ClassName, entry.inst.Name, getLuaPath(entry.inst)))
        end
    end
    return table.concat(lines, "\n")
end

local function buildJsonReport()
    local data = {}
    local limit = math.min(#State.filteredNodes, 1000)
    for i = 1, limit do
        local inst = State.filteredNodes[i].inst
        table.insert(data, {
            Name = inst.Name,
            ClassName = inst.ClassName,
            Path = getLuaPath(inst),
            Attributes = State.includeAttrs and (pcall(function() return inst:GetAttributes() end) and inst:GetAttributes() or {}) or nil,
        })
    end
    local ok, json = pcall(function() return HttpService:JSONEncode(data) end)
    return ok and json or "[]"
end

local function buildLuaPathsReport()
    local lines = {}
    for i = 1, math.min(#State.filteredNodes, 2000) do
        table.insert(lines, getLuaPath(State.filteredNodes[i].inst))
    end
    return table.concat(lines, "\n")
end

local function showExport(text)
    lastFullReport = text
    if #text > 120000 then
        ExportBox.Text = text:sub(1, 120000) .. "\n\n... [تم عرض أول 120,000 حرف فقط؛ النسخ للحافظة ينسخ التقرير كاملاً]"
    else
        ExportBox.Text = text
    end
end

GenTextBtn.MouseButton1Click:Connect(function() showExport(buildTextReport(nil)) notify("تم إنشاء التقرير النصي", THEME.accent) end)
GenJsonBtn.MouseButton1Click:Connect(function() showExport(buildJsonReport()) notify("تم إنشاء تقرير JSON", THEME.accent) end)
GenPathsBtn.MouseButton1Click:Connect(function() showExport(buildLuaPathsReport()) notify("تم استخراج مسارات Lua", THEME.accent) end)
GenSubtreeBtn.MouseButton1Click:Connect(function()
    if not State.selectedInst then return notify("اختر عنصرًا من الشجرة أولاً", THEME.warning) end
    showExport(buildTextReport(State.selectedInst))
    notify("تم تصدير فرع: " .. State.selectedInst.Name, THEME.purple)
end)
CopyExportBtn.MouseButton1Click:Connect(function()
    local content = (lastFullReport ~= "") and lastFullReport or ExportBox.Text
    local ok, msg = Env.copyToClipboard(content)
    notify(msg, ok and THEME.success or THEME.warning)
end)

--// =========================================================================
--// 13. ربط الأحداث، السحب، والاختصارات (Events, Drag & Lifecycle)
--// =========================================================================
for id, btn in pairs(Tabs) do
    btn.MouseButton1Click:Connect(function()
        selectTab(id)
    end)
end

for id, btn in pairs(filterBtns) do
    btn.MouseButton1Click:Connect(function()
        State.classFilter = id
        State.currentPage = 1
        for k, b in pairs(filterBtns) do
            tween(b, { BackgroundColor3 = (k == id) and THEME.accent or THEME.surfaceAlt }, 0.12)
        end
        rebuildFilteredList()
        renderTreePage()
    end)
end

local rootOrder = { "Workspace", "Players", "ReplicatedStorage", "Lighting", "StarterGui", "Nil" }
RootBtn.MouseButton1Click:Connect(function()
    local idx = table.find(rootOrder, State.rootKey) or 1
    State.rootKey = rootOrder[(idx % #rootOrder) + 1]
    RootBtn.Text = "الجذر: " .. State.rootKey
    State.currentPage = 1
    scanRootAsync()
end)

SearchBox:GetPropertyChangedSignal("Text"):Connect(function()
    State.searchQuery = SearchBox.Text
    State.currentPage = 1
    rebuildFilteredList()
    renderTreePage()
end)

RefreshBtn.MouseButton1Click:Connect(scanRootAsync)
PrevPageBtn.MouseButton1Click:Connect(function()
    if State.currentPage > 1 then
        State.currentPage -= 1
        renderTreePage()
    end
end)
NextPageBtn.MouseButton1Click:Connect(function()
    local totalPages = math.max(1, math.ceil(#State.filteredNodes / State.pageSize))
    if State.currentPage < totalPages then
        State.currentPage += 1
        renderTreePage()
    end
end)

--// إخفاء وإظهار (تم إصلاح مشكلة الزر العائم)
local function setWindowHidden(hide)
    State.hidden = hide
    Main.Visible = not hide
    ReopenBtn.Visible = hide
end

HideBtn.MouseButton1Click:Connect(function()
    setWindowHidden(true)
end)

ReopenBtn.MouseButton1Click:Connect(function()
    setWindowHidden(false)
end)

CloseBtn.MouseButton1Click:Connect(function()
    State.destroyed = true
    if State.spectating and workspace.CurrentCamera and LocalPlayer.Character then
        workspace.CurrentCamera.CameraSubject = LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
    end
    AppMaid:clean()
end)

--// سحب النافذة بسلاسة
local dragging = false
local dragStart, startPos

Header.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        dragging = true
        dragStart = input.Position
        startPos = Main.Position
    end
end)

AppMaid:connect(UserInputService.InputChanged, function(input)
    if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
        local delta = input.Position - dragStart
        Main.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
    end
end)

AppMaid:connect(UserInputService.InputEnded, function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        dragging = false
    end
end)

--// اختصارات لوحة المفاتيح
AppMaid:connect(UserInputService.InputBegan, function(input, processed)
    if processed or State.destroyed then return end
    if input.KeyCode == Enum.KeyCode.RightShift then
        setWindowHidden(not State.hidden)
    elseif input.KeyCode == Enum.KeyCode.F5 then
        scanRootAsync()
    end
end)

--// حلقة التحديث التلقائي
local elapsed = 0
AppMaid:connect(RunService.Heartbeat, function(dt)
    if State.destroyed or not State.autoRefresh then return end
    elapsed += dt
    if elapsed >= State.autoInterval then
        elapsed = 0
        scanRootAsync()
    end
end)

--// تنظيف عند خروج اللاعب
AppMaid:connect(Players.PlayerRemoving, function(player)
    if player == LocalPlayer then
        State.destroyed = true
        AppMaid:clean()
    end
end)

--// التشغيل الأولي
selectTab("explorer")
scanRootAsync()
