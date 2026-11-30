extends Node2D
## The level on screen: holds a level dictionary from scripts/maze.gd (a whole district maze, or a
## strip of rooms for tests), answers Nour's collision questions, and draws it.
##
## Tile legend (same as the web, see docs/TECHNICAL.md §3.12):
##   # wall  . air  = platform (hold down to drop)  ~ springy clothesline  ^ rebar  p pit
##   P pulley-plank track  w cracked wall  b dish  T water tank  h stair hut  c coin  x crate
## Enemies, dogs and pigeons are placed in the data already but only appear in Phase 3.

const MazeGen = preload("res://scripts/maze.gd")
const TS := 30
const TCOL := 32
const TROW := 18
const CW := TS * TCOL
const CH := TS * TROW

var lv: Dictionary = {}
var tiles: Array = []
var cells: Array = []
var solids: Array = []
var oneway: Array = []
var hazards: Array = []
var pits: Array = []
var dishes: Array = []
var coins: Array = []
var lines: Array = []
var bounds := {x0 = 0.0, y0 = -260.0, x1 = 0.0, y1 = 0.0}
var maze := true             # the web's L.maze: turns on the mantle and tile-based safe points
var district: Dictionary = {}

var _dyn: Node2D
var tex_tank: Texture2D = preload("res://sprites/tank.png")
var tex_crate: Texture2D = preload("res://sprites/crate.png")
var tex_icons: Texture2D = preload("res://sprites/icons.png")

func _init() -> void:
	_dyn = Node2D.new()
	_dyn.name = "Moving"
	add_child(_dyn)
	_dyn.draw.connect(_draw_dynamic)

## Phase 1 strip of rooms (still used by the tests)
func build(templates: Array) -> void:
	load_level(MazeGen.new().strip(templates))

func load_level(level: Dictionary) -> void:
	lv = level
	tiles = lv.maze.tiles
	cells = lv.maze.cells
	solids = lv.solids
	oneway = lv.oneway
	hazards = lv.hazards
	pits = lv.pits
	dishes = lv.dishes
	coins = lv.coins
	lines = lv.lines
	bounds = lv.bounds
	district = lv.get("D", {})
	queue_redraw()
	_dyn.queue_redraw()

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

## cellOf(x, y) on the web: which room a world position is in
func cell_of(x: float, y: float) -> int:
	var cols: int = lv.maze.cols
	var c := clampi(int(floor(x / CW)), 0, cols - 1)
	var r := clampi(int(floor(y / CH)), 0, lv.maze.rows - 1)
	return r * cols + c

func cell_at(x: float, y: float = 270.0) -> Dictionary:
	return cells[cell_of(x, y)]

func spawn_point() -> Vector2:
	return Vector2(lv.spawn.x, lv.spawn.y)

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

## a solid was removed (an opened lock): redraw the static layer too
func refresh_all() -> void:
	queue_redraw()
	_dyn.queue_redraw()

# ---------------------------------------------------------------- drawing
# Flat art for now, in each district's own colours (sky gradient, building colours per room).
# The 2.5D facades, room art and lighting come in Phase 7.

const C_IN := Color("231c2c")
const C_UNDER := Color("15131b")
const C_WALL_IN := Color("2f2838")
const C_WALL_UNDER := Color("24202b")
const C_PLAT := Color("a0703c")
const C_PIT := Color("09080d")
const C_REBAR := Color("b9a48c")
const C_HUT := Color("6b5a52")
const C_DISH := Color("e8f4ff")
const C_COIN := Color("ffd36b")
const C_LINE := Color("e0d6c4")
const C_DOOR := Color("ffcf6e")
const C_KIOSK := Color("2fb7a6")
const C_CHEST := Color("a8743a")
const C_LOCK := Color("8d8a86")

func _sky() -> Array:
	var s: Array = district.get("sky", ["#2a1d45", "#9a4560", "#f39a52"])
	return [Color(s[0]), Color(s[1]), Color(s[2])]

func _draw() -> void:
	if tiles.is_empty():
		return
	var sky := _sky()
	for c in cells:
		var x0: float = c.x
		var y0: float = c.y
		match c.kind:
			"roof", "arena":
				# sky gradient: top colour high above, horizon colour at the room's floor
				var top := y0 - 300
				var bot := y0 + CH
				draw_polygon(PackedVector2Array([Vector2(x0, top), Vector2(x0 + CW, top), Vector2(x0 + CW, y0 + CH * 0.45), Vector2(x0, y0 + CH * 0.45)]),
					PackedColorArray([sky[0], sky[0], sky[1], sky[1]]))
				draw_polygon(PackedVector2Array([Vector2(x0, y0 + CH * 0.45), Vector2(x0 + CW, y0 + CH * 0.45), Vector2(x0 + CW, bot), Vector2(x0, bot)]),
					PackedColorArray([sky[1], sky[1], sky[2], sky[2]]))
			"in":
				draw_rect(Rect2(x0, y0, CW, CH), C_IN)
			_:
				draw_rect(Rect2(x0, y0, CW, CH), C_UNDER)
	for y in tiles.size():
		for x in tiles[y].size():
			var t: String = tiles[y][x]
			var r := Rect2(x * TS, y * TS, TS, TS)
			match t:
				"#":
					var c: Dictionary = cells[(y / TROW) * lv.maze.cols + x / TCOL]
					var col: Color
					if c.kind == "roof" or c.kind == "arena":
						col = Color(c.col).darkened(0.35)
					elif c.kind == "in":
						col = C_WALL_IN
					else:
						col = C_WALL_UNDER
					draw_rect(r, col)
					if y > 0 and tiles[y - 1][x] != "#":
						draw_rect(Rect2(r.position, Vector2(TS, 4)), col.lightened(0.35))
				"w":
					draw_rect(r, C_WALL_IN)
					draw_line(r.position + Vector2(6, 4), r.position + Vector2(18, 16), C_REBAR, 2)
					draw_line(r.position + Vector2(18, 16), r.position + Vector2(12, 28), C_REBAR, 2)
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
			draw_texture_rect(tex_tank, Rect2(s.x - 2, s.y - 2, 48, 60), false)
		elif s.get("hut", false):
			draw_rect(Rect2(s.x, s.y, s.w, s.h), C_HUT)
			draw_rect(Rect2(s.x + 28, s.y + 18, 22, s.h - 18), Color("ffcf6e") if s.get("lit", false) else C_HUT.darkened(0.4))
		elif s.get("lock", false):
			draw_rect(Rect2(s.x, s.y, s.w, s.h), C_LOCK)
			var step := 8 if not s.get("hatch", false) else 10
			if s.get("hatch", false):
				for k in range(0, int(s.w), step):
					draw_line(Vector2(s.x + k, s.y), Vector2(s.x + k, s.y + s.h), C_LOCK.darkened(0.3), 1)
			else:
				for k in range(0, int(s.h), step):
					draw_line(Vector2(s.x, s.y + k), Vector2(s.x + s.w, s.y + k), C_LOCK.darkened(0.3), 1)
	for c in lv.get("crates", []):
		draw_texture_rect(tex_crate, Rect2(c.x - 1, c.y - 2, 32, 28), false)
	for d in lv.get("exits", []):
		draw_rect(Rect2(d.x, d.y, d.w, d.h), Color("3a2a1e"))
		draw_rect(Rect2(d.x + 4, d.y + 4, d.w - 8, d.h - 4), C_DOOR.darkened(0.15))
		draw_circle(Vector2(d.x + d.w - 10, d.y + 38), 3, Color("3a2a1e"))

func _icon(id: int, center: Vector2, size: float = 28.0) -> void:
	_dyn.draw_texture_rect_region(tex_icons, Rect2(center - Vector2(size, size) / 2, Vector2(size, size)), Rect2(id * 14, 0, 14, 14))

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
	for k in lv.get("kiosks", []):
		_dyn.draw_rect(Rect2(k.x, k.y + 14, k.w, k.h - 14), C_KIOSK if k.on else C_KIOSK.darkened(0.55))
		_dyn.draw_rect(Rect2(k.x - 6, k.y + 6, k.w + 12, 10), Color("e8643a") if k.on else Color("5a3a30"))
		_dyn.draw_rect(Rect2(k.x + 10, k.y + 26, k.w - 20, 18), Color("ffe6a8") if k.on else Color("3a3440"))
	for c in lv.get("chests", []):
		if c.open:
			_dyn.draw_rect(Rect2(c.x, c.y + 10, c.w, c.h - 10), C_CHEST.darkened(0.4))
		else:
			_dyn.draw_rect(Rect2(c.x, c.y, c.w, c.h), C_CHEST.lightened(0.15) if c.big else C_CHEST)
			_dyn.draw_rect(Rect2(c.x, c.y + 8, c.w, 3), Color("ffd36b"))
	var key = lv.get("key")
	if key and not key.got:
		_dyn.draw_circle(Vector2(key.x, key.y), 9, Color(1, 0.83, 0.42, 0.35))
		_dyn.draw_rect(Rect2(key.x - 8, key.y - 3, 12, 6), C_COIN)
		_dyn.draw_circle(Vector2(key.x + 6, key.y), 5, C_COIN)
	for c in coins:
		if not c.taken:
			_icon(8, Vector2(c.x, c.y), 20)
