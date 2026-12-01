-- GameServer (Script in ServerScriptService)
-- Mini Army Tower Defense
--   * Lobby with Research Lab and Robux Store. Cash is saved between sessions.
--   * Press PLAY -> you get your OWN private arena (other players get theirs, far away).
--   * Enemies pour out of the forest from every direction; defend all 4 HQ towers.
--   * Money earned in a match is added to your lobby Cash.

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Debris = game:GetService("Debris")
local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")
local StarterPlayer = game:GetService("StarterPlayer")
local DataStoreService = game:GetService("DataStoreService")
local MarketplaceService = game:GetService("MarketplaceService")

local Config = require(RS:WaitForChild("Config"))
local Builder = require(RS:WaitForChild("ModelBuilder"))

local function flat(v) return Vector3.new(v.X, 0, v.Z) end

---------------------------------------------------------------------------
-- Remotes
---------------------------------------------------------------------------
local remotes = Instance.new("Folder")
remotes.Name = "Remotes"
local function remote(class, name)
	local r = Instance.new(class)
	r.Name = name
	r.Parent = remotes
	return r
end
local PlaceUnit = remote("RemoteFunction", "PlaceUnit")
local UpgradeUnit = remote("RemoteFunction", "UpgradeUnit")
local SellUnit = remote("RemoteFunction", "SellUnit")
local ResearchRF = remote("RemoteFunction", "Research")
local StartWave = remote("RemoteEvent", "StartWave")
local PlayGame = remote("RemoteEvent", "PlayGame")
local LeaveGame = remote("RemoteEvent", "LeaveGame")
local TestBuyPass = remote("RemoteEvent", "TestBuyPass")
local Notify = remote("RemoteEvent", "Notify")
local Effect = remote("RemoteEvent", "Effect")
remotes.Parent = RS

---------------------------------------------------------------------------
-- Templates (shop icons, ghosts, lobby displays)
---------------------------------------------------------------------------
local templates = Instance.new("Folder")
templates.Name = "Templates"
for _, def in ipairs(Config.Units) do
	Builder.BuildUnit(def.Id).Parent = templates
end
templates.Parent = RS

---------------------------------------------------------------------------
-- Cartoon lighting
---------------------------------------------------------------------------
StarterPlayer.CameraMaxZoomDistance = 300
Lighting.ClockTime = 13
Lighting.Brightness = 3
Lighting.Ambient = Color3.fromRGB(110, 110, 120)
Lighting.OutdoorAmbient = Color3.fromRGB(170, 170, 180)
Lighting.GlobalShadows = true
Lighting.EnvironmentDiffuseScale = 0.5
local function ensure(class, parent, props)
	local o = parent:FindFirstChildOfClass(class) or Instance.new(class)
	for k, v in pairs(props) do o[k] = v end
	o.Parent = parent
	return o
end
ensure("Atmosphere", Lighting, { Density = 0.22, Haze = 0.4, Color = Color3.fromRGB(190, 220, 255), Decay = Color3.fromRGB(150, 190, 255) })
ensure("ColorCorrectionEffect", Lighting, { Saturation = 0.25, Contrast = 0.08, Brightness = 0.02 })
ensure("BloomEffect", Lighting, { Intensity = 0.4, Size = 24, Threshold = 1.6 })
ensure("Clouds", workspace.Terrain, { Cover = 0.55, Density = 0.6, Color = Color3.new(1, 1, 1) })

local arenasFolder = Instance.new("Folder")
arenasFolder.Name = "Arenas"
arenasFolder.Parent = workspace

---------------------------------------------------------------------------
-- Player data (Cash, research, passes)
---------------------------------------------------------------------------
local store
pcall(function()
	store = DataStoreService:GetDataStore("MiniArmyTD_Data_v1")
end)
local profiles = {} -- [player] = { Cash, Research = {}, Upgrades = {}, Passes = {}, dirty }

local function defaultData()
	return { Cash = 0, Research = {}, Upgrades = {} }
end

local function syncFolders(player)
	local prof = profiles[player]
	if not prof then return end
	player.leaderstats.Cash.Value = prof.Cash
	local data = player.Data
	for _, def in ipairs(Config.Units) do
		local unlocked = def.Unlock == "Free"
			or (def.Unlock == "Research" and prof.Research[def.Id] == true)
			or (def.Unlock == "Robux" and prof.Passes[def.Pass] == true)
		data.Unlocked[def.Id].Value = unlocked
	end
	for _, up in ipairs(Config.Upgrades) do
		data.Upgrades[up.Id].Value = prof.Upgrades[up.Id] or 0
	end
	for _, pass in ipairs(Config.Passes) do
		data.Passes[pass.Key].Value = prof.Passes[pass.Key] == true
	end
end

local function makeFolders(player)
	local ls = Instance.new("Folder")
	ls.Name = "leaderstats"
	local cash = Instance.new("IntValue")
	cash.Name = "Cash"
	cash.Parent = ls
	ls.Parent = player

	local data = Instance.new("Folder")
	data.Name = "Data"
	local function sub(name, class, keys)
		local f = Instance.new("Folder")
		f.Name = name
		for _, k in ipairs(keys) do
			local v = Instance.new(class)
			v.Name = k
			v.Parent = f
		end
		f.Parent = data
	end
	local ids, ups, passes = {}, {}, {}
	for _, d in ipairs(Config.Units) do table.insert(ids, d.Id) end
	for _, u in ipairs(Config.Upgrades) do table.insert(ups, u.Id) end
	for _, p in ipairs(Config.Passes) do table.insert(passes, p.Key) end
	sub("Unlocked", "BoolValue", ids)
	sub("Upgrades", "IntValue", ups)
	sub("Passes", "BoolValue", passes)
	local loaded = Instance.new("BoolValue")
	loaded.Name = "Loaded"
	loaded.Parent = data
	data.Parent = player

	local match = Instance.new("Folder")
	match.Name = "Match"
	local function v(class, name, value)
		local o = Instance.new(class)
		o.Name = name
		o.Value = value
		o.Parent = match
	end
	v("IntValue", "Money", 0)
	v("IntValue", "Wave", 0)
	v("IntValue", "EnemiesLeft", 0)
	v("StringValue", "Status", "Lobby") -- Lobby | Intermission | Wave | GameOver | Victory
	v("IntValue", "Countdown", 0)
	v("IntValue", "Kills", 0)
	v("IntValue", "Earned", 0)
	match.Parent = player
end

local function saveProfile(player)
	local prof = profiles[player]
	if not prof or not store or not prof.loadedOk then return end
	local payload = { Cash = prof.Cash, Research = prof.Research, Upgrades = prof.Upgrades }
	local ok, err = pcall(function()
		store:SetAsync("u_" .. player.UserId, payload)
	end)
	if ok then prof.dirty = false else warn("Save failed:", err) end
end

local function loadProfile(player)
	local data = defaultData()
	local loadedOk = false
	if store then
		local ok, result = pcall(function()
			return store:GetAsync("u_" .. player.UserId)
		end)
		if ok then
			loadedOk = true
			if type(result) == "table" then
				data.Cash = tonumber(result.Cash) or 0
				data.Research = type(result.Research) == "table" and result.Research or {}
				data.Upgrades = type(result.Upgrades) == "table" and result.Upgrades or {}
			end
		else
			warn("DataStore unavailable (enable Studio API access to save):", result)
		end
	end
	data.Passes = {}
	data.loadedOk = loadedOk
	profiles[player] = data
	-- real game passes
	for _, pass in ipairs(Config.Passes) do
		if pass.GamePassId and pass.GamePassId > 0 then
			local ok, owns = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, pass.GamePassId)
			if ok and owns then data.Passes[pass.Key] = true end
		end
	end
	syncFolders(player)
	player.Data.Loaded.Value = true
	if not loadedOk then
		task.delay(4, function()
			if player.Parent then
				Notify:FireClient(player, "Saving is off in Studio. Turn on Game Settings > Security > Studio Access to API Services.", "warning")
			end
		end)
	end
end

local function addCash(player, amount)
	local prof = profiles[player]
	if not prof then return 0 end
	if prof.Passes.DoubleCash then amount *= 2 end
	prof.Cash += amount
	prof.dirty = true
	player.leaderstats.Cash.Value = prof.Cash
	return amount
end

MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
	if not purchased then return end
	for _, pass in ipairs(Config.Passes) do
		if pass.GamePassId == passId and profiles[player] then
			profiles[player].Passes[pass.Key] = true
			syncFolders(player)
			Notify:FireClient(player, "Thanks! " .. pass.Name .. " unlocked!", "good")
			Effect:FireClient(player, "Sound", nil, "Research")
		end
	end
end)

-- Studio-only test purchase for passes whose id is still 0
TestBuyPass.OnServerEvent:Connect(function(player, key)
	local pass = Config.PassesByKey[key]
	if not pass or not profiles[player] then return end
	if pass.GamePassId and pass.GamePassId > 0 then
		MarketplaceService:PromptGamePassPurchase(player, pass.GamePassId)
	elseif RunService:IsStudio() then
		profiles[player].Passes[key] = true
		syncFolders(player)
		Notify:FireClient(player, "[Studio test] " .. pass.Name .. " unlocked. Set a real GamePassId in Config before publishing!", "warning")
		Effect:FireClient(player, "Sound", nil, "Research")
	else
		Notify:FireClient(player, "This item isn't for sale yet.", "bad")
	end
end)

ResearchRF.OnServerInvoke = function(player, kind, id)
	local prof = profiles[player]
	if not prof then return false, "Still loading..." end
	if kind == "Unit" then
		local def = Config.UnitsById[id]
		if not def or def.Unlock ~= "Research" then return false, "Can't research that" end
		if prof.Research[id] then return false, "Already researched" end
		if prof.Cash < def.ResearchCost then return false, ("Need $%d Cash"):format(def.ResearchCost) end
		prof.Cash -= def.ResearchCost
		prof.Research[id] = true
	elseif kind == "Upgrade" then
		local up = Config.UpgradesById[id]
		if not up then return false, "Unknown upgrade" end
		local lvl = prof.Upgrades[id] or 0
		local cost = up.Costs[lvl + 1]
		if not cost then return false, "Max level" end
		if prof.Cash < cost then return false, ("Need $%d Cash"):format(cost) end
		prof.Cash -= cost
		prof.Upgrades[id] = lvl + 1
	else
		return false, "?"
	end
	prof.dirty = true
	syncFolders(player)
	task.spawn(saveProfile, player)
	Effect:FireClient(player, "Sound", nil, "Research")
	return true
end

task.spawn(function()
	while true do
		task.wait(60)
		for player, prof in pairs(profiles) do
			if prof.dirty then task.spawn(saveProfile, player) end
		end
	end
end)

---------------------------------------------------------------------------
-- Shared visuals
---------------------------------------------------------------------------
local function makeBar(adornee, offsetY, widthStuds, label)
	local bb = Instance.new("BillboardGui")
	bb.Name = "HPBar"
	bb.Adornee = adornee
	bb.AlwaysOnTop = true
	bb.LightInfluence = 0
	bb.MaxDistance = 220
	bb.StudsOffsetWorldSpace = Vector3.new(0, offsetY, 0)
	bb.Size = label and UDim2.fromOffset(170, 44) or UDim2.new(widthStuds, 0, widthStuds * 0.16, 0)
	local frame = Instance.new("Frame")
	frame.Name = "Back"
	frame.BackgroundColor3 = Color3.fromRGB(20, 20, 20)
	frame.BorderSizePixel = 0
	frame.AnchorPoint = Vector2.new(0, 1)
	frame.Position = UDim2.fromScale(0, 1)
	frame.Size = label and UDim2.new(1, 0, 0, 14) or UDim2.fromScale(1, 1)
	frame.Parent = bb
	Instance.new("UICorner", frame).CornerRadius = UDim.new(0.4, 0)
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.BackgroundColor3 = Color3.fromRGB(90, 220, 90)
	fill.BorderSizePixel = 0
	fill.Size = UDim2.fromScale(1, 1)
	fill.Parent = frame
	Instance.new("UICorner", fill).CornerRadius = UDim.new(0.4, 0)
	if label then
		local t = Instance.new("TextLabel")
		t.Name = "Label"
		t.BackgroundTransparency = 1
		t.Size = UDim2.new(1, 0, 1, -16)
		t.Font = Enum.Font.FredokaOne
		t.TextScaled = true
		t.TextColor3 = Color3.new(1, 1, 1)
		t.TextStrokeTransparency = 0.3
		t.Text = label
		t.Parent = bb
	end
	bb.Parent = adornee
	return bb
end

local function setBar(bb, frac, text)
	if not bb or not bb.Parent then return end
	frac = math.clamp(frac, 0, 1)
	local fill = bb.Back.Fill
	fill.Size = UDim2.fromScale(frac, 1)
	fill.BackgroundColor3 = Color3.fromRGB(230, 60, 50):Lerp(Color3.fromRGB(90, 220, 90), frac)
	if text and bb:FindFirstChild("Label") then
		bb.Label.Text = text
	end
end

local function sign(parent, adornee, text, offset, color, size)
	local bb = Instance.new("BillboardGui")
	bb.Adornee = adornee
	bb.Size = size or UDim2.fromOffset(260, 70)
	bb.StudsOffsetWorldSpace = offset
	bb.MaxDistance = 250
	bb.LightInfluence = 0
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.fromScale(1, 1)
	t.Font = Enum.Font.FredokaOne
	t.TextScaled = true
	t.TextColor3 = color or Color3.new(1, 1, 1)
	t.TextStrokeTransparency = 0
	t.TextStrokeColor3 = Color3.fromRGB(30, 30, 40)
	t.Text = text
	t.Parent = bb
	bb.Parent = parent
	return bb
end

local function block(parent, name, size, cf, color, shape, material)
	local p = Instance.new("Part")
	p.Name = name
	if shape then p.Shape = shape end
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end
local VCYL = CFrame.Angles(0, 0, math.rad(90))

---------------------------------------------------------------------------
-- LOBBY (floating cartoon island at the world origin)
---------------------------------------------------------------------------
local startSession -- forward

local lobby = Instance.new("Folder")
lobby.Name = "Lobby"
lobby.Parent = workspace
do
	local old = workspace:FindFirstChild("Ground")
	if old then old:Destroy() end
	local rng = Random.new(7)
	block(lobby, "IslandDirt", Vector3.new(14, 170, 170), CFrame.new(0, -7.2, 0) * VCYL, Color3.fromRGB(150, 100, 60), Enum.PartType.Cylinder)
	block(lobby, "IslandDirt2", Vector3.new(10, 140, 140), CFrame.new(0, -16, 0) * VCYL, Color3.fromRGB(125, 82, 50), Enum.PartType.Cylinder)
	block(lobby, "IslandGrass", Vector3.new(1, 172, 172), CFrame.new(0, -0.5, 0) * VCYL, Color3.fromRGB(120, 210, 90), Enum.PartType.Cylinder)
	block(lobby, "Plaza", Vector3.new(0.2, 46, 46), CFrame.new(0, 0.05, 0) * VCYL, Color3.fromRGB(240, 225, 180), Enum.PartType.Cylinder)
	block(lobby, "PathPlay", Vector3.new(8, 0.2, 30), CFrame.new(0, 0.04, -30), Color3.fromRGB(240, 225, 180))
	block(lobby, "PathLab", Vector3.new(30, 0.2, 8), CFrame.new(30, 0.04, 0), Color3.fromRGB(240, 225, 180))
	block(lobby, "PathStore", Vector3.new(30, 0.2, 8), CFrame.new(-30, 0.04, 0), Color3.fromRGB(240, 225, 180))

	-- PLAY portal
	local pad = block(lobby, "PlayPad", Vector3.new(0.6, 16, 16), CFrame.new(0, 0.3, -46) * VCYL, Color3.fromRGB(80, 230, 110), Enum.PartType.Cylinder, Enum.Material.Neon)
	block(lobby, "PadRim", Vector3.new(0.5, 18, 18), CFrame.new(0, 0.2, -46) * VCYL, Color3.fromRGB(40, 120, 60), Enum.PartType.Cylinder)
	for _, x in ipairs({ -9, 9 }) do
		block(lobby, "Pillar", Vector3.new(2, 14, 2), CFrame.new(x, 7, -46), Color3.fromRGB(120, 140, 160))
		block(lobby, "PillarCap", Vector3.new(3, 3, 3), CFrame.new(x, 14.5, -46), Color3.fromRGB(255, 200, 40), Enum.PartType.Ball)
	end
	block(lobby, "Arch", Vector3.new(20, 2, 2), CFrame.new(0, 14, -46), Color3.fromRGB(255, 120, 40))
	sign(lobby, pad, "▶ PLAY", Vector3.new(0, 18, 0), Color3.fromRGB(120, 255, 140), UDim2.fromOffset(300, 90))
	sign(lobby, pad, "Step in to deploy!", Vector3.new(0, 14.5, 0), Color3.new(1, 1, 1), UDim2.fromOffset(240, 36))
	local touchCool = {}
	pad.Touched:Connect(function(hit)
		local char = hit:FindFirstAncestorOfClass("Model")
		local player = char and Players:GetPlayerFromCharacter(char)
		if player and not touchCool[player] then
			touchCool[player] = true
			startSession(player)
			task.delay(3, function() touchCool[player] = nil end)
		end
	end)

	-- RESEARCH LAB
	local lab = Instance.new("Model")
	lab.Name = "ResearchLab"
	block(lab, "Base", Vector3.new(16, 10, 14), CFrame.new(46, 5, 0), Color3.fromRGB(245, 245, 250))
	block(lab, "Roof", Vector3.new(18, 1.5, 16), CFrame.new(46, 10.75, 0), Color3.fromRGB(70, 150, 255))
	block(lab, "Dome", Vector3.new(8, 8, 8), CFrame.new(48, 11.5, 2), Color3.fromRGB(170, 220, 255), Enum.PartType.Ball, Enum.Material.Glass).Transparency = 0.3
	block(lab, "Window", Vector3.new(0.2, 3, 10), CFrame.new(37.9, 6, 0), Color3.fromRGB(150, 220, 255), nil, Enum.Material.Neon)
	block(lab, "Tube", Vector3.new(1.2, 6, 1.2), CFrame.new(40, 14, -5), Color3.fromRGB(120, 255, 160), Enum.PartType.Ball, Enum.Material.Neon)
	local door = block(lab, "Door", Vector3.new(0.4, 6, 4), CFrame.new(37.8, 3, 0), Color3.fromRGB(70, 150, 255))
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "OpenResearch"
	prompt.ActionText = "Open Research"
	prompt.ObjectText = "Research Lab"
	prompt.MaxActivationDistance = 14
	prompt.RequiresLineOfSight = false
	prompt.Parent = door
	sign(lab, door, "🔬 RESEARCH LAB", Vector3.new(0, 11, 0), Color3.fromRGB(140, 210, 255))
	lab.Parent = lobby

	-- ROBUX STORE
	local shop = Instance.new("Model")
	shop.Name = "RobuxStore"
	block(shop, "Booth", Vector3.new(14, 7, 12), CFrame.new(-46, 3.5, 0), Color3.fromRGB(255, 220, 90))
	for i = 0, 6 do
		block(shop, "Awning", Vector3.new(2.3, 0.6, 14), CFrame.new(-39.5 - i * 2.1, 8.2, 0) * CFrame.Angles(0, 0, math.rad(15)),
			i % 2 == 0 and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(80, 200, 120))
	end
	block(shop, "Counter", Vector3.new(2, 3, 10), CFrame.new(-38.5, 1.5, 0), Color3.fromRGB(200, 120, 50))
	block(shop, "Gem", Vector3.new(3, 3, 3), CFrame.new(-46, 10, 0) * CFrame.Angles(0.6, 0.6, 0), Color3.fromRGB(80, 255, 140), nil, Enum.Material.Neon)
	local counter = shop:FindFirstChild("Counter")
	local sp = Instance.new("ProximityPrompt")
	sp.Name = "OpenStore"
	sp.ActionText = "Open Store"
	sp.ObjectText = "Robux Store"
	sp.MaxActivationDistance = 14
	sp.RequiresLineOfSight = false
	sp.Parent = counter
	sign(shop, counter, "💎 ROBUX STORE", Vector3.new(0, 11, 0), Color3.fromRGB(120, 255, 160))
	shop.Parent = lobby

	-- unit display pedestals
	local n = #Config.Units
	for i, def in ipairs(Config.Units) do
		local a = math.rad(25 + (i - 1) * (130 / (n - 1)))
		local pos = Vector3.new(math.cos(a) * 52, 0, math.sin(a) * 52)
		local ped = block(lobby, "Pedestal", Vector3.new(2, 8, 8), CFrame.new(pos + Vector3.new(0, 1, 0)) * VCYL,
			def.Unlock == "Robux" and Color3.fromRGB(255, 200, 60) or Color3.fromRGB(230, 230, 240), Enum.PartType.Cylinder)
		local m = templates[def.Id]:Clone()
		m:PivotTo(CFrame.lookAt(pos + Vector3.new(0, 2, 0), Vector3.new(0, 2, 0)))
		m.Parent = lobby
		local tag = def.Unlock == "Free" and "Starter" or def.Unlock == "Research" and ("Research $" .. def.ResearchCost) or "Robux Store"
		sign(lobby, ped, def.Name .. "\n" .. tag, Vector3.new(0, 7, 0), def.Unlock == "Robux" and Color3.fromRGB(255, 220, 80) or Color3.new(1, 1, 1), UDim2.fromOffset(160, 50))
	end

	-- trees, flowers & tents around the edge
	for i = 1, 46 do
		local a = rng:NextNumber(0, math.pi * 2)
		local r = rng:NextNumber(66, 82)
		local pos = Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
		if math.abs(pos.X) > 12 or pos.Z > 0 then
			local t = Builder.Tree(rng, rng:NextNumber(0.8, 1.2))
			t:PivotTo(CFrame.new(pos) * CFrame.Angles(0, rng:NextNumber(0, 6), 0))
			t.Parent = lobby
		end
	end
	for i = 1, 30 do
		local a = rng:NextNumber(0, math.pi * 2)
		local r = rng:NextNumber(26, 64)
		local pos = Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
		local f = (i % 3 == 0) and Builder.Bush(rng) or Builder.Flowers(rng)
		f:PivotTo(CFrame.new(pos))
		f.Parent = lobby
	end
	local title = block(lobby, "TitlePost", Vector3.new(1, 1, 1), CFrame.new(0, 0, 0), Color3.new(1, 1, 1))
	title.Transparency = 1
	title.CanCollide = false
	sign(lobby, title, "MINI ARMY TD", Vector3.new(0, 24, 0), Color3.fromRGB(255, 220, 70), UDim2.fromOffset(520, 120))
end

local spawnLoc = workspace:FindFirstChildOfClass("SpawnLocation")
if not spawnLoc then
	spawnLoc = Instance.new("SpawnLocation")
	spawnLoc.Anchored = true
	spawnLoc.Size = Vector3.new(8, 1, 8)
	spawnLoc.CFrame = CFrame.new(0, 0.5, 0)
	spawnLoc.Parent = workspace
end
spawnLoc.Color = Color3.fromRGB(255, 200, 60)
spawnLoc.Material = Enum.Material.SmoothPlastic
spawnLoc.Neutral = true
spawnLoc.Duration = 0

---------------------------------------------------------------------------
-- SESSIONS (one private arena per player)
---------------------------------------------------------------------------
local sessions = {} -- [player] = S
local slotsUsed = {}

local function fx(S, ...)
	Effect:FireClient(S.player, ...)
end
local function notify(S, text, kind)
	Notify:FireClient(S.player, text, kind)
end

local function earn(S, amount)
	S.match.Money.Value += amount
	local cash = addCash(S.player, amount)
	S.match.Earned.Value += cash
end

local function buildArenaWorld(S)
	local O = S.origin
	local arena = Instance.new("Folder")
	arena.Name = "Arena_" .. S.player.UserId
	local map = Instance.new("Folder"); map.Name = "Map"; map.Parent = arena
	local scenery = Instance.new("Folder"); scenery.Name = "Scenery"; scenery.Parent = arena
	local hqF = Instance.new("Folder"); hqF.Name = "HQs"; hqF.Parent = arena
	local unitF = Instance.new("Folder"); unitF.Name = "Units"; unitF.Parent = arena
	local enemyF = Instance.new("Folder"); enemyF.Name = "Enemies"; enemyF.Parent = arena
	S.folder, S.map, S.scenery, S.hqFolder, S.unitFolder, S.enemyFolder = arena, map, scenery, hqF, unitF, enemyF

	local rng = Random.new()
	block(map, "Ground", Vector3.new(500, 2, 500), CFrame.new(O + Vector3.new(0, -1, 0)), Color3.fromRGB(122, 208, 88))
	block(map, "Plaza", Vector3.new(0.2, 26, 26), CFrame.new(O + Vector3.new(0, 0.05, 0)) * VCYL, Color3.fromRGB(240, 225, 180), Enum.PartType.Cylinder)
	-- light grass patches & sandy dirt spots for a cartoon look
	for i = 1, 30 do
		local d = rng:NextNumber(10, 28)
		local p = block(map, "Patch", Vector3.new(0.2, d, d), CFrame.new(O + Vector3.new(rng:NextNumber(-150, 150), 0.02 + i * 0.001, rng:NextNumber(-150, 150))) * VCYL,
			i % 3 == 0 and Color3.fromRGB(236, 214, 150) or Color3.fromRGB(150, 225, 100), Enum.PartType.Cylinder)
		p.CanCollide = false
	end
	-- deploy boundary ring
	local ring = block(map, "DeployRing", Vector3.new(0.12, Config.BuildRadius * 2 + 1, Config.BuildRadius * 2 + 1), CFrame.new(O + Vector3.new(0, 0.03, 0)) * VCYL, Color3.fromRGB(255, 255, 255), Enum.PartType.Cylinder)
	ring.Transparency = 0.8
	ring.CanCollide = false
	ring.CanQuery = false
	local inner = block(map, "DeployInner", Vector3.new(0.13, Config.BuildRadius * 2 - 1, Config.BuildRadius * 2 - 1), CFrame.new(O + Vector3.new(0, 0.035, 0)) * VCYL, Color3.fromRGB(122, 208, 88), Enum.PartType.Cylinder)
	inner.CanCollide = false
	inner.CanQuery = false

	S.blockers = {}
	-- THE FOREST: a dense ring of trees where the enemy comes from
	local placed = {}
	local tries = 0
	while #placed < 190 and tries < 2500 do
		tries += 1
		local a = rng:NextNumber(0, math.pi * 2)
		local r = rng:NextNumber(Config.ForestInner, Config.ForestOuter)
		local pos = Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
		local ok = true
		for _, q in ipairs(placed) do
			if (q - pos).Magnitude < 7 then ok = false break end
		end
		if ok then
			table.insert(placed, pos)
			local t = Builder.Tree(rng)
			t:PivotTo(CFrame.new(O + pos) * CFrame.Angles(0, rng:NextNumber(0, 6), 0))
			for _, part in ipairs(t:GetDescendants()) do
				if part:IsA("BasePart") then part.CanCollide = false end
			end
			t.Parent = scenery
		end
		if tries % 300 == 0 then task.wait() end
	end
	-- bushes & mushrooms along the forest edge
	for i = 1, 70 do
		local a = rng:NextNumber(0, math.pi * 2)
		local r = rng:NextNumber(Config.ForestInner - 8, Config.ForestInner + 6)
		local m = (i % 5 == 0) and Builder.Mushroom(rng) or Builder.Bush(rng)
		m:PivotTo(CFrame.new(O + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)))
		for _, part in ipairs(m:GetDescendants()) do
			if part:IsA("BasePart") then part.CanCollide = false end
		end
		m.Parent = scenery
	end
	-- decorations inside the battlefield
	local kinds = { "Tree", "Bush", "Bush", "Rock", "Flowers", "Flowers", "Flowers", "SandbagWall", "CrateStack", "Tent", "Mushroom" }
	local count, guard = 0, 0
	while count < 60 and guard < 800 do
		guard += 1
		local pos = Vector3.new(rng:NextNumber(-148, 148), 0, rng:NextNumber(-148, 148))
		local ok = pos.Magnitude > 22 and pos.Magnitude < Config.ForestInner - 12
		for _, hq in ipairs(Config.HQs) do
			if (pos - hq.Position).Magnitude < 24 then ok = false end
		end
		for _, b in ipairs(S.blockers) do
			if (O + pos - b[1]).Magnitude < b[2] + 6 then ok = false end
		end
		if ok then
			local kind = kinds[rng:NextInteger(1, #kinds)]
			local m, r = Builder[kind](rng)
			m:PivotTo(CFrame.new(O + pos) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0))
			m.Parent = scenery
			if r > 0 then table.insert(S.blockers, { O + pos, r }) end
			count += 1
		end
	end
	if S.alive then arena.Parent = arenasFolder else arena:Destroy() end
end

local function buildHQs(S)
	S.hqFolder:ClearAllChildren()
	S.hqs = {}
	local prof = profiles[S.player]
	local fort = prof and (prof.Upgrades.Fortify or 0) or 0
	local maxHp = math.floor(Config.HQHealth * (1 + 0.25 * fort))
	for _, info in ipairs(Config.HQs) do
		local pos = S.origin + info.Position
		local m = Builder.HQ(info.Name)
		m:PivotTo(CFrame.lookAt(pos, pos + flat(info.Position).Unit))
		m:SetAttribute("HQName", info.Name)
		m:SetAttribute("Health", maxHp)
		m:SetAttribute("MaxHealth", maxHp)
		m.Parent = S.hqFolder
		local h = { model = m, name = info.Name, pos = pos, hp = maxHp, maxHp = maxHp, alive = true }
		h.bar = makeBar(m.PrimaryPart, 27, 12, info.Name)
		setBar(h.bar, 1, ("%s  %d/%d"):format(info.Name, maxHp, maxHp))
		table.insert(S.hqs, h)
	end
end

local function aliveHQCount(S)
	local n = 0
	for _, h in ipairs(S.hqs) do if h.alive then n += 1 end end
	return n
end

local function nearestHQ(S, pos)
	local best, bestD = nil, math.huge
	for _, h in ipairs(S.hqs) do
		if h.alive then
			local d = (flat(pos) - flat(h.pos)).Magnitude
			if d < bestD then best, bestD = h, d end
		end
	end
	return best
end

local function endMatch(S, victory)
	if S.gameOver then return end
	S.gameOver = true
	S.match.Status.Value = victory and "Victory" or "GameOver"
	if victory then
		local bonus = 2000
		earn(S, bonus)
		notify(S, "VICTORY! +$" .. bonus .. " bonus Cash!", "good")
	else
		notify(S, "All HQ towers have fallen...", "bad")
	end
	task.spawn(saveProfile, S.player)
end

local function destroyHQ(S, h)
	h.alive = false
	h.hp = 0
	local m = h.model
	local center = h.pos + Vector3.new(0, 8, 0)
	fx(S, "Explosion", center, 14, "BigBoom")
	task.delay(0.3, function() fx(S, "Explosion", center + Vector3.new(0, 6, 0), 10, "Explosion") end)
	for _, p in ipairs(m:GetDescendants()) do
		if p:IsA("BasePart") and p.Name ~= "Root" then
			if p.Position.Y - S.origin.Y > 3 then
				p.Anchored = false
				p.CanCollide = true
				p.Color = p.Color:Lerp(Color3.fromRGB(30, 28, 26), 0.75)
				p.AssemblyLinearVelocity = Vector3.new(math.random(-25, 25), math.random(10, 35), math.random(-25, 25))
				Debris:AddItem(p, 8)
			else
				p.Color = p.Color:Lerp(Color3.fromRGB(30, 28, 26), 0.6)
			end
		end
	end
	local smoke = Instance.new("Smoke")
	smoke.Size = 12
	smoke.RiseVelocity = 8
	smoke.Color = Color3.fromRGB(40, 40, 40)
	smoke.Parent = m.PrimaryPart
	if h.bar then h.bar:Destroy() h.bar = nil end
	m:SetAttribute("Health", 0)
	notify(S, h.name .. " has been DESTROYED!", "bad")
	if aliveHQCount(S) == 0 then endMatch(S, false) end
end

local function damageHQ(S, h, dmg)
	if not h.alive or S.gameOver then return end
	h.hp -= dmg
	h.model:SetAttribute("Health", math.max(0, math.floor(h.hp)))
	setBar(h.bar, h.hp / h.maxHp, ("%s  %d/%d"):format(h.name, math.max(0, math.floor(h.hp)), h.maxHp))
	if h.hp <= h.maxHp * 0.5 and not h.burning then
		h.burning = true
		local f = Instance.new("Fire")
		f.Size = 6
		f.Parent = h.model:FindFirstChild("Hut") or h.model.PrimaryPart
		notify(S, h.name .. " is under heavy fire!", "warning")
	end
	if h.hp <= 0 then destroyHQ(S, h) end
end

---------------------------------------------------------------------------
-- Units
---------------------------------------------------------------------------
local function applyUnitStats(u)
	local stats = Config.GetStats(u.def, u.level)
	u.damage, u.range, u.fireRate = stats.Damage, stats.Range, stats.FireRate
	u.maxHp = stats.MaxHP
	u.hp = u.maxHp
	local m = u.model
	m:SetAttribute("Level", u.level)
	m:SetAttribute("Damage", u.damage)
	m:SetAttribute("Range", u.range)
	m:SetAttribute("FireRate", u.fireRate)
	m:SetAttribute("MaxHP", u.maxHp)
	m:SetAttribute("HP", u.hp)
	m:SetAttribute("UpgradeCost", Config.UpgradeCost(u.def, u.level))
	m:SetAttribute("SellValue", math.floor(u.invested * Config.SellRefund))
	setBar(u.bar, 1)
	local rank = m:FindFirstChild("Rank", true)
	if rank then rank.Text = string.rep("★", u.level) end
end

local function createUnit(S, def, pos)
	S.nextUnitId += 1
	local model = templates[def.Id]:Clone()
	local outward = flat(pos - S.origin)
	outward = outward.Magnitude > 1 and outward.Unit or Vector3.new(0, 0, -1)
	model:PivotTo(CFrame.lookAt(pos, pos + outward))
	model.Name = def.Id .. "_" .. S.nextUnitId
	model:SetAttribute("UnitId", S.nextUnitId)
	model:SetAttribute("Type", def.Id)
	model:SetAttribute("Post", pos)
	model:SetAttribute("Leash", def.Leash or 0)
	model.Parent = S.unitFolder

	local root = model.PrimaryPart
	local aim = model:FindFirstChild("Aim")
	local u = {
		model = model, def = def, level = 1, invested = def.Cost, root = root, aim = aim,
		cooldown = 0.3, hp = def.HP, maxHp = def.HP, angle = math.random() * math.pi * 2,
		target = nil, think = 0, post = pos, dest = nil, wanderTimer = math.random() * 2,
		t = math.random() * 10, regenTick = 0,
	}
	if aim then u.aimOffset = root.CFrame:PointToObjectSpace(aim.Position) end
	local barParent = root
	if def.HP > 0 then
		u.bar = makeBar(barParent, def.BarHeight, def.Footprint * 1.6)
	else
		local bb = Instance.new("BillboardGui")
		bb.Name = "HPBar"
		bb.Size = UDim2.new(4, 0, 0.8, 0)
		bb.StudsOffsetWorldSpace = Vector3.new(0, 3, 0)
		bb.AlwaysOnTop = true
		bb.MaxDistance = 220
		bb.Parent = barParent
		u.bar = nil
		u.tag = bb
	end
	local rank = Instance.new("TextLabel")
	rank.Name = "Rank"
	rank.BackgroundTransparency = 1
	rank.AnchorPoint = Vector2.new(0.5, 1)
	rank.Position = def.HP > 0 and UDim2.new(0.5, 0, 0, -1) or UDim2.fromScale(0.5, 1)
	rank.Size = def.HP > 0 and UDim2.new(1, 0, 1.6, 0) or UDim2.fromScale(1, 1)
	rank.TextScaled = true
	rank.Font = Enum.Font.FredokaOne
	rank.TextColor3 = Color3.fromRGB(255, 215, 70)
	rank.TextStrokeTransparency = 0.2
	rank.Parent = u.bar or u.tag
	S.units[model] = u
	applyUnitStats(u)
	fx(S, "Place", pos, def.Id)
	return u
end

local function removeUnit(S, u, destroyed)
	S.units[u.model] = nil
	if destroyed then
		fx(S, "Explosion", u.root.Position + Vector3.new(0, 1, 0), u.def.Footprint * 2, "Explosion")
		fx(S, "Sound", u.root.Position, "UnitDeath")
		for _, p in ipairs(u.model:GetDescendants()) do
			if p:IsA("BasePart") then p.Color = p.Color:Lerp(Color3.fromRGB(25, 25, 25), 0.6) end
		end
		local bar = u.model:FindFirstChild("HPBar", true)
		if bar then bar:Destroy() end
		TweenService:Create(u.root, TweenInfo.new(0.5), { CFrame = u.root.CFrame * CFrame.new(0, -0.6, 0) * CFrame.Angles(math.rad(80), 0, 0) }):Play()
		Debris:AddItem(u.model, 2)
	else
		u.model:Destroy()
	end
end

local function damageUnit(S, u, dmg)
	if not S.units[u.model] or u.def.HP <= 0 then return end
	u.hp -= dmg
	u.model:SetAttribute("HP", math.max(0, math.floor(u.hp)))
	setBar(u.bar, u.hp / u.maxHp)
	if u.hp <= 0 then
		notify(S, "Your " .. u.def.Name .. " was destroyed!", "bad")
		removeUnit(S, u, true)
	end
end

---------------------------------------------------------------------------
-- Enemies
---------------------------------------------------------------------------
local function killEnemy(S, e)
	if not S.enemies[e.model] then return end
	S.enemies[e.model] = nil
	earn(S, e.def.Reward)
	S.match.Kills.Value += 1
	local pos = e.root.Position
	if e.def.Big then
		fx(S, "Explosion", pos + Vector3.new(0, 1.5, 0), 8, "BigBoom")
	else
		fx(S, "Death", pos, e.def.Reward)
	end
	local bar = e.model:FindFirstChild("HPBar", true)
	if bar then bar:Destroy() end
	for _, p in ipairs(e.model:GetDescendants()) do
		if p:IsA("BasePart") then p.Color = p.Color:Lerp(Color3.fromRGB(60, 60, 60), e.def.Big and 0.7 or 0.25) end
	end
	if not e.def.Big then
		TweenService:Create(e.root, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			CFrame = e.root.CFrame * CFrame.new(0, 0.25, 0) * CFrame.Angles(math.rad(-88), 0, 0),
		}):Play()
	end
	Debris:AddItem(e.model, e.def.Big and 4 or 1.6)
end

local function damageEnemy(S, e, dmg)
	if not S.enemies[e.model] then return end
	e.hp -= dmg
	setBar(e.bar, e.hp / e.maxHp)
	if e.hp <= 0 then killEnemy(S, e) end
end

local function splashEnemies(S, pos, radius, dmg)
	for _, e in pairs(S.enemies) do
		local d = (flat(e.root.Position) - flat(pos)).Magnitude
		if d <= radius then
			damageEnemy(S, e, dmg * (1 - 0.5 * d / radius))
		end
	end
end

local function spawnEnemy(S, id, hpMult)
	local def = Config.Enemies[id]
	local angle = math.random() * math.pi * 2
	local r = Config.SpawnRadius + math.random(-14, 22)
	local pos = S.origin + Vector3.new(math.cos(angle) * r, 0, math.sin(angle) * r)
	local model = Builder.BuildEnemy(id)
	model:PivotTo(CFrame.lookAt(pos, S.origin))
	model:SetAttribute("EnemyType", id)
	model.Parent = S.enemyFolder
	local hp = math.floor(def.HP * hpMult)
	local e = {
		model = model, def = def, root = model.PrimaryPart, hp = hp, maxHp = hp,
		speed = def.Speed * (0.9 + math.random() * 0.2), cooldown = math.random() * def.FireRate,
		offset = Vector3.new(math.random(-40, 40) / 10, 0, math.random(-40, 40) / 10),
		think = 0, t = math.random() * 10, distToGoal = math.huge,
	}
	e.bar = makeBar(e.root, def.Big and 4.5 or (3.4 * (id == "Heavy" and 1.35 or 1)), def.Big and 5 or 2)
	S.enemies[model] = e
end

local function enemyCount(S)
	local n = 0
	for _ in pairs(S.enemies) do n += 1 end
	return n
end

---------------------------------------------------------------------------
-- Combat
---------------------------------------------------------------------------
local function muzzlePos(model, fallback)
	local att = model:FindFirstChild("Muzzle", true)
	return att and att.WorldPosition or fallback
end

local function faceTowards(part, targetPos)
	local p = part.Position
	local t = Vector3.new(targetPos.X, p.Y, targetPos.Z)
	if (t - p).Magnitude > 0.05 then
		part.CFrame = CFrame.lookAt(p, t)
	end
end

local function findEnemyFor(S, origin, range)
	local best, bestScore = nil, math.huge
	for _, e in pairs(S.enemies) do
		local d = (flat(e.root.Position) - flat(origin)).Magnitude
		if d <= range and e.distToGoal < bestScore then
			best, bestScore = e, e.distToGoal
		end
	end
	return best
end

local function unitFire(S, u, e)
	local def = u.def
	local tpos = e.root.Position + Vector3.new(0, e.def.HitHeight, 0)
	local from = muzzlePos(u.model, (u.aim or u.root).Position + Vector3.new(0, 1.6, 0))
	local dmg = u.damage
	if def.Id == "Bomber" then
		local base = flat(tpos) + Vector3.new(0, S.origin.Y, 0)
		for i = 1, def.Bombs do
			local spot = base + Vector3.new(math.random(-6, 6), 0, math.random(-6, 6))
			task.delay(0.15 * (i - 1), function()
				fx(S, "Bomb", from, spot, 0.8)
				task.delay(0.8, function()
					if not S.alive then return end
					fx(S, "Explosion", spot + Vector3.new(0, 1, 0), def.Splash * 0.7, i == 1 and "BigBoom" or "Explosion")
					splashEnemies(S, spot, def.Splash, dmg)
				end)
			end)
		end
	elseif def.Chain then
		-- star shield bounces between enemies
		local points = { from }
		local hit = { [e] = true }
		local cur = e
		damageEnemy(S, e, dmg)
		table.insert(points, tpos)
		for _ = 2, def.Chain do
			local nextE, best = nil, 16
			for _, other in pairs(S.enemies) do
				if not hit[other] then
					local d = (other.root.Position - cur.root.Position).Magnitude
					if d < best then nextE, best = other, d end
				end
			end
			if not nextE then break end
			hit[nextE] = true
			table.insert(points, nextE.root.Position + Vector3.new(0, nextE.def.HitHeight, 0))
			damageEnemy(S, nextE, dmg * 0.8)
			cur = nextE
		end
		table.insert(points, from)
		fx(S, "Shield", points, def.Sound)
	elseif def.Splash then
		local isShell = def.Id == "Tank"
		local travel = isShell and 0.18 or (def.Id == "Jet" and 0.45 or 0.35)
		fx(S, isShell and "Shell" or "Missile", from, tpos, def.Sound)
		task.delay(travel, function()
			if not S.alive then return end
			fx(S, "Explosion", tpos, def.Splash * 0.6, "Explosion")
			splashEnemies(S, tpos, def.Splash, dmg)
		end)
	else
		fx(S, "Shot", from, tpos, def.Sound, def.Tracer)
		damageEnemy(S, e, dmg)
	end
end

local function enemyFire(S, e, targetPos, onHit)
	local def = e.def
	local from = muzzlePos(e.model, e.root.Position + Vector3.new(0, 1.6, 0))
	if def.Splash then
		fx(S, def.Big and "Shell" or "Missile", from, targetPos, def.Sound, true)
		task.delay(def.Big and 0.18 or 0.45, function()
			if not S.alive then return end
			fx(S, "Explosion", targetPos, def.Splash * 0.6, "Explosion")
			onHit()
		end)
	else
		fx(S, "Shot", from, targetPos, def.Sound, Color3.fromRGB(255, 90, 70))
		onHit()
	end
end

-- move a unit's root (and its turret/gunner) toward dest, staying on its leash
local function moveUnit(u, dest, dt, faceDir)
	local root = u.root
	local pos = root.Position
	local groundY = u.post.Y
	local to = flat(dest - pos)
	local dist = to.Magnitude
	if dist < 0.4 then return false end
	local dir = to.Unit
	local step = math.min(u.def.MoveSpeed * dt, dist)
	local newPos = Vector3.new(pos.X, groundY, pos.Z) + dir * step
	u.t += dt
	local isVehicle = u.aim ~= nil
	local bob = isVehicle and 0 or math.abs(math.sin(u.t * 10)) * 0.2
	local look = faceDir or dir
	root.CFrame = CFrame.lookAt(newPos + Vector3.new(0, bob, 0), newPos + Vector3.new(0, bob, 0) + look)
	if u.aim then
		local aimPos = root.CFrame:PointToWorldSpace(u.aimOffset)
		u.aim.CFrame = u.aim.CFrame - u.aim.Position + aimPos
	end
	return true
end

local function clampToLeash(u, p)
	local off = flat(p - u.post)
	local leash = u.def.Leash
	if off.Magnitude > leash then
		off = off.Unit * leash
	end
	return u.post + off
end

local function updateSession(S, dt)
	-- PLAYER UNITS
	for _, u in pairs(S.units) do
		local def = u.def
		u.cooldown -= dt
		local origin = u.root.Position
		if def.Orbit then
			u.angle += dt * (def.Id == "Bomber" and 0.35 or 0.75)
			local pos = origin + Vector3.new(math.cos(u.angle) * def.Orbit, def.Altitude, math.sin(u.angle) * def.Orbit)
			local tangent = Vector3.new(-math.sin(u.angle), 0, math.cos(u.angle))
			u.aim.CFrame = CFrame.lookAt(pos, pos + tangent) * CFrame.Angles(0, 0, math.rad(def.Id == "Bomber" and 12 or 28))
		end
		if def.Regen and u.hp < u.maxHp then
			u.hp = math.min(u.maxHp, u.hp + def.Regen * dt)
			u.regenTick -= dt
			if u.regenTick <= 0 then
				u.regenTick = 0.5
				setBar(u.bar, u.hp / u.maxHp)
				u.model:SetAttribute("HP", math.floor(u.hp))
			end
		end
		u.think -= dt
		if u.think <= 0 then
			u.think = 0.15
			u.target = findEnemyFor(S, def.Orbit and origin or u.root.Position, u.range)
			u.chase = nil
			if not u.target and (def.Leash or 0) > 0 then
				u.chase = findEnemyFor(S, u.post, u.range + def.Leash)
			end
		end
		local e = u.target
		if e and not S.enemies[e.model] then e = nil u.target = nil end
		if e then
			if not def.Orbit then
				if u.aim then
					faceTowards(u.aim, e.root.Position)
				else
					faceTowards(u.root, e.root.Position)
				end
			end
			if u.cooldown <= 0 then
				u.cooldown = u.fireRate
				unitFire(S, u, e)
			end
		elseif (def.Leash or 0) > 0 then
			local chase = u.chase
			if chase and S.enemies[chase.model] then
				moveUnit(u, clampToLeash(u, chase.root.Position), dt)
			else
				u.wanderTimer -= dt
				if u.wanderTimer <= 0 or not u.dest then
					u.wanderTimer = 2 + math.random() * 3
					local a = math.random() * math.pi * 2
					local r = math.random() * def.Leash * 0.8
					u.dest = u.post + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
				end
				moveUnit(u, u.dest, dt * 0.6)
			end
		end
	end

	-- ENEMIES
	for _, e in pairs(S.enemies) do
		local root = e.root
		local pos = root.Position
		e.t += dt
		e.cooldown -= dt
		e.think -= dt
		if e.think <= 0 then
			e.think = 0.25
			e.goal = nearestHQ(S, pos)
			local bestU, bestD = nil, e.def.Range
			for _, u in pairs(S.units) do
				if u.def.HP > 0 then
					local d = (flat(u.root.Position) - flat(pos)).Magnitude - u.def.Footprint
					if d < bestD then bestU, bestD = u, d end
				end
			end
			e.unitTarget = bestU
		end
		local goal = e.goal
		if goal and not goal.alive then goal = nil end
		if goal then
			local goalPos = goal.pos + e.offset
			local toGoal = flat(goalPos - pos)
			local dist = toGoal.Magnitude
			e.distToGoal = dist
			local ut = e.unitTarget
			if ut and not S.units[ut.model] then ut = nil e.unitTarget = nil end
			if ut then
				faceTowards(root, ut.root.Position)
				if e.cooldown <= 0 then
					e.cooldown = e.def.FireRate
					local dmg = e.def.Damage
					local tpos = ut.root.Position + Vector3.new(0, 1.2, 0)
					enemyFire(S, e, tpos, function()
						if e.def.Splash then
							for _, u2 in pairs(S.units) do
								if (flat(u2.root.Position) - flat(tpos)).Magnitude <= e.def.Splash then
									damageUnit(S, u2, dmg)
								end
							end
						else
							damageUnit(S, ut, dmg)
						end
					end)
				end
			elseif dist <= e.def.Range + Config.HQRadius then
				faceTowards(root, goal.pos)
				if e.cooldown <= 0 then
					e.cooldown = e.def.FireRate
					local dmg = e.def.Damage
					local tpos = goal.pos + Vector3.new(math.random(-2, 2), math.random(3, 12), math.random(-2, 2))
					enemyFire(S, e, tpos, function() damageHQ(S, goal, dmg) end)
				end
			else
				local dir = toGoal.Unit
				local step = math.min(e.speed * dt, dist)
				local newPos = Vector3.new(pos.X, S.origin.Y, pos.Z) + dir * step
				local bob = e.def.Big and 0 or math.abs(math.sin(e.t * e.speed * 1.4)) * 0.18
				root.CFrame = CFrame.lookAt(newPos + Vector3.new(0, bob, 0), newPos + Vector3.new(0, bob, 0) + dir)
			end
		end
	end

	S.match.EnemiesLeft.Value = enemyCount(S) + S.toSpawn
end

RunService.Heartbeat:Connect(function(dt)
	for _, S in pairs(sessions) do
		if S.alive and not S.gameOver then
			local ok, err = pcall(updateSession, S, dt)
			if not ok then warn("Session update error:", err) end
		end
	end
end)

---------------------------------------------------------------------------
-- Session lifecycle
---------------------------------------------------------------------------
local function teleportTo(player, pos)
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if hrp then
		hrp.AssemblyLinearVelocity = Vector3.zero
		char:PivotTo(CFrame.new(pos + Vector3.new(0, 4, 0)))
	end
end

local function runWave(S, n)
	S.match.Wave.Value = n
	S.match.Status.Value = "Wave"
	local list, interval, hpMult = Config.GetWave(n)
	S.toSpawn = #list
	notify(S, ("WAVE %d - they're coming out of the forest!"):format(n), "warning")
	fx(S, "Sound", nil, "WaveStart")
	if table.find(list, "Tank") then
		task.delay(2, function() if S.alive then notify(S, "Enemy armor spotted!", "bad") end end)
	end
	for _, id in ipairs(list) do
		if S.gameOver or not S.alive then return end
		spawnEnemy(S, id, hpMult)
		S.toSpawn -= 1
		task.wait(interval)
	end
	while S.alive and not S.gameOver and enemyCount(S) > 0 do
		task.wait(0.5)
	end
	if S.gameOver or not S.alive then return end
	local bonus = 100 + n * 25
	earn(S, bonus)
	notify(S, ("Wave %d cleared! +$%d bonus"):format(n, bonus), "good")
	if n >= Config.MaxWaves then endMatch(S, true) end
end

local function endSession(player)
	local S = sessions[player]
	if not S then return end
	S.alive = false
	sessions[player] = nil
	slotsUsed[S.slot] = nil
	if S.folder then S.folder:Destroy() end
	if player.Parent then
		local m = player.Match
		m.Status.Value = "Lobby"
		m.Money.Value = 0
		m.Wave.Value = 0
		m.EnemiesLeft.Value = 0
		player:SetAttribute("Arena", nil)
		player:SetAttribute("ArenaOrigin", nil)
		teleportTo(player, spawnLoc.Position)
		task.spawn(saveProfile, player)
	end
end

startSession = function(player)
	if sessions[player] or not profiles[player] then return end
	local slot = 1
	while slotsUsed[slot] do slot += 1 end
	slotsUsed[slot] = player
	local S = {
		player = player, slot = slot, origin = Vector3.new(slot * Config.ArenaSpacing, 0, 0),
		units = {}, enemies = {}, hqs = {}, nextUnitId = 0, toSpawn = 0,
		gameOver = false, alive = true, skip = false, match = player.Match,
	}
	sessions[player] = S
	local prof = profiles[player]
	S.match.Status.Value = "Loading"
	buildArenaWorld(S)
	buildHQs(S)
	if not S.alive then return end
	local m = S.match
	m.Money.Value = Config.StartingMoney + 100 * (prof.Upgrades.WarBonds or 0)
	m.Wave.Value = 0
	m.Kills.Value = 0
	m.Earned.Value = 0
	m.EnemiesLeft.Value = 0
	player:SetAttribute("Arena", S.folder.Name)
	player:SetAttribute("ArenaOrigin", S.origin)
	teleportTo(player, S.origin)
	notify(S, "Deploy troops to protect all 4 HQ towers. Enemies come from the forest!", "info")

	task.spawn(function()
		while S.alive do
			if S.gameOver then
				repeat task.wait(0.5) until not S.alive
				return
			end
			m.Status.Value = "Intermission"
			S.skip = false
			local t = m.Wave.Value == 0 and Config.FirstIntermission or Config.IntermissionTime
			while t > 0 and not S.skip and S.alive and not S.gameOver do
				m.Countdown.Value = t
				task.wait(1)
				t -= 1
			end
			m.Countdown.Value = 0
			if S.alive and not S.gameOver then
				runWave(S, m.Wave.Value + 1)
			end
		end
	end)
end

PlayGame.OnServerEvent:Connect(function(player)
	startSession(player)
end)

LeaveGame.OnServerEvent:Connect(function(player)
	endSession(player)
end)

StartWave.OnServerEvent:Connect(function(player)
	local S = sessions[player]
	if S and S.match.Status.Value == "Intermission" then S.skip = true end
end)

---------------------------------------------------------------------------
-- Unit actions
---------------------------------------------------------------------------
local function unitCount(S)
	local n = 0
	for _ in pairs(S.units) do n += 1 end
	return n
end

PlaceUnit.OnServerInvoke = function(player, unitId, pos)
	local S = sessions[player]
	if not S or S.gameOver then return false, "Not in a match" end
	if typeof(pos) ~= "Vector3" or type(unitId) ~= "string" then return false, "Invalid request" end
	local def = Config.UnitsById[unitId]
	if not def then return false, "Unknown unit" end
	if not player.Data.Unlocked[def.Id].Value then
		return false, def.Unlock == "Robux" and "Unlock this in the Robux Store!" or "Research this in the lobby first!"
	end
	if S.match.Money.Value < def.Cost then return false, "Not enough money! Need $" .. def.Cost end
	if unitCount(S) >= Config.MaxUnits then return false, "Unit limit reached" end
	local rel = flat(pos - S.origin)
	if rel.Magnitude > Config.BuildRadius then return false, "Too far out - that's the enemy forest!" end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { S.map }
	local hit = workspace:Raycast(Vector3.new(pos.X, S.origin.Y + 60, pos.Z), Vector3.new(0, -120, 0), params)
	if not hit then return false, "Can't place there" end
	local p = Vector3.new(hit.Position.X, S.origin.Y, hit.Position.Z)
	local fp = def.Footprint
	if rel.Magnitude < 4 + fp then return false, "Keep the drop zone clear" end
	for _, h in ipairs(S.hqs) do
		if (flat(p) - flat(h.pos)).Magnitude < 9 + fp then return false, "Too close to " .. h.name end
	end
	for _, u in pairs(S.units) do
		if (flat(p) - flat(u.post)).Magnitude < fp + u.def.Footprint then return false, "Too close to another unit" end
	end
	for _, b in ipairs(S.blockers) do
		if (flat(p) - flat(b[1])).Magnitude < fp + b[2] then return false, "Something is in the way" end
	end
	S.match.Money.Value -= def.Cost
	createUnit(S, def, p)
	return true
end

local function findUnit(S, id)
	for _, u in pairs(S.units) do
		if u.model:GetAttribute("UnitId") == id then return u end
	end
end

UpgradeUnit.OnServerInvoke = function(player, id)
	local S = sessions[player]
	if not S then return false, "Not in a match" end
	local u = findUnit(S, id)
	if not u then return false, "Unit not found" end
	if u.level >= Config.MaxLevel then return false, "Already max rank" end
	local cost = Config.UpgradeCost(u.def, u.level)
	if S.match.Money.Value < cost then return false, "Not enough money! Need $" .. cost end
	S.match.Money.Value -= cost
	u.invested += cost
	u.level += 1
	applyUnitStats(u)
	fx(S, "Upgrade", u.root.Position)
	return true
end

SellUnit.OnServerInvoke = function(player, id)
	local S = sessions[player]
	if not S then return false, "Not in a match" end
	local u = findUnit(S, id)
	if not u then return false, "Unit not found" end
	local refund = math.floor(u.invested * Config.SellRefund)
	S.match.Money.Value += refund
	fx(S, "Sell", u.root.Position, refund)
	removeUnit(S, u, false)
	return true, refund
end

---------------------------------------------------------------------------
-- Players
---------------------------------------------------------------------------
local function onPlayerAdded(player)
	player.CameraMaxZoomDistance = 300
	makeFolders(player)
	loadProfile(player)
	player.CharacterAdded:Connect(function(char)
		local S = sessions[player]
		if S then
			task.wait(0.2)
			teleportTo(player, S.origin)
		end
	end)
	task.delay(3, function()
		if player.Parent then
			Notify:FireClient(player, "Welcome, Commander! Research new troops in the Lab, then step on PLAY.", "info")
		end
	end)
end
Players.PlayerAdded:Connect(onPlayerAdded)
for _, p in ipairs(Players:GetPlayers()) do
	task.spawn(onPlayerAdded, p)
end

Players.PlayerRemoving:Connect(function(player)
	endSession(player)
	saveProfile(player)
	profiles[player] = nil
end)

game:BindToClose(function()
	for _, player in ipairs(Players:GetPlayers()) do
		saveProfile(player)
	end
end)
