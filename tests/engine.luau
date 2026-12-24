--[[
	A small stand-in for the Roblox engine, used to run the real scripts from a built place file.

	What it does: instances with real class/property checking, attributes, tags, deferred events,
	the task scheduler on a virtual clock, remotes, tweens, and players with simple characters.
	What it does NOT do: physics, rendering, real networking, streaming, or separate client/server worlds.
	Passing here means the logic runs. It does not mean the game looks, moves or performs well.
]]
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")

local db = roblox.getReflectionDatabase()
local Engine = {}
Engine.__index = Engine

local EVENTS = {
	Instance = { "ChildAdded", "ChildRemoved", "Destroying" },
	ProximityPrompt = { "Triggered" },
	RemoteEvent = { "OnServerEvent", "OnClientEvent" },
	Humanoid = { "Died" },
	Players = { "PlayerAdded", "PlayerRemoving" },
	Player = { "CharacterAdded" },
	GuiButton = { "Activated" },
	TweenBase = { "Completed" },
}

-- Defaults missing from the class data.
local DEFAULTS = {
	["Humanoid.Health"] = 100,
	["Humanoid.MaxHealth"] = 100,
	["Humanoid.Sit"] = false,
	["Camera.ViewportSize"] = roblox.Vector2.new(1280, 720),
}

local propertyCache = {}
local function findProperty(className: string, key: string)
	local cacheKey = className .. "." .. key
	if propertyCache[cacheKey] == nil then
		local found = false
		local class = db:GetClass(className)
		while class do
			local property = class.Properties[key]
			if property then
				found = property
				break
			end
			class = class.Superclass and db:GetClass(class.Superclass)
		end
		propertyCache[cacheKey] = found
	end
	return propertyCache[cacheKey] or nil
end

local function isA(className: string, ancestor: string): boolean
	local class = db:GetClass(className)
	while class do
		if class.Name == ancestor then
			return true
		end
		class = class.Superclass and db:GetClass(class.Superclass)
	end
	return false
end

function Engine.new(placePath: string)
	local self = setmetatable({
		time = 1000,
		studio = false,
		errors = {},
		warnings = {},
		owner = nil, -- the player whose client code is running, or nil for the server
		_queue = {},
		_sequence = 0,
		_owners = {},
		_modules = {},
		_signals = 0,
	}, Engine)
	self:_buildInstanceApi()
	self:_buildGlobals()
	self:_loadPlace(placePath)
	return self
end

---------------------------------------------------------------- scheduler

function Engine:_push(delay: number, thread, ...)
	self._sequence += 1
	table.insert(self._queue, {
		at = self.time + delay,
		sequence = self._sequence,
		thread = thread,
		args = table.pack(...),
	})
end

function Engine:_resume(thread, ...)
	local previous = self.owner
	self.owner = self._owners[thread]
	local ok, message = coroutine.resume(thread, ...)
	self.owner = previous
	if not ok then
		table.insert(self.errors, tostring(message) .. "\n" .. debug.traceback(thread))
	end
end

function Engine:_thread(fn, owner)
	local thread = coroutine.create(fn)
	self._owners[thread] = owner
	return thread
end

-- Advances the virtual clock, running everything that falls due.
function Engine:run(seconds: number)
	local deadline = self.time + seconds
	while true do
		local best = nil
		for i, item in self._queue do
			local other = best and self._queue[best]
			if not other or item.at < other.at or item.at == other.at and item.sequence < other.sequence then
				best = i
			end
		end
		local item = best and self._queue[best]
		if not item or item.at > deadline then
			break
		end
		table.remove(self._queue, best)
		self.time = math.max(self.time, item.at)
		if coroutine.status(item.thread) == "suspended" then
			self:_resume(item.thread, table.unpack(item.args, 1, item.args.n))
		end
	end
	self.time = deadline
	assert(#self.errors == 0, "Script error:\n" .. table.concat(self.errors, "\n"))
end

function Engine:pendingThreads(): number
	return #self._queue
end

---------------------------------------------------------------- signals

local Connection = {}
Connection.__index = Connection
function Connection:Disconnect()
	if self.Connected then
		self.Connected = false
		self._signal.connections[self] = nil
		self._signal.engine._signals -= 1
	end
end

local Signal = {}
Signal.__index = Signal

local function newSignal(engine)
	return setmetatable({ engine = engine, connections = {} }, Signal)
end

function Signal:Connect(fn)
	assert(type(fn) == "function", "Connect needs a function")
	local connection =
		setmetatable({ Connected = true, _signal = self, _fn = fn, _owner = self.engine.owner }, Connection)
	self.connections[connection] = true
	self.engine._signals += 1
	return connection
end

function Signal:Once(fn)
	local connection
	connection = self:Connect(function(...)
		connection:Disconnect()
		fn(...)
	end)
	return connection
end

-- Handlers run later in the same moment, like Roblox's deferred signals.
function Signal:fire(filter, ...)
	for connection in self.connections do
		if not filter or filter(connection._owner) then
			local thread = self.engine:_thread(function(...)
				if connection.Connected then
					connection._fn(...)
				end
			end, connection._owner)
			self.engine:_push(0, thread, ...)
		end
	end
end

---------------------------------------------------------------- instances

local function deepCopy(value)
	if type(value) ~= "table" or getmetatable(value) then
		return value
	end
	local copy = {}
	for k, v in value do
		copy[k] = deepCopy(v)
	end
	return copy
end

function Engine:_buildInstanceApi()
	local engine = self
	local Methods = {}
	local meta = {}
	self._data = {}
	local dataOf = self._data

	local function signal(instance, name)
		local signals = dataOf[instance].signals
		signals[name] = signals[name] or newSignal(engine)
		return signals[name]
	end
	self.signal = signal

	local function create(className: string, real)
		assert(db:GetClass(className), `Unknown class {className}`)
		local instance = setmetatable({}, meta)
		dataOf[instance] = {
			class = className,
			real = real or roblox.Instance.new(className),
			values = {},
			children = {},
			parent = nil,
			attributes = {},
			tags = {},
			signals = {},
			destroyed = false,
		}
		return instance
	end
	self.create = create

	local function setParent(instance, parent)
		local data = dataOf[instance]
		assert(not data.destroyed or parent == nil, "The Parent property is locked: instance was destroyed")
		if data.parent == parent then
			return
		end
		if data.parent then
			local siblings = dataOf[data.parent].children
			table.remove(siblings, table.find(siblings, instance))
			signal(data.parent, "ChildRemoved"):fire(nil, instance)
		end
		data.parent = parent
		if parent then
			table.insert(dataOf[parent].children, instance)
			signal(parent, "ChildAdded"):fire(nil, instance)
		end
	end

	local function hasEvent(className: string, key: string): boolean
		for class, names in EVENTS do
			if table.find(names, key) and isA(className, class) then
				return true
			end
		end
		return false
	end

	function meta.__index(instance, key)
		local data = dataOf[instance]
		if key == "Parent" then
			return data.parent
		elseif key == "ClassName" then
			return data.class
		elseif key == "Position" and isA(data.class, "BasePart") then
			return instance.CFrame.Position
		elseif key == "LocalPlayer" and data.class == "Players" then
			return engine.owner
		end
		if data.values[key] ~= nil then
			return data.values[key]
		end
		for class, methods in Methods do
			if methods[key] and isA(data.class, class) then
				return methods[key]
			end
		end
		if hasEvent(data.class, key) then
			return signal(instance, key)
		end
		local property = findProperty(data.class, key)
		if property then
			if key ~= "Name" and instance:FindFirstChild(key) then
				error(`{instance:GetFullName()} has a child named {key}, which is also a property`, 2)
			end
			local default = DEFAULTS[data.class .. "." .. key]
			if default ~= nil then
				return default
			end
			if property.Datatype == "Ref" then
				return nil
			end
			return data.real[key]
		end
		local child = instance:FindFirstChild(key)
		if child then
			return child
		end
		error(`{key} is not a valid member of {data.class} "{instance:GetFullName()}"`, 2)
	end

	function meta.__newindex(instance, key, value)
		local data = dataOf[instance]
		if key == "Parent" then
			setParent(instance, value)
			return
		end
		local property = findProperty(data.class, key)
		if not property then
			error(`{key} is not a valid member of {data.class}`, 2)
		end
		if property.Datatype == "Ref" then
			assert(value == nil or dataOf[value], `{key} must be an Instance`)
		else
			data.real[key] = value -- checks the type
		end
		local before = data.values[key]
		data.values[key] = value
		if before ~= value then
			if data.signals["Property:" .. key] then
				data.signals["Property:" .. key]:fire()
			end
			if data.class == "Humanoid" and key == "Health" and value <= 0 and before ~= 0 then
				signal(instance, "Died"):fire()
			end
		end
	end

	function meta.__tostring(instance)
		return instance.Name
	end

	Methods.Instance = {
		GetChildren = function(self)
			return table.clone(dataOf[self].children)
		end,
		GetDescendants = function(self)
			local found = {}
			local function visit(node)
				for _, child in dataOf[node].children do
					table.insert(found, child)
					visit(child)
				end
			end
			visit(self)
			return found
		end,
		FindFirstChild = function(self, name)
			for _, child in dataOf[self].children do
				if child.Name == name then
					return child
				end
			end
			return nil
		end,
		FindFirstChildOfClass = function(self, className)
			for _, child in dataOf[self].children do
				if child.ClassName == className then
					return child
				end
			end
			return nil
		end,
		WaitForChild = function(self, name)
			local waited = 0
			while true do
				local child = self:FindFirstChild(name)
				if child then
					return child
				end
				assert(waited < 10, `Infinite yield waiting for {self:GetFullName()}.{name}`)
				waited += engine.globals.task.wait(0.05)
			end
		end,
		IsA = function(self, className)
			return isA(dataOf[self].class, className)
		end,
		GetFullName = function(self)
			local data = dataOf[self]
			return if data.parent and data.parent ~= engine.game
				then `{data.parent:GetFullName()}.{self.Name}`
				else self.Name
		end,
		Destroy = function(self)
			setParent(self, nil)
			dataOf[self].destroyed = true
			for _, s in dataOf[self].signals do
				for connection in s.connections do
					connection:Disconnect()
				end
			end
			for _, child in self:GetChildren() do
				child:Destroy()
			end
		end,
		GetAttribute = function(self, name)
			return dataOf[self].attributes[name]
		end,
		SetAttribute = function(self, name, value)
			assert(type(value) ~= "table" or typeof(value) ~= "table", "Attributes cannot hold tables")
			local data = dataOf[self]
			if data.attributes[name] ~= value then
				data.attributes[name] = value
				if data.signals["Attribute:" .. name] then
					data.signals["Attribute:" .. name]:fire()
				end
			end
		end,
		GetAttributeChangedSignal = function(self, name)
			return signal(self, "Attribute:" .. name)
		end,
		GetPropertyChangedSignal = function(self, name)
			assert(findProperty(dataOf[self].class, name), `{name} is not a property`)
			return signal(self, "Property:" .. name)
		end,
		HasTag = function(self, tag)
			return dataOf[self].tags[tag] == true
		end,
	}
	Methods.Model = {
		PivotTo = function(self, cframe)
			local root = self:FindFirstChild("HumanoidRootPart")
			assert(root, "This stand-in can only pivot characters")
			root.CFrame = cframe
		end,
	}
	Methods.DataModel = {
		GetService = function(self, name)
			local service = self:FindFirstChild(name)
			if not service then
				service = create(name)
				service.Name = name
				service.Parent = self
			end
			return service
		end,
	}
	Methods.Workspace = {
		GetServerTimeNow = function()
			return engine.time + 1.7e9
		end,
	}
	Methods.RunService = {
		IsServer = function()
			return engine.owner == nil
		end,
		IsStudio = function()
			return engine.studio
		end,
	}
	Methods.Players = {
		GetPlayers = function(self)
			return self:GetChildren()
		end,
	}
	Methods.CollectionService = {
		GetTagged = function(_, tag)
			local found = {}
			for _, instance in engine.game:GetDescendants() do
				if instance:HasTag(tag) then
					table.insert(found, instance)
				end
			end
			return found
		end,
		GetInstanceAddedSignal = function(self, tag)
			return signal(self, "Added:" .. tag)
		end,
		GetInstanceRemovedSignal = function(self, tag)
			return signal(self, "Removed:" .. tag)
		end,
	}
	Methods.RemoteEvent = {
		FireServer = function(self, ...)
			assert(engine.owner, "FireServer can only be called from a client")
			signal(self, "OnServerEvent"):fire(nil, engine.owner, ...)
		end,
		FireAllClients = function(self, payload)
			assert(not engine.owner, "FireAllClients can only be called from the server")
			signal(self, "OnClientEvent"):fire(nil, deepCopy(payload))
		end,
	}
	Methods.Player = {
		LoadCharacterAsync = function(self)
			-- Worst case: the spawn point is chosen before a slow load, so later changes to it are missed.
			local spawnLocation = assert(self.RespawnLocation, "No RespawnLocation set")
			engine.globals.task.wait(0.2)
			if not self.Parent then
				error("Player has left")
			end
			if self.Character then
				self.Character:Destroy()
			end
			local character = create("Model")
			character.Name = self.Name
			local root = create("Part")
			root.Name = "HumanoidRootPart"
			root.CFrame = spawnLocation.CFrame + roblox.Vector3.new(0, 3, 0)
			root.Parent = character
			local humanoid = create("Humanoid")
			humanoid.Parent = character
			character.Parent = engine.workspace
			self.Character = character
			signal(self, "CharacterAdded"):fire(nil, character)
		end,
	}
	Methods.TweenService = {
		Create = function(_, target, info, goals)
			local tween = create("Tween")
			for key in goals do
				assert(findProperty(target.ClassName, key), `Cannot tween {target.ClassName}.{key}`)
			end
			dataOf[tween].play = { target = target, info = info, goals = goals, run = 0 }
			return tween
		end,
	}
	Methods.TweenBase = {
		Play = function(self)
			local play = dataOf[self].play
			play.run += 1
			local run = play.run
			engine.globals.task.delay(play.info.Time, function()
				if play.run == run then
					for key, value in play.goals do
						play.target[key] = value
					end
					signal(self, "Completed"):fire(nil, roblox.Enum.PlaybackState.Completed)
				end
			end)
		end,
		Cancel = function(self)
			dataOf[self].play.run += 1
			signal(self, "Completed"):fire(nil, roblox.Enum.PlaybackState.Cancelled)
		end,
	}
end

---------------------------------------------------------------- script globals

function Engine:_buildGlobals()
	local engine = self
	local function start(fnOrThread, owner)
		return if type(fnOrThread) == "thread" then fnOrThread else engine:_thread(fnOrThread, owner)
	end
	local taskLibrary = {
		wait = function(seconds)
			local began = engine.time
			engine:_push(math.max(seconds or 0, 1 / 60), coroutine.running())
			coroutine.yield()
			return engine.time - began
		end,
		spawn = function(fn, ...)
			local thread = start(fn, engine.owner)
			engine:_resume(thread, ...)
			return thread
		end,
		defer = function(fn, ...)
			local thread = start(fn, engine.owner)
			engine:_push(0, thread, ...)
			return thread
		end,
		delay = function(seconds, fn, ...)
			local thread = start(fn, engine.owner)
			engine:_push(math.max(seconds, 1 / 60), thread, ...)
			return thread
		end,
		cancel = function(thread)
			for i, item in engine._queue do
				if item.thread == thread then
					table.remove(engine._queue, i)
					break
				end
			end
			coroutine.close(thread)
		end,
	}
	self.globals = {
		task = taskLibrary,
		os = {
			clock = function()
				return engine.time
			end,
			time = function()
				return math.floor(engine.time)
			end,
		},
		typeof = function(value)
			if type(value) == "table" then
				if engine._data[value] then
					return "Instance"
				elseif getmetatable(value) == Connection then
					return "RBXScriptConnection"
				end
			end
			return typeof(value)
		end,
		print = function() end,
		warn = function(...)
			table.insert(engine.warnings, table.concat({ ... }, " "))
		end,
		Instance = { new = self.create },
		TweenInfo = {
			new = function(time)
				return { Time = time }
			end,
		},
	}
	for _, name in
		{
			"CFrame",
			"Color3",
			"Enum",
			"Font",
			"UDim",
			"UDim2",
			"Vector2",
			"Vector3",
		}
	do
		self.globals[name] = roblox[name]
	end
end

---------------------------------------------------------------- loading and running scripts

function Engine:_loadPlace(path: string)
	local function convert(real, parent)
		local instance = self.create(real.ClassName, real)
		local data = self._data[instance]
		data.attributes = real:GetAttributes()
		for _, tag in real:GetTags() do
			data.tags[tag] = true
		end
		instance.Parent = parent
		for _, child in real:GetChildren() do
			convert(child, instance)
		end
		return instance
	end
	self.game = convert(roblox.deserializePlace(fs.readFile(path)), nil)
	self.workspace = self.game:GetService("Workspace")
	self.players = self.game:GetService("Players")
	local camera = self.create("Camera")
	camera.Parent = self.workspace
	self.workspace.CurrentCamera = camera
	self.globals.game = self.game
	self.globals.workspace = self.workspace
	self._queue = {}
end

function Engine:_load(scriptInstance)
	local environment = table.clone(self.globals)
	environment.script = scriptInstance
	environment.require = function(target)
		if type(target) == "string" then
			target = self:_resolve(scriptInstance, target)
		end
		return self:require(target)
	end
	return luau.load(self._data[scriptInstance].real.Source, {
		debugName = scriptInstance:GetFullName(),
		environment = environment,
	})
end

-- Roblox's require-by-string rules for "./" and "../".
function Engine:_resolve(from, path: string)
	local node = from.Parent
	for part in path:gmatch("[^/]+") do
		if part == ".." then
			node = node.Parent
		elseif part ~= "." then
			node = assert(node:FindFirstChild(part), `Cannot resolve "{path}" from {from:GetFullName()}`)
		end
	end
	return node
end

-- Each client and the server get their own copy of every module, as in Roblox.
function Engine:require(module)
	assert(module.ClassName == "ModuleScript", `Cannot require a {module.ClassName}`)
	local owner = self.owner or "server"
	self._modules[owner] = self._modules[owner] or {}
	local cache = self._modules[owner]
	assert(cache[module] ~= "loading", `Circular require of {module:GetFullName()}`)
	if cache[module] == nil then
		cache[module] = "loading"
		cache[module] = self:_load(module)()
	end
	return cache[module]
end

function Engine:startServer()
	for _, instance in self.game:GetService("ServerScriptService"):GetDescendants() do
		if instance.ClassName == "Script" then
			self:_resume(self:_thread(self:_load(instance), nil))
		end
	end
	self:run(0)
end

function Engine:join(name: string, userId: number)
	local player = self.create("Player")
	player.Name = name
	player.DisplayName = name
	self._data[player].values.UserId = userId
	local gui = self.create("PlayerGui")
	gui.Name = "PlayerGui"
	gui.Parent = player
	player.Parent = self.players
	self.signal(self.players, "PlayerAdded"):fire(function(owner)
		return owner ~= player
	end, player)
	-- Client scripts start from StarterPlayerScripts.
	for _, instance in self.game:GetService("StarterPlayer"):GetDescendants() do
		if instance.ClassName == "LocalScript" then
			self:_resume(self:_thread(self:_load(instance), player))
		end
	end
	self:run(0.5)
	return player
end

function Engine:leave(player)
	self.signal(self.players, "PlayerRemoving"):fire(nil, player)
	self:run(0)
	if player.Character then
		player.Character:Destroy()
	end
	player.Parent = nil
	-- Its client stops running.
	for i = #self._queue, 1, -1 do
		if self._owners[self._queue[i].thread] == player then
			table.remove(self._queue, i)
		end
	end
	for _, instance in self.game:GetDescendants() do
		for _, signal in self._data[instance].signals do
			for connection in signal.connections do
				if connection._owner == player then
					connection:Disconnect()
				end
			end
		end
	end
end

-- Runs a function as if that player's client had called it.
function Engine:asClient(player, fn)
	self:_resume(self:_thread(fn, player))
	self:run(0.3)
end

function Engine:kill(player)
	player.Character:FindFirstChildOfClass("Humanoid").Health = 0
	self:run(0)
end

return Engine
