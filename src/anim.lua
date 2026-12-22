-- The stim motion, in the user's drawing: the left upper arm comes out level to the side with the
-- forearm up and the fist raised, back of the hand forward (the arm at 90 degrees); the forearm folds in
-- so the fist stabs the left side of the neck, the elbow staying out; the arm goes from there down to the
-- game's pose. Around it the body plays along: the head tilts away to bare the neck and the fist draws
-- back before the stab, the hit knocks the head and the shoulders over and dips the gun hand, the fist
-- settles and pushes the plunger, comes off the neck, and the body straightens up (CURVES). The game has
-- no such animation, so the bones are turned on top of whatever the game plays, just before
-- World.update_scene of the game world (the bones then hold the animation of this frame; a turn set later
-- isn't drawn, as Eyes of Liberty found for its aim pose), and given back right after it: the game's code
-- never reads the pose, so shots fired meanwhile leave the gun as without a stim. Every machine poses
-- every Helldiver it shows, so other players see it too (late by the lobby).
--
-- Bones (checked in game, 2026-11-21): l_shoulder -> l_elbow (0.255 m) -> l_wrist (0.281 m), each bone
-- along its local +x; the thumb root sits at local (0.049, -0.039, -0.051) of the wrist; fingers are
-- l_finger_<name><1..3>.
local P = obsidian.module("src/pose")

local M = {}

local function g(name) return rawget(_G, name) end

-- Timeline in seconds: the fist is up at RAISE and drawn back at WIND, the stim takes effect at STAB (unless
-- the motion was cut short before), the plunger is down at PRESS, the fist leaves the neck at RELEASE, and
-- the last of the arm is back in the game's pose at LENGTH.
M.RAISE = 0.30
M.WIND = 0.41
M.STAB = 0.50
M.PRESS = 0.66
M.RELEASE = 0.73
M.LENGTH = 1.05
M.FREE = 0.80    -- the Helldiver moves at full speed again (src/stim.lua), the arm on the way down
M.OUT = 0.18     -- blend back to the game's pose when cut short

-- Directions in the Helldiver's axes (x right, y forward, z up). The upper arm points ELBOW from the
-- shoulder when raised, ELBOW_STAB at the stab (a little forward and in, so the fist reaches the neck).
M.ELBOW = { x = -1, y = 0.12, z = -0.05 }
M.ELBOW_STAB = { x = -0.85, y = 0.4, z = -0.1 }
-- The forearm points FIST_UP when raised; at the stab it points at NECK_SIDE (metres from the neck node),
-- and the fist (FIST metres past the wrist) lands there.
M.FIST_UP = { x = 0.05, y = 0.1, z = 1 }
-- The neck node sits about 0.16 m behind the shoulders (measured 2026-11-21), so the stab lands well in
-- front of it, under the jaw, where the fist shows past the shoulder armour from the game camera.
M.NECK_SIDE = { x = -0.13, y = 0.13, z = 0.04 }
M.FIST = 0.09
M.THUMB_LOCAL = P.normalize({ x = 0, y = -0.039, z = -0.051 })
-- Fingers close into a fist: each joint turns CURL degrees about CURL_AXIS (local).
M.CURL = 75
M.CURL_AXIS = { x = 0, y = 0, z = 1 }
M.FINGERS = { "index", "middle", "ring", "pinky" }

local X = { x = 1, y = 0, z = 0 }

local function smooth(x)
	x = math.max(0, math.min(1, x))
	return x * x * (3 - 2 * x)
end

-- How each part moves: keys { time, value, ease into it }, the value held before the first and after the
-- last. Eases: s (smooth, the default), i (gathers speed), o (starts at full speed and lands softly).
-- upper, fore and hand: how far that part of the arm is in the stim pose, the forearm and the hand trailing
-- the upper arm. jab: from the raised fist (0) to the neck (1), past either end while drawn back or pushed in.
-- The rest are degrees on top of the game's pose: twist (to the left), lean (to the right) and bow (back) of
-- the torso; turn, tilt and nod, the same of the head; off, the gun arm; thumb, on the plunger.
M.CURVES = {
	upper = { { 0, 0 }, { 0.26, 1 }, { 0.75, 1 }, { 0.98, 0 } },
	fore = { { 0.03, 0 }, { M.RAISE, 1 }, { M.RELEASE, 1 }, { 1.02, 0 } },
	hand = { { 0.05, 0 }, { 0.33, 1 }, { M.RELEASE, 1 }, { M.LENGTH, 0 } },
	jab = { { 0.28, 0 }, { M.WIND, -0.22 }, { M.STAB, 1, "i" }, { 0.53, 1.08, "o" }, { 0.58, 0.97 }, { 0.61, 0.97 },
		{ M.PRESS, 1.05 }, { M.RELEASE, 1.02 }, { 0.80, 0.62, "o" }, { M.LENGTH, 0.3 } },
	twist = { { 0.15, 0 }, { M.WIND, 7 }, { M.STAB, 1, "i" }, { 0.55, -9, "o" }, { 0.70, -6 }, { 1.0, 0 } },
	lean = { { 0.10, 0 }, { M.WIND, -3 }, { M.STAB, 0, "i" }, { 0.55, 6, "o" }, { 0.70, 4 }, { 1.0, 0 } },
	bow = { { 0.05, 0 }, { M.WIND, 3 }, { M.STAB, 0, "i" }, { 0.55, -9, "o" }, { 0.70, -6 }, { 0.87, 2 }, { M.LENGTH, 0 } },
	turn = { { 0.10, 0 }, { M.WIND, -12 }, { M.STAB, -12 }, { 0.55, -18, "o" }, { 0.72, -10 }, { 1.0, 0 } },
	tilt = { { 0.10, 0 }, { M.WIND, 10 }, { M.STAB, 10 }, { 0.54, 20, "o" }, { 0.62, 14 }, { 0.72, 13 }, { 0.88, -2 }, { M.LENGTH, 0 } },
	nod = { { M.STAB, 0 }, { 0.55, -10, "o" }, { 0.64, -5 }, { 0.72, -5 }, { 0.87, 6 }, { M.LENGTH, 0 } },
	off = { { M.STAB, 0 }, { 0.55, -10, "o" }, { 0.70, -4 }, { 1.0, 0 } },
	thumb = { { 0.20, 0 }, { M.WIND, -30 }, { 0.60, -30 }, { M.PRESS, 25, "o" }, { M.RELEASE, 25 }, { 0.90, 0 } },
}

local EASE = {
	s = smooth,
	i = function(x) return x * x end,
	o = function(x) return 1 - (1 - x) * (1 - x) end,
}

function M.at(keys, t)
	local last = keys[1]
	if t <= last[1] then return last[2] end
	for i = 2, #keys do
		local k = keys[i]
		if t < k[1] then
			return last[2] + (k[2] - last[2]) * EASE[k[3] or "s"]((t - last[1]) / (k[1] - last[1]))
		end
		last = k
	end
	return last[2]
end

-- A motion: { t = seconds in }, cut short with M.cancel. Answers the curves now (one table a motion, filled
-- again each time), or nil when over. A motion cut short keeps the values of that moment and fades out.
function M.sample(m)
	local t, k = m.t, 1
	if m.cut then
		k = smooth(1 - (t - m.cut) / M.OUT)
		if k <= 0 then return nil end
		t = m.cut
	elseif t >= M.LENGTH then
		return nil
	end
	local p = m.pose
	if not p then p = {} m.pose = p end
	for name, keys in pairs(M.CURVES) do p[name] = M.at(keys, t) * k end
	if m.cut then p.jab = M.at(M.CURVES.jab, t) end
	return p
end

function M.cancel(m)
	if not m.cut then m.cut = m.t end
end

local function axes(b, v)
	return P.add(P.add(P.scale(b.right, v.x), P.scale(b.fwd, v.y)), P.scale(b.up, v.z))
end

-- The arm in the stim pose, in plain numbers. b: world positions s, e, w (shoulder, elbow, wrist) and
-- neck; world rotations rs, re (shoulder, elbow) and rp (the shoulder's parent); the Helldiver's axes
-- right, fwd, up; hs, he: the elbow's hinge in the shoulder's and the elbow's local axes. j: the jab (below 0
-- drawn back, over 1 pushed in).
-- Answers the local rotations of the shoulder, elbow and wrist in the full pose.
function M.solve(b, j)
	local a, l = P.length(P.sub(b.e, b.s)), P.length(P.sub(b.w, b.e))
	local edir = P.normalize(P.lerp(P.normalize(axes(b, M.ELBOW)), P.normalize(axes(b, M.ELBOW_STAB)), j))
	local elbow = P.add(b.s, P.scale(edir, a))
	local target = P.add(b.neck, axes(b, M.NECK_SIDE))
	local stab = P.normalize(P.sub(target, elbow))
	local d = P.normalize(P.lerp(P.normalize(axes(b, M.FIST_UP)), stab, j))
	local wrist = P.add(elbow, P.scale(d, l))
	local hinge = P.hinge(b.s, elbow, wrist) or P.normalize(P.cross(edir, b.up))
	local rs = P.align(X, b.hs, edir, hinge)
	local re = P.align(X, b.he, d, hinge)
	-- The hand along the forearm, palm to the back: the back of the hand faces forward.
	local rw = P.align(X, M.THUMB_LOCAL, d, P.cross(d, P.scale(b.fwd, -1)))
	return P.mul(P.conj(b.rp), rs), P.mul(P.conj(rs), re), P.mul(P.conj(re), rw), wrist, P.add(wrist, P.scale(d, M.FIST))
end

-- The hinge of the arm as it stands, in the shoulder's and the elbow's local axes, or nil when the arm
-- is too straight to tell.
function M.hinges(b)
	local n = P.cross(P.sub(b.e, b.s), P.sub(b.w, b.e))
	if P.length(n) < 1e-4 then return nil end
	n = P.normalize(n)
	return P.rotate(P.conj(b.rs), n), P.rotate(P.conj(b.re), n)
end

-- Engine glue -------------------------------------------------------------------------------------------

local function vec(v) return { x = v.x, y = v.y, z = v.z } end
local function quat(Q, q)
	local x, y, z, w = Q.to_elements(q)
	return { x = x, y = y, z = z, w = w }
end
local function to_q(Q, q) return Q.from_elements(q.x, q.y, q.z, q.w) end

local hinge_cache = setmetatable({}, { __mode = "k" }) -- unit -> { hs, he }
local written = {} -- unit -> { [node] = { was, now } }

-- Every unit drawn with the Helldiver: the body pieces skinned to its bones and what is linked under it.
local function linked(api, avatar)
	local U = g("Unit")
	local list, seen = {}, { [avatar] = true }
	local function add(u)
		if u ~= nil and not seen[u] and U.alive(u) then
			seen[u] = true
			list[#list + 1] = u
			local kids = {}
			pcall(U.children, u, kids)
			for _, k in ipairs(kids) do add(k) end
		end
	end
	local slaves = api.game.slaves and api.game.slaves("customization")
	local c = slaves and slaves[avatar]
	local s = c and c.state
	if type(s) == "table" then
		for _, k in ipairs({ "body_unit", "helmet_unit", "cape_unit", "heavy_armor_unit", "all_terrain_boots_unit" }) do add(s[k]) end
	end
	local kids = {}
	pcall(U.children, avatar, kids)
	for _, k in ipairs(kids) do add(k) end
	return list
end

local function same(a, b)
	return math.abs(a.x - b.x) + math.abs(a.y - b.y) + math.abs(a.z - b.z) + math.abs(a.w - b.w) < 1e-4
end

-- Bones set go back to the game's pose where they still hold the stim pose, after each frame is drawn (and
-- before the next, should a frame have failed): the game leaves
-- bones as they were until it animates them again (Eyes of Liberty, 2026-11-20), so a pose set on top of
-- the last one would pile up.
function M.restore(api, world)
	local U, Q, W = g("Unit"), g("Quaternion"), g("World")
	for unit, nodes in pairs(written) do
		if U.alive(unit) then
			local any = false
			for i, e in pairs(nodes) do
				if same(quat(Q, U.local_rotation(unit, i)), e.now) then
					U.set_local_rotation(unit, i, to_q(Q, e.was))
					any = true
				end
			end
			if any and world then
				W.update_unit(world, unit)
				for _, u in ipairs(linked(api, unit)) do W.update_unit(world, u) end
			end
		end
	end
	written = {}
end

local function set_local(U, Q, unit, i, q)
	local nodes = written[unit]
	if not nodes then nodes = {} written[unit] = nodes end
	if not nodes[i] then nodes[i] = { was = quat(Q, U.local_rotation(unit, i)) } end
	nodes[i].now = q
	U.set_local_rotation(unit, i, to_q(Q, q))
end

-- The Helldiver's axes from the body when it lies (prone, downed): up along the spine (hips to neck),
-- right kept from the root and squared to it, forward their cross (the chest). Standing, the root's axes
-- stay, so the standing pose is as tuned. Prone, the raised arm then lies flat along the ground toward the
-- head. Pure, for tests.
M.LYING = 0.7 -- below this cosine between the spine and the root's up, the Helldiver lies
function M.body_axes(b, hips)
	if not hips then return b end
	local spine = P.normalize(P.sub(b.neck, hips))
	if P.dot(spine, b.up) >= M.LYING then return b end
	local right = P.normalize(P.sub(b.right, P.scale(spine, P.dot(b.right, spine))))
	b.up, b.right, b.fwd = spine, right, P.cross(spine, right)
	return b
end

-- The turn of a body part, degrees in the Helldiver's axes: turn to the left, tilt to the right, back.
function M.turned(b, left, right, back)
	return P.mul(P.axis_angle(b.up, math.rad(left)), P.mul(P.axis_angle(b.fwd, math.rad(right)), P.axis_angle(b.right, math.rad(back))))
end

-- The bones of the body the hit goes through: each pair shares a turn, half each.
M.TORSO = { "spine1", "spine3" }
M.HEAD = { "neck", "head" }
M.LYING_BODY = 0.35 -- share of the body's turns while lying, where there is ground under them

-- Turns a bone by q in world axes, on top of the game's pose. All of a pass read the pose before it.
local function turn_bone(U, Q, unit, name, q)
	if not U.has_node(unit, name) then return end
	local i = U.node(unit, name)
	local parent = U.scene_graph_parent(unit, i)
	if not parent then return end
	set_local(U, Q, unit, i, P.mul(P.conj(quat(Q, U.world_rotation(unit, parent))), P.mul(q, quat(Q, U.world_rotation(unit, i)))))
end

-- Poses one Helldiver by the curves p (M.sample).
function M.pose(api, world, unit, p)
	local U, Q, W = g("Unit"), g("Quaternion"), g("World")
	if not (U.alive(unit) and U.has_node(unit, "l_wrist") and U.has_node(unit, "neck")) then return false end
	W.update_unit(world, unit)
	local si, ei, wi = U.node(unit, "l_shoulder"), U.node(unit, "l_elbow"), U.node(unit, "l_wrist")
	local pi = U.scene_graph_parent(unit, si)
	local root = U.world_rotation(unit, 0)
	local b = {
		neck = vec(U.world_position(unit, U.node(unit, "neck"))),
		right = vec(Q.right(root)), fwd = vec(Q.forward(root)), up = vec(Q.up(root)),
	}
	local up = b.up
	M.body_axes(b, U.has_node(unit, "hips") and vec(U.world_position(unit, U.node(unit, "hips"))) or nil)
	local k = (b.up == up and 1 or M.LYING_BODY) / 2
	local torso, head = M.turned(b, p.twist * k, p.lean * k, p.bow * k), M.turned(b, p.turn * k, p.tilt * k, p.nod * k)
	for _, name in ipairs(M.TORSO) do turn_bone(U, Q, unit, name, torso) end
	for _, name in ipairs(M.HEAD) do turn_bone(U, Q, unit, name, head) end
	turn_bone(U, Q, unit, "r_shoulder", M.turned(b, 0, 0, p.off * k * 2))
	W.update_unit(world, unit)
	b.s, b.e, b.w = vec(U.world_position(unit, si)), vec(U.world_position(unit, ei)), vec(U.world_position(unit, wi))
	b.neck = vec(U.world_position(unit, U.node(unit, "neck")))
	b.rs, b.re = quat(Q, U.world_rotation(unit, si)), quat(Q, U.world_rotation(unit, ei))
	b.rp = pi and quat(Q, U.world_rotation(unit, pi)) or P.IDENTITY
	local hs, he = M.hinges(b)
	local cached = hinge_cache[unit]
	if hs then hinge_cache[unit] = { hs, he } elseif cached then hs, he = cached[1], cached[2] else hs, he = { x = 0, y = 0, z = 1 }, { x = 0, y = 0, z = 1 } end
	b.hs, b.he = hs, he
	local ls, le, lw = M.solve(b, p.jab)
	local now_s, now_e, now_w = quat(Q, U.local_rotation(unit, si)), quat(Q, U.local_rotation(unit, ei)), quat(Q, U.local_rotation(unit, wi))
	set_local(U, Q, unit, si, P.nlerp(now_s, ls, p.upper))
	set_local(U, Q, unit, ei, P.nlerp(now_e, le, p.fore))
	set_local(U, Q, unit, wi, P.nlerp(now_w, lw, p.hand))
	local function curl(name, degrees)
		if not U.has_node(unit, name) then return end
		local i = U.node(unit, name)
		set_local(U, Q, unit, i, P.mul(quat(Q, U.local_rotation(unit, i)), P.axis_angle(M.CURL_AXIS, math.rad(degrees))))
	end
	for _, f in ipairs(M.FINGERS) do
		for n = 1, 3 do curl("l_finger_" .. f .. n, M.CURL * p.hand) end
	end
	curl("l_finger_thumb_1", p.thumb * 0.5)
	curl("l_finger_thumb_2", p.thumb)
	W.update_unit(world, unit)
	for _, u in ipairs(linked(api, unit)) do W.update_unit(world, u) end
	return true
end

-- The game world, where the Helldivers are.
function M.game_world()
	local wm = g("WorldManager")
	if type(wm) ~= "table" then return nil end
	local ok, proxy = pcall(wm.get_world_proxy, wm, "game_world")
	if not ok or not proxy then return nil end
	local got, world = pcall(proxy.get_world, proxy)
	return got and world or nil
end

-- motions: unit -> motion. Runs the pose of each just before the game world's scene update.
function M.start(api, motions, log)
	local failed = false
	local function guard(fn)
		local ok, err = pcall(fn)
		if not ok then
			failed = true
			log("stim motion stopped: " .. tostring(err))
		end
	end
	obsidian.hook("World", "update_scene", function(original, world, ...)
		if failed or (next(motions) == nil and next(written) == nil) or world ~= M.game_world() then return original(world, ...) end
		guard(function()
			if next(written) ~= nil then M.restore(api, world) end
			for unit, m in pairs(motions) do
				local p = M.sample(m)
				if p then M.pose(api, world, unit, p) end
			end
		end)
		local a, b, c = original(world, ...)
		guard(function() M.restore(api, world) end)
		return a, b, c
	end)
end

return M
