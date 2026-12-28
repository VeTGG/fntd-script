-- Первое нажатие ставит версию, второе заканчивает матч досрочно, чтобы проверить повтор.
local env = getgenv and getgenv() or _G
if (isfile("FNTD_sha.txt") and readfile("FNTD_sha.txt") or "") == "c64871e" then
	appendfile("FNTD_stats.txt", "== проверка: досрочный конец матча\n")
	game.ReplicatedStorage.Values:SetAttribute("BossesKilled", 19)
	return
end
writefile("FNTD_sha.txt", "c64871e")
appendfile("FNTD_stats.txt", "== версия c64871e\n")
-- Останавливаем старую копию, чтобы она не перезаписала счётчик, и учитываем два матча до его появления (1565 с, волна 120).
env.FNTD_RUN = nil
task.wait(2)
if not isfile("FNTD_fix1.txt") then
	writefile("FNTD_fix1.txt", "1")
	local http = game:GetService("HttpService")
	local profit = http:JSONDecode(readfile("FNTD_profit.json"))
	profit.seconds += 1565
	profit.matches += 1
	profit.best["Exit 50+"] = 120
	writefile("FNTD_profit.json", http:JSONEncode(profit))
end
loadstring(game:HttpGet("https://raw.githubusercontent.com/VeTGG/fntd-script/c64871e/FNTD_Christmas_Endless.lua"))()
