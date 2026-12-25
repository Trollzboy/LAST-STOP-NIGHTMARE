--[[
	Writes the map as the trailer's stage needs it: every visible part, the detailed model that covers it, texts and lamps.
	Run: NIGHT=5 CREW=2 lune run tools/trailer/map assets/Map.rbxm OUT.json
]]
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local roblox = require("@lune/roblox")
local process = require("@lune/process")
local luau = require("@lune/luau")
local V, CF = roblox.Vector3, roblox.CFrame
local root = ""
local map = roblox.deserializeModel(fs.readFile(process.args[1]))[1]
local withProps = true
local manifest = luau.load(
	fs.readFile(root .. "src/shared/Config/PropManifest.luau"),
	{ environment = { Vector3 = V }, injectGlobals = true }
)()
local glows = luau.load(
	fs.readFile(root .. "src/shared/Config/PropGlow.luau"),
	{ environment = { Vector3 = V, Color3 = roblox.Color3 }, injectGlobals = true }
)()
local rows = {}
local function c3(c)
	return { c.R, c.G, c.B }
end
local function name(e)
	return (tostring(e):gsub("^.*%.", ""))
end
local night = tonumber(process.env.NIGHT or "1")
local crew = tonumber(process.env.CREW or "2")
local lines = {}
for text in
	fs.readFile(root .. "src/shared/Config/SceneConfig.luau"):match("Board = {(.-)\n\t}"):gmatch('"(.-)"')
do
	table.insert(lines, text)
end
local function there(part)
	local a = part:GetAttributes()
	return night >= (a.FromNight or 1)
		and night <= (a.ToNight or 99)
		and night ~= a.NotNight
		and crew >= (a.Crew or 0)
end
local function px(u)
	return { u.X.Scale, u.X.Offset, u.Y.Scale, u.Y.Offset }
end
local function tree(gui, part)
	local list = {}
	for _, d in gui:GetDescendants() do
		if d:IsA("GuiObject") then
			local text = if d:IsA("TextLabel") then d.Text else nil
			local shows = part:GetAttribute("Shows")
			local isSeen = d.Visible
			if shows == "Board" then
				text = if d.Name == "Night" then `Night {night}` else lines[night]
			end
			local mine = tonumber(d.Name:match("^Mine(%d+)$"))
			if mine then
				isSeen = mine <= math.min(night - 1, 7)
			end
			if isSeen then
				table.insert(list, {
					bold = d:IsA("TextLabel") and d.TextStrokeTransparency < 1,
					at = px(d.Position),
					size = px(d.Size),
					anchor = { d.AnchorPoint.X, d.AnchorPoint.Y },
					turn = d.Rotation,
					text = text,
					color = c3(if text then d.TextColor3 else d.BackgroundColor3),
					fade = if text then d.TextTransparency else d.BackgroundTransparency,
					font = if text then tostring(d.FontFace.Family) else nil,
					px = if text then d.TextSize else 0,
					align = if text then name(d.TextXAlignment) else nil,
					valign = if text then name(d.TextYAlignment) else nil,
					wraps = if text then d.TextWrapped else nil,
					round = d:FindFirstChildWhichIsA("UICorner") ~= nil,
				})
			end
		end
	end
	return list
end
local function row(part)
	local text = {}
	for _, d in part:GetDescendants() do
		if d:IsA("TextLabel") then
			table.insert(text, d.Text)
		end
	end
	return {
		name = part.Name,
		moves = if part:HasTag("Door")
				or part:HasTag("RoomDoor")
				or part:HasTag("RoomDark")
			then part.Name
			else nil,
		cf = { part.CFrame:GetComponents() },
		size = { part.Size.X, part.Size.Y, part.Size.Z },
		color = c3(part.Color),
		material = name(part.Material),
		t = part.Transparency,
		shape = if part.ClassName == "Part" then name(part.Shape) else "Block",
		text = text,
		lights = {},
		lit = part:HasTag("PowerLight") or part:FindFirstAncestorWhichIsA("BasePart") ~= nil,
	}
end
for _, part in map:GetDescendants() do
	if not part:IsA("BasePart") or not there(part) then
		continue
	end
	local prop = withProps and part:GetAttribute("Prop")
	prop = if prop and manifest[prop] then prop else nil
	local covered = withProps and part:GetAttribute("CoveredBy") and manifest[part:GetAttribute("CoveredBy")]
	if withProps and part.Name == "Puddle" and manifest.Puddle then
		local wide = part.Size.Z * (tonumber(process.env.PUDDLE or "") or 0.6)
		local at = CF.new(part.CFrame.Position)
			* CF.Angles(0, (part.CFrame.Position.X * 7.3 + part.CFrame.Position.Z * 3.1) % (2 * math.pi), 0)
		table.insert(rows, { prop = "Puddle", cf = { at:GetComponents() }, size = { wide, 0.02, wide } })
		continue
	end
	if part.Transparency < 1 and not covered and (not prop or part:GetAttribute("PropKeep")) then
		table.insert(rows, row(part))
	end
	if prop then
		local m = manifest[prop]
		local turn = CF.Angles(0, math.rad(part:GetAttribute("PropTurn") or 0), 0)
		local count, step = part:GetAttribute("PropCount") or 1, part:GetAttribute("PropStep") or V.zero
		local scale = part:GetAttribute("PropScale") or V.one
		for i = 1, count do
			local at = part.CFrame * CF.new(step * (i - (count + 1) / 2)) * turn * CF.new(m.Middle * scale)
			local s = m.Size * scale
			for _, glow in glows[prop] or {} do
				if glow.Clear then
					local spot = part.CFrame * CF.new(step * (i - (count + 1) / 2)) * turn * CF.new(glow.At)
					table.insert(rows, {
						name = "Glow",
						cf = { spot:GetComponents() },
						size = { glow.Size.X, glow.Size.Y, glow.Size.Z },
						color = c3(glow.Color),
						material = "Neon",
						t = glow.Clear,
						shape = "Block",
						text = {},
						lights = {},
						lit = true,
					})
				end
				if glow.Light then
					local spot = part.CFrame * CF.new(step * (i - (count + 1) / 2)) * turn * CF.new(glow.At)
					table.insert(rows, {
						light = "PointLight",
						cf = { spot:GetComponents() },
						size = { 0, 0, 0 },
						power = "power",
						shadows = false,
						brightness = glow.Light.Brightness,
						range = glow.Light.Range,
						color = c3(glow.Color),
						angle = 0,
						face = "",
					})
				end
			end
			table.insert(rows, {
				name = part.Name,
				moves = if part:HasTag("Door") or part:HasTag("RoomDoor") then part.Name else nil,
				prop = prop,
				cf = { at:GetComponents() },
				size = { s.X, s.Y, s.Z },
			})
		end
	end
	for _, l in part:GetDescendants() do
		if l:IsA("SurfaceGui") and l.Name == "Marks" then
			table.insert(rows, {
				gui = tree(l, part),
				pixels = l.PixelsPerStud,
				shine = 1 - l.LightInfluence,
				cf = { (part.CFrame * CF.new(0, 0, part.Size.Z / 2)):GetComponents() },
				size = { part.Size.X, part.Size.Y, 0 },
			})
		elseif l:IsA("SurfaceGui") then
			local label = l:FindFirstChildWhichIsA("TextLabel", true)
			local turn = ({ Back = 0, Left = -90, Right = 90, Front = 180 })[name(l.Face)]
			local wide = if turn % 180 == 0 then part.Size.X else part.Size.Z
			local deep = if turn % 180 == 0 then part.Size.Z else part.Size.X
			local at = part.CFrame * CF.Angles(0, math.rad(turn), 0) * CF.new(0, 0, deep / 2 + 0.01)
			table.insert(rows, {
				letters = label.Text,
				cf = { at:GetComponents() },
				size = { wide, part.Size.Y, 0 },
				color = c3(label.TextColor3),
				lit = l.LightInfluence < 0.5,
			})
		end
		if l:IsA("Light") and (l.Enabled or part:HasTag("EmergencyLight")) and l.Brightness > 0 then
			local isPoint = l.ClassName == "PointLight"
			table.insert(rows, {
				light = l.ClassName,
				cf = {
					(if l.Parent:IsA("Attachment") then part.CFrame * l.Parent.CFrame else part.CFrame):GetComponents(),
				},
				size = if l.Parent:IsA("Attachment")
					then { 0, 0, 0 }
					else { part.Size.X, part.Size.Y, part.Size.Z },
				brightness = l.Brightness,
				range = l.Range,
				color = c3(l.Color),
				shadows = l.Shadows,
				ranks = (function()
					local r = { any = part:HasTag("PlaceShadow") }
					for k, v in part:GetAttributes() do
						if k:match("^Shadow") then
							r[k:sub(7)] = v
						end
					end
					return r
				end)(),
				power = (if part:HasTag("PowerLight")
					then "power"
					elseif part:HasTag("EmergencyLight") then "emergency"
					else "always"),
				angle = if isPoint then 0 else l.Angle,
				face = if isPoint then "" else name(l.Face),
			})
		end
	end
end
fs.writeFile(process.args[2], serde.encode("json", rows))
print(#rows, "rows")
