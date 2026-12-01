extends CanvasLayer
## Photo mode (Godot only). Opened from the pause menu: the world stays frozen, the HUD hides, and you can move
## and zoom the camera, pick a film look, add a vignette or a rule-of-thirds grid, and save a PNG.
## Photos go to user://photos (on the web the browser downloads them instead).
## main.gd makes one of these in _ready and calls open(); close() goes back to the pause menu.

var main: Node
var on := false
var filt := 0
var zoom_i := 0
var vignette := true
var grid := false
var offs := Vector2.ZERO
var _cam0 := Vector2.ZERO
var _zoom0 := 1.0
var _msg_t := 0.0
var _flash := 0.0
var _busy := false
var shots := 0   # photos taken this session (the tests read it)
var last_path := ""

const FILTERS := [["No filter", "من غير فلتر"], ["Warm film", "فيلم دافي"], ["Cool night", "ليل بارد"], ["Black and white", "أبيض وأسود"], ["Faded", "باهت"]]
const ZOOMS := [1.0, 1.3, 1.7, 2.2]
const SHADER := """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform int mode = 0;
uniform float vig = 1.0;
uniform float seed = 0.0;
void fragment() {
	vec3 col = textureLod(screen_tex, SCREEN_UV, 0.0).rgb;
	float l = dot(col, vec3(0.299, 0.587, 0.114));
	if (mode == 1) {        // warm film: warmer, a gentle S-curve
		col = col * vec3(1.16, 1.02, 0.8) + vec3(0.04, 0.015, 0.0);
		col = mix(col, smoothstep(0.0, 1.0, col), 0.4);
	} else if (mode == 2) { // cool night: teal shadows
		col = mix(col, vec3(l * 0.82, l, l * 1.15), 0.35) * vec3(0.92, 1.0, 1.08);
	} else if (mode == 3) { // black and white with some contrast
		col = vec3(smoothstep(0.04, 0.96, l));
	} else if (mode == 4) { // faded: lifted blacks, less colour
		col = mix(vec3(0.12, 0.1, 0.12), col, 0.82);
		col = mix(vec3(dot(col, vec3(0.333))), col, 0.7);
	}
	if (mode > 0) {         // a little film grain
		float g = fract(sin(dot(SCREEN_UV * 731.0 + seed, vec2(12.9898, 78.233))) * 43758.5453);
		col += (g - 0.5) * 0.045;
	}
	if (vig > 0.5) {
		vec2 d = SCREEN_UV - 0.5;
		col *= 1.0 - dot(d, d) * 0.95;
	}
	COLOR = vec4(col, 1.0);
}
"""

var _rect: ColorRect
var _ui: CanvasLayer
var _help: Label
var _over: Control

func _ready() -> void:
	layer = 5   # over the world and the HUD, under the menus
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_rect = ColorRect.new()
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = SHADER
	var mat := ShaderMaterial.new()
	mat.shader = sh
	_rect.material = mat
	add_child(_rect)
	_ui = CanvasLayer.new()   # the help line and the grid, hidden while the photo is taken
	_ui.layer = 6
	_ui.visible = false
	add_child(_ui)
	_over = Control.new()
	_over.set_anchors_preset(Control.PRESET_FULL_RECT)
	_over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_over.draw.connect(_draw_over)
	_ui.add_child(_over)
	_help = Label.new()
	_help.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_help.offset_top = -40
	_help.offset_bottom = -8
	_help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_help.add_theme_font_size_override("font_size", 15)
	_help.add_theme_color_override("font_color", Color("ffe8b0"))
	_help.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_help.add_theme_constant_override("outline_size", 6)
	_ui.add_child(_help)

func T(en: String, ar: String) -> String:
	return Lang.t(en, ar)

func open() -> void:
	on = true
	visible = true
	_ui.visible = true
	offs = Vector2.ZERO
	zoom_i = 0
	_cam0 = main.cam_tl
	_zoom0 = main.zoom
	main.shake = 0.0
	main.state = "photo"
	main.menus.close()
	main.hud.visible = false
	_apply()

func close() -> void:
	on = false
	visible = false
	_ui.visible = false
	main.cam_tl = _cam0
	main.zoom = _zoom0
	main._apply_cam()
	main.hud.visible = true
	main.state = "paused"
	main.menus.show_pause()

func _apply() -> void:
	main.cam_tl = _cam0 + offs
	main.zoom = ZOOMS[zoom_i]
	main._apply_cam()
	var mat: ShaderMaterial = _rect.material
	mat.set_shader_parameter("mode", filt)
	mat.set_shader_parameter("vig", 1.0 if vignette else 0.0)
	_rect.visible = filt > 0 or vignette
	if _msg_t <= 0:
		var k := func(a): return Controls.key_name(a)
		_help.text = T("Photo mode  ·  %s move  ·  %s take the photo  ·  %s filter: %s  ·  %s zoom ×%s  ·  %s vignette  ·  %s grid  ·  %s back",
			"وضع التصوير  ·  %s حرّك  ·  %s صوّر  ·  %s الفلتر: %s  ·  %s زووم ×%s  ·  %s تغميق الأطراف  ·  %s الشبكة  ·  %s رجوع") % [
			T("Arrows", "الأسهم"), k.call("jump"), k.call("attack"), T(FILTERS[filt][0], FILTERS[filt][1]), k.call("dash"), str(ZOOMS[zoom_i]),
			k.call("secondary"), k.call("map"), k.call("pause")]
	_over.queue_redraw()

func _process(dt: float) -> void:
	if not on:
		return
	var v := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if v != Vector2.ZERO:
		offs += v * 320.0 * dt / ZOOMS[zoom_i]
		offs.x = clampf(offs.x, -720.0, 720.0)
		offs.y = clampf(offs.y, -420.0, 420.0)
	if _msg_t > 0:
		_msg_t -= dt
	if _flash > 0:
		_flash -= dt
	(_rect.material as ShaderMaterial).set_shader_parameter("seed", float(Engine.get_process_frames() % 97))
	_apply()

func _input(e: InputEvent) -> void:
	if not on or _busy:
		return
	if e.is_action_pressed("jump"):
		take()
	elif e.is_action_pressed("attack"):
		filt = (filt + 1) % FILTERS.size()
	elif e.is_action_pressed("dash"):
		zoom_i = (zoom_i + 1) % ZOOMS.size()
	elif e.is_action_pressed("secondary"):
		vignette = not vignette
	elif e.is_action_pressed("map"):
		grid = not grid
	elif e.is_action_pressed("pause") or e.is_action_pressed("ui_cancel"):
		close()
	else:
		return
	get_viewport().set_input_as_handled()
	_apply()

## saves what's on screen, without the help line and the grid
func take() -> void:
	_busy = true
	_ui.visible = false
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	_ui.visible = true
	_busy = false
	if img == null or img.is_empty():   # no picture to save (a headless run)
		return
	_flash = 0.25
	Audio.sfx("pick", 0.9)
	var t := Time.get_datetime_dict_from_system()
	var fname := "sotouhy-%04d%02d%02d-%02d%02d%02d.png" % [t.year, t.month, t.day, t.hour, t.minute, t.second]
	shots += 1
	if OS.has_feature("web"):   # a browser can't write a folder: hand the file to the browser as a download
		JavaScriptBridge.download_buffer(img.save_png_to_buffer(), fname, "image/png")
		last_path = fname
		_say(T("Saved: your browser downloaded %s" % fname, "اتحفظت: المتصفح نزّل %s" % fname))
	else:
		DirAccess.make_dir_recursive_absolute("user://photos")
		last_path = "user://photos/" + fname
		img.save_png(last_path)
		_say(T("Saved to %s" % ProjectSettings.globalize_path(last_path), "اتحفظت في %s" % ProjectSettings.globalize_path(last_path)))
	if main.has_method("_ach"):
		main._ach("photo")

func _say(s: String) -> void:
	_help.text = s
	_msg_t = 3.0

func _draw_over() -> void:
	var sz := _over.size
	if grid:   # rule of thirds
		for k in [1, 2]:
			_over.draw_line(Vector2(sz.x * k / 3.0, 0), Vector2(sz.x * k / 3.0, sz.y), Color(1, 1, 1, 0.35), 1)
			_over.draw_line(Vector2(0, sz.y * k / 3.0), Vector2(sz.x, sz.y * k / 3.0), Color(1, 1, 1, 0.35), 1)
	if _flash > 0:   # the shutter
		_over.draw_rect(Rect2(Vector2.ZERO, sz), Color(1, 1, 1, _flash * 2.4))
	# corner marks, like a viewfinder
	var c := Color(1, 1, 1, 0.6)
	for p in [[Vector2(24, 24), 1, 1], [Vector2(sz.x - 24, 24), -1, 1], [Vector2(24, sz.y - 52), 1, -1], [Vector2(sz.x - 24, sz.y - 52), -1, -1]]:
		_over.draw_line(p[0], p[0] + Vector2(p[1] * 22, 0), c, 2)
		_over.draw_line(p[0], p[0] + Vector2(0, p[2] * 22), c, 2)
