extends RefCounted
## Four figures from Egyptian folklore, each with its own wind-up and opening.
const SPEC := {
	salawa = {reach = 150.0, gait = 102.0, wind = 0.39, recovery = 0.46},
	abu_fanous = {reach = 250.0, gait = 48.0, wind = 0.73, recovery = 0.61},
	jathoom = {reach = 173.0, gait = 49.0, wind = 0.76, recovery = 0.69},
	omna_ghoula = {reach = 140.0, gait = 61.0, wind = 0.58, recovery = 0.59},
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
				"salawa":
					e.state = "lunge"
					e.t = 0.0
					e.vx = e.face * 345.0
				"abu_fanous":
					for arc in 2:
						combat.lv.proj.append({kind = "fire", x = x + e.face * 12.0, y = y - 12.0, vx = e.face * (225.0 + arc * 30.0),
							vy = -112.0 - arc * 56.0, gravity = 630.0, t = -arc * 0.22,
							col = Color("ffc171"), damage = 12, cause = combat.T("Caught by Abu Fanous", "نور أبو فانوس حرقك")})
					_recover(e, 1.15)
				"jathoom":
					combat.sfx("tell", 0.48)
					for side in [-1.0, 1.0]:
						combat.lv.proj.append({kind = "ring", x = x, y = y + 4.0, vx = side * 150.0, vy = -2.0, t = 0.0,
							r = 12.0, col = Color("c6a4ed"), damage = 12, cause = combat.T("Caught in Al-Jathoom's nightmare", "الجاثوم كبس عليك")})
					_recover(e, 1.10)
				"omna_ghoula":
					e.state = "leap"
					e.t = 0.0
					e.vx = e.face * 230.0
					e.vy = -435.0
		"lunge":
			if combat.nour._overlap(e):
				combat.hurt(x, combat.T("Pounced on by the Salawa", "السلعوة نطّت عليك"), 15)
				_recover(e, 0.80)
			elif e.t > 0.46 or absf(e.vx) < 5.0:
				_recover(e, 0.80)
		"leap":
			if grounded and e.t > 0.12:
				var feet: float = e.y + e.h
				combat.puff(x, feet, 12, "#d8908e", 130, 90, 3, 0.36)
				combat.sfx("land", 0.85)
				if absf(combat.nour.x + 10.0 - x) < 67.0 and absf(combat.nour.y + combat.nour.H - feet) < 24.0:
					combat.hurt(x, combat.T("Slammed by Omna El-Ghoula", "أمنا الغولة دبّت عليك"), 18)
				_recover(e, 1.0)
			elif e.t > 1.4:
				_recover(e, 0.85)
		"rec":
			e.vx = move_toward(e.vx, 0.0, 960.0 * dt)
			if e.t >= spec.recovery and grounded:
				e.state = "idle"
				e.t = 0.0
		_:
			if not grounded:
				return
			if same_floor and target_distance < spec.reach and e.cd <= 0.0 and not _nearby_windup(combat.lv.enemies, e):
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

static func _nearby_windup(enemies: Array, e: Dictionary) -> bool:
	return enemies.any(func(other):
		return (not is_same(other, e) and not other.dead and other.state == "wind"
			and SPEC.has(other.type) and absf(other.x - e.x) < 250.0 and absf(other.y - e.y) < 72.0))

static func _recover(e: Dictionary, cooldown: float) -> void:
	e.state = "rec"
	e.t = 0.0
	e.cd = cooldown

static func draw(canvas: CanvasItem, e: Dictionary) -> void:
	var foot := Vector2(e.x + e.w * 0.5, e.y + e.h).round()
	var sway := sin(float(e.anim) * 10.0)
	var charge := clampf(e.t / SPEC[e.type].wind, 0.0, 1.0) if e.state == "wind" else 0.0
	var recovery := 1.0 - clampf(e.t / SPEC[e.type].recovery, 0.0, 1.0) if e.state == "rec" else 0.0
	var tilt := -0.26 if e.state == "lunge" else charge * 0.16
	canvas.draw_set_transform(foot, (tilt + recovery * 0.10) * e.face, Vector2(e.face, 1.0 - recovery * 0.14))
	match e.type:
		"salawa":
			_salawa(canvas, charge, sway)
		"abu_fanous":
			_fanous(canvas, charge, sway)
		"jathoom":
			_jathoom(canvas, charge, sway)
		"omna_ghoula":
			_ghoula(canvas, charge, sway)
	if e.flash > 0:
		canvas.draw_arc(Vector2(0, -17), 20.0, -1.9, -0.45, 10, Color(1.0, 0.89, 0.67, 0.5), 1.0)
	canvas.draw_set_transform(Vector2.ZERO)

static func _poly(c: CanvasItem, points: Array[Vector2], tint: String) -> void:
	c.draw_colored_polygon(PackedVector2Array(points), Color(tint))

static func _salawa(c: CanvasItem, charge: float, sway: float) -> void:
	var crouch := charge * 6.0
	c.draw_line(Vector2(-15, -14 + crouch), Vector2(-31, -22 + sway * 4.0), Color("453343"), 5.0)
	c.draw_line(Vector2(-10, -12), Vector2(-19, -2 - sway * 2.0), Color("624753"), 6.0)
	c.draw_line(Vector2(9, -12), Vector2(16, -2 + sway * 2.0), Color("624753"), 6.0)
	_poly(c, [Vector2(-19,-13), Vector2(-12,-24+crouch), Vector2(10,-21+crouch), Vector2(17,-25+crouch),
		Vector2(20,-35+crouch), Vector2(24,-25+crouch), Vector2(30,-17+crouch),
		Vector2(19,-11+crouch), Vector2(8,-13), Vector2(1,-7)], "a76c53")
	_poly(c, [Vector2(16,-19+crouch), Vector2(29,-18+crouch), Vector2(24,-12+crouch),
		Vector2(10,-10), Vector2(-8,-12)], "d3a37b")
	c.draw_rect(Rect2(20, -22 + crouch, 4, 2), Color("ffe58f"))
	for i in 3:
		c.draw_line(Vector2(-10 + i * 5, -23 + crouch), Vector2(-9 + i * 5, -16 + crouch), Color("614253"), 2.0)

static func _fanous(c: CanvasItem, charge: float, sway: float) -> void:
	var lift := -9.0 * charge
	_poly(c, [Vector2(-15,-39), Vector2(-8,-49), Vector2(5,-45), Vector2(13,-34), Vector2(12,-24),
		Vector2(19,-2), Vector2(5,1), Vector2(-2,-3), Vector2(-17,2), Vector2(-20,-12)], "3a3b53")
	_poly(c, [Vector2(-10,-38), Vector2(2,-43), Vector2(8,-34), Vector2(3,-30), Vector2(-8,-31)], "82615e")
	c.draw_rect(Rect2(1, -36, 5, 2), Color("ffcc86"))
	c.draw_line(Vector2(8, -29), Vector2(24, -27 + lift), Color("665360"), 6.0)
	c.draw_line(Vector2(23, -27 + lift), Vector2(23 + sway * 2.0, -18 + lift), Color("d3a26e"), 2.0)
	var x := 23.0 + sway * 2.0
	c.draw_rect(Rect2(x - 6, -20 + lift, 12, 14), Color("96604b"))
	c.draw_rect(Rect2(x - 3, -17 + lift, 6, 8), Color("ffe4a4"))
	c.draw_circle(Vector2(x, -13 + lift), 7.0 + charge * 10.0, Color(1.0, 0.56, 0.25, 0.24 + charge * 0.26))

static func _jathoom(c: CanvasItem, charge: float, sway: float) -> void:
	_poly(c, [Vector2(-21,-2), Vector2(-14,-18), Vector2(-10,-33), Vector2(-5,-42), Vector2(7,-43),
		Vector2(14,-31), Vector2(17,-15), Vector2(22,-1), Vector2(8,-5+sway), Vector2(1,0), Vector2(-9,-5-sway)], "51466e")
	_poly(c, [Vector2(-9,-31), Vector2(-4,-38), Vector2(6,-38), Vector2(12,-29),
		Vector2(8,-20), Vector2(-7,-20)], "262238")
	c.draw_line(Vector2(-5,-29), Vector2(7,-29), Color("e5bfee"), 2.0)
	for i in 3:
		c.draw_arc(Vector2(0,-18), 13.0 + i * 4.0 + charge * 9.0, 0.3, 2.8, 14,
			Color(0.73, 0.58, 0.85, 0.19 + charge * 0.57), 1.8, true)

static func _ghoula(c: CanvasItem, charge: float, sway: float) -> void:
	var crouch := 7.0 * charge
	_poly(c, [Vector2(-24,-3), Vector2(-20,-27+crouch), Vector2(-10,-43+crouch),
		Vector2(12,-47+crouch), Vector2(23,-29+crouch), Vector2(25,-3), Vector2(9,1), Vector2(-3,-3), Vector2(-14,1)], "643953")
	_poly(c, [Vector2(-14,-39+crouch), Vector2(-5,-53+crouch), Vector2(9,-52+crouch), Vector2(17,-41+crouch),
		Vector2(13,-26+crouch), Vector2(4,-22+crouch), Vector2(-8,-26+crouch)], "a95d58")
	c.draw_line(Vector2(-11, -41 + crouch), Vector2(14, -38 + crouch), Color("d88972"), 3.0)
	c.draw_rect(Rect2(2,-38+crouch,4,2), Color("ffe2ac"))
	c.draw_rect(Rect2(10,-38+crouch,3,2), Color("ffe2ac"))
	c.draw_line(Vector2(1,-29+crouch),Vector2(10,-29+crouch),Color("31243b"),3.0)
	c.draw_line(Vector2(16,-25+crouch),Vector2(26,-14+sway+crouch),Color("ba7260"),6.0)
