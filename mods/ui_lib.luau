local _Catalyst = {}
_Catalyst.Version = "GX 2.3"
_Catalyst.RainbowColorValue = 0
_Catalyst.HueSelectionPosition = 0
_Catalyst.Flags = {}
_Catalyst.Config = {}

local Players          = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local TweenService     = game:GetService("TweenService")
local RunService       = game:GetService("RunService")
local HttpService      = game:GetService("HttpService")
local LocalPlayer      = Players.LocalPlayer

local taskLib = task or {
    wait  = wait,
    spawn = function(f, ...) local a = {...} coroutine.wrap(function() f(unpack(a)) end)() end,
    defer = function(f, ...) local a = {...} coroutine.wrap(function() f(unpack(a)) end)() end,
}

local genv
do
    local ok, g = pcall(function() return getgenv() end)
    genv = (ok and g) or _G or {}
end
genv.__CatalystGen = (genv.__CatalystGen or 0) + 1
local MY_GEN = genv.__CatalystGen
local function alive() return genv.__CatalystGen == MY_GEN end

local IS_MOBILE = UserInputService.TouchEnabled and not UserInputService.MouseEnabled

local Theme = {
    Window  = Color3.fromRGB(18, 18, 21),
    Panel   = Color3.fromRGB(24, 24, 28),
    Header  = Color3.fromRGB(31, 31, 37),
    Element = Color3.fromRGB(35, 35, 41),
    Hover   = Color3.fromRGB(46, 46, 54),
    Stroke  = Color3.fromRGB(50, 50, 60),
    Text    = Color3.fromRGB(237, 237, 243),
    SubText = Color3.fromRGB(140, 140, 152),
    Accent  = Color3.fromRGB(255, 42, 74),
}
_Catalyst.Theme = Theme

local AccentObjects   = {}
local AccentListeners = {}
local function regAccent(obj, prop)
    AccentObjects[#AccentObjects + 1] = { obj = obj, prop = prop }
    obj[prop] = Theme.Accent
    return obj
end
-- returns a function that removes the listener again
local function onAccent(fn)
    AccentListeners[fn] = true
    return function() AccentListeners[fn] = nil end
end
local function setAccent(c)
    Theme.Accent = c
    for i = #AccentObjects, 1, -1 do
        local e = AccentObjects[i]
        if e.obj and e.obj.Parent then
            pcall(function() e.obj[e.prop] = c end)
        elseif not e.obj or not e.obj.Parent then
            -- destroyed / removed object, drop the entry
            table.remove(AccentObjects, i)
        end
    end
    for fn in pairs(AccentListeners) do
        pcall(fn, c)
    end
end

local function corner(o, r)
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, r or 6)
    c.Parent = o
    return c
end
local function stroke(o, col, th, tr)
    local s = Instance.new("UIStroke")
    s.Color = col or Theme.Stroke
    s.Thickness = th or 1
    s.Transparency = tr or 0
    s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    s.Parent = o
    return s
end
local function tween(o, t, props, st, dir)
    local tw = TweenService:Create(
        o,
        TweenInfo.new(t or 0.2, st or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out),
        props
    )
    tw:Play()
    return tw
end
local function pad(o, all)
    local p = Instance.new("UIPadding")
    p.PaddingTop    = UDim.new(0, all)
    p.PaddingBottom = UDim.new(0, all)
    p.PaddingLeft   = UDim.new(0, all)
    p.PaddingRight  = UDim.new(0, all)
    p.Parent = o
    return p
end

-- returns a cleanup function that disconnects everything
local function bindDrag(target, onMove)
    local dragging = false
    local conns = {}
    conns[#conns + 1] = target.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1
        or i.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            onMove(i.Position)
        end
    end)
    conns[#conns + 1] = target.InputEnded:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1
        or i.UserInputType == Enum.UserInputType.Touch then
            dragging = false
        end
    end)
    conns[#conns + 1] = UserInputService.InputChanged:Connect(function(i)
        if not alive() then return end
        if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement
        or i.UserInputType == Enum.UserInputType.Touch) then
            onMove(i.Position)
        end
    end)
    return function()
        dragging = false
        for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
    end
end

local function roundTo(n, d)
    local m = 10 ^ (d or 0)
    return math.floor(n * m + 0.5) / m
end

local FileSystem = {}
do
    local hasIO = (typeof(writefile) == "function")
        and (typeof(readfile) == "function")
        and (typeof(isfile) == "function")
    local mem = {}
    function FileSystem.write(path, data)
        if hasIO then pcall(writefile, path, data) else mem[path] = data end
    end
    function FileSystem.read(path)
        if hasIO then
            local r
            pcall(function() r = readfile(path) end)
            return r
        else
            return mem[path]
        end
    end
    function FileSystem.exists(path)
        if hasIO then
            local r = false
            pcall(function() r = isfile(path) end)
            return r
        else
            return mem[path] ~= nil
        end
    end
    function FileSystem.delete(path)
        if hasIO and typeof(delfile) == "function" then
            pcall(delfile, path)
        else
            mem[path] = nil
        end
    end
    function FileSystem.list(folder)
        local out = {}
        if hasIO and typeof(listfiles) == "function" then
            local files
            pcall(function() files = listfiles(folder) end)
            if files then for _, f in ipairs(files) do out[#out + 1] = f end end
        else
            for k in pairs(mem) do out[#out + 1] = k end
        end
        return out
    end
    function FileSystem.makeFolder(folder)
        if hasIO and typeof(makefolder) == "function" then
            pcall(function()
                if not (typeof(isfolder) == "function" and isfolder(folder)) then
                    makefolder(folder)
                end
            end)
        end
    end
    FileSystem.hasIO = hasIO
end

local GUI_NAME = "_CatalystLib"

local function destroyOldGui()
    local parents = {}
    pcall(function() local h = gethui() if h then parents[#parents + 1] = h end end)
    pcall(function() parents[#parents + 1] = game:GetService("CoreGui") end)
    pcall(function()
        local pg = LocalPlayer:FindFirstChildOfClass("PlayerGui")
        if pg then parents[#parents + 1] = pg end
    end)
    for _, par in ipairs(parents) do
        for _, ch in ipairs(par:GetChildren()) do
            if ch.Name == GUI_NAME then
                pcall(function() ch:Destroy() end)
            end
        end
    end
end
destroyOldGui()

local function getGuiParent()
    local ok, hui = pcall(function() return gethui() end)
    if ok and hui then return hui end
    local ok2, cg = pcall(function() return game:GetService("CoreGui") end)
    if ok2 and cg then return cg end
    return LocalPlayer:WaitForChild("PlayerGui")
end

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = GUI_NAME
ScreenGui.ResetOnSpawn = false
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ScreenGui.IgnoreGuiInset = true
pcall(function() ScreenGui.Parent = getGuiParent() end)
if not ScreenGui.Parent then
    ScreenGui.Parent = LocalPlayer:WaitForChild("PlayerGui")
end

taskLib.spawn(function()
    while alive() do
        _Catalyst.RainbowColorValue = (_Catalyst.RainbowColorValue + 1 / 255) % 1
        _Catalyst.HueSelectionPosition = (_Catalyst.HueSelectionPosition + 1) % 80
        taskLib.wait()
    end
end)

local function serialize(v)
    if typeof(v) == "Color3" then
        return { __c3 = { v.R, v.G, v.B } }
    end
    return v
end
local function deserialize(v)
    if type(v) == "table" and v.__c3 then
        return Color3.new(v.__c3[1], v.__c3[2], v.__c3[3])
    end
    return v
end

local METHOD_COLORS = {
    GET    = Color3.fromRGB(90, 170, 255),
    POST   = Color3.fromRGB(255, 170, 60),
    PUT    = Color3.fromRGB(170, 120, 255),
    PATCH  = Color3.fromRGB(80, 210, 160),
    DELETE = Color3.fromRGB(255, 80, 90),
}
local GOOD_COLOR = Color3.fromRGB(90, 200, 120)
local BAD_COLOR  = Color3.fromRGB(255, 80, 90)
local WARN_COLOR = Color3.fromRGB(255, 170, 60)
local BUTTON_PRESETS = {
    Allow   = GOOD_COLOR,
    Approve = GOOD_COLOR,
    Good    = GOOD_COLOR,
    Success = GOOD_COLOR,
    Block   = BAD_COLOR,
    Deny    = BAD_COLOR,
    Bad     = BAD_COLOR,
    Danger  = BAD_COLOR,
    Warn    = WARN_COLOR,
    Warning = WARN_COLOR,
}

local function resolveButtonColor(v)
    if typeof(v) == "Color3" then return v end
    if type(v) == "string" then return BUTTON_PRESETS[v] end
    return nil
end
local BODY_LIMIT = 6000

local function hexOf(c)
    return string.format("#%02x%02x%02x",
        math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5))
end

local function xmlEscape(s)
    return (tostring(s):gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"):gsub('"', "&quot;"):gsub("'", "&apos;"))
end

local function urlDecode(s)
    s = s:gsub("%+", " ")
    return (s:gsub("%%(%x%x)", function(h) return string.char(tonumber(h, 16)) end))
end

local function parseQuery(q)
    local out = {}
    if not q or q == "" then return out end
    for pair in q:gmatch("[^&]+") do
        local k, v = pair:match("^([^=]*)=?(.*)$")
        out[#out + 1] = { urlDecode(k), urlDecode(v) }
    end
    return out
end

local function parseUrl(url)
    local scheme, rest = url:match("^(%a[%w+.-]*)://(.*)$")
    if not scheme then
        return { scheme = "", host = url, path = "", query = "" }
    end
    local authority, tail = rest:match("^([^/?#]*)(.*)$")
    local host = authority:gsub("^.*@", "")
    local path, query = tail:match("^([^?#]*)%??([^#]*)")
    return { scheme = scheme:lower(), host = host, path = path or "", query = query or "" }
end

local function middleTrunc(s, max)
    if #s <= max then return s end
    local keep = max - 3
    local head = math.ceil(keep * 0.6)
    return s:sub(1, head) .. "..." .. s:sub(-(keep - head))
end

local function formatSize(n)
    if n < 1024 then return n .. " B" end
    if n < 1048576 then return string.format("%.1f KB", n / 1024) end
    return string.format("%.1f MB", n / 1048576)
end

local function jsonQuote(s)
    return '"' .. s:gsub('[%c"\\]', function(c)
        if c == '"' then return '\\"' end
        if c == "\\" then return "\\\\" end
        if c == "\n" then return "\\n" end
        if c == "\r" then return "\\r" end
        if c == "\t" then return "\\t" end
        return string.format("\\u%04x", c:byte())
    end) .. '"'
end

local function prettyJson(v, indent)
    indent = indent or ""
    local t = type(v)
    if t == "table" then
        local inner = indent .. "  "
        local parts = {}
        if next(v) == nil then return "{}" end
        if #v > 0 then
            for _, x in ipairs(v) do
                parts[#parts + 1] = inner .. prettyJson(x, inner)
            end
            return "[\n" .. table.concat(parts, ",\n") .. "\n" .. indent .. "]"
        end
        local keys = {}
        for k in pairs(v) do keys[#keys + 1] = k end
        table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
        for _, k in ipairs(keys) do
            parts[#parts + 1] = inner .. jsonQuote(tostring(k)) .. ": " .. prettyJson(v[k], inner)
        end
        return "{\n" .. table.concat(parts, ",\n") .. "\n" .. indent .. "}"
    elseif t == "string" then
        return jsonQuote(v)
    end
    return tostring(v)
end

local function copyText(text)
    return pcall(setclipboard or setrbxclipboard or toclipboard or function() error() end, text)
end

local function applyBadge(card, current, value)
    if current then pcall(function() current:Destroy() end) end
    if value == nil or value == false then return nil end
    local color
    if typeof(value) == "Color3" then
        color = value
    elseif type(value) == "string" and value:sub(1, 1) == "#" then
        local ok, c = pcall(Color3.fromHex, value)
        if ok then color = c end
    end
    local obj
    if color then
        obj = Instance.new("Frame")
        obj.Size = UDim2.fromOffset(10, 10)
        obj.BackgroundColor3 = color
        obj.BorderSizePixel = 0
        corner(obj, 5)
    else
        local image = value
        if type(image) == "number" or (type(image) == "string" and image:match("^%d+$")) then
            image = "rbxassetid://" .. image
        end
        obj = Instance.new("ImageLabel")
        obj.Size = UDim2.fromOffset(12, 12)
        obj.BackgroundTransparency = 1
        obj.Image = tostring(image)
    end
    obj.Name = "Badge"
    obj.Position = UDim2.fromOffset(2, 2)
    obj.ZIndex = 5
    obj.Parent = card
    return obj
end

local function makeAPI(scroll, backwards: boolean?)
    local layout = Instance.new("UIListLayout")
    layout.SortOrder = Enum.SortOrder.LayoutOrder
    layout.Padding   = UDim.new(0, 8)
    layout.Parent    = scroll

    local p = Instance.new("UIPadding")
    p.PaddingTop = UDim.new(0, 6)
    p.PaddingLeft = UDim.new(0, 6)
    p.PaddingRight = UDim.new(0, 8)
    p.PaddingBottom = UDim.new(0, 10)
    p.Parent = scroll

    scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
    scroll.CanvasSize = UDim2.new(0, 0, 0, 0)

    local order = 0
    local nextOrder;
    if backwards then
        order = 2147483647;
        nextOrder = function(a) order = order - 1; return order end
    else
        nextOrder = function(a) order = order + 1; return order end
    end

    local currentSection = nil
    local allHandles = {}
    local lastCard = nil

    local function track(obj)
        if currentSection then
            table.insert(currentSection.members, obj)
            obj.Visible = not currentSection.collapsed
        end
    end

    -- Creates a deletion handle for an element.
    --   obj      : the root GuiObject of the element
    --   flags    : list of flag names owned by the element (removed from Config/Flags on delete)
    --   noSection: true for section headers (they are not members of a section)
    local function register(obj, flags, noSection)
        local sec = (not noSection) and currentSection or nil
        local deleted = false
        local cleanups = {}
        local handle = {}

        function handle.cleanup(fn)
            cleanups[#cleanups + 1] = fn
            return fn
        end
        function handle.conn(c)
            cleanups[#cleanups + 1] = function() c:Disconnect() end
            return c
        end
        function handle.delete()
            if deleted then return end
            deleted = true
            for _, fn in ipairs(cleanups) do pcall(fn) end
            if sec then
                for i, m in ipairs(sec.members) do
                    if m == obj then table.remove(sec.members, i) break end
                end
                for i, h in ipairs(sec.handles) do
                    if h == handle then table.remove(sec.handles, i) break end
                end
            end
            for i, h in ipairs(allHandles) do
                if h == handle then table.remove(allHandles, i) break end
            end
            if flags then
                for _, fl in ipairs(flags) do
                    _Catalyst.Config[fl] = nil
                    _Catalyst.Flags[fl] = nil
                end
            end
            pcall(function() obj:Destroy() end)
        end

        allHandles[#allHandles + 1] = handle
        if sec then sec.handles[#sec.handles + 1] = handle end
        return handle
    end

    local function newCard(h)
        local f = Instance.new("Frame")
        f.Size = UDim2.new(1, 0, 0, h)
        f.BackgroundColor3 = Theme.Element
        f.BorderSizePixel = 0
        f.LayoutOrder = nextOrder()
        f.Parent = scroll
        corner(f, 6)
        track(f)
        lastCard = f
        return f
    end

    local function makeTitle(card, text, yOff, widthOffset)
        local t = Instance.new("TextLabel")
        t.BackgroundTransparency = 1
        t.Position = UDim2.new(0, 12, 0, yOff)
        t.Size = UDim2.new(1, widthOffset, 0, 18)
        t.Font = Enum.Font.GothamMedium
        t.Text = text
        t.TextColor3 = Theme.Text
        t.TextSize = 14
        t.TextXAlignment = Enum.TextXAlignment.Left
        t.TextTruncate = Enum.TextTruncate.AtEnd
        t.Parent = card
        return t
    end

    local function makeDesc(card, text, yOff)
        local d = Instance.new("TextLabel")
        d.BackgroundTransparency = 1
        d.Position = UDim2.new(0, 12, 0, yOff)
        d.Size = UDim2.new(1, -24, 0, 28)
        d.Font = Enum.Font.Gotham
        d.Text = text
        d.TextColor3 = Theme.SubText
        d.TextSize = 12
        d.TextWrapped = true
        d.RichText = true;
        --d.TextTruncate = Enum.TextTruncate.AtEnd
        d.TextXAlignment = Enum.TextXAlignment.Left
        d.TextYAlignment = Enum.TextYAlignment.Top
        d.Parent = card
        return d
    end

    local function hitOverlay(card, height)
        local b = Instance.new("TextButton")
        b.Name = "Hit"
        b.BackgroundTransparency = 1
        b.Size = height and UDim2.new(1, 0, 0, height) or UDim2.new(1, 0, 1, 0)
        b.Text = ""
        b.AutoButtonColor = false
        b.ZIndex = 2
        b.Parent = card
        b.MouseEnter:Connect(function()
            tween(card, 0.15, { BackgroundColor3 = Theme.Hover })
        end)
        b.MouseLeave:Connect(function()
            tween(card, 0.15, { BackgroundColor3 = Theme.Element })
        end)
        return b
    end

    local function keyName(k)
        if typeof(k) == "EnumItem" then return k.Name end
        if type(k) == "string" then return k end
        return "None"
    end

    local function flagList(flag, withKey)
        if not flag then return nil end
        if withKey then return { flag, flag .. "Key" } end
        return { flag }
    end

    local api = {}

    -- Removes every element created through this api
    function api:Clear()
        local copy = {}
        for i, h in ipairs(allHandles) do copy[i] = h end
        for _, h in ipairs(copy) do h.delete() end
        currentSection = nil
    end

    function api:Section(text)
        local sec = { members = {}, handles = {}, collapsed = false }
        local f = Instance.new("Frame")
        f.Size = UDim2.new(1, 0, 0, 28)
        f.BackgroundColor3 = Theme.Panel
        f.BorderSizePixel = 0
        f.LayoutOrder = nextOrder()
        f.Parent = scroll
        corner(f, 6)

        local bar = Instance.new("Frame")
        bar.Size = UDim2.new(0, 3, 0, 14)
        bar.Position = UDim2.new(0, 8, 0.5, -7)
        bar.BorderSizePixel = 0
        bar.Parent = f
        corner(bar, 2)
        regAccent(bar, "BackgroundColor3")

        local l = Instance.new("TextLabel")
        l.BackgroundTransparency = 1
        l.Position = UDim2.new(0, 20, 0, 0)
        l.Size = UDim2.new(1, -52, 1, 0)
        l.Font = Enum.Font.GothamBold
        l.Text = string.upper(text)
        l.TextColor3 = Theme.Text
        l.TextSize = 12
        l.TextXAlignment = Enum.TextXAlignment.Left
        l.TextTruncate = Enum.TextTruncate.AtEnd
        l.Parent = f

        local chev = Instance.new("TextLabel")
        chev.BackgroundTransparency = 1
        chev.AnchorPoint = Vector2.new(1, 0.5)
        chev.Position = UDim2.new(1, -12, 0.5, 0)
        chev.Size = UDim2.new(0, 16, 0, 16)
        chev.Font = Enum.Font.GothamBold
        chev.Text = ">"
        chev.Rotation = 90
        chev.TextColor3 = Theme.SubText
        chev.TextSize = 13
        chev.Parent = f

        local btn = Instance.new("TextButton")
        btn.BackgroundTransparency = 1
        btn.Size = UDim2.new(1, 0, 1, 0)
        btn.Text = ""
        btn.AutoButtonColor = false
        btn.ZIndex = 2
        btn.Parent = f

        local function setCollapsed(v)
            sec.collapsed = v
            for _, m in ipairs(sec.members) do
                if m and m.Parent then m.Visible = not v end
            end
            tween(chev, 0.2, { Rotation = v and 0 or 90 })
        end
        btn.MouseButton1Click:Connect(function()
            setCollapsed(not sec.collapsed)
        end)

        local handle = register(f, nil, true)

        currentSection = sec
        return {
            Collapse = function() setCollapsed(true) end,
            Expand   = function() setCollapsed(false) end,
            Toggle   = function() setCollapsed(not sec.collapsed) end,
            -- Deletes the section header AND every element inside it
            Delete   = function()
                local copy = {}
                for i, h in ipairs(sec.handles) do copy[i] = h end
                for _, h in ipairs(copy) do h.delete() end
                if currentSection == sec then currentSection = nil end
                handle.delete()
            end,
        }
    end

    function api:Label(text)
        local card = newCard(34)
        card.BackgroundColor3 = Theme.Panel
        local l = Instance.new("TextLabel")
        l.BackgroundTransparency = 1
        l.Position = UDim2.new(0, 8, 0, 0)
        l.Size = UDim2.new(1, -24, 1, 0)
        l.Font = Enum.Font.Gotham
        l.Text = text
        l.TextColor3 = Theme.SubText
        l.TextSize = 14
        l.TextWrapped = true
        l.RichText = true;
        l.TextXAlignment = Enum.TextXAlignment.Left
        l.Parent = card

        -- grow the card to fit the wrapped text instead of clipping it
        local function resize()
            local h = math.max(34, math.ceil(l.TextBounds.Y) + 16)
            card.Size = UDim2.new(1, 0, 0, h)
        end
        l:GetPropertyChangedSignal("TextBounds"):Connect(resize)
        l:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize)
        resize()

        local handle = register(card)
        return {
            Set = function(t) l.Text = t resize() end,
            Delete = function() handle.delete() end,
        }
    end

    function api:Line()
        local f = Instance.new("Frame")
        f.Size = UDim2.new(1, 0, 0, 1)
        f.BackgroundColor3 = Theme.Stroke
        f.BorderSizePixel = 0
        f.LayoutOrder = nextOrder()
        f.Parent = scroll
        track(f)
        local handle = register(f)
        return { Delete = function() handle.delete() end }
    end

    function api:Button(text, desc, callback)
        callback = callback or function() end
        local hasDesc = desc and desc ~= ""
        local card = newCard(hasDesc and 62 or 38)
        local title = makeTitle(card, text, hasDesc and 8 or 0, -52)
        if not hasDesc then title.Size = UDim2.new(1, -52, 1, 0) end
        if hasDesc then makeDesc(card, desc, 27) end

        local arrow = Instance.new("TextLabel")
        arrow.BackgroundTransparency = 1
        arrow.AnchorPoint = Vector2.new(1, 0.5)
        arrow.Position = hasDesc and UDim2.new(1, -14, 0, 18) or UDim2.new(1, -14, 0.5, 0)
        arrow.Size = UDim2.new(0, 20, 0, 20)
        arrow.Font = Enum.Font.GothamBold
        arrow.Text = ">"
        arrow.TextColor3 = Theme.SubText
        arrow.TextSize = 14
        arrow.Parent = card

        hitOverlay(card).MouseButton1Click:Connect(function()
            tween(card, 0.08, { BackgroundColor3 = Theme.Accent })
            taskLib.spawn(function()
                taskLib.wait(0.12)
                if card.Parent then
                    tween(card, 0.2, { BackgroundColor3 = Theme.Element })
                end
            end)
            pcall(callback)
        end)

        local handle = register(card)
        return { Delete = function() handle.delete() end }
    end

    function api:StyledButton(text, desc, callback, style)
        callback = callback or function() end
        local color = resolveButtonColor(style)

        local hasDesc = desc and desc ~= ""
        local card = newCard(hasDesc and 62 or 38)
        local title = makeTitle(card, text, hasDesc and 8 or 0, -52)
        if not hasDesc then title.Size = UDim2.new(1, -52, 1, 0) end
        if hasDesc then makeDesc(card, desc, 27) end

        local cardStroke
        if color then
            title.TextColor3 = color
            cardStroke = stroke(card, color, 1, 0.6)
        end

        local arrow = Instance.new("TextLabel")
        arrow.BackgroundTransparency = 1
        arrow.AnchorPoint = Vector2.new(1, 0.5)
        arrow.Position = hasDesc and UDim2.new(1, -14, 0, 18) or UDim2.new(1, -14, 0.5, 0)
        arrow.Size = UDim2.new(0, 20, 0, 20)
        arrow.Font = Enum.Font.GothamBold
        arrow.Text = ">"
        arrow.TextColor3 = color or Theme.SubText
        arrow.TextSize = 14
        arrow.Parent = card

        local flashColor = color or Theme.Accent
        hitOverlay(card).MouseButton1Click:Connect(function()
            tween(card, 0.08, { BackgroundColor3 = flashColor })
            taskLib.spawn(function()
                taskLib.wait(0.12)
                if card.Parent then
                    tween(card, 0.2, { BackgroundColor3 = Theme.Element })
                end
            end)
            pcall(callback)
        end)

        local handle = register(card)
        return {
            Delete = function() handle.delete() end,
            SetColor = function(v)
                color = resolveButtonColor(v)
                title.TextColor3 = color or Theme.Text
                arrow.TextColor3 = color or Theme.SubText
                if cardStroke then
                    cardStroke.Color = color or Theme.Stroke
                elseif color then
                    cardStroke = stroke(card, color, 1, 0.6)
                end
            end,
        }
    end

    function api:Toggle(text, desc, default, callback, flag, opts)
        callback = callback or function() end
        opts = opts or {}
        local hasDesc = desc and desc ~= ""
        local kbKey = opts.Keybind and keyName(opts.Keybind) or nil
        local hasKb = kbKey ~= nil
        local card = newCard(hasDesc and 62 or 38)
        local handle = register(card, flagList(flag, hasKb))
        local titleReserve = kbKey and -120 or -64
        local title = makeTitle(card, text, hasDesc and 8 or 0, titleReserve)
        if not hasDesc then title.Size = UDim2.new(1, titleReserve, 1, 0) end
        if hasDesc then makeDesc(card, desc, 27) end

        local cY = hasDesc and { 0, 18 } or { 0.5, 0 }

        local pill = Instance.new("Frame")
        pill.AnchorPoint = Vector2.new(1, 0.5)
        pill.Position = UDim2.new(1, -14, cY[1], cY[2])
        pill.Size = UDim2.new(0, 40, 0, 20)
        pill.BackgroundColor3 = Theme.Stroke
        pill.BorderSizePixel = 0
        pill.Parent = card
        corner(pill, 10)

        local knob = Instance.new("Frame")
        knob.Position = UDim2.new(.5, 0, .5, 0)
        knob.AnchorPoint = Vector2.new(.5, .5)
        knob.Size = UDim2.new(0, 16, 0, 16)
        knob.BackgroundColor3 = Theme.Text
        knob.BorderSizePixel = 0
        knob.Parent = pill
        corner(knob, 8)

        local state = default and true or false
        local function apply(v, fire)
            state = v and true or false
            tween(knob, 0.18, { Position = UDim2.new(state and 1 or 0, state and -18 or 2, 0.5, 0) })
            tween(pill, 0.18, { BackgroundColor3 = state and Theme.Accent or Theme.Stroke })
            if flag then _Catalyst.Flags[flag] = state end
            if fire then pcall(callback, state) end
        end
        handle.cleanup(onAccent(function(c)
            if state then pill.BackgroundColor3 = c end
        end))

        hitOverlay(card).MouseButton1Click:Connect(function()
            apply(not state, true)
        end)

        if kbKey then
            local chip = Instance.new("Frame")
            chip.AnchorPoint = Vector2.new(1, 0.5)
            chip.Position = UDim2.new(1, -62, cY[1], cY[2])
            chip.Size = UDim2.new(0, 48, 0, 22)
            chip.BackgroundColor3 = Theme.Panel
            chip.BorderSizePixel = 0
            chip.Parent = card
            corner(chip, 4)
            stroke(chip, Theme.Stroke, 1, 0)

            local chipLbl = Instance.new("TextLabel")
            chipLbl.BackgroundTransparency = 1
            chipLbl.Size = UDim2.new(1, -6, 1, 0)
            chipLbl.Position = UDim2.new(.5, 0, .5, 0)
            chipLbl.Font = Enum.Font.GothamMedium
            chipLbl.Text = kbKey
            chipLbl.TextColor3 = Theme.SubText
            chipLbl.TextSize = 14
            chipLbl.TextTruncate = Enum.TextTruncate.AtEnd
            chipLbl.Parent = chip

            local chipBtn = Instance.new("TextButton")
            chipBtn.BackgroundTransparency = 1
            chipBtn.Size = UDim2.new(1, 0, 1, 0)
            chipBtn.Text = ""
            chipBtn.AutoButtonColor = false
            chipBtn.ZIndex = 3
            chipBtn.Parent = chip

            local kbListening = false
            local function setKbKey(k)
                kbKey = keyName(k)
                chipLbl.Text = kbKey
                chipLbl.TextColor3 = Theme.SubText
                if flag then _Catalyst.Flags[flag .. "Key"] = kbKey end
            end

            chipBtn.MouseButton1Click:Connect(function()
                if kbListening then return end
                kbListening = true
                chipLbl.Text = "..."
                chipLbl.TextColor3 = Theme.Accent
                local conn
                conn = UserInputService.InputBegan:Connect(function(i)
                    if i.UserInputType == Enum.UserInputType.Keyboard then
                        setKbKey(i.KeyCode)
                        kbListening = false
                        conn:Disconnect()
                    end
                end)
                handle.cleanup(function() conn:Disconnect() end)
            end)

            handle.conn(UserInputService.InputBegan:Connect(function(i, gpe)
                if not alive() then return end
                if gpe or kbListening then return end
                if i.KeyCode ~= Enum.KeyCode.Unknown and kbKey and i.KeyCode.Name == kbKey then
                    apply(not state, true)
                end
            end))

            if flag then
                _Catalyst.Config[flag .. "Key"] = {
                    Get = function() return kbKey end,
                    Set = function(k) setKbKey(k) end,
                    Default = kbKey,
                }
                _Catalyst.Flags[flag .. "Key"] = kbKey
            end
        end

        apply(state, false)
        if flag then
            _Catalyst.Config[flag] = { Get = function() return state end,
                                       Set = function(v) apply(v, true) end,
                                       Default = state }
            _Catalyst.Flags[flag] = state
        end
        if state then pcall(callback, true) end
        return {
            Set = function(v) apply(v, true) end,
            Get = function() return state end,
            Delete = function() handle.delete() end,
        }
    end

    function api:Slider(text, desc, min, max, default, callback, flag, opts)
        min, max = min or 0, max or 100
        default = math.clamp(default or min, min, max)
        callback = callback or function() end
        opts = opts or {}
        local decimals = opts.Decimals or 0
        local prefix   = opts.Prefix or ""
        local suffix   = opts.Suffix or ""
        local hasDesc  = desc and desc ~= ""
        local card = newCard(hasDesc and 84 or 52)
        local handle = register(card, flagList(flag))

        local function fmt(n)
            local v
            if decimals > 0 then
                v = string.format("%." .. decimals .. "f", n)
            else
                v = tostring(math.floor(n + 0.5))
            end
            return prefix .. v .. suffix
        end

        local title = makeTitle(card, text, 8, -104)

        local valLbl = Instance.new("TextLabel")
        valLbl.BackgroundTransparency = 1
        valLbl.AnchorPoint = Vector2.new(1, 0)
        valLbl.Position = UDim2.new(1, -14, 0, 8)
        valLbl.Size = UDim2.new(0, 88, 0, 18)
        valLbl.Font = Enum.Font.GothamBold
        valLbl.Text = fmt(default)
        valLbl.TextColor3 = Theme.Text
        valLbl.TextSize = 13
        valLbl.TextXAlignment = Enum.TextXAlignment.Right
        valLbl.TextTruncate = Enum.TextTruncate.AtEnd
        valLbl.Parent = card

        if hasDesc then makeDesc(card, desc, 27) end

        local track = Instance.new("Frame")
        track.AnchorPoint = Vector2.new(0, 1)
        track.Position = UDim2.new(0, 12, 1, -13)
        track.Size = UDim2.new(1, -24, 0, 5)
        track.BackgroundColor3 = Theme.Stroke
        track.BorderSizePixel = 0
        track.Parent = card
        corner(track, 3)

        local fill = Instance.new("Frame")
        fill.Size = UDim2.new(0, 0, 1, 0)
        fill.BorderSizePixel = 0
        fill.Parent = track
        corner(fill, 3)
        regAccent(fill, "BackgroundColor3")

        local knob = Instance.new("Frame")
        knob.AnchorPoint = Vector2.new(0.5, 0.5)
        knob.Position = UDim2.new(0, 0, 0.5, 0)
        knob.Size = UDim2.new(0, 13, 0, 13)
        knob.BackgroundColor3 = Theme.Text
        knob.BorderSizePixel = 0
        knob.ZIndex = 3
        knob.Parent = track
        corner(knob, 7)

        local value = default
        local function setAlpha(a, fire)
            a = math.clamp(a, 0, 1)
            value = roundTo(min + a * (max - min), decimals)
            fill.Size = UDim2.new(a, 0, 1, 0)
            knob.Position = UDim2.new(a, 0, 0.5, 0)
            valLbl.Text = fmt(value)
            if flag then _Catalyst.Flags[flag] = value end
            if fire then pcall(callback, value) end
        end
        local function setValue(v, fire)
            v = math.clamp(v, min, max)
            setAlpha((v - min) / (max - min), fire)
        end

        handle.cleanup(bindDrag(track, function(posV)
            local a = (posV.X - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1)
            setAlpha(a, true)
        end))

        setValue(default, false)
        if flag then
            _Catalyst.Config[flag] = { Get = function() return value end,
                                       Set = function(v) setValue(v, true) end,
                                       Default = default }
            _Catalyst.Flags[flag] = value
        end
        pcall(callback, value)
        return {
            Set = function(v) setValue(v, true) end,
            Get = function() return value end,
            Delete = function() handle.delete() end,
        }
    end

    function api:Dropdown(text, list, callback, flag, default)
        list = list or {}
        callback = callback or function() end
        local card = newCard(38)
        card.ClipsDescendants = true
        local handle = register(card, flagList(flag))

        local title = Instance.new("TextLabel")
        title.BackgroundTransparency = 1
        title.Position = UDim2.new(0, 12, 0, 0)
        title.Size = UDim2.new(1, -122, 0, 38)
        title.Font = Enum.Font.GothamMedium
        title.Text = text
        title.TextColor3 = Theme.Text
        title.TextSize = 14
        title.TextXAlignment = Enum.TextXAlignment.Left
        title.TextTruncate = Enum.TextTruncate.AtEnd
        title.Parent = card

        local sel = Instance.new("TextLabel")
        sel.BackgroundTransparency = 1
        sel.AnchorPoint = Vector2.new(1, 0)
        sel.Position = UDim2.new(1, -34, 0, 0)
        sel.Size = UDim2.new(0, 86, 0, 38)
        sel.Font = Enum.Font.Gotham
        sel.Text = default or "Select..."
        sel.TextColor3 = Theme.SubText
        sel.TextSize = 13
        sel.TextXAlignment = Enum.TextXAlignment.Right
        sel.TextTruncate = Enum.TextTruncate.AtEnd
        sel.Parent = card

        local arrow = Instance.new("TextLabel")
        arrow.BackgroundTransparency = 1
        arrow.AnchorPoint = Vector2.new(1, 0)
        arrow.Position = UDim2.new(1, -14, 0, 0)
        arrow.Size = UDim2.new(0, 16, 0, 38)
        arrow.Font = Enum.Font.GothamBold
        arrow.Text = "v"
        arrow.TextColor3 = Theme.SubText
        arrow.TextSize = 12
        arrow.Parent = card

        local holder = Instance.new("ScrollingFrame")
        holder.Position = UDim2.new(0, 8, 0, 40)
        holder.Size = UDim2.new(1, -16, 1, -46)
        holder.BackgroundTransparency = 1
        holder.BorderSizePixel = 0
        holder.ScrollBarThickness = 3
        holder.AutomaticCanvasSize = Enum.AutomaticSize.Y
        holder.CanvasSize = UDim2.new(0, 0, 0, 0)
        holder.Parent = card
        regAccent(holder, "ScrollBarImageColor3")
        local hLayout = Instance.new("UIListLayout")
        hLayout.SortOrder = Enum.SortOrder.LayoutOrder
        hLayout.Padding = UDim.new(0, 3)
        hLayout.Parent = holder

        local items = {}
        local open = false
        local selected = default

        local function sizeCard()
            if open then
                local n = math.min(#items, 5)
                card.Size = UDim2.new(1, 0, 0, 44 + n * 28)
            else
                card.Size = UDim2.new(1, 0, 0, 38)
            end
        end
        local function toggle()
            open = not open
            tween(arrow, 0.2, { Rotation = open and 180 or 0 })
            sizeCard()
        end
        local function choose(v, fire)
            selected = v
            sel.Text = tostring(v)
            sel.TextColor3 = Theme.Text
            if flag then _Catalyst.Flags[flag] = v end
            if fire then pcall(callback, v) end
            if open then toggle() end
        end
        local function addItem(v)
            local it = Instance.new("TextButton")
            it.Size = UDim2.new(1, 0, 0, 25)
            it.BackgroundColor3 = Theme.Panel
            it.AutoButtonColor = false
            it.Font = Enum.Font.Gotham
            it.Text = tostring(v)
            it.TextColor3 = Theme.SubText
            it.TextSize = 13
            it.TextTruncate = Enum.TextTruncate.AtEnd
            it.Parent = holder
            corner(it, 4)
            it.MouseEnter:Connect(function()
                tween(it, 0.12, { BackgroundColor3 = Theme.Hover, TextColor3 = Theme.Text })
            end)
            it.MouseLeave:Connect(function()
                tween(it, 0.12, { BackgroundColor3 = Theme.Panel, TextColor3 = Theme.SubText })
            end)
            it.MouseButton1Click:Connect(function() choose(v, true) end)
            items[#items + 1] = it
        end

        for _, v in ipairs(list) do addItem(v) end
        hitOverlay(card, 38).MouseButton1Click:Connect(toggle)

        if default then choose(default, false) end
        if flag then
            _Catalyst.Config[flag] = { Get = function() return selected end,
                                       Set = function(v) choose(v, true) end,
                                       Default = default }
            _Catalyst.Flags[flag] = selected
        end

        return {
            Get = function() return selected end,
            Set = function(v) choose(v, true) end,
            Add = function(v) addItem(v) if open then sizeCard() end end,
            Refresh = function(newList)
                for _, it in ipairs(items) do it:Destroy() end
                items = {}
                for _, v in ipairs(newList or {}) do addItem(v) end
                sizeCard()
            end,
            Delete = function() handle.delete() end,
        }
    end

    function api:Colorpicker(text, default, callback, flag)
        default = default or Theme.Accent
        callback = callback or function() end
        local card = newCard(38)
        card.ClipsDescendants = true
        local handle = register(card, flagList(flag))
        local title = makeTitle(card, text, 0, -64)
        title.Size = UDim2.new(1, -64, 0, 38)

        local swatch = Instance.new("Frame")
        swatch.AnchorPoint = Vector2.new(1, 0.5)
        swatch.Position = UDim2.new(1, -14, 0, 19)
        swatch.Size = UDim2.new(0, 34, 0, 18)
        swatch.BackgroundColor3 = default
        swatch.BorderSizePixel = 0
        swatch.Parent = card
        corner(swatch, 4)
        stroke(swatch, Theme.Stroke, 1, 0)

        local h, s, v = Color3.toHSV(default)
        local rainbow = false
        handle.cleanup(function() rainbow = false end)

        local box = Instance.new("ImageLabel")
        box.Position = UDim2.new(0, 12, 0, 44)
        box.Size = UDim2.new(1, -24, 0, 100)
        box.BackgroundColor3 = Color3.fromHSV(h, 1, 1)
        box.BorderSizePixel = 0
        box.Image = "rbxassetid://4155801252"
        box.Parent = card
        corner(box, 4)
        local boxDot = Instance.new("Frame")
        boxDot.AnchorPoint = Vector2.new(0.5, 0.5)
        boxDot.Size = UDim2.new(0, 10, 0, 10)
        boxDot.BackgroundColor3 = Color3.new(1, 1, 1)
        boxDot.BorderSizePixel = 0
        boxDot.Parent = box
        corner(boxDot, 5)
        stroke(boxDot, Color3.new(0, 0, 0), 1, 0.3)

        local hue = Instance.new("Frame")
        hue.Position = UDim2.new(0, 12, 0, 150)
        hue.Size = UDim2.new(1, -24, 0, 14)
        hue.BorderSizePixel = 0
        hue.Parent = card
        corner(hue, 4)
        local hg = Instance.new("UIGradient")
        hg.Color = ColorSequence.new {
            ColorSequenceKeypoint.new(0.00, Color3.fromRGB(255, 0, 0)),
            ColorSequenceKeypoint.new(0.17, Color3.fromRGB(255, 255, 0)),
            ColorSequenceKeypoint.new(0.33, Color3.fromRGB(0, 255, 0)),
            ColorSequenceKeypoint.new(0.50, Color3.fromRGB(0, 255, 255)),
            ColorSequenceKeypoint.new(0.67, Color3.fromRGB(0, 0, 255)),
            ColorSequenceKeypoint.new(0.83, Color3.fromRGB(255, 0, 255)),
            ColorSequenceKeypoint.new(1.00, Color3.fromRGB(255, 0, 0)),
        }
        hg.Parent = hue
        local hueDot = Instance.new("Frame")
        hueDot.AnchorPoint = Vector2.new(0.5, 0.5)
        hueDot.Size = UDim2.new(0, 6, 1, 4)
        hueDot.BackgroundColor3 = Color3.new(1, 1, 1)
        hueDot.BorderSizePixel = 0
        hueDot.Parent = hue
        corner(hueDot, 3)
        stroke(hueDot, Color3.new(0, 0, 0), 1, 0.3)

        local rbRow = Instance.new("TextButton")
        rbRow.Position = UDim2.new(0, 12, 0, 172)
        rbRow.Size = UDim2.new(1, -24, 0, 22)
        rbRow.BackgroundTransparency = 1
        rbRow.Text = "Rainbow"
        rbRow.Font = Enum.Font.Gotham
        rbRow.TextColor3 = Theme.SubText
        rbRow.TextSize = 13
        rbRow.TextXAlignment = Enum.TextXAlignment.Left
        rbRow.AutoButtonColor = false
        rbRow.Parent = card
        local rbPill = Instance.new("Frame")
        rbPill.AnchorPoint = Vector2.new(1, 0.5)
        rbPill.Position = UDim2.new(1, 0, 0.5, 0)
        rbPill.Size = UDim2.new(0, 34, 0, 16)
        rbPill.BackgroundColor3 = Theme.Stroke
        rbPill.BorderSizePixel = 0
        rbPill.Parent = rbRow
        corner(rbPill, 8)
        local rbKnob = Instance.new("Frame")
        rbKnob.Position = UDim2.new(0, 2, 0.5, 0)
        rbKnob.AnchorPoint = Vector2.new(0, 0.5)
        rbKnob.Size = UDim2.new(0, 12, 0, 12)
        rbKnob.BackgroundColor3 = Theme.Text
        rbKnob.BorderSizePixel = 0
        rbKnob.Parent = rbPill
        corner(rbKnob, 6)

        local open = false
        local function sizeCard()
            card.Size = UDim2.new(1, 0, 0, open and 204 or 38)
        end
        local function apply(fire)
            local col = Color3.fromHSV(h, s, v)
            swatch.BackgroundColor3 = col
            box.BackgroundColor3 = Color3.fromHSV(h, 1, 1)
            boxDot.Position = UDim2.new(s, 0, 1 - v, 0)
            hueDot.Position = UDim2.new(h, 0, 0.5, 0)
            if flag then _Catalyst.Flags[flag] = col end
            if fire then pcall(callback, col) end
        end

        handle.cleanup(onAccent(function(c)
            if rainbow then rbPill.BackgroundColor3 = c end
        end))

        handle.cleanup(bindDrag(box, function(posV)
            if rainbow then return end
            local x = math.clamp((posV.X - box.AbsolutePosition.X) / math.max(box.AbsoluteSize.X, 1), 0, 1)
            local y = math.clamp((posV.Y - box.AbsolutePosition.Y) / math.max(box.AbsoluteSize.Y, 1), 0, 1)
            s, v = x, 1 - y
            apply(true)
        end))
        handle.cleanup(bindDrag(hue, function(posV)
            if rainbow then return end
            local x = math.clamp((posV.X - hue.AbsolutePosition.X) / math.max(hue.AbsoluteSize.X, 1), 0, 1)
            h = x
            apply(true)
        end))

        rbRow.MouseButton1Click:Connect(function()
            rainbow = not rainbow
            tween(rbPill, 0.18, { BackgroundColor3 = rainbow and Theme.Accent or Theme.Stroke })
            tween(rbKnob, 0.18, { Position = UDim2.new(rainbow and 1 or 0, rainbow and -14 or 2, 0.5, 0) })
            if rainbow then
                taskLib.spawn(function()
                    while rainbow and alive() and card.Parent do
                        h, s, v = _Catalyst.RainbowColorValue, 1, 1
                        apply(true)
                        taskLib.wait()
                    end
                end)
            end
        end)

        hitOverlay(card, 38).MouseButton1Click:Connect(function()
            open = not open
            sizeCard()
        end)

        apply(false)
        if flag then
            _Catalyst.Config[flag] = {
                Get = function() return Color3.fromHSV(h, s, v) end,
                Set = function(c) h, s, v = Color3.toHSV(c) apply(true) end,
                Default = default,
            }
            _Catalyst.Flags[flag] = default
        end
        pcall(callback, default)
        return {
            Get = function() return Color3.fromHSV(h, s, v) end,
            Set = function(c) h, s, v = Color3.toHSV(c) apply(true) end,
            Delete = function() handle.delete() end,
        }
    end

    function api:Bind(text, defaultKey, callback, flag, opts)
        callback = callback or function() end
        opts = opts or {}
        local mode = opts.Mode or "Press"
        local card = newCard(38)
        local handle = register(card, flagList(flag))
        local title = makeTitle(card, text, 0, -104)
        title.Size = UDim2.new(1, -104, 1, 0)

        local key = keyName(defaultKey)
        local bstate = false

        local modeLbl = Instance.new("TextLabel")
        modeLbl.BackgroundTransparency = 1
        modeLbl.AnchorPoint = Vector2.new(1, 0.5)
        modeLbl.Position = UDim2.new(1, -104, 0.5, 0)
        modeLbl.Size = UDim2.new(0, 50, 0, 16)
        modeLbl.Font = Enum.Font.Gotham
        modeLbl.Text = string.lower(mode)
        modeLbl.TextColor3 = Theme.SubText
        modeLbl.TextSize = 11
        modeLbl.TextXAlignment = Enum.TextXAlignment.Right
        modeLbl.Parent = card

        local box = Instance.new("Frame")
        box.AnchorPoint = Vector2.new(1, 0.5)
        box.Position = UDim2.new(1, -14, 0.5, 0)
        box.Size = UDim2.new(0, 84, 0, 24)
        box.BackgroundColor3 = Theme.Panel
        box.BorderSizePixel = 0
        box.Parent = card
        corner(box, 4)
        stroke(box, Theme.Stroke, 1, 0)
        local keyLbl = Instance.new("TextLabel")
        keyLbl.BackgroundTransparency = 1
        keyLbl.Size = UDim2.new(1, -8, 1, 0)
        keyLbl.Position = UDim2.new(0, 4, 0, 0)
        keyLbl.Font = Enum.Font.GothamMedium
        keyLbl.Text = key
        keyLbl.TextColor3 = Theme.SubText
        keyLbl.TextSize = 12
        keyLbl.TextTruncate = Enum.TextTruncate.AtEnd
        keyLbl.Parent = box

        local listening = false
        local function setKey(k)
            key = keyName(k)
            keyLbl.Text = key
            keyLbl.TextColor3 = Theme.SubText
            if flag then _Catalyst.Flags[flag] = key end
        end

        hitOverlay(card).MouseButton1Click:Connect(function()
            if listening then return end
            listening = true
            keyLbl.Text = "..."
            keyLbl.TextColor3 = Theme.Accent
            local conn
            conn = UserInputService.InputBegan:Connect(function(i)
                if i.UserInputType == Enum.UserInputType.Keyboard then
                    setKey(i.KeyCode)
                    listening = false
                    conn:Disconnect()
                end
            end)
            handle.cleanup(function() conn:Disconnect() end)
        end)

        handle.conn(UserInputService.InputBegan:Connect(function(i, gpe)
            if not alive() then return end
            if gpe or listening then return end
            if i.KeyCode ~= Enum.KeyCode.Unknown and i.KeyCode.Name == key then
                if mode == "Hold" then
                    pcall(callback, true)
                elseif mode == "Toggle" then
                    bstate = not bstate
                    pcall(callback, bstate)
                else
                    pcall(callback)
                end
            end
        end))
        if mode == "Hold" then
            handle.conn(UserInputService.InputEnded:Connect(function(i)
                if not alive() then return end
                if i.KeyCode ~= Enum.KeyCode.Unknown and i.KeyCode.Name == key then
                    pcall(callback, false)
                end
            end))
        end

        if flag then
            _Catalyst.Config[flag] = { Get = function() return key end,
                                       Set = function(k) setKey(k) end,
                                       Default = key }
            _Catalyst.Flags[flag] = key
        end
        return {
            Get = function() return key end,
            Set = setKey,
            GetState = function() return bstate end,
            Delete = function() handle.delete() end,
        }
    end

    function api:Textbox(text, desc, clearOnEnter, callback, flag)
        callback = callback or function() end
        local hasDesc = desc and desc ~= ""
        local card = newCard(hasDesc and 88 or 66)
        local handle = register(card, flagList(flag))
        makeTitle(card, text, 8, -24)
        if hasDesc then
            local d = makeDesc(card, desc, 26)
            d.Size = UDim2.new(1, -24, 0, 24)
        end

        local frame = Instance.new("Frame")
        frame.AnchorPoint = Vector2.new(0, 1)
        frame.Position = UDim2.new(0, 12, 1, -10)
        frame.Size = UDim2.new(1, -24, 0, 28)
        frame.BackgroundColor3 = Theme.Panel
        frame.BorderSizePixel = 0
        frame.Parent = card
        corner(frame, 4)
        stroke(frame, Theme.Stroke, 1, 0)

        local tb = Instance.new("TextBox")
        tb.BackgroundTransparency = 1
        tb.Size = UDim2.new(1, -16, 1, 0)
        tb.Position = UDim2.new(0, 8, 0, 0)
        tb.Font = Enum.Font.Gotham
        tb.PlaceholderText = "..."
        tb.Text = ""
        tb.TextColor3 = Theme.Text
        tb.PlaceholderColor3 = Theme.SubText
        tb.TextSize = 13
        tb.ClearTextOnFocus = false
        tb.TextXAlignment = Enum.TextXAlignment.Left
        tb.TextTruncate = Enum.TextTruncate.AtEnd
        tb.Parent = frame

        tb.FocusLost:Connect(function(enter)
            if enter then
                local s, e = pcall(callback, tb.Text)
                if flag then _Catalyst.Flags[flag] = tb.Text end
                if clearOnEnter then tb.Text = "" end
                if not s then
                    error(e);
                end
            end
        end)

        if flag then
            _Catalyst.Config[flag] = {
                Get = function() return tb.Text end,
                Set = function(v) tb.Text = tostring(v) pcall(callback, tb.Text) end,
                Default = "",
            }
            _Catalyst.Flags[flag] = ""
        end
        return {
            Get = function() return tb.Text end,
            Set = function(v) tb.Text = tostring(v) end,
            Delete = function() handle.delete() end,
        }
    end

    function api:Request(data, callback)
        data = type(data) == "table" and data or { Title = tostring(data) }
        callback = callback or function() end

        local COLLAPSED, EXPANDED = 58, 270
        local decided = nil
        local open = false
        local current = nil
        local tabs = {}
        local tabCount = 0
        local req = {}

        local card = newCard(COLLAPSED)
        card.ClipsDescendants = true
        local handle = register(card)

        -- header -----------------------------------------------------------
        local pill = Instance.new("TextLabel")
        pill.Position = UDim2.new(0, 12, 0, 8)
        pill.Size = UDim2.new(0, 50, 0, 18)
        pill.BackgroundTransparency = 0.8
        pill.BorderSizePixel = 0
        pill.Font = Enum.Font.GothamBold
        pill.TextSize = 11
        pill.TextTruncate = Enum.TextTruncate.AtEnd
        pill.Parent = card
        corner(pill, 4)

        local title = Instance.new("TextLabel")
        title.BackgroundTransparency = 1
        title.Font = Enum.Font.GothamMedium
        title.TextSize = 13
        title.TextColor3 = Theme.Text
        title.TextXAlignment = Enum.TextXAlignment.Left
        title.TextTruncate = Enum.TextTruncate.AtEnd
        title.Parent = card

        local info = Instance.new("TextLabel")
        info.BackgroundTransparency = 1
        info.Position = UDim2.new(0, 12, 0, 31)
        info.Size = UDim2.new(1, -142, 0, 20)
        info.Font = Enum.Font.Gotham
        info.TextSize = 11
        info.TextColor3 = Theme.SubText
        info.TextXAlignment = Enum.TextXAlignment.Left
        info.TextTruncate = Enum.TextTruncate.AtEnd
        info.Parent = card

        local chev = Instance.new("TextLabel")
        chev.BackgroundTransparency = 1
        chev.AnchorPoint = Vector2.new(1, 0.5)
        chev.Position = UDim2.new(1, -12, 0, 17)
        chev.Size = UDim2.new(0, 16, 0, 16)
        chev.Font = Enum.Font.GothamBold
        chev.Text = ">"
        chev.TextColor3 = Theme.SubText
        chev.TextSize = 13
        chev.Parent = card

        local function layoutTitle()
            local hasTag = pill.Visible
            title.Position = UDim2.new(0, hasTag and 70 or 12, 0, 8)
            title.Size = UDim2.new(1, hasTag and -96 or -38, 0, 18)
        end

        function req.SetTag(text, color)
            color = typeof(color) == "Color3" and color or Theme.SubText
            pill.Visible = text ~= nil and text ~= ""
            pill.Text = tostring(text or "")
            pill.TextColor3 = color
            pill.BackgroundColor3 = color
            layoutTitle()
            return req
        end
        function req.SetTitle(text) title.Text = tostring(text or "") return req end
        function req.SetInfo(text)  info.Text  = tostring(text or "") return req end

        req.SetTag(data.Tag, data.TagColor)
        req.SetTitle(data.Title)
        req.SetInfo(data.Info)

        -- allow / block ----------------------------------------------------
        local function smallButton(text, color, xOff)
            local b = Instance.new("TextButton")
            b.AnchorPoint = Vector2.new(1, 0)
            b.Position = UDim2.new(1, xOff, 0, 30)
            b.Size = UDim2.new(0, 56, 0, 22)
            b.BackgroundColor3 = Theme.Panel
            b.BorderSizePixel = 0
            b.AutoButtonColor = false
            b.Font = Enum.Font.GothamMedium
            b.Text = text
            b.TextColor3 = color
            b.TextSize = 12
            b.ZIndex = 3
            b.Parent = card
            corner(b, 4)
            stroke(b, color, 1, 0.6)
            b.MouseEnter:Connect(function() tween(b, 0.12, { BackgroundColor3 = Theme.Hover }) end)
            b.MouseLeave:Connect(function() tween(b, 0.12, { BackgroundColor3 = Theme.Panel }) end)
            return b
        end

        local blockBtn = smallButton("Block", BAD_COLOR, -12)
        local allowBtn = smallButton("Allow", GOOD_COLOR, -74)
        --local blockAllBtn = smallButton("Block Host", BAD_COLOR, -74 - 62)
        --local allowAllBtn = smallButton("Allow Host", GOOD_COLOR, -74 - 62 - 62)

        -- details ----------------------------------------------------------
        local details = Instance.new("Frame")
        details.BackgroundTransparency = 1
        details.Position = UDim2.new(0, 0, 0, COLLAPSED)
        details.Size = UDim2.new(1, 0, 0, EXPANDED - COLLAPSED)
        details.Visible = false
        details.Parent = card

        local tabBar = Instance.new("Frame")
        tabBar.BackgroundTransparency = 1
        tabBar.Position = UDim2.new(0, 12, 0, 4)
        tabBar.Size = UDim2.new(1, -24, 0, 22)
        tabBar.Parent = details
        local tabLayout = Instance.new("UIListLayout")
        tabLayout.FillDirection = Enum.FillDirection.Horizontal
        tabLayout.SortOrder = Enum.SortOrder.LayoutOrder
        tabLayout.Padding = UDim.new(0, 4)
        tabLayout.Parent = tabBar

        const BOTTOM_BTN_W, BOTTOM_BTN_GAP = 52, 6
        local bottomButtons = {}

        local function addBottomButton(text, onClick, width)
            width = width or BOTTOM_BTN_W
            local xOff = -12
            for _, b in ipairs(bottomButtons) do
                xOff -= (b.Size.X.Offset + BOTTOM_BTN_GAP)
            end

            local b = Instance.new("TextButton")
            b.AnchorPoint = Vector2.new(1, 1)
            b.Position = UDim2.new(1, xOff, 1, -6)
            b.Size = UDim2.new(0, width, 0, 22)
            b.BackgroundColor3 = Theme.Panel
            b.BorderSizePixel = 0
            b.AutoButtonColor = false
            b.Font = Enum.Font.GothamMedium
            b.Text = text
            b.TextXAlignment = Enum.TextXAlignment.Center
            b.TextYAlignment = Enum.TextYAlignment.Center
            b.TextColor3 = Theme.SubText
            b.TextSize = 11
            --[[local pad = Instance.new("UIPadding", b)
            pad.PaddingLeft = UDim.new(0, 2)
            pad.PaddingRight = UDim.new(0, 2)
            pad.PaddingBottom = UDim.new(0, 2)
            pad.PaddingTop = UDim.new(0, 2)]]
            b.ZIndex = 5
            b.Visible = open
            b.Parent = card
            corner(b, 4)
            b.MouseEnter:Connect(function() tween(b, 0.12, { BackgroundColor3 = Theme.Hover }) end)
            b.MouseLeave:Connect(function() tween(b, 0.12, { BackgroundColor3 = Theme.Panel }) end)
            if onClick then
                b.MouseButton1Click:Connect(function() onClick(b) end)
            end

            bottomButtons[#bottomButtons + 1] = b
            return b
        end

        --[[local copyBtn = Instance.new("TextButton")
        copyBtn.AnchorPoint = Vector2.new(1, 1)
        copyBtn.Position = UDim2.new(1, -12, 1, -6)
        copyBtn.Size = UDim2.new(0, 52, 0, 22)
        copyBtn.BackgroundColor3 = Theme.Panel
        copyBtn.BorderSizePixel = 0
        copyBtn.AutoButtonColor = false
        copyBtn.Font = Enum.Font.GothamMedium
        copyBtn.Text = "Copy"
        copyBtn.TextColor3 = Theme.SubText
        copyBtn.TextSize = 11
        copyBtn.ZIndex = 5
        copyBtn.Visible = false
        copyBtn.Parent = card
        corner(copyBtn, 4)]]

        local content = Instance.new("Frame")
        content.Position = UDim2.new(0, 12, 0, 32)
        content.Size = UDim2.new(1, -24, 1, -70)
        content.BackgroundColor3 = Theme.Panel
        content.BorderSizePixel = 0
        content.Parent = details
        corner(content, 4)
        stroke(content, Theme.Stroke, 1, 0.3)

        local scrollBox = Instance.new("ScrollingFrame")
        scrollBox.BackgroundTransparency = 1
        scrollBox.BorderSizePixel = 0
        scrollBox.Position = UDim2.new(0, 6, 0, 4)
        scrollBox.Size = UDim2.new(1, -12, 1, -8)
        scrollBox.ScrollBarThickness = 2
        scrollBox.ScrollingDirection = Enum.ScrollingDirection.XY
        scrollBox.ElasticBehavior = Enum.ElasticBehavior.Never
        scrollBox.AutomaticCanvasSize = Enum.AutomaticSize.XY
        scrollBox.CanvasSize = UDim2.new(0, 0, 0, 0)
        scrollBox.Parent = content
        regAccent(scrollBox, "ScrollBarImageColor3")

        local textBox = Instance.new("TextBox")
        textBox.BackgroundTransparency = 1
        textBox.Position = UDim2.new(0, 0, 0, 0)
        textBox.Size = UDim2.new(1, -8, 0, 20)
        textBox.AutomaticSize = Enum.AutomaticSize.XY
        textBox.Font = Enum.Font.GothamMedium
        textBox.TextSize = 16
        textBox.TextColor3 = Theme.Text
        textBox.TextWrapped = false -- this piece of shit keeps breaking the code and cutting off most of the text
        textBox.MultiLine = true
        textBox.ClearTextOnFocus = false
        textBox.TextEditable = false
        textBox.TextXAlignment = Enum.TextXAlignment.Left
        textBox.TextYAlignment = Enum.TextYAlignment.Top
        textBox.Text = ""
        textBox.Parent = scrollBox

        --[[local function scrollBy(dy)
            local maxY = math.max(0, scrollBox.AbsoluteCanvasSize.Y - scrollBox.AbsoluteSize.Y)
            local y = math.clamp(scrollBox.CanvasPosition.Y + dy, 0, maxY)
            scrollBox.CanvasPosition = Vector2.new(0, y)
        end

        local touchLast = nil
        textBox.InputBegan:Connect(function(i)
            if i.UserInputType == Enum.UserInputType.Touch then
                touchLast = i.Position.Y
            end
        end)
        textBox.InputChanged:Connect(function(i)
            if i.UserInputType == Enum.UserInputType.MouseWheel then
                scrollBy(-i.Position.Z * 40)
            elseif i.UserInputType == Enum.UserInputType.Touch and touchLast then
                scrollBy(touchLast - i.Position.Y)
                touchLast = i.Position.Y
            end
        end)
        textBox.InputEnded:Connect(function(i)
            if i.UserInputType == Enum.UserInputType.Touch then touchLast = nil end
        end)]]

        local before;

        textBox.Focused:Connect(function()
            if textBox.RichText then
                before = textBox.Text;
                textBox.Text = textBox.ContentText
            end
        end)
        textBox.FocusLost:Connect(function()
            if before then
                textBox.Text = before;
                before = nil;
            end
        end)

        -- tabs (fully developer-driven) ------------------------------------
        -- content is a string, or a function(req) -> string
        local function textOf(tab)
            if not tab then return "" end
            local c = tab.content
            if type(c) == "function" then
                local ok, r = pcall(c, req)
                c = ok and r or ("error: " .. tostring(r))
            end
            return c == nil and "" or tostring(c)
        end

        local function render()
            textBox.RichText = false;
            textBox.Text = textOf(tabs[current])
            --fit()
            --scrollBox.CanvasPosition = Vector2.new(0, 0) -- do NOT scroll down kid.
            for name, t in pairs(tabs) do
                local active = name == current
                t.btn.BackgroundColor3 = active and Theme.Hover or Theme.Panel
                t.btn.TextColor3 = active and Theme.Text or Theme.SubText
            end
        end

        function req.AddTab(name, tabContent)
            if tabs[name] then
                tabs[name].content = tabContent
            else
                tabCount = tabCount + 1
                local b = Instance.new("TextButton")
                b.Size = UDim2.new(0, 0, 0, 22)
                b.AutomaticSize = Enum.AutomaticSize.X
                b.LayoutOrder = tabCount
                b.BackgroundColor3 = Theme.Panel
                b.BorderSizePixel = 0
                b.AutoButtonColor = false
                b.Font = Enum.Font.GothamMedium
                b.Text = name
                b.TextColor3 = Theme.SubText
                b.TextSize = 14
                b.Parent = tabBar
                corner(b, 4)
                local p = Instance.new("UIPadding")
                p.PaddingLeft = UDim.new(0, 10)
                p.PaddingRight = UDim.new(0, 10)
                p.Parent = b
                b.MouseButton1Click:Connect(function() req.SetTab(name) end)
                tabs[name] = { btn = b, content = tabContent }
            end
            if current == nil then current = name end
            if open then render() end
            return req
        end

        function req.ToggleRichText(state: boolean)
            before = nil;
            textBox.RichText = state;
        end

        -- replace the content of an existing tab
        function req.HandleTab(name, tabContent)
            if not tabs[name] then return false end
            tabs[name].content = tabContent
            if open and current == name then render() end
            return true
        end

        function req.RemoveTab(name)
            local t = tabs[name]
            if not t then return false end
            pcall(function() t.btn:Destroy() end)
            tabs[name] = nil
            if current == name then current = next(tabs) end
            if open then render() end
            return true
        end

        function req.SetTab(name)
            if not tabs[name] then return false end
            current = name
            render()
            return true
        end

        function req.GetTab() return current end
        function req.Refresh() if open then render() end return req end

        function req.BottomButton(text, callback, width)
            callback = callback or function() end
            local btn = addBottomButton(text, function()
                pcall(callback)
            end, width)
            return {
                SetText = function(t) btn.Text = t end,
                Delete = function()
                    for i, b in ipairs(bottomButtons) do
                        if b == btn then
                            table.remove(bottomButtons, i)
                            break
                        end
                    end
                    pcall(function() btn:Destroy() end)
                    -- re-pack remaining buttons so there's no gap
                    local xOff = -12
                    for _, b in ipairs(bottomButtons) do
                        b.Position = UDim2.new(1, xOff, 1, -6)
                        xOff -= (b.Size.X.Offset + BOTTOM_BTN_GAP)
                    end
                end,
            }
        end

        function req.SetText(text) textBox.Text = text; end;

        addBottomButton("Copy", function(btn)
            btn.Text = copyText(textOf(tabs[current])) and "Copied" or "N/A"
            taskLib.spawn(function()
                taskLib.wait(1)
                if btn.Parent then btn.Text = "Copy" end
            end)
        end)

        --[[copyBtn.MouseButton1Click:Connect(function()
            copyBtn.Text = copyText(textOf(tabs[current])) and "Copied" or "N/A"
            taskLib.spawn(function()
                taskLib.wait(1)
                if copyBtn.Parent then copyBtn.Text = "Copy" end
            end)
        end)]]

        -- open / close -----------------------------------------------------
        local function setOpen(v)
            open = v
            if v then
                details.Visible = true
                for _, b in ipairs(bottomButtons) do b.Visible = true end
                render()
            end
            tween(chev, 0.2, { Rotation = v and 90 or 0 })
            local tw = tween(card, 0.2, { Size = UDim2.new(1, 0, 0, v and EXPANDED or COLLAPSED) })
            if not v then
                tw.Completed:Connect(function()
                    if not open then details.Visible = false end
                end)
                for _, b in ipairs(bottomButtons) do b.Visible = false end
            end
        end
        hitOverlay(card, COLLAPSED).MouseButton1Click:Connect(function()
            setOpen(not open)
        end)

        -- decision ---------------------------------------------------------
        local function decide(allowed)
            if decided ~= nil then return end
            decided = allowed
            --pcall(callback, allowed)
            callback(allowed)
        end
        --[[for _, btn in { allowBtn, blockBtn, allowAllBtn, blockAllBtn } do
            local value = btn.ContentText;
            btn.MouseButton1Click:Connect(function()
                decide(value);
            end)
        end]]
        allowBtn.MouseButton1Click:Connect(function() decide(true) end)
        blockBtn.MouseButton1Click:Connect(function() decide(false) end)

        req.Allow  = function() decide(true) end
        req.Block  = function() decide(false) end
        req.Delete = function() handle.delete() end

        return req
    end

    function api:HistoricalRequest(data, callback)
        data = type(data) == "table" and data or { Title = tostring(data) }
        callback = callback or function() end

        local COLLAPSED, EXPANDED = 58, 270
        local decided = nil
        local open = false
        local current = nil
        local tabs = {}
        local tabCount = 0
        local req = {}

        local card = newCard(COLLAPSED)
        card.ClipsDescendants = true
        local strokeme = Instance.new("UIStroke", card)
        strokeme.Color = if data.Allowed then GOOD_COLOR else BAD_COLOR
        strokeme.Thickness = 1
        local handle = register(card)

        -- header -----------------------------------------------------------
        local pill = Instance.new("TextLabel")
        pill.Position = UDim2.new(0, 12, 0, 8)
        pill.Size = UDim2.new(0, 50, 0, 18)
        pill.BackgroundTransparency = 0.8
        pill.BorderSizePixel = 0
        pill.Font = Enum.Font.GothamBold
        pill.TextSize = 11
        pill.TextTruncate = Enum.TextTruncate.AtEnd
        pill.Parent = card
        corner(pill, 4)

        local title = Instance.new("TextLabel")
        title.BackgroundTransparency = 1
        title.Font = Enum.Font.GothamMedium
        title.TextSize = 13
        title.TextColor3 = Theme.Text
        title.TextXAlignment = Enum.TextXAlignment.Left
        title.TextTruncate = Enum.TextTruncate.AtEnd
        title.Parent = card

        local info = Instance.new("TextLabel")
        info.BackgroundTransparency = 1
        info.Position = UDim2.new(0, 12, 0, 31)
        info.Size = UDim2.new(1, -142, 0, 20)
        info.Font = Enum.Font.Gotham
        info.TextSize = 11
        info.TextColor3 = Theme.SubText
        info.TextXAlignment = Enum.TextXAlignment.Left
        info.TextTruncate = Enum.TextTruncate.AtEnd
        info.Parent = card

        local chev = Instance.new("TextLabel")
        chev.BackgroundTransparency = 1
        chev.AnchorPoint = Vector2.new(1, 0.5)
        chev.Position = UDim2.new(1, -12, 0, 17)
        chev.Size = UDim2.new(0, 16, 0, 16)
        chev.Font = Enum.Font.GothamBold
        chev.Text = ">"
        chev.TextColor3 = Theme.SubText
        chev.TextSize = 13
        chev.Parent = card

        local function layoutTitle()
            local hasTag = pill.Visible
            title.Position = UDim2.new(0, hasTag and 70 or 12, 0, 8)
            title.Size = UDim2.new(1, hasTag and -96 or -38, 0, 18)
        end

        function req.SetTag(text)
            pill.Visible = text ~= nil and text ~= ""
            pill.Text = tostring(text or "")
            pill.TextColor3 = Theme.SubText
            pill.BackgroundTransparency = 1
            layoutTitle()
            return req
        end
        function req.SetTitle(text) title.Text = tostring(text or "") return req end
        function req.SetInfo(text)  info.Text  = tostring(text or "") return req end

        req.SetTag(data.Tag)
        req.SetTitle(data.Title)
        req.SetInfo(data.Info)

        --local blockAllBtn = smallButton("Block Host", BAD_COLOR, -74 - 62)
        --local allowAllBtn = smallButton("Allow Host", GOOD_COLOR, -74 - 62 - 62)

        -- details ----------------------------------------------------------
        local details = Instance.new("Frame")
        details.BackgroundTransparency = 1
        details.Position = UDim2.new(0, 0, 0, COLLAPSED)
        details.Size = UDim2.new(1, 0, 0, EXPANDED - COLLAPSED)
        details.Visible = false
        details.Parent = card

        local tabBar = Instance.new("Frame")
        tabBar.BackgroundTransparency = 1
        tabBar.Position = UDim2.new(0, 12, 0, 4)
        tabBar.Size = UDim2.new(1, -24, 0, 22)
        tabBar.Parent = details
        local tabLayout = Instance.new("UIListLayout")
        tabLayout.FillDirection = Enum.FillDirection.Horizontal
        tabLayout.SortOrder = Enum.SortOrder.LayoutOrder
        tabLayout.Padding = UDim.new(0, 4)
        tabLayout.Parent = tabBar

        const BOTTOM_BTN_W, BOTTOM_BTN_GAP = 52, 6
        local bottomButtons = {}

        local function addBottomButton(text, onClick, width)
            width = width or BOTTOM_BTN_W
            local xOff = -12
            for _, b in ipairs(bottomButtons) do
                xOff -= (b.Size.X.Offset + BOTTOM_BTN_GAP)
            end

            local b = Instance.new("TextButton")
            b.AnchorPoint = Vector2.new(1, 1)
            b.Position = UDim2.new(1, xOff, 1, -6)
            b.Size = UDim2.new(0, width, 0, 22)
            b.BackgroundColor3 = Theme.Panel
            b.BorderSizePixel = 0
            b.AutoButtonColor = false
            b.Font = Enum.Font.GothamMedium
            b.Text = text
            b.TextXAlignment = Enum.TextXAlignment.Center
            b.TextYAlignment = Enum.TextYAlignment.Center
            b.TextColor3 = Theme.SubText
            b.TextSize = 11
            --[[local pad = Instance.new("UIPadding", b)
            pad.PaddingLeft = UDim.new(0, 2)
            pad.PaddingRight = UDim.new(0, 2)
            pad.PaddingBottom = UDim.new(0, 2)
            pad.PaddingTop = UDim.new(0, 2)]]
            b.ZIndex = 5
            b.Visible = open
            b.Parent = card
            corner(b, 4)
            b.MouseEnter:Connect(function() tween(b, 0.12, { BackgroundColor3 = Theme.Hover }) end)
            b.MouseLeave:Connect(function() tween(b, 0.12, { BackgroundColor3 = Theme.Panel }) end)
            if onClick then
                b.MouseButton1Click:Connect(function() onClick(b) end)
            end

            bottomButtons[#bottomButtons + 1] = b
            return b
        end

        local content = Instance.new("Frame")
        content.Position = UDim2.new(0, 12, 0, 32)
        content.Size = UDim2.new(1, -24, 1, -70)
        content.BackgroundColor3 = Theme.Panel
        content.BorderSizePixel = 0
        content.Parent = details
        corner(content, 4)
        stroke(content, Theme.Stroke, 1, 0.3)

        local scrollBox = Instance.new("ScrollingFrame")
        scrollBox.BackgroundTransparency = 1
        scrollBox.BorderSizePixel = 0
        scrollBox.Position = UDim2.new(0, 6, 0, 4)
        scrollBox.Size = UDim2.new(1, -12, 1, -8)
        scrollBox.ScrollBarThickness = 2
        scrollBox.ScrollingDirection = Enum.ScrollingDirection.XY
        scrollBox.ElasticBehavior = Enum.ElasticBehavior.Never
        scrollBox.AutomaticCanvasSize = Enum.AutomaticSize.XY
        scrollBox.CanvasSize = UDim2.new(0, 0, 0, 0)
        scrollBox.Parent = content
        regAccent(scrollBox, "ScrollBarImageColor3")

        local textBox = Instance.new("TextBox")
        textBox.BackgroundTransparency = 1
        textBox.Position = UDim2.new(0, 0, 0, 0)
        textBox.Size = UDim2.new(1, -8, 0, 20)
        textBox.AutomaticSize = Enum.AutomaticSize.XY
        textBox.Font = Enum.Font.GothamMedium
        textBox.TextSize = 16
        textBox.TextColor3 = Theme.Text
        textBox.TextWrapped = false -- this piece of shit keeps breaking the code and cutting off most of the text
        textBox.MultiLine = true
        textBox.ClearTextOnFocus = false
        textBox.TextEditable = false
        textBox.TextXAlignment = Enum.TextXAlignment.Left
        textBox.TextYAlignment = Enum.TextYAlignment.Top
        textBox.Text = ""
        textBox.Parent = scrollBox

        local before;

        textBox.Focused:Connect(function()
            if textBox.RichText then
                before = textBox.Text;
                textBox.Text = textBox.ContentText
            end
        end)
        textBox.FocusLost:Connect(function()
            if before then
                textBox.Text = before;
                before = nil;
            end
        end)

        -- tabs (fully developer-driven) ------------------------------------
        -- content is a string, or a function(req) -> string
        local function textOf(tab)
            if not tab then return "" end
            local c = tab.content
            if type(c) == "function" then
                local ok, r = pcall(c, req)
                c = ok and r or ("error: " .. tostring(r))
            end
            return c == nil and "" or tostring(c)
        end

        local function render()
            textBox.RichText = false;
            textBox.Text = textOf(tabs[current])
            --fit()
            --scrollBox.CanvasPosition = Vector2.new(0, 0) -- do NOT scroll down kid.
            for name, t in pairs(tabs) do
                local active = name == current
                t.btn.BackgroundColor3 = active and Theme.Hover or Theme.Panel
                t.btn.TextColor3 = active and Theme.Text or Theme.SubText
            end
        end

        function req.AddTab(name, tabContent)
            if tabs[name] then
                tabs[name].content = tabContent
            else
                tabCount = tabCount + 1
                local b = Instance.new("TextButton")
                b.Size = UDim2.new(0, 0, 0, 22)
                b.AutomaticSize = Enum.AutomaticSize.X
                b.LayoutOrder = tabCount
                b.BackgroundColor3 = Theme.Panel
                b.BorderSizePixel = 0
                b.AutoButtonColor = false
                b.Font = Enum.Font.GothamMedium
                b.Text = name
                b.TextColor3 = Theme.SubText
                b.TextSize = 14
                b.Parent = tabBar
                corner(b, 4)
                local p = Instance.new("UIPadding")
                p.PaddingLeft = UDim.new(0, 10)
                p.PaddingRight = UDim.new(0, 10)
                p.Parent = b
                b.MouseButton1Click:Connect(function() req.SetTab(name) end)
                tabs[name] = { btn = b, content = tabContent }
            end
            if current == nil then current = name end
            if open then render() end
            return req
        end

        function req.ToggleRichText(state: boolean)
            before = nil;
            textBox.RichText = state;
        end

        -- replace the content of an existing tab
        function req.HandleTab(name, tabContent)
            if not tabs[name] then return false end
            tabs[name].content = tabContent
            if open and current == name then render() end
            return true
        end

        function req.RemoveTab(name)
            local t = tabs[name]
            if not t then return false end
            pcall(function() t.btn:Destroy() end)
            tabs[name] = nil
            if current == name then current = next(tabs) end
            if open then render() end
            return true
        end

        function req.SetTab(name)
            if not tabs[name] then return false end
            current = name
            render()
            return true
        end

        function req.GetTab() return current end
        function req.Refresh() if open then render() end return req end

        function req.BottomButton(text, callback, width)
            callback = callback or function() end
            local btn = addBottomButton(text, function()
                pcall(callback)
            end, width)
            return {
                SetText = function(t) btn.Text = t end,
                Delete = function()
                    for i, b in ipairs(bottomButtons) do
                        if b == btn then
                            table.remove(bottomButtons, i)
                            break
                        end
                    end
                    pcall(function() btn:Destroy() end)
                    -- re-pack remaining buttons so there's no gap
                    local xOff = -12
                    for _, b in ipairs(bottomButtons) do
                        b.Position = UDim2.new(1, xOff, 1, -6)
                        xOff -= (b.Size.X.Offset + BOTTOM_BTN_GAP)
                    end
                end,
            }
        end

        function req.SetText(text) textBox.Text = text; end;

        addBottomButton("Copy", function(btn)
            btn.Text = copyText(textOf(tabs[current])) and "Copied" or "N/A"
            taskLib.spawn(function()
                taskLib.wait(1)
                if btn.Parent then btn.Text = "Copy" end
            end)
        end)

        --[[copyBtn.MouseButton1Click:Connect(function()
            copyBtn.Text = copyText(textOf(tabs[current])) and "Copied" or "N/A"
            taskLib.spawn(function()
                taskLib.wait(1)
                if copyBtn.Parent then copyBtn.Text = "Copy" end
            end)
        end)]]

        -- open / close -----------------------------------------------------
        local function setOpen(v)
            open = v
            if v then
                details.Visible = true
                for _, b in ipairs(bottomButtons) do b.Visible = true end
                render()
            end
            tween(chev, 0.2, { Rotation = v and 90 or 0 })
            local tw = tween(card, 0.2, { Size = UDim2.new(1, 0, 0, v and EXPANDED or COLLAPSED) })
            if not v then
                tw.Completed:Connect(function()
                    if not open then details.Visible = false end
                end)
                for _, b in ipairs(bottomButtons) do b.Visible = false end
            end
        end
        hitOverlay(card, COLLAPSED).MouseButton1Click:Connect(function()
            setOpen(not open)
        end)

        req.Delete = function() handle.delete() end

        return req
    end

    local badgeTargets = {
        "Label", "Button", "Toggle", "Slider", "Dropdown",
        "Colorpicker", "Bind", "Textbox", "Request", "HistoricalRequest"
    }
    for _, name in ipairs(badgeTargets) do
        local original = api[name]
        api[name] = function(self, ...)
            local result = original(self, ...)
            local target = lastCard
            local badge = nil
            result.Badge = function(a, b)
                local value = b
                if a ~= result then value = a end
                badge = applyBadge(target, badge, value)
                return result
            end
            return result
        end
    end

    return api
end

const WIN_W, WIN_H = 880, 540
const PAD, GAP     = 12, 10
const SIDE_W       = 250

function _Catalyst:Window(opt)
    if type(opt) == "string" then opt = { Title = opt } end
    opt = opt or {}

    local Title        = opt.Title or "_Catalyst"
    local SubTitle     = opt.SubTitle or opt.Sub or "GX Edition"
    local ConfigFolder = opt.ConfigFolder or "_CatalystConfigs"
    local ToggleKey    = opt.ToggleKey or opt.CloseBind or Enum.KeyCode.RightAlt
    if opt.Accent then setAccent(opt.Accent) end
    FileSystem.makeFolder(ConfigFolder)

    local Window = {}

    local MainFrame = Instance.new("Frame")
    MainFrame.Name = "MainFrame"
    MainFrame.AnchorPoint = Vector2.new(0.5, 0.5)
    MainFrame.Position = UDim2.new(0.5, 0, 0.5, 0)
    MainFrame.Size = UDim2.fromOffset(WIN_W, WIN_H)
    MainFrame.BackgroundColor3 = Theme.Window
    MainFrame.BorderSizePixel = 0
    MainFrame.Parent = ScreenGui
    corner(MainFrame, 10)
    stroke(MainFrame, Theme.Stroke, 1, 0.2)

    local uiScale = Instance.new("UIScale")
    uiScale.Scale = 0
    uiScale.Parent = MainFrame

    local fitScale, userScale, isOpen = 1, 1, true
    local function targetScale() return fitScale * userScale end
    local function computeFit()
        local cam = workspace.CurrentCamera
        local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
        fitScale = math.min(1, (vp.X - 40) / WIN_W, (vp.Y - 40) / WIN_H)
        if fitScale < 0.4 then fitScale = 0.4 end
    end
    local function applyScale()
        if isOpen then tween(uiScale, 0.2, { Scale = targetScale() }) end
    end
    computeFit()
    if workspace.CurrentCamera then
        workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
            if not alive() then return end
            computeFit() applyScale()
        end)
    end

    local toggleBusy = false
    local function toggleUI()
        if not MainFrame.Parent then return end
        if toggleBusy then return end
        toggleBusy = true
        isOpen = not isOpen
        if isOpen then
            MainFrame.Visible = true
            local tw = tween(uiScale, 0.26, { Scale = targetScale() }, Enum.EasingStyle.Quart)
            tw.Completed:Connect(function() toggleBusy = false end)
        else
            local tw = tween(uiScale, 0.24, { Scale = 0 }, Enum.EasingStyle.Quart)
            tw.Completed:Connect(function()
                if not isOpen then MainFrame.Visible = false end
                toggleBusy = false
            end)
        end
    end

    local function makePanel(titleText)
        local f = Instance.new("Frame")
        f.BackgroundColor3 = Theme.Panel
        f.BorderSizePixel = 0
        f.ClipsDescendants = true
        f.Parent = MainFrame
        corner(f, 8)
        stroke(f, Theme.Stroke, 1, 0.35)

        local header = Instance.new("Frame")
        header.Size = UDim2.new(1, 0, 0, 32)
        header.BackgroundColor3 = Theme.Header
        header.BorderSizePixel = 0
        header.Active = true
        header.Parent = f

        local accentLine = Instance.new("Frame")
        accentLine.Size = UDim2.new(1, 0, 0, 2)
        accentLine.BorderSizePixel = 0
        accentLine.Parent = header
        regAccent(accentLine, "BackgroundColor3")

        local tl = Instance.new("TextLabel")
        tl.BackgroundTransparency = 1
        tl.Position = UDim2.new(0, 12, 0, 0)
        tl.Size = UDim2.new(1, -24, 1, 0)
        tl.Font = Enum.Font.GothamBold
        tl.Text = titleText
        tl.TextColor3 = Theme.Text
        tl.TextSize = 14
        tl.TextXAlignment = Enum.TextXAlignment.Left
        tl.TextTruncate = Enum.TextTruncate.AtEnd
        tl.Parent = header

        local body = Instance.new("Frame")
        body.Position = UDim2.new(0, 0, 0, 32)
        body.Size = UDim2.new(1, 0, 1, -32)
        body.BackgroundTransparency = 1
        body.Parent = f

        return { frame = f, header = header, body = body, title = tl }
    end

    local tabsPanel     = makePanel("MENU")
    local contentPanel  = makePanel(Title)
    --local settingsPanel = makePanel("SETTINGS")

    do
        contentPanel.title.Size = UDim2.new(1, -24, 0, 18)
        contentPanel.title.Position = UDim2.new(0, 12, 0, 4)
        local sub = Instance.new("TextLabel")
        sub.BackgroundTransparency = 1
        sub.Position = UDim2.new(0, 12, 0, 17)
        sub.Size = UDim2.new(1, -24, 0, 12)
        sub.Font = Enum.Font.Gotham
        sub.Text = SubTitle
        sub.TextColor3 = Theme.SubText
        sub.TextSize = 11
        sub.TextXAlignment = Enum.TextXAlignment.Left
        sub.TextTruncate = Enum.TextTruncate.AtEnd
        sub.Parent = contentPanel.header
    end

    -- Fixed layout: menu | content | settings
    do
        local innerH = WIN_H - 2 * PAD
        tabsPanel.frame.Position = UDim2.fromOffset(PAD, PAD)
        tabsPanel.frame.Size = UDim2.fromOffset(SIDE_W, innerH)
        --settingsPanel.frame.Position = UDim2.fromOffset(WIN_W - PAD - SIDE_W, PAD)
        --settingsPanel.frame.Size = UDim2.fromOffset(SIDE_W, innerH)
        contentPanel.frame.Position = UDim2.fromOffset(PAD + SIDE_W + GAP, PAD)
        contentPanel.frame.Size = UDim2.fromOffset(WIN_W - 2 * PAD - SIDE_W - GAP, innerH)
    end

    local tabScroll = Instance.new("ScrollingFrame")
    tabScroll.Size = UDim2.new(1, 0, 1, 0)
    tabScroll.BackgroundTransparency = 1
    tabScroll.BorderSizePixel = 0
    tabScroll.ScrollBarThickness = 3
    tabScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
    tabScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
    tabScroll.ScrollingDirection = Enum.ScrollingDirection.Y
    tabScroll.Parent = tabsPanel.body
    regAccent(tabScroll, "ScrollBarImageColor3")
    local tabLayout = Instance.new("UIListLayout")
    tabLayout.SortOrder = Enum.SortOrder.LayoutOrder
    tabLayout.Padding = UDim.new(0, 5)
    tabLayout.Parent = tabScroll
    pad(tabScroll, 6)

    local tabs = {}

    -- Window dragging (PC + touch): drag by any panel header
    do
        local dragging, dragStart, startPos = false, nil, nil

        local function beginDrag(i)
            if i.UserInputType == Enum.UserInputType.MouseButton1
            or i.UserInputType == Enum.UserInputType.Touch then
                dragging = true
                dragStart = Vector2.new(i.Position.X, i.Position.Y)
                startPos = MainFrame.Position
            end
        end

        for _, p in ipairs({ tabsPanel, contentPanel--[[, settingsPanel]] }) do
            p.header.InputBegan:Connect(beginDrag)
        end

        UserInputService.InputEnded:Connect(function(i)
            if i.UserInputType == Enum.UserInputType.MouseButton1
            or i.UserInputType == Enum.UserInputType.Touch then
                dragging = false
            end
        end)

        UserInputService.InputChanged:Connect(function(i)
            if not alive() then return end
            if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement
            or i.UserInputType == Enum.UserInputType.Touch) then
                local sc = math.max(uiScale.Scale, 0.01)
                local delta = (Vector2.new(i.Position.X, i.Position.Y) - dragStart) / sc
                MainFrame.Position = UDim2.new(
                    startPos.X.Scale, startPos.X.Offset + delta.X,
                    startPos.Y.Scale, startPos.Y.Offset + delta.Y
                )
            end
        end)
    end

    local firstTab = true
    function Window:Tab(name, icon, backwards: boolean?)
        local container = Instance.new("ScrollingFrame")
        container.Size = UDim2.new(1, 0, 1, 0)
        container.BackgroundTransparency = 1
        container.BorderSizePixel = 0
        container.ScrollBarThickness = 4
        container.CanvasSize = UDim2.new(0, 0, 0, 0)
        container.Visible = false
        container.Parent = contentPanel.body
        regAccent(container, "ScrollBarImageColor3")

        local capi = makeAPI(container, backwards)

        local btn = Instance.new("TextButton")
        btn.Size = UDim2.new(1, 0, 0, 36)
        btn.BackgroundColor3 = Theme.Element
        btn.BackgroundTransparency = 1
        btn.AutoButtonColor = false
        btn.Text = ""
        btn.Parent = tabScroll
        corner(btn, 6)

        local indicator = Instance.new("Frame")
        indicator.Size = UDim2.new(0, 3, 1, -12)
        indicator.Position = UDim2.new(0, 0, 0, 6)
        indicator.BorderSizePixel = 0
        indicator.BackgroundTransparency = 1
        indicator.Parent = btn
        corner(indicator, 2)
        regAccent(indicator, "BackgroundColor3")

        local ic
        if icon then
            ic = Instance.new("ImageLabel")
            ic.BackgroundTransparency = 1
            ic.Position = UDim2.new(0, 12, 0.5, -9)
            ic.Size = UDim2.new(0, 18, 0, 18)
            ic.Image = icon
            ic.ImageColor3 = Theme.SubText
            ic.Parent = btn
        end

        local lbl = Instance.new("TextLabel")
        lbl.BackgroundTransparency = 1
        lbl.Position = UDim2.new(0, icon and 38 or 14, 0, 0)
        lbl.Size = UDim2.new(1, icon and -46 or -22, 1, 0)
        lbl.Font = Enum.Font.GothamMedium
        lbl.Text = name
        lbl.TextColor3 = Theme.SubText
        lbl.TextSize = 14
        lbl.TextXAlignment = Enum.TextXAlignment.Left
        lbl.TextTruncate = Enum.TextTruncate.AtEnd
        lbl.Parent = btn

        local entry = { container = container, btn = btn, lbl = lbl, indicator = indicator, icon = ic }

        local function activate()
            for _, t in ipairs(tabs) do
                t.container.Visible = false
                tween(t.btn, 0.18, { BackgroundTransparency = 1 })
                tween(t.lbl, 0.18, { TextColor3 = Theme.SubText })
                tween(t.indicator, 0.18, { BackgroundTransparency = 1 })
                if t.icon then tween(t.icon, 0.18, { ImageColor3 = Theme.SubText }) end
            end
            container.Visible = true
            tween(btn, 0.18, { BackgroundTransparency = 0 })
            tween(lbl, 0.18, { TextColor3 = Theme.Text })
            tween(indicator, 0.18, { BackgroundTransparency = 0 })
            if ic then tween(ic, 0.18, { ImageColor3 = Theme.Accent }) end
        end
        entry.activate = activate
        local removeAccent = onAccent(function(c)
            if ic and container.Visible then ic.ImageColor3 = c end
        end)
        btn.MouseButton1Click:Connect(activate)
        btn.MouseEnter:Connect(function()
            if not container.Visible then tween(btn, 0.12, { BackgroundTransparency = 0.6 }) end
        end)
        btn.MouseLeave:Connect(function()
            if not container.Visible then tween(btn, 0.12, { BackgroundTransparency = 1 }) end
        end)

        table.insert(tabs, entry)
        if firstTab then firstTab = false activate() end

        -- Tab:Delete() removes the tab, its button and every element inside it
        function capi.Delete()
            if entry.deleted then return end
            entry.deleted = true
            local wasActive = container.Visible
            capi:Clear()
            removeAccent()
            for i, t in ipairs(tabs) do
                if t == entry then table.remove(tabs, i) break end
            end
            pcall(function() container:Destroy() end)
            pcall(function() btn:Destroy() end)
            if #tabs == 0 then
                firstTab = true
            elseif wasActive then
                tabs[1].activate()
            end
        end

        return capi
    end

    local notifyHolder = Instance.new("Frame")
    notifyHolder.AnchorPoint = Vector2.new(1, 1)
    notifyHolder.Position = UDim2.new(1, -16, 1, -16)
    notifyHolder.Size = UDim2.new(0, 290, 1, -32)
    notifyHolder.BackgroundTransparency = 1
    notifyHolder.Parent = ScreenGui
    local nLayout = Instance.new("UIListLayout")
    nLayout.SortOrder = Enum.SortOrder.LayoutOrder
    nLayout.Padding = UDim.new(0, 8)
    nLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
    nLayout.VerticalAlignment = Enum.VerticalAlignment.Bottom
    nLayout.Parent = notifyHolder

    function Window:Notify(title, desc, duration)
        duration = duration or 4
        local card = Instance.new("Frame")
        card.Size = UDim2.new(0, 290, 0, 64)
        card.BackgroundColor3 = Theme.Panel
        card.BackgroundTransparency = 1
        card.BorderSizePixel = 0
        card.Parent = notifyHolder
        corner(card, 8)
        local st = stroke(card, Theme.Stroke, 1, 1)

        local bar = Instance.new("Frame")
        bar.Size = UDim2.new(0, 4, 1, -12)
        bar.Position = UDim2.new(0, 6, 0, 6)
        bar.BorderSizePixel = 0
        bar.BackgroundTransparency = 1
        bar.Parent = card
        corner(bar, 2)
        regAccent(bar, "BackgroundColor3")

        local t = Instance.new("TextLabel")
        t.BackgroundTransparency = 1
        t.Position = UDim2.new(0, 18, 0, 9)
        t.Size = UDim2.new(1, -28, 0, 18)
        t.Font = Enum.Font.GothamBold
        t.Text = title or "Notice"
        t.TextColor3 = Theme.Text
        t.TextTransparency = 1
        t.TextSize = 14
        t.TextXAlignment = Enum.TextXAlignment.Left
        t.TextTruncate = Enum.TextTruncate.AtEnd
        t.Parent = card

        local d = Instance.new("TextLabel")
        d.BackgroundTransparency = 1
        d.Position = UDim2.new(0, 18, 0, 28)
        d.Size = UDim2.new(1, -28, 0, 30)
        d.Font = Enum.Font.Gotham
        d.Text = desc or ""
        d.TextColor3 = Theme.SubText
        d.TextTransparency = 1
        d.TextSize = 12
        d.TextWrapped = true
        d.TextTruncate = Enum.TextTruncate.AtEnd
        d.TextXAlignment = Enum.TextXAlignment.Left
        d.TextYAlignment = Enum.TextYAlignment.Top
        d.Parent = card

        tween(card, 0.25, { BackgroundTransparency = 0 })
        tween(st, 0.25, { Transparency = 0.4 })
        tween(t, 0.25, { TextTransparency = 0 })
        tween(d, 0.25, { TextTransparency = 0.2 })
        tween(bar, 0.25, { BackgroundTransparency = 0 })

        taskLib.spawn(function()
            taskLib.wait(duration)
            tween(card, 0.25, { BackgroundTransparency = 1 })
            tween(st, 0.25, { Transparency = 1 })
            tween(t, 0.25, { TextTransparency = 1 })
            tween(d, 0.25, { TextTransparency = 1 })
            tween(bar, 0.25, { BackgroundTransparency = 1 })
            taskLib.wait(0.3)
            card:Destroy()
        end)
    end

    local function readMeta()
        local raw = FileSystem.read(ConfigFolder .. "/_meta.json")
        if raw then
            local ok, dd = pcall(function() return HttpService:JSONDecode(raw) end)
            if ok and type(dd) == "table" then return dd end
        end
        return {}
    end
    local function writeMeta(patch)
        local cur = readMeta()
        for k, v in pairs(patch) do cur[k] = v end
        local ok, json = pcall(function() return HttpService:JSONEncode(cur) end)
        if ok then FileSystem.write(ConfigFolder .. "/_meta.json", json) end
    end
    local function getConfigList()
        local out = {}
        for _, full in ipairs(FileSystem.list(ConfigFolder)) do
            local n = tostring(full):match("([^/\\]+)%.json$")
            if n and n ~= "_meta" then out[#out + 1] = n end
        end
        return out
    end

    function Window:SaveConfig(name)
        if not name or name == "" then return false end
        local data = {}
        for flag in pairs(_Catalyst.Config) do
            data[flag] = serialize(_Catalyst.Flags[flag])
        end
        local ok, json = pcall(function() return HttpService:JSONEncode(data) end)
        if not ok then return false end
        FileSystem.write(ConfigFolder .. "/" .. name .. ".json", json)
        writeMeta({ recent = name })
        return true
    end
    function Window:LoadConfig(name)
        if not name or name == "" then return false end
        local path = ConfigFolder .. "/" .. name .. ".json"
        if not FileSystem.exists(path) then return false end
        local raw = FileSystem.read(path)
        if not raw then return false end
        local ok, data = pcall(function() return HttpService:JSONDecode(raw) end)
        if not ok or type(data) ~= "table" then return false end
        for flag, val in pairs(data) do
            local c = _Catalyst.Config[flag]
            if c then pcall(c.Set, deserialize(val)) end
        end
        writeMeta({ recent = name })
        return true
    end
    function Window:DeleteConfig(name)
        if not name or name == "" then return false end
        FileSystem.delete(ConfigFolder .. "/" .. name .. ".json")
        return true
    end
    function Window:GetConfigs() return getConfigList() end
    function Window:ResetDefaults()
        for _, c in pairs(_Catalyst.Config) do
            pcall(c.Set, c.Default)
        end
    end

    --[[local settingsScroll = Instance.new("ScrollingFrame")
    settingsScroll.Size = UDim2.new(1, 0, 1, 0)
    settingsScroll.BackgroundTransparency = 1
    settingsScroll.BorderSizePixel = 0
    settingsScroll.ScrollBarThickness = 4
    settingsScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
    settingsScroll.Parent = settingsPanel.body
    regAccent(settingsScroll, "ScrollBarImageColor3")
    local sApi = makeAPI(settingsScroll)]]

    local currentName = ""
    local cfgDrop

    --[[sApi:Section("Configuration")
    local nameBox = sApi:Textbox("Config Name", "", false, function(t) currentName = t end)
    cfgDrop = sApi:Dropdown("Saved Configs", getConfigList(), function(v)
        currentName = v
        nameBox.Set(v)
    end)
    sApi:Button("Save Config", "Write current settings to a file", function()
        if currentName == "" then
            Window:Notify("Config", "Type a config name first.")
            return
        end
        local ok = Window:SaveConfig(currentName)
        cfgDrop.Refresh(getConfigList())
        Window:Notify("Config", ok and ("Saved '" .. currentName .. "'") or "Save failed.")
    end)
    sApi:Button("Load Config", "Apply settings from the selected file", function()
        if currentName == "" then
            Window:Notify("Config", "Select or type a config name first.")
            return
        end
        local ok = Window:LoadConfig(currentName)
        Window:Notify("Config", ok and ("Loaded '" .. currentName .. "'") or "Load failed.")
    end)
    sApi:Button("Delete Config", "Remove the selected config file", function()
        if currentName == "" then return end
        Window:DeleteConfig(currentName)
        cfgDrop.Refresh(getConfigList())
        Window:Notify("Config", "Deleted '" .. currentName .. "'")
    end)
    sApi:Button("Refresh List", "Re-scan the config folder", function()
        cfgDrop.Refresh(getConfigList())
        Window:Notify("Config", "Config list refreshed.")
    end)

    local meta0 = readMeta()
    sApi:Toggle("Auto-load Recent", "Load the last used config on launch",
        meta0.autoload ~= false, function(on)
            writeMeta({ autoload = on })
        end)
    sApi:Button("Reset to Defaults", "Restore every option to default values", function()
        Window:ResetDefaults()
        Window:Notify("Config", "All settings reset to defaults.")
    end)

    sApi:Section("Appearance")
    sApi:Colorpicker("Accent Color", Theme.Accent, function(c)
        setAccent(c)
    end, "_accent")
    sApi:Slider("UI Scale", "Resize the whole interface", 50, 150, 100, function(v)
        userScale = v / 100
        applyScale()
    end, "_uiscale", { Suffix = " %" })
    sApi:Bind("Toggle UI Key", ToggleKey, function()
        toggleUI()
    end, "_togglekey")

    sApi:Section("About")
    sApi:Label("_Catalyst " .. _Catalyst.Version)
    sApi:Label(FileSystem.hasIO and "File system: available" or "File system: in-memory only")
    sApi:Label(IS_MOBILE and "Mode: mobile / touch" or "Mode: desktop")]]

    if IS_MOBILE then
        local fab = Instance.new("TextButton")
        fab.Size = UDim2.new(0, 48, 0, 48)
        fab.Position = UDim2.new(0, 16, 0.5, -24)
        fab.BackgroundColor3 = Theme.Panel
        fab.AutoButtonColor = false
        fab.Text = "CX"
        fab.Font = Enum.Font.GothamBold
        fab.TextColor3 = Theme.Text
        fab.TextSize = 16
        fab.Parent = ScreenGui
        corner(fab, 24)
        local ring = Instance.new("UIStroke")
        ring.Thickness = 2
        ring.Parent = fab
        regAccent(ring, "Color")

        local dragging, moved, startInput, startPos = false, false, nil, nil
        fab.InputBegan:Connect(function(i)
            if i.UserInputType == Enum.UserInputType.MouseButton1
            or i.UserInputType == Enum.UserInputType.Touch then
                dragging, moved = true, false
                startInput, startPos = i.Position, fab.Position
            end
        end)
        fab.InputEnded:Connect(function(i)
            if i.UserInputType == Enum.UserInputType.MouseButton1
            or i.UserInputType == Enum.UserInputType.Touch then
                dragging = false
                if not moved then toggleUI() end
            end
        end)
        UserInputService.InputChanged:Connect(function(i)
            if not alive() then return end
            if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement
            or i.UserInputType == Enum.UserInputType.Touch) then
                local delta = i.Position - startInput
                if delta.Magnitude > 6 then moved = true end
                fab.Position = UDim2.new(
                    startPos.X.Scale, startPos.X.Offset + delta.X,
                    startPos.Y.Scale, startPos.Y.Offset + delta.Y
                )
            end
        end)
    end

    local didInit = false
    function Window:Init()
        if didInit then return end
        didInit = true
        if cfgDrop then cfgDrop.Refresh(getConfigList()) end
        local meta = readMeta()
        if meta.autoload ~= false and meta.recent then
            local ok = Window:LoadConfig(meta.recent)
            if ok then
                currentName = meta.recent
                --nameBox.Set(meta.recent)
                Window:Notify("Config", "Auto-loaded '" .. meta.recent .. "'")
            end
        end
    end
    taskLib.spawn(function()
        taskLib.wait(0.4)
        if alive() and not didInit then Window:Init() end
    end)

    Window.SetAccent = setAccent
    Window.Toggle    = toggleUI

    computeFit()
    tween(uiScale, 0.45, { Scale = targetScale() }, Enum.EasingStyle.Quart)

    return Window
end

return _Catalyst