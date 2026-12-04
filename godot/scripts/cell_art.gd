extends Node2D
## One maze room's painted art: a port of buildCell() and roomArt() in game/index.html.
##
## Rooftop rooms are see-through (the parallax city in scripts/backdrop.gd shows behind them);
## indoor rooms get a back wall with windows, paintings and doors; underground rooms get brick, pipes
## and grates. Then the room's set piece (billboard, minaret, cinema, mashrabiya, ...) and the tiles:
## walls lit on top and shaded at the sides and underneath, rooftop windows, platforms and pits.
## Each room is its own node so Godot only draws the rooms on screen.

const TS := 30
const TCOL := 32
const TROW := 18
const CW := TS * TCOL
const CH := TS * TROW

var c: Dictionary
var m: Dictionary        # the maze: tiles, cols, rows
var D: Dictionary
var tex_win: Texture2D

func setup(cell: Dictionary, maze: Dictionary, district: Dictionary, windows: Texture2D) -> void:
	c = cell; m = maze; D = district; tex_win = windows
	position = Vector2(c.x, c.y)
	show_behind_parent = true
	queue_redraw()

func t(x: int, y: int) -> String:
	var gy: int = c.r * TROW + y
	if gy < 0:
		return "."
	if gy >= m.tiles.size():
		return "#"
	var row: Array = m.tiles[gy]
	var gx: int = c.c * TCOL + x
	if gx < 0 or gx >= row.size():
		return "#"
	var v: String = row[gx]
	return "." if v == "w" else v

func sol(x: int, y: int) -> bool:
	return t(x, y) == "#"

func _kite_anchor(preferred_x: float, below: float) -> Vector2:
	var preferred := floori(preferred_x / TS)
	for offset in [0, -1, 1, -2, 2, -3, 3, -4, 4]:
		var column: int = preferred + offset
		if column < 2 or column >= TCOL - 2:
			continue
		for row in range(ceili(below / TS), TROW):
			if t(column, row) in ["#", "="] and t(column, row - 1) == ".":
				return Vector2(column * TS + TS * 0.5, row * TS)
	return Vector2.INF

func hh(x: int, y: int) -> int:
	return ((((c.c * TCOL + x) * 73856093) & 0xFFFFFFFF) ^ (((c.r * TROW + y) * 19349663) & 0xFFFFFFFF)) & 0xFFFFFFFF

static func shade(col: Color, a: float) -> Color:
	return col.lightened(a) if a > 0 else col.darkened(-a)

static func css(s: String) -> Color:
	if s.begins_with("#"):
		return Color(s)
	var p := s.substr(s.find("(") + 1).trim_suffix(")").split(",")
	return Color(float(p[0]) / 255.0, float(p[1]) / 255.0, float(p[2]) / 255.0, float(p[3]) if p.size() > 3 else 1.0)

static func SN(v: float) -> float:
	return roundf(v / 2.0) * 2.0

func fr(x: float, y: float, w: float, h: float, col) -> void:
	draw_rect(Rect2(x, y, w, h), col if col is Color else css(col))

func vgrad(x: float, y: float, w: float, h: float, a: Color, b: Color) -> void:
	draw_polygon(PackedVector2Array([Vector2(x, y), Vector2(x + w, y), Vector2(x + w, y + h), Vector2(x, y + h)]), PackedColorArray([a, a, b, b]))

static func ell(cx: float, cy: float, rx: float, ry: float, a0: float, a1: float, n := 20) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in n + 1:
		var a := a0 + (a1 - a0) * i / n
		out.append(Vector2(cx + cos(a) * rx, cy + sin(a) * ry))
	return out

func _draw() -> void:
	if c.is_empty():
		return
	var base := Color(c.col)
	var roof: bool = c.kind == "roof" or c.kind == "arena"
	var under: bool = c.kind == "under"
	var sky: Array = D.get("sky", ["#2a1d45", "#9a4560", "#f39a52"])   # test strips have no district
	var sky0 := Color(sky[0])
	var sky1 := Color(sky[1])
	var window_trim := Color(D.get("win", "#e8a85a"))
	if not roof:   # the back wall
		fr(0, 0, CW, CH, shade(base, -0.74 if under else -0.6))
		if under:
			var y := 0
			while y < CH:
				var off := 12 if (y / 12) % 2 else 0
				fr(0, y, CW, 2, Color(0, 0, 0, 0.25))
				var x := off
				while x < CW:
					fr(x, y, 2, 12, Color(0, 0, 0, 0.25)); x += 24
				y += 12
			for k in 14:
				var hv := hh(k, 99)
				fr(SN(hv % CW), SN((hv >> 10) % CH), 2, SN(20 + (hv >> 20) % 60), Color(90 / 255.0, 140 / 255.0, 110 / 255.0, 0.10))
		else:
			var x := 0
			while x < CW:
				fr(x, 0, 8, CH, Color(1, 1, 1, 0.035)); x += 24
			fr(0, CH * 0.62, CW, 4, Color(0, 0, 0, 0.18))
		if c.r == 1 and m.get("drops", {}).has(c.i - m.cols):
			for tx in TCOL:
				if t(tx, -1) == "p":
					vgrad(tx * TS, 0, TS, 220, Color(0.98, 0.62, 0.40, 0.24), Color(0.58, 0.47, 0.76, 0.02))
					fr(tx * TS, 0, TS, 3, Color(0.96, 0.73, 0.48, 0.45))
		var y := 1
		while y < TROW - 3:
			var x := 2
			while x < TCOL - 4:
				var empty := true
				for yy in range(y, y + 3):
					for xx in range(x, x + 4):
						if t(xx, yy) != ".":
							empty = false
				if empty:
					var hv := hh(x, y) % 10
					var px := x * TS + 8
					var py := y * TS + 6
					if not under and hv < 3:   # a window onto the evening outside
						fr(px - 6, py - 6, 68, 76, shade(base, -0.45))
						fr(px - 4, py - 4, 64, 72, "#2a1c16")
						vgrad(px, py, 56, 64, sky0, sky1)
						vgrad(px + 3, py + 64, 50, 26, Color(window_trim, 0.13), Color(window_trim, 0.0))
						fr(px - 7, py + 64, 70, 4, shade(base, 0.18))
						for k in 5:
							var q := hh(x + k, y)
							if q % 3 == 0:
								fr(px + 4 + (q % 40), py + 30 + ((q >> 6) % 26), 4, 6, Color(1, 220 / 255.0, 150 / 255.0, 0.5))
						fr(px + 26, py, 4, 64, "#2a1c16"); fr(px, py + 30, 56, 4, "#2a1c16")
						if D.get("mash", false):
							for i in 7:
								for j in 8:
									if (i + j) % 2 == 0:
										fr(px + i * 8, py + j * 8, 4, 4, Color(60 / 255.0, 36 / 255.0, 20 / 255.0, 0.85))
					elif not under and hv < 5:   # a painting
						fr(px, py + 10, 44, 34, "#4a3424")
						fr(px + 4, py + 14, 36, 26, ["#6f8a7a", "#a8705a", "#7a7aa8", "#b89a5a"][hh(x, y) % 4])
						fr(px + 10, py + 20, 10, 14, Color(1, 1, 1, 0.18)); fr(px + 24, py + 24, 10, 10, Color(1, 1, 1, 0.18))
					elif not under and hv < 6:   # a wooden door
						fr(px + 6, py + 4, 40, 84, "#5a3a26")
						fr(px + 10, py + 8, 32, 36, "#6e4a32"); fr(px + 10, py + 48, 32, 36, "#6e4a32")
						fr(px + 38, py + 46, 4, 4, "#d8b070")
					elif under and hv < 4:   # a pipe
						fr(px - 8, py + 20, 150, 10, "#4a4a52"); fr(px - 8, py + 20, 150, 2, Color(1, 1, 1, 0.12))
						for k in 4:
							fr(px - 4 + k * 40, py + 16, 6, 18, "#3a3a42")
					elif under and hv < 6:   # a grate
						fr(px, py + 8, 48, 40, "#1a161e")
						for k in 6:
							fr(px + 4 + k * 8, py + 8, 2, 40, "#55505a")
						fr(px, py + 8, 48, 3, "#55505a"); fr(px, py + 45, 48, 3, "#55505a")
				x += 5
			y += 4
	if c.get("art", "") != "":
		_room_art()
	for y in TROW:
		for x in TCOL:
			if t(x, y) == "p":
				var px := x * TS
				var py := y * TS
				if under:
					fr(px, py, TS, TS, "#10242a"); fr(px + ((x * 7) % 12), py + 10, 10, 2, Color(120 / 255.0, 200 / 255.0, 190 / 255.0, 0.25))
				else:
					vgrad(px, py - 60, TS, TS + 60, Color(10 / 255.0, 6 / 255.0, 20 / 255.0, 0), Color(1, 150 / 255.0, 70 / 255.0, 0.35))
	var col := base if roof else shade(base, -0.48) if under else shade(base, -0.3)
	var profile: int = D.get("visual_profile", 0)
	var detail := col.lightened(0.25)
	for y in TROW:
		for x in TCOL:
			var v := t(x, y)
			var px := x * TS
			var py := y * TS
			if v == "#":
				var hv := hh(x, y)
				fr(px, py, TS, TS, col)
				if D.get("brick", false) or under:
					var k := Color(0, 0, 0, 0.14)
					fr(px, py + 14, TS, 2, k); fr(px + (8 if y % 2 else 22), py, 2, 14, k); fr(px + (22 if y % 2 else 8), py + 16, 2, 14, k)
				else:
					if hv % 3 == 0:
						fr(px + (hv >> 3) % 24, py + (hv >> 7) % 24, 4, 2, Color(0, 0, 0, 0.09))
					if hv % 5 == 0:
						fr(px + (hv >> 5) % 26, py + (hv >> 9) % 26, 2, 2, Color(1, 1, 1, 0.06))
				if not sol(x, y - 1):
					if profile in [0, 4, 6, 7]:
						fr(px + hv % 10, py + 5, 8, 2, Color(detail, 0.34))
					elif profile in [2, 5, 8, 9, 10]:
						fr(px + 4, py + 5, 20, 2, Color(detail, 0.26))
						fr(px + 4, py + 5, 2, 7, Color(detail, 0.22))
					elif profile in [1, 3, 11, 12, 13, 14]:
						fr(px + 2, py + 7, TS - 4, 2, Color(detail, 0.21))
						fr(px + 2 + hv % 15, py + 10, 6, 2, Color(detail, 0.15))
				if roof and sol(x, y - 1) and x % 3 == 1 and y % 2 == 0 and sol(x - 1, y) and sol(x + 1, y) and sol(x, y + 1):
					var lit := 2 if hv % 7 == 0 else 1 if hv % 3 == 0 else 0
					_facade_window(px, py, col, window_trim, lit, hv)
				if not sol(x, y - 1):
					if roof:
						fr(px, py, TS, 3, Color(1, 1, 1, 0.14)); fr(px, py + 3, TS, 5, Color(0, 0, 0, 0.25))
						fr(px, py + 8, TS, 2, Color(window_trim, 0.14))
						if x % 2 == 0:
							fr(px + 3, py + 10, 10, 2, Color(0, 0, 0, 0.14))
					else:
						fr(px, py, TS, 4, shade(col, 0.16)); fr(px, py + 4, TS, 2, Color(0, 0, 0, 0.3))
						if x % 2 == 0:
							fr(px, py, 2, 4, Color(0, 0, 0, 0.16))
				if not sol(x - 1, y):
					fr(px, py, 3, TS, Color(0, 0, 0, 0.22))
				if not sol(x + 1, y):
					fr(px + TS - 3, py, 3, TS, Color(0, 0, 0, 0.32))
				if not sol(x, y + 1) and y < TROW - 1:
					fr(px, py + TS - 4, TS, 4, Color(0, 0, 0, 0.38))
			elif v == "=":
				var shaft := x >= 13 and x <= 18
				fr(px, py, TS, 8, "#6a6a74" if shaft else "#7a5032")
				fr(px, py, TS, 2, "#9a9aa6" if shaft else "#a57448")
				if x % 2 == 0:
					fr(px + 12, py + 8, 4, 10, Color(0, 0, 0, 0.35))
				if shaft and x % 3 == 0:
					fr(px + 2, py - 22, 2, 22, Color(150 / 255.0, 150 / 255.0, 160 / 255.0, 0.35))
	if not roof:   # shade under every ledge so the rooms read in depth
		for y in range(1, TROW):
			for x in TCOL:
				if t(x, y) == "." and sol(x, y - 1):
					fr(x * TS, y * TS, TS, 10, Color(0, 0, 0, 0.16))

# ---------------------------------------------------------------- set pieces (roomArt)

func _facade_window(px: int, py: int, wall: Color, trim: Color, lit: int, pattern: int) -> void:
	fr(px + 4, py + 1, 21, 25, wall.darkened(0.32))
	draw_texture_rect_region(tex_win, Rect2(px + 6, py + 2, 16, 22), Rect2(lit * 8, 0, 8, 11))
	fr(px + 4, py + 24, 22, 2, wall.lerp(trim, 0.27))
	match D.get("name", ""):
		"Islamic Cairo":
			fr(px + 5, py, 18, 3, wall.lerp(trim, 0.43))
			for offset in [8, 14, 20]:
				fr(px + offset, py + 4, 2, 18, Color(wall.darkened(0.6), 0.65))
		"Zamalek", "Maadi":
			fr(px + 2, py + 3, 4, 20, Color("41665e"))
			fr(px + 22, py + 3, 4, 20, Color("41665e"))
		"Helwan":
			fr(px + 6, py + 9, 16, 2, Color("302830"))
			fr(px + 13, py + 3, 2, 20, Color("302830"))
		"El-Shobak El-Gharbi":
			fr(px + 4, py + 1, 21, 3, wall.lerp(trim, 0.45))
			fr(px + 3, py + 21, 23, 3, wall.lerp(trim, 0.36))
		_:
			if pattern % 4 == 0:
				fr(px + 2, py + 12, 25, 2, Color("423342"))

func X(x: float, w: float) -> float:
	return CW - x - w if c.flip else x

func R2(col, x: float, y: float, w: float, h: float) -> void:
	fr(SN(X(x, w)), SN(y), SN(w), SN(h), col)

func _room_art() -> void:
	var sky: Array = D.get("sky", ["#2a1d45", "#9a4560", "#f39a52"])
	var sky0 := Color(sky[0])
	var sky1 := Color(sky[1])
	var flip: bool = c.flip
	match c.art:
		"billboard":
			R2("#2a2230", 196, 190, 8, 290); R2("#2a2230", 396, 190, 8, 290); R2("#1c1620", 150, 50, 300, 150); R2(D.get("win", "#e8a85a"), 158, 58, 284, 134)
			R2("rgba(0,0,0,.25)", 158, 150, 284, 42); R2("#f4efe6", 190, 76, 44, 64); R2("#c0392b", 196, 96, 32, 40); R2("rgba(255,255,255,.5)", 200, 82, 6, 50)
			R2("#1c1620", 260, 82, 150, 10); R2("#1c1620", 260, 104, 110, 10); R2("#1c1620", 260, 126, 130, 10)
			for k in 6:
				R2("#ffd88a", 160 + k * 56, 44, 10, 8)
		"minaret":
			var col := shade(sky1, -0.25)
			R2(col, 456, 40, 48, 440); R2(col, 446, 150, 68, 10); R2(col, 446, 300, 68, 10); R2(col, 462, 0, 36, 40)
			R2(col, 470, -20, 20, 22); R2("#ffd88a", 476, -34, 8, 10)
			for k in 4:
				R2("rgba(255,220,150,.35)", 474, 190 + k * 26, 12, 14)
			R2("rgba(0,0,0,.18)", 456, 40, 10, 440)
		"scaffold":
			var x := 60
			while x < CW:
				R2("rgba(170,170,180,.35)", x, 120, 6, 360); x += 150
			var y := 150
			while y < 480:
				R2("rgba(170,170,180,.3)", 40, y, CW - 80, 5); y += 90
			x = 60
			while x < CW - 150:
				y = 150
				while y < 390:
					draw_line(Vector2(SN(X(x, 0)), y), Vector2(SN(X(x + 150, 0)), y + 90), css("rgba(170,170,180,.18)"), 3)
					y += 90
				x += 150
			R2("rgba(255,170,90,.18)", 250, 300, 460, 6)
		"cinema":
			R2("#120e18", 230, 26, 500, 150); R2("#d8e4f0", 242, 36, 476, 128); R2("rgba(120,150,200,.35)", 242, 120, 476, 44)
			R2("rgba(30,30,50,.5)", 300, 70, 120, 60); R2("rgba(30,30,50,.4)", 520, 90, 80, 40)
			R2("#7a1c22", 200, 20, 40, 170); R2("#7a1c22", 720, 20, 40, 170); R2("rgba(0,0,0,.25)", 214, 20, 8, 170); R2("rgba(0,0,0,.25)", 734, 20, 8, 170)
			draw_colored_polygon(PackedVector2Array([Vector2(X(480, 0), 400), Vector2(X(250, 0), 170), Vector2(X(710, 0), 170)]), css("rgba(220,230,255,.05)"))
		"mashrabiya":
			for x0 in [90, 660]:
				R2("#3a2414", x0, 40, 210, 190)
				for i in 13:
					for j in 12:
						var odd := (i + j) % 2 == 1
						R2("#6e4626" if odd else "rgba(255,200,120,.35)", x0 + 6 + i * 15, 46 + j * 15, 15 if odd else 9, 15 if odd else 9)
			R2("rgba(255,200,120,.06)", 300, 0, 360, CH)
		"villa":
			R2("rgba(220,180,90,.08)", 0, 0, CW, CH)
			var x := 0
			while x < CW:
				R2("rgba(220,180,90,.07)", x, 0, 16, CH); x += 48
			R2("#c8a050", 478, 0, 4, 70); R2("#e8c870", 440, 70, 80, 10)
			for k in 5:
				R2("#fff2c0", 444 + k * 18, 80, 6, 12)
			for x0 in [130, 690]:
				R2("#a07830", x0, 90, 130, 90); R2(shade(sky0, -0.1), x0 + 8, 98, 114, 74); R2("rgba(0,0,0,.25)", x0 + 8, 150, 114, 22)
		"metro":
			R2("rgba(255,255,255,.05)", 0, 330, CW, 90)
			var x := 0
			while x < CW:
				R2("rgba(0,0,0,.12)", x, 330, 2, 90); x += 32
			R2("#3a6ea8", 420, 190, 120, 40); R2("#e8e8f0", 428, 198, 104, 6); R2("#e8e8f0", 428, 214, 70, 6)
			R2("#555560", 0, 470, CW, 4); R2("#555560", 0, 458, CW, 3)
			x = 0
			while x < CW:
				R2("#3a3030", x, 474, 22, 6); x += 40
		"hammam":
			draw_colored_polygon(ell(CW / 2.0, 0, CW / 2.0, 150, 0, PI), Color(0, 0, 0, 0.25))
			for k in 11:
				var a := PI * (0.1 + 0.8 * k / 10.0)
				R2("rgba(255,240,200,.55)", CW / 2.0 + cos(a) * 300 - 4, sin(a) * 90 + 10, 8, 8)
			for k in 7:
				draw_colored_polygon(ell(120 + k * 120, 380 - (k % 3) * 40, 60, 24, 0, TAU), css("rgba(230,240,255,.05)"))
		"kites":
			for kt in [[150, 70, "#e05a4a"], [330, 40, "#f2c14e"], [610, 90, "#4aa0e0"], [800, 50, "#5fbf7a"]]:
				var x0: float = kt[0]
				var y0: float = kt[1]
				var x := CW - x0 if flip else x0
				var anchor := _kite_anchor(x + (-60 if flip else 60), y0 + 110)
				if not anchor.is_finite():
					continue
				var tie := anchor - Vector2(0, 8)
				var kite_bottom := Vector2(SN(x), SN(y0 + 40))
				draw_polyline(PackedVector2Array([kite_bottom, kite_bottom.lerp(tie, 0.52) + Vector2(15, 0), tie]),
					Color(0.94, 0.90, 0.82, 0.58), 2)
				fr(anchor.x - 2, anchor.y - 10, 4, 10, Color("85665c"))
				draw_colored_polygon(PackedVector2Array([Vector2(SN(x), SN(y0)), Vector2(SN(x + 22), SN(y0 + 26)), Vector2(SN(x), SN(y0 + 44)), Vector2(SN(x - 22), SN(y0 + 26))]), Color(kt[2]))
				fr(SN(x), SN(y0), SN(22), SN(44), Color(0, 0, 0, 0.2))
				for i in 5:
					R2("#f4efe6" if i % 2 else kt[2], x - 4 + sin(i) * 10, y0 + 50 + i * 14, 8, 6)
		"lights":
			for ys in [[60, 50], [120, 40]]:
				for i in 25:
					var x := i * CW / 24.0
					var y: float = ys[0] + sin(PI * i / 24.0) * ys[1]
					R2("rgba(30,24,30,.6)", x, y, CW / 24.0, 2)
					R2(["#ffd36b", "#ff6a6a", "#6ad0ff", "#9cff8a"][i % 4], x - 3, y + 2, 6, 8)
			for i in 6:
				var x := 120 + i * 130
				R2("rgba(20,16,24,.5)", x, 430, 26, 4); R2("rgba(20,16,24,.5)", x, 400, 4, 50); R2("rgba(20,16,24,.5)", x + 22, 434, 4, 46)
		"domes":
			var col := shade(sky1, -0.2)
			for dr in [[200.0, 90.0], [620.0, 120.0]]:
				var x0: float = dr[0]
				var r: float = dr[1]
				var x := CW - x0 if flip else x0
				draw_colored_polygon(ell(SN(x), 300, r, r * 1.1, PI, TAU), col)
				R2(col, x0 - r, 300, r * 2, 180); R2(col, x0 - 3, 300 - r * 1.1 - 34, 6, 34)
				var cres := ell(SN(x), SN(300 - r * 1.1 - 42), 7, 7, 0.6, 5.7, 14)
				draw_colored_polygon(cres, css("rgba(255,210,120,.6)"))
				for k in range(-2, 3):
					R2("rgba(255,200,110,.45)", x0 + k * r * 0.35 - 4, 330, 8, 20)
		"houseboat":
			R2("rgba(30,60,90,.35)", 0, 380, CW, 100); R2("rgba(20,30,40,.6)", 200, 330, 560, 50); R2("rgba(240,230,210,.25)", 220, 290, 520, 40)
			var x := 240
			while x < 720:
				R2("rgba(255,210,130,.6)", x, 300, 18, 16); x += 40
			R2("rgba(20,30,40,.6)", 210, 282, 540, 8)
			x = 0
			while x < CW:
				R2("rgba(255,220,150,.25)", x, 400 + (x % 3) * 14, 30, 2); x += 70
		"khayamiya":
			var cols := ["#c0392b", "#2a6fd6", "#f2c14e", "#2e8b57"]
			for x0 in [40, 560]:
				R2("rgba(60,30,20,.55)", x0, 40, 360, 200)
				for i in 6:
					for j in 3:
						var x: float = x0 + 12 + i * 58
						var y: float = 52 + j * 62
						R2(cols[(i + j) % 4], x, y, 46, 50); R2(cols[(i + j + 2) % 4], x + 13, y + 13, 20, 24); R2("#f4efe6", x + 20, y + 21, 6, 8)
		"books":
			var bc := ["#7a2a2a", "#2a4a7a", "#6a5a2a", "#2a5a3a", "#8a6a4a"]
			for x0 in [30, 800]:
				R2("#3a2414", x0, 30, 130, 450)
				for sh in 6:
					R2("#24160c", x0, 60 + sh * 70, 130, 6)
					for b in 11:
						var h := 34 + ((b * 7 + sh * 3) % 5) * 5
						R2(bc[(b + sh) % 5], x0 + 6 + b * 11, 66 + sh * 70 - h + 58, 9, h)
		"oven":
			R2("#5a2a1a", 380, 120, 200, 180)
			var ox := SN(CW - 480.0 if flip else 480.0)
			draw_colored_polygon(ell(ox, 250, 64, 50, PI, TAU), Color("1a0c08")); R2("#1a0c08", 416, 250, 128, 50)
			draw_colored_polygon(ell(ox, 262, 46, 30, PI, TAU), css("rgba(255,140,40,.75)")); R2("rgba(255,180,80,.6)", 434, 262, 92, 20)
			for y in [60, 120, 180]:
				R2("#6a4a2a", 90, y, 180, 6); R2("#6a4a2a", 690, y, 180, 6)
				for k in 5:
					R2("#d8a060", 96 + k * 34, y - 14, 26, 14); R2("#d8a060", 696 + k * 34, y - 14, 26, 14)
		"arches":
			var col := css("rgba(150,130,110,.18)")
			var x0 := 20
			while x0 < CW:
				R2(col, x0, 60, 30, 420)
				# the two spandrels above each arch (the web fills arc + top edge in one path)
				var cx := SN(x0 + 90)
				var lft := ell(cx, 160, 60, 70, PI, PI * 1.5, 10); lft.append(Vector2(SN(x0 + 30), 90))
				var rgt := ell(cx, 160, 60, 70, PI * 1.5, TAU, 10); rgt.append(Vector2(SN(x0 + 150), 90))
				draw_colored_polygon(lft, col); draw_colored_polygon(rgt, col)
				x0 += 150
			R2(col, 0, 60, CW, 30)
