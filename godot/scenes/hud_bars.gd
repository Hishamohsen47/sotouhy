extends Control
## Full-resolution combat HUD: the life bar (with the pale "trail" that drains behind a hit), the mana bar,
## the weapon / throwable / Noor skill slots with their cooldowns, the combo counter, the boss bar and
## the floating numbers and words from scripts/combat.gd. Port of the HUD parts of draw() on the web.
## Kept left-to-right in Arabic too (it's a picture); the words on it are drawn in the current language.

var main: Node
var tex_icons: Texture2D = preload("res://sprites/icons.png")
var font_en: Font = preload("res://fonts/ComicNeue-Bold.ttf")
var font_ar: Font = preload("res://fonts/BalooBhaijaan2.ttf")
var t := 0.0
var _last_hp := -1
var _hurt_t := 0.0
var _fps_t := 0.0
var _fps := 0

const ICON_W := {stick = 0, tray = 1, keys = 2, broom = 11, pan = 12, umbrella = 1, kettle = 100, fanous = 103}   # 100+ = sprites/icons_godot.png
var tex_icons2: Texture2D = load("res://sprites/icons_godot.png")
const ICON_SKILL := {nova = 5, bolts = 6, ward = 7, flock = 101}
const ICON_THROW := {slipper = 3, cracker = 4, ball = 102, qulla = 104}
const WorkshopGear = preload("res://scripts/workshop_gear.gd")
const DistrictTrials = preload("res://scripts/district_trials.gd")

func _process(dt: float) -> void:
	t += dt
	_hurt_t = maxf(0.0, _hurt_t - dt)
	_fps_t -= dt
	if _fps_t <= 0:
		_fps_t = 0.5
		_fps = int(Engine.get_frames_per_second())
	queue_redraw()

func _draw_loadout(P, C, at: Vector2, touch: bool) -> void:
	var slots := [
		{action = "attack", item = P.weapon, mark = P.mark, spec = C.weapon_spec(P.weapon), icons = ICON_W, cd = P.weapon_slot_cd(0), touch_label = "1"},
		{action = "weapon_alt", item = P.weapon_alt, mark = P.mark_alt, spec = C.weapon_spec(P.weapon_alt), icons = ICON_W, cd = P.weapon_slot_cd(1), touch_label = "2"},
		{action = "skill", item = P.skill, spec = C.SKILLS.get(P.skill, {}), icons = ICON_SKILL, cd = P.skill_cd, touch_label = "1"},
		{action = "skill_alt", item = P.skill_alt, spec = C.SKILLS.get(P.skill_alt, {}), icons = ICON_SKILL, cd = P.skill_alt_cd, touch_label = "2"},
	]
	const SIDE := 40.0
	for index in slots.size():
		var slot: Dictionary = slots[index]
		var panel := Rect2(at + Vector2(index * 46.0 + (4.0 if index >= 2 else 0.0), 0.0), Vector2(SIDE, SIDE))
		var weapon_slot := index < 2
		var skill_slot := not weapon_slot
		var accent := Color("a78a87" if weapon_slot else "7d9bb5")
		draw_rect(panel, Color(0.05, 0.03, 0.08, 0.7))
		draw_rect(panel, Color("ffd79c") if weapon_slot and P.weapon_slot == index else accent, false, 2.0)
		var item: String = slot.item
		if item.is_empty():
			draw_line(panel.get_center() - Vector2(4, 0), panel.get_center() + Vector2(4, 0), Color(accent, 0.6), 2.0)
		elif WorkshopGear.GEAR.has(item):
			WorkshopGear.draw_icon(self, item, panel.get_center(), 2.8)
		else:
			var icon: int = slot.icons.get(item, ICON_THROW.get(item, 0) if weapon_slot else 0)
			var atlas := tex_icons2 if icon >= 100 else tex_icons
			draw_texture_rect_region(atlas, panel.grow(-6.0), Rect2(posmod(icon, 100) * 14, 0, 14, 14))
		var spec: Dictionary = slot.get("spec", {})
		var cooldown_scale: float = P.perks.cdMul if weapon_slot else 1.0
		var cd := clampf(slot.cd / maxf(0.01, float(spec.get("cd", 1.0)) * cooldown_scale), 0.0, 1.0)
		if cd > 0.0:
			draw_rect(Rect2(panel.position.x, panel.end.y - SIDE * cd, SIDE, SIDE * cd), Color(0, 0, 0, 0.55))
		if skill_slot and not spec.is_empty() and P.mana < spec.cost:
			draw_rect(panel, Color(0.2, 0.3, 0.6, 0.35))
		if weapon_slot and item == "motaaded" and P.atk and P.atk.get("slot", 0) == index:
			var weapon: Dictionary = C.WEAPONS[item]
			var duration: float = weapon.get(P.atk.ph, 0.0)
			var remaining := 1.0 - clampf(P.atk.t / maxf(0.01, duration), 0.0, 1.0)
			var bar := Color("8ad7df" if P.atk.ph == "rec" else "efb767")
			draw_rect(Rect2(panel.position + Vector2(2, 34), Vector2(36, 4)), Color("211626"))
			draw_rect(Rect2(panel.position + Vector2(2, 34), Vector2(36 * remaining, 4)), bar)
		var mark: String = slot.get("mark", "")
		if weapon_slot and C.MARKS.has(mark):
			var corner := panel.position + Vector2(34, 6)
			var diamond := PackedVector2Array([corner + Vector2(0, -5), corner + Vector2(5, 0), corner + Vector2(0, 5), corner + Vector2(-5, 0)])
			draw_colored_polygon(diamond, Color(C.MARKS[mark].col))
			diamond.append(diamond[0])
			draw_polyline(diamond, Color("1a1222"), 1.5)
		var badge: String = slot.touch_label if touch else Controls.binding_name(slot.action)
		if not badge.is_empty():
			_text(panel.position + Vector2(0, 52), badge, 13, Color("c8b8d8"), HORIZONTAL_ALIGNMENT_CENTER, SIDE)

## a soft coloured band along every edge of the screen (the low-life and hurt vignette)
func _edges(col: Color, w: float) -> void:
	var c0 := Color(col, 0.0)
	var S := size
	for q in [[Vector2(0, 0), Vector2(S.x, 0), Vector2(S.x, w), Vector2(0, w), true], [Vector2(0, S.y - w), Vector2(S.x, S.y - w), Vector2(S.x, S.y), Vector2(0, S.y), false]]:
		draw_polygon(PackedVector2Array([q[0], q[1], q[2], q[3]]), PackedColorArray([col, col, c0, c0] if q[4] else [c0, c0, col, col]))
	for q in [[Vector2(0, 0), Vector2(w, 0), Vector2(w, S.y), Vector2(0, S.y), true], [Vector2(S.x - w, 0), Vector2(S.x, 0), Vector2(S.x, S.y), Vector2(S.x - w, S.y), false]]:
		draw_polygon(PackedVector2Array([q[0], q[1], q[2], q[3]]), PackedColorArray([col, c0, c0, col] if q[4] else [c0, col, col, c0]))

func _font() -> Font:
	return font_ar if Lang.is_ar() else font_en

func _text(p: Vector2, s: String, size: int, col: Color, align := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0) -> void:
	var f := _font()
	draw_string_outline(f, p, s, align, w, size, 6, Color("1a1222"))
	draw_string(f, p, s, align, w, size, col)

## Measure the real shaped text instead of clipping every floater to 200 pixels.
func _floater_layout(p: Vector2, txt: String, big: bool) -> Dictionary:
	var font_size := 26 if big else 17
	var available := maxf(1.0, size.x - 24.0)
	var f := _font()
	var needed := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	while needed + 8.0 > available and font_size > 1:
		font_size -= 1
		needed = f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var width := minf(available, maxf(80.0, ceilf(needed) + 8.0))
	var left := clampf(p.x - width * 0.5, 12.0, maxf(12.0, size.x - width - 12.0))
	return {x = left, width = width, font_size = font_size}

func _draw() -> void:
	if main == null or main.map_open:
		return
	# Screen-space festive trim stays above the action and between the HUD clusters.
	if main.room.lv.get("event", "") == "ramadan" and main.state == "play":
		var left := size.x * 0.35
		var right := size.x * 0.79
		var line := PackedVector2Array()
		for i in range(13):
			var f := i / 12.0
			line.append(Vector2(lerpf(left, right, f), 5.0 + sin(f * PI) * 9.0))
		draw_polyline(line, Color("5a4445"), 1.4, true)
		var bulbs := [Color("ecc779"), Color("91bd8d"), Color("d38a80"), Color("8db9cc")]
		for i in range(1, 12):
			var lamp := line[i] + Vector2(0, 2.0)
			draw_rect(Rect2(lamp - Vector2(1.5, 0), Vector2(3, 4)), bulbs[i % bulbs.size()])
	var P = main.nour
	var C = main.combat
	# low life: a red edge that beats like a heart; a hit: a short red flash on the edges (both softer with Reduced flashing)
	var soft: bool = Save.settings.get("flash", false)
	var cb: bool = Save.settings.get("cb", false)   # colour-blind friendly: Okabe-Ito colours (orange, blue, yellow)
	if _last_hp >= 0 and P.hp < _last_hp and main.state == "play":
		_hurt_t = 0.35
	_last_hp = P.hp
	var f_life: float = float(P.hp) / P.max_hp
	if main.state in ["play", "paused"] and f_life < 0.3 and P.hp > 0:
		var beat := pow(maxf(0.0, sin(t * 6.0)), 6.0)
		_edges(Color(0.9, 0.62, 0.0, (0.2 + 0.24 * beat) * (0.5 if soft else 1.0)) if cb else Color(0.8, 0.05, 0.1, (0.18 + 0.22 * beat) * (0.5 if soft else 1.0)), 90)
	if _hurt_t > 0:
		_edges((Color(0.84, 0.37, 0.0) if cb else Color(1, 0.15, 0.1)) * Color(1, 1, 1, _hurt_t / 0.35 * (0.25 if soft else 0.5)), 60)
	if Save.settings.get("fps", false):
		_text(Vector2(size.x - 224, 96), "%d FPS" % _fps, 16, Color("9fe8ff"), HORIZONTAL_ALIGNMENT_RIGHT, 200)
	_draw_wallet(int(P.coins), main.has_key)
	# life
	var x0 := 24.0
	var shift: Dictionary = main.run.get("shift", {})
	if main.state == "play" and main.run.stage == 1 and shift.get("kind") == "express":
		var left := maxi(0, ceili(main._express_deadline() - (main.run.time - shift.get("started", main.run.time))))
		_text(Vector2(x0, size.y - 95), Lang.t("Express · %ds" % left, "إكسبريس · %d ث" % left), 16, Color("ffd085"))
	var y0 := 58.0
	var bw := 220.0
	draw_rect(Rect2(x0 - 3, y0 - 3, bw + 6, 20), Color(0.05, 0.03, 0.08, 0.75))
	var f_trail: float = clampf(P.trail / P.max_hp, 0, 1)
	var f_hp: float = clampf(float(P.hp) / P.max_hp, 0, 1)
	draw_rect(Rect2(x0, y0, bw * f_trail, 14), Color("f3e6c8"))
	var hp_col := Color("e69f00" if cb else "e8643a").lerp(Color.WHITE, clampf(P.hp_flash, 0, 1) * 0.6)
	if f_hp < 0.3 and fmod(t, 0.6) < 0.3:
		hp_col = Color("f0e442") if cb else Color("ff9a7a")
	draw_rect(Rect2(x0, y0, bw * f_hp, 14), hp_col)
	_text(Vector2(x0 + 6, y0 + 12), "%d / %d" % [P.hp, P.max_hp], 14, Color.WHITE)
	for i in P.MAX_FLASKS:
		var bottle := Vector2(x0 + bw + 12.0 + i * 15.0, y0 + 3.0)
		var filled: bool = i < P.flasks
		var glass := Color("f3e6c8") if filled else Color("7c7181")
		draw_rect(Rect2(bottle + Vector2(-2, -3), Vector2(4, 4)), glass)
		draw_rect(Rect2(bottle + Vector2(-5, 1), Vector2(10, 13)), glass, false, 1.4)
		if filled:
			draw_rect(Rect2(bottle + Vector2(-3, 6), Vector2(6, 6)), hp_col)
	if not (main.hud.pad.force or DisplayServer.is_touchscreen_available()):
		var flask_prompt := Controls.key_name("flask") if Input.get_connected_joypads().is_empty() else Controls.button_name("flask")
		_text(Vector2(x0 + bw + 7, y0 + 31), Lang.t("Heal", "علاج") + " [" + flask_prompt + "]", 14, Color("ffcd93"))
	# mana
	var my := y0 + 22
	draw_rect(Rect2(x0 - 3, my - 3, bw * 0.8 + 6, 12), Color(0.05, 0.03, 0.08, 0.75))
	var mcol := Color("6fa8ff").lerp(Color("ff6f6f"), clampf(P.mana_flash, 0, 1))
	draw_rect(Rect2(x0, my, bw * 0.8 * clampf(P.mana / P.mana_max, 0, 1), 6), mcol)
	var sy := my + 16
	var touch: bool = main.hud.pad.force or DisplayServer.is_touchscreen_available()
	_draw_loadout(P, C, Vector2(x0, sy), touch)
	# noor carried (lost if you die before delivering) and the blue eye charm
	_text(Vector2(x0 + 160, y0 + 30), Lang.t("noor %d" % P.noor, "نور %d" % P.noor), 15, Color("9fe8ff"))
	if P.perks.get("charm", false):
		draw_circle(Vector2(x0 + bw + 65, y0 + 7), 8, Color("4aa8ff"))
		draw_circle(Vector2(x0 + bw + 65, y0 + 7), 4.5, Color.WHITE)
		draw_circle(Vector2(x0 + bw + 65, y0 + 7), 2.2, Color("112233"))
	# combo
	if P.combo >= 3:
		var pop: float = 1.0 + maxf(0.0, P.combo_pop) * 0.4
		_text(Vector2(x0 + 244, sy + 30), Lang.t("%d hits" % P.combo, "%d ضربة" % P.combo), int(22 * pop), Color("ffd36b"))
	# round 23: the kill streak (a bar that runs down) and the hex counter
	if C.streak >= 2:
		var sc := Color("ff8fd0") if C.streak >= 10 else (Color("ffd36b") if C.streak >= 6 else Color("ffb347"))
		_text(Vector2(x0 + 244, sy + 56), Lang.t("streak ×%d" % C.streak, "سلسلة ×%d" % C.streak), 16, sc)
		draw_rect(Rect2(x0 + 244, sy + 62, 80, 4), Color(0.05, 0.03, 0.08, 0.7))
		draw_rect(Rect2(x0 + 244, sy + 62, 80 * clampf(C.streak_t / (C.STREAK_T * (5.0 / 3.0 if P.perks.get("drum", false) else 1.0)), 0, 1), 4), sc)
	if P.curse > 0:
		var pulse := 0.75 + 0.25 * sin(t * 5)
		_text(Vector2(x0, sy + 84), Lang.t("HEXED · defeat %d" % P.curse, "عليك عمل · اغلب %d" % P.curse), 16, Color(0.78, 0.6, 1.0, pulse))
		_edges(Color(0.4, 0.15, 0.7, 0.16 * pulse), 70)
	for ec in C.lv.get("chests", []):   # round 25: the express chest's timer
		if ec.get("express", false) and not ec.open and not ec.get("shut", false):
			var el: float = ec.left
			var ecol := Color("7dff9b").lerp(Color("ff5f5f"), 1.0 - el / ec.limit)
			var timer := Vector2(244.0 if touch else x0 + 7, size.y - 64.0)
			draw_arc(timer, 7.0, 0, TAU, 18, ecol, 1.5)
			draw_polyline(PackedVector2Array([timer - Vector2(0, 4), timer, timer + Vector2(3, 2)]), ecol, 1.5)
			_text(timer + Vector2(13, 5), "%d:%02d" % [int(el) / 60, int(el) % 60], 16, ecol)
	var arena: Dictionary = C.lv.get("arena", {})
	if main.state == "play" and arena.get("st", "") == "fight" and arena.has("trial"):
		_draw_trial_status(arena)
	# boss bar
	var b = C.boss
	if b != null and not b.dead:
		var w := 420.0
		var bx := (size.x - w) / 2
		var by := size.y - 84
		draw_rect(Rect2(bx - 3, by - 3, w + 6, 18), Color(0.05, 0.03, 0.08, 0.8))
		draw_rect(Rect2(bx, by, w * clampf(b.hp / b.max, 0, 1), 12), {watch = Color("6c9cff"), nadaha = Color("5fd0e8")}.get(b.type, Color("b06cff")))
		var nm: Array = b.get("name", ["The Great Afreet, Al-Mansi", "العفريت الكبير، المنسي"])
		_text(Vector2(bx, by - 8), Lang.t(nm[0], nm[1]), 18, Color("e8d0ff"), HORIZONTAL_ALIGNMENT_CENTER, w)
	# floating numbers and words (world → screen: the world is 960×540 units drawn over the 960×540 screen)
	for f in C.floaters:
		var p: Vector2 = main.hud.cine.scr(f.x, f.y)
		var col: Color = f.col
		col.a = clampf(f.t * 2, 0, 1)
		if p.x < -24.0 or p.x > size.x + 24.0 or p.y < -24.0 or p.y > size.y + 24.0:
			continue
		var layout := _floater_layout(p, f.txt, f.big)
		_text(Vector2(layout.x, p.y), f.txt, layout.font_size, col, HORIZONTAL_ALIGNMENT_CENTER, layout.width)

func _draw_wallet(coins: int, has_key: bool) -> void:
	var value := str(coins)
	var width := _font().get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x
	var back := Rect2(22, 17, 53 + width + (28 if has_key else 0), 31)
	draw_rect(back, Color("21182ee8"))
	var coin := Vector2(38, 32)
	draw_circle(coin, 10, Color("815329"))
	draw_circle(coin - Vector2(0, 1), 8, Color("f9c660"))
	draw_arc(coin - Vector2(0, 1), 5, 0, TAU, 16, Color("b47b34"), 1.4)
	draw_line(coin - Vector2(1, 4), coin + Vector2(1, 2), Color("fff1ab"), 1.6)
	_text(Vector2(54, 39), value, 19, Color("ffdc93"))
	if has_key:
		var key := Vector2(68 + width, 31)
		draw_arc(key - Vector2(4, 0), 4.0, 0, TAU, 14, Color("c5dcdf"), 1.8)
		draw_line(key, key + Vector2(11, 0), Color("c5dcdf"), 2.0)
		draw_line(key + Vector2(8, 0), key + Vector2(8, 4), Color("c5dcdf"), 2.0)

func _draw_trial_status(arena: Dictionary) -> void:
	var total: int = arena.trial.waves.size()
	var progress := DistrictTrials.objective_progress(arena)
	var objective := Lang.t("Landmark used", "استخدمت علامة السطح") if progress >= 1.0 else Lang.t("Use the landmark", "استخدم علامة السطح")
	if arena.has("tuned"):
		var percent := floori(progress * 100.0)
		objective = Lang.t("Signal %d%%" % percent, "الإشارة %d٪" % percent)
	elif arena.has("lanterns"):
		var lit := roundi(progress * arena.lanterns.size())
		objective = Lang.t("Lanterns %d/2" % lit, "الفوانيس %d/٢" % lit)
	elif arena.has("mirrors"):
		var lit := roundi(progress * arena.mirrors.size())
		objective = Lang.t("Moon marks %d/3" % lit, "علامات القمر %d/٣" % lit)
	elif arena.trial.kind == "antel":
		objective = Lang.t("Heavyweight", "العنتيل")
	var wave_status := Lang.t("Wave %d/%d" % [arena.wave + 1, total], "موجة %d/%d" % [arena.wave + 1, total])
	if arena.get("nudge", false):
		wave_status = Lang.t("Waves cleared", "الموجات خلصت")
	var status := wave_status + "  ·  " + objective
	var width := 280.0
	var x := 24.0
	var y := size.y - 158.0
	var accent := Color(arena.trial.color)
	draw_rect(Rect2(x, y, width, 58), Color("21192fe6"))
	_text(Vector2(x, y + 23), status, 16, accent, HORIZONTAL_ALIGNMENT_CENTER, width)
	draw_rect(Rect2(x, y + 36, width * progress, 3), accent)
	var seconds: float = arena.mastery.seconds
	var mastery_status := Lang.t("Mastery lost", "الإتقان ضاع")
	if seconds > 0.0 and arena.elapsed <= seconds:
		var remaining := ceili(seconds - arena.elapsed)
		mastery_status = Lang.t("Mastery · %d s left" % remaining, "الإتقان · فاضل %d ثانية" % remaining)
	elif seconds == 0.0 and not arena.took_hit:
		mastery_status = Lang.t("Mastery · No damage taken", "الإتقان · لسه ما اتصبتش")
	_text(Vector2(x, y + 53), mastery_status, 13, Color("ffda92"), HORIZONTAL_ALIGNMENT_CENTER, width)
