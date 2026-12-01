-- PotentHub | Tap Simulator Reborn (v3.7)
if not shared then return warn("No shared, no script.") end

pcall(function()
	local f = getfenv()
	f.LPH_NO_VIRTUALIZE = function(...) return ... end
	f.PP_SCRAMBLE_NUM = function(...) return ... end
	f.PP_SCRAMBLE_STR = function(...) return ... end
	f.PP_SCRAMBLE_RE_NUM = function(...) return ... end
end)

if shared.TapSimReborn and type(shared.TapSimReborn.detach) == "function" then
	pcall(shared.TapSimReborn.detach)
end

local PET_RARITIES = {
	"Common",
	"Uncommon",
	"Rare",
	"Epic",
	"Legendary",
	"Mythical",
	"Godly",
	"Secret I",
	"Secret II",
	"Secret III",
	"Exclusive",
	"Other"
}

local KNOWN_RARITY_SET = {}
for _, r in ipairs(PET_RARITIES) do
	KNOWN_RARITY_SET[r] = true
end

local TapSimReborn = {
	running = false, minimized = false, activeTab = "Main", activePetSubTab = "Lock",
	conns = {}, threads = {}, searchItems = {}, remotes = {},
	remoteCount = 0, tapSeq = 0, tapSeqSynced = false, lastSyncClick = 0, hatchSeq = 1,
	cachedPets = nil,
	equipState = { needsEquip = false, lastMode = nil, lastEggs = 0, lastCrafts = 0 },
	stats = { start = os.time(), taps = 0, eggs = 0, crafts = 0, treasures = 0, rebirths = 0 },
	petManager = {
		batchSize = 15,
		statusText = "Idle",
		lockAction = "Lock",
		lockFailStreak = 0,
		autoLock = {
			enabled = false,
			rarities = {
				["Common"] = false,
				["Uncommon"] = false,
				["Rare"] = false,
				["Epic"] = false,
				["Legendary"] = false,
				["Mythical"] = false,
				["Godly"] = true,
				["Secret I"] = true,
				["Secret II"] = true,
				["Secret III"] = true,
				["Exclusive"] = true,
				["Other"] = false
			},
			variants = {
				["Golden"] = false,
				["Diamond"] = false,
				["Rainbow"] = true,
				["All Mutated"] = true
			}
		},
		autoDelete = {
			enabled = false,
			protectEnchanted = true,
			rarities = {
				["Common"] = true,
				["Uncommon"] = true,
				["Rare"] = true,
				["Epic"] = true,
				["Legendary"] = false,
				["Mythical"] = false,
				["Godly"] = false,
				["Secret I"] = false,
				["Secret II"] = false,
				["Secret III"] = false,
				["Exclusive"] = false,
				["Other"] = false
			},
			variants = {
				["Normal"] = true,
				["Golden"] = false,
				["Diamond"] = false,
				["Rainbow"] = false,
				["All Mutated"] = false
			}
		}
	},
	cfg = {
		animeImg = "rbxthumb://type=Asset&id=7229442422&w=420&h=420",
		autoTap = false, autoRebirth = false, rebirthWorld = "World 1",
		rebirthAmt = "+1", rebirthAmtW1 = "+1", rebirthAmtW2 = "+1", rebirthDelay = 0.5,
		autoHatch = false, hatchWorld = "World 1", hatchIsland = "Spawn island", egg = "Basic", hatchMode = "Single",
		autoEquip = false, equipMode = "Money",
		autoGold = false, autoDiamond = false, autoRainbow = false, copies = 5,
		autoTreasure = false, autoDig = false, autoSkill = false, autoGem = false, autoZone = false,
		autoQuest = false, autoOffline = false, autoGift = false,
		whOn = false, whUrl = "", whMin = 30, hideUser = false
	}
}

local GUI_NAME = "PotentHub_TapSimReborn"
local MARKER_NAME = "Potent_TreasureMarker"
local TABS = { "Main", "Farm", "Pets", "Machines", "Events", "Minigames", "Upgrades", "Rewards", "Stats", "Webhook" }
local REBIRTH_W1 = { "+1", "+5", "+25", "+125", "+600", "+3K", "+15K", "+75K", "+400K", "+2M", "+10M", "+50M", "+250M", "+1.2B", "+6B", "+30B", "+150B", "+750B" }
local REBIRTH_W2 = { "+1", "+5", "+25", "+125", "+600", "+3K", "+15K", "+75K", "+400K", "+2M", "+10M", "+50M", "+250M", "+1.2B", "+6B", "+30B" }
local EQUIP_MAP = { Money = "Clicks", Luck = "Luck", Diamond = "Gems" }
local W2_KEYS = { "world 2", "world2", "rift", "prehistoric", "ice age", "glacier", "permafrost", "medieval", "wild west", "pirate" }
local DIG_KEYS = { "dig", "treasure", "chest", "shovel", "excavat", "buried" }

local EGG_CATALOG = {
	["World 1"] = {
		{ "Spawn island", { "Basic", "Spotted", "Spiked", "Thanksgiving" } },
		{ "Sky island", { "Nimbus", "Sky" } },
		{ "Autumn island", { "Pumpkin" } },
		{ "Mushroom island", { "Mycelium", "Mushroom" } },
		{ "Dessert island", { "Cactus" } },
		{ "Crystal cave", { "Geode", "Crystal" } },
		{ "Shadow realm", { "Void" } },
		{ "Volcano island", { "Volcanic", "Draconic" } },
		{ "Heaven island", { "Heaven" } },
		{ "Thanksgiving Event", { "Thanksgiving" } }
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

local REMOTE_PATHS = {
	tap = "RemoteServices/TapService/RE/TapRequested",
	rebirth = "RemoteServices/RebirthService/RE/RebirthRequested",
	hatch = "RemoteServices/EggService/RE/EggHatchRequested",
	equip = "RemoteServices/PetService/RE/PetActionRequested"
}
local REMOTE_KEYS = { "tap", "rebirth", "hatch", "equip", "delPet", "craft", "dig", "treasure", "upgrade", "reward" }
local REMOTE_RULES = {
	{ "tap", { "taprequested", "tap", "click" } },
	{ "rebirth", { "rebirthrequested", "requestrebirth", "rebirth" } },
	{ "hatch", { "egghatchrequested", "hatch", "egg" } },
	{ "equip", { "petactionrequested", "equip" } },
	{ "delPet", { "deletepet", "sellpet", "multidelete" } },
	{ "craft", { "craft", "golden", "rainbow", "diamond" } },
	{ "dig", { "dig", "shovel", "excavat" } },
	{ "treasure", { "treasure", "chest", "thanksgiving" } },
	{ "upgrade", { "upgrade", "skill", "unlock" } },
	{ "reward", { "reward", "claim", "gift" } }
}

local C = {
	bg = Color3.fromRGB(20, 12, 15), top = Color3.fromRGB(25, 15, 19), card = Color3.fromRGB(30, 18, 22),
	inp = Color3.fromRGB(42, 25, 31), opt = Color3.fromRGB(23, 14, 17), brd = Color3.fromRGB(68, 37, 46),
	acc = Color3.fromRGB(238, 76, 86), accDark = Color3.fromRGB(165, 42, 52),
	txt = Color3.fromRGB(246, 241, 243), sub = Color3.fromRGB(172, 148, 156),
	off = Color3.fromRGB(66, 56, 60), grn = Color3.fromRGB(68, 214, 124), amb = Color3.fromRGB(245, 178, 56)
}

local players = game:GetService("Players")
local repStorage = game:GetService("ReplicatedStorage")
local uis = game:GetService("UserInputService")
local tweenService = game:GetService("TweenService")
local runService = game:GetService("RunService")
local statsService = game:GetService("Stats")
local marketplace = game:GetService("MarketplaceService")
local vim = game:GetService("VirtualInputManager")
local http = game:GetService("HttpService")
local ws = game:GetService("Workspace")
local coreGui = game:GetService("CoreGui")

local lp = players.LocalPlayer
local gui, markerPart, tapSeqTargets, lastTreasureTp = nil, nil, nil, nil
local eggCache = { name = nil, part = nil }
local treasureCache = { part = nil, at = 0 }
local worldCache = { val = "World 1", at = 0 }
local maxHatchCache = { val = 3, at = 0 }
local gpOwnershipCache = {}

local function track(c) table.insert(TapSimReborn.conns, c); return c end
local function loop(fn) local t = task.spawn(fn); table.insert(TapSimReborn.threads, t); return t end
local function tween(o, t, p) tweenService:Create(o, TweenInfo.new(t, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), p):Play() end

local function mk(cls, props, parent)
	local o = Instance.new(cls)
	for k, v in pairs(props) do o[k] = v end
	if parent then o.Parent = parent end
	return o
end

local function uiRound(p, r) mk("UICorner", { CornerRadius = UDim.new(0, r) }, p); return p end
local function uiStroke(p, col, th) mk("UIStroke", { Color = col or C.brd, Thickness = th or 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, p); return p end
local function getRoot() local ch = lp.Character; return ch and ch:FindFirstChild("HumanoidRootPart") end

local function hasKw(str, keys)
	if type(str) ~= "string" or str == "" then return false end
	str = string.lower(str)
	for _, k in ipairs(keys) do if string.find(str, k, 1, true) then return true end end
	return false
end

local function fire(rem, ...)
	if not rem then return end
	if rem:IsA("RemoteEvent") then pcall(rem.FireServer, rem, ...)
	elseif rem:IsA("RemoteFunction") then task.spawn(pcall, rem.InvokeServer, rem, ...) end
end

local function clickAt(cx, cy)
	pcall(function()
		vim:SendMouseButtonEvent(cx, cy, 0, true, game, 1)
		task.wait(0.02)
		vim:SendMouseButtonEvent(cx, cy, 0, false, game, 1)
	end)
end

local function clickCenter()
	local vp = ws.CurrentCamera and ws.CurrentCamera.ViewportSize or Vector2.new(640, 360)
	clickAt(math.floor(vp.X * 0.5), math.floor(vp.Y * 0.5))
end

local function findSafeTapPoint()
	local vp = ws.CurrentCamera and ws.CurrentCamera.ViewportSize or Vector2.new(640, 360)
	local pg = lp:FindFirstChildOfClass("PlayerGui")
	local pts = {
		{ math.floor(vp.X * 0.5), math.floor(vp.Y * 0.82) },
		{ math.floor(vp.X * 0.18), math.floor(vp.Y * 0.65) },
		{ math.floor(vp.X * 0.82), math.floor(vp.Y * 0.65) },
		{ math.floor(vp.X * 0.5), math.floor(vp.Y * 0.5) }
	}
	if pg and pg.GetGuiObjectsAtPosition then
		for _, pt in ipairs(pts) do
			local ok, objs = pcall(pg.GetGuiObjectsAtPosition, pg, pt[1], pt[2])
			local blocked = false
			if ok and type(objs) == "table" then
				for _, g in ipairs(objs) do
					if g:IsA("GuiButton") and g.Visible then blocked = true; break end
				end
			end
			if not blocked then return pt[1], pt[2] end
		end
	end
	return pts[1][1], pts[1][2]
end

local function getIslands(w)
	local out = {}
	for _, e in ipairs(EGG_CATALOG[w] or EGG_CATALOG["World 1"]) do table.insert(out, e[1]) end
	return out
end

local function getEggs(w, isl)
	local list = EGG_CATALOG[w] or EGG_CATALOG["World 1"]
	for _, e in ipairs(list) do if e[1] == isl then return e[2] end end
	return list[1] and list[1][2] or { "Basic" }
end

local function partOf(o)
	if o:IsA("BasePart") then return o
	elseif o:IsA("Model") then return o.PrimaryPart or o:FindFirstChildWhichIsA("BasePart", true)
	elseif o:IsA("Folder") then return o:FindFirstChildWhichIsA("BasePart", true) end
	return nil
end

local function clearCaches()
	eggCache.name, eggCache.part = nil, nil
	treasureCache.part, treasureCache.at = nil, 0
	worldCache.at, maxHatchCache.at = 0, 0
	lastTreasureTp, tapSeqTargets = nil, nil
	TapSimReborn.cachedPets = nil
end

local function findEggPart(eggName)
	if type(eggName) ~= "string" or eggName == "" then return nil end
	if eggCache.name == eggName and eggCache.part and eggCache.part.Parent then return eggCache.part end
	local low = string.lower(eggName)
	local alt = string.find(low, "egg", 1, true) and low or (low .. " egg")
	local fb, char = nil, lp.Character
	for _, o in ipairs(ws:GetDescendants()) do
		if not (char and o:IsDescendantOf(char)) then
			local nl = string.lower(o.Name)
			if nl == low or nl == alt then
				local p = partOf(o)
				if p then eggCache.name, eggCache.part = eggName, p; return p end
			elseif not fb and (string.find(nl, low, 1, true) or string.find(nl, alt, 1, true)) then
				fb = partOf(o)
			end
		end
	end
	if fb then eggCache.name, eggCache.part = eggName, fb end
	return fb
end

local function teleportToEgg(eggName)
	local part, root = findEggPart(eggName), getRoot()
	if not part or not root then return false end
	if (root.Position - part.Position).Magnitude > 10 then
		root.CFrame = part.CFrame * CFrame.new(0, 0, -5) + Vector3.new(0, 2, 0)
		task.wait(0.15)
	end
	return true
end

local function getCurrentWorld()
	if (os.clock() - worldCache.at) < 1 then return worldCache.val end
	local function setW(w) worldCache.val, worldCache.at = w, os.clock(); return w end

	for _, k in ipairs({ "CurrentWorld", "World", "ActiveWorld", "CurrentIsland", "Island", "Zone", "CurrentZone" }) do
		local v = lp:GetAttribute(k)
		if v == 2 or (type(v) == "string" and hasKw(v, W2_KEYS)) then return setW("World 2")
		elseif v == 1 or (type(v) == "string" and (string.find(string.lower(v), "world 1", 1, true) or string.find(string.lower(v), "spawn", 1, true))) then return setW("World 1") end
	end
	if lp:GetAttribute("InWorld2") == true or lp:GetAttribute("World2") == true then return setW("World 2") end

	for _, o in ipairs(lp:GetDescendants()) do
		if (o:IsA("StringValue") or o:IsA("IntValue") or o:IsA("NumberValue") or o:IsA("BoolValue")) and not o:FindFirstAncestorOfClass("PlayerGui") then
			local n = string.lower(o.Name)
			if n == "world" or n == "currentworld" or n == "island" or n == "currentisland" or n == "inworld2" then
				if o.Value == 2 or o.Value == true or (type(o.Value) == "string" and hasKw(o.Value, W2_KEYS)) then return setW("World 2")
				elseif o.Value == 1 or (type(o.Value) == "string" and string.find(string.lower(o.Value), "world 1", 1, true)) then return setW("World 1") end
			end
		end
	end

	local root = getRoot()
	if root then
		local pos, d1, d2 = root.Position, math.huge, math.huge
		for _, o in ipairs(ws:GetDescendants()) do
			if o:IsA("BasePart") or o:IsA("Model") then
				local nl = string.lower(o.Name)
				if nl == "basic" or nl == "spotted" or nl == "nimbus" or nl == "volcanic" then
					local p = partOf(o); if p then d1 = math.min(d1, (pos - p.Position).Magnitude) end
				elseif nl == "grove egg" or nl == "rift egg" or nl == "jurassic egg" or nl == "pirate egg" then
					local p = partOf(o); if p then d2 = math.min(d2, (pos - p.Position).Magnitude) end
				end
			end
		end
		if d2 < 1500 and d2 < d1 then return setW("World 2") end
	end
	return setW("World 1")
end

local function ownsPass(gpId)
	if type(gpId) ~= "number" or gpId <= 0 then return false end
	if gpOwnershipCache[gpId] ~= nil then return gpOwnershipCache[gpId] end
	local ok, owned = pcall(marketplace.UserOwnsGamePassAsync, marketplace, lp.UserId, gpId)
	gpOwnershipCache[gpId] = (ok and owned == true)
	return gpOwnershipCache[gpId]
end

local function getMaxHatchCount()
	if (os.clock() - maxHatchCache.at) < 2 then return maxHatchCache.val end
	local count = 3
	local octoKeys = { "octo", "eightegg", "8egg", "hatch8", "8x" }

	for name, val in pairs(lp:GetAttributes()) do
		local low = string.lower(name)
		if type(val) == "number" and val >= 8 and (string.find(low, "egg", 1, true) or string.find(low, "hatch", 1, true)) then
			count = 8
		elseif val == true and hasKw(low, octoKeys) then
			count = 8
		end
	end

	if count < 8 then
		for _, o in ipairs(lp:GetDescendants()) do
			if not o:FindFirstAncestorOfClass("PlayerGui") then
				local low = string.lower(o.Name)
				if (o:IsA("IntValue") or o:IsA("NumberValue")) and o.Value >= 8 and (string.find(low, "egg", 1, true) or string.find(low, "hatch", 1, true)) then
					count = 8; break
				elseif o:IsA("BoolValue") and o.Value == true and hasKw(low, octoKeys) then
					count = 8; break
				end
			end
		end
	end

	if count < 8 and getgc then
		local ok, list = pcall(getgc, true)
		if ok and type(list) == "table" then
			for _, obj in ipairs(list) do
				if typeof(obj) == "table" then
					pcall(function()
						for k, v in pairs(obj) do
							if type(k) == "string" then
								local kl = string.lower(k)
								if type(v) == "number" and v >= 8 and (kl == "maxeggs" or kl == "maxhatch" or kl == "egghatchcount" or kl == "hatchcount") then
									count = 8
								elseif v == true and hasKw(kl, octoKeys) then
									count = 8
								elseif type(v) == "number" and v > 10000 and hasKw(kl, octoKeys) and ownsPass(v) then
									count = 8
								end
							end
						end
					end)
					if count == 8 then break end
				end
			end
		end
	end

	if count < 8 then
		local pg = lp:FindFirstChildOfClass("PlayerGui")
		if pg then
			for _, g in ipairs(pg:GetDescendants()) do
				if (g:IsA("TextLabel") or g:IsA("TextButton")) and g.Visible then
					local t = string.lower(g.Text or "")
					local par = g.Parent
					local locked = par and (par:FindFirstChild("Lock", true) or par:FindFirstChild("Locked", true) or par:FindFirstChild("Robux", true))
					if not locked and (t == "8x" or t == "octo" or string.find(t, "hatch 8", 1, true) or string.find(t, "open 8", 1, true)) then
						count = 8; break
					end
				end
			end
		end
	end

	maxHatchCache.val, maxHatchCache.at = count, os.clock()
	return count
end

local function sendWebhook(title, desc)
	local url = TapSimReborn.cfg.whUrl
	if type(url) ~= "string" or #url < 10 then return end
	if not (string.find(url, "discord.com/api/webhooks", 1, true) or string.find(url, "discordapp.com/api/webhooks", 1, true)) then return end
	local req = request or (syn and syn.request) or http_request
	if not req then return end
	local user = TapSimReborn.cfg.hideUser and "Hidden" or lp.Name
	pcall(req, {
		Url = url, Method = "POST", Headers = { ["Content-Type"] = "application/json" },
		Body = http:JSONEncode({ embeds = {{ title = "PotentHub | " .. title, description = desc, color = 15617110, footer = { text = "Player: " .. user } }} })
	})
end

local function resolvePath(path)
	if type(path) ~= "string" or path == "" then return nil end
	local cur = repStorage
	for part in string.gmatch(path, "[^/]+") do cur = cur and cur:FindFirstChild(part) end
	return (cur and (cur:IsA("RemoteEvent") or cur:IsA("RemoteFunction"))) and cur or nil
end

local function getRemote(key)
	local rem = TapSimReborn.remotes[key]
	if rem and rem.Parent then return rem end
	rem = resolvePath(REMOTE_PATHS[key])
	if rem then TapSimReborn.remotes[key] = rem end
	return rem
end

local function classifyRemote(name)
	local n = string.lower(name)
	if n == "rebirthresult" then return nil end
	for _, rule in ipairs(REMOTE_RULES) do
		for _, kw in ipairs(rule[2]) do if string.find(n, kw, 1, true) then return rule[1] end end
	end
	return nil
end

local function scanRemotes()
	local r = {}
	for _, k in ipairs(REMOTE_KEYS) do r[k] = resolvePath(REMOTE_PATHS[k]) end
	for _, o in ipairs(repStorage:GetDescendants()) do
		if o:IsA("RemoteEvent") or o:IsA("RemoteFunction") then
			local k = classifyRemote(o.Name)
			if k and not r[k] then r[k] = o end
		end
	end
	if getgc then
		local ok, list = pcall(getgc, true)
		if ok and type(list) == "table" then
			for _, obj in ipairs(list) do
				if typeof(obj) == "table" then
					pcall(function()
						for k, v in pairs(obj) do
							if typeof(k) == "string" and typeof(v) == "Instance" and (v:IsA("RemoteEvent") or v:IsA("RemoteFunction")) then
								local rk = classifyRemote(k)
								if rk and not r[rk] then r[rk] = v end
							end
						end
					end)
				end
			end
		end
	end
	TapSimReborn.remotes = r
	local cnt = 0
	for _, k in ipairs(REMOTE_KEYS) do if r[k] then cnt = cnt + 1 end end
	TapSimReborn.remoteCount = cnt
end

local function inspectSeqTable(tbl, out)
	pcall(function()
		for k, v in pairs(tbl) do
			if type(k) == "string" and type(v) == "number" and v >= 0 and v < 1e9 and v == math.floor(v) then
				local kl = string.lower(k)
				if string.find(kl, "seq", 1, true) or string.find(kl, "tap", 1, true) or string.find(kl, "click", 1, true) then
					if v > TapSimReborn.tapSeq then TapSimReborn.tapSeq = v; TapSimReborn.tapSeqSynced = true end
					table.insert(out, { kind = "field", tbl = tbl, key = k })
				end
			end
		end
	end)
end

local function collectSeqUpvals(fn, depth, vis, out)
	if vis[fn] or depth > 3 or not (debug and debug.getupvalues) then return end
	vis[fn] = true
	local ok, ups = pcall(debug.getupvalues, fn)
	if not ok or type(ups) ~= "table" then return end
	for idx, val in pairs(ups) do
		if type(val) == "number" and val >= 0 and val < 1e9 and val == math.floor(val) then
			if val > TapSimReborn.tapSeq then TapSimReborn.tapSeq = val; TapSimReborn.tapSeqSynced = true end
			table.insert(out, { kind = "upval", fn = fn, idx = idx })
		elseif type(val) == "table" then
			inspectSeqTable(val, out)
		elseif type(val) == "function" and islclosure and islclosure(val) then
			collectSeqUpvals(val, depth + 1, vis, out)
		end
	end
end

local function findTapSeqTargets()
	if tapSeqTargets then return tapSeqTargets end
	tapSeqTargets = {}
	if not getgc or not (debug and debug.getconstants) then return tapSeqTargets end
	local isExec = isexecutorclosure or is_synapse_function or is_protosmasher_closure
	local ok, list = pcall(getgc, false)
	if not ok or type(list) ~= "table" then return tapSeqTargets end
	local vis = {}
	for _, fn in ipairs(list) do
		if type(fn) == "function" and islclosure and islclosure(fn) and not (isExec and isExec(fn)) then
			local okC, consts = pcall(debug.getconstants, fn)
			if okC and type(consts) == "table" then
				for _, c in pairs(consts) do
					if c == "ClientSequence" or c == "TapRequested" then collectSeqUpvals(fn, 0, vis, tapSeqTargets); break end
				end
			end
		end
	end
	return tapSeqTargets
end

local function pushTapSeq(seq)
	for _, t in ipairs(findTapSeqTargets()) do
		if t.kind == "upval" and debug and debug.setupvalue then pcall(debug.setupvalue, t.fn, t.idx, seq)
		elseif t.kind == "field" then pcall(rawset, t.tbl, t.key, seq) end
	end
end

local function installTapGuard()
	if shared._PotentTapGuardInstalled or not (hookmetamethod and getnamecallmethod and checkcaller) then return end
	local ok, orig = pcall(function()
		local origNc
		origNc = hookmetamethod(game, "__namecall", function(self, ...)
			local act = shared.TapSimReborn
			if act and act.running and not checkcaller() and getnamecallmethod() == "FireServer" then
				local rem = act.remotes and act.remotes.tap
				if rem and self == rem then
					local arg1 = ...
					if type(arg1) == "table" and type(arg1.ClientSequence) == "number" then
						if arg1.ClientSequence <= act.tapSeq then
							act.tapSeq = act.tapSeq + 1
							arg1.ClientSequence = act.tapSeq
						else
							act.tapSeq = arg1.ClientSequence
						end
						act.tapSeqSynced = true
					end
				end
			end
			return origNc(self, ...)
		end)
		return origNc
	end)
	if ok and orig then shared._PotentTapGuardInstalled = true end
end

local function doTap()
	local rem = getRemote("tap")
	if not rem then clickAt(findSafeTapPoint()); TapSimReborn.stats.taps = TapSimReborn.stats.taps + 1; return end
	findTapSeqTargets()
	if not TapSimReborn.tapSeqSynced and (os.clock() - TapSimReborn.lastSyncClick) > 0.35 then
		TapSimReborn.lastSyncClick = os.clock()
		clickAt(findSafeTapPoint())
		TapSimReborn.stats.taps = TapSimReborn.stats.taps + 1
		return
	end
	local seq = TapSimReborn.tapSeq + 1
	TapSimReborn.tapSeq = seq
	pushTapSeq(seq)
	fire(rem, { ClientSequence = seq, Auto = false, Source = "screen" })
	TapSimReborn.stats.taps = TapSimReborn.stats.taps + 1
end

local function doRebirth()
	local targetW = TapSimReborn.cfg.rebirthWorld
	if getCurrentWorld() ~= targetW then return end
	local rem = getRemote("rebirth")
	if not rem then return end
	local list = (targetW == "World 2") and REBIRTH_W2 or REBIRTH_W1
	local idx = 1
	for i, v in ipairs(list) do if v == TapSimReborn.cfg.rebirthAmt then idx = i; break end end
	fire(rem, { Index = idx })
	TapSimReborn.stats.rebirths = TapSimReborn.stats.rebirths + 1
end

local function doHatch()
	if TapSimReborn.cfg.egg == "" then return end
	teleportToEgg(TapSimReborn.cfg.egg)
	local rem = getRemote("hatch")
	if not rem then return end
	local countVal = (TapSimReborn.cfg.hatchMode == "Max") and getMaxHatchCount() or 1
	local seq = TapSimReborn.hatchSeq
	TapSimReborn.hatchSeq = seq + 1
	fire(rem, { Egg = TapSimReborn.cfg.egg, Auto = false, Count = countVal, Seq = seq })
	TapSimReborn.stats.eggs = TapSimReborn.stats.eggs + countVal
end

local function doEquipBest()
	local rem = getRemote("equip")
	if not rem then return end
	fire(rem, { Action = "EquipBest", Mode = EQUIP_MAP[TapSimReborn.cfg.equipMode] or "Clicks" })
	local st = TapSimReborn.equipState
	st.needsEquip, st.lastMode, st.lastEggs, st.lastCrafts = false, TapSimReborn.cfg.equipMode, TapSimReborn.stats.eggs, TapSimReborn.stats.crafts
end

local function onAutoEquipToggled(on)
	TapSimReborn.equipState.needsEquip = on
	if on then doEquipBest() end
end

-- ============================================================================
-- DETEKSI INVENTORY LIVE MILIK LOCALPLAYER (UNIVERSAL SEMUA PLAYER)
-- ============================================================================
local function isPetDictionary(tbl)
	if type(tbl) ~= "table" then return false end
	for k, v in pairs(tbl) do
		if type(k) == "string"
			and k:match("^%x+%-%x+%-%x+%-%x+%-%x+$")
			and type(v) == "table"
			and rawget(v, "Id") == k
			and rawget(v, "Name") ~= nil then
			return true
		end
	end
	return false
end

local function findInNestedTable(root, depth)
	if type(root) ~= "table" or depth > 4 then return nil end
	if isPetDictionary(root) then return root end
	for _, v in pairs(root) do
		if type(v) == "table" then
			local found = findInNestedTable(v, depth + 1)
			if found then return found end
		end
	end
	return nil
end

local function getMyPetsTable()
	if TapSimReborn.cachedPets and type(TapSimReborn.cachedPets) == "table" then
		return TapSimReborn.cachedPets
	end

	local controllers = repStorage:FindFirstChild("Controllers")

	-- Jalur 1: DataController -> Replica.Data
	local dataMod = controllers
		and controllers:FindFirstChild("Core")
		and controllers.Core:FindFirstChild("DataController")

	if dataMod then
		local ok, dataCtrl = pcall(require, dataMod)
		if ok and type(dataCtrl) == "table" and type(dataCtrl.GetReplica) == "function" then
			local rOk, replica = pcall(dataCtrl.GetReplica, dataCtrl)
			if rOk and type(replica) == "table" and type(replica.Data) == "table" then
				local found = findInNestedTable(replica.Data, 1)
				if found then
					TapSimReborn.cachedPets = found
					return TapSimReborn.cachedPets
				end
			end
		end
	end

	-- Jalur 2: Cocokkan UUID aktif milik LocalPlayer dari InventoryController (aman rawget)
	local invMod = controllers
		and controllers:FindFirstChild("Pets")
		and controllers.Pets:FindFirstChild("InventoryController")

	if invMod and debug and debug.getupvalues and getgc then
		local ok, inv = pcall(require, invMod)
		local sampleUUID = nil
		if ok and type(inv) == "table" and type(inv.Start) == "function" then
			for _, up in pairs(debug.getupvalues(inv.Start)) do
				if type(up) == "table" then
					for k, v in pairs(up) do
						if type(k) == "string" and k:match("^%x+%-%x+%-%x+%-%x+%-%x+$") and v == true then
							sampleUUID = k
							break
						end
					end
				end
				if sampleUUID then break end
			end
		end

		if sampleUUID then
			local okGc, list = pcall(getgc, true)
			if okGc and type(list) == "table" then
				for _, obj in ipairs(list) do
					if type(obj) == "table" then
						local entry = rawget(obj, sampleUUID)
						if type(entry) == "table" and rawget(entry, "Id") == sampleUUID then
							TapSimReborn.cachedPets = obj
							return TapSimReborn.cachedPets
						end
					end
				end
			end
		end
	end

	return nil
end

-- ============================================================================
-- LOGIKA FILTER RARITY, VARIAN & MUTATED (AUTO LOCK & AUTO DELETE)
-- ============================================================================
local function normalizeRarity(rawRarity)
	local r = tostring(rawRarity or "Common")
	return KNOWN_RARITY_SET[r] and r or "Other"
end

local function normalizeTier(rawTier)
	local t = tostring(rawTier or "Normal")
	if t == "Gold" or t == "Golden" then
		return "Golden"
	elseif t == "Diamond" then
		return "Diamond"
	elseif t == "Rainbow" then
		return "Rainbow"
	elseif t == "Normal" then
		return "Normal"
	end
	return t
end

local function isPetMutated(pet)
	local mut = rawget(pet, "Mutation")
	if mut ~= nil then
		local mutStr = tostring(mut)
		if mutStr ~= "" and mutStr ~= "None" and mutStr ~= "Normal" and mutStr ~= "false" then
			return true
		end
	end
	local tier = normalizeTier(rawget(pet, "Tier"))
	return (tier ~= "Normal" and tier ~= "Golden" and tier ~= "Diamond" and tier ~= "Rainbow")
end

local function matchesAutoLockFilter(pet)
	if type(pet) ~= "table" then return false end
	local pm = TapSimReborn.petManager
	local rarity = normalizeRarity(rawget(pet, "Rarity"))
	local tier = normalizeTier(rawget(pet, "Tier"))
	local mutated = isPetMutated(pet)

	if pm.autoLock.rarities[rarity] then
		return true
	end
	if mutated and pm.autoLock.variants["All Mutated"] then
		return true
	end
	if tier ~= "Normal" and pm.autoLock.variants[tier] then
		return true
	end
	return false
end

local function shouldLockPet(pet)
	if type(pet) ~= "table" then return false end
	if rawget(pet, "Locked") == true then return false end
	return matchesAutoLockFilter(pet)
end

local function shouldDeletePet(pet)
	if type(pet) ~= "table" then return false end
	local pm = TapSimReborn.petManager

	-- Proteksi mutlak
	if rawget(pet, "Equip") == true then return false end
	if rawget(pet, "Locked") == true then return false end
	if pm.autoLock.enabled and matchesAutoLockFilter(pet) then
		return false
	end

	if pm.autoDelete.protectEnchanted then
		if rawget(pet, "Enchant") ~= nil or rawget(pet, "Enchant2") ~= nil then
			return false
		end
	end

	local rarity = normalizeRarity(rawget(pet, "Rarity"))
	if not pm.autoDelete.rarities[rarity] then
		return false
	end

	if isPetMutated(pet) then
		return pm.autoDelete.variants["All Mutated"] == true
	end

	local tier = normalizeTier(rawget(pet, "Tier"))
	return pm.autoDelete.variants[tier] == true
end

local function firePetBatch(ids, actionName)
	local rem = getRemote("equip")
	if not rem then return end
	local pm = TapSimReborn.petManager
	for i = 1, #ids, pm.batchSize do
		local batchIds = {}
		for j = i, math.min(i + pm.batchSize - 1, #ids) do
			table.insert(batchIds, ids[j])
		end
		if #batchIds > 0 then
			fire(rem, {
				PetIds = batchIds,
				Action = actionName,
				Batch = 1
			})
			task.wait(0.25)
		end
	end
end

local function runAutoLockStep(forceManual)
	local pm = TapSimReborn.petManager
	if not forceManual and not pm.autoLock.enabled then return 0 end
	local pets = getMyPetsTable()
	if not pets then return 0 end

	local toLock = {}
	for uuid, petData in pairs(pets) do
		if type(uuid) == "string" and shouldLockPet(petData) then
			table.insert(toLock, uuid)
		end
	end

	if #toLock > 0 then
		pm.statusText = "Locking (" .. tostring(#toLock) .. ")..."
		local sampleId = toLock[1]
		firePetBatch(toLock, pm.lockAction)

		task.wait(0.35)
		local checkPet = rawget(pets, sampleId)
		if type(checkPet) == "table" and rawget(checkPet, "Locked") ~= true then
			pm.lockFailStreak = pm.lockFailStreak + 1
			if pm.lockFailStreak >= 2 and pm.lockAction == "Lock" then
				pm.lockAction = "ToggleLock"
				pm.lockFailStreak = 0
			end
		else
			pm.lockFailStreak = 0
		end
	end

	return #toLock
end

local function runAutoDeleteStep(forceManual)
	local pm = TapSimReborn.petManager
	if not forceManual and not pm.autoDelete.enabled then return 0 end
	local pets = getMyPetsTable()
	if not pets then return 0 end

	local toDelete = {}
	for uuid, petData in pairs(pets) do
		if type(uuid) == "string" and shouldDeletePet(petData) then
			table.insert(toDelete, uuid)
		end
	end

	if #toDelete > 0 then
		pm.statusText = "Deleting (" .. tostring(#toDelete) .. ")..."
		firePetBatch(toDelete, "Delete")
	end

	return #toDelete
end

local function scanPets()
	local myPets = getMyPetsTable()
	if myPets then
		local out = {}
		for uuid, p in pairs(myPets) do
			if type(uuid) == "string" and type(p) == "table" then
				table.insert(out, {
					name = tostring(rawget(p, "Name") or rawget(p, "Nickname") or uuid),
					tier = rawget(p, "Tier") or "Normal",
					rarity = tostring(rawget(p, "Rarity") or "Common"),
					uid = uuid,
					locked = rawget(p, "Locked") == true,
					equipped = rawget(p, "Equip") == true,
					mutated = isPetMutated(p)
				})
			end
		end
		return out
	end

	local out, seen = {}, {}
	if not getgc then return out end
	local ok, list = pcall(getgc, true)
	if not ok or type(list) ~= "table" then return out end
	for _, it in ipairs(list) do
		if typeof(it) == "table" then
			local okP, name, tier, rarity, uid, locked, equipped, mutated = pcall(function()
				return rawget(it, "Name") or rawget(it, "PetName") or rawget(it, "Id"),
					rawget(it, "Tier") or rawget(it, "Type") or "Normal",
					rawget(it, "Rarity") or rawget(it, "PetRarity") or "Common",
					rawget(it, "Id") or rawget(it, "UID") or rawget(it, "UUID"),
					rawget(it, "Locked") or rawget(it, "IsLocked"),
					rawget(it, "Equip") or rawget(it, "Equipped"),
					rawget(it, "Mutation") or rawget(it, "Mutated")
			end)
			if okP and typeof(name) == "string" and uid and not seen[uid] then
				seen[uid] = true
				table.insert(out, {
					name = name, tier = tier, rarity = tostring(rarity),
					uid = uid, locked = locked == true, equipped = equipped == true,
					mutated = (mutated ~= nil and mutated ~= false and mutated ~= "" and mutated ~= "None")
				})
			end
		end
	end
	return out
end

local function isNormalTier(t)
	return t == nil or t == "Normal" or t == "Basic" or t == 1 or t == 0
end

local function craftPets(target, pets)
	if not TapSimReborn.remotes.craft then return end
	pets = pets or scanPets()
	local need, buckets = math.max(1, tonumber(TapSimReborn.cfg.copies) or 5), {}
	for _, p in ipairs(pets) do
		if not p.locked then
			local t = p.tier
			local okT = (target == "Gold" and isNormalTier(t))
				or (target == "Diamond" and (t == "Gold" or t == "Golden" or t == 2))
				or (target == "Rainbow" and (t == "Diamond" or t == 3))
			if okT then
				local k = p.name .. "_" .. tostring(t)
				buckets[k] = buckets[k] or {}
				table.insert(buckets[k], p.uid)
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
	if treasureCache.part and treasureCache.part.Parent and (os.clock() - treasureCache.at) < 3 then return treasureCache.part end
	local char = lp.Character
	for _, o in ipairs(ws:GetDescendants()) do
		if o.Name ~= MARKER_NAME and not (char and o:IsDescendantOf(char)) then
			local n = string.lower(o.Name)
			if string.find(n, "treasure", 1, true) or string.find(n, "digspot", 1, true) or string.find(n, "buried", 1, true) or string.find(n, "thanksgiving", 1, true) or string.find(n, "xmark", 1, true) then
				local p = (o:IsA("BasePart") and o.Transparency < 1) and o or (o:IsA("Model") and partOf(o))
				if p then treasureCache.part, treasureCache.at = p, os.clock(); return p end
			end
			if (o:IsA("ProximityPrompt") or o:IsA("ClickDetector")) and o.Parent and o.Parent:IsA("BasePart") then
				local pn = string.lower(o.Parent.Name)
				local an = o:IsA("ProximityPrompt") and string.lower(o.ActionText .. o.ObjectText) or ""
				if hasKw(pn, DIG_KEYS) or hasKw(an, DIG_KEYS) then
					treasureCache.part, treasureCache.at = o.Parent, os.clock()
					return o.Parent
				end
			end
		end
	end
	for _, box in ipairs({ lp.Character, lp:FindFirstChildOfClass("Backpack") }) do
		if box then
			for _, tool in ipairs(box:GetChildren()) do
				if tool:IsA("Tool") and string.find(string.lower(tool.Name), "map", 1, true) then
					local pos = tool:GetAttribute("TargetPosition") or tool:GetAttribute("Position") or tool:GetAttribute("Location")
					if typeof(pos) == "Vector3" then
						if not markerPart or not markerPart.Parent then
							markerPart = mk("Part", { Name = MARKER_NAME, Anchored = true, CanCollide = false, CanQuery = false, Transparency = 1 }, ws)
						end
						markerPart.CFrame = CFrame.new(pos)
						return markerPart
					end
				end
			end
		end
	end
	return nil
end

local function teleportToTreasure()
	local t, r = findTreasure(), getRoot()
	if not t or not r then return nil end
	if (r.Position - t.Position).Magnitude > 8 then
		r.CFrame = t.CFrame + Vector3.new(0, 3, 0)
		if lastTreasureTp ~= t then lastTreasureTp = t; TapSimReborn.stats.treasures = TapSimReborn.stats.treasures + 1 end
		task.wait(0.2)
	end
	return t
end

local function runDig()
	if TapSimReborn.remotes.dig then fire(TapSimReborn.remotes.dig); fire(TapSimReborn.remotes.dig, "Dig") end
	local root = getRoot()
	if root then
		local params = OverlapParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { lp.Character }
		local ok, parts = pcall(ws.GetPartBoundsInRadius, ws, root.Position, 25, params)
		if ok and type(parts) == "table" then
			for _, part in ipairs(parts) do
				for _, d in ipairs(part:GetChildren()) do
					if d:IsA("ProximityPrompt") and d.Enabled and fireproximityprompt and (hasKw(part.Name, DIG_KEYS) or hasKw(d.ActionText, DIG_KEYS) or hasKw(d.ObjectText, DIG_KEYS)) then
						pcall(fireproximityprompt, d)
					elseif d:IsA("ClickDetector") and fireclickdetector and hasKw(part.Name, DIG_KEYS) then
						pcall(fireclickdetector, d)
					end
				end
			end
		end
	end
	local pg = lp:FindFirstChildOfClass("PlayerGui")
	if not pg then return end
	for _, g in ipairs(pg:GetChildren()) do
		if g:IsA("ScreenGui") and g.Enabled and hasKw(g.Name, { "dig", "treasure", "minigame", "excavat" }) then
			local cur, zone = nil, nil
			for _, el in ipairs(g:GetDescendants()) do
				if el:IsA("GuiObject") and el.Visible then
					local en = string.lower(el.Name)
					if hasKw(en, { "cursor", "pointer", "indicator", "needle" }) then cur = el
					elseif hasKw(en, { "target", "zone", "green", "sweet", "hit" }) then zone = el
					elseif el:IsA("GuiButton") and hasKw(en, { "dig", "tap" }) and firesignal then
						pcall(firesignal, el.Activated); pcall(firesignal, el.MouseButton1Click)
					end
				end
			end
			local okClick = true
			if cur and zone then
				local cp, cs, zp, zs = cur.AbsolutePosition, cur.AbsoluteSize, zone.AbsolutePosition, zone.AbsoluteSize
				okClick = (cp.X + cs.X >= zp.X) and (cp.X <= zp.X + zs.X) and (cp.Y + cs.Y >= zp.Y) and (cp.Y <= zp.Y + zs.Y)
			end
			if okClick then clickCenter() end
		end
	end
end

local STAT_KEYS = { "rebirth", "coin", "gem", "tap", "click", "egg", "diamond", "token", "cash", "money", "ticket" }
local STAT_IGNORE = { expready = true, totemrebirthboost = true, clanluckbonus = true, clansecretluckbonus = true, ts2eggsopened = true }
local STAT_PRIO = { "click", "tap", "coin", "gem", "diamond", "rebirth", "egg" }
local SUFFIX = { "", "K", "M", "B", "T", "QD", "QN", "SX", "SP", "OC", "NO", "DC" }
local statEntries, statIds, statBase = {}, {}, {}

local function fmtNum(n)
	if type(n) ~= "number" then return tostring(n) end
	if n ~= n then return "NaN" end
	if math.abs(n) < 1000 then return (n == math.floor(n)) and string.format("%d", n) or string.format("%.2f", n) end
	local i, v = 1, n
	while math.abs(v) >= 1000 and i < #SUFFIX do v = v / 1000; i = i + 1 end
	return string.format("%.2f%s", v, SUFFIX[i])
end

local function addStat(id, label, getter)
	local low = string.lower(label or "")
	if low == "" or STAT_IGNORE[low] or string.sub(low, 1, 4) == "exp_" or statIds[id] or #statEntries >= 30 then return end
	statIds[id] = true
	table.insert(statEntries, { id = id, label = label, get = getter })
end

local function isVal(o) return o:IsA("IntValue") or o:IsA("NumberValue") or o:IsA("StringValue") or o:IsA("BoolValue") end

local function discoverStats()
	statEntries, statIds = {}, {}
	local ls = lp:FindFirstChild("leaderstats")
	if ls then
		for _, o in ipairs(ls:GetChildren()) do
			if isVal(o) then addStat(o:GetFullName(), o.Name, function() return o.Value end) end
		end
	end
	for k, v in pairs(lp:GetAttributes()) do
		if (type(v) == "number" or type(v) == "string" or type(v) == "boolean") and hasKw(k, STAT_KEYS) then
			addStat("attr:" .. k, k, function() return lp:GetAttribute(k) end)
		end
	end
	for _, o in ipairs(lp:GetDescendants()) do
		if isVal(o) and not o:FindFirstAncestorOfClass("PlayerGui") and not o:FindFirstAncestorOfClass("Backpack") and hasKw(o.Name, STAT_KEYS) then
			local par = o.Parent
			local lbl = (par and par ~= lp and string.lower(par.Name) ~= "leaderstats") and (o.Name .. " (" .. par.Name .. ")") or o.Name
			addStat(o:GetFullName(), lbl, function() return o.Value end)
		end
	end
	if #statEntries == 0 then
		local pg = lp:FindFirstChildOfClass("PlayerGui")
		if pg then
			for _, g in ipairs(pg:GetDescendants()) do
				if g:IsA("TextLabel") and g.Visible and not g:FindFirstAncestor(GUI_NAME) then
					local par = g.Parent
					local ctx = string.lower(g.Name .. " " .. (par and par.Name or ""))
					if hasKw(ctx, { "click", "tap", "coin", "gem", "diamond", "rebirth", "egg" }) and string.match(g.Text or "", "%d") then
						local lbl = (par and par.Name ~= "Frame" and par.Name ~= "Holder") and par.Name or g.Name
						addStat("hud:" .. g:GetFullName(), lbl, function() return g.Text end)
					end
				end
			end
		end
	end
	return #statEntries
end

local function deepScanGC()
	if not getgc then return 0 end
	local ok, list = pcall(getgc, true)
	if not ok or type(list) ~= "table" then return 0 end
	local kept = {}
	statIds = {}
	for _, e in ipairs(statEntries) do
		if string.sub(e.id, 1, 3) ~= "gc:" then table.insert(kept, e); statIds[e.id] = true end
	end
	statEntries = kept
	local per, added = {}, 0
	local keys = { "Clicks", "TotalClicks", "Taps", "TotalTaps", "Coins", "Gems", "Diamonds", "Rebirths", "TotalRebirths", "Eggs", "EggsHatched", "TotalEggs", "Tokens", "Tickets" }
	for _, obj in ipairs(list) do
		if typeof(obj) == "table" then
			for _, key in ipairs(keys) do
				local okv, v = pcall(function() return rawget(obj, key) end)
				if okv and (type(v) == "number" or (type(v) == "string" and string.match(v, "^%d"))) and (per[key] or 0) < 2 then
					per[key] = (per[key] or 0) + 1
					local lbl = (per[key] == 1) and key or (key .. " #" .. per[key])
					addStat("gc:" .. lbl, lbl, function() return rawget(obj, key) end)
					added = added + 1
				end
			end
		end
	end
	return added
end

local function getStatText(limit, sep)
	local rows = {}
	for _, e in ipairs(statEntries) do
		local ok, v = pcall(e.get)
		if ok and v ~= nil then
			local text = fmtNum(v)
			if type(v) == "number" then
				if statBase[e.id] == nil then statBase[e.id] = v end
				local d = v - statBase[e.id]
				if d ~= 0 then text = text .. " (" .. (d > 0 and "+" or "-") .. fmtNum(math.abs(d)) .. ")" end
			end
			local sc = 9
			local l = string.lower(e.label)
			for i, k in ipairs(STAT_PRIO) do if string.find(l, k, 1, true) then sc = i; break end end
			table.insert(rows, { sc = sc, label = e.label, text = text })
		end
	end
	if #rows == 0 then return "Stat belum ditemukan.\nTekan Rescan Stats atau Deep Scan (GC)." end
	table.sort(rows, function(a, b) return (a.sc ~= b.sc) and (a.sc < b.sc) or (a.label < b.label) end)
	local out = {}
	for i, r in ipairs(rows) do
		if limit and i > limit then break end
		table.insert(out, r.label .. ": " .. r.text)
	end
	return table.concat(out, sep or "\n")
end

local function startLoops()
	loop(function() while TapSimReborn.running do if TapSimReborn.cfg.autoTap then doTap() end; task.wait(0.12) end end)
	loop(function() while TapSimReborn.running do if TapSimReborn.cfg.autoRebirth then doRebirth() end; task.wait(math.max(0.1, tonumber(TapSimReborn.cfg.rebirthDelay) or 0.5)) end end)
	loop(function() while TapSimReborn.running do if TapSimReborn.cfg.autoHatch then doHatch() end; task.wait(0.25) end end)
	loop(function()
		while TapSimReborn.running do
			local cfg, st, pm = TapSimReborn.cfg, TapSimReborn.equipState, TapSimReborn.petManager
			if cfg.autoEquip and (st.needsEquip or st.lastMode ~= cfg.equipMode or TapSimReborn.stats.eggs > st.lastEggs or TapSimReborn.stats.crafts > st.lastCrafts) then
				doEquipBest()
			end
			if pm.autoLock.enabled or pm.autoDelete.enabled then
				pm.statusText = "Idle"
				pcall(runAutoLockStep, false)
				pcall(runAutoDeleteStep, false)
			else
				pm.statusText = "Idle"
			end
			if cfg.autoGold or cfg.autoDiamond or cfg.autoRainbow then
				local pets = scanPets()
				if cfg.autoGold then craftPets("Gold", pets) end
				if cfg.autoDiamond then craftPets("Diamond", pets) end
				if cfg.autoRainbow then craftPets("Rainbow", pets) end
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
						if it:IsA("Tool") and string.find(string.lower(it.Name), "map", 1, true) then it.Parent = ch; break end
					end
				end
				local t = teleportToTreasure()
				if t then fire(TapSimReborn.remotes.treasure, t); runDig() end
			end
			if TapSimReborn.cfg.autoDig then runDig() end
			task.wait(0.35)
		end
	end)
	loop(function()
		while TapSimReborn.running do
			local cfg, rU, rR = TapSimReborn.cfg, TapSimReborn.remotes.upgrade, TapSimReborn.remotes.reward
			if cfg.autoSkill then fire(rU, "SkillTree") end
			if cfg.autoGem then fire(rU, "GemUpgrade") end
			if cfg.autoZone then fire(rU, "UnlockZone") end
			if cfg.autoQuest then fire(rR, "Quests") end
			if cfg.autoOffline then fire(rR, "Offline") end
			if cfg.autoGift then fire(rR, "Gifts") end
			task.wait(2)
		end
	end)
	loop(function()
		while TapSimReborn.running do
			task.wait(math.max(5, tonumber(TapSimReborn.cfg.whMin) or 30) * 60)
			if TapSimReborn.running and TapSimReborn.cfg.whOn then
				local s = TapSimReborn.stats
				sendWebhook("Live Stats", string.format("Taps: %d | Eggs: %d | Crafts: %d | Treasures: %d | Rebirths: %d\n%s", s.taps, s.eggs, s.crafts, s.treasures, s.rebirths, getStatText(8, " | ")))
			end
		end
	end)
end

local function drag(handle, target, onTap)
	local on, sp, tp, moved = false, nil, nil, false
	track(handle.InputBegan:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
			on, sp, tp, moved = true, i.Position, target.Position, false
		end
	end))
	track(uis.InputChanged:Connect(function(i)
		if on and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
			local d = i.Position - sp
			if math.abs(d.X) > 8 or math.abs(d.Y) > 8 then moved = true end
			target.Position = UDim2.new(tp.X.Scale, tp.X.Offset + d.X, tp.Y.Scale, tp.Y.Offset + d.Y)
		end
	end))
	track(uis.InputEnded:Connect(function(i)
		if on and (i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch) then
			on = false
			if not moved and onTap then onTap() end
		end
	end))
end

local function buildUI()
	local okHui, hui = pcall(function() return gethui and gethui() end)
	local pg = (okHui and hui) or coreGui
	if pg:FindFirstChild(GUI_NAME) then pg[GUI_NAME]:Destroy() end

	gui = mk("ScreenGui", { Name = GUI_NAME, ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, pg)
	local uiScale = mk("UIScale", {}, gui)
	local function updateScale()
		local vp = ws.CurrentCamera and ws.CurrentCamera.ViewportSize
		uiScale.Scale = (vp and vp.Y > 0 and vp.Y < 375) and math.clamp(vp.Y / 375, 0.78, 1) or 1
	end
	updateScale()
	if ws.CurrentCamera then track(ws.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(updateScale)) end

	local root = mk("Frame", { Size = UDim2.new(0, 620, 0, 302), Position = UDim2.new(0.5, -310, 0, 48), BackgroundTransparency = 1 }, gui)
	local topPill = uiStroke(uiRound(mk("Frame", { Size = UDim2.new(1, 0, 0, 32), BackgroundColor3 = C.top }, root), 16), C.brd, 1)

	-- Kapsul Minimize Melayang (Avatar + Ping ms + FPS)
	local miniPill = uiStroke(uiRound(mk("TextButton", {
		Size = UDim2.new(0, 232, 0, 42), Position = UDim2.new(0.5, -116, 0, 10),
		BackgroundColor3 = Color3.fromRGB(22, 13, 16), Text = "", AutoButtonColor = false, Visible = false
	}, gui), 21), C.acc, 1.5)

	local mAv = uiRound(mk("Frame", { Size = UDim2.new(0, 30, 0, 30), Position = UDim2.new(0, 7, 0.5, -15), BackgroundColor3 = C.acc }, miniPill), 15)
	uiRound(mk("ImageLabel", { Size = UDim2.new(1, -2, 1, -2), Position = UDim2.new(0, 1, 0, 1), BackgroundColor3 = C.card, ScaleType = Enum.ScaleType.Crop, Image = TapSimReborn.cfg.animeImg }, mAv), 14)
	mk("Frame", { Size = UDim2.new(0, 1, 0, 20), Position = UDim2.new(0, 45, 0.5, -10), BackgroundColor3 = C.brd, BorderSizePixel = 0 }, miniPill)

	local b1 = uiRound(mk("Frame", { Size = UDim2.new(0, 3, 0, 6), Position = UDim2.new(0, 54, 0.5, 1), BackgroundColor3 = C.amb }, miniPill), 1)
	local b2 = uiRound(mk("Frame", { Size = UDim2.new(0, 3, 0, 10), Position = UDim2.new(0, 59, 0.5, -3), BackgroundColor3 = C.amb }, miniPill), 1)
	local b3 = uiRound(mk("Frame", { Size = UDim2.new(0, 3, 0, 14), Position = UDim2.new(0, 64, 0.5, -7), BackgroundColor3 = Color3.fromRGB(95, 72, 42) }, miniPill), 1)
	local pingLbl = mk("TextLabel", { Size = UDim2.new(0, 64, 1, 0), Position = UDim2.new(0, 73, 0, 0), BackgroundTransparency = 1, Font = Enum.Font.GothamBold, Text = "0ms", TextColor3 = C.txt, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left }, miniPill)
	mk("Frame", { Size = UDim2.new(0, 1, 0, 20), Position = UDim2.new(0, 142, 0.5, -10), BackgroundColor3 = C.brd, BorderSizePixel = 0 }, miniPill)
	local fpsLbl = mk("TextLabel", { Size = UDim2.new(0, 74, 1, 0), Position = UDim2.new(0, 151, 0, 0), BackgroundTransparency = 1, Font = Enum.Font.GothamBold, Text = "60 FPS", TextColor3 = C.txt, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left }, miniPill)

	local function setMinimized(state)
		TapSimReborn.minimized = state
		root.Visible = not state
		miniPill.Visible = state
	end
	drag(miniPill, miniPill, function() setMinimized(false) end)

	local frames = 0
	track(runService.RenderStepped:Connect(function() frames = frames + 1 end))
	loop(function()
		local lastT = os.clock()
		while TapSimReborn.running do
			task.wait(0.5)
			local now = os.clock()
			local fps = math.max(1, math.floor((frames / math.max(0.05, now - lastT)) + 0.5))
			frames, lastT = 0, now
			local ping = 0
			pcall(function() ping = math.floor(statsService.Network.ServerStatsItem["Data Ping"]:GetValue()) end)
			if ping <= 0 then pcall(function() ping = math.floor(lp:GetNetworkPing() * 1000) end) end
			if pingLbl.Parent then pingLbl.Text = tostring(ping) .. "ms" end
			if fpsLbl.Parent then fpsLbl.Text = tostring(fps) .. " FPS" end
			local col = (ping < 110) and C.grn or ((ping < 220) and C.amb or C.acc)
			b1.BackgroundColor3, b2.BackgroundColor3 = col, col
			b3.BackgroundColor3 = (ping < 110) and col or Color3.fromRGB(95, 72, 42)
		end
	end)

	local tabScroll = mk("ScrollingFrame", { Size = UDim2.new(1, -20, 1, 0), Position = UDim2.new(0, 10, 0, 0), BackgroundTransparency = 1, ScrollBarThickness = 0, CanvasSize = UDim2.new(0, 690, 0, 0) }, topPill)
	mk("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 5) }, tabScroll)

	local win = uiStroke(uiRound(mk("Frame", { Size = UDim2.new(1, 0, 0, 264), Position = UDim2.new(0, 0, 0, 38), BackgroundColor3 = C.bg, ClipsDescendants = true }, root), 12), C.brd, 1)

	local banner = mk("Frame", { Size = UDim2.new(0, 145, 1, 0), BackgroundColor3 = Color3.fromRGB(36, 14, 20), ClipsDescendants = true }, win)
	mk("ImageLabel", { Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Crop, Image = TapSimReborn.cfg.animeImg }, banner)
	local bShade = mk("Frame", { Size = UDim2.new(1, 0, 1, 0), BackgroundColor3 = Color3.fromRGB(16, 8, 12) }, banner)
	mk("UIGradient", { Rotation = 90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.72), NumberSequenceKeypoint.new(0.55, 0.52), NumberSequenceKeypoint.new(1, 0.12) }) }, bShade)
	mk("Frame", { Size = UDim2.new(0, 1, 1, 0), Position = UDim2.new(1, -1, 0, 0), BackgroundColor3 = C.brd, BorderSizePixel = 0 }, banner)
	mk("TextLabel", { Size = UDim2.new(1, -16, 0, 16), Position = UDim2.new(0, 8, 1, -36), BackgroundTransparency = 1, Font = Enum.Font.GothamBold, Text = "POTENT HUB", TextColor3 = C.txt, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left }, banner)
	local bVer = mk("TextLabel", { Size = UDim2.new(1, -16, 0, 14), Position = UDim2.new(0, 8, 1, -20), BackgroundTransparency = 1, Font = Enum.Font.Gotham, Text = "v3.7 • Remotes: " .. tostring(TapSimReborn.remoteCount), TextColor3 = C.acc, TextSize = 10, TextXAlignment = Enum.TextXAlignment.Left }, banner)

	local right = mk("Frame", { Size = UDim2.new(1, -145, 1, 0), Position = UDim2.new(0, 145, 0, 0), BackgroundTransparency = 1 }, win)
	local hdr = mk("Frame", { Size = UDim2.new(1, 0, 0, 42), BackgroundTransparency = 1 }, right)
	drag(hdr, root); drag(topPill, root)
	mk("Frame", { Size = UDim2.new(1, -20, 0, 1), Position = UDim2.new(0, 10, 0, 42), BackgroundColor3 = C.brd, BorderSizePixel = 0 }, right)

	local avRing = uiRound(mk("Frame", { Size = UDim2.new(0, 28, 0, 28), Position = UDim2.new(0, 10, 0, 7), BackgroundColor3 = C.acc }, hdr), 14)
	uiRound(mk("ImageLabel", { Size = UDim2.new(1, -2, 1, -2), Position = UDim2.new(0, 1, 0, 1), BackgroundColor3 = C.card, ScaleType = Enum.ScaleType.Crop, Image = TapSimReborn.cfg.animeImg }, avRing), 13)
	mk("TextLabel", { Size = UDim2.new(0, 105, 0, 16), Position = UDim2.new(0, 44, 0, 6), BackgroundTransparency = 1, Font = Enum.Font.GothamBold, Text = "PotentHub", TextColor3 = C.txt, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left }, hdr)
	mk("TextLabel", { Size = UDim2.new(0, 105, 0, 13), Position = UDim2.new(0, 44, 0, 22), BackgroundTransparency = 1, Font = Enum.Font.Gotham, Text = "Tap Sim Reborn", TextColor3 = C.sub, TextSize = 9, TextXAlignment = Enum.TextXAlignment.Left }, hdr)

	local search = uiStroke(uiRound(mk("TextBox", { Size = UDim2.new(0, 135, 0, 24), Position = UDim2.new(0, 148, 0, 9), BackgroundColor3 = C.inp, Font = Enum.Font.Gotham, PlaceholderText = "Search features...", PlaceholderColor3 = C.sub, Text = "", TextColor3 = C.txt, TextSize = 11, ClearTextOnFocus = false }, hdr), 6), C.brd, 1)
	mk("UIPadding", { PaddingLeft = UDim.new(0, 8) }, search)

	mk("TextLabel", { Size = UDim2.new(0, 88, 0, 14), Position = UDim2.new(1, -182, 0, 7), BackgroundTransparency = 1, Font = Enum.Font.GothamBold, Text = lp.DisplayName, TextColor3 = C.txt, TextSize = 10, TextXAlignment = Enum.TextXAlignment.Right }, hdr)
	mk("TextLabel", { Size = UDim2.new(0, 88, 0, 12), Position = UDim2.new(1, -182, 0, 21), BackgroundTransparency = 1, Font = Enum.Font.Gotham, Text = "ID: " .. tostring(lp.UserId), TextColor3 = C.sub, TextSize = 8, TextXAlignment = Enum.TextXAlignment.Right }, hdr)

	local pAv = uiStroke(uiRound(mk("ImageLabel", { Size = UDim2.new(0, 24, 0, 24), Position = UDim2.new(1, -88, 0, 9), BackgroundColor3 = C.card }, hdr), 12), C.brd, 1)
	task.spawn(function()
		local ok, img = pcall(players.GetUserThumbnailAsync, players, lp.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size48x48)
		if ok and img and pAv.Parent then pAv.Image = img end
	end)
	uiRound(mk("Frame", { Size = UDim2.new(0, 7, 0, 7), Position = UDim2.new(1, -56, 0, 18), BackgroundColor3 = C.grn }, hdr), 4)

	local minB = uiRound(mk("TextButton", { Size = UDim2.new(0, 22, 0, 22), Position = UDim2.new(1, -46, 0, 10), BackgroundColor3 = C.inp, Font = Enum.Font.GothamBold, Text = "-", TextColor3 = C.txt, TextSize = 13 }, hdr), 5)
	track(minB.MouseButton1Click:Connect(function() setMinimized(true) end))

	local clsB = uiRound(mk("TextButton", { Size = UDim2.new(0, 22, 0, 22), Position = UDim2.new(1, -22, 0, 10), BackgroundColor3 = C.accDark, Font = Enum.Font.GothamBold, Text = "X", TextColor3 = C.txt, TextSize = 11 }, hdr), 5)
	track(clsB.MouseButton1Click:Connect(TapSimReborn.detach))

	local badge = uiRound(mk("TextLabel", { Size = UDim2.new(0, 78, 0, 20), Position = UDim2.new(0, 10, 0, 48), BackgroundColor3 = C.acc, Font = Enum.Font.GothamBold, Text = TapSimReborn.activeTab, TextColor3 = C.txt, TextSize = 10 }, right), 5)
	mk("TextLabel", { Size = UDim2.new(1, -102, 0, 20), Position = UDim2.new(0, 94, 0, 48), BackgroundTransparency = 1, Font = Enum.Font.Gotham, Text = "Unified UI • Tap '-' to minimize to floating pill", TextColor3 = C.sub, TextSize = 9, TextXAlignment = Enum.TextXAlignment.Right }, right)
	local holder = mk("Frame", { Size = UDim2.new(1, -20, 1, -76), Position = UDim2.new(0, 10, 0, 72), BackgroundTransparency = 1 }, right)

	local pages, tBtns, toggleSyncs, dropSyncs, closeAllDrops = {}, {}, {}, {}, {}
	local function collapseDrops(except)
		for _, fn in ipairs(closeAllDrops) do fn(except) end
	end

	local function setTab(name)
		TapSimReborn.activeTab = name
		collapseDrops(nil)
		if TapSimReborn.minimized then setMinimized(false) end
		badge.Text = name
		for k, p in pairs(pages) do p.Visible = (k == name) end
		for k, b in pairs(tBtns) do
			local on = (k == name)
			tween(b, 0.15, { BackgroundColor3 = on and C.acc or C.top, TextColor3 = on and C.txt or C.sub })
		end
	end

	for _, name in ipairs(TABS) do
		local b = uiRound(mk("TextButton", { Size = UDim2.new(0, 62, 0, 22), BackgroundColor3 = C.top, Font = Enum.Font.GothamBold, Text = name, TextColor3 = C.sub, TextSize = 10 }, tabScroll), 11)
		tBtns[name] = b
		track(b.MouseButton1Click:Connect(function() setTab(name) end))

		local pgF = mk("ScrollingFrame", { Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, ScrollBarThickness = 3, ScrollBarImageColor3 = C.acc, CanvasSize = UDim2.new(0, 0, 0, 180), Visible = false }, holder)
		pages[name] = pgF
		local lc = mk("Frame", { Name = "Left", Size = UDim2.new(0.49, 0, 0, 10), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1 }, pgF)
		local ll = mk("UIListLayout", { Padding = UDim.new(0, 7) }, lc)
		local rc = mk("Frame", { Name = "Right", Size = UDim2.new(0.49, 0, 0, 10), Position = UDim2.new(0.51, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1 }, pgF)
		local rl = mk("UIListLayout", { Padding = UDim.new(0, 7) }, rc)
		local function syncC() pgF.CanvasSize = UDim2.new(0, 0, 0, math.max(ll.AbsoluteContentSize.Y, rl.AbsoluteContentSize.Y) + 12) end
		track(ll:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(syncC))
		track(rl:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(syncC))
	end

	local function card(tab, side, title)
		local c = uiStroke(uiRound(mk("Frame", { Size = UDim2.new(1, 0, 0, 36), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = C.card }, pages[tab][side]), 8), C.brd, 1)
		mk("UIPadding", { PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8), PaddingLeft = UDim.new(0, 9), PaddingRight = UDim.new(0, 9) }, c)
		mk("UIListLayout", { Padding = UDim.new(0, 6) }, c)
		local tr = mk("Frame", { Size = UDim2.new(1, 0, 0, 15), BackgroundTransparency = 1 }, c)
		uiRound(mk("Frame", { Size = UDim2.new(0, 3, 0, 12), Position = UDim2.new(0, 0, 0, 1), BackgroundColor3 = C.acc }, tr), 2)
		mk("TextLabel", { Size = UDim2.new(1, -10, 1, 0), Position = UDim2.new(0, 8, 0, 0), BackgroundTransparency = 1, Font = Enum.Font.GothamBold, Text = title, TextColor3 = C.txt, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left }, tr)
		return c
	end

	local function toggle(c, tab, text, key, onChanged)
		local row = mk("Frame", { Size = UDim2.new(1, 0, 0, 22), BackgroundTransparency = 1 }, c)
		mk("TextLabel", { Size = UDim2.new(1, -42, 1, 0), BackgroundTransparency = 1, Font = Enum.Font.Gotham, Text = text, TextColor3 = C.txt, TextSize = 10, TextXAlignment = Enum.TextXAlignment.Left }, row)
		local pill = uiRound(mk("TextButton", { Size = UDim2.new(0, 34, 0, 18), Position = UDim2.new(1, -34, 0.5, -9), Text = "" }, row), 9)
		local knob = uiRound(mk("Frame", { Size = UDim2.new(0, 12, 0, 12), BackgroundColor3 = Color3.fromRGB(248, 248, 248) }, pill), 6)
		local function sync(inst)
			local on = TapSimReborn.cfg[key]
			local col, pos = on and C.acc or C.off, on and UDim2.new(1, -15, 0.5, -6) or UDim2.new(0, 3, 0.5, -6)
			if inst then pill.BackgroundColor3, knob.Position = col, pos
			else tween(pill, 0.14, { BackgroundColor3 = col }); tween(knob, 0.14, { Position = pos }) end
		end
		sync(true)
		toggleSyncs[key] = toggleSyncs[key] or {}
		table.insert(toggleSyncs[key], sync)
		track(pill.MouseButton1Click:Connect(function()
			TapSimReborn.cfg[key] = not TapSimReborn.cfg[key]
			for _, fn in ipairs(toggleSyncs[key]) do fn(false) end
			if onChanged then onChanged(TapSimReborn.cfg[key]) end
		end))
		table.insert(TapSimReborn.searchItems, { tab = tab, row = row, txt = string.lower(text) })
	end

	local function customToggle(parent, tab, subTab, text, initialVal, activeCol, onChanged)
		local row = mk("Frame", { Size = UDim2.new(1, 0, 0, 22), BackgroundTransparency = 1 }, parent)
		mk("TextLabel", { Size = UDim2.new(1, -42, 1, 0), BackgroundTransparency = 1, Font = Enum.Font.Gotham, Text = text, TextColor3 = C.txt, TextSize = 10, TextXAlignment = Enum.TextXAlignment.Left }, row)
		local pill = uiRound(mk("TextButton", { Size = UDim2.new(0, 34, 0, 18), Position = UDim2.new(1, -34, 0.5, -9), Text = "" }, row), 9)
		local knob = uiRound(mk("Frame", { Size = UDim2.new(0, 12, 0, 12), BackgroundColor3 = Color3.fromRGB(248, 248, 248) }, pill), 6)
		local val = initialVal == true
		local onCol = activeCol or C.acc
		local function sync(inst)
			local col, pos = val and onCol or C.off, val and UDim2.new(1, -15, 0.5, -6) or UDim2.new(0, 3, 0.5, -6)
			if inst then pill.BackgroundColor3, knob.Position = col, pos
			else tween(pill, 0.14, { BackgroundColor3 = col }); tween(knob, 0.14, { Position = pos }) end
		end
		sync(true)
		track(pill.MouseButton1Click:Connect(function()
			val = not val
			sync(false)
			if onChanged then onChanged(val) end
		end))
		table.insert(TapSimReborn.searchItems, { tab = tab, subTab = subTab, row = row, txt = string.lower(text) })
	end

	local function drop(c, tab, text, key, opts, onChanged)
		local wrap = mk("Frame", { Size = UDim2.new(1, 0, 0, 26), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1 }, c)
		mk("UIListLayout", { Padding = UDim.new(0, 4) }, wrap)

		local box = uiStroke(uiRound(mk("TextButton", { Size = UDim2.new(1, 0, 0, 26), BackgroundColor3 = C.inp, Text = "", AutoButtonColor = false }, wrap), 6), C.brd, 1)
		mk("TextLabel", { Size = UDim2.new(0.46, 0, 1, 0), Position = UDim2.new(0, 8, 0, 0), BackgroundTransparency = 1, Font = Enum.Font.Gotham, Text = text, TextColor3 = C.txt, TextSize = 10, TextXAlignment = Enum.TextXAlignment.Left }, box)
		local vl = mk("TextLabel", { Size = UDim2.new(0.54, -8, 1, 0), Position = UDim2.new(0.46, 0, 0, 0), BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextColor3 = C.acc, TextSize = 10, TextXAlignment = Enum.TextXAlignment.Right }, box)

		local listBox = mk("ScrollingFrame", {
			Size = UDim2.new(1, 0, 0, 0), BackgroundTransparency = 1, BorderSizePixel = 0,
			ScrollBarThickness = 2, ScrollBarImageColor3 = C.acc, CanvasSize = UDim2.new(0, 0, 0, 0),
			ClipsDescendants = true, Visible = false
		}, wrap)
		mk("UIListLayout", { Padding = UDim.new(0, 4) }, listBox)

		local curOpts, isOpen = opts or {}, false
		local function arrow() return isOpen and " ^" or " v" end

		local function setOpen(state)
			isOpen = state
			listBox.Visible = state
			vl.Text = tostring(TapSimReborn.cfg[key] or "None") .. arrow()
		end

		table.insert(closeAllDrops, function(except)
			if except ~= wrap and isOpen then setOpen(false) end
		end)

		local function rebuildItems()
			for _, ch in ipairs(listBox:GetChildren()) do
				if ch:IsA("TextButton") then ch:Destroy() end
			end
			for _, optVal in ipairs(curOpts) do
				local sel = (optVal == TapSimReborn.cfg[key])
				local optBtn = uiStroke(uiRound(mk("TextButton", {
					Size = UDim2.new(1, -2, 0, 24), BackgroundColor3 = C.opt,
					Font = sel and Enum.Font.GothamBold or Enum.Font.Gotham,
					Text = tostring(optVal), TextColor3 = sel and C.acc or C.txt, TextSize = 10
				}, listBox), 6), sel and C.acc or C.brd, 1)
				track(optBtn.MouseButton1Click:Connect(function()
					TapSimReborn.cfg[key] = optVal
					setOpen(false)
					if dropSyncs[key] then for _, fn in ipairs(dropSyncs[key]) do fn() end end
					if onChanged then onChanged(optVal) end
				end))
			end
			local totalH = (#curOpts * 28)
			listBox.CanvasSize = UDim2.new(0, 0, 0, totalH)
			listBox.Size = UDim2.new(1, 0, 0, math.min(totalH, 138))
		end

		local function refresh()
			if #curOpts == 0 then
				vl.Text = "None" .. arrow()
				rebuildItems()
				return
			end
			local found = false
			for _, v in ipairs(curOpts) do if v == TapSimReborn.cfg[key] then found = true; break end end
			if not found then TapSimReborn.cfg[key] = curOpts[1] end
			vl.Text = tostring(TapSimReborn.cfg[key]) .. arrow()
			rebuildItems()
		end

		dropSyncs[key] = dropSyncs[key] or {}
		table.insert(dropSyncs[key], refresh)
		refresh()

		track(box.MouseButton1Click:Connect(function()
			if #curOpts == 0 then return end
			local nextState = not isOpen
			if nextState then collapseDrops(wrap) end
			setOpen(nextState)
		end))

		table.insert(TapSimReborn.searchItems, { tab = tab, row = wrap, txt = string.lower(text) })
		return {
			setOptions = function(newOpts, pref, notify)
				curOpts = newOpts or {}
				if pref ~= nil then TapSimReborn.cfg[key] = pref elseif #curOpts > 0 then TapSimReborn.cfg[key] = curOpts[1] end
				setOpen(false)
				if dropSyncs[key] then for _, fn in ipairs(dropSyncs[key]) do fn() end else refresh() end
				if notify and onChanged then onChanged(TapSimReborn.cfg[key]) end
			end
		}
	end

	local function slider(c, tab, text, key, minV, maxV, step)
		local h = mk("Frame", { Size = UDim2.new(1, 0, 0, 32), BackgroundTransparency = 1 }, c)
		mk("TextLabel", { Size = UDim2.new(0.7, 0, 0, 14), BackgroundTransparency = 1, Font = Enum.Font.Gotham, Text = text, TextColor3 = C.txt, TextSize = 10, TextXAlignment = Enum.TextXAlignment.Left }, h)
		local bdg = uiRound(mk("TextLabel", { Size = UDim2.new(0, 40, 0, 16), Position = UDim2.new(1, -40, 0, 0), BackgroundColor3 = C.inp, Font = Enum.Font.GothamBold, Text = tostring(TapSimReborn.cfg[key]), TextColor3 = C.acc, TextSize = 9 }, h), 4)
		local trk = uiRound(mk("TextButton", { Size = UDim2.new(1, 0, 0, 6), Position = UDim2.new(0, 0, 0, 22), BackgroundColor3 = C.inp, Text = "" }, h), 3)
		local fill = uiRound(mk("Frame", { BackgroundColor3 = C.acc, Size = UDim2.new(math.clamp((TapSimReborn.cfg[key] - minV) / (maxV - minV), 0, 1), 0, 1, 0) }, trk), 3)
		local on = false
		local function apply(x)
			local a = math.clamp((x - trk.AbsolutePosition.X) / math.max(1, trk.AbsoluteSize.X), 0, 1)
			local v = tonumber(string.format("%.2f", math.floor(((minV + (maxV - minV) * a) / step) + 0.5) * step))
			TapSimReborn.cfg[key], fill.Size, bdg.Text = v, UDim2.new(a, 0, 1, 0), tostring(v)
		end
		track(trk.InputBegan:Connect(function(i) if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then on = true; apply(i.Position.X) end end))
		track(uis.InputChanged:Connect(function(i) if on and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then apply(i.Position.X) end end))
		track(uis.InputEnded:Connect(function(i) if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then on = false end end))
		table.insert(TapSimReborn.searchItems, { tab = tab, row = h, txt = string.lower(text) })
	end

	local function btn(c, text, cb)
		local b = uiStroke(uiRound(mk("TextButton", { Size = UDim2.new(1, 0, 0, 24), BackgroundColor3 = C.inp, Font = Enum.Font.GothamBold, Text = text, TextColor3 = C.txt, TextSize = 10 }, c), 6), C.brd, 1)
		track(b.MouseButton1Click:Connect(function()
			tween(b, 0.08, { BackgroundColor3 = C.acc })
			task.delay(0.12, function() if b.Parent then tween(b, 0.12, { BackgroundColor3 = C.inp }) end end)
			if cb then task.spawn(cb) end
		end))
		return b
	end

	local function lbl(c, text, h, auto)
		return mk("TextLabel", { Size = UDim2.new(1, 0, 0, h or 44), AutomaticSize = auto and Enum.AutomaticSize.Y or Enum.AutomaticSize.None, BackgroundTransparency = 1, Font = Enum.Font.Gotham, Text = text, TextColor3 = C.sub, TextSize = 10, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top }, c)
	end

	local function subSectionHeader(parent, title)
		return mk("TextLabel", {
			Size = UDim2.new(1, 0, 0, 16), BackgroundTransparency = 1, Font = Enum.Font.GothamBold,
			Text = title, TextColor3 = C.acc, TextSize = 9, TextXAlignment = Enum.TextXAlignment.Left
		}, parent)
	end

	-- [MAIN]
	local cM1 = card("Main", "Left", "Core Automation")
	toggle(cM1, "Main", "Auto Tap", "autoTap")
	toggle(cM1, "Main", "Auto Rebirth", "autoRebirth")
	toggle(cM1, "Main", "Auto Hatch Egg", "autoHatch")
	toggle(cM1, "Main", "Auto Equip Best", "autoEquip", onAutoEquipToggled)

	local cM2 = card("Main", "Right", "System")
	local inf = lbl(cM2, "Status: Ready\nDetected Remotes: " .. tostring(TapSimReborn.remoteCount) .. "/10\nMax Hatch: " .. tostring(getMaxHatchCount()) .. "x", 42)
	btn(cM2, "Manual Re-Scan Remotes", function()
		clearCaches(); scanRemotes(); pcall(findTapSeqTargets); pcall(getMyPetsTable)
		bVer.Text = "v3.7 • Remotes: " .. tostring(TapSimReborn.remoteCount)
		inf.Text = "Status: Re-scanned\nDetected Remotes: " .. tostring(TapSimReborn.remoteCount) .. "/10\nMax Hatch: " .. tostring(getMaxHatchCount()) .. "x"
	end)

	-- [FARM]
	local cF1 = card("Farm", "Left", "Tap Configuration")
	toggle(cF1, "Farm", "Auto Tap", "autoTap")
	lbl(cF1, "Auto-sync ClientSequence di satu titik tetap (~8 tap/detik).", 32)

	local cF2 = card("Farm", "Right", "Rebirth (W1 Max +750B / W2 Max +30B)")
	toggle(cF2, "Farm", "Auto Rebirth", "autoRebirth")
	local rebAmtDrop
	drop(cF2, "Farm", "Rebirth World", "rebirthWorld", { "World 1", "World 2" }, function(w)
		if rebAmtDrop then
			rebAmtDrop.setOptions(w == "World 2" and REBIRTH_W2 or REBIRTH_W1, w == "World 2" and TapSimReborn.cfg.rebirthAmtW2 or TapSimReborn.cfg.rebirthAmtW1, true)
		end
	end)
	rebAmtDrop = drop(cF2, "Farm", "Rebirth Amount", "rebirthAmt", REBIRTH_W1, function(v)
		if TapSimReborn.cfg.rebirthWorld == "World 2" then TapSimReborn.cfg.rebirthAmtW2 = v else TapSimReborn.cfg.rebirthAmtW1 = v end
	end)
	slider(cF2, "Farm", "Rebirth Delay (s)", "rebirthDelay", 0.1, 5, 0.1)
	btn(cF2, "Rebirth Now (1x)", doRebirth)
	lbl(cF2, "Hanya aktif jika posisi World kamu sesuai dengan Rebirth World yang dipilih.", 34)

	-- [PETS]
	local cP1 = card("Pets", "Left", "World & Egg Hatching")
	toggle(cP1, "Pets", "Auto Hatch & TP", "autoHatch")
	local islDrop, eggDrop
	drop(cP1, "Pets", "Select World", "hatchWorld", { "World 1", "World 2" }, function(w)
		eggCache.name, eggCache.part = nil, nil
		local isls = getIslands(w)
		local nextIsl = isls[1] or "Spawn island"
		TapSimReborn.cfg.hatchIsland = nextIsl
		if islDrop then islDrop.setOptions(isls, nextIsl, false) end
		if eggDrop then local eggs = getEggs(w, nextIsl); eggDrop.setOptions(eggs, eggs[1], false) end
	end)
	islDrop = drop(cP1, "Pets", "Select Island", "hatchIsland", getIslands(TapSimReborn.cfg.hatchWorld), function(isl)
		eggCache.name, eggCache.part = nil, nil
		if eggDrop then local eggs = getEggs(TapSimReborn.cfg.hatchWorld, isl); eggDrop.setOptions(eggs, eggs[1], false) end
	end)
	eggDrop = drop(cP1, "Pets", "Select Egg", "egg", getEggs(TapSimReborn.cfg.hatchWorld, TapSimReborn.cfg.hatchIsland), function() eggCache.name, eggCache.part = nil, nil end)
	drop(cP1, "Pets", "Hatch Mode", "hatchMode", { "Single", "Max" })
	lbl(cP1, "Max Hatch: 3 Egg (Free) • otomatis 8 Egg jika punya GamePass.", 28)

	local cP1B = card("Pets", "Left", "Auto Equip Best")
	toggle(cP1B, "Pets", "Auto Equip Best", "autoEquip", onAutoEquipToggled)
	drop(cP1B, "Pets", "Equip Mode", "equipMode", { "Money", "Luck", "Diamond" }, function() if TapSimReborn.cfg.autoEquip then doEquipBest() end end)
	btn(cP1B, "Equip Best Now", doEquipBest)

	-- [PETS - RIGHT: UNIVERSAL AUTO LOCK & AUTO DELETE]
	local cP2 = card("Pets", "Right", "Auto Lock & Delete (All Players)")
	local petStatusLbl = uiRound(mk("TextLabel", {
		Size = UDim2.new(1, 0, 0, 22), BackgroundColor3 = C.inp, Font = Enum.Font.GothamMedium,
		Text = "Pets: Scanning... | Status: Idle", TextColor3 = C.txt, TextSize = 10
	}, cP2), 5)

	btn(cP2, "Run Lock & Delete Now", function()
		TapSimReborn.petManager.statusText = "Running Manual..."
		pcall(runAutoLockStep, true)
		pcall(runAutoDeleteStep, true)
		TapSimReborn.petManager.statusText = "Idle"
	end)

	local subTabBar = uiRound(mk("Frame", { Size = UDim2.new(1, 0, 0, 26), BackgroundColor3 = C.opt }, cP2), 6)
	local lockSubBtn = uiRound(mk("TextButton", {
		Size = UDim2.new(0.5, -3, 1, -4), Position = UDim2.new(0, 2, 0, 2),
		BackgroundColor3 = C.acc, Font = Enum.Font.GothamBold, Text = "Auto Lock",
		TextColor3 = C.txt, TextSize = 10
	}, subTabBar), 5)
	local delSubBtn = uiRound(mk("TextButton", {
		Size = UDim2.new(0.5, -3, 1, -4), Position = UDim2.new(0.5, 1, 0, 2),
		BackgroundColor3 = C.inp, Font = Enum.Font.GothamBold, Text = "Auto Delete",
		TextColor3 = C.sub, TextSize = 10
	}, subTabBar), 5)

	local lockSection = mk("Frame", { Size = UDim2.new(1, 0, 0, 10), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, Visible = true }, cP2)
	mk("UIListLayout", { Padding = UDim.new(0, 5) }, lockSection)

	local delSection = mk("Frame", { Size = UDim2.new(1, 0, 0, 10), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, Visible = false }, cP2)
	mk("UIListLayout", { Padding = UDim.new(0, 5) }, delSection)

	local function setPetSubTab(mode)
		TapSimReborn.activePetSubTab = mode
		local isLock = (mode == "Lock")
		lockSection.Visible = isLock
		delSection.Visible = not isLock
		tween(lockSubBtn, 0.14, { BackgroundColor3 = isLock and C.acc or C.inp, TextColor3 = isLock and C.txt or C.sub })
		tween(delSubBtn, 0.14, { BackgroundColor3 = (not isLock) and C.acc or C.inp, TextColor3 = (not isLock) and C.txt or C.sub })
	end

	track(lockSubBtn.MouseButton1Click:Connect(function() setPetSubTab("Lock") end))
	track(delSubBtn.MouseButton1Click:Connect(function() setPetSubTab("Delete") end))

	-- Sub-Tab: Auto Lock
	local pm = TapSimReborn.petManager
	customToggle(lockSection, "Pets", "Lock", "Enable Auto Lock", pm.autoLock.enabled, C.acc, function(v)
		pm.autoLock.enabled = v
	end)
	subSectionHeader(lockSection, "VARIAN & MUTASI (AUTO LOCK)")
	for _, vName in ipairs({ "Golden", "Diamond", "Rainbow", "All Mutated" }) do
		customToggle(lockSection, "Pets", "Lock", "Lock " .. vName, pm.autoLock.variants[vName], C.acc, function(v)
			pm.autoLock.variants[vName] = v
		end)
	end
	subSectionHeader(lockSection, "SEMUA RARITY (AUTO LOCK)")
	for _, rName in ipairs(PET_RARITIES) do
		customToggle(lockSection, "Pets", "Lock", "Lock " .. rName, pm.autoLock.rarities[rName], C.acc, function(v)
			pm.autoLock.rarities[rName] = v
		end)
	end

	-- Sub-Tab: Auto Delete
	customToggle(delSection, "Pets", "Delete", "Enable Auto Delete", pm.autoDelete.enabled, C.acc, function(v)
		pm.autoDelete.enabled = v
	end)
	customToggle(delSection, "Pets", "Delete", "Protect Enchanted Pets", pm.autoDelete.protectEnchanted, C.grn, function(v)
		pm.autoDelete.protectEnchanted = v
	end)
	subSectionHeader(delSection, "VARIAN & MUTASI (AUTO DELETE)")
	for _, vName in ipairs({ "Normal", "Golden", "Diamond", "Rainbow", "All Mutated" }) do
		customToggle(delSection, "Pets", "Delete", "Delete " .. vName, pm.autoDelete.variants[vName], C.acc, function(v)
			pm.autoDelete.variants[vName] = v
		end)
	end
	subSectionHeader(delSection, "SEMUA RARITY (AUTO DELETE)")
	for _, rName in ipairs(PET_RARITIES) do
		customToggle(delSection, "Pets", "Delete", "Delete " .. rName, pm.autoDelete.rarities[rName], C.acc, function(v)
			pm.autoDelete.rarities[rName] = v
		end)
	end

	loop(function()
		while TapSimReborn.running do
			if petStatusLbl.Parent then
				local pets = getMyPetsTable()
				if pets then
					local totalCount, lockedCount = 0, 0
					for uuid, p in pairs(pets) do
						if type(uuid) == "string" and type(p) == "table" then
							totalCount = totalCount + 1
							if rawget(p, "Locked") == true then
								lockedCount = lockedCount + 1
							end
						end
					end
					petStatusLbl.Text = string.format("Pets: %d | Locked: %d | %s", totalCount, lockedCount, pm.statusText)
				else
					petStatusLbl.Text = "Menunggu data inventory player..."
				end
			end
			task.wait(1)
		end
	end)

	-- [MACHINES]
	local cMc1 = card("Machines", "Left", "Golden Machine")
	toggle(cMc1, "Machines", "Auto Golden", "autoGold")
	slider(cMc1, "Machines", "Copies per Craft", "copies", 1, 6, 1)
	btn(cMc1, "Craft Gold Now", function() craftPets("Gold") end)

	local cMc2 = card("Machines", "Right", "Diamond & Rainbow")
	toggle(cMc2, "Machines", "Auto Diamond", "autoDiamond")
	toggle(cMc2, "Machines", "Auto Rainbow", "autoRainbow")
	btn(cMc2, "Craft Diamond Now", function() craftPets("Diamond") end)

	-- [EVENTS]
	local cEv1 = card("Events", "Left", "Thanksgiving Treasure")
	toggle(cEv1, "Events", "Auto Find & TP Treasure", "autoTreasure")
	btn(cEv1, "Teleport Nearest Treasure", teleportToTreasure)
	lbl(card("Events", "Right", "Event Helper"), "Equips Treasure Map, locates buried treasure/map markers, teleports to target, and digs.", 48)

	-- [MINIGAMES]
	local cMn1 = card("Minigames", "Left", "Digging & Excavation")
	toggle(cMn1, "Minigames", "Auto Dig Minigame", "autoDig")
	btn(cMn1, "Trigger Single Dig", runDig)

	-- [UPGRADES]
	local cUp1 = card("Upgrades", "Left", "Progression")
	toggle(cUp1, "Upgrades", "Auto Skill Tree", "autoSkill")
	toggle(cUp1, "Upgrades", "Auto Unlock Zones", "autoZone")
	toggle(card("Upgrades", "Right", "Currency Upgrades"), "Upgrades", "Auto Gem Upgrades", "autoGem")

	-- [REWARDS]
	local cRw1 = card("Rewards", "Left", "Auto Claims")
	toggle(cRw1, "Rewards", "Auto Claim Quests", "autoQuest")
	toggle(cRw1, "Rewards", "Auto Offline Rewards", "autoOffline")
	toggle(cRw1, "Rewards", "Auto Open Gifts", "autoGift")

	-- [STATS]
	local stLbl = lbl(card("Stats", "Left", "Session Tracker"), "Taps: 0\nEggs: 0\nCrafts: 0\nTreasures: 0\nRebirths: 0\nUptime: 0 min", 88)
	local cSt2 = card("Stats", "Right", "Player Stats (Live)")
	local lvLbl = lbl(cSt2, "Membaca stat...", 16, true)

	local function refreshStatsUI()
		if not lvLbl.Parent then return end
		local ok, txt = pcall(getStatText, nil, "\n")
		lvLbl.Text = ok and txt or "Gagal membaca stat."
	end

	btn(cSt2, "Rescan Stats", function()
		if lvLbl.Parent then lvLbl.Text = "Memindai stat..." end
		pcall(discoverStats)
		refreshStatsUI()
	end)
	btn(cSt2, "Deep Scan (GC)", function()
		if lvLbl.Parent then lvLbl.Text = "Memindai memori (GC)..." end
		pcall(discoverStats)
		pcall(deepScanGC)
		refreshStatsUI()
	end)
	btn(cSt2, "Reset +Delta", function()
		table.clear(statBase)
		refreshStatsUI()
	end)

	refreshStatsUI()
	loop(function()
		local n = 0
		while TapSimReborn.running do
			n = n + 1
			if #statEntries == 0 and n % 5 == 1 then pcall(discoverStats) end
			if stLbl.Parent then
				local s = TapSimReborn.stats
				stLbl.Text = string.format("Taps: %d\nEggs: %d\nCrafts: %d\nTreasures: %d\nRebirths: %d\nUptime: %d min", s.taps, s.eggs, s.crafts, s.treasures, s.rebirths, math.floor((os.time() - s.start) / 60))
			end
			refreshStatsUI()
			task.wait(1)
		end
	end)

	-- [WEBHOOK]
	local cWh1 = card("Webhook", "Left", "Discord Settings")
	toggle(cWh1, "Webhook", "Enable Webhook", "whOn")
	toggle(cWh1, "Webhook", "Hide Username", "hideUser")
	slider(cWh1, "Webhook", "Interval (min)", "whMin", 5, 60, 5)
	local uInp = uiRound(mk("TextBox", { Size = UDim2.new(1, 0, 0, 24), BackgroundColor3 = C.inp, Font = Enum.Font.Gotham, PlaceholderText = "https://discord.com/api/webhooks/...", PlaceholderColor3 = C.sub, Text = "", TextColor3 = C.txt, TextSize = 9, ClearTextOnFocus = false }, cWh1), 5)
	track(uInp.FocusLost:Connect(function() TapSimReborn.cfg.whUrl = uInp.Text end))
	btn(cWh1, "Send Test Webhook", function() TapSimReborn.cfg.whUrl = uInp.Text; sendWebhook("Test", "Connected!") end)

	track(search:GetPropertyChangedSignal("Text"):Connect(function()
		local q = string.lower(search.Text)
		if q == "" then
			for _, it in ipairs(TapSimReborn.searchItems) do it.row.Visible = true end
			setTab(TapSimReborn.activeTab)
			return
		end
		local firstTab, firstSubTab = nil, nil
		for _, it in ipairs(TapSimReborn.searchItems) do
			local ok = string.find(it.txt, q, 1, true) ~= nil
			it.row.Visible = ok
			if ok and not firstTab then
				firstTab = it.tab
				firstSubTab = it.subTab
			end
		end
		if firstTab then
			setTab(firstTab)
			if firstTab == "Pets" and firstSubTab then
				setPetSubTab(firstSubTab)
			end
		end
	end))

	setTab("Main")
end

function TapSimReborn.init()
	TapSimReborn.running = true
	scanRemotes()
	pcall(findTapSeqTargets)
	pcall(installTapGuard)
	pcall(discoverStats)
	pcall(getMyPetsTable)
	buildUI()
	startLoops()
end

function TapSimReborn.detach()
	TapSimReborn.running = false
	for _, c in ipairs(TapSimReborn.conns) do if c.Connected then c:Disconnect() end end
	table.clear(TapSimReborn.conns)
	for _, t in ipairs(TapSimReborn.threads) do pcall(task.cancel, t) end
	table.clear(TapSimReborn.threads)
	TapSimReborn.cachedPets = nil
	if markerPart then pcall(function() markerPart:Destroy() end); markerPart = nil end
	if gui then gui:Destroy(); gui = nil end
end

shared.TapSimReborn = TapSimReborn
xpcall(TapSimReborn.init, function(err) warn("TapSimReborn Error:", err); TapSimReborn.detach() end)