-- Отладка: печеньки, подарки и невыданные награды.
local TAG = shared.FNTD_SHA:sub(1, 4)
local function dump(value, depth)
	if type(value) ~= "table" then return tostring(value):sub(1, 60) end
	if depth > 5 then return "{…}" end
	local parts = {}
	for key, item in value do table.insert(parts, tostring(key) .. ":" .. dump(item, depth + 1)) end
	return "{" .. table.concat(parts, ", ") .. "}"
end
local data = game.ReplicatedStorage.Remotes.PlayerData.GetData:InvokeServer()
setclipboard(("DEVOUT %s\nместо %d печеньки %s предметы %s подарки %s\nendless %s\nПРИБЫЛЬ %s\n%s"):format(TAG, game.PlaceId, tostring(data.Cookies), dump(data.Items, 1),
	dump(data.Presents, 1), dump(data.Endless, 1), isfile("FNTD_profit.json") and readfile("FNTD_profit.json") or "нет", readfile("FNTD_stats.txt"):sub(-3000)))
