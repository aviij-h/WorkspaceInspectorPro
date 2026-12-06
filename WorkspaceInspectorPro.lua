--[=[
    ============================================================================
      Workspace Inspector Pro v4.0 — Studio-Grade Mobile & Desktop Suite
    ============================================================================
      تحديث ضخم شامل للواجهة والمزايا:
        1. واجهة Glassmorphic احترافية مع شارات ملونة للأنواع (Class Badges)،
           مؤشر تبويب متحرك، وضع ملء الشاشة (⛶) للجوال، ومقاس UI قابل للتعديل.
        2. 4 ثيمات ألوان فورية (Cyber Cyan, Emerald Matrix, Crimson, Royal Gold).
        3. محلل سكربتات متقدم (Multi-Method Decompiler + getsenv + Bytecode Info)
           يعمل حتى لو كان الـ Executor لا يدعم decompile بشكل كامل.
        4. تبويب الريموتات والمراقبة (Remote Spy + Live Workspace Watcher).
        5. مفضلة (★ Bookmarks) + ESP ثلاثي الأبعاد بالمسافة (BillboardGui).
        6. تعديل مباشر للخصائص (Boolean, Number, String, Vector3, Color3).
        7. مولّد أكواد Teleport جاهزة + تصدير Text / JSON / Lua Paths.
    ============================================================================
]=]

--// =========================================================================
--// 1. طبقة التوافق والأمان (Environment & Executor Capabilities)
--// =========================================================================
local Env = {}

Env.cloneref = (typeof(cloneref) == "function" and cloneref) or function(o) return o end
Env.gethui = (typeof(gethui) == "function" and gethui)
    or (typeof(get_hidden_gui) == "function" and get_hidden_gui)
    or nil

Env.getnilinstances = (typeof(getnilinstances) == "function" and getnilinstances) or nil
Env.decompile = (typeof(decompile) == "function" and decompile)
    or (typeof(decompile_script) == "function" and decompile_script)
    or (syn and typeof(syn.decompile) == "function" and syn.decompile)
    or nil
Env.getscriptbytecode = (typeof(getscriptbytecode) == "function" and getscriptbytecode)
    or (typeof(dumpstring) == "function" and dumpstring)
    or nil
Env.getscripthash = (typeof(getscripthash) == "function" and getscripthash) or nil
Env.getsenv = (typeof(getsenv) == "function" and getsenv) or nil
Env.hookmetamethod = (typeof(hookmetamethod) == "function" and hookmetamethod) or nil
Env.getnamecallmethod = (typeof(getnamecallmethod) == "function" and getnamecallmethod) or nil
Env.checkcaller = (typeof(checkcaller) == "function" and checkcaller) or nil
Env.fireclickdetector = (typeof(fireclickdetector) == "function" and fireclickdetector) or nil
Env.fireproximityprompt = (typeof(fireproximityprompt) == "function" and fireproximityprompt) or nil
Env.firetouchinterest = (typeof(firetouchinterest) == "function" and firetouchinterest) or nil

function Env.getService(name)
    return Env.cloneref(game:GetService(name))
end

function Env.safeStr(v)
    local ok, s = pcall(tostring, v)
    return ok and s or "<unreadable>"
end

function Env.copyToClipboard(text)
    local str = tostring(text or "")
    local methods = {
        function() if typeof(setclipboard) == "function" then setclipboard(str) return true end end,
        function() if typeof(toclipboard) == "function" then toclipboard(str) return true end end,
        function() if syn and typeof(syn.write_clipboard) == "function" then syn.write_clipboard(str) return true end end,
        function() if Clipboard and typeof(Clipboard.set) == "function" then Clipboard.set(str) return true end end,
    }
    for _, fn in ipairs(methods) do
        local ok, res = pcall(fn)
        if ok and res then return true, "تم النسخ إلى الحافظة بنجاح" end
    end
    return false, "البيئة لا تدعم النسخ التلقائي للحافظة"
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
local APP_NAME = "WorkspaceInspectorProV4"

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
    local old = GuiParent:FindFirstChild(APP_NAME)
    if old then old:Destroy() end
end)

--// =========================================================================
--// 2. مدير التنظيف (Maid)
--// =========================================================================
local Maid = {}
Maid.__index = Maid
function Maid.new() return setmetatable({ _tasks = {} }, Maid) end
function Maid:add(item) table.insert(self._tasks, item) return item end
function Maid:connect(sig, fn) local c = sig:Connect(fn) table.insert(self._tasks, c) return c end
function Maid:clean()
    for i = #self._tasks, 1, -1 do
        local item = self._tasks[i]
        self._tasks[i] = nil
        local t = typeof(item)
        if t == "RBXScriptConnection" then pcall(function() item:Disconnect() end)
        elseif t == "Instance" then pcall(function() item:Destroy() end)
        elseif t == "function" then pcall(item) end
    end
end

local AppMaid = Maid.new()

--// =========================================================================
--// 3. الثيمات والحالة العامة (Themes & State)
--// =========================================================================
local THEMES = {
    ["Cyber Cyan"] = {
        primary = Color3.fromRGB(56, 189, 248),
        secondary = Color3.fromRGB(139, 92, 246),
    },
    ["Emerald Matrix"] = {
        primary = Color3.fromRGB(34, 211, 153),
        secondary = Color3.fromRGB(16, 185, 129),
    },
    ["Crimson Sunset"] = {
        primary = Color3.fromRGB(251, 113, 133),
        secondary = Color3.fromRGB(249, 115, 22),
    },
    ["Royal Gold"] = {
        primary = Color3.fromRGB(250, 204, 21),
        secondary = Color3.fromRGB(245, 158, 11),
    },
}

local PALETTE = {
    bg      = Color3.fromRGB(11, 13, 20),
    glass   = Color3.fromRGB(18, 22, 33),
    card    = Color3.fromRGB(25, 30, 44),
    cardAlt = Color3.fromRGB(32, 38, 56),
    input   = Color3.fromRGB(8, 10, 16),
    border  = Color3.fromRGB(58, 68, 96),
    primary = THEMES["Cyber Cyan"].primary,
    secondary = THEMES["Cyber Cyan"].secondary,
    success = Color3.fromRGB(34, 211, 153),
    warning = Color3.fromRGB(251, 191, 36),
    danger  = Color3.fromRGB(244, 63, 94),
    text    = Color3.fromRGB(244, 247, 255),
    muted   = Color3.fromRGB(148, 163, 184),
}

local CLASS_BADGES = {
    Workspace         = { tag = "WSP", color = Color3.fromRGB(56, 189, 248) },
    Folder            = { tag = "FLD", color = Color3.fromRGB(251, 191, 36) },
    Model             = { tag = "MDL", color = Color3.fromRGB(103, 232, 249) },
    Part              = { tag = "PRT", color = Color3.fromRGB(203, 213, 225) },
    MeshPart          = { tag = "MSH", color = Color3.fromRGB(52, 211, 153) },
    UnionOperation    = { tag = "UNI", color = Color3.fromRGB(52, 211, 153) },
    LocalScript       = { tag = "LOC", color = Color3.fromRGB(167, 139, 250) },
    ModuleScript      = { tag = "MOD", color = Color3.fromRGB(196, 181, 253) },
    Script            = { tag = "SRV", color = Color3.fromRGB(244, 63, 94) },
    RemoteEvent       = { tag = "REM", color = Color3.fromRGB(251, 146, 60) },
    RemoteFunction    = { tag = "RFN", color = Color3.fromRGB(251, 146, 60) },
    BindableEvent     = { tag = "BND", color = Color3.fromRGB(250, 204, 21) },
    ClickDetector     = { tag = "CLK", color = Color3.fromRGB(34, 211, 153) },
    ProximityPrompt   = { tag = "PRM", color = Color3.fromRGB(34, 211, 153) },
    Sound             = { tag = "SND", color = Color3.fromRGB(244, 114, 182) },
    ScreenGui         = { tag = "GUI", color = Color3.fromRGB(96, 165, 250) },
    Frame             = { tag = "FRM", color = Color3.fromRGB(96, 165, 250) },
    TextButton        = { tag = "BTN", color = Color3.fromRGB(96, 165, 250) },
    Humanoid          = { tag = "HUM", color = Color3.fromRGB(248, 113, 113) },
}

local function getBadge(className)
    if CLASS_BADGES[className] then return CLASS_BADGES[className] end
    local short = className:sub(1, 3):upper()
    return { tag = short, color = PALETTE.muted }
end

local State = {
    destroyed       = false,
    hidden          = false,
    fullscreen      = false,
    isScanning      = false,
    pickerActive    = false,
    autoRefresh     = false,
    autoInterval    = 15,
    showHighlight   = true,
    highlightOnTop  = true,
    showEsp         = false,
    remoteSpyOn     = false,
    watcherOn       = false,
    includeProps    = true,
    includeAttrs    = true,
    includeTags     = true,
    usePattern      = false,
    maxDepth        = 0,
    pageSize        = 200,
    currentPage     = 1,
    uiScale         = 1,
    themeName       = "Cyber Cyan",
    rootKey         = "Workspace",
    classFilter     = "All",
    searchQuery     = "",
    activeTab       = "explorer",
    selectedInst    = nil,
    expanded        = { [workspace] = true },
    bookmarks       = {}, -- [Instance] = true
    allNodes        = {},
    filteredNodes   = {},
    remoteLogs      = {},
    watcherLogs     = {},
    spectating      = false,
    oldCamSubject   = nil,
}

--// =========================================================================
--// 4. أدوات UI والأنيميشن (UI Helpers)
--// =========================================================================
local activeTweens = {}
local function playTween(obj, props, dur, style)
    if activeTweens[obj] then pcall(function() activeTweens[obj]:Cancel() end) end
    local ok, tw = pcall(function()
        return TweenService:Create(obj, TweenInfo.new(dur or 0.18, style or Enum.EasingStyle.Quint, Enum.EasingDirection.Out), props)
    end)
    if ok and tw then activeTweens[obj] = tw; tw:Play() end
end

local function create(cls, props, parent)
    local inst = Instance.new(cls)
    for k, v in pairs(props or {}) do pcall(function() inst[k] = v end) end
    if parent then inst.Parent = parent end
    return inst
end

local function corner(p, r) return create("UICorner", { CornerRadius = UDim.new(0, r or 10) }, p) end
local function stroke(p, c, t, tr)
    return create("UIStroke", {
        Color = c or PALETTE.border,
        Thickness = t or 1,
        Transparency = tr or 0.3,
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
    }, p)
end
local function gradient(p, c1, c2, rot)
    return create("UIGradient", { Color = ColorSequence.new(c1, c2), Rotation = rot or 45 }, p)
end
local function pad(p, t, r, b, l)
    return create("UIPadding", {
        PaddingTop = UDim.new(0, t or 0),
        PaddingRight = UDim.new(0, r or 0),
        PaddingBottom = UDim.new(0, b or 0),
        PaddingLeft = UDim.new(0, l or 0),
    }, p)
end

--// =========================================================================
--// 5. محرك القراءة والتحليل (Engine)
--// =========================================================================
local PROPERTY_GROUPS = {
    { name = "Identity", props = { { "Name", "string" }, { "ClassName", "string", true }, { "Archivable", "boolean" } } },
    { name = "Transform", props = { { "Position", "Vector3" }, { "Orientation", "Vector3" }, { "Size", "Vector3" }, { "CFrame", "CFrame" } } },
    { name = "Appearance & Physics", props = { { "Color", "Color3" }, { "Material", "EnumItem" }, { "Transparency", "number" }, { "CastShadow", "boolean" }, { "Anchored", "boolean" }, { "CanCollide", "boolean" }, { "CanTouch", "boolean" }, { "Massless", "boolean" } } },
    { name = "UI & Display", props = { { "Visible", "boolean" }, { "Enabled", "boolean" }, { "Text", "string" }, { "TextSize", "number" }, { "BackgroundTransparency", "number" }, { "Image", "string" } } },
    { name = "Interaction & Audio", props = { { "Value", "any" }, { "MaxActivationDistance", "number" }, { "HoldDuration", "number" }, { "ActionText", "string" }, { "ObjectText", "string" }, { "SoundId", "string" }, { "Volume", "number" }, { "Playing", "boolean" } } },
}

local function formatValue(val)
    local t = typeof(val)
    if t == "Instance" then
        local ok, full = pcall(function() return val:GetFullName() end)
        return ok and full or Env.safeStr(val)
    elseif t == "Vector3" then return string.format("%.2f, %.2f, %.2f", val.X, val.Y, val.Z)
    elseif t == "Color3" then return string.format("%d, %d, %d", math.round(val.R * 255), math.round(val.G * 255), math.round(val.B * 255))
    elseif t == "CFrame" then local p = val.Position return string.format("Pos(%.1f, %.1f, %.1f)", p.X, p.Y, p.Z)
    elseif t == "EnumItem" then return tostring(val)
    end
    return Env.safeStr(val)
end

local function formatLuaArg(v)
    local t = typeof(v)
    if t == "string" then return string.format("%q", v)
    elseif t == "Instance" then return getLuaPath and getLuaPath(v) or Env.safeStr(v)
    elseif t == "Vector3" then return string.format("Vector3.new(%.2f, %.2f, %.2f)", v.X, v.Y, v.Z)
    elseif t == "CFrame" then return string.format("CFrame.new(%.2f, %.2f, %.2f)", v.Position.X, v.Position.Y, v.Position.Z)
    elseif t == "Color3" then return string.format("Color3.fromRGB(%d, %d, %d)", math.round(v.R * 255), math.round(v.G * 255), math.round(v.B * 255))
    elseif t == "table" then return "{...}"
    end
    return Env.safeStr(v)
end

function getLuaPath(inst)
    if not inst then return "nil" end
    if inst == game then return "game" end
    if inst == workspace then return "workspace" end
    local parts, curr, guard = {}, inst, 0
    while curr and curr ~= game and guard < 64 do
        guard += 1
        local parent = curr.Parent
        if parent == game then
            local ok, cn = pcall(function() return curr.ClassName end)
            table.insert(parts, 1, (ok and cn == "Workspace") and "workspace" or string.format('game:GetService("%s")', curr.Name))
            break
        elseif not parent then
            table.insert(parts, 1, string.format("--[[nil]] %q", curr.Name))
            break
        else
            local n = curr.Name
            table.insert(parts, 1, n:match("^[%a_][%w_]*$") and ("." .. n) or string.format("[%q]", n))
        end
        curr = parent
    end
    return (table.concat(parts, ""):gsub("^%.", ""))
end

local function matchesFilter(inst)
    local f = State.classFilter
    if f == "Bookmarks" then
        if not State.bookmarks[inst] then return false end
    elseif f ~= "All" then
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
        return n:lower():find(lq, 1, true) ~= nil or c:lower():find(lq, 1, true) ~= nil or p:lower():find(lq, 1, true) ~= nil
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
--// 6. الواجهة الرئيسية (ScreenGui + Glassmorphic Shell)
--// =========================================================================
local ScreenGui = AppMaid:add(create("ScreenGui", {
    Name = APP_NAME,
    ResetOnSpawn = false,
    ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
    IgnoreGuiInset = true,
}, GuiParent))

local WorldHighlight = AppMaid:add(create("Highlight", {
    FillColor = PALETTE.primary,
    OutlineColor = Color3.fromRGB(255, 255, 255),
    FillTransparency = 0.6,
    OutlineTransparency = 0,
    DepthMode = Enum.HighlightDepthMode.AlwaysOnTop,
    Enabled = false,
}, ScreenGui))

local WorldBox = AppMaid:add(create("SelectionBox", {
    Color3 = PALETTE.primary,
    LineThickness = 0.04,
    SurfaceTransparency = 1,
    Visible = false,
}, ScreenGui))

local EspGui = AppMaid:add(create("BillboardGui", {
    Name = "WIP_ESP",
    Size = UDim2.new(0, 180, 0, 44),
    StudsOffset = Vector3.new(0, 3, 0),
    AlwaysOnTop = true,
    Enabled = false,
}, ScreenGui))

local EspLabel = create("TextLabel", {
    Size = UDim2.fromScale(1, 1),
    BackgroundColor3 = PALETTE.bg,
    BackgroundTransparency = 0.25,
    Text = "",
    TextColor3 = PALETTE.text,
    Font = Enum.Font.GothamBold,
    TextSize = 12,
}, EspGui)
corner(EspLabel, 8)
local EspStroke = stroke(EspLabel, PALETTE.primary, 1.5, 0.1)

--// النافذة الرئيسية
local Main = create("Frame", {
    Name = "MainWindow",
    AnchorPoint = Vector2.new(0.5, 0.5),
    Size = UDim2.fromScale(0.92, 0.84),
    Position = UDim2.fromScale(0.5, 0.5),
    BackgroundColor3 = PALETTE.bg,
    BackgroundTransparency = 0.05,
    BorderSizePixel = 0,
    Active = true,
    ClipsDescendants = true,
}, ScreenGui)
corner(Main, 18)
local MainStroke = stroke(Main, PALETTE.primary, 1.6, 0.25)
local MainStrokeGrad = gradient(MainStroke, PALETTE.primary, PALETTE.secondary, 35)
local MainSizeConstraint = create("UISizeConstraint", {
    MinSize = Vector2.new(310, 420),
    MaxSize = Vector2.new(980, 700),
}, Main)
local MainScale = create("UIScale", { Scale = 1 }, Main)

local BgAmbient = create("Frame", {
    Size = UDim2.fromScale(1, 1),
    BackgroundColor3 = Color3.fromRGB(255, 255, 255),
    BackgroundTransparency = 0.96,
    BorderSizePixel = 0,
    ZIndex = 0,
}, Main)
local BgAmbientGrad = gradient(BgAmbient, PALETTE.primary, PALETTE.secondary, 130)

--// الهيدر
local Header = create("Frame", {
    Size = UDim2.new(1, 0, 0, 54),
    BackgroundColor3 = PALETTE.glass,
    BackgroundTransparency = 0.12,
    BorderSizePixel = 0,
    ZIndex = 3,
}, Main)
create("Frame", {
    Size = UDim2.new(1, 0, 0, 1),
    Position = UDim2.new(0, 0, 1, -1),
    BackgroundColor3 = PALETTE.border,
    BackgroundTransparency = 0.45,
    BorderSizePixel = 0,
}, Header)

local BrandBadge = create("Frame", {
    Size = UDim2.new(0, 32, 0, 32),
    Position = UDim2.new(0, 12, 0.5, -16),
    BackgroundColor3 = PALETTE.primary,
    BorderSizePixel = 0,
}, Header)
corner(BrandBadge, 9)
local BrandGrad = gradient(BrandBadge, PALETTE.primary, PALETTE.secondary, 45)
create("TextLabel", {
    Size = UDim2.fromScale(1, 1),
    BackgroundTransparency = 1,
    Text = "◈",
    TextColor3 = PALETTE.bg,
    Font = Enum.Font.GothamBold,
    TextSize = 18,
}, BrandBadge)

create("TextLabel", {
    Size = UDim2.new(1, -260, 0, 20),
    Position = UDim2.new(0, 52, 0, 8),
    BackgroundTransparency = 1,
    Text = "INSPECTOR PRO v4",
    TextColor3 = PALETTE.text,
    Font = Enum.Font.GothamBold,
    TextSize = 14,
    TextXAlignment = Enum.TextXAlignment.Left,
    TextTruncate = Enum.TextTruncate.AtEnd,
}, Header)

local SubLbl = create("TextLabel", {
    Size = UDim2.new(1, -260, 0, 15),
    Position = UDim2.new(0, 52, 0, 29),
    BackgroundTransparency = 1,
    Text = "جاهز للفحص",
    TextColor3 = PALETTE.muted,
    Font = Enum.Font.Gotham,
    TextSize = 11,
    TextXAlignment = Enum.TextXAlignment.Left,
    TextTruncate = Enum.TextTruncate.AtEnd,
}, Header)

local function makeHeaderBtn(text, bg, rightOffset, w)
    local b = create("TextButton", {
        Size = UDim2.new(0, w, 0, 36),
        Position = UDim2.new(1, rightOffset, 0.5, -18),
        BackgroundColor3 = bg,
        Text = text,
        TextColor3 = PALETTE.text,
        Font = Enum.Font.GothamBold,
        TextSize = 13,
        AutoButtonColor = false,
    }, Header)
    corner(b, 9)
    return b
end

local CloseBtn   = makeHeaderBtn("✕", PALETTE.danger, -44, 34)
local HideBtn    = makeHeaderBtn("—", PALETTE.card, -82, 34)
local ExpandBtn  = makeHeaderBtn("⛶", PALETTE.card, -120, 34)
local PickerBtn  = makeHeaderBtn("⌖ التقاط", PALETTE.secondary, -214, 88)

--// الزر العائم (Floating Pill)
local ReopenBtn = create("TextButton", {
    Size = UDim2.new(0, 156, 0, 44),
    Position = UDim2.new(0.5, -78, 0, 54),
    BackgroundColor3 = PALETTE.glass,
    Text = "◈ Inspector v4",
    TextColor3 = PALETTE.text,
    Font = Enum.Font.GothamBold,
    TextSize = 13,
    Visible = false,
    ZIndex = 50,
    AutoButtonColor = false,
}, ScreenGui)
corner(ReopenBtn, 22)
local ReopenStroke = stroke(ReopenBtn, PALETTE.primary, 1.8, 0.1)
local ReopenGrad = gradient(ReopenStroke, PALETTE.primary, PALETTE.secondary, 45)

--// شريط التنقل السفلي (5 تبويبات + مؤشر نشط متحرك)
local BottomNav = create("Frame", {
    Size = UDim2.new(1, -16, 0, 58),
    Position = UDim2.new(0, 8, 1, -66),
    BackgroundColor3 = PALETTE.glass,
    BackgroundTransparency = 0.08,
    BorderSizePixel = 0,
    ZIndex = 4,
}, Main)
corner(BottomNav, 14)
stroke(BottomNav, PALETTE.border, 1, 0.35)
pad(BottomNav, 4, 6, 4, 6)

create("UIListLayout", {
    FillDirection = Enum.FillDirection.Horizontal,
    HorizontalAlignment = Enum.HorizontalAlignment.Center,
    VerticalAlignment = Enum.VerticalAlignment.Center,
    Padding = UDim.new(0, 4),
}, BottomNav)

local Content = create("Frame", {
    Size = UDim2.new(1, -16, 1, -132),
    Position = UDim2.new(0, 8, 0, 60),
    BackgroundTransparency = 1,
    ZIndex = 2,
}, Main)

--// Toast
local Toast = create("TextLabel", {
    AnchorPoint = Vector2.new(0.5, 0),
    Size = UDim2.new(0.86, 0, 0, 38),
    Position = UDim2.new(0.5, 0, 0, 60),
    BackgroundColor3 = PALETTE.card,
    Text = "",
    TextColor3 = PALETTE.text,
    Font = Enum.Font.GothamBold,
    TextSize = 12,
    Visible = false,
    ZIndex = 30,
}, Main)
create("UISizeConstraint", { MaxSize = Vector2.new(360, 42) }, Toast)
corner(Toast, 10)
local ToastStroke = stroke(Toast, PALETTE.primary, 1.5, 0.1)

local toastSeq = 0
local function notify(msg, color)
    toastSeq += 1
    local id = toastSeq
    Toast.Text = msg
    Toast.TextColor3 = color or PALETTE.text
    ToastStroke.Color = color or PALETTE.primary
    Toast.Visible = true
    task.delay(2.4, function()
        if id == toastSeq and not State.destroyed then Toast.Visible = false end
    end)
end

--// التبويبات
local Tabs, Pages = {}, {}
local navDefs = {
    { id = "explorer",  icon = "▦", label = "الشجرة" },
    { id = "inspector", icon = "◈", label = "الخصائص" },
    { id = "network",   icon = "⚡", label = "المراقب" },
    { id = "export",    icon = "▤", label = "التقرير" },
    { id = "settings",  icon = "⚙", label = "الضبط" },
}

for _, def in ipairs(navDefs) do
    local btn = create("TextButton", {
        Size = UDim2.new(0.195, -2, 1, 0),
        BackgroundColor3 = PALETTE.card,
        BackgroundTransparency = 0.5,
        Text = def.icon .. "\n" .. def.label,
        TextColor3 = PALETTE.muted,
        Font = Enum.Font.GothamBold,
        TextSize = 10,
        AutoButtonColor = false,
    }, BottomNav)
    corner(btn, 10)

    local indicator = create("Frame", {
        Size = UDim2.new(0.55, 0, 0, 3),
        Position = UDim2.new(0.225, 0, 0, 2),
        BackgroundColor3 = PALETTE.primary,
        BorderSizePixel = 0,
        Visible = false,
        Name = "Indicator",
    }, btn)
    corner(indicator, 99)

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
    for k, page in pairs(Pages) do page.Visible = (k == id) end
    for k, btn in pairs(Tabs) do
        local active = (k == id)
        local ind = btn:FindFirstChild("Indicator")
        if ind then ind.Visible = active end
        playTween(btn, {
            BackgroundColor3 = active and PALETTE.cardAlt or PALETTE.card,
            BackgroundTransparency = active and 0.05 or 0.55,
            TextColor3 = active and PALETTE.primary or PALETTE.muted,
        }, 0.16)
    end
end

--// =========================================================================
--// 7. صفحة الشجرة (Explorer)
--// =========================================================================
local ExplorerPage = Pages.explorer

local SearchRow = create("Frame", { Size = UDim2.new(1, 0, 0, 44), BackgroundTransparency = 1 }, ExplorerPage)

local SearchBox = create("TextBox", {
    Size = UDim2.new(1, -104, 1, 0),
    BackgroundColor3 = PALETTE.input,
    PlaceholderText = "ابحث بالاسم أو النوع أو المسار...",
    PlaceholderColor3 = PALETTE.muted,
    Text = "",
    TextColor3 = PALETTE.text,
    Font = Enum.Font.Gotham,
    TextSize = 14,
    ClearTextOnFocus = false,
    TextXAlignment = Enum.TextXAlignment.Left,
}, SearchRow)
corner(SearchBox, 10)
stroke(SearchBox, PALETTE.border, 1, 0.3)
pad(SearchBox, 0, 12, 0, 12)

local RefreshBtn = create("TextButton", {
    Size = UDim2.new(0, 96, 1, 0),
    Position = UDim2.new(1, -96, 0, 0),
    BackgroundColor3 = PALETTE.primary,
    Text = "⟳ تحديث",
    TextColor3 = PALETTE.bg,
    Font = Enum.Font.GothamBold,
    TextSize = 13,
    AutoButtonColor = false,
}, SearchRow)
corner(RefreshBtn, 10)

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
    BackgroundColor3 = PALETTE.secondary,
    Text = "الجذر: Workspace",
    TextColor3 = PALETTE.text,
    Font = Enum.Font.GothamBold,
    TextSize = 12,
    AutoButtonColor = false,
    LayoutOrder = 0,
}, FilterStrip)
corner(RootBtn, 17)

local filterDefs = {
    { id = "All", label = "الكل" },
    { id = "Bookmarks", label = "★ المفضلة" },
    { id = "Models", label = "Models" },
    { id = "Parts", label = "Parts" },
    { id = "Scripts", label = "Scripts" },
    { id = "Interactive", label = "تفاعل" },
    { id = "UI", label = "UI" },
}

local filterBtns = {}
for idx, def in ipairs(filterDefs) do
    local b = create("TextButton", {
        Size = UDim2.new(0, math.max(66, #def.label * 7 + 26), 0, 34),
        BackgroundColor3 = (def.id == "All") and PALETTE.primary or PALETTE.card,
        Text = def.label,
        TextColor3 = (def.id == "All") and PALETTE.bg or PALETTE.text,
        Font = Enum.Font.GothamBold,
        TextSize = 12,
        AutoButtonColor = false,
        LayoutOrder = idx,
    }, FilterStrip)
    corner(b, 17)
    filterBtns[def.id] = b
end

local TreeScroll = create("ScrollingFrame", {
    Size = UDim2.new(1, 0, 1, -138),
    Position = UDim2.new(0, 0, 0, 94),
    BackgroundColor3 = PALETTE.glass,
    BackgroundTransparency = 0.15,
    BorderSizePixel = 0,
    ScrollBarThickness = 5,
    ScrollBarImageColor3 = PALETTE.primary,
    CanvasSize = UDim2.new(0, 0, 0, 0),
    AutomaticCanvasSize = Enum.AutomaticSize.Y,
}, ExplorerPage)
corner(TreeScroll, 12)
stroke(TreeScroll, PALETTE.border, 1, 0.35)
pad(TreeScroll, 6, 6, 6, 6)
create("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, TreeScroll)

local PageBar = create("Frame", { Size = UDim2.new(1, 0, 0, 38), Position = UDim2.new(0, 0, 1, -38), BackgroundTransparency = 1 }, ExplorerPage)
local PrevBtn = create("TextButton", { Size = UDim2.new(0, 88, 1, 0), BackgroundColor3 = PALETTE.card, Text = "◂ السابق", TextColor3 = PALETTE.text, Font = Enum.Font.GothamBold, TextSize = 12, AutoButtonColor = false }, PageBar)
corner(PrevBtn, 8)
local PageLbl = create("TextLabel", { Size = UDim2.new(1, -184, 1, 0), Position = UDim2.new(0, 92, 0, 0), BackgroundTransparency = 1, Text = "1 / 1 (0)", TextColor3 = PALETTE.muted, Font = Enum.Font.GothamBold, TextSize = 12 }, PageBar)
local NextBtn = create("TextButton", { Size = UDim2.new(0, 88, 1, 0), Position = UDim2.new(1, -88, 0, 0), BackgroundColor3 = PALETTE.card, Text = "التالي ▸", TextColor3 = PALETTE.text, Font = Enum.Font.GothamBold, TextSize = 12, AutoButtonColor = false }, PageBar)
corner(NextBtn, 8)

--// =========================================================================
--// 8. صفحة الخصائص (Inspector + Live Editor + Script Analyzer)
--// =========================================================================
local InspectorPage = Pages.inspector

local InspHeader = create("Frame", { Size = UDim2.new(1, 0, 0, 44), BackgroundColor3 = PALETTE.card, BorderSizePixel = 0 }, InspectorPage)
corner(InspHeader, 10)
stroke(InspHeader, PALETTE.border, 1, 0.35)
pad(InspHeader, 0, 10, 0, 12)

local InspTitle = create("TextLabel", {
    Size = UDim2.new(1, -44, 1, 0),
    BackgroundTransparency = 1,
    Text = "اختر عنصرًا من الشجرة أو العالم",
    TextColor3 = PALETTE.text,
    Font = Enum.Font.GothamBold,
    TextSize = 13,
    TextXAlignment = Enum.TextXAlignment.Left,
    TextTruncate = Enum.TextTruncate.AtEnd,
}, InspHeader)

local StarBtn = create("TextButton", {
    Size = UDim2.new(0, 36, 0, 34),
    Position = UDim2.new(1, -36, 0.5, -17),
    BackgroundColor3 = PALETTE.input,
    Text = "☆",
    TextColor3 = PALETTE.warning,
    Font = Enum.Font.GothamBold,
    TextSize = 18,
    AutoButtonColor = false,
}, InspHeader)
corner(StarBtn, 8)

local ActionStrip = create("ScrollingFrame", {
    Size = UDim2.new(1, 0, 0, 42),
    Position = UDim2.new(0, 0, 0, 50),
    BackgroundTransparency = 1,
    ScrollBarThickness = 0,
    ScrollingDirection = Enum.ScrollingDirection.X,
    CanvasSize = UDim2.new(0, 0, 0, 0),
    AutomaticCanvasSize = Enum.AutomaticSize.X,
}, InspectorPage)
create("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 6) }, ActionStrip)

local function makeActionChip(text, color, textColor)
    local b = create("TextButton", {
        Size = UDim2.new(0, math.max(82, #text * 7 + 26), 0, 36),
        BackgroundColor3 = color,
        Text = text,
        TextColor3 = textColor or PALETTE.text,
        Font = Enum.Font.GothamBold,
        TextSize = 12,
        AutoButtonColor = false,
    }, ActionStrip)
    corner(b, 9)
    return b
end

local ActTP        = makeActionChip("➹ انتقال TP", PALETTE.primary, PALETTE.bg)
local ActCopyTP    = makeActionChip("✎ كود TP", PALETTE.card)
local ActSpectate  = makeActionChip("◎ كاميرا", PALETTE.card)
local ActCopyPath  = makeActionChip("⧉ المسار", PALETTE.card)
local ActInteract  = makeActionChip("⚡ تفاعل", PALETTE.success, PALETTE.bg)
local ActAnalyze   = makeActionChip("</> تحليل السكربت", PALETTE.secondary)
local ActClone     = makeActionChip("❐ نسخ", PALETTE.card)
local ActDelete    = makeActionChip("✕ حذف", PALETTE.danger)

local InspScroll = create("ScrollingFrame", {
    Size = UDim2.new(1, 0, 1, -98),
    Position = UDim2.new(0, 0, 0, 98),
    BackgroundColor3 = PALETTE.glass,
    BackgroundTransparency = 0.15,
    BorderSizePixel = 0,
    ScrollBarThickness = 5,
    ScrollBarImageColor3 = PALETTE.primary,
    CanvasSize = UDim2.new(0, 0, 0, 0),
    AutomaticCanvasSize = Enum.AutomaticSize.Y,
}, InspectorPage)
corner(InspScroll, 12)
stroke(InspScroll, PALETTE.border, 1, 0.35)
pad(InspScroll, 8, 8, 8, 8)
create("UIListLayout", { Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder }, InspScroll)

--// =========================================================================
--// 9. صفحة المراقب (Remote Spy + All Remotes + Live Watcher)
--// =========================================================================
local NetworkPage = Pages.network

local NetBar = create("ScrollingFrame", {
    Size = UDim2.new(1, 0, 0, 42),
    BackgroundTransparency = 1,
    ScrollBarThickness = 0,
    ScrollingDirection = Enum.ScrollingDirection.X,
    CanvasSize = UDim2.new(0, 0, 0, 0),
    AutomaticCanvasSize = Enum.AutomaticSize.X,
}, NetworkPage)
create("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 6) }, NetBar)

local SpyToggleBtn    = makeActionChip("● Remote Spy: معطّل", PALETTE.card)
local WatcherToggleBtn = makeActionChip("◉ مراقب التغييرات: معطّل", PALETTE.card)
local ListRemotesBtn  = makeActionChip("⚡ عرض كل الريموتات", PALETTE.primary, PALETTE.bg)
local ClearLogsBtn    = makeActionChip("مسح السجل", PALETTE.danger)

local NetScroll = create("ScrollingFrame", {
    Size = UDim2.new(1, 0, 1, -48),
    Position = UDim2.new(0, 0, 0, 48),
    BackgroundColor3 = PALETTE.glass,
    BackgroundTransparency = 0.15,
    BorderSizePixel = 0,
    ScrollBarThickness = 5,
    ScrollBarImageColor3 = PALETTE.primary,
    CanvasSize = UDim2.new(0, 0, 0, 0),
    AutomaticCanvasSize = Enum.AutomaticSize.Y,
}, NetworkPage)
corner(NetScroll, 12)
stroke(NetScroll, PALETTE.border, 1, 0.35)
pad(NetScroll, 8, 8, 8, 8)
create("UIListLayout", { Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder }, NetScroll)

--// =========================================================================
--// 10. صفحة التقرير (Export & Script Viewer)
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
create("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 6) }, ExportBar)

local GenTextBtn    = makeActionChip("تقرير شجري", PALETTE.primary, PALETTE.bg)
local GenJsonBtn    = makeActionChip("تصدير JSON", PALETTE.card)
local GenPathsBtn   = makeActionChip("مسارات Lua", PALETTE.card)
local GenSubtreeBtn = makeActionChip("الفرع المحدد", PALETTE.secondary)
local CopyExpBtn    = makeActionChip("⧉ نسخ الكل", PALETTE.success, PALETTE.bg)

local ExportScroll = create("ScrollingFrame", {
    Size = UDim2.new(1, 0, 1, -48),
    Position = UDim2.new(0, 0, 0, 48),
    BackgroundColor3 = PALETTE.input,
    BorderSizePixel = 0,
    ScrollBarThickness = 5,
    ScrollBarImageColor3 = PALETTE.primary,
    CanvasSize = UDim2.new(0, 0, 0, 0),
    AutomaticCanvasSize = Enum.AutomaticSize.XY,
}, ExportPage)
corner(ExportScroll, 12)
stroke(ExportScroll, PALETTE.border, 1, 0.35)
pad(ExportScroll, 10, 10, 10, 10)

local ExportBox = create("TextBox", {
    Size = UDim2.new(1, 0, 0, 0),
    AutomaticSize = Enum.AutomaticSize.XY,
    BackgroundTransparency = 1,
    Text = "-- اختر نوع التقرير بالأعلى، أو استخدم 'تحليل السكربت' لعرض الكود والبيئة هنا.",
    TextColor3 = PALETTE.text,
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
--// 11. صفحة الإعدادات (Settings + Themes + UI Scale)
--// =========================================================================
local SettingsPage = Pages.settings

local SettingsScroll = create("ScrollingFrame", {
    Size = UDim2.fromScale(1, 1),
    BackgroundColor3 = PALETTE.glass,
    BackgroundTransparency = 0.15,
    BorderSizePixel = 0,
    ScrollBarThickness = 5,
    ScrollBarImageColor3 = PALETTE.primary,
    CanvasSize = UDim2.new(0, 0, 0, 0),
    AutomaticCanvasSize = Enum.AutomaticSize.Y,
}, SettingsPage)
corner(SettingsScroll, 12)
stroke(SettingsScroll, PALETTE.border, 1, 0.35)
pad(SettingsScroll, 10, 10, 10, 10)
create("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, SettingsScroll)

local function addSettingToggle(title, desc, initial, onChange)
    local row = create("Frame", { Size = UDim2.new(1, 0, 0, 56), BackgroundColor3 = PALETTE.card, BorderSizePixel = 0 }, SettingsScroll)
    corner(row, 10)
    pad(row, 6, 12, 6, 12)
    create("TextLabel", { Size = UDim2.new(1, -104, 0, 22), BackgroundTransparency = 1, Text = title, TextColor3 = PALETTE.text, Font = Enum.Font.GothamBold, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd }, row)
    create("TextLabel", { Size = UDim2.new(1, -104, 0, 18), Position = UDim2.new(0, 0, 0, 22), BackgroundTransparency = 1, Text = desc, TextColor3 = PALETTE.muted, Font = Enum.Font.Gotham, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd }, row)

    local val = initial
    local btn = create("TextButton", {
        Size = UDim2.new(0, 92, 0, 34),
        Position = UDim2.new(1, -92, 0.5, -17),
        BackgroundColor3 = val and PALETTE.success or PALETTE.input,
        Text = val and "مفعّل" or "معطّل",
        TextColor3 = val and PALETTE.bg or PALETTE.text,
        Font = Enum.Font.GothamBold,
        TextSize = 12,
        AutoButtonColor = false,
    }, row)
    corner(btn, 8)
    btn.Activated:Connect(function()
        val = not val
        btn.Text = val and "مفعّل" or "معطّل"
        playTween(btn, { BackgroundColor3 = val and PALETTE.success or PALETTE.input, TextColor3 = val and PALETTE.bg or PALETTE.text }, 0.15)
        onChange(val)
    end)
end

local function addSettingCycle(title, desc, options, onSelect)
    local row = create("Frame", { Size = UDim2.new(1, 0, 0, 56), BackgroundColor3 = PALETTE.card, BorderSizePixel = 0 }, SettingsScroll)
    corner(row, 10)
    pad(row, 6, 12, 6, 12)
    create("TextLabel", { Size = UDim2.new(1, -130, 0, 22), BackgroundTransparency = 1, Text = title, TextColor3 = PALETTE.text, Font = Enum.Font.GothamBold, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left }, row)
    create("TextLabel", { Size = UDim2.new(1, -130, 0, 18), Position = UDim2.new(0, 0, 0, 22), BackgroundTransparency = 1, Text = desc, TextColor3 = PALETTE.muted, Font = Enum.Font.Gotham, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left }, row)

    local idx = 1
    local btn = create("TextButton", {
        Size = UDim2.new(0, 118, 0, 34),
        Position = UDim2.new(1, -118, 0.5, -17),
        BackgroundColor3 = PALETTE.secondary,
        Text = tostring(options[idx]),
        TextColor3 = PALETTE.text,
        Font = Enum.Font.GothamBold,
        TextSize = 12,
        AutoButtonColor = false,
    }, row)
    corner(btn, 8)
    btn.Activated:Connect(function()
        idx = (idx % #options) + 1
        btn.Text = tostring(options[idx])
        onSelect(options[idx])
    end)
end

local function applyTheme(themeName)
    local t = THEMES[themeName]
    if not t then return end
    PALETTE.primary = t.primary
    PALETTE.secondary = t.secondary
    MainStrokeGrad.Color = ColorSequence.new(t.primary, t.secondary)
    BgAmbientGrad.Color = ColorSequence.new(t.primary, t.secondary)
    BrandGrad.Color = ColorSequence.new(t.primary, t.secondary)
    ReopenGrad.Color = ColorSequence.new(t.primary, t.secondary)
    WorldHighlight.FillColor = t.primary
    WorldBox.Color3 = t.primary
    EspStroke.Color = t.primary
    RefreshBtn.BackgroundColor3 = t.primary
    ActTP.BackgroundColor3 = t.primary
    GenTextBtn.BackgroundColor3 = t.primary
    selectTab(State.activeTab)
    notify("تم تفعيل ثيم: " .. themeName, t.primary)
end

addSettingCycle("ثيم الألوان (Theme)", "تغيير ألوان النيون والواجهة فورًا", { "Cyber Cyan", "Emerald Matrix", "Crimson Sunset", "Royal Gold" }, applyTheme)
addSettingCycle("حجم الواجهة (UI Scale)", "تكبير أو تصغير الواجهة لتناسب شاشة جوالك", { "1.0x", "1.15x", "0.85x", "0.92x" }, function(val)
    local s = tonumber((val:gsub("x", ""))) or 1
    State.uiScale = s
    playTween(MainScale, { Scale = s }, 0.18)
end)

addSettingToggle("تمييز ثلاثي الأبعاد (Highlight)", "إبراز العنصر المحدد داخل اللعبة", true, function(v)
    State.showHighlight = v
    if not v then WorldHighlight.Enabled = false; WorldBox.Visible = false end
end)
addSettingToggle("ESP الاسم والمسافة (Billboard)", "إظهار بطاقة عائمة فوق العنصر المحدد", false, function(v)
    State.showEsp = v
    EspGui.Enabled = v and (State.selectedInst ~= nil)
end)
addSettingToggle("رؤية التمييز خلف الجدران", "AlwaysOnTop لإظهار العنصر من أي مكان", true, function(v)
    State.highlightOnTop = v
    WorldHighlight.DepthMode = v and Enum.HighlightDepthMode.AlwaysOnTop or Enum.HighlightDepthMode.Occluded
end)
addSettingToggle("البحث بنمط Lua Patterns", "استخدام تعبيرات البحث المتقدمة", false, function(v) State.usePattern = v end)
addSettingToggle("تحديث تلقائي كل 15 ثانية", "إعادة فحص الشجرة تلقائيًا", false, function(v) State.autoRefresh = v end)

--// =========================================================================
--// 12. منطق العرض، التعديل المباشر، والـ ESP
--// =========================================================================
local function clearContainer(c)
    for _, ch in ipairs(c:GetChildren()) do
        if not ch:IsA("UIListLayout") and not ch:IsA("UIPadding") then ch:Destroy() end
    end
end

local function updateWorldVisuals(inst)
    if not inst then
        WorldHighlight.Enabled = false
        WorldBox.Visible = false
        EspGui.Enabled = false
        return
    end
    local ok = pcall(function()
        if inst:IsA("BasePart") or inst:IsA("Model") then
            if State.showHighlight then
                WorldHighlight.Adornee = inst
                WorldHighlight.Enabled = true
                WorldBox.Adornee = inst
                WorldBox.Visible = true
            end
            EspGui.Adornee = inst
            EspGui.Enabled = State.showEsp
        else
            WorldHighlight.Enabled = false
            WorldBox.Visible = false
            EspGui.Enabled = false
        end
    end)
    if not ok then
        WorldHighlight.Enabled = false
        WorldBox.Visible = false
        EspGui.Enabled = false
    end
end

local function renderInspector(inst)
    clearContainer(InspScroll)
    if not inst or (not inst.Parent and State.rootKey ~= "Nil" and inst ~= game) then
        InspTitle.Text = "اختر عنصرًا من الشجرة أو العالم"
        StarBtn.Text = "☆"
        updateWorldVisuals(nil)
        return
    end

    local okN, name = pcall(function() return inst.Name end)
    local okC, className = pcall(function() return inst.ClassName end)
    InspTitle.Text = string.format("%s  <%s>", okN and name or "?", okC and className or "?")
    StarBtn.Text = State.bookmarks[inst] and "★" or "☆"
    updateWorldVisuals(inst)

    local order = 0
    local function addGroupTitle(title)
        order += 1
        local lbl = create("TextLabel", {
            Size = UDim2.new(1, 0, 0, 28),
            BackgroundColor3 = PALETTE.input,
            Text = "  ▾  " .. title,
            TextColor3 = PALETTE.primary,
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
            Size = UDim2.new(1, 0, 0, 40),
            BackgroundColor3 = PALETTE.card,
            BorderSizePixel = 0,
            LayoutOrder = order,
        }, InspScroll)
        corner(row, 8)

        create("TextLabel", {
            Size = UDim2.new(0.36, -8, 1, 0),
            Position = UDim2.new(0, 10, 0, 0),
            BackgroundTransparency = 1,
            Text = pName,
            TextColor3 = PALETTE.text,
            Font = Enum.Font.GothamBold,
            TextSize = 12,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd,
        }, row)

        if valType == "boolean" and not readOnly then
            local curr = (rawVal == true)
            local btn = create("TextButton", {
                Size = UDim2.new(0, 88, 0, 28),
                Position = UDim2.new(1, -96, 0.5, -14),
                BackgroundColor3 = curr and PALETTE.success or PALETTE.input,
                Text = tostring(curr),
                TextColor3 = curr and PALETTE.bg or PALETTE.text,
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
                    playTween(btn, { BackgroundColor3 = curr and PALETTE.success or PALETTE.input, TextColor3 = curr and PALETTE.bg or PALETTE.text }, 0.14)
                    notify("تم تعديل " .. pName, PALETTE.success)
                else
                    notify("الخاصية محمية", PALETTE.danger)
                end
            end)
        elseif not readOnly and (valType == "string" or valType == "number" or valType == "Vector3" or valType == "Color3") then
            local box = create("TextBox", {
                Size = UDim2.new(0.60, -8, 0, 28),
                Position = UDim2.new(0.38, 0, 0.5, -14),
                BackgroundColor3 = PALETTE.input,
                Text = valStr,
                TextColor3 = PALETTE.primary,
                Font = Enum.Font.Code,
                TextSize = 12,
                TextXAlignment = Enum.TextXAlignment.Left,
                ClearTextOnFocus = false,
            }, row)
            corner(box, 7)
            pad(box, 0, 8, 0, 8)
            box.FocusLost:Connect(function(enter)
                if not enter then return end
                local nv
                if valType == "number" then
                    nv = tonumber(box.Text)
                elseif valType == "Vector3" then
                    local x, y, z = box.Text:match("^%s*([%-%.%d]+)%s*,%s*([%-%.%d]+)%s*,%s*([%-%.%d]+)%s*$")
                    if x and y and z then nv = Vector3.new(tonumber(x), tonumber(y), tonumber(z)) end
                elseif valType == "Color3" then
                    local r, g, b = box.Text:match("^%s*(%d+)%s*,%s*(%d+)%s*,%s*(%d+)%s*$")
                    if r and g and b then nv = Color3.fromRGB(tonumber(r), tonumber(g), tonumber(b)) end
                else
                    nv = box.Text
                end
                if nv == nil then box.Text = valStr return notify("صيغة غير صحيحة", PALETTE.warning) end
                local ok = pcall(function() inst[pName] = nv end)
                if ok then
                    valStr = formatValue(nv)
                    box.Text = valStr
                    notify("تم تحديث " .. pName, PALETTE.success)
                else
                    box.Text = valStr
                    notify("تعذر التعديل", PALETTE.danger)
                end
            end)
        else
            create("TextBox", {
                Size = UDim2.new(0.60, -8, 1, 0),
                Position = UDim2.new(0.38, 0, 0, 0),
                BackgroundTransparency = 1,
                Text = valStr,
                TextColor3 = PALETTE.muted,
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
            if ok and v ~= nil then table.insert(list, { p[1], formatValue(v), p[2], v, p[3] }) end
        end
        if #list > 0 then
            addGroupTitle(group.name)
            for _, item in ipairs(list) do addPropRow(item[1], item[2], item[3], item[4], item[5]) end
        end
    end

    if State.includeAttrs then
        local okA, attrs = pcall(function() return inst:GetAttributes() end)
        if okA and next(attrs) then
            addGroupTitle("Attributes")
            for k, v in pairs(attrs) do addPropRow(k, formatValue(v), "string", nil, true) end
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
                for _, child in ipairs(ch) do walk(child, depth + 1) end
            end
        end
        for _, r in ipairs(getRoots()) do walk(r, 0) end
    end
    State.filteredNodes = res
    local tp = math.max(1, math.ceil(#res / State.pageSize))
    State.currentPage = math.clamp(State.currentPage, 1, tp)
end

local function renderTreePage()
    clearContainer(TreeScroll)
    local list = State.filteredNodes
    local total = #list
    local tp = math.max(1, math.ceil(total / State.pageSize))
    State.currentPage = math.clamp(State.currentPage, 1, tp)
    local s = (State.currentPage - 1) * State.pageSize + 1
    local e = math.min(total, s + State.pageSize - 1)

    for i = s, e do
        local entry = list[i]
        local inst = entry.inst
        local okN, name = pcall(function() return inst.Name end)
        local okC, className = pcall(function() return inst.ClassName end)
        name = okN and name or "?"
        className = okC and className or "?"
        local badge = getBadge(className)

        local selected = (State.selectedInst == inst)
        local row = create("Frame", {
            Size = UDim2.new(1, -4, 0, 42),
            BackgroundColor3 = selected and PALETTE.cardAlt or PALETTE.card,
            BackgroundTransparency = selected and 0 or 0.2,
            BorderSizePixel = 0,
            LayoutOrder = i,
        }, TreeScroll)
        corner(row, 9)
        if selected then stroke(row, PALETTE.primary, 1.4, 0.1) end

        local indent = entry.flat and 8 or (8 + math.min(entry.depth, 9) * 14)

        if entry.hasChildren and not entry.flat then
            local isExp = State.expanded[inst] == true
            local expBtn = create("TextButton", {
                Size = UDim2.new(0, 30, 1, 0),
                Position = UDim2.new(0, indent - 4, 0, 0),
                BackgroundTransparency = 1,
                Text = isExp and "▾" or "▸",
                TextColor3 = PALETTE.primary,
                Font = Enum.Font.GothamBold,
                TextSize = 16,
            }, row)
            expBtn.Activated:Connect(function()
                State.expanded[inst] = not isExp
                rebuildFiltered()
                renderTreePage()
            end)
        end

        local badgeX = indent + (entry.flat and 0 or 26)
        local badgeLbl = create("TextLabel", {
            Size = UDim2.new(0, 36, 0, 22),
            Position = UDim2.new(0, badgeX, 0.5, -11),
            BackgroundColor3 = badge.color,
            BackgroundTransparency = 0.8,
            Text = badge.tag,
            TextColor3 = badge.color,
            Font = Enum.Font.Code,
            TextSize = 10,
        }, row)
        corner(badgeLbl, 5)

        local textX = badgeX + 42
        local itemBtn = create("TextButton", {
            Size = UDim2.new(1, -textX - 46, 1, 0),
            Position = UDim2.new(0, textX, 0, 0),
            BackgroundTransparency = 1,
            Text = name,
            TextColor3 = PALETTE.text,
            Font = Enum.Font.GothamBold,
            TextSize = 13,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd,
        }, row)
        itemBtn.Activated:Connect(function()
            selectInstance(inst, false)
            renderTreePage()
        end)

        local infoBtn = create("TextButton", {
            Size = UDim2.new(0, 36, 0, 30),
            Position = UDim2.new(1, -40, 0.5, -15),
            BackgroundColor3 = PALETTE.input,
            Text = "◈",
            TextColor3 = PALETTE.primary,
            Font = Enum.Font.GothamBold,
            TextSize = 14,
            AutoButtonColor = false,
        }, row)
        corner(infoBtn, 7)
        infoBtn.Activated:Connect(function() selectInstance(inst, true) end)
    end

    PageLbl.Text = string.format("%d / %d (%d)", State.currentPage, tp, total)
end

local function scanRootAsync()
    if State.isScanning or State.destroyed then return end
    State.isScanning = true
    SubLbl.Text = "جارٍ فحص " .. State.rootKey .. "..."
    SubLbl.TextColor3 = PALETTE.warning

    task.spawn(function()
        local collected, count = {}, 0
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
        SubLbl.Text = string.format("%s • %d عنصر", State.rootKey, #collected)
        SubLbl.TextColor3 = PALETTE.success
    end)
end

--// =========================================================================
--// 13. محلل السكربتات المتقدم (Multi-Method Decompiler + getsenv)
--// =========================================================================
ActAnalyze.Activated:Connect(function()
    local inst = State.selectedInst
    if not inst or not inst:IsA("LuaSourceContainer") then
        return notify("اختر LocalScript أو ModuleScript أو Script أولاً", PALETTE.warning)
    end

    local report = {
        "-- =====================================================",
        "-- Script Analyzer Report: " .. inst:GetFullName(),
        "-- ClassName: " .. inst.ClassName,
        "-- =====================================================",
        "",
    }

    if inst:IsA("Script") and not inst:IsA("LocalScript") then
        table.insert(report, "-- [تنبيه] هذا Server Script: روبلوكس لا ترسل كود السيرفر للعميل أبدًا.")
        table.insert(report, "-- يمكن فقط فك LocalScript و ModuleScript التي يراها العميل.")
    else
        local decompiledSrc = nil
        if Env.decompile then
            local ok, res = pcall(Env.decompile, inst)
            if ok and typeof(res) == "string" and #res > 0 then
                decompiledSrc = res
            end
        end

        if decompiledSrc then
            table.insert(report, "-- [تم فك السكربت بنجاح عبر decompile()]")
            table.insert(report, decompiledSrc)
        else
            table.insert(report, "-- [ملاحظة] دالة decompile غير مدعومة أو فشلت في هذا الـ Executor.")
            table.insert(report, "-- تم استخراج بيانات التحليل البديلة (Bytecode / Environment):")
            table.insert(report, "")

            if Env.getscripthash then
                local okH, h = pcall(Env.getscripthash, inst)
                if okH and h then table.insert(report, "-- ScriptHash: " .. tostring(h)) end
            end

            if Env.getscriptbytecode then
                local okB, bc = pcall(Env.getscriptbytecode, inst)
                if okB and typeof(bc) == "string" then
                    table.insert(report, string.format("-- Bytecode Size: %d bytes", #bc))
                end
            end

            if Env.getsenv and inst:IsA("LocalScript") then
                local okE, envTbl = pcall(Env.getsenv, inst)
                if okE and typeof(envTbl) == "table" then
                    table.insert(report, "\n-- === Script Environment (getsenv) ===")
                    local count = 0
                    for k, v in pairs(envTbl) do
                        count += 1
                        if count > 80 then table.insert(report, "-- ... (المزيد)") break end
                        table.insert(report, string.format("local %s = %s -- [%s]", tostring(k), formatLuaArg(v), typeof(v)))
                    end
                end
            end

            if inst:IsA("ModuleScript") then
                local okM, mod = pcall(require, inst)
                if okM then
                    table.insert(report, "\n-- === Module Return Preview ===")
                    if typeof(mod) == "table" then
                        for k, v in pairs(mod) do
                            table.insert(report, string.format("  [%q] = %s (%s)", tostring(k), formatLuaArg(v), typeof(v)))
                        end
                    else
                        table.insert(report, "-- Returned: " .. formatLuaArg(mod))
                    end
                end
            end
        end
    end

    local fullText = table.concat(report, "\n")
    lastFullReport = fullText
    ExportBox.Text = (#fullText > 100000) and fullText:sub(1, 100000) or fullText
    selectTab("export")
    notify("تم تحليل السكربت وعرضه في التقرير", PALETTE.primary)
end)

--// =========================================================================
--// 14. مراقب الريموتات والتغييرات (Remote Spy + Live Watcher)
--// =========================================================================
local function addNetLog(title, sub, color, copyCode)
    if State.destroyed then return end
    if #NetScroll:GetChildren() > 90 then
        for _, ch in ipairs(NetScroll:GetChildren()) do
            if ch:IsA("Frame") then ch:Destroy() break end
        end
    end

    local card = create("Frame", {
        Size = UDim2.new(1, 0, 0, 56),
        BackgroundColor3 = PALETTE.card,
        BorderSizePixel = 0,
    }, NetScroll)
    corner(card, 9)
    pad(card, 6, 10, 6, 10)

    create("TextLabel", {
        Size = UDim2.new(1, -74, 0, 20),
        BackgroundTransparency = 1,
        Text = title,
        TextColor3 = color or PALETTE.primary,
        Font = Enum.Font.GothamBold,
        TextSize = 12,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
    }, card)

    create("TextLabel", {
        Size = UDim2.new(1, -74, 0, 20),
        Position = UDim2.new(0, 0, 0, 22),
        BackgroundTransparency = 1,
        Text = sub,
        TextColor3 = PALETTE.muted,
        Font = Enum.Font.Code,
        TextSize = 11,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
    }, card)

    if copyCode then
        local cBtn = create("TextButton", {
            Size = UDim2.new(0, 64, 0, 32),
            Position = UDim2.new(1, -64, 0.5, -16),
            BackgroundColor3 = PALETTE.input,
            Text = "نسخ",
            TextColor3 = PALETTE.text,
            Font = Enum.Font.GothamBold,
            TextSize = 11,
            AutoButtonColor = false,
        }, card)
        corner(cBtn, 7)
        cBtn.Activated:Connect(function()
            local ok, msg = Env.copyToClipboard(copyCode)
            notify(msg, ok and PALETTE.success or PALETTE.warning)
        end)
    end
end

--// Remote Spy Hook (آمن ويُفصل تلقائيًا عند الإغلاق)
local originalNamecall = nil
local function enableRemoteSpy()
    if originalNamecall then return true end
    if not Env.hookmetamethod or not Env.getnamecallmethod then
        return false
    end
    local ok = pcall(function()
        originalNamecall = Env.hookmetamethod(game, "__namecall", function(self, ...)
            local method = Env.getnamecallmethod()
            if State.remoteSpyOn and not State.destroyed and (method == "FireServer" or method == "InvokeServer") then
                local isCaller = Env.checkcaller and Env.checkcaller() or false
                if not isCaller and typeof(self) == "Instance" and (self:IsA("RemoteEvent") or self:IsA("RemoteFunction")) then
                    local args = { ... }
                    task.defer(function()
                        local argStrs = {}
                        for i, a in ipairs(args) do
                            argStrs[i] = formatLuaArg(a)
                        end
                        local argJoined = table.concat(argStrs, ", ")
                        local code = string.format("%s:%s(%s)", getLuaPath(self), method, argJoined)
                        addNetLog(
                            string.format("[%s] %s", method, self.Name),
                            "Args: " .. (#argJoined > 0 and argJoined or "none"),
                            Color3.fromRGB(251, 146, 60),
                            code
                        )
                    end)
                end
            end
            return originalNamecall(self, ...)
        end)
    end)
    return ok and originalNamecall ~= nil
end

AppMaid:add(function()
    if originalNamecall and Env.hookmetamethod then
        pcall(Env.hookmetamethod, game, "__namecall", originalNamecall)
        originalNamecall = nil
    end
end)

SpyToggleBtn.Activated:Connect(function()
    if not State.remoteSpyOn then
        if not enableRemoteSpy() then
            return notify("الـ Executor لا يدعم hookmetamethod", PALETTE.danger)
        end
        State.remoteSpyOn = true
        SpyToggleBtn.Text = "● Remote Spy: مفعّل"
        playTween(SpyToggleBtn, { BackgroundColor3 = PALETTE.success, TextColor3 = PALETTE.bg }, 0.14)
        notify("تم تشغيل مراقب الريموتات", PALETTE.success)
    else
        State.remoteSpyOn = false
        SpyToggleBtn.Text = "● Remote Spy: معطّل"
        playTween(SpyToggleBtn, { BackgroundColor3 = PALETTE.card, TextColor3 = PALETTE.text }, 0.14)
    end
end)

WatcherToggleBtn.Activated:Connect(function()
    State.watcherOn = not State.watcherOn
    WatcherToggleBtn.Text = State.watcherOn and "◉ مراقب التغييرات: مفعّل" or "◉ مراقب التغييرات: معطّل"
    playTween(WatcherToggleBtn, {
        BackgroundColor3 = State.watcherOn and PALETTE.primary or PALETTE.card,
        TextColor3 = State.watcherOn and PALETTE.bg or PALETTE.text,
    }, 0.14)
end)

AppMaid:connect(workspace.DescendantAdded, function(inst)
    if State.watcherOn and not State.destroyed then
        addNetLog("[+ أضيف] " .. inst.Name, inst.ClassName .. " • " .. getLuaPath(inst), PALETTE.success, getLuaPath(inst))
    end
end)

AppMaid:connect(workspace.DescendantRemoving, function(inst)
    if State.watcherOn and not State.destroyed then
        addNetLog("[- حُذف] " .. inst.Name, inst.ClassName, PALETTE.danger)
    end
end)

ListRemotesBtn.Activated:Connect(function()
    clearContainer(NetScroll)
    local found = 0
    for _, svc in ipairs({ ReplicatedStorage, workspace, Players }) do
        for _, d in ipairs(svc:GetDescendants()) do
            if d:IsA("RemoteEvent") or d:IsA("RemoteFunction") then
                found += 1
                if found <= 80 then
                    local path = getLuaPath(d)
                    addNetLog(string.format("[%s] %s", d.ClassName, d.Name), path, Color3.fromRGB(251, 146, 60), path)
                end
            end
        end
    end
    notify("تم العثور على " .. found .. " Remote", PALETTE.primary)
end)

ClearLogsBtn.Activated:Connect(function() clearContainer(NetScroll) end)

--// =========================================================================
--// 15. أزرار الأفعال، الالتقاط، التصدير، والسحب
--// =========================================================================
StarBtn.Activated:Connect(function()
    local inst = State.selectedInst
    if not inst then return end
    State.bookmarks[inst] = not State.bookmarks[inst] or nil
    StarBtn.Text = State.bookmarks[inst] and "★" or "☆"
    notify(State.bookmarks[inst] and "تمت الإضافة للمفضلة" or "تمت الإزالة من المفضلة", PALETTE.warning)
end)

ActTP.Activated:Connect(function()
    local inst = State.selectedInst
    if not inst then return notify("اختر عنصرًا أولاً", PALETTE.warning) end
    local hrp = LocalPlayer and LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
    if not hrp then return notify("لا توجد شخصية", PALETTE.danger) end
    local cf
    if inst:IsA("BasePart") then cf = inst.CFrame + Vector3.new(0, inst.Size.Y / 2 + 4, 0)
    elseif inst:IsA("Model") then local ok, p = pcall(function() return inst:GetPivot() end); if ok and p then cf = p + Vector3.new(0, 5, 0) end end
    if cf then hrp.CFrame = cf; notify("تم الانتقال إلى " .. inst.Name, PALETTE.success)
    else notify("العنصر لا يملك موقعًا ثلاثي الأبعاد", PALETTE.warning) end
end)

ActCopyTP.Activated:Connect(function()
    local inst = State.selectedInst
    if not inst then return notify("اختر عنصرًا أولاً", PALETTE.warning) end
    local p = getLuaPath(inst)
    local snippet = string.format(
        'local hrp = game:GetService("Players").LocalPlayer.Character:FindFirstChild("HumanoidRootPart")\nlocal target = %s\nif hrp and target then hrp.CFrame = target:IsA("Model") and target:GetPivot() + Vector3.new(0,5,0) or target.CFrame + Vector3.new(0,4,0) end',
        p
    )
    local ok, msg = Env.copyToClipboard(snippet)
    notify(msg, ok and PALETTE.success or PALETTE.warning)
end)

ActCopyPath.Activated:Connect(function()
    if not State.selectedInst then return notify("اختر عنصرًا أولاً", PALETTE.warning) end
    local ok, msg = Env.copyToClipboard(getLuaPath(State.selectedInst))
    notify(msg, ok and PALETTE.success or PALETTE.warning)
end)

ActSpectate.Activated:Connect(function()
    local cam = workspace.CurrentCamera
    if not cam then return end
    if State.spectating then
        State.spectating = false
        cam.CameraSubject = State.oldCamSubject or (LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid"))
        ActSpectate.Text = "◎ كاميرا"
        playTween(ActSpectate, { BackgroundColor3 = PALETTE.card }, 0.14)
    else
        local inst = State.selectedInst
        if not inst or not (inst:IsA("BasePart") or inst:IsA("Model") or inst:IsA("Humanoid")) then
            return notify("اختر Part أو Model", PALETTE.warning)
        end
        State.oldCamSubject = cam.CameraSubject
        cam.CameraSubject = inst
        State.spectating = true
        ActSpectate.Text = "✕ إلغاء الكاميرا"
        playTween(ActSpectate, { BackgroundColor3 = PALETTE.warning }, 0.14)
    end
end)

ActInteract.Activated:Connect(function()
    local inst = State.selectedInst
    if not inst then return end
    if inst:IsA("ClickDetector") and Env.fireclickdetector then pcall(Env.fireclickdetector, inst); notify("تم تفعيل ClickDetector", PALETTE.success)
    elseif inst:IsA("ProximityPrompt") and Env.fireproximityprompt then pcall(Env.fireproximityprompt, inst); notify("تم تفعيل ProximityPrompt", PALETTE.success)
    elseif inst:IsA("BasePart") and Env.firetouchinterest and LocalPlayer.Character then
        local hrp = LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
        if hrp then pcall(Env.firetouchinterest, hrp, inst, 0); task.delay(0.05, function() pcall(Env.firetouchinterest, hrp, inst, 1) end); notify("تم إرسال Touch", PALETTE.success) end
    else notify("التفاعل غير مدعوم", PALETTE.warning) end
end)

ActClone.Activated:Connect(function()
    local inst = State.selectedInst
    if not inst or not inst.Parent then return end
    local ok, c = pcall(function() local cl = inst:Clone(); cl.Parent = inst.Parent; return cl end)
    if ok and c then notify("تم النسخ محليًا", PALETTE.success); scanRootAsync() else notify("تعذر النسخ", PALETTE.warning) end
end)

ActDelete.Activated:Connect(function()
    local inst = State.selectedInst
    if not inst or inst == workspace or inst == game then return end
    if pcall(function() inst:Destroy() end) then State.selectedInst = nil; renderInspector(nil); scanRootAsync(); notify("تم الحذف محليًا", PALETTE.danger) end
end)

--// الالتقاط ثلاثي الأبعاد
local function togglePicker(force)
    State.pickerActive = (force ~= nil) and force or (not State.pickerActive)
    playTween(PickerBtn, { BackgroundColor3 = State.pickerActive and PALETTE.success or PALETTE.secondary }, 0.14)
    PickerBtn.Text = State.pickerActive and "⌖ المس المجسم" or "⌖ التقاط"
    if State.pickerActive then notify("اضغط على أي مجسم داخل اللعبة لتحديده", PALETTE.primary) end
end
PickerBtn.Activated:Connect(function() togglePicker() end)

AppMaid:connect(UserInputService.InputBegan, function(input, processed)
    if State.destroyed or not State.pickerActive or processed then return end
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        local cam = workspace.CurrentCamera
        if not cam then return end
        local ray = cam:ViewportPointToRay(input.Position.X, input.Position.Y)
        local params = RaycastParams.new()
        params.FilterType = Enum.RaycastFilterType.Exclude
        params.FilterDescendantsInstances = LocalPlayer.Character and { LocalPlayer.Character } or {}
        local res = workspace:Raycast(ray.Origin, ray.Direction * 2500, params)
        if res and res.Instance then
            local hit = res.Instance
            local curr = hit.Parent
            while curr and curr ~= game do State.expanded[curr] = true; curr = curr.Parent end
            togglePicker(false)
            selectInstance(hit, true)
            rebuildFiltered()
            renderTreePage()
            notify("تم التقاط: " .. hit.Name, PALETTE.success)
        else
            notify("لم يتم لمس مجسم", PALETTE.warning)
        end
    end
end)

--// التقارير
local function showExport(txt)
    lastFullReport = txt
    ExportBox.Text = (#txt > 100000) and (txt:sub(1, 100000) .. "\n\n... [تم اختصار العرض؛ النسخ ينسخ الكل]") or txt
end
GenTextBtn.Activated:Connect(function()
    local lines = { "=== INSPECTOR PRO v4 REPORT ===", "Root: " .. State.rootKey, "" }
    for i = 1, math.min(#State.filteredNodes, 800) do
        local e = State.filteredNodes[i]
        table.insert(lines, string.format("%s[%s] %s -> %s", string.rep("  ", e.depth), e.inst.ClassName, e.inst.Name, getLuaPath(e.inst)))
    end
    showExport(table.concat(lines, "\n")); notify("تم إنشاء التقرير", PALETTE.primary)
end)
GenJsonBtn.Activated:Connect(function()
    local arr = {}
    for i = 1, math.min(#State.filteredNodes, 800) do
        local inst = State.filteredNodes[i].inst
        table.insert(arr, { Name = inst.Name, ClassName = inst.ClassName, Path = getLuaPath(inst) })
    end
    local ok, j = pcall(function() return HttpService:JSONEncode(arr) end)
    showExport(ok and j or "[]"); notify("تم إنشاء JSON", PALETTE.primary)
end)
GenPathsBtn.Activated:Connect(function()
    local lines = {}
    for i = 1, math.min(#State.filteredNodes, 1500) do table.insert(lines, getLuaPath(State.filteredNodes[i].inst)) end
    showExport(table.concat(lines, "\n")); notify("تم استخراج المسارات", PALETTE.primary)
end)
GenSubtreeBtn.Activated:Connect(function()
    local inst = State.selectedInst
    if not inst then return notify("اختر عنصرًا أولاً", PALETTE.warning) end
    local lines = {}
    local function dump(o, d)
        if State.maxDepth > 0 and d > State.maxDepth then return end
        table.insert(lines, string.format("%s[%s] %s (%s)", string.rep("  ", d), o.ClassName, o.Name, getLuaPath(o)))
        for _, ch in ipairs(o:GetChildren()) do dump(ch, d + 1) end
    end
    dump(inst, 0); showExport(table.concat(lines, "\n")); notify("تم تصدير الفرع", PALETTE.secondary)
end)
CopyExpBtn.Activated:Connect(function()
    local ok, msg = Env.copyToClipboard((lastFullReport ~= "") and lastFullReport or ExportBox.Text)
    notify(msg, ok and PALETTE.success or PALETTE.warning)
end)

--// التبويبات والفلاتر
for id, btn in pairs(Tabs) do btn.Activated:Connect(function() selectTab(id) end) end
for id, btn in pairs(filterBtns) do
    btn.Activated:Connect(function()
        State.classFilter = id
        State.currentPage = 1
        for k, b in pairs(filterBtns) do
            local active = (k == id)
            playTween(b, { BackgroundColor3 = active and PALETTE.primary or PALETTE.card, TextColor3 = active and PALETTE.bg or PALETTE.text }, 0.12)
        end
        rebuildFiltered(); renderTreePage()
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
    State.searchQuery = SearchBox.Text; State.currentPage = 1; rebuildFiltered(); renderTreePage()
end)
RefreshBtn.Activated:Connect(scanRootAsync)
PrevBtn.Activated:Connect(function() if State.currentPage > 1 then State.currentPage -= 1; renderTreePage() end end)
NextBtn.Activated:Connect(function()
    local tp = math.max(1, math.ceil(#State.filteredNodes / State.pageSize))
    if State.currentPage < tp then State.currentPage += 1; renderTreePage() end
end)

--// وضع ملء الشاشة + الإخفاء + الإغلاق
ExpandBtn.Activated:Connect(function()
    State.fullscreen = not State.fullscreen
    if State.fullscreen then
        MainSizeConstraint.MaxSize = Vector2.new(3000, 3000)
        playTween(Main, { Size = UDim2.fromScale(0.98, 0.94), Position = UDim2.fromScale(0.5, 0.5) }, 0.2)
    else
        MainSizeConstraint.MaxSize = Vector2.new(980, 700)
        playTween(Main, { Size = UDim2.fromScale(0.92, 0.84), Position = UDim2.fromScale(0.5, 0.5) }, 0.2)
    end
end)

local function setHidden(hide)
    State.hidden = hide
    if hide then
        Main.Visible = false; ReopenBtn.Visible = true
    else
        Main.Visible = true; ReopenBtn.Visible = false
        MainScale.Scale = State.uiScale * 0.92
        playTween(MainScale, { Scale = State.uiScale }, 0.18, Enum.EasingStyle.Back)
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

local function makeDraggable(handle, target)
    local dragging, dragInput, startPos, startInputPos = false, nil, nil, nil
    handle.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true; dragInput = input; startInputPos = input.Position; startPos = target.Position
        end
    end)
    AppMaid:connect(UserInputService.InputChanged, function(input)
        if not dragging then return end
        if input == dragInput or input.UserInputType == Enum.UserInputType.MouseMovement then
            local d = input.Position - startInputPos
            local vp = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
            local nx = math.clamp(startPos.X.Scale * vp.X + startPos.X.Offset + d.X, 40, vp.X - 40)
            local ny = math.clamp(startPos.Y.Scale * vp.Y + startPos.Y.Offset + d.Y, 30, vp.Y - 30)
            target.Position = UDim2.fromOffset(nx, ny)
        end
    end)
    AppMaid:connect(UserInputService.InputEnded, function(input)
        if input == dragInput or input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = false; dragInput = nil
        end
    end)
end
makeDraggable(Header, Main)
makeDraggable(ReopenBtn, ReopenBtn)

AppMaid:connect(UserInputService.InputBegan, function(input, processed)
    if processed or State.destroyed then return end
    if input.KeyCode == Enum.KeyCode.RightShift then setHidden(not State.hidden)
    elseif input.KeyCode == Enum.KeyCode.F5 then scanRootAsync() end
end)

--// تحديث الـ ESP والتحديث التلقائي
local elapsed = 0
AppMaid:connect(RunService.Heartbeat, function(dt)
    if State.destroyed then return end
    if State.showEsp and State.selectedInst and EspGui.Enabled then
        local inst = State.selectedInst
        local hrp = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
        local pos
        if inst:IsA("BasePart") then pos = inst.Position
        elseif inst:IsA("Model") then local ok, cf = pcall(function() return inst:GetPivot() end); if ok then pos = cf.Position end end
        local dist = (hrp and pos) and math.round((hrp.Position - pos).Magnitude) or 0
        EspLabel.Text = string.format("%s\n[%d studs]", inst.Name, dist)
    end
    if State.autoRefresh then
        elapsed += dt
        if elapsed >= State.autoInterval then elapsed = 0; scanRootAsync() end
    end
end)

AppMaid:connect(Players.PlayerRemoving, function(p)
    if p == LocalPlayer then State.destroyed = true; AppMaid:clean() end
end)

MainScale.Scale = 0.9
playTween(MainScale, { Scale = 1 }, 0.22, Enum.EasingStyle.Back)
selectTab("explorer")
scanRootAsync()
