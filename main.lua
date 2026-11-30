-- PotentHub | Tap Simulator Reborn (Tap, Rebirth W1/W2 +30B, Hatch W1/W2, Smart Equip)
-- REVISI v3.2: EggHatchRequested W1 IDs, Fix Tap ClientSequence + Human Hold Speed, Smart Auto Equip, Simple Main Tab.
if not shared then
	return warn("No shared, no script.")
end

pcall(function()
	getfenv().LPH_NO_VIRTUALIZE = function(...) return ... end
	getfenv().PP_SCRAMBLE_NUM = function(...) return ... end
	getfenv().PP_SCRAMBLE_STR = function(...) return ... end
	getfenv().PP_SCRAMBLE_RE_NUM = function(...) return ... end
end)

-- Bersihkan instance lama bila script dieksekusi ulang (mencegah loop ganda).
if shared.TapSimReborn and type(shared.TapSimReborn.detach) == "function" then
	pcall(shared.TapSimReborn.detach)
end

-- ============================================================
-- OVERRIDE REMOTE
-- Format: path relatif dari ReplicatedStorage, dipisah "/".
-- ============================================================
local REMOTE_OVERRIDES = {
	tap = "RemoteServices/TapService/RE/TapRequested",
	rebirth = "RemoteServices/RebirthService/RE/RebirthRequested",
	hatch = "RemoteServices/EggService/RE/EggHatchRequested",
	equip = "RemoteServices/PetService/RE/PetActionRequested",
	delPet = nil,
	craft = nil,
	dig = nil,
	treasure = nil,
	upgrade = nil,
	reward = nil
}

local TapSimReborn = {
	running = false,
	minimized = false,
	activeTab = "Main",
	conns = {},
	threads = {},
	searchItems = {},
	remotes = {},
	remoteCount = 0,
	tapSeq = 1,
	hatchSeq = 1,
	equipState = {
		needsEquip = false,
		lastMode = nil,
		lastEggs = 0,
		lastCrafts = 0
	},
	stats = {
		start = os.time(),
		taps = 0,
		eggs = 0,
		crafts = 0,
		treasures = 0,
		rebirths = 0
	},
	cfg = {
		animeImg = "rbxthumb://type=Asset&id=7229442422&w=420&h=420",
		autoTap = false,
		autoRebirth = false,
		rebirthWorld = "World 1",
		rebirthAmt = "+1",
		rebirthAmtW1 = "+1",
		rebirthAmtW2 = "+1",
		rebirthDelay = 0.5,
		autoHatch = false,
		hatchWorld = "World 1",
		hatchIsland = "Spawn island",
		egg = "Basic",
		hatchMode = "Single",
		autoEquip = false,
		equipMode = "Money",
		autoDelete = false,
		delRarity = "Common, Rare",
		autoGold = false,
		autoDiamond = false,
		autoRainbow = false,
		copies = 5,
		autoTreasure = false,
		autoDig = false,
		autoSkill = false,
		autoGem = false,
		autoZone = false,
		autoQuest = false,
		autoOffline = false,
		autoGift = false,
		whOn = false,
		whUrl = "",
		whMin = 30,
		hideUser = false
	}
}

-- Constants.
local GUI_NAME = "PotentHub_TapSimReborn"
local TABS = { "Main", "Farm", "Pets", "Machines", "Events", "Minigames", "Upgrades", "Rewards", "Stats", "Webhook" }
local HUMAN_HOLD_TAP_INTERVAL = 0.12 -- Kecepatan normal manusia saat menahan layar (~8 tap/detik)

-- Urutan = Index tombol di game (kiri ke kanan, atas ke bawah).
-- World 1: 18 tombol (Index 1 = "+1" ... Index 18 = "+750B").
local REBIRTH_OPTIONS_W1 = {
	"+1", "+5", "+25", "+125", "+600", "+3K", "+15K", "+75K", "+400K",
	"+2M", "+10M", "+50M", "+250M", "+1.2B", "+6B", "+30B", "+150B", "+750B"
}
-- World 2: 16 tombol (Index 1 = "+1" ... Index 16 = "+30B").
local REBIRTH_OPTIONS_W2 = {
	"+1", "+5", "+25", "+125", "+600", "+3K", "+15K", "+75K",
	"+400K", "+2M", "+10M", "+50M", "+250M", "+1.2B", "+6B", "+30B"
}
local REBIRTH_W2_ENABLED = true
local REBIRTH_W2_REMOTE = nil
local REBIRTH_W2_EXTRA = {}

local EQUIP_MODE_MAP = {
	Money = "Clicks",
	Luck = "Luck",
	Diamond = "Gems"
}

-- World 1 menggunakan ID Egg exact sesuai Remote Spy EggHatchRequested.
local EGG_CATALOG = {
	["World 1"] = {
		{ "Spawn island", { "Basic", "Spotted", "Spiked", "Thanksgiving Egg" } },
		{ "Sky island", { "Nimbus", "Sky" } },
		{ "Autumn island", { "Pumpkin" } },
		{ "Mushroom island", { "Mycelium", "Mushroom" } },
		{ "Dessert island", { "Cactus" } },
		{ "Crystal cave", { "Geode", "Crystal" } },
		{ "Shadow realm", { "Void" } },
		{ "Volcano island", { "Volcanic", "Draconic" } },
		{ "Heaven island", { "Heaven" } },
		{ "Thanksgiving Event", { "Thanksgiving Egg" } }
	},
	["World 2"] = {
		{ "Rift Spawn", { "Grove egg", "Rift egg" } },
		{ "Prehistoric Island", { "Jurassic Egg" } },
		{ "Ice Age Island", { "Glacier egg", "Permafrost egg" } },
		{ "Medieval Island", { "Medieval Egg", "Royal Egg" } },
		{ "Wild West", { "Wild West Egg" } },
		{ "Pirate Island", { "Pirate Egg" } }
	}
}
local REMOTE_KEYS = { "tap", "rebirth", "hatch", "equip", "delPet", "craft", "dig", "treasure", "upgrade", "reward" }
local REMOTE_RULES = {
	{ "tap", { "taprequested", "tap", "click" } },
	{ "rebirth", { "rebirthrequested", "requestrebirth", "rebirth" } },
	{ "hatch", { "egghatchrequested", "hatch", "egg" } },
	{ "equip", { "petactionrequested", "equip" } },
	{ "delPet", { "delete", "sellpet" } },
	{ "craft", { "craft", "golden", "rainbow", "diamond" } },
	{ "dig", { "dig", "shovel", "excavat" } },
	{ "treasure", { "treasure", "chest", "thanksgiving" } },
	{ "upgrade", { "upgrade", "skill", "unlock" } },
	{ "reward", { "reward", "claim", "gift" } }
}
local DIG_KEYS = { "dig", "treasure", "chest", "shovel", "excavat", "buried" }
local MARKER_NAME = "Potent_TreasureMarker"

local C = {
	bg = Color3.fromRGB(20, 12, 15),
	top = Color3.fromRGB(25, 15, 19),
	card = Color3.fromRGB(30, 18, 22),
	inp = Color3.fromRGB(42, 25, 31),
	hov = Color3.fromRGB(54, 32, 40),
	brd = Color3.fromRGB(68, 37, 46),
	acc = Color3.fromRGB(238, 76, 86),
	accDark = Color3.fromRGB(165, 42, 52),
	txt = Color3.fromRGB(246, 241, 243),
	sub = Color3.fromRGB(172, 148, 156),
	off = Color3.fromRGB(66, 56, 60),
	grn = Color3.fromRGB(68, 214, 124)
}

-- Services.
local players = game:GetService("Players")
local repStorage = game:GetService("ReplicatedStorage")
local uis = game:GetService("UserInputService")
local tweenService = game:GetService("TweenService")
local vim = game:GetService("VirtualInputManager")
local http = game:GetService("HttpService")
local ws = game:GetService("Workspace")
local coreGui = game:GetService("CoreGui")

local lp = players.LocalPlayer
local gui = nil
local markerPart = nil
local eggCache = { name = nil, part = nil }
local treasureCache = { part = nil, at = 0 }
local lastTreasureTp = nil
local tapSeqTargets = nil

local function track(c)
	table.insert(TapSimReborn.conns, c)
	return c
end

local function loop(fn)
	local t = task.spawn(fn)
	table.insert(TapSimReborn.threads, t)
	return t
end

local function tween(obj, t, props)
	tweenService:Create(obj, TweenInfo.new(t, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props):Play()
end

local function uiRound(p, r)
	local u = Instance.new("UICorner", p)
	u.CornerRadius = UDim.new(0, r)
	return u
end

local function uiStroke(p, col, th)
	local s = Instance.new("UIStroke", p)
	s.Color = col or C.brd
	s.Thickness = th or 1
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	return s
end

local function getRoot()
	local char = lp.Character
	return char and char:FindFirstChild("HumanoidRootPart")
end

local function hasKeyword(str, keys)
	if type(str) ~= "string" or str == "" then
		return false
	end
	str = string.lower(str)
	for _, k in ipairs(keys) do
		if string.find(str, k, 1, true) then
			return true
		end
	end
	return false
end

local function fire(rem, ...)
	if not rem then
		return
	end
	if rem:IsA("RemoteEvent") then
		pcall(rem.FireServer, rem, ...)
	elseif rem:IsA("RemoteFunction") then
		task.spawn(pcall, rem.InvokeServer, rem, ...)
	end
end

local function getRebirthIndex(worldName, label)
	local list = (worldName == "World 2") and REBIRTH_OPTIONS_W2 or REBIRTH_OPTIONS_W1
	for i, v in ipairs(list) do
		if v == label then
			return i
		end
	end
	return 1
end

local function clickCenter()
	local cam = ws.CurrentCamera
	local vp = cam and cam.ViewportSize or Vector2.new(640, 360)
	local cx, cy = math.floor(vp.X * 0.5), math.floor(vp.Y * 0.5)
	pcall(function()
		vim:SendMouseButtonEvent(cx, cy, 0, true, game, 1)
		task.wait(0.02)
		vim:SendMouseButtonEvent(cx, cy, 0, false, game, 1)
	end)
end

local function getIslandsForWorld(worldName)
	local list = EGG_CATALOG[worldName] or EGG_CATALOG["World 1"]
	local islands = {}
	for _, entry in ipairs(list) do
		table.insert(islands, entry[1])
	end
	return islands
end

local function getEggsForIsland(worldName, islandName)
	local list = EGG_CATALOG[worldName] or EGG_CATALOG["World 1"]
	for _, entry in ipairs(list) do
		if entry[1] == islandName then
			return entry[2]
		end
	end
	return list[1] and list[1][2] or { "Basic" }
end

local function partFromInstance(o)
	if o:IsA("BasePart") then
		return o
	elseif o:IsA("Model") then
		return o.PrimaryPart or o:FindFirstChildWhichIsA("BasePart", true)
	elseif o:IsA("Folder") then
		return o:FindFirstChildWhichIsA("BasePart", true)
	end
	return nil
end

local function clearCaches()
	eggCache.name, eggCache.part = nil, nil
	treasureCache.part, treasureCache.at = nil, 0
	lastTreasureTp = nil
	tapSeqTargets = nil
end

local function findEggPart(eggName)
	if type(eggName) ~= "string" or eggName == "" then
		return nil
	end
	if eggCache.name == eggName and eggCache.part and eggCache.part.Parent then
		return eggCache.part
	end
	local targetLower = string.lower(eggName)
	local fallback = nil
	local char = lp.Character
	for _, o in ipairs(ws:GetDescendants()) do
		if not (char and o:IsDescendantOf(char)) then
			local nLower = string.lower(o.Name)
			if nLower == targetLower then
				local p = partFromInstance(o)
				if p then
					eggCache.name, eggCache.part = eggName, p
					return p
				end
			elseif not fallback and string.find(nLower, targetLower, 1, true) then
				fallback = partFromInstance(o)
			end
		end
	end
	if fallback then
		eggCache.name, eggCache.part = eggName, fallback
	end
	return fallback
end

local function teleportToEgg(eggName)
	local part = findEggPart(eggName)
	local root = getRoot()
	if not part or not root then
		return false
	end
	if (root.Position - part.Position).Magnitude > 10 then
		root.CFrame = part.CFrame * CFrame.new(0, 0, -5) + Vector3.new(0, 2, 0)
		task.wait(0.15)
	end
	return true
end

local function sendWebhook(title, desc)
	local url = TapSimReborn.cfg.whUrl
	if type(url) ~= "string" or #url < 10 then
		return
	end
	if not (string.find(url, "discord.com/api/webhooks", 1, true) or string.find(url, "discordapp.com/api/webhooks", 1, true)) then
		return
	end
	local req = request or (syn and syn.request) or http_request
	if not req then
		return
	end
	local user = TapSimReborn.cfg.hideUser and "Hidden" or lp.Name
	pcall(req, {
		Url = url,
		Method = "POST",
		Headers = { ["Content-Type"] = "application/json" },
		Body = http:JSONEncode({
			embeds = {{
				title = "PotentHub | " .. title,
				description = desc,
				color = 15617110,
				footer = { text = "Player: " .. user }
			}}
		})
	})
end

local function resolvePath(path)
	if type(path) ~= "string" or path == "" then
		return nil
	end
	local cur = repStorage
	for part in string.gmatch(path, "[^/]+") do
		cur = cur and cur:FindFirstChild(part)
		if not cur then
			return nil
		end
	end
	if cur:IsA("RemoteEvent") or cur:IsA("RemoteFunction") then
		return cur
	end
	return nil
end

local function classifyRemote(name)
	local n = string.lower(name)
	if n == "rebirthresult" then
		return nil
	end
	for _, rule in ipairs(REMOTE_RULES) do
		for _, kw in ipairs(rule[2]) do
			if string.find(n, kw, 1, true) then
				return rule[1]
			end
		end
	end
	return nil
end

local function scanRemotes()
	local r = {}
	for _, key in ipairs(REMOTE_KEYS) do
		r[key] = resolvePath(REMOTE_OVERRIDES[key])
	end

	for _, o in ipairs(repStorage:GetDescendants()) do
		if o:IsA("RemoteEvent") or o:IsA("RemoteFunction") then
			local key = classifyRemote(o.Name)
			if key and not r[key] then
				r[key] = o
			end
		end
	end

	if getgc then
		local okGc, gcList = pcall(getgc, true)
		if okGc and type(gcList) == "table" then
			for _, obj in ipairs(gcList) do
				if typeof(obj) == "table" then
					pcall(function()
						for k, val in pairs(obj) do
							if typeof(k) == "string" and typeof(val) == "Instance" and (val:IsA("RemoteEvent") or val:IsA("RemoteFunction")) then
								local key = classifyRemote(k)
								if key and not r[key] then
									r[key] = val
								end
							end
						end
					end)
				end
			end
		end
	end

	TapSimReborn.remotes = r
	local cnt = 0
	for _, key in ipairs(REMOTE_KEYS) do
		if r[key] then
			cnt = cnt + 1
		end
	end
	TapSimReborn.remoteCount = cnt
end

-- ============================================================
-- TAP SEQUENCE SYNC & HOOK GUARD
-- Menjaga ClientSequence tetap sinkron dengan LocalScript game & server
-- agar tap manual tetap masuk baik saat Auto Tap dimatikan maupun setelah UI ditutup.
-- ============================================================
local function collectSeqUpvaluesFromFunc(fn, depth, visited, out)
	if visited[fn] or depth > 2 then
		return
	end
	visited[fn] = true
	if not debug or not debug.getupvalues then
		return
	end
	local okU, ups = pcall(debug.getupvalues, fn)
	if not okU or type(ups) ~= "table" then
		return
	end
	for idx, val in pairs(ups) do
		if type(val) == "number" and val >= 0 and val < 1e9 and val == math.floor(val) then
			if val > TapSimReborn.tapSeq then
				TapSimReborn.tapSeq = val
			end
			table.insert(out, { kind = "upval", fn = fn, idx = idx })
		elseif type(val) == "table" then
			local okF, cur = pcall(rawget, val, "ClientSequence")
			if okF and type(cur) == "number" then
				if cur > TapSimReborn.tapSeq then
					TapSimReborn.tapSeq = cur
				end
				table.insert(out, { kind = "field", tbl = val, key = "ClientSequence" })
			end
		elseif type(val) == "function" and islclosure and islclosure(val) then
			collectSeqUpvaluesFromFunc(val, depth + 1, visited, out)
		end
	end
end

local function findGameTapSeqTargets()
	if tapSeqTargets then
		return tapSeqTargets
	end
	tapSeqTargets = {}
	if not getgc or not debug or not debug.getconstants then
		return tapSeqTargets
	end
	local isExec = isexecutorclosure or is_synapse_function or is_protosmasher_closure
	local okGc, gcList = pcall(getgc, false)
	if not okGc or type(gcList) ~= "table" then
		return tapSeqTargets
	end
	local visited = {}
	for _, fn in ipairs(gcList) do
		if type(fn) == "function" and islclosure and islclosure(fn) and not (isExec and isExec(fn)) then
			local okC, consts = pcall(debug.getconstants, fn)
			if okC and type(consts) == "table" then
				local hasClientSeq = false
				for _, c in pairs(consts) do
					if c == "ClientSequence" then
						hasClientSeq = true
						break
					end
				end
				if hasClientSeq then
					collectSeqUpvaluesFromFunc(fn, 0, visited, tapSeqTargets)
				end
			end
		end
	end
	return tapSeqTargets
end

local function pushGameTapSequence(seq)
	local targets = findGameTapSeqTargets()
	for _, t in ipairs(targets) do
		if t.kind == "upval" and debug and debug.setupvalue then
			pcall(debug.setupvalue, t.fn, t.idx, seq)
		elseif t.kind == "field" then
			pcall(rawset, t.tbl, t.key, seq)
		end
	end
end

local function installTapSequenceGuard()
	if shared._PotentTapGuardInstalled then
		return
	end
	if not hookmetamethod or not getnamecallmethod or not checkcaller then
		return
	end
	local okHook, orig = pcall(function()
		local origNc
		origNc = hookmetamethod(game, "__namecall", function(self, ...)
			local active = shared.TapSimReborn
			if active and active.running and not checkcaller() and getnamecallmethod() == "FireServer" then
				local rem = active.remotes and active.remotes.tap
				if rem and self == rem then
					local arg1 = ...
					if type(arg1) == "table" and type(arg1.ClientSequence) == "number" then
						if arg1.ClientSequence <= active.tapSeq then
							active.tapSeq = active.tapSeq + 1
							arg1.ClientSequence = active.tapSeq
						else
							active.tapSeq = arg1.ClientSequence
						end
					end
				end
			end
			return origNc(self, ...)
		end)
		return origNc
	end)
	if okHook and orig then
		shared._PotentTapGuardInstalled = true
		shared._PotentOrigNamecall = orig
	end
end

local function getTapRemote()
	local rem = TapSimReborn.remotes.tap
	if rem and rem.Parent then
		return rem
	end
	rem = resolvePath("RemoteServices/TapService/RE/TapRequested")
	if rem then
		TapSimReborn.remotes.tap = rem
		return rem
	end
	return nil
end

local function doTap()
	local rem = getTapRemote()
	if not rem then
		clickCenter()
		TapSimReborn.stats.taps = TapSimReborn.stats.taps + 1
		return
	end
	findGameTapSeqTargets()
	local seq = TapSimReborn.tapSeq + 1
	TapSimReborn.tapSeq = seq
	pushGameTapSequence(seq)
	fire(rem, {
		ClientSequence = seq,
		Auto = false,
		Source = "screen"
	})
	TapSimReborn.stats.taps = TapSimReborn.stats.taps + 1
end

local function getRebirthRemote(isW2)
	if isW2 and REBIRTH_W2_REMOTE then
		local r2 = resolvePath(REBIRTH_W2_REMOTE)
		if r2 then
			return r2
		end
	end
	local rem = TapSimReborn.remotes.rebirth
	if rem and rem.Parent then
		return rem
	end
	rem = resolvePath("RemoteServices/RebirthService/RE/RebirthRequested")
	if rem then
		TapSimReborn.remotes.rebirth = rem
	end
	return rem
end

local function doRebirth()
	local isW2 = (TapSimReborn.cfg.rebirthWorld == "World 2")
	if isW2 and not REBIRTH_W2_ENABLED then
		return
	end
	local rem = getRebirthRemote(isW2)
	if not rem then
		return
	end
	local worldName = isW2 and "World 2" or "World 1"
	local idx = getRebirthIndex(worldName, TapSimReborn.cfg.rebirthAmt)
	local payload = { Index = idx }
	if isW2 then
		for k, v in pairs(REBIRTH_W2_EXTRA) do
			payload[k] = v
		end
	end
	fire(rem, payload)
	TapSimReborn.stats.rebirths = TapSimReborn.stats.rebirths + 1
end

local function getHatchRemote()
	local rem = TapSimReborn.remotes.hatch
	if rem and rem.Parent then
		return rem
	end
	rem = resolvePath("RemoteServices/EggService/RE/EggHatchRequested")
	if rem then
		TapSimReborn.remotes.hatch = rem
	end
	return rem
end

local function doHatch()
	if TapSimReborn.cfg.egg == "" then
		return
	end
	teleportToEgg(TapSimReborn.cfg.egg)
	local rem = getHatchRemote()
	if not rem then
		return
	end
	local mode = TapSimReborn.cfg.hatchMode
	local modeVal = mode == "Triple" and 3 or (mode == "Max" and 8 or 1)
	local seq = TapSimReborn.hatchSeq
	TapSimReborn.hatchSeq = seq + 1
	fire(rem, {
		Egg = TapSimReborn.cfg.egg,
		Auto = false,
		Count = modeVal,
		Seq = seq
	})
	TapSimReborn.stats.eggs = TapSimReborn.stats.eggs + modeVal
end

local function getEquipRemote()
	local rem = TapSimReborn.remotes.equip
	if rem and rem.Parent then
		return rem
	end
	rem = resolvePath("RemoteServices/PetService/RE/PetActionRequested")
	if rem then
		TapSimReborn.remotes.equip = rem
	end
	return rem
end

local function doEquipBest()
	local rem = getEquipRemote()
	if not rem then
		return
	end
	local mode = EQUIP_MODE_MAP[TapSimReborn.cfg.equipMode] or "Clicks"
	fire(rem, {
		Action = "EquipBest",
		Mode = mode
	})
	TapSimReborn.equipState.needsEquip = false
	TapSimReborn.equipState.lastMode = TapSimReborn.cfg.equipMode
	TapSimReborn.equipState.lastEggs = TapSimReborn.stats.eggs
	TapSimReborn.equipState.lastCrafts = TapSimReborn.stats.crafts
end

local function onAutoEquipToggled(isOn)
	if isOn then
		TapSimReborn.equipState.needsEquip = true
		doEquipBest()
	else
		TapSimReborn.equipState.needsEquip = false
	end
end

local function doDeleteJunk()
	if TapSimReborn.remotes.delPet then
		fire(TapSimReborn.remotes.delPet, TapSimReborn.cfg.delRarity)
	end
end

local function scanPetTables()
	local out, seen = {}, {}
	if not getgc then
		return out
	end
	local okGc, gcList = pcall(getgc, true)
	if not okGc or type(gcList) ~= "table" then
		return out
	end
	for _, it in ipairs(gcList) do
		if typeof(it) == "table" then
			local ok, name, tier, uid, locked = pcall(function()
				return rawget(it, "Name") or rawget(it, "PetName") or rawget(it, "Id"),
					rawget(it, "Tier") or rawget(it, "Type") or rawget(it, "RarityType") or "Normal",
					rawget(it, "UID") or rawget(it, "UUID") or rawget(it, "Key"),
					rawget(it, "Locked")
			end)
			if ok and typeof(name) == "string" and uid and not locked and not seen[uid] then
				seen[uid] = true
				table.insert(out, { name = name, tier = tier, uid = uid })
			end
		end
	end
	return out
end

local function craftPets(target, pets)
	if not getgc or not TapSimReborn.remotes.craft then
		return
	end
	pets = pets or scanPetTables()

	local need = math.max(1, tonumber(TapSimReborn.cfg.copies) or 5)
	local buckets = {}

	for _, p in ipairs(pets) do
		local tier = p.tier
		local okTier = (target == "Gold" and (tier == "Normal" or tier == "Basic" or tier == 1))
			or (target == "Diamond" and (tier == "Gold" or tier == "Golden" or tier == 2))
			or (target == "Rainbow" and (tier == "Diamond" or tier == 3))
		if okTier then
			local k = p.name .. "_" .. tostring(tier)
			buckets[k] = buckets[k] or {}
			table.insert(buckets[k], p.uid)
		end
	end

	for _, uids in pairs(buckets) do
		if #uids >= need then
			local batch = {}
			for i = 1, need do
				table.insert(batch, uids[i])
			end
			fire(TapSimReborn.remotes.craft, batch, target)
			fire(TapSimReborn.remotes.craft, target, batch)
			TapSimReborn.stats.crafts = TapSimReborn.stats.crafts + 1
			task.wait(0.15)
		end
	end
end

local function getMarker(pos)
	if not markerPart or not markerPart.Parent then
		markerPart = Instance.new("Part")
		markerPart.Name = MARKER_NAME
		markerPart.Anchored = true
		markerPart.CanCollide = false
		markerPart.CanQuery = false
		markerPart.Transparency = 1
		markerPart.Parent = ws
	end
	markerPart.CFrame = CFrame.new(pos)
	return markerPart
end

local function scanTreasureInWorld()
	local char = lp.Character
	for _, o in ipairs(ws:GetDescendants()) do
		if o.Name ~= MARKER_NAME and not (char and o:IsDescendantOf(char)) then
			local n = string.lower(o.Name)
			if string.find(n, "treasure", 1, true) or string.find(n, "digspot", 1, true) or string.find(n, "buried", 1, true) or string.find(n, "thanksgiving", 1, true) or string.find(n, "xmark", 1, true) then
				if o:IsA("BasePart") then
					if o.Transparency < 1 then
						return o
					end
				elseif o:IsA("Model") then
					local p = o.PrimaryPart or o:FindFirstChildWhichIsA("BasePart")
					if p then
						return p
					end
				end
			end
			if (o:IsA("ProximityPrompt") or o:IsA("ClickDetector")) and o.Parent and o.Parent:IsA("BasePart") then
				local pn = string.lower(o.Parent.Name)
				local an = o:IsA("ProximityPrompt") and string.lower(o.ActionText .. o.ObjectText) or ""
				if string.find(pn, "treasure", 1, true) or string.find(pn, "chest", 1, true) or string.find(pn, "dig", 1, true) or string.find(an, "dig", 1, true) or string.find(an, "treasure", 1, true) then
					return o.Parent
				end
			end
		end
	end
	return nil
end

local function findTreasure()
	if treasureCache.part and treasureCache.part.Parent and (os.clock() - treasureCache.at) < 3 then
		return treasureCache.part
	end
	local found = scanTreasureInWorld()
	if found then
		treasureCache.part, treasureCache.at = found, os.clock()
		return found
	end

	local bp = lp:FindFirstChildOfClass("Backpack")
	for _, box in ipairs({ lp.Character, bp }) do
		if box then
			for _, tool in ipairs(box:GetChildren()) do
				if tool:IsA("Tool") and string.find(string.lower(tool.Name), "map", 1, true) then
					local pos = tool:GetAttribute("TargetPosition") or tool:GetAttribute("Position") or tool:GetAttribute("Location")
					if typeof(pos) == "Vector3" then
						return getMarker(pos)
					end
				end
			end
		end
	end

	return nil
end

local function teleportToTreasure()
	local t = findTreasure()
	local r = getRoot()
	if not t or not r then
		return nil
	end
	if (r.Position - t.Position).Magnitude > 8 then
		r.CFrame = t.CFrame + Vector3.new(0, 3, 0)
		if lastTreasureTp ~= t then
			lastTreasureTp = t
			TapSimReborn.stats.treasures = TapSimReborn.stats.treasures + 1
		end
		task.wait(0.2)
	end
	return t
end

local function fireNearbyDigPrompts(root)
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { lp.Character }
	local ok, parts = pcall(ws.GetPartBoundsInRadius, ws, root.Position, 25, params)
	if not ok or type(parts) ~= "table" then
		return
	end
	for _, part in ipairs(parts) do
		for _, d in ipairs(part:GetChildren()) do
			if d:IsA("ProximityPrompt") and d.Enabled and fireproximityprompt then
				if hasKeyword(part.Name, DIG_KEYS) or hasKeyword(d.ActionText, DIG_KEYS) or hasKeyword(d.ObjectText, DIG_KEYS) then
					pcall(fireproximityprompt, d)
				end
			elseif d:IsA("ClickDetector") and fireclickdetector and hasKeyword(part.Name, DIG_KEYS) then
				pcall(fireclickdetector, d)
			end
		end
	end
end

local function runDig()
	if TapSimReborn.remotes.dig then
		fire(TapSimReborn.remotes.dig)
		fire(TapSimReborn.remotes.dig, "Dig")
	end

	local root = getRoot()
	if root then
		fireNearbyDigPrompts(root)
	end

	local pg = lp:FindFirstChildOfClass("PlayerGui")
	if not pg then
		return
	end

	for _, g in ipairs(pg:GetChildren()) do
		if g:IsA("ScreenGui") and g.Enabled then
			local gn = string.lower(g.Name)
			if string.find(gn, "dig", 1, true) or string.find(gn, "treasure", 1, true) or string.find(gn, "minigame", 1, true) or string.find(gn, "excavat", 1, true) then
				local cur, zone = nil, nil
				for _, el in ipairs(g:GetDescendants()) do
					if el:IsA("GuiObject") and el.Visible then
						local en = string.lower(el.Name)
						if string.find(en, "cursor", 1, true) or string.find(en, "pointer", 1, true) or string.find(en, "indicator", 1, true) or string.find(en, "needle", 1, true) then
							cur = el
						elseif string.find(en, "target", 1, true) or string.find(en, "zone", 1, true) or string.find(en, "green", 1, true) or string.find(en, "sweet", 1, true) or string.find(en, "hit", 1, true) then
							zone = el
						elseif el:IsA("GuiButton") and (string.find(en, "dig", 1, true) or string.find(en, "tap", 1, true)) and firesignal then
							pcall(firesignal, el.Activated)
							pcall(firesignal, el.MouseButton1Click)
						end
					end
				end

				local shouldClick = true
				if cur and zone then
					local cp, cs, zp, zs = cur.AbsolutePosition, cur.AbsoluteSize, zone.AbsolutePosition, zone.AbsoluteSize
					shouldClick = (cp.X + cs.X >= zp.X) and (cp.X <= zp.X + zs.X) and (cp.Y + cs.Y >= zp.Y) and (cp.Y <= zp.Y + zs.Y)
				end

				if shouldClick then
					clickCenter()
				end
			end
		end
	end
end

-- ============================================================
-- PLAYER STAT READER (ringkas: hanya stat inti player)
-- ============================================================
local STAT_PATHS = {}
local STAT_KEYWORDS = {
	"rebirth", "coin", "gem", "tap", "click", "egg", "diamond", "token", "cash", "money"
}
local STAT_CORE_ATTRS = {
	Clicks = true, Taps = true, Coins = true, Money = true,
	Gems = true, Diamonds = true, Rebirths = true, Eggs = true
}
local STAT_IGNORE_EXACT = {
	expready = true,
	totemrebirthboost = true,
	clanluckbonus = true,
	clansecretluckbonus = true,
	ts2eggsopened = true
}
local STAT_PRIORITY = { "click", "tap", "coin", "gem", "diamond", "rebirth", "egg" }
local STAT_SKIP_ROOTS = { Backpack = true, PlayerGui = true, PlayerScripts = true, StarterGear = true }
local GC_STAT_KEYS = {
	"Clicks", "Taps", "Coins", "Gems", "Diamonds", "Rebirths", "Eggs"
}
local NUM_SUFFIX = { "", "K", "M", "B", "T", "QD", "QN", "SX", "SP", "OC", "NO", "DC" }
local STAT_MAX = 30

local statEntries, statIds, statBase = {}, {}, {}

local function isIgnoredStat(name)
	if type(name) ~= "string" or name == "" then
		return true
	end
	local low = string.lower(name)
	if STAT_IGNORE_EXACT[low] then
		return true
	end
	if string.sub(low, 1, 4) == "exp_" then
		return true
	end
	return false
end

local function fmtNumber(n)
	if type(n) ~= "number" then
		return tostring(n)
	end
	if n ~= n then
		return "NaN"
	end
	if math.abs(n) < 1000 then
		if n == math.floor(n) then
			return string.format("%d", n)
		end
		return string.format("%.2f", n)
	end
	local i, v = 1, n
	while math.abs(v) >= 1000 and i < #NUM_SUFFIX do
		v = v / 1000
		i = i + 1
	end
	return string.format("%.2f%s", v, NUM_SUFFIX[i])
end

local function addStat(id, label, getter)
	if isIgnoredStat(label) or statIds[id] or #statEntries >= STAT_MAX then
		return
	end
	statIds[id] = true
	table.insert(statEntries, { id = id, label = label, get = getter })
end

local function isSimpleValue(o)
	return o:IsA("IntValue") or o:IsA("NumberValue") or o:IsA("StringValue") or o:IsA("BoolValue")
end

local function valueGetter(o)
	return function()
		return o.Value
	end
end

local function statLabel(o)
	local par = o.Parent
	if par and par ~= lp and string.lower(par.Name) ~= "leaderstats" then
		return o.Name .. " (" .. par.Name .. ")"
	end
	return o.Name
end

local function inSkipRoot(o)
	local p = o.Parent
	while p and p ~= lp do
		if STAT_SKIP_ROOTS[p.Name] then
			return true
		end
		p = p.Parent
	end
	return false
end

local function underDataFolder(o)
	local p = o.Parent
	while p and p ~= lp and p ~= game do
		local n = string.lower(p.Name)
		if string.find(n, "data", 1, true) or string.find(n, "stat", 1, true) or string.find(n, "currenc", 1, true) then
			return true
		end
		p = p.Parent
	end
	return false
end

local function resolveFromGame(path)
	local cur = game
	for part in string.gmatch(path, "[^/]+") do
		cur = cur and cur:FindFirstChild(part)
		if not cur then
			return nil
		end
	end
	return cur
end

local function discoverStats()
	statEntries = {}
	statIds = {}

	for label, path in pairs(STAT_PATHS) do
		if type(path) == "string" and path ~= "" then
			local pth = string.gsub(path, "{name}", lp.Name)
			pth = string.gsub(pth, "{id}", tostring(lp.UserId))
			local instPath, attr = string.match(pth, "^(.-)@(.+)$")
			local inst = resolveFromGame(instPath or pth)
			if inst then
				if attr then
					addStat("path:" .. label, label, function()
						return inst:GetAttribute(attr)
					end)
				elseif inst:IsA("ValueBase") then
					addStat("path:" .. label, label, valueGetter(inst))
				end
			end
		end
	end

	local ls = lp:FindFirstChild("leaderstats")
	if ls then
		for _, o in ipairs(ls:GetChildren()) do
			if isSimpleValue(o) and not isIgnoredStat(o.Name) then
				addStat(o:GetFullName(), o.Name, valueGetter(o))
			end
		end
	end

	for name, val in pairs(lp:GetAttributes()) do
		local t = type(val)
		if not isIgnoredStat(name) and (t == "number" or t == "string" or t == "boolean") and (STAT_CORE_ATTRS[name] or hasKeyword(name, STAT_KEYWORDS)) then
			addStat("attr:" .. name, name, function()
				return lp:GetAttribute(name)
			end)
		end
	end

	for _, o in ipairs(lp:GetDescendants()) do
		if isSimpleValue(o) and not inSkipRoot(o) and not isIgnoredStat(o.Name) and (hasKeyword(o.Name, STAT_KEYWORDS) or underDataFolder(o)) then
			addStat(o:GetFullName(), statLabel(o), valueGetter(o))
		end
	end

	local nameKey, idKey = lp.Name, tostring(lp.UserId)
	for _, o in ipairs(repStorage:GetDescendants()) do
		if (o.Name == nameKey or o.Name == idKey) and (o:IsA("Folder") or o:IsA("Configuration") or o:IsA("Model")) then
			for _, v in ipairs(o:GetDescendants()) do
				if isSimpleValue(v) and not isIgnoredStat(v.Name) then
					addStat(v:GetFullName(), statLabel(v), valueGetter(v))
				end
			end
			for name, val in pairs(o:GetAttributes()) do
				local t = type(val)
				if not isIgnoredStat(name) and (t == "number" or t == "string" or t == "boolean") then
					addStat("attr:" .. o:GetFullName() .. "@" .. name, name, function()
						return o:GetAttribute(name)
					end)
				end
			end
		end
	end
	return #statEntries
end

local function deepScanGC()
	if not getgc then
		return 0
	end
	local ok, list = pcall(getgc, true)
	if not ok or type(list) ~= "table" then
		return 0
	end
	local kept = {}
	statIds = {}
	for _, e in ipairs(statEntries) do
		if string.sub(e.id, 1, 3) ~= "gc:" then
			table.insert(kept, e)
			statIds[e.id] = true
		end
	end
	statEntries = kept

	local per, added = {}, 0
	for _, obj in ipairs(list) do
		if typeof(obj) == "table" then
			for _, key in ipairs(GC_STAT_KEYS) do
				local okv, v = pcall(rawget, obj, key)
				if okv and type(v) == "number" and (per[key] or 0) < 2 then
					per[key] = (per[key] or 0) + 1
					local lbl = key .. " #" .. per[key]
					addStat("gc:" .. lbl, lbl, function()
						return rawget(obj, key)
					end)
					added = added + 1
				end
			end
		end
	end
	return added
end

local function statScore(label)
	local l = string.lower(label)
	for i, k in ipairs(STAT_PRIORITY) do
		if string.find(l, k, 1, true) then
			return i
		end
	end
	return 9
end

local function getStatText(limit, sep)
	local rows = {}
	for _, e in ipairs(statEntries) do
		local ok, v = pcall(e.get)
		if ok and v ~= nil then
			local text = fmtNumber(v)
			if type(v) == "number" then
				if statBase[e.id] == nil then
					statBase[e.id] = v
				end
				local d = v - statBase[e.id]
				if d ~= 0 then
					text = text .. " (" .. (d > 0 and "+" or "-") .. fmtNumber(math.abs(d)) .. ")"
				end
			end
			table.insert(rows, { score = statScore(e.label), label = e.label, text = text })
		end
	end
	if #rows == 0 then
		return "Stat belum ditemukan.\nTekan Rescan Stats / Deep Scan (GC)."
	end
	table.sort(rows, function(a, b)
		if a.score ~= b.score then
			return a.score < b.score
		end
		return a.label < b.label
	end)
	local out = {}
	for i, r in ipairs(rows) do
		if limit and i > limit then
			break
		end
		table.insert(out, r.label .. ": " .. r.text)
	end
	return table.concat(out, sep or "\n")
end

local function startLoops()
	-- Auto Tap dengan kecepatan normal manusia menahan layar (tanpa delay slider).
	loop(function()
		while TapSimReborn.running do
			if TapSimReborn.cfg.autoTap then
				doTap()
			end
			task.wait(HUMAN_HOLD_TAP_INTERVAL)
		end
	end)

	loop(function()
		while TapSimReborn.running do
			if TapSimReborn.cfg.autoRebirth then
				doRebirth()
			end
			task.wait(math.max(0.1, tonumber(TapSimReborn.cfg.rebirthDelay) or 0.5))
		end
	end)

	loop(function()
		while TapSimReborn.running do
			if TapSimReborn.cfg.autoHatch then
				doHatch()
			end
			task.wait(0.25)
		end
	end)

	-- Smart Auto Equip: tidak mengulang EquipBest terus-menerus jika sudah ter-equip.
	loop(function()
		while TapSimReborn.running do
			local cfg = TapSimReborn.cfg
			if cfg.autoEquip then
				local st = TapSimReborn.equipState
				local hasNewPets = (TapSimReborn.stats.eggs > st.lastEggs) or (TapSimReborn.stats.crafts > st.lastCrafts)
				local modeChanged = (st.lastMode ~= cfg.equipMode)
				if st.needsEquip or modeChanged or hasNewPets then
					doEquipBest()
				end
			end
			if cfg.autoDelete then
				doDeleteJunk()
			end
			if cfg.autoGold or cfg.autoDiamond or cfg.autoRainbow then
				local pets = scanPetTables()
				if cfg.autoGold then
					craftPets("Gold", pets)
				end
				if cfg.autoDiamond then
					craftPets("Diamond", pets)
				end
				if cfg.autoRainbow then
					craftPets("Rainbow", pets)
				end
			end
			task.wait(1)
		end
	end)

	loop(function()
		while TapSimReborn.running do
			if TapSimReborn.cfg.autoTreasure then
				local bp, ch = lp:FindFirstChildOfClass("Backpack"), lp.Character
				if bp and ch then
					for _, it in ipairs(bp:GetChildren()) do
						if it:IsA("Tool") and string.find(string.lower(it.Name), "map", 1, true) then
							it.Parent = ch
							break
						end
					end
				end
				local t = teleportToTreasure()
				if t then
					fire(TapSimReborn.remotes.treasure, t)
					runDig()
				end
			end
			if TapSimReborn.cfg.autoDig then
				runDig()
			end
			task.wait(0.35)
		end
	end)

	loop(function()
		while TapSimReborn.running do
			if TapSimReborn.cfg.autoSkill then
				fire(TapSimReborn.remotes.upgrade, "SkillTree")
			end
			if TapSimReborn.cfg.autoGem then
				fire(TapSimReborn.remotes.upgrade, "GemUpgrade")
			end
			if TapSimReborn.cfg.autoZone then
				fire(TapSimReborn.remotes.upgrade, "UnlockZone")
			end
			if TapSimReborn.cfg.autoQuest then
				fire(TapSimReborn.remotes.reward, "Quests")
			end
			if TapSimReborn.cfg.autoOffline then
				fire(TapSimReborn.remotes.reward, "Offline")
			end
			if TapSimReborn.cfg.autoGift then
				fire(TapSimReborn.remotes.reward, "Gifts")
			end
			task.wait(2)
		end
	end)

	loop(function()
		while TapSimReborn.running do
			local mins = math.max(5, tonumber(TapSimReborn.cfg.whMin) or 30)
			task.wait(mins * 60)
			if TapSimReborn.running and TapSimReborn.cfg.whOn then
				local s = TapSimReborn.stats
				sendWebhook("Live Stats", string.format("Taps: %d | Eggs: %d | Crafts: %d | Treasures: %d | Rebirth req: %d\n%s", s.taps, s.eggs, s.crafts, s.treasures, s.rebirths, getStatText(8, " | ")))
			end
		end
	end)
end

local function drag(handle, target)
	local on, sp, tp = false, nil, nil
	track(handle.InputBegan:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
			on, sp, tp = true, i.Position, target.Position
		end
	end))
	track(uis.InputChanged:Connect(function(i)
		if on and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
			local d = i.Position - sp
			target.Position = UDim2.new(tp.X.Scale, tp.X.Offset + d.X, tp.Y.Scale, tp.Y.Offset + d.Y)
		end
	end))
	track(uis.InputEnded:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
			on = false
		end
	end))
end

local function buildUI()
	local pg = (gethui and gethui()) or coreGui
	if pg:FindFirstChild(GUI_NAME) then
		pg[GUI_NAME]:Destroy()
	end

	gui = Instance.new("ScreenGui", pg)
	gui.Name = GUI_NAME
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	local uiScale = Instance.new("UIScale", gui)
	local function updateScale()
		local cam = ws.CurrentCamera
		if not cam then
			return
		end
		local vp = cam.ViewportSize
		if vp.Y > 0 and vp.Y < 375 then
			uiScale.Scale = math.clamp(vp.Y / 375, 0.78, 1)
		else
			uiScale.Scale = 1
		end
	end
	updateScale()
	if ws.CurrentCamera then
		track(ws.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(updateScale))
	end

	local root = Instance.new("Frame", gui)
	root.Name = "UnifiedRoot"
	root.Size = UDim2.new(0, 620, 0, 302)
	root.Position = UDim2.new(0.5, -310, 0, 48)
	root.BackgroundTransparency = 1

	local topPill = Instance.new("Frame", root)
	topPill.Size = UDim2.new(1, 0, 0, 32)
	topPill.Position = UDim2.new(0, 0, 0, 0)
	topPill.BackgroundColor3 = C.top
	uiRound(topPill, 16)
	uiStroke(topPill, C.brd, 1)

	local tabScroll = Instance.new("ScrollingFrame", topPill)
	tabScroll.Size = UDim2.new(1, -20, 1, 0)
	tabScroll.Position = UDim2.new(0, 10, 0, 0)
	tabScroll.BackgroundTransparency = 1
	tabScroll.ScrollBarThickness = 0
	tabScroll.CanvasSize = UDim2.new(0, 690, 0, 0)
	local tl = Instance.new("UIListLayout", tabScroll)
	tl.FillDirection = Enum.FillDirection.Horizontal
	tl.VerticalAlignment = Enum.VerticalAlignment.Center
	tl.Padding = UDim.new(0, 5)

	local win = Instance.new("Frame", root)
	win.Size = UDim2.new(1, 0, 0, 264)
	win.Position = UDim2.new(0, 0, 0, 38)
	win.BackgroundColor3 = C.bg
	win.ClipsDescendants = true
	uiRound(win, 12)
	uiStroke(win, C.brd, 1)

	local banner = Instance.new("Frame", win)
	banner.Size = UDim2.new(0, 145, 1, 0)
	banner.BackgroundColor3 = Color3.fromRGB(36, 14, 20)
	banner.ClipsDescendants = true

	local bImg = Instance.new("ImageLabel", banner)
	bImg.Size = UDim2.new(1, 0, 1, 0)
	bImg.BackgroundTransparency = 1
	bImg.ScaleType = Enum.ScaleType.Crop
	bImg.Image = TapSimReborn.cfg.animeImg

	local bShade = Instance.new("Frame", banner)
	bShade.Size = UDim2.new(1, 0, 1, 0)
	bShade.BackgroundColor3 = Color3.fromRGB(16, 8, 12)
	local bGrad = Instance.new("UIGradient", bShade)
	bGrad.Rotation = 90
	bGrad.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.72),
		NumberSequenceKeypoint.new(0.55, 0.52),
		NumberSequenceKeypoint.new(1, 0.12)
	})

	local bLine = Instance.new("Frame", banner)
	bLine.Size = UDim2.new(0, 1, 1, 0)
	bLine.Position = UDim2.new(1, -1, 0, 0)
	bLine.BackgroundColor3 = C.brd
	bLine.BorderSizePixel = 0

	local bTag = Instance.new("TextLabel", banner)
	bTag.Size = UDim2.new(1, -16, 0, 16)
	bTag.Position = UDim2.new(0, 8, 1, -36)
	bTag.BackgroundTransparency = 1
	bTag.Font = Enum.Font.GothamBold
	bTag.Text = "POTENT HUB"
	bTag.TextColor3 = C.txt
	bTag.TextSize = 12
	bTag.TextXAlignment = Enum.TextXAlignment.Left

	local bVer = Instance.new("TextLabel", banner)
	bVer.Size = UDim2.new(1, -16, 0, 14)
	bVer.Position = UDim2.new(0, 8, 1, -20)
	bVer.BackgroundTransparency = 1
	bVer.Font = Enum.Font.Gotham
	bVer.Text = "v3.2 • Remotes: " .. tostring(TapSimReborn.remoteCount)
	bVer.TextColor3 = C.acc
	bVer.TextSize = 10
	bVer.TextXAlignment = Enum.TextXAlignment.Left

	local right = Instance.new("Frame", win)
	right.Size = UDim2.new(1, -145, 1, 0)
	right.Position = UDim2.new(0, 145, 0, 0)
	right.BackgroundTransparency = 1

	local hdr = Instance.new("Frame", right)
	hdr.Size = UDim2.new(1, 0, 0, 42)
	hdr.BackgroundTransparency = 1

	drag(hdr, root)
	drag(topPill, root)

	local hdrSep = Instance.new("Frame", right)
	hdrSep.Size = UDim2.new(1, -20, 0, 1)
	hdrSep.Position = UDim2.new(0, 10, 0, 42)
	hdrSep.BackgroundColor3 = C.brd
	hdrSep.BorderSizePixel = 0

	local avRing = Instance.new("Frame", hdr)
	avRing.Size = UDim2.new(0, 28, 0, 28)
	avRing.Position = UDim2.new(0, 10, 0, 7)
	avRing.BackgroundColor3 = C.acc
	uiRound(avRing, 14)

	local av = Instance.new("ImageLabel", avRing)
	av.Size = UDim2.new(1, -2, 1, -2)
	av.Position = UDim2.new(0, 1, 0, 1)
	av.BackgroundColor3 = C.card
	av.ScaleType = Enum.ScaleType.Crop
	av.Image = TapSimReborn.cfg.animeImg
	uiRound(av, 13)

	local hTitle = Instance.new("TextLabel", hdr)
	hTitle.Size = UDim2.new(0, 105, 0, 16)
	hTitle.Position = UDim2.new(0, 44, 0, 6)
	hTitle.BackgroundTransparency = 1
	hTitle.Font = Enum.Font.GothamBold
	hTitle.Text = "PotentHub"
	hTitle.TextColor3 = C.txt
	hTitle.TextSize = 12
	hTitle.TextXAlignment = Enum.TextXAlignment.Left

	local hSub = Instance.new("TextLabel", hdr)
	hSub.Size = UDim2.new(0, 105, 0, 13)
	hSub.Position = UDim2.new(0, 44, 0, 22)
	hSub.BackgroundTransparency = 1
	hSub.Font = Enum.Font.Gotham
	hSub.Text = "Tap Sim Reborn"
	hSub.TextColor3 = C.sub
	hSub.TextSize = 9
	hSub.TextXAlignment = Enum.TextXAlignment.Left

	local search = Instance.new("TextBox", hdr)
	search.Size = UDim2.new(0, 135, 0, 24)
	search.Position = UDim2.new(0, 148, 0, 9)
	search.BackgroundColor3 = C.inp
	search.Font = Enum.Font.Gotham
	search.PlaceholderText = "Search features..."
	search.PlaceholderColor3 = C.sub
	search.Text = ""
	search.TextColor3 = C.txt
	search.TextSize = 11
	search.ClearTextOnFocus = false
	uiRound(search, 6)
	uiStroke(search, C.brd, 1)
	Instance.new("UIPadding", search).PaddingLeft = UDim.new(0, 8)

	local pName = Instance.new("TextLabel", hdr)
	pName.Size = UDim2.new(0, 88, 0, 14)
	pName.Position = UDim2.new(1, -182, 0, 7)
	pName.BackgroundTransparency = 1
	pName.Font = Enum.Font.GothamBold
	pName.Text = lp.DisplayName
	pName.TextColor3 = C.txt
	pName.TextSize = 10
	pName.TextXAlignment = Enum.TextXAlignment.Right

	local pId = Instance.new("TextLabel", hdr)
	pId.Size = UDim2.new(0, 88, 0, 12)
	pId.Position = UDim2.new(1, -182, 0, 21)
	pId.BackgroundTransparency = 1
	pId.Font = Enum.Font.Gotham
	pId.Text = "ID: " .. tostring(lp.UserId)
	pId.TextColor3 = C.sub
	pId.TextSize = 8
	pId.TextXAlignment = Enum.TextXAlignment.Right

	local pAv = Instance.new("ImageLabel", hdr)
	pAv.Size = UDim2.new(0, 24, 0, 24)
	pAv.Position = UDim2.new(1, -88, 0, 9)
	pAv.BackgroundColor3 = C.card
	uiRound(pAv, 12)
	uiStroke(pAv, C.brd, 1)
	task.spawn(function()
		local ok, img = pcall(players.GetUserThumbnailAsync, players, lp.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size48x48)
		if ok and img and pAv and pAv.Parent then
			pAv.Image = img
		end
	end)

	local dot = Instance.new("Frame", hdr)
	dot.Size = UDim2.new(0, 7, 0, 7)
	dot.Position = UDim2.new(1, -56, 0, 18)
	dot.BackgroundColor3 = C.grn
	uiRound(dot, 4)

	local minB = Instance.new("TextButton", hdr)
	minB.Size = UDim2.new(0, 22, 0, 22)
	minB.Position = UDim2.new(1, -46, 0, 10)
	minB.BackgroundColor3 = C.inp
	minB.Font = Enum.Font.GothamBold
	minB.Text = "-"
	minB.TextColor3 = C.txt
	minB.TextSize = 13
	uiRound(minB, 5)
	track(minB.MouseButton1Click:Connect(function()
		TapSimReborn.minimized = true
		win.Visible = false
		root.Size = UDim2.new(0, 620, 0, 32)
	end))

	local clsB = Instance.new("TextButton", hdr)
	clsB.Size = UDim2.new(0, 22, 0, 22)
	clsB.Position = UDim2.new(1, -22, 0, 10)
	clsB.BackgroundColor3 = C.accDark
	clsB.Font = Enum.Font.GothamBold
	clsB.Text = "X"
	clsB.TextColor3 = C.txt
	clsB.TextSize = 11
	uiRound(clsB, 5)
	track(clsB.MouseButton1Click:Connect(function()
		TapSimReborn.detach()
	end))

	local badge = Instance.new("TextLabel", right)
	badge.Size = UDim2.new(0, 78, 0, 20)
	badge.Position = UDim2.new(0, 10, 0, 48)
	badge.BackgroundColor3 = C.acc
	badge.Font = Enum.Font.GothamBold
	badge.Text = TapSimReborn.activeTab
	badge.TextColor3 = C.txt
	badge.TextSize = 10
	uiRound(badge, 5)

	local hintLbl = Instance.new("TextLabel", right)
	hintLbl.Size = UDim2.new(1, -102, 0, 20)
	hintLbl.Position = UDim2.new(0, 94, 0, 48)
	hintLbl.BackgroundTransparency = 1
	hintLbl.Font = Enum.Font.Gotham
	hintLbl.Text = "Unified UI • Drag header or top bar to move together"
	hintLbl.TextColor3 = C.sub
	hintLbl.TextSize = 9
	hintLbl.TextXAlignment = Enum.TextXAlignment.Right

	local holder = Instance.new("Frame", right)
	holder.Size = UDim2.new(1, -20, 1, -76)
	holder.Position = UDim2.new(0, 10, 0, 72)
	holder.BackgroundTransparency = 1

	local pages, tBtns = {}, {}
	local function setTab(name)
		TapSimReborn.activeTab = name
		if TapSimReborn.minimized then
			TapSimReborn.minimized = false
			root.Size = UDim2.new(0, 620, 0, 302)
			win.Visible = true
		end
		badge.Text = name
		for k, p in pairs(pages) do
			p.Visible = (k == name)
		end
		for k, b in pairs(tBtns) do
			local on = (k == name)
			tween(b, 0.15, { BackgroundColor3 = on and C.acc or C.top, TextColor3 = on and C.txt or C.sub })
		end
	end

	for _, name in ipairs(TABS) do
		local b = Instance.new("TextButton", tabScroll)
		b.Size = UDim2.new(0, 62, 0, 22)
		b.BackgroundColor3 = C.top
		b.Font = Enum.Font.GothamBold
		b.Text = name
		b.TextColor3 = C.sub
		b.TextSize = 10
		uiRound(b, 11)
		tBtns[name] = b
		track(b.MouseButton1Click:Connect(function()
			setTab(name)
		end))

		local pgF = Instance.new("ScrollingFrame", holder)
		pgF.Size = UDim2.new(1, 0, 1, 0)
		pgF.BackgroundTransparency = 1
		pgF.ScrollBarThickness = 3
		pgF.ScrollBarImageColor3 = C.acc
		pgF.CanvasSize = UDim2.new(0, 0, 0, 180)
		pgF.Visible = false
		pages[name] = pgF

		local lc = Instance.new("Frame", pgF)
		lc.Name = "Left"
		lc.Size = UDim2.new(0.49, 0, 0, 10)
		lc.AutomaticSize = Enum.AutomaticSize.Y
		lc.BackgroundTransparency = 1
		local ll = Instance.new("UIListLayout", lc)
		ll.Padding = UDim.new(0, 7)

		local rc = Instance.new("Frame", pgF)
		rc.Name = "Right"
		rc.Size = UDim2.new(0.49, 0, 0, 10)
		rc.Position = UDim2.new(0.51, 0, 0, 0)
		rc.AutomaticSize = Enum.AutomaticSize.Y
		rc.BackgroundTransparency = 1
		local rl = Instance.new("UIListLayout", rc)
		rl.Padding = UDim.new(0, 7)

		local function syncCanvas()
			local maxH = math.max(ll.AbsoluteContentSize.Y, rl.AbsoluteContentSize.Y)
			pgF.CanvasSize = UDim2.new(0, 0, 0, maxH + 12)
		end
		track(ll:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(syncCanvas))
		track(rl:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(syncCanvas))
	end

	local function card(tab, side, title)
		local c = Instance.new("Frame", pages[tab][side])
		c.Size = UDim2.new(1, 0, 0, 36)
		c.AutomaticSize = Enum.AutomaticSize.Y
		c.BackgroundColor3 = C.card
		uiRound(c, 8)
		uiStroke(c, C.brd, 1)
		local p = Instance.new("UIPadding", c)
		p.PaddingTop, p.PaddingBottom = UDim.new(0, 8), UDim.new(0, 8)
		p.PaddingLeft, p.PaddingRight = UDim.new(0, 9), UDim.new(0, 9)
		Instance.new("UIListLayout", c).Padding = UDim.new(0, 6)

		local tr = Instance.new("Frame", c)
		tr.Size = UDim2.new(1, 0, 0, 15)
		tr.BackgroundTransparency = 1
		local bar = Instance.new("Frame", tr)
		bar.Size = UDim2.new(0, 3, 0, 12)
		bar.Position = UDim2.new(0, 0, 0, 1)
		bar.BackgroundColor3 = C.acc
		uiRound(bar, 2)
		local l = Instance.new("TextLabel", tr)
		l.Size = UDim2.new(1, -10, 1, 0)
		l.Position = UDim2.new(0, 8, 0, 0)
		l.BackgroundTransparency = 1
		l.Font = Enum.Font.GothamBold
		l.Text = title
		l.TextColor3 = C.txt
		l.TextSize = 11
		l.TextXAlignment = Enum.TextXAlignment.Left
		return c
	end

	local toggleSyncs = {}
	local dropSyncs = {}

	local function toggle(c, tab, text, key, onChanged)
		local row = Instance.new("Frame", c)
		row.Size = UDim2.new(1, 0, 0, 22)
		row.BackgroundTransparency = 1
		local l = Instance.new("TextLabel", row)
		l.Size = UDim2.new(1, -42, 1, 0)
		l.BackgroundTransparency = 1
		l.Font = Enum.Font.Gotham
		l.Text = text
		l.TextColor3 = C.txt
		l.TextSize = 10
		l.TextXAlignment = Enum.TextXAlignment.Left

		local pill = Instance.new("TextButton", row)
		pill.Size = UDim2.new(0, 34, 0, 18)
		pill.Position = UDim2.new(1, -34, 0.5, -9)
		pill.Text = ""
		uiRound(pill, 9)
		local knob = Instance.new("Frame", pill)
		knob.Size = UDim2.new(0, 12, 0, 12)
		knob.BackgroundColor3 = Color3.fromRGB(248, 248, 248)
		uiRound(knob, 6)

		local function sync(instant)
			local on = TapSimReborn.cfg[key]
			local bgCol = on and C.acc or C.off
			local kPos = on and UDim2.new(1, -15, 0.5, -6) or UDim2.new(0, 3, 0.5, -6)
			if instant then
				pill.BackgroundColor3 = bgCol
				knob.Position = kPos
			else
				tween(pill, 0.14, { BackgroundColor3 = bgCol })
				tween(knob, 0.14, { Position = kPos })
			end
		end
		sync(true)
		toggleSyncs[key] = toggleSyncs[key] or {}
		table.insert(toggleSyncs[key], sync)

		track(pill.MouseButton1Click:Connect(function()
			TapSimReborn.cfg[key] = not TapSimReborn.cfg[key]
			for _, fn in ipairs(toggleSyncs[key]) do
				fn(false)
			end
			if onChanged then
				onChanged(TapSimReborn.cfg[key])
			end
		end))
		table.insert(TapSimReborn.searchItems, { tab = tab, row = row, txt = string.lower(text) })
	end

	local function drop(c, tab, text, key, opts, onChanged)
		local box = Instance.new("TextButton", c)
		box.Size = UDim2.new(1, 0, 0, 24)
		box.BackgroundColor3 = C.inp
		box.Text = ""
		uiRound(box, 6)
		uiStroke(box, C.brd, 1)
		local ll = Instance.new("TextLabel", box)
		ll.Size = UDim2.new(0.48, 0, 1, 0)
		ll.Position = UDim2.new(0, 7, 0, 0)
		ll.BackgroundTransparency = 1
		ll.Font = Enum.Font.Gotham
		ll.Text = text
		ll.TextColor3 = C.sub
		ll.TextSize = 10
		ll.TextXAlignment = Enum.TextXAlignment.Left
		local vl = Instance.new("TextLabel", box)
		vl.Size = UDim2.new(0.52, -8, 1, 0)
		vl.Position = UDim2.new(0.48, 0, 0, 0)
		vl.BackgroundTransparency = 1
		vl.Font = Enum.Font.GothamBold
		vl.TextColor3 = C.acc
		vl.TextSize = 10
		vl.TextXAlignment = Enum.TextXAlignment.Right

		local currentOpts = opts
		local idx = 1
		for i, v in ipairs(currentOpts) do
			if v == TapSimReborn.cfg[key] then
				idx = i
				break
			end
		end

		local function refreshLabel()
			if #currentOpts == 0 then
				vl.Text = "None v"
				return
			end
			for i, v in ipairs(currentOpts) do
				if v == TapSimReborn.cfg[key] then
					idx = i
					break
				end
			end
			vl.Text = tostring(TapSimReborn.cfg[key]) .. " v"
		end

		local function sync(notify)
			if #currentOpts == 0 then
				vl.Text = "None v"
				return
			end
			if idx > #currentOpts then
				idx = 1
			end
			TapSimReborn.cfg[key] = currentOpts[idx]
			if dropSyncs[key] then
				for _, fn in ipairs(dropSyncs[key]) do
					fn()
				end
			else
				vl.Text = tostring(currentOpts[idx]) .. " v"
			end
			if notify and onChanged then
				onChanged(TapSimReborn.cfg[key])
			end
		end

		local function setOptions(newOpts, preferredVal, notify)
			currentOpts = newOpts or {}
			idx = 1
			if preferredVal ~= nil then
				for i, v in ipairs(currentOpts) do
					if v == preferredVal then
						idx = i
						break
					end
				end
			end
			sync(notify == true)
		end

		dropSyncs[key] = dropSyncs[key] or {}
		table.insert(dropSyncs[key], refreshLabel)
		sync(false)

		track(box.MouseButton1Click:Connect(function()
			if #currentOpts > 0 then
				idx = (idx % #currentOpts) + 1
				sync(true)
			end
		end))
		table.insert(TapSimReborn.searchItems, { tab = tab, row = box, txt = string.lower(text) })
		return {
			setOptions = setOptions,
			selectValue = function(val, notify)
				setOptions(currentOpts, val, notify)
			end
		}
	end

	local function slider(c, tab, text, key, minV, maxV, step, onChanged)
		local h = Instance.new("Frame", c)
		h.Size = UDim2.new(1, 0, 0, 32)
		h.BackgroundTransparency = 1
		local l = Instance.new("TextLabel", h)
		l.Size = UDim2.new(0.7, 0, 0, 14)
		l.BackgroundTransparency = 1
		l.Font = Enum.Font.Gotham
		l.Text = text
		l.TextColor3 = C.txt
		l.TextSize = 10
		l.TextXAlignment = Enum.TextXAlignment.Left
		local bdg = Instance.new("TextLabel", h)
		bdg.Size = UDim2.new(0, 40, 0, 16)
		bdg.Position = UDim2.new(1, -40, 0, 0)
		bdg.BackgroundColor3 = C.inp
		bdg.Font = Enum.Font.GothamBold
		bdg.Text = tostring(TapSimReborn.cfg[key])
		bdg.TextColor3 = C.acc
		bdg.TextSize = 9
		uiRound(bdg, 4)

		local trk = Instance.new("TextButton", h)
		trk.Size = UDim2.new(1, 0, 0, 6)
		trk.Position = UDim2.new(0, 0, 0, 22)
		trk.BackgroundColor3 = C.inp
		trk.Text = ""
		uiRound(trk, 3)
		local fill = Instance.new("Frame", trk)
		fill.BackgroundColor3 = C.acc
		fill.Size = UDim2.new(math.clamp((TapSimReborn.cfg[key] - minV) / (maxV - minV), 0, 1), 0, 1, 0)
		uiRound(fill, 3)

		local sliding = false
		local function applyX(xPos)
			local a = math.clamp((xPos - trk.AbsolutePosition.X) / math.max(1, trk.AbsoluteSize.X), 0, 1)
			local v = tonumber(string.format("%.2f", math.floor(((minV + (maxV - minV) * a) / step) + 0.5) * step))
			TapSimReborn.cfg[key] = v
			fill.Size = UDim2.new(a, 0, 1, 0)
			bdg.Text = tostring(v)
			if onChanged then
				onChanged(v)
			end
		end
		track(trk.InputBegan:Connect(function(i)
			if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
				sliding = true
				applyX(i.Position.X)
			end
		end))
		track(uis.InputChanged:Connect(function(i)
			if sliding and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
				applyX(i.Position.X)
			end
		end))
		track(uis.InputEnded:Connect(function(i)
			if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
				sliding = false
			end
		end))
		table.insert(TapSimReborn.searchItems, { tab = tab, row = h, txt = string.lower(text) })
	end

	local function btn(c, text, cb)
		local b = Instance.new("TextButton", c)
		b.Size = UDim2.new(1, 0, 0, 24)
		b.BackgroundColor3 = C.inp
		b.Font = Enum.Font.GothamBold
		b.Text = text
		b.TextColor3 = C.txt
		b.TextSize = 10
		uiRound(b, 6)
		uiStroke(b, C.brd, 1)
		track(b.MouseButton1Click:Connect(function()
			tween(b, 0.08, { BackgroundColor3 = C.acc })
			task.delay(0.12, function()
				if b and b.Parent then
					tween(b, 0.12, { BackgroundColor3 = C.inp })
				end
			end)
			if cb then
				task.spawn(cb)
			end
		end))
	end

	local function label(c, text, height, auto)
		local l = Instance.new("TextLabel", c)
		l.Size = UDim2.new(1, 0, 0, height or 48)
		if auto then
			l.AutomaticSize = Enum.AutomaticSize.Y
		end
		l.BackgroundTransparency = 1
		l.Font = Enum.Font.Gotham
		l.Text = text
		l.TextColor3 = C.sub
		l.TextSize = 10
		l.TextWrapped = true
		l.TextXAlignment = Enum.TextXAlignment.Left
		l.TextYAlignment = Enum.TextYAlignment.Top
		return l
	end

	-- [TAB 1: MAIN] (Sederhana & seragam seperti toggle lainnya)
	local cMainLeft = card("Main", "Left", "Core Automation")
	toggle(cMainLeft, "Main", "Auto Tap", "autoTap")
	toggle(cMainLeft, "Main", "Auto Rebirth", "autoRebirth")
	toggle(cMainLeft, "Main", "Auto Hatch Egg", "autoHatch")
	toggle(cMainLeft, "Main", "Auto Equip Best", "autoEquip", onAutoEquipToggled)

	local cMainRight = card("Main", "Right", "System")
	local inf = label(cMainRight, "Status: Ready\nDetected Remotes: " .. tostring(TapSimReborn.remoteCount) .. "/10", 30)
	btn(cMainRight, "Manual Re-Scan Remotes", function()
		clearCaches()
		scanRemotes()
		bVer.Text = "v3.2 • Remotes: " .. tostring(TapSimReborn.remoteCount)
		inf.Text = "Status: Re-scanned\nDetected Remotes: " .. tostring(TapSimReborn.remoteCount) .. "/10"
	end)

	-- [TAB 2: FARM]
	local cFarmLeft = card("Farm", "Left", "Tap Configuration")
	toggle(cFarmLeft, "Farm", "Auto Tap", "autoTap")
	label(cFarmLeft, "Kecepatan normal tahan layar (~8 tap/detik) tanpa delay slider.", 32)

	local cFarmRight = card("Farm", "Right", "Rebirth (W1 Max +750B / W2 Max +30B)")
	toggle(cFarmRight, "Farm", "Auto Rebirth", "autoRebirth")
	local rebAmtDrop
	drop(cFarmRight, "Farm", "Rebirth World", "rebirthWorld", { "World 1", "World 2" }, function(selectedWorld)
		if rebAmtDrop then
			if selectedWorld == "World 2" then
				rebAmtDrop.setOptions(REBIRTH_OPTIONS_W2, TapSimReborn.cfg.rebirthAmtW2, true)
			else
				rebAmtDrop.setOptions(REBIRTH_OPTIONS_W1, TapSimReborn.cfg.rebirthAmtW1, true)
			end
		end
	end)
	rebAmtDrop = drop(cFarmRight, "Farm", "Rebirth Amount", "rebirthAmt", REBIRTH_OPTIONS_W1, function(val)
		if TapSimReborn.cfg.rebirthWorld == "World 2" then
			TapSimReborn.cfg.rebirthAmtW2 = val
		else
			TapSimReborn.cfg.rebirthAmtW1 = val
		end
	end)
	slider(cFarmRight, "Farm", "Rebirth Delay (s)", "rebirthDelay", 0.1, 5, 0.1)
	btn(cFarmRight, "Rebirth Now (1x)", doRebirth)
	label(cFarmRight, "W1: Index 1-18 (+1..+750B). W2: Index 1-16 (+1..+30B). Pastikan kamu berada di World yang dipilih.", 48)

	-- [TAB 3: PETS]
	local cPetsLeft = card("Pets", "Left", "World & Egg Hatching")
	toggle(cPetsLeft, "Pets", "Auto Hatch & TP", "autoHatch")
	local islandDrop, eggDrop
	drop(cPetsLeft, "Pets", "Select World", "hatchWorld", { "World 1", "World 2" }, function(selectedWorld)
		eggCache.name, eggCache.part = nil, nil
		local islList = getIslandsForWorld(selectedWorld)
		local nextIsl = islList[1] or "Spawn island"
		TapSimReborn.cfg.hatchIsland = nextIsl
		if islandDrop then
			islandDrop.setOptions(islList, nextIsl, false)
		end
		if eggDrop then
			local eggsInIsl = getEggsForIsland(selectedWorld, nextIsl)
			eggDrop.setOptions(eggsInIsl, eggsInIsl[1], false)
		end
	end)
	islandDrop = drop(cPetsLeft, "Pets", "Select Island", "hatchIsland", getIslandsForWorld(TapSimReborn.cfg.hatchWorld), function(selectedIsland)
		eggCache.name, eggCache.part = nil, nil
		if eggDrop then
			local eggsInIsl = getEggsForIsland(TapSimReborn.cfg.hatchWorld, selectedIsland)
			eggDrop.setOptions(eggsInIsl, eggsInIsl[1], false)
		end
	end)
	eggDrop = drop(cPetsLeft, "Pets", "Select Egg", "egg", getEggsForIsland(TapSimReborn.cfg.hatchWorld, TapSimReborn.cfg.hatchIsland), function()
		eggCache.name, eggCache.part = nil, nil
	end)
	drop(cPetsLeft, "Pets", "Hatch Mode", "hatchMode", { "Single", "Triple", "Max" })

	local cPetsRight = card("Pets", "Right", "Pet Management")
	toggle(cPetsRight, "Pets", "Auto Equip Best", "autoEquip", onAutoEquipToggled)
	drop(cPetsRight, "Pets", "Equip Mode", "equipMode", { "Money", "Luck", "Diamond" }, function()
		if TapSimReborn.cfg.autoEquip then
			doEquipBest()
		end
	end)
	btn(cPetsRight, "Equip Best Now", doEquipBest)
	toggle(cPetsRight, "Pets", "Auto Delete Junk", "autoDelete")
	drop(cPetsRight, "Pets", "Delete Rarity", "delRarity", { "Common", "Common, Rare", "Common, Rare, Epic" })

	-- [TAB 4: MACHINES]
	local cMacLeft = card("Machines", "Left", "Golden Machine")
	toggle(cMacLeft, "Machines", "Auto Golden", "autoGold")
	slider(cMacLeft, "Machines", "Copies per Craft", "copies", 1, 6, 1)
	btn(cMacLeft, "Craft Gold Now", function()
		craftPets("Gold")
	end)

	local cMacRight = card("Machines", "Right", "Diamond & Rainbow")
	toggle(cMacRight, "Machines", "Auto Diamond", "autoDiamond")
	toggle(cMacRight, "Machines", "Auto Rainbow", "autoRainbow")
	btn(cMacRight, "Craft Diamond Now", function()
		craftPets("Diamond")
	end)

	-- [TAB 5: EVENTS]
	local cEvtLeft = card("Events", "Left", "Thanksgiving Treasure")
	toggle(cEvtLeft, "Events", "Auto Find & TP Treasure", "autoTreasure")
	btn(cEvtLeft, "Teleport Nearest Treasure", teleportToTreasure)

	local cEvtRight = card("Events", "Right", "Event Helper")
	label(cEvtRight, "Equips Treasure Map, locates buried treasure/map markers, teleports to target, and runs digging.", 56)

	-- [TAB 6: MINIGAMES]
	local cMinLeft = card("Minigames", "Left", "Digging & Excavation")
	toggle(cMinLeft, "Minigames", "Auto Dig Minigame", "autoDig")
	btn(cMinLeft, "Trigger Single Dig", runDig)

	-- [TAB 7: UPGRADES]
	local cUpgLeft = card("Upgrades", "Left", "Progression")
	toggle(cUpgLeft, "Upgrades", "Auto Skill Tree", "autoSkill")
	toggle(cUpgLeft, "Upgrades", "Auto Unlock Zones", "autoZone")

	local cUpgRight = card("Upgrades", "Right", "Currency Upgrades")
	toggle(cUpgRight, "Upgrades", "Auto Gem Upgrades", "autoGem")

	-- [TAB 8: REWARDS]
	local cRewLeft = card("Rewards", "Left", "Auto Claims")
	toggle(cRewLeft, "Rewards", "Auto Claim Quests", "autoQuest")
	toggle(cRewLeft, "Rewards", "Auto Offline Rewards", "autoOffline")
	toggle(cRewLeft, "Rewards", "Auto Open Gifts", "autoGift")

	-- [TAB 9: STATS]
	local cStLeft = card("Stats", "Left", "Session Tracker")
	local statsLabel = label(cStLeft, "Taps: 0\nEggs: 0\nCrafts: 0\nTreasures: 0\nRebirth Req: 0\nUptime: 0 min", 88)

	local cStRight = card("Stats", "Right", "Player Stats (Live)")
	local liveLabel = label(cStRight, "Membaca stat...", 14, true)
	btn(cStRight, "Rescan Stats", function()
		discoverStats()
	end)
	btn(cStRight, "Deep Scan (GC)", function()
		deepScanGC()
	end)
	btn(cStRight, "Reset +Delta", function()
		table.clear(statBase)
	end)

	loop(function()
		local n = 0
		while TapSimReborn.running do
			n = n + 1
			if #statEntries == 0 and n % 10 == 1 then
				pcall(discoverStats)
			end
			if statsLabel and statsLabel.Parent then
				local s = TapSimReborn.stats
				statsLabel.Text = string.format(
					"Taps: %d\nEggs: %d\nCrafts: %d\nTreasures: %d\nRebirth Req: %d\nUptime: %d min",
					s.taps, s.eggs, s.crafts, s.treasures, s.rebirths, math.floor((os.time() - s.start) / 60)
				)
			end
			if liveLabel and liveLabel.Parent then
				liveLabel.Text = getStatText(nil, "\n")
			end
			task.wait(1)
		end
	end)

	-- [TAB 10: WEBHOOK]
	local cWhLeft = card("Webhook", "Left", "Discord Settings")
	toggle(cWhLeft, "Webhook", "Enable Webhook", "whOn")
	toggle(cWhLeft, "Webhook", "Hide Username", "hideUser")
	slider(cWhLeft, "Webhook", "Interval (min)", "whMin", 5, 60, 5)

	local uInp = Instance.new("TextBox", cWhLeft)
	uInp.Size = UDim2.new(1, 0, 0, 24)
	uInp.BackgroundColor3 = C.inp
	uInp.Font = Enum.Font.Gotham
	uInp.PlaceholderText = "https://discord.com/api/webhooks/..."
	uInp.PlaceholderColor3 = C.sub
	uInp.Text = ""
	uInp.TextColor3 = C.txt
	uInp.TextSize = 9
	uInp.ClearTextOnFocus = false
	uiRound(uInp, 5)
	track(uInp.FocusLost:Connect(function()
		TapSimReborn.cfg.whUrl = uInp.Text
	end))
	btn(cWhLeft, "Send Test Webhook", function()
		TapSimReborn.cfg.whUrl = uInp.Text
		sendWebhook("Test", "Connected!")
	end)

	track(search:GetPropertyChangedSignal("Text"):Connect(function()
		local q = string.lower(search.Text)
		if q == "" then
			for _, it in ipairs(TapSimReborn.searchItems) do
				it.row.Visible = true
			end
			setTab(TapSimReborn.activeTab)
			return
		end
		local first = nil
		for _, it in ipairs(TapSimReborn.searchItems) do
			local ok = string.find(it.txt, q, 1, true) and true or false
			it.row.Visible = ok
			if ok and not first then
				first = it.tab
			end
		end
		if first then
			setTab(first)
		end
	end))

	setTab("Main")
end

function TapSimReborn.init()
	TapSimReborn.running = true
	scanRemotes()
	pcall(findGameTapSeqTargets)
	pcall(installTapSequenceGuard)
	pcall(discoverStats)
	buildUI()
	startLoops()
end

function TapSimReborn.detach()
	TapSimReborn.running = false
	for _, c in ipairs(TapSimReborn.conns) do
		if c.Connected then
			c:Disconnect()
		end
	end
	table.clear(TapSimReborn.conns)

	for _, t in ipairs(TapSimReborn.threads) do
		pcall(task.cancel, t)
	end
	table.clear(TapSimReborn.threads)

	if markerPart then
		pcall(function()
			markerPart:Destroy()
		end)
		markerPart = nil
	end

	if gui then
		gui:Destroy()
		gui = nil
	end
end

local function onErr(err)
	warn("TapSimReborn Error:", err)
	TapSimReborn.detach()
end

shared.TapSimReborn = TapSimReborn
xpcall(TapSimReborn.init, onErr)
