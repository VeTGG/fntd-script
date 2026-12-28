-- Отладка: в лобби запускает фарм, в матче читает, как клиент ставит и улучшает юнитов.
if game.PlaceId == 105214520989640 then
	writefile("FNTD_config.json", '{"enabled":true,"mode":"Naughty","mute":true}')
	loadstring(game:HttpGet("https://raw.githubusercontent.com/VeTGG/fntd-script/" .. shared.FNTD_SHA .. "/FNTD_Christmas_Endless.lua"))()
	return
end
local out = {}
local function add(...)
	local parts = { ... }
	for i, part in parts do parts[i] = tostring(part) end
	table.insert(out, table.concat(parts, " "))
end
local player = game.Players.LocalPlayer
local scripts = player.PlayerScripts
for _, obj in { scripts.Placement, scripts.UI.Upgrades, scripts.UI.Hotbar, player.PlayerGui.Top.SkipWave.Client, scripts.SpeedButton, player.PlayerGui.Completed.Client } do
	local ok, text = pcall(decompile, obj)
	add("=====", obj:GetFullName())
	add(ok and text:gsub("\n%s*\n", "\n"):gsub("    ", " ") or "нет: " .. tostring(text))
end
setclipboard("DEVOUT " .. table.concat(out, "\n"))
