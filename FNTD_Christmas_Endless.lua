-- FNTD Christmas Endless, этап 1. Вставь весь файл в экзекутор и запусти.
local SOURCE = [====[
-- FNTD: от спавна до матча Christmas Endless (этап 1, без расстановки юнитов)
-- Всё ищется по надписям, которые видны в игре. Имена объектов игры неизвестны.

local FILE_SELF, FILE_CFG, FILE_REPORT = "FNTD_script.lua", "FNTD_config.json", "FNTD_report.txt"
local AREA_RADIUS = 300 -- насколько далеко от персонажа надпись ещё считается "рядом"
local CIRCLE_RADIUS = 150

if not game:IsLoaded() then game.Loaded:Wait() end

local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local PathfindingService = game:GetService("PathfindingService")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

-- Повторный запуск заменяет предыдущий.
local shared_ = getgenv and getgenv() or _G
local runId = {}
shared_.FNTD_RUN = runId
local function alive() return shared_.FNTD_RUN == runId end

---------------------------------------------------------------- настройки
local cfg = { enabled = false, mode = "Nice", points = {} }

local function loadCfg()
	if not (isfile and readfile and isfile(FILE_CFG)) then return end
	local ok, data = pcall(function() return HttpService:JSONDecode(readfile(FILE_CFG)) end)
	if ok and type(data) == "table" then
		cfg.enabled = data.enabled == true
		cfg.mode = data.mode == "Naughty" and "Naughty" or "Nice"
		cfg.points = type(data.points) == "table" and data.points or {}
	end
end

local function saveCfg()
	if writefile then
		pcall(function() writefile(FILE_CFG, HttpService:JSONEncode(cfg)) end)
	end
end
loadCfg()

-- После телепорта в матч Roblox стирает скрипты, поэтому просим экзекутор запустить нас снова.
local queueTeleport = queue_on_teleport or queueonteleport or (syn and syn.queue_on_teleport)
local canResume = queueTeleport ~= nil and isfile ~= nil and readfile ~= nil and isfile(FILE_SELF)
if canResume and not shared_.FNTD_QUEUED then
	shared_.FNTD_QUEUED = true
	queueTeleport(('loadstring(readfile("%s"))()'):format(FILE_SELF))
end

---------------------------------------------------------------- журнал и статус
local logLines, statusLabel, gui = {}, nil, nil
local lastStatus
local function status(text)
	if text == lastStatus then return end
	lastStatus = text
	table.insert(logLines, os.date("%H:%M:%S") .. " " .. text)
	if #logLines > 60 then table.remove(logLines, 1) end
	if statusLabel then statusLabel.Text = text end
end

local function running() return alive() and cfg.enabled end

local function waitUntil(seconds, check)
	local deadline = os.clock() + seconds
	repeat
		if not running() then return false end
		if check() then return true end
		task.wait(0.2)
	until os.clock() >= deadline
	return false
end

---------------------------------------------------------------- чтение надписей
local function textOf(obj)
	local text = obj.Text
	pcall(function()
		if obj.ContentText ~= "" then text = obj.ContentText end
	end)
	text = text:gsub("<[^>]->", ""):gsub("%s+", " ")
	return (text:gsub("^ ", ""):gsub(" $", ""):lower())
end

local function hasText(obj) return obj:IsA("TextLabel") or obj:IsA("TextButton") end

local function shown(obj)
	if obj.AbsoluteSize.X < 2 or obj.AbsoluteSize.Y < 2 then return false end
	local node = obj
	while node and node ~= playerGui do
		if node:IsA("GuiObject") and not node.Visible then return false end
		if node:IsA("LayerCollector") then return node.Enabled end
		node = node.Parent
	end
	return false
end

-- Видимые надписи интерфейса; match(text) решает, какие нужны.
local function screenTexts(match)
	local found = {}
	for _, screen in playerGui:GetChildren() do
		if screen:IsA("ScreenGui") and screen ~= gui and screen.Enabled then
			for _, obj in screen:GetDescendants() do
				if hasText(obj) then
					local text = textOf(obj)
					if text ~= "" and match(text) and shown(obj) then
						table.insert(found, obj)
					end
				end
			end
		end
	end
	return found
end

local function screenText(wanted)
	return screenTexts(function(text) return text == wanted end)[1]
end

local function rootPart()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if root and humanoid and humanoid.Health > 0 then return root, humanoid end
	return nil, nil
end

local function guiPosition(surface)
	local node = surface.Adornee or surface.Parent
	while node and node ~= workspace and node ~= game do
		if node:IsA("BasePart") then return node.Position end
		if node:IsA("Attachment") then return node.WorldPosition end
		if node:IsA("Model") then return node:GetPivot().Position end
		node = node.Parent
	end
	return nil
end

-- Таблички в 3D-мире. Полный обход мира дорогой, поэтому список обновляется раз в 4 секунды.
local boards, boardsAt = {}, -math.huge
local function worldTexts()
	if os.clock() - boardsAt > 4 then
		boards, boardsAt = {}, os.clock()
		for _, container in { workspace, playerGui } do
			for _, obj in container:GetDescendants() do
				if obj:IsA("BillboardGui") or obj:IsA("SurfaceGui") then table.insert(boards, obj) end
			end
		end
	end
	local found = {}
	for _, board in boards do
		if board.Parent and board.Enabled then
			local pos = guiPosition(board)
			if pos then
				for _, obj in board:GetDescendants() do
					if hasText(obj) and obj.Visible then
						local text = textOf(obj)
						if text ~= "" then table.insert(found, { text = text, pos = pos, obj = obj }) end
					end
				end
			end
		end
	end
	return found
end

local function nearestText(texts, wanted, origin, radius)
	local best, bestDist = nil, radius
	for _, item in texts do
		if item.text == wanted then
			local dist = (item.pos - origin).Magnitude
			if dist < bestDist then best, bestDist = item, dist end
		end
	end
	return best, bestDist
end

---------------------------------------------------------------- где мы находимся
local ANCHORS = {
	main = { "christmas lobby", "play here", "top wins", "top playtime", "afk area", "trading plaza" },
	christmas = { "exclusive unit" },
	endless = { "santa's shop" },
}
local areaHint -- куда должна была привести последняя дверь, если табличек-ориентиров нет

local function savedPoint(key)
	local point = cfg.points[key]
	if point and point.place == game.PlaceId then
		return Vector3.new(point.x, point.y, point.z), Vector3.new(point.lx, 0, point.lz)
	end
	return nil, nil
end

local function currentArea(texts, origin)
	local best, bestDist = nil, AREA_RADIUS
	for area, words in ANCHORS do
		for _, word in words do
			local item, dist = nearestText(texts, word, origin, bestDist)
			if item then best, bestDist = area, dist end
		end
	end
	for key, area in { lobby = "main", endless = "christmas" } do
		local pos = savedPoint(key)
		if pos and (pos - origin).Magnitude < bestDist then
			best, bestDist = area, (pos - origin).Magnitude
		end
	end
	return best or areaHint
end

local function inMatch()
	return #screenTexts(function(text) return text:match("^wave %d+") ~= nil end) > 0
end

local function modeDialog() return screenText("naughty or nice?") end

local function startButton()
	local start = screenText("start")
	return start and screenText("exit") and start or nil
end

---------------------------------------------------------------- нажатие кнопок
local function centre(obj) return obj.AbsolutePosition + obj.AbsoluteSize / 2 end

-- Надпись часто лежит внутри кнопки или под прозрачной кнопкой, поэтому ищем саму кнопку.
local function buttonFor(label)
	local node = label
	while node and not node:IsA("LayerCollector") do
		if node:IsA("GuiButton") then return node end
		node = node.Parent
	end
	local point, best, bestArea = centre(label), nil, math.huge
	node = label.Parent
	while node and node ~= playerGui and not best do
		for _, obj in node:GetDescendants() do
			if obj:IsA("GuiButton") and shown(obj) then
				local a, s = obj.AbsolutePosition, obj.AbsoluteSize
				local inside = point.X >= a.X and point.X <= a.X + s.X and point.Y >= a.Y and point.Y <= a.Y + s.Y
				if inside and s.X * s.Y < bestArea then best, bestArea = obj, s.X * s.Y end
			end
		end
		if node:IsA("LayerCollector") then break end
		node = node.Parent
	end
	return best or label
end

local clickMethods = {
	function(button) -- обычный клик по экрану
		local input = game:GetService("VirtualInputManager")
		local pos = centre(button) + GuiService:GetGuiInset()
		if gui then gui.Enabled = false end -- чтобы наше окно не перекрыло кнопку
		local ok, err = pcall(function()
			task.wait(0.05)
			input:SendMouseButtonEvent(pos.X, pos.Y, 0, true, game, 1)
			task.wait(0.08)
			input:SendMouseButtonEvent(pos.X, pos.Y, 0, false, game, 1)
		end)
		if gui then gui.Enabled = true end
		if not ok then error(err, 0) end
	end,
	function(button) -- сигнал кнопки напрямую
		if not firesignal then error("нет firesignal", 0) end
		if not button:IsA("GuiButton") then error("кнопка не найдена", 0) end
		firesignal(button.MouseButton1Click)
		firesignal(button.Activated)
	end,
}

-- Нажимает, пока done() не подтвердит результат. Способы нажатия чередуются.
local function press(findLabel, done)
	for attempt = 1, 6 do
		if not running() then return false end
		local label = findLabel()
		if not label then return done() end
		local ok, err = pcall(clickMethods[(attempt - 1) % #clickMethods + 1], buttonFor(label))
		if not ok then table.insert(logLines, "клик: " .. tostring(err)) end
		if ok and waitUntil(2.5, done) then return true end
	end
	return false
end

---------------------------------------------------------------- ходьба
local function flat(v) return Vector3.new(v.X, 0, v.Z) end

local function findPath(from, to)
	local path = PathfindingService:CreatePath({ AgentRadius = 2, AgentHeight = 5, AgentCanJump = true })
	local ok = pcall(function() path:ComputeAsync(from, to) end)
	if ok and path.Status == Enum.PathStatus.Success then return path:GetWaypoints() end
	return nil
end

-- Идёт по прямой к точке. Результат: "arrived", "moved" (игра перенесла персонажа), "stop" или "stuck".
local function stepTo(target, timeout, stop)
	local deadline, lastOrder, last, lastProgress = os.clock() + timeout, -1, nil, os.clock()
	while os.clock() < deadline do
		local root, humanoid = rootPart()
		if not root or not running() or (stop and stop()) then return "stop" end
		local pos = root.Position
		if last and (pos - last).Magnitude > 40 then return "moved" end
		if flat(pos - target).Magnitude < 2.5 then return "arrived" end
		if not last or flat(pos - last).Magnitude > 0.3 then
			lastProgress = os.clock()
		elseif os.clock() - lastProgress > 1.5 then
			humanoid.Jump = true
			if os.clock() - lastProgress > 4 then return "stuck" end
		end
		last = pos
		if os.clock() - lastOrder > 1 then
			lastOrder = os.clock()
			humanoid:MoveTo(target)
		end
		task.wait(0.1)
	end
	return "stuck"
end

-- Возможные места на полу под табличкой: табличка висит в воздухе или на стене.
local function groundUnder(pos, origin)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { player.Character }
	params.RespectCanCollide = true
	local toMe = flat(origin - pos)
	toMe = toMe.Magnitude > 0.1 and toMe.Unit or Vector3.new(0, 0, 0)
	local spots = {}
	for _, back in { 0, 4, 8 } do
		local from = pos + toMe * back
		for _ = 1, 3 do
			local hit = workspace:Raycast(from, Vector3.new(0, -60, 0), params)
			if not hit then break end
			table.insert(spots, hit.Position)
			from = hit.Position - Vector3.new(0, 0.5, 0)
		end
	end
	return spots
end

local function walkTo(pos, stop)
	local root = rootPart()
	if not root then return "stop" end
	local origin = root.Position
	local spots = groundUnder(pos, origin)
	table.insert(spots, 1, pos)
	for _, spot in spots do
		local waypoints = findPath(origin, spot)
		if waypoints then
			for _, waypoint in waypoints do
				if waypoint.Action == Enum.PathWaypointAction.Jump then
					local _, humanoid = rootPart()
					if humanoid then humanoid.Jump = true end
				end
				local result = stepTo(waypoint.Position, 10, stop)
				if result == "stuck" then break end
				if result ~= "arrived" then return result end
			end
			break
		end
	end
	return stepTo(pos, 15, stop) -- последние шаги, либо весь путь, если маршрут не построился
end

---------------------------------------------------------------- двери
-- Зона касания рядом с табличкой: обычно именно она переносит персонажа.
local function touchZone(pos)
	local best, bestDist = nil, 15
	for _, part in workspace:GetPartBoundsInRadius(pos, 25) do
		if part:FindFirstChildOfClass("TouchTransmitter") and not part:FindFirstAncestorWhichIsA("Model"):FindFirstChildOfClass("Humanoid") then
			local dist = flat(part.Position - pos).Magnitude
			if dist < bestDist then best, bestDist = part, dist end
		end
	end
	return best and best.Position
end

local function enterDoor(key, sign, origin, nextArea)
	local pos, look = savedPoint(key)
	local targets
	if pos then
		targets = { pos, pos + look * 8, pos + look * 16 }
	else
		pos = sign.pos
		look = flat(pos - origin)
		look = look.Magnitude > 0.1 and look.Unit or Vector3.new(0, 0, 0)
		local ok, zone = pcall(touchZone, pos)
		targets = { ok and zone or pos, pos + look * 8, pos + look * 16 }
	end
	for i, target in targets do
		local result
		if i == 1 then result = walkTo(target) else result = stepTo(target, 5) end
		if result == "moved" then
			areaHint = nextArea
			task.wait(2)
			return true
		end
		if result == "stop" then return false end
	end
	-- Перенос может сработать с задержкой.
	local root = rootPart()
	local before = root and root.Position
	if before and waitUntil(4, function()
		local now = rootPart()
		return now ~= nil and (now.Position - before).Magnitude > 40
	end) then
		areaHint = nextArea
		return true
	end
	return false
end

---------------------------------------------------------------- круги с порталами
local skipUntil = {}

local function pickCircle(texts, origin)
	local best, bestScore
	for _, item in texts do
		local current, max = item.text:match("^(%d+) ?/ ?(%d+)$")
		current, max = tonumber(current), tonumber(max)
		local dist = (item.pos - origin).Magnitude
		if current and max <= 4 and current < max and dist < CIRCLE_RADIUS and os.clock() > (skipUntil[item.obj] or 0) then
			-- Сначала круг на одного, потом пустые, потом с другими игроками.
			local score = (max == 1 and 0 or 1000 + current * 1000 + max * 200) + dist
			if not best or score < bestScore then
				best, bestScore = { item = item, max = max }, score
			end
		end
	end
	return best
end

---------------------------------------------------------------- шаги
local function chooseMode()
	local wanted = cfg.mode
	status("Выбираю режим " .. wanted)
	local function label() return modeDialog() and screenText(wanted:lower()) end
	local function votes()
		local card = label()
		if not card then return nil end
		local at, best, bestY = centre(card), nil, math.huge
		for _, obj in screenTexts(function(text) return text:match("^%d+$") ~= nil end) do
			local c = centre(obj)
			if math.abs(c.X - at.X) < card.AbsoluteSize.X * 0.6 and c.Y > at.Y and c.Y < bestY then
				best, bestY = tonumber(textOf(obj)), c.Y
			end
		end
		return best
	end
	local before = votes()
	local ok = press(label, function()
		if not modeDialog() then return true end
		local now = votes()
		return before ~= nil and now ~= nil and now > before
	end)
	if ok then
		status("Режим " .. wanted .. " выбран")
		waitUntil(25, function() return not modeDialog() end)
	else
		status("Не удалось нажать " .. wanted .. ". Нажми «Отчёт» на этом экране")
		waitUntil(5, function() return not modeDialog() end)
	end
end

local function pressStart()
	status("Нажимаю START")
	press(startButton, function() return startButton() == nil end)
	status("Жду загрузку матча")
	-- Если нажатие не сработало, матч всё равно может начаться по таймеру.
	waitUntil(45, inMatch)
end

local function useDoor(key, signText, nextArea, title, button, texts, root)
	local sign = nearestText(texts, signText, root.Position, AREA_RADIUS)
	if not savedPoint(key) and not sign then
		status("Не вижу вход: " .. title .. ". Встань перед ним лицом к двери и нажми «" .. button .. "»")
		task.wait(2)
		return
	end
	status("Иду: " .. title)
	if not enterDoor(key, sign, root.Position, nextArea) and running() then
		status("Не получилось войти: " .. title .. ". Встань перед дверью лицом к ней и нажми «" .. button .. "»")
		task.wait(3)
	end
end

local function step()
	if modeDialog() then return chooseMode() end
	if inMatch() then
		status("В матче. Юнитов пока ставишь сам")
		return task.wait(2)
	end
	if startButton() then return pressStart() end
	local root = rootPart()
	if not root then
		areaHint = nil
		status("Жду появления персонажа")
		return task.wait(1)
	end

	local texts = worldTexts()
	local area = currentArea(texts, root.Position)
	if area == "main" then
		return useDoor("lobby", "christmas lobby", "christmas", "Christmas Lobby", "Точка 1", texts, root)
	elseif area == "christmas" then
		return useDoor("endless", "endless", "endless", "Endless", "Точка 2", texts, root)
	elseif area == "endless" then
		local circle = pickCircle(texts, root.Position)
		if not circle then
			status("Все порталы заняты, жду")
			return task.wait(1)
		end
		status("Иду в портал на " .. circle.max)
		local target = circle.item
		local function taken()
			local current = tonumber(textOf(target.obj):match("^(%d+)"))
			local now = rootPart()
			-- Рядом с кругом счётчик может показывать уже нас самих.
			return current ~= nil and current >= circle.max and now ~= nil and flat(now.Position - target.pos).Magnitude > 12
		end
		walkTo(target.pos, function() return startButton() ~= nil or taken() end)
		if not waitUntil(4, function() return startButton() ~= nil or inMatch() end) then
			skipUntil[target.obj] = os.clock() + 10
		end
		return
	end
	status("Не понимаю, где персонаж. Нажми «Отчёт» и пришли его")
	task.wait(2)
end

---------------------------------------------------------------- отчёт для настройки
local function makeReport()
	local out = {}
	local function add(...) table.insert(out, table.concat({ ... }, " | ")) end
	local function path(obj) return (obj:GetFullName():gsub(player.Name, "ME", 1)) end
	local function xyz(v) return ("%.0f,%.0f,%.0f"):format(v.X, v.Y, v.Z) end
	local root = rootPart()
	local origin = root and root.Position or Vector3.new(0, 0, 0)
	local texts = worldTexts()
	add("PlaceId " .. game.PlaceId, "позиция " .. xyz(origin), "зона " .. tostring(currentArea(texts, origin)), "матч " .. tostring(inMatch()))
	add("функции", "queue " .. tostring(queueTeleport ~= nil), "firesignal " .. tostring(firesignal ~= nil), "файлы " .. tostring(writefile ~= nil))
	add("== ЖУРНАЛ")
	for _, line in logLines do add(line) end
	add("== КНОПКИ И НАДПИСИ НА ЭКРАНЕ")
	for _, obj in screenTexts(function() return true end) do
		local button = buttonFor(obj)
		add(textOf(obj), path(obj), button ~= obj and "кнопка " .. path(button) or obj.ClassName)
	end
	add("== ТАБЛИЧКИ В МИРЕ")
	table.sort(texts, function(a, b) return (a.pos - origin).Magnitude < (b.pos - origin).Magnitude end)
	for i = 1, math.min(#texts, 120) do
		local item = texts[i]
		if not item.text:match("^wins:") then add(item.text, xyz(item.pos), path(item.obj)) end
	end
	add("== ЗОНЫ РЯДОМ")
	pcall(function()
		for _, part in workspace:GetPartBoundsInRadius(origin, 60) do
			local prompt = part:FindFirstChildWhichIsA("ProximityPrompt", true)
			local model = part:FindFirstAncestorWhichIsA("Model")
			local isCharacter = model and model:FindFirstChildOfClass("Humanoid")
			if not isCharacter and (prompt or part:FindFirstChildOfClass("TouchTransmitter")) then
				add(prompt and "prompt" or "touch", xyz(part.Position), path(part))
			end
		end
	end)
	local report = table.concat(out, "\n")
	local saved = writefile ~= nil and pcall(writefile, FILE_REPORT, report)
	local copy = setclipboard or toclipboard
	local copied = copy ~= nil and pcall(copy, report)
	if copied then
		status("Отчёт скопирован, вставь его в чат")
	elseif saved then
		status("Отчёт в файле " .. FILE_REPORT .. " в папке workspace экзекутора")
	else
		status("Экзекутор не умеет ни копировать, ни сохранять файлы")
	end
end

---------------------------------------------------------------- окно
local GREEN, RED, GREY = Color3.fromRGB(40, 150, 70), Color3.fromRGB(170, 50, 50), Color3.fromRGB(55, 58, 70)

local function buildGui()
	local parent = gethui and gethui() or playerGui
	local old = parent:FindFirstChild("FNTD_GUI")
	if old then old:Destroy() end

	local function make(class, props, owner)
		local obj = Instance.new(class)
		for key, value in props do obj[key] = value end
		obj.Parent = owner
		return obj
	end
	local function round(obj) make("UICorner", { CornerRadius = UDim.new(0, 8) }, obj) end

	local screen = make("ScreenGui", { Name = "FNTD_GUI", ResetOnSpawn = false, DisplayOrder = 1000 }, parent)
	local window = make("Frame", {
		Size = UDim2.fromOffset(250, 262), Position = UDim2.new(0.5, -125, 0, 6),
		BackgroundColor3 = Color3.fromRGB(24, 26, 34), Active = true, ClipsDescendants = true,
	}, screen)
	round(window)

	local function button(text, x, y, width, onClick, owner)
		local obj = make("TextButton", {
			Text = text, Size = UDim2.fromOffset(width, 34), Position = UDim2.fromOffset(x, y),
			BackgroundColor3 = GREY, TextColor3 = Color3.new(1, 1, 1), TextSize = 14, Font = Enum.Font.GothamMedium,
		}, owner or window)
		round(obj)
		obj.Activated:Connect(onClick)
		return obj
	end

	local title = make("TextLabel", {
		Text = "FNTD Christmas Endless", Size = UDim2.fromOffset(200, 36), Position = UDim2.fromOffset(10, 0),
		BackgroundTransparency = 1, TextColor3 = Color3.new(1, 1, 1), TextSize = 15, Font = Enum.Font.GothamBold,
		TextXAlignment = Enum.TextXAlignment.Left, Active = true,
	}, window)

	statusLabel = make("TextLabel", {
		Text = lastStatus or "", Size = UDim2.fromOffset(230, 50), Position = UDim2.fromOffset(10, 206),
		BackgroundTransparency = 1, TextColor3 = Color3.fromRGB(200, 205, 220), TextSize = 13, Font = Enum.Font.Gotham,
		TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
	}, window)

	local toggle, naughty, nice
	local function refresh()
		toggle.Text = cfg.enabled and "Стоп" or "Старт"
		toggle.BackgroundColor3 = cfg.enabled and RED or GREEN
		naughty.BackgroundColor3 = cfg.mode == "Naughty" and RED or GREY
		nice.BackgroundColor3 = cfg.mode == "Nice" and GREEN or GREY
	end
	toggle = button("", 10, 38, 230, function()
		cfg.enabled = not cfg.enabled
		saveCfg()
		refresh()
		if not cfg.enabled then
			local root, humanoid = rootPart()
			if root then humanoid:MoveTo(root.Position) end
			status("Остановлен")
		end
	end)
	local function setMode(mode)
		cfg.mode = mode
		saveCfg()
		refresh()
	end
	naughty = button("Naughty", 10, 80, 112, function() setMode("Naughty") end)
	nice = button("Nice", 128, 80, 112, function() setMode("Nice") end)

	local function savePoint(key, name)
		local root = rootPart()
		if not root then return end
		local pos, look = root.Position, flat(root.CFrame.LookVector)
		look = look.Magnitude > 0.1 and look.Unit or look
		cfg.points[key] = { place = game.PlaceId, x = pos.X, y = pos.Y, z = pos.Z, lx = look.X, lz = look.Z }
		saveCfg()
		status(name .. " сохранена")
	end
	button("Точка 1: Lobby", 10, 122, 112, function() savePoint("lobby", "Точка 1") end).TextSize = 12
	button("Точка 2: Endless", 128, 122, 112, function() savePoint("endless", "Точка 2") end).TextSize = 12
	button("Сброс точек", 10, 164, 112, function()
		cfg.points = {}
		saveCfg()
		status("Точки удалены")
	end)
	button("Отчёт", 128, 164, 112, function()
		local ok, err = pcall(makeReport)
		if not ok then status("Ошибка отчёта: " .. tostring(err)) end
	end)

	local folded = false
	local fold
	fold = button("–", 212, 4, 30, function()
		folded = not folded
		window.Size = UDim2.fromOffset(250, folded and 36 or 262)
		fold.Text = folded and "+" or "–"
	end)
	fold.Size = UDim2.fromOffset(30, 28)

	-- Перетаскивание за заголовок мышью или пальцем.
	local dragFrom, windowFrom
	title.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragFrom, windowFrom = input.Position, window.Position
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if dragFrom and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			local delta = input.Position - dragFrom
			window.Position = UDim2.new(windowFrom.X.Scale, windowFrom.X.Offset + delta.X, windowFrom.Y.Scale, windowFrom.Y.Offset + delta.Y)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then dragFrom = nil end
	end)

	gui = screen
	refresh()
end

buildGui()
if not canResume then
	status("Экзекутор не продолжит скрипт сам после загрузки матча: положи файл в папку autoexec")
else
	status(cfg.enabled and "Продолжаю" or "Выбери режим и нажми «Старт»")
end

task.spawn(function()
	while alive() do
		if cfg.enabled then
			local ok, err = pcall(step)
			if not ok then
				status("Ошибка: " .. tostring(err))
				task.wait(2)
			end
		end
		task.wait(0.3)
	end
end)
]====]
if writefile then pcall(writefile, "FNTD_script.lua", SOURCE) end
local run, err = loadstring(SOURCE)
if not run then error(err) end
run()
