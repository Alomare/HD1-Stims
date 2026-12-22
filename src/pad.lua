-- The stim button of controllers. The option stim_pad names it (D-pad Up unless changed), and the player can
-- give the bind any buttons of a controller in Obsidian instead, which the loader then reads by itself and
-- only says that some controller fired it (obsidian.capabilities.pad_binds).
--
-- Every player on this computer stims with their controller: numbers here are the pad numbers of the game
-- (Pads[number]), and the caller passes those of the Helldivers this machine plays.
--
-- The game has an action on most buttons (D-pad Up calls out "Yes!"). M.silence takes the actions of the stim
-- button out of what a Helldiver is told to do while it is held, by the game's bindings. The D-pad also
-- enters stratagems, and those outputs are never touched.
local M = {}

local function g(name) return rawget(_G, name) end

-- The choices of stim_pad, as the buttons' names in the engine.
M.BUTTONS = { dpad_up = "d_up", dpad_down = "d_down", dpad_left = "d_left", dpad_right = "d_right", r3 = "right_thumb" }
M.ALL = { "a", "b", "x", "y", "left_shoulder", "right_shoulder", "left_trigger", "right_trigger", "left_thumb",
	"right_thumb", "back", "start", "d_up", "d_down", "d_left", "d_right" }

-- Outputs of the game's controller bindings (lua/settings/controller_settings.lua) and what they turn into in
-- the inputs of a Helldiver (InputComponent.update_masters). Amounts go to 0, the rest to false.
M.FIELDS = {
	communication_yes = { "communication_yes" }, communication_no = { "communication_no" },
	communication_stay = { "communication_stay" }, communication_move = { "communication_move" },
	interact = { "interact" }, interact_button = { "interact_button" }, melee = { "melee" }, reload_pressed = { "reload" },
	throw = { "throw", "throw_amount" }, fire_button = { "fire", "fire_auto", "fire_amount" },
	sprint_button = { "sprint", "sprint_amount" }, dodge_button = { "dodge" }, map_button = { "map" },
	switch_weapon_down = { "switch_weapon" }, switch_weapon_up = { "switch_weapon" },
}

local S = { button = nil, read = false, owner = nil, down = false, was = {}, queue = {}, learned = nil }
M.S = S

function M.setup(choice)
	S.button = M.BUTTONS[choice]
	S.read, S.owner, S.down, S.was, S.queue, S.learned = false, nil, false, {}, {}, nil
end

local function pad_of(n)
	local list = g("Pads")
	local pad = type(list) == "table" and list[n] or nil
	if not pad then return nil end
	local ok, on = pcall(pad.active)
	return ok and on and pad or nil
end

local function down(pad, button)
	local ok, level = pcall(function() return pad.button(pad.button_index(button)) end)
	return ok and type(level) == "number" and level > 0.5
end

-- The controller input of the bind, for the loader: whether the button is held, by the player who pressed it
-- last (S.owner). Another player's press while it is held comes up for a frame first, so it fires too.
function M.poll(numbers)
	S.read = true
	local now = {}
	for _, n in ipairs(numbers) do
		local pad = S.button and pad_of(n)
		if pad and down(pad, S.button) then
			now[n] = true
			if not S.was[n] then S.queue[#S.queue + 1] = n end
		end
	end
	S.was = now
	if #S.queue > 0 then
		if S.down then
			S.down = false
			return false
		end
		S.owner, S.down = table.remove(S.queue, 1), true
		return true
	end
	S.down = S.owner ~= nil and now[S.owner] == true
	return S.down
end

local function held(pad)
	local out = {}
	for _, b in ipairs(M.ALL) do if down(pad, b) then out[#out + 1] = b end end
	return out
end

-- Buttons set in Obsidian are not told to the mod: the ones held each time the bind fires are the bind and
-- whatever else is held, so what every time has in common is the bind.
local function learn(pad)
	local now = held(pad)
	if #now == 0 then return end
	local both = {}
	for _, b in ipairs(S.learned or {}) do
		for _, c in ipairs(now) do if b == c then both[#both + 1] = b end end
	end
	S.learned = #both > 0 and both or now
end

-- The pad number the bind fired on.
function M.presser(numbers)
	if S.read then return S.owner end
	for _, moved in ipairs({ "any_pressed", "any_released" }) do
		for _, n in ipairs(numbers) do
			local pad = pad_of(n)
			local ok, button = pcall(function() return pad[moved]() end)
			if ok and button then
				learn(pad)
				return n
			end
		end
	end
	for _, n in ipairs(numbers) do
		local pad = pad_of(n)
		if pad and #held(pad) > 0 then return n end
	end
	return nil
end

-- The buttons of the bind that controller `n` holds now, all of them, or nil.
local function bind_held(n)
	local buttons = S.read and { S.button } or S.learned
	local pad = buttons and #buttons > 0 and pad_of(n)
	if not pad then return nil end
	for _, b in ipairs(buttons) do if not down(pad, b) then return nil end end
	return buttons
end

local function bindings(n)
	local ok, rows = pcall(function() return g("InputRebinder"):get("pad" .. n) end)
	if ok and type(rows) == "table" then return rows end
	local settings = g("ControllerSettings")
	return type(settings) == "table" and settings.pad or {}
end

-- Takes the game's actions on the stim button out of `out`, the inputs of the Helldiver on controller `n`.
-- Nothing while the player enters a stratagem.
function M.silence(out, n)
	if type(out) ~= "table" or out.stratagems then return end
	local buttons = bind_held(n)
	if not buttons then return end
	for _, row in ipairs(bindings(n)) do
		for _, b in ipairs(buttons) do
			if row.key == b then
				for _, field in ipairs(M.FIELDS[row.output_name] or {}) do
					out[field] = field:find("_amount$") and 0 or false
				end
			end
		end
	end
end

return M
