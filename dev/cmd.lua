-- Отладка: ставит нужную версию фарма, затем каждым нажатием отдаёт следующую страницу вывода. Последняя страница: ход матча.
local FARM = "25d3f82"
local SHA = shared.FNTD_SHA
local TAG = SHA:sub(1, 4)
local installed = isfile("FNTD_sha.txt") and readfile("FNTD_sha.txt") or ""
if installed:sub(1, 7) ~= FARM then
	loadstring(game:HttpGet("https://raw.githubusercontent.com/VeTGG/fntd-script/" .. FARM .. "/FNTD_Christmas_Endless.lua"))()
	writefile("FNTD_sha.txt", FARM)
	appendfile("FNTD_stats.txt", "== версия " .. FARM .. "\n")
end
local function page()
	local n = tonumber(readfile("FNTD_out_" .. TAG .. "_n.txt"))
	local at = isfile("FNTD_out_" .. TAG .. "_i.txt") and tonumber(readfile("FNTD_out_" .. TAG .. "_i.txt")) or 0
	at = at % (n + 1) + 1
	writefile("FNTD_out_" .. TAG .. "_i.txt", tostring(at))
	setclipboard("DEVOUT " .. TAG .. " " .. at .. "/" .. n + 1 .. "\n" .. (at > n and readfile("FNTD_stats.txt"):sub(-6000) or readfile("FNTD_out_" .. TAG .. "_" .. at .. ".txt")))
end
if isfile("FNTD_out_" .. TAG .. "_n.txt") then return page() end

local RS, player = game.ReplicatedStorage, game.Players.LocalPlayer
local out, waiting = {}, 0
local function add(text) table.insert(out, text) end
local function job(name, run)
	waiting += 1
	task.spawn(function()
		local ok, text = pcall(run)
		add("===== " .. name .. "\n" .. tostring(text))
		waiting -= 1
	end)
end
local function dump(value, depth)
	if type(value) ~= "table" then return tostring(value):sub(1, 60) end
	if depth > 4 then return "{…}" end
	local parts, count = {}, 0
	for key, item in value do
		if type(item) ~= "function" then
			count += 1
			if count > 40 then table.insert(parts, "…") break end
			table.insert(parts, tostring(key):sub(1, 40) .. ":" .. dump(item, depth + 1))
		end
	end
	return "{" .. table.concat(parts, ", ") .. "}"
end
for _, item in player.leaderstats:GetChildren() do add("LS " .. item.Name .. " " .. tostring(item.Value)) end
job("Data", function()
	local data = require(RS.PlayerData.ClientState).GetData()
	local lines = {}
	for key, item in data do table.insert(lines, tostring(key) .. " = " .. dump(item, 2):sub(1, 700)) end
	return table.concat(lines, "\n")
end)
job("Currencies", function() return dump(require(RS.Shared.Config.Currencies), 1) end)
job("Places", function() return dump(require(RS.Shared.Places), 1) end)
for _, obj in { RS.PlayerData.ClientState, player.PlayerScripts.AutoRejoinClient, player.PlayerGui.Endless.Client, player.PlayerScripts.UI.Top } do
	job(obj.Name, function() return (decompile(obj):gsub("\n%s*%-%- upvalues[^\n]*", ""):gsub("\n%s*\n", "\n"):sub(1, 9000)) end)
end
local deadline = os.clock() + 20
repeat task.wait(0.2) until waiting == 0 or os.clock() > deadline
add("НЕ ДОЖДАЛСЯ " .. waiting)
local text = table.concat(out, "\n")
local n = math.ceil(#text / 9000)
for i = 1, n do writefile("FNTD_out_" .. TAG .. "_" .. i .. ".txt", text:sub(i * 9000 - 8999, i * 9000)) end
writefile("FNTD_out_" .. TAG .. "_n.txt", tostring(n))
page()
