extends RefCounted
## Each district owns a silhouette, a warning duration and a shot pattern.
## Shot columns are angle offset, speed, delay, and optional vertical acceleration.
const CAST := [
	["Shams el-Eshara", "شمس الإشارة", "f29a5d", 0.65, [[0, 320, 0], [0, 320, 0.22]]],
	["Abu Fanous", "أبو فانوس", "ffd178", 0.8, [[-0.30, 230, 0], [0, 230, 0], [0.30, 230, 0]]],
	["Moqaddem el-Maadiya", "مقدّم المعدّية", "6ed7d9", 0.7, [[-0.32, 270, 0, 430]]],
	["Harres el-Hagar", "حارس الحجر", "d9b995", 0.9, [[-0.48, 190, 0, 510], [0.15, 260, 0.28]]],
	["Set el-Geneina", "ست الجنينة", "9bdb92", 0.78, [[-0.5, 180, 0], [-0.16, 210, 0.14], [0.16, 240, 0.28], [0.5, 270, 0.42]]],
	["Saraff el-Bokhar", "صرّاف البخار", "d1dcef", 0.85, [[-0.10, 130, 0, -190], [0.1, 130, 0, -190]]],
	["Hagga el-Tor'a", "حجّة الترعة", "7dc894", 0.64, [[0.30, 300, 0, -350], [0.30, 280, 0.36, -350]]],
	["Sheikh el-Gheya", "شيخ الغيّة", "b8a4f4", 0.82, [[-0.42, 300, 0], [0.42, 300, 0], [0, 390, 0.32]]],
	["Abu Shaddad", "أبو شدّاد", "e9a774", 0.92, [[-0.55, 230, 0, 680], [-0.3, 270, 0.32, 630], [0, 330, 0.64]]],
	["Basha el-Teseen", "باشا التسعين", "8fc6ff", 0.72, [[0, 450, 0]]],
	["Halawani el-Werash", "حلواني الورش", "f6a3aa", 0.80, [[-0.24, 210, 0], [0.24, 210, 0], [-0.24, 330, 0.26], [0.24, 330, 0.26]]],
	["Rayyes el-Mina", "ريّس المينا", "70e3de", 0.9, [[-0.4, 270, 0, 280], [-0.4, 270, 0.2, 280], [-0.4, 270, 0.4, 280]]],
	["Ibn el-Sahl", "ابن السهل", "efb47e", 0.84, [[-0.7, 220, 0, 410], [-0.36, 300, 0, 480], [0, 400, 0.3]]],
	["Amin el-Hekaya", "أمين الحكاية", "eac66e", 0.94, [[-0.65, 210, 0], [-0.32, 240, 0], [0, 290, 0], [0.32, 240, 0], [0.65, 210, 0]]],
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
	var at := Vector2(e.x + 15.0, e.y + 17.0)
	var tint := Color(spec.color)
	if e.flash > 0.0:
		tint = tint.lightened(0.32)
	var id: int = spec.style
	var points := PackedVector2Array()
	for i in 12:
		var angle := i * TAU / 12.0
		var outline := 14.0 + (5.0 if (i + id) % (2 + id % 4) == 0 else 0.0)
		points.append(at + Vector2(cos(angle) * outline, sin(angle) * outline * (0.85 + 0.14 * (id / 4))))
	canvas.draw_colored_polygon(points, Color("16151f"))
	points.append(points[0])
	canvas.draw_polyline(points, tint, 2.0, true)
	var emblem: Array = EMBLEMS[id]
	for row in emblem.size():
		for col in emblem[row].length():
			if emblem[row][col] == "#":
				canvas.draw_rect(Rect2(at + Vector2(col * 2.4 - 8.4, row * 2.4 + 1.0), Vector2(2.4, 2.4)), tint)
	canvas.draw_circle(at + Vector2(e.face * 6, -4), 3, tint)
	if e.state == "wind":
		var fraction: float = clampf(e.t / spec.wind, 0, 1)
		canvas.draw_arc(at, 23, -PI / 2, -PI / 2 + TAU * maxf(0.01, fraction), 24, tint, 2.5, true)
		canvas.draw_line(at, at + Vector2.from_angle(e.get("aim", 0.0)) * 64, Color(tint, 0.48), 1.5)
