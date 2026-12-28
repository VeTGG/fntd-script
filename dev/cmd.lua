-- Отладка: ставит версию 967a0b5, затем копирует прибыль и ход матча.
local FARM = "967a0b5"
local TAG = shared.FNTD_SHA:sub(1, 4)
local installed = isfile("FNTD_sha.txt") and readfile("FNTD_sha.txt") or ""
if installed ~= FARM then
	writefile("FNTD_sha.txt", FARM)
	appendfile("FNTD_stats.txt", "== версия " .. FARM .. "\n")
	loadstring(game:HttpGet("https://raw.githubusercontent.com/VeTGG/fntd-script/" .. FARM .. "/FNTD_Christmas_Endless.lua"))()
end
local function file(name) return isfile(name) and readfile(name) or "нет" end
local function dump(value, depth)
	if type(value) ~= "table" then return tostring(value):sub(1, 60) end
	if depth > 5 then return "{…}" end
	local parts = {}
	for key, item in value do table.insert(parts, tostring(key) .. ":" .. dump(item, depth + 1)) end
	return "{" .. table.concat(parts, ", ") .. "}"
end
local answer = "нет ответа"
task.spawn(function()
	local data = game.ReplicatedStorage.Remotes.PlayerData.GetData:InvokeServer()
	answer = ("печеньки %s подарки %s\nendless %s\nrewards %s\nledgers %s\nstats %s"):format(tostring(data.Cookies), dump(data.Presents, 1), dump(data.Endless, 1), dump(data.GameRewards, 1), dump(data.Ledgers, 1), dump(data.Christmas and data.Christmas.Stats, 1))
end)
local limit = os.clock() + 8
repeat task.wait(0.2) until answer ~= "нет ответа" or os.clock() > limit
local attributes = {}
for key, value in game.ReplicatedStorage:FindFirstChild("Values") and game.ReplicatedStorage.Values:GetAttributes() or {} do
	table.insert(attributes, key .. ":" .. tostring(value))
end
setclipboard("DEVOUT " .. TAG .. "\n" .. answer .. "\nПРИБЫЛЬ " .. file("FNTD_profit.json") .. "\n" .. table.concat(attributes, " ") .. "\n" .. file("FNTD_stats.txt"):sub(-2500))
