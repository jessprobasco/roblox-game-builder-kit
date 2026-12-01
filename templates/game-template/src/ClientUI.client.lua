-- ClientUI (LocalScript in StarterPlayerScripts)
-- UI, input and visual effects. Never decide game outcomes here.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local Notify = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Notify")

local gui = Instance.new("ScreenGui")
gui.Name = "MainUI"
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")

local banner = Instance.new("TextLabel")
banner.AnchorPoint = Vector2.new(0.5, 0)
banner.Position = UDim2.new(0.5, 0, 0, 60)
banner.Size = UDim2.fromOffset(420, 44)
banner.BackgroundColor3 = Color3.fromRGB(70, 130, 230)
banner.TextColor3 = Color3.new(1, 1, 1)
banner.Font = Enum.Font.FredokaOne
banner.TextScaled = true
banner.Visible = false
banner.Parent = gui
Instance.new("UICorner", banner).CornerRadius = UDim.new(0, 12)

Notify.OnClientEvent:Connect(function(text)
	banner.Text = text
	banner.Visible = true
	task.delay(3, function() banner.Visible = false end)
end)
