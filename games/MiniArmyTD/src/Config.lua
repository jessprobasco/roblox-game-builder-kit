-- Config (ModuleScript in ReplicatedStorage)
-- All tuning for Mini Army Tower Defense lives here.

local Config = {}

---------------------------------------------------------------------------
-- Match
---------------------------------------------------------------------------
Config.StartingMoney = 500        -- every match starts with this (plus War Bonds research)
Config.MaxWaves = 20
Config.IntermissionTime = 20
Config.FirstIntermission = 30
Config.SpawnRadius = 192          -- enemies spawn inside the forest ring
Config.ForestInner = 168          -- forest band (enemies walk out of it)
Config.ForestOuter = 225
Config.BuildRadius = 150          -- you can deploy inside this circle
Config.ArenaSpacing = 1500        -- each player's private arena is this far apart
Config.MaxUnits = 60
Config.SellRefund = 0.6
Config.MaxLevel = 3

Config.HQs = {
	{ Name = "HQ Alpha",   Position = Vector3.new(48, 0, 48) },
	{ Name = "HQ Bravo",   Position = Vector3.new(-48, 0, 48) },
	{ Name = "HQ Charlie", Position = Vector3.new(-48, 0, -48) },
	{ Name = "HQ Delta",   Position = Vector3.new(48, 0, -48) },
}
Config.HQHealth = 2000
Config.HQRadius = 7

---------------------------------------------------------------------------
-- Sounds (built into Roblox Studio so they always load; swap in rbxassetid:// ids any time)
---------------------------------------------------------------------------
local BOOM = "rbxasset://sounds/impact_explosion_03.mp3"
Config.Sounds = {
	Rifle      = { Id = BOOM, Speed = 3.4, Volume = 0.35, Len = 0.14, Gap = 0.05 },
	Sniper     = { Id = BOOM, Speed = 2.0, Volume = 0.8,  Len = 0.4,  Gap = 0.05 },
	MG         = { Id = BOOM, Speed = 4.2, Volume = 0.25, Len = 0.08, Gap = 0.06 },
	EnemyRifle = { Id = BOOM, Speed = 3.0, Volume = 0.25, Len = 0.14, Gap = 0.07 },
	Cannon     = { Id = BOOM, Speed = 1.15, Volume = 0.9, Len = 1.2,  Gap = 0.1 },
	Missile    = { Id = BOOM, Speed = 1.6, Volume = 0.6,  Len = 0.6,  Gap = 0.1 },
	Shield     = { Id = "rbxasset://sounds/action_jump.mp3", Speed = 1.8, Volume = 0.8, Len = 0.6, Gap = 0.08 },
	Explosion  = { Id = BOOM, Speed = 0.9, Volume = 1.0,  Len = 2.5,  Gap = 0.08 },
	BigBoom    = { Id = BOOM, Speed = 0.6, Volume = 1.6,  Len = 4,    Gap = 0.2 },
	EnemyDeath = { Id = "rbxasset://sounds/oof.ogg",  Speed = 1.5, Volume = 0.35, Len = 1, Gap = 0.08 },
	UnitDeath  = { Id = "rbxasset://sounds/ouch.ogg", Speed = 1.3, Volume = 0.6,  Len = 1.2, Gap = 0.1 },
	Place      = { Id = "rbxasset://sounds/action_jump_land.mp3", Speed = 0.8, Volume = 1, Len = 1, Gap = 0 },
	Upgrade    = { Id = "rbxasset://sounds/action_get_up.mp3",    Speed = 1.2, Volume = 1, Len = 1, Gap = 0 },
	Sell       = { Id = "rbxasset://sounds/action_jump.mp3",      Speed = 0.7, Volume = 1, Len = 1, Gap = 0 },
	Click      = { Id = "rbxasset://sounds/volume_slider.ogg",    Speed = 1,   Volume = 0.8, Len = 0.5, Gap = 0 },
	Error      = { Id = "rbxasset://sounds/ouch.ogg",             Speed = 0.8, Volume = 0.5, Len = 1, Gap = 0.2 },
	Research   = { Id = "rbxasset://sounds/action_get_up.mp3",    Speed = 0.8, Volume = 1, Len = 1.5, Gap = 0 },
	WaveStart  = { Id = BOOM, Speed = 0.45, Volume = 0.9, Len = 3, Gap = 0 },
}

---------------------------------------------------------------------------
-- Units. Unlock = "Free" | "Research" | "Robux"
-- Leash = how far a unit may walk/drive away from where you placed it (0 = stays put)
---------------------------------------------------------------------------
Config.Units = {
	{
		Id = "Soldier", Name = "Foot Soldier", Cost = 100, Unlock = "Free",
		Damage = 7, Range = 22, FireRate = 0.7, HP = 100, Leash = 12, MoveSpeed = 7,
		Sound = "Rifle", Tracer = Color3.fromRGB(255, 230, 120), Footprint = 1.3, BarHeight = 4,
		Desc = "Basic mini rifleman. Patrols around his post.",
	},
	{
		Id = "Sniper", Name = "Sniper", Cost = 250, Unlock = "Research", ResearchCost = 300,
		Damage = 55, Range = 70, FireRate = 2.4, HP = 70, Leash = 0,
		Sound = "Sniper", Tracer = Color3.fromRGB(180, 240, 255), Footprint = 1.3, BarHeight = 4,
		Desc = "Huge range and damage. Stays hidden in place.",
	},
	{
		Id = "Rocket", Name = "Rocket Soldier", Cost = 350, Unlock = "Research", ResearchCost = 700,
		Damage = 40, Range = 28, FireRate = 2.6, HP = 110, Splash = 6, Leash = 10, MoveSpeed = 6,
		Sound = "Missile", Tracer = Color3.fromRGB(255, 120, 40), Footprint = 1.3, BarHeight = 4,
		Desc = "Bazooka trooper. Blasts groups of enemies.",
	},
	{
		Id = "Turret", Name = "MG Turret", Cost = 400, Unlock = "Research", ResearchCost = 1000,
		Damage = 5, Range = 30, FireRate = 0.12, HP = 350, Leash = 0,
		Sound = "MG", Tracer = Color3.fromRGB(255, 200, 80), Footprint = 2.5, BarHeight = 4.5,
		Desc = "Sandbagged machine gun nest. Shreds crowds.",
	},
	{
		Id = "Humvee", Name = "Humvee", Cost = 600, Unlock = "Research", ResearchCost = 1500,
		Damage = 6, Range = 30, FireRate = 0.15, HP = 450, Leash = 20, MoveSpeed = 12,
		Sound = "MG", Tracer = Color3.fromRGB(255, 210, 90), Footprint = 2.6, BarHeight = 4.5,
		Desc = "Fast patrol truck with a roof gunner.",
	},
	{
		Id = "Tank", Name = "Tank", Cost = 800, Unlock = "Research", ResearchCost = 3000,
		Damage = 70, Range = 40, FireRate = 2.6, HP = 750, Splash = 9, Leash = 8, MoveSpeed = 4,
		Sound = "Cannon", Tracer = Color3.fromRGB(255, 160, 60), Footprint = 3.5, BarHeight = 5,
		Desc = "Armored cannon. Explosive splash damage.",
	},
	{
		Id = "Jet", Name = "Fighter Jet", Cost = 1500, Unlock = "Research", ResearchCost = 6000,
		Damage = 45, Range = 60, FireRate = 1.3, HP = 0, Splash = 8, Leash = 0, Orbit = 20, Altitude = 26,
		Sound = "Missile", Tracer = Color3.fromRGB(255, 120, 40), Footprint = 3.2, BarHeight = 3,
		Desc = "Circles its airstrip firing missiles. Can't be shot down.",
	},
	{
		Id = "Super", Name = "Super Soldier", Cost = 1000, Unlock = "Robux", Pass = "SuperSoldier",
		Damage = 60, Range = 30, FireRate = 0.9, HP = 1500, Chain = 3, Regen = 15, Leash = 24, MoveSpeed = 16,
		Sound = "Shield", Tracer = Color3.fromRGB(120, 180, 255), Footprint = 1.5, BarHeight = 4.5,
		Desc = "Hero with a star shield that bounces between 3 enemies. Heals over time.",
	},
	{
		Id = "Bomber", Name = "Stealth Bomber", Cost = 2500, Unlock = "Robux", Pass = "Bomber",
		Damage = 120, Range = 80, FireRate = 4, HP = 0, Splash = 12, Bombs = 4, Leash = 0, Orbit = 45, Altitude = 45,
		Sound = "BigBoom", Tracer = Color3.fromRGB(255, 120, 40), Footprint = 3.6, BarHeight = 3,
		Desc = "Huge flying wing that carpet-bombs enemy groups.",
	},
}
Config.UnitsById = {}
for i, u in ipairs(Config.Units) do
	u.Order = i
	Config.UnitsById[u.Id] = u
end

function Config.GetStats(def, level)
	local l = level - 1
	return {
		Damage = math.floor(def.Damage * (1.45 ^ l) + 0.5),
		Range = def.Range * (1.12 ^ l),
		FireRate = def.FireRate * (0.85 ^ l),
		MaxHP = math.floor(def.HP * (1.35 ^ l)),
	}
end
function Config.UpgradeCost(def, level)
	if level >= Config.MaxLevel then return 0 end
	return math.floor(def.Cost * 0.75 * level / 5 + 0.5) * 5
end

---------------------------------------------------------------------------
-- Lobby research (paid with Cash earned in matches)
---------------------------------------------------------------------------
Config.Upgrades = {
	{ Id = "WarBonds", Name = "War Bonds", Desc = "+$100 starting money per level", Costs = { 500, 1500, 3500 } },
	{ Id = "Fortify",  Name = "Fortified HQs", Desc = "+25% HQ health per level", Costs = { 800, 2000, 4500 } },
}
Config.UpgradesById = {}
for _, u in ipairs(Config.Upgrades) do
	Config.UpgradesById[u.Id] = u
end

---------------------------------------------------------------------------
-- Robux game passes.
-- After you publish, create each pass on the Creator Dashboard and paste its id here.
-- While the id is 0, the Buy button gives the item for free INSIDE STUDIO ONLY so you can test.
---------------------------------------------------------------------------
Config.Passes = {
	{ Key = "SuperSoldier", Name = "Super Soldier", Robux = 199, GamePassId = 0, Desc = "Unlock the Super Soldier hero." },
	{ Key = "Bomber",       Name = "Stealth Bomber", Robux = 299, GamePassId = 0, Desc = "Unlock the Stealth Bomber." },
	{ Key = "DoubleCash",   Name = "2x Cash",        Robux = 249, GamePassId = 0, Desc = "Earn double Cash from every match." },
}
Config.PassesByKey = {}
for _, p in ipairs(Config.Passes) do
	Config.PassesByKey[p.Key] = p
end

---------------------------------------------------------------------------
-- Enemy forces (red uniforms)
---------------------------------------------------------------------------
Config.Enemies = {
	Rifleman = { Name = "Rifleman", HP = 60,   Speed = 6,   Damage = 6,  Range = 16, FireRate = 1.5,  Reward = 12,  HitHeight = 1.7, Sound = "EnemyRifle" },
	Runner   = { Name = "Runner",   HP = 35,   Speed = 12,  Damage = 4,  Range = 10, FireRate = 0.5,  Reward = 10,  HitHeight = 1.5, Sound = "EnemyRifle" },
	Bazooka  = { Name = "Bazooka",  HP = 90,   Speed = 5,   Damage = 45, Range = 26, FireRate = 3.2,  Reward = 25,  HitHeight = 1.7, Sound = "Missile", Splash = 5 },
	Heavy    = { Name = "Heavy Gunner", HP = 260, Speed = 4, Damage = 4, Range = 20, FireRate = 0.22, Reward = 35,  HitHeight = 2.2, Sound = "MG" },
	Tank     = { Name = "Enemy Tank", HP = 1500, Speed = 3.2, Damage = 80, Range = 32, FireRate = 3.2, Reward = 150, HitHeight = 2, Sound = "Cannon", Splash = 7, Big = true },
}

function Config.GetWave(n)
	local list = {}
	local function add(id, count)
		for _ = 1, count do
			table.insert(list, id)
		end
	end
	add("Rifleman", 3 + n * 2)
	if n >= 2 then add("Runner", n * 2 - 1) end
	if n >= 4 then add("Bazooka", math.floor(n / 2)) end
	if n >= 6 then add("Heavy", math.floor((n - 4) / 2)) end
	if n % 5 == 0 then add("Tank", n // 5) end
	if n >= 12 then add("Tank", (n - 10) // 3) end
	for i = #list, 2, -1 do
		local j = math.random(1, i)
		list[i], list[j] = list[j], list[i]
	end
	local interval = math.max(0.25, 1.4 - n * 0.06)
	local hpMult = 1 + (n - 1) * 0.13
	return list, interval, hpMult
end

return Config
