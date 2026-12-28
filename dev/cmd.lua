-- Отладка: ставит версию фарма из последнего коммита, затем каждым нажатием копирует ход матча.
local SHA = shared.FNTD_SHA
local BASE = "https://raw.githubusercontent.com/VeTGG/fntd-script/" .. SHA
if not shared.FNTD_DEV2 then
	shared.FNTD_DEV2 = true
	loadstring(game:HttpGet(BASE .. "/b"))()
end
local installed = isfile("FNTD_sha.txt") and readfile("FNTD_sha.txt") or ""
if installed ~= SHA then
	writefile("FNTD_config.json", '{"enabled":true,"mode":"Naughty","mute":true}')
	loadstring(game:HttpGet(BASE .. "/FNTD_Christmas_Endless.lua"))()
	writefile("FNTD_sha.txt", SHA)
	appendfile("FNTD_stats.txt", "== версия " .. SHA:sub(1, 7) .. "\n")
end
setclipboard("DEVOUT " .. SHA:sub(1, 4) .. "\n" .. (isfile("FNTD_stats.txt") and readfile("FNTD_stats.txt") or "пусто"):sub(-8000))
