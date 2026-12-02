extends CanvasLayer
## Full-resolution text layer: district card, life, coins, room name, key, messages, the minimap,
## the map screen and the controls hint, in English or Masri.
## Arabic uses Baloo Bhaijaan 2 / Lalezar and flips the layout right-to-left, like :root[lang=ar] on the web.

const MapView = preload("res://scenes/map_view.gd")
const Bars = preload("res://scenes/hud_bars.gd")
const Menus = preload("res://scenes/menus.gd")
const Cine = preload("res://scenes/cine.gd")
const TouchPad = preload("res://scenes/touch_pad.gd")

var root: Control
var card_plate: Control
var title: Label
var title2: Label   # the name in the other language, in orange (cine.text.b on the web)
var sub: Label
var warn: Label     # a district warning line (D.warn)
var cine: Control
var pad: Node2D     # on-screen buttons on touch screens
var top: Label
var delivery: Label
var hint: Label
var msg: Label
var ach: Label   # the achievement pop-up (Godot only)
var _ach_t := 0.0
var _ach_txt := ["", ""]
var map_title: Label
var map_guide: Label
var door_action: Label
var map_mini: Control
var map_full: Control
var bars: Control
var _card := {}
var _card_t := 0.0     # seconds since the card appeared
var _card_len := 0.0   # how long it stays
var _seed := ""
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
	cine = Cine.new()
	root.add_child(cine)
	cine.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cine.layout_direction = Control.LAYOUT_DIRECTION_LTR
	map_mini = _map(false)
	bars = Bars.new()
	bars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bars)
	bars.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bars.layout_direction = Control.LAYOUT_DIRECTION_LTR
	top = _label(20, 18, 24, true)   # offsets set in _refresh
	delivery = _label(18, 135, 24)
	delivery.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	delivery.add_theme_color_override("font_color", Color("ffcf6e"))
	delivery.visible = false
	door_action = _label(18, 157, 24)
	door_action.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	door_action.add_theme_color_override("font_color", Color("ffcf6e"))
	door_action.hide()
	hint = _label(15, 500, 24)
	msg = _label(24, 400, 24)
	msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ach = _label(20, 96, 30)
	ach.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ach.add_theme_color_override("font_color", Color("ffd36b"))
	ach.modulate.a = 0.0
	card_plate = Control.new()
	card_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(card_plate)
	card_plate.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	card_plate.draw.connect(_draw_card_plate)
	card_plate.hide()
	title = _label(56, 168, 60)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title2 = _label(34, 240, 60)
	title2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title2.add_theme_color_override("font_color", Color("f2a541"))
	sub = _label(18, 292, 32)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	warn = _label(18, 322, 48)
	warn.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	warn.add_theme_color_override("font_color", Color("ffcf8a"))
	map_full = _map(true)
	map_mini.waypoint_source = map_full
	map_full.visible = false
	map_title = _label(30, 22, 40)
	map_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	map_title.visible = false
	map_guide = _label(18, 420, 40)
	map_guide.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	map_guide.add_theme_color_override("font_color", Color("e9d7b6"))
	map_guide.hide()
	var iris: ColorRect = cine.make_iris()
	root.add_child(iris)
	iris.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pad = TouchPad.new()
	add_child(pad)
	Lang.changed.connect(_refresh)
	Controls.keys_changed.connect(_refresh)
	_refresh()

func setup(room, nour, main = null) -> void:
	bars.main = main
	cine.main = main
	pad.main = main
	cine.nour = nour
	if main:
		cine.cam = main.cam
		map_full.namer = main.room_label
	cine.map = map_full
	for m in [map_mini, map_full]:
		m.room = room
		m.nour = nour
		if main:
			m.delivery_door = main.first_delivery_door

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
	_card_t += dt
	_msg_t -= dt
	var main = bars.main
	delivery.visible = main != null and main.state == "play" and not main.map_open \
		and _card_t >= _card_len and not main.first_delivery_door().is_empty()
	var relay_near: bool = main != null and not main.near_tower_relay().is_empty()
	var near_door: Dictionary = main.near_delivery_door() if main != null else {}
	door_action.visible = main != null and _card_t >= _card_len and (relay_near or not near_door.is_empty())
	if door_action.visible:
		var down := Controls.key_name("move_down")
		door_action.text = Lang.t("Press %s to tune relay" % down, "دوس %s عشان تظبّط المحطة" % down) if relay_near \
			else Lang.t("%s · Press %s" % [main.door_preview(near_door), down],
				"%s · دوس %s" % [main.door_preview(near_door), down])
	# fade in fast, hold, fade out (the web's clamp(min(t*1.6, len - t), 0, 1)), drifting up into place
	var a := clampf(minf(_card_t * 1.6, _card_len - _card_t), 0.0, 1.0)
	card_plate.visible = a > 0.0
	card_plate.modulate.a = a
	for l in [title, title2, sub, warn]:
		l.modulate.a = a
	title.offset_top = 168 - (1 - a) * 10
	title.offset_bottom = title.offset_top + 56 * 1.8
	msg.modulate.a = clampf(_msg_t * 2, 0.0, 1.0)
	var bs = bars.main.combat.boss if bars.main else null
	msg.offset_top = 360.0 if bs != null and not bs.dead else 400.0   # out of the boss bar's way
	msg.offset_bottom = msg.offset_top + 24 * 1.8
	_ach_t -= dt
	ach.modulate.a = clampf(minf(_ach_t * 2, (3.5 - _ach_t) * 4), 0.0, 1.0)

func _draw_card_plate() -> void:
	var inset := (card_plate.size.x - minf(card_plate.size.x - 48.0, 760.0)) / 2.0
	var height := 229.0 if not _card.get("d", [""])[0].is_empty() else 202.0
	var panel := Rect2(inset, 143, card_plate.size.x - inset * 2, height)
	var accent := Color(_card.get("accent", "#ffd36b"))
	card_plate.draw_rect(Rect2(panel.position + Vector2(0, 6), panel.size), Color("100a19a0"))
	card_plate.draw_rect(panel, Color("221629df"))
	card_plate.draw_rect(panel, Color(accent, 0.33), false, 1.0)
	card_plate.draw_rect(Rect2(panel.get_center().x - 96, panel.position.y, 192, 3), accent)
	card_plate.draw_rect(Rect2(panel.get_center().x - 46, panel.end.y - 2, 92, 2), Color(accent, 0.75))
	for side in [-1, 1]:
		var x: float = panel.get_center().x + side * (panel.size.x / 2.0 - 14)
		var y: float = panel.position.y + 13
		card_plate.draw_circle(Vector2(x, y), 2, accent)

## the district intro card (cine.text on the web)
func district_card(D: Dictionary, loop: int, seed_value: int) -> void:
	var en := " · Night %d" % (loop + 1) if loop else ""
	var ar := " · الليلة %d" % (loop + 1) if loop else ""
	_card = {a = [D.name, D.ar], c = [D.sub + en, D.get("subA", D.sub) + ar], d = [D.get("warn", ""), D.get("warnA", "")]}
	_card.accent = D.get("win", "#ffd36b")
	card_plate.queue_redraw()
	_seed = str(seed_value)
	_card_t = 0.0
	_card_len = 3.6 if D.get("warn", "") != "" else 3.2
	cine.district_start()
	_refresh()

## "Order delivered" with the time, speed bonus and banked noor (cine.text after deliver() on the web)
func deliver_card(secs: float, bonus: int, noor: int) -> void:
	_card = {a = ["Order delivered", "تم التوصيل"], c = ["%.1f s · speed bonus +%d · %d noor banked" % [secs, bonus, noor], "%.1f ث · بونص سرعة +%d · %d نور اتشال" % [secs, bonus, noor]], d = ["", ""]}
	card_plate.queue_redraw()
	_card_t = 0.0
	_card_len = 2.6
	_refresh()

## an achievement pop-up near the top of the screen for 3.5 s
func toast(en: String, ar: String) -> void:
	_ach_txt = [en, ar]
	_ach_t = 3.5
	ach.text = Lang.t("★ Achievement: " + en, "★ إنجاز: " + ar)

func say(en: String, ar: String, secs: float) -> void:
	_msg = [en, ar]
	_msg_t = secs
	msg.text = Lang.t(en, ar)

func has_message() -> bool:
	return _msg_t > 0.0

func open_map(travel: bool) -> void:
	map_full.travel = travel
	map_full.sel = 0
	map_full.cur = map_full.wp if map_full.wp >= 0 else map_full.room.cell_of(map_full.nour.x + 10, map_full.nour.y + 17)
	if travel:
		var ks: Array = map_full.kiosk_list()
		for i in ks.size():
			if ks[i].get("here", false):
				map_full.sel = i
	_card_t = _card_len
	map_full.visible = true
	map_title.visible = true
	map_guide.visible = true
	map_mini.visible = false
	top.hide()
	hint.hide()
	msg.hide()
	_refresh()

func close_map() -> void:
	map_full.visible = false
	map_title.visible = false
	map_guide.visible = false
	map_mini.visible = true
	top.show()
	hint.show()
	msg.show()

func _refresh() -> void:
	var ar := Lang.is_ar()
	root.layout_direction = Control.LAYOUT_DIRECTION_RTL if ar else Control.LAYOUT_DIRECTION_LTR
	# the minimap stays top right in both languages, so the stats line keeps clear of it on whichever side it starts
	top.offset_left = 24.0 + (254.0 if ar else 0.0)
	top.offset_right = -24.0 - (0.0 if ar else 254.0)
	for l in [top, delivery, door_action, hint, msg, sub, warn, map_guide]:
		l.add_theme_font_override("font", font_ar if ar else font_en)
	delivery.text = Lang.t("First delivery · Reach the gold door", "أول توصيلة · روح للباب الدهبي")
	var down := "▼" if DisplayServer.is_touchscreen_available() or pad.force else Controls.key_name("move_down")
	door_action.text = Lang.t("Press %s to deliver" % down, "دوس %s عشان تسلّم" % down)
	for l in [title, title2, map_title]:
		l.add_theme_font_override("font", font_title_ar if ar else font_title_en)
	if not _card.is_empty():
		var i := 1 if ar else 0
		title.text = _card.a[i]
		title2.text = _card.a[1 - i]
		title2.add_theme_color_override("font_color", Color(_card.get("accent", "#ffd36b")))
		title2.add_theme_font_override("font", font_title_en if ar else font_title_ar)
		sub.text = _card.c[i] if ar else _card.c[i].to_upper()
		warn.text = _card.d[i]
	msg.text = Lang.t(_msg[0], _msg[1])
	var touch: bool = DisplayServer.is_touchscreen_available() or pad.force
	if map_full.travel:
		map_title.text = Lang.t("Travel: ← → pick a kiosk, jump to go", "تنقّل: ← → اختار كشك، ونط عشان تروح")
	elif touch:
		map_title.text = Lang.t("Pick a room · Right ▲ marks it · ✦ clears it", "اختار أوضة · ▲ اليمين يحط علامة · ✦ يشيلها")
	else:
		map_title.text = Lang.t("Map: arrows pick a room, jump sets a waypoint, throw clears it", "الخريطة: الأسهم تختار أوضة، النط يحط علامة، الرمي يشيلها")
	map_guide.text = Lang.t("▯ Delivery door   ● Kiosk   ■ Chest   ◇ Waypoint   ◉ Trial", "▯ باب التوصيل   ● كشك   ■ صندوق   ◇ علامة الطريق   ◉ تحدّي")
	if map_full.travel:
		map_guide.text = Lang.t("Only discovered kiosks are available for travel.", "تقدر تتنقّل للأكشاك اللي اكتشفتها.")
	var pad_k: String = Controls.pad_kind()
	if touch:
		hint.text = ""   # the on-screen buttons explain themselves
	elif pad_k == "sony":
		hint.text = Lang.t("✕ jump · ○ roll · □ hit (hold: heavy) · △ throw · R1 Noor · Create map · Options pause", "✕ نط · ○ دحرجة · □ اضرب (اضغط كتير: تقيلة) · △ ارمي · R1 نور · Create الخريطة · Options استراحة")
	elif pad_k == "xbox":
		hint.text = Lang.t("A jump · B roll · X hit (hold: heavy) · Y throw · RB Noor · View map · Menu pause", "A نط · B دحرجة · X اضرب (اضغط كتير: تقيلة) · Y ارمي · RB نور · View الخريطة · Menu استراحة")
	else:
		var k := func(a): return Controls.key_name(a)   # the keys can be changed in Settings → Controls
		hint.text = Lang.t("%s/%s move · %s jump · %s roll · %s hit (hold: heavy, %s in the air: slam) · %s throw · %s Noor · %s map · %s pause · T: عربي" % [k.call("move_left"), k.call("move_right"), k.call("jump"), k.call("dash"), k.call("attack"), k.call("move_down"), k.call("secondary"), k.call("skill"), k.call("map"), k.call("pause")],
			"%s/%s تمشي · %s نط · %s دحرجة · %s اضرب (اضغط كتير: تقيلة، %s في الهوا: دبّة) · %s ارمي · %s نور · %s الخريطة · %s استراحة · T: English" % [k.call("move_left"), k.call("move_right"), k.call("jump"), k.call("dash"), k.call("attack"), k.call("move_down"), k.call("secondary"), k.call("skill"), k.call("map"), k.call("pause")])

func update_stats(nour, room_name: Array, has_key: bool) -> void:
	var key_en := " · ⚷ key" if has_key else ""
	var key_ar := " · ⚷ المفتاح" if has_key else ""
	var seed_txt: String = _seed
	var money: String = Menus.money(nour.coins)
	top.text = Lang.t("%s%s · %s · seed %s" % [money, key_en, room_name[0], seed_txt],
		"%s%s · %s · رقم الليلة %s" % [money, key_ar, room_name[1], seed_txt])

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_IN and root:
		_refresh()
