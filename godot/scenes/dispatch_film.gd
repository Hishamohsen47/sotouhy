extends CanvasLayer
## Native exports play recorded clips. The web draws the same animated sequences live.
signal finished

const LENGTH := 4.3
const SIZE := Vector2(960, 540)
const KNOCKS := [1.08, 1.66, 2.24]
const SIGNALS := [1.34, 1.80, 2.26]
const CLIPS := ["res://art/cutscenes/below-the-radio-room.ogv", "res://art/cutscenes/first-signal.ogv"]
var chapter := 0
var elapsed := 0.0
var _film := Control.new()
var _video: VideoStreamPlayer
var _finished := false

func _ready() -> void:
	layer = 115
	add_child(_film)
	_film.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_film.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_film.draw.connect(_paint)
	if not OS.has_feature("web"):
		_start_video()
	var skip := Label.new()
	skip.text = Lang.t("Press any button to skip", "دوس أي زرار عشان تتخطّى")
	skip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	skip.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	skip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_film.add_child(skip)
	skip.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	skip.offset_top = -35
	skip.offset_bottom = -8
	skip.add_theme_color_override("font_color", Color("cab79c"))
	skip.add_theme_font_size_override("font_size", 15)

func _start_video() -> void:
	var path: String = CLIPS[chapter]
	if not ResourceLoader.exists(path):
		return
	var stream := load(path) as VideoStream
	if not stream:
		return
	_video = VideoStreamPlayer.new()
	_video.expand = true
	_video.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_video.stream = stream
	_video.finished.connect(_complete)
	_film.add_child(_video)
	_film.resized.connect(_fit_video)
	_fit_video()
	_video.play()

func _fit_video() -> void:
	var factor := minf(_film.size.x / SIZE.x, _film.size.y / SIZE.y)
	_video.size = SIZE * factor
	_video.position = (_film.size - _video.size) * 0.5

func _input(event: InputEvent) -> void:
	if not (event is InputEventKey or event is InputEventMouseButton or event is InputEventScreenTouch or event is InputEventJoypadButton):
		return
	get_viewport().set_input_as_handled()
	if elapsed > 0.25 and event.is_pressed() and not event.is_echo():
		_complete()

func _process(delta: float) -> void:
	var previous := elapsed
	elapsed += delta
	for cue in KNOCKS if chapter == 0 else SIGNALS:
		if previous < cue and elapsed >= cue:
			Audio.sfx("crate" if chapter == 0 else "blip", 0.28, 0.0)
	if is_instance_valid(_video):
		if elapsed > LENGTH + 2:
			_complete()
		return
	if elapsed >= LENGTH:
		_complete()
	else:
		_film.queue_redraw()

func _complete() -> void:
	if _finished:
		return
	_finished = true
	queue_free()
	finished.emit()

func _paint() -> void:
	_film.draw_rect(Rect2(Vector2.ZERO, _film.size), Color.BLACK)
	if is_instance_valid(_video):
		return
	var scale_factor := minf(_film.size.x / SIZE.x, _film.size.y / SIZE.y)
	_film.draw_set_transform((_film.size - SIZE * scale_factor) * 0.5, 0.0, Vector2.ONE * scale_factor)
	if chapter == 0:
		_basement()
	else:
		_rooftop()
	_film.draw_rect(Rect2(0, 0, 960, 38), Color.BLACK)
	_film.draw_rect(Rect2(0, 502, 960, 38), Color.BLACK)
	var fade := minf(smoothstep(0.0, 0.44, elapsed), 1.0 - smoothstep(LENGTH - 0.55, LENGTH, elapsed))
	_film.draw_rect(Rect2(Vector2.ZERO, SIZE), Color(0, 0, 0, 1.0 - fade))

func _basement() -> void:
	_film.draw_rect(Rect2(0, 0, 960, 540), Color("14152a"))
	var pan := smoothstep(0.0, 3.85, elapsed) * 58.0
	for row in 8:
		for col in 14:
			var p := Vector2(col * 86 - 140 + (row % 2) * 43 - pan, row * 55 - 20)
			_film.draw_rect(Rect2(p, Vector2(84, 53)), Color("252536").lightened(posmod(col + row * 3, 5) * 0.026))
	var doorway := 573.0 - pan
	_film.draw_rect(Rect2(doorway - 118, 83, 236, 356), Color("362b34"))
	_film.draw_rect(Rect2(doorway - 100, 101, 200, 330), Color("100f1a"))
	var knock := 0.0
	for beat in KNOCKS:
		knock += maxf(0, 1.0 - absf(elapsed - beat) * 10)
	var hand_x := doorway - 72.0 - knock * 23.0
	_film.draw_colored_polygon(PackedVector2Array([Vector2(doorway + 40, 347), Vector2(doorway + 10, 255), Vector2(doorway - 8, 238), Vector2(hand_x, 213), Vector2(hand_x + 6, 202), Vector2(doorway + 66, 239), Vector2(doorway + 90, 347)]), Color("a27775"))
	_film.draw_circle(Vector2(doorway + 43, 230), 23, Color("332235"))
	_film.draw_arc(Vector2(hand_x - 5, 210), 16 + 18 * knock, 2.0, 4.1, 16, Color(0.91, 0.73, 0.46, knock), 2.0, true)
	_film.draw_rect(Rect2(0, 384, 960, 156), Color("252c42"))
	for i in 17:
		var x := fposmod(i * 113.0 - elapsed * 28.0, 1040.0) - 40.0
		var y := 392.0 + (i * 19) % 105
		_film.draw_line(Vector2(x, y), Vector2(x + 38 + (i % 4) * 23, y), Color("39405b"), 2.0)

func _rooftop() -> void:
	_film.draw_rect(Rect2(0, 0, 960, 540), Color("292c50"))
	_film.draw_circle(Vector2(757, 120), 32, Color("debd94"))
	for col in 16:
		var x := col * 70 - 28.0 - elapsed * 5.0
		var top := 275.0 - (col * 43) % 130
		_film.draw_rect(Rect2(x, top, 61, 540 - top), Color("363147"))
		for floor_i in 4:
			if (col + floor_i) % 3 != 0:
				_film.draw_rect(Rect2(x + 24, top + 28 + floor_i * 25, 8, 10), Color("bf8d68"))
	_film.draw_rect(Rect2(0, 420, 960, 120), Color("252134"))
	var mast := Vector2(620, 197)
	for side in [-1, 1]:
		_film.draw_line(mast, Vector2(mast.x + side * 52, 422), Color("776477"), 9.0)
	for step in 5:
		var y := 237.0 + step * 44
		var spread := 12.0 + step * 9
		_film.draw_line(Vector2(mast.x - spread, y), Vector2(mast.x + spread, y), Color("675367"), 5.0)
	_film.draw_rect(Rect2(288, 362, 124, 64), Color("62475b"))
	_film.draw_rect(Rect2(303, 370, 91, 39), Color("352637"))
	_film.draw_circle(Vector2(375, 388), 6, Color("e9b56c"))
	_film.draw_line(Vector2(333, 362), Vector2(350, 318), Color("ab7e71"), 4.0)
	var rise := maxf(0, elapsed - 0.7)
	for pulse in 3:
		var phase := fposmod(rise + pulse * 0.36, 1.08) / 1.08
		_film.draw_arc(mast, 24.0 + phase * 108.0, PI * 1.1, PI * 1.9, 32, Color(0.96, 0.71, 0.43, (1.0 - phase) * minf(rise, 1.0)), 3.0, true)
