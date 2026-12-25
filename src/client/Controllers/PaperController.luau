--[[
	Picking up a page: it comes from where it lay to the player's hand, in front of their eyes, and only then the
	reader opens (PagesController). Only for looks: the server has already given the page.
]]
local GuiService = game:GetService("GuiService")
local ProximityPromptService = game:GetService("ProximityPromptService")
local RunService = game:GetService("RunService")

local OwnView = require(script.Parent.Parent.OwnView)
local EyeController = require(script.Parent.EyeController)
local MotionController = require(script.Parent.MotionController)

local SECONDS = 0.42
local FRESH = 3 -- seconds. The server's answer belongs to the page that was used this long ago at most
local AFTER_CAMERA = Enum.RenderPriority.Camera.Value + 4
-- Before the eyes, its front to them, above the hand of MotionConfig.Poses.Paper.
local IN_HAND = CFrame.new(0.16, -0.24, -1.5)
	* CFrame.Angles(math.rad(74), 0, 0)
	* CFrame.Angles(0, math.rad(-7), 0)

local PaperController = {}

local last = nil :: { sheet: { BasePart }, places: { CFrame }, at: CFrame, when: number }?
local flying = nil :: { sheet: { BasePart }, places: { CFrame }, at: CFrame, age: number, done: () -> () }?

-- What the page looks like: the detailed one if there is one, or the simple sheet.
local function look(page: BasePart)
	local sheet, places = {}, {}
	for _, mesh in page:GetChildren() do
		if mesh:IsA("BasePart") then
			table.insert(sheet, mesh)
		end
	end
	if #sheet == 0 then
		sheet = { page }
	end
	local copies = {}
	for _, part in sheet do
		local copy = part:Clone()
		copy.LocalTransparencyModifier = 0
		for _, child in copy:GetChildren() do
			child:Destroy()
		end
		table.insert(copies, copy)
		table.insert(places, page.CFrame:ToObjectSpace(part.CFrame))
	end
	return copies, places
end

local function drop()
	local paper = flying
	flying = nil
	if paper then
		for _, part in paper.sheet do
			part:Destroy()
		end
		MotionController.hold(nil)
		paper.done()
	end
end

local function step(dt: number)
	local paper = flying
	if not paper then
		return
	end
	paper.age += dt
	local t = math.min(paper.age / SECONDS, 1)
	local eased = t * t * (3 - 2 * t)
	local place = paper.at:Lerp(EyeController.lastDrawn * IN_HAND, eased)
	for i, part in paper.sheet do
		part.CFrame = place * paper.places[i]
	end
	if t >= 1 or not OwnView.eye then
		drop()
	end
end

-- Calls `done` when the page is in the hand: at once if there is nothing to show.
function PaperController.take(done: () -> ())
	drop()
	local page = last
	last = nil
	if not page or os.clock() - page.when > FRESH or GuiService.ReducedMotionEnabled or not OwnView.eye then
		done()
		return
	end
	for _, part in page.sheet do
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.Parent = workspace.CurrentCamera
	end
	flying = { sheet = page.sheet, places = page.places, at = page.at, age = 0, done = done }
	MotionController.hold("Paper")
	step(0)
end

function PaperController.start()
	ProximityPromptService.PromptTriggered:Connect(function(prompt)
		local page = prompt.Parent
		if prompt:GetAttribute("Kind") == "Page" and page and page:IsA("BasePart") then
			local sheet, places = look(page)
			last = { sheet = sheet, places = places, at = page.CFrame, when = os.clock() }
		end
	end)
	RunService:BindToRenderStep("Paper", AFTER_CAMERA, step)
end

return PaperController
