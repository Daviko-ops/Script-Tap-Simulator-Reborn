if not shared then
	return warn("No shared, no script.")
end

loadstring("getfenv().LPH_NO_VIRTUALIZE = function(...) return ... end")()
getfenv().PP_SCRAMBLE_NUM = function(...) return ... end
getfenv().PP_SCRAMBLE_STR = function(...) return ... end
getfenv().PP_SCRAMBLE_RE_NUM = function(...) return ... end

local TapSimReborn = {
	running = false,
	connections = {},
	threads = {},
	remotes = { tap = nil, rebirth = nil, hatch = nil, craft = nil, dig = nil, treasure = nil },
	config = {
		autoTap = false,
		autoRebirth = false,
		rebirthAmount = 1,
		autoHatch = false,
		selectedEgg = "",
		hatchMode = "Single",
		autoGold = false,
		autoDiamond = false,
		autoRainbow = false,
		autoTreasure = false,
		autoDig = false
	}
}

-- Constants.
local GUI_NAME = "Potent_TapSimReborn"

-- Services.
local playersService = game:GetService("Players")
local replicatedStorage = game:GetService("ReplicatedStorage")
local userInputService = game:GetService("UserInputService")
local virtualInputManager = game:GetService("VirtualInputManager")
local workspaceService = game:GetService("Workspace")
local coreGui = game:GetService("CoreGui")

-- State.
local localPlayer = playersService.LocalPlayer
local screenGui = nil

---Track connection for cleanup.
---@param conn RBXScriptConnection
local function trackConn(conn)
	table.insert(TapSimReborn.connections, conn)
	return conn
end

---Spawn and track loop thread.
---@param fn function
local function spawnLoop(fn)
	local thread = task.spawn(fn)
	table.insert(TapSimReborn.threads, thread)
	return thread
end

---Fire or invoke remote safely.
---@param remote Instance
local function fireRemote(remote, ...)
	if not remote then
		return
	end
	if remote:IsA("RemoteEvent") then
		remote:FireServer(...)
	elseif remote:IsA("RemoteFunction") then
		task.spawn(remote.InvokeServer, remote, ...)
	end
end

---Scan ReplicatedStorage and GC for game remotes.
local function scanRemotes()
	local r = TapSimReborn.remotes
	for _, obj in ipairs(replicatedStorage:GetDescendants()) do
		if obj:IsA("RemoteEvent") or obj:IsA("RemoteFunction") then
			local n = string.lower(obj.Name)
			if string.find(n, "tap") or string.find(n, "click") then
				r.tap = r.tap or obj
			elseif string.find(n, "rebirth") then
				r.rebirth = r.rebirth or obj
			elseif string.find(n, "hatch") or string.find(n, "egg") then
				r.hatch = r.hatch or obj
			elseif string.find(n, "craft") or string.find(n, "golden") or string.find(n, "rainbow") or string.find(n, "diamond") or string.find(n, "upgrade") then
				r.craft = r.craft or obj
			elseif string.find(n, "dig") or string.find(n, "shovel") or string.find(n, "excavat") then
				r.dig = r.dig or obj
			elseif string.find(n, "treasure") or string.find(n, "chest") or string.find(n, "thanksgiving") then
				r.treasure = r.treasure or obj
			end
		end
	end

	if getgc then
		for _, tbl in ipairs(getgc(true)) do
			if typeof(tbl) == "table" then
				for k, v in pairs(tbl) do
					if typeof(k) == "string" and typeof(v) == "Instance" and (v:IsA("RemoteEvent") or v:IsA("RemoteFunction")) then
						local lk = string.lower(k)
						if not r.tap and (string.find(lk, "tap") or string.find(lk, "click")) then
							r.tap = v
						elseif not r.rebirth and string.find(lk, "rebirth") then
							r.rebirth = v
						elseif not r.hatch and string.find(lk, "egg") then
							r.hatch = v
						elseif not r.dig and string.find(lk, "dig") then
							r.dig = v
						elseif not r.treasure and string.find(lk, "treasure") then
							r.treasure = v
						end
					end
				end
			end
		end
	end
end

---Get HumanoidRootPart if alive.
---@return BasePart?
local function getRoot()
	local char = localPlayer.Character
	return char and char:FindFirstChild("HumanoidRootPart")
end

---Collect available egg names from Workspace.
---@return table
local function getEggs()
	local list, seen = {}, {}
	for _, obj in ipairs(workspaceService:GetDescendants()) do
		if (obj:IsA("Model") or obj:IsA("Folder")) and string.find(string.lower(obj.Name), "egg") and not seen[obj.Name] then
			seen[obj.Name] = true
			table.insert(list, obj.Name)
		end
	end
	table.sort(list)
	if #list > 0 and TapSimReborn.config.selectedEgg == "" then
		TapSimReborn.config.selectedEgg = list[1]
	end
	return list
end

---Auto craft 5 duplicate pets into Gold, Diamond, or Rainbow.
---@param targetTier string
local function craftPets(targetTier)
	if not getgc or not TapSimReborn.remotes.craft then
		return
	end
	local buckets = {}
	for _, item in ipairs(getgc(true)) do
		if typeof(item) == "table" then
			local name = rawget(item, "Name") or rawget(item, "PetName") or rawget(item, "Id")
			local tier = rawget(item, "Tier") or rawget(item, "Type") or rawget(item, "RarityType") or "Normal"
			local uid = rawget(item, "UID") or rawget(item, "UUID") or rawget(item, "Key")
			if typeof(name) == "string" and uid and not rawget(item, "Locked") then
				local ok = (targetTier == "Gold" and (tier == "Normal" or tier == "Basic" or tier == 1))
					or (targetTier == "Diamond" and (tier == "Gold" or tier == "Golden" or tier == 2))
					or (targetTier == "Rainbow" and (tier == "Diamond" or tier == 3))
				if ok then
					local key = name .. "_" .. tostring(tier)
					buckets[key] = buckets[key] or {}
					table.insert(buckets[key], uid)
				end
			end
		end
	end
	for _, uids in pairs(buckets) do
		if #uids >= 5 then
			local batch = { uids[1], uids[2], uids[3], uids[4], uids[5] }
			fireRemote(TapSimReborn.remotes.craft, batch, targetTier)
			fireRemote(TapSimReborn.remotes.craft, targetTier, batch)
			task.wait(0.15)
		end
	end
end

---Find active Thanksgiving treasure spot or map target coordinates.
---@return BasePart?
local function findTreasure()
	for _, obj in ipairs(workspaceService:GetDescendants()) do
		local n = string.lower(obj.Name)
		if string.find(n, "treasure") or string.find(n, "digspot") or string.find(n, "buried") or string.find(n, "thanksgiving") or string.find(n, "xmark") then
			if obj:IsA("BasePart") and obj.Transparency < 1 then
				return obj
			elseif obj:IsA("Model") then
				local p = obj.PrimaryPart or obj:FindFirstChildWhichIsA("BasePart")
				if p then
					return p
				end
			end
		end
		if (obj:IsA("ProximityPrompt") or obj:IsA("ClickDetector")) and obj.Parent and obj.Parent:IsA("BasePart") then
			local pn = string.lower(obj.Parent.Name)
			local an = obj:IsA("ProximityPrompt") and string.lower(obj.ActionText .. obj.ObjectText) or ""
			if string.find(pn, "treasure") or string.find(pn, "chest") or string.find(pn, "dig") or string.find(an, "dig") or string.find(an, "treasure") then
				return obj.Parent
			end
		end
	end

	for _, box in ipairs({ localPlayer.Character, localPlayer:FindFirstChildOfClass("Backpack") }) do
		if box then
			for _, tool in ipairs(box:GetChildren()) do
				if tool:IsA("Tool") and string.find(string.lower(tool.Name), "map") then
					local pos = tool:GetAttribute("TargetPosition") or tool:GetAttribute("Position") or tool:GetAttribute("Location")
					if typeof(pos) == "Vector3" then
						local p = Instance.new("Part")
						p.CFrame = CFrame.new(pos)
						return p
					end
				end
			end
		end
	end
	return nil
end

---Automate digging prompts, remotes, and minigame bar/mash UI.
local function runDigMinigame()
	if TapSimReborn.remotes.dig then
		fireRemote(TapSimReborn.remotes.dig)
		fireRemote(TapSimReborn.remotes.dig, "Dig")
	end

	local root = getRoot()
	if root then
		for _, desc in ipairs(workspaceService:GetDescendants()) do
			if desc:IsA("ProximityPrompt") and desc.Enabled and desc.Parent and desc.Parent:IsA("BasePart") then
				if (desc.Parent.Position - root.Position).Magnitude <= 25 and fireproximityprompt then
					fireproximityprompt(desc)
				end
			elseif desc:IsA("ClickDetector") and desc.Parent and desc.Parent:IsA("BasePart") then
				if (desc.Parent.Position - root.Position).Magnitude <= 25 and fireclickdetector then
					fireclickdetector(desc)
				end
			end
		end
	end

	local pGui = localPlayer:FindFirstChildOfClass("PlayerGui")
	if not pGui then
		return
	end

	for _, gui in ipairs(pGui:GetChildren()) do
		if gui:IsA("ScreenGui") and gui.Enabled then
			local gn = string.lower(gui.Name)
			if string.find(gn, "dig") or string.find(gn, "treasure") or string.find(gn, "minigame") or string.find(gn, "excavat") then
				local cursor, zone = nil, nil
				for _, el in ipairs(gui:GetDescendants()) do
					if el:IsA("GuiObject") and el.Visible then
						local en = string.lower(el.Name)
						if string.find(en, "cursor") or string.find(en, "pointer") or string.find(en, "indicator") or string.find(en, "needle") then
							cursor = el
						elseif string.find(en, "target") or string.find(en, "zone") or string.find(en, "green") or string.find(en, "sweet") or string.find(en, "hit") then
							zone = el
						elseif el:IsA("GuiButton") and (string.find(en, "dig") or string.find(en, "tap") or string.find(en, "hit")) and firesignal then
							firesignal(el.Activated)
							firesignal(el.MouseButton1Click)
						end
					end
				end

				local shouldClick = true
				if cursor and zone then
					local cp, cs, zp, zs = cursor.AbsolutePosition, cursor.AbsoluteSize, zone.AbsolutePosition, zone.AbsoluteSize
					shouldClick = (cp.X + cs.X >= zp.X) and (cp.X <= zp.X + zs.X) and (cp.Y + cs.Y >= zp.Y) and (cp.Y <= zp.Y + zs.Y)
				end
				if shouldClick then
					virtualInputManager:SendMouseButtonEvent(0, 0, 0, true, game, 1)
					task.wait(0.02)
					virtualInputManager:SendMouseButtonEvent(0, 0, 0, false, game, 1)
				end
			end
		end
	end
end

---Start automation loops.
local function startLoops()
	spawnLoop(function()
		while TapSimReborn.running do
			if TapSimReborn.config.autoTap then
				if TapSimReborn.remotes.tap then
					fireRemote(TapSimReborn.remotes.tap)
				else
					virtualInputManager:SendMouseButtonEvent(0, 0, 0, true, game, 1)
					virtualInputManager:SendMouseButtonEvent(0, 0, 0, false, game, 1)
				end
			end
			task.wait(0.03)
		end
	end)

	spawnLoop(function()
		while TapSimReborn.running do
			if TapSimReborn.config.autoRebirth then
				fireRemote(TapSimReborn.remotes.rebirth, TapSimReborn.config.rebirthAmount)
			end
			task.wait(0.5)
		end
	end)

	spawnLoop(function()
		while TapSimReborn.running do
			if TapSimReborn.config.autoHatch and TapSimReborn.config.selectedEgg ~= "" then
				local mode = TapSimReborn.config.hatchMode == "Triple" and 3 or (TapSimReborn.config.hatchMode == "Max" and 8 or 1)
				fireRemote(TapSimReborn.remotes.hatch, TapSimReborn.config.selectedEgg, mode)
			end
			task.wait(0.25)
		end
	end)

	spawnLoop(function()
		while TapSimReborn.running do
			if TapSimReborn.config.autoGold then
				craftPets("Gold")
			end
			if TapSimReborn.config.autoDiamond then
				craftPets("Diamond")
			end
			if TapSimReborn.config.autoRainbow then
				craftPets("Rainbow")
			end
			task.wait(1)
		end
	end)

	spawnLoop(function()
		while TapSimReborn.running do
			if TapSimReborn.config.autoTreasure then
				local bp = localPlayer:FindFirstChildOfClass("Backpack")
				local char = localPlayer.Character
				if bp and char then
					for _, item in ipairs(bp:GetChildren()) do
						if item:IsA("Tool") and string.find(string.lower(item.Name), "map") then
							item.Parent = char
							break
						end
					end
				end

				local target = findTreasure()
				local root = getRoot()
				if target and root then
					if (root.Position - target.Position).Magnitude > 8 then
						root.CFrame = target.CFrame + Vector3.new(0, 3, 0)
						task.wait(0.2)
					end
					fireRemote(TapSimReborn.remotes.treasure, target)
					runDigMinigame()
				end
			end
			if TapSimReborn.config.autoDig then
				runDigMinigame()
			end
			task.wait(0.35)
		end
	end)
end

---Build simple draggable UI.
local function buildUI()
	local parentGui = (gethui and gethui()) or coreGui
	if parentGui:FindFirstChild(GUI_NAME) then
		parentGui[GUI_NAME]:Destroy()
	end

	screenGui = Instance.new("ScreenGui")
	screenGui.Name = GUI_NAME
	screenGui.ResetOnSpawn = false
	screenGui.Parent = parentGui

	local frame = Instance.new("Frame")
	frame.Size = UDim2.new(0, 320, 0, 390)
	frame.Position = UDim2.new(0.5, -160, 0.5, -195)
	frame.BackgroundColor3 = Color3.fromRGB(20, 22, 28)
	frame.BorderSizePixel = 0
	frame.Parent = screenGui
	Instance.new("UICorner", frame).CornerRadius = UDim.new(0, 8)

	local top = Instance.new("Frame")
	top.Size = UDim2.new(1, 0, 0, 34)
	top.BackgroundColor3 = Color3.fromRGB(28, 31, 40)
	top.BorderSizePixel = 0
	top.Parent = frame
	Instance.new("UICorner", top).CornerRadius = UDim.new(0, 8)

	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, -60, 1, 0)
	title.Position = UDim2.new(0, 10, 0, 0)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.GothamBold
	title.Text = "Potent | Tap Sim Reborn"
	title.TextColor3 = Color3.fromRGB(240, 240, 245)
	title.TextSize = 13
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Parent = top

	local closeBtn = Instance.new("TextButton")
	closeBtn.Size = UDim2.new(0, 26, 0, 26)
	closeBtn.Position = UDim2.new(1, -30, 0, 4)
	closeBtn.BackgroundColor3 = Color3.fromRGB(190, 55, 65)
	closeBtn.Font = Enum.Font.GothamBold
	closeBtn.Text = "X"
	closeBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	closeBtn.TextSize = 12
	closeBtn.Parent = top
	Instance.new("UICorner", closeBtn).CornerRadius = UDim.new(0, 6)
	trackConn(closeBtn.MouseButton1Click:Connect(function()
		TapSimReborn.detach()
	end))

	local dragging, dragStart, startPos = false, nil, nil
	trackConn(top.InputBegan:Connect(function(inp)
		if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
			dragging, dragStart, startPos = true, inp.Position, frame.Position
		end
	end))
	trackConn(userInputService.InputChanged:Connect(function(inp)
		if dragging and (inp.UserInputType == Enum.UserInputType.MouseMovement or inp.UserInputType == Enum.UserInputType.Touch) then
			local d = inp.Position - dragStart
			frame.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
		end
	end))
	trackConn(userInputService.InputEnded:Connect(function(inp)
		if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end))

	local scroll = Instance.new("ScrollingFrame")
	scroll.Size = UDim2.new(1, -14, 1, -44)
	scroll.Position = UDim2.new(0, 7, 0, 39)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 4
	scroll.Parent = frame

	local layout = Instance.new("UIListLayout", scroll)
	layout.Padding = UDim.new(0, 5)
	layout.SortOrder = Enum.SortOrder.LayoutOrder

	local order = 0
	local function addHeader(text)
		order = order + 1
		local lbl = Instance.new("TextLabel")
		lbl.LayoutOrder = order
		lbl.Size = UDim2.new(1, -4, 0, 20)
		lbl.BackgroundTransparency = 1
		lbl.Font = Enum.Font.GothamBold
		lbl.Text = text
		lbl.TextColor3 = Color3.fromRGB(130, 170, 255)
		lbl.TextSize = 11
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.Parent = scroll
	end

	local function addToggle(text, key)
		order = order + 1
		local btn = Instance.new("TextButton")
		btn.LayoutOrder = order
		btn.Size = UDim2.new(1, -4, 0, 30)
		btn.BackgroundColor3 = Color3.fromRGB(32, 36, 46)
		btn.Font = Enum.Font.GothamSemibold
		btn.TextSize = 12
		btn.TextXAlignment = Enum.TextXAlignment.Left
		btn.Parent = scroll
		Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 6)
		Instance.new("UIPadding", btn).PaddingLeft = UDim.new(0, 8)

		local function sync()
			local on = TapSimReborn.config[key]
			btn.Text = text .. ": " .. (on and "ON" or "OFF")
			btn.TextColor3 = on and Color3.fromRGB(110, 235, 145) or Color3.fromRGB(210, 215, 225)
		end
		sync()
		trackConn(btn.MouseButton1Click:Connect(function()
			TapSimReborn.config[key] = not TapSimReborn.config[key]
			sync()
		end))
	end

	local function addCycle(text, key, opts)
		order = order + 1
		local btn = Instance.new("TextButton")
		btn.LayoutOrder = order
		btn.Size = UDim2.new(1, -4, 0, 30)
		btn.BackgroundColor3 = Color3.fromRGB(32, 36, 46)
		btn.Font = Enum.Font.GothamSemibold
		btn.TextColor3 = Color3.fromRGB(220, 225, 235)
		btn.TextSize = 12
		btn.TextXAlignment = Enum.TextXAlignment.Left
		btn.Parent = scroll
		Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 6)
		Instance.new("UIPadding", btn).PaddingLeft = UDim.new(0, 8)

		local idx = 1
		local function sync()
			if #opts == 0 then
				btn.Text = text .. ": None"
				return
			end
			TapSimReborn.config[key] = opts[idx]
			btn.Text = text .. ": " .. tostring(opts[idx])
		end
		sync()
		trackConn(btn.MouseButton1Click:Connect(function()
			if #opts > 0 then
				idx = (idx % #opts) + 1
				sync()
			end
		end))
	end

	addHeader("MAIN FARM")
	addToggle("Auto Tap", "autoTap")
	addToggle("Auto Rebirth", "autoRebirth")
	addCycle("Rebirth Amount", "rebirthAmount", { 1, 5, 15, 50, 100, 500, 1000 })

	addHeader("EGGS & PETS")
	addToggle("Auto Hatch Egg", "autoHatch")
	addCycle("Target Egg", "selectedEgg", getEggs())
	addCycle("Hatch Mode", "hatchMode", { "Single", "Triple", "Max" })
	addToggle("Auto Craft Gold", "autoGold")
	addToggle("Auto Craft Diamond", "autoDiamond")
	addToggle("Auto Craft Rainbow", "autoRainbow")

	addHeader("THANKSGIVING EVENT")
	addToggle("Auto Find & TP Treasure", "autoTreasure")
	addToggle("Auto Digging Minigame", "autoDig")

	scroll.CanvasSize = UDim2.new(0, 0, 0, layout.AbsoluteContentSize.Y + 14)
end

---Initialize script.
function TapSimReborn.init()
	TapSimReborn.running = true
	scanRemotes()
	buildUI()
	startLoops()
end

---Detach and clean up.
function TapSimReborn.detach()
	TapSimReborn.running = false
	for _, c in ipairs(TapSimReborn.connections) do
		if c.Connected then
			c:Disconnect()
		end
	end
	table.clear(TapSimReborn.connections)
	for _, t in ipairs(TapSimReborn.threads) do
		pcall(task.cancel, t)
	end
	table.clear(TapSimReborn.threads)
	if screenGui then
		screenGui:Destroy()
		screenGui = nil
	end
end

---Error handler.
---@param err string
local function onInitializeError(err)
	warn("Failed to initialize TapSimReborn.")
	warn(err)
	warn(debug.traceback())
	TapSimReborn.detach()
end

shared.TapSimReborn = TapSimReborn
xpcall(TapSimReborn.init, onInitializeError)
