local T = {}
local function test(name, fn) T[#T + 1] = { name, fn } end

local function read(path)
	local f = assert(io.open(path, "rb"))
	local text = f:read("*a")
	f:close()
	return text
end

test("every text in the manifest is in every language", function()
	local n = 0
	for words in read("obsidian.json"):gmatch('{%s*"en": [^{}]+}') do
		n = n + 1
		if not words:find('"en": "Stims"', 1, true) then
			for _, code in ipairs({ "pt%-BR", "zh%-CN", "fr", "es", "ru" }) do
				yes(words:find('"' .. code .. '": "[^"]'), code .. " missing: " .. words:sub(1, 80))
			end
		end
	end
	yes(n >= 19, "texts found: " .. n)
end)

test("the words of the game are in every language file", function()
	for _, code in ipairs({ "en", "pt-BR", "zh-CN", "fr", "es", "ru" }) do
		yes(read("locales/" .. code .. ".json"):find('"stims_out": "[^"]'), code)
	end
end)

test("the volume option is gone and the inputs have their defaults", function()
	local text = read("obsidian.json")
	yes(not text:find('"volume"', 1, true), "no volume option")
	yes(text:find('"id": "stim",%s*"default": "v",%s*"pad": "stim_pad"'), "V, with the controller option")
	yes(text:find('"id": "stim_pad",%s*"type": "choice",%s*"default": "dpad_up"'), "D-pad Up")
	local pad = obsidian.module("src/pad")
	for id in pairs(pad.BUTTONS) do yes(text:find('"id": "' .. id .. '"', 1, true), id .. " is a choice") end
end)

return T
