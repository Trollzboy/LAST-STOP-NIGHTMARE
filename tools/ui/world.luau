--[[
	Draws everything that hangs in the world on one sheet: speech, pumps, markers and the buttons at things.

	    lune run tools/ui/world JOBS.json OUT.png
	    node tools/ui/render.js JOBS.json FONTS
]]
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local Layout = require("../../tests/layout")
local Tour = require("../../tests/tour")
local Drawing = require("./drawing")

local COLUMNS, CELL_W, CELL_H, MARGIN = 4, 270, 92, 20
local file, out = table.unpack(process.args)

local boards, seen = {}, {}
Tour.world(function(name, board)
	if not seen[name] then
		seen[name] = true
		table.insert(boards, { name = name, items = Drawing.of({ Layout.board(board) }) })
	end
end)
table.sort(boards, function(a, b)
	return a.name < b.name
end)
local all = {}
for i, board in boards do
	local dx = MARGIN + (i - 1) % COLUMNS * CELL_W
	local dy = MARGIN + (i - 1) // COLUMNS * CELL_H
	for _, item in board.items do
		item.x += dx
		item.y += dy
		if item.text then
			item.text.x += dx
			item.text.y += dy
		end
		if item.clip then
			item.clip.x += dx
			item.clip.y += dy
		end
		table.insert(all, item)
	end
end
local job = {
	out = out,
	width = 2 * MARGIN + COLUMNS * CELL_W,
	height = 2 * MARGIN + math.ceil(#boards / COLUMNS) * CELL_H,
	density = 2,
	items = all,
}
fs.writeFile(file, serde.encode("json", { job }))
print(`{#boards} things`)
