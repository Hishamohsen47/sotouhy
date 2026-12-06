extends CanvasLayer
## Cairo behind and in front of the rooftops: a port of genLayers(), drawSky(), drawLayer(), drawRays(),
## drawFog(), drawMotes() and drawVignette() in game/index.html.
##
## Back (this layer, under the world): dithered sky, stars, the sun or moon, the far skyline (with each
## district's landmark: the Downtown tower, Islamic domes and minarets, the Giza pyramids, the Nile with
## its bridge and feluccas), a haze tint, the mid layer with lit windows and dishes, light rays, and fog.
## Front (a second layer over the world): a thin fog, the near rooftops and cables, dust motes, vignette.
##
## Each layer is drawn once into its own node (Godot keeps the draw commands) and only moves for parallax:
## ox = -((cam.x * f) mod LW), oy = -cam.y * yf + dy, the same numbers as the web.
## Works in the web's 960×540 screen units; the layer is scaled 0.5 onto the 480×270 viewport.

const Rng = preload("res://autoload/rng.gd")
const W := 960.0
const H := 540.0
const LW := 1600.0
const CH := 540.0   # one maze room's height (Room.CH)
const DEFAULT_CITY_COLORS := ["e68b72", "f9c079"]
const CITY_COLORS := {
	"Downtown": ["c58c59", "e7b57a"],
	"Islamic Cairo": ["ba708d", "f4c885"],
	"Zamalek": ["629cae", "b7e5dd"],
	"Giza": ["9f85bf", "e4bef5"],
	"Maadi": ["79a68c", "e5d5a3"],
	"Helwan": ["6683ac", "e7ac68"],
	"El-Shobak El-Gharbi": ["86a3a3", "b3c9ae"],
	"Sinai": ["7796a7", "b3c7d0"],
	"Aswan": ["748299", "e9b46f"],
}
const DISTRICT_SKIES := {
	"Downtown": ["41364c", "9c6254", "efb56a"],
	"Helwan": ["101b33", "223852", "506577"],
	"El-Shobak El-Gharbi": ["101c2a", "2a474f", "5c7e70"],
	"Sinai": ["223647", "61717a", "a4b5b8"],
	"Aswan": ["101a2e", "2b3b51", "796255"],
}
const DISTRICT_ORBS := {
	"Downtown": {c = "ffe6ab", x = 0.66, y = 0.52, r = 35.0, glow = "rgba(255,181,103,.52)"},
	"Helwan": {c = "a9bdd8", x = 0.79, y = 0.27, r = 14.0, glow = "rgba(106,154,220,.15)"},
	"El-Shobak El-Gharbi": {c = "dfe6cf", x = 0.69, y = 0.24, r = 20.0, glow = "rgba(180,211,206,.24)"},
	"Sinai": {c = "c9d8dc", x = 0.76, y = 0.27, r = 16.0, glow = "rgba(167,205,221,.18)"},
	"Aswan": {c = "c2cbca", x = 0.26, y = 0.20, r = 11.0, glow = "rgba(151,177,208,.14)"},
}

var D: Dictionary = {}
var rng: Rng
var t := 0.0
var event := ""      # tonight's district event; "ramadan" hangs lantern garlands in the foreground (Godot only)
var light := false   # "light" graphics: no fog, rays or motes (GFX==='light' on the web)
var dark := Color.WHITE   # the lights module tints the backdrop the same as the world
var stars: Array = []
var motes: Array = []
var rain: Array = []     # rain night (Godot only): falling streaks over everything
var flash := 0.0         # lightning: a white flash that fades (softer with Reduced flashing)
var soft := false        # the "Reduced flashing" setting
var _rain: Node2D
var sky_life: Array = []  # Godot round 22: pigeon flocks wheeling past, shooting stars and a blinking plane (cosmetic, randf)
var _sky_cd := 1.5

var _root: Node2D
var _sky: Sprite2D
var _sky_fx: Node2D     # stars and the orb, redrawn every frame (they twinkle and drift)
var _clouds: Node2D
var _far: Node2D
var _haze: ColorRect
var _mid: Node2D
var _rays: Node2D
var _fog_b: Node2D
var _front: CanvasLayer
var _fog_f: Node2D
var _fore: Node2D
var _motes: Node2D
var _vig: ColorRect
var _lists := {}        # node name -> list of draw commands
var _blob: GradientTexture2D
var _orb_glow: GradientTexture2D
var _orb: Dictionary

func set_layers_visible(enabled: bool) -> void:
	visible = enabled
	_front.visible = enabled

func _init() -> void:
	layer = -1
	scale = Vector2(0.5, 0.5)
	_blob = _radial([0.0, 1.0], [Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	_orb_glow = _radial([0.1, 1.0], [Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	_root = Node2D.new(); add_child(_root)
	_sky = Sprite2D.new(); _sky.centered = false; _sky.scale = Vector2(2, 2); _root.add_child(_sky)
	_sky_fx = _node(_root, "sky_fx"); _sky_fx.draw.connect(_draw_sky_fx)
	_clouds = _layer_node(_root, "clouds")
	_far = _layer_node(_root, "far")
	_haze = ColorRect.new(); _haze.size = Vector2(W, H); _haze.mouse_filter = Control.MOUSE_FILTER_IGNORE; _root.add_child(_haze)
	_mid = _layer_node(_root, "mid")
	_rays = _node(_root, "rays"); _rays.draw.connect(_draw_rays)
	var add := CanvasItemMaterial.new(); add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_rays.material = add
	_fog_b = _layer_node(_root, "fog")
	_front = CanvasLayer.new(); _front.name = "Front"; _front.layer = 1; _front.scale = Vector2(0.5, 0.5); add_child(_front)
	_fog_f = _node(_front, "fog_f"); _fog_f.draw.connect(_replay.bind(_fog_f, "fog"))
	_fore = _layer_node(_front, "fore")
	_motes = _node(_front, "motes"); _motes.draw.connect(_draw_motes)
	_rain = _node(_front, "rain"); _rain.draw.connect(_draw_rain)
	for i in 140:
		rain.append(Vector3(randf_range(0, W + 200), randf_range(0, H), randf_range(0.7, 1.2)))
	_vig = ColorRect.new(); _vig.size = Vector2(W, H); _vig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := ShaderMaterial.new(); sh.shader = _vignette_shader(); _vig.material = sh
	_front.add_child(_vig)
	for i in 40:   # cosmetic, so randf is fine (Math.random on the web)
		motes.append({x = randf_range(0, W), y = randf_range(0, H), s = randf_range(0.5, 1.8), v = randf_range(4, 14), p = randf_range(0, 6)})

func _node(parent: Node, n: String) -> Node2D:
	var c := Node2D.new(); c.name = n; parent.add_child(c)
	return c

func _layer_node(parent: Node, n: String) -> Node2D:
	var c := _node(parent, n)
	c.draw.connect(_replay.bind(c, n))
	return c

static func _radial(offs: Array, cols: Array) -> GradientTexture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array(offs)
	g.colors = PackedColorArray(cols)
	var tx := GradientTexture2D.new()
	tx.gradient = g; tx.fill = GradientTexture2D.FILL_RADIAL
	tx.fill_from = Vector2(0.5, 0.5); tx.fill_to = Vector2(1.0, 0.5)
	tx.width = 128; tx.height = 128
	return tx

static func _vignette_shader() -> Shader:
	var s := Shader.new()
	# drawVignette(): a radial darkening from 0.35·H to 0.95·H, up to 50% black
	s.code = "shader_type canvas_item;\nvoid fragment(){ float d = length((SCREEN_UV - 0.5) * vec2(960.0, 540.0));\n COLOR = vec4(0.0, 0.0, 0.0, 0.5 * clamp((d - 189.0) / 324.0, 0.0, 1.0)); }"
	return s

## "#rrggbb" or "rgba(r,g,b,a)" (the web's colour strings) to a Color
static func css(s: String) -> Color:
	if s.begins_with("#"):
		return Color(s)
	var p := s.substr(s.find("(") + 1).trim_suffix(")").split(",")
	var a := float(p[3]) if p.size() > 3 else 1.0
	return Color(float(p[0]) / 255.0, float(p[1]) / 255.0, float(p[2]) / 255.0, a)

## "r,g,b" (D.fog, D.rim) and an alpha
static func rgb(s: String, a: float) -> Color:
	var p := s.split(",")
	return Color(float(p[0]) / 255.0, float(p[1]) / 255.0, float(p[2]) / 255.0, a)

func R(a: float, b: float) -> float:
	return a + rng.next() * (b - a)

func RI(a: int, b: int) -> int:
	return int(floor(R(a, b + 1)))

func pick(arr: Array):
	return arr[mini(int(floor(rng.next() * arr.size())), arr.size() - 1)]

# ---------------------------------------------------------------- building the layers (genLayers)

var _cur: Array   # the list being filled

func _rect(x: float, y: float, w: float, h: float, c: Color) -> void:
	_cur.append([0, Rect2(x, y, w, h), c])

func _poly(pts: Array, c: Color) -> void:
	_cur.append([1, PackedVector2Array(pts), c])

func _stroke(pts: Array, c: Color, w: float) -> void:
	_cur.append([2, PackedVector2Array(pts), c, w])

func _glow(cx: float, cy: float, r: float, c: Color) -> void:
	_cur.append([3, Rect2(cx - r, cy - r, r * 2, r * 2), c])

## points on an ellipse (canvas ellipse(): centre, radii, rotation, from a0 to a1)
static func ell(cx: float, cy: float, rx: float, ry: float, rot: float, a0: float, a1: float, n := 16) -> Array:
	var out := []
	for i in n + 1:
		var a := a0 + (a1 - a0) * i / n
		var p := Vector2(cos(a) * rx, sin(a) * ry).rotated(rot)
		out.append(Vector2(cx, cy) + p)
	return out

## a quadratic Bézier from a to b with control c, as a polyline
static func quad(a: Vector2, c: Vector2, b: Vector2, n := 12) -> Array:
	var out := []
	for i in n + 1:
		var k := float(i) / n
		out.append(a.lerp(c, k).lerp(c.lerp(b, k), k))
	return out

## Maadi villas use their own random stream, separate from the city layers.
func _godot_mid(name: String, mb: float, midc: Color, win: Color) -> void:
	if name != "Maadi":
		return
	var rr := RandomNumberGenerator.new()
	rr.seed = hash([name, int(D.len), 29])
	var x := rr.randf_range(0, 120)
	while x < LW:
		var w := rr.randf_range(120, 200)
		var top := mb - rr.randf_range(80, 140)
		_rect(x, top, w, H, midc.lightened(0.03))
		_poly([Vector2(x - 8, top), Vector2(x + w * 0.5, top - 26), Vector2(x + w + 8, top)], midc.darkened(0.15))
		for j in 3:
			_rect(x + 14 + j * (w - 34) / 2.0, top + 22, 12, 16, Color(win, 0.75))
		if rr.randf() < 0.7:   # the pool glows on the flat side roof
			var px := x + w + 4; var pw := rr.randf_range(50, 80)
			_rect(px, top + 34, pw + 10, H, midc)
			_rect(px + 5, top + 28, pw, 6, Color("5fe3e8", 0.85)); _rect(px + 5, top + 28, pw, 2, Color("d8ffff", 0.9))
			_glow(px + 5 + pw / 2, top + 28, 50, Color("6ff0ff", 0.18))
			w += pw + 10
		_poly(ell(x + w * 0.3, top - 30, 9, 5, -0.5, 0, TAU, 10), midc); _rect(x + w * 0.3 - 1, top - 30, 2, 18, midc)
		var px2 := x - rr.randf_range(10, 24); var ph := rr.randf_range(70, 120)
		_rect(px2 - 2, top - ph + 60, 4, ph, midc)
		for j in 7:
			var an := -PI + j * PI / 6.0
			_poly(ell(px2 + cos(an) * 13, top - ph + 62 + sin(an) * 5, 15, 3, an * 0.6, 0, TAU, 8), midc)
		x += w + rr.randf_range(40, 160)

func _minaret(x: float, base: float, h: float, w: float, col: Color) -> void:
	_rect(x - w / 2, base - h, w, h, col); _rect(x - w / 2 - 3, base - h * 0.62, w + 6, 4, col); _rect(x - w / 2 - 2, base - h * 0.86, w + 4, 3, col)
	_rect(x - w * 0.35, base - h - 12, w * 0.7, 12, col)
	_poly([Vector2(x - w * 0.35, base - h - 12), Vector2(x, base - h - 30), Vector2(x + w * 0.35, base - h - 12)], col)

func set_render_scale(pixel_scale: Vector2) -> void:
	scale = pixel_scale
	_front.scale = pixel_scale

func setup(district: Dictionary, seed_value: int) -> void:
	D = district
	rng = Rng.new(seed_value + int(D.len))
	var name: String = D.name
	var river: bool = D.get("river", false)
	var farc := Color(D.far)
	var midc := Color(D.mid)
	var palette: Array = CITY_COLORS.get(name, DEFAULT_CITY_COLORS)
	var sky_tint := Color(palette[0])
	var trim := Color(palette[1])
	_setup_clouds(seed_value, sky_tint)
	var base := H * 0.74
	var art: String = D.get("art", "")
	var regional := art in ["harbour", "ridge", "islands"]
	var has_district_backdrop := DISTRICT_SKIES.has(name)
	# far skyline
	_cur = []
	var x := 0.0
	var fh: Array = D.get("far_h", [30, 120])   # Godot-only districts set their own heights (same number of draws)
	if not regional and not has_district_backdrop:
		while x < LW:
			var w := R(30, 90); var h := R(fh[0], fh[1])
			_rect(x, base - h, w, H, farc); x += w + R(-6, 10)
	if name == "Islamic Cairo":
		for i in 9:
			var cx := R(0, LW); var r := R(18, 40)
			_rect(cx - r, base - 70, r * 2, 90, farc)
			_poly(ell(cx, base - 70, r, r * 1.05, 0, PI, TAU), farc)
			_rect(cx - 1, base - 70 - r * 1.05 - 14, 2, 14, farc)
		for i in 12:
			var mx := R(0, LW); var mh := R(120, 210); var mw := R(6, 10)
			_minaret(mx, base, mh, mw, farc)
		for center in [LW * 0.25, LW * 0.74]:
			var stone := farc.lerp(trim, 0.29)
			_rect(center - 125, base - 73, 250, 88, stone)
			for bay in range(-105, 106, 42):
				var opening := farc.darkened(0.32)
				_poly(ell(center + bay, base - 38, 15, 17, 0, PI, TAU), opening)
				_rect(center + bay - 15, base - 38, 30, 46, opening)
				_poly(ell(center + bay, base - 73, 16, 11, 0, PI, TAU), stone.lightened(0.15))
				_rect(center + bay - 1, base - 90, 2, 7, stone)
			_poly(ell(center, base - 77, 51, 47, 0, PI, TAU), stone)
			_minaret(center - 147, base, 178, 15, stone)
			_minaret(center + 143, base, 204, 13, stone)
	if name == "Giza":
		for p in [[LW * 0.3, 190.0], [LW * 0.3 + 230, 160.0], [LW * 0.3 + 400, 80.0]]:
			var peak := Vector2(p[0], base + 10 - p[1] * 0.95)
			var ridge := Vector2(p[0] + p[1] * 0.32, base + 10)
			_poly([Vector2(p[0] - p[1], base + 10), peak, ridge], farc.lerp(trim, 0.26))
			_poly([peak, ridge, Vector2(p[0] + p[1], base + 10)], farc.darkened(0.12))
			var foot := Vector2(p[0] - p[1], base + 10)
			_poly([foot, peak.lerp(foot, 0.64), peak.lerp(ridge, 0.92), ridge], farc.lerp(Color("d69252"), 0.51))
			for course in [0.44, 0.60, 0.76, 0.90]:
				var a := peak.lerp(Vector2(p[0] - p[1], base + 10), course)
				var b := peak.lerp(ridge, course)
				_stroke([a, b], Color(farc, 0.28), 1.5)
		var xx := 0.0
		while xx < LW:
			var w := R(30, 70); var h := R(10, 50)
			_rect(xx, base - h + 20, w, H, farc); xx += w
	if name == "Maadi":   # round 29: leafy villa streets, a couple of tall towers on the Corniche, big round trees
		for i in 3:
			var tx2 := R(0, LW)
			_rect(tx2, base - R(150, 210), R(26, 40), H, farc)
		for i in 26:
			var cx := R(0, LW); var r := R(14, 30)
			_rect(cx - 2, base - r, 4, r, farc)
			_poly(ell(cx, base - r - r * 0.5, r, r * 0.8, 0, 0, TAU, 14), farc.lightened(0.04))
	if river and not has_district_backdrop:   # the Nile: water, a lit bridge and feluccas
		var wy := base - 4
		_cur.append([1, PackedVector2Array([Vector2(0, wy), Vector2(LW, wy), Vector2(LW, H), Vector2(0, H)]), PackedColorArray([Color("1d3b5c"), Color("1d3b5c"), Color("0a1426"), Color("0a1426")])])
		var glints := [css("rgba(255,220,150,.5)"), css("rgba(140,200,255,.4)"), css("rgba(255,120,120,.35)")]
		for i in 260:
			var gc: Color = pick(glints)
			var gx := R(0, LW); var gy := R(wy + 4, H)
			_rect(gx, gy, R(4, 18), 1, gc)
		var bc := Color("0d1830")
		var arc := [Vector2(0, wy - 26)]
		var x2 := 0.0
		while x2 <= LW:
			arc.append_array(quad(Vector2(x2, wy - 26), Vector2(x2 + 100, wy - 40), Vector2(x2 + 200, wy - 26), 8).slice(1))
			x2 += 200
		_stroke(arc, bc, 6)
		_stroke(arc, Color(trim, 0.26), 1.5)
		x2 = 0.0
		while x2 <= LW:
			_rect(x2 - 4, wy - 26, 8, 40, bc); x2 += 200
		x2 = 20.0
		while x2 < LW:
			var bridge_y := wy - 26 - sin(fmod(x2, 200.0) / 200.0 * PI) * 8
			_rect(x2, bridge_y - 9, 2, 10, bc)
			_rect(x2 - 1, bridge_y - 11, 4, 3, Color(trim, 0.82))
			_rect(x2 - 6, wy + 9, 14, 1, Color(trim, 0.28))
			_rect(x2 - 4, wy + 16, 9, 1, Color(trim, 0.14))
			x2 += 40
		for i in 7:
			var fx := R(0, LW); var fy := R(wy + 14, H - 30); var sc := R(0.6, 1.1)
			_poly([Vector2(fx - 22 * sc, fy), Vector2(fx + 22 * sc, fy), Vector2(fx + 16 * sc, fy + 6 * sc), Vector2(fx - 16 * sc, fy + 6 * sc)], Color("0b1222"))
			_poly([Vector2(fx - 2 * sc, fy), Vector2(fx - 2 * sc, fy - 44 * sc), Vector2(fx + 22 * sc, fy - 4 * sc)], css("rgba(240,230,210,.85)"))
			_rect(fx + 10 * sc, fy - 3 * sc, 3, 3, css("rgba(255,200,110,.9)"))
	if has_district_backdrop:
		var scenery := RandomNumberGenerator.new()
		scenery.seed = hash([seed_value, name, "district_backdrop"])
		match name:
			"Downtown": _draw_downtown(base, scenery)
			"Helwan": _draw_helwan(base, scenery)
			"El-Shobak El-Gharbi": _draw_shobak(base, scenery)
			"Sinai": _draw_sinai(base, scenery)
			"Aswan": _draw_aswan(base, scenery)
	else:
		_draw_regional_skyline(art, base, farc, trim)
		_draw_district_landmarks(base, farc, trim)
	_lists.far = _cur
	_cur = []
	match name:
		"Downtown": _draw_stone_blocks(H * 0.91, Color("503c3b"), Color("b08662"), 67.0, seed_value)
		"Helwan": _draw_stone_blocks(H * 0.96, Color("243144"), Color("9a7670"), 55.0, seed_value)
		"El-Shobak El-Gharbi": _draw_field_bands(H * 0.91, Color("213e36"), Color("537051"))
		"Sinai": _draw_regional_midground(art, Color("203447"), Color("668391"))
		"Aswan": _draw_regional_midground(art, Color("132333"), Color("a18567"))
		_:
			if regional:
				_draw_regional_midground(art, midc, trim)
			else:
				_draw_city_mid(name, river, midc, trim)
	_lists.mid = _cur
	# foreground: near rooftops and cables (the web blurs these a little, like a camera's depth of field)
	_cur = []
	var ink := Color("06040b")
	var fx := R(0, 200)
	while fx < LW:
		var w := R(140, 320); var h := R(16, 60)
		_rect(fx, H - h, w, h + 6, ink)
		var na := RI(1, 3)
		var k := 0
		while k < na:
			var ax := fx + R(10, w - 10); var ah := R(30, 80)
			_rect(ax, H - h - ah, 2.5, ah, ink)
			if rng.next() < 0.5:
				_poly(ell(ax + 8, H - h - ah * 0.7, 12, 7, -0.5, 0, TAU, 10), ink)
			k += 1
			na = RI(1, 3)
		if rng.next() < 0.4:
			_rect(fx + R(10, w - 60), H - h - 34, 46, 34, ink)
		fx += w + R(180, 420)
	for i in 3:
		var x0 := R(0, LW - 500); var x1 := x0 + R(300, 560); var sag := R(26, 60)
		_stroke(quad(Vector2(x0, -6), Vector2((x0 + x1) / 2, sag * 2), Vector2(x1, -6), 16), ink, 2)
		if name == "Islamic Cairo" or rng.next() < 0.4:
			for j in range(1, 6):
				var q := j / 6.0
				var lc: Color = css(pick(["rgba(255,200,110,.9)", "rgba(255,120,100,.85)", "rgba(120,230,200,.85)"]))
				_rect(x0 + (x1 - x0) * q - 3, -6 + 4 * sag * q * (1 - q), 6, 9, lc)
	if event == "ramadan":   # Ramadan night: garlands of fawanees swinging across the top of the view (own stream, so nothing else moves)
		var rr := RandomNumberGenerator.new()
		rr.seed = seed_value + 77
		for i in 4:
			var x0 := rr.randf_range(-100, LW - 400); var x1 := x0 + rr.randf_range(320, 520); var sag := rr.randf_range(30, 70)
			_stroke(quad(Vector2(x0, -6), Vector2((x0 + x1) / 2, sag * 2), Vector2(x1, -6), 16), ink, 2)
			for j in range(1, 8):
				var q := j / 8.0
				var fx3 := x0 + (x1 - x0) * q
				var fy3 := -6 + 4 * sag * q * (1 - q)
				var lc: Color = [Color(1, 0.8, 0.35), Color(0.45, 0.9, 0.55), Color(1, 0.45, 0.35), Color(0.55, 0.7, 1.0)][(i + j) % 4]
				_rect(fx3 - 1, fy3, 2, 5, ink)
				_poly([Vector2(fx3 - 4, fy3 + 5), Vector2(fx3 + 4, fy3 + 5), Vector2(fx3 + 7, fy3 + 12), Vector2(fx3, fy3 + 21), Vector2(fx3 - 7, fy3 + 12)], ink)
				_poly([Vector2(fx3 - 3, fy3 + 7), Vector2(fx3 + 3, fy3 + 7), Vector2(fx3 + 5, fy3 + 12), Vector2(fx3, fy3 + 18), Vector2(fx3 - 5, fy3 + 12)], lc)
				_glow(fx3, fy3 + 12, 22, Color(lc, 0.25))
	_lists.fore = _cur
	# drifting fog sheet tinted to the district (240 tall)
	_cur = []
	for i in 70:
		var fx2 := R(0, LW); var fy := R(60, 220); var r := R(50, 140)
		var opacity := R(0.10, 0.22)
		var fog := Color(sky_tint, opacity * 0.65) if has_district_backdrop else rgb(D.fog, opacity)
		_glow(fx2, fy, r, fog)
	_lists.fog = _cur
	_cur = []
	# sky: a gradient quantised with a 4×4 Bayer pattern, for that dithered pixel-art banding
	_sky.texture = ImageTexture.create_from_image(_sky_image(DISTRICT_SKIES.get(name, D.sky)))
	_orb = DISTRICT_ORBS.get(name, D.orb)
	stars.clear()
	sky_life.clear(); _sky_cd = 1.5
	for i in int(D.stars):
		stars.append([randf_range(0, W), randf_range(0, H * 0.55), randf_range(0.4, 1.4), randf_range(0, 6)])
	_haze.color = Color(sky_tint, 0.08) if has_district_backdrop else css(D.haze)
	for n in [_clouds, _far, _mid, _fog_b, _fog_f, _fore]:
		n.queue_redraw()

func _draw_downtown(base: float, scenery: RandomNumberGenerator) -> void:
	var bank := base - 37.0
	var ink := Color("63483e")
	var x := 0.0
	while x < LW:
		var width := scenery.randf_range(24, 58)
		var roof := bank - scenery.randf_range(20, 65)
		var stone := ink.lightened(scenery.randf_range(0.0, 0.12))
		_rect(x, roof, width, bank - roof, stone)
		_rect(x + 3, roof - 3, width - 6, 3, stone)
		_rect(x, roof + 4, width, 2, Color("ae825f", 0.43))
		x += width + 2
	# The Cairo Tower rises from the low bank across the river.
	var tower := 394.0
	_poly([Vector2(tower - 8, bank), Vector2(tower - 4, bank - 139),
		Vector2(tower - 10, bank - 155), Vector2(tower + 10, bank - 155),
		Vector2(tower + 4, bank - 139), Vector2(tower + 8, bank)], ink)
	_rect(tower - 1, bank - 171, 2, 17, ink)
	for y in range(18, 140, 13):
		_stroke([Vector2(tower - 4, bank - y), Vector2(tower + 4, bank - y - 6)], Color("b49172", 0.34), 1)
	_water_band(bank, Color("725946"), Color("272d3a"))
	_rect(0, bank - 4, LW, 4, Color("ad7b53", 0.56))
	for i in 108:
		var y := scenery.randf_range(2, 108)
		var glint := scenery.randf_range(610 - y, 674 + y)
		var amber := Color("efb874", lerpf(0.41, 0.08, y / 108.0))
		_rect(glint, bank + y, scenery.randf_range(7, 38), 1.5, amber)
	for i in 60:
		_rect(scenery.randf_range(0, LW), bank + scenery.randf_range(5, 119),
			scenery.randf_range(7, 24), 1, Color("d7a170", 0.19))
	_felucca(308, bank + 36, 0.68, Color("b49a80"))
	_felucca(1080, bank + 70, 0.92, Color("ba9e80"))

func _draw_helwan(base: float, scenery: RandomNumberGenerator) -> void:
	var ground := base - 7.0
	var ink := Color("263649")
	_rect(0, ground - 4, LW, H, Color("202c3d"))
	for x in range(8, int(LW), 275):
		var roof := ground - scenery.randf_range(38, 77)
		var face := ink.lightened(scenery.randf_range(0.0, 0.07))
		_rect(x, roof, 188, ground - roof, face)
		for bay in range(0, 180, 36):
			_poly([Vector2(x + bay, roof), Vector2(x + bay + 34, roof - 18), Vector2(x + bay + 34, roof)], face)
		for stack in [57, 83]:
			var top := roof - scenery.randf_range(46, 100)
			_rect(x + stack, top, 12, roof - top, ink)
			_rect(x + stack - 2, top, 16, 4, Color("3a4a57"))
		for lamp in [23, 111, 158]:
			if scenery.randf() < 0.75:
				_glow(x + lamp, roof + 22, 17, Color("df9558", 0.20))
				_rect(x + lamp - 2, roof + 20, 5, 3, Color("dba56c"))
	# The low blue station canopy and two rails sit beneath the factory skyline.
	for x in [126, 932]:
		_rect(x, ground - 31, 180, 34, Color("263e54"))
		_poly([Vector2(x - 12, ground - 30), Vector2(x + 12, ground - 41),
			Vector2(x + 168, ground - 41), Vector2(x + 193, ground - 30)], Color("496682"))
		_rect(x + 12, ground - 30, 155, 2, Color("7798ae", 0.67))
		for post in [18, 72, 126, 174]:
			_rect(x + post, ground - 27, 4, 28, Color("182839"))
		for pane in [33, 90, 142]:
			_rect(x + pane, ground - 22, 23, 10, Color("658eac", 0.48))
	for x in range(0, int(LW), 22):
		_rect(x, ground + 8, 4, 16, Color("121d2a"))
	for y in [8, 20]:
		_rect(0, ground + y, LW, 2, Color("687c86", 0.51))

func _draw_shobak(base: float, scenery: RandomNumberGenerator) -> void:
	var bank := base - 34.0
	var ink := Color("263d35")
	_draw_field_bands(bank - 37, Color("334b3e"), Color("6b896d"))
	_water_band(bank, Color("416066"), Color("1e393d"))
	_rect(0, bank - 4, LW, 4, Color("263d35"))
	for x in range(20, int(LW), 134):
		var height := scenery.randf_range(32, 81)
		var palm_x := x + scenery.randf_range(-9, 29)
		_palm(palm_x, bank, height, ink)
		_palm(palm_x, bank + 3, -height * 0.53, Color("263d35", 0.55))
		if x % 3 == 1:
			_rect(x + 31, bank - 12, 42, 12, Color("546557"))
			_rect(x + 29, bank - 14, 46, 2, ink)
	_minaret(668, bank, 51, 4, ink)
	for i in 82:
		var y := scenery.randf_range(3, 85)
		_rect(scenery.randf_range(0, LW), bank + y, scenery.randf_range(8, 27), 1, Color("b1c8bd", 0.17))

func _draw_sinai(base: float, scenery: RandomNumberGenerator) -> void:
	# Gray granite ranges step from pale distant peaks to blue shadow in the wadi.
	var colors := [Color("909b9f"), Color("586976"), Color("364b5a"), Color("253746")]
	for layer_index in colors.size():
		var bottom := base + layer_index * 21.0
		var crest := base - 169.0 + layer_index * 26.0
		var ridge: Array[Vector2] = [Vector2(0, crest + 56)]
		for x in range(80, int(LW), 80):
			var slope := cos(x * TAU / LW * (2 + layer_index) + layer_index) * 43.0
			var y := crest + slope + scenery.randf_range(-48, 32)
			ridge.append(Vector2(x, y))
		ridge.append(Vector2(LW, crest + 56))
		var faces := ridge.duplicate()
		faces.append(Vector2(LW, bottom))
		faces.append(Vector2(0, bottom))
		_poly(faces, colors[layer_index])
		for i in range(2, ridge.size() - 1, 3):
			var peak := ridge[i]
			var adjacent := ridge[i + 1]
			_poly([peak, adjacent, Vector2(peak.x + 24, bottom - 10)], colors[layer_index].darkened(0.12))
	_water_band(base + 43, Color("427c8c"), Color("233e51"))
	for x in range(62, int(LW), 256):
		_palm(x, base + 55, scenery.randf_range(28, 44), Color("213641"))
		_stroke([Vector2(x + 24, base + 64), Vector2(x + 88, base + 64)], Color("94b3b7", 0.32), 1)

func _draw_aswan(base: float, scenery: RandomNumberGenerator) -> void:
	var bank := base - 16.0
	_water_band(bank, Color("263e50"), Color("111c30"))
	_rect(0, bank - 5, LW, 5, Color("574638"))
	for hill_x in [-35, 318, 742, 1165, 1460]:
		var x := float(hill_x)
		var hill := bank - scenery.randf_range(43, 92)
		var crest := x + scenery.randf_range(110, 186)
		_poly([Vector2(x, bank), Vector2(x + 52, hill + 27), Vector2(crest, hill - 13),
			Vector2(x + 228, hill + 2), Vector2(x + 305, hill + 35), Vector2(x + 408, bank)], Color("51464a"))
		_poly([Vector2(x + 30, bank), Vector2(x + 98, hill + 25), Vector2(x + 177, hill + 1),
			Vector2(x + 220, hill + 7), Vector2(x + 291, bank)], Color("936948", 0.62))
		_stroke([Vector2(x + 42, bank - 9), Vector2(x + 127, hill + 29), Vector2(x + 204, hill + 19),
			Vector2(x + 250, hill + 33)], Color("c79564", 0.36), 2)
		for house in [49, 75, 121, 198, 249, 272, 315]:
			var light_x := x + float(house) + scenery.randf_range(-6, 6)
			var roof := bank - scenery.randf_range(8, 29)
			_rect(light_x - 5, roof, 12, bank - roof, Color("655049"))
			_glow(light_x, bank - 5, 19, Color("e7a763", 0.33))
			_rect(light_x - 1, bank - 7, 4, 3, Color("edbe77"))
			for ripple in 5:
				var spread := ripple * 2.5
				var y := bank + 4 + ripple * scenery.randf_range(4, 8)
				_rect(light_x + scenery.randf_range(-spread, spread) - 2, y, 4 + spread, 1.5,
					Color("dd9e59", 0.62 - ripple * 0.10))
		_palm(x + 344, bank, 31, Color("302f33"))
	for i in 54:
		_rect(scenery.randf_range(0, LW), bank + scenery.randf_range(9, 118),
			scenery.randf_range(5, 25), 1, Color("7892a1", 0.19))
	_felucca(442, bank + 61, 0.83, Color("7f807b"))
	_felucca(1060, bank + 84, 0.62, Color("8a847b"))

func _water_band(top: float, start: Color, finish: Color) -> void:
	_cur.append([1, PackedVector2Array([Vector2(0, top), Vector2(LW, top), Vector2(LW, H), Vector2(0, H)]),
		PackedColorArray([start, start, finish, finish])])

func _palm(x: float, base: float, height: float, ink: Color) -> void:
	_rect(x - 1.5, minf(base, base - height), 3, absf(height), ink)
	for j in 5:
		var angle := PI + j * PI / 4.0
		var canopy := Vector2(cos(angle) * 11, sin(angle) * signf(height) * 8)
		_poly(ell(x + canopy.x, base - height + canopy.y, 11, 2, canopy.x * signf(height) * 0.036, 0, TAU, 8), ink)

func _felucca(x: float, y: float, size: float, sail: Color) -> void:
	_poly([Vector2(x - 18 * size, y), Vector2(x + 21 * size, y),
		Vector2(x + 16 * size, y + 4 * size), Vector2(x - 15 * size, y + 4 * size)], Color("182333"))
	_poly([Vector2(x - 3 * size, y - 2 * size), Vector2(x - size, y - 43 * size),
		Vector2(x + 21 * size, y - 5 * size)], sail)

func _draw_field_bands(base: float, soil: Color, crop: Color) -> void:
	_rect(0, base, LW, H, soil)
	for y in [0, 12, 30, 55]:
		for x in range(-110, int(LW), 160):
			var offset := float(y) * 2.4
			var row := Color(crop, 0.20 + y * 0.002)
			_poly([Vector2(x + offset, base + y), Vector2(x + offset + 126, base + y),
				Vector2(x + offset + 111, base + y + 4), Vector2(x + offset - 24, base + y + 4)], row)

func _draw_stone_blocks(base: float, ink: Color, trim: Color, max_height: float, seed_value: int) -> void:
	var scenery := RandomNumberGenerator.new()
	scenery.seed = hash([seed_value, D.name, "district_blocks"])
	for cluster in [18, 437, 996, 1304]:
		var x := float(cluster) + scenery.randf_range(-7, 7)
		for building in 3:
			var width := scenery.randf_range(39, 72)
			var roof := base - scenery.randf_range(26, max_height)
			var stone := ink.lightened(scenery.randf_range(0.0, 0.09))
			_rect(x, roof, width, H - roof, stone)
			_rect(x + width - 8, roof, 8, H - roof, stone.darkened(0.14))
			_rect(x - 2, roof, width + 4, 3, stone.lerp(trim, 0.24))
			for y in range(int(roof + 10), int(H), 16):
				_rect(x + 4, y + 9, width - 10, 1, Color(trim, 0.14))
				for portal in range(9, int(width - 9), 13):
					var window := Color(trim, 0.52) if scenery.randf() < 0.14 else stone.darkened(0.30)
					_rect(x + portal, y, 6, 7, window)
			x += width + 2

func _draw_city_mid(name: String, river: bool, midc: Color, trim: Color) -> void:
	var mb := H * 0.86
	var win := Color(D.win)
	var x := -20.0
	while x < LW:
		var mh2: Array = D.get("mid_h", [70, 200])
		var w := R(60, 150); var h := R(mh2[0], mh2[1]); var top := mb - h
		_rect(x, top, w, H, midc)
		_rect(x + w - 12, top + 4, 12, H - top, midc.darkened(0.16))
		_rect(x, top, w, 3, midc.lerp(trim, 0.20))
		_rect(x + 4, top + 6, w - 8, 2, midc.darkened(0.20))
		var wy := top + 12
		while wy < H:
			var wx := x + 8
			while wx < x + w - 8:
				var r := rng.next()
				if r < 0.22:
					var c := css("rgba(130,170,255,.55)") if r < 0.04 else Color(win, R(0.35, 0.8))
					_rect(wx - 2, wy - 2, 10, 12, midc.darkened(0.32))
					_rect(wx, wy, 6, 8, c.lerp(Color(trim, c.a), 0.26))
					_rect(wx, wy + 4, 6, 1, midc.darkened(0.2))
					_rect(wx - 2, wy + 9, 10, 2, midc.lerp(trim, 0.18))
				wx += 14
			wy += 18
		var nd := RI(0, 4)
		var k := 0
		while k < nd:   # RI() is re-rolled each time round on the web, so match that
			var dx := x + R(6, w - 16)
			_poly(ell(dx, top - 5, 7, 4, -0.5, 0, TAU, 10), midc); _rect(dx - 1, top - 5, 2, 5, midc)
			k += 1
			nd = RI(0, 4)
		if rng.next() < 0.15:
			_rect(x + w * 0.5 - 1, top - 26, 2, 26, midc)
		if name != "Downtown" and not river and rng.next() < 0.12:
			var mh := R(70, 120)
			_minaret(x + w * 0.5, top + 4, mh, 7, midc)
		if river and rng.next() < 0.35:   # palm trees on the bank
			var px2 := x + R(0, w); var ph := R(50, 90)
			_rect(px2 - 2, top - ph + 20, 4, ph, midc)
			for j in 6:
				_poly(ell(px2 + cos(j) * 12, top - ph + 22 + sin(j) * 3, 14, 3, cos(j) * 0.7, 0, TAU, 10), midc)
		x += w + R(0, 14)
	_godot_mid(name, mb, midc, win)
	if name == "Islamic Cairo":   # strings of lanterns between roofs
		for i in 14:
			var x0 := R(0, LW); var y0 := R(mb - 200, mb - 90); var ln := R(80, 160)
			_stroke(quad(Vector2(x0, y0), Vector2(x0 + ln / 2, y0 + 24), Vector2(x0 + ln, y0)), css("rgba(255,220,160,.25)"), 1)
			for j in range(1, 8):
				var q := j / 8.0
				var lc: Color = Color(pick(["#ffcf6b", "#ff7f6b", "#7fe0c9", "#ffd9a0"]), 0.8)
				_rect(x0 + ln * q - 1.5, y0 + 24 * 4 * q * (1 - q) * 0.5 * 2, 3, 4, lc)

func _draw_regional_midground(art: String, ink: Color, trim: Color) -> void:
	# Lower outlines leave the playable decks and ledges against open space.
	for x in range(-60, int(LW), 170):
		var step := float(posmod(x, 23))
		match art:
			"harbour":
				var y := 475.0 + step
				_stroke([Vector2(x, y), Vector2(x + 68, y + 1)], Color(trim, 0.25), 1)
				_stroke([Vector2(x + 35, y + 26), Vector2(x + 108, y + 26)], Color(trim, 0.17), 1)
			"ridge":
				var y := 452.0 + step
				_poly([Vector2(x - 28, H), Vector2(x + 13, y), Vector2(x + 82, y - 16),
					Vector2(x + 118, y + 4), Vector2(x + 190, H)], Color(ink, 0.71))
				_stroke([Vector2(x + 16, y + 16), Vector2(x + 79, y + 2), Vector2(x + 115, y + 20)],
					Color(trim, 0.19), 2)
			"islands":
				var y := 485.0 + step
				_stroke([Vector2(x, y), Vector2(x + 51, y), Vector2(x + 77, y + 3)], Color(trim, 0.25), 1.5)
				_stroke([Vector2(x + 22, y + 15), Vector2(x + 55, y + 17)], Color(trim, 0.15), 1)

func _setup_clouds(seed_value: int, tint: Color) -> void:
	var cosmetic := RandomNumberGenerator.new()
	cosmetic.seed = hash([seed_value, "city_clouds"])
	_cur = []
	for i in 13:
		var x := cosmetic.randf_range(0, LW)
		var y := cosmetic.randf_range(45, 245)
		var width := cosmetic.randf_range(110, 360)
		var depth := cosmetic.randf_range(8, 22)
		_poly([
			Vector2(x, y), Vector2(x + width * 0.19, y - depth * 0.55),
			Vector2(x + width * 0.46, y - depth), Vector2(x + width * 0.76, y - depth * 0.62),
			Vector2(x + width, y), Vector2(x + width * 0.68, y + depth * 0.24),
		], Color(tint, 0.17))
		_rect(x + width * 0.23, y + depth * 0.4, width * 0.60, 2, Color(tint.lightened(0.3), 0.10))
	_lists.clouds = _cur

static func _sky_image(s: Array) -> Image:
	var w := int(W / 2); var h := int(H / 2)
	var cs := [Color(s[0]), Color(s[1]), Color(s[2])]
	var BY := [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
	var st := 9.0
	var img := Image.create_empty(w, h, false, Image.FORMAT_RGB8)
	for yy in h:
		var q := float(yy) / (h - 1)
		var lo := q < 0.55
		var a := q / 0.55 if lo else (q - 0.55) / 0.45
		var A: Color = cs[0] if lo else cs[1]
		var B: Color = cs[1] if lo else cs[2]
		var base := [lerpf(A.r8, B.r8, a), lerpf(A.g8, B.g8, a), lerpf(A.b8, B.b8, a)]
		for xx in w:
			var th: float = (BY[(yy & 3) * 4 + (xx & 3)] / 16.0 - 0.5) * st
			var v := []
			for k in 3:
				v.append(clampf(roundf((base[k] + th) / st) * st, 0, 255) / 255.0)
			img.set_pixel(xx, yy, Color(v[0], v[1], v[2]))
	return img

# ---------------------------------------------------------------- per frame

func _replay(node: Node2D, list_name: String) -> void:
	var l: Array = _lists.get(list_name, [])
	for off in [-LW, 0.0, LW]:
		node.draw_set_transform(Vector2(off, 0))
		for c in l:
			match c[0]:
				0: node.draw_rect(c[1], c[2])
				1:
					if c[2] is PackedColorArray:
						node.draw_polygon(c[1], c[2])
					else:
						node.draw_colored_polygon(c[1], c[2])
				2: node.draw_polyline(c[1], c[2], c[3])
				3: node.draw_texture_rect(_blob, c[1], false, c[2])
	node.draw_set_transform(Vector2.ZERO)

static func SN(v: float) -> float:
	return roundf(v / 2.0) * 2.0

static func wrapx(v: float) -> float:
	return -fposmod(v, LW)

## cam = the camera's top-left in world units (cam.x/cam.y on the web)
func follow(cam: Vector2, dt: float, deep: bool) -> void:
	if D.is_empty():
		return
	t += dt
	_clouds.position = Vector2(SN(wrapx(cam.x * 0.055 - t * 3.0)), SN(-cam.y * 0.03))
	_clouds.visible = not light and not deep
	_far.position = Vector2(SN(wrapx(cam.x * 0.12)), SN(-cam.y * 0.05 - 10))
	_mid.position = Vector2(SN(wrapx(cam.x * 0.32)), SN(-cam.y * 0.15 + 10))
	# drawFog(f, yf, dy, al): the sheet drifts with time too
	_fog_b.position = Vector2(SN(wrapx(cam.x * 0.42 + t * 14 * 0.42)), SN(H - 240 + 150 * 0.4 - cam.y * 0.18 * 0.4 + 40))
	_fog_b.modulate.a = 0.9
	_fog_f.position = Vector2(SN(wrapx(cam.x * 1.1 + t * 14 * 1.1)), SN(H - 240 + 250 * 0.4 - cam.y * 0.35 * 0.4 + 40))
	_fog_f.modulate = Color(dark, 0.36)
	_fore.position = Vector2(SN(wrapx(cam.x * 1.45)), SN(-cam.y * 0.22 + 26))
	_fog_b.visible = not light
	_fog_f.visible = false
	_fore.visible = false
	_rays.visible = false
	_motes.visible = false
	_root.modulate = dark
	_cam = cam
	for m in motes:
		m.x -= m.v * dt
		m.y += sin(t + m.p) * 0.2
		if m.x < 0:
			m.x = W
	_sky_life_step(dt)
	_sky_fx.queue_redraw()
	_rays.queue_redraw()
	_motes.queue_redraw()
	flash = maxf(0.0, flash - dt * 2.5)
	_rain.visible = event == "rain" or flash > 0
	if event == "rain":
		for i in rain.size():
			var d: Vector3 = rain[i]
			d.y += 820 * d.z * dt; d.x -= 150 * d.z * dt
			if d.y > H:
				d.y -= H + 20; d.x = randf_range(0, W + 200)
			if d.x < -20:
				d.x += W + 200
			rain[i] = d
	_rain.queue_redraw()

var _cam := Vector2.ZERO

func _orb_pos() -> Vector2:
	var o := _orb
	return Vector2(W * o.x - _cam.x * 0.02, H * o.y - _cam.y * 0.05)

func _draw_sky_fx() -> void:
	for s in stars:
		_sky_fx.draw_rect(Rect2(s[0], s[1], s[2], s[2]), Color(1, 1, 1, 0.4 + 0.4 * sin(t * 1.5 + s[3])))
	var o := _orb
	var p := _orb_pos()
	var r: float = o.r
	_sky_fx.draw_texture_rect(_orb_glow, Rect2(p - Vector2(r, r) * 5, Vector2(r, r) * 10), false, css(o.glow))
	_sky_fx.draw_circle(p, r, Color(o.c))
	_draw_sky_life()

## Godot round 22: the sky is alive. A flock of pigeons wheels past (Cairo's rooftop pigeon towers),
## stars shoot on clear nights, and now and then a plane blinks its way across, high up.
func _sky_life_step(dt: float) -> void:
	_sky_cd -= dt
	if _sky_cd <= 0 and sky_life.size() < 3:
		_sky_cd = randf_range(3.5, 8.0)
		var r := randf()
		var dir := -1.0 if randf() < 0.5 else 1.0
		if r < 0.55 and event != "rain":
			var f := {kind = "flock", x = -60.0 if dir > 0 else W + 60.0, y = randf_range(50, 190), v = dir * randf_range(55, 85), b = [], t = 0.0}
			for i in randi_range(6, 13):
				f.b.append(Vector3(randf_range(-50, 50), randf_range(-22, 22), randf_range(0, TAU)))
			sky_life.append(f)
		elif r < 0.85 and stars.size() > 20 and event != "rain":
			sky_life.append({kind = "star", x = randf_range(W * 0.2, W * 1.1), y = randf_range(10, 120), v = randf_range(380, 520), life = 0.8, t = 0.0})
		else:
			sky_life.append({kind = "plane", x = -20.0 if dir > 0 else W + 20.0, y = randf_range(30, 80), v = dir * randf_range(14, 22), t = 0.0})
	for s in sky_life:
		s.t += dt
		if s.kind == "star":
			s.x -= s.v * dt; s.y += s.v * 0.38 * dt
		else:
			s.x += s.v * dt
	sky_life = sky_life.filter(func(s): return (s.t < s.life) if s.kind == "star" else (s.x > -120 and s.x < W + 120))

func _draw_sky_life() -> void:
	var ink := Color(D.far).darkened(0.45) if D.has("far") else Color(0.08, 0.06, 0.12)
	for s in sky_life:
		if s.kind == "flock":
			for b in s.b:   # each pigeon loops gently around the flock's centre, wings flapping
				var bx: float = s.x + b.x + sin(s.t * 1.3 + b.z) * 14
				var by: float = s.y + b.y + cos(s.t * 1.1 + b.z) * 8
				var fl := sin(s.t * 11 + b.z * 3) * 3.5
				_sky_fx.draw_polyline(PackedVector2Array([Vector2(bx - 5, by - fl), Vector2(bx, by + 1.5), Vector2(bx + 5, by - fl)]), Color(ink, 0.9), 2.0)
		elif s.kind == "star":
			var a: float = 1.0 - s.t / s.life
			var hd := Vector2(s.x, s.y)
			_sky_fx.draw_line(hd, hd + Vector2(1, -0.38).normalized() * 70 * a, Color(1, 0.97, 0.85, 0.55 * a), 2.0)
			_sky_fx.draw_circle(hd, 2.2, Color(1, 1, 0.95, a))
		else:
			_sky_fx.draw_rect(Rect2(s.x - 3, s.y - 1, 6, 2), Color(ink, 0.8))
			if fmod(s.t, 1.2) < 0.12:
				_sky_fx.draw_circle(Vector2(s.x + (3 if s.v > 0 else -3), s.y), 2.0, Color(1, 0.3, 0.25))
			elif fmod(s.t + 0.6, 1.2) < 0.1:
				_sky_fx.draw_circle(Vector2(s.x, s.y), 1.6, Color(1, 1, 1, 0.9))

func _draw_rays() -> void:
	# drawRays(): seven soft beams fanning from the sun or moon toward the street
	var o := _orb_pos()
	var base := atan2(H * 1.1 - o.y, W * 0.5 - o.x)
	var dk: float = 0.8 if float(D.dark) > 0.3 else 1.0
	for k in 7:
		var a := base + (k - 3) * 0.2 + sin(t * 0.15 + k * 1.7) * 0.05
		var sp := 0.025 + 0.02 * sin(k * 2.3 + 1)
		var al := (0.07 + 0.04 * sin(t * 0.4 + k)) * dk
		var c0 := rgb(D.rim, al)
		var c1 := rgb(D.rim, 0)
		_rays.draw_polygon(PackedVector2Array([o, o + Vector2(cos(a - sp), sin(a - sp)) * 1100, o + Vector2(cos(a + sp), sin(a + sp)) * 1100]),
			PackedColorArray([c0, c1, c1]))

func _draw_rain() -> void:
	if event == "rain":
		var n := rain.size() / (2 if light else 1)
		for i in n:
			var d: Vector3 = rain[i]
			_rain.draw_line(Vector2(d.x, d.y), Vector2(d.x + 5 * d.z, d.y - 18 * d.z), Color(0.72, 0.8, 0.95, 0.32 * d.z), 1.0)
	if flash > 0:
		_rain.draw_rect(Rect2(0, 0, W, H), Color(0.85, 0.9, 1.0, flash * (0.12 if soft else 0.45)))

func _draw_motes() -> void:
	var c := css("rgba(200,210,255,.35)") if D.name == "Giza" else css("rgba(255,220,170,.35)")
	for m in motes:
		_motes.draw_rect(Rect2(m.x, m.y, m.s, m.s), c)

func _draw_regional_skyline(art: String, base: float, silhouette: Color, trim: Color) -> void:
	if art.is_empty():
		return
	var rr := RandomNumberGenerator.new()
	rr.seed = hash([D.name, D.len])
	if art in ["harbour", "islands"]:
		var water := Color("294e64") if art == "harbour" else Color("344b61")
		_rect(0, base - 8, LW, H, water)
		for glint in 160:
			_rect(rr.randf_range(0, LW), base + rr.randf_range(0, 135), rr.randf_range(3, 25), 1, Color(trim, 0.22))
	for x in range(0, int(LW), 420):
		var ink := silhouette.darkened(rr.randf_range(0.05, 0.25))
		var y := base - rr.randf_range(8, 32)
		match art:
			"avenue":
				var brick := ink.lerp(Color("bf6949"), 0.66)
				_rect(x + 22, y - 39, 101, 67, brick.darkened(0.13))
				_rect(x + 110, y - 75, 265, 107, brick)
				_rect(x + 223, y - 72, 24, 99, ink)
				for floor_y in [-62, -44, -26, -8]:
					_rect(x + 119, y + floor_y, 97, 5, ink)
					_rect(x + 255, y + floor_y, 110, 5, ink)
				_rect(x, y + 34, 420, 16, ink)
				for tree in range(35, 400, 70):
					_palm(x + tree, y + 35, 29, ink.darkened(0.2))
			"workshops":
				_rect(x + 44, y - 18, 247, 72, ink)
				for bay in range(0, 210, 52):
					_poly([Vector2(x + 45 + bay, y - 18), Vector2(x + 95 + bay, y - 43), Vector2(x + 95 + bay, y - 18)], ink)
				_rect(x + 263, y - 89, 12, 75, ink)
				_rect(x + 265, y - 88, 8, 4, Color(trim, 0.4))
				var steel := ink.darkened(0.30)
				var mast := x + 318.0
				_stroke([Vector2(mast - 23, y + 40), Vector2(mast - 7, y - 125), Vector2(mast + 7, y - 125), Vector2(mast + 23, y + 40)], steel, 3)
				for rung in range(-118, 31, 25):
					_stroke([Vector2(mast - 13, y + rung), Vector2(mast + 13, y + rung + 20), Vector2(mast - 13, y + rung + 20)], steel, 2)
				for wire in [-106, -91, -76]:
					_stroke([Vector2(x, y + wire - 9), Vector2(mast, y + wire), Vector2(x + 420, y + wire - 9)], steel, 1)
				for tank in [63, 97, 131]:
					_rect(x + tank, y + 13, 25, 26, steel)
					_rect(x + tank + 3, y + 16, 19, 19, ink.lightened(0.24))
			"harbour":
				_rect(x, y + 38, 420, 16, Color("9b7766"))
				for sand in [60, 186, 318]:
					_stroke([Vector2(x + sand, y + 35), Vector2(x + sand, y + 52)], ink, 2)
					_poly([Vector2(x + sand - 12, y + 37), Vector2(x + sand, y + 28), Vector2(x + sand + 12, y + 37)], Color("d0a184"))
				for foam in [35, 102, 224, 337]:
					_rect(x + foam, y + 34, 36, 2, Color("a9c8ce"))
				_rect(x + 8, y + 25, 280, 7, ink)
				for post in range(16, 264, 48):
					_rect(x + post, y + 21, 5, 18, ink)
					_rect(x + post, y + 16, 5, 4, Color(trim, 0.8))
				if x == 420:
					_rect(x + 170, y - 48, 122, 76, ink.lightened(0.15))
					for tower in [165, 274]:
						_rect(x + tower, y - 60, 25, 90, ink.lightened(0.09))
			"ridge":
				var summit := y - rr.randf_range(145, 260)
				_poly([Vector2(x - 45, base + 50), Vector2(x + 70, y - 58), Vector2(x + 165, summit),
					Vector2(x + 206, summit + 42), Vector2(x + 291, y - 107), Vector2(x + 478, base + 50)], ink)
				_stroke([Vector2(x + 165, summit), Vector2(x + 130, y - 68), Vector2(x + 95, y - 24)], Color(trim, 0.21), 3)
			"islands":
				_poly([Vector2(x - 16, y + 50), Vector2(x + 53, y + 8), Vector2(x + 200, y + 2),
					Vector2(x + 310, y + 37), Vector2(x + 262, y + 63)], ink)
				for house in [68, 112, 162, 203]:
					_rect(x + house, y - 17, 36, 28, silhouette.lightened(0.18))
					_rect(x + house + 14, y - 6, 6, 9, Color(trim, 0.75))
				_poly([Vector2(x + 290, y + 84), Vector2(x + 290, y + 36), Vector2(x + 319, y + 79)], Color(trim, 0.52))

## Landmark silhouettes are stored with each generated parallax layer.
func _draw_district_landmarks(base: float, ink: Color, trim: Color) -> void:
	var profile: int = D.get("visual_profile", -1)
	if profile < 0:
		return
	var glow := Color(trim, 0.40)
	for x in range(180, int(LW), 840):
		var y := base - 33.0
		match profile:
			0:
				_rect(x, y - 38, 98, 72, ink); _rect(x + 10, y - 31, 73, 16, glow)
				_rect(x + 116, y - 31, 28, 28, ink); _rect(x + 108, y - 4, 44, 7, ink)
			1:
				_rect(x, y - 105, 18, 139, ink); _rect(x - 5, y - 105, 28, 8, glow)
				_poly([Vector2(x - 2, y - 105), Vector2(x + 9, y - 132), Vector2(x + 20, y - 105)], ink)
				for lantern in [48, 76, 104]:
					_rect(x + lantern, y - 16, 6, 13, glow)
			2:
				_poly([Vector2(x, y + 36), Vector2(x + 52, y - 26), Vector2(x + 68, y + 36)], Color(trim, 0.35))
			3:
				_poly([Vector2(x, base + 8), Vector2(x + 86, y - 83), Vector2(x + 186, base + 8)], ink)
			4, 6:
				for trunk in [0, 65, 118]:
					_rect(x + trunk, y - 47, 5, 92, ink)
					_poly([Vector2(x + trunk - 30, y - 35), Vector2(x + trunk + 2, y - 61), Vector2(x + trunk + 31, y - 43)], ink)
			5:
				for stack in [0, 52]:
					_rect(x + stack, y - 108, 16, 142, ink)
					_rect(x + stack - 3, y - 111, 22, 6, glow)
			7:
				_poly([Vector2(x, y), Vector2(x + 45, y - 33), Vector2(x + 90, y)], ink)
				_rect(x + 8, y, 74, 40, ink)
				for loft in [24, 45, 66]:
					_rect(x + loft, y + 8, 7, 10, glow)
			8, 10:
				_stroke([Vector2(x, y + 45), Vector2(x, y - 112), Vector2(x + 138, y - 112), Vector2(x + 105, y - 56)], ink, 5)
				_stroke([Vector2(x, y - 72), Vector2(x + 102, y - 112), Vector2(x + 102, y - 34)], glow, 2)
			9:
				_rect(x, y - 122, 81, 175, ink)
				for strip in range(10, 77, 18):
					_rect(x + strip, y - 114, 3, 130, glow)
			11:
				_rect(x, y - 68, 21, 102, ink); _rect(x - 5, y - 75, 31, 12, glow)
			12:
				_stroke([Vector2(x, y - 20), Vector2(x + 47, y - 73), Vector2(x + 68, y - 57), Vector2(x + 115, y - 85)], glow, 2)
			13:
				for pillar in [0, 35, 70, 105]:
					_rect(x + pillar, y - 56, 14, 95, ink)
				_rect(x - 8, y - 65, 137, 12, ink)
			14:
				_stroke([Vector2(x - 38, y + 45), Vector2(x, y - 130), Vector2(x + 38, y + 45)], ink, 4)
				_rect(x - 3, y - 134, 6, 7, glow)
