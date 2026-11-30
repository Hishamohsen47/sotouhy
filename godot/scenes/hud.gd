extends CanvasLayer
## Full-resolution text layer: life, coins, room name and the controls hint, in English or Masri.
## Arabic uses Baloo Bhaijaan 2 and flips the layout right-to-left, like :root[lang=ar] on the web.

var root: Control
var top: Label
var hint: Label
var strip_label: Label
var _strip := ["", "", 0]
var font_en: Font = preload("res://fonts/ComicNeue-Bold.ttf")
var font_ar: Font = preload("res://fonts/BalooBhaijaan2.ttf")
var font_title_en: Font = preload("res://fonts/Bangers-Regular.ttf")
var font_title_ar: Font = preload("res://fonts/Lalezar-Regular.ttf")

func _ready() -> void:
	root = Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	strip_label = _label(30, Vector2(24, 14))
	top = _label(20, Vector2(24, 54))
	hint = _label(16, Vector2(24, 492))
	Lang.changed.connect(_refresh)
	_refresh()

func _label(size: int, pos: Vector2) -> Label:
	var l := Label.new()
	root.add_child(l)
	# stretch across the top with a 24 px margin each side; anchors (not position) mirror cleanly in RTL
	l.anchor_left = 0.0; l.anchor_right = 1.0
	l.offset_left = pos.x; l.offset_right = -pos.x
	l.offset_top = pos.y; l.offset_bottom = pos.y + 40
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", Color("f3e6c8"))
	l.add_theme_color_override("font_outline_color", Color("1a1222"))
	l.add_theme_constant_override("outline_size", 6)
	return l

func set_strip(en: String, ar: String, n: int) -> void:
	_strip = [en, ar, n]
	_refresh()

func _refresh() -> void:
	var ar := Lang.is_ar()
	# with an RTL layout, Godot right-aligns and mirrors the labels by itself
	root.layout_direction = Control.LAYOUT_DIRECTION_RTL if ar else Control.LAYOUT_DIRECTION_LTR
	for l in [top, hint]:
		l.add_theme_font_override("font", font_ar if ar else font_en)
	strip_label.add_theme_font_override("font", font_title_ar if ar else font_title_en)
	strip_label.text = Lang.t("%s · %d rooms" % [_strip[0], _strip[2]], "%s · %d أوض" % [_strip[1], _strip[2]])
	var pad: String = Controls.pad_kind()
	if pad == "sony":
		hint.text = Lang.t("✕ jump · ○ roll · R1 next strip · △ restart · Create: عربي", "✕ نط · ○ دحرجة · R1 اللي بعده · △ من الأول · Create: English")
	elif pad == "xbox":
		hint.text = Lang.t("A jump · B roll · RB next strip · Y restart · View: عربي", "A نط · B دحرجة · RB اللي بعده · Y من الأول · View: English")
	else:
		hint.text = Lang.t("Arrows/WASD move · Space jump · Shift roll · N next strip · R restart · T: عربي", "الأسهم/WASD تمشي · مسافة نط · Shift دحرجة · N اللي بعده · R من الأول · T: English")

func update_stats(nour, room_name: Array) -> void:
	top.text = Lang.t("Life %d/%d · Coins %d · %s" % [nour.hp, nour.max_hp, nour.coins, room_name[0]],
		"الصحة %d/%d · فلوس %d · %s" % [nour.hp, nour.max_hp, nour.coins, room_name[1]])

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_IN and root:
		_refresh()
