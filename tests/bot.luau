--[[
	A simulated player who works the station through the same buttons and prompts a person uses.
	It walks at normal speed, does one thing at a time, and takes human-like pauses.
]]
local roblox = require("@lune/roblox")

local Bot = {}
Bot.__index = Bot

local WALK_SPEED = 14
local DETOUR = 1.3 -- real routes are longer than straight lines

function Bot.new(engine, player, options)
	local self = setmetatable({
		engine = engine,
		player = player,
		tapSeconds = 0.8,
		jobs = { register = true, fuel = true, stock = true },
		mistakes = 0, -- how many times to pick the wrong change on purpose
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
		coroutine.yield(distance / WALK_SPEED * DETOUR)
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

function Bot:_press(button)
	self.engine.signal(button, "Activated"):fire()
	coroutine.yield(self.tapSeconds)
end

local function cents(text: string): number
	local dollars, rest = text:match("%$(%d+)%.(%d%d)")
	return tonumber(dollars) * 100 + tonumber(rest)
end

function Bot:_customerWaiting(): boolean
	for _, model in self.engine.game:GetService("CollectionService"):GetTagged("Customer") do
		-- A walking customer with a patience bar is in the queue.
		if model:FindFirstChild("HumanoidRootPart") and model:GetAttribute("Patience") then
			return true
		end
	end
	return false
end

function Bot:_serve()
	local register = self:_find("Register")[1]
	self:_goTo(register, roblox.Vector3.new(4, 0, 0))
	self:_prompt(register)
	local gui = self.player.PlayerGui:FindFirstChild("Register")
	local panel = gui.Panel
	local idle = 0
	while gui.Enabled and idle < 6 do
		local buttons = {}
		for _, child in panel.Buttons:GetChildren() do
			if child:IsA("TextButton") then
				table.insert(buttons, child)
			end
		end
		table.sort(buttons, function(a, b)
			return a.Name < b.Name
		end)
		local title = panel.Title.Text
		if title:find("scan") then
			idle = 0
			for _, button in buttons do
				if button.Parent then
					self:_press(button)
				end
			end
		elseif title:find("change") then
			idle = 0
			local change = cents(title) - cents(panel.Total.Text)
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
		self:_press(panel.Leave)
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
	if self.jobs.fuel then
		for _, pump in self:_find("FuelPump") do
			local phase = pump:GetAttribute("FuelPhase")
			if phase == "Waiting" or phase == "Payment" then
				self:_goTo(pump, roblox.Vector3.new(0, 0, -5))
				self:_prompt(pump)
				return
			end
		end
	end
	if self.jobs.stock and self:_restock(0) then
		return
	end
	if self.jobs.register and self:_customerWaiting() then
		self:_serve()
		return
	end
	if self.jobs.stock then
		self:_restock(3)
	end
end

-- Runs several bots side by side for a while.
function Bot.run(engine, bots, seconds: number, untilDone: (() -> boolean)?)
	local finish = engine.time + seconds
	while engine.time < finish and not (untilDone and untilDone()) do
		engine:run(0.1)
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
