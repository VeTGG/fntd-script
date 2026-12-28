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
local function snapshot()
	local data = require(RS.PlayerData.ClientState).GetData()
	return ("%s волна %s печеньки %s подарки %s опыт %s endless %s"):format(os.date("%X"), tostring(RS.Values.Wave.Value),
		tostring(data.Cookies), dump(data.Presents, 1), tostring(data.ChristmasXP), dump(data.Endless, 1))
end
job("Прибыль", function()
	local first = snapshot()
	task.wait(45)
	return first .. "\n" .. snapshot() .. "\n" .. dump(RS.Values:GetAttributes(), 1)
end)
job("Награды", function()
	local misc = require(RS.Configs.Misc)
	local lines = {}
	for key, item in misc do table.insert(lines, tostring(key) .. " = " .. (key == "EndlessRewards" and dump(item[20], 1) or type(item))) end
	return table.concat(lines, "\n")
end)
job("Функции", function()
	return ("request %s http_request %s ErrorCode %s identity %s"):format(tostring(request), tostring(http_request), tostring(game:GetService("GuiService"):GetErrorCode()), tostring(getthreadidentity and getthreadidentity()))
end)
job("Подарки", function() return dump(require(RS.Shared.Config.Christmas), 1):sub(1, 3000) end)
job("NaughtyNice", function() return (decompile(player.PlayerGui.NaughtyNice.Client):gsub("\n%s*%-%- upvalues[^\n]*", ""):sub(1, 2500)) end)
local deadline = os.clock() + 55
repeat task.wait(0.2) until waiting == 0 or os.clock() > deadline
add("НЕ ДОЖДАЛСЯ " .. waiting)
local text = table.concat(out, "\n")
local n = math.ceil(#text / 9000)
for i = 1, n do writefile("FNTD_out_" .. TAG .. "_" .. i .. ".txt", text:sub(i * 9000 - 8999, i * 9000)) end
writefile("FNTD_out_" .. TAG .. "_n.txt", tostring(n))
page()
