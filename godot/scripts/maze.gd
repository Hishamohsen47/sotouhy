extends RefCounted
## The seeded maze: a line-by-line port of genMaze() in game/index.html (web 0.6.0).
##
## Same seed, same maze as the web game, checked room by room, enemy by enemy, by the
## "maze parity" test against data/maze_reference.json. That only works if every random call
## happens in exactly the same order as on the web, so:
##   - every random number comes from `rng` (never randf()),
##   - keep the order of the steps and of the fields that call R()/RI()/pick(),
##   - pick() on an empty list still uses up one random number (it does on the web too).
##
## Output: a level dictionary like the web's `lv` (solids, oneway, hazards, pits, dishes, coins,
## enemies, chests, kiosks, exits, locks, key, spawn, maze...). scripts/room.gd draws it and
## scripts/nour.gd collides with it.

const Rng = preload("res://autoload/rng.gd")
const DistrictRoutes = preload("res://scripts/district_routes.gd")
const RoutePolicy = preload("res://scripts/route_policy.gd")

const TS := 30
const TCOL := 32
const TROW := 18
const CW := TS * TCOL
const CH := TS * TROW

var rng: Rng
var tiles: Array = []
var cells: Array = []
var cols := 1
var rows := 1
var lv: Dictionary = {}
var taken: Array = []
var marks: Dictionary = {}
var any_col: Array = []
var diff := 0
var di := 0
var grounded_props := false

func _init() -> void:
	for x in range(2, 30):
		if x < 12 or x > 19:
			any_col.append(x)

# ---------------------------------------------------------------- random helpers (R, RI, pick on the web)

func R(a: float, b: float) -> float:
	return a + rng.next() * (b - a)

func RI(a: int, b: int) -> int:
	return int(floor(R(a, b + 1)))

func pick(arr: Array):
	var i := int(floor(rng.next() * arr.size()))
	return arr[i] if i < arr.size() else null

static func jclamp(v: float, a: float, b: float) -> float:
	return a if v < a else (b if v > b else v)

# ---------------------------------------------------------------- genMaze

# Exit specs describe policy choices, never geometry. Keep the old generator
# completely unchanged when no specs are supplied.
static func _valid_exit_specs(district: int, loop: int, specs: Array, count: int) -> bool:
	if specs.size() < 1 or specs.size() > 2 or district < 0 or district >= count:
		return false
	var terminal := RoutePolicy.is_terminal(district)
	if terminal and specs.size() != 1:
		return false
	var destinations := []
	for spec in specs:
		if not spec is Dictionary or not spec.has("to") or not spec.get("regional") is bool or not spec.get("final_signal") is bool or not spec.get("contract") is String:
			return false
		var dest = spec.to
		if terminal:
			if dest != null or spec.regional or spec.final_signal or spec.contract != "":
				return false
			continue
		if not (dest is int or dest is float) or not is_finite(float(dest)) or dest != floorf(float(dest)) or dest < 0 or dest >= count:
			return false
		dest = int(dest)
		var edge := [district, dest]
		var reverse := [dest, district]
		var regional := edge in RoutePolicy.TRANSFERS
		if not regional and not (edge in RoutePolicy.CORE or reverse in RoutePolicy.CORE or edge in RoutePolicy.SHORTCUTS or reverse in RoutePolicy.SHORTCUTS):
			return false
		if spec.regional != regional or (spec.final_signal and (dest != 3 or loop <= 0)):
			return false
		var descriptor := [dest, spec.final_signal]
		if descriptor in destinations or (dest != 3 and destinations.any(func(previous): return previous[0] == dest)):
			return false
		var expected_contract := ""
		if district == 0 and specs.size() == 2 and specs[0].to != specs[1].to:
			expected_contract = "express" if destinations.is_empty() else "supplies"
		if spec.contract != expected_contract:
			return false
		destinations.append(descriptor)
	return true

## data = {rooms, districts, sizes} from data/*.json; seed = run.seed (the web adds di and loop itself)
func generate(district: int, loop: int, seed_value: int, data: Dictionary, surface_drops := false, split_finale := false, regional_exit := -1, courier_shortcut := false, lantern_layout := false, campaign_layout := false, shift_variant := -1, far_exits := false, varied_rooms := false, crossroads := false, exit_specs: Array = []) -> Dictionary:
	var explicit := not exit_specs.is_empty()
	if explicit:
		if not _valid_exit_specs(district, loop, exit_specs, data.districts.size()):
			return {}
		regional_exit = -1
	var split := exit_specs.size() == 2 if explicit else split_finale or district == 0
	di = district
	grounded_props = campaign_layout
	var D: Dictionary = data.districts[di]
	diff = int(D.diff) + loop * 2
	rng = Rng.new((seed_value if seed_value != 0 else 1) + di * 7919 + loop * 104729)
	cols = mini(8, int(data.sizes[di].c) + loop)
	rows = int(data.sizes[di].r)
	if far_exits and regional_exit >= 0:
		rows = maxi(3, rows)
	var N := cols * rows
	_new_level(D)
	# 1. the maze: a randomized depth-first spanning tree, then a few extra links so it loops
	var E := {}
	var plan: Dictionary = {}
	if campaign_layout or (di == 1 and lantern_layout):
		# Reserve an extra column when a shallow gateway has three doors.
		if rows == 2 and regional_exit >= 0:
			cols = maxi(cols, 6)
			N = cols * rows
		var planner := preload("res://scripts/lantern_maze.gd")
		if crossroads:
			plan = DistrictRoutes.build(cols, rows, di, seed_value, split, regional_exit >= 0)
		elif far_exits:
			plan = planner.hall_route(cols, rows, split, regional_exit >= 0) if varied_rooms else planner.far_route(cols, rows, split, regional_exit >= 0, posmod(seed_value, 3))
		else:
			plan = planner.build(cols, rng, split, rows, regional_exit >= 0, shift_variant)
		for link in plan.links:
			E[_ek(link[0], link[1])] = true
	else:
		var seen: Array = []
		seen.resize(N); seen.fill(false)
		var st: Array = [0]
		seen[0] = true
		while st.size() > 0:
			var i: int = st[st.size() - 1]
			var opts: Array = _nb(i).filter(func(j): return not seen[j])
			if opts.is_empty():
				st.pop_back()
				continue
			var j = pick(opts)
			if opts.size() > 1 and rng.next() < 0.4:
				var h: Array = opts.filter(func(k): return absi(k - i) == 1)
				if h.size() > 0:
					j = pick(h)
			seen[j] = true
			E[_ek(i, j)] = true
			st.push_back(j)
		var n_links := 1 + RI(0, 1) + (1 if loop else 0)
		var k := 0
		var t := 0
		while k < n_links and t < 60:
			var i := RI(0, N - 1)
			var j = pick(_nb(i))
			if not E.has(_ek(i, j)):
				E[_ek(i, j)] = true
				k += 1
			t += 1
	var shortcut: Array = []
	if di == 0 and courier_shortcut and not far_exits:
		var candidates := [Vector2i(0, cols), Vector2i(0, 1), Vector2i(1, cols + 1)]
		for pair in candidates:
			if not E.has(_ek(pair.x, pair.y)):
				E[_ek(pair.x, pair.y)] = true
				shortcut = [pair.x, pair.y]
				break
	var adj := func(i: int) -> Array: return _nb(i).filter(func(j): return E.has(_ek(i, j)))
	var adjs: Array = []
	for i in N:
		adjs.append(adj.call(i))
	var dist := _bfs(0, adjs, N)
	var far := func(f: Callable) -> int:
		var b := -1
		for i in range(1, N):
			if dist[i] >= 0 and f.call(i) and (b < 0 or dist[i] > dist[b]):
				b = i
		return b
	# 2. exits: Giza ends on a roof facing the pyramids; Downtown has two, one per route
	var exits: Array = []
	if explicit:
		var primary: int
		if not plan.is_empty():
			primary = plan.exit
		elif D.get("storm", false):
			primary = far.call(func(i): return i < cols and i % cols >= cols - 2)
		else:
			primary = far.call(func(i): return i % cols >= cols - 2)
		if primary <= 0 or primary >= N or dist[primary] < 0:
			return {}
		var exit_cells := [primary]
		if split:
			var alternate: int = plan.alternate if not plan.is_empty() else far.call(func(i): return i != primary and i / cols != primary / cols and not adjs[primary].has(i))
			if alternate <= 0 or alternate >= N or alternate == primary or dist[alternate] < 0:
				alternate = far.call(func(i): return i != primary and i != plan.get("join", -1))
			if alternate <= 0:
				return {}
			exit_cells.append(alternate)
			if not plan.is_empty():
				plan.alternate = alternate
		for i in exit_specs.size():
			var spec: Dictionary = exit_specs[i]
			exits.append({cell = exit_cells[i], to = int(spec.to) if spec.to != null else null,
				final_signal = spec.final_signal, regional = spec.regional, contract = spec.contract})
	elif not plan.is_empty():
		var destination = null if D.get("storm", false) or D.has("ending") else (1 if di == 0 else 3)
		exits.append({cell = plan.exit, to = destination})
		if plan.alternate >= 0:
			exits.append({cell = plan.alternate, to = 2 if di == 0 else 3, final_signal = di != 0})
		if plan.departure >= 0:
			exits.append({cell = plan.departure, to = regional_exit, regional = true})
	elif D.get("storm", false):
		exits.append({cell = far.call(func(i): return i < cols and i % cols >= cols - 2), to = null})
	elif di == 0:
		var a: int = far.call(func(i): return i % cols >= cols - 2)
		var ar := a / cols
		var b: int = far.call(func(i): return i != a and not adjs[a].has(i) and i / cols != ar and i % cols >= cols / 2)
		if b < 0:
			b = far.call(func(i): return i != a and not adjs[a].has(i))
		var s := rng.next() < 0.5
		exits.append({cell = a, to = 1 if s else 2})
		exits.append({cell = b, to = 2 if s else 1})
	else:
		var primary: int = far.call(func(i): return i % cols >= cols - 2)
		exits.append({cell = primary, to = null if D.has("ending") else 3})
		if split_finale:
			var alternate: int = far.call(func(i): return i > 0 and i != primary and i / cols != primary / cols and not adjs[primary].has(i))
			if alternate >= 0:
				exits.append({cell = alternate, to = 3, final_signal = true})
			if regional_exit >= 0:
				var regional: int = far.call(func(i): return i != primary and i != alternate and not adjs[primary].has(i))
				if regional < 0:
					regional = far.call(func(i): return i != primary and i != alternate)
				if regional >= 0:
					exits.append({cell = regional, to = regional_exit, regional = true})
	var is_exit := func(i: int) -> bool:
		for e in exits:
			if e.cell == i:
				return true
		return false
	# 3. dead ends hold treasure; one becomes a locked vault, and its key waits in another branch
	var leaves: Array = []
	for i in range(1, N):
		if adjs[i].size() == 1 and not is_exit.call(i):
			leaves.append(i)
	var vault := -1
	var key_cell := -1
	var vs: Array = leaves.filter(func(i): return not is_exit.call(adjs[i][0]) and adjs[i][0] != 0)
	if surface_drops:
		vs = vs.filter(func(i): return i < cols or i >= cols * 2)
	if plan.is_empty() and vs.size() > 0:
		vault = pick(vs)
		var kc: Array = leaves.filter(func(i): return i != vault)
		var dv := _bfs(vault, adjs, N)
		key_cell = pick(kc) if kc.size() > 0 else far.call(func(i): return i != vault and not is_exit.call(i) and dv[i] > 1)
	# kiosks (teleports): the first room, then the rooms farthest from every kiosk so far
	var kiosk_cells: Array = [0]
	if not plan.is_empty():
		kiosk_cells.append(plan.join)
	var bfs_cache := {}
	var nk := 1 + N / 8
	for _k in nk:
		var b := -1
		var bd := -1
		for i in range(1, N):
			if dist[i] < 0 or kiosk_cells.has(i) or is_exit.call(i) or i == vault or i == key_cell:
				continue
			var d := 1 << 30
			for c in kiosk_cells:
				if not bfs_cache.has(c):
					bfs_cache[c] = _bfs(c, adjs, N)
				d = mini(d, bfs_cache[c][i])
			if d > bd:
				bd = d; b = i
		if b >= 0 and bd >= 3:
			kiosk_cells.append(b)
	# 4. pick a template for every room (mirrored half the time)
	tiles.clear()
	for y in rows * TROW:
		var row: Array = []
		row.resize(cols * TCOL); row.fill("#")
		tiles.append(row)
	cells.clear()
	var river: bool = D.get("river", false)
	var tdi: int = int(D.get("like", di))   # Godot-only districts borrow a web district's room templates
	for i in N:
		var c := i % cols
		var r := i / cols
		if dist[i] < 0:
			cells.append({i = i, c = c, r = r, kind = "closed", tpl = "", art = "", up = false, down = false,
				left = false, right = false, x = c * CW, y = r * CH, col = D.bld[0]})
			continue
		var kind := "roof" if r == 0 else ("under" if r == rows - 1 else "in")
		if D.get("storm", false) and i == exits[0].cell:
			kind = "arena"
		var down: bool = r < rows - 1 and E.has(_ek(i, i + cols))
		var up: bool = r > 0 and E.has(_ek(i, i - cols))
		var opts: Array = data.rooms.filter(func(tp):
			return tp.kind == kind and not (tp.get("noShaft", false) and (down or up)) \
				and (not tp.get("tags", []).has("river") or river) and (not tp.has("dist") or tp.dist.has(float(tdi)) or tp.dist.has(tdi)))
		if river and not down and not up:
			var rv: Array = opts.filter(func(tp): return tp.get("tags", []).has("river"))
			if rv.size() > 0 and rng.next() < 0.4:
				opts = rv
		if kiosk_cells.has(i):
			var kk: Array = opts.filter(func(tp): return tp.rows.any(func(row): return row.contains("K")))
			if kk.size() > 0 and rng.next() < 0.6:
				opts = kk
		var tp: Dictionary = pick(opts)
		var flip := rng.next() < 0.5
		cells.append({i = i, c = c, r = r, kind = kind, tpl = tp.id, art = tp.get("art", ""), flip = flip, up = up, down = down,
			left = c > 0 and E.has(_ek(i, i - 1)), right = c < cols - 1 and E.has(_ek(i, i + 1)), x = c * CW, y = r * CH, col = pick(D.bld)})
		for y in TROW:
			var s: String = tp.rows[y]
			if flip:
				var rev := ""
				for ch in range(s.length() - 1, -1, -1):
					rev += s[ch]
				s = rev
			for x in TCOL:
				tiles[r * TROW + y][c * TCOL + x] = s[x]
	# 5. carve the openings, close the rest
	carve()
	if varied_rooms:
		_carve_varied_connections(seed_value)
		_close_unused_seams()
	if crossroads:
		_carve_district_architecture(seed_value)
	if not plan.is_empty() and surface_drops and plan.fork >= 0:
		_carve_lantern_drop(plan.fork)
	if campaign_layout and di == 8 and not far_exits:
		# The heavyweight trial needs a broad, high-ceilinged basement floor.
		var trial_room: Dictionary = cells[plan.reward]
		for tx in range(17, 28):
			for ty in range(11, 16):
				_set_t(trial_room, tx, ty, ".")
			_set_t(trial_room, tx, 16, "#")
	var drops := _carve_surface_drops(plan) if surface_drops else {}
	# 6. tiles → physics, pits, platforms, hazards and things to find
	tiles_to_level()
	# kiosks and exits first (they matter most), then the treasure
	for i in kiosk_cells:
		var m = mark_or(i, "K", 64, [8, 9, 10, 11, 6] if i == 0 else [24, 7, 22, 9, 26, 5])
		if m:
			lv.kiosks.append({x = m.x - 30, y = m.y - 70, w = 60, h = 70, cell = i, on = i == 0})
	for e in exits:
		var c: Dictionary = cells[e.cell]
		var prefs: Array = [27, 26, 25] if c.kind == "arena" else [25, 24, 26, 23, 27, 7, 8, 6]
		var m = spot(c, prefs + any_col, 48)
		if not m:
			m = spot(c, any_col, 24)
		if explicit and not m:
			return {}
		var door := {x = m.x - 21, y = m.y - 70, w = 42, h = 70, to = e.to, cell = e.cell, bld = {x = c.x, w = CW, top = m.y}}
		if e.get("final_signal", false):
			door.final_signal = true
		if e.get("regional", false):
			door.regional = true
		if explicit:
			door.final_signal = e.final_signal
			door.regional = e.regional
			door.contract = e.contract
		door.zone = {x = door.x - 20, y = door.y - 30, w = 82, h = 100}
		lv.exits.append(door)
	# treasure, the vault and its key
	for i in leaves:
		if i == vault or i == key_cell:
			continue
		_chest_at(cells[i], not plan.is_empty() and i == plan.reward)
	for i in range(1, N):
		if dist[i] >= 0 and not leaves.has(i) and not is_exit.call(i) and rng.next() < 0.18:
			_chest_at(cells[i], false)
	if vault >= 0:
		var v: Dictionary = cells[vault]
		var p: int = adjs[vault][0]
		_chest_at(v, true)
		var lk: Dictionary
		if absi(p - vault) == 1:
			var bx: float = v.x + CW if p > vault else v.x
			var fy: float = v.y + 16 * TS
			lk = {x = bx - 15, y = fy - 4 * TS, w = 30, h = 4 * TS, lock = true, cell = vault}
		else:
			lk = {x = v.x + 13 * TS, y = v.y if p < vault else v.y + 16 * TS, w = 6 * TS, h = TS, lock = true, hatch = true, cell = vault}
		lv.locks.append(lk)
		lv.solids.append(lk)
		var m = mark_or(key_cell, "$", 24, [22, 8, 26, 5, 20])
		if m:
			lv.key = {x = m.x, y = m.y - 26, got = false, cell = key_cell}
	# elite afareet (معلّم) guard the vault and some of the other treasure rooms
	var hp_s := 1 + 0.22 * diff
	for i in leaves:
		if i != vault and (i == key_cell or rng.next() > 0.3 + 0.12 * diff):
			continue
		var c: Dictionary = cells[i]
		var here: Array = lv.enemies.filter(func(e): return not e.get("elite", false) and int(floor(e.x / CW)) == c.c and int(floor((e.y + e.h - 2) / CH)) == c.r)
		var e = pick(here)
		if e == null:
			var p = spot(c, [20, 10, 22, 8, 24, 6], 24)
			if not p:
				continue
			var ab := run_of(int(floor(p.x / TS)), int(p.y / TS) - 1)
			e = _enemy("smoke", jclamp(p.x - 12, ab[0] + 4, maxf(ab[0] + 4, ab[1] - 28)), p.y - 40, 24, 40, 30 * hp_s, 1.0, ab[0] + 4, maxf(ab[0] + 4, ab[1] - 28))
			lv.enemies.append(e)
		e.elite = true
		e.max = roundf(e.max * 2.4)
		e.hp = e.max
		e.trait = pick(["quick", "armor", "fiery"])
		if e.trait == "armor":
			e.armor = 3
	lv.door = lv.exits[0]
	# pigeons over some roofs
	for c in cells:
		if c.kind == "roof" and c.i != 0 and rng.next() < 0.25 + diff * 0.08:
			var n := RI(2, 3 + mini(2, diff))
			var by: float = c.y + R(150, 260)
			for kb in n:
				var bird := {x = c.x + CW + kb * 26, y = by, base_y = by + kb * 8, w = 18, h = 12}
				bird.vx = -R(60, 100)
				bird.phase = R(0, 6)
				lv.birds.append(bird)
	_edges()
	var path_len: int = dist[exits[0].cell]
	lv.len = (path_len + 2) * CW * 0.9
	_spawn()
	lv.maze = {cols = cols, rows = rows, cells = cells, tiles = tiles, adj = adjs, drops = drops, seen = _zeros(N), exits = exits,
		vault = vault, key_cell = key_cell, kiosk_cells = kiosk_cells, dist = dist, courier_shortcut = shortcut, lantern_plan = plan}
	lv.bounds = {x0 = 0.0, y0 = -260.0, x1 = float(cols * CW), y1 = float(rows * CH)}
	lv.boss_pending = D.get("storm", false)
	return lv

## The broadcast tower is one open shaft, with three map floors ordered from bottom to top.
func broadcast_tower(district: Dictionary, layout_variant := 0) -> Dictionary:
	rng = Rng.new(51)
	diff = 2
	di = 3
	cols = 1
	rows = 3
	_new_level(district)
	tiles.clear()
	cells.clear()
	for y in range(rows * TROW):
		var row: Array = []
		for x in TCOL:
			row.append("#" if x == 0 or x == TCOL - 1 or y == rows * TROW - 1 else ".")
		tiles.append(row)
	for floor_index in rows:
		cells.append({i = floor_index, c = 0, r = floor_index, kind = "roof" if floor_index == 0 else "in",
			tpl = "tower_%d" % floor_index, art = "scaffold", flip = false, up = floor_index > 0, down = floor_index < 2,
			left = false, right = false, x = 0, y = floor_index * CH, col = "#534765"})
	tiles_to_level()
	_edges()
	var relays: Array = []
	var stations := [365.0, 460.0, 555.0, 650.0, 555.0, 460.0, 365.0, 270.0]
	for i in stations.size():
		stations[i] += layout_variant * (12.0 if i % 2 == 0 else -8.0)
	for step in range(17):
		var x: float = stations[step % stations.size()]
		var y := float(rows * CH - TS - (step + 1) * 84)
		var platform := {x = x, y = y, w = 112.0, h = 8.0, plank = true, route_platform = "scaffold"}
		if step in [3, 8, 13]:
			platform.mover = {x0 = x - 12.0, x1 = x + 12.0, sp = 34.0, dir = 1, wait = 0.0}
		lv.oneway.append(platform)
		if step in [4, 9, 14]:
			relays.append({x = x + 56.0, y = y, lit = false})
	var summit: Dictionary = lv.oneway.back()
	summit.w = 270.0
	var guard := _enemy("dish", summit.x + 140.0, summit.y - 42.0, 30, 42, 86.0, 1.0, summit.x, summit.x + summit.w - 30)
	guard.beam_len = 0.0
	lv.enemies.append(guard)
	lv.tower_guard = guard
	var door := {x = summit.x + 215.0, y = summit.y - 70.0, w = 42.0, h = 70.0, to = null, cell = 0,
		bld = {x = 0.0, w = CW, top = summit.y}}
	door.zone = {x = door.x - 12.0, y = door.y, w = 66.0, h = 70.0}
	lv.exits.append(door)
	lv.door = door
	lv.spawn = {x = 400.0, y = float(rows * CH - TS - 34)}
	lv.len = float(rows * CH)
	lv.maze = {cols = cols, rows = rows, cells = cells, tiles = tiles, adj = [[1], [0, 2], [1]],
		seen = [0, 0, 1], exits = [{cell = 0}], vault = -1, key_cell = -1, kiosk_cells = [], dist = [2, 1, 0]}
	lv.bounds = {x0 = 0.0, y0 = 0.0, x1 = float(CW), y1 = float(rows * CH)}
	lv.boss_pending = false
	lv.event = ""
	lv.relays = relays
	lv.relays_lit = 0
	return lv

## A single row of rooms side by side, joined by doorways: the Phase 1 playground and the tests.
func strip(templates: Array) -> Dictionary:
	rng = Rng.new(1)
	diff = 0
	di = 0
	cols = templates.size()
	rows = 1
	_new_level({})
	tiles.clear()
	for y in TROW:
		var row: Array = []
		row.resize(cols * TCOL)
		tiles.append(row)
	cells.clear()
	for c in cols:
		var tp: Dictionary = templates[c]
		cells.append({i = c, c = c, r = 0, kind = tp.kind, tpl = tp.id, art = tp.get("art", ""), flip = false, up = false, down = false,
			left = c > 0, right = c < cols - 1, x = c * CW, y = 0, col = "#8e6a52"})
		for y in TROW:
			var s: String = tp.rows[y]
			for x in TCOL:
				tiles[y][c * TCOL + x] = s[x]
	carve()
	tiles_to_level()
	_edges()
	_spawn()
	var sky: bool = cells[0].kind == "roof" or cells[0].kind == "arena"
	lv.maze = {cols = cols, rows = 1, cells = cells, tiles = tiles, adj = [], seen = _zeros(cols), exits = [], vault = -1, key_cell = -1, kiosk_cells = [], dist = []}
	lv.bounds = {x0 = 0.0, y0 = -260.0 if sky else 0.0, x1 = float(cols * CW), y1 = float(CH)}
	return lv

func _new_level(D: Dictionary) -> void:
	lv = {solids = [], oneway = [], hazards = [], dishes = [], coins = [], dogs = [], birds = [], decor = [], lines = [], cables = [],
		teas = [], enemies = [], crates = [], pits = [], chests = [], locks = [], lamps = [], kiosks = [], exits = [], perch = [],
		door = null, key = null, D = D, diff = diff}
	taken.clear()
	marks.clear()

# ---------------------------------------------------------------- step 5: openings

func carve() -> void:
	for c in cells:
		var roof: bool = c.kind == "roof" or c.kind == "arena"
		var y0 := 0 if roof else 12
		for side in [[c.left, [0, 1]], [c.right, [30, 31]]]:
			for x in side[1]:
				for y in range(y0, 16):
					_set_t(c, x, y, "." if side[0] else "#")
		if c.down:
			for x in range(12, 20):
				for y in range(12, 16):
					_set_t(c, x, y, ".")
			for x in range(13, 19):
				_set_t(c, x, 16, "=")
				_set_t(c, x, 17, ".")
		if c.up:
			for x in range(13, 19):
				for y in range(0, 16):
					_set_t(c, x, y, ".")
			var kk := 0
			var y := 13
			while y >= 1:
				var x0 := 15 if kk % 2 else 13
				var x1 := 18 if kk % 2 else 16
				for x in range(x0, x1 + 1):
					_set_t(c, x, y, "=")
				y -= 3
				kk += 1

## Change the playable width of linked rooms without changing coordinate or save IDs.
func _carve_varied_connections(seed_value: int) -> void:
	for cell in cells:
		if cell.kind == "closed":
			continue
		var treatment := posmod(cell.i + seed_value, 3)
		if cell.right and treatment != 2:
			var neighbour: Dictionary = cells[cell.i + 1]
			var ceiling := 9 if treatment == 0 else 12
			for y in range(ceiling, 16):
				for x in range(25, TCOL):
					_set_t(cell, x, y, ".")
				for x in range(0, 7):
					_set_t(neighbour, x, y, ".")
			for x in range(25, TCOL):
				_set_t(cell, x, 16, "#")
			for x in range(0, 7):
				_set_t(neighbour, x, 16, "#")
			if treatment == 1:
				for x in range(26, TCOL):
					_set_t(cell, x, 11, "#")
				for x in range(0, 6):
					_set_t(neighbour, x, 11, "#")
		if cell.up and treatment == 2:
			for y in range(2, 13):
				_set_t(cell, 13, y, "#")
				_set_t(cell, 18, y, "#")
				for x in range(14, 18):
					_set_t(cell, x, y, "=" if y % 4 == 1 and x in [14, 15] else ".")

## Boundary pixels follow the route graph even when a room template contains a decorative gap.
func _close_unused_seams() -> void:
	for cell in cells:
		if cell.kind == "closed":
			continue
		for boundary in [[cell.left, [0, 1]], [cell.right, [TCOL - 2, TCOL - 1]]]:
			if not boundary[0]:
				for x in boundary[1]:
					for y in TROW:
						_set_t(cell, x, y, "#")
		if cell.r < rows - 1 and not cell.down:
			for x in TCOL:
				_set_t(cell, x, TROW - 1, "#")

## The central stairs and the two room seams stay clear. Side bays can get low
## dividers, overhangs and drop-through ledges according to the district profile.
func _carve_district_architecture(seed_value: int) -> void:
	var profile: Array = DistrictRoutes.PROFILES[di]
	var step_width: int = profile[3] + 3
	var span: int = profile[4]
	for cell in cells:
		if cell.kind in ["closed", "arena"] or cell.i == 0:
			continue
		var pattern := posmod(hash([seed_value, di, cell.i]), 4)
		if cell.up:
			for y in range(1, 14):
				for x in range(13, 19):
					_set_t(cell, x, y, ".")
			for y in [1, 4, 7, 10, 13]:
				var first := 13 if (y / 3 + pattern) % 2 == 0 else 19 - step_width
				for x in range(first, first + step_width):
					_set_t(cell, x, y, "=")
		var bank := 4 if pattern % 2 == 0 else 28 - span
		var shelf := 11 - ((pattern + di) % 3)
		if _open_bay(cell, bank, shelf - 2, span, 4):
			for x in range(bank, bank + span):
				_set_t(cell, x, shelf, "=")
			cell.ledge = shelf
		var edge := bank if pattern < 2 else bank + span - 1
		var height: int = 1 if di in [2, 6, 10] else 2
		if _open_bay(cell, edge, 16 - height, 1, height) and _local_tile(cell, edge, 16) == "#":
			for y in range(16 - height, 16):
				_set_t(cell, edge, y, "#")
			cell.divider = height

func _open_bay(cell: Dictionary, x: int, y: int, width: int, height: int) -> bool:
	for tile_y in range(y, y + height):
		for tile_x in range(x, x + width):
			if _local_tile(cell, tile_x, tile_y) != ".":
				return false
	return true

func _local_tile(cell: Dictionary, x: int, y: int) -> String:
	return _t(cell.c * TCOL + x, cell.r * TROW + y)

func _set_t(c: Dictionary, x: int, y: int, v: String) -> void:
	tiles[c.r * TROW + y][c.c * TCOL + x] = v

## Open the ceiling under actual rooftop gaps. Preserve the vault's locked entrance
## and the lower room's playable floor. These drops are separate from two-way shafts.
func _carve_lantern_drop(fork: int) -> void:
	var roof: Dictionary = cells[fork]
	var alley: Dictionary = cells[fork + cols]
	# A visible drop beside the reversible shaft gives the alley a second entry.
	for x in range(8, 11):
		for y in range(12, 17):
			_set_t(roof, x, y, ".")
		_set_t(roof, x, 17, "p")
		for y in range(TROW - 1):
			_set_t(alley, x, y, "." if y < 16 else "#")

func _carve_surface_drops(plan := {}) -> Dictionary:
	var drops := {}
	if rows < 2:
		return drops
	for tx in cols * TCOL:
		if tiles[TROW - 1][tx] != "p":
			continue
		var cell := tx / TCOL
		if not plan.is_empty() and not cells[cell].down:
			# Close roof gaps above unplanned rooms so a fall cannot create a one-way trap.
			tiles[TROW - 1][tx] = "#"
			continue
		if not drops.has(cell):
			drops[cell] = (tx + 0.5) * TS
		for ty in range(TROW, TROW + 12):
			if tiles[ty][tx] == "#":
				tiles[ty][tx] = "."
		# Set a grate over a lower-room hazard directly beneath a surface opening.
		# A player can still intentionally drop through it after landing.
		for ty in range(TROW + 12, TROW * 2):
			var tile: String = tiles[ty][tx]
			if tile in ["#", "=", "~", "P", "D"]:
				break
			if tile in ["p", "^"]:
				if tiles[ty - 1][tx] == ".":
					tiles[ty - 1][tx] = "="
				break
	return drops

# ---------------------------------------------------------------- step 6: tiles → level

func tiles_to_level() -> void:
	var h2 := tiles.size()
	var w2: int = tiles[0].size()
	var used: Array = []
	for y in h2:
		var r: Array = []
		r.resize(w2); r.fill(false)
		used.append(r)
	for y in h2:
		for x in w2:
			if not _solid(x, y) or used[y][x]:
				continue
			var w := 1
			while _solid(x + w, y) and not used[y][x + w]:
				w += 1
			var h := 1
			while y + h < h2:
				var ok := true
				for k in w:
					if not _solid(x + k, y + h) or used[y + h][x + k]:
						ok = false
						break
				if not ok:
					break
				h += 1
			for yy in range(y, y + h):
				for k in w:
					used[yy][x + k] = true
			lv.solids.append({x = x * TS, y = y * TS, w = w * TS, h = h * TS, wall = true})
	_runs("=", func(x, y, w): lv.oneway.append({x = x * TS, y = y * TS, w = w * TS, h = 8, plat = true}))
	_runs("~", func(x, y, w):
		lv.oneway.append({x = x * TS, y = y * TS + 10, w = w * TS, h = 6, plat = true, clothesline = true})
		lv.lines.append({x0 = x * TS - 6, x1 = (x + w) * TS + 6, y = y * TS - 8}))
	_runs("p", func(x, y, w):
		var cell: Dictionary = cells[(y / TROW) * cols + x / TCOL]
		lv.pits.append({x = x * TS, y = y * TS + 8, w = w * TS, h = TS, surface = cell.kind in ["roof", "arena"]}))
	_runs("P", func(x, y, w):
		var x0: float = x * TS + 4
		var x1: float = (x + w) * TS - 88
		lv.oneway.append({x = x0, y = y * TS, w = 84, h = 8, plank = true, mover = {x0 = x0, x1 = x1, sp = 80.0, dir = 1, wait = 0.0}})
		lv.cables.append({x0 = x * TS - 8, x1 = (x + w) * TS + 8, y = y * TS - 118}))
	_runs("^", func(x, y, w): lv.hazards.append({x = x * TS, y = (y + 1) * TS - 16, w = w * 3 * 10, h = 16, type = "rebar", n = w * 3}))
	var hp_s := 1 + 0.22 * diff
	var crates := 0
	for y in h2:
		for x in w2:
			var m: String = tiles[y][x]
			if "EFctdbThx$Klw".find(m) < 0:
				continue
			var c: Dictionary = cells[(y / TROW) * cols + (x / TCOL)]
			if m != "w":
				tiles[y][x] = "."
			var px := x * TS
			var py := y * TS
			var fy := floor_y(x, y + 1)
			var start: bool = c.i == 0
			match m:
				"w":
					lv.solids.append({x = px, y = py, w = TS, h = TS, crack = true, hp = 2})
				"$", "K":
					if not marks.has(c.i):
						marks[c.i] = {}
					marks[c.i][m] = {x = px + 15, y = fy}
				"E":
					if not start and rng.next() < 0.5 + diff * 0.08:
						var ab := run_of(x, y + 1)
						var r2: float = rng.next()
						var wide: bool = ab[1] - ab[0] >= 240
						if diff >= 1 and wide and r2 < 0.24:
							lv.enemies.append(_enemy("ghoul", jclamp(px, ab[0] + 4, ab[1] - 46), fy - 58, 42, 58, 90 * hp_s, 1.0, ab[0] + 4, ab[1] - 46))
						else:
							var cd := R(0.4, 1.2)
							lv.enemies.append(_enemy("smoke", jclamp(px, ab[0] + 4, maxf(ab[0] + 4, ab[1] - 28)), fy - 40, 24, 40, 30 * hp_s, cd, ab[0] + 4, ab[1] - 28))
				"F":
					if not start and rng.next() < 0.42 + diff * 0.07 * (1.3 if di == 1 else 1.0):
						var sh: bool = diff >= 1 and rng.next() < 0.38
						var kt: bool = not sh and c.kind == "roof" and rng.next() < 0.45
						if kt:
							var cd := R(1, 2)
							lv.enemies.append(_flyer("kite", px, py, 26, 30, 26 * hp_s, cd, c.x + 30, c.x + CW - 60))
						elif sh:
							var cd := R(0.4, 1.2) + 1
							lv.enemies.append(_flyer("shisha", px, py, 28, 44, 36 * hp_s, cd, c.x + 40, c.x + CW - 80))
						else:
							var cd := R(1, 2)
							lv.enemies.append(_flyer("lantern", px, py, 24, 32, 24 * hp_s, cd, c.x + 30, c.x + CW - 60))
				"c":
					lv.coins.append({x = px + 15, y = py + 15, taken = false})
				"t":
					lv.teas.append({x = px + 15, y = fy - 16, taken = false})
				"d":
					if not start and rng.next() < 0.65:
						var ab := run_of(x, y + 1)
						var vx := R(-50, 50)
						if vx == 0.0:
							vx = 40
						lv.dogs.append({x = px, y = fy - 22, w = 34, h = 22, min_x = ab[0] + 10, max_x = ab[1] - 44, vx = vx, face = 1})
				"b":
					lv.dishes.append({x = px - 8, y = fy - 14, w = 46, h = 14, glint = 0.0})
				"T":
					lv.solids.append({x = px, y = fy - 58, w = 44, h = 58, tank = true})
				"h":
					var lit := rng.next() < 0.5
					lv.solids.append({x = px, y = fy - 62, w = 78, h = 62, hut = true, lit = lit})
					var kp := RI(2, 4)
					while kp > 0:
						var bx := px + 6 + kp * 15 + R(0, 5)
						lv.perch.append({x = bx, y = fy - 62, t = R(0, 6)})
						kp -= 1
				"x":
					if crates < 3 and rng.next() < 0.55:
						crates += 1
						lv.crates.append({x = px, y = fy - 26, w = 30, h = 26, broken = false})
				"l":
					if grounded_props:
						if _solid(x, y + 1) or _t(x, y + 1) == "=":
							lv.lamps.append({x = px + 15, y = fy - 38.0, ground_y = fy})
					else:
						lv.lamps.append({x = px + 15, y = maxf(0.0, py - 26.0)})

func _enemy(type: String, x: float, y: float, w: int, h: int, hp: float, cd: float, min_x: float, max_x: float) -> Dictionary:
	var e := {type = type, x = x, y = y, w = w, h = h, hp = hp, max = hp, vx = 0.0, vy = 0.0, face = -1, state = "idle", t = 0.0, cd = cd,
		min_x = min_x, max_x = max_x, flash = 0.0, dead = false}
	e.anim = R(0, 6)
	return e

func _flyer(type: String, x: float, y: float, w: int, h: int, hp: float, cd: float, min_x: float, max_x: float) -> Dictionary:
	var e := _enemy(type, x, y, w, h, hp, cd, min_x, max_x)
	e.home_y = y
	return e

func _edges() -> void:
	# invisible walls above the roofs so nobody wall-jumps around the maze, and a ceiling
	for c in cells:
		if c.r != 0:
			continue
		if not c.left:
			lv.solids.append({x = c.x, y = -1200, w = 60, h = 1200, edge = true})
		if not c.right:
			lv.solids.append({x = c.x + CW - 60, y = -1200, w = 60, h = 1200, edge = true})
	lv.solids.append({x = -60, y = -1260, w = cols * CW + 120, h = 60, edge = true})

func _spawn() -> void:
	var c0: Dictionary = cells[0]
	var sp = null
	for x in [4, 5, 6, 7, 8, 3, 9, 10]:
		var q = spot(c0, [x])
		if q:
			var box := {x = q.x - 10, y = q.y - 34, w = 20, h = 34}
			var blocked := false
			for s in lv.solids:
				if not s.get("wall", false) and _overlap(box, s):
					blocked = true
					break
			if not blocked:
				sp = q
				break
	if sp == null:
		sp = spot(c0, any_col)
	if sp == null:
		sp = {x = 5 * TS + 15, y = 16 * TS}
	lv.spawn = {x = sp.x - 10, y = sp.y - 34}

func _chest_at(c: Dictionary, big: bool) -> void:
	var m = mark_or(c.i, "$", 34, [24, 8, 26, 6, 22, 4])
	if m:
		lv.chests.append({x = m.x - 16, y = m.y - 24, w = 32, h = 24, open = false, big = big, cell = c.i})

# ---------------------------------------------------------------- placement (fits, spot, markOr)

## tile at grid x, y, or "" outside the grid (JavaScript returns undefined there)
func _t(x: int, y: int) -> String:
	if y < 0 or y >= tiles.size() or x < 0 or x >= tiles[y].size():
		return ""
	return tiles[y][x]

func _solid(x: int, y: int) -> bool:
	return _t(x, y) == "#"

func floor_y(x: int, y: int) -> int:
	for yy in range(maxi(y, 0), tiles.size()):
		var t: String = tiles[yy][x]
		if t == "#" or t == "=" or t == "w":
			return yy * TS
	return tiles.size() * TS

func run_of(x: int, y: int) -> Array:
	var fy := floor_y(x, y) / TS
	if fy >= tiles.size() - 1:
		return [x * TS, (x + 1) * TS]
	var ok := func(xx: int) -> bool:
		var t := _t(xx, fy)
		return (t == "#" or t == "=") and not _solid(xx, fy - 1) and not _solid(xx, fy - 2)
	var a := x
	var b := x
	while ok.call(a - 1) and posmod(a - 1, TCOL) != TCOL - 1:
		a -= 1
	while ok.call(b + 1) and (b + 1) % TCOL != 0:
		b += 1
	return [a * TS, (b + 1) * TS]

## a free standing spot: the whole footprint (w px wide, 3 tiles high) is open air on solid ground,
## away from rebar, props and things already placed
func fits(cx: float, fy: float, w: float, solid_only: bool) -> bool:
	var gy := int(fy / TS) - 1
	var x0 := int(floor((cx - w / 2) / TS))
	var x1 := int(floor((cx + w / 2 - 1) / TS))
	var gc := int(floor(cx / TS))
	var t := _t(gc, gy + 1)
	if t != "#" and (t != "=" or solid_only):
		return false
	for xx in range(x0, x1 + 1):
		for k in 3:
			var tt := _t(xx, gy - k)
			if tt != "." and not (k == 2 and tt == "="):
				return false
	for z in lv.hazards:
		if z.x < cx + w / 2 + 20 and z.x + z.w > cx - w / 2 - 20 and absf(z.y + z.h - fy) < 24:
			return false
	for list in [lv.solids, lv.dishes, lv.crates]:
		for o in list:
			if not o.get("wall", false) and o.x < cx + w / 2 + 6 and o.x + o.w > cx - w / 2 - 6 and o.y < fy and o.y + o.h > fy - 90:
				return false
	for r in taken:
		if absf(r.x - cx) < (r.w + w) / 2 + 8 and absf(r.y - fy) < 80:
			return false
	return true

func claim(p: Dictionary, w: float) -> Dictionary:
	taken.append({x = p.x, y = p.y, w = w})
	return p

func spot(c: Dictionary, prefs: Array, w: float = 24):
	for so in [true, false]:
		for x in prefs:
			var gx: int = c.c * TCOL + x
			for y in range(15, 1, -1):
				var fy: float = (c.r * TROW + y + 1) * TS
				if fits(gx * TS + 15, fy, w, so):
					return claim({x = gx * TS + 15, y = fy}, w)
	return null

func mark_or(i: int, k: String, w: float, prefs: Array):
	if marks.has(i) and marks[i].has(k):
		var m: Dictionary = marks[i][k]
		if fits(m.x, m.y, w, false):
			return claim(m, w)
	return spot(cells[i], prefs + any_col, w)

# ---------------------------------------------------------------- graph helpers

func _ek(a: int, b: int) -> String:
	return "%d-%d" % [a, b] if a < b else "%d-%d" % [b, a]

func _nb(i: int) -> Array:
	var c := i % cols
	var r := i / cols
	var o: Array = []
	if c > 0: o.append(i - 1)
	if c < cols - 1: o.append(i + 1)
	if r > 0: o.append(i - cols)
	if r < rows - 1: o.append(i + cols)
	return o

func _bfs(s: int, adjs: Array, n: int) -> Array:
	var d: Array = []
	d.resize(n); d.fill(-1)
	d[s] = 0
	var q: Array = [s]
	var head := 0
	while head < q.size():
		var i: int = q[head]
		head += 1
		for j in adjs[i]:
			if d[j] < 0:
				d[j] = d[i] + 1
				q.append(j)
	return d

func _zeros(n: int) -> Array:
	var a: Array = []
	a.resize(n); a.fill(0)
	return a

func _overlap(a, b) -> bool:
	return a.x < b.x + b.w and a.x + a.w > b.x and a.y < b.y + b.h and a.y + a.h > b.y

func _runs(ch: String, f: Callable) -> void:
	var w2: int = tiles[0].size()
	for y in tiles.size():
		for x in w2:
			if tiles[y][x] != ch or (x > 0 and tiles[y][x - 1] == ch and x % TCOL != 0):
				continue
			var w := 1
			while x + w < w2 and tiles[y][x + w] == ch and (x + w) % TCOL != 0:
				w += 1
			f.call(x, y, w)

## Authored shoreline and highland finales keep every route playable with the starting jump.
func landscape_finale(district: Dictionary, district_id: int, night: int, seed_value: int, layout_variant := 0) -> Dictionary:
	rng = Rng.new(seed_value + district_id * 7919)
	diff = district.diff + night * 2
	di = district_id
	cols = 2
	rows = 1
	_new_level(district)
	tiles.clear()
	cells.clear()
	for y in TROW:
		var row: Array = []
		for x in cols * TCOL:
			row.append("#" if y == TROW - 1 or x == 0 or x == cols * TCOL - 1 else ".")
		tiles.append(row)
	for i in cols:
		cells.append({i = i, c = i, r = 0, kind = "roof", tpl = district.art + str(i), art = "",
			flip = false, up = false, down = false, left = i > 0, right = i == 0,
			x = i * CW, y = 0, col = district.bld[i]})
	tiles_to_level()
	_edges()
	var finish_y := 390.0
	match district.art:
		"harbour":
			for pier in [Vector2(30, 310), Vector2(780, 340), Vector2(1570, 320)]:
				_landscape_deck(pier.x, 390, pier.y)
			_landscape_deck(240, 450, 140)
			_landscape_deck(760, 450, 140)
			_landscape_deck(1060, 450, 140)
			_landscape_deck(1540, 450, 140)
			_landscape_deck(300, 402, 112, "dock", 735.0, 118.0 + 8.0 * layout_variant, 16.0)
			_landscape_deck(1090, 402, 112, "dock", 1515.0, 118.0 - 8.0 * layout_variant, 16.0)
			# The high breakwater takes more jumps, while the lower raft spans the whole bay.
			_landscape_deck(302, 322, 146)
			_landscape_deck(457, 283, 137, "dock", 527, 75, 8)
			_landscape_deck(674, 324, 166)
			lv.coins.append({x = 710.0, y = 302.0, taken = false})
			lv.landmark = {x = 914.0, y = 315.0, w = 72.0, h = 75.0, visited = false}
		"ridge":
			_landscape_deck(30, 390, 240)
			_landscape_deck(212, 315, 155)
			_landscape_deck(335, 246, 150, "rig", 585.0, 80.0, 0.0, 30.0)
			_landscape_deck(715 + 10 * layout_variant, 212 + 8 * layout_variant, 190)
			_landscape_deck(875, 278, 175)
			_landscape_deck(1000, 350, 178)
			for ledge in [Vector2(284, 450), Vector2(514 + 24 * layout_variant, 428), Vector2(787, 450), Vector2(1043 - 18 * layout_variant, 430)]:
				_landscape_deck(ledge.x, ledge.y, 146.0, "wadi_ledge")
			_landscape_deck(1170, 390, 232, "oasis_terrace")
			_landscape_deck(1120, 390, 760)
			lv.teas.append({x = 874.0, y = 432.0, taken = false})
			lv.coins.append({x = 810.0, y = 191.0, taken = false})
			lv.landmark = {x = 1280.0, y = 315.0, w = 105.0, h = 75.0, visited = false}
			lv.enemies.append(_enemy("smoke", 620, 478, 23, 32, 38 + night * 6, 1.0, 390, 780))
		"islands":
			_landscape_deck(30, 390, 260)
			_landscape_deck(255, 450, 120, "quay_steps")
			_landscape_deck(710, 450, 180, "quay_steps")
			_landscape_deck(280, 401, 160, "ferry", 710, 104, 5)
			_landscape_deck(745, 390, 260)
			_landscape_deck(950, 324 - 8 * layout_variant, 205)
			_landscape_deck(1110, 255, 230)
			_landscape_deck(1320, 188, 350, "temple_gallery")
			_landscape_deck(1630, 248, 250)
			_landscape_deck(1128, 386, 194, "quay_steps")
			_landscape_deck(1306 + 14 * layout_variant, 343, 204, "quay_steps")
			_landscape_deck(1500, 302, 180, "quay_steps")
			lv.teas.append({x = 1230.0, y = 363.0, taken = false})
			lv.coins.append({x = 1550.0, y = 166.0, taken = false})
			lv.landmark = {x = 1430.0, y = 120.0, w = 90.0, h = 68.0, visited = false}
			finish_y = 248.0
	var door := {x = 1770.0, y = finish_y - 70.0, w = 42.0, h = 70.0, to = null, cell = 1,
		bld = {x = float(CW), w = CW, top = finish_y}}
	door.zone = {x = door.x - 20.0, y = door.y - 15.0, w = 82.0, h = 85.0}
	lv.door = door
	lv.exits.append(door)
	lv.spawn = {x = 126.0, y = 356.0}
	lv.len = float(cols * CW)
	lv.maze = {cols = cols, rows = rows, cells = cells, tiles = tiles, adj = [[1], [0]], seen = [1, 0],
		exits = [{cell = 1}], vault = -1, key_cell = -1, kiosk_cells = [], dist = [0, 1]}
	lv.bounds = {x0 = 0.0, y0 = 0.0, x1 = float(cols * CW), y1 = float(CH)}
	lv.boss_pending = false
	lv.event = ""
	lv.landscape = district.art
	return lv

func _landscape_deck(x: float, y: float, width: float, style := "stone", end_x := 0.0,
		speed := 0.0, swell := 0.0, rise := 0.0) -> void:
	var deck := {x = x, y = y, w = width, h = 10.0, plank = true, route_platform = style}
	if speed > 0.0:
		deck.mover = {x0 = x, x1 = end_x, sp = speed, dir = 1, wait = 0.0,
			y0 = y, y1 = y - rise, swell = swell, phase = x * 0.01}
	lv.oneway.append(deck)
