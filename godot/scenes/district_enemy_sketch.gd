extends Control
## Field sketches only advance while they are visible on the notebook page.

const DistrictCast := preload("res://scripts/district_afareet.gd")

var style := 0
var _age := 0.0
var _redraw_in := 0.0
var _scroll: ScrollContainer
var _interval := 1.0 / 12.0

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	clip_contents = true
	var node := get_parent()
	while node != null and not node is ScrollContainer:
		node = node.get_parent()
	_scroll = node as ScrollContainer
	var profile := get_node_or_null("/root/Save")
	var settings: Dictionary = profile.settings if profile != null else {}
	if settings.get("light", false):
		_interval = 1.0 / 8.0
	set_process(not settings.get("flash", false))

func _process(delta: float) -> void:
	if not is_visible_in_tree() or (_scroll != null and not get_global_rect().intersects(_scroll.get_global_rect())):
		return
	_age += delta
	_redraw_in -= delta
	if _redraw_in <= 0.0:
		_redraw_in = _interval
		queue_redraw()

func _draw() -> void:
	DistrictCast.draw_sketch(self, style, _age if is_processing() else -1.0)
