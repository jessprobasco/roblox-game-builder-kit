-- ClientUI (LocalScript in StarterPlayerScripts)
-- Lobby (Research Lab, Robux Store, Play), match HUD, placement, effects and sounds.

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local UIS = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local MarketplaceService = game:GetService("MarketplaceService")
local ProximityPromptService = game:GetService("ProximityPromptService")

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local Config = require(RS:WaitForChild("Config"))
local Remotes = RS:WaitForChild("Remotes")
local Templates = RS:WaitForChild("Templates")
local Effect = Remotes:WaitForChild("Effect")
local Notify = Remotes:WaitForChild("Notify")
local PlaceUnit = Remotes:WaitForChild("PlaceUnit")
local UpgradeUnit = Remotes:WaitForChild("UpgradeUnit")
local SellUnit = Remotes:WaitForChild("SellUnit")
local StartWave = Remotes:WaitForChild("StartWave")
local PlayGame = Remotes:WaitForChild("PlayGame")
local LeaveGame = Remotes:WaitForChild("LeaveGame")
local ResearchRF = Remotes:WaitForChild("Research")
local TestBuyPass = Remotes:WaitForChild("TestBuyPass")

local Data = player:WaitForChild("Data")
local Unlocked = Data:WaitForChild("Unlocked")
local UpgradesF = Data:WaitForChild("Upgrades")
local PassesF = Data:WaitForChild("Passes")
local Cash = player:WaitForChild("leaderstats"):WaitForChild("Cash")
local Match = player:WaitForChild("Match")
local Money = Match:WaitForChild("Money")
local Wave = Match:WaitForChild("Wave")
local EnemiesLeft = Match:WaitForChild("EnemiesLeft")
local Status = Match:WaitForChild("Status")
local Countdown = Match:WaitForChild("Countdown")
local Kills = Match:WaitForChild("Kills")
local Earned = Match:WaitForChild("Earned")

local function getArena()
	local name = player:GetAttribute("Arena")
	local arenas = workspace:FindFirstChild("Arenas")
	return name and arenas and arenas:FindFirstChild(name)
end
local function arenaOrigin()
	return player:GetAttribute("ArenaOrigin") or Vector3.zero
end
local function inMatch()
	local s = Status.Value
	return s ~= "Lobby" and s ~= "Loading"
end

---------------------------------------------------------------------------
-- Sound
---------------------------------------------------------------------------
local lastPlayed = {}
local function playSound(name, pos)
	local s = Config.Sounds[name]
	if not s then return end
	local now = os.clock()
	if lastPlayed[name] and now - lastPlayed[name] < (s.Gap or 0.03) then return end
	lastPlayed[name] = now
	local sound = Instance.new("Sound")
	sound.SoundId = s.Id
	sound.Volume = s.Volume
	sound.PlaybackSpeed = s.Speed
	if pos then
		local att = Instance.new("Attachment")
		att.Parent = workspace.Terrain
		att.WorldPosition = pos
		sound.RollOffMode = Enum.RollOffMode.InverseTapered
		sound.RollOffMinDistance = 25
		sound.RollOffMaxDistance = 400
		sound.Parent = att
		Debris:AddItem(att, s.Len + 0.05)
	else
		sound.Parent = script
		Debris:AddItem(sound, s.Len + 0.05)
	end
	sound:Play()
end

---------------------------------------------------------------------------
-- Visual effects
---------------------------------------------------------------------------
local fxFolder = Instance.new("Folder")
fxFolder.Name = "ClientFX"
fxFolder.Parent = workspace

local function fxPart(size, cf, color, shape)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	if shape then p.Shape = shape end
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Parent = fxFolder
	return p
end

local function tracer(from, to, color)
	local dist = (to - from).Magnitude
	if dist < 0.1 then return end
	local p = fxPart(Vector3.new(0.1, 0.1, dist), CFrame.lookAt((from + to) / 2, to), color or Color3.fromRGB(255, 230, 120))
	TweenService:Create(p, TweenInfo.new(0.08), { Transparency = 1 }):Play()
	Debris:AddItem(p, 0.1)
end

local function flash(pos, size, color)
	local p = fxPart(Vector3.one * (size or 0.5), CFrame.new(pos), color or Color3.fromRGB(255, 220, 120), Enum.PartType.Ball)
	local light = Instance.new("PointLight")
	light.Range = (size or 0.5) * 12
	light.Brightness = 3
	light.Color = p.Color
	light.Parent = p
	Debris:AddItem(p, 0.05)
end

local function projectile(from, to, time, color, size, smoky, shape)
	local p = fxPart(shape and Vector3.one * size or Vector3.new(size, size, size * 2.5), CFrame.lookAt(from, to), color, shape)
	local a0 = Instance.new("Attachment")
	a0.Position = Vector3.new(0, size / 2, 0)
	a0.Parent = p
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, -size / 2, 0)
	a1.Parent = p
	local trail = Instance.new("Trail")
	trail.Attachment0 = a0
	trail.Attachment1 = a1
	trail.Lifetime = smoky and 0.6 or 0.15
	trail.Color = ColorSequence.new(smoky and Color3.fromRGB(230, 230, 230) or Color3.fromRGB(255, 180, 80))
	trail.Transparency = NumberSequence.new(0.2, 1)
	trail.WidthScale = NumberSequence.new(1, smoky and 3 or 1)
	trail.LightEmission = smoky and 0 or 1
	trail.Parent = p
	TweenService:Create(p, TweenInfo.new(time, Enum.EasingStyle.Linear), { CFrame = CFrame.lookAt(to, to + (to - from).Unit) }):Play()
	Debris:AddItem(p, time + 0.02)
	return p
end

local function shake(intensity)
	task.spawn(function()
		for i = 1, 8 do
			local f = intensity * (1 - i / 8)
			camera.CFrame = camera.CFrame * CFrame.Angles(math.rad(math.random(-10, 10) / 10 * f), math.rad(math.random(-10, 10) / 10 * f), 0)
			RunService.RenderStepped:Wait()
		end
	end)
end

local function explosion(pos, radius, soundName)
	local e = Instance.new("Explosion")
	e.Position = pos
	e.BlastRadius = radius
	e.BlastPressure = 0
	e.DestroyJointRadiusPercent = 0
	e.ExplosionType = Enum.ExplosionType.NoCraters
	e.Parent = fxFolder
	local ball = fxPart(Vector3.one * radius * 0.4, CFrame.new(pos), Color3.fromRGB(255, 170, 60), Enum.PartType.Ball)
	TweenService:Create(ball, TweenInfo.new(0.35), { Size = Vector3.one * radius * 1.6, Transparency = 1, Color = Color3.fromRGB(255, 240, 200) }):Play()
	Debris:AddItem(ball, 0.4)
	for i = 1, 4 do
		local puff = fxPart(Vector3.one * radius * 0.5, CFrame.new(pos + Vector3.new(math.random(-10, 10) / 10 * radius * 0.4, 0, math.random(-10, 10) / 10 * radius * 0.4)), Color3.fromRGB(240, 240, 240), Enum.PartType.Ball)
		puff.Material = Enum.Material.SmoothPlastic
		puff.Transparency = 0.2
		TweenService:Create(puff, TweenInfo.new(0.9, Enum.EasingStyle.Quad), { Size = Vector3.one * radius, Transparency = 1, CFrame = puff.CFrame + Vector3.new(0, radius * 0.8, 0) }):Play()
		Debris:AddItem(puff, 1)
	end
	local scorch = fxPart(Vector3.new(0.05, radius * 1.2, radius * 1.2), CFrame.new(pos.X, arenaOrigin().Y + 0.08, pos.Z) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(60, 50, 40), Enum.PartType.Cylinder)
	scorch.Material = Enum.Material.SmoothPlastic
	scorch.Transparency = 0.4
	TweenService:Create(scorch, TweenInfo.new(5), { Transparency = 1 }):Play()
	Debris:AddItem(scorch, 5)
	playSound(soundName or "Explosion", pos)
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local focus = hrp and hrp.Position or camera.Focus.Position
	if (focus - pos).Magnitude < radius * 6 then
		shake(radius > 10 and 1.5 or 0.5)
	end
end

local function floatText(pos, text, color)
	local att = Instance.new("Attachment")
	att.Parent = workspace.Terrain
	att.WorldPosition = pos + Vector3.new(0, 3, 0)
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(90, 30)
	bb.AlwaysOnTop = true
	bb.Adornee = att
	bb.Parent = att
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.fromScale(1, 1)
	t.Font = Enum.Font.FredokaOne
	t.TextScaled = true
	t.TextColor3 = color or Color3.fromRGB(120, 255, 120)
	t.TextStrokeTransparency = 0.2
	t.Text = text
	t.Parent = bb
	TweenService:Create(bb, TweenInfo.new(1), { StudsOffsetWorldSpace = Vector3.new(0, 3, 0) }):Play()
	TweenService:Create(t, TweenInfo.new(1, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	Debris:AddItem(att, 1.05)
end

local function dustPuff(pos, radius)
	local ring = fxPart(Vector3.new(0.1, radius, radius), CFrame.new(pos + Vector3.new(0, 0.1, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(255, 250, 220), Enum.PartType.Cylinder)
	ring.Material = Enum.Material.SmoothPlastic
	ring.Transparency = 0.3
	TweenService:Create(ring, TweenInfo.new(0.4), { Size = Vector3.new(0.1, radius * 3, radius * 3), Transparency = 1 }):Play()
	Debris:AddItem(ring, 0.45)
end

local function shieldThrow(points)
	local disc = fxPart(Vector3.new(0.25, 1.4, 1.4), CFrame.new(points[1]), Color3.fromRGB(255, 200, 40), Enum.PartType.Cylinder)
	disc.Material = Enum.Material.SmoothPlastic
	local a0 = Instance.new("Attachment")
	a0.Position = Vector3.new(0, 0.5, 0)
	a0.Parent = disc
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, -0.5, 0)
	a1.Parent = disc
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1 = a0, a1
	trail.Color = ColorSequence.new(Color3.fromRGB(120, 180, 255))
	trail.Transparency = NumberSequence.new(0.3, 1)
	trail.Lifetime = 0.25
	trail.LightEmission = 1
	trail.Parent = disc
	task.spawn(function()
		local spin = 0
		for i = 2, #points do
			local a, b = points[i - 1], points[i]
			local t0 = os.clock()
			local dur = math.clamp((b - a).Magnitude / 90, 0.06, 0.3)
			while os.clock() - t0 < dur do
				local f = (os.clock() - t0) / dur
				spin += 0.6
				disc.CFrame = CFrame.new(a:Lerp(b, f)) * CFrame.Angles(0, spin, math.rad(90))
				RunService.RenderStepped:Wait()
			end
			if i < #points then
				flash(b, 1, Color3.fromRGB(150, 200, 255))
				playSound("Shield", b)
			end
		end
		disc:Destroy()
	end)
end

Effect.OnClientEvent:Connect(function(kind, a, b, c, d)
	if kind == "Shot" then
		tracer(a, b, d)
		flash(a, 0.45, d)
		playSound(c, a)
	elseif kind == "Shell" then
		flash(a, 1.4, Color3.fromRGB(255, 180, 80))
		projectile(a, b, 0.18, Color3.fromRGB(255, 200, 120), 0.35, false)
		playSound(c, a)
	elseif kind == "Missile" then
		flash(a, 0.8, Color3.fromRGB(255, 160, 60))
		projectile(a, b, 0.4, d and Color3.fromRGB(255, 80, 60) or Color3.fromRGB(250, 250, 250), 0.3, true)
		playSound(c, a)
	elseif kind == "Bomb" then
		projectile(a, b, c or 0.8, Color3.fromRGB(40, 40, 40), 0.8, true, Enum.PartType.Ball).Material = Enum.Material.SmoothPlastic
	elseif kind == "Shield" then
		shieldThrow(a)
		playSound(b, a[1])
	elseif kind == "Explosion" then
		explosion(a, b, c)
	elseif kind == "Death" then
		playSound("EnemyDeath", a)
		floatText(a, "+$" .. tostring(b))
	elseif kind == "Place" then
		playSound("Place", a)
		dustPuff(a, 2)
	elseif kind == "Upgrade" then
		playSound("Upgrade", a)
		floatText(a, "RANK UP!", Color3.fromRGB(255, 215, 70))
		dustPuff(a, 3)
	elseif kind == "Sell" then
		playSound("Sell", a)
		floatText(a, "+$" .. tostring(b), Color3.fromRGB(255, 230, 120))
	elseif kind == "Sound" then
		playSound(b, a)
	end
end)

---------------------------------------------------------------------------
-- UI kit (cartoon style)
---------------------------------------------------------------------------
local FONT = Enum.Font.FredokaOne
local PANEL = Color3.fromRGB(44, 56, 92)
local PANEL2 = Color3.fromRGB(64, 80, 128)
local GOLD = Color3.fromRGB(255, 210, 70)
local WHITE = Color3.fromRGB(255, 255, 255)
local RED = Color3.fromRGB(240, 80, 70)
local GREEN = Color3.fromRGB(110, 230, 100)
local BTN_GREEN = Color3.fromRGB(70, 200, 90)
local BTN_BLUE = Color3.fromRGB(70, 150, 255)
local BTN_GOLD = Color3.fromRGB(255, 185, 40)
local BTN_RED = Color3.fromRGB(235, 80, 70)
local BTN_GREY = Color3.fromRGB(110, 115, 130)
local OUTLINE = Color3.fromRGB(20, 24, 40)

local function new(class, props, children)
	local o = Instance.new(class)
	for k, v in pairs(props or {}) do
		if k ~= "Parent" then o[k] = v end
	end
	for _, c in ipairs(children or {}) do c.Parent = o end
	if props and props.Parent then o.Parent = props.Parent end
	return o
end
local function corner(r) return new("UICorner", { CornerRadius = UDim.new(0, r or 12) }) end
local function stroke(c, t) return new("UIStroke", { Color = c or OUTLINE, Thickness = t or 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }) end
local function panel(props)
	props.BackgroundColor3 = props.BackgroundColor3 or PANEL
	props.BackgroundTransparency = props.BackgroundTransparency or 0.05
	props.BorderSizePixel = 0
	return new("Frame", props, { corner(14), stroke() })
end
local function label(props)
	local scaled = props.TextScaled ~= false
	props.BackgroundTransparency = 1
	props.Font = props.Font or FONT
	props.TextColor3 = props.TextColor3 or WHITE
	props.TextScaled = scaled
	local l = new("TextLabel", props)
	if scaled then
		new("UIStroke", { Thickness = 1.5, Color = OUTLINE, Parent = l })
	end
	return l
end
local function button(props)
	props.BorderSizePixel = 0
	props.AutoButtonColor = true
	props.Font = FONT
	props.TextColor3 = props.TextColor3 or WHITE
	props.TextScaled = true
	local b = new("TextButton", props, {
		corner(12), stroke(OUTLINE, 3),
		new("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8), PaddingTop = UDim.new(0, 5), PaddingBottom = UDim.new(0, 5) }),
	})
	b.MouseButton1Click:Connect(function() playSound("Click") end)
	return b
end

local spinModels = {}
local function viewport(parent, unitId, props)
	local vp = new("ViewportFrame", props)
	vp.BackgroundColor3 = props.BackgroundColor3 or Color3.fromRGB(150, 210, 255)
	vp.Ambient = Color3.fromRGB(180, 180, 180)
	vp.LightColor = Color3.new(1, 1, 1)
	vp.LightDirection = Vector3.new(-1, -1, 1)
	corner(10).Parent = vp
	vp.Parent = parent
	local m = Templates:WaitForChild(unitId):Clone()
	m:PivotTo(CFrame.new())
	m.Parent = vp
	local cf, size = m:GetBoundingBox()
	local cam = new("Camera", { FieldOfView = 35, Parent = vp })
	local d = size.Magnitude * 1.3
	cam.CFrame = CFrame.lookAt(cf.Position + Vector3.new(d * 0.55, d * 0.4, -d * 0.75), cf.Position)
	vp.CurrentCamera = cam
	table.insert(spinModels, m)
	return vp
end

local gui = new("ScreenGui", { Name = "TowerDefenseUI", ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Parent = player:WaitForChild("PlayerGui") })
local function autoScale(frame, designWidth)
	local s = new("UIScale", { Parent = frame })
	local function upd()
		s.Scale = math.clamp(camera.ViewportSize.X / designWidth, 0.5, 1)
	end
	camera:GetPropertyChangedSignal("ViewportSize"):Connect(upd)
	upd()
end

---------------------------------------------------------------------------
-- Toasts
---------------------------------------------------------------------------
local toastHolder = new("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 126), Size = UDim2.fromOffset(540, 220), ZIndex = 20, Parent = gui }, {
	new("UIListLayout", { Padding = UDim.new(0, 6), HorizontalAlignment = Enum.HorizontalAlignment.Center }),
})
autoScale(toastHolder, 900)
local toastColors = {
	info = Color3.fromRGB(70, 130, 230), good = Color3.fromRGB(60, 180, 80),
	bad = Color3.fromRGB(220, 70, 60), warning = Color3.fromRGB(240, 160, 40),
}
local function toast(text, kind)
	local t = new("TextLabel", {
		BackgroundColor3 = toastColors[kind] or toastColors.info, BorderSizePixel = 0,
		Size = UDim2.fromOffset(520, 36), Font = FONT, TextScaled = true, TextColor3 = WHITE,
		Text = text, ZIndex = 20, Parent = toastHolder,
	}, { corner(12), new("UIPadding", { PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6), PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }), stroke(OUTLINE, 3) })
	task.delay(3.5, function()
		TweenService:Create(t, TweenInfo.new(0.4), { BackgroundTransparency = 1, TextTransparency = 1 }):Play()
		task.wait(0.4)
		t:Destroy()
	end)
	local labels = {}
	for _, c in ipairs(toastHolder:GetChildren()) do
		if c:IsA("TextLabel") then table.insert(labels, c) end
	end
	if #labels > 4 then labels[1]:Destroy() end
end
Notify.OnClientEvent:Connect(toast)

local function errorToast(msg)
	toast(msg or "Can't do that", "bad")
	playSound("Error")
end

---------------------------------------------------------------------------
-- LOBBY UI
---------------------------------------------------------------------------
local lobbyUI = new("Frame", { Name = "Lobby", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = gui })

local cashPanel = panel({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 56), Size = UDim2.fromOffset(280, 64), Parent = lobbyUI })
autoScale(cashPanel, 900)
label({ Text = "CASH", Position = UDim2.fromOffset(0, 4), Size = UDim2.new(1, 0, 0, 18), TextColor3 = Color3.fromRGB(190, 210, 255), Parent = cashPanel })
local cashLabel = label({ Text = "$0", Position = UDim2.fromOffset(0, 22), Size = UDim2.new(1, 0, 0, 36), TextColor3 = GREEN, Parent = cashPanel })
local function updateCash() cashLabel.Text = "$" .. tostring(Cash.Value) end
Cash.Changed:Connect(updateCash)
updateCash()

local lobbyBar = new("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -16), Size = UDim2.fromOffset(660, 90), Parent = lobbyUI }, {
	new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 14), SortOrder = Enum.SortOrder.LayoutOrder }),
})
autoScale(lobbyBar, 760)
local researchBtn = button({ Text = "🔬 RESEARCH", LayoutOrder = 1, Size = UDim2.fromOffset(190, 70), BackgroundColor3 = BTN_BLUE, Parent = lobbyBar })
local playBtn = button({ Text = "▶ PLAY", LayoutOrder = 2, Size = UDim2.fromOffset(220, 86), BackgroundColor3 = BTN_GREEN, Parent = lobbyBar })
local storeBtn = button({ Text = "💎 STORE", LayoutOrder = 3, Size = UDim2.fromOffset(190, 70), BackgroundColor3 = BTN_GOLD, Parent = lobbyBar })
playBtn.MouseButton1Click:Connect(function() PlayGame:FireServer() end)

local function window(title, color)
	local w = panel({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(780, 500), Visible = false, ZIndex = 5, Parent = lobbyUI })
	autoScale(w, 860)
	local header = new("Frame", { BackgroundColor3 = color, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 56), Parent = w }, { corner(14) })
	label({ Text = title, Position = UDim2.fromOffset(18, 8), Size = UDim2.new(1, -90, 0, 40), TextXAlignment = Enum.TextXAlignment.Left, Parent = header })
	local close = button({ Text = "X", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 9), Size = UDim2.fromOffset(40, 38), BackgroundColor3 = BTN_RED, Parent = header })
	close.MouseButton1Click:Connect(function() w.Visible = false end)
	local scroll = new("ScrollingFrame", {
		BackgroundTransparency = 1, BorderSizePixel = 0, Position = UDim2.fromOffset(14, 66), Size = UDim2.new(1, -28, 1, -78),
		CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 8, Parent = w,
	}, {
		new("UIGridLayout", { CellSize = UDim2.fromOffset(236, 270), CellPadding = UDim2.fromOffset(12, 12), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	return w, scroll
end

local researchWin, researchList = window("🔬 RESEARCH LAB  —  spend Cash to unlock troops", BTN_BLUE)
local storeWin, storeList = window("💎 ROBUX STORE", BTN_GOLD)

local function card(parent, order)
	return new("Frame", { BackgroundColor3 = PANEL2, BorderSizePixel = 0, LayoutOrder = order, Parent = parent }, { corner(12), stroke(OUTLINE, 2) })
end
local function smallText(parent, text, y, h, color, size)
	return label({ Text = text, TextScaled = false, TextSize = size or 14, TextWrapped = true, Font = Enum.Font.GothamBold,
		TextColor3 = color or WHITE, Position = UDim2.fromOffset(10, y), Size = UDim2.new(1, -20, 0, h), Parent = parent })
end

local refreshers = {}

for _, def in ipairs(Config.Units) do
	if def.Unlock == "Research" then
		local c = card(researchList, def.Order)
		viewport(c, def.Id, { Position = UDim2.fromOffset(8, 8), Size = UDim2.new(1, -16, 0, 110) })
		label({ Text = def.Name, Position = UDim2.fromOffset(8, 122), Size = UDim2.new(1, -16, 0, 26), TextColor3 = GOLD, Parent = c })
		smallText(c, def.Desc, 150, 36)
		smallText(c, ("Deploy $%d • DMG %d • RNG %d%s"):format(def.Cost, def.Damage, def.Range, (def.Leash or 0) > 0 and " • Moves" or ""), 188, 20, Color3.fromRGB(190, 210, 255), 13)
		local b = button({ Text = "", Position = UDim2.fromOffset(10, 216), Size = UDim2.new(1, -20, 0, 44), BackgroundColor3 = BTN_GREEN, Parent = c })
		local function refresh()
			if Unlocked[def.Id].Value then
				b.Text = "✓ UNLOCKED"
				b.BackgroundColor3 = BTN_GREY
			else
				b.Text = ("RESEARCH  $%d"):format(def.ResearchCost)
				b.BackgroundColor3 = Cash.Value >= def.ResearchCost and BTN_GREEN or BTN_RED
			end
		end
		b.MouseButton1Click:Connect(function()
			if Unlocked[def.Id].Value then return end
			local ok, msg = ResearchRF:InvokeServer("Unit", def.Id)
			if ok then toast(def.Name .. " unlocked!", "good") else errorToast(msg) end
		end)
		Unlocked[def.Id].Changed:Connect(refresh)
		table.insert(refreshers, refresh)
		refresh()
	end
end
for i, up in ipairs(Config.Upgrades) do
	local c = card(researchList, 100 + i)
	local icon = label({ Text = up.Id == "WarBonds" and "💵" or "🛡", Position = UDim2.fromOffset(8, 8), Size = UDim2.new(1, -16, 0, 100), Parent = c })
	icon.UIStroke.Enabled = false
	label({ Text = up.Name, Position = UDim2.fromOffset(8, 122), Size = UDim2.new(1, -16, 0, 26), TextColor3 = GOLD, Parent = c })
	smallText(c, up.Desc, 150, 36)
	local lvlL = smallText(c, "", 188, 20, GOLD, 16)
	local b = button({ Text = "", Position = UDim2.fromOffset(10, 216), Size = UDim2.new(1, -20, 0, 44), BackgroundColor3 = BTN_GREEN, Parent = c })
	local val = UpgradesF[up.Id]
	local function refresh()
		local lvl = val.Value
		lvlL.Text = "Level " .. string.rep("★", lvl) .. string.rep("☆", #up.Costs - lvl)
		local cost = up.Costs[lvl + 1]
		if cost then
			b.Text = ("UPGRADE  $%d"):format(cost)
			b.BackgroundColor3 = Cash.Value >= cost and BTN_GREEN or BTN_RED
		else
			b.Text = "MAXED"
			b.BackgroundColor3 = BTN_GREY
		end
	end
	b.MouseButton1Click:Connect(function()
		local ok, msg = ResearchRF:InvokeServer("Upgrade", up.Id)
		if ok then toast(up.Name .. " upgraded!", "good") else errorToast(msg) end
	end)
	val.Changed:Connect(refresh)
	table.insert(refreshers, refresh)
	refresh()
end
Cash.Changed:Connect(function()
	for _, f in ipairs(refreshers) do f() end
end)

for i, pass in ipairs(Config.Passes) do
	local c = card(storeList, i)
	local unitId
	for _, def in ipairs(Config.Units) do
		if def.Pass == pass.Key then unitId = def.Id end
	end
	if unitId then
		viewport(c, unitId, { Position = UDim2.fromOffset(8, 8), Size = UDim2.new(1, -16, 0, 110), BackgroundColor3 = Color3.fromRGB(255, 225, 140) })
	else
		local icon = label({ Text = "💰 x2", Position = UDim2.fromOffset(8, 8), Size = UDim2.new(1, -16, 0, 100), TextColor3 = GOLD, Parent = c })
		icon.UIStroke.Enabled = false
	end
	label({ Text = pass.Name, Position = UDim2.fromOffset(8, 122), Size = UDim2.new(1, -16, 0, 26), TextColor3 = GOLD, Parent = c })
	smallText(c, pass.Desc, 152, 54)
	local b = button({ Text = "", Position = UDim2.fromOffset(10, 216), Size = UDim2.new(1, -20, 0, 44), BackgroundColor3 = BTN_GREEN, Parent = c })
	local owned = PassesF[pass.Key]
	local function refresh()
		if owned.Value then
			b.Text = "✓ OWNED"
			b.BackgroundColor3 = BTN_GREY
		else
			b.Text = "R$ " .. pass.Robux
			b.BackgroundColor3 = BTN_GREEN
		end
	end
	b.MouseButton1Click:Connect(function()
		if owned.Value then return end
		if pass.GamePassId and pass.GamePassId > 0 then
			MarketplaceService:PromptGamePassPurchase(player, pass.GamePassId)
		else
			TestBuyPass:FireServer(pass.Key)
		end
	end)
	owned.Changed:Connect(refresh)
	refresh()
end

local function openWindow(w)
	researchWin.Visible = false
	storeWin.Visible = false
	w.Visible = true
end
researchBtn.MouseButton1Click:Connect(function() openWindow(researchWin) end)
storeBtn.MouseButton1Click:Connect(function() openWindow(storeWin) end)
ProximityPromptService.PromptTriggered:Connect(function(prompt)
	if prompt.Name == "OpenResearch" then openWindow(researchWin) end
	if prompt.Name == "OpenStore" then openWindow(storeWin) end
end)

local loadingScreen = new("Frame", { BackgroundColor3 = Color3.fromRGB(110, 190, 255), Size = UDim2.fromScale(1, 1), Visible = false, ZIndex = 30, Parent = gui })
label({ Text = "DEPLOYING TO YOUR BATTLEFIELD...", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(700, 70), ZIndex = 31, Parent = loadingScreen })

---------------------------------------------------------------------------
-- MATCH HUD
---------------------------------------------------------------------------
local matchUI = new("Frame", { Name = "Match", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Visible = false, Parent = gui })

local top = panel({ Name = "TopBar", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 54), Size = UDim2.fromOffset(740, 62), Parent = matchUI })
autoScale(top, 880)
new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = top })
local statOrder = 0
local function stat(name, w, title)
	statOrder += 1
	local f = new("Frame", { Name = name, LayoutOrder = statOrder, BackgroundColor3 = Color3.fromRGB(28, 36, 64), Size = UDim2.fromOffset(w, 46), Parent = top }, { corner(10) })
	label({ Text = title, Size = UDim2.new(1, 0, 0, 14), Position = UDim2.fromOffset(0, 3), TextColor3 = Color3.fromRGB(170, 190, 240), Parent = f })
	return label({ Text = "-", Size = UDim2.new(1, -8, 0, 25), Position = UDim2.fromOffset(4, 18), Parent = f })
end
local moneyLabel = stat("Money", 120, "WAR FUNDS")
moneyLabel.TextColor3 = GREEN
local waveLabel = stat("Wave", 92, "WAVE")
local enemyLabel = stat("Enemies", 92, "HOSTILES")
local killLabel = stat("Kills", 80, "KILLS")
local earnedLabel = stat("Earned", 104, "CASH EARNED")
earnedLabel.TextColor3 = GOLD
local statusLabel = stat("Status", 104, "STATUS")
local startBtn = button({ Name = "Start", LayoutOrder = 99, Text = "▶ GO!", Size = UDim2.fromOffset(84, 46), BackgroundColor3 = BTN_RED, Parent = top })

local lastMoney = Money.Value
Money.Changed:Connect(function(v)
	moneyLabel.Text = "$" .. tostring(v)
	moneyLabel.TextColor3 = v > lastMoney and Color3.fromRGB(220, 255, 180) or RED
	lastMoney = v
	TweenService:Create(moneyLabel, TweenInfo.new(0.5), { TextColor3 = GREEN }):Play()
end)

local function updateTop()
	moneyLabel.Text = "$" .. tostring(Money.Value)
	waveLabel.Text = ("%d/%d"):format(Wave.Value, Config.MaxWaves)
	enemyLabel.Text = tostring(EnemiesLeft.Value)
	killLabel.Text = tostring(Kills.Value)
	earnedLabel.Text = "$" .. tostring(Earned.Value)
	local s = Status.Value
	if s == "Intermission" then
		statusLabel.Text = "Next: " .. Countdown.Value .. "s"
		statusLabel.TextColor3 = GOLD
		startBtn.Visible = true
	elseif s == "Wave" then
		statusLabel.Text = "ATTACK!"
		statusLabel.TextColor3 = RED
		startBtn.Visible = false
	else
		statusLabel.Text = s == "Victory" and "VICTORY" or "DEFEAT"
		startBtn.Visible = false
	end
end
for _, v in ipairs({ Wave, EnemiesLeft, Kills, Status, Countdown, Earned }) do
	v.Changed:Connect(updateTop)
end
updateTop()
startBtn.MouseButton1Click:Connect(function() StartWave:FireServer() end)

local hqPanel = panel({ Name = "HQPanel", Position = UDim2.fromOffset(12, 126), Size = UDim2.fromOffset(230, 190), Parent = matchUI })
label({ Text = "HQ TOWERS", Size = UDim2.new(1, -16, 0, 24), Position = UDim2.fromOffset(10, 6), TextColor3 = GOLD, TextXAlignment = Enum.TextXAlignment.Left, Parent = hqPanel })
local hqList = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(10, 34), Size = UDim2.new(1, -20, 1, -42), Parent = hqPanel })
local hqConns = {}
local function rebuildHQPanel()
	for _, c in ipairs(hqConns) do c:Disconnect() end
	table.clear(hqConns)
	hqList:ClearAllChildren()
	new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.Name, Parent = hqList })
	local arena = getArena()
	local folder = arena and arena:FindFirstChild("HQs")
	if not folder then return end
	for _, hq in ipairs(folder:GetChildren()) do
		local row = new("Frame", { Name = hq.Name, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 30), Parent = hqList })
		local nameL = label({ Text = hq.Name, Size = UDim2.new(0.55, 0, 0, 15), TextXAlignment = Enum.TextXAlignment.Left, Parent = row })
		local hpL = label({ Text = "", Size = UDim2.new(0.45, 0, 0, 15), Position = UDim2.fromScale(0.55, 0), TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = Color3.fromRGB(210, 220, 255), Parent = row })
		local back = new("Frame", { BackgroundColor3 = OUTLINE, BorderSizePixel = 0, Position = UDim2.fromOffset(0, 17), Size = UDim2.new(1, 0, 0, 11), Parent = row }, { corner(6) })
		local fill = new("Frame", { BackgroundColor3 = GREEN, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), Parent = back }, { corner(6) })
		local function upd()
			local hp = hq:GetAttribute("Health") or 0
			local max = hq:GetAttribute("MaxHealth") or 1
			local f = math.clamp(hp / max, 0, 1)
			TweenService:Create(fill, TweenInfo.new(0.2), { Size = UDim2.fromScale(f, 1), BackgroundColor3 = RED:Lerp(GREEN, f) }):Play()
			if hp <= 0 then
				hpL.Text = "DESTROYED"
				hpL.TextColor3 = RED
				nameL.TextColor3 = Color3.fromRGB(150, 150, 160)
			else
				hpL.Text = ("%d / %d"):format(hp, max)
			end
		end
		table.insert(hqConns, hq:GetAttributeChangedSignal("Health"):Connect(upd))
		upd()
	end
end

local help = panel({ Name = "Help", Position = UDim2.fromOffset(12, 326), Size = UDim2.fromOffset(230, 118), Parent = matchUI })
label({
	Text = "CONTROLS\n1-9  Pick unit   •   Click  Deploy\nShift+Click  Deploy many\nQ / Right-click  Cancel\nClick a unit  Upgrade / Sell\nT  Tactical camera (scroll = zoom)",
	TextScaled = false, TextSize = 13, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
	Position = UDim2.fromOffset(10, 8), Size = UDim2.new(1, -20, 1, -16), Font = Enum.Font.GothamMedium, Parent = help,
})

local shop = panel({ Name = "Shop", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -10), Size = UDim2.fromOffset(#Config.Units * 104 + 14, 140), Parent = matchUI })
autoScale(shop, #Config.Units * 104 + 80)
new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder, Parent = shop })

local placing
local startPlacing, cancelPlacing
local cards = {}

for i, def in ipairs(Config.Units) do
	local c = new("TextButton", { Name = def.Id, LayoutOrder = i, Text = "", AutoButtonColor = true, BackgroundColor3 = PANEL2, BorderSizePixel = 0, Size = UDim2.fromOffset(98, 124), Parent = shop }, { corner(10), stroke(OUTLINE, 3) })
	viewport(c, def.Id, { Position = UDim2.fromOffset(4, 4), Size = UDim2.new(1, -8, 0, 66), BackgroundColor3 = def.Unlock == "Robux" and Color3.fromRGB(255, 225, 140) or Color3.fromRGB(150, 210, 255) })
	label({ Text = def.Name, Position = UDim2.fromOffset(4, 72), Size = UDim2.new(1, -8, 0, 18), Parent = c })
	local cost = label({ Text = "$" .. def.Cost, Position = UDim2.fromOffset(4, 92), Size = UDim2.new(1, -8, 0, 24), TextColor3 = GREEN, Parent = c })
	new("TextLabel", { Text = tostring(i), BackgroundColor3 = OUTLINE, BorderSizePixel = 0, TextColor3 = GOLD, Font = FONT, TextScaled = true, Size = UDim2.fromOffset(20, 20), Position = UDim2.fromOffset(2, 2), ZIndex = 3, Parent = c }, { corner(6) })
	local lock = new("TextLabel", {
		Text = def.Unlock == "Robux" and "💎\nSTORE" or "🔒\nRESEARCH", BackgroundColor3 = OUTLINE, BackgroundTransparency = 0.25,
		TextColor3 = WHITE, Font = FONT, TextScaled = true, Size = UDim2.fromScale(1, 1), ZIndex = 4, Parent = c,
	}, { corner(10), new("UIPadding", { PaddingTop = UDim.new(0, 30), PaddingBottom = UDim.new(0, 30) }) })
	c.MouseButton1Click:Connect(function()
		if not Unlocked[def.Id].Value then
			errorToast(def.Unlock == "Robux" and ("Get the " .. def.Name .. " in the lobby Robux Store!") or ("Research the " .. def.Name .. " in the lobby Research Lab!"))
			return
		end
		playSound("Click")
		startPlacing(def)
	end)
	cards[def.Id] = { card = c, cost = cost, def = def, lock = lock }
end

local tip = panel({ Name = "Tip", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -160), Size = UDim2.fromOffset(500, 56), Visible = false, Parent = matchUI })
local tipTitle = label({ Position = UDim2.fromOffset(10, 5), Size = UDim2.new(1, -20, 0, 22), TextColor3 = GOLD, TextXAlignment = Enum.TextXAlignment.Left, Parent = tip })
local tipText = label({ Position = UDim2.fromOffset(10, 29), Size = UDim2.new(1, -20, 0, 20), Font = Enum.Font.GothamMedium, TextXAlignment = Enum.TextXAlignment.Left, Parent = tip })
for _, c in pairs(cards) do
	c.card.MouseEnter:Connect(function()
		local def = c.def
		tip.Visible = true
		tipTitle.Text = ("%s  —  $%d"):format(def.Name, def.Cost)
		local hpText = def.HP > 0 and ("HP %d"):format(def.HP) or "Untouchable"
		tipText.Text = ("%s  DMG %d • RNG %d • %s"):format(def.Desc, def.Damage, def.Range, hpText)
	end)
	c.card.MouseLeave:Connect(function() tip.Visible = false end)
end

local function refreshShop()
	for id, c in pairs(cards) do
		c.lock.Visible = not Unlocked[id].Value
		c.cost.TextColor3 = Money.Value >= c.def.Cost and GREEN or RED
	end
end
Money.Changed:Connect(refreshShop)
for _, v in ipairs(Unlocked:GetChildren()) do v.Changed:Connect(refreshShop) end
refreshShop()

local info = panel({ Name = "UnitInfo", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 30), Size = UDim2.fromOffset(250, 262), Visible = false, Parent = matchUI })
local infoTitle = label({ Position = UDim2.fromOffset(12, 8), Size = UDim2.new(1, -56, 0, 26), TextColor3 = GOLD, TextXAlignment = Enum.TextXAlignment.Left, Parent = info })
local infoRank = label({ Position = UDim2.fromOffset(12, 36), Size = UDim2.new(1, -24, 0, 18), TextColor3 = GOLD, TextXAlignment = Enum.TextXAlignment.Left, Parent = info })
local infoStats = label({ Position = UDim2.fromOffset(12, 58), Size = UDim2.new(1, -24, 0, 110), TextScaled = false, TextSize = 14, Font = Enum.Font.GothamMedium, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, RichText = true, Parent = info })
local upgradeBtn = button({ Text = "UPGRADE", Position = UDim2.fromOffset(12, 172), Size = UDim2.new(1, -24, 0, 38), BackgroundColor3 = BTN_GREEN, Parent = info })
local sellBtn = button({ Text = "SELL", Position = UDim2.fromOffset(12, 216), Size = UDim2.new(1, -24, 0, 36), BackgroundColor3 = BTN_RED, Parent = info })
local closeBtn = button({ Text = "X", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 8), Size = UDim2.fromOffset(32, 30), BackgroundColor3 = BTN_GREY, Parent = info })

local selected, selRing, leashRing = nil, nil, nil
local selConns = {}

local function makeRing(radius, color)
	local r = fxPart(Vector3.new(0.15, radius * 2, radius * 2), CFrame.new(), color, Enum.PartType.Cylinder)
	r.Transparency = 0.75
	return r
end
local function placeRing(ring, pos, radius)
	ring.Size = Vector3.new(0.15, radius * 2, radius * 2)
	ring.CFrame = CFrame.new(pos.X, arenaOrigin().Y + 0.12, pos.Z) * CFrame.Angles(0, 0, math.rad(90))
end

local function deselect()
	selected = nil
	for _, c in ipairs(selConns) do c:Disconnect() end
	table.clear(selConns)
	if selRing then selRing:Destroy() selRing = nil end
	if leashRing then leashRing:Destroy() leashRing = nil end
	info.Visible = false
end

local function refreshInfo()
	if not selected then return end
	local m = selected
	local def = Config.UnitsById[m:GetAttribute("Type")]
	if not def then return end
	local level = m:GetAttribute("Level") or 1
	infoTitle.Text = def.Name
	infoRank.Text = string.rep("★", level) .. string.rep("☆", Config.MaxLevel - level) .. "   Rank " .. level
	local hpLine = def.HP > 0 and ("HP: %d / %d"):format(m:GetAttribute("HP") or 0, m:GetAttribute("MaxHP") or 0) or "HP: Untouchable (airborne)"
	local lines = {
		("Damage: %d%s"):format(m:GetAttribute("Damage") or 0, def.Splash and " (splash)" or def.Chain and " (bounces)" or ""),
		("Range: %d"):format(math.floor(m:GetAttribute("Range") or 0)),
		("Fire rate: %.1f / sec"):format(1 / (m:GetAttribute("FireRate") or 1)),
		hpLine,
		(def.Leash or 0) > 0 and ("Patrols %d studs from post"):format(def.Leash) or "Holds position",
	}
	local cost = m:GetAttribute("UpgradeCost") or 0
	if level < Config.MaxLevel then
		local nextStats = Config.GetStats(def, level + 1)
		table.insert(lines, ("<font color='#9fe28c'>Next: DMG %d, RNG %d</font>"):format(nextStats.Damage, math.floor(nextStats.Range)))
		upgradeBtn.Text = ("UPGRADE  $%d"):format(cost)
		upgradeBtn.BackgroundColor3 = Money.Value >= cost and BTN_GREEN or BTN_GREY
	else
		upgradeBtn.Text = "MAX RANK"
		upgradeBtn.BackgroundColor3 = BTN_GOLD
	end
	infoStats.Text = table.concat(lines, "\n")
	sellBtn.Text = ("SELL  +$%d"):format(m:GetAttribute("SellValue") or 0)
end

local function selectUnit(model)
	deselect()
	selected = model
	info.Visible = true
	selRing = makeRing(model:GetAttribute("Range") or 10, Color3.fromRGB(120, 200, 255))
	local leash = model:GetAttribute("Leash") or 0
	local post = model:GetAttribute("Post")
	if leash > 0 and post then
		leashRing = makeRing(leash, Color3.fromRGB(255, 220, 80))
		leashRing.Transparency = 0.6
		placeRing(leashRing, post, leash)
	end
	table.insert(selConns, model.AttributeChanged:Connect(refreshInfo))
	table.insert(selConns, Money.Changed:Connect(refreshInfo))
	table.insert(selConns, model.AncestryChanged:Connect(function()
		if not model.Parent then deselect() end
	end))
	refreshInfo()
end

local function doUpgrade()
	if not selected then return end
	local ok, msg = UpgradeUnit:InvokeServer(selected:GetAttribute("UnitId"))
	if not ok then errorToast(msg) end
end
local function doSell()
	if not selected then return end
	local ok, msg = SellUnit:InvokeServer(selected:GetAttribute("UnitId"))
	if not ok then errorToast(msg) else deselect() end
end
upgradeBtn.MouseButton1Click:Connect(doUpgrade)
sellBtn.MouseButton1Click:Connect(doSell)
closeBtn.MouseButton1Click:Connect(deselect)

local camBtn = button({ Text = "TACTICAL VIEW (T)", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 126), Size = UDim2.fromOffset(170, 38), BackgroundColor3 = BTN_BLUE, Parent = matchUI })
local leaveBtn = button({ Text = "🏳 LEAVE", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 170), Size = UDim2.fromOffset(170, 38), BackgroundColor3 = BTN_RED, Parent = matchUI })
local leaveArmed = false
leaveBtn.MouseButton1Click:Connect(function()
	if leaveArmed then
		leaveArmed = false
		leaveBtn.Text = "🏳 LEAVE"
		LeaveGame:FireServer()
		return
	end
	leaveArmed = true
	leaveBtn.Text = "CLICK TO CONFIRM"
	task.delay(3, function()
		leaveArmed = false
		leaveBtn.Text = "🏳 LEAVE"
	end)
end)

---------------------------------------------------------------------------
-- Placement
---------------------------------------------------------------------------
local placeHint = label({ AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -158), Size = UDim2.fromOffset(520, 26), Visible = false, Parent = matchUI })

local function mouseRay(include)
	local m = UIS:GetMouseLocation()
	local ray = camera:ViewportPointToRay(m.X, m.Y)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = include
	return workspace:Raycast(ray.Origin, ray.Direction * 1000, params)
end

local function flatDist(a, b)
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

local function checkPlacement(def, pos)
	local arena = getArena()
	if not arena then return false, "No arena" end
	local O = arenaOrigin()
	if Money.Value < def.Cost then return false, "Need $" .. def.Cost end
	local rel = flatDist(pos, O)
	if rel > Config.BuildRadius then return false, "That's the enemy forest!" end
	local fp = def.Footprint
	if rel < 4 + fp then return false, "Keep the drop zone clear" end
	for _, hq in ipairs(Config.HQs) do
		if flatDist(pos, O + hq.Position) < 9 + fp then return false, "Too close to " .. hq.Name end
	end
	for _, u in ipairs(arena.Units:GetChildren()) do
		local udef = Config.UnitsById[u:GetAttribute("Type") or ""]
		local post = u:GetAttribute("Post")
		if udef and post and flatDist(pos, post) < fp + udef.Footprint then
			return false, "Too close to another unit"
		end
	end
	local op = OverlapParams.new()
	op.FilterType = Enum.RaycastFilterType.Include
	op.FilterDescendantsInstances = { arena.Scenery, arena.HQs }
	for _, part in ipairs(workspace:GetPartBoundsInRadius(pos + Vector3.new(0, 1.5, 0), fp, op)) do
		if part.Name ~= "Stem" and part.Name ~= "Bloom" then
			return false, "Something is in the way"
		end
	end
	return true
end

function cancelPlacing()
	if placing then
		placing.ghost:Destroy()
		placing.ring:Destroy()
		placing = nil
	end
	placeHint.Visible = false
	for _, c in pairs(cards) do
		c.card.UIStroke.Color = OUTLINE
	end
end

function startPlacing(def)
	cancelPlacing()
	deselect()
	local ghost = Templates[def.Id]:Clone()
	for _, p in ipairs(ghost:GetDescendants()) do
		if p:IsA("BasePart") then
			p.CanQuery = false
			p.CanCollide = false
			p.CastShadow = false
			if p.Transparency < 1 then p.Transparency = 0.35 end
		end
	end
	local hl = Instance.new("Highlight")
	hl.FillTransparency = 0.6
	hl.OutlineTransparency = 0.2
	hl.DepthMode = Enum.HighlightDepthMode.Occluded
	hl.Parent = ghost
	ghost.Parent = fxFolder
	local ring = makeRing(def.Range, GREEN)
	placing = { def = def, ghost = ghost, ring = ring, hl = hl, pos = nil, valid = false }
	cards[def.Id].card.UIStroke.Color = GOLD
	placeHint.Visible = true
end

RunService.RenderStepped:Connect(function(dt)
	for _, m in ipairs(spinModels) do
		m:PivotTo(m:GetPivot() * CFrame.Angles(0, dt * 0.8, 0))
	end
	if selected and selRing and selected.PrimaryPart then
		placeRing(selRing, selected.PrimaryPart.Position, selected:GetAttribute("Range") or 10)
	end
	if not placing then return end
	local arena = getArena()
	if not arena then return end
	local hit = mouseRay({ arena.Map })
	if hit then
		local pos = hit.Position
		local O = arenaOrigin()
		local out = Vector3.new(pos.X - O.X, 0, pos.Z - O.Z)
		out = out.Magnitude > 1 and out.Unit or Vector3.new(0, 0, -1)
		placing.ghost:PivotTo(CFrame.lookAt(pos, pos + out))
		placeRing(placing.ring, pos, placing.def.Range)
		local ok, why = checkPlacement(placing.def, pos)
		placing.pos = pos
		placing.valid = ok
		local col = ok and GREEN or RED
		placing.hl.FillColor = col
		placing.hl.OutlineColor = col
		placing.ring.Color = col
		placeHint.Text = ok and ("Deploy %s — $%d"):format(placing.def.Name, placing.def.Cost) or why
		placeHint.TextColor3 = col
	end
end)

local function tryPlace()
	if not placing or not placing.pos then return end
	local def, pos = placing.def, placing.pos
	if not placing.valid then
		local _, why = checkPlacement(def, pos)
		errorToast(why)
		return
	end
	local ok, msg = PlaceUnit:InvokeServer(def.Id, pos)
	if not ok then
		errorToast(msg)
		return
	end
	local multi = UIS:IsKeyDown(Enum.KeyCode.LeftShift) or UIS:IsKeyDown(Enum.KeyCode.RightShift)
	if not multi or Money.Value < def.Cost then cancelPlacing() end
end

---------------------------------------------------------------------------
-- Tactical camera
---------------------------------------------------------------------------
local tactical = false
local tacHeight = 100
local function setTactical(on)
	tactical = on
	camera.CameraType = on and Enum.CameraType.Scriptable or Enum.CameraType.Custom
end
RunService:BindToRenderStep("TacticalCam", Enum.RenderPriority.Camera.Value + 1, function()
	if not tactical then return end
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local c = hrp and hrp.Position or arenaOrigin()
	c = Vector3.new(c.X, arenaOrigin().Y, c.Z)
	camera.CFrame = CFrame.lookAt(c + Vector3.new(0, tacHeight, tacHeight * 0.6), c)
end)
camBtn.MouseButton1Click:Connect(function() setTactical(not tactical) end)

---------------------------------------------------------------------------
-- Input
---------------------------------------------------------------------------
local numberKeys = { "One", "Two", "Three", "Four", "Five", "Six", "Seven", "Eight", "Nine" }
local unitKeys = {}
for i, def in ipairs(Config.Units) do
	if numberKeys[i] then unitKeys[Enum.KeyCode[numberKeys[i]]] = def end
end

UIS.InputBegan:Connect(function(input, processed)
	if processed or not inMatch() then return end
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		if placing then
			tryPlace()
		else
			local arena = getArena()
			local hit = arena and mouseRay({ arena.Units })
			if hit then
				local m = hit.Instance
				while m and m.Parent ~= arena.Units do m = m.Parent end
				if m and m:GetAttribute("UnitId") then
					playSound("Click")
					selectUnit(m)
					return
				end
			end
			deselect()
		end
	elseif input.UserInputType == Enum.UserInputType.MouseButton2 then
		cancelPlacing()
	elseif input.UserInputType == Enum.UserInputType.Keyboard then
		local kc = input.KeyCode
		local def = unitKeys[kc]
		if def then
			if Unlocked[def.Id].Value then
				startPlacing(def)
			else
				errorToast(def.Name .. " is locked - unlock it in the lobby!")
			end
		elseif kc == Enum.KeyCode.Q then
			cancelPlacing()
			deselect()
		elseif kc == Enum.KeyCode.T then
			setTactical(not tactical)
		elseif kc == Enum.KeyCode.U then
			doUpgrade()
		end
	end
end)

UIS.InputChanged:Connect(function(input)
	if tactical and input.UserInputType == Enum.UserInputType.MouseWheel then
		tacHeight = math.clamp(tacHeight - input.Position.Z * 10, 30, 230)
	end
end)

---------------------------------------------------------------------------
-- End screen
---------------------------------------------------------------------------
local endScreen = new("Frame", { BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.45, Size = UDim2.fromScale(1, 1), Visible = false, ZIndex = 10, Parent = matchUI })
local endPanel = panel({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(500, 300), ZIndex = 11, Parent = endScreen })
local endTitle = label({ Position = UDim2.fromOffset(20, 20), Size = UDim2.new(1, -40, 0, 60), ZIndex = 12, Parent = endPanel })
local endStats = label({ Position = UDim2.fromOffset(20, 92), Size = UDim2.new(1, -40, 0, 40), Font = Enum.Font.GothamBold, ZIndex = 12, Parent = endPanel })
local endCash = label({ Position = UDim2.fromOffset(20, 146), Size = UDim2.new(1, -40, 0, 40), TextColor3 = GOLD, ZIndex = 12, Parent = endPanel })
local lobbyBtn = button({ Text = "BACK TO LOBBY", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -20), Size = UDim2.fromOffset(260, 56), BackgroundColor3 = BTN_GREEN, ZIndex = 12, Parent = endPanel })
lobbyBtn.MouseButton1Click:Connect(function() LeaveGame:FireServer() end)

---------------------------------------------------------------------------
-- Screen switching
---------------------------------------------------------------------------
local function updateScreens()
	local s = Status.Value
	loadingScreen.Visible = s == "Loading"
	lobbyUI.Visible = s == "Lobby"
	matchUI.Visible = inMatch()
	if s ~= "Lobby" then
		researchWin.Visible = false
		storeWin.Visible = false
	end
	if s == "Lobby" then
		cancelPlacing()
		deselect()
		if tactical then setTactical(false) end
	end
	if s == "GameOver" or s == "Victory" then
		cancelPlacing()
		deselect()
		endScreen.Visible = true
		endTitle.Text = s == "Victory" and "MISSION ACCOMPLISHED!" or "HQs OVERRUN!"
		endTitle.TextColor3 = s == "Victory" and GOLD or RED
		endStats.Text = ("Reached wave %d of %d  •  %d enemies eliminated"):format(Wave.Value, Config.MaxWaves, Kills.Value)
		endCash.Text = ("+$%d Cash earned for research!"):format(Earned.Value)
		playSound(s == "Victory" and "Upgrade" or "BigBoom")
	else
		endScreen.Visible = false
	end
	if s == "Intermission" and Wave.Value == 0 then
		task.delay(0.3, rebuildHQPanel)
	end
end
Status.Changed:Connect(updateScreens)
player:GetAttributeChangedSignal("Arena"):Connect(function()
	task.delay(0.3, rebuildHQPanel)
end)
updateScreens()
