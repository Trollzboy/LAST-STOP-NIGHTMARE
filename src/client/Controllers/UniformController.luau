--[[
	Dresses every player for the job they chose (JobConfig, UniformConfig), over their own avatar: in the lobby as well, so
	that everybody sees who does what. For looks only, and only on this device. Bodies without fifteen limbs keep what they
	wear.

	A uniform is put on again when the avatar changes its size or its parts, and when the job changes.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UniformConfig = require(ReplicatedStorage.Shared.Config.UniformConfig)
local Client = script.Parent.Parent
local Props = require(Client.Props)
local Wardrobe = require(Client.Motion.Wardrobe)

local FOLDER = "Uniform"
local CHECK_SECONDS = 1
local SAME = 0.01 -- studs

local UniformController = {}

type Worn = { character: Model, trade: string, sizes: { [BasePart]: Vector3 }, folder: Folder }
local worn: { [Player]: Worn } = {}

local function takeOff(player: Player)
	local now = worn[player]
	if now then
		worn[player] = nil
		now.folder:Destroy()
	end
end

local function hang(prop: string, limb: BasePart, folder: Folder)
	local mesh, offset = Props.clone(prop, limb.Size / UniformConfig.Limbs[limb.Name])
	mesh.Name = "Clothing"
	mesh.Anchored, mesh.Massless = false, true
	mesh.CanCollide, mesh.CanQuery, mesh.CanTouch = false, false, false
	mesh.CastShadow = limb.Name == "UpperTorso" or limb.Name == "LowerTorso"
	mesh.CFrame = limb.CFrame * offset
	local weld = Instance.new("Weld")
	weld.C0 = offset
	weld.Part0, weld.Part1 = limb, mesh
	weld.Parent = mesh
	mesh.Parent = folder
end

local function hasAll(meshes: { any }): boolean
	for _, item in meshes do
		if not Props.has(item[1]) then
			return false
		end
	end
	return true
end

local function putOn(player: Player, character: Model, trade: string)
	local uniform = UniformConfig.Uniforms[trade]
	local limbs, sizes = {}, {}
	for name in UniformConfig.Limbs do
		local limb = character:FindFirstChild(name)
		if not limb or not limb:IsA("BasePart") then
			return -- not there yet, or another kind of body
		end
		limbs[name], sizes[limb] = limb, limb.Size
	end
	local folder = Instance.new("Folder")
	folder.Name = FOLDER
	if hasAll(uniform.Meshes) then
		for _, item in uniform.Meshes do
			hang(item[1], limbs[item[2]], folder)
		end
	else
		for _, piece in uniform.Blocks do
			Wardrobe.sew(piece, limbs[piece.On], piece.Paint).Parent = folder
		end
	end
	folder.Parent = character
	worn[player] = { character = character, trade = trade, sizes = sizes, folder = folder }
end

-- Whether what they wear still fits them.
local function fits(now: Worn, character: Model, trade: string): boolean
	if now.character ~= character or now.trade ~= trade or now.folder.Parent ~= character then
		return false
	end
	for limb, size in now.sizes do
		if limb.Parent ~= character or (limb.Size - size).Magnitude > SAME then
			return false
		end
	end
	return true
end

local function check(player: Player)
	local character, trade = player.Character, player:GetAttribute("Trade")
	if not character or not UniformConfig.Uniforms[trade] then
		takeOff(player)
	elseif not worn[player] or not fits(worn[player], character, trade) then
		takeOff(player)
		putOn(player, character, trade)
	end
end

function UniformController.start()
	local function join(player: Player)
		player:GetAttributeChangedSignal("Trade"):Connect(function()
			check(player)
		end)
		check(player)
	end
	Players.PlayerAdded:Connect(join)
	Players.PlayerRemoving:Connect(takeOff)
	for _, player in Players:GetPlayers() do
		join(player)
	end
	-- Avatars arrive piece by piece, and can change their size later.
	task.spawn(function()
		while true do
			task.wait(CHECK_SECONDS)
			for _, player in Players:GetPlayers() do
				if player.Parent then
					check(player)
				end
			end
		end
	end)
end

return UniformController
