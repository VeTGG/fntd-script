-- Отладка: общая структура матча.
shared.Q = function(add)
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
end
loadstring(game:HttpGet("https://raw.githubusercontent.com/VeTGG/fntd-script/claude/project-thread-z9685v/dev/show.lua"))()
