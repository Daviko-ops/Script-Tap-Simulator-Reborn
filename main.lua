if not shared then return warn("No shared, no script.") end

loadstring("getfenv().LPH_NO_VIRTUALIZE = function(...) return ... end")()
getfenv().PP_SCRAMBLE_NUM = function(...) return ... end
getfenv().PP_SCRAMBLE_STR = function(...) return ... end
getfenv().PP_SCRAMBLE_RE_NUM = function(...) return ... end

local TapSimReborn = {
	running = false,
	minimized = false,
	activeTab = "Farm",
	conns = {},
	threads = {},
	searchItems = {},
	remotes = {},
	stats = { start = os.time(), taps = 0, eggs = 0, crafts = 0, treasures = 0 },
	cfg = {
		banner = "rbxassetid://13321848320",
		autoTap = false, tapDelay = 0.05,
		autoRebirth = false, rebirthAmt = 1,
		autoHatch = false, egg = "", hatchMode = "Single",
		autoEquip = false, autoDelete = false, delRarity = "Common, Rare",
		autoGold = false, autoDiamond = false, autoRainbow = false, copies = 5,
		autoTreasure = false, autoDig = false,
		autoSkill = false, autoGem = false, autoZone = false,
		autoQuest = false, autoOffline = false, autoGift = false,
		whOn = false, whUrl = "", whMin = 30, hideUser = false
	}
}

-- Constants.
local GUI_NAME = "PotentHub_TapSimReborn"
local TABS = { "Main", "Farm", "Pets", "Machines", "Events", "Minigames", "Upgrades", "Rewards", "Stats", "Webhook" }
local C = {
	bg = Color3.fromRGB(24, 15, 17), top = Color3.fromRGB(28, 18, 20),
	card = Color3.fromRGB(34, 21, 24), inp = Color3.fromRGB(45, 28, 32),
	brd = Color3.fromRGB(68, 40, 46), acc = Color3.fromRGB(238, 82, 83),
	txt = Color3.fromRGB(245, 240, 242), sub = Color3.fromRGB(170, 150, 155),
	off = Color3.fromRGB(72, 65, 68), grn = Color3.fromRGB(68, 214, 124)
}

-- Services.
local players = game:GetService("Players")
local repStorage = game:GetService("ReplicatedStorage")
local uis = game:GetService("UserInputService")
local vim = game:GetService("VirtualInputManager")
local http = game:GetService("HttpService")
local ws = game:GetService("Workspace")
local coreGui = game:GetService("CoreGui")

local lp = players.LocalPlayer
local gui = nil

local function track(c) table.insert(TapSimReborn.conns, c) return c end
local function loop(fn) local t = task.spawn(fn) table.insert(TapSimReborn.threads, t) return t end
local function uiRound(p, r) local u = Instance.new("UICorner", p) u.CornerRadius = UDim.new(0, r) end
local function uiStroke(p) local s = Instance.new("UIStroke", p) s.Color = C.brd s.Thickness = 1 s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border end

local function fire(rem, ...)
	if not rem then return end
	if rem:IsA("RemoteEvent") then rem:FireServer(...)
	elseif rem:IsA("RemoteFunction") then task.spawn(rem.InvokeServer, rem, ...) end
end

local function sendWebhook(title, desc)
	local url = TapSimReborn.cfg.whUrl
	if #url < 10 or not string.find(url, "discord.com/api/webhooks") then return end
	local req = request or (syn and syn.request) or http_request
	if not req then return end
	local user = TapSimReborn.cfg.hideUser and "Hidden" or lp.Name
	pcall(req, {
		Url = url, Method = "POST", Headers = { ["Content-Type"] = "application/json" },
		Body = http:JSONEncode({ embeds = {{ title = "PotentHub | " .. title, description = desc, color = 15618643, footer = { text = "Player: " .. user } }} })
	})
end

local function scanRemotes()
	local r = TapSimReborn.remotes
	for _, o in ipairs(repStorage:GetDescendants()) do
		if o:IsA("RemoteEvent") or o:IsA("RemoteFunction") then
			local n = string.lower(o.Name)
			if string.find(n, "tap") or string.find(n, "click") then r.tap = r.tap or o
			elseif string.find(n, "rebirth") then r.rebirth = r.rebirth or o
			elseif string.find(n, "hatch") or string.find(n, "egg") then r.hatch = r.hatch or o
			elseif string.find(n, "craft") or string.find(n, "golden") or string.find(n, "rainbow") or string.find(n, "diamond") then r.craft = r.craft or o
			elseif string.find(n, "dig") or string.find(n, "shovel") or string.find(n, "excavat") then r.dig = r.dig or o
			elseif string.find(n, "treasure") or string.find(n, "chest") or string.find(n, "thanksgiving") then r.treasure = r.treasure or o
			elseif string.find(n, "upgrade") or string.find(n, "skill") or string.find(n, "unlock") then r.upgrade = r.upgrade or o
			elseif string.find(n, "reward") or string.find(n, "claim") or string.find(n, "gift") then r.reward = r.reward or o end
		end
	end
end

local function getRoot() return lp.Character and lp.Character:FindFirstChild("HumanoidRootPart") end

local function getEggs()
	local list, seen = {}, {}
	for _, o in ipairs(ws:GetDescendants()) do
		if (o:IsA("Model") or o:IsA("Folder")) and string.find(string.lower(o.Name), "egg") and not seen[o.Name] then
			seen[o.Name] = true
			table.insert(list, o.Name)
		end
	end
	table.sort(list)
	if #list > 0 and TapSimReborn.cfg.egg == "" then TapSimReborn.cfg.egg = list[1] end
	return list
end

local function craftPets(target)
	if not getgc or not TapSimReborn.remotes.craft then return end
	local need, buckets = TapSimReborn.cfg.copies, {}
	for _, it in ipairs(getgc(true)) do
		if typeof(it) == "table" then
			local name = rawget(it, "Name") or rawget(it, "PetName") or rawget(it, "Id")
			local tier = rawget(it, "Tier") or rawget(it, "Type") or rawget(it, "RarityType") or "Normal"
			local uid = rawget(it, "UID") or rawget(it, "UUID") or rawget(it, "Key")
			if typeof(name) == "string" and uid and not rawget(it, "Locked") then
				local ok = (target == "Gold" and (tier == "Normal" or tier == "Basic" or tier == 1))
					or (target == "Diamond" and (tier == "Gold" or tier == "Golden" or tier == 2))
					or (target == "Rainbow" and (tier == "Diamond" or tier == 3))
				if ok then
					local k = name .. "_" .. tostring(tier)
					buckets[k] = buckets[k] or {}
					table.insert(buckets[k], uid)
				end
			end
		end
	end
	for _, uids in pairs(buckets) do
		if #uids >= need then
			local batch = {}
			for i = 1, need do table.insert(batch, uids[i]) end
			fire(TapSimReborn.remotes.craft, batch, target)
			fire(TapSimReborn.remotes.craft, target, batch)
			TapSimReborn.stats.crafts = TapSimReborn.stats.crafts + 1
			task.wait(0.15)
		end
	end
end

local function findTreasure()
	for _, o in ipairs(ws:GetDescendants()) do
		local n = string.lower(o.Name)
		if string.find(n, "treasure") or string.find(n, "digspot") or string.find(n, "buried") or string.find(n, "thanksgiving") or string.find(n, "xmark") then
			if o:IsA("BasePart") and o.Transparency < 1 then return o
			elseif o:IsA("Model") then local p = o.PrimaryPart or o:FindFirstChildWhichIsA("BasePart") if p then return p end end
		end
		if (o:IsA("ProximityPrompt") or o:IsA("ClickDetector")) and o.Parent and o.Parent:IsA("BasePart") then
			local pn = string.lower(o.Parent.Name)
			local an = o:IsA("ProximityPrompt") and string.lower(o.ActionText .. o.ObjectText) or ""
			if string.find(pn, "treasure") or string.find(pn, "chest") or string.find(pn, "dig") or string.find(an, "dig") or string.find(an, "treasure") then return o.Parent end
		end
	end
	for _, box in ipairs({ lp.Character, lp:FindFirstChildOfClass("Backpack") }) do
		if box then
			for _, tool in ipairs(box:GetChildren()) do
				if tool:IsA("Tool") and string.find(string.lower(tool.Name), "map") then
					local pos = tool:GetAttribute("TargetPosition") or tool:GetAttribute("Position") or tool:GetAttribute("Location")
					if typeof(pos) == "Vector3" then local p = Instance.new("Part") p.CFrame = CFrame.new(pos) return p end
				end
			end
		end
	end
	return nil
end

local function runDig()
	if TapSimReborn.remotes.dig then fire(TapSimReborn.remotes.dig) fire(TapSimReborn.remotes.dig, "Dig") end
	local root = getRoot()
	if root then
		for _, d in ipairs(ws:GetDescendants()) do
			if d:IsA("ProximityPrompt") and d.Enabled and d.Parent and d.Parent:IsA("BasePart") and (d.Parent.Position - root.Position).Magnitude <= 25 and fireproximityprompt then
				fireproximityprompt(d)
			elseif d:IsA("ClickDetector") and d.Parent and d.Parent:IsA("BasePart") and (d.Parent.Position - root.Position).Magnitude <= 25 and fireclickdetector then
				fireclickdetector(d)
			end
		end
	end
	local pg = lp:FindFirstChildOfClass("PlayerGui")
	if not pg then return end
	for _, g in ipairs(pg:GetChildren()) do
		if g:IsA("ScreenGui") and g.Enabled then
			local gn = string.lower(g.Name)
			if string.find(gn, "dig") or string.find(gn, "treasure") or string.find(gn, "minigame") or string.find(gn, "excavat") then
				local cur, zone = nil, nil
				for _, el in ipairs(g:GetDescendants()) do
					if el:IsA("GuiObject") and el.Visible then
						local en = string.lower(el.Name)
						if string.find(en, "cursor") or string.find(en, "pointer") or string.find(en, "indicator") or string.find(en, "needle") then cur = el
						elseif string.find(en, "target") or string.find(en, "zone") or string.find(en, "green") or string.find(en, "sweet") or string.find(en, "hit") then zone = el
						elseif el:IsA("GuiButton") and (string.find(en, "dig") or string.find(en, "tap") or string.find(en, "hit")) and firesignal then
							firesignal(el.Activated) firesignal(el.MouseButton1Click)
						end
					end
				end
				local click = true
				if cur and zone then
					local cp, cs, zp, zs = cur.AbsolutePosition, cur.AbsoluteSize, zone.AbsolutePosition, zone.AbsoluteSize
					click = (cp.X + cs.X >= zp.X) and (cp.X <= zp.X + zs.X) and (cp.Y + cs.Y >= zp.Y) and (cp.Y <= zp.Y + zs.Y)
				end
				if click then
					vim:SendMouseButtonEvent(0, 0, 0, true, game, 1)
					task.wait(0.02)
					vim:SendMouseButtonEvent(0, 0, 0, false, game, 1)
				end
			end
		end
	end
end

local function startLoops()
	loop(function()
		while TapSimReborn.running do
			if TapSimReborn.cfg.autoTap then
				if TapSimReborn.remotes.tap then fire(TapSimReborn.remotes.tap)
				else vim:SendMouseButtonEvent(0, 0, 0, true, game, 1) vim:SendMouseButtonEvent(0, 0, 0, false, game, 1) end
				TapSimReborn.stats.taps = TapSimReborn.stats.taps + 1
			end
			task.wait(TapSimReborn.cfg.tapDelay)
		end
	end)
	loop(function()
		while TapSimReborn.running do
			if TapSimReborn.cfg.autoRebirth then fire(TapSimReborn.remotes.rebirth, TapSimReborn.cfg.rebirthAmt) end
			task.wait(0.5)
		end
	end)
	loop(function()
		while TapSimReborn.running do
			if TapSimReborn.cfg.autoHatch and #TapSimReborn.cfg.egg > 0 then
				local m = TapSimReborn.cfg.hatchMode == "Triple" and 3 or (TapSimReborn.cfg.hatchMode == "Max" and 8 or 1)
				fire(TapSimReborn.remotes.hatch, TapSimReborn.cfg.egg, m)
				TapSimReborn.stats.eggs = TapSimReborn.stats.eggs + m
			end
			task.wait(0.25)
		end
	end)
	loop(function()
		while TapSimReborn.running do
			if TapSimReborn.cfg.autoGold then craftPets("Gold") end
			if TapSimReborn.cfg.autoDiamond then craftPets("Diamond") end
			if TapSimReborn.cfg.autoRainbow then craftPets("Rainbow") end
			task.wait(1)
		end
	end)
	loop(function()
		while TapSimReborn.running do
			if TapSimReborn.cfg.autoTreasure then
				local bp, ch = lp:FindFirstChildOfClass("Backpack"), lp.Character
				if bp and ch then
					for _, it in ipairs(bp:GetChildren()) do
						if it:IsA("Tool") and string.find(string.lower(it.Name), "map") then it.Parent = ch break end
					end
				end
				local t, r = findTreasure(), getRoot()
				if t and r then
					if (r.Position - t.Position).Magnitude > 8 then
						r.CFrame = t.CFrame + Vector3.new(0, 3, 0)
						TapSimReborn.stats.treasures = TapSimReborn.stats.treasures + 1
						task.wait(0.2)
					end
					fire(TapSimReborn.remotes.treasure, t)
					runDig()
				end
			end
			if TapSimReborn.cfg.autoDig then runDig() end
			task.wait(0.35)
		end
	end)
	loop(function()
		while TapSimReborn.running do
			if TapSimReborn.cfg.autoSkill then fire(TapSimReborn.remotes.upgrade, "SkillTree") end
			if TapSimReborn.cfg.autoGem then fire(TapSimReborn.remotes.upgrade, "GemUpgrade") end
			if TapSimReborn.cfg.autoZone then fire(TapSimReborn.remotes.upgrade, "UnlockZone") end
			if TapSimReborn.cfg.autoQuest then fire(TapSimReborn.remotes.reward, "Quests") end
			if TapSimReborn.cfg.autoOffline then fire(TapSimReborn.remotes.reward, "Offline") end
			if TapSimReborn.cfg.autoGift then fire(TapSimReborn.remotes.reward, "Gifts") end
			task.wait(2)
		end
	end)
	loop(function()
		while TapSimReborn.running do
			task.wait(math.max(60, TapSimReborn.cfg.whMin * 60))
			if TapSimReborn.cfg.whOn then
				local s = TapSimReborn.stats
				sendWebhook("Live Stats", string.format("Taps: %d | Eggs: %d | Crafts: %d | Treasures: %d", s.taps, s.eggs, s.crafts, s.treasures))
			end
		end
	end)
end

local function drag(handle, target)
	local on, sp, tp = false, nil, nil
	track(handle.InputBegan:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then on, sp, tp = true, i.Position, target.Position end
	end))
	track(uis.InputChanged:Connect(function(i)
		if on and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
			local d = i.Position - sp
			target.Position = UDim2.new(tp.X.Scale, tp.X.Offset + d.X, tp.Y.Scale, tp.Y.Offset + d.Y)
		end
	end))
	track(uis.InputEnded:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then on = false end
	end))
end

local function buildUI()
	local pg = (gethui and gethui()) or coreGui
	if pg:FindFirstChild(GUI_NAME) then pg[GUI_NAME]:Destroy() end

	gui = Instance.new("ScreenGui", pg)
	gui.Name = GUI_NAME
	gui.ResetOnSpawn = false

	local topPill = Instance.new("Frame", gui)
	topPill.Size = UDim2.new(0, 680, 0, 38)
	topPill.Position = UDim2.new(0.5, -340, 0.04, 0)
	topPill.BackgroundColor3 = C.top
	uiRound(topPill, 18)
	uiStroke(topPill)

	local tabScroll = Instance.new("ScrollingFrame", topPill)
	tabScroll.Size = UDim2.new(1, -24, 1, 0)
	tabScroll.Position = UDim2.new(0, 12, 0, 0)
	tabScroll.BackgroundTransparency = 1
	tabScroll.ScrollBarThickness = 0
	tabScroll.CanvasSize = UDim2.new(0, 740, 0, 0)
	local tl = Instance.new("UIListLayout", tabScroll)
	tl.FillDirection = Enum.FillDirection.Horizontal
	tl.VerticalAlignment = Enum.VerticalAlignment.Center
	tl.Padding = UDim.new(0, 6)

	local win = Instance.new("Frame", gui)
	win.Size = UDim2.new(0, 720, 0, 410)
	win.Position = UDim2.new(0.5, -360, 0.5, -185)
	win.BackgroundColor3 = C.bg
	win.ClipsDescendants = true
	uiRound(win, 12)
	uiStroke(win)

	local banner = Instance.new("Frame", win)
	banner.Size = UDim2.new(0, 165, 1, 0)
	banner.BackgroundColor3 = Color3.fromRGB(48, 14, 18)
	local bImg = Instance.new("ImageLabel", banner)
	bImg.Size = UDim2.new(1, 0, 1, 0)
	bImg.BackgroundTransparency = 1
	bImg.ScaleType = Enum.ScaleType.Crop
	bImg.Image = TapSimReborn.cfg.banner

	local right = Instance.new("Frame", win)
	right.Size = UDim2.new(1, -165, 1, 0)
	right.Position = UDim2.new(0, 165, 0, 0)
	right.BackgroundTransparency = 1

	local hdr = Instance.new("Frame", right)
	hdr.Size = UDim2.new(1, 0, 0, 48)
	hdr.BackgroundTransparency = 1
	drag(hdr, win)
	drag(topPill, win)

	local av = Instance.new("ImageLabel", hdr)
	av.Size = UDim2.new(0, 30, 0, 30)
	av.Position = UDim2.new(0, 12, 0, 9)
	av.BackgroundColor3 = C.acc
	av.Image = TapSimReborn.cfg.banner
	uiRound(av, 15)

	local hTitle = Instance.new("TextLabel", hdr)
	hTitle.Size = UDim2.new(0, 125, 0, 18)
	hTitle.Position = UDim2.new(0, 48, 0, 7)
	hTitle.BackgroundTransparency = 1
	hTitle.Font = Enum.Font.GothamBold
	hTitle.Text = "PotentHub"
	hTitle.TextColor3 = C.txt
	hTitle.TextSize = 13
	hTitle.TextXAlignment = Enum.TextXAlignment.Left

	local hSub = Instance.new("TextLabel", hdr)
	hSub.Size = UDim2.new(0, 125, 0, 14)
	hSub.Position = UDim2.new(0, 48, 0, 24)
	hSub.BackgroundTransparency = 1
	hSub.Font = Enum.Font.Gotham
	hSub.Text = "Tap Simulator Reborn"
	hSub.TextColor3 = C.sub
	hSub.TextSize = 10
	hSub.TextXAlignment = Enum.TextXAlignment.Left

	local search = Instance.new("TextBox", hdr)
	search.Size = UDim2.new(0, 160, 0, 28)
	search.Position = UDim2.new(0, 175, 0, 10)
	search.BackgroundColor3 = C.inp
	search.Font = Enum.Font.Gotham
	search.PlaceholderText = "Search..."
	search.PlaceholderColor3 = C.sub
	search.Text = ""
	search.TextColor3 = C.txt
	search.TextSize = 12
	search.ClearTextOnFocus = false
	uiRound(search, 7)
	uiStroke(search)
	Instance.new("UIPadding", search).PaddingLeft = UDim.new(0, 10)

	local pName = Instance.new("TextLabel", hdr)
	pName.Size = UDim2.new(0, 95, 0, 16)
	pName.Position = UDim2.new(1, -195, 0, 8)
	pName.BackgroundTransparency = 1
	pName.Font = Enum.Font.GothamBold
	pName.Text = lp.DisplayName
	pName.TextColor3 = C.txt
	pName.TextSize = 11
	pName.TextXAlignment = Enum.TextXAlignment.Right

	local pId = Instance.new("TextLabel", hdr)
	pId.Size = UDim2.new(0, 95, 0, 14)
	pId.Position = UDim2.new(1, -195, 0, 23)
	pId.BackgroundTransparency = 1
	pId.Font = Enum.Font.Gotham
	pId.Text = "ID: " .. tostring(lp.UserId)
	pId.TextColor3 = C.sub
	pId.TextSize = 9
	pId.TextXAlignment = Enum.TextXAlignment.Right

	local pAv = Instance.new("ImageLabel", hdr)
	pAv.Size = UDim2.new(0, 28, 0, 28)
	pAv.Position = UDim2.new(1, -94, 0, 10)
	pAv.BackgroundColor3 = C.card
	uiRound(pAv, 14)
	task.spawn(function()
		local ok, img = pcall(players.GetUserThumbnailAsync, players, lp.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size48x48)
		if ok and img then pAv.Image = img end
	end)

	local dot = Instance.new("Frame", hdr)
	dot.Size = UDim2.new(0, 8, 0, 8)
	dot.Position = UDim2.new(1, -56, 0, 20)
	dot.BackgroundColor3 = C.grn
	uiRound(dot, 4)

	local minB = Instance.new("TextButton", hdr)
	minB.Size = UDim2.new(0, 22, 0, 22)
	minB.Position = UDim2.new(1, -44, 0, 13)
	minB.BackgroundTransparency = 1
	minB.Font = Enum.Font.GothamBold
	minB.Text = "-"
	minB.TextColor3 = C.sub
	minB.TextSize = 14
	track(minB.MouseButton1Click:Connect(function() TapSimReborn.minimized = not TapSimReborn.minimized win.Visible = not TapSimReborn.minimized end))

	local clsB = Instance.new("TextButton", hdr)
	clsB.Size = UDim2.new(0, 22, 0, 22)
	clsB.Position = UDim2.new(1, -22, 0, 13)
	clsB.BackgroundTransparency = 1
	clsB.Font = Enum.Font.GothamBold
	clsB.Text = "X"
	clsB.TextColor3 = C.sub
	clsB.TextSize = 12
	track(clsB.MouseButton1Click:Connect(function() TapSimReborn.detach() end))

	local badge = Instance.new("TextLabel", right)
	badge.Size = UDim2.new(0, 84, 0, 24)
	badge.Position = UDim2.new(0, 12, 0, 50)
	badge.BackgroundColor3 = C.acc
	badge.Font = Enum.Font.GothamBold
	badge.Text = TapSimReborn.activeTab
	badge.TextColor3 = C.txt
	badge.TextSize = 11
	uiRound(badge, 6)

	local holder = Instance.new("Frame", right)
	holder.Size = UDim2.new(1, -24, 1, -84)
	holder.Position = UDim2.new(0, 12, 0, 80)
	holder.BackgroundTransparency = 1

	local pages, tBtns = {}, {}
	local function setTab(name)
		TapSimReborn.activeTab = name
		badge.Text = name
		for k, p in pairs(pages) do p.Visible = (k == name) end
		for k, b in pairs(tBtns) do
			local on = (k == name)
			b.BackgroundColor3 = on and C.inp or C.top
			b.TextColor3 = on and C.txt or C.sub
		end
	end

	for _, name in ipairs(TABS) do
		local b = Instance.new("TextButton", tabScroll)
		b.Size = UDim2.new(0, 66, 0, 26)
		b.BackgroundColor3 = C.top
		b.Font = Enum.Font.GothamSemibold
		b.Text = name
		b.TextColor3 = C.sub
		b.TextSize = 11
		uiRound(b, 6)
		tBtns[name] = b
		track(b.MouseButton1Click:Connect(function() setTab(name) end))

		local pgF = Instance.new("ScrollingFrame", holder)
		pgF.Size = UDim2.new(1, 0, 1, 0)
		pgF.BackgroundTransparency = 1
		pgF.ScrollBarThickness = 3
		pgF.CanvasSize = UDim2.new(0, 0, 0, 420)
		pgF.Visible = false
		pages[name] = pgF

		local lc = Instance.new("Frame", pgF)
		lc.Name = "Left"
		lc.Size = UDim2.new(0.49, 0, 1, 0)
		lc.BackgroundTransparency = 1
		Instance.new("UIListLayout", lc).Padding = UDim.new(0, 8)

		local rc = Instance.new("Frame", pgF)
		rc.Name = "Right"
		rc.Size = UDim2.new(0.49, 0, 1, 0)
		rc.Position = UDim2.new(0.51, 0, 0, 0)
		rc.BackgroundTransparency = 1
		Instance.new("UIListLayout", rc).Padding = UDim.new(0, 8)
	end

	local function card(tab, side, title)
		local c = Instance.new("Frame", pages[tab][side])
		c.Size = UDim2.new(1, 0, 0, 44)
		c.AutomaticSize = Enum.AutomaticSize.Y
		c.BackgroundColor3 = C.card
		uiRound(c, 8)
		uiStroke(c)
		local p = Instance.new("UIPadding", c)
		p.PaddingTop, p.PaddingBottom, p.PaddingLeft, p.PaddingRight = UDim.new(0, 10), UDim.new(0, 10), UDim.new(0, 10), UDim.new(0, 10)
		Instance.new("UIListLayout", c).Padding = UDim.new(0, 8)

		local tr = Instance.new("Frame", c)
		tr.Size = UDim2.new(1, 0, 0, 18)
		tr.BackgroundTransparency = 1
		local bar = Instance.new("Frame", tr)
		bar.Size = UDim2.new(0, 3, 0, 14)
		bar.Position = UDim2.new(0, 0, 0, 2)
		bar.BackgroundColor3 = C.acc
		uiRound(bar, 2)
		local l = Instance.new("TextLabel", tr)
		l.Size = UDim2.new(1, -10, 1, 0)
		l.Position = UDim2.new(0, 9, 0, 0)
		l.BackgroundTransparency = 1
		l.Font = Enum.Font.GothamBold
		l.Text = title
		l.TextColor3 = C.txt
		l.TextSize = 12
		l.TextXAlignment = Enum.TextXAlignment.Left
		return c
	end

	local function toggle(c, tab, text, key)
		local row = Instance.new("Frame", c)
		row.Size = UDim2.new(1, 0, 0, 24)
		row.BackgroundTransparency = 1
		local l = Instance.new("TextLabel", row)
		l.Size = UDim2.new(1, -46, 1, 0)
		l.BackgroundTransparency = 1
		l.Font = Enum.Font.Gotham
		l.Text = text
		l.TextColor3 = C.txt
		l.TextSize = 11
		l.TextXAlignment = Enum.TextXAlignment.Left

		local pill = Instance.new("TextButton", row)
		pill.Size = UDim2.new(0, 38, 0, 20)
		pill.Position = UDim2.new(1, -38, 0.5, -10)
		pill.Text = ""
		uiRound(pill, 10)
		local knob = Instance.new("Frame", pill)
		knob.Size = UDim2.new(0, 14, 0, 14)
		knob.BackgroundColor3 = Color3.fromRGB(245, 245, 245)
		uiRound(knob, 7)

		local function sync()
			local on = TapSimReborn.cfg[key]
			pill.BackgroundColor3 = on and C.acc or C.off
			knob.Position = on and UDim2.new(1, -17, 0.5, -7) or UDim2.new(0, 3, 0.5, -7)
		end
		sync()
		track(pill.MouseButton1Click:Connect(function() TapSimReborn.cfg[key] = not TapSimReborn.cfg[key] sync() end))
		table.insert(TapSimReborn.searchItems, { tab = tab, row = row, txt = string.lower(text) })
	end

	local function drop(c, tab, text, key, opts)
		local box = Instance.new("TextButton", c)
		box.Size = UDim2.new(1, 0, 0, 28)
		box.BackgroundColor3 = C.inp
		box.Text = ""
		uiRound(box, 6)
		uiStroke(box)
		local ll = Instance.new("TextLabel", box)
		ll.Size = UDim2.new(0.5, 0, 1, 0)
		ll.Position = UDim2.new(0, 8, 0, 0)
		ll.BackgroundTransparency = 1
		ll.Font = Enum.Font.Gotham
		ll.Text = text
		ll.TextColor3 = C.sub
		ll.TextSize = 11
		ll.TextXAlignment = Enum.TextXAlignment.Left
		local vl = Instance.new("TextLabel", box)
		vl.Size = UDim2.new(0.5, -10, 1, 0)
		vl.Position = UDim2.new(0.5, 0, 0, 0)
		vl.BackgroundTransparency = 1
		vl.Font = Enum.Font.GothamBold
		vl.TextColor3 = C.acc
		vl.TextSize = 11
		vl.TextXAlignment = Enum.TextXAlignment.Right

		local idx = 1
		local function sync()
			if #opts == 0 then vl.Text = "None v" return end
			TapSimReborn.cfg[key] = opts[idx]
			vl.Text = tostring(opts[idx]) .. " v"
		end
		sync()
		track(box.MouseButton1Click:Connect(function() if #opts > 0 then idx = (idx % #opts) + 1 sync() end end))
		table.insert(TapSimReborn.searchItems, { tab = tab, row = box, txt = string.lower(text) })
	end

	local function slider(c, tab, text, key, minV, maxV, step)
		local h = Instance.new("Frame", c)
		h.Size = UDim2.new(1, 0, 0, 38)
		h.BackgroundTransparency = 1
		local l = Instance.new("TextLabel", h)
		l.Size = UDim2.new(0.7, 0, 0, 16)
		l.BackgroundTransparency = 1
		l.Font = Enum.Font.Gotham
		l.Text = text
		l.TextColor3 = C.txt
		l.TextSize = 11
		l.TextXAlignment = Enum.TextXAlignment.Left
		local bdg = Instance.new("TextLabel", h)
		bdg.Size = UDim2.new(0, 44, 0, 18)
		bdg.Position = UDim2.new(1, -44, 0, 0)
		bdg.BackgroundColor3 = C.inp
		bdg.Font = Enum.Font.GothamBold
		bdg.Text = tostring(TapSimReborn.cfg[key])
		bdg.TextColor3 = C.acc
		bdg.TextSize = 10
		uiRound(bdg, 4)

		local trk = Instance.new("TextButton", h)
		trk.Size = UDim2.new(1, 0, 0, 6)
		trk.Position = UDim2.new(0, 0, 0, 26)
		trk.BackgroundColor3 = C.inp
		trk.Text = ""
		uiRound(trk, 3)
		local fill = Instance.new("Frame", trk)
		fill.BackgroundColor3 = C.acc
		fill.Size = UDim2.new(math.clamp((TapSimReborn.cfg[key] - minV) / (maxV - minV), 0, 1), 0, 1, 0)
		uiRound(fill, 3)

		track(trk.MouseButton1Click:Connect(function()
			local a = math.clamp((uis:GetMouseLocation().X - trk.AbsolutePosition.X) / math.max(1, trk.AbsoluteSize.X), 0, 1)
			local v = tonumber(string.format("%.2f", math.floor(((minV + (maxV - minV) * a) / step) + 0.5) * step))
			TapSimReborn.cfg[key] = v
			fill.Size = UDim2.new(a, 0, 1, 0)
			bdg.Text = tostring(v)
		end))
		table.insert(TapSimReborn.searchItems, { tab = tab, row = h, txt = string.lower(text) })
	end

	local function btn(c, text, cb)
		local b = Instance.new("TextButton", c)
		b.Size = UDim2.new(1, 0, 0, 28)
		b.BackgroundColor3 = C.inp
		b.Font = Enum.Font.GothamBold
		b.Text = text
		b.TextColor3 = C.txt
		b.TextSize = 11
		uiRound(b, 6)
		uiStroke(b)
		track(b.MouseButton1Click:Connect(cb))
	end

	-- Tabs Content.
	local cMain1 = card("Main", "Left", "Quick Controls")
	toggle(cMain1, "Main", "Auto Tap", "autoTap")
	toggle(cMain1, "Main", "Auto Rebirth", "autoRebirth")
	toggle(cMain1, "Main", "Auto Hatch Egg", "autoHatch")
	toggle(cMain1, "Main", "Auto Thanksgiving Treasure", "autoTreasure")

	local cMain2 = card("Main", "Right", "Session Info")
	local inf = Instance.new("TextLabel", cMain2)
	inf.Size = UDim2.new(1, 0, 0, 70)
	inf.BackgroundTransparency = 1
	inf.Font = Enum.Font.Gotham
	inf.Text = "Status: Active\nUse top tabs or Search bar to filter features."
	inf.TextColor3 = C.sub
	inf.TextSize = 11
	inf.TextWrapped = true
	inf.TextXAlignment = Enum.TextXAlignment.Left

	local cTap = card("Farm", "Left", "Tap")
	toggle(cTap, "Farm", "Auto Tap", "autoTap")
	slider(cTap, "Farm", "Tap Delay (s)", "tapDelay", 0.01, 0.5, 0.01)

	local cReb = card("Farm", "Left", "Rebirth")
	toggle(cReb, "Farm", "Auto Rebirth", "autoRebirth")
	drop(cReb, "Farm", "Rebirth Amount", "rebirthAmt", { 1, 5, 15, 50, 100, 500, 1000 })

	local cHat = card("Farm", "Right", "Hatch")
	toggle(cHat, "Farm", "Auto Hatch", "autoHatch")
	drop(cHat, "Farm", "Egg", "egg", getEggs())
	drop(cHat, "Farm", "Hatch Mode", "hatchMode", { "Single", "Triple", "Max" })

	local cPet1 = card("Pets", "Left", "Equip")
	toggle(cPet1, "Pets", "Auto Equip Best", "autoEquip")
	local cPet2 = card("Pets", "Right", "Delete Junk")
	toggle(cPet2, "Pets", "Auto Delete Junk", "autoDelete")
	drop(cPet2, "Pets", "Rarities", "delRarity", { "Common", "Common, Rare", "Common, Rare, Epic" })

	local cMac1 = card("Machines", "Left", "Golden Machine")
	toggle(cMac1, "Machines", "Auto Golden", "autoGold")
	slider(cMac1, "Machines", "Copies per craft", "copies", 1, 6, 1)
	btn(cMac1, "Craft Gold Now", function() craftPets("Gold") end)

	local cMac2 = card("Machines", "Right", "Diamond & Rainbow")
	toggle(cMac2, "Machines", "Auto Diamond", "autoDiamond")
	toggle(cMac2, "Machines", "Auto Rainbow", "autoRainbow")
	btn(cMac2, "Craft Diamond Now", function() craftPets("Diamond") end)

	local cEvt = card("Events", "Left", "Thanksgiving Treasure Hunt")
	toggle(cEvt, "Events", "Auto Find & TP Treasure", "autoTreasure")
	toggle(cEvt, "Events", "Auto Digging Minigame", "autoDig")
	btn(cEvt, "Teleport Nearest Treasure", function()
		local t, r = findTreasure(), getRoot()
		if t and r then r.CFrame = t.CFrame + Vector3.new(0, 3, 0) end
	end)

	local cMin = card("Minigames", "Left", "Dig Site & Excavation")
	toggle(cMin, "Minigames", "Auto Dig", "autoDig")
	btn(cMin, "Trigger Dig Action", runDig)

	local cUpg1 = card("Upgrades", "Left", "Skill Tree & Unlocks")
	toggle(cUpg1, "Upgrades", "Auto Skill Tree", "autoSkill")
	toggle(cUpg1, "Upgrades", "Auto Unlock Zones", "autoZone")
	local cUpg2 = card("Upgrades", "Right", "Gem Upgrades")
	toggle(cUpg2, "Upgrades", "Auto Gem Upgrades", "autoGem")

	local cRew = card("Rewards", "Left", "Claims")
	toggle(cRew, "Rewards", "Auto Claim Quests", "autoQuest")
	toggle(cRew, "Rewards", "Auto Offline Rewards", "autoOffline")
	toggle(cRew, "Rewards", "Auto Open Gifts", "autoGift")

	local cSt = card("Stats", "Left", "Session Progress")
	local stLbl = Instance.new("TextLabel", cSt)
	stLbl.Size = UDim2.new(1, 0, 0, 90)
	stLbl.BackgroundTransparency = 1
	stLbl.Font = Enum.Font.Gotham
	stLbl.TextColor3 = C.sub
	stLbl.TextSize = 11
	stLbl.TextXAlignment = Enum.TextXAlignment.Left
	stLbl.TextYAlignment = Enum.TextYAlignment.Top
	loop(function()
		while TapSimReborn.running do
			local s = TapSimReborn.stats
			stLbl.Text = string.format("Taps: %d\nEggs: %d\nCrafts: %d\nTreasures: %d\nTime: %d min", s.taps, s.eggs, s.crafts, s.treasures, math.floor((os.time() - s.start) / 60))
			task.wait(1)
		end
	end)

	local cWh = card("Webhook", "Left", "Discord Webhook")
	toggle(cWh, "Webhook", "Post to Discord", "whOn")
	toggle(cWh, "Webhook", "Hide my username", "hideUser")
	slider(cWh, "Webhook", "Report every (min)", "whMin", 5, 60, 5)
	local uInp = Instance.new("TextBox", cWh)
	uInp.Size = UDim2.new(1, 0, 0, 28)
	uInp.BackgroundColor3 = C.inp
	uInp.PlaceholderText = "https://discord.com/api/webhooks/..."
	uInp.PlaceholderColor3 = C.sub
	uInp.Text = ""
	uInp.TextColor3 = C.txt
	uInp.TextSize = 10
	uiRound(uInp, 6)
	track(uInp.FocusLost:Connect(function() TapSimReborn.cfg.whUrl = uInp.Text end))
	btn(cWh, "Send test", function() TapSimReborn.cfg.whUrl = uInp.Text sendWebhook("Test", "Connected!") end)

	track(search:GetPropertyChangedSignal("Text"):Connect(function()
		local q = string.lower(search.Text)
		if q == "" then
			for _, it in ipairs(TapSimReborn.searchItems) do it.row.Visible = true end
			setTab(TapSimReborn.activeTab)
			return
		end
		local first = nil
		for _, it in ipairs(TapSimReborn.searchItems) do
			local ok = string.find(it.txt, q, 1, true) and true or false
			it.row.Visible = ok
			if ok and not first then first = it.tab end
		end
		if first then setTab(first) end
	end))

	setTab("Farm")
end

function TapSimReborn.init()
	TapSimReborn.running = true
	scanRemotes()
	buildUI()
	startLoops()
end

function TapSimReborn.detach()
	TapSimReborn.running = false
	for _, c in ipairs(TapSimReborn.conns) do if c.Connected then c:Disconnect() end end
	table.clear(TapSimReborn.conns)
	for _, t in ipairs(TapSimReborn.threads) do pcall(task.cancel, t) end
	table.clear(TapSimReborn.threads)
	if gui then gui:Destroy() gui = nil end
end

local function onErr(err)
	warn("TapSimReborn Error:", err)
	TapSimReborn.detach()
end

shared.TapSimReborn = TapSimReborn
xpcall(TapSimReborn.init, onErr)
