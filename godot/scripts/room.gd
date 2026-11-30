extends Node2D
## A strip of maze rooms, side by side, built from the web game's ROOMS templates (data/rooms.json).
## Phase 1 only needs a playground for movement, so this builds one row of rooms joined by
## doorways. The full seeded maze (genMaze) comes in Phase 2 and will reuse the same tile rules.
##
## Tile legend (same as the web, see docs/TECHNICAL.md §3.12):
##   # wall  . air  = platform (hold down to drop)  ~ springy clothesline  ^ rebar  p pit
##   P pulley-plank track  w cracked wall  b dish  T water tank  h stair hut  c coin
## Other markers (enemies, chests, kiosks, dogs...) are ignored until their phase.

const TS := 30
const TCOL := 32
const TROW := 18
const CW := TS * TCOL
const CH := TS * TROW

var tiles: Array = []        # tiles[y][x] = one-character String
var cells: Array = []        # {id, kind, x, art}
var solids: Array = []       # {x,y,w,h, wall|tank|hut|crack|edge}
var oneway: Array = []       # {x,y,w,h, plat|springy|plank, mover?}
var hazards: Array = []
var pits: Array = []
var dishes: Array = []
var coins: Array = []
var lines: Array = []
var bounds := {x0 = 0.0, y0 = -260.0, x1 = 0.0, y1 = 0.0}
var maze := true             # the web's L.maze: turns on the mantle and tile-based safe points

var _dyn: Node2D

func _init() -> void:
	_dyn = Node2D.new()
	_dyn.name = "Moving"
	add_child(_dyn)
	_dyn.draw.connect(_draw_dynamic)

## Build a strip from a list of room templates (dictionaries from rooms.json).
func build(templates: Array) -> void:
	var n := templates.size()
	tiles.clear(); cells.clear(); solids.clear(); oneway.clear(); hazards.clear()
	pits.clear(); dishes.clear(); coins.clear(); lines.clear()
	for y in TROW:
		var row: Array = []
		row.resize(n * TCOL)
		tiles.append(row)
	for c in n:
		var t: Dictionary = templates[c]
		cells.append({id = t.id, kind = t.kind, x = c * CW, art = t.get("art", "")})
		for y in TROW:
			var s: String = t.rows[y]
			for x in TCOL:
				tiles[y][c * TCOL + x] = s[x]
	# carve the doorways between neighbours, close the outer ends (genMaze step 5)
	for c in n:
		var roof: bool = cells[c].kind == "roof" or cells[c].kind == "arena"
		var y0 := 0 if roof else 12
		var left_open := c > 0
		var right_open := c < n - 1
		for side in [[left_open, [0, 1]], [right_open, [30, 31]]]:
			for x in side[1]:
				for y in range(y0, 16):
					tiles[y][c * TCOL + x] = "." if side[0] else "#"
	_build_physics()
	# roofs leave sky above (the web maze uses y0 = -260); a single row of interiors has nothing above
	var sky: bool = cells[0].kind == "roof" or cells[0].kind == "arena"
	bounds = {x0 = 0.0, y0 = -260.0 if sky else 0.0, x1 = float(n * CW), y1 = float(CH)}
	queue_redraw()
	_dyn.queue_redraw()

func _build_physics() -> void:
	var h2 := tiles.size()
	var w2: int = tiles[0].size()
	# walls → merged rectangles (fewer, bigger boxes)
	var used: Array = []
	for y in h2:
		var r: Array = []
		r.resize(w2)
		r.fill(false)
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
			solids.append({x = x * TS, y = y * TS, w = w * TS, h = h * TS, wall = true})
	_runs("=", func(x, y, w): oneway.append({x = x * TS, y = y * TS, w = w * TS, h = 8, plat = true}))
	_runs("~", func(x, y, w):
		oneway.append({x = x * TS, y = y * TS + 10, w = w * TS, h = 6, springy = true, wob = 0.0})
		lines.append({x0 = x * TS - 6, x1 = (x + w) * TS + 6, y = y * TS - 8}))
	_runs("p", func(x, y, w): pits.append({x = x * TS, y = y * TS + 8, w = w * TS, h = TS}))
	_runs("P", func(x, y, w):
		var x0: float = x * TS + 4
		var x1: float = (x + w) * TS - 88
		oneway.append({x = x0, y = y * TS, w = 84, h = 8, plank = true, mover = {x0 = x0, x1 = x1, sp = 80.0, dir = 1, wait = 0.0}}))
	_runs("^", func(x, y, w): hazards.append({x = x * TS, y = (y + 1) * TS - 16, w = w * 3 * 10, h = 16, n = w * 3}))
	# props and pickups (only the ones movement needs)
	for y in h2:
		for x in w2:
			var m: String = tiles[y][x]
			if "EFctdbThx$Klw".find(m) < 0:
				continue
			if m != "w":
				tiles[y][x] = "."
			var px := x * TS
			var py := y * TS
			var fy := _floor_y(x, y + 1)
			match m:
				"w": solids.append({x = px, y = py, w = TS, h = TS, crack = true})
				"c": coins.append({x = px + 15, y = py + 15, taken = false})
				"b": dishes.append({x = px - 8, y = fy - 14, w = 46, h = 14, glint = 0.0})
				"T": solids.append({x = px, y = fy - 58, w = 44, h = 58, tank = true})
				"h": solids.append({x = px, y = fy - 62, w = 78, h = 62, hut = true})
	# closed roof ends get a tall invisible wall, and the world has a ceiling
	for c in cells.size():
		if cells[c].kind != "roof":
			continue
		if c == 0:
			solids.append({x = cells[c].x, y = -1200, w = 60, h = 1200, edge = true})
		if c == cells.size() - 1:
			solids.append({x = cells[c].x + CW - 60, y = -1200, w = 60, h = 1200, edge = true})
	solids.append({x = -60, y = -1260, w = cells.size() * CW + 120, h = 60, edge = true})

func _solid(x: int, y: int) -> bool:
	return y >= 0 and y < tiles.size() and x >= 0 and x < tiles[0].size() and tiles[y][x] == "#"

func _floor_y(x: int, y: int) -> int:
	for yy in range(y, tiles.size()):
		var t: String = tiles[yy][x]
		if t == "#" or t == "=" or t == "w":
			return yy * TS
	return tiles.size() * TS

## calls f(x, y, width) for each horizontal run of `ch`, never crossing a room edge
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

## tileAt(x, y) on the web: the tile under a world position
func tile_at(x: float, y: float) -> String:
	var ty := int(floor(y / TS))
	var tx := int(floor(x / TS))
	if ty < 0:
		return "."
	if ty >= tiles.size():
		return "#"
	if tx < 0 or tx >= tiles[ty].size():
		return "#"
	return tiles[ty][tx]

## a standing spot near the left end of the strip (top-left of Nour's 20×34 box)
func spawn_point() -> Vector2:
	for col in range(3, 12):
		for row in range(4, TROW):
			var t: String = tiles[row][col]
			if (t == "#" or t == "=") and tiles[row - 1][col] == "." and tiles[row - 2][col] == ".":
				return Vector2(col * TS + 5, row * TS - 34)
	return Vector2(5 * TS, 2 * TS)

func cell_at(x: float) -> Dictionary:
	return cells[clampi(int(x / CW), 0, cells.size() - 1)]

## pulley planks slide back and forth; Nour rides along if standing on one
func update_movers(dt: float, nour) -> void:
	var moved := false
	for o in oneway:
		if not o.has("mover"):
			continue
		var m: Dictionary = o.mover
		var nx: float = o.x
		if m.wait > 0:
			m.wait -= dt
		else:
			nx = clampf(o.x + m.dir * m.sp * dt, m.x0, m.x1)
			if nx == m.x0 or nx == m.x1:
				m.dir *= -1
				m.wait = 0.7
		var dx: float = nx - o.x
		o.x = nx
		if is_same(nour.on, o):
			nour.x += dx
		moved = true
	for o in oneway:
		if o.get("springy", false) and o.wob > 0:
			o.wob = maxf(0.0, o.wob - dt * 3)
			moved = true
	for d in dishes:
		if d.glint > 0:
			d.glint = maxf(0.0, d.glint - dt * 2)
			moved = true
	if moved:
		_dyn.queue_redraw()

func refresh() -> void:
	_dyn.queue_redraw()

# ---------------------------------------------------------------- drawing
# Placeholder art: flat shapes in Downtown colours. The 2.5D facades, room art and lighting
# are ported in Phase 2 (rooms) and Phase 7 (polish).

const C_SKY := Color("2b2347")
const C_SKY_LOW := Color("5a3a5e")
const C_IN := Color("231c2c")
const C_UNDER := Color("15131b")
const C_WALL := Color("3d3449")
const C_WALL_LIP := Color("7a6488")
const C_WALL_IN := Color("2f2838")
const C_PLAT := Color("a0703c")
const C_PIT := Color("09080d")
const C_REBAR := Color("b9a48c")
const C_TANK := Color("8a99a8")
const C_HUT := Color("6b5a52")
const C_DISH := Color("e8f4ff")
const C_COIN := Color("ffd36b")
const C_LINE := Color("e0d6c4")

func _draw() -> void:
	if tiles.is_empty():
		return
	for c in cells:
		var x0: float = c.x
		match c.kind:
			"roof", "arena":
				draw_rect(Rect2(x0, -300, CW, 300 + CH * 0.5), C_SKY)
				draw_rect(Rect2(x0, CH * 0.5 - 300, CW, CH * 0.5 + 300), C_SKY_LOW)
			"in":
				draw_rect(Rect2(x0, -300, CW, CH + 300), C_IN)
			_:
				draw_rect(Rect2(x0, -300, CW, CH + 300), C_UNDER)
	for y in tiles.size():
		for x in tiles[y].size():
			var t: String = tiles[y][x]
			var r := Rect2(x * TS, y * TS, TS, TS)
			match t:
				"#":
					var kind: String = cells[x / TCOL].kind
					draw_rect(r, C_WALL if kind == "roof" or kind == "arena" else C_WALL_IN)
					if y == 0 or tiles[y - 1][x] != "#":
						draw_rect(Rect2(r.position, Vector2(TS, 4)), C_WALL_LIP)
				"w":
					draw_rect(r, C_WALL_IN)
					draw_line(r.position + Vector2(6, 4), r.position + Vector2(18, 16), C_WALL_LIP, 2)
					draw_line(r.position + Vector2(18, 16), r.position + Vector2(12, 28), C_WALL_LIP, 2)
				"=":
					draw_rect(Rect2(r.position, Vector2(TS, 8)), C_PLAT)
				"p":
					draw_rect(Rect2(r.position + Vector2(0, 8), Vector2(TS, TS - 8)), C_PIT)
	for z in hazards:
		for k in z.n:
			var bx: float = z.x + k * 10 + 5
			draw_line(Vector2(bx, z.y + z.h), Vector2(bx + 1, z.y), C_REBAR, 2)
	for s in solids:
		if s.get("tank", false):
			draw_rect(Rect2(s.x, s.y + 8, s.w, s.h - 8), C_TANK)
			draw_rect(Rect2(s.x + 4, s.y, s.w - 8, 10), C_TANK.lightened(0.2))
		elif s.get("hut", false):
			draw_rect(Rect2(s.x, s.y, s.w, s.h), C_HUT)
			draw_rect(Rect2(s.x + 28, s.y + 18, 22, s.h - 18), C_HUT.darkened(0.4))

func _draw_dynamic() -> void:
	for l in lines:
		_dyn.draw_line(Vector2(l.x0, l.y), Vector2(l.x1, l.y), C_LINE, 2)
	for o in oneway:
		if o.get("springy", false):
			var sag: float = 4.0 + o.wob * 6.0
			_dyn.draw_line(Vector2(o.x, o.y), Vector2(o.x + o.w * 0.5, o.y + sag), C_LINE, 2)
			_dyn.draw_line(Vector2(o.x + o.w * 0.5, o.y + sag), Vector2(o.x + o.w, o.y), C_LINE, 2)
		elif o.get("plank", false):
			_dyn.draw_rect(Rect2(o.x, o.y, o.w, o.h), C_PLAT.lightened(0.15))
	for d in dishes:
		_dyn.draw_rect(Rect2(d.x + 4, d.y, d.w - 8, d.h), C_DISH.lerp(Color.WHITE, d.glint))
		_dyn.draw_rect(Rect2(d.x + d.w * 0.5 - 2, d.y + d.h, 4, 6), C_REBAR)
	for c in coins:
		if not c.taken:
			_dyn.draw_circle(Vector2(c.x, c.y), 6, C_COIN)
