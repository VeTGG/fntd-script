-- Отладка: показывает на экране зоны касания, порталы и круги с их координатами. Ничего в игре не меняет.
local player = game:GetService("Players").LocalPlayer
local root = player.Character.HumanoidRootPart
local seen, items = {}, {}

local function where(obj)
	while obj and obj ~= workspace and obj ~= game do
		if obj:IsA("BillboardGui") or obj:IsA("SurfaceGui") then
			if obj.Adornee then obj = obj.Adornee end
		end
		if obj:IsA("BasePart") then return obj.Position end
		if obj:IsA("Attachment") then return obj.WorldPosition end
		if obj:IsA("Model") then return obj:GetPivot().Position end
		obj = obj.Parent
	end
	return nil
end

local function add(text, obj)
	local pos = where(obj)
	local dist = pos and (pos - root.Position).Magnitude or math.huge
	local key = text .. (pos and ("%.0f,%.0f,%.0f"):format(pos.X, pos.Y, pos.Z) or "?")
	if seen[key] then return end
	seen[key] = true
	table.insert(items, { dist = dist, text = ("%s @%.0f %s"):format(text, dist, pos and ("%.0f,%.0f,%.0f"):format(pos.X, pos.Y, pos.Z) or "") })
end

for _, box in { workspace, player.PlayerGui } do
	for _, obj in box:GetDescendants() do
		local ok, err = pcall(function()
			if obj:IsA("TextLabel") and (obj.Text:match("^%d/%d$") or obj.Text:lower() == "endless" or obj.Text == "Santa's Shop") then
				add("T " .. obj.Text, obj)
			end
			if obj:IsA("ProximityPrompt") or obj:IsA("TouchTransmitter") then
				local model = obj:FindFirstAncestorWhichIsA("Model")
				if model and model:FindFirstChildOfClass("Humanoid") then return end
				add((obj:GetFullName():gsub("^Workspace%.", ""):gsub("%.TouchInterest$", "")), obj)
			end
			if obj:IsA("BasePart") and obj.Name:lower():find("spawn") or obj.Name:lower():find("teleport") or obj.Name:find("Endless$") then
				add("N " .. obj:GetFullName():gsub("^Workspace%.", ""), obj)
			end
		end)
		if not ok then warn(err) end
	end
end
table.sort(items, function(a, b) return a.dist < b.dist end)

local lines = {}
for _, item in items do table.insert(lines, item.text) end
local text = ("place %d stream %s me %.0f,%.0f,%.0f n=%d\n"):format(game.PlaceId, tostring(workspace.StreamingEnabled),
	root.Position.X, root.Position.Y, root.Position.Z, #items) .. table.concat(lines, " | ")

local screen = Instance.new("ScreenGui")
screen.DisplayOrder, screen.IgnoreGuiInset = 5000, true
local page = Instance.new("TextButton")
page.Size, page.TextSize, page.TextWrapped = UDim2.fromScale(1, 1), 10, true
page.TextXAlignment, page.TextYAlignment = Enum.TextXAlignment.Left, Enum.TextYAlignment.Top
page.BackgroundColor3, page.TextColor3 = Color3.new(1, 1, 1), Color3.new(0, 0, 0)
page.Parent, screen.Parent = screen, gethui and gethui() or player.PlayerGui
local from, PAGE = 1, 1500
page.Text = text:sub(from, from + PAGE - 1)
page.Activated:Connect(function() -- касание листает, после последней страницы закрывает
	from += PAGE
	if from > #text then screen:Destroy() else page.Text = text:sub(from, from + PAGE - 1) end
end)
