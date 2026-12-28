-- Отладка: печеньки, подарки и невыданные награды.
local TAG = shared.FNTD_SHA:sub(1, 4)
if (isfile("FNTD_sha.txt") and readfile("FNTD_sha.txt") or "") ~= "bb0f662" then
	writefile("FNTD_sha.txt", "bb0f662")
	appendfile("FNTD_stats.txt", "== версия bb0f662\n")
	-- Останавливаем старую копию, чтобы она не перезаписала счётчик, и учитываем два матча до его появления (1565 с, волна 120).
	local env = getgenv and getgenv() or shared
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
	loadstring(game:HttpGet("https://raw.githubusercontent.com/VeTGG/fntd-script/bb0f662/FNTD_Christmas_Endless.lua"))()
end
local function dump(value, depth)
	if type(value) ~= "table" then return tostring(value):sub(1, 60) end
	if depth > 5 then return "{…}" end
	local parts = {}
	for key, item in value do table.insert(parts, tostring(key) .. ":" .. dump(item, depth + 1)) end
	return "{" .. table.concat(parts, ", ") .. "}"
end
local data = game.ReplicatedStorage.Remotes.PlayerData.GetData:InvokeServer()
setclipboard(("DEVOUT %s\nместо %d печеньки %s предметы %s подарки %s\nendless %s\nПРИБЫЛЬ %s\n%s"):format(TAG, game.PlaceId, tostring(data.Cookies), dump(data.Items, 1),
	dump(data.Presents, 1), dump(data.Endless, 1), isfile("FNTD_profit.json") and readfile("FNTD_profit.json") or "нет", readfile("FNTD_stats.txt"):sub(-6000)))
