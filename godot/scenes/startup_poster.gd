extends CanvasLayer
## Runtime opening after the engine's black boot screen.

signal menu_requested
signal preparation_requested

const POSTER := preload("res://art/startup_poster.png")

var _black := ColorRect.new()
var _poster := TextureRect.new()
var _sequence: Tween
var _leaving := false

func _ready() -> void:
	layer = 100
	_black.name = "Black"
	_black.color = Color.BLACK
	add_child(_black)
	_black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_poster.name = "Poster"
	_poster.texture = POSTER
	_poster.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_poster.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_poster.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_poster.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_poster.modulate.a = 0.0
	add_child(_poster)
	_poster.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_sequence = _fade_tween()
	_sequence.tween_interval(0.12)
	_sequence.tween_property(_poster, "modulate:a", 1.0, 0.55)
	# Present the fully opaque poster before preparing the hidden title world.
	_sequence.tween_interval(0.08)
	_sequence.tween_callback(preparation_requested.emit)
	_sequence.tween_interval(1.02)
	_fade_to_menu(0.50, 0.42)

func _input(event: InputEvent) -> void:
	if not (event is InputEventKey or event is InputEventJoypadButton or event is InputEventScreenTouch or event is InputEventMouseButton):
		return
	get_viewport().set_input_as_handled()
	if _leaving or not event.is_pressed() or event.is_echo():
		return
	_leaving = true
	_sequence.kill()
	_sequence = _fade_tween()
	_fade_to_menu(0.14, 0.35)

func _fade_tween() -> Tween:
	return create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func _fade_to_menu(poster_seconds: float, menu_seconds: float) -> void:
	_sequence.tween_property(_poster, "modulate:a", 0.0, poster_seconds)
	_sequence.tween_callback(_reveal_menu)
	_sequence.tween_property(_black, "modulate:a", 0.0, menu_seconds)
	_sequence.tween_callback(queue_free)

func _reveal_menu() -> void:
	_leaving = true
	menu_requested.emit()
