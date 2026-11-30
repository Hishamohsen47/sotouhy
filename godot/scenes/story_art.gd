extends Control
## A simple ink-on-paper picture above each story card. A placeholder for the web's hand-sketched
## cutscene art (SCENES in game/index.html), which is planned for Phase 7: here every scene gets
## the paper, a row of Cairo roofs, and one key object (the sun, a phone, the radio, a clock, a figure).

var scene := "skyline"
var t := 0.0
const INK := Color(0.2, 0.14, 0.1)

func _process(dt: float) -> void:
	t += dt
	queue_redraw()

func _wob(v: Vector2, i: int) -> Vector2:
	# lines gently "boil" like a hand-drawn cartoon
	var k := floorf(t * 6)
	return v + Vector2(sin(i * 12.9898 + k) * 0.8, cos(i * 78.233 + k) * 0.8)

func _line(a: Vector2, b: Vector2, w := 2.0, i := 0) -> void:
	draw_line(_wob(a, i), _wob(b, i + 1), INK, w, true)

func _box(r: Rect2, w := 2.0, i := 0, fill := Color(0, 0, 0, 0)) -> void:
	if fill.a > 0:
		draw_rect(r, fill)
	_line(r.position, Vector2(r.end.x, r.position.y), w, i)
	_line(Vector2(r.end.x, r.position.y), r.end, w, i + 2)
	_line(r.end, Vector2(r.position.x, r.end.y), w, i + 4)
	_line(Vector2(r.position.x, r.end.y), r.position, w, i + 6)

func _ring(c: Vector2, r: float, w := 2.0, fill := Color(0, 0, 0, 0)) -> void:
	if fill.a > 0:
		draw_circle(c, r, fill)
	draw_arc(_wob(c, 3), r, 0, TAU, 32, INK, w, true)

func _figure(x: float, y: float, s: float) -> void:
	_ring(Vector2(x, y - 76 * s), 10 * s, 2.5)
	_line(Vector2(x, y - 64 * s), Vector2(x, y - 28 * s), 2.8, 10)
	_line(Vector2(x, y - 28 * s), Vector2(x - 10 * s, y), 2.6, 12)
	_line(Vector2(x, y - 28 * s), Vector2(x + 12 * s, y), 2.6, 14)
	_line(Vector2(x, y - 54 * s), Vector2(x + 16 * s, y - 38 * s), 2.4, 16)
	_line(Vector2(x, y - 54 * s), Vector2(x - 12 * s, y - 36 * s), 2.4, 18)

func _draw() -> void:
	var w := size.x
	var h := size.y
	draw_rect(Rect2(Vector2.ZERO, size), Color("efe5cf"))
	for y in range(34, int(h), 26):
		draw_rect(Rect2(0, y, w, 1), Color(0.35, 0.47, 0.67, 0.08))
	# roofs along the bottom (the same every time for a scene, so they don't jump around)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(scene)
	var x := -10.0
	var i := 100
	while x < w:
		var bw := rng.randf_range(44, 100)
		var bh := rng.randf_range(30, 80)
		_box(Rect2(x, h - bh, bw, bh + 10), 1.6, i, Color(0.27, 0.2, 0.35, 0.16))
		if rng.randf() < 0.4:
			_box(Rect2(x + bw * 0.3, h - bh - 18, 20, 18), 1.2, i + 8)
		x += bw + rng.randf_range(0, 8)
		i += 10
	var c := Vector2(w * 0.5, h * 0.42)
	match scene:
		"phone":
			_box(Rect2(c.x - 50, c.y - 70, 100, 150), 3, 1, Color(0.16, 0.16, 0.24, 0.3))
			_box(Rect2(c.x - 40, c.y - 56, 80, 112), 2, 3, Color(1, 0.84, 0.35, 0.4))
		"radio", "box", "notebook":
			_box(Rect2(c.x - 70, c.y - 40, 140, 80), 3, 1, Color(0.6, 0.35, 0.16, 0.45))
			_ring(Vector2(c.x - 30, c.y), 22, 2.5)
			for k in 4:
				_line(Vector2(c.x + 10, c.y - 22 + k * 14), Vector2(c.x + 56, c.y - 22 + k * 14), 1.8, 20 + k * 2)
			_line(Vector2(c.x - 50, c.y - 40), Vector2(c.x - 20, c.y - 80), 1.8, 40)
		"clock":
			_ring(c, 60, 3, Color(1, 0.94, 0.75, 0.6))
			var am := 40.0 / 60 * TAU - PI / 2
			var ah := (6 + 40.0 / 60) / 12 * TAU - PI / 2
			_line(c, c + Vector2(cos(am), sin(am)) * 48, 2.5, 50)
			_line(c, c + Vector2(cos(ah), sin(ah)) * 32, 3.5, 52)
		"nour", "sayed", "tea":
			_figure(c.x, h - 20, 1.6)
			if scene != "nour":
				_box(Rect2(c.x + 40, c.y + 10, 16, 22), 2, 60, Color(0.67, 0.24, 0.12, 0.55))
		"mansi":
			draw_circle(Vector2(c.x, c.y + 10), 70, Color(0.27, 0.16, 0.35, 0.35))
			_figure(c.x, h - 10, 2.2)
			_line(Vector2(c.x - 12, c.y - 120), Vector2(c.x - 30, c.y - 150), 3, 70)
			_line(Vector2(c.x + 12, c.y - 120), Vector2(c.x + 30, c.y - 150), 3, 72)
		"lights":
			for k in 30:
				var p := Vector2(rng.randf_range(20, w - 20), rng.randf_range(h * 0.5, h - 20))
				draw_rect(Rect2(p, Vector2(6, 8)), Color(1, 0.85, 0.4, 0.8 if fmod(t + k, 3.0) > k * 0.1 else 0.2))
		_:
			_ring(Vector2(w * 0.72, h * 0.32), 34, 2.5, Color(0.94, 0.55, 0.24, 0.45))
			_line(Vector2(w * 0.18, h - 20), Vector2(w * 0.18, h * 0.25), 2.4, 80)   # a minaret
			_line(Vector2(w * 0.18 + 12, h - 20), Vector2(w * 0.18 + 12, h * 0.25), 2.4, 82)
			_ring(Vector2(w * 0.18 + 6, h * 0.22), 6, 2)
