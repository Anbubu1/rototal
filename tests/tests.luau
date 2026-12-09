local function fn2(arg) -- detects if a function was hooked with a newcclosure
    for i = 1, 197 do
        local ok2, result = pcall(function()
            return coroutine.wrap(arg)
        end)

        if not ok2 then
            print("igottampered")
        end

        if type(result) == "function" then
            arg = result
        end
    end

    local ok2, result = pcall(arg)
    if tostring(result or ""):find("C stack overflow") then
        return true
    end
    return false
end