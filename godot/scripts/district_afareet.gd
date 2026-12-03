extends RefCounted
## Each district owns a silhouette, a warning duration and a shot pattern.
## Shot columns are angle offset, speed, delay, and optional vertical acceleration.
const CAST := [
	["Lamba el-Senesma", "لمبة السينما", "f29a5d", 0.65, [[0, 320, 0], [0, 320, 0.22]]],
	["Fanous el-Hara", "فانوس آخر الحارة", "ffd178", 0.8, [[-0.30, 230, 0], [0, 230, 0], [0.30, 230, 0]]],
	["Mourad el-Maaddawy", "مراد المعدّاوي", "6ed7d9", 0.7, [[-0.32, 270, 0, 430]]],
	["Eda el-Naqqash", "إيد النقّاش", "d9b995", 0.9, [[-0.48, 190, 0, 510], [0.15, 260, 0.28]]],
	["Om el-Lablab", "أم اللبلاب", "9bdb92", 0.78, [[-0.5, 180, 0], [-0.16, 210, 0.14], [0.16, 240, 0.28], [0.5, 270, 0.42]]],
	["Boiler Shaaban", "شعبان الغلّاية", "d1dcef", 0.85, [[-0.10, 130, 0, -190], [0.1, 130, 0, -190]]],
	["Hagga el-Naoura", "حجّة الناعورة", "7dc894", 0.64, [[0.30, 300, 0, -350], [0.30, 280, 0.36, -350]]],
	["Seif el-Risha", "سيف الريشة", "b8a4f4", 0.82, [[-0.42, 300, 0], [0.42, 300, 0], [0, 390, 0.32]]],
	["Morsi el-Wensh", "مرسي الونش", "e9a774", 0.92, [[-0.55, 230, 0, 680], [-0.3, 270, 0.32, 630], [0, 330, 0.64]]],
	["Bey el-Ezaz", "بيه الإزاز", "8fc6ff", 0.72, [[0, 450, 0]]],
	["Fadda el-Lahham", "فضّة اللحّام", "f6a3aa", 0.80, [[-0.24, 210, 0], [0.24, 210, 0], [-0.24, 330, 0.26], [0.24, 330, 0.26]]],
	["Galal Bousla", "جلال بوصلة", "70e3de", 0.9, [[-0.4, 270, 0, 280], [-0.4, 270, 0.2, 280], [-0.4, 270, 0.4, 280]]],
	["Maghawry el-Wadi", "مغاوري الوادي", "efb47e", 0.84, [[-0.7, 220, 0, 410], [-0.36, 300, 0, 480], [0, 400, 0.3]]],
	["Saber el-Maabad", "صابر المعبد", "eac66e", 0.94, [[-0.65, 210, 0], [-0.32, 240, 0], [0, 290, 0], [0.32, 240, 0], [0.65, 210, 0]]],
]

const EMBLEMS := [
	["..###..", ".#####.", "..###..", "...#...", "...#..."],
	["..###..", "..#.#..", ".#####.", ".#...#.", "..###.."],
	["...#...", "..###..", ".#####.", "#######", ".#####."],
	["..###..", ".#####.", ".#.#.#.", ".#####.", "..#.#.."],
	[".#...#.", "..#.#..", "...#...", "..###..", "...#..."],
	[".#.#.#.", "#.#.#..", ".#.#.#.", "..###..", "#######"],
	[".......", "##..##.", "..##..#", ".##..##", "#..##.."],
	["##...##", ".##.##.", "..###..", "...#...", "..#.#.."],
	["#.....#", "#######", ".#.#.#.", "#######", "#.....#"],
	["..###..", ".#...#.", ".#.#.#.", ".#...#.", "..###.."],
	["..#.#..", ".#####.", "..###..", "...#...", "..###.."],
	["...#...", "..###..", "...#...", "#..#..#", ".#####."],
	["...#...", "..###..", ".##.##.", "###.###", "#######"],
	["###.###", "#.#.#.#", "#.###.#", "#.....#", "#######"],
]

static func place(room: Node, district: int, night: int) -> Dictionary:
	var row: Array = CAST[district]
	var point: Vector2 = room.spawn_point() + Vector2(150, -28)
	if room.lv.has("landscape") or room.lv.has("relays"):
		for deck in room.oneway:
			if not deck.has("mover") and deck.x > 250:
				point = Vector2(deck.x + deck.w * 0.5, deck.y - 24)
				break
	else:
		for cell in room.cells:
			if cell.kind == "closed" or room.lv.maze.dist[cell.i] < 2 or room.lv.exits.any(func(door): return door.cell == cell.i):
				continue
			var feet := preload("res://scripts/campaign_sections.gd")._find_floor(room, cell, 2)
			if feet != Vector2.ZERO:
				point = feet - Vector2(0, 20)
				break
	var hp := 34.0 + night * 5.0
	return {type = "district", native = {en = row[0], ar = row[1], color = row[2], wind = row[3], shots = row[4], style = district},
		x = point.x - 15, y = point.y - 18, home_y = point.y - 18, w = 30, h = 36, hp = hp, max = hp,
		vx = 0.0, vy = 0.0, face = 1.0, state = "idle", t = 0.0, cd = 0.85, anim = 0.0, flash = 0.0, dead = false}

static func draw(canvas: CanvasItem, e: Dictionary) -> void:
	var spec: Dictionary = e.native
	var at := Vector2(e.x + e.w * 0.5, e.y + e.h * 0.45)
	var scale_factor := 1.55 if e.type == "finale" else 1.0
	var tint := Color(spec.color)
	if e.flash > 0.0:
		tint = tint.lightened(0.32)
	var id: int = spec.style
	var points := PackedVector2Array()
	for i in 12:
		var angle := i * TAU / 12.0
		var outline := scale_factor * (14.0 + (5.0 if (i + id) % (2 + id % 4) == 0 else 0.0))
		points.append(at + Vector2(cos(angle) * outline, sin(angle) * outline * (0.85 + 0.14 * (id / 4))))
	canvas.draw_colored_polygon(points, Color("16151f"))
	points.append(points[0])
	canvas.draw_polyline(points, tint, 2.0, true)
	_draw_trim(canvas, at, id, tint, e.anim, scale_factor)
	var emblem: Array = EMBLEMS[id]
	for row in emblem.size():
		for col in emblem[row].length():
			if emblem[row][col] == "#":
				canvas.draw_rect(Rect2(at + Vector2(col * 2.4 - 8.4, row * 2.4 + 1.0), Vector2(2.4, 2.4)), tint)
	canvas.draw_circle(at + Vector2(e.face * 6, -4), 3, tint)
	if e.type == "finale":
		var crown := PackedVector2Array([at + Vector2(-22, -21), at + Vector2(-15, -34), at + Vector2(-7, -25), at + Vector2(0, -39), at + Vector2(7, -25), at + Vector2(15, -34), at + Vector2(22, -21)])
		canvas.draw_polyline(crown, tint, 3, true)
	if e.state == "wind":
		var fraction: float = clampf(e.t / spec.wind, 0, 1)
		canvas.draw_arc(at, 23, -PI / 2, -PI / 2 + TAU * maxf(0.01, fraction), 24, tint, 2.5, true)
		var ray := Vector2.from_angle(e.get("aim", 0.0))
		var charge := at + ray * (12 + fraction * 15)
		canvas.draw_line(charge, at + ray * 64, Color(tint, 0.48), 1.5)
		canvas.draw_circle(charge, 2.0 + fraction * 3.0, tint)

static func _draw_trim(canvas: CanvasItem, at: Vector2, id: int, tint: Color, anim: float, scale_factor: float) -> void:
	var W := 20.0 * scale_factor
	var low := Color(tint, 0.66)
	match id:
		0, 9:
			# Marquee frame or angled glass awning.
			var skew := 0 if id == 0 else 8
			canvas.draw_polyline(PackedVector2Array([at + Vector2(-W, -10), at + Vector2(-W + skew, -19), at + Vector2(W, -19), at + Vector2(W - skew, -10)]), low, 3)
			for lamp in range(-12, 13, 6):
				canvas.draw_circle(at + Vector2(lamp, -16), 1.7, tint)
		1, 5:
			for side in [-1, 1]:
				var leash := at + Vector2(side * W, sin(anim * 5 + side) * 4)
				canvas.draw_line(at + Vector2(side * 8, -12), leash, low, 2)
				canvas.draw_circle(leash + Vector2(0, 4), 5 if id == 1 else 3, tint)
		2, 11:
			canvas.draw_arc(at + Vector2(0, -9), W, PI, TAU, 20, low, 3, true)
			var mast := at + Vector2(0, -W - 9)
			canvas.draw_line(mast, mast + Vector2(0, 11), tint, 2)
		3, 13:
			for side in [-1, 1]:
				canvas.draw_rect(Rect2(at + Vector2(side * W - 3, -17), Vector2(6, 27)), low)
				canvas.draw_rect(Rect2(at + Vector2(side * W - 5, -20), Vector2(10, 4)), tint)
		4, 6, 7:
			for side in [-1, 1]:
				var lift := sin(anim * 5.0 + side) * 4.0
				canvas.draw_colored_polygon(PackedVector2Array([at + Vector2(side * 8, 10), at + Vector2(side * W * 1.3, -12 + lift), at + Vector2(side * W, 6 + lift)]), low)
		8, 10:
			for side in [-1, 1]:
				canvas.draw_line(at + Vector2(side * W, -21), at + Vector2(side * 11, 15), low, 3)
				canvas.draw_circle(at + Vector2(side * W, -21), 3, tint)
		12:
			canvas.draw_polyline(PackedVector2Array([at + Vector2(-W, -6), at + Vector2(-8, -25), at + Vector2(1, -16), at + Vector2(12, -23), at + Vector2(W, -7)]), low, 3)
