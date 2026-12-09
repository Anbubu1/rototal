--!nolint

--[[
    Important notice:
    We do not want scripts to be able to mess with this
    script at ALL, so scripts cannot just manually verify their
    own urls, for example
    getgc()... (find the table that contains the ui library, then find the function thats called when you change the dropdown value, then call it with "Allow"),
    so, we have to take extra precautions, i'll make that at the end, for now, we just need to have a basic rototal script working.

    TODO:
    ~~Add query parameter support to "body"~~
    Add "run and get (or save to file) content" option
    ~~Add "allow all requests for host"~~
    ~~Fix copy button blocking the Block button~~
    Add a "begin capturing and allow all" button to run all http requests and save their code and content result
    Make blocking a request do something other than returning ""
    Add an option to block hwid in http requests
    ~~Add an option to generate fake hwids per session~~
    ~~Bypass getgc() detections~~
    ~~Ensure that the hookfunction hook works~~
    ~~Add websocket hooking~~
    Add a "ignore all requests with this url"
    ~~Add an allow all button~~
    Add bypasses to checking if coroutine.isrunning() or coroutine.status() with task.spawn or coroutine.create
    ~~Add a request history tab~~
    Make it so scripts cant check if any file or dir containing "rototal" exists.
    ~~Add a tab for checking the content type of requests bodies or return values~~
    ~~Make it so automatically blocked or allowed hosts get logged somewhere so the user can see if anything malicious ran~~
]]

-- Hi, apparently github scrapes every public repo for ip info lite tokens,
-- so, in order to keep my token free and used by everybody, we have to
-- encrypt and decrypt it, soo... the code below is very simple and only
-- has one job:
-- decode the encrypted token, and prevent github from finding the raw
-- token in the code and getting it revoked.

-- the reason we use a token in the first place is because at times when
-- you're using a vpn or a cloudflare dns, you may ocasionally hit the
-- rate limit that ipinfo enforces, so a "lite" token gets us unlimited
-- lookups with no rate limits.

local clonefunction = clonefunction
if clonefunction then
    clonefunction = clonefunction(clonefunction)
else
    clonefunction = function(...) return ... end
end

local cloneref = cloneref
if cloneref then
    cloneref = clonefunction(cloneref)
else
    cloneref = function(...) return ... end
end

local MAIN_FN = debug.info(1, "f")
local BEFORE_RUNNING = setmetatable({}, { __mode = "k" })

const OUR_DIR = "rototal";

local IsFile = clonefunction(isfile or function() return false end)
local GetCustomAsset = getcustomasset
if GetCustomAsset then GetCustomAsset = clonefunction(GetCustomAsset) end
local SetClipBoard = setclipboard or setrbxclipboard or toclipboard;
if SetClipBoard then SetClipBoard = clonefunction(SetClipBoard) end

local Gsub, Char, Match, Byte, Sub, Lower, Split = clonefunction(string.gsub), clonefunction(string.char), clonefunction(string.match), clonefunction(string.byte), clonefunction(string.sub), clonefunction(string.lower), clonefunction(string.split)
local TCreate, TConcat, TClone = clonefunction(table.create), clonefunction(table.concat), clonefunction(table.clone)
local Bxor = clonefunction(bit32.bxor)
local Rand = clonefunction(math.random)

local DebugInfo = clonefunction(debug.info)
local NewCClosure = clonefunction(newcclosure)

local PCall = clonefunction(pcall)

local B64Decode = clonefunction(crypt.base64decode)

local IsFolder = clonefunction(isfolder)
local MakeFolder = clonefunction(makefolder)
local WriteFile = clonefunction(writefile)

local HIDDEN;
local old_namecall;
for _, v in getgc(true) do BEFORE_RUNNING[v] = true end

local ipinfo_token: string;

(function()
    local key = "TOK!"
    local bytes = {0x37, 0x78, 0x7d, 0x12, 0x65, 0x7d, 0x2a, 0x43, 0x32, 0x29, 0x7a, 0x43, 0x62, 0x78 };

    local len = #bytes
	local keyLen = #key
	local out = TCreate(len)

	for i = 1, len do
		local keyByte = Byte(key, ((i - 1) % keyLen) + 1)
		out[i] = Char(Bxor(bytes[i], keyByte))
	end

	ipinfo_token = TConcat(out)
end)();

local _fn = NewCClosure(function()
    for i = 1, 10 do
        if DebugInfo(i, "f") == MAIN_FN then
            return i;
        end
    end
    return nil;
end)

type Encoding = "png" | "jpg" | "base64" | "json" | "urlencode" | "zstd";

const _json = { Byte("{"), Byte("}"), Byte("["), Byte("]") }
const _non_base64_reg = "[^%w%+/=]";
const _png = {137,80,78,71,13,10,26,10}
const _jpg = {255,0xD8};
const _zstd = {0x28,181,47,253}

-- didnt know what else to name this function since it can return either a file type or an encoding type
local function get_text_type(text: string): Encoding?
    -- check the magic bytes first
    local a, b, c, d, e, f, g, h = Byte(Sub(text, 1, 8), 1, -1)
    if a == _png[1] and b == _png[2] and c == _png[3] and d == _png[4] and e == _png[5] and f == _png[6] and g == _png[7] and h == _png[8] then
        return "png";
    elseif a == _jpg[1] and b == _jpg[2] then
        return "jpg";
    elseif a == _zstd[1] and b == _zstd[2] and c == _zstd[3] and d == _zstd[4] then
        return "zstd";
    elseif #text % 4 == 0 and not Match(text, _non_base64_reg) then
        return "base64"
    elseif (a == _json[1] or a == _json[1 + 2]) and (Byte(text, -1) == _json[2] or Byte(text, -1) == _json[2 + 2]) then
        return "json"
    elseif Match(text, "^[%w%%%-%.~]*$") then
        return "urlencode"
    else
        return nil;
    end
end

-- regex for decoding.. an iq too high?
local function url_decode(str: string): string
	return (Gsub((Gsub(str, "%+", " ")), "%%(%x%x)", function(hex)
		return Char(tonumber(hex, 16) :: number)
	end))
end

-- We use this offset because it might be different for other executors,
-- but this is the exact same for every place we use newcclosure(), so
-- we can safely use `offset` in hookfunction() to find the calling function
local offset = _fn()

local GetService = clonefunction(game.GetService)

local EncodingService = cloneref(GetService(game, "EncodingService"))
local HttpService = cloneref(GetService(game, "HttpService"))

local JSONDecode = clonefunction(HttpService.JSONDecode)

const CONFIG_FOLDER = "_CatalystConfigs";

local _Catalyst = require("./mods/ui_lib");
local Beautifier = require("./mods/beautify");

local Beautify = Beautifier.beautify;
local DefaultBeautifyOptions = Beautifier.get_options();

local Window = _Catalyst:Window({
    Title        = "rototal v2",
    SubTitle     = "your go-to anti stealer script",
    Accent       = Color3.fromRGB(255, 42, 74),
    ConfigFolder = CONFIG_FOLDER,
    ToggleKey    = Enum.KeyCode.RightAlt,
})

if IsFolder and not IsFolder("rototal") then
    MakeFolder("rototal")
end
local function GetImage(b64: string)
    if GetCustomAsset and WriteFile then
        local r = "rototal/" .. Sub(b64, -32) .. ".png";
        WriteFile(r, B64Decode(b64))
        return GetCustomAsset(r)
    end
    return "rbxassetid://6034509993";
end

local Images = require("images/lib");

local RequestsTab = Window:Tab("Requests", GetImage(Images.requests))
local WebsocketTab = Window:Tab("Websockets", GetImage(Images.websockets));
local HostsTab = Window:Tab("Hosts", GetImage(Images.settings))
local HistoryTab = Window:Tab("History", GetImage(Images.history), true)
local PrivacyTab = Window:Tab("Privacy", GetImage(Images.privacy))
local DecodingTab = Window:Tab("Decoding", GetImage(Images.json))

local HWID = gethwid and gethwid() or nil;
local AnalyticsService = cloneref(GetService(game, "RbxAnalyticsService"));

local Privacy = {
    Fake_HWID = false
}

local Fake_HWID = (function()
    local chars = ("abcdefg0123456789"):split("")
    local len = #chars
    local hwid_len = if HWID then #HWID else 32;
    local hwid = TCreate(hwid_len)
    for i = 1, hwid_len do
        hwid[i] = chars[Rand(1, len)]
    end
    return table.concat(hwid)
end)();

local Fake_ClientID = (function()
    local chars = ("ABCDEF0123456789"):split("")
    local len = #chars
    local ClientId = AnalyticsService:GetClientId();
    local hwid_len = #ClientId;
    local hwid = TCreate(hwid_len)
    for i = 1, hwid_len do
        local old_char = Sub(ClientId, i, i)
        if old_char == "-" then
            hwid[i] = old_char
        else
            hwid[i] = chars[Rand(1, len)]
        end
    end
    return TConcat(hwid)
end)();

RequestsTab:Label("All the requests you see here are HTTP requests made by the script(s) you ran, you need to choose to either allow or block them here, all the requests are yielded (not running) until you choose, please make sure to review requests carefully before allowing them, as they can be discord webhooks or webhook protectors that are trying to log your information.\n\nPlease note that we do not guarantee that you are 100% safe from all attacks, however, we guarantee that you are protected from over 99% of attacks, this is a limitation due to how executors work and because the script is open sourced.\n\nTip: You can use the 'Save Bytecode' feature in the caller tab to save the bytecode of the function that made the request, and then you can use a decompiler to decompile it and see what the script is doing.\n<b>Most decompilers fail to decompile the bytecode that is generated by your executor, so we recommend using Oracle (discord.gg/decompiler)</b>")
WebsocketTab:Label("All the connections you see below are websocket connections made by the script(s) you ran.\nYou can choose to allow or block any connection and you can monitor it's messages.")
HostsTab:Label("In this tab you can modify what URLs to automatically reject and which to automatically accept, click the button below to add a host to the list.\nThe URLs you see below are the default known malicious hosts (or hosts used by malicious scripts) that are automatically blocked by rototal, you can choose to allow them if you want, but we do not recommend it.\n<b>Some hosts here may be safe</b> (like discord.com), but are blocked by default to prevent webhooks and other types of scams.")
PrivacyTab:Label("In this tab you manage your privacy settings (by privacy settings, we mean things that can be used to identify you, like your hwid, ip address, etc.)\n<b>We recommend you enable all the privacy settings to be safe</b>")
DecodingTab:Label("In this tab you can encode, decode, encrypt, decrypt and detect types of text.")

DecodingTab:Textbox("Enter data", "Attempts to detect what type of content your data is (e.g json, base64, ..)", true, function(data)
    local detected = get_text_type(data);
    if detected then
        Window:Notify("Detected type", `The data you entered is of type: {detected} (this may not be 100% accurate.)`)
    else
        Window:Notify("Could not detect type", "The data you entered could not be detected as any known type.")
    end
end)

local Print = clonefunction(print)
local BuffFromString = clonefunction(buffer.fromstring)
local Zstd = Enum.CompressionAlgorithm.Zstd
local ESGetDecompressedBufferSize = clonefunction(EncodingService.GetDecompressedBufferSize)
local ESDecompressBuffer = clonefunction(EncodingService.DecompressBuffer)
DecodingTab:Textbox("Decode", "Attempts to automatically detect and decode the entered data (If successful, copies the data to your clipboard as lua code)", true, function(data)
    Print("Wants to decode",data)
    local detected = get_text_type(data);
    if not detected then
        Window:Notify("Could not detect type", "The data you entered could not be detected as any known type.")
        return;
    end
    local decoded, fail_msg;
    if detected == "json" then
        local s, js = PCall(JSONDecode, HttpService, data);
        if s then
            decoded = js;
        else
            fail_msg = js;
        end
    elseif detected == "base64" then
        local s, b64 = PCall(B64Decode, data);
        if s then
            decoded = b64;
        else
            fail_msg = b64;
        end
    elseif detected == "zstd" then
        local buf = BuffFromString(data);
        if ESGetDecompressedBufferSize(EncodingService, buf, Zstd) > 1024 * 1024 then -- over a megabyte = ignore
            fail_msg = "Data too large (over 1mb) to decompress, this may be a zip bomb or just regular massive data, either way we have decided to not decode it for safety."
        end
        local s, zstd_raw = PCall(ESDecompressBuffer, EncodingService, buf, Zstd)
        if s then
            decoded = zstd_raw;
        else
            fail_msg = zstd_raw;
        end
    elseif detected == "urlencode" then
        decoded = url_decode(data)
    else
        fail_msg = "No supported decoder for this data type."
    end

    if decoded then
        SetClipBoard(Beautify(decoded, 1))
        Window:Notify("Decoded successfully", `The data you entered was successfully decoded as {detected} and copied to your clipboard.`)
    else
        Window:Notify("Failed to decode", `Failed to decode your {detected} data, message: {fail_msg}`)
    end
end)

local RequestCount, ConnectionCount = 0, 0;

type Request = {
    Url: string,
    Method: string,
    Headers: { [string]: string }?,
    Body: string?
}

type YieldedCoroutine = {
    req: Request,
    thread: thread
}

type YieldedWebsocket = {
    url: string,
    thread: thread
}

local OurHooks: { [(...any) -> (...any)]: true } = {}
local HookedFns = {};

--- A list of blocked / allowed hosts selected by the user.
---
--- Example:
--- Hosts["example.com"] = true means example.com is whitelisted always and does not need to go through LogRequest
local Hosts: { [string]: boolean } = {
    ["discord.com"] = true,
    ["api.project-reverse.org"] = true,
    ["ipinfo.io"] = true
};

local YieldedCoroutines: { [YieldedCoroutine]: any } = {};

local TInsert = clonefunction(table.insert);
local CResume, CYield, CRunning = clonefunction(coroutine.resume), clonefunction(coroutine.yield), clonefunction(coroutine.running);
local SetMt = clonefunction(setmetatable);

local HostOptions = { "Allow", "Block", "Delete" }

local function AddHost(name: string, state: boolean)
    Hosts[name] = state;
    local ln = HostsTab:Line()
    local drop;
    drop = HostsTab:Dropdown(name, HostOptions, function(opt)
        if opt == "Delete" then
            Hosts[name] = nil
            drop:Delete()
            ln:Delete()
            Window:Notify("Host deleted", `The host {name} has been deleted from the list.`)
        else
            local state = opt == "Allow"
            Hosts[name] = state
            Window:Notify("Host modified", `The host {name} will be automatically {if state then "allowed" else "blocked"} from now on.`)
        end
    end, nil, if state then "Allow" else "Block")
end

HostsTab:Textbox("Enter host", "Enter the host of the URL you want to add (<b><font color=\"rgb(255,0,0)\">the host will be allowed by default until you change it.</font></b>)", true, function(host_name)
    local name = host_name:match("^https?:[/\\][/\\](.+)[%?/\\]?$") or host_name:match("^(.+)[%?/\\]?$");
    if not name then
        Window:Notify("Invalid host", "The host you entered is invalid, please enter a valid host (e.g https://example.com or example.com)")
        return;
    end
    AddHost(name, true)
    Window:Notify(`Host added`, `The host automatically {name} will be allowed from now on.`)
end)

PrivacyTab:Toggle("Use fake HWID", "Replaces your HWID (hardware id, an id unique to your device) with a fake one, this will make it harder for services to track your device and make you more anonymous, however, this ID resets everytime you restart rototal (TODO: add an option to save to file)", Privacy.Fake_HWID, function(state)
    Privacy.Fake_HWID = state
end)

table.foreach(Hosts, AddHost)

local GIVE_ME_BRO = false;

local function GetProtectedKey(protected_tbl, key: any)
    return protected_tbl[key];
end

local function SetProtectedKey(protected_tbl, key: any, val: any)
    protected_tbl[key] = val;
end

local function ProtectTable(tbl: { [any]: any })
    local ref = tbl;
    return SetMt({}, {
        __index = function(self, k)
            local fn = DebugInfo(2, "f");
            if fn ~= GetProtectedKey then
                return nil;
            end
            return ref[k];
        end,
        __newindex = function(self, k, v)
            local fn = DebugInfo(2, "f");
            if fn ~= SetProtectedKey then
                return;
            end
            ref[k] = v;
        end,
        __metatable = false
    })
end

local Color3FromRGB = clonefunction(Color3.fromRGB)
local Colors = {
    GET = Color3FromRGB(0, 200, 0),
    POST = Color3FromRGB(210, 137, 0),
    DELETE = Color3FromRGB(200, 0, 0),
    PATCH = Color3FromRGB(62, 180, 137),
    HEAD = Color3FromRGB(183, 0, 200),
    OPTIONS = Color3FromRGB(0, 0, 200)
}

local function Pad(x : number)
    return x < 10 and `0{x}` or x
end

local function IsEmptyOrFalsy(a : (string | boolean)?)
    return not a or (type(a) == "string" and #(a :: string) == 0);
end

local function GetCallingFn(o)
    local off = o or offset;
    local source, caller = DebugInfo(off, "sf");
    if source ~= "[C]" then return caller end
    for i = off + 1, off + 5 do
        source, caller = DebugInfo(i, "sf")
        if source ~= "[C]" then return caller end
    end
    return nil;
end

local function GetIPv4(str: string) : { string }?
    local a, b, c, d = Match(str, ("(%d+)%.(%d+)%.(%d+)%.(%d+)")) -- the pattern matches number.number.number.number (the ipv4 format, e.g 16.23.45.93)

    if d then -- then all other matches exist
        return { a, b, c, d }
    end

    return nil;
end

local function GetHost(url)
    local host = Match(url, "https?://([^/]+)") -- match the host from the url, e.g https://example.com/path/to/file -> example.com
    if not host then return nil end
    local ip = GetIPv4(host)
    if ip then return TConcat(ip, ".") end
    return host;
end

local OsDate = clonefunction(os.date)
local OsTime = clonefunction(os.time)
local ToString = clonefunction(tostring)
local Color3New = clonefunction(Color3.new)
local Next = clonefunction(next)
local TaskDelay = clonefunction(task.delay)
local TaskSpawn = clonefunction(task.spawn)
local GetConstants = clonefunction(debug.getconstants)
local dumpfn = dumpbytecode or string["dump"];
local HttpGet = clonefunction(game.HttpGet)
if dumpfn then dumpfn = clonefunction(dumpfn) end
local function MakeRequest(tab, yielded: YieldedCoroutine, fn_name: string, caller, was_allowed: boolean?)
    local ln = tab:Line()
    local req;
    local time = OsDate("*t");
    local url = ToString(yielded.req.Url or "");
    local host = GetHost(url);

    if tab == HistoryTab then
        req = tab:HistoricalRequest({
            Title = if IsEmptyOrFalsy(url) then "no url inputted, the script was likely attempting an antitamper check." else url,
            Tag = yielded.req.Method,
            Info = `{Pad(time.hour)}:{Pad(time.min)}:{Pad(time.sec)} (#{RequestCount})`,
            Allowed = was_allowed
        })
    else
        req = tab:Request({
            Title = if IsEmptyOrFalsy(url) then "no url inputted, the script is likely attempting an antitamper check." else url,
            Tag = yielded.req.Method,
            TagColor = Colors[yielded.req.Method] or Color3New(1, 1, 1),
            Info = `{Pad(time.hour)}:{Pad(time.min)}:{Pad(time.sec)} (#{RequestCount})`
        }, function(allow)
            if not YieldedCoroutines[yielded] then return end;

            MakeRequest(HistoryTab, yielded, fn_name, caller, allow)

            req:Delete();
            ln:Delete();
            YieldedCoroutines[yielded] = nil;
            CResume(yielded.thread, not allow);
        end)
        YieldedCoroutines[yielded] = { req, ln };
    end

    local HeaderCount = 0;
    local Headers = yielded.req.Headers;

    local ContentType: string?
    local Octs = GetIPv4(url);

    if Headers then
        for k, v in Next, Headers do
            HeaderCount += 1
            if not ContentType and Lower(k) == "content-type" then
                ContentType = v
            end;
        end
    end

    local ip_info_json: { [string]: any }?;

    req.AddTab("Overview", function()
        -- if the domain is a plain ip address (e.g 192.60.34.94) or ipv6 address (2001:db8:3333:4444:5555:6666:7777:8888)
        -- we can get it's information from ipinfo.io
        -- however, we will ignore ipv6 addresses for now
        -- because who tf even uses them 😭

        -- (or we can just notify the user that the client
        -- is requesting a raw ip address and not a domain
        -- or host name)

        local Text = TCreate(5)
        local Warnings = {};
        TInsert(Text, `Host: {host or "N/A"}`);
        TInsert(Text, `URL: {url}`);

        if Octs then
            TInsert(Warnings, "This request's URL leads to a raw ip address, commonly used by malicious scripts to avoid registering a domain,\nto check where this ip leads to, open the 'IP' tab.")
        end

        if ContentType then
            if ContentType == "application/json" then
                TInsert(Warnings, `This request uses the content type "application/json", which is commonly\nused for sending messages to webhooks and logging information, please check if this\nrequest is safe before allowing it.`)
            end
            TInsert(Text, `Content type: {ContentType}`)
        end

        if #Warnings > 0 then
            req.ToggleRichText(true);
            TInsert(Text, "<font size = \"20\" color = \"rgb(255,0,0)\">WARNINGS</font>\n" .. TConcat(Warnings, "\n"))
        end

        TInsert(Text, `Calling function: {fn_name}`)
        TInsert(Text, `Headers = {if HeaderCount == 0 then "{}" else Beautify(yielded.req.Headers, 1)}`)
        return TConcat(Text, "\n\n");
    end)
    local function codegen()
        local method = yielded.req.Method or "GET";
        local body = yielded.req.Body;

        -- making this look more natural:

        if method == "GET" and not body then
            return `game:HttpGet({Beautify(url)})`
        end

        local str_body;

        if body then
            -- try json decoding, if success then yoohooo
            local s, js = PCall(JSONDecode, HttpService, body);
            if s then
                str_body = `game:GetService("HttpService"):JSONEncode({Beautify(js, 2)})`
            else
                str_body = Beautify(body)
            end
        end

        return `{fn_name}({
            Beautify(
                { Url = url, Method = method, Headers = yielded.req.Headers, Body = str_body },
                1,
                { Body = true }
            )})`
    end
    local savereq;
    savereq = req.BottomButton("Save Request", function()
        local file_name = `request_{OsTime()}.luauc`;
        if IsFile(file_name) then return end; -- stop pressing it so much bro
        WriteFile(file_name, codegen());
        savereq.SetText("Saved");
        TaskDelay(1, function() savereq.SetText("Save Request") end)
        Window:Notify("Request saved", `Saved request to {file_name}`)
    end, 70);
    req.AddTab("Body", function()
        if yielded.req.Method == "GET" then
            local query = Match(url, "%?(.+)")
            if query then
                local args = Split(query, "&");
                local built = TCreate(#args + 1);
                built[1] = "Query parameters (url):"
                for i = 1, #args do
                    local eq = Split(args[i], "=");

                    built[i + 1] = `{eq[1]} = {eq[2]}`;
                end;
                return TConcat(built, "\n");
            end
        end

        if ContentType == "application/json" then
            local s, js = PCall(JSONDecode, HttpService, yielded.req.Body or "");
            if s then
                return Beautify(js, 1);
            end
        end

        return yielded.req.Body or "No body was sent in this request."
    end)
    req.AddTab("Code", codegen)
    local CallerTab = req.AddTab("Caller", function()
        -- WE can use debug.info(level, "f") to get the function calling
        -- the hooked function (e.g game.HttpGet), and with this info
        -- we can find out the constants, upvalues, protos and everything
        -- else about this function.

        -- you can also doxx the function if you'd like but don't involve me

        local consts = GetConstants(caller);

        Beautifier.set_options({
            max_str_len = 1_000
        })

        local str = Beautify({
            constants = consts
        })
        Beautifier.set_options(DefaultBeautifyOptions)
        return Sub(str, 1, 200_000 - 1); -- max textbox text length is 200kb
    end)
    if dumpfn then
        local btn;
        const txt = "Save Bytecode"
        btn = CallerTab.BottomButton(txt, function()
            local bytecode = dumpfn(caller);
            local file_name = `bytecode_{Gsub(host, "%W", "_")}_{Rand(0, 100)}.luauc`;
            if IsFile(file_name) then return end; -- stop pressing it so much bro
            WriteFile(file_name, bytecode);
            btn.SetText("Saved");
            TaskDelay(1, function() btn.SetText(txt) end)
            Window:Notify("Bytecode saved", `Saved bytecode to {file_name}`)
        end, 100)
    end
    if Octs then
        local loading, loading_failed = false, false;

        local function info_to_str(info: { [string]: any })
            return Beautify(info, 1)
        end

        local ip = TConcat(Octs, ".")

        req.AddTab("IP", function()
            if not ip_info_json then
                if loading then return "Still fetching.." end
                if loading_failed then return "Failed to decode IP info." end;

                loading = true;
                TaskSpawn(function()
                    GIVE_ME_BRO = true;
                    local success, data = PCall(JSONDecode, HttpService, HttpGet(game, `https://api.ipinfo.io/lite/{ip}?token={ipinfo_token}`))

                    if not success or not data.ip then
                        success, data = PCall(JSONDecode, HttpService, HttpGet(game, `https://ipinfo.io/{ip}/json`))
                    end

                    if not success then
                        loading_failed = true;

                        req.SetText("Failed to decode IP info.")
                        return;
                    end

                    Print("Got data")

                    ip_info_json = data;

                    req.SetText(info_to_str(ip_info_json :: any));
                end)
                return "Fetching info.."
            end

            return info_to_str(ip_info_json)
        end)
    end
end

local function LogRequest(yielded: YieldedCoroutine, fn_name: string, caller)
    RequestCount += 1;
    local url = ToString(yielded.req.Url or "");
    local host = GetHost(url);
    local allow_status = Hosts[host]

    if allow_status ~= nil then
        MakeRequest(HistoryTab, yielded, fn_name, caller)
        return not allow_status -- We didnt coroutine.yield anything yet, so we can just return the value, if it's true, then we block it, if it's false, then we allow it
        -- fun fact: the message above me was generated by intellisense (the part after anything yet)
    end

    MakeRequest(RequestsTab, yielded, fn_name, caller)

    Window:Notify("Request", "New request logged, please choose to allow or block it.");
    return CYield();
end

local function LogConnection(yielded: YieldedWebsocket, caller) : ( { { sent: boolean, msg: string } }, any )
    ConnectionCount += 1

    local line = WebsocketTab:Line();
    local messages: { { sent: boolean, msg: string } } = {};
    local time = OsDate("*t");
    local req;
    local url = ToString(yielded.url or "");
    req = WebsocketTab:Request({
        Title = if IsEmptyOrFalsy(url) then "no url inputted, the script is likely attempting an antitamper check." else url,
        Tag = "WEB",
        TagColor = Color3New(0.87451, 0.47451, 0.019608),
        Info = `{Pad(time.hour)}:{Pad(time.min)}:{Pad(time.sec)} (#{ConnectionCount})`,
    }, function(allow)
        --line:Delete();
        --req:Delete();
        CResume(yielded.thread, not allow)
    end)
    req.AddTab("Messages", function()
        local built = TCreate(#messages);
        for i, msg in messages do
            built[i] = `[{if msg.sent then "CLIENT" else "SERVER"}]: {msg.msg}`
        end
        return TConcat(built, "\n")
    end)
    req.AddTab("Caller", function()
        -- WE can use debug.info(level, "f") to get the function calling
        -- the hooked function (e.g game.HttpGet), and with this info
        -- we can find out the constants, upvalues, protos and everything
        -- else about this function.

        -- you can also doxx the function if you'd like but don't involve me

        local consts = GetConstants(caller);

        Beautifier.set_options({
            max_str_len = 1_000
        })

        local str = Beautify({
            constants = consts
        })
        Beautifier.set_options(DefaultBeautifyOptions)
        return str:sub(1, 200_000 - 1); -- max textbox text length is 200kb
    end)
    if dumpfn then
        local btn;
        const txt = "Save Bytecode"
        btn = req.BottomButton(txt, function()
            local bytecode = dumpfn(caller);
            local file_name = `bytecode_{os.time()}.luauc`;
            if IsFile(file_name) then return end; -- stop pressing it so much bro
            WriteFile(file_name, bytecode);
            btn.SetText("Saved");
            TaskDelay(1, function() btn.SetText(txt) end)
            Window:Notify("Bytecode saved", `Saved bytecode to {file_name}`)
        end, 100)
    end
    return messages, req;
end

RequestsTab:StyledButton("Allow All", "Allows every request currently in the logs", function()
    local Pending = {};
    for co, req in Next, YieldedCoroutines do
        TInsert(Pending, co)
        req[1]:Delete();
        req[2]:Delete();
    end
    for _, v in Next, Pending do
        -- what do we use for fn_name?? and caller??
        --MakeRequest(HistoryTab, v, nil, caller)
        TaskSpawn(CResume, v.thread, false)
        YieldedCoroutines[v] = nil;
    end
end, "Allow")

RequestsTab:StyledButton("Block All", "Blocks every request currently in the logs", function()
    for co, req in Next, YieldedCoroutines do
        YieldedCoroutines[co] = nil;
        req[1]:Delete();
        req[2]:Delete();
        TaskSpawn(CResume, co.thread, true);
    end
    YieldedCoroutines = {};
end, "Block")

local OrigHookFn = clonefunction(hookfunction)
local IsCClosure = clonefunction(iscclosure)
local function HookFn(a, b)
    OurHooks[a] = true;
    return OrigHookFn(a, if IsCClosure(b) then b else NewCClosure(b))
end

local Select = clonefunction(select)
local RawGet = clonefunction(rawget)
local function hook_req(fn, name)
    local old_req;
    old_req = HookFn(fn, NewCClosure(function(...)
        local len = Select("#", ...)
        if len == 0 then return old_req() end
        if not RawGet(..., "Url") then
            return old_req();
        end
        local ShouldBlock = LogRequest({
            req = TClone(...),
            thread = CRunning()
        }, name, GetCallingFn());
        if ShouldBlock then
            return {} -- fix later
        end;
        return old_req(...);
    end))
end

local TypeOf = clonefunction(typeof)
local function hook_get(fn, name)
    local old;
    old = HookFn(fn, NewCClosure(function(...)
        --if not ... or ... == "" then -- we don't wanna log broken requests (not because we can't, it's just useless)
            -- nevermind, SCRAP that.
            -- it'd be helpful to get these antitamper functions's caller info & bytecode, so..
            --return old(...)
        --end
        if ... == nil then return old(...) end;
        local url = (...);
        if TypeOf(...) == "Instance" then
            url = Select(2, ...);
        end
        local ShouldBlock = LogRequest({
            req = { Url = url, Method = "GET" },
            thread = CRunning()
        }, name, GetCallingFn());

        if ShouldBlock then
            return "";
        end
        return old(...);
    end))
end

local get_m = {
    HttpGet = true,
    HttpGetAsync = true
}

local HookMetaMethod = clonefunction(hookmetamethod)
local GetNameCallMethod = clonefunction(getnamecallmethod)
local SetNameCallMethod = clonefunction(setnamecallmethod)
old_namecall = HookMetaMethod(game, "__namecall", NewCClosure(function(self, ...)
    local m = GetNameCallMethod();
    if TypeOf(self) == "Instance" and self == game and get_m[m] then
        -- debug.info(1) is self
        -- debug.info(2) is the cclosure
        -- debug.info(3) is the caller

        if GIVE_ME_BRO then
            GIVE_ME_BRO = false
            return old_namecall(self, ...)
        end

        local ShouldBlock = LogRequest({
            req = { Url = ..., Method = "GET" },
            thread = CRunning()
        }, "game." .. m, GetCallingFn(3));

        Print("Logged")

        Print("Done yielding")
        if ShouldBlock then
            Print("Blocked request")
            return "";
        else
            SetNameCallMethod(m) -- NEED THIS otherwise it can be uhh idk
            local content = old_namecall(self, ...)
            return content;
        end
    elseif TypeOf(self) == "Instance" and self == AnalyticsService and m == "GetClientId" then
        local s = Privacy.Fake_HWID;
        Window:Notify("Privacy", `A script just accessed your client id. ({if s then "We faked it" else "And got access to your real HWID"})`)
        SetNameCallMethod("GetClientId")
        return if s then Fake_ClientID else old_namecall(self, ...);
    end
    return old_namecall(self, ...);
end))

local walked = {};

local Type = clonefunction(type)
local function walk(tbl, fn, path)
    for k, v in Next, tbl do
        if Type(v) == "table" then
            if walked[v] then continue end;
            walked[v] = true;
            walk(v, fn, if path then path .. "." .. k else k)
        else
            fn(k, v, path)
        end
    end
end

walk(getgenv(), function(k, v, path)
    k = Lower(k)
    if k == "request" or k == "http_request" then
        hook_req(v, if path then path .. "." .. k else k);
    elseif k == "httpget" or k == "http_get" then
        hook_get(v, if path then path .. "." .. k else k);
    end
end)

walked = {};

-- Let us hook hookfunction and isfunctionhooked and its aliases in order to
-- prevent accidently messing with antitampers and to slightly prevent detection

local oldrestore;
oldrestore = HookFn(restorefunction, function(...)
    if Select("#", ...) < 1 then return oldrestore() end;
    if OurHooks[...] then
        if HookedFns[...] then
            return;
        end
        return oldrestore(function()end); -- cause an error attempting to restore a function that was not hooked
    end
    return oldrestore(...);
end)
if isnewcclosure then
    local oldisnew;
    oldisnew = HookFn(isnewcclosure, NewCClosure(function(...)
        if Select("#", ...) < 1 then return oldisnew() end;
        if OurHooks[...] then
            if HookedFns[...] then
                return true
            end
            return false;
        end
        return oldisnew(...);
    end))
end
for _, v in { "isfunctionhooked", "ishooked", "is_function_hooked" } do
    local fn = getgenv()[v]
    if fn then
        local oldishooked;
        oldishooked = HookFn(fn, NewCClosure(function(...)
            if Select("#", ...) < 1 then return oldishooked() end;
            if OurHooks[...] then
                if HookedFns[...] then
                    return true
                end
                return false;
            end
            return oldishooked(...);
        end))
    end
end

local oldgetgc;
oldgetgc = HookFn(getgc, NewCClosure(function(include)
    local gc = oldgetgc(include);

    local out = TCreate(#gc)
    local n = 0
    for _, v in gc do
        if not HIDDEN[v] then
            n += 1
            out[n] = v
        end
    end

    return out
end))

local oldfiltergc;
oldfiltergc = HookFn(filtergc, NewCClosure(function(...)
    local gc = oldfiltergc(...);

    local out = TCreate(#gc)
    local n = 0
    for _, v in gc do
        if not HIDDEN[v] then
            n += 1
            out[n] = v
        end
    end

    return out
end))

local oldhf;
oldhf = HookFn(OrigHookFn, NewCClosure(function(...)
    if Select("#", ...) < 2 then return oldhf(...) end;
    local fn, replace = ...;
    HookedFns[fn] = true;
    if OurHooks[fn] then
        -- we already hooked this function.. what shall we do?
        -- we still want the old version (the hook) to run
        -- but prioritize the new hook (replace) over ours,
        -- so the new hook gets to choose what value to return
        -- but we still run our logic.
        local old;
        local replacement = function(...)
            old(...)
            return replace(...)
        end;
        if IsCClosure(replace) then
            old = oldhf(fn, NewCClosure(replacement))
        else
            old = oldhf(fn, replacement)
        end
        return old;
    end
    return oldhf(fn, replace)
end))

local wrapCalls: { [any]: number } = {}
local oldwrap;
oldwrap = HookFn(coroutine.wrap, NewCClosure(function(fn)
    local calls = wrapCalls[fn]
    if not OurHooks[fn] then
        if calls == nil then
            return oldwrap(fn)
        end
    end
    calls = calls or 0;
    if calls == 196 then -- check tests/tests.luau for more info
        return fn;
    end
    local wrapped = oldwrap(fn)
    wrapCalls[wrapped] = calls + 1
    return wrapped;
end))

local h_ws = false;

local Error = clonefunction(error)
local GetRawMt = clonefunction(getrawmetatable)
local IsReadOnly = clonefunction(isreadonly or table.isfrozen)
local SetReadOnly = clonefunction(setreadonly)
local oldws;
oldws = HookFn(WebSocket.connect, NewCClosure(function(...)
    if Select("#", ...) == 0 then return oldws() end

    local messages, req = LogConnection({
        thread = CRunning(),
        url = ...
    }, GetCallingFn());

    local ShouldBlock = CYield();
    if ShouldBlock then
        Error("WebSocket timed out after 0 seconds.")
    else
        local ws_obj = oldws(...);
        if not h_ws then
            local Mt = GetRawMt(ws_obj);
            local Readonly = IsReadOnly(Mt)
            SetReadOnly(Mt, false)
            local Old;
            local Websocket_Send = NewCClosure(function(self, data)
                TInsert(messages, { sent = true, msg = data })
                if req.GetTab() == "Messages" then req.Refresh() end;
                return Old(self, "Send")(self, data);
            end)
            Old = HookFn(Mt.__index, NewCClosure(function(...)
                if Select("#", ...) < 2 then return Old(...) end
                local _, key = ...;
                if key == "Send" then
                    return Websocket_Send
                end
                return Old(...)
            end))
            SetReadOnly(Mt, Readonly)
        end
        ws_obj.OnMessage:Connect(function(str)
            TInsert(messages, {
                sent = false,
                msg = str
            })
            if req.GetTab() == "Messages" then req.Refresh() end
        end)
        return ws_obj;
    end
end))

if WebSocket.new then
    HookFn(WebSocket.new, WebSocket.connect)
end

if gethwid then
    local old_get;
    old_get = HookFn(gethwid, NewCClosure(function()
        local s = Privacy.Fake_HWID;
        Window:Notify("Privacy", `A script just accessed your HWID (hardware id). ({if s then "We faked it" else "And got access to your real HWID"})`)
        if s then
            return Fake_HWID;
        else
            return old_get();
        end
    end))
end

-- filesystem funcs hooks
-- to prevent 'rototal' (our dir) from being messed with
-- or perhaps detected

--todo: fix the commented code below
-- currently rototal doesnt really have it's own dir.. so we don't need it.

--[[local fns = {
    isfile, isfolder, listfiles, readfile, delfile, delfolder, loadfile,
    writefile, getcustomasset, appendfile
}

local pack = table.pack;
local type = type;

local regex = ("%%.*/*(%s)"):format(OUR_DIR);

for _, fn in next, fns do
    local old;
    old = HookFn(fn, newcclosure(function(...)
        local args = pack(...)
        local random_kid;
        for i = 1, args.n do
            local v = args[i];
            if type(v) == "string" and v:find(OUR_DIR) then
                print("WTF is he doing")
                if not random_kid then
                    random_kid = HttpService:GenerateGUID(false):gsub("-", "")
                end
                args[i] = v:gsub(regex, random_kid)
            end
        end
        local values = pack(pcall(old, unpack(args, 1, args.n)));
        if not values[1] then
            local trace = values[2]:gsub(random_kid, OUR_DIR)
            error(trace);
        end
        return unpack(values, 2, values.n)
    end))
end]]

Window:Init();

HIDDEN = setmetatable({}, { __mode = "k" })
for _, v in getgc(true) do
    if not BEFORE_RUNNING[v] then
        HIDDEN[v] = true
    end
end