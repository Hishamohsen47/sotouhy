extends Control
## The minimap (top right) and the full map screen (Tab / View / Back), drawn at full resolution.
## Port of drawMinimap / drawMapScreen: rooms you've seen are solid, rooms next to them show "?",
## found kiosks, exits, chests and the key are marked, and the room you're in blinks.
## In travel mode (stand at a found kiosk and press down), left/right picks a kiosk and jump travels.

var room: Node2D
var nour: Node2D
var full := false
var travel := false
var sel := 0
var t := 0.0

const C_SEEN := Color("4a3a5e")
const C_KNOWN := Color(0.29, 0.23, 0.37, 0.35)
const C_LINK := Color("8a7aa0")
const C_HERE := Color("ffd36b")
const C_KIOSK := Color("2fb7a6")
const C_EXIT := Color("ffcf6e")
const C_CHEST := Color("c88a46")

func _process(dt: float) -> void:
	t += dt
	queue_redraw()

func known(i: int) -> bool:
	var m: Dictionary = room.lv.maze
	if m.seen[i]:
		return true
	for j in m.adj[i]:
		if m.seen[j]:
			return true
	return false

func kiosk_list() -> Array:
	var ks: Array = room.lv.kiosks.filter(func(k): return k.on)
	ks.sort_custom(func(a, b): return a.cell < b.cell or (a.cell == b.cell and a.x < b.x))
	return ks

func _draw() -> void:
	if room == null or room.lv.is_empty() or room.lv.maze.adj.is_empty():
		return
	var m: Dictionary = room.lv.maze
	var cols: int = m.cols
	var rows: int = m.rows
	var cw: float
	var ch: float
	var origin: Vector2
	if full:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.03, 0.08, 0.86))
		cw = minf(96.0, 760.0 / cols)
		ch = cw * 0.5625
		origin = (size - Vector2(cw * cols, ch * rows)) / 2 + Vector2(0, 10)
	else:
		cw = 22.0
		ch = 13.0
		origin = Vector2(size.x - 24 - cw * cols, 20)
		draw_rect(Rect2(origin - Vector2(6, 6), Vector2(cw * cols + 12, ch * rows + 12)), Color(0.05, 0.03, 0.08, 0.6))
	var cur: int = room.cell_of(nour.x + 10, nour.y + 17)
	var gap := 7.0 if full else 2.0
	# links between known rooms
	for i in m.cells.size():
		if not known(i):
			continue
		var a := origin + Vector2((i % cols + 0.5) * cw, (i / cols + 0.5) * ch)
		for j in m.adj[i]:
			if j > i and known(j):
				var b := origin + Vector2((j % cols + 0.5) * cw, (j / cols + 0.5) * ch)
				draw_line(a, b, C_LINK, 6 if full else 2)
	for i in m.cells.size():
		var r := Rect2(origin + Vector2((i % cols) * cw + gap, (i / cols) * ch + gap), Vector2(cw - gap * 2, ch - gap * 2))
		if m.seen[i]:
			draw_rect(r, C_SEEN)
		elif known(i):
			draw_rect(r, C_KNOWN)
			if full:
				draw_string(ThemeDB.fallback_font, r.get_center() + Vector2(-5, 7), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(1, 1, 1, 0.5))
		if i == cur and fmod(t, 0.8) < 0.55:
			draw_rect(r, C_HERE, false, 2.0)
	# markers in rooms you've seen
	var s := 7.0 if full else 3.0
	for e in room.lv.exits:
		if m.seen[e.cell]:
			_dot(origin, e.x + e.w / 2.0, e.y + e.h / 2.0, cw, ch, s, C_EXIT)
	for c in room.lv.chests:
		if m.seen[c.cell] and not c.open:
			_dot(origin, c.x + 16, c.y + 12, cw, ch, s * 0.8, C_CHEST)
	var key = room.lv.key
	if key and not key.got and m.seen[key.cell]:
		_dot(origin, key.x, key.y, cw, ch, s * 0.8, C_HERE)
	var ks := kiosk_list()
	for n in ks.size():
		var k: Dictionary = ks[n]
		_dot(origin, k.x + 30, k.y + 40, cw, ch, s, C_KIOSK)
		if full and travel and n == sel:
			var p := _pos(origin, k.x + 30, k.y + 40, cw, ch)
			draw_arc(p, s + 6 + sin(t * 8) * 2, 0, TAU, 24, Color.WHITE, 2.0)
	# Nour
	var np := _pos(origin, nour.x + 10, nour.y + 17, cw, ch)
	draw_circle(np, 5.0 if full else 2.5, Color("e8643a"))

func _pos(origin: Vector2, x: float, y: float, cw: float, ch: float) -> Vector2:
	return origin + Vector2(x / room.CW * cw, y / room.CH * ch)

func _dot(origin: Vector2, x: float, y: float, cw: float, ch: float, s: float, col: Color) -> void:
	draw_circle(_pos(origin, x, y, cw, ch), s, col)
