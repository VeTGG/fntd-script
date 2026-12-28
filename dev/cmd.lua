-- Отладка: ставит нужную версию фарма один раз, затем каждым нажатием копирует ход матча и размеры юнитов.
local FARM = "25d3f82"
local SHA = shared.FNTD_SHA
local installed = isfile("FNTD_sha.txt") and readfile("FNTD_sha.txt") or ""
if installed:sub(1, 7) ~= FARM then
	loadstring(game:HttpGet("https://raw.githubusercontent.com/VeTGG/fntd-script/" .. FARM .. "/FNTD_Christmas_Endless.lua"))()
	writefile("FNTD_sha.txt", FARM)
	appendfile("FNTD_stats.txt", "== версия " .. FARM .. "\n")
end
local out = {}
local towers = workspace:FindFirstChild("Towers")
for _, tower in towers and towers:GetChildren() or {} do
	local box = tower:FindFirstChild("Hitbox")
	local size, pos = box and box.Size or Vector3.zero, box and box.Position or Vector3.zero
	local children = {}
	for _, item in tower:GetChildren() do
		if item:IsA("ValueBase") then table.insert(children, item.Name .. ":" .. tostring(item.Value)) end
	end
	table.insert(out, ("%s @%.0f,%.0f box %.1f,%.1f %s"):format(tower.Name, pos.X, pos.Z, size.X, size.Z, table.concat(children, " ")))
end
if workspace:FindFirstChild("Map") then
	for _, folder in workspace.Map.Paths:GetChildren() do
		local nodes = {}
		for _, part in folder:GetChildren() do table.insert(nodes, ("%s:%.0f,%.0f"):format(part.Name, part.Position.X, part.Position.Z)) end
		table.insert(out, "ПУТЬ " .. table.concat(nodes, " "))
	end
	for _, part in workspace.Map.TowerArea:GetDescendants() do
		if part:IsA("BasePart") then
			table.insert(out, ("ЗОНА %.1f,%.1f %.1fx%.1f угол %.0f"):format(part.Position.X, part.Position.Z, part.Size.X, part.Size.Z, part.Orientation.Y))
		end
	end
end
setclipboard("DEVOUT " .. SHA:sub(1, 4) .. "\n" .. table.concat(out, "\n") .. "\n" .. (isfile("FNTD_stats.txt") and readfile("FNTD_stats.txt") or "пусто"):sub(-5000))
