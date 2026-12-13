extends CanvasLayer
## Every menu screen, built in code (the web's HTML overlays): the title, the workshop, settings, pause,
## the kiosk stop (Am Sayed's stall + a free perk + the route choice) and the end-of-run receipt.
## Works with keyboard, mouse and pads through Godot's focus system (arrows / d-pad move, Enter / A picks,
## Esc / B goes back). Arabic flips the whole layout right-to-left.
## main.gd owns the game state; this file only shows things and calls main back.

var main: Node
var root: Control
var page := ""          # which screen is showing ("" when none)
var _back: Callable     # what Esc / B does on this screen
var font_en: Font = preload("res://fonts/DejaVuSans-Bold.ttf")
var font_ar: Font = preload("res://fonts/BalooBhaijaan2.ttf")
var font_title_en: Font = preload("res://fonts/DejaVuSans-Bold.ttf")
var font_title_ar: Font = preload("res://fonts/Lalezar-Regular.ttf")
var _redraw: Callable   # rebuilds the current page (after a language switch or a purchase)

const C_BG := Color(0.034, 0.030, 0.034, 0.97)
const C_TEXT := Color("eee5d7")
const C_DIM := Color("b6a99e")
const C_GOLD := Color("f4a66a")
const StoryArt = preload("res://scenes/story_art.gd")
const WorkshopGear = preload("res://scripts/workshop_gear.gd")
## web glyphs that no bundled font has, swapped for close ones DejaVu Sans does have
const GLYPH_FIX := {"⌒": "◠", "⤓": "↧", "⚿": "⚷"}
const SC_OF := {mona = "phone", sayed = "sayed", nour = "nour", mansi = "mansi", teta = "notebook", hak = "radio", salma = "salma", leila = "phone"}

func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	root = Control.new()
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.visible = false
	Lang.changed.connect(func(): if page != "" and _redraw.is_valid(): _redraw.call())

func T(en: String, ar: String) -> String:
	return Lang.t(en, ar)

## nm() and dsc() on the web: a table entry's name and description in the current language
func nm(o: Dictionary) -> String:
	return Lang.t(o.get("name", ""), o.get("an", o.get("name", "")))

func dsc(o: Dictionary) -> String:
	return Lang.t(o.get("d", ""), o.get("dA", o.get("d", "")))

## money() on the web: Masri money. 100 gineih make a big bareeza (بريزة كبيرة)
static func money(n: int) -> String:
	n = maxi(0, n)
	var b := n / 100
	var r := n % 100
	var ar: bool = Lang.is_ar()
	var s := ""
	if ar:
		if b:
			s = ("بريزة كبيرة" if b == 1 else "%d بريزة كبيرة" % b) + (" و" if r else "")
		if r or not b:
			s += "%d جنيه" % r
	else:
		if b:
			s = ("1 big bareeza" if b == 1 else "%d big bareezas" % b) + (" + " if r else "")
		if r or not b:
			s += "%d gineih" % r
	return s

# ---------------------------------------------------------------- building blocks

func _clear() -> void:
	for c in root.get_children():
		root.remove_child(c)
		c.queue_free()

var _page_scroll: ScrollContainer

func _open(name: String, redraw: Callable, back: Callable) -> VBoxContainer:
	var previous := _page_scroll.scroll_vertical if is_instance_valid(_page_scroll) and page == name else 0
	page = name
	_redraw = redraw
	_back = back
	_clear()
	root.visible = true
	root.layout_direction = Control.LAYOUT_DIRECTION_RTL if Lang.is_ar() else Control.LAYOUT_DIRECTION_LTR
	root.theme = _theme()
	var bg := ColorRect.new()
	bg.color = Color("100b0de8") if name == "title" else C_BG
	root.add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var sc := ScrollContainer.new()
	_page_scroll = sc
	root.add_child(sc)
	sc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sc.offset_left = 40; sc.offset_right = -40; sc.offset_top = 24; sc.offset_bottom = -20
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.follow_focus = true
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 10)
	sc.add_child(box)
	if Controls.pad_kind() != "":   # with a controller connected: which buttons choose and go back
		var sony: bool = Controls.pad_kind() == "sony"
		var hint := Label.new()
		hint.text = T("%s choose  ·  %s back  ·  D-pad or stick to move" % ["✕" if sony else "A", "○" if sony else "B"], "%s اختار  ·  %s رجوع  ·  الأسهم أو الدراع للتنقل" % ["✕" if sony else "A", "○" if sony else "B"])
		hint.add_theme_font_size_override("font_size", 14)
		hint.add_theme_color_override("font_color", C_DIM)
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		root.add_child(hint)
		hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		hint.offset_top = -20; hint.offset_bottom = -2
	if previous > 0:
		_restore_scroll.call_deferred(sc, previous)
	return box

func _restore_scroll(sc: ScrollContainer, offset: int) -> void:
	await get_tree().process_frame
	if is_instance_valid(sc) and _page_scroll == sc:
		sc.scroll_vertical = offset

func _theme() -> Theme:
	var th := Theme.new()
	var ar := Lang.is_ar()
	th.default_font = font_ar if ar else font_en
	th.default_font_size = 18
	for type in ["Label", "Button"]:
		th.set_color("font_color", type, C_TEXT)
		th.set_color("font_outline_color", type, Color("1a1222"))
		th.set_constant("outline_size", type, 4)
	th.set_color("font_disabled_color", "Button", Color(0.6, 0.55, 0.65))
	th.set_color("font_focus_color", "Button", Color.WHITE)
	th.set_color("font_hover_color", "Button", Color.WHITE)
	var mk := func(bg: Color, border: Color, bw: int) -> StyleBoxFlat:
		var s := StyleBoxFlat.new()
		s.bg_color = bg
		s.border_color = border
		s.set_border_width_all(bw)
		s.set_corner_radius_all(6)
		s.content_margin_left = 14; s.content_margin_right = 14; s.content_margin_top = 8; s.content_margin_bottom = 8
		return s
	th.set_stylebox("normal", "Button", mk.call(Color("221b1c"), Color("654042"), 2))
	th.set_stylebox("hover", "Button", mk.call(Color("382322"), Color("bb7060"), 2))
	th.set_stylebox("pressed", "Button", mk.call(Color("502b24"), C_GOLD, 2))
	th.set_stylebox("focus", "Button", mk.call(Color(0, 0, 0, 0), C_GOLD, 3))
	th.set_stylebox("disabled", "Button", mk.call(Color("191618"), Color("3b3030"), 2))
	return th

func _label(parent: Control, text: String, size := 18, col := C_TEXT, title := false, center := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	if title:
		l.add_theme_font_override("font", font_title_ar if Lang.is_ar() else font_title_en)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if center:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(l)
	return l

## a big card button: glyph, small tag, name, description and an optional cost line
func _card(parent: Control, glyph: String, tag: String, name: String, desc: String, cost := "", disabled := false, on_press := Callable(), short := false) -> Button:
	var b := Button.new()
	var f: Font = font_ar if Lang.is_ar() else font_en
	var g: String = GLYPH_FIX.get(glyph, glyph) if glyph != "" else "•"
	var lines := "%s  %s%s" % [g, name, ("   ·  " + tag) if tag != "" else ""]
	if desc != "":
		lines += "\n" + desc
	if cost != "":
		lines += "\n" + cost
	b.text = lines
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT if not Lang.is_ar() else HORIZONTAL_ALIGNMENT_RIGHT
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.disabled = disabled
	if short:
		b.add_theme_color_override("font_color", Color("ff9a7a"))
	if on_press.is_valid():
		b.pressed.connect(on_press)
	parent.add_child(b)
	return b

func _button(parent: Control, text: String, on_press: Callable, disabled := false) -> Button:
	var b := Button.new()
	b.text = text
	b.disabled = disabled
	b.pressed.connect(on_press)
	parent.add_child(b)
	return b

func _row(parent: Control) -> HBoxContainer:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 12)
	parent.add_child(r)
	return r

func _grid(parent: Control, cols := 2) -> GridContainer:
	var g := GridContainer.new()
	g.columns = cols
	g.add_theme_constant_override("h_separation", 12)
	g.add_theme_constant_override("v_separation", 10)
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(g)
	return g

func _focus_first(focus_text := "") -> void:
	await get_tree().process_frame
	var first: Button = null
	for b in root.find_children("*", "Button", true, false):
		if b.disabled or b.is_queued_for_deletion():
			continue
		if first == null:
			first = b
		if focus_text != "" and b.text == focus_text:
			first = b
			break
	if first:
		first.grab_focus()

func close() -> void:
	page = ""
	_clear()
	root.visible = false

func _unhandled_input(e: InputEvent) -> void:
	if page == "":
		return
	if page == "loadout_choice" and _loadout_input(e):
		get_viewport().set_input_as_handled()
	elif e.is_action_pressed("ui_cancel") and _back.is_valid():
		get_viewport().set_input_as_handled()
		_back.call()
	elif e.is_action_pressed("toggle_lang"):
		get_viewport().set_input_as_handled()
		Lang.toggle()

var _loadout_actions: Array[String] = []
var _loadout_done: Callable

func _loadout_input(event: InputEvent) -> bool:
	for slot in _loadout_actions.size():
		if event.is_action_pressed(_loadout_actions[slot]):
			_loadout_done.call(slot)
			return true
	return false

func show_loadout_choice(item: Dictionary, done: Callable) -> void:
	var cancel := func(): done.call(-1)
	var box := _open("loadout_choice", func(): show_loadout_choice(item, done), cancel)
	var skill: bool = item.kind == "k"
	_loadout_actions.assign(["skill", "skill_alt"] if skill else ["attack", "weapon_alt"])
	_loadout_done = done
	_label(box, T("Assign ability", "حطّ المهارة") if skill else T("Assign weapon", "حطّ السلاح"), 42, C_GOLD, true, true)
	_label(box, main.combat.item_name(item), 30, C_TEXT, false, true)
	var loadout: Array[String] = []
	var courier = main.nour
	if skill:
		for equipped in [courier.skill, courier.skill_alt]:
			loadout.append(main.combat.item_name({kind = "k", id = equipped}) if equipped != "" else "")
	else:
		for gear in [[courier.weapon, courier.mark], [courier.weapon_alt, courier.mark_alt]]:
			loadout.append(main.combat.weapon_label(gear[0], gear[1]) if gear[0] != "" else "")
	var recommended := ""
	for slot in 2:
		var binding: String = Controls.binding_name(_loadout_actions[slot])
		var label := T("Weapon %d", "سلاح %d")
		if skill:
			label = T("Ability %d", "مهارة %d")
		label %= slot + 1
		if not DisplayServer.is_touchscreen_available() or not Input.get_connected_joypads().is_empty():
			label += " [%s]" % binding
		var description := T("Empty", "فاضي") if loadout[slot].is_empty() else loadout[slot]
		var button := _button(box, "%s  ·  %s" % [label, description], func(): done.call(slot))
		button.name = "EquipSlot%d" % slot
		if loadout[slot].is_empty() and recommended.is_empty():
			recommended = button.text
	_label(box, T("Replaced gear stays on the ground.", "العِدّة اللي بتبدّلها بتفضل على الأرض."), 16, C_DIM, false, true)
	_button(box, T("Leave it", "سيبها"), cancel)
	_focus_first(recommended)

# ---------------------------------------------------------------- title

func show_title() -> void:
	var box := _open("title", show_title, Callable())
	var title := _label(box, T("SOTOUHY", "سطوحي"), 78, Color("f0b184"), true, true)
	title.add_theme_color_override("font_shadow_color", Color("6b2825"))
	title.add_theme_constant_override("shadow_offset_y", 5)
	title.add_theme_constant_override("outline_size", 7)
	var version := "v" + str(ProjectSettings.get_setting("application/config/version", ""))
	_label(box, T("Deliver across Cairo's rooftops", "وصّل الأوردرات على سطوح القاهرة") + "  ·  " + version, 18, C_DIM, false, true)
	var best := int(Save.meta.get("best", 0))
	var campaign_best := int(Save.meta.get("best_route_v1", 0))
	if campaign_best:
		_label(box, T("Campaign best · %d" % campaign_best, "أحسن سكور في الحملة · %d" % campaign_best), 18, C_TEXT, false, true)
	elif best:
		_label(box, T("Your best score: %d" % best, "أحسن سكور ليك: %d" % best), 18, C_TEXT, false, true)
	var home := _row(box)
	home.alignment = BoxContainer.ALIGNMENT_CENTER
	var col := VBoxContainer.new()
	col.custom_minimum_size.x = 380
	col.add_theme_constant_override("separation", 10)
	home.add_child(col)
	var play := _button(col, T("Play", "العب"), show_run_menu)
	play.add_theme_color_override("font_color", C_GOLD)
	play.add_theme_font_size_override("font_size", 26)
	_button(col, T("Fullscreen / windowed", "ملء الشاشة / نافذة"), _toggle_fullscreen).action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	var library := _grid(col)
	_button(library, T("Workshop (%d noor)" % Save.meta.noor, "الورشة (%d نور)" % Save.meta.noor), show_workshop)
	_button(library, T("Teta's notebook (%d / %d)" % [Save.meta.get("story", []).size(), main.PAGES.size()], "كشكول تيتا (%d / %d)" % [Save.meta.get("story", []).size(), main.PAGES.size()]), show_notebook)
	_button(library, T("Outfits", "لبس سطوحي"), show_outfits)
	_button(library, T("Route journal", "خريطة المراسيل"), func(): show_route_journal(show_title))
	_button(library, T("District journal", "دفتر المناطق"), func(): show_district_journal(show_title))
	_button(library, T("Sketchbook and guide", "كراسة الرسم والدليل"), func(): show_sketchbook("people", show_title))
	_button(library, T("Stats and achievements", "إحصائياتك وإنجازاتك"), show_stats)
	var slot := Save.current_slot + 1
	var slots := _button(library, T("Save slots · %d" % slot, "ملفات الحفظ · %d" % slot), show_save_slots)
	slots.name = "SaveSlots"
	_button(library, T("Settings", "الإعدادات"), func(): show_settings(show_title))
	_button(library, T("عربي · Arabic", "English · الإنجليزي"), func(): Lang.toggle())
	_button(library, T("Play opening", "شوف المقدّمة"), func():
		Audio.song("title")
		play_story(main.OPENING, func(): main.start_dispatch_prologue(main.to_title)))
	_button(library, T("Credits", "أسماء فريق العمل"), func(): show_credits(show_title))
	if not OS.has_feature("web"):
		_button(library, T("Quit", "خروج"), func(): get_tree().quit())
	for button in library.get_children():
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var side := VBoxContainer.new()
	side.custom_minimum_size.x = 148
	home.add_child(side)
	var patches := _button(side, T("What's new", "إيه الجديد؟"), show_patch_notes)
	patches.name = "PatchNotesTab"
	patches.add_theme_color_override("font_color", C_GOLD)
	_label(side, T("Round %d" % PATCH_ROUND, "الجولة %d" % PATCH_ROUND), 15, C_DIM, false, true)
	_focus_first()

const PATCH_ROUND := 83
const PATCH_NOTES := [
	["The third knock", "الخبطة التالتة", "Choose Sinai's high ridge for a longer climb and a coin, or take the lower wadi past Suleiman for tea and the story. After delivering in Alexandria, Nabawiya's empty chair and parcel wait by the harbour light.", "اختار سكة الجبل الأطول وفيها عملة، أو انزل الوادي عند سليمان وخد شاي واسمع حكايته. بعد تسليم الطلب في إسكندرية، الكرسي الفاضي وطرد نبوية مستنيين جنب نور المينا."],
	["District journal", "دفتر المناطق", "Track every district as unvisited, in progress or complete, see checklist steps, and mark a known objective on your map from Pause.", "تابع كل منطقة: لسه ما اتزارتش، شغّالة، أو خلصت. شوف الأهداف وعلّم الهدف المعروف على الخريطة من الاستراحة."],
	["District goals and Am Sayed's kiosks", "أهداف الأحياء وأكشاك عم سيد", "Discover regional landmarks, clear local trials, collect rewards and deliver. Every rooftop kiosk now shares the Downtown workshop design.", "اكتشف معالم المناطق، خلّص التحدّيات وخد الجوايز وسلّم الأوردر. كل كشك فوق السطوح بقى بتصميم ورشة وسط البلد."],
	["Five districts from photographs", "خمس مناطق من الصور", "Explore the corner balconies, metro crossing, canal pump, Sinai oasis and Aswan temple.", "استكشف بلكونات الناصية وكوبري المترو وطلمبة الري وواحة سينا ومعبد أسوان."],
	["Folklore and steel", "عفاريت وحديد", "Four folklore afareet, a single pair of slots for all weapons, and new district artwork.", "أربع عفاريت من الحواديت، خانتين لكل الأسلحة، ورسومات جديدة للأحياء."],
	["Three saves and two loadouts", "تلات ملفات وخانتين", "Pick a save slot, assign two weapons and two skills, and meet four roaming afareet.", "اختار ملف حفظ، وجهّز سلاحين ومهارتين، وقابل أربع عفاريت بتتنقّل بين الأحياء."],
	["Crossroads", "مفترق الطرق", "New district routes, selectable regional departures, and a longer rescue opening.", "سكك جديدة لكل حي، ومشاوير سفر تختارها، ومقدّمة إنقاذ أطول."],
	["Faster rooftops", "سطوح أخفّ", "Less work drawing rooftops and a smoother handoff from the poster to the menu.", "رسم أخفّ للسطوح وانتقال أنعم من البوستر للقايمة."],
	["Faces after dark", "وشوش بعد المغرب", "Fourteen district enemies with new silhouettes, illustrated sketches and a poster opening.", "أربعتاشر عدو برسومات جديدة وكراسة رسم ومقدّمة ببوستر اللعبة."],
	["The first dispatch", "أول مشوار", "Meet Teta Zeinab, Am Sayed and Mona. See the restored kiosk and district afareet guide.", "قابل تيتا زينب وعم سيد ومنى. شوف الكشك القديم ودليل عفاريت الأحياء."],
	["Cleaner rooms", "أوض أوضح", "True desktop render resolutions, quieter rooftops, and new halls and shafts.", "دقّات عرض حقيقية، سطوح أهدى، وممرات ومناور جديدة."],
	["The far door", "الباب البعيد", "Follow the maze to its far exits, choose a screen size, and listen for the new wildlife and boss cues.", "امشي في المتاهة لحد الأبواب البعيدة، واختار دقّة العرض، واسمع أصوات الحيوانات والزعماء الجديدة."],
	["Five finale fights", "خمس معارك في النهايات", "New finale bosses, tougher Al-Mansi, one flask per map, and full refills each new night.", "زعماء جداد في النهايات والمنسي أقوى، وقزازة بعد كل خريطة وتعبية كاملة كل ليلة."],
	["Night Afareet", "عفاريت الليل", "Fourteen district enemies, a darker title and clearer flask controls.", "أربعتاشر عفريت للأحياء، وقايمة أغمق وزر علاج أوضح."],
	["Courier shift", "وردية آخر الليل", "Choose an express or supply delivery. The outcome follows you to the finale.", "اختار مشوار إكسبريس أو تموين. نتيجة المشوار بتفرق في النهاية."],
	["Route variants", "سكك مختلفة", "Middle districts vary their shortcuts and basement detours across three seeds.", "الأحياء فيها سكك مختصرة ولفّات من البدروم حسب الخريطة."],
	["Flasks and mana", "العلاج والمانا", "Carry three flasks and recover mana slowly while playing.", "معاك تلات قزايز علاج والمانا بترجع بالراحة وإنت بتلعب."],
]

func show_patch_notes() -> void:
	var box := _open("patch_notes", show_patch_notes, show_title)
	_label(box, T("What's new", "إيه الجديد؟"), 52, C_GOLD, true, true)
	_label(box, T("Round %d" % PATCH_ROUND, "الجولة %d" % PATCH_ROUND), 19, C_DIM)
	for note in PATCH_NOTES:
		_label(box, T(note[0], note[1]), 23, C_GOLD)
		_label(box, T(note[2], note[3]), 18, C_TEXT, false, true)
	_button(box, T("Back", "رجوع"), show_title)
	_focus_first()

func show_save_slots() -> void:
	var box := _open("save_slots", show_save_slots, show_title)
	_label(box, T("Save slots", "ملفات الحفظ"), 48, C_GOLD, true, true)
	_label(box, T("Progress counts route endings, notebook pages, workshop levels and achievements.",
		"التقدّم بيحسب النهايات وصفحات الكشكول ومستويات الورشة والإنجازات."), 17, C_DIM, false, true)
	var active_text := ""
	for slot in Save.SLOT_COUNT:
		var data: Dictionary = Save.slot_data(slot)
		var progress: Dictionary = Save.slot_progress(data, main.PAGES, main.META_DEF)
		var active: bool = slot == Save.current_slot
		var tag := T("Active", "الملف الحالي") if active else ""
		if data == {noor = 0, lv = {}}:
			tag += T(" · Empty", " · فاضي") if active else T("Empty", "فاضي")
		elif data.get("suspend", {}) is Dictionary and not data.get("suspend", {}).is_empty():
			tag += T(" · Run saved", " · جولة محفوظة") if active else T("Run saved", "جولة محفوظة")
		var summary := T("%d%% complete · Endings %d/%d · Pages %d/%d · Workshop %d/%d · Achievements %d/%d",
			"التقدّم %d%% · النهايات %d/%d · الصفحات %d/%d · الورشة %d/%d · الإنجازات %d/%d") % [
			progress.percent, progress.endings.x, progress.endings.y, progress.pages.x, progress.pages.y,
			progress.workshop.x, progress.workshop.y, progress.achievements.x, progress.achievements.y]
		var card := _card(box, "▪", tag, T("Slot %d", "ملف %d") % (slot + 1), summary,
			"", false, func(): _select_save_slot(slot))
		card.name = "SaveSlot%d" % (slot + 1)
		if active:
			card.add_theme_color_override("font_color", C_GOLD)
			active_text = card.text
	_button(box, T("Back", "رجوع"), show_title)
	_focus_first(active_text)

func _select_save_slot(slot: int) -> void:
	if main.state != "title":
		return
	if Save.select_slot(slot) == OK:
		main.to_title()
	else:
		var box := _page_scroll.get_child(0) as VBoxContainer
		_label(box, T("Could not switch saves. Check that storage is available.",
			"ملف الحفظ ما اتغيّرش. اتأكّد إن فيه مساحة تخزين."), 16, Color("ff9a7a"), false, true)

func show_run_menu(start_error := "") -> void:
	var box := _open("run_menu", func(): show_run_menu(start_error), show_title)
	if not start_error.is_empty():
		_label(box, start_error, 18, C_TEXT, false, true)
	_label(box, T("Play Sotouhy", "العب سطوحي"), 56, C_GOLD, true, true)
	var slot := Save.current_slot + 1
	_label(box, T("Save slot %d" % slot, "ملف الحفظ %d" % slot), 16, C_DIM, false, true)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.custom_minimum_size.x = 460
	col.add_theme_constant_override("separation", 12)
	box.add_child(col)
	if main.can_continue():   # a run saved at the start of a district (Godot only)
		var cl: Array = main.continue_label()
		_button(col, T("Continue: %s, night %d" % [cl[0], cl[2]], "كمّل: %s، الليلة %d" % [cl[1], cl[2]]), func(): main.continue_run())
		var at_kiosk: bool = Save.meta.suspend.get("kiosk", false)
		_label(col, T("From Am Sayed's kiosk", "من كشك عم سيد") if at_kiosk else T("From the district entrance", "من مدخل الحي"), 15, C_DIM, false, true)
	var start_button := _button(col, T("New run", "جولة جديدة"), func(): main.start_run(false))
	start_button.add_theme_color_override("font_color", C_GOLD)
	start_button.add_theme_font_size_override("font_size", 23)
	var start_style := start_button.get_theme_stylebox("normal", "Button").duplicate() as StyleBoxFlat
	if start_style:
		start_style.bg_color = Color("422b41")
		start_style.border_color = C_GOLD
		start_button.add_theme_stylebox_override("normal", start_style)
	_button(col, T("Weapon practice", "تجربة السلاح"), show_practice)
	var hn: int = main.heat_on().size()
	_button(col, T("Teta's challenges (%d on · score ×%.1f)" % [hn, main.heat_mul(main.heat_on())], "تحديات تيتا (%d شغّالين · السكور ×%.1f)" % [hn, main.heat_mul(main.heat_on())]) if hn
		else T("Teta's challenges (off)", "تحديات تيتا (مقفولة)"), func(): show_challenges("", show_run_menu))
	var rule: Dictionary = main.daily_rule()
	_button(col, T("Daily city · " + rule.n[0], "مدينة النهارده · " + rule.n[1]), func(): main.start_run(true))
	_label(col, T(rule.d[0], rule.d[1]), 15, C_DIM, false, true)
	_button(col, T("Back", "رجوع"), show_title)
	_focus_first()

func show_outfits() -> void:
	var box := _open("outfits", show_outfits, show_title)
	_label(box, T("Courier outfits", "لبس سطوحي"), 50, C_GOLD, true, true)
	var choices := [[T("Original", "الأصلي"), "e89468"], [T("Night Courier", "طيّار الليل"), "76d4cb"], [T("Lantern Keeper", "حارس الفانوس"), "f3bd61"]]
	for i in choices.size():
		var outfit := i
		var selected: bool = int(Save.settings.courier_outfit) == i
		var b := _button(box, choices[i][0] + (T(" · Equipped", " · لابسه") if selected else ""), func():
			Save.settings.courier_outfit = outfit
			main.nour.outfit = outfit
			Save.save_settings()
			main.nour.queue_redraw()
			show_outfits())
		b.add_theme_color_override("font_color", Color(choices[i][1]))
	_button(box, T("Back", "رجوع"), show_title)
	_focus_first()

func _toggle_fullscreen() -> void:
	var mode := DisplayServer.window_get_mode()
	if mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)

func show_credits(back: Callable) -> void:
	var box := _open("credits", func(): show_credits(back), back)
	_label(box, T("Sotouhy", "سطوحي"), 58, C_GOLD, true, true)
	_label(box, T("Credits", "فريق العمل"), 25, C_DIM, false, true)
	var art := StoryArt.new()
	art.scene = "downtown"
	art.custom_minimum_size = Vector2(600, 180)
	art.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(art)
	for name in [T("Hisham Mohsen", "هشام محسن"), "Claude", "ChatGPT"]:
		_label(box, name, 23, C_TEXT, false, true)
	_button(box, T("Back", "رجوع"), back)
	_focus_first()

func show_practice(back := Callable()) -> void:
	if not back.is_valid():
		back = show_run_menu
	var box := _open("practice", func(): show_practice(back), back)
	_label(box, T("Weapon practice", "تجربة السلاح"), 52, C_GOLD, true, true)
	_label(box, T("Try weapons and Noor skills against targets at three distances.", "جرّب الأسلحة ومهارات النور على تلات أهداف بمسافات مختلفة."), 17, C_DIM, false, true)
	var weapons: Array = main.combat.weapon_ids()
	var weapon_catalog: Dictionary = main.combat.WEAPONS.merged(main.combat.SECONDS)
	var skills: Array = [""] + main.combat.SKILLS.keys()
	var loadout := _grid(box, 2)
	var weapon_picker := _practice_picker(loadout, "PracticeWeapon1", T("Weapon 1", "السلاح الأول"), weapons, weapon_catalog, main.nour.weapon)
	var alt_weapon_picker := _practice_picker(loadout, "PracticeWeapon2", T("Weapon 2", "السلاح التاني"), [""] + weapons, weapon_catalog, main.nour.weapon_alt)
	var skill_picker := _practice_picker(loadout, "PracticeSkill1", T("Noor skill 1", "مهارة النور الأولى"), skills, main.combat.SKILLS, main.nour.skill)
	var alt_skill_picker := _practice_picker(loadout, "PracticeSkill2", T("Noor skill 2", "مهارة النور التانية"), skills, main.combat.SKILLS, main.nour.skill_alt)
	_button(box, T("Enter practice room", "ادخل أوضة التجربة"), func():
		main.start_practice(weapon_picker.get_selected_metadata(), "",
			alt_weapon_picker.get_selected_metadata(), skill_picker.get_selected_metadata(), alt_skill_picker.get_selected_metadata()))
	_button(box, T("Back", "رجوع"), back)
	_focus_first()

func _practice_picker(parent: Container, picker_name: String, caption: String, ids: Array, gear: Dictionary, current: String) -> OptionButton:
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(column)
	_label(column, caption, 18, C_TEXT)
	var picker := OptionButton.new()
	picker.name = picker_name
	for id in ids:
		picker.add_item(T("Empty", "فاضي") if id == "" else T(gear[id].name, gear[id].ar))
		picker.set_item_metadata(picker.item_count - 1, id)
	picker.select(maxi(0, ids.find(current)))
	column.add_child(picker)
	return picker

# ---------------------------------------------------------------- Teta's challenges (main.HEAT, Godot only)

func show_challenges(focus_id := "", back := Callable()) -> void:
	if not back.is_valid():
		back = show_title
	var box := _open("challenges", func(): show_challenges(focus_id, back), back)
	_label(box, T("Teta's challenges", "تحديات تيتا"), 44, C_GOLD, true, true)
	var h: Array = main.heat_on()
	_label(box, T("Make the night harder on purpose. Each challenge adds 20%% to your score. Normal runs only: the daily city stays the same for everyone. Score now: ×%.1f" % main.heat_mul(h),
		"صعّب الليلة بمزاجك. كل تحدي بيزوّد السكور عشرين في المية. في الجولات العادية بس: مدينة النهارده زي ما هي للكل. السكور دلوقتي: ×%.1f" % main.heat_mul(h)), 18, C_TEXT, false, true)
	var focus_btn: Button = null
	for c in main.HEAT:
		var id: String = c.id
		var b := _card(box, "", T("On", "شغّال") if h.has(id) else T("Off", "مقفول"), T(c.n[0], c.n[1]), T(c.d[0], c.d[1]), T("+20% score", "+20% سكور"), false, func():
			main.toggle_heat(id)
			Audio.sfx("pick")
			show_challenges(id, back))
		if id == focus_id:
			focus_btn = b
	_button(box, T("Start a run", "ابدأ جولة"), func(): main.start_run(false))
	_button(box, T("Back", "رجوع"), back)
	if focus_btn:
		await get_tree().process_frame
		if is_instance_valid(focus_btn):
			focus_btn.grab_focus()
	else:
		_focus_first()

# ---------------------------------------------------------------- workshop (META_DEF, spent with banked noor)

func show_workshop(focus_id := "") -> void:
	var box := _open("workshop", func(): show_workshop(), show_title)
	_label(box, T("Teta's workshop", "ورشة تيتا"), 44, C_GOLD, true, true)
	_label(box, T("Noor you bank by delivering buys upgrades that last for every run. Banked noor: %d" % Save.meta.noor,
		"النور اللي بتشيله لما توصّل بيشتري حاجات بتفضل معاك في كل جولة. النور المتشال: %d" % Save.meta.noor), 18, C_TEXT, false, true)
	var g := _grid(box, 2)
	var focus_btn: Button = null
	var catalog := preload("res://scripts/workshop_gear.gd")
	var gear := catalog.GEAR
	var section := ""
	for m in main.META_DEF:
		if gear.has(m.id):
			var next_section := "throws" if gear[m.id].has("cd") else "weapons"
			if section != next_section:
				section = next_section
				var heading := T("Rooftop weapons", "أسلحة السطوح") if section == "weapons" else T("Throwables", "رميات")
				_label(box, heading, 28, C_GOLD, true, true)
				g = _grid(box, 2)
		var lv: int = Save.ml(m.id)
		var maxed: bool = lv >= m.max
		var cost: int = 0 if maxed else int(m.cost[lv])
		var tag := T("Level %d/%d" % [lv, m.max], "مستوى %d/%d" % [lv, m.max]) if m.max > 1 else (T("Owned", "عندك") if maxed else T("Unlock", "افتح"))
		var cost_t := T("Done", "خلاص") if maxed else T("%d noor" % cost, "%d نور" % cost)
		var def: Dictionary = m
		var b := _card(g, m.g, tag, nm(m), dsc(m), cost_t, maxed or Save.meta.noor < cost, func():
			if Save.buy(def):
				Audio.sfx("pick")
				main.check_workshop()
				show_workshop(def.id))
		if gear.has(m.id):
			b.icon = catalog.icon_texture(m.id)
			b.add_theme_constant_override("icon_max_width", 40)
			b.expand_icon = true
			b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		if m.id == focus_id:
			focus_btn = b
	_button(box, T("Back", "رجوع"), show_title)
	if focus_btn and not focus_btn.disabled:
		await get_tree().process_frame
		if is_instance_valid(focus_btn):
			focus_btn.grab_focus()
	else:
		_focus_first()

# ---------------------------------------------------------------- settings (SET on the web)

func show_settings(back: Callable, focus_k := "") -> void:
	var box := _open("settings", func(): show_settings(back, focus_k), func(): back.call())
	_label(box, T("Settings", "الإعدادات"), 44, C_GOLD, true, true)
	var S: Dictionary = Save.settings
	var on := func(v): return T("On", "شغّال") if v else T("Off", "مقفول")
	var items := [
		["music", T("Music volume", "صوت المزيكا"), "%d%%" % S.music, T("How loud the radio plays.", "الراديو عالي قد إيه."), func(): S.music = (S.music + 25) % 125],
		["sfx", T("Sound effects", "صوت المؤثرات"), "%d%%" % S.sfx, T("Hits, jumps and pickups.", "الضرب والنط والحاجات اللي بتلمّها."), func(): S.sfx = (S.sfx + 25) % 125],
		["shake", T("Screen shake", "هزّة الشاشة"), "%d%%" % S.shake, T("Lower it if the camera makes you dizzy.", "قلّلها لو الكاميرا بتدوّخك."), func(): S.shake = 50 if S.shake == 100 else (0 if S.shake == 50 else 100)],
		["station", T("Radio station", "محطة الراديو"), T(Audio.STATION_NAME[Audio.station()][0], Audio.STATION_NAME[Audio.station()][1]), T("Teta's radio. You can also press N (or L3) while playing.", "راديو تيتا. وكمان تقدر تدوس N (أو L3) وإنت بتلعب."), func(): Audio.next_station()],
		["flash", T("Reduced flashing", "تقليل الوميض"), on.call(S.flash), T("Softer hit flashes and no blinking.", "وميض أهدى في الضرب ومفيش رمش."), func(): S.flash = not S.flash],
		["light", T("Light graphics", "رسومات خفيفة"), on.call(S.light), T("No fog, light rays, glow or dust. Faster on old phones and laptops.", "من غير شبورة ولا أشعة ولا توهّج ولا تراب. أسرع على الموبايلات واللابتوبات القديمة."), func(): S.light = not S.light],
		["rumble", T("Controller rumble", "اهتزاز الدراع"), on.call(S.rumble), T("Vibration on Xbox and PlayStation pads.", "الاهتزاز في دراعات Xbox وPlayStation."), func():
			S.rumble = not S.rumble
			if S.rumble: Controls.rumble(0.4, 0.4, 150)],
		["tips", T("Tips", "نصايح"), on.call(S.tips), T("Short tips the first time a move or a new afreet matters. Each shows once.", "نصايح قصيرة أول مرة حركة أو عفريت جديد يفرق. كل واحدة بتظهر مرة واحدة."), func(): S.tips = not S.tips],
		["tells", T("Attack warnings", "تحذير الضربات"), on.call(S.tells), T("A ! over an afreet that's about to attack.", "علامة ! فوق العفريت اللي هيضرب."), func(): S.tells = not S.tells],
		["cb", T("Colour-blind friendly", "مناسب لعمى الألوان"), on.call(S.cb), T("Bars and warnings in colours that stay clear with red-green colour blindness, and a white ring round an afreet about to attack.", "البارات والتحذيرات بألوان واضحة لو عندك عمى ألوان أحمر وأخضر، ودايرة بيضا حوالين العفريت اللي هيضرب."), func(): S.cb = not S.cb],
		["fps", T("Show FPS", "اعرض الـFPS"), on.call(S.fps), T("Frames per second in the corner, to check how smooth it runs.", "عدد الفريمات في الثانية في الركن، عشان تشوف اللعبة ناعمة قد إيه."), func(): S.fps = not S.fps],
		["assist", T("Damage taken (assist)", "الضرر اللي بيجيلك (مساعدة)"), ["100%", "75%", "50%"][int(S.get("assist", 0))], T("Take less damage from afareet, falls and traps. Your score stays the same.", "خد ضرر أقل من العفاريت والوقعات والفخاخ. السكور بتاعك زي ما هو."), func(): S.assist = (int(S.get("assist", 0)) + 1) % 3],
		["speed", T("Game speed (assist)", "سرعة اللعبة (مساعدة)"), "%d%%" % S.speed, T("Slow the whole game down if fights feel too fast.", "بطّأ اللعبة كلها لو الخناقات سريعة عليك."), func(): S.speed = 85 if S.speed == 100 else (70 if S.speed == 85 else 100)],
	]
	var focus_btn: Button = null
	for it in items:
		var f: Callable = it[4]
		var k: String = it[0]
		var b := _card(box, "", it[2], it[1], it[3], "", false, func():
			f.call()
			Save.save_settings()
			show_settings(back, k))
		if k == focus_k:
			focus_btn = b
	_button(box, T("Fullscreen / windowed", "ملء الشاشة / نافذة"), _toggle_fullscreen).action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	if not OS.has_feature("web") and not OS.has_feature("mobile"):
		var resolution_row := _row(box)
		_label(resolution_row, T("Render resolution", "دقّة العرض"), 18, C_TEXT)
		var res := OptionButton.new()
		for dimensions in main.DISPLAY_SIZES:
			res.add_item("%d × %d" % [dimensions.x, dimensions.y])
		res.select(main.display_size_index())
		resolution_row.add_child(res)
		res.item_selected.connect(func(index: int) -> void:
			Save.settings.display_size = index
			Save.save_settings()
			main.apply_display_quality())
	_button(box, T("Keyboard bindings and controller layout", "زراير الكيبورد وتوزيع الدراع"), func(): show_controls(func(): show_settings(back, focus_k)))
	_button(box, T("Export the run log (CSV)", "صدّر سجل الجولات (CSV)"), func():
		var p: String = Save.export_csv()
		_label(box, T("Saved %d runs to %s" % [Save.meta.get("log", []).size(), p], "اتحفظ %d جولة في %s" % [Save.meta.get("log", []).size(), p]), 15, C_DIM))
	_button(box, T("Back", "رجوع"), func(): back.call())
	if focus_btn:
		await get_tree().process_frame
		if is_instance_valid(focus_btn):
			focus_btn.grab_focus()
	else:
		_focus_first()

# ---------------------------------------------------------------- stats and achievements (Godot only)

const StatsView = preload("res://scenes/stats_view.gd")

func show_stats() -> void:
	var box := _open("stats", show_stats, show_title)
	_label(box, T("Your stats", "إحصائياتك"), 44, C_GOLD, true, true)
	var row := _row(box)   # buttons at the top, so the focused button keeps the charts in view
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	_button(row, T("Back", "رجوع"), show_title)
	_button(row, T("Export the run log (CSV)", "صدّر سجل الجولات (CSV)"), func():
		var p: String = Save.export_csv()
		_label(box, T("Saved to %s. Open it in Excel, Power BI or Tableau." % p, "اتحفظ في %s. افتحه في Excel أو Power BI أو Tableau." % p), 15, C_DIM, false, true))
	var sv := StatsView.new()
	sv.rows = Save.meta.get("log", [])
	if Save.meta.has("best_route_v1") or sv.rows.any(func(entry): return int(entry.get("route_policy_version", 0)) > 0):
		_label(box, T("Campaign best · %d" % int(Save.meta.get("best_route_v1", 0)),
			"أحسن سكور في الحملة · %d" % int(Save.meta.get("best_route_v1", 0))), 18, C_TEXT)
		_label(box, T("Legacy best · %d" % int(Save.meta.get("best", 0)),
			"أحسن سكور في النظام القديم · %d" % int(Save.meta.get("best", 0))), 18, C_TEXT)
		var score_filter := OptionButton.new()
		score_filter.add_item(T("Campaign scores", "سكور الحملة"), StatsView.ScoreMode.CAMPAIGN)
		score_filter.add_item(T("Legacy scores", "سكور النظام القديم"), StatsView.ScoreMode.LEGACY)
		score_filter.add_item(T("Daily City scores", "سكور مدينة النهارده"), StatsView.ScoreMode.DAILY)
		sv.score_mode = StatsView.ScoreMode.CAMPAIGN
		score_filter.item_selected.connect(func(index: int):
			sv.score_mode = score_filter.get_item_id(index)
			sv.queue_redraw())
		box.add_child(score_filter)
	sv.causes_ar = main.causes_ar
	sv.districts = main.data.districts.map(func(d): return [d.name, d.ar])
	box.add_child(sv)
	_beast_guide(box)
	var got: Dictionary = Save.meta.get("ach", {})
	_label(box, T("Achievements %d / %d" % [got.size(), Save.ACH.size()], "الإنجازات %d / %d" % [got.size(), Save.ACH.size()]), 28, C_GOLD, true, true)
	var g := _grid(box, 2)
	for a in Save.ACH:
		var has := got.has(a.id)
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		g.add_child(v)
		_label(v, ("★ " if has else "☆ ") + T(a.n[0], a.n[1]) + (("  ·  " + str(got[a.id])) if has else ""), 19, C_GOLD if has else C_DIM)
		_label(v, T(a.d[0], a.d[1]), 15, C_TEXT if has else C_DIM)
	_focus_first()

## the afareet guide (Godot only): every kind you've met, how many you've beaten, and how to fight it.
## Kills come from Save.meta.beasts, "met" from Save.meta.met (main._bank_beasts fills both when a run ends).
const BEASTS := [
	{id = "smoke", n = ["Smoke afreet", "عفريت دخان"], d = ["Paces the roof and lunges when you're close. Roll through the lunge, then hit its back.", "بيلف على السطح ويهجم لما تقرّب. اعمل رول من الهجمة واضربه من ضهره."]},
	{id = "lantern", n = ["Possessed lantern", "فانوس ملبوس"], d = ["Hangs back in the air and shoots fire at you. Close the gap fast, or use a second weapon.", "بيقف بعيد في الهوا ويضرب عليك نار. قرّب بسرعة، أو استعمل سلاح تاني."]},
	{id = "shisha", n = ["Shisha afreet", "عفريت شيشة"], d = ["Keeps its distance and blows slow smoke rings that hang in the air. Weave between them.", "بيبعد عنك وينفخ حلقات دخان بطيئة بتفضل في الهوا. اتمايل بينها وقرّب."]},
	{id = "ghoul", n = ["Tank ghoul", "غول الخزان"], d = ["Winds up and slams the floor, and nothing knocks it back while it does. Back off, then hit it after the slam.", "بيرفع إيده ويخبط الأرض، ومافيش حاجة بتزقّه وهو بيعمل كده. ابعد، واضربه بعد الخبطة."]},
	{id = "spark", n = ["Spark afreet", "عفريت الكهربا"], d = ["Tangled power cables that send a spark along the floor. Jump the spark and close in.", "سلوك كهربا متلخبطة بتبعت شرارة على الأرض. نط فوق الشرارة وقرّب."]},
	{id = "salawa", n = ["The Salawa", "السلعوة"], d = ["The creature lowers its shoulders before a long rush. Jump over it and turn while it recovers.", "بتوطّي كتافها قبل ما تندفع. نطّ فوقها ولفّ لها وهي بتاخد نفسها."]},
	{id = "abu_fanous", n = ["Abu Fanous", "أبو فانوس"], d = ["He raises his lantern before sending two staggered flames. Get under the arcs or approach after the second.", "بيرفع فانوسه قبل ما يرمي شعلتين ورا بعض. عَدّي تحت القوس أو قرّب بعد الشعلة التانية."]},
	{id = "jathoom", n = ["Al-Jathoom", "الجاثوم"], d = ["Its shroud ripples before two low rings travel in opposite directions. Jump a ring while the haze fades.", "الكفن بيتموّج قبل دايرتين واطيين يروحوا في اتجاهين. نطّ فوق الدايرة لما الشبورة تخفّ."]},
	{id = "omna_ghoula", n = ["Omna El-Ghoula", "أمنا الغولة"], d = ["She crouches before a heavy leap. Clear the landing or jump above the shock, then strike as she rises.", "بتوطّي قبل نطّة تقيلة. اطلع من مكان نزولها أو انطّ فوق الدبّة، واضربها وهي بتقوم."]},
	{id = "wraith", n = ["Laundry wraith", "عفريت الغسيل"], d = ["A haunted bedsheet that waits above you and drops. Keep moving; if it wraps you, you slow down.", "ملاية ملبوسة بتستناك من فوق وتقع عليك. فضّل متحرك، لو لفّتك هتبطّأ."]},
	{id = "dish", n = ["Satellite dish afreet", "عفريت الدش"], d = ["Turns slowly, aims a red line, then fires a beam at chest height. Jump it, roll through it, or get behind the dish.", "بيلف بالراحة، ويوجّه خط أحمر، وبعدين يضرب شعاع في مستوى صدرك. نط فوقه، أو اعمل رول، أو لف ورا الدش."]},
	{id = "tower", n = ["Haunted pigeon tower", "برج حمام ملبوس"], d = ["A rooftop coop that coos, then sends pigeons diving along a straight line at you. Step out of the line, then break it: it never moves.", "غية فوق السطح بتهدل، وبعدين تبعت حمام ينزل عليك في خط مستقيم. اطلع من الخط، واكسرها: هي مابتتحركش."]},
	{id = "tuktuk", n = ["Phantom tuk-tuk", "توكتوك العفاريت"], d = ["A driverless three-wheeler. Its headlight flickers and it honks before it charges down the roof. Jump over it, then hit it while it's stalled at the end.", "توكتوك من غير سوّاق. نوره بيرعش وبيزمّر قبل ما يجري على السطح. نط من فوقه، واضربه وهو عطلان في الآخر."]},
	{id = "rigl", n = ["Abu Rigl Maslukha", "أبو رجل مسلوخة"], d = ["The bogeyman Teta warned you about. He crouches, leaps at you and stomps where you stood. Run out from under him, then hit him while he catches his breath.", "البعبع اللي تيتا كانت بتخوّفك بيه. بيوطّي، وينط عليك، ويدب مكان ما كنت واقف. اجري من تحته، واضربه وهو بياخد نفسه."]},
	{id = "watch", n = ["El-Ghaffir", "الغفير"], d = ["Guards the door in the middle district. Watch his stick, jump the stomp sparks, and expect him to get angrier at half life.", "واقف على باب الحي اللي في النص. خلّي بالك من العصاية، ونط فوق شرار الدوسة، وهيتعصّب أكتر لما يوصل نص عمره."]},
	{id = "nadaha", n = ["En-Nadaha", "النداهة"], d = ["Waits in Giza on night 2, 4 and so on. Roll to break free when she calls, jump her mist, and step out of the rings before the water rises. Hit her while she rests.", "مستنية في الجيزة في الليلة التانية والرابعة وهكذا. اعمل رول عشان تفلت لما تنادي، ونط فوق الشبورة، واخرج من الدواير قبل ما المية تطلع. اضربها وهي بتريّح."]},
	{id = "boss", n = ["The Great Afreet", "العفريت الكبير"], d = ["Waits on the last roof in Giza. Learn each attack's warning; there's always a moment to strike.", "مستني على آخر سطح في الجيزة. اتعلم علامة كل ضربة، دايمًا فيه لحظة تضرب فيها."]},
]

func _beast_guide(box: Control) -> void:
	var beasts: Dictionary = Save.meta.get("beasts", {})
	var met: Dictionary = Save.meta.get("met", {})
	var n := 0
	for b in BEASTS:
		if met.has(b.id) or int(beasts.get(b.id, 0)) > 0:
			n += 1
	_label(box, T("Afareet guide %d / %d" % [n, BEASTS.size()], "دليل العفاريت %d / %d" % [n, BEASTS.size()]), 28, C_GOLD, true, true).name = "GuideTitle"
	var g := _grid(box, 2)
	for b in BEASTS:
		var k := int(beasts.get(b.id, 0))
		var known: bool = met.has(b.id) or k > 0
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		g.add_child(v)
		if known:
			_label(v, T(b.n[0], b.n[1]) + T("  ·  beaten %d" % k, "  ·  اتغلب %d" % k), 19, C_GOLD)
			_label(v, T(b.d[0], b.d[1]), 15, C_TEXT)
		else:
			_label(v, "???", 19, C_DIM)
			_label(v, T("Not met yet. Keep climbing.", "لسه ماقابلتوش. كمّل طلوع."), 15, C_DIM)

# ---------------------------------------------------------------- the sketchbook and guide (Godot round 28)
## Teta's sketchbook: a pencil portrait and a few lines on every person and afreet you've met, plus a
## guide to how everything works. People you haven't met (and the afareet you haven't seen) stay as "???".

const PEOPLE := [
	{id = "nour", sc = "nour", n = ["Sotouhy", "سطوحي"], d = ["A courier for Tayyara, the fastest on the roofs since he was six. He grew up in Teta Zeinab's flat and learned the city from above: every water tank, every pigeon tower, every gap you can jump.", "مندوب في طيّارة، أسرع واحد على السطوح من وهو عنده ست سنين. اتربّى في شقة تيتا زينب واتعلّم البلد من فوق: كل خزان مية، وكل غية حمام، وكل فجوة تتنط."]},
	{id = "teta", sc = "teta", n = ["Teta Zeinab", "تيتا زينب"], d = ["His grandmother. She knows every story about the afareet, keeps a notebook of them, and always has shai on. Her challenges make the nights harder and the scores bigger.", "جدّته. عارفة كل حكاية عن العفاريت، وشايلة كشكول فيه كل حاجة عنهم، والشاي عندها دايمًا على النار. تحدياتها بتصعّب الليالي وبتكبّر السكور."]},
	{id = "sayed", sc = "sayed", n = ["Am Sayed", "عم سيد"], d = ["Runs the kiosks where you rest between districts, sells perks and haggles at his stall, and pulls the shutter down on the express chests if you're late.", "صاحب الأكشاك اللي بتريّح فيها بين الأحياء، بيبيع المزايا ويفاصل في الفرشة، وبينزّل رولّا صندوق الإكسبريس لو اتأخرت."]},
	{id = "mona", sc = "phone", n = ["Mona", "منى"], d = ["Tayyara's dispatcher. She's a voice on the phone: she sends the orders, the side orders, and a warning when the night turns strange.", "اللي بتشغّل طيّارة. صوت في التليفون: بتبعت الأوردرات، والأوردرات الجانبية، وتنبّهك لما الليلة تقلب غريبة."]},
	{id = "salma", sc = "salma", n = ["Salma", "سلمى"], d = ["A rooftop radio repairer. She builds relays from old receivers so her sister and the next street can hear the same tune.", "بتصلّح الراديوهات فوق السطح. بتعمل محطات من راديوهات قديمة عشان أختها والشارع اللي جنبها يسمعوا نفس اللحن."]},
	{id = "leila", sc = "phone", n = ["Leila", "ليلى"], d = ["Salma's sister. She tests the signal from the next street, where the bakery stays open late.", "أخت سلمى. بتجرّب الإشارة من الشارع اللي جنبهم، عند الفرن اللي بيفضل فاتح للمتأخر."]},
	{id = "cat", sc = "cat", n = ["The roof cats", "قطط السطوح"], d = ["They were here before the afareet and they'll be here after. Stand still and they'll let you pet them.", "كانوا هنا قبل العفاريت وهيفضلوا بعدهم. اقف ساكت وهيسيبوك تدلّعهم."]},
	{id = "mansi", sc = "mansi", n = ["Al-Mansi", "المنسي"], d = ["The Great Afreet on the last roof in Giza. Once he was someone the whole street listened to. Then they stopped, and he forgot his own name.", "العفريت الكبير على آخر سطح في الجيزة. زمان كان حد الشارع كله بيسمعله. بعدين بطّلوا، فنسي اسمه."]},
	{id = "hak", sc = "radio", n = ["The Hakawati", "الحكواتي"], d = ["The storyteller of the roofs, remembered. Teta knew his name all along.", "حكواتي السطوح، لما اتفكر. تيتا كانت عارفة اسمه من الأول."]},
]
const BEAST_SC := {smoke = "a_smoke", lantern = "a_lantern", shisha = "a_shisha", ghoul = "a_ghoul", spark = "a_spark", wraith = "a_wraith",
	salawa = "a_salawa", abu_fanous = "a_abu_fanous", jathoom = "a_jathoom", omna_ghoula = "a_omna_ghoula",
	dish = "a_dish", tower = "a_tower", tuktuk = "a_tuktuk", rigl = "rigl", watch = "ghaffir", nadaha = "nadaha", boss = "mansi"}

## the guide: [title en, title ar, body en, body ar]; {jump}-style keys are filled in with your controls
const GUIDE := [
	["Moving", "الحركة", "{jump} jumps (hold for higher). Press {jump} against a wall to climb it, or jump away to cross a gap. {dash} rolls through attacks, and works once in mid-air (twice with Tuk-tuk burst). Hold {move_down} in the air to fall faster.",
		"{jump} بينط (اضغط كتير عشان تعلى). دوس {jump} وانت لازق في الحيطة عشان تطلع، أو نط بعيد عشان تعدّي فجوة. {dash} بيدحرجك من وسط الضرب، وتقدر تعمله مرة في الهوا (مرتين مع زقّة التوكتوك). اضغط {move_down} في الهوا عشان تنزل أسرع."],
	["Dropping to a lower room", "النزول للأوضة اللي تحت", "Walk into an open rooftop gap to land in the room below without losing life. At a shaft with a thin platform across it, stand on the platform and hold {move_down} to drop through. Underground cisterns and rebar are hazards.",
		"امشي من فتحة في السطح وهتنزل للأوضة اللي تحت من غير ما تخسر صحة. لو فيه منصة رفيعة فوق فتحة النزول، اقف عليها وخليك دايس على {move_down} عشان تنزل من خلالها. الصهاريج تحت الأرض وحديد التسليح بيأذوك."],
	["Fighting", "الضرب", "{attack} swings your weapon in a combo; hold it for a heavy hit. Hit an afreet while it winds up (the !) for a counter. Press {attack} during a dash for a dash strike (×1.5). In the air, hold {move_down} and press {attack} to slam. Roll just as a hit lands for a perfect dodge, which fills mana.",
		"{attack} بيضرب كومبو بسلاحك؛ اضغطه كتير لضربة تقيلة. اضرب العفريت وهو بيجهّز (العلامة !) عشان مرتدّة. دوس {attack} وانت بتزق لزقّة ضاربة (×1.5). في الهوا اضغط {move_down} ودوس {attack} عشان تدبّ. اتدحرج لحظة الضربة لزوغة حلوة بتملا المانا."],
	["Streaks and combos", "السلسلة والكومبو", "Hits in a row build a combo. Kills within 3 seconds of each other build a streak: ×3 pays coins, ×6 pays noor and mana, ×10 brings a zaghrouta that heals you. A hit that lands breaks both.",
		"الضربات ورا بعض بتعمل كومبو. العفاريت اللي بتغلبها في أقل من ٣ ثواني بين كل واحد والتاني بتعمل سلسلة: ×٣ فلوس، ×٦ نور ومانا، ×١٠ زغروطة بترجّعلك صحة. أي ضربة تيجي فيك بتقطع الاتنين."],
	["Weapons and craft marks", "الأسلحة والصنعة", "When you find a weapon, choose {attack} or {weapon_alt}. Replaced gear falls beside you. Many weapons carry a craft mark: Hot burns, Sharp lands critical hits, Heavy increases impact, Lucky earns more coins, and Thirsty restores mana. The gem shows each weapon's mark.",
		"لما تلاقي سلاح، اختار {attack} أو {weapon_alt}. السلاح اللي بتبدّله بينزل جنبك. كتير من الأسلحة عليها صنعة: الحامية بتولّع، المسنونة بتعمل ضربات قاضية، التقيلة بتزقّ أكتر، المبروكة بتطلّع فلوس أكتر، والعطشانة بترجّع مانا. الجوهرة بتوريك صنعة كل سلاح."],
	["Throwing weapons and Noor skills", "أسلحة الرمي ومهارات النور", "Equip a throwing weapon on {attack} or {weapon_alt}. Its cooldown belongs to that slot. Assign Noor skills to {skill} and {skill_alt}. Both skills spend mana.",
		"حطّ سلاح الرمي في {attack} أو {weapon_alt}. كل خانة بتتشحن لوحدها. حطّ مهارات النور على {skill} و{skill_alt}، والاتنين بيصرفوا مانا."],
	["Delivering", "التوصيل", "Find the key, open the locks, and reach a delivery door. Noor is banked when you deliver and unbanked Noor is lost if the run ends. Stand at a kiosk and press {move_down} to travel. {map} opens the map, where you can set a waypoint. When Downtown offers two contract doors, choose Express or Supplies. Express pays 15 gineih immediately on your first delivery of the first night, then 25 on time; far-exit routes add +10 if you finish within 70% of the deadline. On-time Express lights the first relay if the finale has relays. With Supplies, collect the cache for a flask, then receive up to 35 HP and another flask at the finale (maximum three flasks held).",
		"لاقي المفتاح، وافتح الأقفال، ووصل لباب التوصيل. النور بيتحوّش لما توصّل، واللي لسه معاك بيضيع لو الجولة خلصت. اقف عند كشك ودوس {move_down} عشان تتنقّل. {map} بيفتح الخريطة، وتقدر تحط عليها علامة. لما وسط البلد يعرض بابين بعقود، اختار إكسبريس أو تموين. الإكسبريس بيديك 15 جنيه على طول في أول توصيل في أول ليلة، وبعدها 25 لو وصلت في المعاد. في سكك الأبواب البعيدة ليك +10 جنيه لو خلصت في أول 70% من الوقت المحدد. لو سلّمت إكسبريس في المعاد، أول محطة بتتظبط لو النهاية فيها محطات. في التموين لو جمعت المؤن هتاخد قارورة علاج، وفي النهاية ترجع لحد 35 صحة وتاخد قارورة تانية (معاك تلات قوارير بالكتير)."],
	["Risks worth taking", "مخاطرة تستاهل", "A hexed parcel pays big, but one hit ends your night until you beat 8 afareet. The express chest closes when its shutter comes down. A rooftop arena pays a crafted weapon for 3 waves. Mona's side orders pay a tip. Gas cylinders blow up whatever is near them, you included.",
		"الطرد المعمول له عمل بيدفع كتير، بس ضربة واحدة تخلّص ليلتك لحد ما تغلب ٨ عفاريت. صندوق الإكسبريس بيتقفل لما الرولّا تنزل. حلبة السطح بتديك سلاح صنعة بعد ٣ موجات. أوردرات منى الجانبية فيها بقشيش. أنابيب البوتاجاز بتفرقع في أي حاجة جنبها، وإنت منهم."],
	["Little things", "حاجات صغيرة", "Dash through a blank wall to spray graffiti (+6 noor). Pet the roof cats for a bit of life. Boop the roof dogs. Shai heals. Some walls crack: hit them for a secret room.",
		"زق في الحيطة الفاضية عشان ترسم جرافيتي (+٦ نور). دلّع قطط السطوح عشان شوية صحة. اعمل بوب للكلاب. الشاي بيرجّع صحة. فيه حيطان بتشرخ: اضربها تلاقي أوضة سرية."],
	["Nights and districts", "الليالي والأحياء", "Your introduction goes from Downtown through Islamic Cairo to Giza. After that, a night has three to five deliveries. Read the destination on each door. Delivering in certain districts opens more routes for future nights. Use the route journal to see available destinations. Rooftops and regional destinations can also end a night. Daily City keeps its fixed route rules.",
		"المشوار الأول من وسط البلد للقاهرة الإسلامية وبعدين الجيزة. بعدها، الليلة فيها من تلات لخمس توصيلات. اقرا الوجهة على كل باب. التسليم في مناطق معيّنة بيفتح طرق لليالي الجاية. شوف الوجهات المتاحة في خريطة المراسيل. بعض السطوح ووجهات السفر ممكن تخلّص عندها الليلة. مدينة النهارده ليها قواعد مسار ثابتة."],
	["Between runs", "بين الجولات", "Noor you bank buys upgrades in the workshop. Teta's challenges make a run harder for a higher score. The daily city is the same for everyone today. Your stats page charts every run.",
		"النور اللي بتحوّشه بيشتري حاجات من الورشة. تحديات تيتا بتصعّب الجولة وبتكبّر السكور. مدينة النهارده واحدة لكل الناس. صفحة الإحصائيات بترسم كل جولاتك."],
	["Radio and settings", "الراديو والإعدادات", "Switch Teta's radio from Settings or with {radio}. Auto uses the district's music. Settings also has rebinding, reduced flashing, sound controls and difficulty assists. Photo mode is in Pause.",
		"غيّر محطة راديو تيتا من الإعدادات أو بـ {radio}. التلقائي بيشغّل مزيكا الحي. في الإعدادات تقدر تغيّر الأزرار وتقلل الوميض وتظبط الصوت والمساعدة. التصوير في قائمة الوقف."],
	["Salma's rooftop signal", "إشارة سلمى", "Meet Salma in the middle district. Tune two relays marked with turquoise diamonds and return to her for a bonus and a notebook page.",
		"قابل سلمى في الحي التاني. ظبّط محطتين عليهم علامة تركواز على الخريطة وارجعلها عشان البونص وصفحة الكشكول."],
	["District trials", "تحديات الأحياء", "Find the ring marker in Maadi, Helwan, or El-Shobak. Press {move_down} at the signed rooftop. Use its landmark and beat two waves inside the lamp posts for a crafted weapon.",
		"دوّر على علامة الدايرة في المعادي أو حلوان أو الشوبك. دوس {move_down} عند يافطة السطح. استخدم معلم السطح وغلّب موجتين جوّه عواميد النور عشان تاخد سلاح صنعة."],
]

func _keys(txt: String) -> String:
	for a in Controls.REBINDABLE:
		txt = txt.replace("{%s}" % a, Controls.key_name(a))
	return txt

const GEAR_NOTES := {
	stick = ["Balanced three-hit combo.", "تلات ضربات متوازنين."],
	tray = ["Two heavy swings with strong knockback.", "ضربتين تقال بيزقّوا العفاريت بعيد."],
	keys = ["Fast close-range strikes with a critical finisher.", "ضربات قريبة وسريعة وآخر ضربة قاضية."],
	broom = ["Long reach keeps afareet at a distance.", "بتوصل بعيد وبتخلّي العفاريت على مسافة."],
	pan = ["Reflects hostile fireballs during a swing.", "بترجّع كرات النار وانت بتضرب."],
	umbrella = ["Hold jump while falling to glide.", "خليك دايس نط وانت نازل عشان تهبط براحة."],
	kettle = ["Hits leave afareet burning briefly.", "الضربة بتسيب العفريت مولّع شوية."],
	fanous = ["Lights the room and dazzles with its finisher.", "بينوّر المكان وآخر ضربة بتبهر العفاريت."],
	slipper = ["Flies out and returns like a boomerang.", "بيطير ويرجعلك زي البومرانج."],
	cracker = ["Bursts on impact or after a short fuse.", "بيفرقع لما يخبط أو بعد لحظة."],
	ball = ["Bounces off floors and walls and can hit several afareet.", "بتنط من الأرض والحيطان وتخبط كذا عفريت."],
	qulla = ["Splash slows afareet and extinguishes fire.", "طرطشة المية بتبطّأ العفاريت وبتطفي النار."],
}

func _guide_row(box: Control, title: String, detail: String, icon: Texture2D = null) -> void:
	var row := _row(box)
	if icon:
		var picture := TextureRect.new()
		picture.texture = icon
		picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		picture.custom_minimum_size = Vector2(48, 38)
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		row.add_child(picture)
	var labels := VBoxContainer.new()
	labels.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(labels)
	_label(labels, title, 19, C_GOLD)
	_label(labels, detail, 15, C_TEXT)

func _guide_gear(box: Control) -> void:
	for category in [[main.combat.WEAPONS, "Weapons", "الأسلحة", "w"], [main.combat.SECONDS, "Throwables", "الرميات", "s"], [main.combat.SKILLS, "Noor skills", "مهارات النور", "skill"]]:
		_label(box, T(category[1], category[2]), 26, C_GOLD)
		for id in category[0]:
			var item: Dictionary = category[0][id]
			var notes: Array = GEAR_NOTES.get(id, [item.get("d", ""), item.get("dA", "")])
			var body := T(notes[0], notes[1])
			if category[3] == "skill":
				body += T(" · %d mana" % item.cost, " · %d مانا" % item.cost)
			elif item.has("cd"):
				body += T(" · %.1f s recharge" % item.cd, " · %.1f ثانية للشحن" % item.cd)
			var index: int = main.combat._item_icon({kind = category[3], id = id})
			var icon: Texture2D = null
			if WorkshopGear.GEAR.has(id):
				icon = WorkshopGear.icon_texture(id)
			elif index >= 0:
				var atlas := AtlasTexture.new()
				atlas.atlas = main.combat.tex_icons2 if index >= 100 else main.combat.tex_icons
				atlas.region = Rect2((index % 100) * 14, 0, 14, 14)
				icon = atlas
			_guide_row(box, T(item.name, item.ar), body, icon)
	_label(box, T("Craft marks", "الصنعة"), 26, C_GOLD)
	for mark in main.combat.MARKS.values():
		_guide_row(box, T(mark.n, mark.a), T(mark.d[0], mark.d[1]))

func _guide_progress(box: Control) -> void:
	for category in [[main.PERKS, "Kiosk perks", "مزايا الكشك"], [main.SHOP, "Stall items", "حاجات الفرشة"], [main.META_DEF, "Workshop upgrades", "ترقيات الورشة"]]:
		_label(box, T(category[1], category[2]), 26, C_GOLD)
		for item in category[0]:
			_guide_row(box, nm(item), dsc(item))
	_label(box, T("Teta's challenges", "تحديات تيتا"), 26, C_GOLD)
	for challenge in main.HEAT:
		_guide_row(box, T(challenge.n[0], challenge.n[1]), T(challenge.d[0], challenge.d[1]))
	_label(box, T("Achievements", "الإنجازات"), 26, C_GOLD)
	for achievement in Save.ACH:
		var status := T("Earned", "اتحقّق") if Save.has_ach(achievement.id) else T("Locked", "مقفول")
		_guide_row(box, T(achievement.n[0], achievement.n[1]) + " · " + status, T(achievement.d[0], achievement.d[1]))

func _sketch_row(box: Control, scene: String, title: String, body: String, known: bool) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	box.add_child(row)
	var art := StoryArt.new()
	art.scene = scene if known else "skyline"
	art.custom_minimum_size = Vector2(240, 100)
	art.clip_contents = true
	art.layout_direction = Control.LAYOUT_DIRECTION_LTR
	art.modulate = Color.WHITE if known else Color(1, 1, 1, 0.35)
	row.add_child(art)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(v)
	_label(v, title if known else "???", 20, C_GOLD if known else C_DIM)
	_label(v, body if known else T("Not met yet. Keep climbing.", "لسه ماقابلتوش. كمّل طلوع."), 15, C_TEXT if known else C_DIM)

func person_known(id: String) -> bool:
	match id:
		"mansi", "hak": return Save.has_ach("boss")
		"cat": return int(Save.meta.get("cats", 0)) > 0
		"salma": return Save.meta.get("story", []).has("salma") or int(main.run.get("signals", {}).get(main._signal_key(), 0)) > 0
		"leila": return Save.meta.get("story", []).has("salma")
		"mona", "sayed", "teta", "nour": return true
	return false

const DistrictCast := preload("res://scripts/district_afareet.gd")
const DistrictEnemySketch := preload("res://scenes/district_enemy_sketch.gd")

func _enemy_sketch(box: Control, style: int, title: String, description: String) -> void:
	var portrait := DistrictEnemySketch.new()
	portrait.name = "EnemySketch%d" % style
	portrait.style = style
	_enemy_entry(box, portrait, title, description, true)

func _classic_enemy_sketch(box: Control, id: String, title: String, description: String, known: bool) -> void:
	var portrait := StoryArt.new()
	portrait.scene = BEAST_SC.get(id, "skyline") if known else "skyline"
	portrait.notebook_portrait = true
	portrait.name = "LegacyEnemySketch_" + id
	portrait.modulate = Color.WHITE if known else Color(1, 1, 1, 0.55)
	_enemy_entry(box, portrait, title, description, known)

func _enemy_entry(box: Control, portrait: Control, title: String, description: String, known: bool) -> void:
	var row := _row(box)
	portrait.custom_minimum_size = Vector2(190, 118)
	portrait.clip_contents = true
	portrait.layout_direction = Control.LAYOUT_DIRECTION_LTR
	portrait.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(portrait)
	var captions := VBoxContainer.new()
	captions.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	captions.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(captions)
	_label(captions, title if known else "???", 21, C_GOLD if known else C_DIM)
	_label(captions, description if known else T("Not met yet. Keep climbing.", "لسه ماقابلتوش. كمّل طلوع."), 16, C_TEXT if known else C_DIM)

func _district_enemy_guide(box: Control) -> void:
	_label(box, T("District afareet", "عفاريت الأحياء"), 31, C_GOLD, true)
	for id in DistrictCast.CAST.size():
		var enemy: Array = DistrictCast.CAST[id]
		var area: Dictionary = main.data.districts[id]
		_enemy_sketch(box, id, T(enemy[0], enemy[1]) + " · " + T(area.name, area.ar), T(enemy[5], enemy[6]))
		if DistrictCast.STORIES.has(id):
			var story: Array = DistrictCast.STORIES[id]
			_label(box, T(story[0], story[1]), 16, C_TEXT)
	_label(box, T("Wildlife and special encounters", "الحيوانات والمواجهات الخاصة"), 28, C_GOLD, true)
	_enemy_sketch(box, 14, T("Baladi dog", "كلب بلدي"), T("A bark is the wind-up. Step back or roll past the lunge.", "النبحة قبل الهجمة. ارجع خطوة أو اعمل رول من جنب الكلب."))
	_enemy_sketch(box, 15, T("Rooftop pigeons", "حمام السطوح"), T("Perched pigeons can aim a dive. Move as they spread their wings.", "الحمام الواقف ممكن ينزل عليك. اتحرك لما يفتح جناحاته."))
	_enemy_sketch(box, 16, T("Ardi", "ارضي"), T("The ground trembles before his shockwave. Get clear when he raises his arms.", "الأرض بتتهز قبل الضربة. ابعد أول ما يرفع دراعاته."))
	_enemy_sketch(box, 17, T("The Heavyweight", "العنتيل"), T("Clear the first wave under the scaffold, then bait his slam and move in after it.", "خلّص الموجة الأولى تحت السقالة، واستدرجه يضرب الأرض وقرّب بعدها."))
	_label(box, T("Finale guardians", "حرّاس النهايات"), 28, C_GOLD, true)
	var finale_specs: Dictionary = preload("res://scripts/finale_afareet.gd").GUARDS
	for key in finale_specs:
		var boss: Array = finale_specs[key]
		_enemy_sketch(box, int(boss[4]) + 8, T(boss[0], boss[1]), T("Its attack pattern changes below half life. Watch the next wind-up.", "شكل هجماته بيتغيّر بعد نص الصحة. ركّز في التحضير اللي بعده."))

func show_sketchbook(tab := "people", back := Callable()) -> void:
	if not back.is_valid():
		back = show_title
	var box := _open("sketchbook", func(): show_sketchbook(tab, back), back)
	_label(box, T("Teta's sketchbook", "كراسة رسم تيتا"), 44, C_GOLD, true, true)
	var row := _row(box)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	var active := ""
	for tb in [["people", "People", "الناس"], ["afareet", "Afareet", "العفاريت"], ["guide", "Guide", "الدليل"], ["gear", "Gear", "العِدّة"], ["progress", "Progress", "التقدّم"]]:
		var caption := ("● " if tab == tb[0] else "") + T(tb[1], tb[2])
		var b := _button(row, caption, func(): show_sketchbook(tb[0], back))
		b.name = "Tab_" + tb[0]
		if tab == tb[0]:
			active = caption
	_button(row, T("Back", "رجوع"), back)
	match tab:
		"people":
			var n := PEOPLE.filter(func(p): return person_known(p.id)).size()
			_label(box, "%d / %d" % [n, PEOPLE.size()], 16, C_DIM, false, true)
			for p in PEOPLE:
				_sketch_row(box, p.sc, T(p.n[0], p.n[1]), T(p.d[0], p.d[1]), person_known(p.id))
		"afareet":
			var beasts: Dictionary = Save.meta.get("beasts", {})
			var met: Dictionary = Save.meta.get("met", {})
			var n2 := BEASTS.filter(func(b): return met.has(b.id) or int(beasts.get(b.id, 0)) > 0).size()
			_label(box, "%d / %d" % [n2, BEASTS.size()], 16, C_DIM, false, true)
			for b in BEASTS:
				var k := int(beasts.get(b.id, 0))
				var known: bool = met.has(b.id) or k > 0
				_classic_enemy_sketch(box, b.id, T(b.n[0], b.n[1]) + T("  ·  beaten %d" % k, "  ·  اتغلب %d" % k), T(b.d[0], b.d[1]), known)
			_district_enemy_guide(box)
		"gear":
			_guide_gear(box)
		"progress":
			_guide_progress(box)
		_:
			var catalog_links := _row(box)
			catalog_links.alignment = BoxContainer.ALIGNMENT_CENTER
			_button(catalog_links, T("All gear and skills", "كل العِدّة والمهارات"), func(): show_sketchbook("gear", back))
			_button(catalog_links, T("Upgrades and achievements", "الترقيات والإنجازات"), func(): show_sketchbook("progress", back))
			for gd in GUIDE:
				_label(box, T(gd[0], gd[1]), 22, C_GOLD)
				_label(box, _keys(T(gd[2], gd[3])), 16, C_TEXT)
	_focus_first(active)

# ---------------------------------------------------------------- controls (Godot only: rebind the keyboard)

var _waiting := ""   # the action waiting for a new key, or ""

func show_controls(back: Callable, focus_a := "") -> void:
	var box := _open("controls", func(): show_controls(back, focus_a), func(): back.call())
	_label(box, T("Controls", "التحكم"), 44, C_GOLD, true, true)
	_label(box, T("Select an action and press a new keyboard key. Esc cancels. Controller layout is fixed.", "اختار حركة ودوس زرار جديد في الكيبورد. Esc يلغي. زراير الدراع ثابتة."), 16, C_DIM, false, true)
	var g := _grid(box, 2)
	var focus_btn: Button = null
	for a in Controls.REBINDABLE:
		var act: String = a
		var nm: Array = Controls.ACTION_NAME[a]
		var key := T("Press a keyboard key…", "دوس زرار…") if _waiting == a else Controls.key_name(a) + T("  ·  pad: ", "  ·  الدراع: ") + Controls.button_name(a)
		var b := _card(g, "", key, T(nm[0], nm[1]), "", "", false, func():
			_waiting = act
			show_controls(back, act))
		if a == focus_a:
			focus_btn = b
	_button(box, T("Reset keyboard keys", "رجّع الزراير الأصلية"), func():
		Controls.reset_keys()
		Audio.sfx("blip")
		show_controls(back))
	_button(box, T("Back", "رجوع"), func(): back.call())
	if focus_btn:
		await get_tree().process_frame
		if is_instance_valid(focus_btn):
			focus_btn.grab_focus()
	else:
		_focus_first()

## while an action waits for its key, the next key press is the new key (before the buttons see it)
func _input(e: InputEvent) -> void:
	if _waiting == "" or page != "controls" or not e.is_pressed() or e.is_echo():
		return
	if not e is InputEventKey:
		return
	get_viewport().set_input_as_handled()
	var a := _waiting
	_waiting = ""
	if e.physical_keycode != KEY_ESCAPE:
		Controls.rebind(a, e.physical_keycode)
		Audio.sfx("pick")
	_redraw.call()

# ---------------------------------------------------------------- pause

func show_pause() -> void:
	var box := _open("pause", show_pause, func(): main.resume())
	if main.dispatch_step >= 0:
		_label(box, T("Rescue briefing", "مشوار الإنقاذ"), 52, C_GOLD, true, true)
		_button(box, T("Resume", "كمّل"), func(): main.resume())
		_button(box, T("Settings", "الإعدادات"), func(): show_settings(show_pause))
		_button(box, T("Back to title", "ارجع للبداية"), func(): main.to_title())
		_focus_first()
		return
	if main.practice:
		_label(box, T("Weapon practice", "تجربة السلاح"), 52, C_GOLD, true, true)
		_button(box, T("Resume practice", "كمّل التجربة"), func(): main.resume())
		_button(box, T("Change loadout", "غيّر السلاح"), func(): show_practice(show_pause))
		_button(box, T("Back to title", "ارجع للبداية"), func(): main.to_title())
		_focus_first()
		return
	_label(box, T("Paused", "استراحة"), 52, C_GOLD, true, true)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.custom_minimum_size.x = 380
	col.add_theme_constant_override("separation", 10)
	if not main.run.is_empty():   # how this run is going (Godot only), above the buttons
		var r: Dictionary = main.run
		var D: Dictionary = main.data.districts[main.di]
		var secs := int(r.time)
		var line := T("Night %d · %s · %d:%02d · %s · %d afareet · %d rooms", "الليلة %d · %s · %d:%02d · %s · %d عفريت · %d أوضة")
		_label(box, line % [main.loop + 1, T(D.name, D.ar), secs / 60, secs % 60, money(main.nour.coins), main.combat.kills, r.rooms], 18, C_DIM, false, true)
		var owned: Array = []
		var k: Dictionary = main.nour.perks
		for pk in main.PERKS:
			var v = k.get(pk.id, null)
			if (v is bool and v) or (pk.id in ["dmg", "spring", "regen"] and v != null and v > 0) or (pk.id == "tip" and k.mult > 1) or (pk.id == "cd" and k.cdMul < 1.0):
				owned.append(T(pk.name, pk.an))
		if not owned.is_empty():
			_label(box, T("Perks: ", "المزايا: ") + "، ".join(owned) if Lang.is_ar() else T("Perks: ", "المزايا: ") + ", ".join(owned), 16, C_DIM, false, true)
	box.add_child(col)
	_button(col, T("Resume", "كمّل"), func(): main.resume())
	_button(col, T("Photo mode", "وضع التصوير"), func(): main.photo.open())
	_button(col, T("District journal", "دفتر المناطق"), func(): show_district_journal(show_pause))
	_button(col, T("Guide", "الدليل"), func(): show_sketchbook("guide", show_pause))
	_button(col, T("Settings", "الإعدادات"), func(): show_settings(show_pause))
	_button(col, T("Give up this run", "سيب الجولة دي"), func(): main.give_up())
	if main.run.get("live", false) and main.can_continue():
		_button(col, T("Save and go to the title", "احفظ وارجع للبداية"), func(): main.to_title())
		_label(col, T("Continue later from the start of this district.", "تقدر تكمّل بعدين من أول الحي ده."), 15, C_DIM, false, true)
	else:
		_button(col, T("Back to the title", "ارجع للبداية"), func(): main.to_title())
	_focus_first()

# ---------------------------------------------------------------- kiosk stop (showKiosk, renderPerks, renderStall)

var stall := {off = 1.0, haggled = false, rerolls = 0, msg = ["", ""]}
var perk_opts: Array = []
var radio: Array = []

func stall_price(it: Dictionary) -> int:
	var step: int = it.get("step", 0) * (stall.rerolls if it.id == "reroll" else 0)
	return roundi((it.cost + step) * (1 + 0.25 * main.loop) * stall.off * (1.0 - 0.1 * Save.ml("friend")))

func show_kiosk(fresh := false) -> void:
	if fresh:
		stall = {off = 1.0, haggled = false, rerolls = 0, msg = main.pick_say("hello")}
		perk_opts = main.roll_perks()
		# the radio at the kiosk: Am Sayed and Mona (showKiosk on the web)
		var S: Dictionary = main.STORY
		radio = []
		if main.run.stage == 0:
			radio.append(S.kiosk.pick_random() if Save.meta.get("kioskSeen", 0) else S.kioskFirst)
			if not main._policy_active():
				radio.append(S.monaRoute)
		elif not main._policy_active():
			radio.append(S.monaGiza)
			radio.append(S.sayedGiza)
		if not Save.meta.get("kioskSeen", 0):
			Save.meta.kioskSeen = 1
			Save.save_meta()
	var box := _open("kiosk", show_kiosk, Callable())
	var run: Dictionary = main.run
	var delivery_status := T("Delivery %d of %d" % [run.stage + 1, run.route.size()],
		"توصيلة %d من %d" % [run.stage + 1, run.route.size()])
	if main._policy_active():
		var delivered: int = run.district_times.size()
		delivery_status = T("%d delivered this night" % delivered, "%d توصيلات اتسلّمت الليلة" % delivered)
	_label(box, delivery_status, 17, C_DIM, false, true)
	_label(box, T("Choose one ability", "اختار قدرة واحدة"), 46, C_GOLD, true, true)
	var next_id: int = run.route[run.stage + 1]
	var destination: String = T("Choose a route", "اختار المشوار") if next_id < 0 		else main.door_destination({to = next_id, final_signal = next_id == 3 and run.get("final_signal", false)})
	var P = main.nour
	_label(box, T("Life %d/%d · Next: %s" % [P.hp, P.max_hp, destination],
		"الصحة %d/%d · الجاية: %s" % [P.hp, P.max_hp, destination]), 18, C_TEXT, false, true)
	var abilities := VBoxContainer.new()
	abilities.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	abilities.custom_minimum_size.x = 620
	abilities.add_theme_constant_override("separation", 10)
	box.add_child(abilities)
	for perk in perk_opts:
		var choice: Dictionary = perk
		var card := _card(abilities, perk.g, T(perk.tag, perk.tA), nm(perk), dsc(perk), "", false, func(): main.pick_perk(choice))
		card.custom_minimum_size.y = 59
		card.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_button(abilities, T("Browse Am Sayed’s stall", "بصّ على بضاعة عم سيد"), show_stall)
	_focus_first()

func show_stall() -> void:
	var right := _open("kiosk_stall", show_stall, show_kiosk)
	_label(right, T("Am Sayed’s stall", "كشك عم سيد"), 46, C_GOLD, true, true)
	_button(right, T("Back to abilities", "ارجع للقدرات"), show_kiosk)
	for line in radio:
		_label(right, say_line(line), 16, Color("9fe8ff"), false, true)
	var P = main.nour
	_label(right, T("In your pocket: ", "في جيبك: ") + money(P.coins), 20, C_GOLD)
	_label(right, T(stall.msg[0], stall.msg[1]), 16, C_DIM)
	for it in main.SHOP:
		var pr := stall_price(it)
		var item: Dictionary = it
		_card(right, it.g, "", nm(it), dsc(it), money(pr), not main.shop_ok(it), func(): _buy(item), P.coins < pr)
	var hag_name := T("Discount: 20% off", "خصم ٢٠٪") if stall.off < 1 else T("Haggle", "فاصِل")
	var hag_d := T("One try per kiosk.", "محاولة واحدة في كل كشك.") if stall.haggled else T("Try for a discount. Maybe.", "جرّب تاخد خصم. يمكن.")
	_card(right, "", "", hag_name, hag_d, "", stall.haggled, func():
		stall.haggled = true
		if randf() < 0.5:
			stall.off = 0.8
			stall.msg = main.pick_say("haggleWin")
		else:
			stall.msg = main.pick_say("haggleLose")
		show_stall())
	_button(right, T("Back to abilities", "ارجع للقدرات"), show_kiosk)
	_focus_first()

func _buy(it: Dictionary) -> void:
	var pr := stall_price(it)
	if not main.shop_ok(it):
		return
	if main.nour.coins < pr:
		Audio.sfx("boop")
		stall.msg = main.pick_say("broke")
		show_stall()
		return
	main.nour.coins -= pr
	main.run.spent += pr
	Audio.sfx("coin")
	if it.id == "reroll":
		stall.rerolls += 1
	var got: String = main.shop_buy(it)
	var c: Array = main.pick_say("bought")
	stall.msg = [c[0] + (" (" + got + ")" if got != "" else ""), c[1] + (" (" + got + ")" if got != "" else "")]
	if it.id == "reroll":
		show_kiosk()
	else:
		show_stall()

func show_routes() -> void:
	if main._policy_active():
		return
	var box := _open("routes", show_routes, Callable())
	_label(box, T("Where to next?", "رايح فين؟"), 44, C_GOLD, true, true)
	for r in main.ROUTES:
		if not main.can_pick_legacy_route(r.d):
			continue
		var D: Dictionary = main.data.districts[r.d]
		var d: int = r.d
		var title: String = (D.ar + " · " + D.name) if Lang.is_ar() else (D.name + " · " + D.ar)
		var trial: Dictionary = main.route_trial(d)
		var detail := T(r.txt, r.txtA)
		if not trial.is_empty():
			detail += "\n" + T(trial.title[0], trial.title[1]) + " · " + T(trial.task[0], trial.task[1])
			detail += "\n" + main.trial_mastery_hint(d)
		_card(box, r.g, T(r.t, r.tA), title, detail, "", false, func(): main.pick_route(d))
	_focus_first()

# ---------------------------------------------------------------- end of a run (showOver)

func show_over(o: Dictionary) -> void:
	var box := _open("over", func(): show_over(o), Callable())
	var won: bool = o.won
	_label(box, T("Night %d complete" % (main.loop + 1), "الليلة %d خلصت" % (main.loop + 1)) if won else T("Order cancelled", "الأوردر اتلغى"), 18, C_DIM, false, true)
	var title: String
	if won:
		title = T("Every order delivered", "كل الأوردرات وصلت يا كبير")
	else:
		title = T(o.cause, main.causes_ar.get(o.cause, o.cause)) if o.cause != "" else T("The package didn't make it", "الشحنة موصلتش")
	_label(box, title, 44, C_GOLD, true, true)
	if o.get("radio", []).size() > 0:
		_label(box, say_line(o.radio), 17, Color("9fe8ff"), false, true)
	if o.get("pages", []).size() > 0:
		_label(box, T("New notebook pages: ", "صفحات جديدة في الكشكول: ") + " · ".join(o.pages), 17, C_GOLD, false, true)
	var g := _grid(box, 5)
	g.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var lost := T(" · %d lost" % o.lost, " · %d ضاع" % o.lost) if o.lost else ""
	var policy_route: bool = o.get("policy_route", false)
	var delivered_text := str(o.delivered) if policy_route else "%d/%d" % [o.delivered, o.route_len]
	var best_context := T("Daily ", "النهارده · ") if o.daily else ""
	if policy_route:
		best_context = T("Campaign ", "الحملة · ")
	for st in [[str(o.score), T("Score", "السكور")], [delivered_text, T("Delivered", "اتوصّل")], [str(o.kills), T("Afareet beaten", "عفاريت اتضربت")],
			[str(o.banked), T("Noor banked", "نور اتشال") + lost], [str(o.best), best_context + (T("new best", "رقم جديد يا معلّم!") if o.is_best else T("best", "أحسن سكور"))]]:
		var v := VBoxContainer.new()
		v.custom_minimum_size.x = 160
		g.add_child(v)
		_label(v, st[0], 30, C_GOLD, false, true)
		_label(v, st[1], 15, C_DIM, false, true)
	# the receipt
	var rc := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("efe4cc"); sb.set_corner_radius_all(4)
	sb.content_margin_left = 18; sb.content_margin_right = 18; sb.content_margin_top = 10; sb.content_margin_bottom = 10
	rc.add_theme_stylebox_override("panel", sb)
	rc.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	rc.custom_minimum_size.x = 520
	box.add_child(rc)
	var lines := VBoxContainer.new()
	rc.add_child(lines)
	for ln in o.receipt:
		var r := HBoxContainer.new()
		lines.add_child(r)
		if ln.is_empty():
			var hr := HSeparator.new()
			hr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			r.add_child(hr)
			continue
		var a := _label(r, ln[0], 15, Color("2a2030"))
		a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		a.autowrap_mode = TextServer.AUTOWRAP_OFF
		a.add_theme_constant_override("outline_size", 0)
		var b := _label(r, ln[1], 15, Color("2a2030"))
		b.autowrap_mode = TextServer.AUTOWRAP_OFF
		b.add_theme_constant_override("outline_size", 0)
	var row := _row(box)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	if won:
		_button(row, T("Next night (harder)", "الليلة اللي بعدها (أصعب)"), func(): main.next_night())
		if not o.daily:
			_button(box, T("Choose a route for next night", "اختار مشوار لليلة الجاية"), func(): show_route_journal(func(): show_over(o), true))
			_button(box, T("Blackout shift · +500 for a full clear", "وردية من غير كهربا · +٥٠٠ لو خلّصت الليلة"), func(): main.next_night(true))
			_label(box, T("The middle district will be without power.", "الكهربا هتقطع في حيّ التوصيلة التانية."), 15, C_DIM, false, true)
		_button(box, T("Credits", "أسماء فريق العمل"), func(): show_credits(func(): show_over(o)))
	_button(row, T("Retry the daily city", "عيد مدينة النهارده") if o.daily else T("Replay this city", "عيد نفس المدينة"), func(): main.replay())
	_button(row, T("New city", "مدينة جديدة"), func(): main.start_run(false))
	_button(row, T("Workshop (%d noor)" % Save.meta.noor, "الورشة (%d نور)" % Save.meta.noor), show_workshop)
	_button(row, T("Export runs (CSV)", "صدّر الجولات (CSV)"), func():
		var p: String = Save.export_csv()
		main.hud.say("Saved the run log to " + p, "اتحفظ سجل الجولات في " + p, 4.0))
	_button(box, T("Back to title", "ارجع للبداية"), func(): main.to_title())
	_focus_first(T("Next night (harder)", "الليلة اللي بعدها (أصعب)") if won else "")

# ---------------------------------------------------------------- story cards (playStory) and Teta's notebook

var _story := {cards = [], i = 0, done = Callable()}

## a radio line: [speaker, English, Arabic] → "Am Sayed: ..." in the current language
func say_line(c: Array) -> String:
	var who: Array = main.WHO.get(c[0], [])
	var text := T(str(c[1]).replace("Abu Saree", "Sotouhy"), str(c[2]).replace("أبو سريع", "سطوحي"))
	return (T(who[0], who[1]) + ": " + text) if not who.is_empty() else text

func play_story(cards: Array, done: Callable) -> void:
	_story = {cards = cards, i = 0, done = done}
	_show_card()

func _show_card() -> void:
	var box := _open("story", _show_card, _story_end)
	var c: Array = _story.cards[_story.i]
	var art := StoryArt.new()
	art.scene = c[3] if c.size() > 3 else SC_OF.get(c[0], "skyline")
	art.custom_minimum_size = Vector2(600, 250)   # the web's 360×150 sketch space, scaled
	art.clip_contents = true
	art.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	art.layout_direction = Control.LAYOUT_DIRECTION_LTR
	box.add_child(art)
	var who: Array = main.WHO.get(c[0], [])
	if not who.is_empty():
		_label(box, T(who[0], who[1]), 22, C_GOLD)
	var l := _label(box, T(str(c[1]).replace("Abu Saree", "Sotouhy"), str(c[2]).replace("أبو سريع", "سطوحي")), 24, C_TEXT if not who.is_empty() else C_DIM)
	l.custom_minimum_size.y = 120
	var row := _row(box)
	var cnt := _label(row, "%d / %d" % [_story.i + 1, _story.cards.size()], 16, C_DIM)
	cnt.autowrap_mode = TextServer.AUTOWRAP_OFF
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(sp)
	_button(row, T("Skip", "تخطّي"), _story_end)
	var last: bool = _story.i >= _story.cards.size() - 1
	var nb := _button(row, T("Yalla", "يلا") if last else T("Next", "اللي بعده"), _story_next)
	Audio.sfx("blip", 0.7)
	await get_tree().process_frame
	if is_instance_valid(nb):   # the card may already be gone (skipped, or closed by the game)
		nb.grab_focus()

func _story_next() -> void:
	_story.i += 1
	if _story.i >= _story.cards.size():
		_story_end()
	else:
		_show_card()

func _story_end() -> void:
	close()
	var d: Callable = _story.done
	_story = {cards = [], i = 0, done = Callable()}
	if d.is_valid():
		d.call()

func show_notebook() -> void:
	var box := _open("notebook", show_notebook, show_title)
	var got: Array = Save.meta.get("story", [])
	_label(box, T("Teta's notebook", "كشكول تيتا"), 44, C_GOLD, true, true)
	_label(box, "%d / %d" % [got.size(), main.PAGES.size()], 18, C_DIM, false, true)
	var g := _grid(box, 2)
	var i := 0
	for p in main.PAGES:
		i += 1
		var has: bool = got.has(p.id)
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		g.add_child(v)
		_label(v, "%d. %s" % [i, T(p.n, p.nA) if has else T("???", "؟؟؟")], 20, C_GOLD if has else C_DIM)
		_label(v, T(p.t, p.tA) if has else T("Locked. ", "مقفولة. ") + T(p.h, p.hA), 16, C_TEXT if has else C_DIM)
	var row := _row(box)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	_button(row, T("Read the prologue again", "اقرا البداية تاني"), func(): play_story(main.STORY.prologue, show_notebook))
	_button(row, T("Back", "رجوع"), show_title)
	_focus_first()

func show_route_journal(back: Callable, plan_next := false) -> void:
	var redraw := func(): show_route_journal(back, plan_next)
	var box := _open("route_journal", redraw, back)
	_label(box, T("Route journal", "خريطة المراسيل"), 44, C_GOLD, true, true)
	var policy_planning: bool = plan_next and main._policy_active()
	if not plan_next or policy_planning:
		_button(box, T("Back", "رجوع"), back)
		_show_policy_atlas(box, policy_planning)
	else:
		var atlas := preload("res://scenes/route_atlas.gd").new()
		atlas.main = main
		box.add_child(atlas)
	if not plan_next and not main._policy_active():
		_label(box, T("After clearing Cairo, choose a regional destination from the results screen.",
			"بعد ما تخلّص القاهرة، اختار وجهة السفر من شاشة النتيجة."), 17, C_DIM, false, true)
	for key in ["11", "12", "13", "3", "signal"]:
		var entry: Dictionary = main.journal_entry(key)
		var finished: bool = not entry.get("cards", []).is_empty()
		var id := 3 if key == "signal" else int(key)
		var district: Dictionary = main.data.districts[id]
		var title := T("Last Call", "اخر ندا") if key == "signal" else T(district.name, district.ar)
		var status := T("Completed", "وصلت") if finished else (T("Discovered", "اتكشفت") if not entry.is_empty() else T("Unexplored", "لسه ما اتكشفتش"))
		var description := T(district.sub, district.subA)
		match key:
			"11": description = T("Via 6th of October · time the harbour swells", "عن طريق ٦ أكتوبر · ظبّط توقيتك مع الموج")
			"12": description = T("Via Fifth Settlement · ridge, wadi and oasis", "عن طريق التجمع الخامس · الجبل والوادي والواحة")
			"13": description = T("Via Helwan or El-Shobak · felucca and temple terraces", "عن طريق حلوان أو الشوبك · فلوكة ومصاطب المعبد")
			"signal": description = T("Via later-night Cairo exits · tune the tower relays", "من أبواب القاهرة في الليالي اللي بعدها · ظبّط محطات البرج")
		_label(box, title + " · " + status, 22, C_TEXT)
		_label(box, description, 17, C_DIM, false, true)
		if finished:
			if not entry.get("shift", "").is_empty():
				_label(box, main.shift_outcome(entry.shift), 17, C_DIM)
		if finished or (plan_next and not policy_planning and main.EgyptRoutes.TRANSFERS.has(id)):
			var choices := _row(box)
			if finished:
				_button(choices, T("Replay ending", "شوف النهاية"), func(): play_story(entry.cards, redraw))
			if plan_next and not policy_planning and main.EgyptRoutes.TRANSFERS.has(id):
				_button(choices, T("Choose " + title, "اختار " + title), func(): main.next_night(false, false, id))
	if plan_next and not policy_planning:
		_button(box, T("Back", "رجوع"), back)
	_focus_first()

func _show_policy_atlas(box: VBoxContainer, plan_next: bool) -> void:
	var policy = main.RoutePolicy
	var discovery := Save.route_discovery()
	var paths: Array = policy.paths([0], policy.freeze(discovery))
	var reached := {}
	var links := {}
	for path in paths:
		for id in path:
			reached[id] = true
		for i in range(path.size() - 1):
			var edge := [path[i], path[i + 1]]
			if not links.has(edge[0]):
				links[edge[0]] = []
			if edge not in links[edge[0]]:
				links[edge[0]].append(edge)
	for id in policy.DISTRICT_COUNT:
		var district: Dictionary = main.data.districts[id]
		var title := T(district.name, district.ar)
		var labels := [T("Available", "متاحة") if reached.has(id) else T("Locked", "مقفولة")]
		if id in discovery.get("delivered_ids", []):
			labels.append(T("Delivered", "تم التسليم"))
		elif id in discovery.get("visited_ids", []):
			labels.append(T("Visited", "اتزارت"))
		var required: Array = Save.DISTRICT_STEPS.get(id, [])
		if not required.is_empty() and Save.district_progress(id).size() >= required.size():
			labels.append(T("Checklist complete", "الأهداف خلصت"))
		_label(box, title + " · " + " · ".join(labels), 19, C_TEXT, false, true)
		for edge in links.get(id, []):
			var target: Dictionary = main.data.districts[edge[1]]
			var kind := T("Local road", "طريق محلي")
			if edge in policy.TRANSFERS:
				kind = T("Regional transfer", "سفر بين المحافظات")
			elif edge in policy.SHORTCUTS or [edge[1], id] in policy.SHORTCUTS:
				kind = T("Highway shortcut", "اختصار على الطريق السريع")
			_label(box, kind + " → " + T(target.name, target.ar), 15, C_DIM, false, true)
		if plan_next and main.can_prefer_route(id, false, main.loop + 1):
			_button(box, T("Choose " + title, "اختار " + title), func(): main.next_night(false, false, id))
	var signal_available: bool = main.can_prefer_route(3, true, main.loop + 1)
	var signal_status := T("Available on a later night", "متاحة في ليلة جاية") if signal_available else T("Locked", "مقفولة")
	_label(box, T("Last Call", "اخر ندا") + " · " + signal_status, 19, C_TEXT, false, true)
	if plan_next and signal_available:
		_button(box, T("Choose Last Call", "اختار اخر ندا"), func(): main.next_night(false, true, 3))

func district_state(district: int) -> String:
	var required: Array = Save.DISTRICT_STEPS.get(district, [])
	var progress := Save.district_progress(district)
	var entry := _district_journal_entry(district)
	if not required.is_empty():
		if progress.size() >= required.size():
			return "complete"
	elif entry.get("cards", []) is Array and not entry.get("cards", []).is_empty():
		return "complete"
	if not progress.is_empty() or not entry.is_empty():
		return "progress"
	return "unvisited"

func district_status_text(district: int) -> String:
	match district_state(district):
		"complete": return T("Complete", "خلصت")
		"progress": return T("In progress", "شغّالة")
	return T("Unvisited", "لسه ما اتزارتش")

func _district_journal_entry(district: int) -> Dictionary:
	var entry: Dictionary = main.journal_entry(str(district))
	if district == 3:
		var signal_entry: Dictionary = main.journal_entry("signal")
		if not signal_entry.is_empty():
			entry = signal_entry
	return entry

func district_objective_cell() -> int:
	if main.state not in ["play", "paused"] or main.practice or not main.run.get("live", false) or main.run.get("daily", false):
		return -1
	if main.room.lv.get("maze", {}).is_empty():
		return -1
	var required: Array = Save.DISTRICT_STEPS.get(main.di, [])
	var progress := Save.district_progress(main.di)
	var step := ""
	for candidate in required:
		if candidate not in progress:
			step = candidate
			break
	if step.is_empty():
		return -1
	var lv: Dictionary = main.room.lv
	var targets: Array = []
	var arena: Dictionary = lv.get("arena", {})
	match step:
		"discovered":
			if main.di == 11:
				var landmark: Dictionary = lv.get("landmark", {})
				if not landmark.is_empty():
					targets.append(main.room.cell_of(landmark.x + landmark.get("w", 0.0) * 0.5, landmark.y))
			elif not main.route_trial(main.di).is_empty() and arena.has("cell"):
				targets.append(arena.cell)
			else:
				for kiosk in lv.kiosks:
					if not kiosk.get("on", false): targets.append(int(kiosk.get("cell", -1)))
		"objective":
			if arena.has("cell"):
				targets.append(arena.cell)
		"collected":
			var prize: Dictionary = arena.get("prize", {})
			if not prize.is_empty() and not prize.get("gone", false):
				targets.append(main.room.cell_of(prize.x, prize.y))
			else:
				for chest in lv.get("chests", []):
					if not chest.get("open", false) and not chest.get("shut", false):
						targets.append(int(chest.get("cell", main.room.cell_of(chest.x, chest.y))))
		"delivered":
			var delivery: Dictionary = main.first_delivery_door()
			if not delivery.is_empty():
				targets.append(int(delivery.get("cell", -1)))
			else:
				for door in lv.get("exits", []): targets.append(int(door.get("cell", -1)))
	var current: int = main.room.cell_of(main.nour.x + main.nour.W * 0.5, main.nour.y + main.nour.H * 0.5)
	for cell in targets:
		var target := int(cell)
		if target >= 0 and target != current and main.hud.map_full.known(target):
			return target
	return -1

func show_district_journal(back: Callable) -> void:
	var redraw := func(): show_district_journal(back)
	var box := _open("district_journal", redraw, back)
	_label(box, T("District journal", "دفتر المناطق"), 46, C_GOLD, true, true)
	var complete := 0
	var active := 0
	var checklist_total := 0
	var checklist_done := 0
	for district in main.data.districts.size():
		var required: Array = Save.DISTRICT_STEPS.get(district, [])
		var progress := Save.district_progress(district)
		if not required.is_empty():
			checklist_total += 1
			checklist_done += int(progress.size() >= required.size())
		var state := district_state(district)
		complete += int(state == "complete")
		active += int(state != "unvisited")
	_label(box, T("%d of %d districts complete · %d visited · checklists %d/%d" % [complete, main.data.districts.size(), active, checklist_done, checklist_total],
		"%d من %d منطقة خلصت · زرت %d · قوائم الأهداف %d/%d" % [complete, main.data.districts.size(), active, checklist_done, checklist_total]), 18, C_DIM, false, true)
	for district in main.data.districts.size():
		var info: Dictionary = main.data.districts[district]
		var required: Array = Save.DISTRICT_STEPS.get(district, [])
		var progress := Save.district_progress(district)
		var state := district_state(district)
		var title := T(info.name, info.ar)
		_label(box, title + " · " + district_status_text(district), 22, C_TEXT)
		if not required.is_empty():
			var checklist_complete: bool = progress.size() >= required.size()
			var reward_line := T("Reward claimed: +%d workshop Noor" % Save.DISTRICT_REWARD, "الجايزة اتاخدت: +%d نور للورشة" % Save.DISTRICT_REWARD) if checklist_complete else T("Reward: +%d workshop Noor" % Save.DISTRICT_REWARD, "الجايزة: +%d نور للورشة" % Save.DISTRICT_REWARD)
			var details := T("Objectives %d/%d · %s" % [progress.size(), required.size(), reward_line],
				"الأهداف %d/%d · %s" % [progress.size(), required.size(), reward_line])
			_label(box, details, 16, C_DIM, false, true)
			if state == "progress":
				_label(box, main.hud._district_objective_text(district, required), 15, C_DIM, false, true)
		elif state != "unvisited":
			_label(box, T("Regional route and ending", "طريق المنطقة ونهايتها"), 16, C_DIM, false, true)
	var target := district_objective_cell()
	if main.state == "paused" and target >= 0:
		var required: Array = Save.DISTRICT_STEPS.get(main.di, [])
		_label(box, T("Current objective · %s" % T(main.data.districts[main.di].name, main.data.districts[main.di].ar),
			"الهدف الحالي · %s" % T(main.data.districts[main.di].name, main.data.districts[main.di].ar)), 20, C_GOLD)
		_label(box, main.hud._district_objective_text(main.di, required), 16, C_DIM, false, true)
		_button(box, T("Mark objective on map & resume", "علّم الهدف على الخريطة وكمّل"), mark_district_objective)
	_button(box, T("Back", "رجوع"), back)
	_focus_first()

func mark_district_objective() -> void:
	var target := district_objective_cell()
	if target < 0 or main.state != "paused":
		return
	main.hud.map_full.set_wp(target)
	main.resume()
	main._open_map(false)
