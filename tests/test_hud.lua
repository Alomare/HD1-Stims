local hud = obsidian.module("src/hud")
local layout = obsidian.module("src/hud_layout")

local T = {}
local function test(name, fn) T[#T + 1] = { name, fn } end

test("each maximum has its own syringe with that many charges inside the texture, top first", function()
	for n = 1, 4 do
		local s = layout[n]
		eq(#s.segments, n, "charges of " .. n)
		eq(s.sprite, "stims_syringe" .. n)
		for i, c in ipairs(s.segments) do
			yes(c[1] >= 0 and c[2] <= 1 and c[1] < c[2], n .. ": charge " .. i .. " in range")
			if i > 1 then yes(c[1] >= s.segments[i - 1][2], n .. ": charge " .. i .. " below charge " .. (i - 1)) end
		end
		near(s.segments[1][1], 0, 1e-9, "the tip from the top")
		near(s.segments[n][2], 1, 1e-9, "the end to the bottom")
	end
	eq(hud.syringe(9), layout[4], "a maximum past 4 takes the four")
end)

test("the charges of a syringe are all of one height", function()
	for n = 2, 4 do
		local s = layout[n].segments
		for i = 2, n do
			near(s[i][2] - s[i][1], s[1][2] - s[1][1], 1.5 / 256, n .. ": charge " .. i)
		end
	end
end)

test("charges grey out from the top, one per stim used", function()
	local lit = function(count, max)
		local out = {}
		for i, b in ipairs(hud.bands(count, 40, max)) do out[i] = b[5] and "x" or "." end
		return table.concat(out)
	end
	eq(lit(4, 4), "xxxx")
	eq(lit(3, 4), ".xxx", "first stim greys the tip")
	eq(lit(1, 4), "...x", "the end is the last")
	eq(lit(0, 4), "....")
	eq(lit(2, 3), ".xx")
	eq(lit(1, 2), ".x")
	eq(lit(1, 1), "x")
	eq(lit(0, 1), ".")
	local b = hud.bands(4, 40, 4)
	near(b[4][3], 0, 1e-9, "end from the bottom")
	near(b[1][3] + b[1][4], 40, 1e-9, "tip to the top")
end)

-- The mod on a fake of the game's HUD: draws(hud, unit) draws one card and answers the edges it drew.
local function game()
	local hooks, drawn = {}, {}
	local keep = { obsidian.hook, rawget(_G, "Gui"), rawget(_G, "Vector2"), rawget(_G, "Vector3"), rawget(_G, "Color") }
	obsidian.hook = function(target, method, fn) hooks[target .. "." .. method] = fn end
	Vector2 = function(x, y) return { x = x, y = y } end
	Vector3, Color = Vector2, function(a) return a end
	Gui = { bitmap_uv = function(gui, _, _, _, _, size, alpha) drawn[#drawn + 1] = { gui = gui, w = size.x, alpha = alpha } end }
	local strength = {}
	hud.start(function() return 2 end, function(m) error(m) end, function(unit, whole) return strength[unit] or 0 end, 2)
	local function gui(name, w)
		local self = { gui = name, screen_resolution = { width = w, height = 100 } }
		hooks["HdGui.init"](function() end, self, "world", "hud_gui", {})
		return self
	end
	return {
		strength = strength, gui = gui,
		card = function(self, unit)
			for i = #drawn, 1, -1 do drawn[i] = nil end
			hooks["Hud.draw_hud"](function() end, self, 0.016, unit, "name", 1)
			return drawn
		end,
		-- The bands of the syringe drawn on a card; held: the game shows a held stratagem in place of the weapons.
		syringe = function(self, held)
			local n = 0
			self.image = function() n = n + 1 end
			local info = { fade = 1, gui_objects = { images = {} } }
			hooks["Hud.draw_inventory"](function()
				info.gui_objects.images.held_stratagem_icon = held and {} or nil
			end, { hd_gui = self }, 1, 2, 3, 4, info, {})
			return n
		end,
		done = function() obsidian.hook, Gui, Vector2, Vector3, Color = unpack(keep, 1, 5) end,
	}
end

test("the screen edge shows on every state of the card, in the view of the player with the stim", function()
	local t = game()
	local one, two = { hd_gui = t.gui("one", 640) }, { hd_gui = t.gui("two", 320) }
	t.strength.b = 1
	eq(#t.card(one, "a"), 0, "no stim in the first view")
	local d = t.card(two, "b")
	eq(#d, 1, "the second view, with no weapons on the card")
	eq(d[1].gui, "two")
	eq(d[1].w, 320, "as large as the view")
	t.done()
end)

test("the syringe gives way to a held stratagem, as the weapons do", function()
	local t = game()
	local gui = t.gui("one", 640)
	eq(t.syringe(gui, false), 2, "with the weapons")
	eq(t.syringe(gui, true), 0, "with a stratagem in hand")
	eq(t.syringe(gui, false), 2, "after the throw")
	t.done()
end)

return T
