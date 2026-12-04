extends Node2D
## The level on screen: holds a level dictionary from scripts/maze.gd (a whole district maze, or a
## strip of rooms for tests), answers Sotouhy's collision questions, and draws it.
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
var _cracked_walls: Array = []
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
	_build_cells()
	refresh_all()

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

## pulley planks slide back and forth; Sotouhy rides along if standing on one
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
		var dy := 0.0
		if m.has("y1"):
			m.phase = fposmod(m.get("phase", 0.0) + dt * 2.7, TAU)
			var ny: float = lerpf(m.y0, m.y1, inverse_lerp(m.x0, m.x1, nx)) + sin(m.phase) * m.get("swell", 0.0)
			dy = ny - o.y
			o.y = ny
		if is_same(nour.on, o):
			nour.x += dx
			nour.y += dy
		moved = true
	for o in oneway:
		if o.get("springy", false) and o.wob > 0:
			o.wob = maxf(0.0, o.wob - dt * 3)
			moved = true
	for d in dishes:
		if d.glint > 0:
			d.glint = maxf(0.0, d.glint - dt * 2)
			moved = true
	if moved or lv.has("landscape"):
		_dyn.queue_redraw()

func refresh() -> void:
	var stop: Dictionary = lv.get("campaign_stop", {})
	if _cells_node and stop.has("deck"):
		var art := _cells_node.get_node_or_null("Cell%d" % int(stop.cell)) as CellArt
		if art and art.landmark.is_empty():
			art.landmark = stop
			art.queue_redraw()
	_dyn.queue_redraw()

## a solid was removed (an opened lock): redraw the static layer too
func refresh_all() -> void:
	_cracked_walls = solids.filter(func(s): return s.get("crack", false))
	queue_redraw()
	_dyn.queue_redraw()

# ---------------------------------------------------------------- drawing
# The rooms themselves (walls, windows, platforms, set pieces) are painted by one scripts/cell_art.gd node
# per room, so only the rooms on screen are drawn. This node draws the props on top: rebar, tanks, huts,
# locks, crates and doors (static), and below in _draw_dynamic the things that move or change.

const CellArt = preload("res://scripts/cell_art.gd")
const DistrictSurfaces = preload("res://scripts/district_surfaces.gd")
const PhotoLandmarks = preload("res://scripts/photo_landmarks.gd")
const KIOSK_FONT_AR = preload("res://fonts/Lalezar-Regular.ttf")
const KIOSK_FONT_EN = preload("res://fonts/ComicNeue-Bold.ttf")
const C_REBAR := Color("b9a48c")
const C_HUT := Color("6b5a52")
const C_DISH := Color("e8f4ff")
const C_LINE := Color(235 / 255.0, 230 / 255.0, 220 / 255.0, 0.8)
const C_PLAT := Color("a0703c")
const LANTERN_GLASS := [Color("ffd36b"), Color("7fe8a0"), Color("ff7a5a"), Color("8fb8ff")]
const PROP_DRAW_MARGIN := 72.0   # Includes ropes, glints, and art that extends beyond collision bounds.
var tex_win: Texture2D = preload("res://sprites/windows.png")
var _cells_node: Node2D
var t := 0.0

func _build_cells() -> void:
	if _cells_node:
		_cells_node.free()
	_cells_node = Node2D.new()
	_cells_node.name = "Cells"
	_cells_node.show_behind_parent = true
	add_child(_cells_node)
	move_child(_cells_node, 0)
	for c in cells:
		if c.kind == "closed":
			continue
		var n := CellArt.new()
		n.name = "Cell%d" % int(c.i)
		_cells_node.add_child(n)
		n.setup(c, lv.maze, district, tex_win)

func _process(dt: float) -> void:
	t += dt
	_dyn.queue_redraw()

func _draw() -> void:
	if tiles.is_empty():
		return
	for cell in cells:
		if cell.kind in ["in", "under"]:
			var lamp := Vector2(cell.x + 88.0, cell.y + 77.0)
			draw_colored_polygon(PackedVector2Array([lamp, lamp + Vector2(-66, 112), lamp + Vector2(73, 112)]), Color(0.85, 0.52, 0.24, 0.055))
			draw_rect(Rect2(lamp - Vector2(7, 3), Vector2(14, 5)), Color("cfa470"))
	for pit in pits:
		if not pit.get("surface", false):
			draw_rect(Rect2(pit.x, pit.y + 3.0, pit.w, 4.0), Color("a45948"))
			continue
		if not pit.get("surface", false) or not lv.maze.get("drops", {}).has(cell_of(pit.x + 1, pit.y)):
			continue
		var lip := Vector2(pit.x + pit.w / 2.0, pit.y - 13.0)
		var color := Color("a9e4d9")
		draw_colored_polygon(PackedVector2Array([lip + Vector2(-18, 12), lip + Vector2(18, 12), lip + Vector2(37, 72), lip + Vector2(-37, 72)]), Color(0.5, 0.83, 0.79, 0.15))
		draw_polyline(PackedVector2Array([lip + Vector2(-8, -4), lip + Vector2(0, 4), lip + Vector2(8, -4)]), Color("182a34"), 5.0)
		draw_polyline(PackedVector2Array([lip + Vector2(-7, -4), lip + Vector2(0, 3), lip + Vector2(7, -4)]), color, 2.0)
	for z in hazards:
		draw_rect(Rect2(z.x, z.y + z.h - 4, z.w, 4), Color("995649"))
		for k in z.n:
			var bx: float = z.x + k * 10 + 5
			draw_line(Vector2(bx, z.y + z.h), Vector2(bx + 1, z.y), C_REBAR, 2)
	for s in solids:
		if s.get("tank", false):
			draw_texture_rect(tex_tank, Rect2(s.x - 2, s.y - 2, 48, 60), false)
		elif s.get("hut", false):
			draw_rect(Rect2(s.x, s.y, s.w, s.h), C_HUT)
			draw_rect(Rect2(s.x, s.y, s.w, 4), C_HUT.lightened(0.2))
			draw_rect(Rect2(s.x + 28, s.y + 18, 22, s.h - 18), Color("ffcf6e") if s.get("lit", false) else C_HUT.darkened(0.4))
		elif s.get("lock", false):
			# a locked steel shutter (or a floor hatch) with a brass padlock, like drawChests() on the web
			var X: float = s.x
			var Y: float = s.y
			draw_rect(Rect2(X, Y, s.w, s.h), Color("5a5e66"))
			if s.get("hatch", false):
				var k := 8
				while k < s.w:
					draw_rect(Rect2(X + k, Y, 2, s.h), Color(0, 0, 0, 0.35)); k += 10
				draw_rect(Rect2(X + s.w / 2 - 7, Y + 8, 14, 12), Color("c9a24a"))
			else:
				var k := 6
				while k < s.h:
					draw_rect(Rect2(X, Y + k, s.w, 2), Color(0, 0, 0, 0.35)); k += 8
				draw_rect(Rect2(X, Y, 2, s.h), Color(1, 1, 1, 0.18))
				draw_rect(Rect2(X + 8, Y + s.h - 44, 14, 12), Color("c9a24a"))
				draw_rect(Rect2(X + 11, Y + s.h - 52, 8, 8), Color("c9a24a"), false, 2)
				draw_rect(Rect2(X + 14, Y + s.h - 40, 2, 4), Color("3a2a10"))
	for c in lv.get("crates", []):
		draw_texture_rect(tex_crate, Rect2(c.x - 1, c.y - 2, 32, 28), false)

func _icon(id: int, center: Vector2, size: float = 28.0) -> void:
	_dyn.draw_texture_rect_region(tex_icons, Rect2(center - Vector2(size, size) / 2, Vector2(size, size)), Rect2(id * 14, 0, 14, 14))

func _r(x: float, y: float, w: float, h: float, c) -> void:
	_dyn.draw_rect(Rect2(x, y, w, h), c if c is Color else Color(c))

func _draw_dynamic() -> void:
	# The canvas transform already accounts for camera motion, zoom and the render resolution.
	var visible_area := (_dyn.get_global_transform_with_canvas().affine_inverse() * get_viewport_rect()).grow(PROP_DRAW_MARGIN)
	var dispatch: Array = lv.get("dispatch_people", [])
	if not dispatch.is_empty():
		_draw_dispatch_location()
	for index in dispatch.size():
		var actor: Dictionary = dispatch[index]
		var at := Vector2(actor.x, 480.0)
		if index == lv.get("dispatch_active", -1):
			var marker := at + Vector2(0, -64)
			_dyn.draw_colored_polygon(PackedVector2Array([marker + Vector2(-5, 0), marker + Vector2(0, -5), marker + Vector2(5, 0), marker + Vector2(0, 5)]), Color("f1ca84"))
		var tint := Color(actor.color)
		var shade := tint.darkened(0.49)
		_dyn.draw_colored_polygon(PackedVector2Array([at + Vector2(-13,-2), at + Vector2(-9,-35), at + Vector2(9,-35), at + Vector2(14,-2)]), shade)
		_dyn.draw_circle(at + Vector2(0,-42), 9, Color("bd856b"))
		match lv.get("dispatch_location", 0):
			0:
				_dyn.draw_arc(at + Vector2(0,-41), 11, PI, TAU, 14, tint, 5)
				_dyn.draw_line(at + Vector2(-8,-43),at + Vector2(-12,-23),tint,4)
				_dyn.draw_rect(Rect2(at + Vector2(-28,-31),Vector2(17,11)), Color("b57948"))
			1:
				_dyn.draw_rect(Rect2(at + Vector2(-8,-33),Vector2(16,29)),tint)
				_dyn.draw_line(at + Vector2(-11,-49),at + Vector2(11,-49),tint,4)
			2:
				_dyn.draw_arc(at + Vector2(0,-44),10,PI,TAU,14,tint,3)
				_dyn.draw_rect(Rect2(at + Vector2(-20,-34),Vector2(10,14)),tint.darkened(0.14))
				_dyn.draw_line(at + Vector2(-15,-35),at + Vector2(-15,-43),tint,2)
	preload("res://scripts/roof_signal.gd").draw_world(_dyn, lv.get("signal_route", {}), t)
	var ardi: Dictionary = lv.get("ardi_site", {})
	if not ardi.is_empty() and not ardi.active:
		var center := Vector2(ardi.x, ardi.y - 1.0)
		_dyn.draw_polyline(PackedVector2Array([center + Vector2(-31, 0), center + Vector2(-9, -5),
			center + Vector2(5, -1), center + Vector2(24, -6), center + Vector2(41, -2)]), Color("9a8264"), 2)
	if lv.has("campaign_stop"):
		var stop: Dictionary = lv.campaign_stop
		if stop.has("deck"):
			_draw_landmark_marker(stop)
		else:
			preload("res://scripts/campaign_sections.gd").draw_stop(_dyn, stop)
	if lv.has("landscape"):
		_draw_landscape(t)
	if lv.has("relays"):
		_draw_broadcast_mast(t)
	for relay in lv.get("relays", []):
		if not visible_area.has_point(Vector2(relay.x, relay.y)):
			continue
		_r(relay.x - 3, relay.y - 24, 6, 24, "514461")
		preload("res://scripts/roof_signal.gd").draw_relay(_dyn, Vector2(relay.x, relay.y - 23), relay.lit, t)
	for l in lines:   # clotheslines sag a little
		if not visible_area.intersects(Rect2(l.x0, l.y, l.x1 - l.x0, 1)):
			continue
		var pts := PackedVector2Array()
		for i in 9:
			var k := i / 8.0
			pts.append(Vector2(lerpf(l.x0, l.x1, k), l.y + 4 * l.get("sag", 8.0) * k * (1 - k)))
		_dyn.draw_polyline(pts, C_LINE, 1.5)
	for o in oneway:
		if not (o.get("springy", false) or o.get("plank", false)):
			continue
		if not visible_area.intersects(Rect2(o.x, o.y, o.w, o.h)):
			continue
		if o.get("springy", false):
			var sag: float = 4.0 + o.wob * 6.0
			_dyn.draw_line(Vector2(o.x, o.y), Vector2(o.x + o.w * 0.5, o.y + sag), C_LINE, 2)
			_dyn.draw_line(Vector2(o.x + o.w * 0.5, o.y + sag), Vector2(o.x + o.w, o.y), C_LINE, 2)
		elif not PhotoLandmarks.draw_deck(_dyn, o) and not DistrictSurfaces.regional_deck(_dyn, o, lv.get("landscape", "")):
			_r(o.x, o.y, o.w, o.h, C_PLAT.lightened(0.15))
			_r(o.x, o.y, o.w, 2, C_PLAT.lightened(0.4))
			match o.get("route_platform", ""):
				"nile":
					_r(o.x + 2, o.y - 6, o.w - 4, 4, "79b8c1")
					for hook in [6, 64]:
						_r(o.x + hook, o.y - 27, 2, 27, "9b9aaa")
				"planter":
					_r(o.x + 6, o.y + 2, o.w - 12, 12, "8f503c")
					for offset in [12, 28, 44, 60]:
						_r(o.x + offset, o.y - 8, 8, 8, "7cb879")
				"scaffold":
					_r(o.x + 5, o.y - 46, 2, 46, "aa96a8")
					_r(o.x + o.w - 7, o.y - 46, 2, 46, "aa96a8")
					for offset in [8, 28, 48, 68]:
						_r(o.x + offset, o.y + 2, 9, 4, "efb55b")
				"maintenance":
					_r(o.x + 4, o.y - 26, 2, 26, "a8d3df")
					_r(o.x + o.w - 6, o.y - 26, 2, 26, "a8d3df")
					_r(o.x + 4, o.y - 24, o.w - 8, 2, "79b9c5")
				"cargo":
					_r(o.x, o.y + 4, o.w, 10, "79523b")
					for stripe in range(6, 76, 14):
						_r(o.x + stripe, o.y + 5, 6, 7, "edaa55")
				"dock":
					_r(o.x, o.y + 4, o.w, 9, "6b524c")
					_r(o.x + 5, o.y - 12, 4, 12, "b2cdc4")
					_r(o.x + o.w - 9, o.y - 12, 4, 12, "b2cdc4")
				"rig":
					_r(o.x, o.y + 5, o.w, 4, "d68b65")
					_r(o.x + 7, o.y - 20, 2, 20, "e2b488")
					_r(o.x + o.w - 8, o.y - 20, 2, 20, "e2b488")
				"ferry":
					_r(o.x + 4, o.y + 6, o.w - 8, 8, "427e82")
					_r(o.x + 8, o.y + 14, o.w - 16, 4, "b37252")
					_r(o.x + 23, o.y - 46, 3, 46, "cda675")
					_dyn.draw_colored_polygon(PackedVector2Array([Vector2(o.x + 27, o.y - 47),
						Vector2(o.x + 27, o.y - 7), Vector2(o.x + 101, o.y - 7)]), Color("e7c9a0"))
				"stone":
					_r(o.x, o.y + 3, o.w, 12, Color(district.bld[0]).darkened(0.4))
					_r(o.x, o.y, o.w, 3, Color(district.bld[0]))
	for d in dishes:
		if not visible_area.intersects(Rect2(d.x, d.y, d.w, d.h)):
			continue
		_r(d.x + 4, d.y, d.w - 8, d.h, C_DISH.lerp(Color.WHITE, d.glint))
		_r(d.x + d.w * 0.5 - 2, d.y + d.h, 4, 6, C_REBAR)
	# cracked walls (secrets): drawn live because they break
	for s in _cracked_walls:
		if not visible_area.intersects(Rect2(s.x, s.y, TS, TS)):
			continue
		var c: Dictionary = cells[cell_of(s.x + 15, s.y + 15)]
		var base := Color(c.col)
		var col := base if c.kind == "roof" or c.kind == "arena" else base.darkened(0.48) if c.kind == "under" else base.darkened(0.3)
		var X: float = s.x
		var Y: float = s.y
		var k := Color(0, 0, 0, 0.45)
		_r(X, Y, TS, TS, col)
		_r(X + 6, Y + 4, 2, 10, k); _r(X + 8, Y + 12, 8, 2, k); _r(X + 16, Y + 14, 2, 10, k); _r(X + 18, Y + 22, 6, 2, k)
		if s.hp < 2:
			_r(X + 20, Y + 2, 2, 8, k); _r(X + 4, Y + 20, 8, 2, k)
		_r(X, Y, TS, 2, Color(1, 240 / 255.0, 200 / 255.0, 0.12))
	var ramadan: bool = lv.get("event", "") == "ramadan"
	var lamps: Array = lv.get("lamps", [])
	for li in lamps.size():
		var l: Dictionary = lamps[li]
		if not visible_area.has_point(Vector2(l.x, l.y)):
			continue
		var iron := Color("534454")
		_r(l.x, l.y - 8, 2, 8, iron)
		if l.has("ground_y"):
			_r(l.x - 12, l.y - 8, 13, 2, iron)
			_r(l.x - 12, l.y - 8, 3, l.ground_y - l.y + 8, iron)
			_r(l.x - 15, l.ground_y - 3, 9, 3, iron)
		if ramadan:   # a fanous: a brass cap, a coloured glass belly, a point below
			var gc: Color = LANTERN_GLASS[li % LANTERN_GLASS.size()]
			var X: float = l.x + 1
			var Y: float = l.y
			_dyn.draw_colored_polygon(PackedVector2Array([Vector2(X - 3, Y), Vector2(X + 3, Y), Vector2(X + 6, Y + 6), Vector2(X + 3, Y + 12), Vector2(X - 3, Y + 12), Vector2(X - 6, Y + 6)]), Color("8a6020"))
			_dyn.draw_colored_polygon(PackedVector2Array([Vector2(X - 2, Y + 2), Vector2(X + 2, Y + 2), Vector2(X + 4, Y + 6), Vector2(X + 2, Y + 10), Vector2(X - 2, Y + 10), Vector2(X - 4, Y + 6)]), gc)
			_dyn.draw_line(Vector2(X, Y + 12), Vector2(X, Y + 15), Color("8a6020"), 1)
		else:
			_r(l.x - 3, l.y, 6, 6, "4a4038" if lv.get("event", "") == "power" else "ffe0a0")
	# exits: a warm beam up into the sky, a glowing door and a bobbing arrow (drawDoor on the web)
	var pulse := 0.6 + 0.4 * sin(t * 4)
	for d in lv.get("exits", []):
		var X: float = d.x
		var Y: float = d.y
		if not visible_area.intersects(Rect2(X - 26, Y - 520, d.w + 52, d.h + 524)):
			continue
		var beam := Color(1, 210 / 255.0, 130 / 255.0, 0)
		_dyn.draw_polygon(PackedVector2Array([Vector2(X + 4, Y + d.h), Vector2(X - 26, Y - 520), Vector2(X + d.w + 26, Y - 520), Vector2(X + d.w - 4, Y + d.h)]),
			PackedColorArray([Color(beam, 0.16 * pulse), beam, beam, Color(beam, 0.16 * pulse)]))
		_r(X - 4, Y - 4, d.w + 8, d.h + 4, "332035")
		_r(X, Y, d.w, d.h, "ffd88a")
		_r(X + 4, Y + 4, d.w - 8, d.h - 4, "52332c")
		_r(X + 8, Y + 8, d.w - 16, 17, "8f5942")
		_r(X + 10, Y + 10, d.w - 20, 13, "ffce87")
		_r(X + d.w * 0.5 - 1, Y + 10, 2, 13, "8f5942")
		_r(X + 8, Y + 31, d.w - 16, d.h - 37, "6d473c")
		_r(X + d.w - 12, Y + 36, 4, 4, "ffd88a")
		var b := sin(t * 5) * 3
		_dyn.draw_colored_polygon(PackedVector2Array([Vector2(X + 21, Y - 14 + b), Vector2(X + 14, Y - 24 + b), Vector2(X + 28, Y - 24 + b)]), Color("ffd88a"))
	# Am Sayed's kiosks: striped awning, lit shelves when found (drawKiosks on the web)
	for k in lv.get("kiosks", []):
		var X: float = k.x
		var Y: float = k.y
		if not visible_area.intersects(Rect2(X, Y, 60, 70)):
			continue
		if district.get("name") == "Downtown":
			_draw_downtown_kiosk(Vector2(X, Y).round(), k.on)
			continue
		_r(X, Y + 14, 60, 56, "2f6e5a")
		for i in 6:
			_r(X - 4 + i * 12, Y + 6, 12, 10, "e8d6a8" if i % 2 else "c0463c")
		_r(X + 6, Y + 20, 48, 30, "ffd88a" if k.on else "1a1420")
		if k.on:
			_r(X + 10, Y + 24, 6, 10, "c0463c"); _r(X + 20, Y + 24, 6, 10, "2fb7a6"); _r(X + 30, Y + 26, 8, 8, "f2a541"); _r(X + 42, Y + 24, 6, 10, "7d9aff")
			var wh := Color(1, 1, 1, 0.75)
			_r(X + 12, Y + 38, 4, 10, wh); _r(X + 24, Y + 40, 4, 8, wh); _r(X + 36, Y + 38, 4, 10, wh)
		else:
			for i in 5:
				_r(X + 6, Y + 22 + i * 6, 48, 2, Color(120 / 255.0, 120 / 255.0, 130 / 255.0, 0.6))
		_r(X, Y + 50, 60, 20, "22503f"); _r(X, Y + 50, 60, 2, Color(1, 1, 1, 0.2))
		_r(X + 28, Y + 16, 4, 4, "fff2c0" if k.on else "555555")
	# chests: wood or (big) blue with brass bands; a glint now and then
	for c in lv.get("chests", []):
		var X: float = c.x
		var Y: float = c.y
		if not visible_area.intersects(Rect2(X, Y, c.w, c.h)):
			continue
		var body := Color("2f5f9a") if c.big else Color("7a4a2a")
		var band := Color("e8c46a") if c.big else Color("c9a24a")
		_r(X + 2, Y + c.h, c.w, 4, Color(0, 0, 0, 0.3))
		_r(X, Y + 8, c.w, c.h - 8, body); _r(X, Y + 8, c.w, 2, band); _r(X + 6, Y + 8, 2, c.h - 8, band); _r(X + c.w - 8, Y + 8, 2, c.h - 8, band)
		if c.open:
			_r(X, Y - 6, c.w, 8, body.darkened(0.3)); _r(X + 4, Y + 4, c.w - 8, 4, Color(1, 210 / 255.0, 120 / 255.0, 0.5))
		else:
			_r(X, Y, c.w, 10, body.lightened(0.12)); _r(X + c.w / 2 - 3, Y + 6, 6, 6, band)
			if c.big:
				_r(X + 10, Y + 14, 2, 2, "f6ead8"); _r(X + 20, Y + 16, 2, 2, "f6ead8"); _r(X + 15, Y + 20, 2, 2, "f6ead8")
			if sin(t * 3 + c.x) > 0.92:
				_r(X + c.w - 6, Y + 2, 2, 2, Color.WHITE)
	var key = lv.get("key")
	if key and not key.got:
		var X: float = key.x
		var Y: float = key.y + roundf(sin(t * 3) * 3)
		_r(X - 8, Y - 6, 10, 10, "ffd36b"); _r(X - 5, Y - 3, 4, 4, "7a5a1a")
		_r(X + 2, Y - 2, 12, 3, "ffd36b"); _r(X + 10, Y, 2, 5, "ffd36b"); _r(X + 6, Y, 2, 4, "ffd36b")
	for c in coins:
		if not c.taken and visible_area.has_point(Vector2(c.x, c.y)):
			_icon(8, Vector2(c.x, c.y), 20)

func _draw_landmark_marker(stop: Dictionary) -> void:
	var post := Vector2(stop.x + 54.0, stop.y).round()
	var light := Color(stop.info[4])
	var claimed: bool = stop.get("claimed", false)
	_dyn.draw_rect(Rect2(post - Vector2(2, 36), Vector2(4, 36)), Color("594852"))
	_dyn.draw_rect(Rect2(post - Vector2(7, 38), Vector2(14, 9)), Color("3a313d"))
	_dyn.draw_rect(Rect2(post - Vector2(4, 36), Vector2(8, 4)), light.darkened(0.44) if claimed else light)

func _draw_downtown_kiosk(at: Vector2, open: bool) -> void:
	_dyn.draw_set_transform(at)
	_r(0, 14, 60, 56, "34494b")
	_r(1, 18, 4, 48, "627066")
	_r(54, 18, 5, 48, "26323d")
	_dyn.draw_colored_polygon(PackedVector2Array([Vector2(-7, 11), Vector2(1, 2), Vector2(58, 1),
		Vector2(67, 10), Vector2(66, 24), Vector2(55, 22), Vector2(43, 25), Vector2(33, 23),
		Vector2(20, 25), Vector2(8, 22), Vector2(-6, 24)]), Color("a67b65"))
	_r(-3, 10, 66, 11, "d2af86")
	_r(1, 5, 56, 2, "e4c398")
	_dyn.draw_string(KIOSK_FONT_EN, Vector2(4, 19), "KIOSK", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("654148"))
	_dyn.draw_string(KIOSK_FONT_AR, Vector2(36, 20), "كشك", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("654148"))
	_r(8, 25, 44, 26, "21262d")
	if open:
		_r(10, 26, 40, 3, "fff0be")
		_r(11, 29, 38, 18, "969782")
		for i in 6:
			var x := 13 + i * 6
			var h := 5 + i % 3 * 2
			_r(x, 45 - h, 4, h, ["d5ad73", "a76a58", "d0c5a6"][i % 3])
		_r(10, 44, 40, 3, "656965")
		_dyn.draw_line(Vector2(13, 41), Vector2(31, 29), Color("b4d5cf", 0.66), 2)
		_r(28, 29, 2, 18, "464646")
	else:
		for y in range(29, 48, 4):
			_r(10, y, 40, 2, "65716b")
	_r(5, 51, 50, 3, "ac927d")
	_r(8, 56, 44, 11, "455d53")
	_dyn.draw_set_transform(Vector2.ZERO)

func _draw_dispatch_location() -> void:
	var location: int = lv.dispatch_location
	match location:
		0:
			_r(205, 470, 48, 10, "84635e")
			_r(210, 458, 13, 12, "615573")
			_r(232, 452, 14, 18, "876251")
			for x in [216, 239]:
				_dyn.draw_line(Vector2(x, 460), Vector2(x + 6, 445), Color("79946a"), 3.0)
		1:
			for x in [150, 200, 690, 825]:
				_r(x, 451, 39, 29, "704c4d")
				_r(x + 4, 456, 31, 19, "9a6a54")
				_dyn.draw_line(Vector2(x + 4, 473), Vector2(x + 34, 456), Color("ba936a"), 2.0)
		2:
			_r(840, 341, 7, 139, "6f6474")
			_dyn.draw_arc(Vector2(843, 346), 36, 0.15, 2.9, 20, Color("9e88a0"), 5.0, true)
			_dyn.draw_line(Vector2(843, 372), Vector2(874, 336), Color("b9afb0"), 2.0)
	var controls: Array = lv.get("dispatch_controls", [])
	for index in controls.size():
		var control: Dictionary = controls[index]
		var at := Vector2(control.x, control.y - 18.0)
		var selected: int = lv.dispatch_selected
		var light := Color("85be99") if index < selected else Color("eac375") if index == selected else Color("756783")
		_r(at.x - 14, at.y, 28, 18, "49394d")
		_r(at.x - 10, at.y + 3, 20, 11, "786079")
		_dyn.draw_circle(at + Vector2(5, 8), 3.0, light)
		if index == selected:
			_dyn.draw_arc(at - Vector2(0, 10), 7 + sin(t * 5.0) * 1.4, 0, TAU, 16, light, 2.0, true)

func _draw_broadcast_mast(time: float) -> void:
	var steel := Color("30263c")
	var trim := Color("614764")
	for y in range(66, 1580, 84):
		_dyn.draw_line(Vector2(188, y), Vector2(792, y), steel, 7)
		_dyn.draw_line(Vector2(188, y), Vector2(792, y + 84), steel, 3)
		_dyn.draw_line(Vector2(792, y), Vector2(188, y + 84), steel, 3)
	for x in [184.0, 788.0]:
		_dyn.draw_rect(Rect2(x, 38, 8, 1546), trim)
		var beacon := Vector2(x + 4.0, 38.0)
		var glow := Color("71eadb") if lv.relays_lit == lv.relays.size() else Color("fa705e")
		_dyn.draw_circle(beacon, 8 + sin(time * 4) * 2, Color(glow, 0.22))
		_dyn.draw_circle(beacon, 3, glow)

func _draw_landscape(time: float) -> void:
	var site: Dictionary = lv.landmark
	var origin := Vector2(site.x + site.w * 0.5, site.y + site.h)
	if lv.landscape in ["harbour", "islands"]:
		var sea: bool = lv.landscape == "harbour"
		var water := Color("194e66") if sea else Color("403e55")
		var crest := Color("78b8c1") if sea else Color("dfa967")
		_dyn.draw_rect(Rect2(30, 470, 1860, 40), water)
		for i in 54:
			var x := 34.0 + i * 34.0
			var y := 475.0 + posmod(i * 11, 31)
			_dyn.draw_line(Vector2(x, y + sin(i * 0.55 + time * 2.5) * 4), Vector2(x + 20, y), Color(crest, 0.48), 1.5)
	match lv.landscape:
		"harbour":
			var light := origin - Vector2(0, 66)
			_dyn.draw_rect(Rect2(origin - Vector2(11, 55), Vector2(22, 55)), Color("624f57"))
			var lamp := Color("ffe599") if site.visited else Color("a66355")
			_dyn.draw_circle(light, 10.0, lamp)
			if site.visited:
				var point := Vector2(490, sin(time * 1.8) * 85)
				_dyn.draw_colored_polygon(PackedVector2Array([light, light + point - Vector2(0, 36),
					light + point + Vector2(0, 36)]), Color(lamp, 0.19))
		"ridge":
			_draw_oasis(origin.round(), site.visited, time)
		"islands":
			_draw_temple(origin.round(), site.visited)

func _draw_oasis(origin: Vector2, visited: bool, time: float) -> void:
	_dyn.draw_set_transform(origin)
	_dyn.draw_colored_polygon(PackedVector2Array([Vector2(-153, -4), Vector2(-123, -31),
		Vector2(-86, -40), Vector2(-42, -39), Vector2(-15, -30), Vector2(39, -34),
		Vector2(86, -44), Vector2(127, -28), Vector2(151, -6), Vector2(119, 0),
		Vector2(-120, 0)]), Color("81715d"))
	_dyn.draw_colored_polygon(PackedVector2Array([Vector2(-114, -10), Vector2(-83, -25),
		Vector2(-21, -24), Vector2(21, -18), Vector2(49, -28), Vector2(104, -26),
		Vector2(120, -12), Vector2(84, -2), Vector2(-73, -2)]), Color("326975"))
	for i in 11:
		var x := -96 + i * 19
		var y := -7.0 - (i * 7) % 13
		var length := 12.0 + sin(time * 2.1 + i * 0.7) * 3.0
		_dyn.draw_line(Vector2(x, y), Vector2(x + length, y), Color("89c3bb", 0.58), 2)
	for x in [-109, -77, 72, 103]:
		var height: float = 73.0 + (x + 110) % 24
		var root := Vector2(x, -27)
		var crown := root + Vector2(8, -height)
		_dyn.draw_polyline(PackedVector2Array([root, root + Vector2(2, -height * 0.55), crown]), Color("ad8761"), 5)
		for tip in [Vector2(-30, 14), Vector2(-26, -7), Vector2(-5, -20), Vector2(17, -14), Vector2(30, 5)]:
			var bend: Vector2 = crown + tip * 0.56 - Vector2(0, 7)
			_dyn.draw_polyline(PackedVector2Array([crown, bend, crown + tip]), Color("729868"), 4)
		for offset in [0, 5, 10]:
			_r(x + offset * 0.4, -22 + offset, 7, 2, Color("b3a080", 0.65))
	for x in [-108, -63, 64, 107]:
		_dyn.draw_line(Vector2(x, -2), Vector2(x + 12, -6), Color("bba387"), 2)
	if not visited:
		_dyn.draw_circle(Vector2(0, -16), 14, Color("a5e4d2", 0.16))
		_dyn.draw_line(Vector2(-8, -15), Vector2(8, -15), Color("a5e4d2"), 2)
	_dyn.draw_set_transform(Vector2.ZERO)

func _draw_temple(origin: Vector2, visited: bool) -> void:
	_dyn.draw_set_transform(origin)
	_r(-141, -2, 282, 5, "b28259")
	_r(-138, -126, 276, 12, "936952")
	_r(-133, -114, 266, 14, "a87957")
	_r(-144, -132, 288, 5, "dfae73")
	_r(-137, -124, 274, 3, "c29263")
	for x in [-120, -66, 66, 120]:
		_r(x - 19, -104, 38, 8, "c6966b")
		_r(x - 16, -96, 32, 90, "a37859")
		_r(x - 14, -96, 8, 90, "d1a573")
		_r(x + 9, -96, 6, 90, "815d4f")
		_r(x - 20, -10, 40, 10, "be8e5f")
		for y in [-78, -52, -25]:
			_r(x - 14, y, 24, 2, "936951")
	for x in [-38, 38]:
		_r(x - 13, -7, 26, 7, "a67452")
		_r(x - 8, -88, 16, 14, "b38058")
		_r(x - 5, -96, 10, 10, "af825e")
		_r(x - 6, -85, 12, 2, "d5a371")
		_dyn.draw_colored_polygon(PackedVector2Array([Vector2(x - 12, -76), Vector2(x + 12, -76),
			Vector2(x + 10, -55), Vector2(x + 7, -46), Vector2(x + 7, -8),
			Vector2(x - 7, -8), Vector2(x - 7, -46), Vector2(x - 10, -55)]), Color("b3845d"))
		_dyn.draw_polyline(PackedVector2Array([Vector2(x - 9, -70), Vector2(x + 6, -59),
			Vector2(x + 10, -66)]), Color("725145"), 3)
		_dyn.draw_line(Vector2(x - 7, -59), Vector2(x + 8, -72), Color("dfaf78"), 3)
	_r(-21, -37, 42, 31, "7e5547")
	var gold := Color("deb483") if visited else Color("ffe0a0")
	_dyn.draw_polyline(PackedVector2Array([Vector2(-15, -22), Vector2(-8, -17), Vector2(8, -17),
		Vector2(15, -24)]), gold, 2)
	_dyn.draw_set_transform(Vector2.ZERO)
