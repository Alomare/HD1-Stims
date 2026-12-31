local pad = obsidian.module("src/pad")
local stim = obsidian.module("src/stim")

local T = {}
local function test(name, fn)
	T[#T + 1] = { name, function()
		local ok, err = pcall(fn)
		Pads, InputRebinder, ControllerSettings = nil, nil, nil
		pad.setup(nil)
		if not ok then error(err, 0) end
	end }
end

-- A controller as the engine gives it: held is a set of button names.
local function controller(held, off)
	local ids = {}
	for i, b in ipairs(pad.ALL) do ids[b] = i - 1 end
	return {
		held = held, active = function() return not off end,
		button_index = function(name) return ids[name] end,
		button = function(i)
			for name in pairs(held) do if ids[name] == i then return 1 end end
			return 0
		end,
		any_pressed = function() return held.pressed_now end,
		any_released = function() return nil end,
	}
end

local BINDINGS = {
	{ key = "d_up", output_name = "stratagem_up" }, { key = "d_up", output_name = "communication_yes" },
	{ key = "d_up", output_name = "d_up_button" }, { key = "b", output_name = "melee" },
	{ key = "left_trigger", output_name = "throw" }, { key = "left_shoulder", output_name = "stratagems_button" },
}

test("the button fires for the controller it is pressed on", function()
	local one, two = {}, {}
	Pads = { controller(one), controller(two) }
	pad.setup("dpad_up")
	eq(pad.poll({ 1, 2 }), false)
	two.d_up = true
	eq(pad.poll({ 1, 2 }), true)
	eq(pad.presser({ 1, 2 }), 2)
	eq(pad.poll({ 1, 2 }), true, "held")
	two.d_up = nil
	eq(pad.poll({ 1, 2 }), false)
	one.d_up = true
	eq(pad.poll({ 1, 2 }), true)
	eq(pad.presser({ 1, 2 }), 1)
end)

test("a press while another player holds the button fires too", function()
	local one, two = { d_up = true }, {}
	Pads = { controller(one), controller(two) }
	pad.setup("dpad_up")
	eq(pad.poll({ 1, 2 }), true)
	two.d_up = true
	eq(pad.poll({ 1, 2 }), false, "up for a frame, so the bind can go down again")
	eq(pad.poll({ 1, 2 }), true)
	eq(pad.presser({ 1, 2 }), 2)
end)

test("off, no controller, and a controller of nobody here never fire", function()
	Pads = { controller({ d_up = true }), controller({ d_up = true }, true) }
	pad.setup("off")
	eq(pad.poll({ 1 }), false)
	pad.setup("dpad_up")
	eq(pad.poll({}), false)
	eq(pad.poll({ 2 }), false, "unplugged")
	eq(pad.poll({ 9 }), false, "unknown")
end)

test("the held button loses the action of the game, and stratagem input stays", function()
	Pads = { controller({ d_up = true }) }
	InputRebinder = { get = function(_, name) return name == "pad1" and BINDINGS or nil end }
	pad.setup("dpad_up")
	pad.poll({ 1 })
	local out = { communication_yes = true, communication_no = true, stratagem_up = true, up = true, melee = true }
	pad.silence(out, 1)
	eq(out.communication_yes, false)
	eq(out.communication_no, true, "another button")
	eq(out.stratagem_up, true)
	eq(out.up, true, "menus")
	eq(out.melee, true)
	out = { stratagems = true, stratagem_up = true, communication_yes = true }
	pad.silence(out, 1)
	eq(out.communication_yes, true, "nothing touched while a stratagem is entered")
	eq(out.stratagem_up, true)
end)

test("the button up leaves everything to the game", function()
	Pads = { controller({}) }
	ControllerSettings = { pad = BINDINGS }
	pad.setup("dpad_up")
	pad.poll({ 1 })
	local out = { communication_yes = true }
	pad.silence(out, 1)
	eq(out.communication_yes, true)
end)

test("buttons set in Obsidian are learned from the presses", function()
	local held = { left_trigger = true, b = true, pressed_now = 1 }
	Pads = { controller({}), controller(held) }
	ControllerSettings = { pad = BINDINGS }
	pad.setup("dpad_up")
	eq(pad.presser({ 1, 2 }), 2, "the controller with a press")
	held.left_trigger = nil
	eq(pad.presser({ 1, 2 }), 2)
	held.left_trigger = true
	local out = { melee = true, throw = true, throw_amount = 1 }
	pad.silence(out, 2)
	eq(out.melee, false, "the bind")
	eq(out.throw, true, "only held along with it once")
	eq(out.throw_amount, 1)
end)

test("a pause, and the open menu of a player, keep the stim of that player out", function()
	eq(stim.menu_over({ active_screen = { user_pad_number = 2 } }, 2, false), true, "their menu")
	eq(stim.menu_over({ active_screen = { user_pad_number = 2 } }, 1, false), false, "the menu of another player")
	eq(stim.menu_over({ active_screen = {} }, 1, false), true, "a menu of nobody in particular")
	eq(stim.menu_over({}, 1, false), false, "no menu")
	eq(stim.menu_over({}, 1, true), true, "paused")
	eq(stim.menu_over(nil, 1, false), false)
end)

test("a stim stands still while the game is paused", function()
	eq(stim.step(0.016, 0, true), 0)
	eq(stim.step(0.016, 0.008, false), 0.008, "slow motion")
	eq(stim.step(0.016, nil, false), 0.016)
	eq(stim.step(nil, nil, false), 0.016)
end)

test("menus, the chat and scenes keep the stim out", function()
	eq(stim.listens({ has_focus = true, input_data = { is_active = true } }), true)
	eq(stim.listens({ has_focus = false, input_data = { is_active = true } }), false)
	eq(stim.listens({ has_focus = true, input_data = { is_active = false } }), false, "a menu in front")
	eq(stim.listens({ has_focus = true, character_input_disabled = true }), false)
	eq(stim.listens({ has_focus = true }, { active = true }), false, "typing")
	eq(stim.listens({ has_focus = true }, { active = false }), true)
end)

return T
