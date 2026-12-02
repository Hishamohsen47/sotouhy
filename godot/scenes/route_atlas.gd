extends Control
## Schematic positions separate the national routes from Greater Cairo's door choices.
var main: Node
const PAPER := Color("21182e")
const LINE := Color("796689")
const WATER := Color("4c99a8")
const GOLD := Color("f3bb76")
const GREEN := Color("90ddad")

func _ready() -> void:
	custom_minimum_size = Vector2(620, 245)
	mouse_filter = MOUSE_FILTER_IGNORE
	layout_direction = LAYOUT_DIRECTION_LTR
	resized.connect(queue_redraw)

func _draw() -> void:
	if main == null:
		return
	var zoom := minf(size.x / 620.0, 1.35)
	draw_set_transform(Vector2((size.x - 620 * zoom) * 0.5, 0), 0, Vector2(zoom, 1))
	draw_style_box(_panel(), Rect2(0, 0, 302, 238))
	draw_style_box(_panel(), Rect2(315, 0, 305, 238))
	_caption(Vector2(16, 24), Lang.t("Egypt", "مصر"), GOLD, 19)
	_caption(Vector2(331, 24), Lang.t("Greater Cairo", "القاهرة الكبرى"), GOLD, 19)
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
	_pin(coast, Lang.t("Alexandria", "الإسكندرية"), "11", Vector2(-24, -10))
	_pin(cairo, Lang.t("Cairo", "القاهرة"), "", Vector2(-23, -11))
	_pin(ridge, Lang.t("South Sinai", "جنوب سينا"), "12", Vector2(-52, 22))
	_pin(upriver, Lang.t("Aswan", "أسوان"), "13", Vector2(15, 7))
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
	_pin(downtown, Lang.t("Downtown", "وسط البلد"), "", Vector2(9, -4))
	_pin(october, Lang.t("6th October", "٦ أكتوبر"), "11", Vector2(-16, 23))
	_pin(fifth, Lang.t("Fifth Settlement", "التجمع الخامس"), "12", Vector2(-84, 24))
	_pin(giza, Lang.t("Giza", "الجيزة"), "3", Vector2(-18, -9))
	_pin(tower, Lang.t("Last Call", "اخر ندا"), "signal", Vector2(-59, 16))
	_pin(helwan, Lang.t("Helwan", "حلوان"), "13", Vector2(10, 6))
	_pin(shobak, Lang.t("El-Shobak", "الشوبك"), "13", Vector2(-66, 15))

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
