-- Отладка: в лобби запускает фарм, в матче собирает его устройство в буфер обмена.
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
local ok, err = pcall(function()
	local RS = game:GetService("ReplicatedStorage")
	add("place", game.PlaceId, "decompile", decompile ~= nil, "getsenv", getsenv ~= nil, "hook", hookmetamethod ~= nil)
	add("WORKSPACE")
	for _, child in workspace:GetChildren() do
		local kids = {}
		for i, kid in child:GetChildren() do if i <= 14 then table.insert(kids, kid.Name) end end
		add(child.Name .. ":" .. child.ClassName, #child:GetChildren(), "{" .. table.concat(kids, ",") .. "}")
	end
	add("RS")
	for _, child in RS:GetChildren() do
		local kids = {}
		for i, kid in child:GetChildren() do if i <= 14 then table.insert(kids, kid.Name) end end
		add(child.Name .. ":" .. child.ClassName, #child:GetChildren(), "{" .. table.concat(kids, ",") .. "}")
	end
	add("REMOTES")
	for _, obj in RS:GetDescendants() do
		if obj:IsA("RemoteEvent") or obj:IsA("RemoteFunction") then
			add((obj:GetFullName():gsub("ReplicatedStorage", "RS")), obj:IsA("RemoteFunction") and "F" or "")
		end
	end
	add("GUI")
	for _, gui in game.Players.LocalPlayer.PlayerGui:GetChildren() do add(gui.Name, gui.ClassName, #gui:GetDescendants()) end
	add("SCRIPTS")
	for _, box in { game.Players.LocalPlayer.PlayerGui, game.Players.LocalPlayer.PlayerScripts, RS } do
		for _, obj in box:GetDescendants() do
			if obj:IsA("LocalScript") or obj:IsA("ModuleScript") then
				local path = obj:GetFullName()
				if not path:find("PlayerModule") and #out < 700 then add("S", path) end
			end
		end
	end
	add("ATTR", game:GetService("HttpService"):JSONEncode(game.Players.LocalPlayer:GetAttributes()))
	for _, child in game.Players.LocalPlayer:GetChildren() do add("P", child.Name, child.ClassName, child:IsA("ValueBase") and child.Value or #child:GetChildren()) end
end)
if not ok then add("ОШИБКА", err) end
setclipboard("DEVOUT " .. table.concat(out, "\n"))
