--!nolint

local clonefunction = clonefunction
if clonefunction then
    clonefunction = clonefunction(clonefunction)
else
    clonefunction = function(...) return ... end
end

const MAX_TABLE_DEPTH = 5;

local Options = {
    max_str_len = nil
}

local Beautify;
local Insert = clonefunction(table.insert);
local Seen = {};
local MinifyTables = false;

local function IsWeird(Key)
    return type(Key) ~= "string" or #Key == 0 or Key:match("[^_%w]") or Key:match("^%d") --> Has non english character or starts with a number
end

local Aliases = {}

for k, v in next, math do
    if type(v) == "number" and not math.isnan(v) then
        Aliases[v] = `math.{k}`
        Aliases[-v] = `-math.{k}`
    end
end

local StrReplacements = {
    ['\n'] = '\\n',
    ['\b'] = '\\b',
    ['\t'] = '\\t',
    ['\v'] = '\\v',
    ['\f'] = '\\f',
    ['"'] = '\\"',
    ['\r'] = '\\r',
    ['\\'] = '\\\\'
}


for i = 0, 31 do
    StrReplacements[string.char(i)] = string.format("\\x%02x", i)
end

for i = 127, 255 do
    StrReplacements[string.char(i)] = string.format("\\x%02x", i)
end

local Next = clonefunction(next)
local TConcat = clonefunction(table.concat)
local DebugInfo = clonefunction(debug.info)
local GetMt = clonefunction(getmetatable)
local ToString = clonefunction(tostring)
local IsNaN = clonefunction(math.isnan)

local Rep, Gsub, Sub = clonefunction(string.char), clonefunction(string.format), clonefunction(string.rep), clonefunction(string.gsub), clonefunction(string.sub)

local Types = {
    ['table'] = function(Data, Indent: number, DontBeautify: { any }?, Depth: number?)
        local x = Seen[Data];
        local d = Depth or 0;

        if x then return `--[[circular reference]]` end
        if d > MAX_TABLE_DEPTH then return `--[[could not explore any deeper]]` end

        Seen[Data] = true;

        local NewLine, Tab = MinifyTables and ' ' or '\n', MinifyTables and '' or string.rep('    ', Indent)
        local Count, Dict = 0, nil;

        local Result = {}
        local Base = NewLine .. Tab;

        local DontBeautify = DontBeautify or {};

        for k, v in Next, Data do
            Count += 1

            if Count ~= k then
                Dict = true
            end

            if Count == k and not Dict then
                Insert(Result, if DontBeautify[k] then v else Beautify(v, Indent + 1, DontBeautify, d + 1))
            else
                Insert(Result, `{IsWeird(k) and `[{Beautify(k, Indent, DontBeautify, d + 1)}]` or k} = {if DontBeautify[k] then v else Beautify(v, Indent + 1, DontBeautify, d + 1)}`)
            end
        end

        if Count == 0 then
            return '{}'; -- short circuiting stuff or whatever
        end

        return `\{{Base}{TConcat(Result, "," .. Base)}{NewLine}{Rep("    ", Indent - 1)}\}`
    end,
    ['string'] = function(Data)
        local Replaced = Gsub(Data, '[\n\b\t\v\f"\r\\\0-\31\127-\255]', StrReplacements)

        local len = Options.max_str_len
        if len and #Replaced > len then
            local count = 1000;
            return `"{Sub(Replaced, 1, count)}...({#Replaced - count} bytes remaining)`
        end

        return `"{Replaced}"`;
    end,
    ['function'] = function(Data)
        local l, n, a, a2 = DebugInfo(Data, "lna");
        return `<function({a} params{a2 and ", ..." or ""}):name={n == "" and "???" or n},l={l}>`
    end,
    ['userdata'] = function(Data)
        local mt = GetMt(Data)

        if mt ~= nil then
            return `<userdata:{ToString(Data)}:has_mt>`
        end

        return `<userdata:{ToString(Data)}>`
    end,
    ['number'] = function(Data)
        if IsNaN(Data) then
            return "math.nan"
        end
        return Aliases[Data] or ToString(Data)
    end,
}

local TypeOf = clonefunction(typeof)

-- DontBeautify is a table of keys to NOT beautify, and to just pass in raw (uses tostring if not a string value)
Beautify = function(Data : any, Indent : number?, DontBeautify: { [any]: boolean }?)
    local Thing = (Types[TypeOf(Data)] or ToString)(Data, Indent or 1, DontBeautify)
    Seen = {};
    return Thing;
end

return {
    beautify = Beautify,
    set_options = function(a)
        Options = a
    end,
    get_options = function()
        return Options
    end
}