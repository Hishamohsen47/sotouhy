extends RefCounted
## The same hand-drawn contours serve the game sprites and the pencil studies.
var canvas: CanvasItem
var pencil := false
var _ink_left: float
var cast_age := -1.0

func _init(target: CanvasItem, sketch := false, ink := INF) -> void:
	canvas = target
	pencil = sketch
	_ink_left = ink

func _next_stroke() -> float:
	var amount := clampf(_ink_left, 0.0, 1.0)
	_ink_left -= 1.0
	return amount

func _color(paint: Color) -> Color:
	if not pencil:
		return paint
	return Color("685143").lerp(Color("e8d4ae"), paint.get_luminance() * 0.85)

func _poly(coords: Array, paint: Color) -> void:
	var ink := _next_stroke() if pencil else 1.0
	if ink <= 0.0:
		return
	var path := PackedVector2Array()
	for i in range(0, coords.size(), 2):
		path.append(Vector2(coords[i], coords[i + 1]))
	var wash := _color(paint)
	if ink < 1.0:
		wash.a *= smoothstep(0.65, 1.0, ink)
	if wash.a > 0.0:
		canvas.draw_colored_polygon(path, wash)
	path.append(path[0])
	if ink < 1.0:
		var progress := float(path.size() - 1) * ink
		var corner := floori(progress)
		var tip := path[corner].lerp(path[corner + 1], progress - corner)
		path.resize(corner + 1)
		path.append(tip)
	canvas.draw_polyline(path, Color("513727") if pencil else Color("201922"), 0.8, true)

func _bar(x: float, y: float, w: float, h: float, paint: Color) -> void:
	_poly([x, y, x + w, y, x + w, y + h, x, y + h], paint)

func _disc(x: float, y: float, r: float, paint: Color) -> void:
	var ink := _next_stroke() if pencil else 1.0
	if ink <= 0.0:
		return
	if ink < 1.0:
		canvas.draw_arc(Vector2(x, y), r, -PI * 0.5, TAU * ink - PI * 0.5, 16, Color("624530"), 0.8, true)
		return
	canvas.draw_circle(Vector2(x, y), r, _color(paint), true, -1.0, true)
	canvas.draw_circle(Vector2(x, y), r, Color("624530") if pencil else Color("201922"), false, 0.8, true)

func _line(x: float, y: float, end_x: float, end_y: float, width: float, paint: Color) -> void:
	var ink := _next_stroke() if pencil else 1.0
	if ink > 0.0:
		var start := Vector2(x, y)
		var end := Vector2(end_x, end_y)
		canvas.draw_line(start, start.lerp(end, ink) if ink < 1.0 else end, _color(paint), width, true)

func _arc(x: float, y: float, r: float, start: float, stop: float, width: float, paint: Color) -> void:
	var ink := _next_stroke() if pencil else 1.0
	if ink > 0.0:
		canvas.draw_arc(Vector2(x, y), r, start, lerpf(start, stop, ink), 16, _color(paint), width, true)

func figure(id: int, accent: Color, ready: float, breath: float) -> void:
	match id:
		0: _usher(accent, ready)
		1: _spice_seller(accent, ready, breath)
		2: _boatman(accent, ready)
		3: _bricklayer(accent, ready)
		4: _gardener(accent, ready)
		5: _compressor(accent, ready, breath)
		6: _irrigator(accent, ready)
		7: _loft_keeper(accent, ready)
		8: _rigger(accent, ready)
		9: _window_cleaner(accent, ready)
		10: _tyre_fitter(accent, ready, breath)
		11: _fish_seller(accent, ready)
		12: _wadi_guide(accent, ready, breath)
		13: _sailor(accent, ready)
		14: _dog(ready, breath)
		15: _pigeon(ready)
		16: _ardi(ready)
		17: _antel(ready)
		18: _breakwater(breath)
		19: _sand_caller(ready)
		20: _granite_keeper(ready)
		21: _jammer(ready)

func _usher(a: Color, r: float) -> void:
	var wrist := 3.0 - 6.0 * r
	var rewind := 0.0
	if not pencil and cast_age >= 0.0 and cast_age < 0.85:
		rewind = 1.0 - cast_age / 0.85
		wrist += 8.0 * rewind
	_poly([-11, 5, -2, 3, -1, 16, -7, 18, -12, 16], Color("513140"))
	_poly([-1, 5, 7, 3, 11, 16, 3, 18, -1, 15], Color("754050"))
	_poly([-13, -9, 4, -10, 10, 5, 13, 12, 2, 14, -2, 8, -6, 14, -16, 10], Color("a74f55"))
	_poly([-9, -8, -2, -6, 3, -10, 2, 2, -3, 9], Color("f2cd9a"))
	_poly([-8, -19, 5, -18, 9, -12, 5, -7, -3, -6, -8, -10], Color("bd835e"))
	_poly([-13, -17, -12, -23, 3, -24, 10, -19, 5, -16], Color("783440"))
	_line(0, -20, 6, -19, 1.4, a)
	_line(3, -13, 6, -13, 1.2, Color("38212a"))
	_line(5, -4, 12, wrist + 2, 5, Color("ad655b"))
	_poly([10, wrist - 2, 21, wrist - 5, 24, wrist, 19, wrist + 1, 14, wrist + 3], Color("8f9082"))
	_bar(19, wrist - 2, 7, 3, a.lerp(Color("fff5b5"), r))
	if r > 0.0 or rewind > 0.0:
		var length := 5.0 + 13.0 * maxf(r, rewind)
		var end := Vector2(24.0 + length, wrist + 2.0 + 5.0 * rewind)
		_line(23, wrist, end.x, end.y, 4.0, Color("fff0c5"))
		for tick in range(3, int(length), 5):
			var x := 24.0 + tick
			_line(x, wrist, x, wrist + 3.0, 0.9, Color("513140"))

func _spice_seller(a: Color, r: float, breath: float) -> void:
	var pan := sin(breath * 4) * 1.8 - 6.0 * r
	if cast_age >= 0.0 and cast_age < 0.5:
		pan = lerpf(-6.0, 5.0, clampf(cast_age / 0.32, 0.0, 1.0))
	_poly([-20, 10, -13, -8, -9, -18, 1, -22, 11, -17, 13, -5, 21, 14, 9, 18, -14, 17], Color("54475d"))
	_poly([-14, 13, -10, -4, 5, -8, 13, 15, 4, 17], Color("9b5564"))
	_poly([-6, -16, 6, -18, 9, -8, 3, -4, -5, -9], Color("d1966d"))
	_line(-7, -16, 7, -17, 3, Color("d68a59"))
	_line(1, -13, 7, -13, 1.2, Color("44242d"))
	_line(-16, 6, -8, 6, 4, Color("766078"))
	_disc(-18, 9, 5, Color("cd775c"))
	_line(14, -12 + pan, 14, 7, 2, a)
	_line(5, -8 - pan, 25, -8 + pan, 2.5, a)
	_line(6, -7 - pan, 3, pan * -1.0, 1, a)
	_line(24, -7 + pan, 27, pan, 1, a)
	_poly([1, -pan, 11, -pan, 8, 4 - pan, 4, 4 - pan], a)
	_poly([20, pan, 31, pan, 28, 4 + pan, 23, 4 + pan], a.lightened(r * 0.47))
	var weight_y := -3.0
	if cast_age >= 0.32 and cast_age < 0.5:
		weight_y += (cast_age - 0.32) * 35.0
	_bar(12, weight_y, 4, 4, Color("e3ab5c"))

func _boatman(a: Color, r: float) -> void:
	var blade := 23.0 - r * 8.0
	var height := -15.0 - r * 12.0
	_poly([-21, 10, 4, 9, 15, 5, 7, 18, -19, 18, -26, 12], Color("48505c"))
	_line(-22, 13, 10, 12, 2, a)
	_poly([-13, 9, -14, -6, -5, -12, 6, -8, 10, 10], Color("b78e6a"))
	_line(-12, -2, 7, -1, 2, Color("654c53"))
	_line(-13, 4, 8, 5, 2, Color("654c53"))
	_disc(-6, -8, 5, Color("ca6757"))
	_disc(-6, -8, 2, Color("524650"))
	_poly([-9, -18, 2, -19, 6, -12, 2, -7, -7, -8], Color("bc8358"))
	_poly([-13, -17, -10, -23, 3, -23, 8, -17, 3, -15], a.darkened(0.45))
	_line(-4, 16, blade, height + 2, 2.8, Color("ded0a2"))
	_poly([blade - 3, height + 4, blade - 2, height - 1, blade + 6, height - 7, blade + 9, height - 4, blade + 4, height + 2], a.lightened(r * 0.25))

func _bricklayer(a: Color, r: float) -> void:
	var wrist := -1.0 - r * 13.0
	_poly([-18, 9, -9, 9, -9, 16, -19, 18, -23, 17], Color("725663"))
	_poly([-1, 9, 8, 7, 16, 17, 6, 18, -2, 15], Color("50485a"))
	_poly([-14, -13, -6, -16, 9, -12, 15, 2, 7, 12, -16, 11, -20, 3], Color("83574c"))
	_poly([-11, -10, 3, -11, 8, 4, 5, 12, -14, 10], Color("d6ac80"))
	_line(-10, 2, 4, 3, 2, Color("97654e"))
	_poly([-6, -23, 5, -23, 10, -19, 7, -12, -3, -11, -8, -16], Color("cc895c"))
	_line(-9, -21, 8, -22, 3.5, Color("9c583f"))
	_bar(-24, -3, 12, 7, a.darkened(0.26))
	_line(6, -7, 14, wrist, 5, Color("b47756"))
	_poly([14, wrist, 23, wrist - 2, 29, wrist + 2, 20, wrist + 5], Color("b7b3a1").lightened(r * 0.38))

func _gardener(a: Color, r: float) -> void:
	var jet := 4.0 - 6.0 * r
	_poly([-13, 10, -8, 7, -7, 17, -17, 18, -18, 15], Color("3e5457"))
	_poly([-3, 8, 4, 7, 9, 16, 5, 18, -4, 16], Color("586053"))
	_bar(-19, -10, 8, 22, Color("b3965e"))
	_poly([-14, -8, -4, -14, 5, -9, 7, 8, -2, 14, -15, 11], Color("45644a"))
	_poly([-9, -21, 3, -22, 9, -15, 5, -8, -5, -9], Color("bf885d"))
	_poly([-17, -18, -9, -24, 1, -26, 6, -22, 13, -19, 6, -16, -6, -16], Color("cea46e"))
	_arc(-14, 9, 8, 0, PI * 1.55, 2.8, Color("728649"))
	_line(2, -5, 12, jet, 5.5, Color("73956b"))
	_line(11, jet, 22, jet - 3, 3.8, Color("d4bb7b"))
	_disc(22, jet - 3, 2.5 + r, a.lightened(r * 0.53))

func _compressor(a: Color, r: float, breath: float) -> void:
	var valve := sin(breath * 7) * 0.8 * r
	_disc(-13, 12, 5, Color("303441"))
	_disc(13, 12, 6, Color("353845"))
	_poly([-20, -3, -17, -10, 14, -10, 21, -4, 18, 8, -19, 8], Color("977e68"))
	_bar(-18, -10, 28, 4, Color("d3915f"))
	_bar(-17, 2, 32, 3, Color("bfa98d"))
	_poly([-12, -10, -9, -19, 1, -22, 7, -15, 7, -9], Color("6e5a65"))
	_bar(-6, -19, 9, 4, Color("d4b086"))
	_arc(10, -13, 7, PI, TAU, 2, Color("e7d9b3"))
	_line(10, -13, 7 + r * 7, -16, 1.4, Color("cc6757"))
	_line(14, -7, 14, -16 + valve, 4, Color("825d55"))
	_line(14, -16 + valve, 22, -16 + valve, 4, a)
	if r > 0.0:
		_arc(25, -18 + valve, 3 + 3 * r, -1.2, 1.0, 1.4, a.lightened(0.46))

func _irrigator(a: Color, r: float) -> void:
	var scoop := 8.0 - 11.0 * r
	_poly([-27, 11, -22, 5, -12, 2, 6, 9, 14, 16, -3, 18, -23, 17], Color("7c6d57"))
	_poly([-20, 3, -15, -9, -4, -14, 7, -6, 12, 11, 3, 14, -18, 11], Color("bfa385"))
	_poly([-10, -21, 0, -22, 5, -15, 0, -8, -10, -10], Color("a6734e"))
	_poly([-16, -18, -9, -24, 3, -24, 6, -18, -1, -18, -5, -13], Color("e4cd9d"))
	_line(-1, -6, 9, scoop, 4.3, Color("966b50"))
	_line(9, scoop, 22, scoop + 3, 2.8, Color("d7bd84"))
	_arc(24, scoop + 1, 7, -0.75, 2.5, 3.8, a.darkened(0.17))
	_line(22, scoop + 1, 28, scoop - 2, 1.5, a.lightened(r * 0.35))

func _loft_keeper(a: Color, r: float) -> void:
	var lid := 8.0 * r
	_poly([-21, 8, -12, 3, -8, 11, -10, 18, -20, 17], Color("7c6260"))
	_poly([-5, 7, 4, 9, 6, 17, -4, 18], Color("574b54"))
	_poly([-19, -9, -9, -16, 4, -13, 9, 5, -1, 12, -15, 8], Color("565877"))
	_poly([-14, -22, -5, -24, 3, -16, -3, -10, -12, -14], Color("c08b66"))
	_poly([-18, -19, -14, -25, -5, -26, 5, -21, 0, -18], Color("937b65"))
	_poly([-1, -4, 24, -7, 27, 9, 1, 11], Color("715842"))
	for slat in [3, 9, 15, 21]:
		_line(slat, -3, slat + 1, 8, 2, Color("dbb18a"))
	_line(-1, -5 - lid, 25, -7 - lid * 0.65, 2.5, a)
	_poly([6, -5, 10, -9 - lid, 15, -5, 18, -7, 17, -2, 11, 0], a.lightened(r * 0.35))

func _rigger(a: Color, r: float) -> void:
	var load_y := 4.0 + 6.0 * r
	_poly([-16, -9, -5, -14, 8, -7, 4, 8, 9, 17, 2, 18, -8, 10, -11, 17, -18, 16, -16, 6], Color("4d5663"))
	_poly([-13, -10, -6, -13, 5, -8, 2, 4, -10, 6], Color("816253"))
	_line(-8, -10, -3, 4, 2.2, a)
	_poly([-13, -22, -3, -24, 5, -19, 4, -13, -5, -10, -13, -14], Color("c78c60"))
	_line(-16, -19, 7, -20, 3.5, a)
	_line(-19, -25, 24, -25, 3.8, Color("9a8679"))
	_disc(17, -21, 5, a.darkened(0.2))
	_line(19, -18, 19, load_y, 1.6, Color("d4b49b"))
	_poly([12, load_y, 25, load_y, 27, load_y + 6, 13, load_y + 8], a)
	_line(5, -6, 14, -3 + 5 * r, 3.7, Color("ad795b"))

func _window_cleaner(a: Color, r: float) -> void:
	var tilt := r * 9.0
	_poly([-9, 1, -1, 3, 0, 17, -7, 18, -12, 15], Color("38536c"))
	_poly([1, 2, 8, 0, 10, 17, 4, 18], Color("506584"))
	_poly([-11, -9, 0, -14, 10, -10, 10, 5, -10, 8], Color("357580"))
	_poly([-8, -22, 2, -24, 7, -17, 5, -10, -1, -8, -8, -13], Color("b98463"))
	_line(-9, -17, 6, -18, 3.3, Color("d6dde2"))
	_poly([7, -13, 22, -17 + tilt, 26, 13, 11, 16], a.darkened(0.37))
	_line(9, -12, 25, -16 + tilt, 1.8, a)
	_line(11, 11, 23, -8 + tilt, 2.1 + r, a.lightened(0.5))
	_disc(14, -1, 2.8, Color("edf0d9"))
	_disc(19, 6, 2.8, Color("edf0d9"))

func _tyre_fitter(a: Color, r: float, breath: float) -> void:
	var wrench := 1.0 - r * 10.0
	_poly([-17, 5, -5, 3, -6, 14, -16, 17, -23, 15], Color("555260"))
	_poly([-2, 5, 9, 4, 13, 16, 3, 18, -4, 13], Color("6e5650"))
	_poly([-16, -12, -4, -15, 9, -9, 15, 8, -16, 10, -21, 0], Color("6a4b65"))
	_disc(12, 4, 13, Color("34323e"))
	_disc(12, 4, 8, Color("a48368"))
	for spoke in 4:
		var tip := Vector2.from_angle(spoke * PI / 2 + breath * 0.18) * 6.5
		_line(12, 4, 12 + tip.x, 4 + tip.y, 1.7, Color("493e4c"))
	_poly([-10, -23, 2, -23, 7, -16, 3, -10, -8, -12], Color("c08560"))
	_line(-12, -21, 7, -20, 3, a.darkened(0.3))
	_line(1, -10, 14, wrench, 4, Color("a5725b"))
	_line(14, wrench, 25, wrench - 7, 2.5, Color("bfb9ad"))
	_arc(26, wrench - 8, 3 + r, -0.6, 3.6, 2, a.lightened(r * 0.54))

func _fish_seller(a: Color, r: float) -> void:
	var tray := 2.0 - r * 8.0
	if cast_age >= 0.0 and cast_age < 0.7:
		tray -= sin(clampf(fposmod(cast_age, 0.23) / 0.16, 0.0, 1.0) * PI) * 3.0
	_poly([-14, -9, -6, -15, 7, -13, 13, -1, 19, 15, 5, 18, -16, 17, -19, 7], Color("506e72"))
	_poly([-10, -3, 6, -6, 12, 12, 4, 17, -12, 13], Color("b98b68"))
	for stripe in 4:
		var sx := -9.0 + stripe * 4.0
		_line(sx, -1, sx + 3, 12, 1.3, Color("e4d7b3"))
	# The regular customer's wrapped parcel stays tucked beside her hip.
	_poly([-18, 5, -9, 3, -5, 9, -14, 12], Color("e1d5b9"))
	_line(-15, 5, -9, 10, 1, Color("7f6958"))
	_poly([-9, -20, -3, -24, 7, -21, 11, -15, 5, -9, -6, -12], Color("cc916d"))
	_line(-11, -18, 12, -18, 3, Color("3c5c70"))
	_line(-5, 1, 5, tray + 1, 5, Color("94735d"))
	_poly([-3, tray, 30, tray - 2, 25, tray + 4, 1, tray + 6], Color("9eaaa2"))
	for fish in 3:
		if cast_age >= fish * 0.23 and cast_age < 0.85:
			continue
		var x := 3.0 + fish * 8
		var y := tray - 2 - fish * r * 1.5
		_poly([x, y, x + 4, y - 3, x + 8, y - 2, x + 7, y + 1, x + 3, y + 2], a.lightened(r * 0.25))

func _wadi_guide(a: Color, r: float, breath: float) -> void:
	var tail := sin(breath * 5) * 2.5
	var pole := -22.0 - r * 6.0
	var released := cast_age >= 0.42 and cast_age <= 0.82
	# The first two taps belong to Suleiman; the third moves without his hand.
	for tap in [0.0, 0.3, 0.57]:
		var phase: float = (cast_age - tap) / 0.14
		if phase >= 0.0 and phase <= 1.0:
			pole += sin(phase * PI) * 8.0
	_poly([-20, 16, -16, 4, -13, -8, -7, -18, 3, -19, 12, -9, 10, 6, 18, 15, 2, 18, -6, 13, -14, 18], Color("755c65"))
	_poly([-12, 13, -6, -7, 3, -12, 7, -2, 5, 9, 11, 15, 1, 15, -4, 10], Color("9e6955"))
	_poly([-10, -16, -7, -24, 6, -26, 11, -19, 8, -11, -2, -9], Color("d2a98b"))
	_poly([-8, -20, 9, -22, 8, -16, -3, -17, -10, -10, -22, -4 + tail, -19, -12 + tail], a)
	_line(1, -16, 7, -17, 1.5, Color("503b46"))
	_line(7, 16, 20, pole, 2.8, Color("e3be8d"))
	_line(20, pole, 16, pole - 4, 2.8, Color("e3be8d"))
	_line(16, pole - 4, 12, pole - 2, 2.4, Color("e3be8d"))
	_line(7, -2, 6 if released else 14, 5 if released else -3 - 4 * r, 4.0, Color("c0876b"))
	_arc(20, pole + 2, 4 + 2 * r, -0.85, 1.45, 1.4, a)

func _sailor(a: Color, r: float) -> void:
	var billow := 8.0 * r
	_poly([-25, 12, -13, 14, 12, 11, 28, 7, 22, 15, 13, 18, -18, 18], Color("715569"))
	_line(-18, 15, 23, 12, 2, Color("e4a26a"))
	_line(-2, -25, 4, 13, 2.5, Color("be916b"))
	_poly([-3, -25, -20 - billow, 4, -16, 6, 11 + billow, 1, 3, -18], Color("ecce9b"))
	_poly([-9, -13, -15 - billow * 0.75, -2, 7 + billow, -4, 3, -10], a.darkened(0.27))
	_poly([5, -2, 12, -5, 19, 2, 20, 11, 7, 13, 4, 7], Color("49737d"))
	_disc(13, -5, 4.5, Color("ac7152"))
	_line(7, -6, 18, -7, 2.3, Color("eccd9b"))
	_line(3, -22, 18, 8, 1.2, Color("cab791"))

func _dog(ready: float, breath: float) -> void:
	var coat := Color("ba9270")
	var tail := sin(breath * 7.0) * 3.2
	_poly([-22, 5, -26, 0, -30, -12 + tail, -28, -15 + tail, -19, -5, -12, -5, -3, -7, 9, -8, 16, -16, 24, -12, 26, -6, 31, -4, 29, 2, 22, 4, 16, 8, 12, 17, 6, 17, 7, 7, -8, 9, -15, 17, -20, 17, -16, 7], coat)
	_poly([14, -12, 14 + ready * 3, -21 - ready * 4, 20, -19, 23, -13, 18, -8], Color("946d60"))
	_line(10, -7, 16, 3, 2.7, Color("69534e"))
	_disc(23, -7, 1.25, Color("372e32"))
	_line(26, 0, 30, -1, 1.2, Color("5a443a"))

func _pigeon(ready: float) -> void:
	_poly([-23, 8, -12, 2, -3, -5, 5, -8, 12, -15, 17, -17, 22, -13, 24, -8, 31, -6, 23, -2, 18, 5, 11, 9, -1, 10, -14, 15], Color("88978d"))
	var lift := ready * 8.0
	_poly([-12, 6, -12, 1, -18, -9 - lift * 0.5, -22, -23 - lift, -8, -18 - lift, 3, -10, 9, 0, 3, 7], Color("b3afa0"))
	for i in 4:
		_line(-18 + i * 4, -17 + i * 4 - lift * 0.65, -7 + i * 3, 4, 1.1, Color("6f6262"))
	_disc(19, -11, 1.2, Color("40393e"))
	_line(7, 9, 10, 16, 1.3, Color("976a61"))
	_line(13, 8, 16, 14, 1.3, Color("976a61"))

func _ardi(ready: float) -> void:
	_poly([-27, 16, -14, 10, -19, 1, -25, -8, -22, -13, -13, -11, -10, -7, -4, -13, -4, -20, 0, -26, 8, -22, 12, -17, 10, -9, 23, -5, 27, 8, 24, 14, 14, 12, 10, 17, 4, 19, -7, 17], Color("74616b"))
	_poly([-4, -13, 3, -17, 8, -13, 5, -9, -2, -10], Color("dfb698"))
	_line(-10, 10, 12, -4, 2.5, Color("b98d77"))
	var fault := lerpf(3.0, 1.0, ready)
	_line(-1, 19, fault, 11, 1.4, Color("533d3c"))
	_line(fault, 11, 10 + ready * 4, 9 - ready * 3, 1.4, Color("533d3c"))

func _antel(ready: float) -> void:
	_poly([-16, 7, -5, 9, -6, 17, -23, 18], Color("6c5963"))
	_poly([3, 7, 16, 8, 23, 18, 5, 18], Color("786265"))
	_poly([-24, 7, -20, -9, -15, -13, 16, -13, 23, -7, 27, 7, 21, 12, 12, 6, 8, 12, -14, 11, -17, 6, -21, 12], Color("a96f61"))
	_bar(-12, -7, 24, 14, Color("827166"))
	_poly([-8, -19, -1, -25, 8, -23, 13, -15, 7, -9, -5, -10], Color("b69271"))
	_line(-5, -17, 9, -17, 2, Color("524242"))
	_bar(-22, 4 - ready * 5, 7, 6, Color("ded0ad"))
	_bar(19, 4 - ready * 5, 7, 6, Color("ded0ad"))

func _breakwater(breath: float) -> void:
	_poly([-21, 14, -24, 7, -15, 4, -18, -12, -10, -14, -7, -23, 5, -25, 11, -14, 17, -12, 15, 4, 24, 7, 22, 14], Color("697c7b"))
	_poly([-11, -13, 11, -13, 10, 6, -9, 6], Color("e1cd9e"))
	for rail in [-9, 0, 9]:
		_line(rail, -13, rail, 6, 2.1, Color("756759"))
	for wave in [-20, 0, 20]:
		_arc(wave + sin(breath * 3.0 + wave) * 2.0, 20, 9, PI, TAU, 2, Color("9e937c"))

func _sand_caller(ready: float) -> void:
	_poly([-24, 13, -18, -3, -11, -10, -8, -19, 0, -24, 8, -20, 12, -10, 20, -2, 23, 15, 12, 13, 2, 16, -7, 13], Color("936a62"))
	_poly([-8, -16, -2, -20, 5, -19, 7, -12, 3, -9, -5, -11], Color("e8cc9f"))
	_arc(-21, -2 - ready * 3, 12 + ready * 2, -1.4, 1.65, 2.1, Color("c5a881"))
	_arc(15, 6 - ready * 4, 14 + ready * 3, -1.3, 0.65, 2, Color("c5a881"))
	_line(-5, -15, 6, -15, 2, Color("59444b"))

func _granite_keeper(ready: float) -> void:
	_poly([-23, 17, -24, 1, -18, -12, -14, -16, -14, -24, 14, -24, 15, -16, 20, -10, 25, 4, 23, 17], Color("9d8278"))
	_poly([-14, 17, -14, 0, -7, -9, 7, -9, 14, 0, 14, 17], Color("66565c"))
	_bar(-8, -21, 16, 6, Color("d7bd93"))
	_line(-21, 3, -14, 3, 1.5, Color("ded1a8"))
	_line(14, 3, 24, 3, 1.5, Color("ded1a8"))
	_disc(0, 3, 2.5 + ready * 1.8, Color("cdae78"))

func _jammer(ready: float) -> void:
	_poly([-19, -11, -9, -16, 17, -12, 23, 12, 14, 17, -17, 15, -24, 9], Color("82748a"))
	_line(7, -14, 18, -26, 1.8, Color("796878"))
	_line(-9, -15, -11, -23, 2.0, Color("796878"))
	_disc(-7, 2, 8.5, Color("c9b99c"))
	_disc(-7, 2, 4, Color("746577"))
	_bar(5, -4, 13, 4, Color("dbc89d"))
	_bar(6, 4, 10, 2, Color("b7a587"))
	_arc(13, -24, 7 + ready * 5, -PI, -0.35, 1.5, Color("b1919b"))
