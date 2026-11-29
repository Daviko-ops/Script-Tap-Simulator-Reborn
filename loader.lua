-- Check for table that is shared between executions.
if not shared then
	return warn("No shared, no script.")
end

-- Initialize Luraph globals if they do not exist.
loadstring("getfenv().LPH_NO_VIRTUALIZE = function(...) return ... end")()
getfenv().PP_SCRAMBLE_NUM = function(...) return ... end
getfenv().PP_SCRAMBLE_STR = function(...) return ... end
getfenv().PP_SCRAMBLE_RE_NUM = function(...) return ... end

-- Constants.
local BASE_SCRIPT_URL = "https://raw.githubusercontent.com/Daviko-ops/Script-Tap-Simulator-Reborn/refs/heads/main/main.lua"

-- Services.
local playersService = game:GetService("Players")

---Fetch latest script source with cache-busting query.
---@param url string
---@return string
local function fetchSource(url)
	local requestFn = request or syn and syn.request or http_request
	if not requestFn then
		error("Executor does not expose a compatible request function.")
	end

	local freshUrl = url .. "?t=" .. tostring(os.time())
	local response = requestFn({
		Url = freshUrl,
		Method = "GET",
		Headers = {
			["Cache-Control"] = "no-cache"
		}
	})

	if not response or response.StatusCode ~= 200 or not response.Body then
		error("HTTP request failed with status: " .. tostring(response and response.StatusCode))
	end

	return response.Body
end

---Error handler for loader execution.
---@param err string
local function onLoaderError(err)
	warn("TapSimReborn Loader failed.")
	warn(err)
	warn(debug.traceback())
end

---Bootstrap and execute the main payload.
local function bootstrap()
	local localPlayer = playersService.LocalPlayer
	if not localPlayer then
		playersService.PlayerAdded:Wait()
	end

	if shared.TapSimReborn and shared.TapSimReborn.detach then
		shared.TapSimReborn.detach()
	end

	local source = fetchSource(BASE_SCRIPT_URL)
	local chunk, compileErr = loadstring(source, "@TapSimReborn")
	if not chunk then
		error("Compile error: " .. tostring(compileErr))
	end

	chunk()
end

xpcall(bootstrap, onLoaderError)
