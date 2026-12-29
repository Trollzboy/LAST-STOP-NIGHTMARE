--[[
	A small stand-in for the Roblox engine, used to run the real scripts from a built place file.

	What it does: instances with real class/property checking, attributes, tags, deferred events,
	the task scheduler on a virtual clock, remotes, tweens, raycasts against blocks, and characters that
	walk in straight lines.
	What it does NOT do: physics, rendering, real networking, streaming, or separate client/server worlds.
	Passing here means the logic runs. It does not mean the game looks, moves or performs well.
]]
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")

local serde = require("@lune/serde")
local Layout = require("./layout")

local db = roblox.getReflectionDatabase()
local Engine = {}
Engine.__index = Engine

local EVENTS = {
	Instance = { "ChildAdded", "ChildRemoved", "DescendantAdded", "Destroying" },
	RunService = { "RenderStepped", "PreSimulation" },
	UserInputService = { "JumpRequest", "InputBegan", "InputEnded", "TouchTap", "WindowFocusReleased" },
	ProximityPrompt = { "Triggered", "PromptHidden", "PromptButtonHoldBegan", "PromptButtonHoldEnded" },
	ProximityPromptService = {
		"PromptShown",
		"PromptTriggered",
		"PromptButtonHoldBegan",
		"PromptButtonHoldEnded",
	},
	RemoteEvent = { "OnServerEvent", "OnClientEvent" },
	Humanoid = { "Died" },
	Players = { "PlayerAdded", "PlayerRemoving" },
	ScriptContext = { "Error" },
	Player = { "CharacterAdded" },
	GuiButton = { "Activated" },
	GuiObject = { "InputBegan", "InputEnded" },
	TweenBase = { "Completed" },
	Sound = { "Ended" },
	AudioTextToSpeech = { "Ended" },
	DataModel = { "Loaded" },
}

-- Defaults missing from the class data.
local DEFAULTS = {
	["Humanoid.Health"] = 100,
	["Humanoid.MaxHealth"] = 100,
	["Humanoid.Sit"] = false,
	["Humanoid.WalkSpeed"] = 16,
	["AnimationTrack.IsPlaying"] = false,
	["GuiService.ReducedMotionEnabled"] = false,
	["GuiService.TouchControlsEnabled"] = true,
	["ContentProvider.RequestQueueSize"] = 0,
	["UserInputService.TouchEnabled"] = false,
	["UserInputService.KeyboardEnabled"] = true,
	["Camera.FieldOfView"] = 70,
	["Humanoid.AutoRotate"] = true,
	["Humanoid.MoveDirection"] = roblox.Vector3.zero,
	["Humanoid.FloorMaterial"] = roblox.Enum.Material.Plastic,
	["Motor6D.Transform"] = roblox.CFrame.identity,
	["AnimationConstraint.Transform"] = roblox.CFrame.identity,
	["Part.AssemblyLinearVelocity"] = roblox.Vector3.zero,
	["MeshPart.AssemblyLinearVelocity"] = roblox.Vector3.zero,
	["ProximityPromptService.Enabled"] = true,
	["Camera.CameraType"] = roblox.Enum.CameraType.Custom,
	["Camera.ViewportSize"] = roblox.Vector2.new(1280, 720),
	["GuiService.PreferredTransparency"] = 1,
	["UserInputService.PreferredInput"] = roblox.Enum.PreferredInput.KeyboardAndMouse,
	["TextButton.GuiState"] = roblox.Enum.GuiState.Idle,
	["ScreenGui.ScreenInsets"] = roblox.Enum.ScreenInsets.CoreUISafeInsets,
	["ScreenGui.IgnoreGuiInset"] = false,
	["Sound.IsPlaying"] = false,
	["Sound.TimeLength"] = 0,
	["Sound.TimePosition"] = 0,
	["AudioTextToSpeech.IsPlaying"] = false,
	["AudioTextToSpeech.IsLoaded"] = false,
	["AudioTextToSpeech.TimeLength"] = 0,
	["AudioTextToSpeech.TimePosition"] = 0,
	["AudioTextToSpeech.PlaybackSpeed"] = 1,
	["AudioTextToSpeech.Volume"] = 1,
}

--[[
	What every client has for itself: its own camera, how it poses bodies, what it hides, where it draws a door or a
	carried box. A test that asks without being a client gets what the first player has; only a door is where the
	server has put it. What the server or a test sets counts for everybody, until a client changes it again.
]]
local OWN = {
	LocalTransparencyModifier = function()
		return true
	end,
	Transform = function()
		return true
	end,
	CFrame = function(data)
		return data.class == "Camera" or data.tags.Door ~= nil
	end,
	-- The weather is only on the screen: the server never sees wet ground.
	Color = function(data)
		return data.tags.Wet ~= nil
	end,
	Reflectance = function(data)
		return data.tags.Wet ~= nil
	end,
	Size = function(data)
		return data.tags.Puddle ~= nil
	end,
	CameraType = function()
		return true
	end,
	FieldOfView = function()
		return true
	end,
	C0 = function(data)
		return data.class == "Weld"
	end,
}
local CAMERA_PRIORITY = roblox.Enum.RenderPriority.Camera.Value

local guids = 0

function Engine.newCloud()
	return { values = {}, requests = 0, delay = 0.2, failures = 0, lost = 0, failure = nil }
end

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

local ancestorCache = {}
local function isA(className: string, ancestor: string): boolean
	local ancestors = ancestorCache[className]
	if not ancestors then
		ancestors = {}
		local class = db:GetClass(className)
		while class do
			ancestors[class.Name] = true
			class = class.Superclass and db:GetClass(class.Superclass)
		end
		ancestorCache[className] = ancestors
	end
	return ancestors[ancestor] == true
end

function Engine.new(placePath: string)
	local self = setmetatable({
		time = 1000,
		studio = false,
		isLoaded = true, -- what game:IsLoaded() tells a client
		hasDefaultLoading = true, -- Roblox's own loading screen, until a script takes it away
		coreGui = {}, -- [name] = whether a script left Roblox's own interface on
		insets = { top = 58, left = 0, right = 0, bottom = 0 }, -- pixels of the screen that are not free
		lag = 0, -- seconds a message between a client and the server takes, each way
		epoch = 0, -- added to os.time(), so that engines started at different moments can agree on the time
		cloud = Engine.newCloud(),
		_onClose = {},
		errors = {},
		warnings = {},
		owner = nil, -- the player whose client code is running, or nil for the server
		_queue = {},
		_sequence = 0,
		_owners = setmetatable({}, { __mode = "k" }) :: any, -- a thread that is gone is forgotten
		_modules = {},
		_clientMath = {}, -- [player] = its own math library
		_signals = 0,
		_walkers = {},
		_stepped = setmetatable({}, { __mode = "k" }), -- whether it was walking a frame ago
		_were = setmetatable({}, { __mode = "k" }), -- where each customer was a frame ago
		traffic = { attributes = {}, remotes = {} }, -- what the server sent to clients, counted by name
		slid = {}, -- how far each body has moved without its walk animation
		_tagged = {}, -- [tag] = set of instances in the game
		_serial = 0,
		_bound = {}, -- what clients run in every frame at a certain moment. See BindToRenderStep
		freeLook = false, -- set to true to let players look where they last looked, and not where their body faces
		walls = nil, -- set to a list of parts to record customers walking through them
		doorways = {}, -- doors with Outside and Inside, where a wall may be passed
		collisions = {},
		puffs = {}, -- every ParticleEmitter:Emit
		heard = {}, -- every sound that was started. See Methods.Sound
		soundSeconds = {}, -- [SoundId] = how long it is
		spoken = {}, -- every line that a voice said. See Methods.AudioTextToSpeech
		voices = { delay = 0.8, status = "Success", asked = {}, refused = 0 }, -- Roblox's service that makes them; dislikes: a text it never makes
		hasUploads = false, -- set to true to let the game know the ids of the uploaded sounds
		early = 0, -- seconds that task.delay wakes up too soon, as real timers may
		frame = 0.1, -- seconds between two frames
		animate = nil, -- a function that plays the avatars' own animations, called when Roblox would: after drawing
		draws = false, -- set to true to move the limbs of bodies as well, which takes time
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
		if self.game then
			local owner = self._owners[thread]
			local signal = self.signal(self.game:GetService("ScriptContext"), "Error")
			signal:fire(function(listener)
				return listener == owner
			end, tostring(message))
		end
	end
end

function Engine:_thread(fn, owner)
	local thread = coroutine.create(fn)
	self._owners[thread] = owner
	return thread
end

local STOPS_SHORT = 1.1 -- characters may stop this far from where they were sent
local MOVE_TIMEOUT = 8 -- Humanoid:MoveTo gives up after this long

--[[
	Roblox's own camera, in first person: at the head of the player's body. Like the real one it keeps no memory.
	With freeLook it reads where the camera looks from the camera itself, so whatever a script added to that and did
	not take away again adds up. Without, the player looks where the body faces, so that tests can turn it.
]]
function Engine:_follow()
	local camera = self.workspace and self.workspace.CurrentCamera
	local root = self.owner.Character and self.owner.Character:FindFirstChild("HumanoidRootPart")
	if not camera or not root or camera.CameraType ~= roblox.Enum.CameraType.Custom then
		return
	end
	local look = camera.CFrame.LookVector
	if not self.freeLook and math.abs(root.CFrame.UpVector.Y) > 0.9 then
		look = root.CFrame.LookVector
	end
	if math.abs(look.Y) > 0.999 then
		look = roblox.Vector3.new(0, 0, -1)
	end
	camera.CFrame = roblox.CFrame.lookAlong(root.CFrame.Position + roblox.Vector3.new(0, 1.5, 0), look)
end

-- What each client does while it draws a frame, in the order of their priority.
function Engine:_render()
	for _, player in self.players:GetPlayers() do
		local bound = {}
		for _, item in self._bound[player] or {} do
			table.insert(bound, item)
		end
		table.insert(bound, {
			priority = CAMERA_PRIORITY,
			fn = function()
				self:_follow()
			end,
		})
		table.sort(bound, function(a, b)
			return a.priority < b.priority
		end)
		for _, item in bound do
			self:_resume(self:_thread(item.fn, player), self.frame)
		end
	end
end

-- Notes who moves without a step, and who goes through one of `walls`.
function Engine:_watch()
	local service = self.game and self.game:GetService("CollectionService")
	for _, model in if service then service:GetTagged("Customer") else {} do
		local root = model:FindFirstChild("HumanoidRootPart")
		if not root or not root:IsDescendantOf(self.workspace) then
			continue
		end
		local at = root.CFrame.Position
		local before = self._were[model] or at
		self._were[model] = at
		local step = ((at - before) * roblox.Vector3.new(1, 0, 1)).Magnitude
		-- What is drawn is a frame old, so the last bit of a way comes when the legs have just stopped.
		local isStepping = self:isStepping(model)
		local isWalking = isStepping or self._stepped[model]
		self._stepped[model] = isStepping
		if step > 0.001 and step < 4 and not isWalking then
			self.slid[model] = (self.slid[model] or 0) + step
		end
		-- They may go through the stool they climb, and through the door of a room.
		local isFree = model:GetAttribute("Perched")
		for _, door in self.doorways do
			local a, b = door:GetAttribute("Outside"), door:GetAttribute("Inside")
			isFree = isFree or math.abs(at.X - a.X) < 0.2 and at.Z < a.Z + 0.1 and at.Z > b.Z - 0.1
		end
		for _, wall in if self.walls and not isFree then self.walls else {} do
			local p = wall.CFrame:PointToObjectSpace(roblox.Vector3.new(at.X, 1.3, at.Z))
			local half = wall.Size / 2
			if math.abs(p.X) < half.X + 0.8 and math.abs(p.Z) < half.Z + 0.8 and math.abs(p.Y) < half.Y then
				self.collisions[wall:GetFullName()] = at
			end
		end
	end
end

-- Moves walking characters and fires the events of a frame.
function Engine:_frame()
	for humanoid, order in self._walkers do
		local model = humanoid.Parent
		local root = model and model:FindFirstChild("HumanoidRootPart")
		if not root or self.time - order.at > MOVE_TIMEOUT then
			self._walkers[humanoid] = nil
			continue
		end
		local from = root.CFrame.Position
		local gap = roblox.Vector3.new(order.target.X - from.X, 0, order.target.Z - from.Z)
		local reach = humanoid.WalkSpeed * self.frame
		local remaining = gap.Magnitude - STOPS_SHORT
		if remaining <= reach then
			self._walkers[humanoid] = nil
		end
		local step = if remaining <= 0 then roblox.Vector3.zero else gap.Unit * math.min(reach, remaining)
		if step.Magnitude > 0 and not self.frozen then
			model:PivotTo(root.CFrame + step)
		end
	end
	self:_watch()
	if self.game then
		self:_render()
	end
	for _, name in { "RenderStepped", "PreSimulation" } do
		if name == "PreSimulation" and self.animate then
			self.animate()
		end
		local event = self.game and self.signal(self.game:GetService("RunService"), name)
		if event and next(event.connections) and (name == "RenderStepped" or self.draws) then
			event:fire(nil, self.frame)
		end
	end
end

-- Advances the virtual clock, running everything that falls due.
function Engine:run(seconds: number)
	local finish = self.time + seconds
	while self.time < finish - 1e-9 do
		self:_runUntil(math.min(finish, self.time + self.frame))
		self:_frame()
	end
	self:_runUntil(finish)
	assert(#self.errors == 0, "Script error:\n" .. table.concat(self.errors, "\n"))
end

function Engine:_runUntil(deadline: number)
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
end

function Engine:_sent(kind: string, name: string, receivers: number)
	self.traffic[kind][name] = (self.traffic[kind][name] or 0) + receivers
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

function Signal:Wait()
	local thread = coroutine.running()
	self:Once(function(...)
		self.engine:_push(0, thread, ...)
	end)
	return coroutine.yield()
end

-- Handlers run later in the same moment, like Roblox's deferred signals.
function Signal:fire(filter, ...)
	for connection in self.connections do
		if not filter or filter(connection._owner) then
			local thread = self.engine:_thread(function(...)
				-- Destroying still reaches its listeners even though Destroy disconnects them.
				if connection.Connected or self.isFinal then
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
		engine._serial += 1
		dataOf[instance] = {
			serial = engine._serial,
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

	local function isInGame(node): boolean
		while node do
			if node == engine.game then
				return true
			end
			node = dataOf[node].parent
		end
		return false
	end
	local function fireTag(instance, tag: string, added: boolean)
		engine._tagged[tag] = engine._tagged[tag] or {}
		engine._tagged[tag][instance] = if added then true else nil
		if not engine.ready then
			return
		end
		local service = engine.game:GetService("CollectionService")
		signal(service, (if added then "Added:" else "Removed:") .. tag):fire(nil, instance)
	end

	--[[
		A part that hangs on another through a joint or a weld is where that puts it. It is worked out when
		someone asks, so moving a body only moves its root.
	]]
	local HANGS = { Motor6D = true, AnimationConstraint = true, Weld = true, WeldConstraint = true }
	local function hang(joint)
		local data = dataOf[joint]
		local first, second = data.values.Part0, data.values.Part1
		if first and second then
			if data.class == "WeldConstraint" then
				data.offset = first.CFrame:Inverse() * second.CFrame
			end
			dataOf[second].hang = joint
		end
	end
	local function placeOf(part)
		local joint = dataOf[part].hang
		local data = joint and dataOf[joint]
		if not data or data.destroyed or not data.values.Part0 then
			return nil
		end
		local from = data.values.Part0.CFrame
		if data.class == "WeldConstraint" then
			return from * data.offset
		end
		local turn = if data.class == "Weld" then nil else joint.Transform
		local at = from * joint.C0
		return (if turn then at * turn else at) * joint.C1:Inverse()
	end
	self.hang, self.placeOf = hang, placeOf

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
		local wasInGame = isInGame(data.parent)
		data.parent = parent
		if parent then
			table.insert(dataOf[parent].children, instance)
			signal(parent, "ChildAdded"):fire(nil, instance)
			local ancestor = parent
			while ancestor do
				local added = dataOf[ancestor].signals.DescendantAdded
				if added then
					added:fire(nil, instance)
				end
				ancestor = dataOf[ancestor].parent
			end
		end
		local nowInGame = isInGame(parent)
		if engine.game and wasInGame ~= nowInGame then
			local function visit(node)
				for tag in dataOf[node].tags do
					fireTag(node, tag, nowInGame)
				end
				for _, child in dataOf[node].children do
					visit(child)
				end
			end
			visit(instance)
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

	-- What a class member is, looked up once per class: a method, an event, a property or nothing.
	local memberCache = {}
	local function member(className: string, key: string)
		local members = memberCache[className]
		if not members then
			members = {}
			memberCache[className] = members
		end
		local found = members[key]
		if not found then
			found = { kind = "None" }
			for class, methods in Methods do
				if methods[key] and isA(className, class) then
					found = { kind = "Method", value = methods[key] }
				end
			end
			if found.kind == "None" then
				local property = findProperty(className, key)
				if hasEvent(className, key) then
					found = { kind = "Event" }
				elseif property then
					found = {
						kind = "Property",
						isRef = property.Datatype == "Ref",
						default = if key == "LocalTransparencyModifier"
							then 0
							else DEFAULTS[className .. "." .. key],
					}
				end
			end
			members[key] = found
		end
		return found
	end

	function meta.__index(instance, key)
		local data = dataOf[instance]
		if key == "Parent" then
			return data.parent
		elseif key == "CFrame" and data.hang then
			local place = placeOf(instance)
			if place then
				return place
			end
			data.hang = nil
		elseif key == "ClassName" then
			return data.class
		elseif key == "Position" and isA(data.class, "BasePart") then
			return instance.CFrame.Position
		elseif key == "LocalPlayer" and data.class == "Players" then
			return engine.owner
		elseif key == "AbsoluteSize" and data.class == "ScreenGui" then
			return engine:screenSize(instance)
		elseif (key == "AbsoluteSize" or key == "AbsolutePosition") and isA(data.class, "GuiObject") then
			local rect = engine:_rectOf(instance)
			return if key == "AbsoluteSize"
				then roblox.Vector2.new(rect.w, rect.h)
				else roblox.Vector2.new(rect.x, rect.y - engine.insets.top)
		end
		local value = data.values[key]
		if data.own and OWN[key] then
			local own = data.own[engine.owner or (if key == "CFrame" and data.tags.Door
				then "Server"
				else engine:_viewer())]
			if own and own[key] ~= nil then
				return own[key]
			end
		end
		if value ~= nil then
			return value
		end
		local found = member(data.class, key)
		if found.kind == "Method" then
			return found.value
		elseif found.kind == "Event" then
			return signal(instance, key)
		elseif found.kind == "Property" then
			if key ~= "Name" and instance:FindFirstChild(key) then
				error(`{instance:GetFullName()} has a child named {key}, which is also a property`, 2)
			end
			if found.default ~= nil then
				return found.default
			elseif found.isRef then
				return nil
			end
			value = data.real[key]
			data.values[key] = value
			return value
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
		if OWN[key] and OWN[key](data) then
			local owner = engine.owner
			if not owner then
				for _, own in data.own or {} do
					own[key] = nil
				end
			else
				data.own = data.own or setmetatable({}, { __mode = "k" })
				local own = data.own[owner] or {}
				data.own[owner] = own
				if own[key] ~= value and data.signals["Property:" .. key] then
					data.signals["Property:" .. key]:fire(function(other)
						return other == owner
					end)
				end
				own[key] = value
				return
			end
		end
		local before = data.values[key]
		data.values[key] = value
		if HANGS[data.class] and (key == "Part0" or key == "Part1") then
			hang(instance)
		elseif key == "CFrame" and data.hang then
			local joint = data.hang
			assert(joint.ClassName == "WeldConstraint", "This would move the whole body, not only this part")
			dataOf[joint].offset = joint.Part0.CFrame:Inverse() * value
		end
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
		FindFirstChildWhichIsA = function(self, className, isDeep)
			for _, child in if isDeep then self:GetDescendants() else dataOf[self].children do
				if child:IsA(className) then
					return child
				end
			end
			return nil
		end,
		FindFirstChild = function(self, name, isDeep)
			for _, child in dataOf[self].children do
				if (dataOf[child].values.Name or child.Name) == name then
					return child
				end
			end
			if isDeep then
				for _, child in dataOf[self].children do
					local found = child:FindFirstChild(name, true)
					if found then
						return found
					end
				end
			end
			return nil
		end,
		Clone = function(self)
			if dataOf[self].values.Archivable == false then
				return nil
			end
			local copies = {}
			local function copy(node)
				local data = dataOf[node]
				local clone = create(data.class)
				local target = dataOf[clone]
				copies[node] = clone
				for key, value in data.values do
					if
						not (HANGS[data.class] and (key == "Part0" or key == "Part1" or key == "Transform"))
					then
						if key == "CFrame" then
							target.values.CFrame = node.CFrame
						else
							clone[key] = value
						end
					end
				end
				target.attributes = table.clone(data.attributes)
				target.tags = table.clone(data.tags)
				for _, child in data.children do
					copy(child).Parent = clone
				end
				return clone
			end
			local root = copy(self)
			for original, clone in copies do
				local isJoint = HANGS[clone.ClassName]
				for key, value in dataOf[original].values do
					if type(value) == "table" and dataOf[value] then
						-- A copy of a joint holds the copies of its parts.
						dataOf[clone].values[key] = copies[value] or (if isJoint then nil else value)
					end
				end
				if isJoint and clone.Part0 and clone.Part1 then
					dataOf[clone].offset = dataOf[original].offset
					dataOf[clone.Part1].hang = clone
				end
			end
			return root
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
		IsDescendantOf = function(self, ancestor)
			local parent = dataOf[self].parent
			while parent and parent ~= ancestor do
				parent = dataOf[parent].parent
			end
			return parent ~= nil
		end,
		GetFullName = function(self)
			local data = dataOf[self]
			return if data.parent and data.parent ~= engine.game
				then `{data.parent:GetFullName()}.{self.Name}`
				else self.Name
		end,
		Destroy = function(self)
			if dataOf[self].destroyed then
				return
			end
			local destroying = signal(self, "Destroying")
			destroying.isFinal = true
			destroying:fire()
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
				if not engine.owner and isInGame(self) then
					engine:_sent("attributes", name, #engine.players:GetPlayers())
				end
				if data.signals["Attribute:" .. name] then
					data.signals["Attribute:" .. name]:fire()
				end
			end
		end,
		GetAttributes = function(self)
			return table.clone(dataOf[self].attributes)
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
		GetTags = function(self)
			local tags = {}
			for tag in dataOf[self].tags do
				table.insert(tags, tag)
			end
			return tags
		end,
		RemoveTag = function(self, tag, other)
			local instance, name = self, tag
			if other then -- asked of CollectionService
				instance, name = tag, other
			end
			if dataOf[instance].tags[name] then
				dataOf[instance].tags[name] = nil
				if isInGame(instance) then
					fireTag(instance, name, false)
				end
			end
		end,
	}
	Methods.Model = {
		PivotTo = function(self, cframe)
			local pivot = self.PrimaryPart or self:FindFirstChild("HumanoidRootPart")
			assert(pivot, "This stand-in can only pivot models with a PrimaryPart or HumanoidRootPart")
			local change = cframe * pivot.CFrame:Inverse()
			for _, part in self:GetDescendants() do
				if part:IsA("BasePart") and not placeOf(part) then
					part.CFrame = change * part.CFrame
				end
			end
		end,
	}
	Methods.StarterGui = {
		SetCoreGuiEnabled = function(_, kind, isEnabled)
			engine.coreGui[tostring(kind):match("(%w+)$")] = isEnabled
		end,
	}
	Methods.GuiService = {
		Select = function(self, parent)
			for _, item in parent:GetDescendants() do
				if item:IsA("GuiButton") and item.Visible and item.Interactable then
					self.SelectedObject = item
					return
				end
			end
		end,
	}
	Methods.UserInputService = {
		GetFocusedTextBox = function()
			return nil
		end,
		GetStringForKeyCode = function(_, key)
			return tostring(key):match("%.(%w+)$")
		end,
		GetImageForKeyCode = function(_, key)
			return `rbxasset://textures/{key}.png`
		end,
	}
	-- A client holds or lets go of a prompt: the server and that client hear it, with the player.
	local function hold(prompt, event: string)
		local player = engine.owner
		signal(prompt, event):fire(nil, player)
		signal(engine.game:GetService("ProximityPromptService"), event):fire(function(owner)
			return owner == player
		end, prompt, player)
	end
	Methods.ProximityPrompt = {
		InputHoldBegin = function(self)
			hold(self, "PromptButtonHoldBegan")
		end,
		InputHoldEnd = function(self)
			hold(self, "PromptButtonHoldEnded")
		end,
	}
	--[[
		Sounds take as long as `engine.soundSeconds` says for their id, by default a second, and are never heard
		here. `engine.heard` lists every start: when, which file, for whom and the Sound itself.
	]]
	-- What a script puffs out by hand. `data.emitted` is how many particles that were.
	Methods.ParticleEmitter = {
		Emit = function(self, count: number)
			local data = dataOf[self]
			data.emitted = (data.emitted or 0) + count
			table.insert(
				engine.puffs,
				{ at = engine.time, count = count, emitter = self, owner = engine.owner }
			)
		end,
	}
	Methods.Sound = {
		Play = function(self)
			local data = dataOf[self]
			assert(data.values.SoundId, "A sound without an id was played")
			data.run = (data.run or 0) + 1
			data.values.IsPlaying = true
			data.values.TimeLength = engine.soundSeconds[self.SoundId] or 1
			-- TimePosition stays: Play starts from the last value a script has set.
			table.insert(engine.heard, {
				at = engine.time,
				file = self.Name,
				sound = self,
				owner = engine.owner,
				volume = self.Volume,
				speed = self.PlaybackSpeed,
				spot = self.Parent.ClassName == "Attachment" and self.Parent.WorldPosition or nil,
			})
			if not self.Looped then
				local run = data.run
				local region = self.PlaybackRegion
				local length = if self.PlaybackRegionsEnabled
					then region.Max - region.Min
					else data.values.TimeLength
				engine.globals.task.delay(length / self.PlaybackSpeed, function()
					if data.run == run and data.values.IsPlaying then
						data.values.IsPlaying = false
						signal(self, "Ended"):fire()
					end
				end)
			end
		end,
		Stop = function(self)
			local data = dataOf[self]
			data.run = (data.run or 0) + 1
			data.values.IsPlaying = false
		end,
	}
	--[[
		Voices. `engine.voices` is Roblox's service: it answers after `delay` seconds with `status`, or never if that
		is nil, and refuses what is over the limit in Roblox's documentation. `asked` lists every request and
		`engine.spoken` every line that was started.
	]]
	Methods.AudioTextToSpeech = {
		LoadAsync = function(self)
			local service, values = engine.voices, dataOf[self].values
			assert(#self.Text > 0 and #self.Text <= 300, "a text of 1 to 300 characters")
			assert(tonumber(self.VoiceId) and math.abs(self.Pitch) <= 12, "a voice")
			assert(self.Speed >= 0.5 and self.Speed <= 2, "a speed")
			local inMinute = 0
			for _, request in service.asked do
				if engine.time - request.at < 60 then
					inMinute += 1
				end
			end
			local players = #engine.game:GetService("Players"):GetPlayers()
			local isTooMuch = inMinute >= 1 + 6 * players
			table.insert(
				service.asked,
				{ at = engine.time, owner = engine.owner, text = self.Text, id = self.VoiceId }
			)
			if not service.status then
				coroutine.yield()
			end
			engine.globals.task.wait(service.delay)
			if isTooMuch then
				service.refused += 1
			end
			if isTooMuch or self.Text == service.dislikes then
				return roblox.Enum.AssetFetchStatus.Failure
			end
			if service.status == "Success" then
				values.IsLoaded = true
				values.TimeLength = math.max(#self.Text / 15, 0.4) / self.Speed
			end
			return roblox.Enum.AssetFetchStatus[service.status]
		end,
		Play = function(self)
			local data = dataOf[self]
			assert(data.values.IsLoaded, "a voice that is not ready was played")
			-- What it is wired to, up to the emitter: that must be somewhere, or nobody hears it.
			local wire = self:FindFirstChildOfClass("Wire")
			assert(wire.SourceInstance == self, "the voice is not wired")
			local emitter = wire.TargetInstance.Parent
			assert(
				emitter.ClassName == "AudioEmitter" and emitter.Parent:IsA("BasePart"),
				"the voice comes from nowhere"
			)
			data.run = (data.run or 0) + 1
			data.values.IsPlaying = true
			table.insert(engine.spoken, {
				at = engine.time,
				owner = engine.owner,
				text = self.Text,
				id = self.VoiceId,
				pitch = self.Pitch,
				speed = self.PlaybackSpeed,
				volume = self.Volume,
				seconds = data.values.TimeLength / self.PlaybackSpeed,
				mouth = emitter.Parent,
				model = emitter.Parent.Parent,
				filter = wire.TargetInstance,
				speech = self,
			})
			local run = data.run
			engine.globals.task.delay(data.values.TimeLength / self.PlaybackSpeed, function()
				if data.run == run and data.values.IsPlaying then
					data.values.IsPlaying = false
					signal(self, "Ended"):fire()
				end
			end)
		end,
		Pause = function(self)
			local data = dataOf[self]
			data.run = (data.run or 0) + 1
			data.values.IsPlaying = false
		end,
	}
	Methods.AudioEmitter = {
		SetDistanceAttenuation = function(self, curve)
			for distance, volume in curve do
				assert(distance >= 0 and volume >= 0 and volume <= 1, "a curve from distances to volumes")
			end
			dataOf[self].curve = curve
		end,
		GetDistanceAttenuation = function(self)
			return dataOf[self].curve or {}
		end,
	}
	Methods.SoundService = {
		SetListener = function(_, kind, value)
			assert(kind ~= roblox.Enum.ListenerType.CFrame or typeof(value) == "CFrame")
			engine.listener = value
		end,
	}
	Methods.ContentProvider = {
		PreloadAsync = function(_, list)
			engine.preloaded = #list
		end,
	}
	Methods.PVInstance = {
		GetPivot = function(self)
			local pivot = if self:IsA("BasePart")
				then self
				else self.PrimaryPart or self:FindFirstChild("HumanoidRootPart")
			return pivot.CFrame
		end,
	}
	Methods.HttpService = {
		JSONEncode = function(_, value)
			return serde.encode("json", value)
		end,
		JSONDecode = function(_, text)
			return serde.decode("json", text)
		end,
	}
	Methods.HttpService.GenerateGUID = function(_, wrap)
		guids += 1
		return if wrap == false then `guid-{guids}` else `\{guid-{guids}\}`
	end
	--[[
		Saving. `engine.cloud` holds what is stored, as JSON, and can be shared between engines to act as several
		servers. Set cloud.failures to a number of requests that fail, or cloud.failure to a message for all.
		cloud.lost makes that many requests fail although they were carried out.
	]]
	Methods.DataStoreService = {
		GetDataStore = function(_, name)
			assert(#name <= 50)
			local store = create("DataStore")
			dataOf[store].storeName = name
			return store
		end,
	}
	Methods.DataStore = {
		UpdateAsync = function(self, key, transform)
			local cloud, id = engine.cloud, `{dataOf[self].storeName}/{key}`
			cloud.requests += 1
			engine.globals.task.wait(cloud.delay)
			if cloud.failure then
				error(cloud.failure)
			elseif cloud.failures > 0 then
				cloud.failures -= 1
				error("502: API Services rejected request")
			end
			local stored = cloud.values[id]
			-- It must not yield, and may be called again if another server was faster.
			for _ = 1, 2 do
				local value, userIds = transform(stored and serde.decode("json", stored))
				if value == nil then
					return nil
				end
				assert(userIds and #userIds > 0, "UpdateAsync should return UserIds")
				cloud.values[id] = serde.encode("json", value)
			end
			if cloud.lost > 0 then
				cloud.lost -= 1
				error("504: no answer")
			end
			return serde.decode("json", cloud.values[id])
		end,
	}
	-- A plain perspective camera with a field of view of about 70 degrees.
	Methods.Camera = {
		WorldToScreenPoint = function(self, point)
			local seen = self.CFrame:PointToObjectSpace(point)
			local size = self.ViewportSize
			local depth = -seen.Z
			local x = size.X / 2 + seen.X / depth * size.Y * 0.7
			local y = size.Y / 2 - seen.Y / depth * size.Y * 0.7
			local isVisible = depth > 0 and x >= 0 and x <= size.X and y >= 0 and y <= size.Y
			return roblox.Vector3.new(x, y, depth), isVisible
		end,
	}
	Methods.Model.ScaleTo = function(self, scale)
		assert(type(scale) == "number" and scale > 0)
		local ratio = scale / (dataOf[self].scale or 1)
		dataOf[self].scale = scale
		for _, item in self:GetDescendants() do
			local data = dataOf[item]
			if item:IsA("BasePart") then
				item.Size *= ratio
			elseif data.class == "WeldConstraint" and data.offset then
				data.offset += data.offset.Position * (ratio - 1)
			elseif HANGS[data.class] then
				item.C0 += item.C0.Position * (ratio - 1)
				item.C1 += item.C1.Position * (ratio - 1)
			elseif data.class == "Humanoid" then
				item.HipHeight *= ratio
			end
		end
	end
	Methods.BasePart = {
		SetNetworkOwner = function(self, player)
			assert(isInGame(self), "Can only set network ownership of parts in the Workspace")
			assert(not self.Anchored, "Cannot set network ownership of an anchored part")
			assert(player == nil)
		end,
	}
	Methods.Humanoid = {
		MoveTo = function(self, target)
			engine._walkers[self] = { target = target, at = engine.time }
		end,
	}
	Methods.Animator = {
		LoadAnimation = function(self, animation)
			assert(isInGame(self), "LoadAnimation requires the Animator to be in the game")
			assert(animation.ClassName == "Animation" and animation.AnimationId ~= "", "Needs an Animation")
			local track = create("AnimationTrack")
			dataOf[self].tracks = dataOf[self].tracks or {}
			dataOf[self].tracks[animation.Name] = track
			return track
		end,
	}
	Methods.AnimationTrack = {
		Play = function(self)
			dataOf[self].values.IsPlaying = true
		end,
		Stop = function(self)
			dataOf[self].values.IsPlaying = false
		end,
		AdjustSpeed = function(_, speed)
			assert(type(speed) == "number")
		end,
	}
	Methods.PhysicsService = {
		RegisterCollisionGroup = function(self, name)
			local data = dataOf[self]
			data.groups = data.groups or { Default = true }
			assert(not data.groups[name], `Collision group {name} already exists`)
			data.groups[name] = true
		end,
		CollisionGroupSetCollidable = function(self, a, b, collidable)
			local groups = dataOf[self].groups
			assert(
				groups and groups[a] and groups[b] and type(collidable) == "boolean",
				"Unknown collision group"
			)
		end,
	}
	Methods.ReplicatedFirst = {
		RemoveDefaultLoadingScreen = function()
			engine.hasDefaultLoading = false
		end,
	}
	Methods.DataModel = {
		IsLoaded = function()
			return engine.isLoaded
		end,
		BindToClose = function(_, fn)
			table.insert(engine._onClose, fn)
		end,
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
		BulkMoveTo = function(_, parts, places)
			assert(#parts == #places, "As many places as parts")
			for i, part in parts do
				part.CFrame = places[i]
			end
		end,
		-- Finds the first of the listed parts on the line. Every part counts as a block. With Exclude, only the
		-- solid parts of the map count. The whole map can be given too, for its solid parts.
		Raycast = function(_, origin, direction, params)
			local list = params.FilterDescendantsInstances
			if params.FilterType == roblox.Enum.RaycastFilterType.Exclude then
				assert(params.RespectCanCollide, "Not supported")
				list = engine:_solidsOn(origin, direction)
			elseif list[1] and not list[1]:IsA("BasePart") then
				assert(#list == 1 and list[1].Name == "Map" and params.RespectCanCollide, "Not supported")
				list = engine:_solidsOn(origin, direction)
			end
			local left = if params.FilterType == roblox.Enum.RaycastFilterType.Exclude
				then params.FilterDescendantsInstances
				else {}
			local best, bestPart = 1, nil
			for _, part in list do
				if table.find(left, part) then
					continue
				end
				local at = engine:_rayHit(part, origin, direction)
				if at and at <= best then
					best, bestPart = at, part
				end
			end
			return bestPart
				and {
					Instance = bestPart,
					Position = origin + direction * best,
					Material = bestPart.Material,
				}
		end,
	}
	Methods.RunService = {
		BindToRenderStep = function(_, name, priority, fn)
			local player = assert(engine.owner, "BindToRenderStep can only be called from a client")
			assert(type(priority) == "number")
			engine._bound[player] = engine._bound[player] or {}
			assert(not engine._bound[player][name], `{name} is bound twice`)
			engine._bound[player][name] = { priority = priority, fn = fn }
		end,
		UnbindFromRenderStep = function(_, name)
			engine._bound[engine.owner][name] = nil
		end,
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
		-- A standard R15 body, with the scripts our code touches.
		CreateHumanoidModelFromDescriptionAsync = function(_, description, rigType)
			assert(
				description.ClassName == "HumanoidDescription" and rigType == roblox.Enum.HumanoidRigType.R15
			)
			engine.globals.task.wait(0.5)
			if engine.rigFailures and engine.rigFailures > 0 then
				engine.rigFailures -= 1
				error("HTTP 429")
			end
			local model = create("Model")
			engine:_addBody(model, {
				width = description.WidthScale,
				height = description.HeightScale,
				depth = description.DepthScale,
				build = description.BodyTypeScale,
			})
			model.HumanoidRootPart.CFrame = roblox.CFrame.new(0, 3, 0)
			local function add(class, name, parent)
				local instance = create(class)
				instance.Name = name
				instance.Parent = parent
				return instance
			end
			add("BodyColors", "Body Colors", model)
			local animate = add("LocalScript", "Animate", model)
			for name, id in { walk = "rbxassetid://1", idle = "rbxassetid://2" } do
				add("Animation", name .. "Anim", add("StringValue", name, animate)).AnimationId = id
			end
			return model
		end,
	}
	Methods.CollectionService = {
		AddTag = function(_, instance, tag)
			if not dataOf[instance].tags[tag] then
				dataOf[instance].tags[tag] = true
				if isInGame(instance) then
					fireTag(instance, tag, true)
				end
			end
		end,
		GetTagged = function(_, tag)
			local found = {}
			for instance in engine._tagged[tag] or {} do
				table.insert(found, instance)
			end
			table.sort(found, function(a, b)
				return dataOf[a].serial < dataOf[b].serial
			end)
			return found
		end,
		GetInstanceAddedSignal = function(self, tag)
			return signal(self, "Added:" .. tag)
		end,
		GetInstanceRemovedSignal = function(self, tag)
			return signal(self, "Removed:" .. tag)
		end,
	}
	-- What is sent arrives `engine.lag` seconds later. Attributes always arrive at once.
	local function travel(remote, event: string, filter, ...)
		if engine.lag == 0 then
			signal(remote, event):fire(filter, ...)
			return
		end
		local args = table.pack(...)
		engine.globals.task.delay(engine.lag, function()
			signal(remote, event):fire(filter, table.unpack(args, 1, args.n))
		end)
	end
	Methods.RemoteEvent = {
		FireServer = function(self, ...)
			assert(engine.owner, "FireServer can only be called from a client")
			travel(self, "OnServerEvent", nil, engine.owner, ...)
		end,
		FireAllClients = function(self, first, ...)
			assert(not engine.owner, "FireAllClients can only be called from the server")
			engine:_sent("remotes", self.Name, #engine.players:GetPlayers())
			travel(self, "OnClientEvent", nil, deepCopy(first), ...)
		end,
		FireClient = function(self, player, first, ...)
			assert(not engine.owner, "FireClient can only be called from the server")
			assert(player.Parent, "FireClient: player has left")
			engine:_sent("remotes", self.Name, 1)
			travel(self, "OnClientEvent", function(owner)
				return owner == player
			end, deepCopy(first), ...)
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
			character.Archivable = false -- as in the real one, so it cannot be cloned as it is
			engine:_addBody(character, {})
			character.HumanoidRootPart.CFrame = spawnLocation.CFrame + roblox.Vector3.new(0, 3, 0)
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
			engine.globals.task.delay(play.info.Time + play.info.DelayTime, function()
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

--[[
	The joints of the standard blocky R15 body: the part before it, where the joint is in that part and in its
	own, and the size of its own. Left limbs mirror these.
]]
local BODY = {
	{ "Root", "HumanoidRootPart", "LowerTorso", { 0, -1, 0 }, { 0, -0.2, 0 }, { 2, 0.4, 1 } },
	{ "Waist", "LowerTorso", "UpperTorso", { 0, 0.2, 0 }, { 0, -0.8, 0 }, { 2, 1.6, 1 } },
	{ "Neck", "UpperTorso", "Head", { 0, 0.8, 0 }, { 0, -0.5, 0 }, { 1.2, 1.2, 1.2 } },
	{ "Shoulder", "UpperTorso", "UpperArm", { 1, 0.563, 0 }, { -0.5, 0.394, 0 }, { 1, 1.169, 1 } },
	{ "Elbow", "UpperArm", "LowerArm", { 0, -0.334, 0 }, { 0, 0.259, 0 }, { 1, 1.052, 1 } },
	{ "Wrist", "LowerArm", "Hand", { 0, -0.501, 0 }, { 0, 0.125, 0 }, { 1, 0.3, 1 } },
	{ "Hip", "LowerTorso", "UpperLeg", { 0.5, -0.2, 0 }, { 0, 0.421, 0 }, { 1, 1.217, 1 } },
	{ "Knee", "UpperLeg", "LowerLeg", { 0, -0.401, 0 }, { 0, 0.379, 0 }, { 1, 1.193, 1 } },
	{ "Ankle", "LowerLeg", "Foot", { 0, -0.547, 0 }, { 0, 0.1, 0 }, { 1, 0.3, 1 } },
}

-- `look.build` (BodyTypeScale) is only roughly what Roblox does: narrower, with longer arms and legs.
function Engine:_addBody(model, look)
	local v = roblox.Vector3.new
	local build = look.build or 0
	local wide = v(
		(look.width or 1) * (1 - 0.28 * build),
		(look.height or 1) * (1 + 0.16 * build),
		(look.depth or 1) * (1 - 0.28 * build)
	)
	local function part(name: string, size)
		local limb = self.create(if name == "HumanoidRootPart" then "Part" else "MeshPart")
		limb.Name = name
		limb.Size = size
		limb.Parent = model
		return limb
	end
	local root = part("HumanoidRootPart", v(2, 2, 1) * wide)
	model.PrimaryPart = root
	local function join(name: string, before: string, own: string, side: number, row)
		local limb = part(own, if name == "Neck" then v(1.2, 1.2, 1.2) else v(table.unpack(row[6])) * wide)
		local joint = self.create(self.jointClass or "Motor6D")
		joint.Name = name
		local mirror = v(side, 1, 1)
		joint.C0 = roblox.CFrame.new(v(table.unpack(row[4])) * wide * mirror)
		joint.C1 = roblox.CFrame.new(
			v(table.unpack(row[5])) * (if name == "Neck" then v(1, 1, 1) else wide) * mirror
		)
		joint.Part0 = model:FindFirstChild(before)
		joint.Part1 = limb
		joint.Parent = limb
	end
	for _, row in BODY do
		local name, before, own = row[1], row[2], row[3]
		if row[4][1] == 0 and not before:find("Arm") and not before:find("Leg") then
			join(name, before, own, 1, row)
		else
			for side, word in { [-1] = "Left", [1] = "Right" } do
				local from = if before:find("Torso") then before else word .. before
				join(word .. name, from, word .. own, side, row)
			end
		end
	end
	local humanoid = self.create("Humanoid")
	humanoid.HipHeight = 2 * wide.Y
	humanoid.Parent = model
	local animator = self.create("Animator")
	animator.Parent = humanoid
end

--[[
	The solid parts of the map near a line. Most never move, so they are sorted once into squares on the ground;
	doors do, so they are looked at every time.
]]
local SQUARE = 16
function Engine:_solidsOn(from, direction)
	if not self.workspace:FindFirstChild("Map") then
		return {} -- it has not reached the player yet
	end
	if not self._squares then
		self._squares, self._movers = {}, {}
		for _, part in self.workspace.Map:GetDescendants() do
			if not part:IsA("BasePart") then
				continue
			elseif part:HasTag("Door") or part:HasTag("AutoDoor") then
				table.insert(self._movers, part)
				continue
			end
			local at = part.CFrame.Position
			local c = { part.CFrame:GetComponents() }
			local s = part.Size
			local halfX = (math.abs(c[4]) * s.X + math.abs(c[5]) * s.Y + math.abs(c[6]) * s.Z) / 2
			local halfZ = (math.abs(c[10]) * s.X + math.abs(c[11]) * s.Y + math.abs(c[12]) * s.Z) / 2
			for x = (at.X - halfX) // SQUARE, (at.X + halfX) // SQUARE do
				for z = (at.Z - halfZ) // SQUARE, (at.Z + halfZ) // SQUARE do
					local key = x * 4096 + z
					self._squares[key] = self._squares[key] or {}
					table.insert(self._squares[key], part)
				end
			end
		end
	end
	local found, seen = {}, {}
	local function add(part)
		if not seen[part] and part.CanCollide then
			seen[part] = true
			table.insert(found, part)
		end
	end
	local to = from + direction
	for x = math.min(from.X, to.X) // SQUARE, math.max(from.X, to.X) // SQUARE do
		for z = math.min(from.Z, to.Z) // SQUARE, math.max(from.Z, to.Z) // SQUARE do
			for _, part in self._squares[x * 4096 + z] or {} do
				add(part)
			end
		end
	end
	for _, part in self._movers do
		add(part)
	end
	return found
end

-- Looks at the world for a moment as that player's client does, and returns what `fn` returns.
function Engine:as(player, fn)
	local before = self.owner
	self.owner = player
	local result = table.pack(pcall(fn))
	self.owner = before
	assert(result[1], result[2])
	return table.unpack(result, 2, result.n)
end

-- Whose screen a test looks at.
function Engine:_viewer()
	return self.players and self.players:GetPlayers()[1]
end

-- Where along the ray (0 to 1) it enters a part, or nil. Rays that start inside a part miss it, as in Roblox.
function Engine:_rayHit(part, origin, direction): number?
	local cframe = part.CFrame
	self._boxes = self._boxes or {}
	local box = self._boxes[part]
	if not box or box.cframe ~= cframe then
		local s = part.Size
		box = { cframe = cframe, half = { s.X / 2, s.Y / 2, s.Z / 2 }, c = { cframe:GetComponents() } }
		self._boxes[part] = box
	end
	local c, half = box.c, box.half
	local dx, dy, dz = origin.X - c[1], origin.Y - c[2], origin.Z - c[3]
	local vx, vy, vz = direction.X, direction.Y, direction.Z
	local enter, exit = -math.huge, math.huge
	for axis = 1, 3 do
		-- The part's axes are the columns of its rotation.
		local ax, ay, az = c[3 + axis], c[6 + axis], c[9 + axis]
		local start = dx * ax + dy * ay + dz * az
		local speed = vx * ax + vy * ay + vz * az
		local limit = half[axis]
		if math.abs(speed) < 1e-9 then
			if math.abs(start) > limit then
				return nil
			end
		else
			local a, b = (-limit - start) / speed, (limit - start) / speed
			enter, exit = math.max(enter, math.min(a, b)), math.min(exit, math.max(a, b))
			if enter > exit then
				return nil
			end
		end
	end
	return if enter >= 0 and enter <= 1 then enter else nil
end

-- Whether a character is playing its walk animation, which is something a player can see.
function Engine:isStepping(model): boolean
	local animator = model:FindFirstChildOfClass("Humanoid"):FindFirstChildOfClass("Animator")
	local tracks = animator and self._data[animator].tracks
	return tracks ~= nil and tracks.walk ~= nil and tracks.walk.IsPlaying
end

---------------------------------------------------------------- script globals

-- The room a ScreenGui has. Set `insets` for a device with notches (see tests/layout).
function Engine:screenSize(gui)
	local size, insets = self.workspace.CurrentCamera.ViewportSize, self.insets
	local kind = gui.ScreenInsets
	if kind == roblox.Enum.ScreenInsets.None then
		return size
	end
	local top = if kind == roblox.Enum.ScreenInsets.CoreUISafeInsets then insets.top else 0
	return roblox.Vector2.new(size.X - insets.left - insets.right, size.Y - top - insets.bottom)
end

-- Where a GuiObject is on the screen, in pixels.
function Engine:_rectOf(object)
	local root = object
	while root.Parent and root.Parent.ClassName ~= "PlayerGui" do
		root = root.Parent
	end
	local size, insets = self.workspace.CurrentCamera.ViewportSize, table.clone(self.insets)
	insets.width, insets.height = size.X, size.Y
	local _, all = Layout.screens(root.Parent, insets)
	return if all[object] then all[object].rect else { x = 0, y = 0, w = 0, h = 0 }
end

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
			engine:_push(math.max(seconds - engine.early, 1 / 60), thread, ...)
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
				return math.floor(engine.time + engine.epoch)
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
		Instance = {
			new = function(class: string)
				return self.create(if class == "Motor6D" and self.jointClass then self.jointClass else class)
			end,
		},
		RaycastParams = {
			new = function()
				return {}
			end,
		},
		TweenInfo = {
			new = function(time, style, direction, repeats, reverses, delay)
				return {
					Time = time or 1,
					EasingStyle = style,
					EasingDirection = direction,
					DelayTime = delay or 0,
				}
			end,
		},
	}
	for _, name in
		{
			"CFrame",
			"Color3",
			"Enum",
			"Font",
			"ColorSequence",
			"NumberRange",
			"NumberSequence",
			"NumberSequenceKeypoint",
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
	for _, instance in self.game:GetDescendants() do
		for tag in self._data[instance].tags do
			self._tagged[tag] = self._tagged[tag] or {}
			self._tagged[tag][instance] = true
		end
	end
	self.workspace = self.game:GetService("Workspace")
	self.players = self.game:GetService("Players")
	-- A place on Roblox, owned by a person, with the right server size
	for key, value in { PlaceId = 1, CreatorType = roblox.Enum.CreatorType.User } do
		self._data[self.game].values[key] = value
	end
	self._data[self.players].values.MaxPlayers = 4
	local camera = self.create("Camera")
	camera.Parent = self.workspace
	self.workspace.CurrentCamera = camera
	local terrain = self.create("Terrain")
	terrain.Name, terrain.CanCollide = "Terrain", false
	terrain.Parent = self.workspace
	self.create("ChatWindowConfiguration").Parent = self.game:GetService("TextChatService") -- Roblox adds it
	self.workspace.Terrain = terrain
	self.globals.game = self.game
	self.globals.workspace = self.workspace
	self.workspace:SetAttribute("SkipTitle", true) -- most tests begin in the lobby; tests/title does not
	self._queue = {}
	self.ready = true
end

-- Chance on a client has nothing to do with chance on the server, so it must not change which night is played.
local function clientMath(seed: number)
	local own, state = table.clone(math), seed
	own.random = function(low: number?, high: number?)
		state = (state * 16807) % 2147483647
		local share = state / 2147483647
		if not low then
			return share
		end
		local from, to = if high then low else 1, high or low
		return from + math.floor(share * (to - from + 1))
	end
	return own
end

function Engine:_load(scriptInstance)
	local environment = table.clone(self.globals)
	if self.owner then
		self._clientMath[self.owner] = self._clientMath[self.owner] or clientMath(self.owner.UserId + 77)
		environment.math = self._clientMath[self.owner]
	end
	environment.script = scriptInstance
	environment.require = function(target)
		if type(target) == "string" then
			target = self:_resolve(scriptInstance, target)
		end
		return self:require(target)
	end
	-- Tests decide themselves which sounds are in the place (tests/hear).
	local isUploads = scriptInstance.Name == "SoundIds" and not self.hasUploads
	return luau.load(if isUploads then "return {}" else self._data[scriptInstance].real.Source, {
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
	-- What is in ReplicatedFirst runs before the rest of the client.
	for _, service in { "ReplicatedFirst", "StarterPlayer" } do
		for _, instance in self.game:GetService(service):GetDescendants() do
			if instance.ClassName == "LocalScript" then
				self:_resume(self:_thread(self:_load(instance), player))
			end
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
	-- Its client stops running.
	self._bound[player] = nil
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
	player:Destroy()
end

-- Runs a function as if that player's client had called it.
function Engine:asClient(player, fn)
	self:_resume(self:_thread(fn, player))
	self:run(0.3)
end

-- The server shuts down: everyone is sent away, and what was bound to that gets 30 seconds.
function Engine:shutDown()
	local open = 0
	for _, fn in self._onClose do
		open += 1
		self.globals.task.spawn(function()
			fn()
			open -= 1
		end)
	end
	for _, player in self.players:GetPlayers() do
		self:leave(player)
	end
	local endsAt = self.time + 30
	while open > 0 and self.time < endsAt do
		self:run(0.1)
	end
	table.clear(self._queue) -- whatever still runs is cut off
	return open == 0
end

function Engine:kill(player)
	player.Character:FindFirstChildOfClass("Humanoid").Health = 0
	self:run(0)
end

return Engine
