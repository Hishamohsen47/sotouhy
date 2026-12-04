extends RefCounted
## Palette and construction details for the playable edges. Dimensions stay in
## the existing tile/deck renderer so the art and collisions share their outline.
const TRIM := [
	"b88775", "c49a72", "87b7ab", "d0a181", "90a17b", "ac776a", "b7966d",
	"ad8f65", "d4aa71", "88aec0", "c38965", "b0bec1", "c69d7b", "c6947d", "b39aaa",
]
const FACES := [
	"69505c", "6e524d", "49696c", "876054", "596747", "67484c", "76583d",
	"68563f", "695444", "4b5e70", "60504b", "56646a", "76554d", "7a5455", "624e66",
]

static func top(canvas: CanvasItem, p: Vector2, profile: int, key: int) -> void:
	var edge := Color(TRIM[profile])
	var shadow := Color("231c25", 0.22)
	_rect(canvas, p, 30, 2, Color(edge, 0.66))
	match profile:
		0: # patched downtown concrete
			if key % 3 == 0:
				_rect(canvas, p + Vector2(4, 7), 18, 7, Color("dbc2a4", 0.19))
				_rect(canvas, p + Vector2(4, 14), 18, 2, shadow)
		1: # alternating dressed stone at the alley edge
			_rect(canvas, p + Vector2(0, 2), 30, 8, Color(edge.darkened(0.4) if key % 2 == 0 else edge, 0.38))
			_rect(canvas, p + Vector2(0, 10), 30, 2, shadow)
		2: # painted canal rail and pale enamel plates
			_rect(canvas, p + Vector2(1, 6), 28, 7, Color("56847d", 0.50))
			_rect(canvas, p + Vector2(4, 7), 4, 4, Color(edge, 0.6))
			_rect(canvas, p + Vector2(22, 7), 4, 4, Color(edge, 0.6))
		3: # broad limestone cap blocks
			_rect(canvas, p + Vector2(1, 2), 28, 6, Color(edge, 0.38))
			_rect(canvas, p + Vector2(1, 8), 28, 3, shadow)
		4: # glazed garden curb with restrained green inlays
			_rect(canvas, p + Vector2(1, 3), 28, 8, Color("68664b", 0.65))
			for x in [3, 13, 23]:
				_rect(canvas, p + Vector2(x, 5), 5, 4, Color(edge, 0.55))
		5: # steel angle plates and bolts
			_rect(canvas, p + Vector2(0, 3), 30, 7, Color("535462", 0.64))
			_rect(canvas, p + Vector2(3, 5), 3, 3, Color(edge, 0.75))
			_rect(canvas, p + Vector2(24, 5), 3, 3, Color(edge, 0.75))
		6: # rough mud-brick courses along the canal
			_rect(canvas, p + Vector2(0, 6), 30, 2, shadow)
			_rect(canvas, p + Vector2(3 + key % 8, 9), 12, 3, Color(edge, 0.39))
		7: # weathered loft boards
			_rect(canvas, p + Vector2(0, 3), 30, 7, Color("7b5c47", 0.6))
			_rect(canvas, p + Vector2(3, 7), 21, 1, Color(edge, 0.52))
			if key % 2 == 0:
				_rect(canvas, p + Vector2(3, 3), 2, 2, Color(edge, 0.64))
		8: # scaffold toe boards with painted end tabs
			_rect(canvas, p + Vector2(0, 4), 30, 8, Color("413c49", 0.60))
			_rect(canvas, p + Vector2(2, 7), 6, 3, Color(edge, 0.72))
			_rect(canvas, p + Vector2(18, 7), 6, 3, Color(edge, 0.72))
		9: # modular glass-and-concrete glazing channels
			_rect(canvas, p + Vector2(1, 3), 28, 8, Color("55778b", 0.46))
			_rect(canvas, p + Vector2(5, 5), 18, 2, Color(edge, 0.63))
		10: # irregular workshop wear on painted floor edges
			_rect(canvas, p + Vector2(0, 5), 30, 3, Color(edge, 0.45))
			if key % 2 == 0:
				_rect(canvas, p + Vector2(7, 8), 19, 2, shadow)
		11: # salt and tide lines
			_rect(canvas, p + Vector2(0, 5), 30, 3, Color("e2d5bb", 0.34))
			_rect(canvas, p + Vector2(8 + key % 9, 11), 8, 2, Color("54877d", 0.4))
		12: # broken rock strata
			_rect(canvas, p + Vector2(0, 5 + key % 3), 30, 2, Color(edge, 0.36))
			_rect(canvas, p + Vector2(3 + key % 4, 12), 18, 3, shadow)
		13: # granite with pale mineral flecks
			_rect(canvas, p + Vector2(2, 4), 26, 2, Color(edge, 0.52))
			for x in [7, 18, 24]:
				_rect(canvas, p + Vector2(x, 8 + (x + key) % 7), 2, 2, Color("e5bdaa", 0.31))
		14: # painted mast tread
			_rect(canvas, p + Vector2(2, 5), 6, 3, Color(edge, 0.65))
			_rect(canvas, p + Vector2(22, 5), 6, 3, Color(edge, 0.65))

static func ledge(canvas: CanvasItem, p: Vector2, profile: int, column: int, shaft: bool) -> void:
	var edge := Color(TRIM[profile])
	var face := Color(FACES[profile])
	_rect(canvas, p, 30, 8, face)
	_rect(canvas, p, 30, 2, edge)
	if shaft or profile in [5, 8, 10, 14]:
		for x in [4, 16]:
			_rect(canvas, p + Vector2(x, 4), 7, 2, face.darkened(0.45))
	elif profile in [1, 3, 6, 11, 12, 13]:
		_rect(canvas, p + Vector2(7 + column % 3 * 7, 3), 2, 5, face.darkened(0.32))
	else:
		_rect(canvas, p + Vector2(2, 4), 25, 1, face.lightened(0.18))
	if column % 2 == 0:
		_rect(canvas, p + Vector2(12, 8), 4, 7, Color(face.darkened(0.36), 0.64))

static func regional_deck(canvas: CanvasItem, deck: Dictionary, region: String) -> bool:
	var kind: String = deck.get("route_platform", "")
	if kind not in ["stone", "dock", "rig", "ferry"]:
		return false
	var p := Vector2(deck.x, deck.y)
	var width: float = deck.w
	match region:
		"harbour":
			var pier := kind == "stone"
			_rect(canvas, p, width, 15.0, Color("686e71") if pier else Color("625353"))
			_rect(canvas, p, width, 3.0, Color("bcbbac") if pier else Color("b7a28c"))
			_rect(canvas, p + Vector2(0, 11), width, 2.0, Color("96a69c"))
			for x in range(9, int(width) - 10, 31 if pier else 15):
				_rect(canvas, p + Vector2(x, 4), 2, 8, Color("454550") if pier else Color("493b41"))
				if pier:
					_rect(canvas, p + Vector2(x + 3, 7), 8, 2, Color("b7bdaa", 0.48))
			if not pier:
				for x in [5.0, width - 9.0]:
					_rect(canvas, p + Vector2(x, -11), 4, 13, Color("adbbb5"))
					canvas.draw_arc(p + Vector2(x + 2, -7), 4, 0, TAU, 8, Color("524e4e"), 2, true)
		"ridge":
			var shelf := kind == "stone"
			_rect(canvas, p, width, 16, Color("886650") if shelf else Color("715348"))
			_rect(canvas, p, width, 3, Color("c39a72"))
			for x in range(5, int(width) - 12, 24):
				var geology := 7.0 + float(posmod(x, 5))
				canvas.draw_line(p + Vector2(x, geology), p + Vector2(minf(x + 17, width), geology - 2.0), Color("5c4541"), 2.0)
			if not shelf:
				for x in [6.0, width - 8.0]:
					_rect(canvas, p + Vector2(x, -19), 2, 20, Color("ddb98c"))
		"islands":
			if kind == "ferry":
				var hull := PackedVector2Array([p, p + Vector2(width, 0), p + Vector2(width - 17, 13), p + Vector2(17, 13)])
				canvas.draw_colored_polygon(hull, Color("675154"))
				_rect(canvas, p, width, 3, Color("ccae83"))
				_rect(canvas, p + Vector2(18, 8), width - 36, 3, Color("8daeab"))
				canvas.draw_line(p + Vector2(33, 5), p + Vector2(33, -44), Color("c1a57f"), 3)
				canvas.draw_colored_polygon(PackedVector2Array([p + Vector2(37, -44), p + Vector2(37, -5), p + Vector2(minf(width - 8, 103), -5)]), Color("ded0ac"))
				return true
			_rect(canvas, p, width, 16, Color("835f63"))
			_rect(canvas, p, width, 3, Color("c69a91"))
			_rect(canvas, p + Vector2(0, 13), width, 2, Color("684850"))
			for x in range(6, int(width) - 10, 22):
				_rect(canvas, p + Vector2(x, 4), 2, 9, Color("61464d"))
				_rect(canvas, p + Vector2(x + 8, 8), 3, 2, Color("ca9b91"))
		_:
			return false
	return true

static func _rect(canvas: CanvasItem, p: Vector2, w: float, h: float, color: Color) -> void:
	canvas.draw_rect(Rect2(p, Vector2(w, h)), color)
