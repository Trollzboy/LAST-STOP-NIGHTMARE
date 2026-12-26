--[[
	A simulated player who works the station through the same buttons and prompts a person uses.
	It walks at normal speed, does one thing at a time, and takes human-like pauses.

	It knows what the Handbook says about the Attendant and the creatures: it hides from those who see, never runs and
	has no light on. One that is not `careful` does none of this: it always runs, with its light on.

	It judges customers only by what a player could see: whether they step, which way they face, what they
	say, and what a camera shows. It knows the regulars by what they say. What one bot sees, the others know, as if they were talking.
]]
local roblox = require("@lune/roblox")
local load = require("./load")
local Customers = load("src/shared/Config/Customers")
local ResidentConfig = load("src/shared/Config/ResidentConfig")

local Bot = {}
Bot.__index = Bot

local WALK_SPEED = 14
local NOTICE_SLIDE = 4 -- studs of sliding before anyone would be sure
local HIDE_WITHIN = 48 -- hides when the Attendant is closer than this
local SAFE_BEYOND = 58
local KEYS_WITHIN = 30 -- the same for the Keykeeper, who sees less far and can be heard
local KEYS_BEYOND = 38
local RUN_SPEED = 18
local RULES = { NoSteps = 1, FacesAway = 2, KnowsName = 3, WrongOnCamera = 4, NotThem = 5 }
local DETOUR = 1.3 -- real routes are longer than straight lines

function Bot.new(engine, player, options)
	local self = setmetatable({
		engine = engine,
		player = player,
		tapSeconds = 0.8,
		jobs = { register = true, fuel = true, stock = true, coffee = true, motel = true, repair = true },
		mistakes = 0, -- how many times to pick the wrong change on purpose
		judges = true, -- false serves everyone, whatever they look like
		careful = true, -- false ignores the Attendant and every other event
		busyUntil = 0,
		_plan = nil,
	}, Bot)
	for key, value in options or {} do
		self[key] = value
	end
	self._thread = coroutine.create(function()
		while true do
			self:_work()
			coroutine.yield(0.3)
		end
	end)
	return self
end

function Bot:_find(tag: string)
	self._cache = self._cache or {}
	if not self._cache[tag] then
		self._cache[tag] = self.engine.game:GetService("CollectionService"):GetTagged(tag)
	end
	return self._cache[tag]
end

function Bot:_root()
	return self.player.Character:FindFirstChild("HumanoidRootPart")
end

function Bot:_goTo(part, offset)
	local target = part.Position + (offset or roblox.Vector3.new(0, 0, 0))
	target = roblox.Vector3.new(target.X, 3.5, target.Z)
	local distance = (self:_root().Position - target).Magnitude
	if distance > 2 then
		local isRunning = not self.careful
		if isRunning then
			self.player:SetAttribute("Flashlight", true)
			self:_root().AssemblyLinearVelocity = roblox.Vector3.new(RUN_SPEED, 0, 0)
		end
		coroutine.yield(distance / (if isRunning then RUN_SPEED else WALK_SPEED) * DETOUR)
		if self:_root() then
			self:_root().AssemblyLinearVelocity = roblox.Vector3.zero
		end
		if self.player:GetAttribute("Downed") then
			return -- caught on the way
		end
		self:_root().CFrame = roblox.CFrame.new(target)
	end
end

function Bot:_prompt(part)
	local prompt = part:FindFirstChild("ProximityPrompt")
	if prompt.Enabled then
		coroutine.yield(prompt.HoldDuration + 0.3)
		self.engine.signal(prompt, "Triggered"):fire(nil, self.player)
		coroutine.yield(0.1)
	end
end

-- The first thing with this name on this screen.
function Bot:_item(screen: string, name: string)
	return self.player.PlayerGui:FindFirstChild(screen):FindFirstChild(name, true)
end

-- Presses what a player could press: nothing hidden or switched off.
function Bot:_press(button)
	if button.Parent and button.Visible and button.Interactable then
		self.engine.signal(button, "Activated"):fire()
	end
	coroutine.yield(self.tapSeconds)
end

local function cents(text: string): number
	local dollars, rest = text:match("%$(%d+)%.(%d%d)")
	return tonumber(dollars) * 100 + tonumber(rest)
end

local function tagged(engine, tag: string)
	return engine.game:GetService("CollectionService"):GetTagged(tag)
end

local function stateOf(engine, name: string)
	return engine.game:GetService("ReplicatedStorage").GameState:GetAttribute(name)
end

-- Whether they stand at the desk of the motel.
local function isAtDesk(engine, model): boolean
	local root, desk = model:FindFirstChild("HumanoidRootPart"), tagged(engine, "MotelDesk")[1]
	return root ~= nil and (root.Position - desk.Position).Magnitude < 7
end

-- Whether somebody who looks like a regular says what that person never says. Their habits are in the Handbook.
local function isWrongFor(model): boolean
	local person, text = ResidentConfig.People[model:GetAttribute("Style")], model:GetAttribute("Speech")
	if not person or not text or text == "..." then
		return false
	end
	for _, errand in person.Errands do
		if table.find(errand.Say, text) then
			return false
		end
	end
	for _, lines in Customers[model:GetAttribute("Style")].Lines do
		if table.find(lines, text) then
			return false
		end
	end
	return true
end

-- Notes what anyone watching the customers would notice. Run every tick.
function Bot.observe(engine)
	local seen = engine.evidence or {}
	engine.evidence = seen
	engine.slides = engine.slides or {}
	for _, model in tagged(engine, "Customer") do
		local root = model:FindFirstChild("HumanoidRootPart")
		if not root or seen[model] then
			continue
		end
		local slide = engine.slides[model] or { from = root.Position, distance = 0, wasStill = false }
		engine.slides[model] = slide
		local isStill = not engine:isStepping(model)
		if isStill and slide.wasStill then
			slide.distance += (root.Position - slide.from).Magnitude
		end
		slide.from, slide.wasStill = root.Position, isStill
		if slide.distance > NOTICE_SLIDE then
			seen[model] = "NoSteps"
		end
		if isWrongFor(model) then
			seen[model] = "NotThem"
		end
		for _, player in engine.players:GetPlayers() do
			if (model:GetAttribute("Speech") or ""):find(player.DisplayName, 1, true) then
				seen[model] = "KnowsName"
			end
		end
		if model:GetAttribute("Patience") and not engine:isStepping(model) then
			local isSitting = model:GetAttribute("Seat") ~= nil
			local register = tagged(engine, if isSitting then "PieStand" else "Register")[1]
			if isAtDesk(engine, model) then
				seen[model] = if root.CFrame.LookVector.Z > 0.5 then "FacesAway" else seen[model]
				continue
			elseif isSitting and root.CFrame.LookVector.Z > 0.5 then
				seen[model] = "FacesAway" -- on a stool, with its back to the counter
			elseif isSitting then
				continue
			end
			if root.CFrame.LookVector:Dot((register.Position - root.Position).Unit) < -0.5 then
				seen[model] = "FacesAway"
			end
		end
		if model.Head.Color == roblox.Color3.new(0, 0, 0) then
			seen[model] = "WrongOnCamera" -- someone is watching the cameras, and it is painted black
		end
	end
end

-- Who is at the counter.
function Bot:_atCounter()
	local register, nearest, best = self:_find("Register")[1], nil, 6
	for _, model in tagged(self.engine, "Customer") do
		local root = model:FindFirstChild("HumanoidRootPart")
		local distance = root and (root.Position - register.Position).Magnitude or math.huge
		if model:GetAttribute("Patience") and distance < best then
			nearest, best = model, distance
		end
	end
	return nearest
end

-- The one to hide from: its body, how near it may come, and how far away it has to be again.
function Bot:_hunter(): (any, number, number)
	if stateOf(self.engine, "Danger") then
		return tagged(self.engine, "Attendant")[1], HIDE_WITHIN, SAFE_BEYOND
	elseif stateOf(self.engine, "Creature") == "Keykeeper" then
		return tagged(self.engine, "Creature")[1], KEYS_WITHIN, KEYS_BEYOND
	end
	return nil, 0, 0
end

function Bot:_isInDanger(): boolean
	local body, within = self:_hunter()
	return self.careful
		and body ~= nil
		and (body.HumanoidRootPart.Position - self:_root().Position).Magnitude < within
		and self:_freeHidingSpot() ~= nil
end

function Bot:_freeHidingSpot()
	local nearest, best = nil, math.huge
	for _, spot in self:_find("HidingSpot") do
		local distance = (spot.Position - self:_root().Position).Magnitude
		if spot.ProximityPrompt.Enabled and distance < best then
			nearest, best = spot, distance
		end
	end
	return nearest
end

function Bot:_hide()
	local spot = self:_freeHidingSpot()
	self:_goTo(spot, roblox.Vector3.new(2, 0, 2))
	self:_prompt(spot)
	if not self.player:GetAttribute("Hiding") then
		coroutine.yield(1)
		return
	end
	local body, _, beyond = self:_hunter()
	while self.player:GetAttribute("Hiding") do
		coroutine.yield(0.5)
		local isNear = body
			and body.Parent
			and (body.HumanoidRootPart.Position - spot.Position).Magnitude < beyond
		if not isNear and self.player:GetAttribute("Hiding") then
			self:_press(self:_item("Hiding", "Leave"))
			coroutine.yield(0.5)
		end
	end
end

-- Whether this job is theirs: two people pressing the same door would open it again.
function Bot:_isNearest(part): boolean
	local mine = (self:_root().Position - part.Position).Magnitude
	for _, other in self.engine.players:GetPlayers() do
		local root = other.Character and other.Character:FindFirstChild("HumanoidRootPart")
		if
			other ~= self.player
			and root
			and not other:GetAttribute("Downed")
			and not other:GetAttribute("Hiding")
		then
			local theirs = (root.Position - part.Position).Magnitude
			if theirs < mine or theirs == mine and other.UserId < self.player.UserId then
				return false
			end
		end
	end
	return true
end

-- Deals with the night. Returns whether there was something to do.
function Bot:_surviveNight(): boolean
	if self.player:GetAttribute("Downed") then
		coroutine.yield(0.5)
		return true
	elseif self:_isInDanger() then
		self:_hide()
		return true
	end
	for _, other in self.engine.players:GetPlayers() do
		local root = other.Character and other.Character:FindFirstChild("HumanoidRootPart")
		if other ~= self.player and other:GetAttribute("Downed") and root then
			self:_goTo(root, roblox.Vector3.new(2, 0, 0))
			if root.Parent and root:FindFirstChild("ProximityPrompt") then
				self:_prompt(root)
			end
			return true
		end
	end
	if not stateOf(self.engine, "Power") then
		local generator = self:_find("Generator")[1]
		self:_goTo(generator, roblox.Vector3.new(-5, 0, 0))
		self:_prompt(generator)
		return true
	end
	local rear = self:_find("RearDoor")[1]
	if rear.ProximityPrompt.ActionText == "Close" and self:_isNearest(rear) then
		self:_goTo(rear, roblox.Vector3.new(0, 0, 4))
		if rear.ProximityPrompt.ActionText == "Close" then
			self:_prompt(rear)
		end
		return true
	end
	return false
end

function Bot:_isDark(pump): boolean
	for _, model in tagged(self.engine, "Vehicle") do
		if model:GetAttribute("Lane") == pump:GetAttribute("PumpId") then
			for _, part in model:GetDescendants() do
				if part:IsA("SpotLight") then
					return false
				end
			end
			return true
		end
	end
	return false
end

-- Watches the cameras for a while.
function Bot:_watchCameras()
	local console = self:_find("SecurityConsole")[1]
	self:_goTo(console, roblox.Vector3.new(0, 0, 6))
	self:_prompt(console)
	local gui = self.player.PlayerGui:FindFirstChild("Cameras")
	for _ = 1, 8 do
		coroutine.yield(1)
		if not gui.Enabled or self:_isInDanger() then
			break
		end
	end
	if gui.Enabled then
		self:_press(self:_item("Cameras", "Close"))
	end
end

-- Reports the customer at the counter if something about them is wrong.
function Bot:_report(): boolean
	local customer = self:_atCounter()
	local tell = customer and self.engine.evidence and self.engine.evidence[customer]
	if not self.judges or not tell or not self:_item("Register", "Decide").Visible then
		return false
	end
	self:_press(self:_item("Register", "Report"))
	local report = self.player.PlayerGui:FindFirstChild("Report")
	if report.Enabled then
		self:_press(self:_item("Report", `Rule{RULES[tell]}`))
	end
	return true
end

function Bot:_customerWaiting(): boolean
	for _, model in self.engine.game:GetService("CollectionService"):GetTagged("Customer") do
		-- A walking customer with a patience bar is in the queue, unless they sit at the coffee counter or want a room.
		local isElsewhere = model:GetAttribute("Seat") ~= nil or isAtDesk(self.engine, model)
		if
			model:FindFirstChild("HumanoidRootPart")
			and model:GetAttribute("Patience")
			and not isElsewhere
		then
			return true
		end
	end
	return false
end

-- Serves one guest at the coffee counter, or reports them. Returns whether there was one.
function Bot:_pourCoffee(): boolean
	local seat = nil
	for _, other in self:_find("CoffeeSeat") do
		if other:GetAttribute("Wants") and not (seat and self:_isNearest(seat)) then
			seat = other
		end
	end
	if not seat then
		return false
	end
	local machine, behind = self:_find("CoffeeMachine")[1], roblox.Vector3.new(0, 0, -2.4)
	for _, model in tagged(self.engine, "Customer") do
		local root = model:FindFirstChild("HumanoidRootPart")
		local tell = self.judges and self.engine.evidence and self.engine.evidence[model]
		if
			tell
			and root
			and model:GetAttribute("Seat")
			and math.abs(root.Position.X - seat.Position.X) < 1
		then
			self:_goTo(seat, behind)
			if root:FindFirstChild("ProximityPrompt") then
				self:_prompt(root)
				if self.player.PlayerGui:FindFirstChild("Report").Enabled then
					self:_press(self:_item("Report", `Rule{RULES[tell]}`))
				end
			end
			return true
		end
	end
	local wants = seat:GetAttribute("Wants")
	local function has(name: string): boolean
		return (self.player:GetAttribute("Tray") or ""):find(name) ~= nil
	end
	if wants:find("Cup") and not has("Cup") then
		self:_goTo(machine, behind)
		if machine:GetAttribute("Cups") == 0 and not machine:GetAttribute("Brewing") then
			self:_prompt(machine)
		end
		for _ = 1, 60 do
			if machine:GetAttribute("Cups") ~= 0 or self:_isInDanger() then
				break
			end
			coroutine.yield(0.5)
		end
		if machine:GetAttribute("Cups") == 0 then
			return true
		end
		self:_prompt(machine)
	end
	if wants:find("Pie") and not has("Pie") then
		local pie = self:_find("PieStand")[1]
		self:_goTo(pie, behind)
		self:_prompt(pie)
	end
	self:_goTo(seat, behind)
	if seat:GetAttribute("Wants") then
		self:_prompt(seat)
	end
	return true
end

-- Walks up to one that breaks a rule and says which. Returns whether this one does, as far as anybody saw.
function Bot:_reportWalker(model, part, offset): boolean
	local tell = self.judges and self.engine.evidence and self.engine.evidence[model]
	if not tell then
		return false
	end
	self:_goTo(part, offset)
	local root = model:FindFirstChild("HumanoidRootPart")
	if root and root:FindFirstChild("ProximityPrompt") then
		self:_prompt(root)
		if self.player.PlayerGui:FindFirstChild("Report").Enabled then
			self:_press(self:_item("Report", `Rule{RULES[tell]}`))
		end
	end
	return true
end

-- Brings clean linen to a room that needs it: first to one whose guest asked. Returns whether there was one.
function Bot:_bringLinen(onlyCalls: boolean): boolean
	local room = nil
	for _, other in self:_find("MotelRoom") do
		if other:GetAttribute("Needs") then
			if other:GetAttribute("State") == "Taken" then
				room = other
			elseif not onlyCalls then
				room = room or other
			end
		end
	end
	if not room then
		return false
	end
	if not self.player:GetAttribute("Linen") then
		local cart = self:_find("LinenCart")[1]
		self:_goTo(cart, roblox.Vector3.new(0, 0, 2.2))
		self:_prompt(cart)
	end
	self:_goTo(room, roblox.Vector3.new(0, 0, 2.6))
	self:_prompt(room)
	return true
end

-- Gives the guest at the motel desk a key, or reports them. Returns whether there was one.
function Bot:_clerk(): boolean
	local desk, behind = self:_find("MotelDesk")[1], roblox.Vector3.new(0, 0, -2.4)
	local wish = desk:GetAttribute("Wants")
	if not wish then
		return false
	end
	for _, model in tagged(self.engine, "Customer") do
		if isAtDesk(self.engine, model) and self:_reportWalker(model, desk, behind) then
			return true
		end
	end
	if not self.player:GetAttribute("Key") then
		local hook = nil
		for _, other in self:_find("MotelKey") do
			local fits = wish == 0 or other:GetAttribute("Room") == wish
			hook = if fits and other:GetAttribute("State") == "Ready" then other else hook
		end
		if not hook then
			return self:_bringLinen(false)
		end
		self:_goTo(hook, roblox.Vector3.new(0, 0, 2.4))
		self:_prompt(hook)
	end
	self:_goTo(desk, behind)
	self:_prompt(desk)
	return true
end

-- Looks at a broken car, gets the part and fits it. Returns whether there was one for this bot.
function Bot:_repair(): boolean
	local work = tagged(self.engine, "Repair")[1]
	if not work or not self:_isNearest(work) and not self.player:GetAttribute("Part") then
		return false
	end
	local beside = roblox.Vector3.new(0, 0, -4)
	if not work:GetAttribute("Wants") then
		self:_goTo(work, beside)
		if not work.Parent then
			return true -- it has given up and gone meanwhile
		end
		self:_prompt(work)
	end
	local needs = work.Parent and work:GetAttribute("Wants")
	if needs and self.player:GetAttribute("Part") ~= needs then
		for _, bench in self:_find("PartsBench") do
			if bench:GetAttribute("Part") == needs then
				self:_goTo(bench, roblox.Vector3.new(0, 0, 3))
				self:_prompt(bench)
			end
		end
	end
	if work.Parent and needs then
		self:_goTo(work, beside)
		if work.Parent then
			self:_prompt(work)
		end
	end
	return true
end

function Bot:_serve()
	local register = self:_find("Register")[1]
	self:_goTo(register, roblox.Vector3.new(4, 0, 0))
	self:_prompt(register)
	local gui = self.player.PlayerGui:FindFirstChild("Register")
	local idle = 0
	while gui.Enabled and idle < 6 and not self:_isInDanger() do
		if self:_report() then
			coroutine.yield(0.5)
			continue
		end
		local buttons = {}
		for _, child in self:_item("Register", "Buttons"):GetChildren() do
			if child:IsA("TextButton") and child.Visible then
				table.insert(buttons, child)
			end
		end
		table.sort(buttons, function(a, b)
			return a.Name < b.Name
		end)
		local title = self:_item("Register", "Title").Text
		if title:find("scan") then
			idle = 0
			for _, button in buttons do
				if button.Visible and button.Interactable then
					self:_press(button)
				end
			end
		elseif title:find("change") then
			idle = 0
			local change = cents(title) - cents(self:_item("Register", "Total").Text)
			for _, button in buttons do
				local isRight = cents(button.Text) == change
				if self.mistakes > 0 and not isRight then
					self.mistakes -= 1
					self:_press(button)
					break
				elseif self.mistakes == 0 and isRight then
					self:_press(button)
					break
				end
			end
		elseif title:find("card") then
			idle = 0
			self:_press(buttons[1])
		else
			-- Nobody at the counter: wait a moment in case someone is walking up.
			idle += 1
			coroutine.yield(0.5)
			if not self:_customerWaiting() then
				break
			end
		end
	end
	if gui.Enabled then
		self:_press(self:_item("Register", "Leave"))
	end
end

function Bot:_restock(threshold: number): boolean
	local low = {}
	for _, shelf in self:_find("Shelf") do
		if shelf:GetAttribute("Stock") <= threshold then
			table.insert(low, shelf)
		end
	end
	if #low == 0 then
		return false
	end
	if not self.player:GetAttribute("BoxCount") then
		local crate = self:_find("SupplyCrate")[1]
		self:_goTo(crate, roblox.Vector3.new(0, 0, 4))
		self:_prompt(crate)
	end
	local shelf = low[1]
	self:_goTo(shelf, roblox.Vector3.new(if shelf:GetAttribute("Facing") == "West" then -3 else 3.5, 0, 0))
	self:_prompt(shelf)
	return true
end

function Bot:_work()
	if
		not self.player.Character
		or self.engine.game:GetService("ReplicatedStorage").GameState:GetAttribute("State") ~= "Shift"
	then
		return
	end
	if self.careful and self:_surviveNight() then
		return
	end
	if self.jobs.fuel then
		for _, pump in self:_find("FuelPump") do
			local phase = pump:GetAttribute("FuelPhase")
			local isTrap = self.careful and self:_isDark(pump)
			if pump.ProximityPrompt.Enabled and (phase == "Waiting" or phase == "Payment") and not isTrap then
				self:_goTo(pump, roblox.Vector3.new(0, 0, -5))
				self:_prompt(pump)
				return
			end
		end
	end
	if self.jobs.repair and self:_repair() then
		return
	end
	if self.jobs.stock and self:_restock(0) then
		return
	end
	-- Somebody who waits at the coffee counter, unless this one is needed more at the register.
	local isQueue = self.jobs.register and self:_customerWaiting()
	if self.jobs.coffee and (not isQueue or self.engine.time % 2 < 1) and self:_pourCoffee() then
		return
	end
	if self.jobs.motel and (not isQueue or self.engine.time % 3 < 1) then
		if self:_clerk() or self:_bringLinen(true) then
			return
		end
	end
	if isQueue then
		self:_serve()
		return
	end
	if self.jobs.motel and self:_bringLinen(false) then
		return
	end
	if self.jobs.stock and self:_restock(3) then
		return
	end
	if self.jobs.cameras then
		self:_watchCameras()
	end
end

-- Every line of the results screen: the station first, then the crew.
-- Everything the results say, one line for each row.
function Bot.results(player): { string }
	local gui = player.PlayerGui:FindFirstChild("Results")
	local lines = { `Grade {gui:FindFirstChild("Grade", true).Text}` }
	local columns = gui:FindFirstChild("Columns", true)
	for _, name in { "You", "Station", "Crew" } do
		for _, row in columns:FindFirstChild(name):GetChildren() do
			if row:IsA("TextLabel") then
				table.insert(lines, row.Text)
			elseif row.Name == "Fact" then
				table.insert(lines, `{row.Text.Text} {row.Value.Text}`)
			elseif row.Name == "Worker" then
				table.insert(
					lines,
					`{row.PlayerName.Text}  {row.Hours.Text}  {row.Pay.Text}  {row.Title.Text}`
				)
			end
		end
	end
	return lines
end

-- Runs several bots side by side for a while.
function Bot.run(engine, bots, seconds: number, untilDone: (() -> boolean)?)
	local finish = engine.time + seconds
	while engine.time < finish and not (untilDone and untilDone()) do
		engine:run(0.1)
		Bot.observe(engine)
		for _, bot in bots do
			if engine.time >= bot.busyUntil then
				local ok, delay = coroutine.resume(bot._thread)
				assert(ok, `Bot failed: {delay}\n{debug.traceback(bot._thread)}`)
				bot.busyUntil = engine.time + delay
			end
		end
	end
end

return Bot
