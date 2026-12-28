-- Отладка: из матча уходит в лобби с выключенным фармом; в лобби собирает всё, что связано с наградами Endless.
local TAG = shared.FNTD_SHA:sub(1, 4)
local LOBBY = 105214520989640
local RS, player = game.ReplicatedStorage, game.Players.LocalPlayer
if game.PlaceId ~= LOBBY then
	local text = readfile("FNTD_config.json"):gsub('"enabled":true', '"enabled":false')
	writefile("FNTD_config.json", text)
	local teleports, log = game:GetService("TeleportService"), {}
	local link = teleports.TeleportInitFailed:Connect(function(who, result, message, place)
		table.insert(log, ("%s | %s | %s"):format(tostring(result), tostring(message), tostring(place)))
	end)
	local ok, err = pcall(function() teleports:Teleport(LOBBY, player) end)
	table.insert(log, "вызов " .. tostring(ok) .. " " .. tostring(err))
	task.wait(12)
	link:Disconnect()
	setclipboard("DEVOUT " .. TAG .. " телепорт\n" .. table.concat(log, "\n"))
	task.wait(3)
	RS.Remotes.Main.Leave:FireServer()
	return
end
local function page()
	local n = tonumber(readfile("FNTD_out_" .. TAG .. "_n.txt"))
	local at = isfile("FNTD_out_" .. TAG .. "_i.txt") and tonumber(readfile("FNTD_out_" .. TAG .. "_i.txt")) or 0
	at = at % n + 1
	writefile("FNTD_out_" .. TAG .. "_i.txt", tostring(at))
	setclipboard("DEVOUT " .. TAG .. " " .. at .. "/" .. n .. "\n" .. readfile("FNTD_out_" .. TAG .. "_" .. at .. ".txt"))
end
if isfile("FNTD_out_" .. TAG .. "_n.txt") then return page() end
local out, waiting = {}, 0
local function add(text) table.insert(out, text) end
local function dump(value, depth)
	if type(value) ~= "table" then return tostring(value):sub(1, 60) end
	if depth > 5 then return "{…}" end
	local parts = {}
	for key, item in value do table.insert(parts, tostring(key) .. ":" .. dump(item, depth + 1)) end
	return "{" .. table.concat(parts, ", ") .. "}"
end
local function job(name, run)
	waiting += 1
	task.spawn(function()
		local ok, text = pcall(run)
		add("===== " .. name .. "\n" .. tostring(text))
		waiting -= 1
	end)
end
job("Data", function()
	local data = RS.Remotes.PlayerData.GetData:InvokeServer()
	return ("печеньки %s подарки %s endless %s"):format(tostring(data.Cookies), dump(data.Presents, 1), dump(data.Endless, 1))
end)
local names = {}
for _, item in RS:GetDescendants() do
	if item:IsA("RemoteEvent") or item:IsA("RemoteFunction") then table.insert(names, item:GetFullName():gsub("ReplicatedStorage%.", "") .. "") end
end
add("REMOTES " .. table.concat(names, " "))
for _, item in player.PlayerGui:GetDescendants() do
	if (item:IsA("TextLabel") or item:IsA("TextButton")) and (item.Text:lower():find("claim") or item.Text:lower():find("reward")) then
		add("TEXT " .. item:GetFullName():gsub(player.Name, "ME") .. " = " .. item.Text:sub(1, 60))
	end
end
for _, root in { player.PlayerGui, player.PlayerScripts } do
	for _, item in root:GetDescendants() do
		if item:IsA("LocalScript") then
			job(item:GetFullName():gsub(player.Name, "ME") .. "", function()
				local code = decompile(item):gsub("\n%s*%-%- upvalues[^\n]*", ""):gsub("\n%s*\n", "\n")
				if not code:find("Endless") then return "-" end
				return code:sub(1, 8000)
			end)
		end
	end
end
local deadline = os.clock() + 50
repeat task.wait(0.2) until waiting == 0 or os.clock() > deadline
for i = #out, 1, -1 do if out[i]:sub(-2) == "\n-" then table.remove(out, i) end end
add("НЕ ДОЖДАЛСЯ " .. waiting)
local text = table.concat(out, "\n")
local n = math.ceil(#text / 9000)
for i = 1, n do writefile("FNTD_out_" .. TAG .. "_" .. i .. ".txt", text:sub(i * 9000 - 8999, i * 9000)) end
writefile("FNTD_out_" .. TAG .. "_n.txt", tostring(n))
page()
