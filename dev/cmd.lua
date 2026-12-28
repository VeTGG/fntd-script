-- Убирает кнопку DEV: стирает её файл, чтобы она не вернулась после телепорта.
writefile("FNTD_dev.lua", "")
local screen = gethui():FindFirstChild("FNTD_DEV")
if screen then screen:Destroy() end
