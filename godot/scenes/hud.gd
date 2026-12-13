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
var hint: Label
var msg: Label
var ach: Label   # the achievement pop-up (Godot only)
var _ach_t := 0.0
var _ach_txt := ["", ""]
var map_title: Label
var map_guide: Label
var door_action: Label
var ticket_hint: Label
var district_objective: Label
var map_mini: Control
var map_full: Control
var bars: Control
var _card := {}
var _card_t := 0.0     # seconds since the card appeared
var _card_len := 0.0   # how long it stays
var _msg_t := 0.0
var _msg_optional := false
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
	door_action = _label(18, 457, 145)
	door_action.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	door_action.add_theme_color_override("font_color", Color("ffcf6e"))
	door_action.hide()
	ticket_hint = _label(18, 457, 145)
	ticket_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ticket_hint.add_theme_color_override("font_color", Color("fff0c5"))
	ticket_hint.hide()
	hint = _label(15, 500, 24)
	msg = _label(21, 398, 120)
	msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ach = _label(17, 456, 145)
	ach.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ach.add_theme_color_override("font_color", Color("ffd36b"))
	ach.modulate.a = 0.0
	district_objective = _label(17, 46, 150)
	district_objective.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	district_objective.mouse_filter = Control.MOUSE_FILTER_IGNORE
	district_objective.hide()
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
	Input.joy_connection_changed.connect(func(_device: int, _connected: bool): _refresh())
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
func _label(size: int, y: float, margin: float) -> Label:
	var l := Label.new()
	root.add_child(l)
	l.anchor_left = 0.0; l.anchor_right = 1.0
	l.offset_left = margin; l.offset_right = -margin
	l.offset_top = y; l.offset_bottom = y + size * 1.8
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", Color("f3e6c8"))
	l.add_theme_color_override("font_outline_color", Color("1a1222"))
	l.add_theme_constant_override("outline_size", 7)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l

func _process(dt: float) -> void:
	_card_t += dt
	var main = bars.main

	var relay_near: bool = main != null and not main.near_tower_relay().is_empty()
	var near_door: Dictionary = main.near_delivery_door() if main != null else {}
	door_action.visible = main != null and _card_t >= _card_len and (relay_near or not near_door.is_empty())
	if door_action.visible:
		var down := "▼" if DisplayServer.is_touchscreen_available() or pad.force else Controls.key_name("move_down")
		door_action.text = Lang.t("Press %s to tune relay" % down, "دوس %s عشان تظبّط المحطة" % down) if relay_near \
			else Lang.t("%s · Press %s" % [main.door_preview(near_door), down],
				"%s · دوس %s" % [main.door_preview(near_door), down])
	ticket_hint.text = ""
	if not door_action.visible and _card_t >= _card_len:
		ticket_hint.text = _ticket_context(main)
		if ticket_hint.text.is_empty():
			ticket_hint.text = _ticket_approach_context(main)
	ticket_hint.visible = not ticket_hint.text.is_empty()
	var defer_optional := _msg_optional and (door_action.visible or ticket_hint.visible)
	if not defer_optional:
		_msg_t -= dt
	msg.visible = not defer_optional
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
	var fighting_boss: bool = bs != null and not bs.dead
	district_objective.hide()
	if main != null and main.state == "play" and _card_t >= _card_len and not map_full.visible and not fighting_boss:
		var required: Array = Save.DISTRICT_STEPS.get(main.di, [])
		var arena: Dictionary = main.room.lv.get("arena", {})
		if not required.is_empty() and arena.get("st") != "fight" and not main.practice and not main.run.get("daily", false):
			district_objective.text = _district_objective_text(main.di, required)
			district_objective.show()
	var touch: bool = DisplayServer.is_touchscreen_available() or pad.force
	hint.visible = not touch and not map_full.visible
	var dock := 370.0 if touch or fighting_boss else 403.0
	# Keep the longer Express contract clear of the keyboard hint and touch buttons.
	# The ordinary door, relay, ticket and achievement prompts keep their original dock.
	var long_contract: bool = door_action.visible and not relay_near and main.di == 0 and main.run.stage == 0 \
		and not main.run.daily and main.run.get("far_exits", false) and main.room.lv.exits.find(near_door) == 0
	# The boss name and health bar occupy the bottom center while combat is active.
	var door_dock := 340.0 if fighting_boss else (375.0 if long_contract and not touch else dock)
	var door_margin := 234.0 if touch and (long_contract or fighting_boss) else 145.0
	door_action.offset_left = door_margin
	door_action.offset_right = -door_margin
	msg.offset_top = door_dock
	msg.offset_bottom = door_dock + 44.0
	door_action.offset_top = door_dock + 47.0
	door_action.offset_bottom = door_dock + 47.0 + maxf(30.0, door_action.get_minimum_size().y) if long_contract or fighting_boss else dock + 77.0
	ticket_hint.offset_top = dock + 47.0
	ticket_hint.offset_bottom = dock + 77.0
	ach.offset_top = dock + 47.0
	ach.offset_bottom = dock + 77.0
	_ach_t -= dt
	ach.visible = not door_action.visible and not ticket_hint.visible and not map_full.visible and _card_t >= _card_len
	ach.modulate.a = clampf(minf(_ach_t * 2, (3.5 - _ach_t) * 4), 0.0, 1.0)

## Environmental lead-in: only before the first attack, and on the same landing.
## The navigation arrow remains available until the combat prompt takes over.
func _ticket_approach_context(main: Node) -> String:
	if main == null or main.state != "play" or main.map_open or main.di != 0 or not Save.settings.get("tips", true):
		return ""
	if not main.room.lv.has("ticket_booth"):
		return ""
	for enemy in main.room.lv.get("enemies", []):
		if not enemy.has("ticket_floor") or enemy.dead or enemy.state != "idle" or enemy.get("introduced", false):
			continue
		if absf(main.nour.x + main.nour.W * 0.5 - enemy.x - enemy.w * 0.5) > 310.0 or absf(main.nour.y + main.nour.H - enemy.ticket_floor) > 90.0:
			continue
		return Lang.t("Last ticket booth · Watch the paper roll", "شباك آخر تذكرة · خلي عينك على بكرة الورق")
	return ""

## Only the nearby, active ticket encounter gets this contextual prompt.
func _ticket_context(main: Node) -> String:
	if main == null or main.state != "play" or main.map_open or main.di != 0:
		return ""
	for enemy in main.room.lv.get("enemies", []):
		if not enemy.has("ticket_floor") or enemy.dead:
			continue
		if absf(main.nour.x + main.nour.W * 0.5 - enemy.x - enemy.w * 0.5) > 260.0 or absf(main.nour.y + main.nour.H - enemy.ticket_floor) > 160.0:
			continue
		if enemy.state == "wind":
			return Lang.t("Jump clear of the ticket strip", "نط بعيد عن شريط التذكرة")
		if enemy.state == "rewind":
			return Lang.t("Ticket rewinding · move in", "الشريط بيرجع · قرّب واضرب")
	return ""

func _district_objective_text(district: int, required: Array) -> String:
	var progress := Save.district_progress(district)
	var trial: Dictionary = bars.main.route_trial(district)
	var next := Lang.t("District complete", "المنطقة خلصت")
	for step in required:
		if step in progress:
			continue
		match step:
			"discovered":
				if district == 11:
					next = Lang.t("Find the harbour lantern", "دوّر على فانوس المينا")
				elif not trial.is_empty():
					next = Lang.t("Find %s and start its trial" % trial.title[0], "دوّر على %s وابدأ التحدّي" % trial.title[1])
				else:
					next = Lang.t("Discover another kiosk", "اكتشف كشك تاني")
			"objective":
				next = Lang.t("Clear the district trial", "خلّص تحدّي المنطقة")
			"collected":
				next = Lang.t("Open a rooftop chest", "افتح صندوق على السطح") if trial.is_empty() else Lang.t("Pick up the trial prize", "خد جايزة التحدّي")
			"delivered":
				next = Lang.t("Deliver the order", "سلّم الطلب")
		break
	return "%d/%d · %s" % [progress.size(), required.size(), next]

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
func district_card(D: Dictionary, loop: int, _seed_value: int) -> void:
	var en := " · Night %d" % (loop + 1) if loop else ""
	var ar := " · الليلة %d" % (loop + 1) if loop else ""
	_card = {a = [D.name, D.ar], c = [D.sub + en, D.get("subA", D.sub) + ar], d = [D.get("warn", ""), D.get("warnA", "")]}
	_card.accent = D.get("win", "#ffd36b")
	card_plate.queue_redraw()
	_card_t = 0.0
	_card_len = 3.6 if D.get("warn", "") != "" else 3.2
	cine.district_start()
	_refresh()

## "Order delivered" with the time, speed bonus and banked noor (cine.text after deliver() on the web)
func deliver_card(secs: float, bonus: int, noor: int, district_bonus := 0) -> void:
	_card = {a = ["Order delivered", "تم التوصيل"], c = ["%.1f s · speed bonus +%d · %d noor banked" % [secs, bonus, noor], "%.1f ث · بونص سرعة +%d · %d نور اتشال" % [secs, bonus, noor]], d = ["", ""]}
	if district_bonus > 0:
		_card.d = ["District complete · +%d workshop Noor" % district_bonus, "المنطقة خلصت · +%d نور للورشة" % district_bonus]
	card_plate.queue_redraw()
	_card_t = 0.0
	_card_len = 2.6
	_refresh()

## an achievement pop-up near the top of the screen for 3.5 s
func toast(en: String, ar: String) -> void:
	_ach_txt = [en, ar]
	_ach_t = 3.5
	ach.text = Lang.t("★ " + en, "★ " + ar)

func say(en: String, ar: String, secs: float, optional := false) -> void:
	_msg_optional = optional or en.begins_with("Tip:")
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
	hint.hide()
	msg.hide()
	_refresh()

func close_map() -> void:
	map_full.visible = false
	map_title.visible = false
	map_guide.visible = false
	map_mini.visible = true
	hint.show()
	msg.show()

func _refresh() -> void:
	var ar := Lang.is_ar()
	root.layout_direction = Control.LAYOUT_DIRECTION_RTL if ar else Control.LAYOUT_DIRECTION_LTR
	for l in [door_action, ticket_hint, hint, msg, ach, sub, warn, map_guide, district_objective]:
		l.add_theme_font_override("font", font_ar if ar else font_en)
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
	ach.text = Lang.t("★ " + _ach_txt[0], "★ " + _ach_txt[1])
	var touch: bool = DisplayServer.is_touchscreen_available() or pad.force
	if map_full.travel:
		map_title.text = Lang.t("Travel: ← → pick a kiosk, jump to go", "تنقّل: ← → اختار كشك، ونط عشان تروح")
	elif touch:
		map_title.text = Lang.t("Pick a room · Jump marks it · Weapon 2 clears it", "اختار أوضة · النط يحط علامة · سلاح ٢ يشيلها")
	else:
		map_title.text = Lang.t("Map · Arrows pick a room · Jump marks it · Weapon 2 clears it", "الخريطة · الأسهم تختار أوضة · النط يحط علامة · السلاح التاني يشيلها")
	map_guide.text = Lang.t("▯ Delivery door   ● Kiosk   ■ Chest   ◇ Waypoint   ◉ Trial", "▯ باب التوصيل   ● كشك   ■ صندوق   ◇ علامة الطريق   ◉ تحدّي")
	if map_full.travel:
		map_guide.text = Lang.t("Only discovered kiosks are available for travel.", "تقدر تتنقّل للأكشاك اللي اكتشفتها.")
	var pad_k: String = Controls.pad_kind()
	if touch:
		hint.text = ""   # the on-screen buttons explain themselves
	elif pad_k != "":
		var pad_keys := [Controls.button_name("jump"), Controls.button_name("dash"),
			Controls.button_name("attack"), Controls.button_name("weapon_alt"), Controls.button_name("skill"),
			Controls.button_name("skill_alt"), Controls.button_name("map"), Controls.button_name("pause")]
		hint.text = Lang.t("%s jump · %s roll · %s/%s weapons · %s/%s Noor · %s map · %s pause" % pad_keys,
			"%s نط · %s دحرجة · %s/%s سلاح · %s/%s نور · %s الخريطة · %s استراحة" % pad_keys)
	else:
		var k := func(a): return Controls.key_name(a)   # the keys can be changed in Settings → Controls
		var keys := [k.call("move_left"), k.call("move_right"), k.call("jump"), k.call("dash"), k.call("attack"),
			k.call("weapon_alt"), k.call("skill"), k.call("skill_alt"), k.call("map"), k.call("pause")]
		hint.text = Lang.t("%s/%s move · %s jump · %s roll · %s/%s weapons · %s/%s Noor · %s map · %s pause" % keys,
			"%s/%s تمشي · %s نط · %s دحرجة · %s/%s سلاح · %s/%s نور · %s الخريطة · %s استراحة" % keys)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_IN and root:
		_refresh()
