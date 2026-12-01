-- ModelBuilder (ModuleScript in ReplicatedStorage)
-- Builds every mini soldier, vehicle, HQ tower and prop out of parts.
-- Convention: each model has an anchored invisible "Root" at ground level, facing -Z.
-- Rotating parts (MG turret, tank turret, jet) hang off a second anchored part called "Aim".

local Builder = {}

local V = Vector3.new
local CF = CFrame.new
local ANG = CFrame.Angles
local rad = math.rad
local RGB = Color3.fromRGB
local M = Enum.Material
local BALL = Enum.PartType.Ball
local CYL = Enum.PartType.Cylinder

Builder.Teams = {
	Player = { Uniform = RGB(96, 168, 64), Dark = RGB(62, 120, 44), Helmet = RGB(78, 140, 52), Vehicle = RGB(104, 170, 70), VehicleDark = RGB(70, 122, 48) },
	Sniper = { Uniform = RGB(130, 150, 80), Dark = RGB(92, 110, 56), Helmet = RGB(150, 140, 80), Vehicle = RGB(104, 170, 70), VehicleDark = RGB(70, 122, 48) },
	Enemy  = { Uniform = RGB(228, 64, 56), Dark = RGB(170, 40, 36), Helmet = RGB(120, 30, 30), Vehicle = RGB(210, 70, 60), VehicleDark = RGB(150, 44, 40) },
	Hero   = { Uniform = RGB(36, 58, 140), Dark = RGB(26, 40, 100), Helmet = RGB(36, 58, 140), Vehicle = RGB(36, 58, 140), VehicleDark = RGB(26, 40, 100) },
}

local SKIN = RGB(234, 184, 146)
local METAL = RGB(38, 38, 42)
local STEEL = RGB(90, 92, 98)
local WOOD = RGB(112, 74, 42)
local LEATHER = RGB(84, 60, 36)
local SAND = RGB(236, 212, 150)
local CONCRETE = RGB(236, 228, 210)

local function newRootPart(name)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = V(0.4, 0.2, 0.4)
	p.Transparency = 1
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CFrame = CF(0, 0, 0)
	return p
end

function Builder.NewModel(name)
	local m = Instance.new("Model")
	m.Name = name
	local root = newRootPart("Root")
	root.Parent = m
	m.PrimaryPart = root
	return m, root
end

-- Adds a part welded to `anchor` at `offset` (relative CFrame).
-- If `static` is true the part is anchored + collidable instead (buildings/props).
function Builder.Part(model, anchor, name, size, offset, color, material, shape, static)
	local p = Instance.new("Part")
	p.Name = name
	if shape then p.Shape = shape end
	p.Size = size
	p.Color = color
	local mat = material or M.SmoothPlastic
	if mat ~= M.Neon and mat ~= M.Glass and mat ~= M.ForceField then
		mat = M.SmoothPlastic -- cartoon look
	end
	p.Material = mat
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CFrame = anchor.CFrame * offset
	if static then
		p.Anchored = true
		p.CanCollide = true
	else
		p.Anchored = false
		p.CanCollide = false
		p.CanTouch = false
		p.Massless = true
		local w = Instance.new("Weld")
		w.Part0 = anchor
		w.Part1 = p
		w.C0 = offset
		w.Parent = p
	end
	p.Parent = model
	return p
end
local P = Builder.Part

local function muzzle(part, offset)
	local a = Instance.new("Attachment")
	a.Name = "Muzzle"
	a.Position = offset
	a.Parent = part
	return a
end

local function vcyl() return ANG(0, 0, rad(90)) end   -- cylinder standing up
local function zcyl() return ANG(0, rad(90), 0) end   -- cylinder pointing forward (-Z)

---------------------------------------------------------------------------
-- MINI SOLDIER
---------------------------------------------------------------------------
-- opts: Gun = "Rifle"|"Sniper"|"SMG"|"MG"|"Bazooka"|"None", Hat = "Helmet"|"Boonie"|"Beret", Pack = bool, Scale = number
function Builder.Soldier(model, anchor, base, colors, opts)
	opts = opts or {}
	local s = opts.Scale or 1
	local U, D, H = colors.Uniform, colors.Dark, colors.Helmet
	local function S(name, size, pos, color, mat, shape, rot)
		return P(model, anchor, name, size * s, base * CF(pos * s) * (rot or CFrame.identity), color, mat, shape)
	end

	-- legs & boots
	for _, x in ipairs({ -0.21, 0.21 }) do
		S("Boot", V(0.38, 0.26, 0.56), V(x, 0.13, -0.05), METAL)
		S("Leg", V(0.36, 0.95, 0.42), V(x, 0.73, 0), D)
	end
	-- torso, belt, pouches
	S("Torso", V(0.96, 1.0, 0.52), V(0, 1.7, 0), U)
	S("Belt", V(0.98, 0.15, 0.55), V(0, 1.25, 0), LEATHER)
	S("Buckle", V(0.16, 0.12, 0.05), V(0, 1.25, -0.28), RGB(200, 180, 90), M.Metal)
	S("Pouch", V(0.22, 0.24, 0.14), V(-0.28, 1.36, -0.3), D)
	S("Pouch", V(0.22, 0.24, 0.14), V(0.28, 1.36, -0.3), D)
	S("Strap", V(0.14, 1.02, 0.54), V(0.25, 1.72, 0), LEATHER, nil, nil, ANG(0, 0, rad(-28)))
	-- arms held forward around the weapon
	S("ArmR", V(0.3, 0.88, 0.3), V(0.6, 1.76, -0.26), U, nil, nil, ANG(rad(70), 0, 0))
	S("ArmL", V(0.3, 0.88, 0.3), V(-0.42, 1.76, -0.42), U, nil, nil, ANG(rad(80), rad(-28), 0))
	S("HandR", V(0.26, 0.26, 0.26), V(0.6, 1.62, -0.62), SKIN)
	S("HandL", V(0.26, 0.26, 0.26), V(-0.12, 1.68, -0.86), SKIN)
	-- head & face
	S("Head", V(0.6, 0.6, 0.6), V(0, 2.55, 0), SKIN, M.Plastic, BALL)
	S("Eye", V(0.08, 0.08, 0.04), V(-0.11, 2.52, -0.29), METAL)
	S("Eye", V(0.08, 0.08, 0.04), V(0.11, 2.52, -0.29), METAL)
	S("Neck", V(0.3, 0.2, 0.3), V(0, 2.25, 0), SKIN)

	local hat = opts.Hat or "Helmet"
	if hat == "Helmet" then
		S("Helmet", V(0.7, 0.7, 0.7), V(0, 2.76, 0.02), H, M.Plastic, BALL)
		S("Brim", V(0.07, 0.8, 0.8), V(0, 2.62, 0.02), H, M.Plastic, CYL, vcyl())
		S("Strap", V(0.62, 0.05, 0.05), V(0, 2.34, -0.12), LEATHER)
	elseif hat == "Boonie" then
		S("HatBrim", V(0.06, 1.0, 1.0), V(0, 2.72, 0), H, M.Fabric, CYL, vcyl())
		S("HatTop", V(0.3, 0.62, 0.62), V(0, 2.86, 0), H, M.Fabric, CYL, vcyl())
		-- ghillie leaves on shoulders
		S("Ghillie", V(1.1, 0.25, 0.6), V(0, 2.18, 0.02), RGB(70, 84, 44), M.Grass)
	elseif hat == "Beret" then
		S("Beret", V(0.2, 0.66, 0.66), V(0.05, 2.8, 0), RGB(30, 30, 30), M.Fabric, CYL, vcyl() * ANG(rad(12), 0, 0))
	end

	if opts.Pack then
		S("Backpack", V(0.72, 0.74, 0.34), V(0, 1.8, 0.42), D)
		S("Bedroll", V(0.8, 0.26, 0.26), V(0, 2.25, 0.42), SAND, M.Fabric, CYL)
		S("Canteen", V(0.2, 0.28, 0.2), V(-0.5, 1.2, 0.15), RGB(60, 70, 50), M.Metal)
	end

	-- weapon
	local gun = opts.Gun or "Rifle"
	if gun == "Rifle" then
		S("Stock", V(0.13, 0.22, 0.42), V(0.12, 1.62, -0.42), WOOD)
		local body = S("Gun", V(0.13, 0.17, 0.9), V(0.12, 1.66, -0.95), METAL, M.Metal)
		S("Mag", V(0.1, 0.3, 0.14), V(0.12, 1.48, -0.95), METAL)
		local barrel = S("Barrel", V(0.06, 0.06, 0.5), V(0.12, 1.68, -1.6), METAL, M.Metal)
		muzzle(barrel, V(0, 0, -0.25 * s))
	elseif gun == "SMG" then
		local body = S("Gun", V(0.13, 0.2, 0.7), V(0.12, 1.62, -0.85), METAL, M.Metal)
		S("Mag", V(0.1, 0.36, 0.12), V(0.12, 1.42, -0.8), METAL)
		local barrel = S("Barrel", V(0.07, 0.07, 0.3), V(0.12, 1.65, -1.3), METAL, M.Metal)
		muzzle(barrel, V(0, 0, -0.15 * s))
	elseif gun == "Sniper" then
		S("Stock", V(0.14, 0.24, 0.5), V(0.12, 1.62, -0.38), RGB(70, 80, 50))
		S("Gun", V(0.13, 0.17, 1.1), V(0.12, 1.66, -1.0), METAL, M.Metal)
		S("Scope", V(0.6, 0.14, 0.14), V(0.12, 1.85, -0.95), METAL, M.Metal, CYL, zcyl())
		S("Lens", V(0.03, 0.12, 0.12), V(0.12, 1.85, -1.26), RGB(120, 200, 255), M.Neon, CYL, zcyl())
		local barrel = S("Barrel", V(0.07, 0.07, 1.0), V(0.12, 1.68, -2.05), METAL, M.Metal)
		S("Bipod", V(0.05, 0.4, 0.05), V(0.02, 1.48, -1.9), METAL, nil, nil, ANG(0, 0, rad(-15)))
		S("Bipod", V(0.05, 0.4, 0.05), V(0.22, 1.48, -1.9), METAL, nil, nil, ANG(0, 0, rad(15)))
		muzzle(barrel, V(0, 0, -0.5 * s))
	elseif gun == "MG" then
		S("Gun", V(0.22, 0.28, 1.3), V(0.14, 1.5, -0.95), METAL, M.Metal)
		S("AmmoBox", V(0.28, 0.26, 0.34), V(-0.12, 1.36, -0.9), RGB(70, 80, 50))
		S("AmmoBelt", V(0.06, 0.08, 0.5), V(0.0, 1.5, -0.9), RGB(200, 170, 70), M.Metal, nil, ANG(0, rad(90), 0))
		local barrel = S("Barrel", V(0.12, 0.12, 0.8), V(0.14, 1.52, -1.95), METAL, M.Metal)
		muzzle(barrel, V(0, 0, -0.4 * s))
	elseif gun == "Bazooka" then
		local tube = S("Tube", V(1.9, 0.32, 0.32), V(0.42, 2.12, -0.3), RGB(70, 80, 50), M.Metal, CYL, zcyl())
		S("Grip", V(0.1, 0.3, 0.12), V(0.42, 1.9, -0.6), METAL)
		S("Rocket", V(0.4, 0.26, 0.26), V(0.42, 2.12, -1.35), RGB(170, 40, 30), M.Metal, BALL)
		muzzle(tube, V(0.95 * s, 0, 0)) -- cylinder axis is local X, rotated to point -Z
	end
end

---------------------------------------------------------------------------
-- UNITS (player army)
---------------------------------------------------------------------------
local function sandbag(model, anchor, offset, static)
	return P(model, anchor, "Sandbag", V(1.0, 0.45, 0.55), offset, SAND, M.Fabric, nil, static)
end

local function newAim(model, offset)
	local aim = newRootPart("Aim")
	aim.CFrame = model.PrimaryPart.CFrame * offset
	aim.Parent = model
	return aim
end

function Builder.Tank(model, root, colors, separateTurret)
	local C, Dk = colors.Vehicle, colors.VehicleDark
	P(model, root, "Hull", V(3.2, 0.9, 5.0), CF(0, 1.0, 0), C)
	P(model, root, "Glacis", V(3.2, 0.25, 1.3), CF(0, 1.3, -2.55) * ANG(rad(-25), 0, 0), C)
	P(model, root, "Rear", V(3.0, 0.7, 0.3), CF(0, 1.05, 2.6), Dk)
	P(model, root, "Exhaust", V(0.25, 0.25, 0.3), CF(0.9, 1.2, 2.8), METAL, M.Metal)
	for _, x in ipairs({ -1.95, 1.95 }) do
		P(model, root, "Track", V(0.9, 1.0, 5.4), CF(x, 0.55, 0), RGB(35, 35, 35), M.Slate)
		P(model, root, "Fender", V(1.0, 0.1, 5.7), CF(x, 1.1, 0), Dk)
		for i = -2, 2 do
			P(model, root, "Wheel", V(0.14, 0.8, 0.8), CF(x * 1.25, 0.5, i * 1.05), RGB(55, 55, 55), M.Metal, CYL)
		end
		P(model, root, "Light", V(0.3, 0.2, 0.1), CF(x * 0.6, 1.25, -2.85), RGB(255, 240, 180), M.Neon)
		P(model, root, "Toolbox", V(0.6, 0.3, 1.2), CF(x * 0.75, 1.6, 1.4), Dk)
	end
	local tAnchor = root
	local tOff = CF(0, 1.45, 0.2)
	if separateTurret then
		tAnchor = newAim(model, CF(0, 1.45, 0.2))
		tOff = CFrame.identity
	end
	local function T(name, size, cf, color, mat, shape, rot)
		return P(model, tAnchor, name, size, tOff * cf * (rot or CFrame.identity), color, mat, shape)
	end
	T("Turret", V(2.4, 0.85, 2.7), CF(0, 0.45, 0.1), C)
	T("TurretTop", V(2.0, 0.2, 2.2), CF(0, 0.95, 0.2), Dk)
	T("Mantlet", V(1.0, 0.6, 0.5), CF(0, 0.45, -1.4), Dk)
	local barrel = T("Barrel", V(3.4, 0.28, 0.28), CF(0, 0.5, -3.2), STEEL, M.Metal, CYL, zcyl())
	T("MuzzleBrake", V(0.5, 0.4, 0.4), CF(0, 0.5, -5.0), METAL, M.Metal)
	muzzle(barrel, V(1.75, 0, 0))
	T("Hatch", V(0.15, 0.8, 0.8), CF(0.45, 1.1, 0.5), Dk, M.Metal, CYL, vcyl())
	T("Antenna", V(0.06, 2.6, 0.06), CF(-0.9, 2.2, 1.0), METAL)
	T("Star", V(0.05, 0.5, 0.5), CF(1.22, 0.5, 0.2), colors == Builder.Teams.Enemy and RGB(30, 30, 30) or RGB(240, 240, 230), M.SmoothPlastic, CYL)
	-- tiny commander popping out of the hatch
	T("Commander", V(0.5, 0.5, 0.5), CF(0.45, 1.45, 0.5), SKIN, M.Plastic, BALL)
	T("CmdHelmet", V(0.58, 0.58, 0.58), CF(0.45, 1.62, 0.52), colors.Helmet or Dk, M.Plastic, BALL)
	T("CmdBody", V(0.6, 0.4, 0.4), CF(0.45, 1.2, 0.5), colors.Uniform or C)
end

local function buildSoldierUnit()
	local m, root = Builder.NewModel("Soldier")
	Builder.Soldier(m, root, CFrame.identity, Builder.Teams.Player, { Gun = "Rifle", Hat = "Helmet", Pack = true })
	return m
end

local function buildSniperUnit()
	local m, root = Builder.NewModel("Sniper")
	Builder.Soldier(m, root, CFrame.identity, Builder.Teams.Sniper, { Gun = "Sniper", Hat = "Boonie", Pack = false })
	-- ammo case beside him
	P(m, root, "Case", V(0.5, 0.3, 0.9), CF(-0.8, 0.15, 0.3), RGB(60, 66, 44))
	return m
end

local function buildTurretUnit()
	local m, root = Builder.NewModel("Turret")
	P(m, root, "Floor", V(0.2, 4.6, 4.6), CF(0, 0.1, 0) * vcyl(), WOOD, M.WoodPlanks, CYL)
	-- two rings of sandbags
	for layer = 0, 1 do
		local count = 10
		for i = 0, count - 1 do
			local a = (i + layer * 0.5) / count * math.pi * 2
			if not (layer == 1 and math.abs(math.sin(a)) < 0.2 and math.cos(a) > 0) then
				sandbag(m, root, CF(math.sin(a) * 2.05, 0.42 + layer * 0.45, math.cos(a) * 2.05) * ANG(0, a + math.pi / 2, 0))
			end
		end
	end
	P(m, root, "Post", V(0.25, 1.2, 0.25), CF(0, 0.8, 0), METAL, M.Metal)
	for i = 0, 2 do
		local a = i / 3 * math.pi * 2
		P(m, root, "TripodLeg", V(0.1, 1.3, 0.1), CF(math.sin(a) * 0.4, 0.6, math.cos(a) * 0.4) * ANG(math.cos(a) * 0.4, 0, -math.sin(a) * 0.4), METAL, M.Metal)
	end
	P(m, root, "AmmoCrate", V(0.8, 0.5, 0.6), CF(1.1, 0.45, 0.9), RGB(70, 80, 50))
	P(m, root, "AmmoCrate", V(0.8, 0.5, 0.6), CF(1.1, 0.95, 0.9) * ANG(0, 0.3, 0), RGB(70, 80, 50))

	local aim = newAim(m, CF(0, 1.5, 0))
	P(m, aim, "Receiver", V(0.4, 0.45, 1.4), CF(0, 0, -0.2), METAL, M.Metal)
	P(m, aim, "Jacket", V(1.0, 0.26, 0.26), CF(0, 0.02, -1.35) * zcyl(), STEEL, M.Metal, CYL)
	local barrel = P(m, aim, "Barrel", V(0.9, 0.13, 0.13), CF(0, 0.02, -2.2) * zcyl(), METAL, M.Metal, CYL)
	muzzle(barrel, V(0.45, 0, 0))
	P(m, aim, "Shield", V(1.6, 0.9, 0.08), CF(0, 0.15, -0.9), Builder.Teams.Player.VehicleDark, M.Metal)
	P(m, aim, "Handles", V(0.5, 0.2, 0.15), CF(0, -0.05, 0.55), METAL)
	P(m, aim, "Belt", V(0.08, 0.1, 0.6), CF(-0.25, 0, -0.2), RGB(210, 175, 70), M.Metal)
	P(m, aim, "Box", V(0.35, 0.35, 0.5), CF(-0.42, -0.1, -0.2), RGB(70, 80, 50))
	-- gunner standing behind the gun, rotates with it
	Builder.Soldier(m, aim, CF(0, -1.5, 1.05), Builder.Teams.Player, { Gun = "None", Hat = "Helmet", Pack = false })
	return m
end

local function buildTankUnit()
	local m, root = Builder.NewModel("Tank")
	Builder.Tank(m, root, Builder.Teams.Player, true)
	return m
end

local function buildJetUnit()
	local m, root = Builder.NewModel("Jet")
	-- airstrip pad
	P(m, root, "Pad", V(6.5, 0.2, 6.5), CF(0, 0.1, 0), RGB(70, 70, 72), M.Asphalt)
	P(m, root, "Stripe", V(0.35, 0.22, 7.6), CF(0, 0.12, 0) * ANG(0, rad(45), 0), RGB(240, 200, 40), M.SmoothPlastic)
	P(m, root, "Stripe", V(0.35, 0.22, 7.6), CF(0, 0.12, 0) * ANG(0, rad(-45), 0), RGB(240, 200, 40), M.SmoothPlastic)
	for _, x in ipairs({ -3, 3 }) do
		for _, z in ipairs({ -3, 3 }) do
			P(m, root, "PadLight", V(0.3, 0.3, 0.3), CF(x, 0.3, z), RGB(255, 80, 60), M.Neon, BALL)
		end
	end
	P(m, root, "Windsock", V(0.08, 2.4, 0.08), CF(3.4, 1.2, -3.4), METAL)
	P(m, root, "Sock", V(0.8, 0.3, 0.3), CF(3.0, 2.3, -3.4) * zcyl(), RGB(255, 120, 30), M.Fabric, CYL)

	local J = Builder.Teams.Player
	local GREY = RGB(110, 122, 102)
	local aim = newAim(m, CF(0, 1.3, 0))
	P(m, aim, "Fuselage", V(0.95, 0.85, 5.2), CF(0, 0, 0), GREY)
	P(m, aim, "Nose", V(1.6, 0.8, 0.8), CF(0, -0.02, -3.2) * zcyl(), GREY, nil, CYL)
	P(m, aim, "NoseTip", V(0.5, 0.5, 0.5), CF(0, -0.02, -4.0), RGB(60, 60, 60), nil, BALL)
	P(m, aim, "Cockpit", V(0.6, 0.45, 1.4), CF(0, 0.55, -1.6), RGB(120, 190, 230), M.Glass).Transparency = 0.25
	P(m, aim, "Pilot", V(0.32, 0.32, 0.32), CF(0, 0.6, -1.5), J.Helmet, nil, BALL)
	P(m, aim, "WingL", V(3.0, 0.14, 1.6), CF(-1.75, -0.1, 0.5) * ANG(0, rad(-22), 0), GREY)
	P(m, aim, "WingR", V(3.0, 0.14, 1.6), CF(1.75, -0.1, 0.5) * ANG(0, rad(22), 0), GREY)
	P(m, aim, "Fin", V(0.12, 1.3, 1.1), CF(0, 0.95, 2.1) * ANG(rad(-20), 0, 0), GREY)
	P(m, aim, "StabL", V(1.4, 0.1, 0.8), CF(-0.9, 0.05, 2.35), GREY)
	P(m, aim, "StabR", V(1.4, 0.1, 0.8), CF(0.9, 0.05, 2.35), GREY)
	P(m, aim, "Nozzle", V(0.5, 0.7, 0.7), CF(0, 0, 2.8) * zcyl(), RGB(40, 40, 40), M.Metal, CYL)
	P(m, aim, "Afterburner", V(0.12, 0.55, 0.55), CF(0, 0, 3.07) * zcyl(), RGB(255, 140, 40), M.Neon, CYL)
	P(m, aim, "Roundel", V(0.05, 0.6, 0.6), CF(-2.2, -0.02, 0.6) * vcyl(), RGB(240, 240, 230), M.SmoothPlastic, CYL)
	P(m, aim, "Roundel", V(0.05, 0.6, 0.6), CF(2.2, -0.02, 0.6) * vcyl(), RGB(240, 240, 230), M.SmoothPlastic, CYL)
	local missile = P(m, aim, "Missile", V(1.4, 0.18, 0.18), CF(-1.6, -0.3, 0.4) * zcyl(), RGB(230, 230, 230), M.Metal, CYL)
	P(m, aim, "Missile", V(1.4, 0.18, 0.18), CF(1.6, -0.3, 0.4) * zcyl(), RGB(230, 230, 230), M.Metal, CYL)
	muzzle(missile, V(0.7, 0, 0))
	return m
end


local function buildRocketUnit()
	local m, root = Builder.NewModel("Rocket")
	Builder.Soldier(m, root, CFrame.identity, Builder.Teams.Player, { Gun = "Bazooka", Hat = "Helmet", Pack = true })
	return m
end

function Builder.Humvee(m, root, colors, withGunner)
	local C, Dk = colors.Vehicle, colors.VehicleDark
	P(m, root, "Chassis", V(3.0, 0.5, 5.2), CF(0, 0.95, 0), RGB(50, 50, 50))
	P(m, root, "Body", V(3.0, 1.1, 3.0), CF(0, 1.7, 0.9), C)
	P(m, root, "Hood", V(3.0, 0.8, 2.0), CF(0, 1.55, -1.6), C)
	P(m, root, "Grille", V(2.4, 0.6, 0.1), CF(0, 1.5, -2.62), RGB(40, 40, 40))
	for _, x in ipairs({ -0.95, 0.95 }) do
		P(m, root, "Headlight", V(0.4, 0.3, 0.1), CF(x, 1.6, -2.65), RGB(255, 245, 190), M.Neon)
	end
	P(m, root, "Windshield", V(2.6, 0.7, 0.1), CF(0, 2.55, -0.55) * ANG(rad(-15), 0, 0), RGB(150, 210, 255), M.Glass).Transparency = 0.3
	P(m, root, "Roof", V(3.0, 0.15, 2.4), CF(0, 2.95, 0.7), Dk)
	for _, x in ipairs({ -1.45, 1.45 }) do
		P(m, root, "Pillar", V(0.12, 0.8, 0.12), CF(x, 2.55, -0.45), Dk)
		P(m, root, "Pillar", V(0.12, 0.8, 0.12), CF(x, 2.55, 1.85), Dk)
		for _, z in ipairs({ -1.65, 1.65 }) do
			P(m, root, "Tire", V(0.7, 1.5, 1.5), CF(x * 1.08, 0.75, z), RGB(35, 35, 35), nil, CYL)
			P(m, root, "Hub", V(0.72, 0.6, 0.6), CF(x * 1.09, 0.75, z), RGB(200, 200, 200), nil, CYL)
		end
	end
	P(m, root, "Star", V(0.05, 0.7, 0.7), CF(1.52, 1.7, 0.9), RGB(250, 250, 240), nil, CYL)
	P(m, root, "Star", V(0.05, 0.7, 0.7), CF(-1.52, 1.7, 0.9), RGB(250, 250, 240), nil, CYL)
	P(m, root, "Spare", V(0.5, 1.2, 1.2), CF(0, 1.9, 2.5) * zcyl(), RGB(35, 35, 35), nil, CYL)
	if withGunner then
		local aim = newAim(m, CF(0, 3.05, 0.8))
		P(m, aim, "Ring", V(0.2, 1.6, 1.6), CF(0, 0, 0) * vcyl(), RGB(60, 60, 60), nil, CYL)
		P(m, aim, "Receiver", V(0.3, 0.35, 1.1), CF(0, 0.55, -0.4), METAL)
		local barrel = P(m, aim, "Barrel", V(1.0, 0.12, 0.12), CF(0, 0.57, -1.4) * zcyl(), METAL, nil, CYL)
		muzzle(barrel, V(0.5, 0, 0))
		P(m, aim, "GunShield", V(1.0, 0.6, 0.08), CF(0, 0.6, -0.75), Dk)
		Builder.Soldier(m, aim, CF(0, -1.15, 0.35), colors, { Gun = "None", Hat = "Helmet", Pack = false, Scale = 0.95 })
	end
end

local function buildHumveeUnit()
	local m, root = Builder.NewModel("Humvee")
	Builder.Humvee(m, root, Builder.Teams.Player, true)
	return m
end

local function buildSuperUnit()
	local m, root = Builder.NewModel("Super")
	local H = Builder.Teams.Hero
	Builder.Soldier(m, root, CFrame.identity, H, { Gun = "None", Hat = "None", Pack = false, Scale = 1.15 })
	local s = 1.15
	local function S(name, size, pos, color, mat, shape, rot)
		return P(m, root, name, size * s, CF(pos * s) * (rot or CFrame.identity), color, mat, shape)
	end
	local GOLD = RGB(255, 200, 40)
	-- gold chest star & belt, cowl
	S("ChestStar", V(0.5, 0.5, 0.06), V(0, 1.85, -0.28), GOLD, nil, nil, ANG(0, 0, rad(45)))
	S("ChestStar2", V(0.5, 0.5, 0.06), V(0, 1.85, -0.285), GOLD)
	S("Belt", V(0.98, 0.15, 0.55), V(0, 1.25, 0), GOLD)
	S("Cowl", V(0.66, 0.66, 0.66), V(0, 2.66, 0.04), H.Uniform, nil, BALL)
	S("Wing", V(0.04, 0.22, 0.14), V(-0.33, 2.7, -0.02), RGB(250, 250, 250))
	S("Wing", V(0.04, 0.22, 0.14), V(0.33, 2.7, -0.02), RGB(250, 250, 250))
	S("Cape", V(0.9, 1.6, 0.06), V(0, 1.5, 0.34) * 1, RGB(200, 40, 40), nil, nil, ANG(rad(8), 0, 0))
	-- star shield on left arm
	S("Shield", V(0.12, 1.15, 1.15), V(-0.55, 1.65, -0.75), RGB(200, 210, 220), nil, CYL, zcyl())
	S("ShieldRing", V(0.14, 0.85, 0.85), V(-0.55, 1.65, -0.76), GOLD, nil, CYL, zcyl())
	S("ShieldCore", V(0.16, 0.5, 0.5), V(-0.55, 1.65, -0.77), H.Uniform, nil, CYL, zcyl())
	local star = S("ShieldStar", V(0.3, 0.3, 0.05), V(-0.55, 1.65, -0.86), RGB(255, 255, 255), nil, nil, ANG(0, 0, rad(45)))
	muzzle(star, V(0, 0, 0))
	-- glowing aura ring at feet
	S("Aura", V(0.05, 2.2, 2.2), V(0, 0.05, 0), RGB(120, 180, 255), M.Neon, CYL, vcyl()).Transparency = 0.6
	return m
end

local function buildBomberUnit()
	local m, root = Builder.NewModel("Bomber")
	P(m, root, "Runway", V(9, 0.2, 9), CF(0, 0.1, 0), RGB(80, 80, 86))
	P(m, root, "Stripe", V(0.5, 0.22, 8), CF(0, 0.12, 0), RGB(255, 255, 255))
	for _, x in ipairs({ -4.2, 4.2 }) do
		for _, z in ipairs({ -4.2, -1.4, 1.4, 4.2 }) do
			P(m, root, "Light", V(0.35, 0.35, 0.35), CF(x, 0.3, z), RGB(80, 170, 255), M.Neon, BALL)
		end
	end
	local aim = newAim(m, CF(0, 1.6, 0))
	local DARK, EDGE = RGB(52, 56, 66), RGB(38, 40, 48)
	P(m, aim, "Body", V(2.4, 0.7, 4.2), CF(0, 0, 0), DARK)
	P(m, aim, "Hump", V(1.4, 0.4, 2.2), CF(0, 0.5, -0.4), DARK)
	P(m, aim, "Cockpit", V(1.1, 0.25, 0.8), CF(0, 0.65, -1.2), RGB(120, 190, 230), M.Glass).Transparency = 0.2
	P(m, aim, "WingL", V(6.5, 0.3, 2.6), CF(-3.6, -0.05, 1.0) * ANG(0, rad(-32), 0), DARK)
	P(m, aim, "WingR", V(6.5, 0.3, 2.6), CF(3.6, -0.05, 1.0) * ANG(0, rad(32), 0), DARK)
	P(m, aim, "EdgeL", V(6.6, 0.2, 0.3), CF(-3.0, -0.05, -0.2) * ANG(0, rad(-32), 0), EDGE)
	P(m, aim, "EdgeR", V(6.6, 0.2, 0.3), CF(3.0, -0.05, -0.2) * ANG(0, rad(32), 0), EDGE)
	for _, x in ipairs({ -1.6, -0.55, 0.55, 1.6 }) do
		P(m, aim, "Tail", V(1.1, 0.25, 1.1), CF(x * 1.4, -0.05, 3.0) * ANG(0, rad(45), 0), DARK)
	end
	P(m, aim, "Exhaust", V(0.6, 0.12, 0.2), CF(-0.6, 0.3, 2.0), RGB(255, 140, 60), M.Neon)
	P(m, aim, "Exhaust", V(0.6, 0.12, 0.2), CF(0.6, 0.3, 2.0), RGB(255, 140, 60), M.Neon)
	local bay = P(m, aim, "BombBay", V(1.0, 0.1, 1.4), CF(0, -0.38, 0.3), RGB(30, 30, 30))
	muzzle(bay, V(0, -0.2, 0))
	return m
end

local unitBuilders = {
	Rocket = buildRocketUnit,
	Humvee = buildHumveeUnit,
	Super = buildSuperUnit,
	Bomber = buildBomberUnit,
	Soldier = buildSoldierUnit,
	Sniper = buildSniperUnit,
	Turret = buildTurretUnit,
	Tank = buildTankUnit,
	Jet = buildJetUnit,
}
function Builder.BuildUnit(id)
	return unitBuilders[id]()
end

---------------------------------------------------------------------------
-- ENEMIES (red army)
---------------------------------------------------------------------------
local enemyBuilders = {
	Rifleman = function(m, root) Builder.Soldier(m, root, CFrame.identity, Builder.Teams.Enemy, { Gun = "Rifle", Hat = "Helmet", Pack = true }) end,
	Runner = function(m, root) Builder.Soldier(m, root, CFrame.identity, Builder.Teams.Enemy, { Gun = "SMG", Hat = "Beret", Pack = false, Scale = 0.9 }) end,
	Bazooka = function(m, root) Builder.Soldier(m, root, CFrame.identity, Builder.Teams.Enemy, { Gun = "Bazooka", Hat = "Helmet", Pack = true }) end,
	Heavy = function(m, root) Builder.Soldier(m, root, CFrame.identity, Builder.Teams.Enemy, { Gun = "MG", Hat = "Helmet", Pack = true, Scale = 1.35 }) end,
	Tank = function(m, root) Builder.Tank(m, root, Builder.Teams.Enemy, false) end,
}
function Builder.BuildEnemy(id)
	local m, root = Builder.NewModel(id)
	enemyBuilders[id](m, root)
	return m
end

---------------------------------------------------------------------------
-- HQ TOWER
---------------------------------------------------------------------------
function Builder.HQ(name)
	local m, root = Builder.NewModel(name)
	local function S(n, size, cf, color, mat, shape)
		return P(m, root, n, size, cf, color, mat or M.Concrete, shape, true)
	end
	local G = Builder.Teams.Player
	S("Foundation", V(13, 1, 13), CF(0, 0.5, 0), RGB(120, 120, 114))
	S("Tower", V(6, 12, 6), CF(0, 7, 0), CONCRETE)
	S("Band", V(6.2, 0.6, 6.2), CF(0, 4, 0), G.Vehicle, M.SmoothPlastic)
	S("Band", V(6.2, 0.6, 6.2), CF(0, 11, 0), G.Vehicle, M.SmoothPlastic)
	for i = 0, 3 do
		local r = ANG(0, i * math.pi / 2, 0)
		S("Window", V(3.6, 1.1, 0.1), r * CF(0, 9.2, -3.02), RGB(40, 60, 70), M.Glass)
		S("Slit", V(3.0, 0.3, 0.1), r * CF(0, 6, -3.02), RGB(20, 20, 20), M.SmoothPlastic)
	end
	S("Door", V(2.2, 3.2, 0.2), CF(0, 2.6, -3.05), WOOD, M.WoodPlanks)
	S("DoorLight", V(0.4, 0.3, 0.3), CF(0, 4.5, -3.2), RGB(255, 220, 140), M.Neon)
	S("Deck", V(9, 0.6, 9), CF(0, 13.3, 0), RGB(110, 110, 104))
	for _, x in ipairs({ -4.3, 4.3 }) do
		S("Rail", V(0.2, 1, 9), CF(x, 14.1, 0), METAL, M.Metal)
		S("Rail", V(9, 1, 0.2), CF(0, 14.1, x), METAL, M.Metal)
	end
	S("Hut", V(4, 2.6, 4), CF(0, 14.9, 0.5), G.VehicleDark, M.SmoothPlastic)
	S("HutRoof", V(4.6, 0.3, 4.6), CF(0, 16.35, 0.5), METAL, M.Metal)
	S("Mast", V(0.25, 8, 0.25), CF(1.2, 20.4, 1.5), METAL, M.Metal)
	local beacon = S("Beacon", V(0.6, 0.6, 0.6), CF(1.2, 24.6, 1.5), RGB(255, 50, 40), M.Neon, BALL)
	beacon.Name = "Beacon"
	S("Dish", V(0.3, 2.2, 2.2), CF(-1.4, 17.4, -0.4) * ANG(0, rad(30), rad(-30)), RGB(200, 200, 200), M.Metal, CYL)
	-- flag
	S("FlagPole", V(0.18, 7, 0.18), CF(-3.9, 17, -3.9), RGB(200, 200, 200), M.Metal)
	S("Flag", V(0.06, 1.4, 2.4), CF(-3.9, 19.6, -2.65), G.Uniform, M.Fabric)
	S("FlagStar", V(0.08, 0.6, 0.6), CF(-3.9, 19.6, -2.65), RGB(240, 240, 230), M.SmoothPlastic)
	-- sandbag wall ring with an opening at the door
	for layer = 0, 1 do
		for i = 0, 23 do
			local a = (i + layer * 0.5) / 24 * math.pi * 2
			if math.abs(math.sin(a)) > 0.18 or math.cos(a) > 0 then
				local bag = P(m, root, "Sandbag", V(1.8, 0.7, 0.9), CF(math.sin(a) * 8.2, 0.35 + layer * 0.7, math.cos(a) * 8.2) * ANG(0, a + math.pi / 2, 0), SAND, M.Fabric, nil, true)
			end
		end
	end
	-- crates & barrels
	S("Crate", V(1.6, 1.6, 1.6), CF(4.6, 1.8, 4.6), WOOD, M.WoodPlanks)
	S("Crate", V(1.4, 1.4, 1.4), CF(4.6, 3.3, 4.6) * ANG(0, 0.4, 0), WOOD, M.WoodPlanks)
	S("Barrel", V(1.6, 1.0, 1.0), CF(-4.8, 1.8, 4.4) * vcyl(), RGB(60, 90, 50), M.Metal, CYL)
	S("Barrel", V(1.6, 1.0, 1.0), CF(-3.7, 1.8, 4.9) * vcyl(), RGB(60, 90, 50), M.Metal, CYL)
	return m
end

---------------------------------------------------------------------------
-- SCENERY (cartoon style)
---------------------------------------------------------------------------
local function leafColor(rng)
	return Color3.fromHSV(rng:NextNumber(0.24, 0.36), rng:NextNumber(0.6, 0.8), rng:NextNumber(0.62, 0.85))
end

function Builder.Tree(rng, scale)
	local m, root = Builder.NewModel("Tree")
	local sc = scale or rng:NextNumber(0.9, 1.6)
	local kind = rng:NextInteger(1, 3)
	local trunkCol = RGB(140, 92, 54)
	if kind == 1 then
		-- round lollipop tree
		local h = rng:NextNumber(4, 7) * sc
		P(m, root, "Trunk", V(h, 1.2 * sc, 1.2 * sc), CF(0, h / 2, 0) * vcyl(), trunkCol, nil, CYL, true)
		local col = leafColor(rng)
		local big = rng:NextNumber(6, 8) * sc
		P(m, root, "Leaves", V(big, big, big), CF(0, h + big * 0.3, 0), col, nil, BALL, true)
		for i = 1, 3 do
			local sz = big * rng:NextNumber(0.5, 0.7)
			local a = i / 3 * math.pi * 2 + rng:NextNumber(0, 1)
			P(m, root, "Leaves", V(sz, sz, sz), CF(math.cos(a) * big * 0.4, h + rng:NextNumber(-0.5, 1.5) * sc, math.sin(a) * big * 0.4), col:Lerp(Color3.new(1, 1, 0.6), 0.12), nil, BALL, true)
		end
		return m, 3.5 * sc
	elseif kind == 2 then
		-- stacked pine
		local h = rng:NextNumber(2, 3) * sc
		P(m, root, "Trunk", V(h, 1.0 * sc, 1.0 * sc), CF(0, h / 2, 0) * vcyl(), trunkCol, nil, CYL, true)
		local col = Color3.fromHSV(rng:NextNumber(0.33, 0.42), 0.7, rng:NextNumber(0.45, 0.65))
		local y = h
		for tier = 1, 4 do
			local w = (7 - tier * 1.35) * sc
			local th = 2.0 * sc
			P(m, root, "Needles", V(w, th, w), CF(0, y + th / 2, 0) * ANG(0, rad(45 * tier), 0), col:Lerp(Color3.new(1, 1, 1), tier * 0.04), nil, nil, true)
			y += th * 0.8
		end
		return m, 3 * sc
	else
		-- puffy cloud tree
		local h = rng:NextNumber(5, 8) * sc
		P(m, root, "Trunk", V(h, 1.0 * sc, 1.0 * sc), CF(0, h / 2, 0) * vcyl(), trunkCol, nil, CYL, true)
		local col = leafColor(rng)
		for i = 1, 5 do
			local sz = rng:NextNumber(3.5, 5) * sc
			P(m, root, "Leaves", V(sz, sz, sz), CF(rng:NextNumber(-2, 2) * sc, h + rng:NextNumber(-1, 2.5) * sc, rng:NextNumber(-2, 2) * sc), col, nil, BALL, true)
		end
		return m, 3.5 * sc
	end
end

function Builder.Bush(rng)
	local m, root = Builder.NewModel("Bush")
	local col = leafColor(rng)
	for i = 1, 3 do
		local sz = rng:NextNumber(1.8, 3)
		P(m, root, "Bush", V(sz, sz, sz), CF(rng:NextNumber(-1.2, 1.2), sz * 0.3, rng:NextNumber(-1.2, 1.2)), col, nil, BALL, true)
	end
	if rng:NextNumber() < 0.4 then
		for i = 1, 3 do
			P(m, root, "Berry", V(0.4, 0.4, 0.4), CF(rng:NextNumber(-1, 1), rng:NextNumber(0.8, 1.6), rng:NextNumber(-1, 1)), RGB(240, 60, 80), nil, BALL, true)
		end
	end
	return m, 2
end

function Builder.Flowers(rng)
	local m, root = Builder.NewModel("Flowers")
	local cols = { RGB(255, 90, 120), RGB(255, 220, 60), RGB(140, 120, 255), RGB(255, 255, 255), RGB(255, 150, 60) }
	for i = 1, rng:NextInteger(4, 8) do
		local x, z = rng:NextNumber(-2, 2), rng:NextNumber(-2, 2)
		local stem = P(m, root, "Stem", V(0.1, 0.6, 0.1), CF(x, 0.3, z), RGB(70, 160, 60), nil, nil, true)
		stem.CanCollide = false
		local f = P(m, root, "Bloom", V(0.45, 0.45, 0.45), CF(x, 0.7, z), cols[rng:NextInteger(1, #cols)], nil, BALL, true)
		f.CanCollide = false
	end
	return m, 0
end

function Builder.Mushroom(rng)
	local m, root = Builder.NewModel("Mushroom")
	local s = rng:NextNumber(0.8, 1.6)
	P(m, root, "Stalk", V(1.2 * s, 0.6 * s, 0.6 * s), CF(0, 0.6 * s, 0) * vcyl(), RGB(250, 240, 220), nil, CYL, true)
	P(m, root, "Cap", V(1.8 * s, 1.8 * s, 1.8 * s), CF(0, 1.3 * s, 0), RGB(230, 50, 50), nil, BALL, true)
	for i = 1, 4 do
		local a = i / 4 * math.pi * 2
		P(m, root, "Dot", V(0.35 * s, 0.35 * s, 0.35 * s), CF(math.cos(a) * 0.6 * s, 1.85 * s, math.sin(a) * 0.6 * s), RGB(255, 255, 255), nil, BALL, true)
	end
	return m, 1.2 * s
end

function Builder.Rock(rng)
	local m, root = Builder.NewModel("Rock")
	for i = 1, 3 do
		local sz = rng:NextNumber(1.8, 4)
		P(m, root, "Rock", V(sz, sz, sz), CF(rng:NextNumber(-1.5, 1.5), sz * 0.25, rng:NextNumber(-1.5, 1.5)), Color3.fromHSV(0.6, 0.06, rng:NextNumber(0.6, 0.78)), nil, BALL, true)
	end
	return m, 3
end

function Builder.SandbagWall(rng)
	local m, root = Builder.NewModel("SandbagWall")
	for layer = 0, 2 do
		for i = -2, 2 do
			if not (layer == 2 and math.abs(i) == 2) then
				P(m, root, "Sandbag", V(1.8, 0.7, 0.9), CF(i * 1.8 + (layer % 2) * 0.9, 0.35 + layer * 0.7, 0), SAND, nil, nil, true)
			end
		end
	end
	return m, 5
end

function Builder.CrateStack(rng)
	local m, root = Builder.NewModel("Crates")
	local C = RGB(214, 150, 80)
	P(m, root, "Crate", V(2, 2, 2), CF(0, 1, 0), C, nil, nil, true)
	P(m, root, "Crate", V(2, 2, 2), CF(2.1, 1, 0.2) * ANG(0, 0.2, 0), C, nil, nil, true)
	P(m, root, "Crate", V(1.8, 1.8, 1.8), CF(1, 2.9, 0) * ANG(0, -0.3, 0), C, nil, nil, true)
	P(m, root, "Barrel", V(1.8, 1.1, 1.1), CF(-1.6, 0.9, 1) * vcyl(), RGB(230, 80, 60), nil, CYL, true)
	return m, 3.5
end

function Builder.Tent(rng)
	local m, root = Builder.NewModel("Tent")
	local G = Builder.Teams.Player
	P(m, root, "Roof", V(0.3, 5.4, 6), CF(-1.4, 1.8, 0) * ANG(0, 0, rad(-55)), G.Vehicle, nil, nil, true)
	P(m, root, "Roof", V(0.3, 5.4, 6), CF(1.4, 1.8, 0) * ANG(0, 0, rad(55)), G.Vehicle, nil, nil, true)
	P(m, root, "Pole", V(0.15, 4, 0.15), CF(0, 2, -3), WOOD, nil, nil, true)
	return m, 4.5
end

return Builder
