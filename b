local SOURCE = [====[
-- Отладка: кнопка DEV запускает свежий dev/cmd.lua из ветки. Сам по себе ничего не выполняет.
local REPO, BRANCH = "VeTGG/fntd-script", "claude/project-thread-z9685v"
local SELF = [[loadstring(readfile("FNTD_dev.lua"))()]]
local old = gethui():FindFirstChild("FNTD_DEV")
if old then old:Destroy() end
local screen = Instance.new("ScreenGui")
screen.Name, screen.DisplayOrder, screen.ResetOnSpawn = "FNTD_DEV", 6000, false
local button = Instance.new("TextButton")
button.Size, button.Position = UDim2.fromOffset(70, 28), UDim2.new(0, 4, 0.5, -50)
button.Text, button.TextSize = "DEV", 14
button.BackgroundColor3, button.TextColor3 = Color3.fromRGB(120, 40, 160), Color3.new(1, 1, 1)
button.Parent, screen.Parent = screen, gethui()
button.Activated:Connect(function()
	button.Text = "..."
	local ok, err = pcall(function()
		-- Список веток git не кэшируется, поэтому всегда берётся последняя версия.
		local refs = game:HttpGet(("https://github.com/%s.git/info/refs?service=git-upload-pack"):format(REPO))
		local at = refs:find("refs/heads/" .. BRANCH, 1, true)
		local sha = refs:sub(at - 41, at - 2)
		local code = game:HttpGet(("https://raw.githubusercontent.com/%s/%s/dev/cmd.lua"):format(REPO, sha))
		shared.FNTD_SHA = sha
		local run, problem = loadstring(code)
		if not run then error(problem) end
		button.Text = sha:sub(1, 4)
		run()
	end)
	if not ok then
		button.Text = "ERR"
		setclipboard("DEVERR " .. tostring(err))
	end
end)
if queue_on_teleport and not shared.FNTD_DEV_QUEUED then
	shared.FNTD_DEV_QUEUED = true
	queue_on_teleport(SELF)
end
]====]
writefile("FNTD_dev.lua", SOURCE)
loadstring(SOURCE)()
