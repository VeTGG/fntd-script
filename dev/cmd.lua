-- Отладка автозахода: сами отключаемся от сервера и смотрим, какой способ вернуться срабатывает.
local TAG = shared.FNTD_SHA:sub(1, 4)
local LOBBY = 105214520989640
local teleports, guiService, player = game:GetService("TeleportService"), game:GetService("GuiService"), game.Players.LocalPlayer
if isfile("FNTD_kick_" .. TAG .. ".txt") then return setclipboard("DEVOUT " .. TAG .. "\n" .. readfile("FNTD_kick_" .. TAG .. ".txt")) end
local function log(text) appendfile("FNTD_kick_" .. TAG .. ".txt", os.date("%X") .. " " .. text .. "\n") end
writefile("FNTD_kick_" .. TAG .. ".txt", "")
teleports.TeleportInitFailed:Connect(function(_, result, message) log("отказ " .. tostring(result) .. " " .. tostring(message)) end)
guiService.ErrorMessageChanged:Connect(function(text) log("ошибка " .. tostring(guiService:GetErrorCode()) .. " " .. tostring(text)) end)
player:Kick("Проверка автозахода")
task.wait(4)
local ok, prompts = pcall(function()
	local list = {}
	for _, item in game:GetService("CoreGui"):WaitForChild("RobloxPromptGui", 3):GetDescendants() do
		if item:IsA("GuiButton") or item:IsA("TextLabel") then table.insert(list, item.ClassName .. " " .. item:GetFullName() .. " " .. (item:IsA("TextLabel") and item.Text or "")) end
	end
	return table.concat(list, "\n")
end)
log("окно " .. tostring(ok) .. " " .. tostring(prompts))
log("код " .. tostring(guiService:GetErrorCode()))
log("Teleport с игроком: " .. tostring(select(2, pcall(function() teleports:Teleport(LOBBY, player) end))))
task.wait(15)
log("не ушли, Teleport без игрока: " .. tostring(select(2, pcall(function() teleports:Teleport(LOBBY) end))))
task.wait(15)
log("не ушли")
setclipboard("DEVOUT " .. TAG .. "\n" .. readfile("FNTD_kick_" .. TAG .. ".txt"))
