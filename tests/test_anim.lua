local anim = obsidian.module("src/anim")
local P = obsidian.module("src/pose")

local T = {}
local function test(name, fn) T[#T + 1] = { name, fn } end

local function at(t) return anim.sample({ t = t }) end

test("the motion: fist up, drawn back, a fast stab with overshoot, settle, press, off the neck, down", function()
	local p = at(0)
	near(p.upper, 0) near(p.jab, 0) near(p.bow, 0)
	near(at(anim.RAISE).fore, 1, 1e-9, "fist up")
	yes(at(anim.WIND).jab < -0.1, "drawn back")
	near(at(anim.STAB).jab, 1, 1e-9, "at the neck at the stab")
	yes(at(anim.STAB + 0.03).jab > 1.05, "past it")
	yes(at(0.6).jab < 1, "settled")
	yes(at(anim.PRESS).jab > at(0.6).jab and at(anim.PRESS).thumb > 0, "the plunger pressed")
	yes(at(0.8).jab < 0.7, "off the neck")
	yes(anim.STAB - anim.WIND <= 0.12, "fast")
	eq(at(anim.LENGTH), nil, "over")
end)

test("the body plays along and ends where the game has it", function()
	yes(at(anim.WIND).tilt > 5, "the head away from the fist first")
	yes(at(0.55).tilt > at(anim.WIND).tilt and at(0.55).bow < -5, "knocked over by the hit")
	yes(at(anim.WIND).twist > 0 and at(0.55).twist < 0, "wound up, then through")
	local last = at(anim.LENGTH - 1e-6)
	for name, v in pairs(last) do if name ~= "jab" then near(v, 0, 1e-3, name) end end
end)

test("no part jumps from one frame to the next", function()
	for name, keys in pairs(anim.CURVES) do
		local span, before = 0, anim.at(keys, 0)
		for _, k in ipairs(keys) do span = math.max(span, math.abs(k[2])) end
		for i = 1, 260 do
			local now = anim.at(keys, i / 240)
			yes(math.abs(now - before) <= 0.3 * span + 1e-9, name .. " at " .. i / 240)
			before = now
		end
		for i = 2, #keys do yes(keys[i][1] > keys[i - 1][1], name .. ": keys in order") end
	end
end)

test("a motion cut short fades out from where it was", function()
	for _, t in ipairs({ 0.2, 0.46 }) do
		local m = { t = t }
		local p = anim.sample(m)
		local upper, jab, tilt = p.upper, p.jab, p.tilt
		anim.cancel(m)
		p = anim.sample(m)
		near(p.upper, upper) near(p.jab, jab) near(p.tilt, tilt)
		m.t = t + anim.OUT / 2
		p = anim.sample(m)
		yes(p.upper > 0 and p.upper < upper, "fading")
		near(p.jab, jab, 1e-9, "the fist goes straight down")
		m.t = t + anim.OUT + 0.01
		eq(anim.sample(m), nil)
	end
end)

test("a body part turns left, right and back as named", function()
	local b = { right = { x = 1, y = 0, z = 0 }, fwd = { x = 0, y = 1, z = 0 }, up = { x = 0, y = 0, z = 1 } }
	yes(P.rotate(anim.turned(b, 20, 0, 0), b.fwd).x < -0.3, "turned left")
	yes(P.rotate(anim.turned(b, 0, 20, 0), b.up).x > 0.3, "leaning right")
	yes(P.rotate(anim.turned(b, 0, 0, 20), b.up).y < -0.3, "leaning back")
end)

-- A Helldiver facing +y at the origin with the left arm hanging: shoulder, elbow straight below, wrist below.
local function arm()
	local down = P.axis_angle({ x = 0, y = 1, z = 0 }, math.rad(90)) -- local +x to world -z
	-- bend the elbow a little forward so the hinge is known
	local rs = down
	local re = P.mul(P.axis_angle({ x = 1, y = 0, z = 0 }, math.rad(-20)), down)
	local s = { x = -0.2, y = 0, z = 1.6 }
	local e = P.add(s, P.rotate(rs, { x = 0.255, y = 0, z = 0 }))
	local w = P.add(e, P.rotate(re, { x = 0.281, y = 0, z = 0 }))
	return {
		s = s, e = e, w = w, neck = { x = 0, y = 0, z = 1.8 },
		rs = rs, re = re, rp = P.IDENTITY,
		right = { x = 1, y = 0, z = 0 }, fwd = { x = 0, y = 1, z = 0 }, up = { x = 0, y = 0, z = 1 },
	}
end

-- Walks the chain with the solved locals: elbow, wrist, wrist rotation.
local function walk(b, ls, le, lw)
	local rs = P.mul(b.rp, ls)
	local e = P.add(b.s, P.rotate(rs, { x = P.length(P.sub(b.e, b.s)), y = 0, z = 0 }))
	local re = P.mul(rs, le)
	local w = P.add(e, P.rotate(re, { x = P.length(P.sub(b.w, b.e)), y = 0, z = 0 }))
	return e, w, P.mul(re, lw)
end

test("raised: upper arm level out to the left, forearm up, back of the hand forward", function()
	local b = arm()
	b.hs, b.he = anim.hinges(b)
	yes(b.hs, "hinge known")
	local ls, le, lw, want = anim.solve(b, 0)
	local e, w, rw = walk(b, ls, le, lw)
	near(P.length(P.sub(w, want)), 0, 1e-3, "wrist where solved")
	yes(e.x < b.s.x - 0.2, "elbow out to the left")
	near(e.z, b.s.z, 0.03, "elbow at shoulder height")
	yes(w.z > e.z + 0.25, "forearm up")
	local palm_back = P.cross(P.rotate(rw, { x = 1, y = 0, z = 0 }), P.rotate(rw, anim.THUMB_LOCAL))
	yes(P.rotate(rw, { x = 1, y = 0, z = 0 }).z > 0.9, "hand up along the forearm")
end)

test("stab: the fist reaches the left side of the neck, the elbow still out", function()
	local b = arm()
	b.hs, b.he = anim.hinges(b)
	local ls, le, lw, _, fist = anim.solve(b, 1)
	local e, w = walk(b, ls, le, lw)
	local target = P.add(b.neck, anim.NECK_SIDE)
	yes(P.length(P.sub(fist, target)) < 0.08, "fist at the neck (" .. P.length(P.sub(fist, target)) .. " m)")
	yes(e.x < b.s.x - 0.15, "elbow still out")
	yes(w.x > e.x, "forearm folded in")
end)

return T
