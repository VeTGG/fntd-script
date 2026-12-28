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
local attributes = {}
for key, value in game.ReplicatedStorage:FindFirstChild("Values") and game.ReplicatedStorage.Values:GetAttributes() or {} do
	table.insert(attributes, key .. ":" .. tostring(value))
end
setclipboard("DEVOUT " .. TAG .. "\nПРИБЫЛЬ " .. file("FNTD_profit.json") .. "\n" .. table.concat(attributes, " ") .. "\n" .. file("FNTD_stats.txt"):sub(-5000))
