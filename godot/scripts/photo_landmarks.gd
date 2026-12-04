extends RefCounted
## Architectural details drawn behind the room tiles at the campaign stops.

static func draw_stop(canvas: CanvasItem, floor: Vector2, stop: Dictionary) -> void:
	canvas.draw_set_transform(floor.round())
	match stop.kind:
		0: _corner_building(canvas)
		5: _fuel_station(canvas)
		6: _irrigation(canvas, stop.deck, stop.y)
	canvas.draw_set_transform(Vector2.ZERO)

static func _corner_building(canvas: CanvasItem) -> void:
	_poly(canvas, [Vector2(-102, 0), Vector2(-102, -178), Vector2(-78, -188),
		Vector2(42, -188), Vector2(70, -182), Vector2(98, -167), Vector2(108, -155),
		Vector2(108, 0)], "735656")
	_poly(canvas, [Vector2(-92, 0), Vector2(-92, -181), Vector2(42, -181),
		Vector2(72, -176), Vector2(98, -163), Vector2(98, 0)], "997a6d")
	_rect(canvas, -92, -180, 102, 180, "ad8c77")
	_rect(canvas, -96, -178, 5, 178, "c6a487")
	for y in [-150, -103, -56]:
		for x in [-78, -46, -14, 19, 50, 76]:
			var inset := maxi(0, x - 19) / 5.0
			_rect(canvas, x - 2, y + inset - 2, 19, 31, "a68a74")
			_rect(canvas, x, y + inset, 15, 26, "553f49")
			_rect(canvas, x + 3, y + inset + 4, 9, 13, "87665d")
			_rect(canvas, x + 7, y + inset + 3, 2, 22, "553f49")
		_balcony(canvas, y + 23)
	for x in [-75, -35, 5, 45, 80]:
		_rect(canvas, x, -22, 14, 22, "6c5052")

static func _balcony(canvas: CanvasItem, y: float) -> void:
	var rim := PackedVector2Array([Vector2(-101, y), Vector2(24, y), Vector2(62, y + 3),
		Vector2(91, y + 9), Vector2(107, y + 17)])
	canvas.draw_polyline(rim, Color("745759"), 11)
	canvas.draw_polyline(rim, Color("c1a184"), 5)
	canvas.draw_polyline(PackedVector2Array([Vector2(-92, y - 10), Vector2(24, y - 10),
		Vector2(62, y - 7), Vector2(90, y - 1), Vector2(103, y + 6)]), Color("e2c29a"), 2)
	for x in range(-88, 89, 11):
		var shift := maxf(0.0, (x - 24.0) * 0.12)
		_rect(canvas, x, y + shift - 9, 2, 9, "886c64")

static func _fuel_station(canvas: CanvasItem) -> void:
	_rect(canvas, -114, -116, 228, 116, "61464d")
	for row in 5:
		var y := -110 + row * 22
		_rect(canvas, -114, y + 18, 228, 3, "493844")
		for x in range(-109 + (row % 2) * 11, 105, 22):
			_rect(canvas, x, y, 2, 19, "493844")
	for x in [-83, 72]:
		_rect(canvas, x, -73, 11, 73, "688192")
		_rect(canvas, x, -73, 4, 73, "b3c9c9")
	_poly(canvas, [Vector2(-100, -80), Vector2(-78, -91), Vector2(109, -91),
		Vector2(100, -80)], "ebeee3")
	_rect(canvas, -100, -80, 200, 15, "2f6196")
	_rect(canvas, -100, -72, 200, 3, "d3e3df")
	_rect(canvas, -100, -65, 200, 4, "344258")
	for x in [-78, -10, 56]:
		_rect(canvas, x, -62, 24, 3, "f1ebc9")
	for x in [-62, 48]:
		_rect(canvas, x, -35, 15, 35, "d0d9cd")
		_rect(canvas, x + 2, -32, 11, 11, "3c5270")
		_rect(canvas, x + 4, -30, 7, 3, "afc99c")
		canvas.draw_polyline(PackedVector2Array([Vector2(x + 15, -28), Vector2(x + 21, -24),
			Vector2(x + 21, -9), Vector2(x + 16, -8)]), Color("303040"), 2)

static func _irrigation(canvas: CanvasItem, deck: Dictionary, floor_y: float) -> void:
	_poly(canvas, [Vector2(-113, -13), Vector2(-81, -30), Vector2(50, -30),
		Vector2(114, -9), Vector2(98, 0), Vector2(-113, 0)], "315a58")
	for line in 8:
		var x := -103 + line * 28
		var y := -7 - (line * 7) % 16
		_rect(canvas, x, y, 12 + line % 3 * 4, 2, "699384")
	_palm(canvas, Vector2(-84, -24), 64.0)
	_palm(canvas, Vector2(85, -19), 56.0)
	for x in [-84, 85]:
		for offset in range(0, 14, 4):
			_rect(canvas, x - 2 + offset % 3, -18 + offset, 5, 2, "988574")
	var beam: float = -deck.w * 0.5
	var beam_top: float = deck.y - floor_y + 11.0
	for x in [beam + 9, beam + deck.w - 11]:
		_rect(canvas, x, beam_top, 3, -beam_top, "665440")
	for row in 3:
		for i in 14:
			var x := -106 + i * 16 + (row % 2) * 6
			var y := -47 + 7 * row + (i * 11) % 7
			_rect(canvas, x - 4, y + 4, 11, 8, "466548")
			_rect(canvas, x, y, 7, 9, "69864c")
			if (i + row) % 3 != 0:
				_rect(canvas, x + 1, y - 1, 3, 3, "e6e3c8")
	_rect(canvas, -26, -32, 51, 8, "a58c68")
	_rect(canvas, -21, -49, 34, 17, "55756a")
	_rect(canvas, -22, -51, 24, 4, "759082")
	canvas.draw_circle(Vector2(9, -43), 11, Color("354c4c"))
	canvas.draw_circle(Vector2(9, -43), 7, Color("8a987c"))
	var outflow := PackedVector2Array([Vector2(17, -45), Vector2(31, -42), Vector2(50, -25)])
	var intake := PackedVector2Array([Vector2(-15, -43), Vector2(-32, -38), Vector2(-45, -16)])
	for pipe in [outflow, intake]:
		canvas.draw_polyline(pipe, Color("3d4e4a"), 8)
		canvas.draw_polyline(pipe, Color("adb197"), 4)
	canvas.draw_polyline(PackedVector2Array([Vector2(51, -23), Vector2(56, -18), Vector2(58, -12)]),
		Color("8dbba8"), 3)
	_rect(canvas, 49, -11, 24, 2, "8dbba8")

static func _palm(canvas: CanvasItem, foot: Vector2, height: float) -> void:
	var crown := foot + Vector2(7, -height)
	canvas.draw_polyline(PackedVector2Array([foot, foot + Vector2(3, -height * 0.54), crown]),
		Color("826752"), 5)
	for tip in [Vector2(-27, 11), Vector2(-24, -8), Vector2(-6, -19), Vector2(14, -15), Vector2(27, -4), Vector2(24, 13)]:
		var bend: Vector2 = crown + tip * 0.55 - Vector2(0, 6)
		canvas.draw_polyline(PackedVector2Array([crown, bend, crown + tip]), Color("537956"), 4)

static func draw_deck(canvas: CanvasItem, deck: Dictionary) -> bool:
	var start := Vector2(deck.x, deck.y).round()
	var width: float = deck.w
	match deck.get("route_platform", ""):
		"corner_balcony":
			canvas.draw_set_transform(start)
			_poly(canvas, [Vector2(0, 0), Vector2(width, 0), Vector2(width - 8, 9),
				Vector2(width - 24, 13), Vector2(24, 13), Vector2(8, 9)], "9e7d68")
			_rect(canvas, 0, 0, width, 3, "ebcda4")
			_rect(canvas, 7, -13, width - 14, 2, "c29e83")
			for x in range(8, int(width) - 6, 12):
				_rect(canvas, x, -12, 2, 12, "a58576")
		"metro_walkway":
			canvas.draw_set_transform(start)
			_rect(canvas, 0, 0, width, 12, "27557e")
			_rect(canvas, 0, 0, width, 3, "bfdae0")
			_rect(canvas, 0, -20, width, 3, "4d94bf")
			for x in range(2, int(width) - 2, 19):
				_rect(canvas, x, -18, 2, 18, "4d94bf")
				canvas.draw_line(Vector2(x, -1), Vector2(minf(x + 18, width), -17), Color("3d779e"), 2)
		"canal_loft":
			canvas.draw_set_transform(start)
			_rect(canvas, 0, 0, width, 11, "8f6a46")
			_rect(canvas, 0, 0, width, 3, "dac38d")
			for x in range(8, int(width) - 4, 14):
				_rect(canvas, x, 5, 2, 6, "524743")
			for x in [9.0, width - 11.0]:
				_rect(canvas, x, 11, 3, 14, "725a44")
		"wadi_ledge", "oasis_terrace":
			canvas.draw_set_transform(start)
			var terrace: bool = deck.route_platform == "oasis_terrace"
			var face := "8b7760" if terrace else "77685d"
			var edge := "cab48a" if terrace else "ae9984"
			_poly(canvas, [Vector2(0, 0), Vector2(width, 0), Vector2(width - 8, 12),
				Vector2(width - 21, 18), Vector2(12, 16)], face)
			_rect(canvas, 0, 0, width, 3, edge)
			for x in range(9, int(width) - 16, 28):
				_rect(canvas, x, 5, 20, 2, "5c514d")
				_rect(canvas, x + 8, 10, 11, 2, edge)
		"quay_steps", "temple_gallery":
			canvas.draw_set_transform(start)
			var gallery: bool = deck.route_platform == "temple_gallery"
			var edge := "e6b779" if gallery else "cfab8b"
			_rect(canvas, 0, 0, width, 10, "a4785b" if gallery else "866d63")
			_rect(canvas, 0, 0, width, 3, edge)
			_rect(canvas, 3, 10, width - 6, 4, "69534f")
			_rect(canvas, 7, 14, width - 14, 4, "987568")
			for x in range(10, int(width) - 10, 24):
				_rect(canvas, x, 4, 3, 5, "76574b")
		_:
			return false
	canvas.draw_set_transform(Vector2.ZERO)
	return true

static func _poly(canvas: CanvasItem, points: Array, color: String) -> void:
	canvas.draw_colored_polygon(PackedVector2Array(points), Color(color))

static func _rect(canvas: CanvasItem, x: float, y: float, w: float, h: float, color: String) -> void:
	canvas.draw_rect(Rect2(x, y, w, h), Color(color))
