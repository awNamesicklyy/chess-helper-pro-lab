-- [[ Rscripts Risk Notice ]]
-- This script is not verified by rscripts.net. Deal with caution.
--
-- Stay safe:
--   • Never log in on unofficial Roblox sites or lookalike domains.
--   • Real Roblox links use roblox.com (check the .com ending).
--   • Treat fake Roblox login / "claim reward" pages as phishing.
-- [[ End Rscripts Risk Notice ]]

--[[
Chess Helper Pro | v1.2.0 LAB - Strong Analysis & Coach
Maintenance / refactor credit: namesicklyy
Original source: supplied script; original author not established.
For authorized private / practice environments only.
Based on the working v1.1.0 source. No external downloads, telemetry, or automatic moves.
LAB: actual ReviewEngine integration and real-device performance still require validation.
Controls: getgenv().__ChessHelperControl(action, value); actions: status, pause, resume, mode, ponder, stop.
]]

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local ENV = (getgenv and getgenv()) or _G

-- Presentation controller for Chess Helper v1.2.0 | namesicklyy.
-- Owns only UI/visual instances and its own polling task; never invokes a chess API.
-- Inlined by the release builder. See presentation_integration.md for the contract.
local function createPresentation(options)
	assert(type(options) == "table" and type(options.getSnapshot) == "function", "presentation requires getSnapshot")
	local presentationPlayers = game:GetService("Players")
	local stopped, collapsed = false, true
	local loopThread, screen, panel, controls, statusLabel, detailLabel
	local collapseButton, pauseButton, modeButton, ponderButton
	local layer2, owner2, folder3, rendered
	local pool2, pool3, connections = {}, {}, {}
	local lastError, lastErrorAt, panelKey = nil, -math.huge, nil
	local metrics = { created2D = 0, created3D = 0, renderUpdates = 0, panelUpdates = 0, errors = 0 }
	local modes = { "Legacy", "Balanced", "Focus", "Deep" }
	local colors = {
		best = { Color3.fromRGB(150, 188, 75), "1" },
		great = { Color3.fromRGB(92, 139, 176), "!" },
		brilliant = { Color3.fromRGB(27, 172, 166), "!!" },
	}
	local promotionLetters = { [4] = "R", [3] = "B", [2] = "N" }
	local labels = {
		Waiting = "Waiting for game", Reading = "Reading position", Searching = "Searching",
		HintReady = "Hint ready", Pondering = "Pondering", Paused = "Paused",
		Recovering = "Recovering", Stalled = "API stalled", Stopped = "Stopped",
	}
	local destroyPresentation, refresh

	local function finite(value)
		return type(value) == "number" and value == value and value > -math.huge and value < math.huge
	end
	local function square(value)
		return finite(value) and value % 1 == 0 and value >= 1 and value <= 64
	end
	local function destroyOne(instance)
		if instance then pcall(function() instance:Destroy() end) end
	end
	local function make(class, props, parent)
		local object = Instance.new(class)
		for key, value in pairs(props) do object[key] = value end
		object.Parent = parent
		return object
	end
	local function gui()
		if options.getPlayerGui then return options.getPlayerGui() end
		local player = presentationPlayers.LocalPlayer
		return player and player:FindFirstChildOfClass("PlayerGui")
	end
	local function alive()
		return not stopped and (not options.isAlive or options.isAlive())
	end
	local function report(message)
		metrics.errors = metrics.errors + 1
		message = tostring(message)
		local now = os.clock()
		if message ~= lastError or now - lastErrorAt >= 10 then
			lastError, lastErrorAt = message, now
			if options.onError then pcall(options.onError, message) end
		end
	end
	local function current()
		local snapshot = options.getSnapshot()
		return type(snapshot) == "table" and snapshot or {}
	end
	local function callControl(callback, value)
		if not alive() or type(callback) ~= "function" then return end
		local ok, err = pcall(callback, value)
		if not ok then report(err) end
		panelKey = nil
	end
	local function connect(button, callback)
		connections[#connections + 1] = button.Activated:Connect(function()
			if not alive() then return end
			local ok, err = pcall(callback)
			if not ok then report(err) end
		end)
	end
	local function disconnectPanel()
		for _, connection in ipairs(connections) do pcall(function() connection:Disconnect() end) end
		connections = {}
		destroyOne(screen)
		screen, panel, controls, statusLabel, detailLabel = nil, nil, nil, nil, nil
		collapseButton, pauseButton, modeButton, ponderButton = nil, nil, nil, nil
		panelKey = nil
	end
	local function setCollapsed(value)
		collapsed = value
		if panel then panel.Size = UDim2.fromOffset(240, collapsed and 46 or 170) end
		if controls then controls.Visible = not collapsed end
		if collapseButton then collapseButton.Text = collapsed and "+" or "-" end
	end
	local function buildPanel(parent)
		disconnectPanel()
		screen = make("ScreenGui", {
			Name = "ChessHelperProUI", ResetOnSpawn = false, IgnoreGuiInset = false,
			DisplayOrder = 50, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		}, parent)
		panel = make("Frame", {
			Name = "Panel", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 12),
			Size = UDim2.fromOffset(240, 46), BackgroundColor3 = Color3.fromRGB(25, 30, 40),
			BackgroundTransparency = 0.08, BorderSizePixel = 0,
		}, screen)
		make("UICorner", { CornerRadius = UDim.new(0, 9) }, panel)
		make("TextLabel", {
			Name = "Title", Position = UDim2.fromOffset(9, 5), Size = UDim2.fromOffset(195, 18),
			BackgroundTransparency = 1, Text = "Chess Helper | namesicklyy", Font = Enum.Font.GothamBold,
			TextSize = 12, TextColor3 = Color3.fromRGB(235, 241, 250), TextXAlignment = Enum.TextXAlignment.Left,
		}, panel)
		statusLabel = make("TextLabel", {
			Name = "Status", Position = UDim2.fromOffset(9, 23), Size = UDim2.fromOffset(194, 17),
			BackgroundTransparency = 1, Text = "Waiting for game", Font = Enum.Font.Gotham,
			TextSize = 11, TextColor3 = Color3.fromRGB(166, 185, 207), TextXAlignment = Enum.TextXAlignment.Left,
		}, panel)
		local function button(name, text, x, y, width, parentObject)
			local result = make("TextButton", {
				Name = name, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(width, 28),
				BackgroundColor3 = Color3.fromRGB(44, 54, 69), BorderSizePixel = 0,
				AutoButtonColor = true, Text = text, Font = Enum.Font.Gotham,
				TextSize = 11, TextColor3 = Color3.fromRGB(233, 239, 247),
			}, parentObject)
			make("UICorner", { CornerRadius = UDim.new(0, 5) }, result)
			return result
		end
		collapseButton = button("CollapseButton", "+", 208, 9, 24, panel)
		controls = make("Frame", {
			Name = "Controls", Position = UDim2.fromOffset(0, 48), Size = UDim2.fromOffset(240, 122),
			BackgroundTransparency = 1, Visible = not collapsed,
		}, panel)
		pauseButton = button("PauseButton", "Pause", 8, 3, 106, controls)
		modeButton = button("ModeButton", "Mode: Balanced", 122, 3, 110, controls)
		ponderButton = button("PonderButton", "Ponder: on", 8, 38, 106, controls)
		local stopButton = button("StopButton", "Stop", 122, 38, 110, controls)
		stopButton.BackgroundColor3 = Color3.fromRGB(93, 49, 53)
		detailLabel = make("TextLabel", {
			Name = "Details", Position = UDim2.fromOffset(9, 72), Size = UDim2.fromOffset(222, 43),
			BackgroundTransparency = 1, Text = "", Font = Enum.Font.Gotham, TextSize = 10,
			TextWrapped = true, TextColor3 = Color3.fromRGB(169, 188, 210),
			TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
		}, controls)
		connect(collapseButton, function() setCollapsed(not collapsed) end)
		connect(pauseButton, function() callControl(options.onPause, not current().paused) end)
		connect(modeButton, function()
			local mode = current().mode
			local nextMode = "Balanced"
			for i, name in ipairs(modes) do if name == mode then nextMode = modes[i % #modes + 1]; break end end
			callControl(options.onMode, nextMode)
		end)
		connect(ponderButton, function() callControl(options.onPonder, not current().ponder) end)
		connect(stopButton, function()
			callControl(options.onStop)
			destroyPresentation()
		end)
		setCollapsed(collapsed)
	end
	local function updatePanel(snapshot)
		local parent = gui()
		if not parent then if screen then disconnectPanel() end; return end
		if not screen or screen.Parent ~= parent then buildPanel(parent) end
		local status = labels[snapshot.status] or tostring(snapshot.status or "Waiting for game")
		local mode = type(snapshot.mode) == "string" and snapshot.mode or "Balanced"
		local details = {}
		if type(snapshot.source) == "string" and snapshot.source ~= "" then details[#details + 1] = snapshot.source end
		if finite(snapshot.elapsed) and snapshot.elapsed >= 0 then details[#details + 1] = string.format("%.2fs", snapshot.elapsed) end
		if finite(snapshot.nodes) and snapshot.nodes >= 0 then details[#details + 1] = string.format("%.0f nodes", snapshot.nodes) end
		local detail = type(snapshot.error) == "string" and snapshot.error ~= "" and snapshot.error or snapshot.detail
		if type(detail) == "string" and detail ~= "" then details[#details + 1] = detail end
		local detailText = table.concat(details, " | ")
		local key = table.concat({ status, mode, tostring(snapshot.paused), tostring(snapshot.ponder), detailText }, "\n")
		if key == panelKey then return end
		panelKey = key
		statusLabel.Text = status
		statusLabel.TextColor3 = snapshot.status == "HintReady" and Color3.fromRGB(151, 211, 121)
			or (snapshot.status == "Stalled" or snapshot.status == "Recovering") and Color3.fromRGB(241, 181, 100)
			or Color3.fromRGB(166, 185, 207)
		pauseButton.Text = snapshot.paused and "Resume" or "Pause"
		modeButton.Text = "Mode: " .. mode
		ponderButton.Text = snapshot.ponder and "Ponder: on" or "Ponder: off"
		detailLabel.Text = detailText
		metrics.panelUpdates = metrics.panelUpdates + 1
	end

	local function labelOf(arrow)
		if finite(arrow.mate) then return "M" .. tostring(arrow.mate) end
		return colors[arrow.kind][2] .. (promotionLetters[arrow.p] and ("=" .. promotionLetters[arrow.p]) or "")
	end
	local function validArrow(arrow)
		return type(arrow) == "table" and square(arrow.f) and square(arrow.t)
			and arrow.f ~= arrow.t and colors[arrow.kind] ~= nil
	end
	local function markMove(instance, arrow)
		instance:SetAttribute("From", arrow.f)
		instance:SetAttribute("To", arrow.t)
		instance:SetAttribute("Promotion", arrow.p or 0)
	end
	local function clear2()
		destroyOne(layer2)
		layer2, owner2, pool2 = nil, nil, {}
	end
	local function clear3()
		for _, arrow in ipairs(pool3) do destroyOne(arrow.model) end
		destroyOne(folder3)
		folder3, pool3 = nil, {}
	end
	local function hideArrows()
		-- Release the visible roots when no result is valid. Pools remain bounded
		-- while a board is active; invalidation destroys them to avoid stale visuals.
		if layer2 then clear2() end
		if folder3 then clear3() end
		rendered = nil
	end
	local function ensure2(target)
		if layer2 and layer2.Parent == target and owner2 == target then return end
		clear2()
		owner2 = target
		layer2 = make("Frame", {
			Name = "ChessHelperOverlay", Active = false, BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1), BorderSizePixel = 0, ZIndex = 9,
		}, target)
	end
	local function create2(index)
		local shaft = make("Frame", {
			Name = "Shaft" .. index, AnchorPoint = Vector2.new(0.5, 0.5), Active = false,
			BackgroundTransparency = 0.25, BorderSizePixel = 0, ZIndex = 9,
		}, layer2)
		make("UICorner", { CornerRadius = UDim.new(1, 0) }, shaft)
		local head = make("TextLabel", {
			Name = "Head" .. index, AnchorPoint = Vector2.new(0.5, 0.5), Active = false,
			BackgroundTransparency = 1, TextScaled = true, Text = utf8.char(9650),
			TextTransparency = 0.25, ZIndex = 9,
		}, layer2)
		local badge = make("TextLabel", {
			Name = "Badge" .. index, AnchorPoint = Vector2.new(0.5, 0.5), Active = false,
			BorderSizePixel = 0, TextScaled = true, Font = Enum.Font.GothamBold,
			TextColor3 = Color3.new(1, 1, 1), ZIndex = 10,
		}, layer2)
		make("UICorner", { CornerRadius = UDim.new(1, 0) }, badge)
		local result = { shaft = shaft, head = head, badge = badge }
		pool2[index] = result
		metrics.created2D = metrics.created2D + 1
		return result
	end
	local function point(index, flip, width, height)
		local x, y = (index - 1) % 8, (index - 1) // 8
		if flip then x = 7 - x else y = 7 - y end
		return Vector2.new((x + 0.5) * width / 8, (y + 0.5) * height / 8)
	end
	local function draw2(arrows, target, flip, width, height)
		ensure2(target)
		local unit = math.min(width, height) / 8
		for i, arrow in ipairs(arrows) do
			local objects = pool2[i] or create2(i)
			local p0, p1 = point(arrow.f, flip, width, height), point(arrow.t, flip, width, height)
			local delta = p1 - p0
			local direction = delta.Unit
			local body = math.max(0.01, delta.Magnitude - unit * 0.36)
			local mid = p0 + direction * (body / 2)
			local tip = p1 - direction * (unit * 0.20)
			local rotation = math.deg(math.atan2(delta.Y, delta.X))
			local color = colors[arrow.kind][1]
			objects.shaft.Visible, objects.head.Visible, objects.badge.Visible = true, true, true
			-- Geometry is measured in screen pixels, then converted back to scale.
			-- This also avoids double-applying an ancestor UIScale to pixel offsets.
			objects.shaft.Position = UDim2.fromScale(mid.X / width, mid.Y / height)
			objects.shaft.Size = UDim2.fromScale(body / width, math.max(1, unit * 0.192) / height)
			objects.shaft.Rotation = rotation
			objects.shaft.BackgroundColor3 = color
			objects.head.Position = UDim2.fromScale(tip.X / width, tip.Y / height)
			objects.head.Size = UDim2.fromScale(unit * 0.60 / width, unit * 0.60 / height)
			objects.head.Rotation = rotation + 90
			objects.head.TextColor3 = color
			local badgeSize = unit * 0.56
			local bx = math.max(badgeSize / 2, math.min(width - badgeSize / 2, p1.X + unit * 0.40))
			local by = math.max(badgeSize / 2, math.min(height - badgeSize / 2, p1.Y - unit * 0.40))
			objects.badge.Position = UDim2.fromScale(bx / width, by / height)
			objects.badge.Size = UDim2.fromScale(badgeSize / width, badgeSize / height)
			objects.badge.BackgroundColor3 = color
			objects.badge.Text = labelOf(arrow)
			markMove(objects.shaft, arrow)
		end
		for i = #arrows + 1, #pool2 do
			pool2[i].shaft.Visible, pool2[i].head.Visible, pool2[i].badge.Visible = false, false, false
		end
	end
	local function tableInfo(id)
		local root = workspace:FindFirstChild("ChessTables")
		if not root then return end
		for _, model in ipairs(root:GetChildren()) do
			if model:GetAttribute("TableId") == id then
				local board = model:FindFirstChild("Board")
				if not (board and board:IsA("BasePart")) then return end
				local surface = board.Size.Y / 2 + 0.02
				local squares = model:FindFirstChild("Squares")
				local piece = squares and squares:FindFirstChildWhichIsA("BasePart")
				if piece then surface = board.CFrame:PointToObjectSpace(piece.Position + piece.CFrame.UpVector * piece.Size.Y / 2).Y + 0.002 end
				local size = model:GetAttribute("SquareSize")
				return board, finite(size) and size > 0 and size or 0.375, surface
			end
		end
	end
	local function create3(index)
		local model = make("Model", { Name = "Arrow" .. index }, folder3)
		local highlight = make("Highlight", {
			FillTransparency = 0.15, OutlineTransparency = 1,
			DepthMode = Enum.HighlightDepthMode.AlwaysOnTop, Adornee = model,
		}, model)
		local function part(class, name)
			return make(class, {
				Name = name, Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false,
				CastShadow = false, Material = Enum.Material.SmoothPlastic,
			}, model)
		end
		local shaft, left, right = part("Part", "Shaft"), part("WedgePart", "HeadLeft"), part("WedgePart", "HeadRight")
		local tag = make("BillboardGui", {
			Size = UDim2.fromOffset(30, 26), AlwaysOnTop = true, Adornee = shaft,
			StudsOffsetWorldSpace = Vector3.new(0, 0.3, 0),
		}, shaft)
		local text = make("TextLabel", {
			Size = UDim2.fromScale(1, 1), TextColor3 = Color3.new(1, 1, 1),
			Font = Enum.Font.GothamBold, TextSize = 15, BorderSizePixel = 0,
		}, tag)
		make("UICorner", { CornerRadius = UDim.new(1, 0) }, text)
		local result = { model = model, highlight = highlight, shaft = shaft, left = left, right = right, text = text }
		pool3[index] = result
		metrics.created3D = metrics.created3D + 1
		return result
	end
	local function draw3(arrows, board, size, surface)
		if not folder3 or folder3.Parent ~= workspace then
			clear3()
			folder3 = make("Folder", { Name = "ChessHelper" }, workspace)
		end
		local up = board.CFrame.UpVector
		local function at(index)
			return (board.CFrame * CFrame.new(((index - 1) % 8 + 1 - 4.5) * size,
				surface, -((index - 1) // 8 + 1 - 4.5) * size)).Position + up * 0.02
		end
		for i, arrow in ipairs(arrows) do
			local objects = pool3[i] or create3(i)
			objects.model.Parent = folder3
			local p0, p1 = at(arrow.f), at(arrow.t)
			local direction = (p1 - p0).Unit
			local side = direction:Cross(up).Unit
			local headLength, headWidth = size * 0.42, size * 0.5
			local body = math.max(0.01, (p1 - p0).Magnitude - headLength - size * 0.12)
			local start = p0 + direction * (size * 0.12)
			local headCenter = start + direction * (body + headLength / 2)
			objects.shaft.Size = Vector3.new(size * 0.17, 0.008, body)
			objects.shaft.CFrame = CFrame.lookAt(start + direction * (body / 2), start + direction * body, up)
			objects.left.Size, objects.right.Size = Vector3.new(0.008, headWidth / 2, headLength), Vector3.new(0.008, headWidth / 2, headLength)
			objects.left.CFrame = CFrame.fromMatrix(headCenter - side * (headWidth / 4), up, -side, -direction)
			objects.right.CFrame = CFrame.fromMatrix(headCenter + side * (headWidth / 4), -up, side, -direction)
			local color = colors[arrow.kind][1]
			objects.shaft.Color, objects.left.Color, objects.right.Color = color, color, color
			objects.highlight.FillColor, objects.text.BackgroundColor3 = color, color
			objects.text.Text = labelOf(arrow)
			markMove(objects.model, arrow)
		end
		for i = #arrows + 1, #pool3 do pool3[i].model.Parent = nil end
	end
	local function updateArrows(snapshot, force)
		local publication = snapshot.publication
		if snapshot.paused or type(publication) ~= "table" or type(publication.state) ~= "table"
			or type(publication.list) ~= "table" or #publication.list == 0 then hideArrows(); return end
		local arrows, signature = {}, {}
		for _, arrow in ipairs(publication.list) do
			if validArrow(arrow) then
				arrows[#arrows + 1] = arrow
				signature[#signature + 1] = table.concat({ arrow.f, arrow.t, arrow.p or 0, arrow.kind, tostring(arrow.mate) }, ":")
				if #arrows == 3 then break end
			end
		end
		if #arrows == 0 then hideArrows(); return end
		local parent = gui()
		local boardGui = parent and parent:FindFirstChild("Board2D")
		local two = boardGui and boardGui:IsA("LayerCollector") and boardGui.Enabled
		local target, width, height, size, surface, cf
		if two then
			target = boardGui:FindFirstChild("Squares", true)
			if not (target and target:IsA("GuiObject")) then hideArrows(); return end
			local absolute = target.AbsoluteSize
			width, height = absolute.X, absolute.Y
			if not finite(width) or not finite(height) or width <= 0 or height <= 0 then hideArrows(); return end
		else
			target, size, surface = tableInfo(publication.state.id)
			if not target then hideArrows(); return end
			cf = target.CFrame
		end
		local key = table.concat(signature, "|")
		local flip = publication.state.color == -1
		local intact = two and layer2 and layer2.Parent == target or not two and folder3 and folder3.Parent == workspace
		if not force and intact and rendered and rendered.key == key and rendered.target == target and rendered.two == two
			and rendered.width == width and rendered.height == height and rendered.cf == cf and rendered.size == size
			and rendered.surface == surface and rendered.flip == flip then return end
		if two then
			if folder3 then clear3() end
			draw2(arrows, target, flip, width, height)
		else
			if layer2 then clear2() end
			draw3(arrows, target, size, surface)
		end
		rendered = { key = key, target = target, two = two, width = width, height = height,
			cf = cf, size = size, surface = surface, flip = flip }
		metrics.renderUpdates = metrics.renderUpdates + 1
	end

	destroyPresentation = function()
		if stopped then return end
		stopped = true
		disconnectPanel()
		hideArrows()
		if loopThread and loopThread ~= coroutine.running() and task.cancel then pcall(task.cancel, loopThread) end
		loopThread = nil
	end
	refresh = function(force)
		if not alive() then destroyPresentation(); return end
		local ok, err = pcall(function()
			local snapshot = current()
			updatePanel(snapshot)
			updateArrows(snapshot, force)
		end)
		if not ok then
			-- A rendering failure must not leave a previous position's arrows visible.
			hideArrows()
			report(err)
		end
	end
	loopThread = task.spawn(function()
		while not stopped do
			refresh(false)
			if stopped then break end
			task.wait(0.1)
		end
	end)
	return {
		refresh = refresh,
		destroy = destroyPresentation,
		metrics = function()
			return { created2D = metrics.created2D, created3D = metrics.created3D,
				renderUpdates = metrics.renderUpdates, panelUpdates = metrics.panelUpdates,
				errors = metrics.errors, connections = #connections, stopped = stopped }
		end,
	}
end

-- Controller and search orchestration for Chess Helper Pro | namesicklyy.
-- Engine APIs and score encoding intentionally remain those of the supplied script.
local CFG = {
	QUICK = 0.15, ROUNDS = { { 99, 0.015 }, { 8, 0.1 }, { 3, 0.6 } },
	DEPTH = 14, NEAR = 60, GREAT_GAP = 150, BRILLIANT_GAP = 30,
	WINNING = 400, LOSING = -150, SAC = 2, POLL = 0.15,
	SLICE = 0.008, LEGACY_SLICE = 0.03, START_TIMEOUT = 60,
	OWNER_TIMEOUT = 10, RETRY_MAX = 4, API_STALL_AFTER = 4,
}
local PROFILES = {
	Legacy = { legacy = true, display = 3 },
	Balanced = { medium = 8, finalists = 3, challengers = 4, deepChallengers = 2, midTime = 0.1, deepTime = 0.6, budget = 8, display = 3 },
	Focus = { medium = 6, finalists = 1, challengers = 4, deepChallengers = 2, midTime = 0.1, deepTime = 0.9, budget = 6, display = 1 },
	Deep = { medium = 12, finalists = 3, challengers = 8, deepChallengers = 3, midTime = 0.15, deepTime = 1.0, budget = 12, display = 3 },
}
local VAL = { [0] = 0, 1, 3, 3, 5, 9, 0 }
local PROMO, NONE = { 5, 4, 3, 2 }, { false }
local STALE, STOP, RECONFIGURE, ENGINE_FATAL = {}, {}, {}, {}
local PREFIX = "[ChessHelper | namesicklyy] "
local VERSION = "1.2.0 LAB"

local previousStop = ENV.__ChessHelperStop
if type(previousStop) == "function" then pcall(previousStop) end
local previousSettings = type(ENV.__ChessHelperSettings) == "table" and ENV.__ChessHelperSettings or {}
local settings = {
	mode = PROFILES[previousSettings.mode] and previousSettings.mode or "Balanced",
	ponder = type(previousSettings.ponder) == "boolean" and previousSettings.ponder or true,
}
-- Preserve an explicitly disabled ponder option (false is not a default request).
if previousSettings.ponder == false then settings.ponder = false end
ENV.__ChessHelperSettings = settings

local lp = Players.LocalPlayer
local runtime = {
	alive = true, done = false, version = VERSION, status = "Waiting", detail = "Loading engine",
	mode = settings.mode, ponder = settings.ponder, paused = false, revision = 0,
	source = nil, lastError = nil, generation = 0,
	metrics = { analyses = 0, searchCalls = 0, reportedNodes = 0, errors = 0, apiCalls = 0,
		apiRebinds = 0, retries = 0, cancellations = 0, ponderHits = 0, ponderAttempts = 0,
		challengerSearches = 0, publications = 0 },
}
ENV.__ChessHelperRuntime = runtime
local presentation, published
local lastWarning, lastWarningAt = nil, -math.huge
local function finite(n)
	return type(n) == "number" and n == n and n > -math.huge and n < math.huge
end
local function square(n)
	return finite(n) and n % 1 == 0 and n >= 1 and n <= 64
end
local function playerGui()
	return lp and lp:FindFirstChildOfClass("PlayerGui")
end
local function checkAlive()
	if not runtime.alive or ENV.__ChessHelperRuntime ~= runtime then error(STOP, 0) end
end
local function status(name, detail)
	runtime.status, runtime.detail = name, detail or ""
end
local function report(err)
	local message = tostring(err)
	if #message > 500 then message = message:sub(1, 500) end
	runtime.lastError = message
	runtime.metrics.errors = runtime.metrics.errors + 1
	local now = os.clock()
	if message ~= lastWarning or now - lastWarningAt >= 5 then
		lastWarning, lastWarningAt = message, now
		warn(PREFIX .. message)
	end
end
local function clearVisuals()
	published = nil
	runtime.lastResult, runtime.source = nil, nil
	if presentation then presentation.refresh() end
end
local function stop()
	if not runtime.alive then return end
	runtime.alive = false
	runtime.revision = runtime.revision + 1
	status("Stopped", "Stopped by user or worker shutdown")
	published = nil
	if presentation then presentation.destroy() end
end
ENV.__ChessHelperStop = stop

local function diagnostics()
	local result = {
		version = VERSION, alive = runtime.alive, done = runtime.done, status = runtime.status,
		detail = runtime.detail, mode = runtime.mode, paused = runtime.paused, ponder = runtime.ponder,
		source = runtime.source, lastError = runtime.lastError, generation = runtime.generation,
		metrics = table.clone(runtime.metrics), result = runtime.lastResult and table.clone(runtime.lastResult) or nil,
	}
	if presentation then result.presentation = presentation.metrics() end
	return result
end
local function control(action, value)
	if action == "status" then return diagnostics() end
	if not runtime.alive or ENV.__ChessHelperRuntime ~= runtime then return false, "Worker stopped" end
	if action == "stop" then stop(); return true end
	local changed = false
	if action == "pause" or action == "resume" then
		local nextValue = action == "pause"
		changed, runtime.paused = runtime.paused ~= nextValue, nextValue
	elseif action == "mode" then
		if type(value) ~= "string" or not PROFILES[value] then return false, "Mode must be Legacy, Balanced, Focus, or Deep" end
		changed, runtime.mode = runtime.mode ~= value, value
		settings.mode = value
	elseif action == "ponder" then
		if type(value) ~= "boolean" then return false, "Ponder must be boolean" end
		changed, runtime.ponder = runtime.ponder ~= value, value
		settings.ponder = value
	else
		return false, "Unknown action"
	end
	if changed then
		runtime.revision = runtime.revision + 1
		status(runtime.paused and "Paused" or "Waiting", runtime.paused and "Analysis paused" or "Applying controls")
		clearVisuals()
	end
	return true
end
ENV.__ChessHelperControl = control

local function snapshot()
	-- Watchdog observes a pending Invoke; it never abandons ownership or retries it.
	local pending = runtime.pendingAPI
	if pending and runtime.alive and not runtime.paused and os.clock() - pending.started >= CFG.API_STALL_AFTER then
		pending.stalled = true
		published = nil
		runtime.lastResult, runtime.source = nil, nil
		status("Stalled", "Waiting for Board2DApi: " .. pending.command)
	end
	local analysis = runtime.analysis
	return {
		publication = published, status = runtime.status, detail = runtime.detail,
		mode = runtime.mode, paused = runtime.paused, ponder = runtime.ponder,
		error = runtime.lastError, source = runtime.source,
		elapsed = analysis and (analysis.finished or os.clock()) - analysis.started or nil,
		nodes = analysis and analysis.nodes or nil, generation = runtime.generation,
	}
end
presentation = createPresentation({
	isAlive = function() return runtime.alive and ENV.__ChessHelperRuntime == runtime end,
	getPlayerGui = playerGui, getSnapshot = snapshot,
	onPause = function(value) control(value and "pause" or "resume") end,
	onMode = function(value) control("mode", value) end,
	onPonder = function(value) control("ponder", value) end,
	onStop = stop,
	onError = function(message) report("Presentation: " .. tostring(message)) end,
})

local function draw(list, s, source)
	checkAlive()
	if not (type(list) == "table" and s) then clearVisuals(); return end
	local safe = {}
	for _, arrow in ipairs(list) do
		if type(arrow) == "table" and square(arrow.f) and square(arrow.t) and arrow.f ~= arrow.t
			and (arrow.kind == "best" or arrow.kind == "great" or arrow.kind == "brilliant") then
			safe[#safe + 1] = table.clone(arrow)
		end
	end
	runtime.source = source or "Engine"
	runtime.metrics.publications = runtime.metrics.publications + 1
	published = { list = safe, state = s, generation = runtime.generation, source = runtime.source }
	runtime.lastResult = safe[1] and table.clone(safe[1]) or nil
	if runtime.lastResult then runtime.lastResult.source = runtime.source end
	presentation.refresh()
end

local function findModule(name)
	for _, root in ipairs({ RS, game }) do
		local direct = root:FindFirstChild(name)
		if direct and direct:IsA("ModuleScript") then return direct end
		for _, descendant in ipairs(root:GetDescendants()) do
			if descendant.Name == name and descendant:IsA("ModuleScript") then return descendant end
		end
	end
end
local function waitFor(find, description)
	local deadline = os.clock() + CFG.START_TIMEOUT
	repeat
		checkAlive()
		local value = find()
		if value then return value end
		task.wait(0.25)
	until os.clock() >= deadline
	error(description .. " not found (timeout)", 0)
end

-- The following position helpers preserve the v1.1.0 engine contract.
local function inferCastle(b)
	local c = 0
	if b[5] == 6 then
		if b[8] == 4 then c = c + 1 end
		if b[1] == 4 then c = c + 2 end
	end
	if b[61] == -6 then
		if b[64] == -4 then c = c + 4 end
		if b[57] == -4 then c = c + 8 end
	end
	return c
end

local function inferEP(s)
	local l = s.last
	if type(l) == "table" and square(l.from) and square(l.to) and math.abs(l.to - l.from) == 16 and math.abs(s.board[l.to] or 0) == 1 then
		return (l.from + l.to) // 2
	end
end

local function after(b, f, t, promo)
	local n = table.clone(b)
	local p = n[f] or 0
	local sign = p > 0 and 1 or -1
	local kind = math.abs(p)
	if kind == 6 and math.abs(t - f) == 2 then
		local rf, rt = t > f and f + 3 or f - 4, t > f and f + 1 or f - 1
		n[rt], n[rf] = n[rf], 0
	elseif kind == 1 and (t - f) % 8 ~= 0 and (n[t] or 0) == 0 then
		n[t - 8 * sign] = 0
	end
	n[t], n[f] = p, 0
	if kind == 1 and (t > 56 or t < 9) then n[t] = (promo or 5) * sign end
	return n
end

local function sameBoard(a, b)
	for i = 1, 64 do
		if (a[i] or 0) ~= (b[i] or 0) then return false end
	end
	return true
end

-- Track only rights that can be established from observed positions.
-- On joining mid-game the first mask remains an inference, not full history.
local function intersectRights(a, b)
	local out = 0
	for _, bit in ipairs({ 1, 2, 4, 8 }) do
		if a // bit % 2 == 1 and b // bit % 2 == 1 then out = out + bit end
	end
	return out
end

local function copyState(s, apiEpoch)
	if type(s) ~= "table" or s.status ~= "playing" then return nil end
	if (type(s.id) ~= "string" and not finite(s.id)) or type(s.board) ~= "table"
		or (s.turn ~= 1 and s.turn ~= -1)
		or (s.color ~= nil and s.color ~= 0 and s.color ~= 1 and s.color ~= -1) then
		error("invalid playing state from Board2DApi", 0)
	end
	local ply = s.ply or 0
	if not finite(ply) or ply < 0 or ply % 1 ~= 0 then error("invalid ply", 0) end
	local b = {}
	for i = 1, 64 do
		local v = s.board[i]
		if v == nil then v = 0 end
		if not finite(v) or v % 1 ~= 0 or math.abs(v) > 6 then error("invalid board square " .. i, 0) end
		b[i] = v
	end
	local last = type(s.last) == "table" and { from = s.last.from, to = s.last.to } or nil
	return { id = s.id, board = b, turn = s.turn, color = s.color, ply = ply, status = "playing", last = last, apiEpoch = apiEpoch }
end

local function samePosition(a, b)
	return a and b and a.id == b.id and a.apiEpoch == b.apiEpoch and a.ply == b.ply and a.turn == b.turn and a.color == b.color
		and sameBoard(a.board, b.board) and inferEP(a) == inferEP(b)
end

local function promoValue(p)
	if p == nil or p == false or p == 0 then return nil end
	return p
end

local function hasMove(m)
	return m ~= nil and m ~= false and m ~= 0
end



local function run()
	local ownerDeadline = os.clock() + CFG.OWNER_TIMEOUT
	while ENV.__ChessHelperEngineOwner and ENV.__ChessHelperEngineOwner ~= runtime do
		checkAlive()
		if os.clock() >= ownerDeadline then error("Previous worker is still holding the engine; restart the client if its API never resumes", 0) end
		task.wait(0.05)
	end
	checkAlive()
	ENV.__ChessHelperEngineOwner = runtime
	lp = lp or waitFor(function() return Players.LocalPlayer end, "LocalPlayer")
	local mod = waitFor(function() return findModule("ReviewEngine") end, "ReviewEngine")
	local RE = require(mod)
	checkAlive()
	if type(RE) ~= "table" then error("ReviewEngine must return a table", 0) end
	for _, name in ipairs({ "newGame", "setBoard", "find", "search", "play", "takeBack", "squares" }) do
		if type(RE[name]) ~= "function" then error("ReviewEngine missing " .. name, 0) end
	end
	local bookModule, book = findModule("OpeningBook"), nil
	if bookModule then
		local ok, value = pcall(require, bookModule)
		checkAlive()
		if ok and type(value) == "table" and type(value.has) == "function" then book = value
		else warn(PREFIX .. "OpeningBook unavailable; continuing with engine") end
	end
	local api = waitFor(function()
		local gui = playerGui()
		return gui and gui:FindFirstChild("Board2DApi")
	end, "Board2DApi")
	if not api:IsA("BindableFunction") then error("Board2DApi is not a BindableFunction", 0) end

	local cur, observed, completed, ponder
	local targets, apiEpoch, activeRevision = {}, 1, nil
	local nps, lastYield, failures = 30000, os.clock(), 0
	local appliedRevision = runtime.revision
	local function checkWork()
		checkAlive()
		if activeRevision and (runtime.paused or activeRevision ~= runtime.revision) then error(RECONFIGURE, 0) end
	end
	local function syncApi()
		local gui = playerGui()
		local current = gui and gui:FindFirstChild("Board2DApi")
		if not (current and current:IsA("BindableFunction")) then error("Board2DApi unavailable", 0) end
		if current ~= api then
			api, apiEpoch = current, apiEpoch + 1
			observed, completed, ponder, targets = nil, nil, nil, {}
			runtime.metrics.apiRebinds = runtime.metrics.apiRebinds + 1
			clearVisuals()
		end
		return api
	end
	local function invoke(command, ...)
		checkWork()
		local requestApi = syncApi()
		local requestEpoch = apiEpoch
		local pending = { command = command, started = os.clock(), status = runtime.status, detail = runtime.detail }
		runtime.pendingAPI = pending
		runtime.metrics.apiCalls = runtime.metrics.apiCalls + 1
		local ok, value = pcall(requestApi.Invoke, requestApi, command, ...)
		if runtime.pendingAPI == pending then runtime.pendingAPI = nil end
		if pending.stalled then completed, ponder, targets = nil, nil, {} end
		if runtime.status == "Stalled" then status(pending.status, pending.detail) end
		checkWork()
		if syncApi() ~= requestApi or apiEpoch ~= requestEpoch then error(STALE, 0) end
		if not ok then error(value, 0) end
		return value
	end
	local function readState()
		return copyState(invoke("state"), apiEpoch)
	end
	local function ensureCurrent()
		checkWork()
		if not samePosition(readState(), cur) then error(STALE, 0) end
	end
	local function slice()
		checkWork()
		local interval = runtime.mode == "Legacy" and CFG.LEGACY_SLICE or CFG.SLICE
		if os.clock() - lastYield > interval then
			task.wait()
			checkWork()
			lastYield = os.clock()
			ensureCurrent()
		end
	end
	local function show(list, source)
		ensureCurrent()
		draw(list, cur, source)
	end
	local function legal(from, to)
		checkWork()
		local set = targets[from]
		if not set then
			ensureCurrent()
			local values = invoke("targets", from)
			ensureCurrent()
			if type(values) ~= "table" then error("Board2DApi targets not ready (expected a list)", 0) end
			set = {}
			local count = 0
			for key, value in pairs(values) do
				if type(key) == "number" then
					if not finite(key) or key % 1 ~= 0 or key < 1 or not square(value) then
						error("Board2DApi targets invalid (expected square list)", 0)
					end
					count = count + 1
					set[value] = true
				end
			end
			-- Named metadata is ignored, including on an empty array, matching the
			-- supplied API consumer's ipairs contract. Non-table values remain errors.
			for index = 1, count do if values[index] == nil then error("Board2DApi targets list is incomplete", 0) end end
			targets[from] = set
		end
		return set[to] == true
	end
	local function think(sec)
		slice()
		local started = os.clock()
		runtime.metrics.searchCalls = runtime.metrics.searchCalls + 1
		local raw, value, _, nodes = RE.search(math.max(300, sec * nps / 2), CFG.DEPTH, nil, slice)
		checkWork()
		local elapsed = os.clock() - started
		if finite(nodes) and nodes > 0 then
			runtime.metrics.reportedNodes = runtime.metrics.reportedNodes + nodes
			if runtime.analysis then runtime.analysis.nodes = runtime.analysis.nodes + nodes end
			if elapsed > 0.05 then nps = nps * 0.6 + nodes / elapsed * 0.4 end
		end
		return raw, value
	end
	local function withMove(m, fn)
		checkWork()
		if RE.play(m) == false then error("ReviewEngine rejected move", 0) end
		-- If search throws, the engine's internal stack is not assumed intact.
		-- runAnalysis resets to its base board before further use.
		local value = fn()
		if RE.takeBack(m) == false then error("ReviewEngine failed to take back move", 0) end
		return value
	end
	local function score(m, sec)
		return withMove(m, function()
			local _, sc = think(sec)
			if not finite(sc) then error("ReviewEngine returned invalid score", 0) end
			return -sc
		end)
	end
	local function sacrifice(s, c)
		local pv = VAL[math.abs(s.board[c.f] or 0)]
		if not pv or pv < 3 then return false end
		local gain = VAL[math.abs(s.board[c.t] or 0)] or 0
		return withMove(c.m, function()
			local loss = 0
			for o = 1, 64 do
				slice()
				if (s.board[o] or 0) * s.turn < 0 then
					local r = RE.find(o, c.t)
					if hasMove(r) then
						local back = withMove(r, function()
							for q = 1, 64 do
								if q ~= c.f and (s.board[q] or 0) * s.turn > 0 and hasMove(RE.find(q, c.t)) then
									return VAL[math.abs(s.board[o])] or 0
								end
							end
							return 0
						end)
						loss = math.max(loss, pv - back)
					end
				end
			end
			return loss - gain >= CFG.SAC
		end)
	end
	local function classify(s, list, display)
		local out, top = {}, list[1]
		for i = 1, math.min(display or 3, #list) do
			local c = list[i]
			if c.r == top.r and top.s - c.s <= CFG.NEAR then
				local kind = "best"
				if c.s >= CFG.LOSING and top.s <= CFG.WINNING and top.s - c.s <= CFG.BRILLIANT_GAP and sacrifice(s, c) then
					kind = "brilliant"
				elseif i == 1 and list[2] and list[2].r == top.r and top.s - list[2].s >= CFG.GREAT_GAP then
					kind = "great"
				end
				out[#out + 1] = { f = c.f, t = c.t, p = c.p, kind = kind, score = c.s,
					mate = c.s > 29800 and math.ceil((30001 - c.s) / 2) or nil }
			end
		end
		return out
	end
	local function byScore(a, b)
		if a.r ~= b.r then return a.r > b.r end
		if a.s ~= b.s then return a.s > b.s end
		return a.order < b.order
	end

	local function setBoard(tgt)
		if RE.setBoard(table.clone(tgt.board), tgt.turn, tgt.rights, inferEP(tgt)) == false then
			error("ReviewEngine rejected board", 0)
		end
	end
	local function analyse(tgt, emit, real)
		checkWork()
		setBoard(tgt)
		lastYield = os.clock()
		local profile = PROFILES[runtime.mode]
		local started = os.clock()
		local analysis = { started = started, nodes = 0, evaluated = 0, candidates = 0, partial = false, bookVerified = false }
		runtime.analysis = analysis
		local function canStart()
			-- Scheduling deadline only. Never throws an artificial timeout inside RE.search.
			return profile.legacy or os.clock() - started < profile.budget
		end
		local function finish(list, source)
			analysis.finished = os.clock()
			analysis.source = source
			return list or {}, source
		end
		local filter = real and tgt.turn == tgt.color
		local candidates = {}
		for from = 1, 64 do
			slice()
			local piece = tgt.board[from] or 0
			if piece * tgt.turn > 0 then
				for to = 1, 64 do
					if from ~= to then
						for _, promotion in ipairs(math.abs(piece) == 1 and (to > 56 or to < 9) and PROMO or NONE) do
							local move = RE.find(from, to, promotion)
							if hasMove(move) and (not filter or legal(from, to)) then
								candidates[#candidates + 1] = { m = move, f = from, t = to, p = promotion or nil,
									r = 0, s = -1e9, order = #candidates + 1, values = {} }
							end
						end
					end
				end
			end
		end
		analysis.candidates = #candidates
		if #candidates == 0 then emit({}, "Engine"); return finish({}, "Engine") end
		local picks, bookOut = {}, nil
		if book and tgt.ply < 26 then
			for _, candidate in ipairs(candidates) do
				slice()
				local ok, hit = pcall(book.has, after(tgt.board, candidate.f, candidate.t, candidate.p), -tgt.turn)
				checkWork()
				if not ok then
					warn(PREFIX .. "OpeningBook failed; continuing with engine: " .. tostring(hit))
					book, picks = nil, {}
					for _, item in ipairs(candidates) do item.book = nil end
					break
				end
				if hit then candidate.book = true; picks[#picks + 1] = candidate end
			end
			if #picks > 0 then
				if profile.legacy and #picks > 3 then
					for _, candidate in ipairs(picks) do candidate.s = score(candidate.m, CFG.ROUNDS[1][2]) end
					table.sort(picks, byScore)
				end
				bookOut = {}
				for index = 1, math.min(profile.display, #picks) do
					local candidate = picks[index]
					bookOut[index] = { f = candidate.f, t = candidate.t, p = candidate.p, kind = "best" }
				end
				emit(bookOut, "Book")
				if profile.legacy then return finish(bookOut, "Book") end
			end
		end
		local raw, rawScore = think(CFG.QUICK)
		local quickOut
		if hasMove(raw) then
			local from, to, promotion = RE.squares(raw)
			promotion = promoValue(promotion)
			for _, candidate in ipairs(candidates) do
				if candidate.f == from and candidate.t == to and candidate.p == promotion then
					candidate.quick = true
					quickOut = { { f = from, t = to, p = promotion, kind = "best", score = finite(rawScore) and rawScore or nil } }
					emit(quickOut, "EngineQuick")
					break
				end
			end
		end
		if profile.legacy then
			local out
			for round, config in ipairs(CFG.ROUNDS) do
				for index = 1, math.min(config[1], #candidates) do
					candidates[index].s = score(candidates[index].m, config[2])
					candidates[index].r = round
				end
				table.sort(candidates, byScore)
				out = classify(tgt, candidates, profile.display)
				emit(out, "Engine")
			end
			return finish(out, "Engine")
		end
		-- Pools with the same nominal search tier are published separately. Actual
		-- depth/nodes may differ. Shallow estimates only nominate a
		-- challenger; only a fresh evaluation can promote it to a later pool.
		table.sort(candidates, function(a, b)
			if a.quick ~= b.quick then return a.quick == true end
			if a.book ~= b.book then return a.book == true end
			return a.order < b.order
		end)
		local function evaluate(candidate, tier, seconds)
			local value = score(candidate.m, seconds)
			candidate.values[tier] = value
			analysis.evaluated = analysis.evaluated + 1
			return { m = candidate.m, f = candidate.f, t = candidate.t, p = candidate.p,
				r = tier, s = value, order = candidate.order, candidate = candidate }
		end
		local function emitPool(pool)
			table.sort(pool, byScore)
			local out = classify(tgt, pool, profile.display)
			emit(out, "Engine")
			return out
		end
		local shallow = {}
		for _, candidate in ipairs(candidates) do
			if not canStart() and (#shallow > 0 or quickOut or bookOut) then break end
			shallow[#shallow + 1] = evaluate(candidate, 1, 0.015)
		end
		analysis.coverage = #shallow
		if #shallow < #candidates then
			analysis.partial = true
			local fallback = quickOut or bookOut or emitPool(shallow)
			local source = quickOut and "EngineQuick" or bookOut and "Book" or "Engine"
			emit(fallback, source)
			return finish(fallback, source)
		end
		analysis.bookVerified = #picks > 0
		local out = emitPool(shallow)
		local medium = {}
		local wanted = math.min(profile.medium, #shallow)
		for index = 1, wanted do
			if not canStart() then analysis.partial = true; return finish(out, "Engine") end
			medium[#medium + 1] = evaluate(shallow[index].candidate, 2, profile.midTime)
		end
		table.sort(medium, byScore)
		local tried = 0
		for index = wanted + 1, #shallow do
			if tried >= profile.challengers then break end
			local challenger, best = shallow[index], medium[1]
			local previous = best.candidate.values[1]
			if challenger.s < best.s - CFG.NEAR and previous - best.s < CFG.NEAR then break end
			if not canStart() then analysis.partial = true; break end
			medium[#medium + 1] = evaluate(challenger.candidate, 2, profile.midTime)
			tried = tried + 1
			runtime.metrics.challengerSearches = runtime.metrics.challengerSearches + 1
			table.sort(medium, byScore)
		end
		out = emitPool(medium)
		local deep = {}
		local finalists = math.min(profile.finalists, #medium)
		for index = 1, finalists do
			if not canStart() then analysis.partial = true; return finish(out, "Engine") end
			deep[#deep + 1] = evaluate(medium[index].candidate, 3, profile.deepTime)
		end
		table.sort(deep, byScore)
		tried = 0
		for index = finalists + 1, #medium do
			if tried >= profile.deepChallengers then break end
			local challenger, best = medium[index], deep[1]
			local previous = best.candidate.values[2]
			if challenger.s < best.s - CFG.NEAR and previous - best.s < CFG.NEAR then break end
			if not canStart() then analysis.partial = true; break end
			deep[#deep + 1] = evaluate(challenger.candidate, 3, profile.deepTime)
			tried = tried + 1
			runtime.metrics.challengerSearches = runtime.metrics.challengerSearches + 1
			table.sort(deep, byScore)
		end
		out = emitPool(deep)
		return finish(out, "Engine")
	end
	local function runAnalysis(tgt, emit, real)
		local ok, result, source = pcall(analyse, tgt, emit, real)
		-- This is the inherited reset contract, not a claim of isolated module state.
		if not ok or not real then
			local restored, restoreError = pcall(setBoard, cur)
			if not restored then report("Engine restoration failed: " .. tostring(restoreError)); error(ENGINE_FATAL, 0) end
		end
		if not ok then error(result, 0) end
		checkWork()
		return result, source
	end
	local function observe(s)
		local fresh = not observed or observed.id ~= s.id or observed.apiEpoch ~= s.apiEpoch or s.ply < observed.ply
		if fresh then RE.newGame(); completed, ponder = nil, nil end
		s.rights = inferCastle(s.board)
		if not fresh then s.rights = intersectRights(observed.rights, s.rights) end
		observed = s
	end
	local function step()
		activeRevision = nil
		if appliedRevision ~= runtime.revision then
			completed, ponder, targets = nil, nil, {}
			appliedRevision = runtime.revision
		end
		if runtime.paused then status("Paused", "Analysis paused"); return end
		activeRevision = runtime.revision
		local s = readState()
		if not s then
			observed, completed, ponder, cur, targets = nil, nil, nil, nil, {}
			runtime.analysis, runtime.source, runtime.lastResult = nil, nil, nil
			status("Waiting", "Waiting for a playing position")
			if published then clearVisuals() end
			return
		end
		observe(s)
		if samePosition(s, completed) and s.rights == completed.rights then presentation.refresh(); return end
		if not samePosition(s, cur) then clearVisuals() end
		cur, targets = s, {}
		activeRevision = runtime.revision
		runtime.generation = runtime.generation + 1
		runtime.lastError = nil
		status("Searching", "Analyzing current position")
		local cached = ponder
		ponder = nil
		if cached and cached.done and cached.revision == runtime.revision and type(cached.out) == "table"
			and samePosition(cached, s) and cached.rights == s.rights then
			local hit = {}
			for _, arrow in ipairs(cached.out) do if legal(arrow.f, arrow.t) then hit[#hit + 1] = arrow end end
			if #hit > 0 then
				show(hit, "PonderCache")
				completed = s
				runtime.metrics.ponderHits = runtime.metrics.ponderHits + 1
				status("HintReady", "Matched predicted position")
				return
			end
		end
		runtime.metrics.analyses = runtime.metrics.analyses + 1
		local result = runAnalysis(s, show, true)
		ensureCurrent()
		completed = s
		local mainAnalysis = runtime.analysis
		local detail = #result == 0 and "No legal recommendations" or mainAnalysis.partial and "Budget reached; last completed result" or "Analysis complete"
		status("HintReady", detail)
		if runtime.ponder and (s.color == 1 or s.color == -1) and s.turn ~= s.color and result[1] then
			local arrow = result[1]
			local guess = { id = s.id, board = after(s.board, arrow.f, arrow.t, arrow.p), turn = -s.turn,
				color = s.color, ply = s.ply + 1, last = { from = arrow.f, to = arrow.t },
				apiEpoch = s.apiEpoch, revision = runtime.revision }
			guess.rights = intersectRights(s.rights, inferCastle(guess.board))
			runtime.metrics.ponderAttempts = runtime.metrics.ponderAttempts + 1
			status("Pondering", "Analyzing one predicted reply")
			local ok, output = pcall(runAnalysis, guess, function() end, false)
			runtime.analysis = mainAnalysis
			if ok then guess.out, guess.done = output, true; ponder = guess
			elseif output == STOP or output == STALE or output == RECONFIGURE or output == ENGINE_FATAL then error(output, 0)
			else warn(PREFIX .. "Ponder failed: " .. tostring(output)) end
			status("HintReady", detail)
		end
	end
	print(PREFIX .. "ready | v" .. VERSION .. " | mode=" .. runtime.mode)
	while runtime.alive do
		local ok, err = pcall(step)
		activeRevision = nil
		if ok then
			failures = 0
		elseif err == STOP or err == ENGINE_FATAL then
			break
		elseif err == STALE or err == RECONFIGURE then
			completed, ponder, targets = nil, nil, {}
			runtime.metrics.cancellations = runtime.metrics.cancellations + 1
			status(runtime.paused and "Paused" or "Waiting", runtime.paused and "Analysis paused" or "Position or settings changed")
			clearVisuals()
			failures = 0
		else
			completed, ponder, targets = nil, nil, {}
			failures = failures + 1
			runtime.metrics.retries = runtime.metrics.retries + 1
			report(err)
			status("Recovering", "Retrying after unavailable or invalid data")
			clearVisuals()
		end
		if not runtime.alive then break end
		task.wait(failures == 0 and CFG.POLL or math.min(CFG.RETRY_MAX, CFG.POLL * 2 ^ math.min(failures, 6)))
	end
end

task.spawn(function()
	local ok, err = pcall(run)
	if not ok and err ~= STOP and err ~= ENGINE_FATAL then report(err) end
	stop()
	runtime.done = true
	if ENV.__ChessHelperEngineOwner == runtime then ENV.__ChessHelperEngineOwner = nil end
end)
