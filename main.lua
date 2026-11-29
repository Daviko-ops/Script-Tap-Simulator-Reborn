-- Check for table that is shared between executions.
if not shared then
	return warn("No shared, no script.")
end

-- Initialize Luraph globals if they do not exist.
loadstring("getfenv().LPH_NO_VIRTUALIZE = function(...) return ... end")()
getfenv().PP_SCRAMBLE_NUM = function(...) return ... end
getfenv().PP_SCRAMBLE_STR = function(...) return ... end
getfenv().PP_SCRAMBLE_RE_NUM = function(...) return ... end

local TapSimReborn = {
	running = false,
	connections = {},
	threads = {},
	remotes = {
		tap = nil,
		rebirth = nil,
		hatch = nil,
		craft = nil,
		dig = nil,
		treasure = nil
	},
	config = {
		autoTap = false,
		tapDelay = 0.03,
		autoRebirth = false,
		rebirthAmount = 1,
		rebirthDelay = 0.5,
		autoHatch = false,
		selectedEgg = "",
		hatchMode = "Single",
		hatchDelay = 0.25,
		autoGold = false,
		autoDiamond = false,
		autoRainbow = false,
		craftDelay = 1.0,
		autoTreasure = false,
		autoDig = false,
		treasureDelay = 0.35
	}
}

-- Constants.
local GUI_NAME = "Potent_TapSimReborn"
local TIER_ORDER = { "Gold", "Diamond", "Rainbow" }

-- Services.
local playersService = game:GetService("Players")
local replicatedStorage = game:GetService("ReplicatedStorage")
local runService = game:GetService("RunService")
local tweenService = game:GetService("TweenService")
local userInputService = game:GetService("UserInputService")
local virtualInputManager = game:GetService("VirtualInputManager")
local workspaceService = game:GetService("Workspace")
local coreGui = game:GetService("CoreGui")

-- State.
local localPlayer = playersService.LocalPlayer
local screenGui = nil

---Track a signal connection for clean detachment.
---@param connection RBXScriptConnection
local function trackConnection(connection)
	table.insert(TapSimReborn.connections, connection)
	return connection
end

---Spawn and track a background loop thread.
---@param fn function
local function spawnTracked(fn)
	local thread = task.spawn(fn)
	table.insert(TapSimReborn.threads, thread)
	return thread
end

---Resolve remotes dynamically across ReplicatedStorage and GC tables.
local function scanGameRemotes()
	for _, descendant in ipairs(replicatedStorage:GetDescendants()) do
		if descendant:IsA("RemoteEvent") or descendant:IsA("RemoteFunction") then
			local lowerName = string.lower(descendant.Name)
			if string.find(lowerName, "tap") or string.find(lowerName, "click") then
				TapSimReborn.remotes.tap = TapSimReborn.remotes.tap or descendant
			elseif string.find(lowerName, "rebirth") then
				TapSimReborn.remotes.rebirth = TapSimReborn.remotes.rebirth or descendant
			elseif string.find(lowerName, "hatch") or string.find(lowerName, "egg") then
				TapSimReborn.remotes.hatch = TapSimReborn.remotes.hatch or descendant
			elseif string.find(lowerName, "craft") or string.find(lowerName, "golden") or string.find(lowerName, "rainbow") or string.find(lowerName, "diamond") or string.find(lowerName, "upgrade") then
				TapSimReborn.remotes.craft = TapSimReborn.remotes.craft or descendant
			elseif string.find(lowerName, "dig") or string.find(lowerName, "shovel") or string.find(lowerName, "excavat") then
				TapSimReborn.remotes.dig = TapSimReborn.remotes.dig or descendant
			elseif string.find(lowerName, "treasure") or string.find(lowerName, "chest") or string.find(lowerName, "thanksgiving") then
				TapSimReborn.remotes.treasure = TapSimReborn.remotes.treasure or descendant
			end
		end
	end

	-- Fallback GC scan for obfuscated remote references.
	if getgc then
		for _, obj in ipairs(getgc(true)) do
			if typeof(obj) == "table" then
				for key, val in pairs(obj) do
					if typeof(key) == "string" and (typeof(val) == "Instance") and (val:IsA("RemoteEvent") or val:IsA("RemoteFunction")) then
						local lowerKey = string.lower(key)
						if not TapSimReborn.remotes.tap and (string.find(lowerKey, "tap") or string.find(lowerKey, "click")) then
							TapSimReborn.remotes.tap = val
						elseif not TapSimReborn.remotes.rebirth and string.find(lowerKey, "rebirth") then
							TapSimReborn.remotes.rebirth = val
						elseif not TapSimReborn.remotes.hatch and string.find(lowerKey, "egg") then
							TapSimReborn.remotes.hatch = val
						elseif not TapSimReborn.remotes.dig and string.find(lowerKey, "dig") then
							TapSimReborn.remotes.dig = val
						elseif not TapSimReborn.remotes.treasure and string.find(lowerKey, "treasure") then
							TapSimReborn.remotes.treasure = val
						end
					end
				end
			end
		end
	end
end

---Invoke or fire a resolved remote safely.
---@param remote Instance
---@param ... any
local function dispatchRemote(remote, ...)
	if not remote then
		return
	end
	if remote:IsA("RemoteEvent") then
		remote:FireServer(...)
	elseif remote:IsA("RemoteFunction") then
		task.spawn(remote.InvokeServer, remote, ...)
	end
end

---Get the player's HumanoidRootPart if alive.
---@return BasePart?
local function getRootPart()
	local character = localPlayer.Character
	if not character then
		return nil
	end
	return character:FindFirstChild("HumanoidRootPart")
end

---Teleport character root smoothly or directly to target CFrame.
---@param targetCFrame CFrame
local function teleportTo(targetCFrame)
	local root = getRootPart()
	if root then
		root.CFrame = targetCFrame + Vector3.new(0, 3, 0)
	end
end

---Collect available egg names from Workspace egg stands.
---@return table
local function getAvailableEggs()
	local eggs = {}
	local seen = {}
	for _, obj in ipairs(workspaceService:GetDescendants()) do
		if obj:IsA("Model") or obj:IsA("Folder") then
			local lowerName = string.lower(obj.Name)
			if string.find(lowerName, "egg") and not seen[obj.Name] then
				seen[obj.Name] = true
				table.insert(eggs, obj.Name)
			end
		end
	end
	table.sort(eggs)
	if #eggs > 0 and TapSimReborn.config.selectedEgg == "" then
		TapSimReborn.config.selectedEgg = eggs[1]
	end
	return eggs
end

---Scan player pet inventory tables in GC for craftable duplicates.
---@param targetTier string
local function processPetCrafting(targetTier)
	if not getgc or not TapSimReborn.remotes.craft then
		return
	end

	local petCounts = {}
	for _, item in ipairs(getgc(true)) do
		if typeof(item) == "table" then
			local petName = rawget(item, "Name") or rawget(item, "PetName") or rawget(item, "Id")
			local tier = rawget(item, "Tier") or rawget(item, "Type") or rawget(item, "RarityType") or "Normal"
			local uid = rawget(item, "UID") or rawget(item, "UUID") or rawget(item, "Key")
			local locked = rawget(item, "Locked")

			if typeof(petName) == "string" and uid and not locked then
				local requiredSource = nil
				if targetTier == "Gold" and (tier == "Normal" or tier == "Basic" or tier == 1) then
					requiredSource = "Normal"
				elseif targetTier == "Diamond" and (tier == "Gold" or tier == "Golden" or tier == 2) then
					requiredSource = "Gold"
				elseif targetTier == "Rainbow" and (tier == "Diamond" or tier == 3) then
					requiredSource = "Diamond"
				end

				if requiredSource then
					local bucketKey = petName .. "_" .. requiredSource
					petCounts[bucketKey] = petCounts[bucketKey] or {}
					table.insert(petCounts[bucketKey], uid)
				end
			end
		end
	end

	for _, uidList in pairs(petCounts) do
		if #uidList >= 5 then
			local batch = { uidList[1], uidList[2], uidList[3], uidList[4], uidList[5] }
			dispatchRemote(TapSimReborn.remotes.craft, batch, targetTier)
			dispatchRemote(TapSimReborn.remotes.craft, targetTier, batch)
			task.wait(0.15)
		end
	end
end

---Locate active Thanksgiving treasure markers, map targets, or buried chest spots across all worlds.
---@return BasePart?
local function findActiveTreasureTarget()
	-- Check PlayerGui / Workspace for treasure map indicators, beams, waypoints, or buried mounds.
	for _, obj in ipairs(workspaceService:GetDescendants()) do
		local lowerName = string.lower(obj.Name)
		if string.find(lowerName, "treasure") or string.find(lowerName, "digspot") or string.find(lowerName, "buried") or string.find(lowerName, "thanksgiving") or string.find(lowerName, "xmark") then
			if obj:IsA("BasePart") and obj.Transparency < 1 then
				return obj
			elseif obj:IsA("Model") then
				local primary = obj.PrimaryPart or obj:FindFirstChildWhichIsA("BasePart")
				if primary then
					return primary
				end
			end
		end

		if obj:IsA("ProximityPrompt") or obj:IsA("ClickDetector") then
			local parent = obj.Parent
			if parent and parent:IsA("BasePart") then
				local parentLower = string.lower(parent.Name)
				local actionLower = obj:IsA("ProximityPrompt") and string.lower(obj.ActionText .. obj.ObjectText) or ""
				if string.find(parentLower, "treasure") or string.find(parentLower, "chest") or string.find(parentLower, "dig") or string.find(actionLower, "dig") or string.find(actionLower, "treasure") then
					return parent
				end
			end
		end
	end

	-- Inspect equipped Treasure Map tool attributes for target world/coordinates.
	local character = localPlayer.Character
	local backpack = localPlayer:FindFirstChildOfClass("Backpack")
	local containers = { character, backpack }
	for _, container in ipairs(containers) do
		if container then
			for _, tool in ipairs(container:GetChildren()) do
				if tool:IsA("Tool") and string.find(string.lower(tool.Name), "map") then
					local targetPos = tool:GetAttribute("TargetPosition") or tool:GetAttribute("Position") or tool:GetAttribute("Location")
					if typeof(targetPos) == "Vector3" then
						local marker = Instance.new("Part")
						marker.CFrame = CFrame.new(targetPos)
						return marker
					end
				end
			end
		end
	end

	return nil
end

---Handle the digging minigame automatically via UI bar alignment, prompt firing, and dig remotes.
local function performDigMinigame()
	local playerGui = localPlayer:FindFirstChildOfClass("PlayerGui")
	if not playerGui then
		return
	end

	-- Fire dig remote if exposed.
	if TapSimReborn.remotes.dig then
		dispatchRemote(TapSimReborn.remotes.dig)
		dispatchRemote(TapSimReborn.remotes.dig, "Dig")
		dispatchRemote(TapSimReborn.remotes.dig, true)
	end

	-- Trigger nearby ProximityPrompts or ClickDetectors.
	local root = getRootPart()
	if root then
		for _, desc in ipairs(workspaceService:GetDescendants()) do
			if desc:IsA("ProximityPrompt") and desc.Enabled then
				local part = desc.Parent
				if part and part:IsA("BasePart") and (part.Position - root.Position).Magnitude <= 25 then
					if fireproximityprompt then
						fireproximityprompt(desc)
					end
				end
			elseif desc:IsA("ClickDetector") then
				local part = desc.Parent
				if part and part:IsA("BasePart") and (part.Position - root.Position).Magnitude <= 25 then
					if fireclickdetector then
						fireclickdetector(desc)
					end
				end
			end
		end
	end

	-- Detect active digging minigame GUI (slider/bar timing or rapid mash button).
	for _, gui in ipairs(playerGui:GetChildren()) do
		if gui:IsA("ScreenGui") and gui.Enabled then
			local lowerGui = string.lower(gui.Name)
			if string.find(lowerGui, "dig") or string.find(lowerGui, "treasure") or string.find(lowerGui, "minigame") or string.find(lowerGui, "excavat") then
				local cursor = nil
				local targetZone = nil

				for _, element in ipairs(gui:GetDescendants()) do
					if element:IsA("GuiObject") and element.Visible then
						local elemLower = string.lower(element.Name)
						if string.find(elemLower, "cursor") or string.find(elemLower, "pointer") or string.find(elemLower, "indicator") or string.find(elemLower, "needle") then
							cursor = element
						elseif string.find(elemLower, "target") or string.find(elemLower, "zone") or string.find(elemLower, "green") or string.find(elemLower, "sweet") or string.find(elemLower, "hit") then
							targetZone = element
						elseif element:IsA("GuiButton") and (string.find(elemLower, "dig") or string.find(elemLower, "tap") or string.find(elemLower, "hit")) then
							if firesignal then
								firesignal(element.Activated)
								firesignal(element.MouseButton1Click)
							end
						end
					end
				end

				-- Trigger input when timing bar cursor overlaps target zone, or click directly if mash-based.
				if cursor and targetZone then
					local cPos = cursor.AbsolutePosition
					local cSize = cursor.AbsoluteSize
					local tPos = targetZone.AbsolutePosition
					local tSize = targetZone.AbsoluteSize

					local overlapX = (cPos.X + cSize.X >= tPos.X) and (cPos.X <= tPos.X + tSize.X)
					local overlapY = (cPos.Y + cSize.Y >= tPos.Y) and (cPos.Y <= tPos.Y + tSize.Y)
					if overlapX and overlapY then
						virtualInputManager:SendMouseButtonEvent(0, 0, 0, true, game, 1)
						task.wait(0.02)
						virtualInputManager:SendMouseButtonEvent(0, 0, 0, false, game, 1)
					end
				else
					virtualInputManager:SendMouseButtonEvent(0, 0, 0, true, game, 1)
					task.wait(0.02)
					virtualInputManager:SendMouseButtonEvent(0, 0, 0, false, game, 1)
				end
			end
		end
	end
end

---Start all background automation loops.
local function startAutomationLoops()
	-- Auto Tap loop.
	spawnTracked(function()
		while TapSimReborn.running do
			if TapSimReborn.config.autoTap then
				if TapSimReborn.remotes.tap then
					dispatchRemote(TapSimReborn.remotes.tap)
				else
					virtualInputManager:SendMouseButtonEvent(0, 0, 0, true, game, 1)
					virtualInputManager:SendMouseButtonEvent(0, 0, 0, false, game, 1)
				end
			end
			task.wait(TapSimReborn.config.tapDelay)
		end
	end)

	-- Auto Rebirth loop.
	spawnTracked(function()
		while TapSimReborn.running do
			if TapSimReborn.config.autoRebirth and TapSimReborn.remotes.rebirth then
				dispatchRemote(TapSimReborn.remotes.rebirth, TapSimReborn.config.rebirthAmount)
			end
			task.wait(TapSimReborn.config.rebirthDelay)
		end
	end)

	-- Auto Hatch loop.
	spawnTracked(function()
		while TapSimReborn.running do
			if TapSimReborn.config.autoHatch and TapSimReborn.remotes.hatch and TapSimReborn.config.selectedEgg ~= "" then
				local modeArg = TapSimReborn.config.hatchMode == "Triple" and 3 or (TapSimReborn.config.hatchMode == "Max" and 8 or 1)
				dispatchRemote(TapSimReborn.remotes.hatch, TapSimReborn.config.selectedEgg, modeArg)
			end
			task.wait(TapSimReborn.config.hatchDelay)
		end
	end)

	-- Auto Pet Evolution (Gold / Diamond / Rainbow) loop.
	spawnTracked(function()
		while TapSimReborn.running do
			if TapSimReborn.config.autoGold then
				processPetCrafting("Gold")
			end
			if TapSimReborn.config.autoDiamond then
				processPetCrafting("Diamond")
			end
			if TapSimReborn.config.autoRainbow then
				processPetCrafting("Rainbow")
			end
			task.wait(TapSimReborn.config.craftDelay)
		end
	end)

	-- Auto Thanksgiving Treasure Hunt + Digging Minigame loop.
	spawnTracked(function()
		while TapSimReborn.running do
			if TapSimReborn.config.autoTreasure then
				-- Equip Treasure Map if inside Backpack.
				local backpack = localPlayer:FindFirstChildOfClass("Backpack")
				local character = localPlayer.Character
				if backpack and character then
					for _, item in ipairs(backpack:GetChildren()) do
						if item:IsA("Tool") and string.find(string.lower(item.Name), "map") then
							item.Parent = character
							break
						end
					end
				end

				local targetPart = findActiveTreasureTarget()
				if targetPart then
					local root = getRootPart()
					if root and (root.Position - targetPart.Position).Magnitude > 8 then
						teleportTo(targetPart.CFrame)
						task.wait(0.2)
					end
					if TapSimReborn.remotes.treasure then
						dispatchRemote(TapSimReborn.remotes.treasure, targetPart)
					end
					performDigMinigame()
				end
			end

			if TapSimReborn.config.autoDig then
				performDigMinigame()
			end

			task.wait(TapSimReborn.config.treasureDelay)
		end
	end)
end

---Build lightweight standalone ScreenGui interface.
local function buildInterface()
	local existing = coreGui:FindFirstChild(GUI_NAME)
	if existing then
		existing:Destroy()
	end

	screenGui = Instance.new("ScreenGui")
	screenGui.Name = GUI_NAME
	screenGui.ResetOnSpawn = false
	screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screenGui.Parent = coreGui

	local mainFrame = Instance.new("Frame")
	mainFrame.Name = "MainFrame"
	mainFrame.Size = UDim2.new(0, 340, 0, 430)
	mainFrame.Position = UDim2.new(0.5, -170, 0.5, -215)
	mainFrame.BackgroundColor3 = Color3.fromRGB(20, 22, 28)
	mainFrame.BorderSizePixel = 0
	mainFrame.Parent = screenGui

	local mainCorner = Instance.new("UICorner")
	mainCorner.CornerRadius = UDim.new(0, 8)
	mainCorner.Parent = mainFrame

	local topBar = Instance.new("Frame")
	topBar.Name = "TopBar"
	topBar.Size = UDim2.new(1, 0, 0, 36)
	topBar.BackgroundColor3 = Color3.fromRGB(28, 31, 40)
	topBar.BorderSizePixel = 0
	topBar.Parent = mainFrame

	local topCorner = Instance.new("UICorner")
	topCorner.CornerRadius = UDim.new(0, 8)
	topCorner.Parent = topBar

	local titleLabel = Instance.new("TextLabel")
	titleLabel.Size = UDim2.new(1, -70, 1, 0)
	titleLabel.Position = UDim2.new(0, 12, 0, 0)
	titleLabel.BackgroundTransparency = 1
	titleLabel.Font = Enum.Font.GothamBold
	titleLabel.Text = "Potent | Tap Simulator Reborn"
	titleLabel.TextColor3 = Color3.fromRGB(240, 240, 245)
	titleLabel.TextSize = 14
	titleLabel.TextXAlignment = Enum.TextXAlignment.Left
	titleLabel.Parent = topBar

	local closeBtn = Instance.new("TextButton")
	closeBtn.Size = UDim2.new(0, 28, 0, 28)
	closeBtn.Position = UDim2.new(1, -32, 0, 4)
	closeBtn.BackgroundColor3 = Color3.fromRGB(190, 55, 65)
	closeBtn.Font = Enum.Font.GothamBold
	closeBtn.Text = "X"
	closeBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	closeBtn.TextSize = 13
	closeBtn.Parent = topBar

	local closeCorner = Instance.new("UICorner")
	closeCorner.CornerRadius = UDim.new(0, 6)
	closeCorner.Parent = closeBtn

	trackConnection(closeBtn.MouseButton1Click:Connect(function()
		TapSimReborn.detach()
	end))

	-- Dragging logic for top bar.
	local dragging = false
	local dragStart = nil
	local startPos = nil

	trackConnection(topBar.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			dragStart = input.Position
			startPos = mainFrame.Position
		end
	end))

	trackConnection(userInputService.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			local delta = input.Position - dragStart
			mainFrame.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
		end
	end))

	trackConnection(userInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end))

	local scrollFrame = Instance.new("ScrollingFrame")
	scrollFrame.Size = UDim2.new(1, -16, 1, -48)
	scrollFrame.Position = UDim2.new(0, 8, 0, 42)
	scrollFrame.BackgroundTransparency = 1
	scrollFrame.BorderSizePixel = 0
	scrollFrame.ScrollBarThickness = 4
	scrollFrame.CanvasSize = UDim2.new(0, 0, 0, 480)
	scrollFrame.Parent = mainFrame

	local listLayout = Instance.new("UIListLayout")
	listLayout.Padding = UDim.new(0, 6)
	listLayout.SortOrder = Enum.SortOrder.LayoutOrder
	listLayout.Parent = scrollFrame

	local orderCounter = 0

	---Create a section header in the UI list.
	---@param text string
	local function addSection(text)
		orderCounter += 1
		local label = Instance.new("TextLabel")
		label.LayoutOrder = orderCounter
		label.Size = UDim2.new(1, -6, 0, 22)
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.GothamBold
		label.Text = text
		label.TextColor3 = Color3.fromRGB(130, 170, 255)
		label.TextSize = 12
		label.TextXAlignment = Enum.TextXAlignment.Left
		label.Parent = scrollFrame
	end

	---Create a toggle button bound to TapSimReborn.config.
	---@param labelText string
	---@param configKey string
	local function addToggle(labelText, configKey)
		orderCounter += 1
		local btn = Instance.new("TextButton")
		btn.LayoutOrder = orderCounter
		btn.Size = UDim2.new(1, -6, 0, 32)
		btn.