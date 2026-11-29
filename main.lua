if not shared then
	return warn("No shared, no script.")
end

loadstring("getfenv().LPH_NO_VIRTUALIZE = function(...) return ... end")()
getfenv().PP_SCRAMBLE_NUM = function(...) return ... end
getfenv().PP_SCRAMBLE_STR = function(...) return ... end
getfenv().PP_SCRAMBLE_RE_NUM = function(...) return ... end

local TapSimReborn = {
	running = false,
	minimized = false,
	activeTab = "Farm",
	connections = {},
	threads = {},
	searchItems = {},
	remotes = {
		tap = nil,
		rebirth = nil,
		hatch = nil,
		craft = nil,
		dig = nil,
		treasure = nil,
		upgrade = nil,
		reward = nil
	},
	stats = {
		startTime = os.time(),
		tapsDone = 0,
		eggsOpened = 0,
		craftsDone = 0,
		treasuresFound = 0
	},
	config = {
		bannerAsset = "rbxassetid://13321848320",
		autoTap = false,
		tapDelay = 0.05,
		autoRebirth = false,
		rebirthAmount = 1,
		autoHatch = false,
		selectedEgg = "",
		hatchMode = "Single",
		autoEquipBest = false,
		autoDeleteJunk = false,
		deleteRarity = "Common, Rare",
		autoGold = false,
		autoDiamond = false,
		autoRainbow = false,
		craftCopies = 5,
		autoTreasure = false,
		autoDig = false,
		autoSkillTree = false,
		autoGemUpgrades = false,
		autoUnlockZones = false,
		autoClaimQuests = false,
		autoOfflineRewards = false,
		autoOpenGifts = false,
		webhookEnabled = false,
		webhookUrl = "",
		webhookInterval = 30,
		hideUsername = false
	}
}

-- Constants.
local GUI_NAME = "PotentHub_TapSimReborn"
local TABS = { "Main", "Farm", "Pets", "Machines", "Events", "Minigames", "Upgrades", "Rewards", "Stats", "Webhook" }
local THEME = {
	bg = Color3.fromRGB(24, 15, 17),
	topBar = Color3.fromRGB(28, 18, 20),
	card = Color3.fromRGB(34, 21, 24),
	input = Color3.fromRGB(45, 28, 32),
	border = Color3.fromRGB(68, 40, 46),
	accent = Color3.fromRGB(238, 82, 83),
	text = Color3.fromRGB(245, 240, 242),
	subText = Color3.fromRGB(170, 150, 155),
	toggleOff = Color3.fromRGB(72, 65, 68),
	green = Color3.fromRGB(68, 214, 124)
}

-- Services.
local playersService = game:GetService("Players")
local replicatedStorage = game:GetService("ReplicatedStorage")
local userInputService = game:GetService("UserInputService")
local virtualInputManager = game:GetService("VirtualInputManager")
local httpService = game:GetService("HttpService")
local workspaceService = game:GetService("Workspace")
local coreGui = game:GetService("CoreGui")

-- State.
local localPlayer = playersService.LocalPlayer
local screenGui = nil

---Track signal connection for cleanup.
---@param conn RBXScriptConnection
local function trackConn(conn)
	table.insert(TapSimReborn.connections, conn)
	return conn
end

---Spawn and track background thread.
---@param fn function
local function spawnLoop(fn)
	local thread = task.spawn(fn)
	table.insert(TapSimReborn.threads, thread)
	return thread
end

---Apply corner radius helper.
---@param parent Instance
---@param px number
local function round(parent, px)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, px)
	c.Parent = parent
	return c
end

---Apply stroke border helper.
---@param parent Instance
---@param color Color3?
local function stroke(parent, color)
	local s = Instance.new("UIStroke")
	s.Color = color or THEME.border
	s.Thickness = 1
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
	return s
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

---Send Discord webhook notification using executor request function.
---@param title string
---@param description string
local function sendWebhook(title, description)
	local url = TapSimReborn.config.webhookUrl
	if url == "" or not string.find(url, "discord.com/api/webhooks") then
		return
	end
	local requestFn = request or (syn and syn.request) or http_request
	if not requestFn then
		return
	end
	local playerName = TapSimReborn.config.hideUsername and "Hidden Player" or localPlayer.Name
	local payload = httpService:JSONEncode({
		embeds = {{
			title = "PotentHub | " .. title,
			description = description,
			color = 15618643,
			footer = { text = "Player: " .. playerName }
		}}
	})
	pcall(requestFn, {
		Url = url,
		Method = "POST",
		Headers = { ["Content-Type"] = "application/json" },
		Body = payload
	})
end

---Scan ReplicatedStorage for game remotes.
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
			elseif string.find(n, "craft") or string.find(n, "golden") or string.find(n, "rainbow") or string.find(n, "diamond") then
				r.craft = r.craft or obj
			elseif string.find(n, "dig") or string.find(n, "shovel") or string.find(n, "excavat") then
				r.dig = r.dig or obj
			elseif string.find(n, "treasure") or string.find(n, "chest") or string.find(n, "thanksgiving") then
				r.treasure = r.treasure or obj
			elseif string.find(n, "upgrade") or string.find(n, "skill") or string.find(n, "unlock") then
				r.upgrade = r.upgrade or obj
			elseif string.find(n, "reward") or string.find(n, "claim") or string.find(n, "gift") then
				r.reward = r.reward or obj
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

---Auto craft duplicate pets into Gold, Diamond, or Rainbow.
---@param targetTier string
local function craftPets(targetTier)
	if not getgc or not TapSimReborn.remotes.craft then
		return
	end
	local needed = TapSimReborn.config.craftCopies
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
		if #uids >= needed then
			local batch = {}
			for i = 1, needed do
				table.insert(batch, uids[i])
			end
			fireRemote(TapSimReborn.remotes.craft, batch, targetTier)
			fireRemote(TapSimReborn.remotes.craft, targetTier, batch)
			TapSimReborn.stats.craftsDone = TapSimReborn.stats.craftsDone + 1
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
				TapSimReborn.stats.tapsDone = TapSimReborn.stats.tapsDone + 1
			end
			task.wait(TapSimReborn.config.tapDelay)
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
			if TapSimReborn.config.autoHatch and #TapSimReborn.config.selectedEgg > 0 then
				local mode = TapSimReborn.config.hatchMode == "Triple" and 3 or (TapSimReborn.config.hatchMode == "Max" and 8 or 1)
				fireRemote(TapSimReborn.remotes.hatch, TapSimReborn.config.selectedEgg, mode)
				TapSimReborn.stats.eggsOpened = TapSimReborn.stats.eggsOpened + mode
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
						TapSimReborn.stats.treasuresFound = TapSimReborn.stats.treasuresFound + 1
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

	spawnLoop(function()
		while TapSimReborn.running do
			if TapSimReborn.config.autoSkillTree then
				fireRemote(TapSimReborn.remotes.upgrade, "SkillTree")
			end
			if TapSimReborn.config.autoGemUpgrades then
				fireRemote(TapSimReborn.remotes.upgrade, "GemUpgrade")
			end
			if TapSimReborn.config.autoUnlockZones then
				fireRemote(TapSimReborn.remotes.upgrade, "UnlockZone")
			end
			if TapSimReborn.config.autoClaimQuests then
				fireRemote(TapSimReborn.remotes.reward, "Quests")
			end
			if TapSimReborn.config.autoOfflineRewards then
				fireRemote(TapSimReborn.remotes.reward, "Offline")
			end
			if TapSimReborn.config.autoOpenGifts then
				fireRemote(TapSimReborn.remotes.reward, "Gifts")
			end
			task.wait(2)
		end
	end)

	spawnLoop(function()
		while TapSimReborn.running do
			task.wait(math.max(60, TapSimReborn.config.webhookInterval * 60))
			if TapSimReborn.config.webhookEnabled then
				local s = TapSimReborn.stats
				sendWebhook("Live Stats Report", string.format("Taps: %d | Eggs: %d | Crafts: %d | Treasures: %d", s.tapsDone, s.eggsOpened, s.craftsDone, s.treasuresFound))
			end
		end
	end)
end

---Make frame draggable by handle.
---@param handle GuiObject
---@param target GuiObject
local function makeDraggable(handle, target)
	local dragging, dragStart, startPos = false, nil, nil
	trackConn(handle.InputBegan:Connect(function(inp)
		if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
			dragging, dragStart, startPos = true, inp.Position, target.Position
		end
	end))
	trackConn(userInputService.InputChanged:Connect(function(inp)
		if dragging and (inp.UserInputType == Enum.UserInputType.MouseMovement or inp.UserInputType == Enum.UserInputType.Touch) then
			local d = inp.Position - dragStart
			target.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
		end
	end))
	trackConn(userInputService.InputEnded:Connect(function(inp)
		if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end))
end

---Build modern tabbed hub UI.
local function buildUI()
	local parentGui = (gethui and gethui()) or coreGui
	if parentGui:FindFirstChild(GUI_NAME) then
		parentGui[GUI_NAME]:Destroy()
	end

	screenGui = Instance.new("ScreenGui")
	screenGui.Name = GUI_NAME
	screenGui.ResetOnSpawn = false
	screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screenGui.Parent = parentGui

	-- Top Floating Category Bar.
	local topPill = Instance.new("Frame")
	topPill.Name = "TopCategoryBar"
	topPill.Size = UDim2.new(0, 680, 0, 38)
	topPill.Position = UDim2.new(0.5, -340, 0.04, 0)
	topPill.BackgroundColor3 = THEME.topBar
	topPill.BorderSizePixel = 0
	topPill.Parent = screenGui
	round(topPill, 18)
	stroke(topPill, THEME.border)

	local tabScroll = Instance.new("ScrollingFrame")
	tabScroll.Size = UDim2.new(1, -24, 1, 0)
	tabScroll.Position = UDim2.new(0, 12, 0, 0)
	tabScroll.BackgroundTransparency = 1
	tabScroll.BorderSizePixel = 0
	tabScroll.ScrollBarThickness = 0
	tabScroll.CanvasSize = UDim2.new(0, 740, 0, 0)
	tabScroll.Parent = topPill

	local tabLayout = Instance.new("UIListLayout")
	tabLayout.FillDirection = Enum.FillDirection.Horizontal
	tabLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	tabLayout.Padding = UDim.new(0, 6)
	tabLayout.Parent = tabScroll

	-- Main Hub Window.
	local mainWin = Instance.new("Frame")
	mainWin.Name = "MainWindow"
	mainWin.Size = UDim2.new(0, 720, 0, 410)
	mainWin.Position = UDim2.new(0.5, -360, 0.5, -185)
	mainWin.BackgroundColor3 = THEME.bg
	mainWin.BorderSizePixel = 0
	mainWin.ClipsDescendants = true
	mainWin.Parent = screenGui
	round(mainWin, 12)
	stroke(mainWin, THEME.border)

	-- Left Side Artwork Banner.
	local leftBanner = Instance.new("Frame")
	leftBanner.Size = UDim2.new(0, 165, 1, 0)
	leftBanner.BackgroundColor3 = Color3.fromRGB(48, 14, 18)
	leftBanner.BorderSizePixel = 0
	leftBanner.Parent = mainWin

	local bannerImg = Instance.new("ImageLabel")
	bannerImg.Size = UDim2.new(1, 0, 1, 0)
	bannerImg.BackgroundTransparency = 1
	bannerImg.ScaleType = Enum.ScaleType.Crop
	bannerImg.Image = TapSimReborn.config.bannerAsset
	bannerImg.Parent = leftBanner

	local bannerGrad = Instance.new("UIGradient")
	bannerGrad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(165, 35, 42)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(30, 12, 16))
	})
	bannerGrad.Rotation = 90
	bannerGrad.Parent = leftBanner

	-- Right Content Area.
	local rightArea = Instance.new("Frame")
	rightArea.Size = UDim2.new(1, -165, 1, 0)
	rightArea.Position = UDim2.new(0, 165, 0, 0)
	rightArea.BackgroundTransparency = 1
	rightArea.Parent = mainWin

	-- Header Bar.
	local header = Instance.new("Frame")
	header.Size = UDim2.new(1, 0, 0, 48)
	header.BackgroundTransparency = 1
	header.Parent = rightArea
	makeDraggable(header, mainWin)
	makeDraggable(topPill, mainWin)

	local hubAvatar = Instance.new("ImageLabel")
	hubAvatar.Size = UDim2.new(0, 30, 0, 30)
	hubAvatar.Position = UDim2.new(0, 12, 0, 9)
	hubAvatar.BackgroundColor3 = THEME.accent
	hubAvatar.Image = TapSimReborn.config.bannerAsset
	hubAvatar.Parent = header
	round(hubAvatar, 15)

	local hubTitle = Instance.new("TextLabel")
	hubTitle.Size = UDim2.new(0, 125, 0, 18)
	hubTitle.Position = UDim2.new(0, 48, 0, 7)
	hubTitle.BackgroundTransparency = 1
	hubTitle.Font = Enum.Font.GothamBold
	hubTitle.Text = "PotentHub"
	hubTitle.TextColor3 = THEME.text
	hubTitle.TextSize = 13
	hubTitle.TextXAlignment = Enum.TextXAlignment.Left
	hubTitle.Parent = header

	local hubSub = Instance.new("TextLabel")
	hubSub.Size = UDim2.new(0, 125, 0, 14)
	hubSub.Position = UDim2.new(0, 48, 0, 24)
	hubSub.BackgroundTransparency = 1
	hubSub.Font = Enum.Font.Gotham
	hubSub.Text = "Tap Simulator Reborn"
	hubSub.TextColor3 = THEME.subText
	hubSub.TextSize = 10
	hubSub.TextXAlignment = Enum.TextXAlignment.Left
	hubSub.Parent = header

	-- Real-Time Search Box.
	local searchBox = Instance.new("TextBox")
	searchBox.Size = UDim2.new(0, 160, 0, 28)
	searchBox.Position = UDim2.new(0, 175, 0, 10)
	searchBox.BackgroundColor3 = THEME.input
	searchBox.Font = Enum.Font.Gotham
	searchBox.PlaceholderText = "Search..."
	searchBox.PlaceholderColor3 = THEME.subText
	searchBox.Text = ""
	searchBox.TextColor3 = THEME.text
	searchBox.TextSize = 12
	searchBox.ClearTextOnFocus = false
	searchBox.Parent = header
	round(searchBox, 7)
	stroke(searchBox, THEME.border)
	local sPad = Instance.new("UIPadding", searchBox)
	sPad.PaddingLeft = UDim.new(0, 10)

	-- Player Profile Badge + Window Controls.
	local pName = Instance.new("TextLabel")
	pName.Size = UDim2.new(0, 95, 0, 16)
	pName.Position = UDim2.new(1, -195, 0, 8)
	pName.BackgroundTransparency = 1
	pName.Font = Enum.Font.GothamBold
	pName.Text = localPlayer.DisplayName
	pName.TextColor3 = THEME.text
	pName.TextSize = 11
	pName.TextXAlignment = Enum.TextXAlignment.Right
	pName.Parent = header

	local pId = Instance.new("TextLabel")
	pId.Size = UDim2.new(0, 95, 0, 14)
	pId.Position = UDim2.new(1, -195, 0, 23)
	pId.BackgroundTransparency = 1
	pId.Font = Enum.Font.Gotham
	pId.Text = "ID: " .. tostring(localPlayer.UserId)
	pId.TextColor3 = THEME.subText
	pId.TextSize = 9
	pId.TextXAlignment = Enum.TextXAlignment.Right
	pId.Parent = header

	local pAvatar = Instance.new("ImageLabel")
	pAvatar.Size = UDim2.new(0, 28, 0, 28)
	pAvatar.Position = UDim2.new(1, -94, 0, 10)
	pAvatar.BackgroundColor3 = THEME.card
	pAvatar.Parent = header
	round(pAvatar, 14)
	task.spawn(function()
		local ok, thumb = pcall(playersService.GetUserThumbnailAsync, playersService, localPlayer.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size48x48)
		if ok and thumb then
			pAvatar.Image = thumb
		end
	end)

	local statusDot = Instance.new("Frame")
	statusDot.Size = UDim2.new(0, 8, 0, 8)
	statusDot.Position = UDim2.new(1, -56, 0, 20)
	statusDot.BackgroundColor3 = THEME.green
	statusDot.Parent = header
	round(statusDot, 4)

	local minBtn = Instance.new("TextButton")
	minBtn.Size = UDim2.new(0, 22, 0, 22)
	minBtn.Position = UDim2.new(1, -44, 0, 13)
	minBtn.BackgroundTransparency = 1
	minBtn.Font = Enum.Font.GothamBold
	minBtn.Text = "-"
	minBtn.TextColor3 = THEME.subText
	minBtn.TextSize = 14
	minBtn.Parent = header
	trackConn(minBtn.MouseButton1Click:Connect(function()
		TapSimReborn.minimized = not TapSimReborn.minimized
		mainWin.Visible = not TapSimReborn.minimized
	end))

	local closeBtn = Instance.new("TextButton")
	closeBtn.Size = UDim2.new(0, 22, 0, 22)
	closeBtn.Position = UDim2.new(1, -22, 0, 13)
	closeBtn.BackgroundTransparency = 1
	closeBtn.Font = Enum.Font.GothamBold
	closeBtn.Text = "X"
	closeBtn.TextColor3 = THEME.subText
	closeBtn.TextSize = 12
	closeBtn.Parent = header
	trackConn(closeBtn.MouseButton1Click:Connect(function()
		TapSimReborn.detach()
	end))

	-- Active Section Badge.
	local activeBadge = Instance.new("TextLabel")
	activeBadge.Size = UDim2.new(0, 84, 0, 24)
	activeBadge.Position = UDim2.new(0, 12, 0, 50)
	activeBadge.BackgroundColor3 = THEME.accent
	activeBadge.Font = Enum.Font.GothamBold
	activeBadge.Text = TapSimReborn.activeTab
	activeBadge.TextColor3 = THEME.text
	activeBadge.TextSize = 11
	activeBadge.Parent = rightArea
	round(activeBadge, 6)

	-- Tab Pages Container.
	local pagesHolder = Instance.new("Frame")
	pagesHolder.Size = UDim2.new(1, -24, 1, -84)
	pagesHolder.Position = UDim2.new(0, 12, 0, 80)
	pagesHolder.BackgroundTransparency = 1
	pagesHolder.Parent = rightArea

	local pages = {}
	local tabButtons = {}

	local function selectTab(tabName)
		TapSimReborn.activeTab = tabName
		activeBadge.Text = tabName
		for name, page in pairs(pages) do
			page.Visible = (name == tabName)
		end
		for name, btn in pairs(tabButtons) do
			local active = (name == tabName)
			btn.BackgroundColor3 = active and THEME.input or THEME.topBar
			btn.TextColor3 = active and THEME.text or THEME.subText
		end
	end

	for _, tabName in ipairs(TABS) do
		local tBtn = Instance.new("TextButton")
		tBtn.Size = UDim2.new(0, 66, 0, 26)
		tBtn.BackgroundColor3 = THEME.topBar
		tBtn.Font = Enum.Font.GothamSemibold
		tBtn.Text = tabName
		tBtn.TextColor3 = THEME.subText
		tBtn.TextSize = 11
		tBtn.Parent = tabScroll
		round(tBtn, 6)
		tabButtons[tabName] = tBtn
		trackConn(tBtn.MouseButton1Click:Connect(function()
			selectTab(tabName)
		end))

		local page = Instance.new("ScrollingFrame")
		page.Name = tabName .. "_Page"
		page.Size = UDim2.new(1, 0, 1, 0)
		page.BackgroundTransparency = 1
		page.BorderSizePixel = 0
		page.ScrollBarThickness = 3
		page.CanvasSize = UDim2.new(0, 0, 0, 420)
		page.Visible = false
		page.Parent = pagesHolder
		pages[tabName] = page

		local leftCol = Instance.new("Frame")
		leftCol.Name = "LeftCol"
		leftCol.Size = UDim2.new(0.49, 0, 1, 0)
		leftCol.BackgroundTransparency = 1
		leftCol.Parent = page
		local lLayout = Instance.new("UIListLayout", leftCol)
		lLayout.Padding = UDim.new(0, 8)

		local rightCol = Instance.new("Frame")
		rightCol.Name = "RightCol"
		rightCol.Size = UDim2.new(0.49, 0, 1, 0)
		rightCol.Position = UDim2.new(0.51, 0, 0, 0)
		rightCol.BackgroundTransparency = 1
		rightCol.Parent = page
		local rLayout = Instance.new("UIListLayout", rightCol)
		rLayout.Padding = UDim.new(0, 8)
	end

	---Create a rounded dark card with red vertical accent bar.
	local function createCard(tabName, column, cardTitle)
		local parentCol = pages[tabName]:FindFirstChild(column == "Right" and "RightCol" or "LeftCol")
		local card = Instance.new("Frame")
		card.Size = UDim2.new(1, 0, 0, 44)
		card.AutomaticSize = Enum.AutomaticSize.Y
		card.BackgroundColor3 = THEME.card
		card.BorderSizePixel = 0
		card.Parent = parentCol
		round(card, 8)
		stroke(card, THEME.border)

		local cPad = Instance.new("UIPadding", card)
		cPad.PaddingTop = UDim.new(0, 10)
		cPad.PaddingBottom = UDim.new(0, 10)
		cPad.PaddingLeft = UDim.new(0, 10)
		cPad.PaddingRight = UDim.new(0, 10)

		local cList = Instance.new("UIListLayout", card)
		cList.Padding = UDim.new(0, 8)
		cList.SortOrder = Enum.SortOrder.LayoutOrder

		local titleRow = Instance.new("Frame")
		titleRow.Size = UDim2.new(1, 0, 0, 18)
		titleRow.BackgroundTransparency = 1
		titleRow.Parent = card

		local bar = Instance.new("Frame")
		bar.Size = UDim2.new(0, 3, 0, 14)
		bar.Position = UDim2.new(0, 0, 0, 2)
		bar.BackgroundColor3 = THEME.accent
		bar.BorderSizePixel = 0
		bar.Parent = titleRow
		round(bar, 2)

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.new(1, -10, 1, 0)
		lbl.Position = UDim2.new(0, 9, 0, 0)
		lbl.BackgroundTransparency = 1
		lbl.Font = Enum.Font.GothamBold
		lbl.Text = cardTitle
		lbl.TextColor3 = THEME.text
		lbl.TextSize = 12
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.Parent = titleRow

		return card
	end

	---Add modern pill toggle switch to card.
	local function addToggle(card, tabName, labelText, configKey)
		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, 0, 0, 24)
		row.BackgroundTransparency = 1
		row.Parent = card

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.new(1, -46, 1, 0)
		lbl.BackgroundTransparency = 1
		lbl.Font = Enum.Font.Gotham
		lbl.Text = labelText
		lbl.TextColor3 = THEME.text
		lbl.TextSize = 11
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.Parent = row

		local pill = Instance.new("TextButton")
		pill.Size = UDim2.new(0, 38, 0, 20)
		pill.Position = UDim2.new(1, -38, 0.5, -10)
		pill.BackgroundColor3 = THEME.toggleOff
		pill.Text = ""
		pill.Parent = row
		round(pill, 10)

		local knob = Instance.new("Frame")
		knob.Size = UDim2.new(0, 14, 0, 14)
		knob.Position = UDim2.new(0, 3, 0.5, -7)
		knob.BackgroundColor3 = Color3.fromRGB(245, 245, 245)
		knob.Parent = pill
		round(knob, 7)

		local function sync()
			local on = TapSimReborn.config[configKey]
			pill.BackgroundColor3 = on and THEME.accent or THEME.toggleOff
			knob.Position = on and UDim2.new(1, -17, 0.5, -7) or UDim2.new(0, 3, 0.5, -7)
		end
		sync()

		trackConn(pill.MouseButton1Click:Connect(function()
			TapSimReborn.config[configKey] = not TapSimReborn.config[configKey]
			sync()
		end))

		table.insert(TapSimReborn.searchItems, { tab = tabName, row = row, text = string.lower(labelText) })
	end

	---Add dropdown/cycle selector row to card.
	local function addDropdown(card, tabName, labelText, configKey, options)
		local box = Instance.new("TextButton")
		box.Size = UDim2.new(1, 0, 0, 28)
		box.BackgroundColor3 = THEME.input
		box.Text = ""
		box.Parent = card
		round(box, 6)
		stroke(box, THEME.border)

		local leftLbl = Instance.new("TextLabel")
		leftLbl.Size = UDim2.new(0.5, 0, 1, 0)
		leftLbl.Position = UDim2.new(0, 8, 0, 0)
		leftLbl.BackgroundTransparency = 1
		leftLbl.Font = Enum.Font.Gotham
		leftLbl.Text = labelText
		leftLbl.TextColor3 = THEME.subText
		leftLbl.TextSize = 11
		leftLbl.TextXAlignment = Enum.TextXAlignment.Left
		leftLbl.Parent = box

		local valLbl = Instance.new("TextLabel")
		valLbl.Size = UDim2.new(0.5, -10, 1, 0)
		valLbl.Position = UDim2.new(0.5, 0, 0, 0)
		valLbl.BackgroundTransparency = 1
		valLbl.Font = Enum.Font.GothamBold
		valLbl.TextColor3 = THEME.accent
		valLbl.TextSize = 11
		valLbl.TextXAlignment = Enum.TextXAlignment.Right
		valLbl.Parent = box

		local idx = 1
		local function sync()
			if #options == 0 then
				valLbl.Text = "None v"
				return
			end
			TapSimReborn.config[configKey] = options[idx]
			valLbl.Text = tostring(options[idx]) .. " v"
		end
		sync()

		trackConn(box.MouseButton1Click:Connect(function()
			if #options > 0 then
				idx = (idx % #options) + 1
				sync()
			end
		end))

		table.insert(TapSimReborn.searchItems, { tab = tabName, row = box, text = string.lower(labelText) })
	end

	---Add numeric slider row to card.
	local function addSlider(card, tabName, labelText, configKey, minVal, maxVal, step)
		local holder = Instance.new("Frame")
		holder.Size = UDim2.new(1, 0, 0, 38)
		holder.BackgroundTransparency = 1
		holder.Parent = card

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.new(0.7, 0, 0, 16)
		lbl.BackgroundTransparency = 1
		lbl.Font = Enum.Font.Gotham
		lbl.Text = labelText
		lbl.TextColor3 = THEME.text
		lbl.TextSize = 11
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.Parent = holder

		local badge = Instance.new("TextLabel")
		badge.Size = UDim2.new(0, 44, 0, 18)
		badge.Position = UDim2.new(1, -44, 0, 0)
		badge.BackgroundColor3 = THEME.input
		badge.Font = Enum.Font.GothamBold
		badge.Text = tostring(TapSimReborn.config[configKey])
		badge.TextColor3 = THEME.accent
		badge.TextSize = 10
		badge.Parent = holder
		round(badge, 4)

		local track = Instance.new("TextButton")
		track.Size = UDim2.new(1, 0, 0, 6)
		track.Position = UDim2.new(0, 0, 0, 26)
		track.BackgroundColor3 = THEME.input
		track.Text = ""
		track.Parent = holder
		round(track, 3)

		local fill = Instance.new("Frame")
		fill.Size = UDim2.new(0.5, 0, 1, 0)
		fill.BackgroundColor3 = THEME.accent
		fill.BorderSizePixel = 0
		fill.Parent = track
		round(fill, 3)

		local function setFromAlpha(alpha)
			alpha = math.clamp(alpha, 0, 1)
			local raw = minVal + (maxVal - minVal) * alpha
			local snapped = math.floor((raw / step) + 0.5) * step
			snapped = tonumber(string.format("%.2f", snapped))
			TapSimReborn.config[configKey] = snapped
			fill.Size = UDim2.new(alpha, 0, 1, 0)
			badge.Text = tostring(snapped)
		end

		local initAlpha = (TapSimReborn.config[configKey] - minVal) / (maxVal - minVal)
		fill.Size = UDim2.new(math.clamp(initAlpha, 0, 1), 0, 1, 0)

		trackConn(track.MouseButton1Click:Connect(function()
			local mouseX = userInputService:GetMouseLocation().X
			local rel = (mouseX - track.AbsolutePosition.X) / math.max(1, track.AbsoluteSize.X)
			setFromAlpha(rel)
		end))

		table.insert(TapSimReborn.searchItems, { tab = tabName, row = holder, text = string.lower(labelText) })
	end

	---Add action button to card.
	local function addButton(card, labelText, callback)
		local btn = Instance.new("TextButton")
		btn.Size = UDim2.new(1, 0, 0, 28)
		btn.BackgroundColor3 = THEME.input
		btn.Font = Enum.Font.GothamBold
		btn.Text = labelText
		btn.TextColor3 = THEME.text
		btn.TextSize = 11
		btn.Parent = card
		round(btn, 6)
		stroke(btn, THEME.border)
		trackConn(btn.MouseButton1Click:Connect(callback))
	end

	-- POPULATE TABS --
	local mainQuick = createCard("Main", "Left", "Quick Controls")
	addToggle(mainQuick, "Main", "Auto Tap", "autoTap")
	addToggle(mainQuick, "Main", "Auto Rebirth", "autoRebirth")
	addToggle(mainQuick, "Main", "Auto Hatch Egg", "autoHatch")
	addToggle(mainQuick, "Main", "Auto Thanksgiving Treasure", "autoTreasure")

	local mainInfo = createCard("Main", "Right", "Session Info")
	local infoLbl = Instance.new("TextLabel")
	infoLbl.Size = UDim2.new(1, 0, 0, 75)
	infoLbl.BackgroundTransparency = 1
	infoLbl.Font = Enum.Font.Gotham
	infoLbl.Text = "Status: Active & Ready\nUse top tabs or Search bar to filter features quickly.\nAll remotes scanned automatically."
	infoLbl.TextColor3 = THEME.subText
	infoLbl.TextSize = 11
	infoLbl.TextWrapped = true
	infoLbl.TextXAlignment = Enum.TextXAlignment.Left
	infoLbl.Parent = mainInfo

	local tapCard = createCard("Farm", "Left", "Tap")
	addToggle(tapCard, "Farm", "Auto Tap", "autoTap")
	addSlider(tapCard, "Farm", "Tap Delay (s)", "tapDelay", 0.01, 0.5, 0.01)

	local rebirthCard = createCard("Farm", "Left", "Rebirth")
	addToggle(rebirthCard, "Farm", "Auto Rebirth", "autoRebirth")
	addDropdown(rebirthCard, "Farm", "Rebirth Amount", "rebirthAmount", { 1, 5, 15, 50, 100, 500, 1000 })

	local hatchCard = createCard("Farm", "Right", "Hatch")
	addToggle(hatchCard, "Farm", "Auto Hatch", "autoHatch")
	addDropdown(hatchCard, "Farm", "Egg", "selectedEgg", getEggs())
	addDropdown(hatchCard, "Farm", "Hatch Mode", "hatchMode", { "Single", "Triple", "Max" })

	local equipCard = createCard("Pets", "Left", "Equip")
	addToggle(equipCard, "Pets", "Auto Equip Best", "autoEquipBest")

	local deleteCard = createCard("Pets", "Right", "Delete Junk")
	addToggle(deleteCard, "Pets", "Auto Delete Junk", "autoDeleteJunk")
	addDropdown(deleteCard, "Pets", "Rarities to delete", "deleteRarity", { "Common", "Common, Rare", "Common, Rare, Epic" })

	local goldCard = createCard("Machines", "Left", "Golden Machine")
	addToggle(goldCard, "Machines", "Auto Golden", "autoGold")
	addSlider(goldCard, "Machines", "Copies per craft", "craftCopies", 1, 6, 1)
	addButton(goldCard, "Craft Gold Now", function()
		craftPets("Gold")
	end)

	local diamondCard = createCard("Machines", "Right", "Diamond & Rainbow")
	addToggle(diamondCard, "Machines", "Auto Diamond", "autoDiamond")
	addToggle(diamondCard, "Machines", "Auto Rainbow", "autoRainbow")
	addButton(diamondCard, "Craft Diamond Now", function()
		craftPets("Diamond")
	end)

	local tgCard = createCard("Events", "Left", "Thanksgiving Treasure Hunt")
	addToggle(tgCard, "Events", "Auto Find & TP Treasure", "autoTreasure")
	addToggle(tgCard, "Events", "Auto Digging Minigame", "autoDig")
	addButton(tgCard, "Teleport Nearest Treasure", function()
		local t = findTreasure()
		local r = getRoot()
		if t and r then
			r.CFrame = t.CFrame + Vector3.new(0, 3, 0)
		end
	end)

	local digCard = createCard("Minigames", "Left", "Dig Site & Excavation")
	addToggle(digCard, "Minigames", "Auto Dig", "autoDig")
	addButton(digCard, "Trigger Dig Action Once", runDigMinigame)

	local skillCard = createCard("Upgrades", "Left", "Skill Tree & Unlocks")
	addToggle(skillCard, "Upgrades", "Auto Skill Tree", "autoSkillTree")
	addToggle(skillCard, "Upgrades", "Auto Unlock Zones", "autoUnlockZones")

	local gemCard = createCard("Upgrades", "Right", "Gem Upgrades")
	addToggle(gemCard, "Upgrades", "Auto Gem Upgrades", "autoGemUpgrades")

	local claimCard = createCard("Rewards", "Left", "Claims")
	addToggle(claimCard, "Rewards", "Auto Claim Quests", "autoClaimQuests")
	addToggle(claimCard, "Rewards", "Auto Offline Rewards", "autoOfflineRewards")
	addToggle(claimCard, "Rewards", "Auto Open Gifts", "autoOpenGifts")

	local progCard = createCard("Stats", "Left", "Session Progress")
	local statLbl = Instance.new("TextLabel")
	statLbl.Size = UDim2.new(1, 0, 0, 95)
	statLbl.BackgroundTransparency = 1
	statLbl.Font = Enum.Font.Gotham
	statLbl.TextColor3 = THEME.subText
	statLbl.TextSize = 11
	statLbl.TextXAlignment = Enum.TextXAlignment.Left
	statLbl.TextYAlignment = Enum.TextYAlignment.Top
	statLbl.Parent = progCard

	spawnLoop(function()
		while TapSimReborn.running do
			local s = TapSimReborn.stats
			local mins = math.floor((os.time() - s.startTime) / 60)
			statLbl.Text = string.format("Taps Done: %d\nEggs Opened: %d\nPets Crafted: %d\nTreasures Found: %d\nSession Time: %d min", s.tapsDone, s.eggsOpened, s.craftsDone, s.treasuresFound, mins)
			task.wait(1)
		end
	end)

	local whCard = createCard("Webhook", "Left", "Discord Webhook")
	addToggle(whCard, "Webhook", "Post to Discord", "webhookEnabled")
	addToggle(whCard, "Webhook", "Hide my username", "hideUsername")
	addSlider(whCard, "Webhook", "Report every (min)", "webhookInterval", 5, 60, 5)

	local urlInput = Instance.new("TextBox")
	urlInput.Size = UDim2.new(1, 0, 0, 28)
	urlInput.BackgroundColor3 = THEME.input
	urlInput.PlaceholderText = "https://discord.com/api/webhooks/..."
	urlInput.PlaceholderColor3 = THEME.subText
	urlInput.Text = ""
	urlInput.TextColor3 = THEME.text
	urlInput.TextSize = 10
	urlInput.ClearTextOnFocus = false
	urlInput.Parent = whCard
	round(urlInput, 6)
	trackConn(urlInput.FocusLost:Connect(function()
		TapSimReborn.config.webhookUrl = urlInput.Text
	end))

	addButton(whCard, "Send test", function()
		TapSimReborn.config.webhookUrl = urlInput.Text
		sendWebhook("Webhook Test", "PotentHub connected successfully!")
	end)

	-- Real-Time Search Filter Logic.
	trackConn(searchBox:GetPropertyChangedSignal("Text"):Connect(function()
		local q = string.lower(searchBox.Text)
		if q == "" then
			for _, item in ipairs(TapSimReborn.searchItems) do
				item.row.Visible = true
			end
			selectTab(TapSimReborn.activeTab)
			return
		end

		local firstMatchTab = nil
		for _, item in ipairs(TapSimReborn.searchItems) do
			local matched = string.find(item.text, q, 1, true) and true or false
			item.row.Visible = matched
			if matched and not firstMatchTab then
				firstMatchTab = item.tab
			end
		end
		if firstMatchTab then
			selectTab(firstMatchTab)
		end
	end))

	selectTab("Farm")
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
xpcall(TapSimReborn.init, onInitializeError
