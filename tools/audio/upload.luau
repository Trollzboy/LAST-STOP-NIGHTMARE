--[[
	Uploads the sounds to Roblox and writes their ids into src/shared/Config/SoundIds.luau, so that nothing has to
	be inserted by hand in Studio. See docs/SOUND.md.

	  lune run tools/audio/upload user 12345 [NAME ...]     for a game that belongs to an account
	  lune run tools/audio/upload group 12345 [NAME ...]    for a game that belongs to a group

	The key of the Open Cloud API comes from the environment variable ROBLOX_API_KEY and is never written down or
	printed. It needs the permission to read and write assets.

	Sounds that have an id are left alone, so it can be run again after it was stopped or refused. Roblox counts
	uploads: 100 in 30 days for an account without an ID check, 2000 with one.
]]
local fs = require("@lune/fs")
local net = require("@lune/net")
local process = require("@lune/process")
local serde = require("@lune/serde")
local task = require("@lune/task")

local API = process.env.ROBLOX_API or "https://apis.roblox.com/assets/v1" -- the other one is for tests
local OUT = process.env.SOUND_IDS or "src/shared/Config/SoundIds.luau"
local PREFIX = "Last Stop " -- so that they can be told apart in a long list
local TRIES, WAITS = 40, 1.5 -- how often to ask whether an upload is ready, and seconds between
local BOUNDARY = "LastStopSoundsBoundary7d1f"

local kind, creator = process.args[1], process.args[2]
local key = process.env.ROBLOX_API_KEY
if not (kind == "user" or kind == "group") or not (creator or ""):match("^%d+$") then
	print("Usage: lune run tools/audio/upload user|group ID [NAME ...]")
	process.exit(1)
end
if not key or key == "" then
	print("Set the environment variable ROBLOX_API_KEY to an Open Cloud key first.")
	process.exit(1)
end

local function readIds(): { [string]: string }
	local ids = {}
	if fs.isFile(OUT) then
		for name, id in fs.readFile(OUT):gmatch('(%w+) = "(rbxassetid://%d+)"') do
			ids[name] = id
		end
	end
	return ids
end

local function writeIds(ids: { [string]: string })
	local lines = {}
	for name, id in ids do
		table.insert(lines, `\t{name} = "{id}",`)
	end
	table.sort(lines)
	local list = if #lines > 0 then `\{\n{table.concat(lines, "\n")}\n\}` else "{}"
	fs.writeFile(
		OUT,
		`-- The ids of the uploaded sounds, by file. Written by tools/audio/upload.\nreturn {list}\n`
	)
end

local function part(name: string, contentType: string, body: string, file: string?): string
	local disposition = `Content-Disposition: form-data; name="{name}"`
	if file then
		disposition ..= `; filename="{file}"`
	end
	return `--{BOUNDARY}\r\n{disposition}\r\nContent-Type: {contentType}\r\n\r\n{body}\r\n`
end

local function call(method: string, path: string, body: string?): (boolean, any)
	local headers = { ["x-api-key"] = key }
	if body then
		headers["Content-Type"] = `multipart/form-data; boundary={BOUNDARY}`
	end
	local ok, answer =
		pcall(net.request, { url = `{API}/{path}`, method = method, headers = headers, body = body })
	if not ok then
		return false, "No connection"
	end
	if not answer.ok then
		return false, `{answer.statusCode} {answer.statusMessage}: {answer.body:sub(1, 300)}`
	end
	local isJson, data = pcall(serde.decode, "json", answer.body)
	if not isJson then
		return false, "Roblox answered something that is not JSON"
	end
	return true, data
end

-- Returns the id, or nil and what went wrong.
local function upload(name: string): (string?, string?)
	local request = serde.encode("json", {
		assetType = "Audio",
		displayName = PREFIX .. name,
		description = "A sound of LAST STOP: NIGHTMARE",
		creationContext = { creator = { [`{kind}Id`] = creator } },
	})
	local ok, operation = call(
		"POST",
		"assets",
		part("request", "application/json", request)
			.. part("fileContent", "audio/ogg", fs.readFile(`assets/audio/{name}.ogg`), `{name}.ogg`)
			.. `--{BOUNDARY}--\r\n`
	)
	if not ok then
		return nil, operation
	end
	for _ = 1, TRIES do
		if operation.done then
			local id = operation.response and operation.response.assetId
			if id then
				return `rbxassetid://{id}`, nil
			end
			return nil, if operation.error then operation.error.message else "It was refused without a reason"
		end
		task.wait(WAITS)
		ok, operation = call("GET", operation.path)
		if not ok then
			return nil, operation
		end
	end
	return nil, "It took too long. It may still arrive: look in the Creator Dashboard before you try again"
end

local names = { table.unpack(process.args, 3) }
if #names == 0 then
	for name, level in serde.decode("json", fs.readFile("assets/audio/levels.json")) do
		if not level.file then -- else it is a part of a longer file
			table.insert(names, name)
		end
	end
	table.sort(names)
end
local ids, done, had = readIds(), 0, 0
for _, name in names do
	if ids[name] then
		had += 1
		continue
	end
	local id, problem = upload(name)
	if not id then
		-- The next one would most likely fail in the same way, and may cost an upload.
		print(`{name}: {problem}`)
		print(`Stopped. {done} uploaded now, {had} before. Run it again to go on from here.`)
		process.exit(1)
	end
	ids[name] = id
	writeIds(ids) -- after each one, so that nothing is uploaded twice
	done += 1
	print(`{name} {id}`)
end
print(`{done} uploaded, {had} were there already. Build the place again: rojo build -o build/LastStop.rbxl`)
