extends RefCounted
## Roaming opponents built from everyday Egyptian street objects.
const SPEC := {
	qahwa_chair = {reach = 130.0, gait = 88.0, wind = 0.50, recovery = 0.45},
	coal_iron = {reach = 235.0, gait = 47.0, wind = 0.72, recovery = 0.52},
	bike_bell = {reach = 170.0, gait = 77.0, wind = 0.56, recovery = 0.48},
	jumping_basket = {reach = 120.0, gait = 60.0, wind = 0.43, recovery = 0.42},
}

static func step(combat: Node2D, e: Dictionary, dt: float, target_distance: float, direction: float, same_floor: bool) -> void:
	var spec: Dictionary = SPEC[e.type]
	var grounded: bool = e.ground
	var x: float = e.x + e.w * 0.5
	var y: float = e.y + e.h * 0.55
	match e.state:
		"hurt":
			e.vx = move_toward(e.vx, 0.0, 700.0 * dt)
			if e.t >= 0.28:
				_recover(e, 0.30)
		"wind":
			e.vx = 0.0
			if e.t < spec.wind:
				return
			match e.type:
				"qahwa_chair":
					e.state = "lunge"
					e.t = 0.0
					e.vx = e.face * 345.0
				"coal_iron":
					combat.lv.proj.append({kind = "fire", x = x, y = y - 6.0, vx = e.face * 255.0, vy = -188.0, gravity = 650.0,
						t = 0.0, col = Color("ffaa5d"), damage = 13, cause = combat.T("Burned by the coal iron", "مكواة الفحم حرقتك")})
					_recover(e, 1.15)
				"bike_bell":
					combat.sfx("coinchime", 0.62)
					for side in [-1.0, 1.0]:
						combat.lv.proj.append({kind = "ring", x = x, y = y + 4.0, vx = side * 210.0, vy = -8.0, t = 0.0,
							r = 9.0, col = Color("e8c369"), damage = 11, cause = combat.T("Caught in the bicycle bell’s ring", "رنّة جرس العجلة مسكتك")})
					_recover(e, 1.10)
				"jumping_basket":
					e.state = "leap"
					e.t = 0.0
					e.vx = e.face * 230.0
					e.vy = -435.0
		"lunge", "leap":
			if combat.nour._overlap(e):
				var cause: String = combat.T("The haunted chair folded on you", "الكرسي الملبوس اتقفل عليك") if e.type == "qahwa_chair" else combat.T("Flattened by the jumping basket", "القُفّة الناطّة نطّت عليك")
				combat.hurt(x, cause, 15)
				_recover(e, 0.80)
			elif e.t > 0.46 or (e.state == "leap" and grounded and e.t > 0.08) or (e.state == "lunge" and absf(e.vx) < 5.0):
				_recover(e, 0.80)
		"rec":
			e.vx = move_toward(e.vx, 0.0, 960.0 * dt)
			if e.t >= spec.recovery and grounded:
				e.state = "idle"
				e.t = 0.0
		_:
			if not grounded:
				return
			if same_floor and target_distance < spec.reach and e.cd <= 0.0:
				e.face = direction
				e.state = "wind"
				e.t = 0.0
				e.vx = 0.0
				return
			if e.x <= e.min_x and e.face < 0:
				e.face = 1.0
			elif e.x >= e.max_x and e.face > 0:
				e.face = -1.0
			if same_floor and target_distance < 300.0 and target_distance > spec.reach * 0.64:
				if (direction > 0 and e.x < e.max_x - 2.0) or (direction < 0 and e.x > e.min_x + 2.0):
					e.face = direction
			var pace: float = spec.gait if not same_floor or target_distance > spec.reach * 0.64 else spec.gait * 0.35
			e.vx = move_toward(e.vx, e.face * pace, 460.0 * dt)

static func _recover(e: Dictionary, cooldown: float) -> void:
	e.state = "rec"
	e.t = 0.0
	e.cd = cooldown

static func draw(canvas: CanvasItem, e: Dictionary) -> void:
	var foot := Vector2(e.x + e.w * 0.5, e.y + e.h).round()
	var sway := sin(float(e.anim) * 10.0)
	var charge := clampf(e.t / SPEC[e.type].wind, 0.0, 1.0) if e.state == "wind" else 0.0
	var tilt := -0.26 if e.state == "lunge" else charge * 0.16
	canvas.draw_set_transform(foot, tilt * e.face, Vector2(e.face, 1.0))
	match e.type:
		"qahwa_chair":
			_chair(canvas, charge, sway)
		"coal_iron":
			_iron(canvas, charge, sway)
		"bike_bell":
			_bell(canvas, charge, sway)
		"jumping_basket":
			_basket(canvas, charge, sway)
	if e.flash > 0:
		canvas.draw_arc(Vector2(0, -17), 20.0, -1.9, -0.45, 10, Color(1.0, 0.89, 0.67, 0.5), 1.0)
	canvas.draw_set_transform(Vector2.ZERO)

static func _chair(c: CanvasItem, charge: float, sway: float) -> void:
	var lower := 9.0 * charge
	c.draw_line(Vector2(-12, -35 + lower), Vector2(-7, -12), Color("4e282e"), 8)
	c.draw_rect(Rect2(-16, -35 + lower, 12, 16), Color("a54138"))
	c.draw_line(Vector2(-12, -28 + lower), Vector2(-7, -28 + lower), Color("d26749"), 2.0)
	c.draw_line(Vector2(-7, -15), Vector2(13, -1 - absf(sway) * 3.0), Color("705145"), 4)
	c.draw_line(Vector2(11, -16), Vector2(-12, -1 - absf(-sway + 0.4) * 2.0), Color("8f6850"), 4)
	c.draw_rect(Rect2(-9, -17, 26, 7), Color("c65d49"))
	c.draw_rect(Rect2(2, -14, 5, 2), Color("ffd78b"))
	c.draw_rect(Rect2(10, -14, 4, 2), Color("ffd78b"))

static func _iron(c: CanvasItem, charge: float, sway: float) -> void:
	var bob := absf(sway) * 2.0
	var steel := Color("696475")
	c.draw_polyline(PackedVector2Array([Vector2(-12, -16 - bob), Vector2(-12, -27 - bob),
		Vector2(0, -29 - bob), Vector2(7, -19 - bob)]), Color("94624c"), 5)
	c.draw_colored_polygon(PackedVector2Array([Vector2(-15, -17 - bob), Vector2(3, -21 - bob), Vector2(20, -6),
		Vector2(14, -2), Vector2(-15, -2)]), steel)
	c.draw_line(Vector2(-15, -3), Vector2(17, -3), Color("b5a0a0"), 3.0)
	for hole in [-8, -2, 4]:
		c.draw_rect(Rect2(hole, -13 - bob, 3, 4), Color("a24735").lerp(Color("ffb961"), 0.25 + charge * 0.75))
	c.draw_circle(Vector2(14, -9), charge * 5.0, Color(1.0, 0.63, 0.33, charge * 0.8))

static func _bell(c: CanvasItem, charge: float, sway: float) -> void:
	c.draw_circle(Vector2(-10, -5), 5.5, Color("4d5369"))
	c.draw_circle(Vector2(11, -5), 5.5, Color("4d5369"))
	c.draw_circle(Vector2(0, -16 + sway), 14.5, Color("514536"))
	c.draw_circle(Vector2(0, -18 + sway), 13.0, Color("be8b47"))
	c.draw_arc(Vector2(0, -17 + sway), 9.0, 3.25, 5.7, 14, Color("f4ce80"), 2.0)
	c.draw_line(Vector2(3, -12), Vector2(17, -13 - 9.0 * charge), Color("b9aea4"), 3)
	c.draw_circle(Vector2(17, -13 - 9.0 * charge), 3.0, Color("f1d297"))
	c.draw_rect(Rect2(0, -15, 4, 2), Color("483536"))
	c.draw_rect(Rect2(7, -15, 3, 2), Color("483536"))

static func _basket(c: CanvasItem, charge: float, sway: float) -> void:
	var height := 28.0 - 9.0 * charge
	c.draw_arc(Vector2(0, -height + 5), 12.0, PI, TAU, 16, Color("bb925f"), 3.0)
	c.draw_colored_polygon(PackedVector2Array([Vector2(-18, -height + 3), Vector2(17, -height + 3),
		Vector2(13, -3), Vector2(-11, -3)]), Color("8c6547"))
	c.draw_line(Vector2(-17, -height + 3), Vector2(17, -height + 3), Color("dfb56f"), 4.0)
	for column in [-11, -5, 1, 7]:
		c.draw_line(Vector2(column, -height + 7), Vector2(column + 3, -6), Color("a77e51"), 2)
	c.draw_rect(Rect2(-3, -height + 9, 4, 4), Color("e8f2ab"))
	c.draw_rect(Rect2(5, -height + 9, 4, 4), Color("e8f2ab"))
	c.draw_line(Vector2(-8, -4), Vector2(-14, -1 - maxf(0.0, sway) * 3), Color("5d4553"), 3)
	c.draw_line(Vector2(8, -4), Vector2(15, -1 - maxf(0.0, -sway) * 3), Color("5d4553"), 3)
