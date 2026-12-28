-- Отладка: в лобби запускает фарм, в матче читает, как клиент ставит и улучшает юнитов.
local SHA = shared.FNTD_SHA
if not shared.FNTD_DEV2 then
	shared.FNTD_DEV2 = true
	loadstring(game:HttpGet("https://raw.githubusercontent.com/VeTGG/fntd-script/" .. SHA .. "/b"))()
end
if game.PlaceId == 105214520989640 then
	writefile("FNTD_config.json", '{"enabled":true,"mode":"Naughty","mute":true}')
	loadstring(game:HttpGet("https://raw.githubusercontent.com/VeTGG/fntd-script/" .. shared.FNTD_SHA .. "/FNTD_Christmas_Endless.lua"))()
	return
end
local player = game.Players.LocalPlayer
local scripts, gui, RS = player.PlayerScripts, player.PlayerGui, game.ReplicatedStorage
local out, began = {}, os.clock()
local function show() setclipboard("DEVOUT " .. SHA:sub(1, 4) .. " " .. table.concat(out, "\n")) end

-- Таблицы настроек целиком, без функций.
local function dump(value, depth)
	if type(value) ~= "table" then return typeof(value) == "string" and '"' .. value .. '"' or tostring(value) end
	if depth > 6 then return "{…}" end
	local parts = {}
	for key, item in value do
		if type(item) ~= "function" then table.insert(parts, tostring(key) .. "=" .. dump(item, depth + 1)) end
	end
	return "{" .. table.concat(parts, ",") .. "}"
end
for i = 1, 5 do
	local slot = gui.Placement.Hotbar.Main:FindFirstChild(tostring(i))
	local names = {}
	for _, obj in slot and slot:GetDescendants() or {} do
		if obj:IsA("TextLabel") then table.insert(names, obj.Name .. "=" .. obj.Text) end
	end
	table.insert(out, "SLOT " .. i .. " " .. table.concat(names, "; ") .. " " .. dump(slot and slot:GetAttributes() or {}, 1))
end
local spawnPart = workspace.Map:FindFirstChild("Spawn")
table.insert(out, "MAP " .. #workspace.Map.TowerArea:GetDescendants() .. " paths " .. #workspace.Map.Paths:GetDescendants() .. " spawn " .. tostring(spawnPart and spawnPart.ClassName))
show()
for _, obj in { scripts.Placement, scripts.UI.Upgrades, scripts.UI.Hotbar, gui.Top.SkipWave.Client, scripts.SpeedButton, gui.Completed.Client } do
	task.spawn(function()
		local ok, text = pcall(decompile, obj)
		table.insert(out, ("===== %s %.1f с"):format(obj:GetFullName(), os.clock() - began))
		table.insert(out, ok and (text:gsub("\n%s*\n", "\n"):gsub("    ", " ")) or "нет: " .. tostring(text))
		pcall(writefile, "FNTD_dump.txt", table.concat(out, "\n"))
		show()
	end)
end
