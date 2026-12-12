extends RefCounted
## Each district owns a silhouette, a warning duration and a shot pattern.
## Shot columns are angle offset, speed, delay, and optional vertical acceleration.
const TICKET_RECOVERY := 0.85
const CAST := [
	["Fathy and the Last Ticket", "فتحي وآخر تذكرة", "f3ae73", 0.85, [],
		"His ticket roll marks the roof. Hop over the strip when it snaps, then close in while it rewinds.",
		"رول التذاكر بيعلّم على السطح. انط فوق الشريط لما يشدّ، وبعدين قرّب وهو بيلفّه."],
	["Hagga Naima the Spice Seller", "الحاجة نعيمة العطّارة", "e3ab5c", 0.92, [[-0.44,240,0], [0.44,240,0], [0,325,0.32]],
		"Her brass scales tilt before two side shots. The middle shot comes a beat later.",
		"كفّتين الميزان بيميلوا قبل ضربتين ع الجنب. اللي في النص بتيجي بعدهم بلحظة."],
	["Am Sami the Boatman", "عم سامي المراكبي", "8ecdd0", 0.8, [[-0.52,260,0,440]],
		"When he lifts the paddle, watch for one high arc. Move in under it.",
		"لما يرفع المجداف استنّى رمية عالية واحدة. قرّب من تحتها."],
	["Hamada the Bricklayer", "حمادة البنّا", "e8a782", 0.9, [[-0.52,205,0,520], [0.08,285,0.32]],
		"The trowel goes up first. Let the lob pass and roll through the flatter follow-up.",
		"المسطرين بيطلع الأول. سيب الرمية العالية تعدّي واعمل رول من اللي بعدها."],
	["Sanaa the Gardener", "سناء بتاعة الجناين", "a3d795", 0.77, [[-0.38,200,0], [-0.12,260,0.16], [0.13,310,0.32], [0.38,350,0.48]],
		"She squeezes the hose nozzle before sweeping four drops across the lane. Cross after the sweep.",
		"بتضغط على بزبوز الخرطوم قبل ما ترش أربع نقط على الخط. عدّي بعد الرشّة."],
	["Reda and His Compressor", "رضا بالكمبروسر", "cad8eb", 0.92, [[0.22,143,0,-260], [-0.04,215,0.32,-210]],
		"The pressure needle jumps before two bursts of air curve up. Stay low as you close in.",
		"إبرة الضغط بتعلى قبل نفختين هوا بيطلعوا لفوق. خليك واطي وإنت بتقرّب."],
	["Hassan of the Canal", "حسن بتاع الترعة", "92c999", 0.8, [[0.36,265,0,-370], [0.15,315,0.3,-320]],
		"His scoop dips before two splashes curl upward. Move sideways before you jump.",
		"المغرفة بتنزل قبل رشتين ميّه بيطلعوا لفوق. اتحرّك جنب قبل ما تنط."],
	["Sabry the Loft Keeper", "صبري بتاع الغيّة", "c4acf2", 0.85, [[-0.35,245,0], [0,352,0.19], [0.35,245,0.38]],
		"The crate lid lifts before a left-to-right burst. Watch for the fast shot down the middle.",
		"غطا قفص الحمام بيترفع قبل دفعة من ناحية للتانية. خلّي بالك من الضربة السريعة في النص."],
	["Morsi the Rigger", "مرسي بتاع السقالة", "f4be81", 1, [[-0.62,220,0,620], [-0.25,280,0.28,570], [0,345,0.55]],
		"The hoist lowers its load before two falling shots and a straight follow-up. Watch where the first two land.",
		"الونش بينزّل الحمولة قبل رميتين نازلين وبعدهم ضربة مستقيمة. راقب أول اتنين هينزلوا فين."],
	["Khaled the Window Cleaner", "خالد بتاع الإزاز", "9ad9f5", 0.79, [[0,435,0]],
		"His glass tilts and catches the light before one quick shot. Dodge on the reflection.",
		"لوح الإزاز بيميل ويلقط النور قبل ضربة سريعة واحدة. اتحرّك مع اللمعة."],
	["Diaa the Tyre Fitter", "ضياء بتاع الكاوتش", "efa286", 0.84, [[-0.36,225,0], [0.36,225,0], [-0.2,335,0.35], [0.2,335,0.35]],
		"The wrench lifts over the wheel. The second pair of sparks is faster and closer together.",
		"المفتاح بيترفع فوق العجلة. دفعة الشرر التانية أسرع وأضيق."],
	["Nabawiya the Fish Seller", "نبوية السمّاكة", "8edce4", 0.87, [[-0.42,250,0,360], [-0.3,300,0.23,330], [-0.18,340,0.46,290]],
		"Her tray tips forward before three falling shots reach progressively farther. Step in after the nearest one lands.",
		"صينية السمك بتميل قبل تلات رميات كل واحدة أبعد من اللي قبلها. قرّب بعد ما أقرب واحدة تنزل."],
	["Suleiman of the Wadi", "سليمان بتاع الوادي", "ebad80", 0.92, [[-0.68,225,0,445], [-0.32,310,0.3,495], [0,395,0.57]],
		"His walking stick rises before two sand arcs, then a straight shot. Change height after the second arc.",
		"العصاية بتترفع قبل رميتين رمل وبعدهم ضربة مستقيمة. غيّر ارتفاعك بعد الرمية التانية."],
	["Am Abdo the Sailor", "عم عبده بتاع الفلوكة", "efc774", 1.02, [[-0.65,220,0], [-0.3,245,0], [0,335,0.18], [0.3,245,0], [0.65,220,0]],
		"The folded sail snaps open for four wide shots. The faster center shot follows a moment later.",
		"الشراع المطوي بيتفتح لأربع ضربات واسعة. الضربة السريعة في النص بتيجي بعدها بلحظة."],
]

const Art = preload("res://scripts/district_enemy_art.gd")

const STORIES := {
	0: ["Fathy punched the last ticket when the cinema closed. In the blackout, the roll started printing the same seat again.", "فتحي خرم آخر تذكرة لما السينما قفلت. لمّا النور قطع، الرول رجع يطبع نفس رقم الكرسي."],
	1: ["Naima can weigh an order in the dark. Since the blackout, one empty brass pan keeps sinking. She still checks underneath it before opening the stall.", "نعيمة بتوزن الطلب في الضلمة. من ساعة قطع النور، كفّة الميزان الفاضية بتنزل لوحدها. لسه بتبص تحتها كل يوم قبل ما تفتح."],
	11: ["Nabawiya wraps the first fish for the same customer every morning. His chair by the sea has been empty since the blackout. His parcel is still beside her tray.", "نبوية بتلف أول سمكة لنفس الزبون كل صباح. كرسيه ع البحر فاضي من ساعة قطع النور. ولسه طلبه ملفوف جنب الصينية."],
	12: ["Suleiman tapped his staff twice to guide a late traveler home. The mountain answered with a third knock. ‘I knocked twice. The third wasn't mine.’", "سليمان خبط بعصايته مرتين عشان يدل مسافر اتأخر ع الطريق. الجبل رد بخبطة تالتة. «أنا خبطت مرتين. التالتة ما كانتش مني.»"],
}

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
	if room.lv.get("landscape", "") == "ridge" and district == 12:
		# The wadi guide waits on the lower route, leaving the ridge pass above.
		point = Vector2(860.0, 426.0)
	elif room.lv.has("landscape") or room.lv.has("relays"):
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

static func draw_projectile(canvas: CanvasItem, p: Dictionary) -> void:
	var velocity := Vector2(p.vx, p.vy)
	canvas.draw_set_transform(Vector2(p.x, p.y), velocity.angle())
	match int(p.district_style):
		1:
			canvas.draw_colored_polygon(PackedVector2Array([Vector2(-5, 5), Vector2(-3, -3), Vector2(3, -3), Vector2(5, 5)]), Color("e3ab5c"))
			canvas.draw_arc(Vector2(0, -4), 2, PI, TAU, 8, Color("fff1b0"), 1.5)
		11:
			canvas.draw_colored_polygon(PackedVector2Array([Vector2(7, 0), Vector2(1, -4), Vector2(-4, -2), Vector2(-7, -4), Vector2(-7, 4), Vector2(-4, 2), Vector2(1, 4)]), Color("8edce4"))
			canvas.draw_line(Vector2(-3, 2), Vector2(4, 1), Color("fff1b0"), 2)
			canvas.draw_circle(Vector2(4, -1), 1, Color("273d4e"))
		12:
			canvas.draw_circle(Vector2.ZERO, 4, Color("ebad80"))
			for grain in 4:
				canvas.draw_circle(Vector2(-5 - grain * 3, sin(p.t * 9 + grain) * 3), 1.5, Color("d2a98b"))
	canvas.draw_set_transform(Vector2.ZERO)

static func draw(canvas: CanvasItem, e: Dictionary) -> void:
	var spec: Dictionary = e.native
	var at := Vector2(e.x + e.w * 0.5, e.y + e.h * 0.45)
	var scale_factor := 1.55 if e.type == "finale" else 1.0
	var tint := Color(spec.color)
	if e.flash > 0.0:
		tint = tint.lightened(0.32)
	var id: int = spec.style
	if e.has("ticket_strip") and (e.state == "wind" or e.state == "rewind"):
		_draw_ticket_strip(canvas, e)
	if e.has("ticket_floor") and e.has("last_cast") and e.anim - e.last_cast < TICKET_RECOVERY and e.state != "wind":
		var foot := Vector2(e.x + e.w * 0.5, e.ticket_floor - 3.0)
		for side in [-1, 1]:
			var edge := foot + Vector2(side * 22.0, 0.0)
			canvas.draw_line(edge, edge - Vector2(side * 8.0, 0.0), Color("101b24"), 4.0)
			canvas.draw_line(edge, edge - Vector2(0.0, 8.0), Color("101b24"), 4.0)
			canvas.draw_line(edge, edge - Vector2(side * 8.0, 0.0), Color("d7f5e8"), 2.0)
			canvas.draw_line(edge, edge - Vector2(0.0, 8.0), Color("d7f5e8"), 2.0)
	if e.type == "district":
		_draw_character(canvas, e, at, tint)
		return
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

## The marked rectangle is the actual hit area; the shrinking rail shows time, not a shrinking hitbox.
static func _draw_ticket_strip(canvas: CanvasItem, e: Dictionary) -> void:
	var strip: Rect2 = e.ticket_strip
	var ink := Color("241c2b")
	var paper := Color("fff0c5")
	var floor_y := strip.end.y - 4.0
	if e.state == "wind":
		var tension := clampf(e.t / e.native.wind, 0.0, 1.0)
		canvas.draw_rect(strip, Color(0.12, 0.08, 0.12, 0.56))
		canvas.draw_rect(strip, ink, false, 4.0)
		canvas.draw_rect(strip, paper, false, 2.0)
		# A fixed, striped boundary and inward chevrons remain visible in monochrome.
		for x in range(5, int(strip.size.x) - 3, 11):
			var start := Vector2(strip.position.x + x, floor_y)
			canvas.draw_line(start, start + Vector2(4.0, -6.0), paper, 2.0)
		for side in [-1, 1]:
			var x: float = strip.get_center().x + side * lerpf(strip.size.x * 0.5 - 6.0, 5.0, tension)
			var tip := Vector2(x - side * 5.0, strip.position.y + 8.0)
			canvas.draw_polyline(PackedVector2Array([tip + Vector2(side * 5.0, -4.0), tip, tip + Vector2(side * 5.0, 4.0)]), paper, 2.0)
		canvas.draw_rect(Rect2(strip.position.x, strip.end.y - 2.0, strip.size.x * tension, 3.0), Color("f3ae73"))
	else:
		var age: float = e.t
		var fraction := clampf(age / TICKET_RECOVERY, 0.0, 1.0)
		var width := strip.size.x * (1.0 - fraction)
		if age < 0.12:
			# Local snap, not a screen flash.
			var alpha := 1.0 - age / 0.12
			canvas.draw_line(Vector2(strip.position.x, floor_y), Vector2(strip.end.x, floor_y), Color(paper, alpha), 3.0)
		if width > 0.0:
			var x: float = strip.position.x if e.x + e.w * 0.5 <= strip.get_center().x else strip.end.x - width
			canvas.draw_rect(Rect2(x, floor_y, width, 5.0), ink)
			canvas.draw_rect(Rect2(x, floor_y, width, 3.0), Color("d5c3a0"))
			for tick in range(5, int(width), 10):
				canvas.draw_line(Vector2(x + tick, floor_y), Vector2(x + tick, floor_y + 3.0), ink, 1.0)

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

static func _draw_character(canvas: CanvasItem, e: Dictionary, at: Vector2, tint: Color) -> void:
	var warning := clampf(e.t / e.native.wind, 0.0, 1.0) if e.state == "wind" else 0.0
	var recoil := clampf((e.cd - 1.9) * 5.0, 0.0, 1.0) if e.state == "idle" else 0.0
	var bob := sin(e.anim * 4.0) * 0.85
	canvas.draw_set_transform(at + Vector2(-e.face * (warning * 2.0 + recoil * 3.0), bob),
		e.face * (recoil * -0.10 + warning * 0.055), Vector2(e.face, 1))
	var art := Art.new(canvas)
	art.cast_age = e.anim - e.get("last_cast", -100.0)
	art.figure(e.native.style, tint, warning, e.anim)
	if e.flash > 0.0:
		canvas.draw_arc(Vector2.ZERO, 17.0, -0.95, 0.46, 10, Color(1, 0.88, 0.65, 0.7), 1.5, true)
	canvas.draw_set_transform(Vector2.ZERO)

static func draw_sketch_paper(canvas: Control) -> void:
	var page := Rect2(Vector2(3, 2), canvas.size - Vector2(6, 5))
	canvas.draw_rect(page, Color("dfc9a3"))
	canvas.draw_rect(page.grow(-3), Color("9f8062"), false, 1.0)
	for row in range(12, int(page.size.y) - 5, 12):
		canvas.draw_line(Vector2(10, row), Vector2(canvas.size.x - 10, row), Color(0.45, 0.32, 0.23, 0.20), 1.0)
	canvas.draw_line(Vector2(17, 6), Vector2(17, canvas.size.y - 7), Color(0.66, 0.38, 0.34, 0.38), 1.0)

static func draw_sketch(canvas: Control, district: int, age := -1.0) -> void:
	draw_sketch_paper(canvas)
	var at := Vector2(canvas.size.x * 0.53, canvas.size.y * 0.54)
	var s := minf(canvas.size.x / 73.0, canvas.size.y / 64.0)
	canvas.draw_set_transform(at, -0.025, Vector2.ONE * s)
	for stroke in 9:
		var x := -21.0 + stroke * 5.0
		canvas.draw_line(Vector2(x, 23), Vector2(x + 6, 19), Color(0.31, 0.20, 0.15, 0.36), 0.65, true)
	var accent := Color(CAST[district][2]) if district < CAST.size() else Color("c7a878")
	if age < 0.0:
		Art.new(canvas, true).figure(district, accent, 0.65, 0.4)
	else:
		var breath := age + district * 0.07
		var beat := fposmod(maxf(age - 0.8, 0.0), 3.6)
		var ready := smoothstep(0.35, 1.55, beat) * (1.0 - smoothstep(1.8, 2.8, beat))
		var bob := sin(breath * 3.0) * 0.6 + ready * 1.15
		var lean := -0.025 - ready * 0.055 + sin(breath * 2.0) * 0.009
		var ink := 36.0 * clampf(age / 0.9, 0.0, 1.0)
		canvas.draw_set_transform(at + Vector2(ready * 2.25, bob) * s, lean, Vector2.ONE * s)
		var art := Art.new(canvas, true, ink)
		art.cast_age = beat - 1.8
		art.figure(district, accent, ready, breath)
	canvas.draw_set_transform(Vector2.ZERO)
