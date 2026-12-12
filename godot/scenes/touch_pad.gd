extends Node2D
## On-screen buttons for phones and tablets (the web's #pad). Only shown on touch screens, and only while
## running. Each button is a TouchScreenButton that presses the same input action as the keyboard or a pad,
## so the game code doesn't know or care where the press came from.
##
## Left thumb: analog movement and a separate Down button. Right thumb: jump, roll, both
## weapons (including throwables), both Noor skills, and heal. Map and pause sit under the minimap.
## `force = true` shows them anywhere (screenshots and tests: `--touch`).

var main: Node
var force := false
var _buttons: Array[TouchScreenButton] = []
var _tex := {}

const INK := Color("f3e6c8")
const STICK_CENTER := Vector2(106, 444)
const STICK_RADIUS := 57.0
const STICK_DEADZONE := 0.17
const PLAYER_RADIUS := 36.0
const FADE_MARGIN := 30.0
const FADED_ALPHA := 0.22
var _finger := -1
var _stick := Vector2.ZERO
var _stick_visible := false
var _stick_alpha := 1.0

func _ready() -> void:
	_tex.n = _circle(64, Color(14 / 255.0, 11 / 255.0, 22 / 255.0, 0.45), Color(1, 1, 1, 0.3))
	_tex.p = _circle(64, Color(242 / 255.0, 165 / 255.0, 65 / 255.0, 0.45), Color(1, 1, 1, 0.5))
	_tex.sn = _circle(44, Color(14 / 255.0, 11 / 255.0, 22 / 255.0, 0.45), Color(1, 1, 1, 0.3))
	_tex.sp = _circle(44, Color(242 / 255.0, 165 / 255.0, 65 / 255.0, 0.45), Color(1, 1, 1, 0.5))
	_add("move_left", Vector2(58, 478), "left", true)
	_add("move_right", Vector2(138, 478), "right", true)
	_add("move_down", Vector2(199, 459), "down", false, true)
	_add("move_up", Vector2(98, 346), "jump", false, true)
	_buttons.back().hide()
	_add("skill_alt", Vector2(751, 300), "skill", false, false, 2)
	_add("skill", Vector2(827, 300), "skill", false, false, 1)
	_add("flask", Vector2(903, 288), "flask")
	_add("weapon_alt", Vector2(751, 382), "attack", false, false, 2)
	_add("dash", Vector2(903, 382), "roll")
	_add("attack", Vector2(827, 382), "attack", false, false, 1)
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

func _add(action: String, center: Vector2, glyph: String, passby := false, small := false, slot := 0) -> void:
	var b := TouchScreenButton.new()
	var d := 44 if small else 64
	b.texture_normal = _tex.sn if small else _tex.n
	b.texture_pressed = _tex.sp if small else _tex.p
	b.position = center - Vector2(d, d) / 2.0
	var sh := CircleShape2D.new()
	sh.radius = d * 0.54   # a little bigger than it looks: thumbs are imprecise
	b.shape = sh
	b.action = action
	b.passby_press = passby
	b.visibility_mode = TouchScreenButton.VISIBILITY_ALWAYS   # the whole pad hides itself when there is no touch screen
	add_child(b)
	var g := Node2D.new()
	g.position = Vector2(d, d) / 2.0
	g.draw.connect(_glyph.bind(g, glyph, d / 64.0, slot))
	b.add_child(g)
	_buttons.append(b)

func _process(_dt: float) -> void:
	var st: String = main.state if main else "play"
	visible = st == "play" and (force or DisplayServer.is_touchscreen_available())
	var enabled := _stick_enabled()
	if not enabled:
		reset_movement()
	if enabled != _stick_visible:
		_stick_visible = enabled
		queue_redraw()
	if not visible:
		_update_player_overlap(Vector2.ZERO, false)
		return
	var map_open: bool = main != null and main.map_open
	var travel: bool = map_open and main.hud.map_full.travel
	for button in _buttons:
		match button.action:
			"move_left", "move_right": button.visible = map_open
			"move_up": button.visible = map_open and not travel
			"move_down", "weapon_alt": button.visible = not travel
			"attack", "skill", "skill_alt", "dash", "pause", "flask": button.visible = not map_open
	var player_local := to_local(main.hud.cine.nour_screen()) if main != null and not map_open else Vector2.ZERO
	_update_player_overlap(player_local, main != null and not map_open)

func _overlap_alpha(player_local: Vector2, control_center: Vector2, control_radius: float) -> float:
	var distance := player_local.distance_to(control_center)
	var fade_start := PLAYER_RADIUS + control_radius
	var fade_t := clampf(inverse_lerp(fade_start, fade_start + FADE_MARGIN, distance), 0.0, 1.0)
	fade_t = fade_t * fade_t * (3.0 - 2.0 * fade_t)
	return lerpf(FADED_ALPHA, 1.0, fade_t)

func _update_player_overlap(player_local: Vector2, active: bool) -> void:
	var stick_alpha := _overlap_alpha(player_local, STICK_CENTER, STICK_RADIUS) if active else 1.0
	if not is_equal_approx(stick_alpha, _stick_alpha):
		_stick_alpha = stick_alpha
		queue_redraw()
	for button in _buttons:
		if active and button.visible:
			var button_size: Vector2 = button.texture_normal.get_size()
			var button_center: Vector2 = button.position + button_size * 0.5
			button.modulate.a = _overlap_alpha(player_local, button_center, button_size.x * 0.5)
		else:
			button.modulate.a = 1.0

func _tri(g: Node2D, pts: Array) -> void:
	g.draw_colored_polygon(PackedVector2Array(pts), INK)

func _glyph(g: Node2D, kind: String, k: float, slot: int) -> void:
	var s := 10.0 * k
	match kind:
		"left": _tri(g, [Vector2(-s, 0), Vector2(s * 0.8, -s), Vector2(s * 0.8, s)])
		"right": _tri(g, [Vector2(s, 0), Vector2(-s * 0.8, -s), Vector2(-s * 0.8, s)])
		"down": _tri(g, [Vector2(0, s), Vector2(-s, -s * 0.8), Vector2(s, -s * 0.8)])
		"jump": _tri(g, [Vector2(0, -s * 1.1), Vector2(-s * 1.1, s * 0.8), Vector2(s * 1.1, s * 0.8)])
		"roll":
			g.draw_arc(Vector2.ZERO, s, -PI * 0.2, PI * 1.4, 20, INK, 3 * k)
			_tri(g, [Vector2(s * 0.81, -s * 0.59) + Vector2(5, 3) * k, Vector2(s * 0.81, -s * 0.59) + Vector2(-5, 3) * k, Vector2(s * 0.81, -s * 0.59) + Vector2(0, -6) * k])
		"skill":   # a burst (✺)
			for i in 8:
				var a := i * TAU / 8
				g.draw_line(Vector2(cos(a), sin(a)) * s * 0.4, Vector2(cos(a), sin(a)) * s * 1.15, INK, 2.5 * k)
			g.draw_circle(Vector2.ZERO, s * 0.32, INK)
		"flask":
			g.draw_rect(Rect2(-5, -4, 10, 13), INK, false, 2.0)
			g.draw_rect(Rect2(-3, -8, 6, 4), INK)
			g.draw_line(Vector2(-4, 3), Vector2(4, 3), Color("ffb77b"), 2.0)
			g.draw_line(Vector2(0, -1), Vector2(0, 7), Color("ffb77b"), 2.0)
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
	if slot > 0:
		g.draw_string(ThemeDB.fallback_font, Vector2(12, 20) * k, str(slot), HORIZONTAL_ALIGNMENT_CENTER, 12 * k, 13, Color("ffcd93"))

func _stick_enabled() -> bool:
	return (force or DisplayServer.is_touchscreen_available()) and (main == null or (main.state == "play" and not main.map_open))

func movement_axis() -> float:
	if not _stick_enabled():
		return 0.0
	var amount := absf(_stick.x)
	return signf(_stick.x) * clampf(inverse_lerp(STICK_DEADZONE, 1.0, amount), 0.0, 1.0)

func reset_movement() -> void:
	if _finger == -1:
		return
	_finger = -1
	_stick = Vector2.ZERO
	queue_redraw()

func _move_stick(position_on_pad: Vector2) -> void:
	_stick = ((position_on_pad - STICK_CENTER) / STICK_RADIUS).limit_length()
	queue_redraw()

func _notification(kind: int) -> void:
	if kind == NOTIFICATION_APPLICATION_FOCUS_OUT or kind == NOTIFICATION_APPLICATION_PAUSED:
		reset_movement()

func _input(event: InputEvent) -> void:
	if not _stick_enabled():
		return
	if event is InputEventScreenTouch:
		if event.index == _finger and (not event.pressed or event.canceled):
			reset_movement()
			get_viewport().set_input_as_handled()
		elif _finger == -1 and event.pressed and not event.canceled:
			var local := make_input_local(event) as InputEventScreenTouch
			if local.position.distance_to(STICK_CENTER) <= STICK_RADIUS + 10.0:
				_finger = event.index
				_move_stick(local.position)
				get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag and event.index == _finger:
		var local := make_input_local(event) as InputEventScreenDrag
		_move_stick(local.position)
		get_viewport().set_input_as_handled()

func _draw() -> void:
	if not _stick_enabled():
		return
	var background := Color("150e22a0")
	background.a *= _stick_alpha
	draw_circle(STICK_CENTER, STICK_RADIUS, background)
	var ring := Color("c5a8c985")
	ring.a *= _stick_alpha
	draw_arc(STICK_CENTER, STICK_RADIUS, 0, TAU, 48, ring, 2, true)
	var axis := Color("c5a8c94b")
	axis.a *= _stick_alpha
	draw_line(STICK_CENTER - Vector2(39, 0), STICK_CENTER + Vector2(39, 0), axis, 2)
	var thumb := STICK_CENTER + _stick * 39.0
	var thumb_color := Color("cc9965c4") if _finger >= 0 else Color("413049dd")
	thumb_color.a *= _stick_alpha
	draw_circle(thumb, 23, thumb_color)
	var thumb_ring := Color("f0cf9a98")
	thumb_ring.a *= _stick_alpha
	draw_arc(thumb, 22, 0, TAU, 36, thumb_ring, 1.5, true)
