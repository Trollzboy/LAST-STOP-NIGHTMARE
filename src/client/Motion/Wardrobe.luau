--[[
	Dresses customers and gives them a face, from OutfitConfig. The server only makes plain bodies and knows
	nothing about this. The clothes are part of the body, so a customer who looks wrong on a security camera is
	black all over.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local OutfitConfig = require(ReplicatedStorage.Shared.Config.OutfitConfig)
local Props = require(script.Parent.Parent.Props)
local Settings = require(script.Parent.Parent.Settings)

local WAIT_FOR_LIMBS = 10
local FEWER = 2 -- the choice of the Effects setting for slow devices

local Wardrobe = {}
Wardrobe.__index = Wardrobe

local SHAPES = {
	Cylinder = CFrame.Angles(0, 0, math.pi / 2), -- a cylinder part lies along X
	Rod = CFrame.identity,
}

--[[
	How big a limb looks. Heads are the exception: some are a wide block with a smaller mesh in it, and then
	the attachments of hats and faces tell where the head really ends.
]]
local function lookOf(limb: BasePart): Vector3
	if limb.Name ~= "Head" then
		return limb.Size
	end
	local top = limb:FindFirstChild("HatAttachment") :: Attachment?
	local front = limb:FindFirstChild("FaceFrontAttachment") :: Attachment?
	if top and front and top.Position.Y > 0.1 and front.Position.Z < -0.1 then
		local depth = -2 * front.Position.Z
		return Vector3.new(depth, 2 * top.Position.Y, depth)
	elseif limb.Size.X > 1.5 * limb.Size.Z then
		return Vector3.one * limb.Size.Z * 1.2
	end
	return limb.Size
end

local function shade(color: Color3, amount: number?): Color3
	if not amount then
		return color
	end
	return Color3.new(
		math.min(color.R * amount, 1),
		math.min(color.G * amount, 1),
		math.min(color.B * amount, 1)
	)
end

local function build(piece: any, limb: BasePart, color: Color3): Part
	local around = lookOf(limb)
	local at, size, turn = piece.At, piece.Size, piece.Turn
	local shape = piece.Shape or "Block"
	local wanted = Vector3.new(size[1], size[2], size[3]) * around
	local part = Instance.new("Part")
	part.Name = "Clothing"
	part.Color = color
	part.Material = if piece.Glows then Enum.Material.Neon else Enum.Material.SmoothPlastic
	part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
	part.Massless = true
	-- Only pieces big enough to change the outline are worth a shadow.
	part.CastShadow = wanted.X * wanted.Y * wanted.Z > 0.35
	local lie = SHAPES[shape]
	if shape == "Cylinder" then
		part.Shape = Enum.PartType.Cylinder
		part.Size = Vector3.new(wanted.Y, wanted.Z, wanted.X)
	elseif shape == "Rod" then
		part.Shape = Enum.PartType.Cylinder
		part.Size = wanted
	else
		part.Size = wanted
		if shape == "Ball" then
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Sphere
			mesh.Parent = part
		elseif shape == "Wedge" then
			part.Shape = Enum.PartType.Wedge
		end
	end
	local weld = Instance.new("Weld")
	local place = CFrame.new(Vector3.new(at[1], at[2], -at[3]) * around / 2)
	if turn then
		place *= CFrame.Angles(math.rad(turn[1]), math.rad(turn[2]), math.rad(turn[3]))
	end
	weld.C0 = if lie then place * lie else place
	weld.Part0 = limb
	weld.Part1 = part
	weld.Parent = part
	return part
end

function Wardrobe.new(model: Model): any
	return setmetatable({
		model = model,
		_folder = nil :: Folder?,
		_lids = {} :: { BasePart },
		_mouth = nil :: BasePart?,
		_mouthSize = Vector3.one,
		_talksUntil = 0,
		_isOpen = false,
		_syllableAt = 0,
		_blinkAt = os.clock() + 1,
		_opensAt = nil :: number?,
		_isGone = false,
		_serial = 0,
	}, Wardrobe)
end

-- Every name in a list of pieces and choices. The same number always chooses the same.
local function choose(wears: { any }, seed: number): { string }
	local names = {}
	for i, item in wears do
		if type(item) == "string" then
			table.insert(names, item)
		else
			local number = (seed * 7 + i * 5 + seed // #item) % #item + 1
			for _, name in item[number] do
				table.insert(names, name)
			end
		end
	end
	return names
end

-- Puts on the outfit of the body's Style, instead of what it wears now.
function Wardrobe:dress()
	self._serial += 1
	local serial = self._serial
	if self._folder then
		self._folder:Destroy()
		self._folder = nil
	end
	table.clear(self._lids)
	self._mouth = nil
	local model = self.model
	local outfit = OutfitConfig.Outfits[model:GetAttribute("Style")]
	if not outfit then
		return
	end
	task.spawn(function()
		-- Limbs can arrive after the body itself.
		local limbs = {}
		for _, name in { "Head", "UpperTorso", "LowerTorso" } do
			limbs[name] = model:WaitForChild(name, WAIT_FOR_LIMBS)
		end
		if
			self._isGone
			or self._serial ~= serial
			or not limbs.Head
			or not limbs.UpperTorso
			or not limbs.LowerTorso
		then
			return
		end
		local seed = model:GetAttribute("VisitId") or 1
		local paints = {
			Skin = limbs.Head.Color,
			Shirt = limbs.UpperTorso.Color,
			Pants = limbs.LowerTorso.Color,
			Hair = outfit.Hair[seed % #outfit.Hair + 1],
		}
		local folder = Instance.new("Folder")
		folder.Name = "Outfit"
		local hasFace = false
		local names = choose(outfit.Wears, seed)
		for prop, name in outfit.Without or {} do
			if not Props.has(prop) then
				table.insert(names, name)
			end
		end
		local hidden = outfit.Hides and model:FindFirstChild(outfit.Hides) :: BasePart?
		if hidden then
			hidden.LocalTransparencyModifier = 1
		end
		local isPlain = Settings.get("Effects") == FEWER
		for _, name in names do
			if isPlain and OutfitConfig.Details[name] then
				continue
			end
			hasFace = hasFace or name == "Eyes"
			for _, piece in OutfitConfig.Pieces[name] do
				if isPlain and piece.Detail then
					continue
				end
				local limb = limbs[piece.On] or model:FindFirstChild(piece.On)
				if not limb then
					continue
				end
				limbs[piece.On] = limb
				local paint = piece.Paint
				local color = shade(if type(paint) == "string" then paints[paint] else paint, piece.Shade)
				local part = build(piece, limb, color)
				if piece.Part == "Lid" then
					part.Transparency = 1
					if not outfit.NeverBlinks then
						table.insert(self._lids, part)
					end
				elseif piece.Part == "Mouth" then
					self._mouth, self._mouthSize = part, part.Size
				end
				part.Parent = folder
			end
		end
		-- The flat face that Roblox puts on every head would shine through.
		local flatFace = limbs.Head:FindFirstChildOfClass("Decal")
		if hasFace and flatFace then
			flatFace.Transparency = 1
		end
		self._folder = folder
		folder.Parent = model
	end)
end

function Wardrobe:talk(text: string?)
	if text and text ~= "..." then
		self._talksUntil = os.clock() + #text * OutfitConfig.SecondsPerLetter
	end
end

function Wardrobe:_open(isOpen: boolean)
	local mouth = self._mouth
	if mouth and self._isOpen ~= isOpen then
		self._isOpen = isOpen
		mouth.Size = if isOpen then self._mouthSize * Vector3.new(0.75, 3, 1) else self._mouthSize
	end
end

-- Blinks, and moves the mouth while talking. Only called for bodies that are near and in sight.
function Wardrobe:update(now: number)
	if now >= self._blinkAt then
		local range = OutfitConfig.BlinkEvery
		self._blinkAt = now + range[1] + math.random() * (range[2] - range[1])
		self._opensAt = now + OutfitConfig.BlinkSeconds
		for _, lid in self._lids do
			lid.Transparency = 0
		end
	elseif self._opensAt and now >= self._opensAt then
		self._opensAt = nil
		for _, lid in self._lids do
			lid.Transparency = 1
		end
	end
	if now < self._talksUntil then
		if now >= self._syllableAt then
			self._syllableAt = now + OutfitConfig.SyllableSeconds * (0.7 + 0.6 * math.random())
			self:_open(not self._isOpen)
		end
	else
		self:_open(false)
	end
end

function Wardrobe:destroy()
	self._isGone = true
	if self._folder then
		self._folder:Destroy()
	end
end

return Wardrobe
