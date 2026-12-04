extends Control
## Schematic positions separate the national routes from Greater Cairo's door choices.
var main: Node
const PAPER := Color("21182e")
const LINE := Color("796689")
const WATER := Color("4c99a8")
const GOLD := Color("f3bb76")
const GREEN := Color("90ddad")
const MAP_WIDTH := 620.0
const PANEL_WIDTH := 305.0
const PANEL_HEIGHT := 238.0
const PANEL_GAP := 13.0
const CAIRO_LEFT := 315.0
const LIMESTONE := Color("c9a88b")
const BRIDGE := Color("78b4d5")
const SANDSTONE := Color("d6a471")

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	layout_direction = LAYOUT_DIRECTION_LTR
	resized.connect(_resize_atlas)
	_resize_atlas()

func _resize_atlas() -> void:
	custom_minimum_size.y = 2 * PANEL_HEIGHT + PANEL_GAP + 7 if size.x < MAP_WIDTH else PANEL_HEIGHT + 7
	queue_redraw()

func _draw() -> void:
	if main == null or size.x <= 0.0:
		return
	var stacked := size.x < MAP_WIDTH
	var width := PANEL_WIDTH if stacked else MAP_WIDTH
	var zoom := minf(size.x / width, 1.0 if stacked else 1.35)
	var left := (size.x - width * zoom) * 0.5
	draw_set_transform(Vector2(left, 0), 0, Vector2(zoom, 1))
	_draw_egypt()
	if stacked:
		draw_set_transform(Vector2(left - CAIRO_LEFT * zoom, PANEL_HEIGHT + PANEL_GAP), 0, Vector2(zoom, 1))
	_draw_cairo()

func _draw_egypt() -> void:
	draw_style_box(_panel(), Rect2(0, 0, CAIRO_LEFT - PANEL_GAP, PANEL_HEIGHT))
	_caption(Vector2(16, 24), Lang.t("Egypt", "مصر"), GOLD, 19)
	var cairo := Vector2(128, 112)
	var coast := Vector2(54, 60)
	var ridge := Vector2(244, 125)
	var upriver := Vector2(152, 197)
	draw_polyline(PackedVector2Array([Vector2(129, 47), cairo, Vector2(137, 153), upriver, Vector2(160, 230)]), WATER, 5, true)
	draw_line(Vector2(207, 39), Vector2(207, 124), WATER, 2, true)
	draw_line(Vector2(20, 51), Vector2(203, 51), Color(WATER, 0.45), 2, true)
	_route(cairo, coast, Vector2(82, 84), "11")
	_route(cairo, ridge, Vector2(206, 102), "12")
	_route(cairo, upriver, Vector2(110, 154), "13")
	_sinai(Vector2(225, 83))
	draw_line(Vector2(244, 110), ridge, LINE, 1, true)
	_aswan(Vector2(169, 151))
	draw_line(Vector2(178, 179), upriver, LINE, 1, true)
	_pin(coast, Lang.t("Alexandria", "الإسكندرية"), "11", Vector2(-24, -10))
	_pin(cairo, Lang.t("Cairo", "القاهرة"), "", Vector2(-23, -11))
	_pin(ridge, Lang.t("South Sinai", "جنوب سينا"), "12", Vector2(-52, 22))
	_pin(upriver, Lang.t("Aswan", "أسوان"), "13", Vector2(15, 7))

func _draw_cairo() -> void:
	draw_style_box(_panel(), Rect2(CAIRO_LEFT, 0, PANEL_WIDTH, PANEL_HEIGHT))
	_caption(Vector2(331, 24), Lang.t("Greater Cairo", "القاهرة الكبرى"), GOLD, 19)
	var downtown := Vector2(485, 65)
	var october := Vector2(349, 110)
	var fifth := Vector2(564, 111)
	var giza := Vector2(425, 101)
	var tower := Vector2(414, 155)
	var helwan := Vector2(515, 162)
	var shobak := Vector2(429, 199)
	draw_polyline(PackedVector2Array([Vector2(449, 39), Vector2(460, 112), Vector2(475, 155), Vector2(467, 225)]), WATER, 5, true)
	for target in [october, fifth, giza, tower, helwan, shobak]:
		draw_line(downtown, target, Color(LINE, 0.62), 2, true)
	_downtown(Vector2(469, 29))
	draw_line(Vector2(485, 54), downtown, LINE, 1, true)
	_helwan(Vector2(546, 183))
	_stroke(helwan, [Vector2.ZERO, Vector2(4, 21), Vector2(28, 41)], LINE, 1)
	_shobak(Vector2(381, 175))
	draw_line(Vector2(414, 192), shobak, LINE, 1, true)
	_pin(downtown, Lang.t("Downtown", "وسط البلد"), "", Vector2(9, -4))
	_pin(october, Lang.t("6th October", "٦ أكتوبر"), "11", Vector2(-16, 23))
	_pin(fifth, Lang.t("Fifth Settlement", "التجمع الخامس"), "12", Vector2(-92, 24))
	_pin(giza, Lang.t("Giza", "الجيزة"), "3", Vector2(-18, -9))
	_pin(tower, Lang.t("Last Call", "اخر ندا"), "signal", Vector2(-59, 16))
	_pin(helwan, Lang.t("Helwan", "حلوان"), "13", Vector2(10, 6))
	_pin(shobak, Lang.t("El-Shobak", "الشوبك"), "13", Vector2(-66, 15))

func _downtown(at: Vector2) -> void:
	var front := [Vector2(0, 4), Vector2(12, 0), Vector2(20, 0), Vector2(27, 2), Vector2(31, 6),
		Vector2(31, 22), Vector2(22, 25), Vector2(12, 25), Vector2(0, 21)]
	draw_colored_polygon(_points(at, front), LIMESTONE.darkened(0.43))
	_stroke(at, front + [front[0]], LIMESTONE)
	for y in [8, 15]:
		draw_rect(Rect2(at + Vector2(12, y - 3), Vector2(3, 4)), PAPER)
		draw_rect(Rect2(at + Vector2(19, y - 3), Vector2(3, 4)), PAPER)
		_stroke(at + Vector2(0, y), [Vector2(2, 1), Vector2(12, 3), Vector2(22, 3), Vector2(28, 1)], LIMESTONE)

func _helwan(at: Vector2) -> void:
	_stroke(at, [Vector2(0, 21), Vector2(9, 11), Vector2(36, 11), Vector2(46, 21)], BRIDGE, 2)
	draw_rect(Rect2(at + Vector2(9, 2), Vector2(27, 9)), BRIDGE.darkened(0.49))
	draw_rect(Rect2(at + Vector2(9, 2), Vector2(27, 9)), BRIDGE, false, 1.5)
	for x in [15, 22, 29]:
		draw_line(at + Vector2(x, 3), at + Vector2(x, 10), BRIDGE, 1, true)
	for x in [12, 33]:
		draw_line(at + Vector2(x, 12), at + Vector2(x, 23), BRIDGE, 1.5, true)

func _shobak(at: Vector2) -> void:
	var pipe := Color("a4beb1")
	_stroke(at, [Vector2(0, 8), Vector2(5, 3), Vector2(11, 3), Vector2(13, 10)], pipe, 2)
	_stroke(at, [Vector2(21, 11), Vector2(25, 2), Vector2(30, 2), Vector2(33, 5)], pipe, 2)
	draw_rect(Rect2(at + Vector2(9, 10), Vector2(15, 11)), Color("947676"))
	draw_circle(at + Vector2(15, 15), 4, LIMESTONE, true, -1, true)
	draw_circle(at + Vector2(15, 15), 2, PAPER)
	draw_line(at + Vector2(3, 22), at + Vector2(30, 22), LIMESTONE, 2, true)

func _sinai(at: Vector2) -> void:
	var far_ridge := [Vector2(1, 20), Vector2(13, 3), Vector2(21, 11), Vector2(28, 0), Vector2(42, 20)]
	var near_ridge := [Vector2(0, 25), Vector2(9, 17), Vector2(17, 20), Vector2(28, 12), Vector2(43, 25)]
	draw_colored_polygon(_points(at, far_ridge), Color("594153"))
	_stroke(at, far_ridge, Color("a48095"))
	draw_colored_polygon(_points(at, near_ridge), Color("75505d"))
	_stroke(at, near_ridge, Color("d4a298"))

func _aswan(at: Vector2) -> void:
	draw_rect(Rect2(at + Vector2(1, 0), Vector2(33, 5)), SANDSTONE)
	for x in [4, 15, 26]:
		draw_rect(Rect2(at + Vector2(x, 7), Vector2(5, 17)), SANDSTONE.darkened(0.29))
		draw_rect(Rect2(at + Vector2(x - 1, 5), Vector2(7, 3)), SANDSTONE.lightened(0.12))
		draw_rect(Rect2(at + Vector2(x - 1, 22), Vector2(7, 3)), SANDSTONE)
	draw_rect(Rect2(at + Vector2(0, 25), Vector2(35, 3)), SANDSTONE.darkened(0.18))

func _points(at: Vector2, local: Array) -> PackedVector2Array:
	var points := PackedVector2Array()
	for point: Vector2 in local:
		points.append(at + point)
	return points

func _stroke(at: Vector2, local: Array, tint: Color, width := 1.5) -> void:
	draw_polyline(_points(at, local), tint, width, true)

func _panel() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = PAPER
	style.border_color = LINE.darkened(0.37)
	style.set_border_width_all(1)
	style.set_corner_radius_all(9)
	return style

func _route(base: Vector2, dest: Vector2, bend: Vector2, key: String) -> void:
	draw_polyline(PackedVector2Array([base, bend, dest]), _route_color(key), 2, true)

func _route_color(key: String) -> Color:
	if key.is_empty():
		return GOLD
	var entry: Dictionary = main.journal_entry(key)
	if not entry.get("cards", []).is_empty():
		return GREEN
	return LINE if entry.is_empty() else GOLD

func _pin(at: Vector2, name_text: String, key: String, offset: Vector2) -> void:
	var tint := _route_color(key)
	draw_circle(at, 6, PAPER)
	draw_arc(at, 5, 0, TAU, 20, tint, 2, true)
	_caption(at + offset, name_text, Color("eee2d9"), 15)

func _caption(at: Vector2, caption: String, tint: Color, font_size: int) -> void:
	var shaped := TextLine.new()
	shaped.add_string(caption, get_theme_default_font(), font_size)
	shaped.draw(get_canvas_item(), at - Vector2(0, shaped.get_line_ascent()), tint)
