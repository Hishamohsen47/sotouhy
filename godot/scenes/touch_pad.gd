extends Node2D
## On-screen buttons for phones and tablets (the web's #pad). Only shown on touch screens, and only while
## running. Each button is a TouchScreenButton that presses the same input action as the keyboard or a pad,
## so the game code doesn't know or care where the press came from.
##
## Left thumb: ◀ ▶ run, ▼ drop through platforms or use a kiosk. Right thumb: roll, throw, Noor skill,
## hit (hold for a heavy), jump (hold to jump higher). Top right, under the minimap: map and pause.
## `force = true` shows them anywhere (screenshots and tests: `--touch`).

var main: Node
var force := false
var _buttons: Array[TouchScreenButton] = []
var _tex := {}

const INK := Color("f3e6c8")

func _ready() -> void:
	_tex.n = _circle(64, Color(14 / 255.0, 11 / 255.0, 22 / 255.0, 0.45), Color(1, 1, 1, 0.3))
	_tex.p = _circle(64, Color(242 / 255.0, 165 / 255.0, 65 / 255.0, 0.45), Color(1, 1, 1, 0.5))
	_tex.sn = _circle(44, Color(14 / 255.0, 11 / 255.0, 22 / 255.0, 0.45), Color(1, 1, 1, 0.3))
	_tex.sp = _circle(44, Color(242 / 255.0, 165 / 255.0, 65 / 255.0, 0.45), Color(1, 1, 1, 0.5))
	_add("move_left", Vector2(58, 478), "left", true)
	_add("move_right", Vector2(138, 478), "right", true)
	_add("move_down", Vector2(98, 404), "down", true, true)
	_add("move_up", Vector2(98, 346), "jump", false, true)
	_buttons.back().hide()
	_add("dash", Vector2(616, 478), "roll")
	_add("secondary", Vector2(688, 478), "throw")
	_add("skill", Vector2(760, 478), "skill")
	_add("attack", Vector2(832, 478), "attack")
	_add("jump", Vector2(904, 466), "jump")
	_add("map", Vector2(866, 160), "map", false, true)
	_add("pause", Vector2(920, 160), "pause", false, true)

static func _circle(d: int, fill: Color, edge: Color) -> ImageTexture:
	var img := Image.create_empty(d, d, false, Image.FORMAT_RGBA8)
	var c := (d - 1) / 2.0
	for y in d:
		for x in d:
			var r := Vector2(x - c, y - c).length()
			if r <= c - 1.5:
				img.set_pixel(x, y, fill)
			elif r <= c:
				img.set_pixel(x, y, edge)
	return ImageTexture.create_from_image(img)

func _add(action: String, center: Vector2, glyph: String, passby := false, small := false) -> void:
	var b := TouchScreenButton.new()
	var d := 44 if small else 64
	b.texture_normal = _tex.sn if small else _tex.n
	b.texture_pressed = _tex.sp if small else _tex.p
	b.position = center - Vector2(d, d) / 2.0
	var sh := CircleShape2D.new()
	sh.radius = d * 0.62   # a little bigger than it looks: thumbs are imprecise
	b.shape = sh
	b.action = action
	b.passby_press = passby
	b.visibility_mode = TouchScreenButton.VISIBILITY_ALWAYS   # the whole pad hides itself when there is no touch screen
	add_child(b)
	var g := Node2D.new()
	g.position = Vector2(d, d) / 2.0
	g.draw.connect(_glyph.bind(g, glyph, d / 64.0))
	b.add_child(g)
	_buttons.append(b)

func _process(_dt: float) -> void:
	var st: String = main.state if main else "play"
	visible = st == "play" and (force or DisplayServer.is_touchscreen_available())
	if not visible:
		return
	var map_open: bool = main != null and main.map_open
	var travel: bool = map_open and main.hud.map_full.travel
	for button in _buttons:
		match button.action:
			"move_up": button.visible = map_open and not travel
			"move_down", "secondary": button.visible = not travel
			"attack", "skill", "dash", "pause": button.visible = not map_open

func _tri(g: Node2D, pts: Array) -> void:
	g.draw_colored_polygon(PackedVector2Array(pts), INK)

func _glyph(g: Node2D, kind: String, k: float) -> void:
	var s := 10.0 * k
	match kind:
		"left": _tri(g, [Vector2(-s, 0), Vector2(s * 0.8, -s), Vector2(s * 0.8, s)])
		"right": _tri(g, [Vector2(s, 0), Vector2(-s * 0.8, -s), Vector2(-s * 0.8, s)])
		"down": _tri(g, [Vector2(0, s), Vector2(-s, -s * 0.8), Vector2(s, -s * 0.8)])
		"jump": _tri(g, [Vector2(0, -s * 1.1), Vector2(-s * 1.1, s * 0.8), Vector2(s * 1.1, s * 0.8)])
		"roll":
			g.draw_arc(Vector2.ZERO, s, -PI * 0.2, PI * 1.4, 20, INK, 3 * k)
			_tri(g, [Vector2(s * 0.81, -s * 0.59) + Vector2(5, 3) * k, Vector2(s * 0.81, -s * 0.59) + Vector2(-5, 3) * k, Vector2(s * 0.81, -s * 0.59) + Vector2(0, -6) * k])
		"throw":   # a four-pointed star (✦)
			_tri(g, [Vector2(0, -s * 1.2), Vector2(s * 0.3, -s * 0.3), Vector2(s * 1.2, 0), Vector2(s * 0.3, s * 0.3), Vector2(0, s * 1.2), Vector2(-s * 0.3, s * 0.3), Vector2(-s * 1.2, 0), Vector2(-s * 0.3, -s * 0.3)])
		"skill":   # a burst (✺)
			for i in 8:
				var a := i * TAU / 8
				g.draw_line(Vector2(cos(a), sin(a)) * s * 0.4, Vector2(cos(a), sin(a)) * s * 1.15, INK, 2.5 * k)
			g.draw_circle(Vector2.ZERO, s * 0.32, INK)
		"attack":   # two crossed sticks (⚔)
			g.draw_line(Vector2(-s, -s), Vector2(s, s), INK, 3.5 * k)
			g.draw_line(Vector2(s, -s), Vector2(-s, s), INK, 3.5 * k)
		"map":
			g.draw_rect(Rect2(-s * 0.9, -s * 0.7, s * 1.8, s * 1.4), INK, false, 2.0)
			g.draw_line(Vector2(-s * 0.3, -s * 0.7), Vector2(-s * 0.3, s * 0.7), INK, 1.5)
			g.draw_line(Vector2(s * 0.3, -s * 0.7), Vector2(s * 0.3, s * 0.7), INK, 1.5)
		"pause":
			g.draw_rect(Rect2(-s * 0.6, -s * 0.7, s * 0.4, s * 1.4), INK)
			g.draw_rect(Rect2(s * 0.2, -s * 0.7, s * 0.4, s * 1.4), INK)
