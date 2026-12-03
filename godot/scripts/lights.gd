extends Node2D
## Darkness, lights and glow: a port of drawLights() and drawGlow() in game/index.html.
##
## Darkness: the web paints the screen rgba(3,5,18,dark) and cuts soft holes around light sources.
## Here a CanvasModulate tints the world by the same amount, and a pool of PointLight2D nodes (additive,
## energy = dark × the hole's strength) lifts it back up around the same sources, with the same radii.
## dark = the district's own darkness + 0.26 inside a building or + 0.46 underground (at most 0.85),
## eased so walking through a door fades instead of snapping.
## Glow: additive soft circles over lanterns, fireballs, mana orbs, items, exit doors, lamps, kiosks,
## the key, Abu Saree's ward and the boss. Glow (not the darkness) is skipped in light graphics mode.

const POOL := 14   # Compatibility allows 15 lights per canvas item; each room is its own item

var main: Node
var room: Node2D
var nour: Node2D
var combat: Node2D
var backdrop: CanvasLayer
var dark := 0.0
var t := 0.0
var light_gfx := false

var _cmod: CanvasModulate
var _pool: Array[PointLight2D] = []
var _tex: GradientTexture2D
var _blob: GradientTexture2D
var _glows: Array = []

func _ready() -> void:
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = add
	_cmod = CanvasModulate.new()
	get_parent().add_child.call_deferred(_cmod)
	_tex = _radial(Color.WHITE, Color.BLACK)
	_blob = _radial(Color(1, 1, 1, 1), Color(1, 1, 1, 0))
	for i in POOL:
		var l := PointLight2D.new()
		l.texture = _tex
		l.blend_mode = Light2D.BLEND_MODE_ADD
		l.enabled = false
		add_child(l)
		_pool.append(l)

static func _radial(a: Color, b: Color) -> GradientTexture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 1.0])
	g.colors = PackedColorArray([a, b])
	var tx := GradientTexture2D.new()
	tx.gradient = g; tx.fill = GradientTexture2D.FILL_RADIAL
	tx.fill_from = Vector2(0.5, 0.5); tx.fill_to = Vector2(1.0, 0.5)
	tx.width = 128; tx.height = 128
	return tx

func setup(m: Node, r: Node2D, n: Node2D, c: Node2D, b: CanvasLayer) -> void:
	main = m; room = r; nour = n; combat = c; backdrop = b

## the camera's top-left in world units
func update(cam: Vector2, dt: float) -> void:
	if room == null or room.lv.is_empty():
		return
	t += dt
	var D: Dictionary = room.district
	var view := Rect2(cam, Vector2(960, 540))
	var kind: String = room.cells[room.cell_of(cam.x + 480, cam.y + 270)].kind if room.maze else "roof"
	var cut: bool = room.lv.get("event", "") == "power"
	var want := clampf(float(D.get("dark", 0.0)) + (0.23 if kind == "in" else 0.39 if kind == "under" else 0.0) + (0.28 if cut else 0.0), 0.0, 0.82)
	dark = move_toward(dark, want, dt * 1.5)
	var tint := Color.WHITE.lerp(Color(3 / 255.0, 5 / 255.0, 18 / 255.0), dark)
	_cmod.color = tint
	if backdrop:
		backdrop.dark = tint
	_place_lights(view)
	_glows.clear()
	if not light_gfx:
		_collect_glows(view)
	queue_redraw()

func _place_lights(view: Rect2) -> void:
	var holes: Array = []   # [x, y, r, a]
	var lv: Dictionary = room.lv
	if dark > 0.0:
		var st: String = main.state if main else "play"
		if st in ["play", "deliver", "dying"]:
			holes.append([nour.x + 10, nour.y + 10, (330.0 if nour.weapon == "fanous" else 230.0) if lv.get("event", "") == "power" else (260.0 if nour.weapon == "fanous" else 180.0), 0.95])   # a phone light in a power cut
		for ex in lv.get("exits", []):
			holes.append([ex.x + 21, ex.y + 35, 260.0, 1.0])
		var lit_ok: bool = lv.get("event", "") != "power"
		for l in (lv.get("lamps", []) if lit_ok else []):
			holes.append([l.x, l.y + 20, 150.0, 0.85])
		for k in lv.get("kiosks", []):
			holes.append([k.x + 30, k.y + 31.0, 93.0 if k.on else 45.0, 0.65])
		for c in lv.get("chests", []):
			if not c.open:
				holes.append([c.x + 16, c.y + 12, 46.0, 0.6])
		var key = lv.get("key")
		if key and not key.got:
			holes.append([key.x, key.y, 70.0, 0.9])
		for s in room.solids:
			if s.get("hut", false) and s.get("lit", false) and lit_ok:
				holes.append([s.x + s.w - 20, s.y + 40, 120.0, 0.85])
		for d in room.dishes:
			holes.append([d.x + 23, d.y, 90.0, 0.7])
		for tea in lv.get("teas", []):
			if not tea.taken:
				holes.append([tea.x, tea.y, 50.0, 0.7])
		for e in lv.get("enemies", []):
			if not e.dead and e.type == "lantern":
				holes.append([e.x + 12, e.y + 16, 110.0 if e.state == "wind" else 70.0, 0.9])
		for p in lv.get("proj", []):
			if p.kind == "fire":
				holes.append([p.x, p.y, 60.0, 0.9])
		if combat and combat.boss and not combat.boss.dead:
			holes.append([combat.boss.x + 32, combat.boss.y + 20, 150.0, 0.8])
		for it in lv.get("items", []):
			if not it.get("gone", false):
				holes.append([it.x, it.y, 60.0, 0.8])
		for c in lv.get("crates", []):
			if not c.broken:
				holes.append([c.x + 15, c.y + 13, 50.0, 0.6])
	# keep the ones on screen, nearest to the middle first
	var mid := view.get_center()
	var vis := holes.filter(func(h): return view.grow(h[2]).has_point(Vector2(h[0], h[1])))
	vis.sort_custom(func(a, b): return mid.distance_squared_to(Vector2(a[0], a[1])) < mid.distance_squared_to(Vector2(b[0], b[1])))
	for i in POOL:
		var l := _pool[i]
		if i < vis.size():
			var h: Array = vis[i]
			l.enabled = true
			l.position = Vector2(h[0], h[1])
			l.texture_scale = h[2] * 2.0 / 128.0
			l.energy = dark * h[3]
		else:
			l.enabled = false

func _g(x: float, y: float, r: float, col: String, a: float, view: Rect2) -> void:
	if view.grow(r).has_point(Vector2(x, y)):
		var p := col.split(",")
		_glows.append([Rect2(x - r, y - r, r * 2, r * 2), Color(float(p[0]) / 255.0, float(p[1]) / 255.0, float(p[2]) / 255.0, a)])

func _collect_glows(view: Rect2) -> void:
	var lv: Dictionary = room.lv
	for e in lv.get("enemies", []):
		if not e.dead and e.type == "lantern":
			var w: bool = e.state == "wind"
			_g(e.x + 12, e.y + 16, 80.0 if w else 55.0, "255,150,60", 0.45 if w else 0.28, view)
	for p in lv.get("proj", []):
		if p.kind == "fire":
			_g(p.x, p.y, 42, "255,130,50", 0.4, view)
		elif p.kind == "bolt" and p.t >= 0:
			_g(p.x, p.y, 30, "140,200,255", 0.45, view)
	var n := 0
	for o in lv.get("orbs", []):
		n += 1
		if n > 40:
			break
		_g(o.x, o.y, 22, "110,200,255", 0.22, view)
	for it in lv.get("items", []):
		if not it.get("gone", false):
			_g(it.x, it.y, 40, "255,210,130", 0.16, view)
	for ex in lv.get("exits", []):
		_g(ex.x + 21, ex.y + 35, 90, "255,200,110", 0.16 + 0.06 * sin(t * 4), view)
	for l in (lv.get("lamps", []) if lv.get("event", "") != "power" else []):
		_g(l.x, l.y + 3, 46, "255,214,150", 0.22, view)
	for k in lv.get("kiosks", []):
		if k.on:
			_g(k.x + 30, k.y + 29.0, 39, "255,216,138", 0.13, view)
	var arena: Dictionary = lv.get("arena", {})
	for lantern in arena.get("lanterns", []):
		if lantern.lit or arena.st == "won":
			_g(lantern.x, arena.y - 32, 66, "255,196,109", 0.24, view)
	if arena.has("tuned") and arena.st in ["fight", "won"]:
		_g(arena.x, arena.y - 26, 56, "116,196,255", 0.22 if arena.st == "won" else 0.12, view)
	var key = lv.get("key")
	if key and not key.got:
		_g(key.x, key.y, 40, "255,211,107", 0.3, view)
	if nour.weapon == "fanous":   # Teta's fanous lights the way
		_g(nour.x + 10 + nour.face * 12, nour.y + 24, 70, "255,190,90", 0.3 + 0.04 * sin(t * 7), view)
	if lv.get("event", "") == "ramadan":   # the lanterns strung over the roofs for Ramadan
		var k := 0
		for l in lv.get("lamps", []):
			_g(l.x, l.y + 5, 50, ["255,200,90", "120,230,140", "255,120,90", "140,180,255"][k % 4], 0.3, view)
			k += 1
	if nour.ward > 0:
		_g(nour.x + 10, nour.y + 16, 50, "80,160,255", 0.22, view)
	var b = combat.boss if combat else null
	if b and not b.dead:
		_g(b.x + 32, b.y + 30, 140, "255,170,60" if b.phase == 3 else "255,50,70" if b.phase == 2 else "150,80,255", 0.16, view)

func _draw() -> void:
	for g in _glows:
		draw_texture_rect(_blob, g[0], false, g[1])
