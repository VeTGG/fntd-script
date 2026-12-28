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
local out = {}
local function add(text) table.insert(out, text) end

-- Таблицы настроек целиком, без функций.
local function dump(value, depth)
	if type(value) ~= "table" then return tostring(value) end
	if depth > 6 then return "{…}" end
	local parts = {}
	for key, item in value do
		if type(item) ~= "function" then table.insert(parts, tostring(key) .. ":" .. dump(item, depth + 1)) end
	end
	return "{" .. table.concat(parts, ", ") .. "}"
end

add("WAVE " .. RS.Values.Wave.Value .. " HP " .. RS.Values.BaseHealth.Value .. " MONEY " .. player.Money.Value)
local ok, towers = pcall(require, RS.Configs.Towers)
add("CFG " .. tostring(ok))
for _, slot in gui.Placement.Hotbar.Main:GetChildren() do
	if slot:IsA("ImageButton") then
		local name = slot.TowerName.Value
		add("SLOT " .. slot.LayoutOrder .. " " .. slot.Name .. " [" .. name .. "] " .. (ok and dump(towers[name], 1) or ""))
	end
end
for _, item in { RS.Configs.Game.ChristmasEndless, RS.Shared.GameSpeed } do
	local good, value = pcall(require, item)
	add(item.Name .. " " .. (good and dump(value, 1):sub(1, 5000) or tostring(value)))
end
local waiting = 0
for _, obj in { scripts.UI.Upgrades, gui.Top.SkipWave.Client, scripts.SpeedButton, gui.Completed.Client, RS.Modules.TowerHeight } do
	waiting += 1
	task.spawn(function()
		local good, text = pcall(decompile, obj)
		text = good and text:gsub("\n%s*%-%- upvalues[^\n]*", ""):gsub("\n%s*\n", "\n") or "нет " .. tostring(text)
		add("===== " .. obj.Name .. "\n" .. text)
		waiting -= 1
	end)
end
local deadline = os.clock() + 25
repeat task.wait(0.2) until waiting == 0 or os.clock() > deadline
add("НЕ ДОЖДАЛСЯ " .. waiting)
setclipboard("DEVOUT " .. SHA:sub(1, 4) .. " " .. table.concat(out, "\n"))
