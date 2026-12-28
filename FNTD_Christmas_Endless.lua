-- FNTD Christmas Endless: вставь весь файл в экзекутор и запусти.
local SOURCE = [====[
-- FNTD: фарм Christmas Endless по кругу: вход, расстановка юнитов, улучшения, новый матч.
-- Двери и порталы заданы координатами, снятыми в самой игре.

local FILE_SELF, FILE_CFG, FILE_REPORT = "FNTD_script.lua", "FNTD_config.json", "FNTD_report.txt"

-- Координаты сняты в лобби 28.12.2026. Если игру обновят, поправить нужно только их.
local LOBBY_PLACE = 105214520989640
local AREAS = { -- примерная середина каждой зоны
	main = Vector3.new(-1040, 5, -80),
	christmas = Vector3.new(5560, 182, 0),
	endless = Vector3.new(5139, -72, 262),
}
local AREA_RADIUS = 300
local DOORS = {
	main = { title = "Christmas Lobby", pos = Vector3.new(-1008, 5, -39) },
	christmas = { title = "Endless", pos = Vector3.new(5509, 185, 0) },
}
local CIRCLES = { -- порталы Christmas Endless, номер = сколько игроков помещается
	Vector3.new(5166, -73, 274),
	Vector3.new(5147, -73, 290),
	Vector3.new(5127, -73, 290),
	Vector3.new(5108, -73, 273),
}

-- Билды: каждая строка значит "нужно N таких юнитов уровня L". Берётся первая невыполненная строка,
-- поэтому порядок строк и есть порядок покупок. Уровни считаются от 1 до 4.
local BONNIE, BOUNCER, FREDDY, PAPERPALS, ENDO = "Rockin Bonnie", "Bouncer", "Withered Freddy", "Paperpals", "Endo"
local BUILDS = {
	{
		name = "Exit 50+",
		steps = {
			{ BONNIE, 4, 1 }, { BONNIE, 5, 1 }, { BONNIE, 2, 2 },
			{ BOUNCER, 1, 1 }, { FREDDY, 1, 1 }, { BONNIE, 5, 2 },
			{ FREDDY, 2, 1 }, { FREDDY, 3, 1 }, { BOUNCER, 2, 1 },
			{ BONNIE, 5, 4 },
			{ PAPERPALS, 1, 1 }, { PAPERPALS, 2, 1 },
			{ ENDO, 1, 1 }, { ENDO, 2, 1 }, { ENDO, 2, 4 },
			{ BOUNCER, 2, 2 }, { BOUNCER, 2, 3 }, { BOUNCER, 2, 4 },
			{ FREDDY, 3, 2 }, { FREDDY, 3, 3 }, { FREDDY, 3, 4 },
			{ PAPERPALS, 2, 4 },
		},
	},
}
local SUPPORT = { [ENDO] = true }

if not game:IsLoaded() then game.Loaded:Wait() end

local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local PathfindingService = game:GetService("PathfindingService")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local RS = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

-- Повторный запуск заменяет предыдущий.
local shared_ = getgenv and getgenv() or _G
local runId = {}
shared_.FNTD_RUN = runId
local function alive() return shared_.FNTD_RUN == runId end

---------------------------------------------------------------- настройки
local cfg = { enabled = false, mode = "Naughty", mute = true, build = BUILDS[1].name }

local function loadCfg()
	if not (isfile and readfile and isfile(FILE_CFG)) then return end
	local ok, data = pcall(function() return HttpService:JSONDecode(readfile(FILE_CFG)) end)
	if ok and type(data) == "table" then
		cfg.enabled = data.enabled == true
		for _, build in BUILDS do
			if build.name == data.build then cfg.build = build.name end
		end
		cfg.mute = data.mute ~= false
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

---------------------------------------------------------------- звук
local savedVolume
local function applySound()
	pcall(function()
		local settings = UserSettings():GetService("UserGameSettings")
		if cfg.mute then
			if settings.MasterVolume > 0 then savedVolume = settings.MasterVolume end
			settings.MasterVolume = 0
		else
			settings.MasterVolume = savedVolume or 0.5
		end
	end)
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

-- Отметка "скрипт жив": если её долго нет, главный цикл перезапускается.
local beatAt, doing = os.clock(), "запуск"
local function beat(what)
	beatAt = os.clock()
	if what then doing = what end
end

local function waitUntil(seconds, check)
	local deadline = os.clock() + seconds
	repeat
		beat()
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

---------------------------------------------------------------- где мы находимся
local function currentArea(origin)
	if game.PlaceId ~= LOBBY_PLACE then return nil end
	for area, centre in AREAS do
		if (centre - origin).Magnitude < AREA_RADIUS then return area end
	end
	return nil
end

local function inMatch()
	if game.PlaceId == LOBBY_PLACE then return false end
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

local function findPath(from, to, radius)
	local path = PathfindingService:CreatePath({ AgentRadius = radius, AgentHeight = 5, AgentCanJump = true })
	local ok = pcall(function() path:ComputeAsync(from, to) end)
	if ok and path.Status == Enum.PathStatus.Success then return path:GetWaypoints() end
	return nil
end

-- Идёт по прямой к точке. Результат: "arrived", "moved" (игра перенесла персонажа), "stop" или "stuck".
local function stepTo(target, timeout, stop)
	local deadline, lastOrder, last = os.clock() + timeout, -1, nil
	-- Прогресс считаем по расстоянию до цели: скольжение вдоль стола не считается.
	local closest, lastProgress = math.huge, os.clock()
	while os.clock() < deadline do
		beat()
		local root, humanoid = rootPart()
		if not root or not running() or (stop and stop()) then return "stop" end
		local pos = root.Position
		if last and (pos - last).Magnitude > 40 then return "moved" end
		local left = flat(pos - target).Magnitude
		if left < 2.5 then return "arrived" end
		if left < closest - 0.5 then
			closest, lastProgress = left, os.clock()
		elseif os.clock() - lastProgress > 1 then
			humanoid.Jump = true
			if os.clock() - lastProgress > 2.5 then return "stuck" end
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

local function route(from, pos)
	local spots = groundUnder(pos, from)
	table.insert(spots, 1, pos)
	-- Сначала с запасом от мебели, потом впритык.
	for _, radius in { 3, 2, 1 } do
		for _, spot in spots do
			local waypoints = findPath(from, spot, radius)
			if waypoints then return waypoints end
		end
	end
	return nil
end

-- Отходит назад и вбок, каждый раз в другую сторону и дальше.
local function backOff(pos, attempt, stop)
	local root = rootPart()
	if not root then return "stop" end
	local ahead = flat(pos - root.Position)
	ahead = ahead.Magnitude > 0.1 and ahead.Unit or Vector3.new(1, 0, 0)
	local side = Vector3.new(-ahead.Z, 0, ahead.X) * (attempt % 2 == 0 and 1 or -1)
	return stepTo(root.Position + side * (6 + attempt * 3) - ahead * 5, 3, stop)
end

local function walkTo(pos, stop)
	for attempt = 1, 8 do
		local root = rootPart()
		if not root then return "stop" end
		local waypoints = route(root.Position, pos)
		local result = "arrived"
		for _, waypoint in waypoints or {} do
			if waypoint.Action == Enum.PathWaypointAction.Jump then
				local _, humanoid = rootPart()
				if humanoid then humanoid.Jump = true end
			end
			result = stepTo(waypoint.Position, 10, stop)
			if result ~= "arrived" then break end
		end
		-- Последние шаги, либо весь путь, если маршрут не построился.
		if result == "arrived" then result = stepTo(pos, 15, stop) end
		if result ~= "stuck" then return result end

		local at = rootPart()
		table.insert(logLines, ("застрял %d: %s, маршрут %s"):format(attempt,
			at and ("%.0f,%.0f,%.0f"):format(at.Position.X, at.Position.Y, at.Position.Z) or "?", waypoints and "был" or "не построился"))
		result = backOff(pos, attempt, stop)
		if result == "moved" or result == "stop" then return result end
	end
	return "stuck"
end

---------------------------------------------------------------- двери
local function enterDoor(door)
	local root = rootPart()
	if not root then return false end
	local look = flat(door.pos - root.Position)
	look = look.Magnitude > 0.1 and look.Unit or Vector3.new(0, 0, 0)
	for i, target in { door.pos, door.pos + look * 8, door.pos + look * 16 } do
		local result
		if i == 1 then result = walkTo(target) else result = stepTo(target, 5) end
		if result == "moved" then
			task.wait(2)
			return true
		end
		if result == "stop" or (i == 1 and result == "stuck") then return false end
	end
	-- Перенос может сработать с задержкой.
	local now = rootPart()
	local before = now and now.Position
	return before ~= nil and waitUntil(4, function()
		local current = rootPart()
		return current ~= nil and (current.Position - before).Magnitude > 40
	end)
end

---------------------------------------------------------------- круги с порталами
local skipUntil = {}

local function pickCircle(texts)
	local best, bestScore
	for number, pos in CIRCLES do
		-- Счётчик "0/1" висит прямо над порталом. Если он ещё не подгрузился, портал считаем пустым.
		local current, max, label = 0, number, nil
		for _, item in texts do
			local a, b = item.text:match("^(%d+) ?/ ?(%d+)$")
			if a and flat(item.pos - pos).Magnitude < 10 then
				current, max, label = tonumber(a), tonumber(b), item.obj
			end
		end
		if current < max and os.clock() > (skipUntil[number] or 0) then
			-- Сначала портал на одного, потом пустые, потом с другими игроками.
			local score = max == 1 and 0 or 100 + current * 100 + max
			if not best or score < bestScore then
				best, bestScore = { number = number, pos = pos, max = max, label = label }, score
			end
		end
	end
	return best
end

---------------------------------------------------------------- матч: юниты
local FILE_STATS = "FNTD_stats.txt"
local match -- всё, что относится к текущему матчу

local function currentBuild()
	for _, build in BUILDS do
		if build.name == cfg.build then return build end
	end
	return BUILDS[1]
end

local function stat(text)
	table.insert(logLines, text)
	if appendfile then pcall(appendfile, FILE_STATS, os.date("%H:%M:%S") .. " " .. text .. "\n") end
end

-- Точки вдоль всех дорожек, по которым идут враги. Последняя точка дорожки и есть Exit.
local function readRoutes()
	local points, exit = {}, nil
	for _, folder in workspace.Map.Paths:GetChildren() do
		local nodes = {}
		for _, part in folder:GetChildren() do
			local order = part.Name == "Start" and 0 or tonumber(part.Name)
			if order and part:IsA("BasePart") then table.insert(nodes, { order = order, pos = part.Position }) end
		end
		table.sort(nodes, function(a, b) return a.order < b.order end)
		for i = 2, #nodes do
			local a, b = nodes[i - 1].pos, nodes[i].pos
			local count = math.max(1, math.floor((b - a).Magnitude / 2))
			for k = 1, count do table.insert(points, flat(a + (b - a) * (k / count))) end
		end
		if #nodes > 0 then exit = nodes[#nodes].pos end
	end
	return points, exit
end

-- Клетки у Exit, на которые игра разрешает ставить: пол должен лежать в папке TowerArea.
local function readSpots(points, exit)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore = { workspace.Towers, workspace.Enemies, workspace.Visuals }
	if player.Character then table.insert(ignore, player.Character) end
	params.FilterDescendantsInstances = ignore
	local spots = {}
	for x = -56, 56, 2 do
		for z = -40, 40, 2 do
			local hit = workspace:Raycast(Vector3.new(exit.X + x, exit.Y + 3, exit.Z + z), Vector3.new(0, -25, 0), params)
			if hit and hit.Instance.Parent.Name == "TowerArea" then
				local spot, nearest = flat(hit.Position), math.huge
				for _, point in points do nearest = math.min(nearest, (point - spot).Magnitude) end
				if nearest >= 4.5 then table.insert(spots, { pos = hit.Position, flat = spot }) end
			end
		end
	end
	return spots
end

local function openMatch()
	local points, exit = readRoutes()
	-- Враги сходятся к Exit, поэтому считаем только конец пути.
	local near = {}
	for _, point in points do
		if (point - flat(exit)).Magnitude < 60 then table.insert(near, point) end
	end
	local towers = require(RS.Configs.Towers)
	return {
		points = near, exit = exit, spots = readSpots(points, exit), bad = {}, multi = {}, towers = towers,
		height = require(RS.Modules.TowerHeight), wave = -1, started = os.clock(), speedAt = 0, buyAt = 0,
	}
end

local function myTowers(name)
	local list = {}
	for _, tower in workspace.Towers:GetChildren() do
		if tower:GetAttribute("Owner") == player.UserId and (not name or tower.Name == name) then table.insert(list, tower) end
	end
	return list
end

local function levelOf(tower) return (tower:GetAttribute("Upgrade") or 0) + 1 end

-- Чары меняют цену и радиус, множитель даёт сама игра. Её функция может зависнуть, поэтому ждём не дольше 2 секунд.
local function multi(name, what)
	local key = name .. what
	if not match.multi[key] then
		local value
		task.spawn(function()
			pcall(function() value = require(RS.Modules.Enchants).GetStatMulti(player, name, what, "NOTID") end)
		end)
		waitUntil(2, function() return value ~= nil end)
		match.multi[key] = type(value) == "number" and value or 1
		stat(("множитель %s %s: %s"):format(name, what, tostring(value)))
	end
	return match.multi[key]
end

local function inHotbar(name)
	for _, slot in playerGui.Placement.Hotbar.Main:GetChildren() do
		if slot:IsA("ImageButton") and slot.TowerName.Value == name then return true end
	end
	return false
end

local function towerPos(tower)
	local root = tower.PrimaryPart or tower:FindFirstChild("HumanoidRootPart") or tower:FindFirstChildWhichIsA("BasePart", true)
	return root and flat(root.Position) or nil
end

local function hitboxSize(tower)
	local box = tower:FindFirstChild("Hitbox")
	return box and math.max(box.Size.X, box.Size.Z) or 5
end

local function bestSpot(name)
	local taken, size = {}, 5
	for _, tower in workspace.Towers:GetChildren() do
		local pos = towerPos(tower)
		if pos then table.insert(taken, { pos = pos, size = hitboxSize(tower), support = SUPPORT[tower.Name] }) end
		if tower.Name == name then size = hitboxSize(tower) end
	end
	local range = match.towers[name].Upgrades[1].Range * multi(name, "Range")
	local best, bestScore
	for index, spot in match.spots do
		local free = not match.bad[index]
		for _, other in taken do
			local apart = other.pos - spot.flat
			if math.max(math.abs(apart.X), math.abs(apart.Z)) < (other.size + size) / 2 + 0.3 then free = false end
		end
		if free then
			local score = 0
			if SUPPORT[name] then
				-- Поддержка: в радиусе должно быть как можно больше юнитов, ещё не усиленных первой.
				for _, other in taken do
					if not other.support and (other.pos - spot.flat).Magnitude < range - 1 then
						local covered = false
						for _, helper in taken do
							if helper.support and (helper.pos - other.pos).Magnitude < range - 1 then covered = true end
						end
						score += covered and 30 or 100
					end
				end
			else
				for _, point in match.points do
					if (point - spot.flat).Magnitude < range - 1 then score += 1 end
				end
			end
			score -= (spot.flat - flat(match.exit)).Magnitude * 0.05
			if not best or score > bestScore then best, bestScore = index, score end
		end
	end
	return best
end

-- Первая невыполненная строка билда: что купить и сколько это стоит.
local function nextBuy()
	for _, line in currentBuild().steps do
		local name, count, level = line[1], line[2], line[3]
		local config = match.towers[name]
		if config and inHotbar(name) then
			local mine = myTowers(name)
			count = math.min(count, config.Max or count)
			if #mine < count then
				return { name = name, price = config.PlacePrice * multi(name, "Cost") }
			end
			table.sort(mine, function(a, b) return levelOf(a) > levelOf(b) end)
			for i = 1, count do
				local now = levelOf(mine[i])
				if now < level and config.Upgrades[now + 1] then
					return { name = name, tower = mine[i], level = now + 1, price = config.Upgrades[now + 1].Price * multi(name, "Cost") }
				end
			end
		end
	end
	return nil
end

local function place(name)
	local index = bestSpot(name)
	if not index then return false end
	local pos, before = match.spots[index].pos, #myTowers(name)
	RS.Remotes.Towers.SummonTower:FireServer(name, CFrame.new(pos.X, pos.Y + match.height.RootAboveFloor(name), pos.Z))
	if waitUntil(3, function() return #myTowers(name) > before end) then
		stat(("поставлен %s %.0f,%.0f"):format(name, pos.X, pos.Z))
		return true
	end
	match.bad[index] = true
	stat(("не встал %s %.0f,%.0f"):format(name, pos.X, pos.Z))
	return false
end

local function upgrade(buy)
	local before = levelOf(buy.tower)
	RS.Remotes.Towers.Upgrade:FireServer(buy.tower)
	if waitUntil(3, function() return buy.tower.Parent == nil or levelOf(buy.tower) > before end) then
		stat(("улучшен %s до %d"):format(buy.name, buy.level))
	else
		stat(("не улучшился %s до %d за %.0f"):format(buy.name, buy.level, buy.price))
	end
end

local function keepSpeed()
	if os.clock() < match.speedAt then return end
	match.speedAt = os.clock() + 4
	local button = playerGui.Placement:FindFirstChild("SpeedButton")
	if button and button.Label.Text == "1x" and RS.Values.Wave.Value >= 1 then RS.Remotes.Main.Speed:FireServer("Toggle") end
end

-- Следующую волну зовём раньше, только когда на поле никого нет.
local function skipWave()
	local prompt = playerGui.Top:FindFirstChild("SkipWave")
	if prompt and prompt.Visible and prompt.Yes.Visible and #workspace.Enemies:GetChildren() == 0 and firesignal then
		task.spawn(firesignal, prompt.Yes.MouseButton1Click) -- отдельно, чтобы зависший клик не остановил скрипт
	end
end

-- Roblox отключает за 20 минут без ввода, а матч может идти дольше.
local activeAt = 0
local function stayActive()
	if os.clock() - activeAt < 240 then return end
	activeAt = os.clock()
	local _, humanoid = rootPart()
	if humanoid then humanoid.Jump = true end
	pcall(function()
		local input = game:GetService("VirtualInputManager")
		input:SendKeyEvent(true, Enum.KeyCode.Space, false, game)
		task.wait(0.05)
		input:SendKeyEvent(false, Enum.KeyCode.Space, false, game)
	end)
end

local function playMatch()
	match = match or openMatch()
	local wave, health, money = RS.Values.Wave.Value, RS.Values.BaseHealth.Value, player.Money.Value
	if wave ~= match.wave then
		match.wave = wave
		stat(("волна %s, база %s, деньги %.0f, юнитов %d, врагов %d, %.0f с"):format(
			tostring(wave), tostring(health), money, #myTowers(), #workspace.Enemies:GetChildren(), os.clock() - match.started))
	end
	beat("ввод")
	stayActive()
	beat("скорость")
	keepSpeed()
	beat("пропуск волны")
	skipWave()
	beat("выбор покупки")
	local buy = nextBuy()
	beat("покупка")
	status(("Волна %s, база %s. %s"):format(tostring(wave), tostring(health),
		buy and ("Коплю на %s%s: %.0f"):format(buy.name, buy.tower and " ур. " .. buy.level or "", buy.price) or "Билд собран"))
	if buy and money >= buy.price and os.clock() > match.buyAt then
		if buy.tower then upgrade(buy) else place(buy.name) end
		match.buyAt = os.clock() + 0.4
	else
		task.wait(0.4)
	end
end

local function finished()
	local screen = playerGui:FindFirstChild("Completed")
	return screen ~= nil and screen:FindFirstChild("PlayAgain") ~= nil and screen.PlayAgain.Visible
end

local function playAgain()
	stat(("МАТЧ ОКОНЧЕН: волна %s, %.0f с, билд %s"):format(tostring(RS.Values.Wave.Value), match and os.clock() - match.started or 0, cfg.build))
	match = nil
	status("Матч окончен, начинаю новый")
	press(function() return finished() and playerGui.Completed.PlayAgain.Yes or nil end, function() return not finished() end)
	-- Если повтор не начался, игра сама вернёт в лобби, и скрипт дойдёт до портала заново.
	waitUntil(20, function() return not finished() end)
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

local function useDoor(door)
	status("Иду: " .. door.title)
	if not enterDoor(door) and running() then
		status("Не получилось войти: " .. door.title .. ". Пробую ещё раз")
		task.wait(2)
	end
end

local function step()
	if modeDialog() then return chooseMode() end
	if game.PlaceId ~= LOBBY_PLACE and finished() then return playAgain() end
	if inMatch() then return playMatch() end
	if startButton() then return pressStart() end
	local root = rootPart()
	if not root then
		status("Жду появления персонажа")
		return task.wait(1)
	end

	local area = currentArea(root.Position)
	if DOORS[area] then return useDoor(DOORS[area]) end
	if area == "endless" then
		local circle = pickCircle(worldTexts())
		if not circle then
			status("Все порталы заняты, жду")
			return task.wait(1)
		end
		status("Иду в портал на " .. circle.max)
		local function taken()
			local current = circle.label and tonumber(textOf(circle.label):match("^(%d+)"))
			local now = rootPart()
			-- Рядом с кругом счётчик может показывать уже нас самих.
			return current ~= nil and current >= circle.max and now ~= nil and flat(now.Position - circle.pos).Magnitude > 12
		end
		walkTo(circle.pos, function() return startButton() ~= nil or taken() end)
		if not waitUntil(4, function() return startButton() ~= nil or inMatch() end) then
			skipUntil[circle.number] = os.clock() + 10
		end
		return
	end
	status(game.PlaceId == LOBBY_PLACE and "Не понимаю, где персонаж. Нажми «Отчёт» и пришли его" or "Жду начала матча")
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
	add("PlaceId " .. game.PlaceId, "позиция " .. xyz(origin), "зона " .. tostring(currentArea(origin)), "матч " .. tostring(inMatch()))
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
		Size = UDim2.fromOffset(250, 220), Position = UDim2.new(0.5, -125, 0, 6),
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
		Text = lastStatus or "", Size = UDim2.fromOffset(230, 50), Position = UDim2.fromOffset(10, 164),
		BackgroundTransparency = 1, TextColor3 = Color3.fromRGB(200, 205, 220), TextSize = 13, Font = Enum.Font.Gotham,
		TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
	}, window)

	local toggle, choose
	local function refresh()
		toggle.Text = cfg.enabled and "Стоп" or "Старт"
		toggle.BackgroundColor3 = cfg.enabled and RED or GREEN
		choose.Text = "Билд: " .. cfg.build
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
	-- Каждое нажатие переключает на следующий билд.
	choose = button("", 10, 80, 230, function()
		for i, build in BUILDS do
			if build.name == cfg.build then
				cfg.build = BUILDS[i % #BUILDS + 1].name
				break
			end
		end
		saveCfg()
		refresh()
	end)

	local sound
	local function showSound() sound.Text = cfg.mute and "Звук: выкл" or "Звук: вкл" end
	sound = button("", 10, 122, 112, function()
		cfg.mute = not cfg.mute
		saveCfg()
		applySound()
		showSound()
	end)
	showSound()
	button("Отчёт", 128, 122, 112, function()
		local ok, err = pcall(makeReport)
		if not ok then status("Ошибка отчёта: " .. tostring(err)) end
	end)

	local folded = false
	local fold
	fold = button("–", 212, 4, 30, function()
		folded = not folded
		window.Size = UDim2.fromOffset(250, folded and 36 or 220)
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
applySound()
if not canResume then
	status("Экзекутор не продолжит скрипт сам после загрузки матча: положи файл в папку autoexec")
else
	status(cfg.enabled and "Продолжаю" or "Выбери билд и нажми «Старт»")
end

local function mainLoop()
	while alive() do
		beat("цикл")
		if cfg.enabled then
			local ok, err = pcall(step)
			if not ok then
				status("Ошибка: " .. tostring(err))
				task.wait(2)
			end
		end
		task.wait(0.3)
	end
end

local worker = task.spawn(mainLoop)
task.spawn(function()
	while alive() do
		task.wait(5)
		if os.clock() - beatAt > 20 then
			stat("скрипт завис: " .. doing .. ", перезапускаю цикл")
			pcall(task.cancel, worker)
			beat()
			worker = task.spawn(mainLoop)
		end
	end
end)
]====]
if writefile then pcall(writefile, "FNTD_script.lua", SOURCE) end
local run, err = loadstring(SOURCE)
if not run then error(err) end
run()
