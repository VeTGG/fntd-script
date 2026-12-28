-- Отладка: общая структура матча, результат в буфере обмена.
local out = {}
local function add(...)
	local parts = { ... }
	for i, part in parts do parts[i] = tostring(part) end
	table.insert(out, table.concat(parts, " "))
end
local ok, err = pcall(function()
	local RS = game:GetService("ReplicatedStorage")
	add("place", game.PlaceId, "decompile", decompile ~= nil, "getsenv", getsenv ~= nil)
	add("WORKSPACE")
	for _, child in workspace:GetChildren() do
		local kids = {}
		for i, kid in child:GetChildren() do if i <= 12 then table.insert(kids, kid.Name) end end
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
end)
if not ok then add("ОШИБКА", err) end
setclipboard("DEVOUT " .. table.concat(out, "\n"))
