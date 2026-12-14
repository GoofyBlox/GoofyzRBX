-- open source
repeat task.wait() until game:IsLoaded()

local LocalPlayer = game:GetService("Players").LocalPlayer

-- Re-executing used to stack another namecall and __index layer every time.
-- The attribute lives on the Player instance, so it dies with the session.
if LocalPlayer:GetAttribute("VortexBypassApplied") then
    return
end
LocalPlayer:SetAttribute("VortexBypassApplied", true)

local oldNamecall
oldNamecall = hookmetamethod(game, "__namecall", newcclosure(function(self, ...)
    local method = getnamecallmethod()

    if method == "Kick" or method == "kick" then
        return
    end

    if method == "FireServer" or method == "InvokeServer" then
        local first = ...
        if typeof(first) == "string" then
            local s = first:lower()
            if s:find("detect") or s:find("cheat") or s:find("flag")
            or s:find("kick") or s:find("adonis") or s:find("disconnect")
            or s:find("namecall") or s:find("instance") then
                return
            end
        end
    end

    return oldNamecall(self, ...)
end))

-- The GC scans below walk every function and table in the client. Doing that
-- in one frame is what froze phones at load, so they yield on a time budget.
local SCAN_BUDGET = 0.004
local scanDeadline = os.clock() + SCAN_BUDGET

local function pace()
    if os.clock() > scanDeadline then
        task.wait()
        scanDeadline = os.clock() + SCAN_BUDGET
    end
end

for _, obj in getgc(true) do
    pace()
    if typeof(obj) == "table" then
        local detected = rawget(obj, "Detected")
        local kill = rawget(obj, "Kill")
        local disconnect = rawget(obj, "Disconnect")

        if typeof(detected) == "function" then
            hookfunction(detected, newcclosure(function()
                return true
            end))
        end

        if typeof(kill) == "function" then
            hookfunction(kill, newcclosure(function() end))
        end

        if typeof(disconnect) == "function" then
            hookfunction(disconnect, newcclosure(function() end))
        end
    end
end

for _, func in getgc() do
    pace()
    if typeof(func) == "function" and islclosure(func) then
        local ok, constants = pcall(debug.getconstants, func)
        if ok then
            for _, c in constants do
                if typeof(c) == "string" then
                    if c:find("Tamper Protection") or c:find("0x")
                    or c == "TableCheck" or c:find("namecallInstance") then
                        pcall(hookfunction, func, newcclosure(function() end))
                        break
                    end
                end
            end
        end
    end
end

-- getrawmetatable(LocalPlayer) is the metatable every Instance shares, so an
-- __index hook there runs on every property read in the whole game. Hooking
-- the Kick function itself blocks the same call without that cost; the
-- __index hook stays only as a fallback for executors where that fails.
local kickHooked = false
if typeof(hookfunction) == "function" then
    kickHooked = pcall(function()
        hookfunction(LocalPlayer.Kick, newcclosure(function() end))
    end)
end

if not kickHooked then
    local mt = getrawmetatable(LocalPlayer)
    if mt then
        setreadonly(mt, false)
        local oldIndex = mt.__index
        mt.__index = newcclosure(function(self, key)
            if key == "Kick" then
                return function() end
            end
            return oldIndex(self, key)
        end)
        setreadonly(mt, true)
    end
end

print("Vortex Hub | Bypass Anti Cheat Enabled")
