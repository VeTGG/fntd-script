-- Отладка: дойти пешком до точки shared.FNTD_TO, потом показать осмотр карты.
local player = game:GetService("Players").LocalPlayer
pcall(function() UserSettings():GetService("UserGameSettings").MasterVolume = 0 end)
local target = shared.FNTD_TO
local root = player.Character.HumanoidRootPart
local humanoid = player.Character:FindFirstChildOfClass("Humanoid")
local start = root.Position
local path = game:GetService("PathfindingService"):CreatePath({ AgentRadius = 2, AgentCanJump = true })
local ok = pcall(function() path:ComputeAsync(start, target) end)
local points = {}
if ok and path.Status == Enum.PathStatus.Success then
	for _, point in path:GetWaypoints() do table.insert(points, point.Position) end
end
table.insert(points, target)
for _, point in points do
	local deadline, last = os.clock() + 8, root.Position
	repeat
		humanoid:MoveTo(point)
		task.wait(0.1)
		if (root.Position - last).Magnitude > 60 then break end -- сработал перенос
		last = root.Position
	until ((root.Position - point) * Vector3.new(1, 0, 1)).Magnitude < 2.5 or os.clock() > deadline
end
task.wait(4)
loadstring(game:HttpGet("https://raw.githubusercontent.com/VeTGG/fntd-script/64c1d48/dev/inspect.lua"))()
