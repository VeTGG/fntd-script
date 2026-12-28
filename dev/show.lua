-- Отладка: выводит на экран текст, который вернёт запрос shared.Q(add). В игре ничего не меняет.
local lines = {}
local function add(...)
	local parts = { ... }
	for i, part in parts do parts[i] = tostring(part) end
	table.insert(lines, table.concat(parts, " "))
end
local ok, err = pcall(shared.Q, add)
if not ok then add("ОШИБКА", err) end
local text = table.concat(lines, shared.SEP or "\n")
if writefile then writefile("FNTD_show.txt", text) end

local old = gethui():FindFirstChild("FNTD_SHOW")
if old then old:Destroy() end
local screen = Instance.new("ScreenGui")
screen.Name, screen.DisplayOrder, screen.IgnoreGuiInset = "FNTD_SHOW", 5000, true
local page = Instance.new("TextButton")
page.Size, page.TextSize, page.TextWrapped = UDim2.fromScale(1, 1), 10, true
page.TextXAlignment, page.TextYAlignment = Enum.TextXAlignment.Left, Enum.TextYAlignment.Top
page.BackgroundColor3, page.TextColor3 = Color3.new(1, 1, 1), Color3.new(0, 0, 0)
page.Parent, screen.Parent = screen, gethui()
local LINES, from = 30, 1
local rows = {}
for row in (text .. "\n"):gmatch("(.-)\n") do
	repeat
		table.insert(rows, row:sub(1, 110))
		row = row:sub(111)
	until row == ""
end
local function draw() page.Text = ("[%d/%d]\n"):format(from, #rows) .. table.concat(rows, "\n", from, math.min(from + LINES - 1, #rows)) end
draw()
page.Activated:Connect(function()
	from += LINES
	if from > #rows then screen:Destroy() else draw() end
end)
