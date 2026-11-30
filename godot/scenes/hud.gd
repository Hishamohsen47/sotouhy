extends CanvasLayer
## Full-resolution text layer: district card, life, coins, room name, key, messages, the minimap,
## the map screen and the controls hint, in English or Masri.
## Arabic uses Baloo Bhaijaan 2 / Lalezar and flips the layout right-to-left, like :root[lang=ar] on the web.

const MapView = preload("res://scenes/map_view.gd")
const Bars = preload("res://scenes/hud_bars.gd")
const Menus = preload("res://scenes/menus.gd")

var root: Control
var title: Label
var sub: Label
var top: Label
var hint: Label
var msg: Label
var map_title: Label
var map_mini: Control
var map_full: Control
var bars: Control
var _card := {}
var _card_t := 0.0
var _msg_t := 0.0
var _msg := ["", ""]
var font_en: Font = preload("res://fonts/ComicNeue-Bold.ttf")
var font_ar: Font = preload("res://fonts/BalooBhaijaan2.ttf")
var font_title_en: Font = preload("res://fonts/Bangers-Regular.ttf")
var font_title_ar: Font = preload("res://fonts/Lalezar-Regular.ttf")

func _ready() -> void:
	root = Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	map_mini = _map(false)
	bars = Bars.new()
	bars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bars)
	bars.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bars.layout_direction = Control.LAYOUT_DIRECTION_LTR
	top = _label(20, 18, 24, true)   # offsets set in _refresh
	hint = _label(15, 500, 24)
	msg = _label(24, 400, 24)
	msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title = _label(54, 180, 60)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub = _label(22, 250, 32)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	map_full = _map(true)
	map_full.visible = false
	map_title = _label(30, 22, 40)
	map_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	map_title.visible = false
	Lang.changed.connect(_refresh)
	_refresh()

func setup(room, nour, main = null) -> void:
	bars.main = main
	for m in [map_mini, map_full]:
		m.room = room
		m.nour = nour

func _map(full: bool) -> Control:
	var m := MapView.new()
	m.full = full
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(m)
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# the map is a picture, not text: keep it the same way round in Arabic
	m.layout_direction = Control.LAYOUT_DIRECTION_LTR
	return m

## a label stretched across the screen (anchors, not position, so it mirrors cleanly in RTL)
func _label(size: int, y: float, margin: float, narrow := false) -> Label:
	var l := Label.new()
	root.add_child(l)
	l.anchor_left = 0.0; l.anchor_right = 1.0
	l.offset_left = margin; l.offset_right = -margin - (230 if narrow else 0)
	l.offset_top = y; l.offset_bottom = y + size * 1.8
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", Color("f3e6c8"))
	l.add_theme_color_override("font_outline_color", Color("1a1222"))
	l.add_theme_constant_override("outline_size", 7)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l

func _process(dt: float) -> void:
	_card_t -= dt
	_msg_t -= dt
	var a := clampf(_card_t, 0.0, 1.0)
	title.modulate.a = a
	sub.modulate.a = a
	msg.modulate.a = clampf(_msg_t * 2, 0.0, 1.0)

## the district intro card (cine.text on the web)
func district_card(D: Dictionary, loop: int, seed_value: int) -> void:
	_card = {D = D, loop = loop, seed = seed_value}
	_card_t = 3.2
	_refresh()

func say(en: String, ar: String, secs: float) -> void:
	_msg = [en, ar]
	_msg_t = secs
	msg.text = Lang.t(en, ar)

func open_map(travel: bool) -> void:
	map_full.travel = travel
	map_full.sel = 0
	if travel:
		var ks: Array = map_full.kiosk_list()
		for i in ks.size():
			if ks[i].get("here", false):
				map_full.sel = i
	_card_t = 0.0
	map_full.visible = true
	map_title.visible = true
	map_mini.visible = false
	_refresh()

func close_map() -> void:
	map_full.visible = false
	map_title.visible = false
	map_mini.visible = true

func _refresh() -> void:
	var ar := Lang.is_ar()
	root.layout_direction = Control.LAYOUT_DIRECTION_RTL if ar else Control.LAYOUT_DIRECTION_LTR
	# the minimap stays top right in both languages, so the stats line keeps clear of it on whichever side it starts
	top.offset_left = 24.0 + (254.0 if ar else 0.0)
	top.offset_right = -24.0 - (0.0 if ar else 254.0)
	for l in [top, hint, msg, sub]:
		l.add_theme_font_override("font", font_ar if ar else font_en)
	for l in [title, map_title]:
		l.add_theme_font_override("font", font_title_ar if ar else font_title_en)
	if not _card.is_empty():
		var D: Dictionary = _card.D
		var night := "" if _card.loop == 0 else Lang.t(" · night %d" % (_card.loop + 1), " · الليلة %d" % (_card.loop + 1))
		title.text = Lang.t(D.name, D.ar)
		sub.text = Lang.t(D.sub, D.get("subA", D.sub)) + night
	msg.text = Lang.t(_msg[0], _msg[1])
	if map_full.travel:
		map_title.text = Lang.t("Travel: ← → pick a kiosk, jump to go", "تنقّل: ← → اختار كشك، ونط عشان تروح")
	else:
		map_title.text = Lang.t("Map", "الخريطة")
	var pad: String = Controls.pad_kind()
	if pad == "sony":
		hint.text = Lang.t("✕ jump · ○ roll · □ hit (hold: heavy) · △ throw · R1 Noor · Create map · Options pause", "✕ نط · ○ دحرجة · □ اضرب (اضغط كتير: تقيلة) · △ ارمي · R1 نور · Create الخريطة · Options استراحة")
	elif pad == "xbox":
		hint.text = Lang.t("A jump · B roll · X hit (hold: heavy) · Y throw · RB Noor · View map · Menu pause", "A نط · B دحرجة · X اضرب (اضغط كتير: تقيلة) · Y ارمي · RB نور · View الخريطة · Menu استراحة")
	else:
		hint.text = Lang.t("Arrows/WASD move · Space jump · Shift roll · J hit (hold: heavy, ↓ in the air: slam) · K throw · Q Noor · Tab map · Esc pause · T: عربي",
			"الأسهم/WASD تمشي · مسافة نط · Shift دحرجة · J اضرب (اضغط كتير: تقيلة، ↓ في الهوا: دبّة) · K ارمي · Q نور · Tab الخريطة · Esc استراحة · T: English")

func update_stats(nour, room_name: Array, has_key: bool) -> void:
	var key_en := " · 🔑 key" if has_key else ""
	var key_ar := " · 🔑 المفتاح" if has_key else ""
	var seed_txt: String = str(_card.get("seed", ""))
	var money: String = Menus.money(nour.coins)
	top.text = Lang.t("%s%s · %s · seed %s" % [money, key_en, room_name[0], seed_txt],
		"%s%s · %s · رقم الليلة %s" % [money, key_ar, room_name[1], seed_txt])

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_IN and root:
		_refresh()
