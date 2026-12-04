extends Control
## The sketched cutscene art above each story card: a port of SCENES, sketch() and skDraw() in
## game/index.html. Ink lines on old paper, drawn in stroke by stroke over about a second, then the
## lines gently "boil" (re-jitter three times a second) like a hand-drawn cartoon.
##
## Scenes record strokes (point lists in a 360×150 space) and washes (soft filled shapes) once;
## _draw() scales that space to fit the control. Light graphics: drawn at once, no boil.

var scene := "skyline"
var light := false
var notebook_portrait := false

var _st: Array = []    # strokes: [PackedVector2Array, width]
var _wa: Array = []    # washes: [PackedVector2Array, Color]
var _t := 0.0
var _built := ""
var _s := 1
var _paper: Control

func _ready() -> void:
	var sv := get_node_or_null("/root/Save")
	light = sv != null and sv.settings.get("light", false)
	if notebook_portrait and sv != null:
		light = light or sv.settings.get("flash", false)
	_paper = Control.new()
	_paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_paper.show_behind_parent = true
	add_child(_paper)
	_paper.draw.connect(_draw_paper)
	_paper.size = size
	resized.connect(func(): _paper.size = size; _paper.queue_redraw())

func _process(dt: float) -> void:
	_t += dt
	if not light or _t < 0.1:
		queue_redraw()

# ---------------------------------------------------------------- the seeded scribble RNG (skR)

static func sk_r(s: int) -> Callable:
	var st := [s]
	return func() -> float:
		st[0] = (st[0] * 16807) % 2147483647
		return st[0] / 2147483647.0

func r() -> float:
	_s = (_s * 16807) % 2147483647
	return _s / 2147483647.0

static func css(s: String) -> Color:
	var p := s.substr(s.find("(") + 1).trim_suffix(")").split(",")
	return Color(float(p[0]) / 255.0, float(p[1]) / 255.0, float(p[2]) / 255.0, float(p[3]) if p.size() > 3 else 1.0)

# ---------------------------------------------------------------- recorders (skL, skP, skE, skB, skH, skW...)

func L(a: float, b: float, c: float, d: float, w := 1.0) -> void:
	var n := maxi(2, ceili(Vector2(c - a, d - b).length() / 9))
	var p := PackedVector2Array()
	for i in n + 1:
		p.append(Vector2(a + (c - a) * i / n, b + (d - b) * i / n))
	_st.append([p, w])

func P(pts: Array, w := 1.0, close := false) -> void:
	var q := pts.duplicate()
	if close:
		q.append(pts[0])
	var p := PackedVector2Array()
	for i in q.size() - 1:
		var A := Vector2(q[i][0], q[i][1])
		var B2 := Vector2(q[i + 1][0], q[i + 1][1])
		var n := maxi(1, ceili((B2 - A).length() / 9))
		for k in n:
			p.append(A.lerp(B2, float(k) / n))
	p.append(Vector2(q[-1][0], q[-1][1]))
	_st.append([p, w])

func E(cx: float, cy: float, rx: float, ry: float, w := 1.0, a0 := 0.0, a1 := TAU) -> void:
	var n := maxi(8, ceili((rx + ry) * (a1 - a0) / 10))
	var p := PackedVector2Array()
	for i in n + 1:
		var a := a0 + (a1 - a0) * i / n
		p.append(Vector2(cx + cos(a) * rx, cy + sin(a) * ry))
	_st.append([p, w])

func B(x: float, y: float, w: float, h: float, lw := 1.0) -> void:
	P([[x, y], [x + w, y], [x + w, y + h], [x, y + h]], lw, true)

func H(x: float, y: float, w: float, h: float, sp := 4.0) -> void:
	var i := -h
	while i < w:
		var t0 := maxf(0, -i / h)
		var t1 := minf(1, (w - i) / h)
		L(x + i + h * t0, y + h - h * t0, x + i + h * t1, y + h - h * t1, 0.5)
		i += sp

func W(pts: Array, col: String) -> void:
	var p := PackedVector2Array()
	for q in pts:
		p.append(Vector2(q[0], q[1]))
	_wa.append([p, css(col)])

func WB(x: float, y: float, w: float, h: float, col: String) -> void:
	W([[x, y], [x + w, y], [x + w, y + h], [x, y + h]], col)

func WE(cx: float, cy: float, rr: float, col: String) -> void:
	var p := []
	for i in 16:
		var a := i / 16.0 * TAU
		p.append([cx + cos(a) * rr, cy + sin(a) * rr])
	W(p, col)

func fig(x: float, y: float, s := 1.0, box := true, face := 1) -> void:
	E(x, y - 38 * s, 5 * s, 5.5 * s, 1.3); L(x, y - 32 * s, x, y - 14 * s, 1.4); L(x, y - 14 * s, x - 5 * s, y, 1.3); L(x, y - 14 * s, x + 6 * s, y - 1, 1.3)
	L(x, y - 27 * s, x + 8 * s * face, y - 19 * s, 1.2); L(x, y - 27 * s, x - 6 * s * face, y - 18 * s, 1.2)
	E(x, y - 40 * s, 6 * s, 4 * s, 1, PI, TAU)
	if box:
		B(x - 15 * s * face - (-4 * s if face < 0 else 0.0), y - 34 * s, 11 * s, 14 * s, 1.2); L(x - 12 * s * face, y - 30 * s, x - 6 * s * face, y - 30 * s, 0.6)

func roofs(y0: float, n: float, col: String) -> void:
	var x := -5.0
	while x < 365:
		var w := 22 + r() * 40
		var h := 18 + r() * n
		B(x, y0 - h, w, h + 30, 1); WB(x, y0 - h, w, h + 30, col)
		var wy := y0 - h + 6
		while wy < y0 + 10:
			var wx := x + 5
			while wx < x + w - 6:
				if r() < 0.35:
					B(wx, wy, 4, 5, 0.5)
				wx += 9
			wy += 10
		var k := r()
		if k < 0.3:
			B(x + w * 0.3, y0 - h - 9, 10, 9, 0.8); E(x + w * 0.3 + 5, y0 - h - 9, 5, 2, 0.8)
		elif k < 0.55:
			E(x + w * 0.6, y0 - h - 5, 5, 3, 0.8, PI * 0.9, PI * 2.1); L(x + w * 0.6, y0 - h - 5, x + w * 0.6, y0 - h, 0.7)
		elif k < 0.7:
			P([[x + 2, y0 - h - 8], [x + w * 0.5, y0 - h - 4], [x + w - 2, y0 - h - 8]], 0.6)
			for i in 3:
				B(x + 6 + i * 7, y0 - h - 7, 4, 5, 0.5)
		x += w + r() * 4

# ---------------------------------------------------------------- the scenes (SCENES on the web)

func _salma() -> void:
	WB(8, 8, 344, 132, "rgba(112,196,186,0.10)")
	WE(286, 36, 23, "rgba(246,181,120,0.29)")
	P([[12, 115], [38, 115], [38, 82], [72, 82], [72, 112], [105, 112], [105, 91], [130, 91]], 1.4)
	P([[261, 113], [278, 113], [278, 87], [311, 87], [311, 105], [346, 105]], 1.4)
	W([[120, 133], [136, 83], [157, 69], [193, 80], [220, 131]], "rgba(186,99,105,0.37)")
	P([[119, 134], [132, 90], [148, 77], [143, 65], [143, 48], [153, 35], [173, 31], [190, 42], [197, 58], [189, 76], [207, 89], [220, 131]], 2.4)
	W([[145, 64], [143, 44], [155, 34], [177, 35], [190, 47], [165, 52], [164, 79]], "rgba(58,45,77,0.49)")
	P([[155, 60], [165, 58], [174, 61]], 1.5)
	P([[173, 58], [176, 66], [174, 70], [181, 72]], 1.0)
	P([[143, 91], [166, 115], [197, 113], [211, 102], [203, 98], [193, 105], [173, 103], [160, 89]], 2.0)
	B(221, 91, 73, 34, 2.0); B(229, 98, 34, 14, 1.2); E(280, 107, 5, 5, 1.2)
	L(279, 90, 303, 52, 1.8)
	E(302, 54, 14, 11, 1.0, -2.5, -0.3)
	E(302, 54, 25, 19, 0.9, -2.5, -0.3)
	L(101, 132, 331, 132, 2.0)

func _build() -> void:
	_st.clear(); _wa.clear()
	_s = scene.length() * 7919 + scene.unicode_at(0) * 31
	B(4, 4, 352, 142, 1.2)
	match scene:
		"salma": _salma()
		"phone": _phone()
		"box": _box()
		"nour": _nour()
		"sayed": _sayed()
		"mona": _mona()
		"clock": _clock()
		"downtown": _downtown()
		"islamic": _islamic()
		"zamalek": _zamalek()
		"giza": _giza()
		"mansi": _mansi()
		"ghaffir": _ghaffir()
		"ghaffir_sleep": _ghaffir_sleep()
		"nadaha": _nadaha()
		"nadaha_river": _nadaha_river()
		"bread": _bread()
		"rigl": _rigl()
		"ramadan": _ramadan()
		"radio": _radio()
		"lights": _lights()
		"tea": _tea()
		"notebook": _notebook()
		"teta": _teta()
		"a_smoke": _a_smoke()
		"a_lantern": _a_lantern()
		"a_shisha": _a_shisha()
		"a_ghoul": _a_ghoul()
		"a_kite": _a_kite()
		"a_spark": _a_spark()
		"a_wraith": _a_wraith()
		"a_dish": _a_dish()
		"a_tower": _a_tower()
		"a_tuktuk": _a_tuktuk()
		"a_qahwa_chair": _a_qahwa_chair()
		"a_coal_iron": _a_coal_iron()
		"a_bike_bell": _a_bike_bell()
		"a_jumping_basket": _a_jumping_basket()
		"cat": _cat()
		_: _skyline()
	_built = scene

func _skyline() -> void:
	WE(270, 52, 22, "rgba(240,140,60,.45)"); E(270, 52, 20, 20, 1); WB(0, 0, 360, 95, "rgba(250,170,110,.18)")
	P([[60, 110], [60, 40], [57, 36], [63, 30], [69, 36], [66, 40], [66, 110]], 1.2); E(63, 28, 2, 2, 1); L(58, 62, 68, 62, 0.8)
	roofs(112, 40, "rgba(70,50,90,.22)")
	for i in 5:
		var bx := 110 + i * 40 + r() * 20
		var by := 30 + r() * 25
		P([[bx - 4, by + 2], [bx, by], [bx + 4, by + 2]], 0.8)

func _phone() -> void:
	roofs(140, 25, "rgba(60,60,90,.12)"); WB(140, 18, 80, 120, "rgba(40,40,60,.25)")
	P([[140, 24], [146, 18], [214, 18], [220, 24], [220, 132], [214, 138], [146, 138], [140, 132]], 1.6, true); B(148, 30, 64, 94, 1)
	WB(148, 30, 64, 94, "rgba(255,215,90,.35)"); P([[155, 110], [170, 90], [185, 96], [205, 50]], 1); E(205, 44, 6, 6, 1.2); L(205, 50, 205, 56, 1); E(155, 110, 3, 3, 1)
	for i in 4:
		L(152, 36 + i * 4, 170 - i * 3, 36 + i * 4, 0.5)
	P([[110, 150], [128, 118], [142, 108], [150, 112], [138, 130], [134, 150]], 1.2); P([[250, 40], [262, 34], [270, 40]], 0.8); P([[256, 52], [268, 46], [276, 52]], 0.8)

func _box() -> void:
	WB(0, 0, 360, 150, "rgba(240,160,90,.12)")
	var gx := 70.0
	P([[gx, 140], [gx + 10, 40], [gx + 50, 40], [gx + 60, 140]], 1.3); P([[gx + 4, 44], [gx + 30, 22], [gx + 56, 44]], 1.2)
	for i in 8:
		L(gx + 2 + i * 7, 140, gx + 12 + i * 5, 44, 0.5); L(gx + 60 - i * 7, 140, gx + 50 - i * 5, 44, 0.5)
	for i in 5:
		L(gx + 3 + i * 1.5, 130 - i * 20, gx + 57 - i * 1.5, 130 - i * 20, 0.6)
	for i in 4:
		var px := 200 + r() * 120
		var py := 20 + r() * 40
		P([[px - 6, py], [px, py - 4], [px + 6, py]], 0.9); E(px, py + 1, 2, 1.5, 0.6)
	B(170, 98, 90, 46, 1.4); P([[170, 98], [185, 84], [275, 84], [260, 98]], 1.2); L(260, 98, 275, 84, 1.2); L(275, 84, 275, 130, 1.2); L(275, 130, 260, 144, 1.2); WB(170, 98, 90, 46, "rgba(180,130,70,.35)")
	B(188, 62, 54, 34, 1.3); WB(188, 62, 54, 34, "rgba(150,90,40,.45)"); E(203, 79, 9, 9, 1); E(203, 79, 4, 4, 0.6)
	for i in 4:
		L(218, 68 + i * 6, 236, 68 + i * 6, 0.7)
	L(196, 62, 206, 48, 0.8)
	P([[180, 118], [200, 114], [222, 120], [246, 114]], 0.7)

func _nour() -> void:
	roofs(138, 20, "rgba(60,60,90,.12)"); WE(300, 30, 14, "rgba(255,240,200,.6)"); E(300, 30, 13, 13, 1); WE(306, 26, 12, "rgba(239,229,207,1)")
	var x := 170.0
	var y := 128.0
	var s := 2.2
	WE(x, y - 84, 13, "rgba(90,60,40,.25)"); fig(x, y, s, true, 1); P([[x - 10, y - 92], [x, y - 102], [x + 12, y - 94]], 1.2)
	WB(x - 37, y - 75, 24, 31, "rgba(230,120,60,.45)"); L(x + 14, y - 70, x + 24, y - 74, 0.8); L(x + 16, y - 64, x + 26, y - 64, 0.8)

func _mona() -> void:
	WB(0, 0, 360, 150, "rgba(22,64,81,.28)")
	roofs(147, 20, "rgba(31,43,63,.2)")
	fig(178, 135, 1.45, true, 1)
	E(179, 67, 20, 18, 1.8, PI, TAU)
	L(197, 67, 197, 81, 2.2)
	WB(217, 91, 32, 43, "rgba(31,55,66,.74)")
	B(217, 91, 32, 43, 1.4)
	L(226, 91, 223, 70, 1.6)
	for slot in 3:
		L(221, 103 + slot * 5, 245, 103 + slot * 5, 0.9)

func _sayed() -> void:
	WB(0, 0, 360, 150, "rgba(255,190,120,.1)"); B(90, 62, 150, 80, 1.4); WB(90, 62, 150, 80, "rgba(70,110,90,.25)")
	P([[80, 62], [250, 62], [240, 44], [90, 44]], 1.3, true)
	for i in 9:
		L(92 + i * 18, 44, 86 + i * 19, 62, 0.7)
	WB(86, 44, 160, 18, "rgba(210,70,60,.35)")
	B(98, 92, 134, 8, 1)
	for i in 5:
		B(104 + i * 10, 74, 6, 18, 0.6)
	fig(180, 120, 1.4, false, -1); L(172, 61, 188, 61, 1.4); P([[170, 64], [180, 67], [190, 64]], 1)
	P([[205, 92], [203, 80], [213, 80], [211, 92]], 1.1, true); WB(204, 82, 8, 10, "rgba(170,60,30,.55)")
	for i in 3:
		P([[206 + i * 3, 76], [204 + i * 3, 70], [207 + i * 3, 64]], 0.6)
	E(270, 120, 12, 4, 0.8); L(262, 118, 264, 108, 0.8); L(278, 118, 276, 108, 0.8)

func _clock() -> void:
	WB(0, 0, 360, 150, "rgba(40,50,100,.28)"); roofs(140, 24, "rgba(20,20,50,.25)"); E(180, 62, 40, 40, 1.6); WE(180, 62, 38, "rgba(255,240,190,.55)")
	for i in 12:
		var a := i / 12.0 * TAU
		L(180 + cos(a) * 33, 62 + sin(a) * 33, 180 + cos(a) * 37, 62 + sin(a) * 37, 1)
	var am := (40 / 60.0) * TAU - PI / 2
	var ah := ((6 + 40 / 60.0) / 12.0) * TAU - PI / 2
	L(180, 62, 180 + cos(am) * 30, 62 + sin(am) * 30, 1.3); L(180, 62, 180 + cos(ah) * 20, 62 + sin(ah) * 20, 1.8)
	E(180, 62, 52, 52, 0.8, -0.6, 4.6); P([[217, 24], [221, 28], [214, 30]], 0.9)
	for i in 14:
		var sx := r() * 360
		var sy := r() * 50
		L(sx - 2, sy, sx + 2, sy, 0.6); L(sx, sy - 2, sx, sy + 2, 0.6)

func _downtown() -> void:
	WB(0, 0, 360, 150, "rgba(250,160,110,.2)")
	for i in 4:
		var bx := 20.0 + i * 85
		var bw := 70.0
		var bh := 60 + r() * 30
		B(bx, 140 - bh, bw, bh + 20, 1.2); WB(bx, 140 - bh, bw, bh + 20, "rgba(200,150,110,.25)")
		for f in 4:
			var fy := 140 - bh + 10 + f * 16
			if fy > 135:
				break
			for k in 3:
				B(bx + 8 + k * 21, fy, 10, 10, 0.7); L(bx + 5 + k * 21, fy + 10, bx + 21 + k * 21, fy + 10, 0.9)
	P([[300, 140], [306, 20], [312, 140]], 1.1); P([[300, 22], [312, 22], [309, 14], [303, 14]], 1, true); L(306, 14, 306, 4, 1)
	for i in 6:
		L(301 + i * 0.4, 120 - i * 18, 311 - i * 0.4, 110 - i * 18, 0.5)

func _islamic() -> void:
	WB(0, 0, 360, 150, "rgba(230,160,80,.2)")
	for i in 3:
		var cx := 70.0 + i * 110
		var rr := 24 + r() * 10
		E(cx, 96, rr, rr * 1.1, 1.3, PI, TAU); B(cx - rr, 96, rr * 2, 50, 1.2); WB(cx - rr, 72, rr * 2, 74, "rgba(200,140,80,.22)")
		L(cx, 96 - rr * 1.1, cx, 96 - rr * 1.1 - 12, 1); E(cx, 96 - rr * 1.1 - 14, 2, 3, 0.8)
	for mx in [20.0, 128.0, 240.0, 338.0]:
		var h := 90 + r() * 20
		P([[mx - 4, 146], [mx - 3, 146 - h], [mx, 146 - h - 12], [mx + 3, 146 - h], [mx + 4, 146]], 1.1)
		L(mx - 6, 146 - h * 0.6, mx + 6, 146 - h * 0.6, 0.9); L(mx - 5, 146 - h * 0.85, mx + 5, 146 - h * 0.85, 0.8)
	for i in 5:
		var lx := 40 + i * 70 + r() * 20
		var ly := 30 + r() * 30
		L(lx, ly - 10, lx, ly - 4, 0.6); P([[lx - 5, ly], [lx, ly - 5], [lx + 5, ly], [lx + 4, ly + 9], [lx - 4, ly + 9]], 1, true); WE(lx, ly + 4, 6, "rgba(255,170,40,.5)")

func _zamalek() -> void:
	WB(0, 0, 360, 95, "rgba(60,70,120,.25)"); WB(0, 95, 360, 55, "rgba(40,80,130,.35)")
	for i in 9:
		var y := 100.0 + i * 5
		var x0 := r() * 300
		L(x0, y, r() * 60 + 60 + r() * 300, y, 0.5)
	P([[0, 72], [60, 62], [120, 72], [180, 62], [240, 72], [300, 62], [360, 72]], 1.3)
	for x in range(0, 361, 60):
		L(x, 72, x, 96, 1.1)
	B(20, 20, 60, 52, 1.2); B(250, 10, 70, 62, 1.2); WB(20, 20, 60, 52, "rgba(30,30,60,.25)"); WB(250, 10, 70, 62, "rgba(30,30,60,.25)")
	L(80, 30, 250, 22, 0.9); L(80, 34, 250, 26, 0.9); B(150, 22, 24, 6, 1); E(80, 32, 3, 3, 0.8); E(250, 24, 3, 3, 0.8)
	P([[150, 124], [200, 124], [194, 132], [156, 132]], 1.1, true); P([[172, 124], [172, 96], [198, 121]], 1.1, true); WB(172, 100, 20, 22, "rgba(245,240,225,.6)")

func _giza() -> void:
	WB(0, 0, 360, 150, "rgba(230,180,110,.3)"); P([[120, 120], [190, 30], [260, 120]], 1.5); L(190, 30, 210, 120, 0.9); P([[230, 120], [280, 62], [330, 120]], 1.3); P([[30, 120], [60, 90], [90, 120]], 1)
	WB(120, 30, 140, 90, "rgba(200,150,80,.25)")
	for i in 8:
		L(150 + i * 10, 120, 175 + i * 4, 40 + i * 4, 0.4)
	roofs(146, 10, "rgba(150,110,70,.2)")
	for i in 6:
		var sx := r() * 360
		var sy := 20 + r() * 80
		E(sx, sy, 14 + r() * 10, 4, 0.6, 0, PI * 1.6)

func _mansi() -> void:
	WB(0, 0, 360, 150, "rgba(60,40,90,.3)"); WE(180, 64, 60, "rgba(120,80,200,.18)")
	P([[130, 140], [140, 80], [160, 50], [180, 40], [200, 50], [220, 80], [230, 140]], 1.6)
	E(166, 70, 6, 4, 1.2); E(194, 70, 6, 4, 1.2); WE(166, 70, 4, "rgba(255,200,80,.8)"); WE(194, 70, 4, "rgba(255,200,80,.8)"); P([[168, 97], [180, 92], [192, 97]], 1)
	L(160, 50, 150, 18, 1); L(150, 18, 140, 22, 0.8); L(150, 18, 158, 12, 0.8); L(200, 50, 214, 14, 1); L(214, 14, 206, 10, 0.8); L(214, 14, 222, 20, 0.8); L(214, 24, 226, 22, 0.6)
	B(142, 104, 16, 14, 0.9)
	for i in 4:
		L(144 + i * 4, 104, 144 + i * 4, 118, 0.5)
	E(150, 104, 8, 4, 0.8, PI, TAU); B(196, 110, 22, 16, 0.9); WB(196, 110, 22, 16, "rgba(230,220,190,.6)"); B(199, 113, 16, 10, 0.5)
	for i in 7:
		var px := 60 + r() * 240
		var py := 10 + r() * 60
		B(px, py, 10, 8, 0.6); WB(px, py, 10, 8, "rgba(240,230,200,.5)")
	fig(70, 140, 0.9, true, 1); P([[0, 140], [360, 140]], 1.2)

## El-Ghaffir at the door with his stick and lantern (Godot only)
func _ghaffir() -> void:
	WB(0, 0, 360, 150, "rgba(40,60,120,.25)"); WE(300, 34, 16, "rgba(255,240,200,.5)"); E(300, 34, 16, 16, 1)
	P([[0, 140], [360, 140]], 1.2)
	B(214, 64, 40, 76, 1.3); WB(214, 64, 40, 76, "rgba(150,100,60,.4)"); E(246, 104, 2, 2, 0.8)
	P([[160, 140], [164, 78], [184, 78], [188, 140]], 1.4, true); WB(162, 78, 24, 62, "rgba(60,80,150,.5)")
	E(174, 68, 9, 10, 1.3); E(174, 58, 13, 5, 1.1); WE(174, 58, 12, "rgba(240,235,220,.6)"); L(167, 72, 181, 72, 1)
	E(170, 66, 1.5, 1.5, 0.8); E(178, 66, 1.5, 1.5, 0.8)
	L(186, 92, 214, 40, 1.4); L(214, 40, 214, 50, 0.8); B(209, 50, 10, 12, 1); WB(209, 50, 10, 12, "rgba(255,190,90,.8)")
	for k in 3:
		E(214, 56, 14 + k * 9, 14 + k * 9, 0.5, PI * 1.1, PI * 1.9)
	fig(70, 140, 0.9, true, 1)

## El-Ghaffir yawning as he fades into the steam of a tea glass
func _ghaffir_sleep() -> void:
	WB(0, 0, 360, 150, "rgba(250,190,110,.15)"); P([[0, 140], [360, 140]], 1.2)
	P([[150, 140], [156, 90], [178, 90], [184, 140]], 1.1)
	E(167, 78, 10, 11, 1.2); E(167, 68, 13, 5, 1); E(167, 84, 4, 3, 1)
	L(160, 75, 164, 76, 0.8); L(170, 76, 174, 75, 0.8)
	for k in 4:   # he fades upwards like steam
		E(160 + k * 12, 50 - k * 9, 6 + k, 4, 0.6, PI * 0.2, PI * 1.6)
	B(240, 116, 14, 22, 1); WB(240, 116, 14, 22, "rgba(200,90,50,.45)")
	for k in 3:
		P([[243 + k * 4, 112], [240 + k * 4, 100], [246 + k * 4, 88]], 0.6)
	E(300, 30, 3, 3, 0.8); E(318, 22, 2, 2, 0.6); E(284, 18, 2, 2, 0.6)
	fig(90, 140, 0.9, false, 1)

## En-Nadaha over the river at night, reeds on the bank, Abu Saree on the edge of a roof
func _nadaha() -> void:
	WB(0, 0, 360, 150, "rgba(40,70,120,.28)"); WE(300, 30, 14, "rgba(230,240,255,.5)"); E(300, 30, 14, 14, 1)
	P([[0, 96], [70, 96], [70, 150]], 1.3)   # the roof Abu Saree stands on
	WB(70, 108, 290, 42, "rgba(60,110,170,.35)")
	for i in 5:   # the river
		var y := 112.0 + i * 8
		P([[80, y], [130, y - 2], [180, y + 1], [230, y - 2], [280, y + 1], [350, y - 1]], 0.6)
	for i in 6:   # reeds
		var x := 84.0 + i * 7
		P([[x, 150], [x + 2, 118 - (i % 3) * 6], [x + 4, 112 - (i % 3) * 6]], 0.8)
	# her: a tall figure in a long wrap, rising out of the water, arms reaching out
	P([[220, 112], [210, 70], [214, 46], [226, 40], [238, 46], [242, 70], [234, 112]], 1.4, true)
	WB(212, 44, 28, 68, "rgba(20,30,60,.55)")
	E(226, 36, 9, 10, 1.3); WE(226, 38, 11, "rgba(200,220,255,.35)")
	E(222, 35, 1.5, 1, 0.8); E(230, 35, 1.5, 1, 0.8)
	L(214, 58, 190, 46, 1.2); L(238, 58, 262, 46, 1.2)
	for k in 3:   # her call, rings going out
		E(226, 40, 30 + k * 18, 20 + k * 12, 0.5, PI * 0.9, PI * 1.6)
	fig(40, 96, 0.85, false, 1)

## the river goes quiet: rings on the water, the moon's reflection, a ferry far away
func _nadaha_river() -> void:
	WB(0, 0, 360, 150, "rgba(40,70,120,.22)"); WE(80, 28, 12, "rgba(230,240,255,.45)"); E(80, 28, 12, 12, 1)
	WB(0, 84, 360, 66, "rgba(60,110,170,.35)"); P([[0, 84], [360, 84]], 1)
	for k in 4:
		E(190, 110, 12 + k * 16, 4 + k * 5, 0.7)
	for i in 4:   # the moon on the water
		L(72 + i * 2, 92 + i * 9, 88 - i * 2, 92 + i * 9, 0.6)
	P([[270, 82], [276, 74], [318, 74], [324, 82]], 1.1, true); WB(272, 74, 50, 8, "rgba(200,140,80,.45)")   # the ferry
	L(296, 74, 296, 60, 0.8); E(296, 58, 2, 2, 0.6)

## how he got his name: a six-year-old running back across the roofs with the bread, a pigeon behind him,
## and Teta at her little table, still holding her glass of tea
func _bread() -> void:
	WB(0, 0, 360, 150, "rgba(255,200,120,.14)"); WE(60, 30, 14, "rgba(255,220,150,.5)"); E(60, 30, 14, 14, 1)
	roofs(150, 10, "rgba(60,60,90,.1)")
	P([[0, 112], [360, 112]], 1.3); WB(0, 112, 360, 38, "rgba(120,90,70,.18)")
	# Teta at her table with a glass of tea, laughing
	B(250, 92, 40, 4, 1); L(254, 96, 254, 112, 1); L(286, 96, 286, 112, 1)
	P([[264, 92], [263, 82], [269, 82], [268, 92]], 0.9, true); WB(264, 84, 4, 8, "rgba(170,60,30,.55)")
	for i in 2:
		P([[265 + i * 3, 79], [263 + i * 3, 74], [266 + i * 3, 69]], 0.5)
	E(312, 70, 7, 8, 1.2); WE(312, 70, 8, "rgba(230,210,190,.6)"); P([[304, 66], [312, 58], [320, 66]], 1)   # her headscarf
	P([[306, 78], [302, 112], [324, 112], [318, 78]], 1.2, true); WB(304, 80, 18, 32, "rgba(120,60,80,.3)")
	L(306, 86, 292, 92, 1); P([[308, 72], [312, 75], [316, 72]], 0.8)   # reaching for the table, smiling
	# the boy, running, a stack of round loaves in his arms
	fig(120, 112, 1.1, false, 1)
	for k in 3:
		E(132, 76 - k * 5, 8, 2.5, 1); WE(132, 76 - k * 5, 6, "rgba(220,170,100,.6)")
	for k in 3:   # speed lines
		L(84 - k * 4, 84 + k * 8, 100 - k * 4, 84 + k * 8, 0.6)
	# the pigeon flapping after him
	E(66, 70, 7, 4, 1); E(72, 67, 3, 3, 0.9); P([[64, 69], [56, 58], [70, 66]], 0.9); WE(66, 70, 6, "rgba(150,150,170,.5)")

## Abu Rigl Maslukha leaping over the roofs, the bandaged leg trailing, the moon behind him
func _rigl() -> void:
	WB(0, 0, 360, 150, "rgba(40,40,80,.25)"); WE(250, 40, 22, "rgba(240,230,200,.55)"); E(250, 40, 22, 22, 1)
	roofs(150, 26, "rgba(40,40,70,.18)")
	# the leap: a tall thin figure, robe flaring, long arms up
	P([[180, 70], [170, 106], [204, 106], [194, 70]], 1.3, true); WB(172, 72, 30, 34, "rgba(40,30,50,.6)")
	E(187, 60, 7, 9, 1.3); WE(187, 60, 8, "rgba(60,40,40,.5)")
	E(184, 59, 1.2, 1, 0.8); E(190, 59, 1.2, 1, 0.8)
	L(182, 74, 162, 52, 1.2); L(194, 74, 214, 50, 1.2)
	for k in 3:
		L(162, 52, 158 + k * 2, 46, 0.6); L(214, 50, 216 + k * 2, 44, 0.6)
	L(180, 106, 168, 124, 1.3); L(196, 106, 214, 120, 1.6)   # legs: the near one wrapped
	WB(197, 108, 6, 14, "rgba(232,220,192,.8)")
	for k in 4:
		L(197, 110 + k * 3, 205, 112 + k * 3, 0.5)
	P([[208, 122], [226, 128], [220, 124]], 0.6)   # a loose bandage
	P([[150, 140], [186, 100], [226, 140]], 0.5)   # his arc
	# a child peeking out from under a blanket on a roof bed, eyes wide
	B(40, 120, 50, 8, 1); P([[42, 120], [60, 112], [88, 120]], 1); E(60, 110, 4, 4, 0.9); E(58, 109, 0.8, 0.8, 0.6); E(62, 109, 0.8, 0.8, 0.6)

## a Ramadan night over the roofs: strings of lanterns, a crescent, the iftar cannon's puff by a minaret
func _ramadan() -> void:
	WB(0, 0, 360, 150, "rgba(40,60,110,.22)")
	E(70, 34, 14, 14, 1.2, PI * 0.3, PI * 1.7); WE(70, 34, 13, "rgba(255,230,160,.45)")   # the crescent
	roofs(150, 18, "rgba(60,60,90,.12)")
	B(280, 30, 12, 90, 1.2); E(286, 30, 8, 6, 1, PI, TAU); L(286, 22, 286, 14, 0.8); WB(280, 30, 12, 90, "rgba(200,180,150,.3)")   # a minaret
	for k in 3:   # the cannon's smoke
		WE(318 + k * 8, 52 - k * 6, 9 + k * 3, "rgba(220,220,220,.35)"); E(318 + k * 8, 52 - k * 6, 9 + k * 3, 8 + k * 3, 0.7)
	var cols := ["rgba(255,200,80,.75)", "rgba(110,220,130,.7)", "rgba(255,110,80,.7)", "rgba(130,170,255,.7)"]
	for row in 2:
		var y0 := 60.0 + row * 26
		P([[10, y0], [90, y0 + 16], [170, y0], [250, y0 + 16]], 0.7)
		for i in 8:
			var x := 20.0 + i * 30
			var y := y0 + 8 * (1 - cos(fmod(x - 10, 80) / 80.0 * TAU)) / 2 * 2 + 2
			P([[x - 3, y], [x + 3, y], [x + 5, y + 6], [x, y + 12], [x - 5, y + 6]], 0.8, true); WE(x, y + 5, 4, cols[(i + row) % 4])

func _radio() -> void:
	WB(0, 0, 360, 150, "rgba(250,190,110,.15)"); P([[110, 128], [110, 52], [130, 36], [230, 36], [250, 52], [250, 128]], 1.6, true); WB(110, 36, 140, 92, "rgba(150,90,40,.45)"); E(150, 86, 24, 24, 1.2)
	for i in range(-2, 3):
		L(130, 86 + i * 8, 170, 86 + i * 8, 0.5)
	B(188, 62, 48, 18, 1); WB(188, 62, 48, 18, "rgba(255,220,130,.6)")
	for i in 6:
		L(192 + i * 8, 62, 192 + i * 8, 68, 0.5)
	L(205, 60, 205, 82, 1.1); E(198, 106, 7, 7, 1); E(226, 106, 7, 7, 1); L(118, 128, 114, 140, 1.2); L(242, 128, 246, 140, 1.2)
	for k in 3:
		E(250, 70, 20 + k * 14, 24 + k * 14, 0.8, -0.7, 0.7); E(110, 70, 20 + k * 14, 24 + k * 14, 0.8, PI - 0.7, PI + 0.7)
	for i in 3:
		var nx := 290.0 + i * 18
		var ny := 36.0 + i * 12
		E(nx, ny + 12, 3, 2.2, 1); L(nx + 3, ny + 12, nx + 3, ny, 0.9); L(nx + 3, ny, nx + 8, ny + 3, 0.9)

func _lights() -> void:
	WB(0, 0, 360, 150, "rgba(30,40,90,.3)")
	var x := 0.0
	while x < 360:
		var w := 26 + r() * 30
		var h := 40 + r() * 70
		B(x, 150 - h, w, h, 1)
		var wy := 150 - h + 8
		while wy < 146:
			var wx := x + 5
			while wx < x + w - 6:
				B(wx, wy, 5, 6, 0.5)
				if r() < 0.55:
					WB(wx, wy, 5, 6, "rgba(255,200,80,.8)")
				wx += 9
			wy += 12
		x += w + 2
	for i in 20:
		var sx := r() * 360
		var sy := r() * 40
		L(sx - 1.5, sy, sx + 1.5, sy, 0.5)

func _tea() -> void:
	WB(0, 0, 360, 150, "rgba(255,170,120,.25)"); WE(180, 120, 40, "rgba(255,200,120,.4)"); E(180, 120, 38, 38, 1, PI, TAU); L(0, 120, 360, 120, 1.4); B(0, 120, 360, 30, 0.8); H(0, 122, 360, 26, 8)
	for tx in [130.0, 215.0]:
		P([[tx, 116], [tx - 3, 92], [tx + 15, 92], [tx + 12, 116]], 1.3, true); WB(tx - 2, 98, 16, 18, "rgba(170,60,30,.5)"); E(tx + 6, 117, 10, 2.5, 0.8)
		for i in 3:
			P([[tx + 2 + i * 5, 88], [tx + i * 5, 80], [tx + 3 + i * 5, 72], [tx + 1 + i * 5, 64]], 0.6)
	for i in 3:
		var px := 60 + i * 110 + r() * 30
		var py := 30 + r() * 20
		P([[px - 6, py], [px, py - 4], [px + 6, py]], 0.9)

func _notebook() -> void:
	WB(0, 0, 360, 150, "rgba(200,160,110,.15)"); P([[70, 40], [180, 30], [180, 140], [70, 146]], 1.4, true); P([[180, 30], [290, 40], [290, 146], [180, 140]], 1.4, true); WB(70, 30, 220, 116, "rgba(250,245,225,.55)")
	for i in 7:
		P([[80, 58 + i * 12], [120 + r() * 40, 57 + i * 12], [170, 56 + i * 12]], 0.6); P([[190, 56 + i * 12], [240 + r() * 30, 57 + i * 12], [280, 58 + i * 12]], 0.6)
	P([[300, 120], [318, 60], [324, 40], [316, 62], [306, 118]], 1)
	for i in 6:
		L(312 - i * 1.5, 70 + i * 8, 320 - i * 1, 64 + i * 8, 0.5)
	P([[230, 128], [250, 124], [268, 130]], 0.9); E(250, 134, 5, 3, 0.8)

# ---------------------------------------------------------------- drawing (skPaper, skDraw)

func _fit() -> Transform2D:
	if notebook_portrait:
		var scale_factor := minf((size.x - 16) / 216.0, (size.y - 13) / 150.0)
		return Transform2D(0, Vector2.ONE * scale_factor, 0, (size - Vector2(360, 150) * scale_factor) * 0.5)
	var k := minf(size.x / 360.0, size.y / 150.0)
	return Transform2D(0, Vector2(k, k), 0, (size - Vector2(360, 150) * k) / 2)

func _draw_paper() -> void:
	if notebook_portrait:
		preload("res://scripts/district_afareet.gd").draw_sketch_paper(_paper)
		return
	var tf := _fit()
	_paper.draw_set_transform_matrix(tf)
	_paper.draw_rect(Rect2(0, 0, 360, 150), Color("efe5cf"))
	var rr := sk_r(99)
	for i in 1400:
		var c := Color(120 / 255.0, 96 / 255.0, 60 / 255.0) if rr.call() < 0.5 else Color(1, 1, 240 / 255.0)
		c.a = rr.call() * 0.12
		var px: float = rr.call() * 360
		var py: float = rr.call() * 150
		var sz: float = (1 + rr.call() * 2) / 2.0
		_paper.draw_rect(Rect2(px, py, sz, (1 + rr.call() * 2) / 2.0), c)
	var y := 17.0
	while y < 150:
		_paper.draw_rect(Rect2(0, y, 360, 0.5), Color(90 / 255.0, 120 / 255.0, 170 / 255.0, 0.07)); y += 13
	# darker, warmer edges (the web's radial gradient)
	var edge := Color(80 / 255.0, 50 / 255.0, 20 / 255.0, 0.28)
	var clear := Color(edge, 0)
	var e := [edge, edge, clear, clear]
	var e2 := [edge, clear, clear, edge]
	_paper.draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(360, 0), Vector2(320, 30), Vector2(40, 30)]), PackedColorArray(e))
	_paper.draw_polygon(PackedVector2Array([Vector2(0, 150), Vector2(40, 120), Vector2(320, 120), Vector2(360, 150)]), PackedColorArray(e2))
	_paper.draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(40, 30), Vector2(40, 120), Vector2(0, 150)]), PackedColorArray(e2))
	_paper.draw_polygon(PackedVector2Array([Vector2(360, 0), Vector2(360, 150), Vector2(320, 120), Vector2(320, 30)]), PackedColorArray(e))

func _draw() -> void:
	if _built != scene:
		_build()
		_t = 0.0
	draw_set_transform_matrix(_fit())
	var p := 1.0 if light else minf(1.0, _t / 1.1)
	var boil := 0 if light else int(floor(_t / 0.16)) % 3
	for w in _wa:
		var c: Color = w[1]
		if notebook_portrait:
			var highlight := Color("725446").lerp(Color("d6bb93"), c.get_luminance())
			c = Color(highlight, c.a * 0.68)
		c.a *= minf(1.0, p * 1.5)
		if w[0].size() >= 3:
			draw_colored_polygon(w[0], c)
	var n := ceili(_st.size() * p)
	for i in n:
		var s: Array = _st[i]
		var rr := sk_r(i * 131 + boil * 977 + 1)
		for pass_i in 2:
			var pts := PackedVector2Array()
			for q in s[0]:
				pts.append(q + Vector2((rr.call() - 0.5) * 1.1, (rr.call() - 0.5) * 1.1))
			var ink := Color("513727") if notebook_portrait else Color("2a2230")
			var col := Color(ink, 0.35 if pass_i else 0.9)
			draw_polyline(pts, col, s[1] * (0.7 if pass_i else 0.9), true)


# ---------------------------------------------------------------- sketchbook portraits (Godot round 28)

## The café chair snaps its wooden legs inward and shoots over the pavement.
func _a_qahwa_chair() -> void:
	W([[113, 69], [100, 24], [110, 22], [130, 69], [178, 75], [191, 82], [153, 91]], "rgba(161,74,48,.6)")
	P([[112, 70], [100, 25], [106, 19], [112, 23], [130, 69]], 2.0)
	P([[138, 77], [130, 24], [137, 20], [143, 24], [157, 77]], 2.0)
	for slat in 3:
		var y := 31.0 + 11.0 * slat
		var drift := slat * 4.0
		P([[104 + drift, y], [137 + drift, y - 1], [139 + drift, y + 6], [106 + drift, y + 7]], 1.2, true)
	var seat := [[111, 71], [151, 74], [187, 81], [154, 91], [117, 84]]
	W(seat, "rgba(200,139,64,.59)"); P(seat, 1.8, true)
	for reed in 4:
		L(121 + reed * 9, 74 + reed * 0.8, 135 + reed * 8, 86 + reed * 0.4, 0.55)
	P([[119, 86], [104, 110], [113, 122], [119, 122], [116, 111], [127, 89]], 1.7, true)
	P([[148, 89], [160, 112], [191, 121], [197, 117], [167, 106], [157, 87]], 1.7, true)
	P([[165, 86], [150, 103], [132, 107]], 1.35)
	E(153, 91, 3, 3, 0.8); E(168, 86, 2.8, 2.8, 0.7)
	for line in 3:
		L(204 + line * 6, 79 + line * 11, 246 - line * 6, 76 + line * 11, 0.8)
	L(82, 129, 260, 129, 0.85)

## The lid of a heavy charcoal iron lifts and spills embers from its pointed nose.
func _a_coal_iron() -> void:
	var shell := [[116, 86], [116, 62], [132, 54], [188, 61], [211, 73], [235, 90], [188, 108], [129, 107]]
	W(shell, "rgba(74,62,63,.65)"); P(shell, 1.75, true)
	P([[116, 87], [129, 102], [187, 103], [228, 91]], 1.2)
	var lid := [[116, 64], [131, 50], [182, 55], [200, 64], [184, 72], [130, 69]]
	W(lid, "rgba(177,128,74,.63)"); P(lid, 1.55, true)
	P([[139, 54], [138, 33], [145, 27], [181, 30], [189, 39], [186, 57]], 1.9)
	P([[145, 51], [145, 39], [152, 36], [177, 38], [181, 44], [179, 55]], 1.2)
	for i in 5:
		var x := 135.0 + i * 12.0
		E(x, 83, 3.5, 2.8, 1.1)
		P([[x - 4, 94], [x, 90], [x + 4, 94], [x, 98]], 0.7, true)
	E(220, 88, 3, 2, 1.1)
	for i in 4:
		var x := 222.0 + i * 13.0
		var y := 68.0 - i * 9.0
		WE(x, y, 4.2 - i * 0.6, "rgba(218,91,36,.8)")
		P([[x - 3, y + 7], [x, y], [x + 5, y - 3]], 0.7)
	L(94, 123, 248, 123, 0.8)
	H(111, 124, 111, 10, 8)

## A brass bicycle bell with its thumb striker and ringing arcs.
func _a_bike_bell() -> void:
	var bar := [[89, 108], [120, 105], [144, 98], [198, 98], [212, 109], [249, 111], [251, 120], [206, 120], [193, 108], [144, 108], [117, 115], [91, 118]]
	W(bar, "rgba(78,89,77,.58)"); P(bar, 1.3, true)
	for groove in 5:
		L(95 + groove * 5, 109 - groove * 0.45, 96 + groove * 5, 116 - groove * 0.4, 0.7)
	B(157, 87, 27, 18, 1.15); E(176, 103, 4, 2, 0.9)
	var dome := [[129, 83], [133, 64], [145, 46], [162, 40], [177, 41], [193, 51], [204, 66], [209, 83]]
	W(dome, "rgba(210,157,64,.69)"); P(dome, 1.7, true)
	E(169, 84, 40, 8, 1.55); E(169, 85, 33, 3.5, 0.8)
	E(168, 53, 4, 3, 0.85); E(168, 61, 10, 7, 1.05)
	for ray in 5:
		L(154 + ray * 7, 69, 151 + ray * 9, 78, 0.65)
	P([[201, 86], [214, 92], [225, 86], [232, 89]], 1.5); WE(232, 89, 4, "rgba(124,70,31,.57)")
	for ring in 3:
		E(180, 47, 37 + ring * 12, 27 + ring * 7, 0.8, -0.82, 0.12)
		E(153, 59, 37 + ring * 9, 28 + ring * 6, 0.8, PI - 0.19, PI + 0.33)

## A woven palm basket in mid-hop, its handle bouncing above the rim.
func _a_jumping_basket() -> void:
	var outline := [[124, 64], [146, 59], [202, 62], [226, 70], [218, 87], [207, 106], [188, 114], [159, 108], [142, 101]]
	W(outline, "rgba(190,139,72,.68)"); P(outline, 1.6, true)
	W([[124, 65], [143, 59], [180, 56], [212, 59], [226, 69], [211, 78], [163, 78], [141, 75]], "rgba(84,59,41,.55)")
	P([[124, 64], [143, 58], [180, 55], [210, 59], [226, 68], [211, 77], [166, 78], [140, 74]], 1.5, true)
	P([[135, 65], [151, 60], [181, 58], [209, 62], [217, 68], [203, 73], [168, 73], [145, 70]], 0.85, true)
	P([[143, 63], [141, 45], [150, 28], [169, 21], [184, 27], [200, 40], [208, 61]], 2.1)
	P([[147, 63], [146, 47], [154, 33], [170, 26], [183, 31], [196, 42], [203, 61]], 1.0)
	for row in 4:
		var top := 78.0 + row * 7.1
		var start := 136.0 + row * 5.0
		var finish := 220.0 - row * 5.1
		P([[start, top], [(start + finish) / 2, top + 4.7], [finish, top - 1]], 0.8)
		for reed in range(5 + row % 2, int(finish - start - 4), 8):
			L(start + reed, top + 1.5, start + reed + 4, top + 6.7, 0.55)
	for dust in 3:
		var x := 140.0 + dust * 36.0
		P([[x - 8, 126], [x, 122 - dust], [x + 8, 127]], 0.7)
	E(177, 130, 42, 4, 0.7, 0.15, PI - 0.16)

## Teta Zeinab at her window: headscarf, glasses, a glass of shai, a pigeon on the sill
func _teta() -> void:
	WB(0, 0, 360, 150, "rgba(255,190,120,.16)")
	B(110, 20, 140, 130, 1.4); L(180, 20, 180, 150, 0.8); WB(110, 20, 140, 130, "rgba(60,50,80,.18)")
	P([[150, 150], [148, 104], [160, 90], [200, 90], [212, 104], [210, 150]], 1.4); WB(150, 96, 60, 54, "rgba(120,60,90,.4)")
	E(180, 70, 16, 19, 1.3); WE(180, 70, 16, "rgba(230,190,150,.5)")
	P([[160, 74], [158, 52], [180, 42], [202, 52], [200, 74], [206, 100], [154, 100]], 1.2); WB(156, 46, 48, 10, "rgba(40,80,120,.4)")
	E(173, 70, 4, 3, 0.8); E(187, 70, 4, 3, 0.8); L(177, 70, 183, 70, 0.6); P([[174, 80], [180, 83], [186, 80]], 0.8)
	P([[214, 128], [212, 112], [226, 112], [224, 128]], 1.1, true); WB(213, 116, 12, 12, "rgba(170,60,30,.5)")
	for i in 2:
		P([[217 + i * 5, 108], [215 + i * 5, 100], [218 + i * 5, 92]], 0.5)
	E(126, 132, 9, 6, 1); E(133, 126, 4, 3.5, 0.9); L(136, 126, 141, 127, 0.8); P([[118, 132], [110, 128], [114, 136]], 0.8)

## the smoke afreet: a hunched curl of smoke with two ember eyes, mid-lunge
func _a_smoke() -> void:
	WB(0, 0, 360, 150, "rgba(60,40,90,.2)"); roofs(150, 14, "rgba(60,60,90,.1)")
	P([[150, 128], [140, 100], [150, 70], [176, 54], [204, 62], [214, 86], [206, 110], [222, 128]], 1.5); WB(146, 60, 70, 68, "rgba(40,30,60,.45)")
	for k in 4:
		E(160 + k * 16, 130 + (k % 2) * 3, 9, 4, 0.7)
	WE(184, 76, 3, "rgba(255,200,80,.9)"); WE(198, 78, 3, "rgba(255,200,80,.9)"); E(184, 76, 3, 3, 0.8); E(198, 78, 3, 3, 0.8)
	P([[214, 86], [240, 80], [252, 86]], 1); P([[236, 76], [252, 86], [238, 92]], 0.8)

## the possessed lantern: a brass fanous with a face in the glass and a flame tongue
func _a_lantern() -> void:
	WB(0, 0, 360, 150, "rgba(255,160,80,.14)")
	L(180, 0, 180, 30, 0.8); E(180, 34, 6, 4, 1)
	P([[164, 40], [196, 40], [204, 60], [200, 104], [160, 104], [156, 60]], 1.4, true); WB(158, 42, 44, 62, "rgba(255,200,90,.45)")
	P([[156, 60], [204, 60]], 0.8); P([[160, 104], [168, 116], [192, 116], [200, 104]], 1.2)
	E(172, 74, 3, 4, 0.9); E(188, 74, 3, 4, 0.9); P([[172, 90], [180, 86], [188, 90]], 0.9)
	P([[176, 116], [180, 132], [184, 116]], 0.9); WE(180, 124, 5, "rgba(255,140,60,.6)")
	for k in 3:
		E(232 + k * 22, 70 + k * 8, 5, 5, 0.7)

## the shisha afreet: a water pipe whose smoke makes a face and blows rings
func _a_shisha() -> void:
	WB(0, 0, 360, 150, "rgba(90,60,120,.18)")
	E(150, 120, 22, 20, 1.3); WE(150, 120, 20, "rgba(90,160,180,.4)"); L(150, 100, 150, 56, 1.3); E(150, 52, 10, 5, 1.1); WB(142, 46, 16, 8, "rgba(200,110,60,.5)")
	P([[150, 46], [148, 34], [158, 24], [176, 26], [180, 38]], 1)
	E(170, 30, 2, 2, 0.8); E(180, 32, 2, 2, 0.8)
	for k in 3:
		E(210 + k * 34, 40 + k * 6, 10 + k * 4, 8 + k * 3, 0.8)
	P([[172, 118], [200, 124], [220, 140]], 0.9)

## the tank ghoul: a rooftop water tank on legs, arms raised for a slam
func _a_ghoul() -> void:
	WB(0, 0, 360, 150, "rgba(60,80,90,.18)"); L(0, 140, 360, 140, 1)
	P([[146, 50], [214, 50], [218, 110], [142, 110]], 1.5, true); WB(144, 50, 72, 60, "rgba(160,170,180,.4)")
	for k in 4:
		L(144, 62 + k * 12, 216, 62 + k * 12, 0.5)
	E(166, 74, 5, 4, 1); E(194, 74, 5, 4, 1); WE(166, 74, 3, "rgba(255,90,60,.8)"); WE(194, 74, 3, "rgba(255,90,60,.8)")
	L(150, 110, 144, 140, 1.4); L(210, 110, 216, 140, 1.4)
	P([[146, 60], [122, 30], [110, 34]], 1.3); P([[214, 60], [238, 28], [250, 32]], 1.3)

## the possessed kite: a diamond kite with a torn tail and a grin, shuddering in the wind
func _a_kite() -> void:
	WB(0, 0, 360, 150, "rgba(120,160,220,.16)")
	P([[180, 18], [214, 60], [180, 104], [146, 60]], 1.5, true); W([[180, 18], [214, 60], [180, 104], [146, 60]], "rgba(230,90,70,.45)")
	L(180, 18, 180, 104, 0.7); L(146, 60, 214, 60, 0.7)
	E(170, 52, 3, 3, 0.9); E(190, 52, 3, 3, 0.9); P([[168, 70], [180, 76], [192, 70]], 0.9)
	P([[180, 104], [170, 118], [186, 128], [174, 142]], 0.8)
	for k in 3:
		P([[150 - k * 10, 30 + k * 12], [140 - k * 10, 34 + k * 12]], 0.5); P([[216 + k * 10, 30 + k * 12], [226 + k * 10, 34 + k * 12]], 0.5)

## the spark afreet: a knot of power cables on a pole, a spark racing along the roof
func _a_spark() -> void:
	WB(0, 0, 360, 150, "rgba(60,60,110,.2)"); L(0, 136, 360, 136, 1)
	L(120, 136, 120, 30, 1.6); L(104, 36, 136, 36, 1.2)
	P([[120, 50], [140, 40], [158, 58], [138, 72], [120, 60], [150, 82], [130, 96]], 1.2)
	P([[136, 36], [200, 46], [280, 40]], 0.8); P([[104, 36], [40, 46], [0, 40]], 0.8)
	E(140, 58, 2.5, 2.5, 0.9); E(150, 66, 2.5, 2.5, 0.9)
	P([[230, 134], [236, 122], [242, 132], [250, 118], [256, 134]], 1.2); WE(244, 128, 8, "rgba(140,220,255,.5)")

## the laundry wraith: a bedsheet slipping off the line, two dark holes for eyes
func _a_wraith() -> void:
	WB(0, 0, 360, 150, "rgba(80,90,130,.18)")
	P([[60, 30], [180, 44], [300, 30]], 0.9)
	for cx in [100.0, 260.0]:
		B(cx - 10, 38, 20, 16, 0.6)
	P([[150, 42], [208, 44], [218, 92], [210, 120], [196, 108], [184, 128], [170, 110], [156, 124], [144, 96]], 1.4, true); W([[150, 42], [208, 44], [218, 92], [144, 96]], "rgba(240,236,226,.6)")
	WE(170, 70, 5, "rgba(30,20,40,.85)"); WE(190, 70, 5, "rgba(30,20,40,.85)")
	E(150, 42, 3, 2, 0.8); E(208, 44, 3, 2, 0.8)

## the satellite dish afreet: a dish on a stand, turning, its red aim line across the roof
func _a_dish() -> void:
	WB(0, 0, 360, 150, "rgba(60,60,100,.18)"); L(0, 136, 360, 136, 1)
	L(140, 136, 150, 90, 1.4); L(160, 136, 150, 90, 1.4)
	E(150, 72, 22, 30, 1.5, -PI * 0.5, PI * 0.5); WE(156, 72, 18, "rgba(200,200,210,.4)")
	L(150, 72, 184, 72, 1); E(186, 72, 3, 3, 1)
	E(158, 64, 2, 2, 0.8); E(158, 80, 2, 2, 0.8)
	P([[190, 72], [360, 66]], 0.7); W([[190, 70], [360, 62], [360, 70], [190, 74]], "rgba(255,80,60,.35)")

## the haunted pigeon tower: a wooden coop on stilts, pigeons spiralling up before they dive
func _a_tower() -> void:
	WB(0, 0, 360, 150, "rgba(80,60,100,.18)"); L(0, 140, 360, 140, 1)
	L(160, 140, 166, 90, 1.2); L(200, 140, 194, 90, 1.2); L(162, 116, 198, 116, 0.8)
	P([[150, 90], [210, 90], [204, 50], [156, 50]], 1.4, true); WB(156, 50, 48, 40, "rgba(150,110,70,.45)"); P([[150, 50], [180, 30], [210, 50]], 1.3)
	for k in 3:
		B(162 + k * 14, 62, 8, 8, 0.7)
	for k in 5:
		var a := k * 1.2
		P([[180 + cos(a) * (30 + k * 8) - 5, 24 - k * 3], [180 + cos(a) * (30 + k * 8), 26 - k * 3], [180 + cos(a) * (30 + k * 8) + 5, 24 - k * 3]], 0.8)

## the phantom tuk-tuk: a three-wheeler with no driver, one cracked headlight blazing
func _a_tuktuk() -> void:
	WB(0, 0, 360, 150, "rgba(40,70,60,.2)"); L(0, 132, 360, 132, 1)
	P([[120, 120], [120, 72], [136, 50], [200, 50], [214, 72], [222, 88], [222, 120]], 1.5, true); WB(122, 52, 98, 68, "rgba(150,40,50,.45)")
	B(146, 60, 40, 26, 0.9); WB(146, 60, 40, 26, "rgba(120,255,180,.25)")
	E(134, 124, 9, 9, 1.3); E(206, 124, 9, 9, 1.3); E(170, 124, 9, 9, 1.1)
	E(222, 96, 6, 6, 1.2); WE(222, 96, 6, "rgba(255,250,190,.9)"); L(218, 92, 226, 100, 0.6)
	W([[228, 92], [360, 70], [360, 124], [228, 100]], "rgba(255,250,190,.25)")
	for k in 3:
		P([[96 - k * 14, 96 + k * 8], [70 - k * 14, 96 + k * 8]], 0.7)

## a rooftop cat, sitting and washing a paw
func _cat() -> void:
	WB(0, 0, 360, 150, "rgba(255,190,120,.12)"); L(0, 132, 360, 132, 1)
	P([[160, 132], [158, 104], [168, 88], [196, 88], [204, 104], [202, 132]], 1.4, true); WB(160, 90, 42, 42, "rgba(220,140,70,.45)")
	E(184, 74, 14, 12, 1.3); WE(184, 74, 13, "rgba(220,140,70,.45)")
	P([[172, 66], [174, 52], [182, 63]], 1.1); P([[188, 63], [196, 52], [197, 66]], 1.1)
	P([[176, 74], [180, 72], [184, 74]], 0.7); P([[186, 74], [190, 72], [194, 74]], 0.7)
	P([[202, 128], [226, 124], [234, 108], [228, 98]], 1.2)
	for k in 3:
		L(170, 78 + k * 2, 158, 76 + k * 3, 0.5); L(198, 78 + k * 2, 210, 76 + k * 3, 0.5)
