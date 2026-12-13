extends Node
## The game: title → a run of three deliveries → the receipt. Port of newRun, startDistrict, deliver, die,
## showKiosk, advance, showOver and logRun in game/index.html (web 0.6.0).
## Sotouhy explores the seeded district mazes (scripts/maze.gd, identical to the web) and fights (scripts/combat.gd).
## Route: Downtown → (exit door or kiosk choice) Islamic Cairo or Zamalek → Giza → "next night" (loop + 1).
## Between deliveries Am Sayed's kiosk sells things for coins and gives one free perk; delivering banks the
## run's noor for the workshop (Save.meta). Menus are in scenes/menus.gd.
##
## The world uses a fixed logical camera and a selectable pixel-resolution render target (like the web's low-res
## buffer); the HUD sits on a CanvasLayer at full 960×540 so text, and Arabic above all, stays sharp.

const MazeGen = preload("res://scripts/maze.gd")
const RoutePolicy = preload("res://scripts/route_policy.gd")
const Extras = preload("res://scripts/extras.gd")
const Tips = preload("res://scenes/tips.gd")
var tips = Tips.new()
const Photo = preload("res://scenes/photo.gd")
var photo: CanvasLayer   # photo mode (scenes/photo.gd), opened from the pause menu
const Menus = preload("res://scenes/menus.gd")
const StartupPoster := preload("res://scenes/startup_poster.gd")
const VIEW_W := 960.0
const VIEW_H := 540.0

@onready var room: Node2D = $WorldView/Viewport/Room
@onready var nour: Node2D = $WorldView/Viewport/Nour
@onready var combat: Node2D = $WorldView/Viewport/Combat
@onready var cam: Camera2D = $WorldView/Viewport/Camera
@onready var world_viewport: SubViewport = $WorldView/Viewport
@onready var backdrop: CanvasLayer = $WorldView/Viewport/Backdrop
@onready var lights: Node2D = $WorldView/Viewport/Lights
@onready var hud: CanvasLayer = $HUD
@onready var menus: CanvasLayer = $Menus

var META_DEF: Array = []
var PERKS: Array = []
var SHOP: Array = []
var SAY: Dictionary = {}
var ROUTES: Array = []
var STORY: Dictionary = {}
var WHO: Dictionary = {}
var PAGES: Array = []
var _call_t := 0.0      # Mona's radio call a moment after each district starts
var _goal_t := 0.0      # match night: seconds to Egypt's next goal (Godot only)
var _side_t := 0.0      # Mona's call about the side order, a few seconds into the district (Godot only)
var _bolt_t := 0.0      # rain night: seconds to the next lightning (Godot only)
var _iftar_t := 0.0     # Ramadan night: seconds to the next boom of the iftar cannon (Godot only)
var _event_t := 0.0     # then her warning about tonight's district event, if there is one (Godot only)
var _boops_seen := 0
var state := "title"    # title, play, paused, deliver, kiosk, dying, over (state on the web)
var run: Dictionary = {}
var practice := false
var d_time := 0.0       # seconds in this district (dTime)

var data: Dictionary = {}
var room_names: Dictionary = {}
var seed_value := 1
var di := 0
var loop := 0
var has_key := false
var cam_tl := Vector2.ZERO   # camera top-left, like cam.x / cam.y on the web
var shake := 0.0
var map_open := false
var delivering := 0.0
var _door = null        # the exit being delivered to (the camera pans to it)
var zoom := 1.0         # cam.z on the web: a gentle push-in for the intro, deliveries, rolls and death
var hitstop := 0.0      # freeze frames on big hits (hitStop on the web)
var slowmo := 1.0       # brief slow motion on a perfect dodge or a boss kill
var dying := 0.0
var _ui_actions_held := {}
var causes_ar: Dictionary = {}
var _title_world_ready := false

const DISPLAY_SIZES := [Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(3840, 2160)]

func _prepare_title_world() -> void:
	if _title_world_ready:
		return
	_title_world_ready = true
	new_run(seed_value, false)
	start_district(false)
	hud.hide()
	backdrop.set_layers_visible(true)
	world_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS

func _prepare_opening() -> void:
	_prepare_title_world()
	state = "startup"
	await get_tree().process_frame
	if state == "startup":
		Audio.prepare_menu_theme()

func _show_initial_title() -> void:
	_prepare_title_world()
	state = "title"
	Audio.song("menu_theme")
	menus.show_title()

func display_size_index() -> int:
	var chosen := int(Save.settings.display_size)
	return (3 if Save.settings.graphics_1440 else 2) if chosen < 0 else clampi(chosen, 0, DISPLAY_SIZES.size() - 1)

func apply_display_quality() -> void:
	var desktop := not OS.has_feature("web") and not OS.has_feature("mobile")
	var target: Vector2i = DISPLAY_SIZES[display_size_index()]
	world_viewport.size = target if desktop else Vector2i(480, 270)
	$WorldView.texture = world_viewport.get_texture()
	var pixel_scale := Vector2(world_viewport.size) / Vector2(VIEW_W, VIEW_H)
	backdrop.set_render_scale(pixel_scale)
	cam.zoom = pixel_scale * zoom

func _ready() -> void:
	apply_display_quality()
	nour.outfit = clampi(int(Save.settings.courier_outfit), 0, 2)
	data = {rooms = _load_json("res://data/rooms.json"), districts = _load_json("res://data/districts.json"), sizes = _load_json("res://data/maze_sizes.json")}
	data.districts.append_array(GODOT_DISTRICTS.duplicate(true))   # Godot-only districts go after the web's four (CI re-exports districts.json)
	data.sizes.append_array([{c = 6, r = 3}, {c = 4, r = 3}, {c = 5, r = 2}])   # Maadi spans several blocks; Helwan and El-Shobak use compact maps.
	_add_rooftop_districts()
	room_names = _load_json("res://data/room_names.json")
	causes_ar = _load_json("res://data/causes_ar.json")
	causes_ar.merge(GODOT_CAUSES_AR)
	photo = Photo.new()
	photo.main = self
	add_child(photo)
	META_DEF = _load_json("res://data/meta_def.json")
	META_DEF.append_array(GODOT_META)
	META_DEF.append_array(preload("res://scripts/workshop_gear.gd").unlocks())
	PERKS = _load_json("res://data/perks.json")
	for p in PERKS:   # Godot: everyone has one air dash, so the perk gives a second one
		if p.id == "dash":
			p.d = "A second dash in mid-air, so you can dash twice before you land."
			p.dA = "زقّة تانية في الهوا، يعني تقدر تزق مرتين قبل ما تنزل."
	PERKS.append_array(GODOT_PERKS)
	SHOP = _load_json("res://data/shop.json")
	SHOP.append_array(GODOT_SHOP)   # Godot-only additions live here, so re-exporting the web tables never drops them
	SAY = _load_json("res://data/shop_say.json")
	ROUTES = _load_json("res://data/routes.json")
	ROUTES.append_array(GODOT_ROUTES)
	STORY = _load_json("res://data/story.json")
	STORY.dist.append_array(GODOT_STORY_DIST)   # round 29: the new districts' story cards and Mona's calls
	STORY.calls.append_array(GODOT_CALLS)
	EgyptRoutes.append_to(data, STORY, ROUTES)
	STORY.monaRoute = ["mona", "Two doors out of Downtown tonight, and they don't lead to the same places every night. Read the sign over the door. The app says both are \"fine\". The app lies.",
		"فيه بابين تطلع منهم من وسط البلد الليلة، ومش كل ليلة بيودّوا نفس الحتت. اقرا اليافطة اللي فوق الباب. الأبلكيشن بيقول الاتنين «تمام». الأبلكيشن بيكدب."]
	WHO = _load_json("res://data/story_who.json")
	WHO.teta = ["Teta Zeinab", "تيتا زينب"]
	WHO.sayed = ["Am Sayed", "عم سيد"]
	WHO.mona = ["Mona", "منى"]
	WHO.salma = ["Salma", "سلمى"]
	WHO.leila = ["Leila · over the radio", "ليلى · من الراديو"]
	WHO.ghaffir = ["El-Ghaffir", "الغفير"]
	WHO.nadaha = ["En-Nadaha", "النداهة"]
	PAGES = _load_json("res://data/pages.json")
	for pg in GODOT_PAGES:   # Godot-only pages go before Teta's last page ("name")
		PAGES.insert(PAGES.size() - 1, pg)
	menus.main = self
	nour.room = room
	combat.setup(self, room, nour)
	lights.setup(self, room, nour, combat, backdrop)
	combat.died.connect(_on_died)
	combat.secret_found.connect(func():
		run.secrets += 1
		_ach("secret"))
	nour.fell.connect(func(_d): shake = 8.0; Audio.sfx("hurt"))
	nour.hurt.connect(_on_courier_hurt)
	nour.landed.connect(func(hard):
		Audio.sfx("land", 1.0 if hard else 0.45)
		combat.land_dust(nour.x + 10, nour.y + nour.H, hard)
		if hard: shake = maxf(shake, 3.0))
	nour.coin.connect(func():
		Audio.sfx("coinchime", 0.8)
		if nour.coins >= 100: _ach("rich"))
	hud.setup(room, nour, self)
	randomize()
	seed_value = randi_range(1, 999999)
	_parse_args()
	if _shot == "" or _menu_for_shot == "title":
		hud.hide()
		if _shot.is_empty() and DisplayServer.get_name() != "headless":
			state = "startup"
			backdrop.set_layers_visible(false)
			world_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
			var opening := StartupPoster.new()
			opening.preparation_requested.connect(_prepare_opening)
			opening.menu_requested.connect(_show_initial_title)
			add_child(opening)
		else:
			_show_initial_title()
		return
	var want_di := di
	new_run(seed_value, false)
	di = want_di   # new_run() starts at Downtown; screenshots can ask for another district
	if _nadaha_for_shot:
		loop = 1
	run.stage = 0 if di == 0 else (2 if di == 3 else 1)
	if di != 0 and di != 3:
		run.route[1] = di
	elif di == 3:
		run.route[1] = 1
	start_district()
	match _menu_for_shot:
		"opening": state = "cut"; hud.hide(); menus.play_story(OPENING + STORY.prologue, to_title)
		"credits": state = "title"; hud.hide(); menus.show_credits(to_title)
		"practice": start_practice("motaaded", "qulla")
		"kiosk": _show_kiosk()
		"over": combat.died.emit("Burned by a possessed lantern"); _show_over(false)
		"workshop": state = "title"; Save.meta.noor = maxi(Save.meta.noor, 120); menus.show_workshop()
		"notebook": state = "title"; menus.show_notebook()
		"pause": run.time = 754.0; run.rooms = 9; combat.kills = 14; nour.coins = 132; nour.perks.double = true; nour.perks.magnet = true; state = "paused"; menus.show_pause()
		"ghaffir": state = "cut"; menus.play_story(GODOT_STORY.ghaffir, to_title)
		"ghaffir_down": state = "cut"; menus.play_story(GODOT_STORY.ghaffir_down.slice(2), to_title)
		"nadaha": state = "cut"; menus.play_story(GODOT_STORY.nadaha, to_title)
		"nadaha_down": state = "cut"; menus.play_story(GODOT_STORY.nadaha_down.slice(2), to_title)
		"controls": state = "title"; menus.show_controls(menus.show_title)
		"nickname": state = "cut"; menus.play_story(GODOT_STORY.nickname.slice(2), to_title)
		"ramadan_card": state = "cut"; menus.play_story([["", "Every Ramadan we strung lanterns from roof to roof.", "كل رمضان كنا بنعلّق الفوانيس من سطح لسطح.", "ramadan"]], to_title)
		"rigl_card": state = "cut"; menus.play_story([["", "Abu Rigl Maslukha is walking on the roof...", "أبو رجل مسلوخة ماشي على السطح...", "rigl"]], to_title)
		"challenges": state = "title"; Save.meta.heat = ["tough", "dark", "rush"]; menus.show_challenges("dark")   # in memory only
		"prologue": state = "cut"; menus.play_story(STORY.prologue.slice(1, 2), to_title)   # Mona's first call, with the hero's name
		"photo": state = "paused"; photo.filt = 1; photo.grid = true; photo.open()   # photo mode, warm film, with the grid
		"continue": state = "title"; Save.meta.suspend = {v = 1, run = {}, di = 2, loop = 1}; menus.show_title()   # in memory only
		"sketchbook", "sketch_afareet", "sketch_guide":   # round 28: Teta's sketchbook (people, afareet with made-up kills, the guide)
			state = "title"
			Save.meta.beasts = {smoke = 212, lantern = 96, shisha = 41, ghoul = 23, spark = 17, wraith = 9, tuktuk = 4, tower = 6}
			Save.meta.met = {smoke = true, lantern = true, shisha = true, ghoul = true, spark = true, wraith = true, tuktuk = true, tower = true}
			Save.meta.cats = 3
			menus.show_sketchbook({sketchbook = "people", sketch_afareet = "afareet", sketch_guide = "guide"}[_menu_for_shot], menus.show_title)
		"sketch_gear", "sketch_progress":
			state = "title"
			menus.show_sketchbook("gear" if _menu_for_shot == "sketch_gear" else "progress", menus.show_title)
		"salma":
			state = "cut"
			menus.play_story(SIGNAL_STORY, to_title)
		"guide":   # the afareet guide on the stats page, with made-up kills (screenshots only, never saved)
			state = "title"
			Save.meta.beasts = {smoke = 212, lantern = 96, shisha = 41, ghoul = 23, spark = 17, wraith = 9}
			Save.meta.met = {smoke = true, lantern = true, shisha = true, ghoul = true, spark = true, wraith = true}
			menus.show_stats()
			await get_tree().process_frame
			await get_tree().process_frame
			var lb: Control = menus.find_child("GuideTitle", true, false)
			var sc: ScrollContainer = menus.find_children("*", "ScrollContainer", true, false)[0]
			sc.scroll_vertical = int(lb.global_position.y - sc.global_position.y) - 10
		"stats":   # with made-up runs, so the screenshot shows the charts (only for screenshots, never saved)
			state = "title"
			if true:
				var rng := RandomNumberGenerator.new(); rng.seed = 7
				var cs := causes_ar.keys()
				Save.meta.log = []
				for i in 24:
					var w := rng.randf() < 0.3
					Save.meta.log.append({score = rng.randi_range(600, 2400) + (2500 if w else 0), result = "won" if w else cs[rng.randi_range(0, 4)], delivered = 3 if w else rng.randi_range(0, 2), kills = rng.randi_range(8, 30), rooms = rng.randi_range(10, 40), chests = rng.randi_range(0, 4), diedIn = "" if w else data.districts[rng.randi_range(0, 3)].name})
				Save.meta.ach = {first_delivery = "2026-11-30", night_one = "2026-11-30", boops10 = "2026-11-30"}
			menus.show_stats()
		"story": state = "title"; menus.play_story(STORY.prologue, to_title)
		"deliver":
			var ex: Dictionary = room.lv.exits[0]
			nour.place(Vector2(ex.x + 10, ex.y + ex.h - nour.H - 1))
			cam_tl = _cam_target(); _apply_cam()
			_deliver(ex)
	if _boss_for_shot:
		Save.meta.bossSeen = 1
	if _boss_for_shot and room.lv.boss_pending:
		var b: Dictionary = room.lv.door.bld
		nour.place(Vector2(b.x + 200, b.top - nour.H - 1))
		cam_tl = _cam_target(); _apply_cam()
		combat.spawn_boss()
	if _kettle_for_shot:   # the brass kettle in hand, Teta's pigeon, burning afareet
		nour.weapon = "kettle"; nour.perks.pigeon = true
		for e in room.lv.enemies:
			e.burn = 99.0
	if _fanous_for_shot:   # Teta's fanous in hand
		nour.weapon = "fanous"
	if _cb_for_shot:
		Save.settings.cb = true
	if _lowhp_for_shot:
		nour.hp = 22; nour.trail = 22
		Save.settings.fps = true
	if _event_for_shot != "":
		room.lv.event = _event_for_shot
		room.refresh_all()
		backdrop.event = _event_for_shot
		backdrop.setup(data.districts[di], seed_value)
	if _mid_for_shot and room.lv.get("mid_pending", false):   # El-Ghaffir at the door, with a wraith and a spark afreet
		var dr: Dictionary = room.lv.door
		var top: float = dr.bld.top
		combat.spawn_watchman()
		var wb: Dictionary = combat.boss
		wb.x = clampf(dr.x - 60, wb.min_x, wb.max_x); wb.y = top - wb.h; wb.state = "wind"; wb.atk = "sweep"; wb.t = 0.0; wb.face = -1
		nour.place(Vector2(wb.x - 150, top - nour.H - 1)); nour.face = 1
		combat.lv.enemies.append({type = "wraith", x = nour.x - 70, y = top - 200, w = 28, h = 34, hp = 30.0, max = 30.0, vx = 0.0, vy = 0.0, face = 1, state = "wind", t = 0.0,
			cd = 9.0, min_x = 0.0, max_x = 1e9, flash = 0.0, kb_t = 0.0, anim = 0.0, dead = false, home_y = top - 200})
		combat.lv.enemies.append({type = "spark", x = nour.x + 70, y = top - 34, w = 26, h = 34, hp = 40.0, max = 40.0, vx = 0.0, vy = 0.0, face = -1, state = "wind", t = 0.3,
			cd = 9.0, min_x = nour.x + 60, max_x = nour.x + 80, flash = 0.0, kb_t = 0.0, anim = 0.0, dead = false})
		combat.lv.proj.append({kind = "spark", x = nour.x + 50, y = top, vx = -250.0, t = 0.0})
		cam_tl = _cam_target(); _apply_cam()
	if _room_for_shot != "":
		for c in room.cells:
			if c.kind == _room_for_shot and c.i != 0:
				nour.place(Vector2(c.x + 480, c.y + 60))
				cam_tl = _cam_target(); _apply_cam()
				break
	if _fight_for_shot:   # stand next to the nearest afreet on the ground, facing it, and swing just before the shot
		var best: Dictionary = {}
		for e in room.lv.enemies:
			if not e.dead and e.type in ["smoke", "ghoul"] and (not room.maze or room.cells[room.cell_of(e.x, e.y)].kind == "roof") and (best.is_empty() or absf(e.x - nour.x) < absf(best.x - nour.x)):
				best = e
		if not best.is_empty():
			nour.place(Vector2(best.x - 46, best.y + best.h - nour.H - 1))
			nour.face = 1
			cam_tl = _cam_target(); _apply_cam()
	if _wp_for_shot:
		room.lv.maze.seen.fill(1)
		hud.map_full.set_wp(room.lv.exits[0].cell)
	if _no_card_for_shot:
		hud._card_t = hud._card_len; hud.cine.intro_t = 0.0; _call_t = 0.0; hud.cine.iris_v = 1.0; hud.cine.iris_t = 1.0
	if _show_map_for_shot:
		room.lv.maze.seen.fill(1)   # reveal every room so the screenshot shows the whole maze
		hud.map_full.set_wp(room.lv.exits[0].cell)   # and a waypoint on the delivery door, to show the route
		_open_map(false)

func _load_json(path: String):
	return JSON.parse_string(FileAccess.get_file_as_string(path))

# ---------------------------------------------------------------- the run (newRun, startDistrict, deliver, die)

func ml(id: String) -> int:
	return Save.ml(id)

## newRun(seed, daily) on the web
func new_run(seed: int, daily: bool) -> void:
	seed_value = seed
	nour.reset_perks()
	nour.combo = 0; nour.combo_t = 0.0; nour.curse = 0
	combat.best_streak = 0
	run = {coins = 0, boops = 0, delivered = 0, time = 0.0, district_times = [], seed = seed, daily = daily, banked = 0,
		route = [0, -1, 3], stage = 0, lantern_layout = 2, sides = 0, tags = 0, new_pages = [], spent = 0, bought = 0, chests = 0, rooms = 0, secrets = 0, time_bonus = 0, cause = "", lost = 0}
	nour.max_hp = 100 + 25 * ml("soles"); nour.hp = nour.max_hp; nour.trail = nour.max_hp
	nour.mana_max = 100.0 + 20 * ml("well"); nour.mana = roundf(nour.mana_max * 0.6)
	nour.flasks = nour.MAX_FLASKS
	nour.skill = "nova"; nour.skill_cd = 0.0; nour.ward = 0.0
	nour.skill_alt = "ward"; nour.skill_alt_cd = 0.0
	nour.weapon = "stick"; nour.mark = ""; nour.sec = ""; nour.sec_cd = 0.0
	nour.weapon_alt = "slipper" if ml("slipper") else ""; nour.mark_alt = ""
	nour.weapon_cd = 0.0; nour.weapon_alt_cd = 0.0
	nour.weapon_slot = 0; nour.charge_slot = 0; nour.mark_n = 0; nour.mark_alt_n = 0
	nour.atk = null; nour.roll_cd = 0.0
	nour.coins = 0; nour.noor = 0
	_boops_seen = 0
	combat.kills = 0; combat.elites = 0; combat.offroof = 0; combat.boops = 0; combat.boss_kills = 0; combat.mid_kills = 0; combat.nadaha_kills = 0
	combat.kinds = {}; combat.seen = {}; combat.burn_kills = 0
	di = 0; loop = 0
	run.rule = daily_rule().id if daily else ""   # the daily city's twist (Godot only)
	combat.rule = run.rule
	if run.rule == "pigeons": nour.perks.pigeon = true
	if run.rule == "payday": nour.perks.mult = 2
	run.heat = [] if daily else heat_on()   # Teta's challenges: normal runs only, so the daily city stays fair (Godot only)
	combat.heat = run.heat

func _begin_policy_night(preferred_terminal := -1, requested_signal := false) -> Error:
	if practice or bool(run.get("daily", false)) or bool(run.get("live", false)) or run.has("route_policy") or run.has("route_doors") or not _save_integer(run.get("seed"), -2147483648, 2147483648) or int(run.get("seed")) != seed_value or not _save_integer(loop, 0, 1000000):
		return ERR_INVALID_PARAMETER
	if (preferred_terminal != -1 or requested_signal) and not can_prefer_route(preferred_terminal, requested_signal, loop):
		return ERR_INVALID_PARAMETER
	var error: Error = Save.init_route_discovery()
	if error != OK:
		if hud != null:
			hud.say("Campaign progress could not be saved. The new route was not started.", "تقدم الحملة ما اتحفظش. المسار الجديد ما بدأش.", 4.0)
		return error
	var policy: Dictionary = RoutePolicy.freeze(Save.route_discovery(), preferred_terminal, requested_signal)
	if not RoutePolicy.valid_policy(policy):
		if hud != null:
			hud.say("The saved route data is invalid. The new route was not started.", "بيانات المسار المحفوظة مش سليمة. المسار الجديد ما بدأش.", 4.0)
		return ERR_INVALID_DATA
	run.route_policy = policy
	run.route = [0]
	run.stage = 0
	run.route_doors = []
	run.final_signal = false
	run.erase("shift")
	run.district_times = []
	di = 0
	return OK

## Presence is intentional: malformed new-policy state must never fall through to legacy behavior.
func _policy_active() -> bool:
	return run.has("route_policy")

func _policy_prefix() -> Array:
	if not _policy_active() or not RoutePolicy.valid_policy(run.get("route_policy")):
		return []
	var stage = run.get("stage", -1)
	var route = run.get("route", [])
	if not _save_integer(stage, 0, RoutePolicy.MAX) or not route is Array or route.size() < int(stage) + 1:
		return []
	return route.slice(0, int(stage) + 1)

func _policy_terminal() -> bool:
	var prefix := _policy_prefix()
	return not prefix.is_empty() and int(prefix[-1]) == di and RoutePolicy.is_terminal(di)

func _policy_offers() -> Array:
	var prefix := _policy_prefix()
	if prefix.is_empty() or int(prefix[-1]) != di or not _save_integer(loop, 0, 1000000):
		return []
	var saved_seed = run.get("seed", seed_value)
	if not _save_integer(saved_seed, -2147483648, 2147483648) or int(saved_seed) != seed_value:
		return []
	return RoutePolicy.offer(prefix, run.route_policy, int(saved_seed), loop)

func _policy_snapshot(kiosk: bool) -> Dictionary:
	var saved_nour := {}
	for key in NOUR_KEEP:
		saved_nour[key] = nour.get(key)
	var saved_combat := {}
	for key in COMBAT_KEEP:
		saved_combat[key] = combat.get(key)
	return {v = 1, run = run, di = di, loop = loop, seed = seed_value, nour = saved_nour, combat = saved_combat,
		pigeon = combat.pigeon.on, kiosk = kiosk, date = Time.get_datetime_string_from_system(false, true)}

func _policy_commit_snapshot(discovery: Dictionary, kiosk: bool) -> Error:
	if not RoutePolicy.valid_discovery(discovery):
		return ERR_INVALID_DATA
	var backup: Dictionary = Save.meta.duplicate(true)
	Save.meta.route_discovery = discovery
	Save.meta.suspend = JSON.parse_string(JSON.stringify(_policy_snapshot(kiosk)))
	var error: Error = Save._write_meta()
	if error != OK:
		Save.meta = backup
	return error

func _policy_checkpoint(kiosk: bool) -> Error:
	var backup: Dictionary = Save.meta.duplicate(true)
	Save.meta.suspend = JSON.parse_string(JSON.stringify(_policy_snapshot(kiosk)))
	var error: Error = Save._write_meta()
	if error != OK:
		Save.meta = backup
	return error

func _policy_record_entry() -> Error:
	if not _policy_active() or practice or not run.get("live", false) or run.get("daily", false):
		return ERR_INVALID_PARAMETER
	var prefix := _policy_prefix()
	if prefix.is_empty() or int(prefix[-1]) != di:
		return ERR_INVALID_DATA
	var discovery: Dictionary = Save.route_discovery()
	if discovery.is_empty():
		return ERR_INVALID_DATA
	if di not in discovery.visited_ids:
		discovery.visited_ids.append(di)
	discovery.visited_ids.sort()
	var had_entry_flag: bool = run.has("policy_entry_saved")
	var previous_entry_flag = run.get("policy_entry_saved", false)
	run.policy_entry_saved = true
	var error := _policy_commit_snapshot(discovery, false)
	if error != OK:
		if had_entry_flag:
			run.policy_entry_saved = previous_entry_flag
		else:
			run.erase("policy_entry_saved")
	return error

func _policy_record_delivery() -> Error:
	if not _policy_active() or practice or not run.get("live", false) or run.get("daily", false):
		return ERR_INVALID_PARAMETER
	var prefix := _policy_prefix()
	if prefix.is_empty() or int(prefix[-1]) != di:
		return ERR_INVALID_DATA
	var terminal := _policy_terminal()
	var stage: int = int(run.get("stage", -1))
	if terminal:
		if run.route.size() != stage + 1:
			return ERR_INVALID_DATA
	else:
		if run.route.size() != stage + 2 or RoutePolicy.paths(prefix + [int(run.route[-1])], run.route_policy).is_empty():
			return ERR_INVALID_DATA
	var discovery: Dictionary = Save.route_discovery()
	if discovery.is_empty():
		return ERR_INVALID_DATA
	if di not in discovery.visited_ids:
		discovery.visited_ids.append(di)
	if di not in discovery.delivered_ids:
		discovery.delivered_ids.append(di)
	discovery.visited_ids.sort()
	discovery.delivered_ids.sort()
	var guided_complete: bool = bool(run.route_policy.get("guided", false)) and terminal and di == 3
	if guided_complete:
		discovery.intro_completed = true
	if not RoutePolicy.valid_discovery(discovery):
		return ERR_INVALID_DATA
	run.policy_entry_saved = false
	run.policy_terminal_delivered = terminal
	run.policy_terminal_story_started = false
	run.policy_kiosk_settled = false
	return _policy_commit_snapshot(discovery, not terminal)

func _policy_descriptor_matches(left: Dictionary, right: Dictionary) -> bool:
	return left.get("to", null) == right.get("to", null) and left.get("final_signal", false) == right.get("final_signal", false) and left.get("regional", false) == right.get("regional", false) and left.get("contract", "") == right.get("contract", "")

func _policy_accept_delivery(ex: Dictionary) -> bool:
	if not _policy_active() or practice or state != "play" or not run.get("live", false) or run.get("daily", false):
		return false
	if not run.get("policy_entry_saved", false):
		var entry_error: Error = _policy_record_entry()
		if entry_error != OK:
			hud.say("Campaign entry could not be saved. Delivery remains locked until the save succeeds.", "دخول المنطقة ما اتحفظش. التسليم هيفضل مقفول لحد ما الحفظ ينجح.", 4.0)
			return false
	if run.get("policy_terminal_delivered", false):
		return false
	var prefix := _policy_prefix()
	if prefix.is_empty() or int(prefix[-1]) != di or run.route.size() != prefix.size():
		return false
	if not room.lv.get("exits", []).has(ex):
		return false
	var expected := _policy_offers()
	var stored = run.get("route_doors", [])
	if not stored is Array or stored.size() != expected.size():
		return false
	for i in expected.size():
		if not stored[i] is Dictionary or not _policy_descriptor_matches(stored[i], expected[i]):
			return false
	# Some existing terminal generators (Last Call and regional landscapes) expose only the
	# physical null exit, not the policy metadata. Resolve that physical exit to its frozen
	# descriptor first, then validate the descriptor with the pure selector.
	var selected_descriptor: Dictionary = {}
	for descriptor in expected:
		if _policy_descriptor_matches(descriptor, ex):
			selected_descriptor = descriptor
			break
	if selected_descriptor.is_empty():
		return false
	if not RoutePolicy.can_select(prefix, run.route_policy, seed_value, loop, selected_descriptor):
		return false
	if ex.get("to", null) == null:
		return _policy_terminal()
	if _policy_terminal():
		return false
	var next_id: int = int(ex.to)
	return next_id not in prefix and not RoutePolicy.paths(prefix + [next_id], run.route_policy).is_empty()

func first_delivery_door() -> Dictionary:
	if practice or di != 0 or run.get("daily", false) or run.get("delivered", 0) != 0:
		return {}
	if not Save.settings.get("tips", true) or Save.meta.get("ach", {}).has("first_delivery"):
		return {}
	var exits: Array = room.lv.get("exits", [])
	return exits[0] if not exits.is_empty() else {}

## Teta's challenges (تحديات تيتا): opt-in rules picked on the title screen, each one +20% score (Godot only)
const HEAT := [
	{id = "tough", n = ["Tough afareet", "عفاريت ناشفة"], d = ["Afareet and bosses have 50% more life.", "العفاريت والكبار عمرهم أطول بالنص."]},
	{id = "hitters", n = ["Hard hitters", "إيدهم تقيلة"], d = ["Afareet hit 30% harder.", "العفاريت بتضرب أتقل بتلاتين في المية."]},
	{id = "notea", n = ["No tea breaks", "مفيش شاي"], d = ["Am Sayed's kiosk doesn't heal you.", "كشك عم سيد مش بيرجّعلك صحة."]},
	{id = "dark", n = ["Blackout", "الكهربا قاطعة"], d = ["A power cut in every district.", "الكهربا قاطعة في كل الحتت."]},
	{id = "rush", n = ["Rush hour", "ساعة الذروة"], d = ["Afareet move 20% faster.", "العفاريت أسرع بعشرين في المية."]},
]

## the challenges switched on for the next normal run (saved in Save.meta.heat)
func heat_on() -> Array:
	var ids := HEAT.map(func(h): return h.id)
	return Array(Save.meta.get("heat", [])).filter(func(id): return ids.has(id))

func toggle_heat(id: String) -> void:
	var h := heat_on()
	if h.has(id): h.erase(id)
	else: h.append(id)
	Save.meta.heat = h
	Save.save_meta()

## the score multiplier for a list of challenges: ×1.2 for one, ×1.4 for two...
static func heat_mul(h: Array) -> float:
	return 1.0 + 0.2 * h.size()

## the daily city's twist: one rule per day, the same for everyone on that date (Godot only)
const DAILY_RULES := [
	{id = "wedding", n = ["Wedding night", "ليلة فرح"], d = ["Every district has a wedding: afareet drop coins.", "فيه فرح في كل حتة: العفاريت بتوقّع فلوس."]},
	{id = "power", n = ["Blackout", "الكهربا قاطعة"], d = ["A power cut in every district.", "الكهربا قاطعة في كل الحتت."]},
	{id = "glass", n = ["Glass courier", "دليفري قزاز"], d = ["You and the afareet hit twice as hard.", "إنت والعفاريت بتضربوا الضعف."]},
	{id = "pigeons", n = ["Teta's flock", "حمام تيتا"], d = ["You start with Teta's pigeon.", "بتبدأ ومعاك حمامة تيتا."]},
	{id = "payday", n = ["Payday", "يوم القبض"], d = ["Every coin you pick up counts double.", "كل فلوس بتلمّها بتتحسب الضعف."]},
]

func daily_rule() -> Dictionary:
	return DAILY_RULES[_daily_seed() % DAILY_RULES.size()]

## the button on the title or receipt screens
const OPENING := [
	["", "Cairo, just after sunset. Shop shutters come down. The work on the rooftops begins.", "القاهرة بعد المغرب بشويّة. المحلات بتنزّل الرول، والشغل ع السطوح بيبدأ.", "downtown"],
	["", "Sotouhy knows the city by its rooftops. Tonight, every delivery takes him a little farther from home.", "سطوحي عارف البلد من فوق سطوحها. الليلة دي كل توصيلة هتبعده عن البيت شوية.", "nour"],
]

const DispatchPrologue := preload("res://scripts/dispatch_prologue.gd")
const DispatchFilm := preload("res://scenes/dispatch_film.gd")
const DISPATCH := DispatchPrologue.STOPS
var dispatch_step := -1
var _dispatch_control := 0
var _dispatch_done: Callable
var _dispatch_remember := false

func start_dispatch_prologue(done: Callable, remember := false) -> void:
	menus.close()
	get_tree().paused = false
	Audio.stop_music()
	new_run(47, false)
	practice = true
	_dispatch_done = done
	_dispatch_remember = remember
	map_open = false
	hud.close_map()
	hud.map_full.wp = -1
	hud._card_t = hud._card_len
	hud.cine.intro_t = 0.0
	hud.cine.iris_v = 1.0
	hud.cine.iris_t = 1.0
	hitstop = 0.0
	slowmo = 1.0
	_call_t = 0.0
	_event_t = 0.0
	nour.weapon = "stick"
	nour.weapon_alt = ""
	nour.weapon_cd = 0.0
	nour.weapon_alt_cd = 0.0
	nour.sec = ""
	_load_dispatch_stop(0)

func _load_dispatch_stop(stop: int) -> void:
	dispatch_step = stop
	_dispatch_control = 0
	var actor: Dictionary = DISPATCH[stop]
	var level := MazeGen.new().strip([{id = "dispatch_%d" % stop, kind = "roof", rows = DispatchPrologue.layout(stop)}])
	level.D = data.districts[[0, 5, 2][stop]]
	level.dispatch_people = [actor]
	level.dispatch_active = 0 if actor.controls.is_empty() else -1
	level.dispatch_controls = actor.controls
	level.dispatch_selected = _dispatch_control
	level.dispatch_location = stop
	room.load_level(level)
	combat.reset(room.lv, 0)
	combat.heat = []
	combat.rule = ""
	backdrop.event = ""
	backdrop.setup(level.D, 47 + stop)
	nour.place(Vector2(120, 480.0 - nour.H))
	nour.mana = nour.mana_max
	hud.pad.reset_movement()
	hud.show()
	state = "play"
	cam_tl = _cam_target()
	_apply_cam()
	_show_dispatch_hint()

func _show_dispatch_hint() -> void:
	if dispatch_step not in range(DISPATCH.size()):
		return
	var actor: Dictionary = DISPATCH[dispatch_step]
	var action := Controls.key_name("move_down")
	if _dispatch_control < actor.controls.size():
		var control: Array = actor.controls[_dispatch_control].n
		hud.say("%s · Find the %s. Press %s when close." % [actor.location[0], control[0], action],
			"%s · دوّر على %s ودوس %s لما تقرّب." % [actor.location[1], control[1], action], 6.0)
	else:
		hud.say("%s is ahead. Press %s to talk." % [actor.person[0], action],
			"%s قدّامك. دوس %s عشان تتكلّم." % [actor.person[1], action], 5.0)

func _dispatch_talk() -> bool:
	if dispatch_step not in range(DISPATCH.size()) or state != "play":
		return false
	var actor: Dictionary = DISPATCH[dispatch_step]
	var feet := Vector2(nour.x + nour.W * 0.5, nour.y + nour.H)
	if _dispatch_control < actor.controls.size():
		var control: Dictionary = actor.controls[_dispatch_control]
		var within_reach := absf(feet.x - control.x) <= 53.0 and absf(feet.y - control.y) <= 34.0
		if within_reach:
			_dispatch_control += 1
			room.lv.dispatch_selected = _dispatch_control
			if _dispatch_control == actor.controls.size():
				room.lv.dispatch_active = 0
			room.refresh()
			Audio.sfx("blip")
			_show_dispatch_hint()
		return within_reach
	if absf(feet.x - actor.x) > 58.0 or absf(feet.y - 480.0) > 56.0:
		return false
	state = "cut"
	var dialogue := func(): menus.play_story(actor.cards, _finish_dispatch_encounter)
	if dispatch_step == 0:
		_play_dispatch_film(0, dialogue)
	else:
		dialogue.call()
	return true

func _finish_dispatch_encounter() -> void:
	if dispatch_step + 1 < DISPATCH.size():
		_load_dispatch_stop(dispatch_step + 1)
	else:
		_play_dispatch_film(1, _complete_dispatch)

func _play_dispatch_film(chapter: int, continuation: Callable) -> void:
	if DisplayServer.get_name() == "headless":
		continuation.call()
		return
	var film := DispatchFilm.new()
	film.chapter = chapter
	film.finished.connect(continuation)
	add_child(film)

func _complete_dispatch() -> void:
	if _dispatch_remember:
		Save.meta.dispatch_intro = true
		Save.save_meta()
	dispatch_step = -1
	practice = false
	var finish := _dispatch_done
	_dispatch_done = Callable()
	finish.call()

func _show_campaign_start_error() -> void:
	to_title()
	menus.show_run_menu(Lang.t("Campaign progress could not be loaded or saved. Try again or check your save slot.",
		"تقدّم الحملة ما اتحمّلش أو ما اتحفظش. جرّب تاني أو راجع ملف الحفظ."))

func start_run(daily: bool) -> void:
	if not daily and Save.init_route_discovery() != OK:
		_show_campaign_start_error()
		return
	practice = false
	menus.close()
	var go := func():
		new_run(_daily_seed() if daily else randi_range(1, 999999999), daily)
		if not daily and _begin_policy_night() != OK:
			_show_campaign_start_error()
			return
		run.live = true   # a real run: start_district saves it, so it can be continued (Godot only)
		run.far_exits = not daily
		run.varied_rooms = not daily
		run.crossroads = not daily
		unlock_page("city")
		if daily: _ach("daily")
		start_district()
	var begin := func():
		if not daily and not Save.meta.get("dispatch_intro", false):
			start_dispatch_prologue(go, true)
		else:
			go.call()
	if not Save.meta.get("intro", 0):
		Save.meta.intro = 1
		Save.save_meta()
		state = "cut"
		Audio.song("title")
		menus.play_story(OPENING, begin)
	else:
		begin.call()

## unlockPage(id): a notebook page, once ever; the last page ("His name") comes when the other 11 are found
func unlock_page(id: String) -> void:
	if practice:
		return
	if not Save.meta.has("story"):
		Save.meta.story = []
	if Save.meta.story.has(id):
		return
	Save.meta.story.append(id)
	Audio.sfx("pick")
	if PAGES.all(func(p): return p.get("bonus", false) or Save.meta.story.has(p.id)): _ach("notebook")
	if not run.is_empty():
		run.new_pages.append(id)
	Save.save_meta()
	var pg: Dictionary = PAGES.filter(func(p): return p.id == id)[0]
	hud.say("New notebook page: " + pg.n, "صفحة جديدة في الكشكول: " + pg.nA, 3.0)
	if id != "name" and PAGES.all(func(p): return p.id == "name" or p.get("bonus", false) or Save.meta.story.has(p.id)):
		var profile_revision: int = Save.slot_revision
		get_tree().create_timer(2.6).timeout.connect(func():
			if Save.slot_revision == profile_revision:
				unlock_page("name"))

func replay() -> void:
	if _policy_active():
		if bool(run.get("daily", false)) or not RoutePolicy.valid_policy(run.get("route_policy")):
			hud.say("This route snapshot is invalid and cannot be replayed.", "بيانات المسار دي مش سليمة ومينفعش نعيدها.", 4.0)
			return
		menus.close()
		var frozen_policy: Dictionary = run.route_policy.duplicate(true)
		var replay_seed: int = seed_value
		var replay_loop: int = loop
		var replay_flags := {}
		for key in ["far_exits", "varied_rooms", "crossroads", "explore_delivery", "lantern_layout", "late_shift"]:
			if run.has(key):
				replay_flags[key] = run[key]
		new_run(replay_seed, false)
		loop = replay_loop
		run.merge(replay_flags, true)
		run.route_policy = frozen_policy
		run.route = [0]
		run.stage = 0
		run.route_doors = []
		run.final_signal = false
		run.live = true
		start_district()
		return
	menus.close()
	var crossroads: bool = run.get("crossroads", false)
	new_run(run.seed, run.daily)
	run.live = true
	if crossroads:
		run.far_exits = true
		run.varied_rooms = true
		run.crossroads = true
	start_district()

func can_prefer_route(destination: int, final_signal: bool, night_loop: int) -> bool:
	if destination < 0 or (final_signal and (destination != 3 or night_loop <= 0)):
		return false
	var policy := RoutePolicy.freeze(Save.route_discovery(), destination, final_signal)
	return policy.get("preferred_terminal", -1) == destination

func _prepare_policy_next_night(destination: int, final_signal: bool) -> Error:
	if state != "over" or not run.get("policy_terminal_delivered", false):
		return ERR_INVALID_PARAMETER
	var previous_run := run
	run = run.duplicate(true)
	run.live = false
	for key in ["route_policy", "route_doors", "policy_entry_saved", "policy_kiosk_settled",
			"policy_terminal_delivered", "policy_terminal_story_started"]:
		run.erase(key)
	loop += 1
	var error := _begin_policy_night(destination, final_signal)
	loop -= 1
	if error != OK:
		run = previous_run
		return error
	run.live = true
	return OK

func next_night(blackout := false, final_signal := false, destination := -1) -> void:
	var policy_mode := _policy_active()
	if policy_mode and _prepare_policy_next_night(destination, final_signal) != OK:
		return
	menus.close()
	loop += 1
	nour.flasks = nour.MAX_FLASKS
	run.preferred_gateway = -1 if run.daily else EgyptRoutes.gateway_for(destination, int(journal_entry(str(destination)).get("gateway", -1)))
	run.late_shift = blackout and not run.daily
	run.final_signal = final_signal and not run.daily and not policy_mode
	run.new_pages = []
	run.district_times = []
	run.erase("shift")
	unlock_page("repeat")
	di = 0
	run.stage = 0
	if not policy_mode:
		run.route = [0, -1, 3]
	nour.hp = mini(nour.max_hp, nour.hp + 25); nour.trail = nour.hp
	start_district()

# ---------------------------------------------------------------- continue a run (Godot only)
## The run is saved at the start of each district (start_district) and at Am Sayed's kiosk, so closing the game, the browser tab
## or the phone app never loses it. "Continue" on the title starts that district again with the same seed,
## so it is the same district, with the life, money, perks and weapons you had when you walked in.
## Losing or finishing the run (_on_died, _show_over) deletes the save.

const NOUR_KEEP := ["hp", "max_hp", "flasks", "mana", "mana_max", "skill", "skill_alt", "weapon",
	"weapon_alt", "coins", "noor", "perks", "mark", "mark_alt", "curse"]
const COMBAT_KEEP := ["kills", "elites", "offroof", "boops", "boss_kills", "mid_kills", "nadaha_kills", "kinds", "seen", "burn_kills", "rule", "heat"]

func _suspend(kiosk := false) -> void:
	var n := {}
	for k in NOUR_KEEP:
		n[k] = nour.get(k)
	var c := {}
	for k in COMBAT_KEEP:
		c[k] = combat.get(k)
	Save.save_run({v = 1, run = run, di = di, loop = loop, seed = seed_value, nour = n, combat = c, pigeon = combat.pigeon.on, kiosk = kiosk,
		date = Time.get_datetime_string_from_system(false, true)})

func can_continue() -> bool:
	var snapshot = Save.meta.get("suspend")
	if not snapshot is Dictionary or snapshot.get("v") != 1:
		return false
	var saved_run = snapshot.get("run")
	if not saved_run is Dictionary or not snapshot.get("nour") is Dictionary or not snapshot.get("combat") is Dictionary:
		return false
	if saved_run.has("route_policy") or saved_run.has("route_doors") or snapshot.has("route_policy") or snapshot.has("route_doors"):
		return saved_run.has("route_policy") and not snapshot.has("route_policy") and not snapshot.has("route_doors") and _validate_policy_snapshot(snapshot)
	if not _save_integer(snapshot.get("di"), 0, data.districts.size()) 			or not _save_integer(snapshot.get("loop"), 0, 1000000) or not _save_integer(snapshot.get("seed"), -2147483648, 2147483648):
		return false
	var route = saved_run.get("route")
	if not route is Array or route.size() != 3 or not _save_integer(saved_run.get("stage"), 0, route.size()):
		return false
	for district in route:
		if not _save_integer(district, -1, data.districts.size()):
			return false
	# Downtown may still be deciding its next stop. Later stages need a destination.
	if route[0] < 0 or route[2] < 0 or (saved_run.stage > 0 and route[1] < 0):
		return false
	var times = saved_run.get("district_times", [])
	return times is Array and times.all(func(seconds): return (seconds is int or seconds is float) and is_finite(float(seconds)))

func _validate_policy_snapshot(snapshot: Dictionary) -> bool:
	if snapshot.get("v") != 1 or not snapshot.get("run") is Dictionary or not snapshot.get("nour") is Dictionary or not snapshot.get("combat") is Dictionary:
		return false
	var saved_run: Dictionary = snapshot.run
	if not saved_run.has("route_policy") or not saved_run.has("route_doors"):
		return false
	var policy = saved_run.get("route_policy")
	if not RoutePolicy.valid_policy(policy):
		return false
	var discovery: Dictionary = Save.route_discovery()
	if not RoutePolicy.valid_discovery(discovery):
		return false
	if not policy.guided and not discovery.intro_completed and not discovery.legacy_open:
		return false
	var currently_allowed: Array = RoutePolicy.available_ids(discovery)
	for district in policy.allowed_ids:
		if int(district) not in currently_allowed:
			return false
	for district in policy.delivered_at_start:
		if int(district) not in discovery.delivered_ids:
			return false
	var daily = saved_run.get("daily", false)
	if not daily is bool or daily:
		return false
	if not _save_integer(snapshot.get("di"), 0, data.districts.size()) or not _save_integer(snapshot.get("loop"), 0, 1000000) or not _save_integer(snapshot.get("seed"), -2147483648, 2147483648):
		return false
	if not _save_integer(saved_run.get("seed"), -2147483648, 2147483648) or int(saved_run.seed) != int(snapshot.seed):
		return false
	if not _save_integer(saved_run.get("stage"), 0, RoutePolicy.MAX):
		return false
	var stage: int = int(saved_run.stage)
	var kiosk = snapshot.get("kiosk", null)
	if not kiosk is bool:
		return false
	var terminal_delivered = saved_run.get("policy_terminal_delivered", false)
	var terminal_story_started = saved_run.get("policy_terminal_story_started", false)
	if not terminal_delivered is bool or not terminal_story_started is bool or (terminal_story_started and not terminal_delivered) or (terminal_delivered and kiosk):
		return false
	if kiosk and saved_run.has("policy_kiosk_settled") and not saved_run.policy_kiosk_settled is bool:
		return false
	var route = saved_run.get("route")
	var expected_route_size: int = stage + 1 + (1 if kiosk else 0)
	if not route is Array or route.size() != expected_route_size or route.size() > RoutePolicy.MAX:
		return false
	for district in route:
		if not _save_integer(district, 0, RoutePolicy.DISTRICT_COUNT):
			return false
	var prefix: Array = route.slice(0, stage + 1)
	if prefix.is_empty() or int(prefix[0]) != 0 or int(prefix[-1]) != int(snapshot.di):
		return false
	if RoutePolicy.paths(prefix, policy).is_empty():
		return false
	if kiosk and RoutePolicy.is_terminal(int(snapshot.di)):
		return false
	if not _policy_time(saved_run.get("time")):
		return false
	var times = saved_run.get("district_times")
	if not times is Array or times.size() != stage + (1 if (kiosk or terminal_delivered) else 0):
		return false
	if terminal_delivered and not RoutePolicy.is_terminal(int(snapshot.di)):
		return false
	for seconds in times:
		if not _policy_time(seconds):
			return false
	if saved_run.has("delivered") and not _save_integer(saved_run.get("delivered"), 0, 1000000):
		return false
	var doors = saved_run.get("route_doors")
	if not doors is Array:
		return false
	var expected_doors: Array = RoutePolicy.offer(prefix, policy, int(snapshot.seed), int(snapshot.loop))
	if doors.size() != expected_doors.size():
		return false
	for i in doors.size():
		var actual = doors[i]
		var expected: Dictionary = expected_doors[i]
		if not actual is Dictionary or actual.size() != 4 or not actual.has("to"):
			return false
		if not actual.get("final_signal") is bool or not actual.get("regional") is bool or not actual.get("contract") is String:
			return false
		var actual_to = actual.get("to")
		if actual_to != null and not _save_integer(actual_to, 0, RoutePolicy.DISTRICT_COUNT):
			return false
		if actual_to != expected.get("to") or actual.final_signal != expected.final_signal or actual.regional != expected.regional or actual.contract != expected.contract:
			return false
	var final_signal = saved_run.get("final_signal", false)
	if not final_signal is bool:
		return false
	if kiosk:
		var selected: int = int(route[stage + 1])
		var selected_offered := false
		for descriptor in doors:
			if descriptor.get("to") != null and int(descriptor.to) == selected and descriptor.final_signal == final_signal:
				selected_offered = true
				break
		if not selected_offered or (final_signal and selected != 3):
			return false
		if final_signal and (int(snapshot.loop) <= 0 or policy.guided):
			return false
		if RoutePolicy.paths(prefix + [selected], policy).is_empty():
			return false
	else:
		if final_signal:
			if int(snapshot.di) != 3 or int(snapshot.loop) <= 0 or policy.guided or stage <= 0:
				return false
			var previous_prefix: Array = prefix.slice(0, stage)
			var incoming: Array = RoutePolicy.offer(previous_prefix, policy, int(snapshot.seed), int(snapshot.loop))
			if not incoming.any(func(descriptor): return descriptor.to == 3 and descriptor.final_signal):
				return false
		elif int(snapshot.di) == 3 and stage > 0:
			var previous_prefix: Array = prefix.slice(0, stage)
			var incoming: Array = RoutePolicy.offer(previous_prefix, policy, int(snapshot.seed), int(snapshot.loop))
			if not incoming.any(func(descriptor): return descriptor.to == 3 and not descriptor.final_signal):
				return false
	return true

static func _policy_time(value) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and float(value) >= 0.0

static func _save_integer(value, low: int, high: int) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and value == floorf(value) and value >= low and value < high

## the line on the Continue button: district and night
func continue_label() -> Array:
	var s: Dictionary = Save.meta.get("suspend", {})
	var D: Dictionary = data.districts[int(s.di)]
	if int(s.di) == 3 and s.run.get("final_signal", false):
		return ["Last Call", "اخر ندا", int(s.loop) + 1]
	return [D.name, D.ar, int(s.loop) + 1]

func continue_run() -> void:
	if not can_continue():
		return
	menus.close()
	get_tree().paused = false
	var s: Dictionary = Save.ints(Save.meta.suspend)
	new_run(int(s.seed), bool(s.run.get("daily", false)))
	run.merge(s.run, true)
	if s.run.has("route_policy"):
		run.route_policy = s.run.route_policy.duplicate(true)
		run.route_doors = s.run.route_doors.duplicate(true)
	run.lantern_layout = s.run.get("lantern_layout", 0)
	run.live = true
	di = int(s.di); loop = int(s.loop)
	for k in NOUR_KEEP:
		if s.nour.has(k) and k != "flasks":
			nour.set(k, s.nour[k])
	var saved_flasks = s.nour.get("flasks", nour.MAX_FLASKS)
	if _save_integer(saved_flasks, 0, nour.MAX_FLASKS + 1):
		nour.flasks = int(saved_flasks)
	for k in COMBAT_KEEP:
		if s.combat.has(k):
			combat.set(k, s.combat[k])
	_restore_legacy_weapons(s.nour)
	nour.trail = nour.hp
	nour.mana = float(nour.mana); nour.mana_max = float(nour.mana_max)
	var p0: Dictionary = nour.PERKS0.duplicate()
	p0.merge(nour.perks, true)
	p0.cdMul = float(p0.cdMul)
	nour.perks = p0
	combat.pigeon.on = bool(s.get("pigeon", false))
	if s.run.has("route_policy") and s.run.get("policy_terminal_delivered", false):
		if s.run.get("policy_terminal_story_started", false):
			_show_over(true)
		else:
			_after_deliver()
	elif s.get("kiosk", false):
		_show_kiosk()
	else:
		start_district()

func _restore_legacy_weapons(saved: Dictionary) -> void:
	if nour.weapon == "tanaya":
		nour.weapon = "matwa"
	if nour.weapon_alt == "tanaya":
		nour.weapon_alt = "matwa"
	var legacy: String = str(saved.get("sec", ""))
	if not combat.SECONDS.has(legacy) or legacy in [nour.weapon, nour.weapon_alt]:
		return
	# Before Round 77, a save never stored a Y slot.
	if str(saved.get("weapon_alt", "")).is_empty():
		nour.weapon_alt = legacy
		nour.mark_alt = ""
	else:
		run.recovered_weapon = legacy

func to_title() -> void:
	dispatch_step = -1
	_dispatch_done = Callable()
	practice = false
	get_tree().paused = false
	state = "title"
	hud.pad.reset_movement()
	hud.hide()
	Audio.song("menu_theme")
	menus.show_title()

func start_practice(weapon: String, throwable: String, alt_weapon := "", skill := "nova", alt_skill := "ward") -> void:
	menus.close()
	get_tree().paused = false
	new_run(47, false)
	practice = true
	var tiles: Array = []
	for row in 18:
		tiles.append("################################" if row >= 16 else "#..............................#")
	tiles[11] = "#................====..........#"
	var level := MazeGen.new().strip([{id = "practice", kind = "roof", rows = tiles}])
	level.D = data.districts[0]
	room.load_level(level)
	combat.reset(room.lv, 0)
	combat.heat = []
	combat.rule = ""
	backdrop.event = ""
	backdrop.setup(level.D, seed_value)
	for station in [400.0, 610.0, 810.0]:
		combat.lv.enemies.append({type = "ghoul", x = station, y = 422.0, w = 42, h = 58, hp = 1000.0, max = 1000.0,
			vx = 0.0, vy = 0.0, face = -1, state = "idle", t = 0.0, cd = 0.0, min_x = station, max_x = station,
			flash = 0.0, kb_t = 0.0, anim = 0.0, dead = false, ground = true, practice_dummy = true})
	nour.weapon = weapon
	nour.weapon_alt = throwable if alt_weapon.is_empty() else alt_weapon
	nour.weapon_cd = 0.0
	nour.weapon_alt_cd = 0.0
	nour.sec = ""
	nour.skill = skill
	nour.skill_alt = alt_skill
	nour.mana = nour.mana_max
	nour.place(Vector2(195, 430))
	map_open = false
	hud.close_map()
	hud.map_full.wp = -1
	hud._card_t = hud._card_len
	hud.cine.intro_t = 0.0
	hud.cine.iris_v = 1.0
	hud.cine.iris_t = 1.0
	hud.show()
	hitstop = 0.0
	slowmo = 1.0
	_call_t = 0.0
	_event_t = 0.0
	state = "play"
	cam_tl = _cam_target()
	_apply_cam()
	Audio.district_song(0)
	hud.say("Weapon practice · Pause to change loadout or leave.", "تجربة السلاح · افتح الاستراحة عشان تغيّر العِدّة أو تخرج.", 6.0)

func resume() -> void:
	hud.pad.reset_movement()
	for action in ["jump", "attack", "weapon_alt", "skill", "skill_alt", "dash", "move_down", "flask"]:
		if Input.is_action_pressed(action) or Input.is_action_just_pressed(action):
			_ui_actions_held[action] = true
	menus.close()
	get_tree().paused = false
	state = "play"

func give_up() -> void:
	get_tree().paused = false
	menus.close()
	run.cause = ""
	_show_over(false)

static func _today() -> String:
	var d := Time.get_date_dict_from_system()
	return "%04d-%02d-%02d" % [d.year, d.month, d.day]

func _daily_seed() -> int:
	return int(_today().replace("-", ""))

func _vary_regular_population(level: Dictionary) -> void:
	if not (run.get("explore_delivery", false) or run.get("far_exits", false)) or level.has("landscape") or level.has("relays"):
		return
	var draw := RandomNumberGenerator.new()
	draw.seed = hash([seed_value, di, loop, "district-population"])
	# Use run-seeded thinning on regular encounters. Keep named enemies and bosses.
	for i in range(level.enemies.size() - 1, -1, -1):
		var enemy: Dictionary = level.enemies[i]
		if enemy.type == "smoke" and not enemy.get("elite", false) and draw.randf() < 0.13:
			level.enemies.remove_at(i)
	for dog in level.dogs:
		dog.face = -1 if draw.randf() < 0.5 else 1
		dog.vx = absf(dog.vx) * dog.face * draw.randf_range(0.8, 1.25)
	for bird in level.birds:
		bird.vx *= draw.randf_range(0.82, 1.22)
		bird.phase = draw.randf_range(0.0, TAU)

func start_district(play_music := true) -> void:
	var policy_mode := _policy_active()
	if policy_mode and not RoutePolicy.valid_policy(run.get("route_policy")):
		hud.say("This route snapshot is invalid and cannot be entered.", "بيانات المسار دي مش سليمة ومينفعش ندخلها.", 4.0)
		return
	_prepare_shift_entry()
	hud.show()
	if run.get("live", false) and not policy_mode:
		_suspend()
	var policy_offers: Array = []
	if policy_mode:
		policy_offers = _policy_offers()
		if policy_offers.is_empty():
			hud.say("No valid exits could be prepared for this route.", "مقدرناش نجهّز أبواب سليمة للمسار ده.", 4.0)
			return
		run.route_doors = policy_offers.duplicate(true)
	has_key = false
	map_open = false
	dying = 0.0
	delivering = 0.0
	hitstop = 0.0
	slowmo = 1.0
	d_time = 0.0
	state = "play"
	var tower: bool = di == 3 and run.get("final_signal", false)
	var campaign_layout: bool = not run.daily and run.get("lantern_layout", 0) >= 2
	var layout_seeds := preload("res://scripts/lantern_maze.gd")
	var variant: int = layout_seeds.variant_for(seed_value) if campaign_layout else 0
	var map_id: int = layout_seeds.LAST_CALL if tower else di
	var layout_seed: int = layout_seeds.seed_for(map_id, variant) if campaign_layout else seed_value
	var district: Dictionary = data.districts[di].duplicate()
	district.visual_profile = 14 if tower else di
	var lvd: Dictionary
	if tower:
		district = district.duplicate()
		district.merge({name = "Last Call", ar = "اخر ندا", storm = false,
			sub = "Climb the mast and tune three relays", subA = "اطلع البرج وظبّط التلات محطات",
			warn = "Press ↓ at each relay", warnA = "دوس ↓ عند كل محطة"}, true)
		if play_music:
			Audio.song("st_signal")
		lvd = MazeGen.new().broadcast_tower(district, variant)
	else:
		if play_music:
			Audio.district_song(di)
		var split_finale: bool = not policy_mode and run.stage == 1 and loop > 0 and not run.daily
		var regional_exit: int = EgyptRoutes.GATEWAYS.get(di, -1) if split_finale else -1
		if EgyptRoutes.TRANSFERS.has(di):
			lvd = MazeGen.new().landscape_finale(district, di, loop, layout_seed, variant)
		else:
			if policy_mode:
				lvd = MazeGen.new().generate(di, loop, layout_seed, data, true, false, -1, false, not run.daily and run.get("lantern_layout", 0) >= 1, campaign_layout, variant if run.stage == 1 and not run.get("shift", {}).is_empty() else -1, run.get("far_exits", false), run.get("varied_rooms", false), run.get("crossroads", false), policy_offers)
			else:
				lvd = MazeGen.new().generate(di, loop, layout_seed, data, true, split_finale, regional_exit, loop > 0 and not run.daily, not run.daily and run.get("lantern_layout", 0) >= 1, campaign_layout, variant if run.stage == 1 and not run.get("shift", {}).is_empty() else -1, run.get("far_exits", false), run.get("varied_rooms", false), run.get("crossroads", false))
			if policy_mode and lvd.is_empty():
				hud.say("The selected route could not be generated safely.", "المسار المختار مقدرناش نولّده بأمان.", 4.0)
				return
			Extras.apply(lvd, di, loop, seed_value, district, run.get("stage", -1))
			if not policy_mode:
				_pick_doors(lvd)
		if run.get("rule", "") in ["wedding", "power"]:
			lvd.event = run.rule
		if run.get("heat", []).has("dark") and not district.get("storm", false):
			lvd.event = "power"
		if run.get("late_shift", false) and run.stage == 1:
			lvd.event = "power"
	if policy_mode:
		var generated_exits: Array = lvd.get("exits", [])
		if lvd.is_empty() or generated_exits.size() != policy_offers.size():
			hud.say("The selected route did not produce its promised exit.", "المسار المختار ماطلعش ببابه الموعود.", 4.0)
			return
		for i in policy_offers.size():
			var generated: Dictionary = generated_exits[i]
			var offered: Dictionary = policy_offers[i]
			if generated.get("to") != offered.get("to"):
				hud.say("The generated exit no longer matches the route.", "الباب المتولد مبقاش مطابق للمسار.", 4.0)
				return
			if not tower and not EgyptRoutes.TRANSFERS.has(di):
				for field in ["final_signal", "regional", "contract"]:
					if generated.get(field) != offered.get(field):
						hud.say("The generated exit metadata is inconsistent.", "بيانات الباب المتولد مش متطابقة.", 4.0)
						return
	_vary_regular_population(lvd)
	# Keep the seeded maze layout stable while retiring kite encounters from active runs.
	lvd.enemies = lvd.enemies.filter(func(enemy): return enemy.type != "kite")
	room.load_level(lvd)
	var revealed: Dictionary = run.get("explored_maps", {})
	for cell_id in revealed.get("%d:%d" % [loop, di], []):
		if cell_id >= 0 and cell_id < lvd.maze.seen.size():
			lvd.maze.seen[cell_id] = 1
	var platform: String = district.get("platform", "")
	if di == 7:
		platform = "planter"
	elif di == 8:
		platform = "scaffold"
	if not platform.is_empty() and not lvd.has("landscape"):
		_add_route_platforms(platform, district.get("speed", 65.0 if di == 7 else 115.0))
	backdrop.event = room.lv.get("event", "")
	backdrop.setup(district, seed_value)
	combat.reset(room.lv, loop)
	if ml("network"):   # "Am Sayed's network": every kiosk found from the start
		for k in room.lv.kiosks:
			k.on = true
	if ml("thermos"):
		nour.hp = mini(nour.max_hp, nour.hp + 15 * ml("thermos")); nour.trail = nour.hp
	if district.get("storm", false):
		unlock_page("khamaseen")
	_call_t = 6.0 if di == 0 and loop == 0 and not run.daily else 3.0
	_event_t = 8.5 if room.lv.get("event", "") != "" else 0.0
	combat.goals = 0; combat.iftars = 0; combat.thunders = 0; combat.freeze = 0.0; combat.fireworks.clear()
	_goal_t = randf_range(16.0, 26.0)
	_iftar_t = 22.0
	_bolt_t = 6.0
	_setup_side()
	_setup_signal()
	_setup_tags()
	_setup_hex()
	_setup_express()
	_setup_cats()
	_setup_gas()
	_setup_props()
	_setup_campaign_section()
	_setup_shift_room()
	if not run.daily and (lvd.has("landscape") or lvd.has("tower_guard")):
		preload("res://scripts/finale_afareet.gd").place(lvd, loop)
	if lvd.get("landscape", "") == "harbour":
		lvd.returning_harbour = "delivered" in Save.district_progress(11)
	if not run.daily:
		var native := preload("res://scripts/district_afareet.gd").place(room, di, loop)
		lvd.enemies.append(native)
		if di == 0:
			native.ticket_floor = native.y + native.h
		if run.get("crossroads", false):
			preload("res://scripts/roaming_cast.gd").place(room, seed_value, di, loop)
	_setup_ardi()
	_setup_arena()
	if not run.daily:
		CampaignSections.space_encounters(room, di, loop)
		if di == 0:
			_setup_ticket_encounter()
	if play_music and room.lv.get("event", "") == "ramadan":
		Audio.song("ramadan")   # Ramadan night has its own tune (and a drum, like the mesaharati's)
		unlock_page("ramadan")
	nour.atk = null; nour.inv = 0.0; nour.sec_cd = 0.0
	nour.weapon_cd = 0.0; nour.weapon_alt_cd = 0.0
	nour.place(room.spawn_point())
	if run.has("recovered_weapon"):
		room.lv.items.append({kind = "s", id = run.recovered_weapon, x = nour.x + 72.0, y = nour.y + nour.H - 12.0,
			gone = false, block = false, recovered_weapon = true})
	cam_tl = _cam_target(); zoom = 1.22; _apply_cam()
	hud.district_card(district, loop, seed_value)
	hud.map_full.wp = -1
	hud.close_map()
	if policy_mode and run.get("live", false):
		var entry_error: Error = _policy_record_entry()
		if entry_error != OK:
			hud.say("Campaign entry could not be saved. Delivery is locked until the save succeeds.", "دخول المنطقة ما اتحفظش. التسليم هيفضل مقفول لحد ما الحفظ ينجح.", 4.0)

## Godot round 29: Downtown's two delivery doors lead to two of the five middle districts, drawn from the
## seed (own stream), so each night offers a different fork, like the branching paths between biomes in
## a roguelike. Each door has its district's name over it (combat._draw_door_signs).
const MIDDLE := [1, 2, 4, 5, 6, 7, 8]
const EgyptRoutes := preload("res://scripts/egypt_routes.gd")
const CampaignSections := preload("res://scripts/campaign_sections.gd")

func _add_rooftop_districts() -> void:
	var garden: Dictionary = data.districts[6].duplicate(true)
	garden.merge({name = "Pigeon Loft Roof", ar = "سطح الغية", sub = "Pigeon lofts and roof gardens", subA = "غيّات الحمام وزرع السطوح",
		warn = "Ride the planter lifts and watch for diving pigeons.", warnA = "اركب أحواض الزرع اللي بتتحرّك وخد بالك من الحمام وهو بينزل.",
		sky = ["#25283c", "#3c675c", "#e8bc7c"], far = "#485954", mid = "#314840", win = "#e5d697", dark = 0.08}, true)
	var scaffold: Dictionary = data.districts[5].duplicate(true)
	scaffold.merge({name = "The Scaffold", ar = "السقالة", sub = "Unfinished floors and hanging lifts", subA = "أدوار لسه بتتبني وسقالات معلّقة",
		warn = "Time your jump onto the hanging platforms.", warnA = "استنى السقالة تقرّب وبعدين نطّ عليها.",
		sky = ["#171930", "#4f3e57", "#d29271"], far = "#4b394b", mid = "#36283b", win = "#ffd795"}, true)
	data.districts.append_array([garden, scaffold])
	data.sizes.append_array([{c = 6, r = 2}, {c = 5, r = 4}])

func _add_route_platforms(platform: String, speed: float) -> void:
	if platform not in ["planter", "scaffold"]:
		_add_regional_platforms(platform, speed)
		return
	var added := 0
	for cell in room.cells:
		if cell.kind != "roof":
			continue
		for row in range(12, 17):
			var x: float = cell.x + 270.0
			var floor_y: float = cell.y + row * room.TS
			var clear := true
			for offset in range(0, 241, 30):
				if room.tile_at(x + offset, floor_y + 4) != "#" or room.tile_at(x + offset, floor_y - 60) != ".":
					clear = false
					break
			if not clear:
				continue
			var platform_y := floor_y - 60.0
			var mover := {x0 = x, x1 = x + 150.0, sp = speed, dir = 1, wait = 0.0}

			room.oneway.append({x = x, y = platform_y, w = 84.0, h = 8.0, plank = true,
				route_platform = platform,
				mover = mover})
			added += 1
			break
		if added >= 4:
			return
func _add_regional_platforms(platform: String, speed: float) -> void:
	var added := 0
	for cell in room.cells:
		if cell.kind != "roof":
			continue
		var pad := _regional_platform_pad(cell, platform == "rig")
		if pad == Rect2():
			continue
		var mover := {x0 = pad.position.x, x1 = pad.end.x, sp = speed, dir = 1, wait = 0.0}
		if platform == "rig":
			mover.y0 = pad.position.y
			mover.y1 = pad.position.y - 32.0
		room.oneway.append({x = pad.position.x, y = pad.position.y, w = 72.0, h = 8.0, plank = true,
			route_platform = platform, mover = mover})
		added += 1
		if added >= 4:
			return

func _regional_platform_pad(cell: Dictionary, slope: bool) -> Rect2:
	# Three clear tiles fit the deck at either end. The extra tile above a rig
	# lets the player ride uphill without brushing an overhang.
	var clearance := 4 if slope else 3
	for row in range(8, 18):
		var span := 0
		for col in range(2, 30):
			var x: float = cell.x + col * room.TS
			var y: float = cell.y + row * room.TS
			var clear: bool = room.tile_at(x + 4, y + 4) == "#"
			for step in range(1, clearance + 1):
				clear = clear and room.tile_at(x + 4, y + 4 - step * room.TS) == "."
			span = span + 1 if clear else 0
			if span == 5:
				return Rect2(x - 4 * room.TS, y - 52.0, 72.0, 0.0)
	return Rect2()

func _pick_doors(lv: Dictionary) -> void:
	if di != 0 or lv.get("exits", []).size() < 2:
		return
	var rr := RandomNumberGenerator.new()
	rr.seed = hash([seed_value, loop, "doors29"])
	var pool := MIDDLE.duplicate()
	for ex in lv.exits.slice(0, 2):
		var k := rr.randi_range(0, pool.size() - 1)
		ex.to = pool[k]
		pool.remove_at(k)
	if loop > 0 and not run.daily:
		var preferred: int = run.get("preferred_gateway", -1)
		var gateways: Array = EgyptRoutes.GATEWAYS.keys()
		gateways.erase(lv.exits[0].to)
		lv.exits[1].to = gateways[rr.randi_range(0, gateways.size() - 1)]
		if gateways.has(preferred):
			lv.exits[1].to = preferred

func room_label(i: int) -> Array:
	var c: Dictionary = room.cells[i]
	var plan: Dictionary = room.lv.maze.get("lantern_plan", {})
	if plan.has("profile"):
		if i == plan.reward:
			return ["Side cache", "مخبأ جانبي"]
		if i == plan.join:
			return ["Kiosk junction", "ملتقى الكشك"]
		var links: Array = room.lv.maze.adj[i]
		if links.size() >= 3:
			return ["Crossroads", "مفترق الطرق"]
		if c.up and c.down:
			return ["Through shaft", "منور متصل"]
		if c.left and c.right:
			return ["Cross passage", "ممر عابر"]
	elif not plan.is_empty():
		if i == plan.fork:
			return ["Lantern crossroads", "مفترق الفوانيس"] if di == 1 else ["Crossroads", "مفترق الطرق"]
		if i == plan.join:
			return ["Kiosk junction", "ملتقى الكشك"]
		if i == plan.reward:
			return ["Treasure alcove", "ركن الكنز"]
		if i in plan.alley and i not in plan.roofs:
			return ["Lantern alleys", "حارات الفوانيس"] if di == 1 else ["Lower route", "السكة اللي تحت"]
		if i in plan.roofs:
			return ["Rooftop passage", "ممر السطوح"]
	match room.lv.get("landscape", ""):
		"harbour":
			return [["Eastern Harbour", "المينا الشرقي"], ["Outer pier", "الرصيف الخارجي"]][i]
		"ridge":
			return [["Granite pass", "ممر الجرانيت"], ["Sheltered oasis", "الواحة المحمية"]][i]
		"islands":
			return [["Nile crossing", "معدّية النيل"], ["Temple terraces", "مصاطب المعبد"]][i]
	if room.lv.has("relays"):
		return [["Antenna deck", "سطح الهوائي"], ["Relay rig", "سقالة الإرسال"], ["Tower entrance", "مدخل البرج"]][i]
	return room_names.get(c.tpl, [c.tpl, c.tpl])

# ---------------------------------------------------------------- the tick

func _physics_process(dt: float) -> void:
	if state == "dying":
		dying -= dt
		if dying <= 0:
			_show_over(false)
		return
	if state == "deliver":
		delivering -= dt
		# the camera drifts to the door while the card shows (deliver state in frame() on the web)
		if _door:
			cam_tl.x = _clamp_x(lerpf(cam_tl.x, _door.x - VIEW_W * 0.5, dt * 2))
		if delivering <= 0:
			_after_deliver()
		return
	if state != "play" or map_open:
		return
	if hitstop > 0:
		hitstop -= dt
		return
	slowmo = minf(1.0, slowmo + dt * 1.5)
	dt *= slowmo * Save.speed_mul()
	run.time += dt
	d_time += dt
	nour.regenerate_mana(dt)
	if _gameplay_action_ready("flask") and Input.is_action_just_pressed("flask") and nour.drink_flask():
		Audio.sfx("pick")
	_music_combat()
	if _shot == "" and not practice:
		tips.update(self, dt)   # first-time tips (scenes/tips.gd)
		_look_around(dt)
	if _call_t > 0:
		_call_t -= dt
		if _call_t <= 0 and di < STORY.calls.size():
			var c: Array = ["Restore the relays. The crew is waiting at the top.", "رجّع الإشارة. فريق الإذاعة مستنيك فوق."] if room.lv.has("relays") else STORY.calls[di]
			hud.say("Mona: " + c[0], "منى: " + c[1], 4.5)
	if room.lv.get("event", "") == "match" and _shot == "":
		_goal_t -= dt
		if _goal_t <= 0:
			_goal_t = randf_range(30.0, 45.0)
			combat.goal()
			if combat.goals >= 3: _ach("hattrick")
	if room.lv.get("event", "") == "rain" and state == "play":
		_bolt_t -= dt
		if _bolt_t <= 0:
			_bolt_t = randf_range(9.0, 18.0)
			backdrop.soft = Save.settings.get("flash", false)
			backdrop.flash = 1.0
			Audio.sfx("thunder", 0.9)
			shake = maxf(shake, 3.0)
			combat.thunders += 1
			if combat.thunders >= 5: _ach("storm")
	if room.lv.get("event", "") == "ramadan" and _shot == "" and state == "play":
		_iftar_t -= dt
		if _iftar_t <= 0:
			_iftar_t = 55.0
			combat.iftar()
			combat.iftars += 1
			if combat.iftars >= 3: _ach("iftar")
	if _event_t > 0:
		_event_t -= dt
		if _event_t <= 0:
			var ev: Array = EVENT_CALL.get(room.lv.event, ["", ""])
			hud.say("Mona: " + ev[0], "منى: " + ev[1], 5.0)
	nour.inp.left = Input.is_action_pressed("move_left")
	nour.inp.right = Input.is_action_pressed("move_right") or _auto_run
	nour.touch_x = hud.pad.movement_axis()
	nour.inp.down = _gameplay_action_ready("move_down") and Input.is_action_pressed("move_down")
	var jump_ready := _gameplay_action_ready("jump")
	nour.inp.jump = jump_ready and Input.is_action_pressed("jump")
	if jump_ready and Input.is_action_just_pressed("jump"):
		nour.on_jump()
	if jump_ready and Input.is_action_just_released("jump"):
		nour.on_jump_up()
	if _gameplay_action_ready("dash") and Input.is_action_just_pressed("dash"):
		nour.on_dash()
	var attack_ready := _gameplay_action_ready("attack")
	nour.inp.attack = attack_ready and Input.is_action_pressed("attack")
	if attack_ready and Input.is_action_just_pressed("attack"):
		combat.on_attack()
	var alt_ready := _gameplay_action_ready("weapon_alt")
	nour.inp.weapon_alt = alt_ready and Input.is_action_pressed("weapon_alt")
	if alt_ready and Input.is_action_just_pressed("weapon_alt"):
		combat.on_attack(1)
	if _gameplay_action_ready("skill") and Input.is_action_just_pressed("skill"):
		combat.on_skill()
	if _gameplay_action_ready("skill_alt") and Input.is_action_just_pressed("skill_alt"):
		combat.on_skill(1)
	nour.step(dt)
	if state != "play":
		return
	if practice:
		nour.mana = nour.mana_max
		if dispatch_step >= 0 and not hud.has_message() and absf(nour.x + 10.0 - DISPATCH[dispatch_step].x) < 75.0:
			_show_dispatch_hint()
	else:
		_upd_maze()
	# camera: same lead and easing as the web (look ahead where Sotouhy faces)
	var t := _cam_target()
	cam_tl.x = _clamp_x(lerpf(cam_tl.x, t.x, dt * 4))
	cam_tl.y = _clamp_y(lerpf(cam_tl.y, t.y, dt * 3))
	shake = maxf(0.0, shake - dt * 30)

func offer_loadout(item: Dictionary) -> bool:
	if state != "play" or map_open:
		return false
	state = "loadout"
	hud.pad.reset_movement()
	nour.inp.attack = false
	nour.inp.weapon_alt = false
	menus.show_loadout_choice(item, func(slot: int):
		if state != "loadout":
			return
		if slot >= 0:
			combat.equip_pickup(item, slot)
			if item.get("recovered_weapon", false):
				item.erase("recovered_weapon")
				run.erase("recovered_weapon")
		for action in ["weapon_alt", "attack", "skill_alt", "skill", "jump", "dash"]:
			if Input.is_action_pressed(action):
				_ui_actions_held[action] = true
		menus.close()
		state = "play")
	return true

## Mona's side orders (Godot only): a parcel waits somewhere in the district, and it goes to one of Am Sayed's
## other kiosks. Both are marked on the map. Optional: a bonus in money, noor and score.
func _setup_side() -> void:
	var lv: Dictionary = room.lv
	lv.side = {}
	_side_t = 0.0
	if not lv.has("maze") or lv.kiosks.size() < 2 or lv.coins.is_empty() or data.districts[di].get("storm", false):
		return
	var rr := RandomNumberGenerator.new()
	rr.seed = seed_value * 31 + di * 977 + loop * 7919 + 5
	var ki := rr.randi_range(1, lv.kiosks.size() - 1)
	var k: Dictionary = lv.kiosks[ki]
	var far: Array = lv.coins.filter(func(c): return room.cell_of(c.x, c.y) != 0 and room.cell_of(c.x, c.y) != k.cell)
	if far.is_empty():
		return
	var c: Dictionary = far[rr.randi_range(0, far.size() - 1)]
	lv.side = {x = c.x, y = c.y - 4, got = false, done = false, k = ki}
	_side_t = 13.0

func _upd_side(dt: float) -> void:
	var sd: Dictionary = room.lv.get("side", {})
	if sd.is_empty() or sd.done:
		return
	if _side_t > 0:
		_side_t -= dt
		if _side_t <= 0:
			hud.say("Mona: Side order! Someone left a parcel in this district. It's on your map. Take it to Am Sayed's other kiosk for a tip.", "منى: أوردر جانبي! حد ساب طرد في الحتة دي. هتلاقيه على الخريطة. وصّله لكشك عم سيد التاني وخد بقشيش.", 5.0)
	if not sd.got:
		if Vector2(nour.x + 10 - sd.x, nour.y + 17 - sd.y).length() < 26:
			sd.got = true
			Audio.sfx("pick")
			Controls.rumble(0.3, 0.4, 140)
			hud.say("Side order picked up. Take it to the kiosk marked on your map.", "خدت الطرد. وصّله للكشك اللي متعلّم على الخريطة.", 3.5)
		return
	var k: Dictionary = room.lv.kiosks[sd.k]
	if nour._overlap(k):
		sd.done = true
		run.sides = int(run.get("sides", 0)) + 1
		nour.coins += 25
		nour.noor += 12
		Save.meta.sides = int(Save.meta.get("sides", 0)) + 1
		Audio.sfx("deliver", 0.7)
		shake = 4.0
		combat.float_text(nour.x + 10, nour.y - 30, Lang.t("Side order delivered! +25 · +12 noor", "الأوردر الجانبي وصل! +25 · +12 نور"), "#ffd36b", true, 2.0)
		if int(Save.meta.sides) >= 5: _ach("sides5")

## Godot round 22: graffiti. Each maze district has two blank wall patches (lv.tags). Dash through one
## (on the ground, in the air, or with the dash strike) and Sotouhy sprays a tag in Masri on it.
## +6 noor and +100 score each; the art is drawn by combat._draw_tags().
const TAG_WORDS := [
	["سطوحي عدّى من هنا", "Sotouhy passed by here"],
	["السطوح بتاعتنا", "The roofs are ours"],
	["الشاي جاهز؟", "Is the tea ready?"],
	["حاسب العفاريت", "Watch out for the afareet"],
	["القاهرة ما بتنامش", "Cairo never sleeps"],
	["ارفع راسك لفوق", "Keep your head up high"],
	["سطوحي", "Sotouhy"],
	["الأوردر وصل", "Order delivered"],
	["يا ساتر يا رب", "Lord, keep us safe"],
	["الحمام بيطير أعلى", "The pigeons fly higher"],
]
const TAG_COLS := [["ff5f9e", "ffe14d"], ["4dd6ff", "ff8a3d"], ["7dff6b", "b25cff"], ["ffd34d", "ff4d4d"], ["ff9f43", "45f0c8"]]

func _setup_tags() -> void:
	var lv: Dictionary = room.lv
	lv.tags = []
	if not lv.has("maze") or lv.coins.size() < 6:
		return
	var rr := RandomNumberGenerator.new()
	rr.seed = seed_value * 53 + di * 613 + loop * 4049 + 11
	var used := [0]
	var sd: Dictionary = lv.get("side", {})
	if not sd.is_empty():
		used.append(room.cell_of(sd.x, sd.y))
	for i in 2:
		var pool: Array = lv.coins.filter(func(c): return not used.has(room.cell_of(c.x, c.y)))
		if pool.is_empty():
			break
		var c: Dictionary = pool[rr.randi_range(0, pool.size() - 1)]
		used.append(room.cell_of(c.x, c.y))
		lv.tags.append({x = c.x, y = c.y - 6, done = false, t = 0.0, w = rr.randi_range(0, TAG_WORDS.size() - 1), c = rr.randi_range(0, TAG_COLS.size() - 1), seed = rr.randi()})

func _upd_tags(dt: float) -> void:
	for tg in room.lv.get("tags", []):
		if tg.done:
			tg.t += dt
			continue
		var dashing: bool = nour.dash_t > 0 or (nour.atk != null and nour.atk.get("dash", false))
		var d := Vector2(nour.x + 10 - tg.x, nour.y + 17 - tg.y)
		if not Save.meta.get("tagHint", 0) and d.length() < 90:
			Save.meta.tagHint = 1
			hud.say("A blank wall! Dash through it to spray a tag.", "حيطة فاضية! زق فيها عشان ترسم جرافيتي.", 3.5)
		if dashing and absf(d.x) < 64 and absf(d.y) < 38:
			tg.done = true; tg.t = 0.0
			run.tags = int(run.get("tags", 0)) + 1
			Save.meta.tags = int(Save.meta.get("tags", 0)) + 1
			nour.noor += 6
			Audio.sfx("spray")
			Controls.rumble(0.25, 0.2, 160)
			var cols: Array = TAG_COLS[tg.c]
			for k in 26:
				combat.parts.append({x = tg.x + randf_range(-40, 40), y = tg.y + randf_range(-14, 14), vx = randf_range(-40, 40), vy = randf_range(-50, 10), g = 160.0, life = randf_range(0.3, 0.7), max = 0.7, col = Color(cols[k % 2]), s = randf_range(2, 4)})
			var wd: Array = TAG_WORDS[tg.w]
			combat.float_text(tg.x, tg.y - 34, Lang.t("Tag: \"%s\" +6 noor" % wd[1], "جرافيتي: «%s» +6 نور" % wd[0]), "#" + str(cols[1]), true, 2.2)
			if int(Save.meta.tags) >= 12: _ach("tags12")

## Godot round 23: the hexed parcel (طرد معمول له عمل), a risk you choose. From the second district on
## (and on every later night), about half the maze districts hide one. Press ↓ on it for a big tip
## (60 money, 25 noor, full mana), but you're hexed: until you defeat 8 more afareet (10 on later
## nights), any hit that lands takes all your life. Lifting it gives +15 noor (combat.kill_enemy).
func _setup_hex() -> void:
	var lv: Dictionary = room.lv
	lv.hex = {}
	if not lv.has("maze") or (di == 0 and loop == 0) or lv.coins.size() < 8:
		return
	var rr := RandomNumberGenerator.new()
	rr.seed = seed_value * 71 + di * 389 + loop * 6151 + 23
	if rr.randf() > 0.5:
		return
	var used := [0]
	for tg in lv.get("tags", []):
		used.append(room.cell_of(tg.x, tg.y))
	var sd: Dictionary = lv.get("side", {})
	if not sd.is_empty():
		used.append(room.cell_of(sd.x, sd.y))
	var pool: Array = lv.coins.filter(func(c): return not used.has(room.cell_of(c.x, c.y)))
	if pool.is_empty():
		return
	var c: Dictionary = pool[rr.randi_range(0, pool.size() - 1)]
	lv.hex = {x = c.x, y = c.y - 4, open = false, msg = false}

func _hex_near() -> bool:
	var hx: Dictionary = room.lv.get("hex", {})
	return state == "play" and not hx.is_empty() and not hx.open and Vector2(nour.x + 10 - hx.x, nour.y + 17 - hx.y).length() < 32

func _upd_hex() -> void:
	var hx: Dictionary = room.lv.get("hex", {})
	if hx.is_empty() or hx.open or hx.msg:
		return
	if Vector2(nour.x + 10 - hx.x, nour.y + 17 - hx.y).length() < 110:
		hx.msg = true
		hud.say("A hexed parcel! Press Down to open it: a big tip, but until you defeat %d afareet, one hit ends your night." % hex_kills(), "طرد معمول له عمل! دوس تحت عشان تفتحه: بقشيش كبير، بس لحد ما تغلب %d عفاريت، ضربة واحدة تخلّص ليلتك." % hex_kills(), 5.0)

func hex_kills() -> int:
	return 8 if loop == 0 else 10

func open_hex() -> void:
	var hx: Dictionary = room.lv.hex
	hx.open = true
	var n: int = 60 * nour.perks.mult
	nour.coins += n
	nour.noor += 25
	nour.mana = nour.mana_max; nour.mana_flash = 1
	nour.curse = hex_kills()
	run.hexes = int(run.get("hexes", 0)) + 1
	Audio.sfx("hex")
	shake = 6.0
	Controls.rumble(0.6, 0.8, 300)
	combat.puff(hx.x, hx.y, 34, Color("8a4dff"), 220, -80, 4, 1.0)
	combat.float_text(hx.x, hx.y - 30, Lang.t("+%s · +25 noor · HEXED: defeat %d afareet" % [Menus.money(n), nour.curse], "+%s · +25 نور · عليك عمل: اغلب %d عفاريت" % [Menus.money(n), nour.curse]), "#c89bff", true, 2.6)

## Godot round 25: the express chest. In each maze district, the small chest farthest from the start
## sits behind one of Am Sayed's shop shutters, which comes down when its timer runs out (more time the
## farther it is). Reach it in time for +30 money, +15 noor and full mana on top of what's inside.
func _setup_express() -> void:
	var lv: Dictionary = room.lv
	var sp: Dictionary = lv.get("spawn", {x = nour.x, y = nour.y})
	var best = null
	var bd := 0.0
	for c in lv.chests:
		if c.big:
			continue
		var d := Vector2(c.x - sp.x, c.y - sp.y).length()
		if d > bd:
			bd = d; best = c
	if best == null or bd < 600 or not lv.has("maze"):
		return
	best.express = true
	best.limit = clampf(bd / 120.0 + 22.0, 35.0, 95.0)
	best.left = best.limit

func _upd_express(dt: float) -> void:
	for c in room.lv.chests:
		if not c.get("express", false) or c.open or c.get("shut", false):
			continue
		if d_time > 1.5 and not Save.meta.get("expressHint", 0):
			Save.meta.expressHint = 1
			hud.say("Express chest! Am Sayed's shutter comes down when the timer runs out. It's marked on your map.", "صندوق إكسبريس! رولّا عم سيد هتنزل لما الوقت يخلص. متعلّم على الخريطة.", 4.5, true)
		c.left -= dt
		if c.left <= 0:
			c.left = 0.0; c.shut = true
			Audio.sfx("crate", 0.6)
			hud.say("The express shutter came down.", "رولّا الإكسبريس نزلت.", 2.5, true)

## Godot round 26: the rooftop arena (حلبة السطح). About half the districts have a rug laid out on a
## flat roof between two lamp posts. Press ↓ on the rug and 3 waves of afareet (2, 3, then 4) come out of
## smoke portals. Beat them all without leaving the posts for a trunk's worth of money, 20 noor and a
## weapon with a craft mark. Walk out past a post and the fight is forfeit (the afareet stay).
const ARENA_WAVES := [2, 3, 4]
const DistrictTrials = preload("res://scripts/district_trials.gd")

func _trial_key() -> String:
	return "%d:%d" % [loop, di]

func route_trial(district: int) -> Dictionary:
	if district == 8 and loop == 0:
		return {}
	return DistrictTrials.TRIALS.get(district, {})

func trial_mastery_hint(district: int) -> String:
	var seconds: float = DistrictTrials.mastery_rule(district).seconds
	if seconds > 0.0:
		return Lang.t("Mastery: finish in %d s" % int(seconds), "إتقان: خلّص في %d ثانية" % int(seconds))
	return Lang.t("Mastery: finish without taking damage", "إتقان: خلّص من غير ما تتصاب")

func _on_courier_hurt(_damage: int, _cause: String) -> void:
	shake = 12.0
	Audio.sfx("hurt")
	var arena: Dictionary = room.lv.get("arena", {})
	if arena.get("st") == "fight" and arena.has("mastery"):
		arena.took_hit = true

func _setup_arena() -> void:
	var lv: Dictionary = room.lv
	lv.arena = {}
	if not route_trial(di).is_empty():
		lv.arena = DistrictTrials.place(room, di, hash([seed_value, loop, di, "trial35"]))
		if not lv.arena.is_empty():
			if run.get("trials", []).has(_trial_key()):
				lv.arena.st = "won"
				lv.arena.mastered = run.get("trial_masteries", []).has(_trial_key())
				var saved_prize: Dictionary = run.get("trial_prizes", {}).get(_trial_key(), {})
				if not saved_prize.is_empty():
					_place_trial_prize(lv.arena, saved_prize.id, saved_prize.mark)
			return
	if not lv.has("maze") or lv.coins.size() < 6:
		return
	var rr := RandomNumberGenerator.new()
	rr.seed = seed_value * 113 + di * 457 + loop * 2711 + 41
	if rr.randf() > 0.55:
		return
	var sp: Dictionary = lv.get("spawn", {x = 0.0, y = 0.0})
	for tries in 14:
		var c: Dictionary = lv.coins[rr.randi_range(0, lv.coins.size() - 1)]
		if room.cell_of(c.x, c.y) == room.cell_of(sp.x, sp.y):
			continue
		var fx: float = c.x; var fy: float = c.y
		var ok := false
		for k in 12:
			if room.tile_at(fx, fy + 14) == "#":
				ok = true; break
			fy += 30
		if not ok:
			continue
		var top: float = floorf((fy + 14) / 30.0) * 30.0
		var flat := true
		for k in range(-5, 6):   # 300 px of flat, open roof
			if room.tile_at(fx + k * 30, top + 5) != "#" or room.tile_at(fx + k * 30, top - 15) == "#" or room.tile_at(fx + k * 30, top - 45) == "#":
				flat = false; break
		if flat:
			lv.arena = {x = fx, y = top, st = "idle", wave = 0, t = 0.0, l = fx - 170.0, r = fx + 170.0, msg = false}
			room.dishes.assign(room.dishes.filter(func(pad): return absf(pad.x + pad.w * 0.5 - fx) > 180.0 or absf(pad.y - top) > 75.0))
			return

func _arena_near() -> bool:
	var ar: Dictionary = room.lv.get("arena", {})
	return state == "play" and _arena_can_start(ar) and absf(nour.x + 10 - ar.x) < 44 and absf(nour.y + nour.H - ar.y) < 26

func _arena_can_start(ar: Dictionary) -> bool:
	return ar.get("st") == "idle" or (ar.get("st") == "lost" and ar.has("trial") and not ar.get("retried", false))

func start_arena() -> void:
	var ar: Dictionary = room.lv.arena
	if not _arena_can_start(ar):
		return
	if ar.has("trial"):
		_district_step("discovered")
	if ar.st == "lost":
		ar.retried = true
		ar.nudge = false
		if ar.has("tuned"):
			ar.tuned = 0.0
		for objective in ar.get("lanterns", ar.get("mirrors", [])):
			objective.lit = false
	ar.st = "fight"; ar.wave = 0; ar.t = 0.0
	ar.elapsed = 0.0
	ar.took_hit = false
	if ar.has("landmark"):
		ar.baseline = ar.landmark.landings
		if ar.trial.kind == "pool" and ar.landmark.on:
			ar.landmark.landings += 1
	Audio.sfx("whistle")
	shake = 4.0
	_arena_wave()

func _arena_wave() -> void:
	var ar: Dictionary = room.lv.arena
	var trial: Dictionary = ar.get("trial", {})
	var waves: Array = trial.get("waves", [])
	var n: int = (ARENA_WAVES[ar.wave] if trial.is_empty() else waves[ar.wave].size()) + (1 if loop > 0 else 0)
	var total := ARENA_WAVES.size() if trial.is_empty() else waves.size()
	var hp_s := 1.0 + 0.22 * di + 0.3 * loop
	if trial.is_empty():
		combat.float_text(ar.x, ar.y - 90, Lang.t("Wave %d of %d" % [ar.wave + 1, total], "الموجة %d من %d" % [ar.wave + 1, total]), "#ffd36b", true, 1.6)
	for i in n:
		var side := -1.0 if i % 2 == 0 else 1.0
		var px: float = ar.x + side * (randf_range(70, 150) if trial.is_empty() else 77.0 + (i / 2) * 42.0)
		var e: Dictionary
		if not trial.is_empty():
			var kind: String = waves[ar.wave][i] if i < waves[ar.wave].size() else "smoke"
			e = DistrictTrials.ENEMIES[kind].duplicate()
			e.type = "ghoul" if kind == "antel" else kind
			if kind == "antel":
				e.antel = true
			e.hp *= 1.0 + 0.26 * loop
		elif ar.wave == 2 and i == 0 and di >= 1:
			e = {type = "ghoul", w = 42, h = 58, hp = 90.0 * hp_s}
		elif i % 3 == 2:
			e = {type = "lantern", w = 24, h = 32, hp = 24.0 * hp_s}
		else:
			e = {type = "smoke", w = 24, h = 40, hp = 30.0 * hp_s}
		px = clampf(px, ar.l + e.w / 2.0, ar.r - e.w / 2.0)
		var flyer: bool = e.type in ["lantern", "wraith"]
		e.merge({x = px - e.w / 2.0, y = ar.y - e.h - (70.0 if flyer else 0.0), max = e.hp, vx = 0.0, vy = 0.0, face = -int(side), state = "chase", t = 0.0, cd = randf_range(0.6, 1.4),
			min_x = ar.l, max_x = ar.r - e.w, flash = 0.0, kb_t = 0.0, anim = randf_range(0, 6), dead = false, ground = not flyer, arena = true})
		if flyer:
			e.home_y = e.y
		combat._tough(e)
		combat.lv.enemies.append(e)
		combat.lv.fx.append({kind = "portal", x = px, y = ar.y - (e.h / 2.0 + (70.0 if flyer else 0.0)), r = 0.0, max = 0.0, t = 0.0, col = Color(0.6, 0.3, 1.0)})
	Audio.sfx("tell", 0.8)

func _upd_arena(dt: float) -> void:
	var ar: Dictionary = room.lv.get("arena", {})
	if ar.is_empty() or ar.st in ["won", "lost"]:
		return
	if ar.st == "idle":
		if not ar.msg and absf(nour.x + 10 - ar.x) < 140 and absf(nour.y + nour.H - ar.y) < 60:
			ar.msg = true
			if ar.has("trial"):
				hud.say("%s · Press %s to start. %s" % [ar.trial.title[0], Controls.key_name("move_down"), ar.trial.task[0]],
					"%s · دوس %s عشان تبدأ. %s" % [ar.trial.title[1], Controls.key_name("move_down"), ar.trial.task[1]], 6.0)
			else:
				hud.say("A rooftop arena! Press Down on the rug to fight 3 waves of afareet for a prize. You can fight beyond the rug.", "حلبة سطح! دوس تحت على السجادة عشان تحارب 3 موجات عفاريت على جايزة. تقدر تحارب برّه السجادة.", 5.0)
		return
	if ar.has("trial") and (nour.x + 10 < ar.l - 30 or nour.x + 10 > ar.r + 30 or nour.y + nour.H > ar.y + 120):
		ar.st = "lost"
		combat.lv.enemies = combat.lv.enemies.filter(func(enemy): return not enemy.get("arena", false) or enemy.dead)
		Audio.sfx("blip")
		if _arena_can_start(ar):
			var button := Controls.key_name("move_down")
			hud.say("Return to the rug and press %s for one retry." % button, "ارجع للسجادة ودوس %s عشان تحاول مرة كمان." % button, 4.0)
		else:
			hud.say("You left the arena. The prize is gone.", "خرجت برّه الحلبة. الجايزة راحت.", 3.0)
		return
	if ar.has("mastery"):
		ar.elapsed += dt
	if ar.has("tuned") and ar.tuned < ar.trial.tune_secs:
		if nour.ground and absf(nour.x + 10 - ar.x) <= ar.trial.width / 2.0 and absf(nour.y + nour.H - ar.y) <= 24.0:
			ar.tuned = minf(ar.tuned + dt, ar.trial.tune_secs)
			if ar.tuned == ar.trial.tune_secs:
				Audio.sfx("blip")
				hud.say("Relay tuned. Leila can hear you.", "المحطة اتظبّطت. ليلى سامعاك.", 3.0)
	if ar.has("lanterns") and nour.ground and absf(nour.y + nour.H - ar.y) < 24.0:
		for lantern in ar.lanterns:
			if not lantern.lit and absf(nour.x + 10 - lantern.x) < 23.0:
				lantern.lit = true
				Audio.sfx("pick", 0.8)
	if ar.has("mirrors") and not nour.ground:
		var center := Vector2(nour.x + nour.W / 2.0, nour.y + nour.H / 2.0)
		for mirror in ar.mirrors:
			if not mirror.lit and center.distance_squared_to(mirror.at) <= 484.0:
				mirror.lit = true
				Audio.sfx("pick", 0.8)
				combat.lv.fx.append({kind = "ring", x = mirror.at.x, y = mirror.at.y, r = 6.0, max = 38.0, t = 0.0, col = Color(ar.trial.color)})
	var alive: bool = combat.lv.enemies.any(func(e): return e.get("arena", false) and not e.dead)
	if alive:
		ar.t = 0.0
		return
	ar.t += dt
	if ar.t < 1.0:
		return
	ar.t = 0.0
	var total: int = ar.trial.waves.size() if ar.has("trial") else ARENA_WAVES.size()
	if ar.wave + 1 < total:
		ar.wave += 1
		_arena_wave()
		return
	if ar.has("trial") and DistrictTrials.objective_progress(ar) < 1.0:
		if not ar.nudge:
			ar.nudge = true
			hud.say(ar.trial.task[0], ar.trial.task[1], 5.0)
		return
	ar.st = "won"
	var n: int = 40 * nour.perks.mult
	var noor_award := 20
	if ar.has("mastery") and DistrictTrials.mastery_met(ar):
		ar.mastered = true
		if not run.has("trial_masteries"):
			run.trial_masteries = []
		run.trial_masteries.append(_trial_key())
		noor_award += DistrictTrials.MASTERY_NOOR
	nour.coins += n
	nour.noor += noor_award
	run.arenas = int(run.get("arenas", 0)) + 1
	Save.meta.arenas = int(Save.meta.get("arenas", 0)) + 1
	var pool: Array = Save.pool("w").filter(func(w): return w != nour.weapon)
	if pool.is_empty():
		pool = ["broom"]
	var weapon: String = pool.pick_random()
	if ar.has("trial"):
		if not run.has("trial_prizes"):
			run.trial_prizes = {}
		run.trial_prizes[_trial_key()] = {id = weapon, mark = ar.trial.mark}
		_place_trial_prize(ar, weapon, ar.trial.mark)
	else:
		combat.lv.items.append({kind = "w", id = weapon, mark = combat.MARKS.keys().pick_random(), x = ar.x, y = ar.y - 20, gone = false, block = false})
	Audio.sfx("party")
	shake = 6.0
	Controls.rumble(0.6, 0.6, 300)
	combat.lv.fx.append({kind = "ring", x = ar.x, y = ar.y - 30, r = 10.0, max = 200.0, t = 0.0, col = Color("ffd36b")})
	var clear_label := Lang.t("Trial mastered!", "أتقنت التحدّي!") if ar.get("mastered", false) else Lang.t("Arena cleared!", "الحلبة خلصت!")
	var reward := Lang.t("+%s · +%d noor · a crafted weapon" % [Menus.money(n), noor_award], "+%s · +%d نور · سلاح صنعة" % [Menus.money(n), noor_award])
	combat.float_text(ar.x, ar.y - 90, clear_label + " " + reward, "#ffd36b", true, 2.6)
	if int(Save.meta.arenas) >= 3: _ach("arena3")
	if ar.has("trial"):
		if not run.has("trials"):
			run.trials = []
		run.trials.append(_trial_key())
		_district_step("objective")
		if ar.trial.has("page"):
			unlock_page(ar.trial.page)
		if run.get("live", false):
			_suspend()

func _place_trial_prize(ar: Dictionary, weapon: String, mark: String) -> void:
	var prize := {kind = "w", id = weapon, mark = mark, x = minf(ar.x + 95.0, ar.r - 15.0), y = ar.y - 20.0,
		gone = false, block = false, trial_prize = true}
	ar.prize = prize
	combat.lv.items.append(prize)

func _trial_prize_taken() -> void:
	run.get("trial_prizes", {}).erase(_trial_key())
	_district_step("collected")
	if run.get("live", false):
		_suspend()

func _district_step(step: String) -> int:
	if practice or not run.get("live", false) or run.get("daily", false):
		return 0
	var before := Save.district_progress(di).size()
	var reward := Save.record_district_step(di, step)
	if reward > 0 and step != "delivered":
		hud.toast("District complete · +%d workshop Noor" % reward, "المنطقة خلصت · +%d نور للورشة" % reward)
	elif step == "discovered" and Save.district_progress(di).size() > before:
		var trial := route_trial(di)
		var place: Array = trial.get("title", ["Kiosk landmark", "كشك المنطقة"])
		if di == 11:
			place = ["Harbour lantern", "فانوس المينا"]
		hud.toast("Discovered · " + place[0], "اكتشفت · " + place[1])
	return reward

## Godot round 27: gas cylinders (combat.gd ignites and blows them). 1 to 3 per district, stood on roofs
## away from the start, with their own rng stream so nothing else moves.
func _setup_gas() -> void:
	var lv: Dictionary = room.lv
	lv.gas = []
	if lv.coins.size() < 4:
		return
	var rr := RandomNumberGenerator.new()
	rr.seed = seed_value * 131 + di * 577 + loop * 1931 + 53
	var sp: Dictionary = lv.get("spawn", {x = 0.0, y = 0.0})
	var n := rr.randi_range(1, 3)
	for i in n:
		var c: Dictionary = lv.coins[rr.randi_range(0, lv.coins.size() - 1)]
		var fx: float = c.x + rr.randf_range(-40, 40); var fy: float = c.y
		if Vector2(fx - sp.x, fy - sp.y).length() < 300:
			continue
		var ok := false
		for k in 12:
			if room.tile_at(fx, fy + 14) == "#":
				ok = true; break
			fy += 30
		if not ok or room.tile_at(fx, fy - 20) == "#":
			continue
		fy = floorf((fy + 14) / 30.0) * 30.0
		lv.gas.append({x = fx, y = fy, st = "idle", t = 0.0, fuse = 1.1})

## Godot round 30: something to play with in each new district (lv.props, run by combat._upd_props):
## Helwan's factory steam vents ("vent") puff every few seconds; Maadi's rooftop pools ("pool") heal you
## while you stand in the water; El-Shobak's haystacks ("hay") make safe landing spots and spill coins the
## first time you hit them. Own stream, so the rest of the night stays the same.
const PROP_OF := {"sha3bi": "vent", "dish": "pool", "rif": "hay"}
func _setup_props() -> void:
	var lv: Dictionary = room.lv
	lv.props = []
	var kind: String = PROP_OF.get(data.districts[di].get("flavor", ""), "")
	if kind == "" or lv.coins.size() < 4:
		return
	var rr := RandomNumberGenerator.new()
	rr.seed = seed_value * 151 + di * 613 + loop * 2003 + 30
	var sp: Dictionary = lv.get("spawn", {x = 0.0, y = 0.0})
	var w: float = {vent = 26.0, pool = 96.0, hay = 44.0}[kind]
	for i in 14:
		if lv.props.size() >= 5:
			break
		var c: Dictionary = lv.coins[rr.randi_range(0, lv.coins.size() - 1)]
		var fx: float = c.x + rr.randf_range(-60, 60); var fy: float = c.y
		if Vector2(fx - sp.x, fy - sp.y).length() < 220:
			continue
		var ok := false
		for k in 12:
			if room.tile_at(fx, fy + 14) == "#":
				ok = true; break
			fy += 30
		fy = floorf((fy + 14) / 30.0) * 30.0
		# the whole width must stand on roof, with open air above it
		if not ok or room.tile_at(fx - w / 2 + 2, fy + 4) != "#" or room.tile_at(fx + w / 2 - 2, fy + 4) != "#" or room.tile_at(fx, fy - 20) == "#" or room.tile_at(fx - w / 2 + 2, fy - 10) == "#" or room.tile_at(fx + w / 2 - 2, fy - 10) == "#":
			continue
		if lv.props.any(func(o): return absf(o.x - fx) < 140 and absf(o.y - fy) < 60) or lv.get("gas", []).any(func(g): return absf(g.x - fx) < 60 and absf(g.y - fy) < 40):
			continue
		lv.props.append({kind = kind, x = fx, y = fy, w = w, t = rr.randf_range(0, 3.0), on = false, used = false, wob = 0.0})

## Godot round 25: rooftop cats (قطط السطوح). A few sit on the roofs. Stand still next to one for a
## moment to pet it (+3 life, a purr and hearts; once per cat). Run, dash or fight near them and they bolt.
func _setup_cats() -> void:
	var lv: Dictionary = room.lv
	lv.cats = []
	if lv.coins.size() < 4:
		return
	var rr := RandomNumberGenerator.new()
	rr.seed = seed_value * 97 + di * 211 + loop * 3001 + 31
	var n := rr.randi_range(1, 3)
	for i in n:
		var c: Dictionary = lv.coins[rr.randi_range(0, lv.coins.size() - 1)]
		var fx: float = c.x
		var fy: float = c.y
		var ok := false
		for k in 12:   # drop to the roof below the coin
			if room.tile_at(fx, fy + 14) == "#":
				ok = true; break
			fy += 30
		if not ok or room.tile_at(fx, fy - 10) == "#":
			continue
		fy = floorf((fy + 14) / 30.0) * 30.0
		lv.cats.append({x = fx, y = fy, vx = 0.0, st = "sit", t = 0.0, pet = 0.0, petted = false, col = rr.randi_range(0, 3), face = 1 if rr.randf() < 0.5 else -1, ph = rr.randf() * TAU})

func _upd_cats(dt: float) -> void:
	for ct in room.lv.get("cats", []):
		ct.t += dt
		if ct.st == "gone":
			continue
		var dx: float = nour.x + 10 - ct.x
		var dy: float = nour.y + nour.H - ct.y
		var near: bool = absf(dx) < 34 and absf(dy) < 20
		var loud: bool = nour.dash_t > 0 or nour.atk != null or absf(nour.vx) > 260 or combat.lv.enemies.any(func(e): return not e.dead and absf(e.x - ct.x) < 90 and absf(e.y - ct.y) < 60)
		if ct.st == "sit":
			if loud and absf(dx) < 110 and absf(dy) < 60:
				ct.st = "run"; ct.t = 0.0; ct.face = -1 if dx > 0 else 1; ct.vx = ct.face * 260.0
				Audio.sfx("flap", 0.3)
			elif near and not ct.petted and absf(nour.vx) < 20 and nour.ground:
				ct.pet += dt
				ct.face = 1 if dx > 0 else -1
				if ct.pet > 0.8:
					ct.petted = true
					var hl := mini(3, nour.max_hp - nour.hp)
					nour.hp += hl
					Save.meta.cats = int(Save.meta.get("cats", 0)) + 1
					Audio.sfx("purr")
					for k in 5:
						combat.parts.append({x = ct.x + randf_range(-6, 6), y = ct.y - 16, vx = randf_range(-15, 15), vy = randf_range(-60, -30), g = 0.0, life = 1.0, max = 1.0, col = Color("ff7fa8"), s = 3.0, heart = true})
					combat.float_text(ct.x, ct.y - 28, Lang.t("Purr… +%d life" % hl, "خرررر… +%d صحة" % hl), "#ff9fc0", false, 1.6)
					if int(Save.meta.cats) >= 10: _ach("cats10")
			else:
				ct.pet = maxf(0.0, ct.pet - dt)
		elif ct.st == "run":
			ct.x += ct.vx * dt
			if ct.t > 1.2:
				ct.st = "gone"

## updMaze on the web: rooms seen, the key, locks, chests, kiosks, and the exit doors
const RoofSignal = preload("res://scripts/roof_signal.gd")
const SIGNAL_STORY := [
	["salma", "That's my sister. Two streets away, and the whole night waiting to hear her. Listen: she caught the tune.",
		"دي أختي. شارعين بس، وأنا طول الليل مستنية أسمعها. اسمع: اللحن وصلها.", "salma"],
	["leila", "Salma? Move the antenna a little to the left. There. Even the baker's listening now.",
		"سلمى؟ حرّكي الهوائي سنة شمال. أيوه كده. ده حتى الفرّان بقى سامع.", "phone"],
	["nour", "Leave the radio on, then. Somebody else might be waiting, too.",
		"سيبي الراديو شغّال بقى. يمكن فيه حد تاني مستني برضه.", "radio"],
]
const SECOND_BROADCAST := [
	["leila", "Evening, rooftops. The bakery is closing. If you're still out, there's a light on at Am Sayed's kiosk.", "مسا الخير يا سطوح. الفرن بيقفل. لو لسه برّه، فيه نور شغّال عند كشك عم سيد.", "phone"],
	["salma", "Last night we were checking whether the relay worked. Tonight people are calling in to tell us who's still on the roofs.", "امبارح كنا بنجرّب المحطة شغالة ولا لأ. النهارده الناس بتتصل تقولنا مين لسه عالسطوح.", "salma"],
	["sayed", "When I first opened the kiosk, I kept a lamp on for my son coming home from his shift. Now I leave it on for whoever's late.", "أول ما فتحت الكشك كنت بسيب النور شغّال لابني وهو راجع من الوردية. دلوقتي بسيبه لأي حد لسه متأخر.", "sayed"],
	["nour", "Tell them the tea's still hot. I'll take the next delivery from here.", "قوليلهم الشاي لسه سخن. أنا هاخد التوصيلة الجاية من هنا.", "tea"],
]

func _signal_key() -> String:
	return "%d:%d" % [loop, di]

func _setup_signal() -> void:
	room.lv.signal_route = {}
	if run.get("stage", -1) != 1:
		return
	var mission: Dictionary = RoofSignal.place(room, hash([seed_value, loop, di, "signal33"]))
	if not mission.is_empty():
		var records: Dictionary = run.get("signals", {})
		mission.stage = int(records.get(_signal_key(), 0))
		room.lv.signal_route = mission
		if mission.stage == 4:
			unlock_page("salma")

func _upd_signal() -> void:
	var mission: Dictionary = room.lv.get("signal_route", {})
	if mission.is_empty() or mission.stage == 4:
		return
	var stage: int = mission.stage
	var target: Vector2 = mission.relays[stage - 1] if stage == 1 or stage == 2 else mission.desk
	if Vector2(nour.x + 10, nour.y + 17).distance_squared_to(target) > 36.0 * 36.0:
		return
	mission.stage += 1
	if not run.has("signals"):
		run.signals = {}
	run.signals[_signal_key()] = mission.stage
	match stage:
		0:
			Audio.sfx("pick")
			hud.say("Salma: The antenna hears me. The next street doesn't. Tune my two relays and come back.", "سلمى: الهوائي سامعني، بس الشارع اللي جنبي لأ. ظبّط المحطتين وارجعلي.", 6.0)
		1, 2:
			Audio.sfx("pick", 0.7 + 0.15 * stage)
			nour.mana = minf(nour.mana_max, nour.mana + 15)
			hud.say("Relay tuned. Find the next marker." if stage == 1 else "Both relays are clear. Back to Salma.",
				"أول محطة اتظبطت. روح للعلامة التانية." if stage == 1 else "المحطتين اشتغلوا. ارجع لسلمى.", 4.0)
		3:
			nour.coins += 30
			nour.noor += 18
			combat.float_text(nour.x + 10, nour.y - 30, Lang.t("Signal restored · +30 · +18 noor", "الإشارة رجعت · +٣٠ · +١٨ نور"), "#71eadb", true, 2.0)
			var first_story: bool = not Save.meta.get("story", []).has("salma")
			unlock_page("salma")
			if Audio.station() == "auto" and room.lv.get("event", "") != "ramadan":
				Audio.song("st_signal")
			if first_story:
				state = "cut"
				menus.play_story(SIGNAL_STORY, func(): state = "play")
			else:
				hud.say("Salma: That's my sister calling. Keep the radio on.", "سلمى: دي أختي بتنادي. خلّي الراديو شغّال.", 5.0)
	if run.get("live", false):
		_suspend()

func _upd_maze() -> void:
	var lv: Dictionary = room.lv
	var m: Dictionary = lv.maze
	_upd_side(get_physics_process_delta_time())
	_upd_signal()
	_upd_tags(get_physics_process_delta_time())
	_upd_hex()
	_upd_express(get_physics_process_delta_time())
	_upd_cats(get_physics_process_delta_time())
	_upd_arena(get_physics_process_delta_time())
	_update_landscape()
	_update_campaign_section()
	_update_shift_pickup()
	_update_ardi()
	var ci: int = room.cell_of(nour.x + 10, nour.y + 17)
	if not m.seen[ci]:
		if di == 0 and loop == 0 and not run.daily and (run.get("live", false) or _shot != ""):
			var guides: int = run.get("courier_guides", 0)
			if guides == 0:
				var jump := Controls.key_name("jump")
				var dash := Controls.key_name("dash")
				hud.say("Jump with %s. Roll past an attack with %s." % [jump, dash],
					"نط بـ %s. اتدحرج من الضربة بـ %s." % [jump, dash], 4.5, true)
				run.courier_guides = 1
		m.seen[ci] = 1
		run.rooms += 1
		if run.get("explore_delivery", false):
			var maps: Dictionary = run.get("explored_maps", {})
			var map_key := "%d:%d" % [loop, di]
			var found: Array = maps.get(map_key, [])
			found.append(ci)
			maps[map_key] = found
			run.explored_maps = maps
	_discover_exits(ci)
	Audio.set_room(room.cells[ci].kind)   # muffled music indoors and underground (Music.room)
	if hud.map_full.wp == ci:
		hud.map_full.wp = -1
		Audio.sfx("blip")
		hud.say("Waypoint reached", "وصلت للعلامة", 2.0)
	var key = lv.key
	if key and not key.got and Vector2(nour.x + 10 - key.x, nour.y + 17 - key.y).length() < 28:
		key.got = true
		has_key = true
		Audio.sfx("pick")
		room.refresh()
		Controls.rumble(0.3, 0.5, 160)
		hud.say("Teta's roof key! It opens a locked shutter somewhere in this district.", "مفتاح سطوح تيتا! بيفتح باب صاج مقفول في حتة هنا.", 4.0)
	for lk in lv.locks:
		if lk.get("open", false):
			continue
		var near: bool = nour.x + nour.W > lk.x - 26 and nour.x < lk.x + lk.w + 26 and nour.y + nour.H > lk.y - 40 and nour.y < lk.y + lk.h + 40
		if not near:
			continue
		if has_key or nour.perks.lock:
			lk.open = true
			lv.solids.erase(lk)
			Audio.sfx("deliver", 0.6)
			room.refresh_all()
			shake = 5.0
			Controls.rumble(0.4, 0.6, 200)
			hud.say("Unlocked", "اتفتح", 2.0)
		elif not lk.get("msg", false):
			lk.msg = true
			hud.say("Locked. The key is somewhere in this district.", "مقفول. المفتاح في حتة هنا في المنطقة.", 3.0)
	for c in lv.chests:
		if not c.open and not c.get("shut", false) and nour._overlap(c):
			open_chest(c)
	for k in lv.kiosks:
		var on: bool = nour._overlap(k)
		if on and not k.on:
			k.on = true
			Audio.sfx("pick")
			room.refresh()
			hud.say("Kiosk found. Stand at any kiosk and press ↓ to travel.", "لقيت كشك. اقف عند أي كشك ودوس ↓ عشان تتنقّل.", 4.0)
		if on and int(k.cell) != 0 and di in [0, 9, 10]:
			_district_step("discovered")
		k.here = on
	var guardian: Dictionary = lv.get("finale_guard", {})
	if not guardian.is_empty() and not guardian.dead and combat.boss == null and absf(nour.x - guardian.x) < 420 and absf(nour.y - guardian.y) < 150:
		combat.boss = guardian
		Audio.song("boss")
		Audio.sfx("bosswake")
		hud.say(guardian.name[0], guardian.name[1], 3.0)
	# the Great Afreet wakes when you reach the far roof of the exit building (spawnBoss on the web)
	if lv.boss_pending and ci == lv.door.cell and nour.x > lv.door.bld.x + 140 and nour.y < lv.door.bld.top:
		combat.spawn_boss()
		if combat.boss.type == "nadaha":   # night 2, 4...: En-Nadaha instead (Godot only)
			Audio.song("nadaha")
			if not Save.meta.get("nadahaSeen", 0) and _shot == "":
				Save.meta.nadahaSeen = 1
				Save.save_meta()
				state = "cut"
				menus.play_story(GODOT_STORY.nadaha, func(): state = "play")
			return
		Audio.song("boss")
		if not Save.meta.get("bossSeen", 0):   # the first time: the boss's story cards
			Save.meta.bossSeen = 1
			Save.save_meta()
			state = "cut"
			menus.play_story(STORY.boss, func(): state = "play")
			return
	# El-Ghaffir steps out when you reach the delivery door's building in the second district (Godot only)
	if lv.get("mid_pending", false) and ci == lv.door.cell and absf(nour.x - lv.door.x) < 420 and absf(nour.y + nour.H - lv.door.bld.top) < 200:
		combat.spawn_watchman()
		Audio.song("mid")
		if not Save.meta.get("ghaffirSeen", 0) and _shot == "":   # the first time: his story cards
			Save.meta.ghaffirSeen = 1
			Save.save_meta()
			state = "cut"
			menus.play_story(GODOT_STORY.ghaffir, func(): state = "play")
			return
	if combat.boss != null and combat.boss.type == "watch" and combat.boss.dead and not lv.get("mid_done", false):
		lv.mid_done = true
		Audio.district_song(di)
		_ach("watchman")
		if not Save.meta.get("story", []).has("ghaffir"):   # the first time: he goes home, and Teta's page about him
			unlock_page("ghaffir")
			if _shot == "":
				state = "cut"
				menus.play_story(GODOT_STORY.ghaffir_down, func(): state = "play")
				return
	if combat.boss != null and combat.boss.type == "nadaha" and combat.boss.dead and not lv.get("nadaha_done", false):
		lv.nadaha_done = true
		Audio.district_song(di)
		_ach("nadaha")
		if not Save.meta.get("story", []).has("nadaha"):   # the first time: her voice sinks, and Teta's page about her
			unlock_page("nadaha")
			if _shot == "":
				state = "cut"
				menus.play_story(GODOT_STORY.nadaha_down, func(): state = "play")
				return
	if combat.boops > _boops_seen:   # roof dogs booped, counted over every run for the "Roof dogs" page
		Save.meta.boops = int(Save.meta.get("boops", 0)) + combat.boops - _boops_seen
		_boops_seen = combat.boops
		if Save.meta.boops >= 15:
			unlock_page("dogs")
	if combat.boss_kills > 0:
		unlock_page("mansi")
func _setup_campaign_section() -> void:
	var lv: Dictionary = room.lv
	if run.daily:
		return
	var stop := CampaignSections.stop_at(room, di, loop, run.get("crossroads", false))
	if stop.is_empty():
		return
	lv.campaign_stop = stop
	stop.claimed = run.get("campaign_stops", {}).has("%d:%d" % [loop, di])
	var x: float = stop.x
	var y: float = stop.y
	if stop.has("deck"):
		room.oneway.append(stop.deck)
	match di:
		2, 7, 8:
			var art: String = "nile" if di == 2 else ("planter" if di == 7 else "scaffold")
			var speed: float = 55.0 if di == 7 else (135.0 if di == 8 else 82.0)
			room.oneway.append({x = x - 29.0, y = y - 70.0, w = 58.0, h = 8.0, plank = true, route_platform = "stone"})
			for side in [-1, 1]:
				var start: float = x - 36.0 + side * 56.0
				room.oneway.append({x = start, y = y - 55.0, w = 72.0, h = 8.0, plank = true, route_platform = art,
					mover = {x0 = start, x1 = start + 49.0, sp = speed, dir = side, wait = 0.0}})
		4:
			room.oneway.append({x = x - 57.0, y = y - 64.0, w = 114.0, h = 8.0, plank = true, route_platform = "planter"})
		5:
			if not stop.has("deck"):
				for side in [-1, 1]:
					lv.props.append({kind = "vent", x = x + side * 43.0, y = y, w = 24.0, t = 1.35 + side,
						on = false, used = false, wob = 0.0})
		6:
			lv.props.append({kind = "hay", x = x - 42.0, y = y, w = 40.0, t = 0.0, on = false, used = false, wob = 0.0})
			if not stop.has("deck"):
				room.oneway.append({x = x - 35.0, y = y - 88.0, w = 97.0, h = 8.0, plank = true, route_platform = "planter"})
	room.refresh()

func _update_campaign_section() -> void:
	var stop: Dictionary = room.lv.get("campaign_stop", {})
	if stop.is_empty() or stop.claimed:
		return
	if absf(nour.x + nour.W * 0.5 - stop.x) > 58.0 or absf(nour.y + nour.H - stop.y) > 98.0:
		return
	stop.claimed = true
	var visited: Dictionary = run.get("campaign_stops", {})
	visited["%d:%d" % [loop, di]] = true
	run.campaign_stops = visited
	if di in [1, 3]:
		nour.hp = mini(nour.max_hp, nour.hp + 15)
		nour.trail = nour.hp
	else:
		nour.coins += 8
	hud.say(stop.info[2], stop.info[3], 4.5)
	Audio.sfx("pick")
	if run.get("live", false):
		_suspend()

## Ardi keeps to the tunnels below Sotouhy's roofs. A separate seeded draw
## keeps his visits repeatable on Continue and leaves daily runs alone.
func _setup_ardi() -> void:
	if run.daily or loop == 0 or run.stage != 1 or run.get("ardi_defeated_night", -1) == loop:
		return
	if run.get("shift", {}).get("kind") != "supplies" and posmod(hash([seed_value, loop, "ardi"]), 4) != 0:
		return
	for cell in room.cells:
		if cell.kind != "under" or cell.i == room.lv.maze.vault:
			continue
		if room.lv.exits.any(func(door): return door.cell == cell.i):
			continue
		var floor_point := CampaignSections._find_floor(room, cell)
		if floor_point != Vector2.ZERO:
			room.lv.ardi_site = {x = floor_point.x, y = floor_point.y, cell = cell.i, active = false}
			room.refresh()
			return

func _update_ardi() -> void:
	var site: Dictionary = room.lv.get("ardi_site", {})
	if site.is_empty() or site.active or absf(nour.x - site.x) > 195.0 or absf(nour.y + nour.H - site.y) > 58.0:
		return
	site.active = true
	var life := 110.0 + 12.0 * loop
	room.lv.enemies.append({type = "ghoul", ardi = true,
		x = site.x - 22.0, y = site.y - 56.0, w = 44, h = 56, hp = life, max = life,
		vx = 0.0, vy = 0.0, face = -1 if nour.x < site.x else 1, state = "rise", t = 0.0,
		cd = 0.85, min_x = site.x - 105.0, max_x = site.x + 105.0, anim = 0.0,
		flash = 0.0, kb_t = 0.0, dead = false})
	combat.puff(site.x, site.y, 20, "#c69267", 150, -95, 5, 0.65)
	Audio.sfx("boom", 0.6)
	shake = maxf(shake, 5.0)
	hud.say("Ardi: You take the roofs, Sotouhy. Everything underneath is mine.", "ارضي: ليك السطوح يا سطوحي. كل اللي تحت ليا.", 4.5)

func _defeat_ardi() -> void:
	run.ardi_defeated_night = loop
	nour.noor += 12
	hud.say("Ardi withdrew underground · +12 noor", "ارضي رجع تحت الأرض · +١٢ نور", 3.5)
	if run.get("live", false):
		_suspend()

func _update_landscape() -> void:
	var landmark: Dictionary = room.lv.get("landmark", {})
	if landmark.is_empty():
		return
	if room.lv.landscape == "ridge" and not room.lv.get("ridge_fork_seen", false) and nour.x >= 170.0:
		room.lv.ridge_fork_seen = true
		hud.say("High ridge: coin and climbing. Low wadi: tea and Suleiman's three knocks.", "فوق الجبل: عملة وطلوع. تحت الوادي: شاي وتلات خبطات سليمان.", 5.0)
	if room.lv.get("returning_harbour", false) and not room.lv.get("harbour_memory_seen", false) and nour.x >= 700.0:
		room.lv.harbour_memory_seen = true
		hud.say("Nabawiya's parcel rests on the empty chair. Someone left it by the light.", "طرد نبوية على الكرسي الفاضي. حد سابه جنب النور.", 5.0)
	var feet: float = nour.y + nour.H
	var sea: bool = room.lv.landscape == "harbour"
	var river: bool = room.lv.landscape == "islands"
	if feet >= 507.0 and (sea or (river and nour.x < 745.0)):
		var shore := 126.0
		if sea and landmark.visited:
			shore = 950.0
		nour.place(Vector2(shore, 390.0 - nour.H))
		hud.say("Back on the landing. Watch for the next boat.", "رجعت للمرسى. استنى المركب اللي جاية.", 3.0)
		return
	if landmark.visited or not nour._overlap(landmark):
		return
	landmark.visited = true
	if di == 11:
		_district_step("discovered")
	room.refresh()
	Audio.sfx("pick")
	match room.lv.landscape:
		"harbour":
			hud.say("Harbour lantern relit. Follow the light to the keeper.", "فانوس المينا نوّر. امشي ورا النور لحد عمّ المينا.", 4.0)
		"ridge":
			nour.hp = mini(nour.max_hp, nour.hp + 25)
			nour.trail = nour.hp
			hud.say("Oasis rest · recovered up to 25 health.", "استراحة الواحة · رجع لك لحد ٢٥ صحة.", 4.0)
		"islands":
			hud.say("The carved boat points toward the keeper’s landing.", "المركب المنحوتة بتشاور ناحية مرسى صاحبة المعدّية.", 4.0)

func door_destination(door: Dictionary) -> String:
	if door.get("final_signal", false):
		return Lang.t("Last Call", "اخر ندا")
	var id: int = int(door.to) if door.get("to") != null else di
	var district: Dictionary = data.districts[id]
	if door.get("to") == null and id == 3 and run.get("final_signal", false):
		return Lang.t("Last Call", "اخر ندا")
	return Lang.t(district.name, district.ar)

func _shift_name(kind: String) -> String:
	return Lang.t("Rooftop express", "إكسبريس السطوح") if kind == "express" else Lang.t("Supply delivery", "مشوار التموين")

func shift_outcome(outcome: String) -> String:
	match outcome:
		"on_time": return Lang.t("On time", "وصل في المعاد")
		"late": return Lang.t("Delivered late", "وصل متأخر")
		"stocked": return Lang.t("Supplies collected", "التموين اتلمّ")
		"skipped": return Lang.t("Supplies skipped", "التموين اتساب")
	return Lang.t("In progress", "لسه في المشوار")

func _prepare_shift_entry() -> void:
	var shift: Dictionary = run.get("shift", {})
	if shift.is_empty():
		return
	if run.stage == 1 and not shift.has("started"):
		shift.started = run.time
	var aid_entry: bool = run.stage == 2
	if _policy_active():
		aid_entry = _policy_terminal()
	if aid_entry and not shift.get("aid_delivered", false):
		shift.aid_delivered = true
		if shift.get("outcome") == "stocked":
			nour.hp = mini(nour.max_hp, nour.hp + 35)
			nour.trail = nour.hp
			nour.flasks = mini(nour.MAX_FLASKS, nour.flasks + 1)

func _setup_shift_room() -> void:
	var shift: Dictionary = run.get("shift", {})
	if shift.is_empty():
		return
	var relay_entry: bool = run.stage == 2
	if _policy_active():
		relay_entry = _policy_terminal() and di == 3 and run.get("final_signal", false)
	if relay_entry and shift.get("outcome") == "on_time" and room.lv.has("relays"):
		room.lv.relays[0].lit = true
		room.lv.relays_lit = 1
	if run.stage != 1:
		return
	if shift.kind == "express":
		# One existing rooftop afreet guards the quick approach.
		for enemy in room.lv.enemies:
			var cell: int = room.cell_of(enemy.x, enemy.y)
			if cell > 0 and room.cells[cell].kind == "roof":
				enemy.cd = 0.0
				break
		return
	if shift.get("picked_up", false):
		return
	var plan: Dictionary = room.lv.maze.get("lantern_plan", {})
	var stop: Dictionary = room.lv.get("campaign_stop", {})
	var pickup: Vector2 = Vector2.ZERO
	if plan.has("reward"):
		pickup = CampaignSections._find_floor(room, room.cells[plan.reward], 2)
	if pickup == Vector2.ZERO and not stop.is_empty():
		pickup = Vector2(stop.x, stop.y)
	if pickup == Vector2.ZERO:
		var kiosk: Dictionary = room.lv.kiosks.back()
		pickup = Vector2(kiosk.x + kiosk.w / 2.0, kiosk.y + kiosk.h)
	room.lv.shift_pickup = {x = pickup.x - 19.0, y = pickup.y - 36.0, w = 38.0, h = 40.0}
	room.lv.shift_pickup.cell = room.cell_of(pickup.x, pickup.y - 16.0)
	room.refresh()

func _update_shift_pickup() -> void:
	var pickup: Dictionary = room.lv.get("shift_pickup", {})
	if pickup.is_empty() or not nour._overlap(pickup):
		return
	if _policy_active():
		var previous_run: Dictionary = run.duplicate(true)
		var previous_meta: Dictionary = Save.meta.duplicate(true)
		var previous_flasks: int = nour.flasks
		run.shift.picked_up = true
		room.lv.erase("shift_pickup")
		nour.flasks = mini(nour.MAX_FLASKS, nour.flasks + 1)
		var checkpoint_error: Error = _policy_checkpoint(false)
		if checkpoint_error != OK:
			run = previous_run
			Save.meta = previous_meta
			nour.flasks = previous_flasks
			room.lv.shift_pickup = pickup
			room.refresh()
			hud.say("Supplies could not be saved. The cache and flask are restored; retry the pickup.", "التموين ما اتحفظش. الكاش والجرعة رجعوا؛ جرّب تلمّهم تاني.", 4.0)
			return
	else:
		run.shift.picked_up = true
		room.lv.erase("shift_pickup")
		nour.flasks = mini(nour.MAX_FLASKS, nour.flasks + 1)
		if run.get("live", false):
			_suspend()
	hud.say("Supplies collected. A cache will be waiting at the finale.", "التموين اتلمّ. فيه مؤن مستنياك في آخر المشوار.", 4.0)
	Audio.sfx("pick")
	room.refresh()

func _settle_shift() -> void:
	var shift: Dictionary = run.get("shift", {})
	if run.stage != 1 or shift.is_empty() or shift.has("outcome"):
		return
	if shift.kind == "express":
		var on_time: bool = run.time - shift.get("started", run.time) <= _express_deadline()
		shift.outcome = "on_time" if on_time else "late"
		if on_time:
			nour.coins += 25
			if run.get("far_exits", false) and run.time - shift.get("started", run.time) <= _express_deadline() * 0.7:
				nour.coins += 10
	else:
		shift.outcome = "stocked" if shift.get("picked_up", false) else "skipped"

func _express_deadline() -> float:
	var maze: Dictionary = room.lv.maze
	return maxf(60.0, 7.0 * maze.dist[room.lv.door.cell]) if run.get("far_exits", false) else maxf(60.0, 12.0 * maze.cols)

const ROOFTOP_ROUTE_COINS := 15

func first_route_reward(door: Dictionary) -> int:
	if di != 0 or loop != 0 or run.daily or run.stage != 0 or run.delivered != 0:
		return -1
	return room.lv.exits.find(door) if door.get("to") != null else -1

func _setup_ticket_encounter() -> void:
	var enemies: Array = room.lv.enemies
	for usher in enemies:
		if not usher.has("ticket_floor"):
			continue
		var foot := Vector2.ZERO
		var best_score := INF
		var spawn: Vector2 = room.spawn_point()
		for cell in room.cells:
			var distance: int = room.lv.maze.dist[cell.i]
			if cell.kind == "closed" or distance < 0 or room.lv.exits.any(func(door): return door.cell == cell.i):
				continue
			# Earlier roof rooms are valid fallbacks if the opening still has breathing space.
			if cell.kind != "roof" and distance < 2:
				continue
			var candidate: Vector2 = CampaignSections._find_floor(room, cell, 5)
			if candidate == Vector2.ZERO or candidate.distance_to(spawn) < 400.0:
				continue
			var score: float = (0.0 if cell.kind == "roof" else 1000.0) + (30.0 if distance < 2 else 0.0)
			for enemy in enemies:
				if enemy == usher or not _ticket_interference(enemy, candidate):
					continue
				score += 100.0 if _ticket_regular_enemy(enemy) else 10000.0
			if score < best_score:
				best_score = score
				foot = candidate
		if foot == Vector2.ZERO:
			return
		usher.x = foot.x - usher.w * 0.5
		usher.y = foot.y - usher.h
		usher.home_y = usher.y
		usher.ticket_floor = foot.y
		# The shuttered booth is scenery, not a collider or an interactable kiosk.
		room.lv.ticket_booth = {x = foot.x - 62.0, y = foot.y}
		room.refresh()
		var position := Vector2(foot.x + 115.0, foot.y - 40.0)
		var partner: Dictionary = {}
		for enemy in enemies:
			if enemy.type == "smoke" and _ticket_regular_enemy(enemy) and Vector2(enemy.x, enemy.y).distance_to(position) < 185.0:
				partner = enemy
				break
		if partner.is_empty():
			partner = {type = "smoke", w = 24, h = 40, hp = 30.0, max = 30.0, state = "chase",
				t = 0.0, cd = 0.0, face = -1, flash = 0.0, anim = 0.0, dead = false}
			enemies.append(partner)
		partner.merge({x = position.x, y = position.y, min_x = foot.x - 75.0,
			max_x = foot.x + 123.0, vx = 0.0, vy = 0.0, ticket_partner = true}, true)
		# Keep named, elite and scripted encounters intact; space only ordinary enemies.
		var kept: Array = []
		for enemy in enemies:
			if enemy == usher or enemy == partner or not _ticket_regular_enemy(enemy) or not _ticket_interference(enemy, foot):
				kept.append(enemy)
		enemies.assign(kept)
		return

func _ticket_regular_enemy(enemy: Dictionary) -> bool:
	return enemy.type in ["smoke", "lantern", "shisha", "ghoul", "spark", "wraith", "dish"] \
		and not enemy.get("elite", false) and not enemy.get("arena", false) and not enemy.get("trial", false) \
		and not enemy.get("roaming", false) and not enemy.get("ticket_partner", false)

func _ticket_interference(enemy: Dictionary, foot: Vector2) -> bool:
	var delta := Vector2(enemy.x + enemy.w * 0.5, enemy.y + enemy.h) - foot
	# Lanterns and other ranged attackers can reach from beyond the immediate fighting space.
	return absf(delta.x) < 650.0 and absf(delta.y) < 330.0

func _shift_preview(express: bool) -> String:
	if express:
		if run.get("far_exits", false):
			return Lang.t("Express · %s on time · +10 by 70%% of limit" % Menus.money(25), "إكسبريس · %s في المعاد · +10 في أول 70%% من الوقت" % Menus.money(25))
		return Lang.t("Express · %s if on time" % Menus.money(25), "إكسبريس · %s لو وصلت في المعاد" % Menus.money(25))
	return Lang.t("Supplies · collect cache: flask + finale aid", "تموين · لو جمعت المؤن: قارورة + مساعدة في الآخر")

func door_preview(door: Dictionary) -> String:
	var label := door_destination(door)
	if di == 0 and not run.daily and run.stage == 0 and door.get("to") != null:
		var index: int = room.lv.exits.find(door)
		if index >= 0:
			var contract: String = door.get("contract", "") if _policy_active() else ("express" if index == 0 else "supplies")
			if contract in ["express", "supplies"]:
				label += " · " + _shift_preview(contract == "express")
				if contract == "express" and first_route_reward(door) == 0:
					label += Lang.t(" · +%s now" % Menus.money(ROOFTOP_ROUTE_COINS), " · +%s دلوقتي" % Menus.money(ROOFTOP_ROUTE_COINS))
	if _policy_active():
		var target = door.get("to")
		var terminal := _policy_terminal() if target == null else RoutePolicy.is_terminal(int(target))
		if terminal:
			label += " · " + Lang.t("Final delivery", "آخر تسليم")
		return label
	if door.get("to") == null:
		return label
	var destination: int = EgyptRoutes.GATEWAYS.get(int(door.to), -1)
	if di == 0 and loop > 0 and not run.daily and destination >= 0:
		var region: Dictionary = data.districts[destination]
		return Lang.t("%s · route to %s" % [label, region.name], "%s · طريق %s" % [label, region.ar])
	return label

func journal_entry(key: String) -> Dictionary:
	return Save.meta.get("route_journal", {}).get(key, {})

func _mark_journal(key: String, gateway: int, cards: Array) -> void:
	var journal: Dictionary = Save.meta.get("route_journal", {})
	var entry: Dictionary = journal.get(key, {})
	if cards.is_empty() and not entry.is_empty():
		return
	journal[key] = {gateway = gateway, cards = cards.duplicate(true), shift = run.get("shift", {}).get("outcome", "")}
	Save.meta.route_journal = journal
	Save.save_meta()

func _discover_exits(cell: int) -> void:
	if run.daily or not run.get("live", false) or run.stage != 1:
		return
	for door in room.lv.exits:
		if door.cell == cell:
			var key := "signal" if door.get("final_signal", false) else str(door.to)
			_mark_journal(key, di, [])

func near_delivery_door() -> Dictionary:
	if practice or state != "play" or map_open:
		return {}
	var nearest: Dictionary = {}
	var distance := INF
	for exit_door in room.lv.get("exits", []):
		var offset := absf(nour.x + nour.W / 2.0 - exit_door.x - exit_door.w / 2.0)
		if offset < distance and nour._overlap(exit_door.zone):
			distance = offset
			nearest = exit_door
	return nearest

func near_tower_relay() -> Dictionary:
	if state != "play" or map_open or not nour.ground:
		return {}
	for relay in room.lv.get("relays", []):
		if not relay.lit and absf(nour.x + nour.W / 2.0 - relay.x) < 42.0 and absf(nour.y + nour.H - relay.y) < 8.0:
			return relay
	return {}

func _try_tower_relay() -> bool:
	var relay := near_tower_relay()
	if relay.is_empty():
		return false
	relay.lit = true
	room.lv.relays_lit += 1
	Audio.sfx("blip")
	if room.lv.relays_lit == room.lv.relays.size():
		Audio.song("st_afareet")
		hud.say("Signal restored. Get to the antenna deck.", "الإشارة رجعت. اطلع لسطح الهوائي.", 4.0)
	else:
		hud.say("Relays tuned · %d / 3" % room.lv.relays_lit, "المحطات الشغالة · %d / 3" % room.lv.relays_lit, 3.0)
	return true

func delivery_exploration() -> Vector2i:
	var lv: Dictionary = room.lv
	if not run.get("explore_delivery", false) or lv.has("landscape") or lv.has("relays"):
		return Vector2i.ZERO
	var found := 0
	var reachable := 0
	for i in lv.maze.dist.size():
		if lv.maze.dist[i] >= 0:
			reachable += 1
			found += int(bool(lv.maze.seen[i]))
	return Vector2i(found, ceili(reachable * 0.75))

func _try_delivery_door() -> bool:
	var exit_door := near_delivery_door()
	if exit_door.is_empty():
		return false
	var exploration := delivery_exploration()
	if exploration.x < exploration.y:
		hud.say("Explore more rooms before delivering (%d/%d)." % [exploration.x, exploration.y], "اكتشف أوض أكتر قبل التسليم (%d/%d)." % [exploration.x, exploration.y], 4.0)
		return true
	var lv: Dictionary = room.lv
	if lv.get("landscape", "") == "harbour" and not lv.landmark.visited:
		hud.say("Fit the replacement lens in the harbour lantern first.", "ركّب العدسة الجديدة في فانوس المينا الأول.", 4.0)
		return true
	if lv.has("relays"):
		if lv.relays_lit < lv.relays.size():
			var missing: int = lv.relays.size() - lv.relays_lit
			hud.say("Relays still off: %d. Check the amber dots on the map." % missing,
				"محطات لسه مطفية: %d. راجع النقط الصفرا على الخريطة." % missing, 4.0)
		elif not lv.tower_guard.dead:
			hud.say("Clear the antenna deck.", "فضّي سطح الهوائي.", 3.0)
		else:
			_deliver(exit_door)
		return true
	var guardian: Dictionary = lv.get("finale_guard", {})
	if not guardian.is_empty() and not guardian.dead:
		hud.say("Defeat %s before delivering." % guardian.name[0], "اغلب %s قبل ما تسلّم." % guardian.name[1], 3.0)
		return true
	var boss: Dictionary = combat.boss if combat.boss != null and not combat.boss.dead else {}
	if not lv.boss_pending and not lv.get("mid_pending", false) and boss.is_empty():
		_deliver(exit_door)
	elif lv.get("mid_pending", false) or boss.get("type") == "watch":
		hud.say("El-Ghaffir guards this door. Beat him first.", "الغفير واقف على الباب ده. اغلبه الأول.", 3.0)
	elif boss.get("type") == "nadaha":
		hud.say("The door won't open while En-Nadaha is calling.", "الباب مش هيتفتح طول ما النداهة بتنادي.", 3.0)
	else:
		hud.say("The door is sealed while the Great Afreet lives.", "الباب مقفول طول ما العفريت الكبير عايش.", 3.0)
	return true

func open_chest(c: Dictionary) -> void:
	c.open = true
	if di in [0, 9, 10]:
		_district_step("collected")
	Audio.sfx("coin")
	var n: int = (24 if c.big else randi_range(5, 10)) * nour.perks.mult   # after generation, so not seeded (same as the web)
	nour.coins += n
	run.chests += 1
	room.refresh()
	shake = 4.0
	Controls.rumble(0.3, 0.4, 140)
	if c.get("express", false):   # round 25: reached before Am Sayed's shutter came down
		var bn: int = 30 * nour.perks.mult
		nour.coins += bn; nour.noor += 15
		nour.mana = nour.mana_max; nour.mana_flash = 1
		run.express = int(run.get("express", 0)) + 1
		Save.meta.express = int(Save.meta.get("express", 0)) + 1
		Audio.sfx("deliver", 0.6)
		combat.float_text(c.x + 16, c.y - 30, Lang.t("Express! +%s · +15 noor · full mana" % Menus.money(bn), "إكسبريس! +%s · +15 نور · مانا مليانة" % Menus.money(bn)), "#ffd36b", true, 2.2)
		combat.lv.fx.append({kind = "ring", x = c.x + 16, y = c.y + 12, r = 10.0, max = 90.0, t = 0.0, col = Color("ffd36b")})
		if int(Save.meta.express) >= 5: _ach("express5")
	if c.big:
		hud.say("Teta's trunk: something she saved for you.", "صندوق تيتا: حاجة كانت شايلاهالك.", 3.0)
	else:
		hud.say("+" + Menus.money(n), "+" + Menus.money(n), 1.5)

## die(why) on the web: a beat of slow motion, then the receipt
func _on_died(cause: String) -> void:
	if state != "play":
		return
	if practice:
		nour.hp = nour.max_hp
		nour.place(Vector2(195, 430))
		return
	Save.meta.deaths = int(Save.meta.get("deaths", 0)) + 1
	Save.save_meta()
	if Save.meta.deaths >= 3:
		unlock_page("sayed")
	state = "dying"
	dying = 1.3
	Save.clear_run()   # no continuing a run you've lost
	shake = 14.0
	run.cause = cause
	Audio.set_combat(0)
	Controls.rumble(1, 1, 600)
	hud.say(cause, str(causes_ar.get(cause, cause)), 1.3)

## deliver(ex) on the web: bank the noor, add the speed bonus, then the kiosk (or the end of the night)
func _deliver(ex: Dictionary) -> void:
	var policy_mode := _policy_active()
	var previous_run: Dictionary = {}
	var previous_meta: Dictionary = {}
	var previous_coins: int = nour.coins
	var previous_flasks: int = nour.flasks
	var previous_noor: int = nour.noor
	if policy_mode:
		if not _policy_accept_delivery(ex):
			hud.say("This door is not part of the saved route, or the district entry has not been saved.", "الباب ده مش جزء من المسار المحفوظ، أو دخول المنطقة لسه متحفظش.", 4.0)
			return
		previous_run = run.duplicate(true)
		previous_meta = Save.meta.duplicate(true)
		var prefix := _policy_prefix()
		if ex.get("to", null) != null:
			run.route = prefix + [int(ex.to)]
			run.final_signal = int(ex.to) == 3 and bool(ex.get("final_signal", false))
			if run.stage == 0:
				if ex.get("contract", "") in ["express", "supplies"]:
					run.shift = {kind = ex.contract}
				else:
					run.erase("shift")
				if ex.get("contract", "") == "express" and first_route_reward(ex) == 0:
					nour.coins += ROOFTOP_ROUTE_COINS
		else:
			run.route = prefix.duplicate()
	else:
		state = "deliver"
		_door = ex
		delivering = 2.5
		Audio.sfx("deliver")
		Audio.set_combat(0)
		shake = 3.0
		if run.stage == 0 and ex.get("to", null) != null:
			run.route[1] = int(ex.to)
			if not run.daily and room.lv.exits.has(ex):
				run.shift = {kind = "express" if room.lv.exits.find(ex) == 0 else "supplies"}
			match first_route_reward(ex):
				0: nour.coins += ROOFTOP_ROUTE_COINS
		elif run.stage == 1 and room.lv.exits.size() > 1:
			run.final_signal = ex.get("final_signal", false)
			if ex.get("regional", false):
				run.route[2] = ex.to
	_settle_shift()
	nour.flasks = mini(nour.MAX_FLASKS, nour.flasks + 1)
	run.delivered += 1
	if di in [4, 5, 6]:   # Beyond Cairo tracks the original three destinations
		var seen29: Dictionary = Save.meta.get("newd", {})
		seen29[str(di)] = true
		Save.meta.newd = seen29
		if ["4", "5", "6"].all(func(id): return seen29.has(id)): _ach("beyond")
	run.district_times.append(d_time)
	var bonus := maxi(0, roundi((room.lv.len / 270.0 * 1.6 - d_time) * 5))
	run.time_bonus += bonus
	var nb: int = nour.noor
	Save.meta.noor = int(Save.meta.noor) + nb
	Save.meta.noorAll = int(Save.meta.get("noorAll", 0)) + nb
	run.banked += nb
	nour.noor = 0
	if policy_mode:
		var delivery_error: Error = _policy_record_delivery()
		if delivery_error != OK:
			run = previous_run
			Save.meta = previous_meta
			nour.coins = previous_coins
			nour.flasks = previous_flasks
			nour.noor = previous_noor
			state = "play"
			delivering = 0.0
			hud.say("Delivery progress could not be saved. No rewards or unlocks were committed; retry the door.", "تقدم التسليم ما اتحفظش. مفيش مكافآت أو فتح طرق اتسجلت؛ جرّب الباب تاني.", 4.0)
			return
	else:
		Save.save_meta()
	state = "deliver"
	_door = ex
	delivering = 2.5
	Audio.sfx("deliver")
	Audio.set_combat(0)
	shake = 3.0
	var district_bonus := _district_step("delivered")
	_ach("first_delivery")
	if d_time < 60: _ach("fast")
	if run.rooms >= 40: _ach("rooms40")
	if run.secrets > 0: _ach("secret")
	if di <= 2:
		unlock_page(["downtown", "lanterns", "river"][di])
	if Save.meta.noorAll >= 150:
		unlock_page("noor")
	Controls.rumble(0.3, 0.7, 320)
	hud.deliver_card(d_time, bonus, nb, district_bonus)

func _after_deliver() -> void:
	if _policy_active() and run.get("policy_terminal_delivered", false):
		if not run.get("policy_terminal_story_started", false):
			run.policy_terminal_story_started = true
			var story_checkpoint_error: Error = _policy_checkpoint(false)
			if story_checkpoint_error != OK:
				run.policy_terminal_story_started = false
				hud.say("The terminal result could not be saved. Continue remains available; no ending was committed.", "نتيجة النهاية ما اتحفظتش. تقدر تكمل تاني؛ مفيش نهاية اتسجلت.", 4.0)
				return
		if di in [7, 8]:
			_show_over(true)
			return
	if run.stage < run.route.size() - 1:
		_show_kiosk()
	else:
		# the end of the night: the ending the first time, an epilogue line after that, and the true ending
		# once Teta's last page ("His name") is in the notebook
		var first: bool = not Save.meta.get("wins", 0)
		Save.meta.wins = int(Save.meta.get("wins", 0)) + 1
		if run.get("late_shift", false):
			run.late_shift_wins = int(run.get("late_shift_wins", 0)) + 1
		if run.daily:
			unlock_page("daily")
		var has_name: bool = Save.meta.get("story", []).has("name")
		var cards: Array = []
		if EgyptRoutes.TRANSFERS.has(di):
			var ending: Array = room.lv.D.ending
			cards.append(["", ending[0], ending[1], "radio"])
		else:
			cards = STORY.ending.duplicate() if first else [STORY.epilogue.pick_random()]
		if has_name and (first or not Save.meta.get("trueSeen", 0)):
			cards += STORY.truend
			Save.meta.trueSeen = 1
		if di == 3 and run.get("final_signal", false):
			cards += [["", "Sotouhy sets the parcel beside the microphone. For a moment, every radio on the rooftops carries the same voice.", "سطوحي حطّ الطرد جنب الميكروفون. للحظة، كل راديو فوق السطوح جاب نفس الصوت.", "radio"],
				["", "This is Afareet Radio. If you can hear us, leave a light on for the next courier.", "معاكم إذاعة العفاريت. لو سامعينا، سيبوا نور للطيّار اللي جاي بعدنا.", "lights"]]
		if not run.daily and run.get("live", false) and not Save.meta.get("leila_rescued", false):
			Save.meta.leila_rescued = true
			cards.append(["leila", "Mona? I can hear you. The crew opened the stairwell. I am out.", "منى؟ أنا سامعاكي. الفريق فتح السلم. أنا طلعت.", "radio"])
			cards.append(["teta", "Come home, both of you. I have the tea on.", "ارجعوا البيت إنتوا الاتنين. الشاي على النار.", "teta"])
		if run.get("live", false):
			var key := "signal" if di == 3 and run.get("final_signal", false) else str(di)
			var gateway: int = run.route[run.stage - 1] if _policy_active() else run.route[1]
			_mark_journal(key, gateway, cards)
		Save.save_meta()
		state = "cut"
		menus.play_story(cards, func(): _show_over(true))

## showKiosk: heal, refill mana, open Am Sayed's stall
func _show_kiosk() -> void:
	var policy_mode := _policy_active()
	if policy_mode:
		state = "kiosk"
		Audio.song("kiosk")
		if not run.get("policy_kiosk_settled", false):
			var previous_hp: float = nour.hp
			var previous_trail: float = nour.trail
			var previous_mana: float = nour.mana
			if not run.get("heat", []).has("notea"):
				nour.hp = nour.max_hp if nour.perks.second else mini(nour.max_hp, nour.hp + 25)
			nour.trail = nour.hp
			nour.mana = nour.mana_max
			run.policy_kiosk_settled = true
			var checkpoint_error: Error = _policy_checkpoint(true)
			if checkpoint_error != OK:
				nour.hp = previous_hp
				nour.trail = previous_trail
				nour.mana = previous_mana
				run.policy_kiosk_settled = false
				hud.say("Kiosk recovery could not be saved. No healing was committed; retry Continue after saving is available.", "استراحة الكشك ما اتحفظتش. العلاج ما اتسجلش؛ جرّب تكمل تاني لما الحفظ يشتغل.", 4.0)
		else:
			nour.trail = nour.hp
	else:
		if run.get("live", false):
			_suspend(true)   # legacy checkpoint timing is preserved
		state = "kiosk"
		Audio.song("kiosk")
		if not run.get("heat", []).has("notea"):
			nour.hp = nour.max_hp if nour.perks.second else mini(nour.max_hp, nour.hp + 25)
		nour.trail = nour.hp
		nour.mana = nour.mana_max
	if run.delivered >= 1 and not Save.meta.get("nickSeen", 0) and _shot == "":   # Am Sayed tells how Sotouhy got his name (once)
		Save.meta.nickSeen = 1
		state = "cut"
		menus.play_story(GODOT_STORY.nickname, func():
			unlock_page("abusaree")
			state = "kiosk"
			menus.show_kiosk(true))
		return
	if loop > 0 and run.get("stage", -1) == 0 and _shot == "" and Save.meta.get("story", []).has("salma") and not Save.meta.story.has("second_broadcast"):
		unlock_page("second_broadcast")
		if Audio.station() == "auto":
			Audio.song("broadcast_reprise")
		state = "cut"
		menus.play_story(SECOND_BROADCAST, func():
			state = "kiosk"
			Audio.song("kiosk")
			menus.show_kiosk(true))
		return
	menus.show_kiosk(true)

func pick_say(kind: String) -> Array:
	return SAY[kind].pick_random()

## renderPerks: 3 (or 4 with "Kiosk regular") random perks that still make sense
func roll_perks() -> Array:
	var opts := PERKS.filter(func(p): return perk_ok(p))
	opts.shuffle()
	return opts.slice(0, 3 + ml("regular"))

## the ok() test of each perk on the web
func perk_ok(p: Dictionary) -> bool:
	var k: Dictionary = nour.perks
	match p.id:
		"dmg": return k.dmg < 3
		"cd": return k.cdMul == 1.0 and (combat.SECONDS.has(nour.weapon) or combat.SECONDS.has(nour.weapon_alt))
		"heart": return nour.max_hp < 200
		"spring": return k.spring < 3
		"regen": return not k.regen
		"mana": return nour.mana_max < 180
		"tip": return k.mult < 2
	return not k.get(p.id, false)

## the apply() of each perk on the web
func apply_perk(p: Dictionary) -> void:
	var k: Dictionary = nour.perks
	match p.id:
		"dmg": k.dmg += 1
		"cd": k.cdMul = 0.65
		"heart": nour.max_hp += 25; nour.hp = nour.max_hp; nour.trail = nour.hp
		"spring": k.spring += 1
		"regen": k.regen = 1
		"mana": nour.mana_max += 30; nour.mana = nour.mana_max
		"tip": k.mult = 2
		_: k[p.id] = true

func pick_perk(p: Dictionary) -> void:
	apply_perk(p)
	Audio.sfx("pick")
	if not _policy_active() and run.stage == 0 and run.route[1] < 0:
		menus.show_routes()
	else:
		_advance()

func can_pick_legacy_route(d: int) -> bool:
	return not _policy_active() and (d in MIDDLE or (loop > 0 and not run.daily and EgyptRoutes.GATEWAYS.has(d)))

func pick_route(d: int) -> void:
	if not can_pick_legacy_route(d) or state != "kiosk" or run.stage != 0 or run.route.size() < 2 or run.route[1] != -1:
		return
	run.route[1] = d
	_advance()

## the stall (SHOP): can you buy it, and what it does
## Godot-only stall items and workshop upgrades (same fields as the web's SHOP and META_DEF entries)
## tonight's district event (scripts/extras.gd picks it): Mona's warning
const EVENT_CALL := {
	power = ["Heads up, the power's out across the whole district. Your phone light will have to do.", "خلّي بالك، الكهربا قاطعة في الحتة كلها. نوّر بموبايلك بقى."],
	match = ["Egypt is playing tonight and the whole district is watching. Every time we score, the roofs go wild. Even the afareet stop to look!", "مصر بتلعب الليلة والحتة كلها بتتفرج. كل ما نجيب جون السطوح هتتجنن، وحتى العفاريت هتقف تتفرج!"],
	rain = ["Rain! Real Cairo winter rain. The roofs are slippery, so you'll slide a bit. Good news: the lanterns' fireballs fizzle out fast.", "مطرة! مطرة شتا بجد. السطوح بتزحلق، فهتتزحلق شوية. الحلو إن نار الفوانيس بتنطفي بسرعة."],
	ramadan = ["It's a Ramadan night! Lanterns on every roof. Listen for the iftar cannon: when it booms, the afareet freeze for a moment. Hit them then.", "الليلة ليلة رمضان! فوانيس على كل سطح. خلّي ودنك مع مدفع الإفطار: لما يضرب العفاريت هتتسمّر شوية. اضربهم ساعتها."],
	wedding = ["There's a wedding on the roofs tonight! The guests are throwing money, so every afreet you beat drops coins.", "فيه فرح على السطوح الليلة! المعازيم بيرموا نقطة، فكل عفريت تغلبه هيوقّع فلوس."],
}

## Godot-only story: El-Ghaffir's cards (the first time you meet him, the first time you beat him) and his notebook page.
## A "bonus" page isn't needed for Teta's last page ("name"), so the web's true ending works the same.
const GODOT_STORY := {
	ghaffir = [
		["", "A whistle cuts through the night. A tall man in a galabeya stands by the door, a lantern swinging from his stick.", "صفّارة بتشق الليل. راجل طويل لابس جلابية واقف جنب الباب، وفانوس متعلّق في نبّوته.", "ghaffir"],
		["ghaffir", "Nobody passes after midnight. Those are the rules. I wrote them myself... I think.", "مفيش حد يعدّي بعد نص الليل. دي الأصول. أنا اللي كاتبها بنفسي... على ما أظن.", "ghaffir"],
		["nour", "I've got a delivery. Teta always said the watchman lets couriers through.", "معايا أوردر. تيتا كانت دايمًا تقول إن الغفير بيعدّي الطيّارين.", "nour"],
		["ghaffir", "Zeinab's grandchild? Then show me you're as stubborn as she was!", "حفيد زينب؟ يبقى وريني إنك عنيد زيها!", "ghaffir"]],
	ghaffir_down = [
		["ghaffir", "Forty years at that door. Nobody ever told me I could go home.", "أربعين سنة على الباب ده. محدش قالّي أبدًا إني أقدر أروّح.", "ghaffir"],
		["nour", "Go home, ya 3am. I'll keep an eye on the roofs.", "روّح يا عم. أنا هاخد بالي من السطوح.", "nour"],
		["", "He yawns for the first time in forty years and fades into the warm steam of a glass of tea.", "بيتاوب لأول مرة من أربعين سنة، ويختفي في بخار كوباية شاي سخنة.", "ghaffir_sleep"]],
	nadaha = [
		["", "On the last roof the wind drops. From the river comes a woman's voice, soft and sad, calling a name. Your name.", "على آخر سطح الهوا بيسكت. ومن ناحية النيل بييجي صوت ست، ناعم وحزين، بينادي على اسم. اسمك.", "nadaha"],
		["nadaha", "Sotouhy... Sotouhy... the river is cool tonight. Leave the bag. Come and rest.", "يا سطوحي... يا سطوحي... النيل ساقع الليلة. سيب الشنطة. تعالى ارتاح.", "nadaha"],
		["nour", "Teta told me about you. Never answer, never turn around. I've got an order to deliver.", "تيتا حكتلي عنك. ماتردّش، وماتبصّش وراك. أنا معايا أوردر لازم يوصل.", "nour"],
		["nadaha", "Everyone answers in the end...", "كلهم بيردّوا في الآخر...", "nadaha"]],
	nickname = [
		["sayed", "You know why the whole street calls you Sotouhy?", "عارف ليه الشارع كله بيقولك يا سطوحي؟", "sayed"],
		["nour", "Because I'm the fastest courier Tayyara has.", "عشان أنا أسرع طيّار عند طيّارة.", "nour"],
		["sayed", "No. When you were six, Zeinab sent you down for bread, and you were back before she'd finished her tea. With the change. And a pigeon.", "لأ. وإنت عندك ست سنين، زينب بعتتك تجيب عيش، ورجعت قبل ما تخلّص الشاي بتاعها. ومعاك الباقي. وحمامة.", "bread"],
		["nour", "...The pigeon followed me.", "...الحمامة هي اللي مشيت ورايا.", "nour"],
		["sayed", "She laughed and said: \"That one's Sotouhy.\" The name stuck. So did the pigeon.", "ضحكت وقالت: «ده سطوحي». والاسم لزق. والحمامة كمان.", "tea"]],
	nadaha_down = [
		["nadaha", "You didn't answer... no one has ever not answered.", "ماردّتش... عمر ما حد ماردّش.", "nadaha"],
		["nour", "Someone's waiting for this order. Go back to your river.", "فيه حد مستني الأوردر ده. ارجعي لنيلك.", "nour"],
		["", "Her voice sinks into the water like a stone, and the river goes quiet. Somewhere below, a ferry sounds its horn.", "صوتها بيغطس في المية زي الحجر، والنيل بيهدى. وفي حتة تحت، معدية بتزمّر.", "nadaha_river"]],
}
## death causes the web game doesn't have (merged into causes_ar, so the receipt and stats show them in Masri)
const GODOT_CAUSES_AR := {
	"Caught by Ardi's ground shock": "ضربة ارضي هزّت الأرض تحتي",
	"Caught in a gas blast": "الأنبوبة فرقعت فيك",
	"The hex caught up with you": "العمل لحقك",
	"Zapped by a spark afreet": "عفريت الكهربا كهربك",
	"Wrapped up by a laundry wraith": "عفريت الغسيل لفّك",
	"Swept by the watchman's stick": "عصاية الغفير كنستك",
	"Stomped by the watchman": "الغفير داس عليك",
	"Hit by the watchman's lantern": "فانوس الغفير خبطك",
	"Burned by the watchman's lantern": "فانوس الغفير حرقك",
	"Buried under old photographs": "الصور القديمة دفنتك",
	"Fried by a satellite dish beam": "شعاع الدش شوّحك",
	"Stomped by Abu Rigl Maslukha": "أبو رجل مسلوخة داس عليك",
	"Run over by a phantom tuk-tuk": "توكتوك العفاريت داس عليك",
	"Pecked by a haunted pigeon": "حمامة ملبوسة نقرتك",
	"Drawn in by En-Nadaha": "النداهة شدّتك",
	"Swept away by En-Nadaha's mist": "شبورة النداهة جرفتك",
	"Pulled under by En-Nadaha's water": "مية النداهة سحبتك",
}

## Godot round 29: three districts beyond central Cairo (the person's picks). Same fields as data/districts.json;
## "like" is the web district whose room templates they borrow, "flavor" picks their afareet (extras.gd),
## "far_h"/"mid_h" set the backdrop's building heights and the name picks the landmarks (backdrop.gd).
const GODOT_DISTRICTS := [
	{name = "Maadi", ar = "المعادي", sub = "Villas and green streets · 7:30 PM", subA = "فلل وشوارع خضرا · الساعة ٧:٣٠ بالليل", len = 7400, diff = 1, like = 2, flavor = "dish",
		warn = "Every villa here has a satellite dish, and tonight the dishes are haunted. Get behind them.", warnA = "كل فيلا هنا فوقها دش، والليلة الدشات ملبوسة. استخبى وراهم.",
		sky = ["#0d1a36", "#2a4a78", "#86a9c4"], orb = {c = "#fff4d6", x = 0.24, y = 0.3, r = 24, glow = "rgba(190,230,255,.3)"}, stars = 40,
		far = "#2a4656", mid = "#1b3240", bld = ["#d6c6a4", "#c8b28c", "#e0d4b8", "#b9a886", "#cdbe9c"], win = "#fff0c8", haze = "rgba(110,200,190,.12)",
		rim = "200,240,235", fog = "150,210,210", maqam = "ajam", bpm = 104, style = "pop90", dark = 0.12, far_h = [24, 70], mid_h = [60, 130],
		signs = ["كافيه", "سوشي", "جيم", "صيدلية", "سوبر ماركت", "بيتزا", "حضانة", "فيلا للبيع", "مخبز فرنساوي", "بوتيك"]},
	{name = "Helwan", ar = "حلوان", sub = "Factories and brick blocks · 8:10 PM", subA = "مصانع وبيوت طوب · الساعة ٨:١٠ بالليل", len = 7600, diff = 2, like = 0, flavor = "sha3bi",
		warn = "Sparking cables everywhere and tuk-tuks in every street. Watch the floor.", warnA = "سلوك بتطق شرار في كل حتة، وتوكتوك في كل شارع. خلّي عينك على الأرض.",
		sky = ["#191318", "#4a2e2a", "#b06a3c"], orb = {c = "#ff9e5e", x = 0.8, y = 0.7, r = 34, glow = "rgba(255,140,80,.45)"}, stars = 8,
		far = "#4a3430", mid = "#32231e", bld = ["#9a4a32", "#8a4230", "#a85a3c", "#7a3a2a", "#b0623e"], win = "#ffb45a", haze = "rgba(200,120,70,.2)", brick = true,
		rim = "255,170,120", fog = "200,140,110", maqam = "hijaz", bpm = 116, style = "shaabi", dark = 0.2, far_h = [40, 110], mid_h = [110, 230],
		signs = ["ورشة", "كشري", "عصير قصب", "فول وطعمية", "حلاق", "موبايلات", "مكوجي", "كبدة", "سباكة", "بقالة"]},
	{name = "El-Shobak El-Gharbi", ar = "الشوبك الغربي", sub = "Palms, fields and canals · 9:00 PM", subA = "نخل وغيطان وترع · الساعة ٩ بالليل", len = 7000, diff = 1, like = 1, flavor = "rif",
		warn = "The old stories live out here: pigeon towers that watch you, and Abu Rigl in the fields.", warnA = "الحواديت القديمة عايشة هنا: أبراج حمام بتراقبك، وأبو رجل مسلوخة في الغيطان.",
		sky = ["#050b1a", "#122746", "#2a5866"], orb = {c = "#fff6d8", x = 0.7, y = 0.22, r = 30, glow = "rgba(220,235,255,.32)"}, stars = 180,
		far = "#1a2c28", mid = "#13211e", bld = ["#a8865a", "#9a7a50", "#b8946a", "#8a6c48", "#c0a070"], win = "#ffd890", haze = "rgba(120,180,140,.1)",
		rim = "220,235,200", fog = "160,200,170", maqam = "rast", bpm = 96, style = "mawwal", dark = 0.3, far_h = [10, 40], mid_h = [40, 100],
		signs = ["بقالة", "مطحنة", "علافة", "فطير مشلتت", "الجمعية الزراعية", "مخبز بلدي", "عطار", "ترزي", "بيطري", "قهوة"]},
]
const GODOT_STORY_DIST := [
	[["", "Maadi. Wide quiet streets, old trees, villas with gardens, and a satellite dish on every roof.", "المعادي. شوارع واسعة وهادية، وشجر قديم، وفلل بجناين، ودش فوق كل سطح.", "skyline"],
		["nour", "Nobody up here orders koshary. Sushi, though. Always sushi.", "محدش هنا بيطلب كشري. سوشي بقى. دايمًا سوشي.", "nour"],
		["teta", "(the radio crackles) ...the dishes listen to every channel in the world, and nobody listens to them...", "(الراديو بيخرفش) ...الدشات بتسمع كل قنوات الدنيا، ومحدش بيسمعها...", "a_dish"]],
	[["", "Helwan. Brick blocks that never stop growing, factory chimneys, and a tuk-tuk in every street.", "حلوان. بيوت طوب عمرها ما بتخلص، ومداخن مصانع، وتوكتوك في كل شارع.", "skyline"],
		["nour", "Teta's brother worked at the iron factory here for thirty years. She says the whole city smelled of it.", "أخو تيتا اشتغل في مصنع الحديد هنا تلاتين سنة. بتقول البلد كلها كانت ريحتها حديد.", "nour"],
		["teta", "(the radio crackles) ...the cables were strung in a hurry, and in a hurry they remember...", "(الراديو بيخرفش) ...السلوك اتشدّت على السريع، وعلى السريع بتفتكر...", "a_tuktuk"]],
	[["", "El-Shobak El-Gharbi. Palms, fields, canals, low mud-brick roofs, and pigeon towers taller than the houses.", "الشوبك الغربي. نخل وغيطان وترع، وسطوح طين واطية، وأبراج حمام أعلى من البيوت.", "a_tower"],
		["nour", "This is where Teta grew up. She says the stories she tells me all started on these roofs.", "هنا تيتا اتربّت. بتقول إن الحواديت اللي بتحكيهالي كلها بدأت على السطوح دي.", "nour"],
		["teta", "(the radio crackles) ...out here the old ones never left. They only waited for someone to remember them...", "(الراديو بيخرفش) ...هنا القدام عمرهم ما مشيوا. كانوا بس مستنيين حد يفتكرهم...", "radio"]],
	[["", "The pigeon keeper waters the mint before he feeds the birds. Tonight the birds are already waiting.", "صاحب الغيّة بيسقي النعناع قبل ما يأكّل الحمام. الليلة الحمام مستنيه من بدري.", "a_tower"]],
	[["", "The builders went home. The scaffold is still moving.", "الصنايعية روّحوا. السقالة لسه بتتحرّك.", "skyline"]],
]
const GODOT_CALLS := [
	["Maadi. Fancy roofs, and the dishes up there are possessed. Get behind them when they aim.", "المعادي. سطوح شيك، والدشات اللي فوق ملبوسة. استخبى وراهم لما ينشّنوا."],
	["Helwan. Watch the floor: sparking cables, and the tuk-tuks don't brake for anyone.", "حلوان. خلّي عينك على الأرض: سلوك بتطق شرار، والتوكتوك مبيفرملش لحد."],
	["El-Shobak. No signal half the time. If a pigeon tower starts cooing, step out of the line.", "الشوبك. الشبكة بتقطع نص الوقت. لو برج حمام ابتدى يهدل، اطلع من الخط."],
	["Pigeon Loft Roof. The planters are moving, so catch one when it comes back.", "سطح الغية. أحواض الزرع بتتحرّك، استنّى الحوض يرجع واركبه."],
	["The Scaffold. Wait until a platform comes close before you jump.", "السقالة. استنى المنصّة تقرّب منك قبل ما تنطّ."],
]
const GODOT_ROUTES := [
	{d = 4, g = "◒", t = "Villas and pools", tA = "فلل وحمامات سباحة", txt = "Haunted dishes watch the villa roofs. Stop in a rooftop pool to recover life.", txtA = "الدشوش الملبوسة بتراقب سطوح الفلل. اقف شوية في حمّام سباحة عالسطح عشان ترجع دم."},
	{d = 5, g = "▥", t = "Factories and brick", tA = "مصانع وطوب أحمر", txt = "Watch for phantom tuk-tuks. Steam vents puff on a timer, so watch your step.", txtA = "خد بالك من التوكاتك المسكونة. فتحات البخار بتنفّس كل شوية، فخلي بالك وإنت ماشي."},
	{d = 6, g = "♣", t = "Palms and fields", tA = "نخل وغيطان", txt = "Pigeon towers watch the mud-brick roofs. Haystacks make soft landing spots; hit one for coins.", txtA = "أبراج الحمام بتراقب سطوح الطين. كومات القش بتطرّي النزلة؛ اضرب واحدة عشان تاخد فلوس."},
	{d = 7, g = "♣", t = "Roof gardens", tA = "زرع السطوح", txt = "Moving planters carry you past pigeon lofts.", txtA = "أحواض الزرع المتحرّكة بتعدّيك من جنب غيّات الحمام."},
	{d = 8, g = "▥", t = "Hanging scaffolds", tA = "سقالات معلّقة", txt = "Cross unfinished roofs on hanging platforms.", txtA = "عدّي السطوح اللي لسه بتتبني على سقالات معلّقة."},
]

const GODOT_PAGES := [
	{id = "moon_mirrors", bonus = true, n = "A little moon in every window", nA = "حتّة قمر في كل شباك",
		h = "Finish the Moon mirror roof trial in Giza", hA = "خلّص تحدّي سطح مرايات القمر في الجيزة",
		t = "Aunt Hoda set three mirrors on the roof so the children downstairs could catch the moon in their windows. She claimed it worked best when someone stayed up there to aim them. I think she just liked the quiet. — Z",
		tA = "طنط هدى حطّت تلات مرايات ع السطح عشان عيال الدور اللي تحت يشوفوا القمر في الشبابيك. كانت بتقول بتظبط أكتر لو حد فضل فوق يوجّهها. أظن كانت بس بتحب الهدوء. — ز"},
	{id = "lantern_roof", bonus = true, n = "A light on each corner", nA = "نور على كل ناصية",
		h = "Finish the Lantern roof trial in Islamic Cairo", hA = "خلّص تحدّي سطح الفوانيس في القاهرة الإسلامية",
		t = "The baker lit one lantern when there was bread left and two when it was time to share it. I never asked who taught him that. I just learned to look up. — Z",
		tA = "الفرّان كان بينوّر فانوس لو لسه فيه عيش، وفانوسين لما ييجي وقت ما يقسّمه على الناس. عمري ما سألته مين علّمه كده. اتعلّمت بس أبص لفوق. — ز"},
	{id = "nile_relay", bonus = true, n = "Can you hear me across the Nile?", nA = "سامعاني من الناحية التانية؟",
		h = "Finish the Nile relay trial in Zamalek", hA = "خلّص تحدّي محطة النيل في الزمالك",
		t = "Leila asked me to count to ten. I got to six before she laughed. Turns out the signal had been clear the whole time. She just wanted to hear someone counting with her. — Z",
		tA = "ليلى قالتلي أعدّ لحد عشرة. وصلت لستة قبل ما تضحك. طلعت سامعاني من الأول. كانت بس عايزة حد يعدّ معاها. — ز"},
	{id = "second_broadcast", bonus = true, n = "A light for the late shift", nA = "نور للي راجع متأخر",
		h = "Restore Salma's signal, then visit Am Sayed after Downtown on a later night", hA = "رجّع إشارة سلمى، وبعدين عدّي على عم سيد بعد وسط البلد في ليلة تانية",
		t = "They used to read the weather on the radio. Now Leila reads out which kiosks are still open. If you're carrying an order, sometimes that's the forecast you need. — Z",
		tA = "زمان كانوا بيقولوا حالة الجو في الراديو. دلوقتي ليلى بتقول أنهي أكشاك لسه فاتحة. لو شايل أوردر، ساعات دي النشرة اللي محتاجها. — ز"},
	{id = "salma", bonus = true, n = "Between Roofs", nA = "بين السطوح", h = "Restore both of Salma's relays in the middle district", hA = "رجّع الإشارة لمحطتين سلمى في الحي التاني",
		t = "Salma said distance isn't measured in streets. It's measured in how long you wait to hear a voice you know. Tonight her sister called before the tea went cold. — Z",
		tA = "سلمى قالت إن المسافة مش بعدد الشوارع. المسافة قد إيه بتستنى عشان تسمع صوت حد تعرفه. النهارده أختها ردّت قبل ما الشاي يبرد. — ز"},
	{id = "abusaree", bonus = true, n = "Sotouhy", nA = "سطوحي", h = "Visit Am Sayed after your first delivery", hA = "عدّي على عم سيد بعد أول توصيلة",
		t = "Six years old and back with the bread before my tea went cold. The change was right, too. I called him Sotouhy that day, and now the whole street does. Slow down sometimes, habibi. The roofs will wait. — Z",
		tA = "عنده ست سنين ورجع بالعيش قبل ما الشاي يبرد. والباقي كان مظبوط كمان. سمّيته سطوحي يومها، ودلوقتي الشارع كله بيقوله كده. هدّي شوية ساعات يا حبيبي. السطوح هتستنى. — ز"},
	{id = "rigl", bonus = true, n = "Abu Rigl Maslukha", nA = "أبو رجل مسلوخة", h = "Beat Abu Rigl Maslukha", hA = "اغلب أبو رجل مسلوخة",
		t = "When you wouldn't sleep, I'd say Abu Rigl Maslukha was walking on the roof, and you'd pull the blanket over your head. I'm sorry, habibi. If you ever meet him, remember he's only as big as you let him be. — Z",
		tA = "لما ماكنتش بترضى تنام، كنت أقولك إن أبو رجل مسلوخة ماشي على السطح، فتشد البطانية على راسك. حقك عليا يا حبيبي. لو قابلته في يوم، افتكر إنه كبير على قد ما إنت سايبه يكبر. — ز"},
	{id = "tuktuk", bonus = true, n = "The phantom tuk-tuk", nA = "توكتوك العفاريت", h = "Beat a phantom tuk-tuk", hA = "اغلب توكتوك عفاريت",
		t = "Your grandfather swore he saw it once, on the roof of the bakery: a tuk-tuk with no driver, its light like a cat's eye. It honked twice and came straight at him. He jumped, it went by, and it stopped dead at the edge. That's when you hit it, he said. When it stalls. — Z",
		tA = "جدّك كان بيحلف إنه شافه مرة على سطح الفرن: توكتوك من غير سوّاق، نوره زي عين القطة. زمّر مرتين وجه عليه دُغري. نط، وعدّى من جنبه، ووقف خالص عند الحافة. ساعتها اضربه، كان بيقول. لما يعطل. — ز"},
	{id = "ramadan", bonus = true, n = "Ramadan lanterns", nA = "فوانيس رمضان", h = "Play a Ramadan night", hA = "العب ليلة رمضان",
		t = "Every Ramadan we strung lanterns from roof to roof, and you'd wait by the parapet for the cannon. When it boomed, the whole city sat down to eat at once. My old fanous is in the workshop. Take it; it still knows the way. — Z",
		tA = "كل رمضان كنا بنعلّق الفوانيس من سطح لسطح، وإنت تستنى جنب السور لحد ما المدفع يضرب. لما يضرب، البلد كلها تقعد تاكل في نفس اللحظة. فانوسي القديم في الورشة. خده؛ لسه عارف السكة. — ز"},
	{id = "ghaffir", bonus = true, n = "The watchman", nA = "الغفير", h = "Beat El-Ghaffir", hA = "اغلب الغفير",
		t = "Am Ragab guarded our building for forty years. When they put in an intercom, nobody told him he could stop. If you see his lantern on a roof, say good night to him for me. — Z",
		tA = "عم رجب حرس عمارتنا أربعين سنة. لما ركّبوا الإنتركم، محدش قاله إنه يقدر يبطّل. لو شفت فانوسه على سطح، قوله تصبح على خير مني. — ز"},
	{id = "nadaha", bonus = true, n = "The voice by the river", nA = "الصوت اللي عند النيل", h = "Beat En-Nadaha (night 2 in Giza)", hA = "اغلب النداهة (الليلة التانية في الجيزة)",
		t = "When I was a girl in the village, my aunt said En-Nadaha called the boys who stayed out late by the canal. I never believed her, but I always walked home a bit faster. If you hear your name from the river, keep walking. — Z",
		tA = "وأنا صغيرة في البلد، خالتي كانت بتقول إن النداهة بتنادي على الولاد اللي بيتأخروا جنب الترعة. عمري ما صدقتها، بس كنت دايمًا بمشي أسرع وأنا راجعة. لو سمعت اسمك من ناحية النيل، كمّل مشي. — ز"},
]

const GODOT_SHOP := [
	{id = "ful", g = "◉", name = "Ful sandwich", an = "سندوتش فول", d = "Fills your mana.", dA = "بيملا النور (المانا) على الآخر.", cost = 18},
	{id = "bead", g = "◈", name = "Blue eye bead", an = "خرزة زرقا", d = "Saves you once from a fall that would end the run.", dA = "بتنجّدك مرة من وقعة كانت هتخلّص الجولة.", cost = 60},
]
## Godot-only kiosk perks (same fields as the web's PERKS); combat.gd and nour.gd read nour.perks.get(id)
const GODOT_PERKS := [
	{id = "pigeon", g = "🕊", name = "Teta's pigeon", an = "حمامة تيتا", d = "One of Teta's pigeons flies with you and pecks the nearest afreet.", dA = "حمامة من حمام تيتا بتطير معاك وبتنقر أقرب عفريت.", tag = "Friend", tA = "صاحب"},
	{id = "sabr", g = "≈", name = "Patience", an = "طولة بال", d = "A perfect dodge also heals 6 life.", dA = "الزوغة الحلوة كمان بترجّع ٦ صحة.", tag = "Defence", tA = "دفاع"},
	{id = "runner", g = "»", name = "Rooftop runner", an = "عدّاء السطوح", d = "You run 12% faster.", dA = "بتجري أسرع باتناشر في المية.", tag = "Movement", tA = "حركة"},
	{id = "khamsa", g = "✧", name = "Khamsa", an = "خمسة وخميسة", d = "A hand charm: one hit in six just doesn't land.", dA = "خمسة وخميسة: ضربة من كل ست مابتجيش فيك.", tag = "Defence", tA = "دفاع"},
	{id = "fuse", g = "✹", name = "Short fuse", an = "فتيل قصير", d = "Gas cylinder blasts reach 50% further and never hurt you.", dA = "فرقعة الأنبوبة بتوصل أبعد بالنص ومابتأذيكش أبداً.", tag = "Tactics", tA = "تكتيك"},
	{id = "drum", g = "♫", name = "Wedding drummer", an = "طبّال الفرح", d = "Your kill streak lasts 5 seconds between kills instead of 3.", dA = "سلسلة الضرب بتستنى ٥ ثواني بين كل عفريت والتاني بدل ٣.", tag = "Offence", tA = "هجوم"},
	{id = "sugar", g = "☕", name = "Extra sugar", an = "سكر زيادة", d = "Glasses of shai heal twice as much.", dA = "كوباية الشاي بترجّع الضعف.", tag = "Healing", tA = "علاج"},
]

const GODOT_META := [
	{id = "fanous", g = "☪", name = "Unlock: Teta's fanous", an = "افتح: فانوس تيتا", d = "Teta's Ramadan lantern. It lights up the dark around you, and the last hit of a combo dazzles the afareet. Appears in crates.", dA = "فانوس رمضان بتاع تيتا. بينوّر الضلمة حواليك، وآخر ضربة في الكومبو بتبهر العفاريت. بيظهر في الصناديق.", max = 1, cost = [80]},
	{id = "kettle", g = "♨", name = "Unlock: Brass kettle", an = "افتح: البرّاد النحاس", d = "Teta's old kettle. Its hits leave the afareet burning for a moment. Appears in crates.", dA = "برّاد تيتا القديم. ضربته بتسيب العفريت محروق شوية. بيظهر في الصناديق.", max = 1, cost = [65]},
	{id = "qulla", g = "⚱", name = "Unlock: Clay water pot", an = "افتح: القلّة", d = "A clay water pot to throw. It splashes, slows the afareet it soaks for 3 seconds and puts out fire. Appears in crates.", dA = "قلّة مية ترميها. بتطرطش، وبتبطّأ العفاريت اللي تتبل ٣ ثواني، وبتطفي النار. بتظهر في الصناديق.", max = 1, cost = [50]},
	{id = "ball", g = "◍", name = "Unlock: Football", an = "افتح: الكورة", d = "A football to throw instead of the shibshib. It bounces off floors and walls and can hit several afareet in a row. On match night it's ready twice as fast. Appears in crates.", dA = "كورة ترميها بدل الشبشب. بتنط على الأرض والحيطان وممكن تخبط كذا عفريت ورا بعض. في ليلة الماتش بتجهز في نص الوقت. بتظهر في الصناديق.", max = 1, cost = [55]},
	{id = "friend", g = "☕", name = "Am Sayed's friend", an = "صاحب عم سيد", d = "Everything at the stall costs 10% less per level.", dA = "كل حاجة في الفرشة أرخص ١٠٪ في كل مستوى.", max = 2, cost = [45, 90]},
]

func shop_ok(it: Dictionary) -> bool:
	match it.id:
		"ful": return nour.mana < nour.mana_max
		"bead": return not nour.perks.charm
		"shai": return nour.hp < nour.max_hp
		"koshary": return nour.max_hp < 220
		"weapon": return Save.pool("w").size() > 1
		"extra": return PERKS.any(func(p): return perk_ok(p))
	return true

func shop_buy(it: Dictionary) -> String:
	run.bought += 1
	match it.id:
		"shai":
			nour.hp = mini(nour.max_hp, nour.hp + 35)
			nour.trail = nour.hp; nour.trail = nour.hp
		"koshary":
			nour.max_hp += 15; nour.hp = nour.max_hp; nour.trail = nour.hp
		"ful":
			nour.mana = nour.mana_max
		"bead":
			nour.perks.charm = true
		"weapon":
			var o: Array = Save.pool("w").filter(func(w): return w != nour.weapon)
			nour.weapon = o.pick_random()
			nour.mark = combat.MARKS.keys().pick_random()   # round 24: Am Sayed's weapons always carry a craft mark
			return combat.weapon_label(nour.weapon, nour.mark)
		"reroll":
			menus.perk_opts = roll_perks()
		"extra":
			var p: Dictionary = PERKS.filter(func(q): return perk_ok(q)).pick_random()
			apply_perk(p)
			menus.perk_opts = roll_perks()
			return Lang.t(p.name, p.an)
	return ""

## advance(): on to the next district on the route
func _advance() -> void:
	menus.close()
	run.stage += 1
	di = run.route[run.stage]
	if _policy_active():
		run.policy_kiosk_settled = false
		run.policy_entry_saved = false
	var cards: Array = []
	if EgyptRoutes.TRANSFERS.has(di):
		var trip: Array = EgyptRoutes.TRANSFERS[di]
		cards.append(["", trip[0], trip[1], "skyline"])
	var seen: Array = Save.meta.get("seenD", [])
	if STORY.dist[di] != null and not seen.has(di):
		seen.append(di)
		Save.meta.seenD = seen
		Save.save_meta()
		cards.append_array(STORY.dist[di])
	if cards.is_empty():
		start_district()
	else:
		state = "cut"
		menus.play_story(cards, start_district)

## Music.combat on the web: the fight stem comes in when afareet are close (the boss counts 4, elites 2)
func _music_combat() -> void:
	var n := 0
	for e in room.lv.enemies:
		if not e.dead and absf(e.x - nour.x) < 460 and absf(e.y - nour.y) < 240:
			n += 4 if e.type == "boss" else (2 if e.get("elite", false) else 1)
	Audio.set_combat(minf(1.0, 0.35 + n * 0.22) if n else 0.0)

## score() on the web
func score() -> int:
	return roundi(base_score() * heat_mul(run.get("heat", [])))

## the score before Teta's challenges multiply it
func base_score() -> int:
	return combat.boss_kills * 1500 + (nour.coins + run.spent) * 10 + run.delivered * 500 + combat.boops * 25 + combat.kills * 30 \
		+ combat.offroof * 20 + run.time_bonus + loop * 1000 + run.chests * 40 + run.secrets * 100 + combat.elites * 150 + combat.mid_kills * 400 + combat.nadaha_kills * 1500 + int(run.get("sides", 0)) * 300 + int(run.get("tags", 0)) * 100 + int(run.get("arenas", 0)) * 250 + int(run.get("express", 0)) * 100 \
		+ run.get("trial_masteries", []).size() * DistrictTrials.MASTERY_SCORE + int(run.get("late_shift_wins", 0)) * 500

## showOver(won) + logRun: the receipt, the best score and one row in the run log
func _show_over(won: bool) -> void:
	state = "over"
	Save.clear_run()
	Audio.song("title")
	run.lost = nour.noor
	nour.noor = 0
	var sc := score()
	var policy_mode := _policy_active()
	var best_key := "best_route_v1" if policy_mode else "best"
	var best: int
	if run.daily:
		var dd: Dictionary = Save.meta.get("daily", {})
		best = int(dd.get(_today(), 0))
		if sc > best:
			dd[_today()] = sc
			Save.meta.daily = dd
	else:
		best = int(Save.meta.get(best_key, 0))
		if sc > best:
			Save.meta[best_key] = sc
	var is_best := sc > best
	var D := func(i):
		if i == 3 and run.get("final_signal", false):
			return Lang.t("Last Call", "اخر ندا")
		return Lang.t(data.districts[i].name, data.districts[i].ar)
	var receipt := [
		[Lang.t("SOTOUHY COURIERS", "سطوحي للتوصيل"), (Lang.t("Daily ", "يومي ") + _today()) if run.daily else (Lang.t("City #", "مدينة #") + str(run.seed))], [],
		[Lang.t("Rooms explored", "الأوض اللي اكتشفتها"), str(run.rooms)]]
	# Older saves carried times from previous nights. The route only describes this night.
	var completed := clampi(int(run.stage) + int(won), 0, run.route.size())
	completed = mini(completed, run.district_times.size())
	if policy_mode:
		# Policy times contain only confirmed deliveries from this night.
		completed = mini(run.route.size(), run.district_times.size())
		receipt.append([Lang.t("Campaign route", "مسار الحملة"), Lang.t("%d deliveries" % completed, "%d توصيلات" % completed)])
	var current_pending := not won and (not policy_mode or completed <= int(run.stage))
	var first_time: int = run.district_times.size() - completed
	for i in completed:
		receipt.append([D.call(run.route[i]), "%.1f%s" % [run.district_times[first_time + i], Lang.t(" s", " ث")]])
	if current_pending:
		receipt.append([D.call(di), Lang.t("not delivered", "موصلش")])
	var shift: Dictionary = run.get("shift", {})
	if not shift.is_empty():
		receipt.append([_shift_name(shift.kind), shift_outcome(shift.get("outcome", ""))])
	receipt.append([])
	receipt.append([Lang.t("Money earned × 10", "الفلوس اللي جمعتها × 10"), str((nour.coins + run.spent) * 10)])
	var delivery_score_label := Lang.t("Deliveries × 500", "التوصيلات × 500")
	if policy_mode and run.delivered != completed:
		delivery_score_label = Lang.t("Deliveries across nights × 500", "التوصيلات في كل الليالي × 500")
	receipt.append([delivery_score_label, str(run.delivered * 500)])
	receipt.append([Lang.t("Speed bonus", "بونص السرعة"), str(run.time_bonus)])
	receipt.append([Lang.t("Afareet × 30", "العفاريت × 30"), str(combat.kills * 30)])
	if combat.boss_kills:
		receipt.append([Lang.t("Great Afreet × 1500", "العفريت الكبير × 1500"), str(combat.boss_kills * 1500)])
	receipt.append([Lang.t("Off the roof × 20", "وقّعتهم من السطح × 20"), str(combat.offroof * 20)])
	if run.chests:
		receipt.append([Lang.t("Chests × 40", "الصناديق × 40"), str(run.chests * 40)])
	if combat.elites:
		receipt.append([Lang.t("Elites × 150", "المعلّمين × 150"), str(combat.elites * 150)])
	if combat.nadaha_kills:
		receipt.append([Lang.t("En-Nadaha × 1500", "النداهة × 1500"), str(combat.nadaha_kills * 1500)])
	if run.get("sides", 0):
		receipt.append([Lang.t("Side orders × 300", "الأوردرات الجانبية × 300"), str(int(run.sides) * 300)])
	if run.get("tags", 0):
		receipt.append([Lang.t("Graffiti tags × 100", "الجرافيتي × 100"), str(int(run.tags) * 100)])
	if run.get("arenas", 0):   # round 28: the newer feats on the receipt too
		receipt.append([Lang.t("Rooftop arenas × 250", "حلبات السطح × 250"), str(int(run.arenas) * 250)])
	var masteries: int = run.get("trial_masteries", []).size()
	if masteries > 0:
		receipt.append([Lang.t("Trial masteries × %d" % DistrictTrials.MASTERY_SCORE, "تحدّيات أتقنتها × %d" % DistrictTrials.MASTERY_SCORE), str(masteries * DistrictTrials.MASTERY_SCORE)])
	if run.get("late_shift_wins", 0):
		receipt.append([Lang.t("Blackout shifts × 500", "ورديات من غير كهربا × ٥٠٠"), str(int(run.late_shift_wins) * 500)])
	if run.get("express", 0):
		receipt.append([Lang.t("Express chests × 100", "صناديق الإكسبريس × 100"), str(int(run.express) * 100)])
	if combat.best_streak >= 3:
		receipt.append([Lang.t("Best kill streak", "أطول سلسلة"), "×%d" % combat.best_streak])
	if combat.mid_kills:
		receipt.append([Lang.t("El-Ghaffir × 400", "الغفير × 400"), str(combat.mid_kills * 400)])
	receipt.append([Lang.t("Dog boops × 25", "دلّعت الكلاب × 25"), str(combat.boops * 25)])
	if loop:
		receipt.append([Lang.t("Night bonus", "بونص الليلة"), str(loop * 1000)])
	if run.get("heat", []).size():
		receipt.append([Lang.t("Teta's challenges ×%.1f", "تحديات تيتا ×%.1f") % heat_mul(run.heat), "+" + str(sc - base_score())])
	receipt.append([])
	receipt.append([Lang.t("TOTAL", "الإجمالي"), str(sc)])
	var names := []
	var night_length: int = completed + int(current_pending) if policy_mode else run.route.size()
	var log_count: int = night_length if policy_mode else maxi(1, run.delivered + (0 if won else 1))
	for i in run.route.slice(0, log_count):
		if i >= 0:
			names.append("Last Call" if i == 3 and run.get("final_signal", false) else data.districts[i].name)
	var t := Time.get_datetime_dict_from_system()
	var history := {date = "%04d-%02d-%02d %02d:%02d" % [t.year, t.month, t.day, t.hour, t.minute], seed = run.seed, daily = 1 if run.daily else 0,
		night = loop + 1, route = " > ".join(names), delivered = run.delivered, kills = combat.kills, banked = run.banked, coins = nour.coins,
		score = sc, heat = run.get("heat", []).size(), sides = int(run.get("sides", 0)), time = roundi(run.time), rooms = run.rooms, chests = run.chests, secrets = run.secrets, elites = combat.elites,
		result = "won" if won else (run.cause if run.cause != "" else "quit"), diedIn = "" if won else room.lv.D.name}
	if policy_mode:
		history.route_policy_version = int(run.route_policy.v)
		history.night_length = night_length
		history.delivered = completed
	Save.log_run(history)
	Save.meta.boops = int(Save.meta.get("boops", 0)) + combat.boops
	_bank_beasts()
	_check_totals(won)
	menus.show_over({won = won, cause = run.cause, lost = run.lost, score = sc, delivered = completed if policy_mode else run.delivered, route_len = night_length, policy_route = policy_mode,
		kills = combat.kills, banked = run.banked, best = maxi(best, sc), is_best = is_best, daily = run.daily, receipt = receipt,
		radio = [] if won else STORY.death.pick_random(),
		pages = run.new_pages.map(func(id):
			var pg: Dictionary = PAGES.filter(func(q): return q.id == id)[0]
			return Lang.t(pg.n, pg.nA))})

# ---------------------------------------------------------------- achievements (Godot only; the table is Save.ACH)

func _ach(id: String) -> void:
	if practice:
		return
	if not Save.award(id):
		return
	var a: Dictionary = Save.ACH.filter(func(q): return q.id == id)[0]
	Audio.sfx("pick", 0.9)
	hud.toast(a.n[0], a.n[1])

## the ones that count over all your runs (checked when a run ends, after it is logged)
func _check_totals(won: bool) -> void:
	if won: _ach("night_one")
	if combat.boss_kills > 0: _ach("boss")
	if loop >= 2: _ach("night3")
	if run.rooms >= 40: _ach("rooms40")
	if run.secrets > 0: _ach("secret")
	if Save.total("kills") >= 100: _ach("afareet100")
	if Save.total("kills") >= 500: _ach("afareet500")
	if Save.total("elites") >= 10: _ach("elites10")
	if Save.total("chests") >= 25: _ach("chests25")
	if int(Save.meta.get("boops", 0)) >= 10: _ach("boops10")
	var beasts: Dictionary = Save.meta.get("beasts", {})
	if int(beasts.get("spark", 0)) >= 20: _ach("sparks20")
	if int(beasts.get("wraith", 0)) >= 15: _ach("laundry15")
	if int(beasts.get("dish", 0)) >= 10: _ach("dish10")
	if int(beasts.get("rigl", 0)) >= 5: _ach("bogeyman")
	if int(beasts.get("tower", 0)) >= 10: _ach("coop10")
	if int(Save.meta.get("burnKills", 0)) >= 30: _ach("kettle30")
	if won and run.daily: _ach("twist")
	if won and run.get("heat", []).size() >= 3: _ach("teta3")

## adds this run's afareet (by type), the ones seen and the burning kills to the totals the afareet guide shows
func _bank_beasts() -> void:
	var beasts: Dictionary = Save.meta.get("beasts", {})
	for k in combat.kinds:
		beasts[k] = int(beasts.get(k, 0)) + int(combat.kinds[k])
	Save.meta.beasts = beasts
	var met: Dictionary = Save.meta.get("met", {})
	for k in combat.seen:
		met[k] = true
	Save.meta.met = met
	Save.meta.burnKills = int(Save.meta.get("burnKills", 0)) + combat.burn_kills
	combat.kinds = {}; combat.seen = {}; combat.burn_kills = 0

## every half second: the afareet near Sotouhy count as met (the guide shows ??? until then)
var _seen_t := 0.0
func _look_around(dt: float) -> void:
	_seen_t -= dt
	if _seen_t > 0:
		return
	_seen_t = 0.5
	for e in combat.lv.get("enemies", []):
		if not e.get("dead", false) and not combat.seen.has(e.type) and absf(e.x - nour.x) < 500 and absf(e.y - nour.y) < 320:
			combat.seen[e.type] = true

## after a workshop buy (menus.gd calls it)
func check_workshop() -> void:
	var n := 0
	for k in Save.meta.lv:
		n += int(Save.meta.lv[k])
	if n >= 10: _ach("workshop10")

# ---------------------------------------------------------------- buttons

## Android's back button (or gesture) acts like the pause key instead of closing the game
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		var ev := InputEventAction.new()
		ev.action = "pause"
		ev.pressed = true
		Input.parse_input_event(ev)

## A button used by the map or an interaction must be released before it
## can also trigger its gameplay action. Godot still updates Input for handled events.
func _gameplay_action_ready(action: String) -> bool:
	if not _ui_actions_held.has(action):
		return true
	if Input.is_action_pressed(action) or Input.is_action_just_pressed(action) or Input.is_action_just_released(action):
		return false
	_ui_actions_held.erase(action)
	return true

func _unhandled_input(e: InputEvent) -> void:
	if state != "play":
		return
	if e.is_action_pressed("pause") and not map_open:
		hud.pad.reset_movement()
		state = "paused"
		get_tree().paused = true
		menus.show_pause()
		get_viewport().set_input_as_handled()
		return
	if map_open:
		if e.is_action_pressed("map") or e.is_action_pressed("ui_cancel") or e.is_action_pressed("dash"):
			if e.is_action_pressed("dash"):
				_ui_actions_held["dash"] = true
			_close_map()
		elif hud.map_full.travel and e.is_action_pressed("move_left"):
			_move_sel(-1)
		elif hud.map_full.travel and e.is_action_pressed("move_right"):
			_move_sel(1)
		elif hud.map_full.travel and e.is_action_pressed("jump"):
			_ui_actions_held["jump"] = true
			_travel()
		elif not hud.map_full.travel:
			var mv := Vector2i(int(e.is_action_pressed("move_right")) - int(e.is_action_pressed("move_left")), int(e.is_action_pressed("move_down")) - int(e.is_action_pressed("move_up")))
			if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode in [KEY_UP, KEY_W]:
				mv.y = -1   # ↑ and W are jump keys, but on the map they move the cursor up (Space, Z, J or X set the waypoint)
			if mv != Vector2i.ZERO:
				if hud.map_full.move_cur(mv.x, mv.y):
					Audio.sfx("blip", 0.6)
			elif e.is_action_pressed("jump") or e.is_action_pressed("attack"):
				for action in ["jump", "attack"]:
					if e.is_action_pressed(action):
						_ui_actions_held[action] = true
				var on: bool = hud.map_full.set_wp(hud.map_full.cur)
				Audio.sfx("pick" if on else "blip")
				_close_map()
				if on:
					hud.say("Waypoint set. Follow the arrow.", "العلامة اتحطّت. امشي ورا السهم.", 2.5)
				else:
					hud.say("Waypoint cleared", "العلامة اتشالت", 2.0)
			elif e.is_action_pressed("weapon_alt"):
				_ui_actions_held["weapon_alt"] = true
				hud.map_full.wp = -1
				_close_map()
				hud.say("Waypoint cleared", "العلامة اتشالت", 2.0)
		return
	if dispatch_step >= 0 and e.is_action_pressed("move_down", false) and _dispatch_talk():
		_ui_actions_held["move_down"] = true
		get_viewport().set_input_as_handled()
		return
	if practice and e.is_action_pressed("map"):
		return
	if e.is_action_pressed("map"):
		_open_map(false)
	elif e.is_action_pressed("move_down", false) and (_try_tower_relay() or _try_delivery_door()):
		_ui_actions_held["move_down"] = true
		get_viewport().set_input_as_handled()
	elif e.is_action_pressed("move_down", false) and _arena_near():
		_ui_actions_held["move_down"] = true
		start_arena()
	elif e.is_action_pressed("move_down", false) and _hex_near():
		_ui_actions_held["move_down"] = true
		open_hex()
	elif e.is_action_pressed("move_down", false) and _can_travel():
		_ui_actions_held["move_down"] = true
		_open_map(true)
	elif e.is_action_pressed("toggle_lang"):
		Lang.toggle()
	elif e.is_action_pressed("radio"):
		var st: String = Audio.next_station()
		Audio.sfx("blip")
		var nm: Array = Audio.STATION_NAME[st]
		var dj: Array = Audio.DJ[st]
		hud.say("Teta's radio · %s: %s" % [nm[0], dj[0]], "راديو تيتا · %s: %s" % [nm[1], dj[1]], 4.0)
	elif not OS.is_debug_build():
		return   # the testing shortcuts below work only from the editor (F5), never in exported builds
	elif e.is_action_pressed("new_night"):
		start_run(false)   # testing shortcut: a fresh run on a new seed
	elif e.is_action_pressed("respawn"):
		nour.place(room.spawn_point())
	elif e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_B and room.lv.get("boss_pending", false):
		combat.spawn_boss()   # testing shortcut: B wakes the Giza boss right away
	elif e is InputEventKey and e.pressed and not e.echo and e.physical_keycode >= KEY_1 and e.physical_keycode <= KEY_7:
		if _policy_active():
			return  # jumping districts would invalidate the frozen route prefix
		di = e.physical_keycode - KEY_1   # testing shortcut: 1–7 jump straight to a district
		run.stage = 0 if di == 0 else (2 if di == 3 else 1)
		if di != 0:
			run.route[1] = di if di != 3 else 1
		start_district()

func _can_travel() -> bool:
	if not nour.ground:
		return false
	for k in room.lv.kiosks:
		if k.get("here", false) and k.on:
			return true
	return false

func _open_map(travel: bool) -> void:
	map_open = true
	hud.pad.reset_movement()
	hud.open_map(travel)

func _close_map() -> void:
	map_open = false
	hud.close_map()

func _move_sel(d: int) -> void:
	var ks: Array = hud.map_full.kiosk_list()
	if ks.size() > 0:
		hud.map_full.sel = posmod(hud.map_full.sel + d, ks.size())

func _travel() -> void:
	var ks: Array = hud.map_full.kiosk_list()
	_close_map()
	if ks.is_empty():
		return
	var k: Dictionary = ks[hud.map_full.sel]
	if k.get("here", false):
		return
	nour.place(Vector2(k.x + 20, k.y + k.h - nour.H))
	nour.inv = 0.6
	Audio.sfx("dash")
	cam_tl = _cam_target()
	Controls.rumble(0.3, 0.3, 120)

# ---------------------------------------------------------------- camera

func _process(dt: float) -> void:
	if state == "startup":
		return
	var zt := 1.16 if state == "deliver" else 1.3 if state == "dying" else 1.04 if (state == "play" and nour.dash_t > 0) else 1.0
	zoom = lerpf(zoom, zt, minf(1.0, dt * (1.2 if hud.cine.intro_t > 0 else 2.5)))
	_apply_cam()
	var tl := cam.position - Vector2(VIEW_W, VIEW_H) * 0.5
	_rim()
	if state not in ["play", "deliver", "dying"]:
		Audio.set_room("roof")   # menus, the kiosk and the receipt are never muffled
	backdrop.light = Save.settings.get("light", false)
	lights.light_gfx = backdrop.light
	backdrop.follow(tl, dt, room.maze and tl.y + VIEW_H * 0.5 > 540.0)
	lights.update(tl, dt)
	if _shot != "":
		_shot_frames += 1
		if _dish_for_shot != "" and _shot_frames == _shot_at - 40:   # Sotouhy a little way from a satellite dish afreet
			for e in room.lv.enemies:
				if e.type == "dish":
					e.face = -1
					nour.place(Vector2(e.x - 190, e.y + e.h - nour.H - 1))
					nour.face = 1
					e.cd = 99.0
					cam_tl = _cam_target(); _apply_cam()
					_dish_e = e
					break
		if _rigl_for_shot != "" and _shot_frames == _shot_at - 40:   # an Abu Rigl a little way in front of Sotouhy
			var fy: float = nour.y + nour.H
			_rigl_e = {type = "rigl", x = nour.x + 150, y = fy - 60, w = 26, h = 60, hp = 60.0, max = 60.0, vx = 0.0, vy = 0.0, face = -1, state = "chase", t = 0.0,
				cd = 99.0, min_x = nour.x - 200, max_x = nour.x + 400, flash = 0.0, kb_t = 0.0, anim = 0.0, dead = false, ground = true}
			room.lv.enemies.append(_rigl_e)
			nour.face = 1
		if _rigl_e != null and _shot_frames == _shot_at - 2:
			_rigl_e.state = "wind" if _rigl_for_shot == "wind" else ("rec" if _rigl_for_shot == "rec" else "leap"); _rigl_e.t = 0.2
			if _rigl_for_shot == "leap":
				_rigl_e.y -= 70; _rigl_e.ground = false; _rigl_e.vy = -100.0
		if _qulla_for_shot and _shot_frames == _shot_at - 60:
			var qy: float = nour.y + nour.H
			nour.face = 1
			room.lv.enemies.append({type = "smoke", x = nour.x + 205, y = qy - 40, w = 24, h = 40, hp = 99.0, max = 99.0, vx = 0.0, vy = 0.0, face = -1, state = "chase", t = 0.0,
				cd = 9.0, min_x = nour.x, max_x = nour.x + 600, flash = 0.0, kb_t = 0.0, anim = 0.0, dead = false, ground = true})
		if _qulla_for_shot and _shot_frames == _shot_at - 50:
			nour.sec = "qulla"; nour.sec_cd = 0.0
			combat.on_secondary()
		if (_tower_for_shot or _flock_for_shot) and _shot_frames == _shot_at - 60:
			var fy: float = nour.y + nour.H
			nour.face = 1
			if _tower_for_shot:
				room.lv.enemies.append({type = "tower", x = nour.x + 230, y = fy - 56, w = 34, h = 56, hp = 50.0, max = 50.0, vx = 0.0, vy = 0.0, face = -1, state = "idle", t = 0.0,
					cd = 0.0, min_x = nour.x, max_x = nour.x + 600, flash = 0.0, kb_t = 0.0, anim = 0.0, dead = false, ground = true})
			if _flock_for_shot:
				for k in 3:
					room.lv.enemies.append({type = "smoke", x = nour.x + 140 + k * 90, y = fy - 40, w = 24, h = 40, hp = 99.0, max = 99.0, vx = 0.0, vy = 0.0, face = -1, state = "chase", t = 0.0,
						cd = 9.0, min_x = nour.x, max_x = nour.x + 600, flash = 0.0, kb_t = 0.0, anim = 0.0, dead = false, ground = true})
		if _tuk_for_shot != "" and _shot_frames >= _shot_at - 40 and nour.ground and not combat.lv.enemies.any(func(e): return e.type == "tuktuk"):   # round 28: a phantom tuk-tuk winding up or charging
			var fy28: float = nour.y + nour.H
			combat.lv.enemies.append({type = "tuktuk", x = nour.x + 200, y = fy28 - 36, w = 46, h = 36, hp = 60.0, max = 60.0, vx = 0.0, vy = 0.0, face = -1, state = _tuk_for_shot, t = 0.0,
				cd = 9.0, min_x = nour.x - 100, max_x = nour.x + 220, flash = 0.0, kb_t = 0.0, anim = 0.0, dead = false, ground = true})
		if _props_for_shot and _shot_frames >= _shot_at - 30 and nour.ground and not room.lv.get("props", []).any(func(o): return o.get("shot", false)):   # round 30: a prop right ahead
			var kind30: String = PROP_OF.get(data.districts[di].get("flavor", ""), "vent")
			var fy30: float = nour.y + nour.H
			var w30: float = {vent = 26.0, pool = 96.0, hay = 44.0}[kind30]
			room.lv.props = [{kind = kind30, x = nour.x + 190, y = fy30, w = w30, t = combat.VENT_CYCLE - combat.VENT_ON + 0.2, on = kind30 == "vent", used = false, wob = 0.6, shot = true}]
		if _doors_for_shot and _shot_frames >= _shot_at - 20 and nour.ground and room.lv.exits.size() >= 2 and not room.lv.exits[0].get("shot", false):   # round 29: Downtown's two doors with their district signs
			var fy29: float = nour.y + nour.H
			for k in 2:
				room.lv.exits[k].x = nour.x + 140 + k * 220; room.lv.exits[k].y = fy29 - 70; room.lv.exits[k].shot = true
		if _gas_for_shot and _shot_frames >= _shot_at - 60 and nour.ground and room.lv.get("gas", []).filter(func(g): return g.get("shot", false)).is_empty():   # round 27: three afareet by a gas cylinder, and Sotouhy hitting it
			var fy27: float = nour.y + nour.H
			room.lv.gas = [{x = nour.x + 60, y = fy27, st = "idle", t = 0.0, fuse = 1.1, shot = true}]
			for k in 3:
				combat.lv.enemies.append({type = "smoke", x = nour.x + 90 + k * 30, y = fy27 - 40, w = 24, h = 40, hp = 99.0, max = 99.0, vx = 0.0, vy = 0.0, face = -1, state = "chase", t = 0.0,
					cd = 9.0, min_x = nour.x, max_x = nour.x + 600, flash = 0.0, kb_t = 0.0, anim = 0.0, dead = false, ground = true})
			combat.ignite(room.lv.gas[0], 0.7)
		if _arena_for_shot and _shot_frames >= _shot_at - 50 and nour.ground and room.lv.get("arena", {}).get("st", "") != "fight":   # round 26: a rooftop arena right here, the first wave stepping out of its portals
			var fy26: float = nour.y + nour.H
			var scene_arena: Dictionary = room.lv.get("arena", {})
			if scene_arena.has("trial"):
				nour.place(Vector2(scene_arena.x - nour.W / 2.0, scene_arena.y - nour.H))
				cam_tl = _cam_target(); _apply_cam()
			else:
				room.lv.arena = {x = nour.x + 10, y = fy26, st = "idle", wave = 0, t = 0.0, l = nour.x - 160.0, r = nour.x + 180.0, msg = true}
			start_arena()
			for e in combat.lv.enemies:
				if e.get("arena", false): e.cd = 9.0
		if _cats_for_shot and _shot_frames == _shot_at - 60:   # round 25: two rooftop cats (one being petted), an express chest about to shut, running dust
			var fy25: float = nour.y + nour.H
			room.lv.cats = [{x = nour.x + 40, y = fy25, vx = 0.0, st = "sit", t = 0.0, pet = 0.5, petted = false, col = 0, face = -1, ph = 0.0},
				{x = nour.x + 300, y = fy25, vx = 0.0, st = "sit", t = 0.0, pet = 0.0, petted = false, col = 1, face = -1, ph = 1.0}]
			room.lv.chests.append({x = nour.x + 170, y = fy25 - 24, w = 32, h = 24, open = false, big = false, cell = 0, express = true, limit = 60.0, left = 9.0})
			for k in 5:
				combat.parts.append({x = nour.x + 46 + k * 3, y = fy25 - 18 - k * 6, vx = 0.0, vy = -10.0, g = 0.0, life = 1.0, max = 1.0, col = Color("ff7fa8"), s = 3.0, heart = true})
		if _mark_for_shot != "" and _shot_frames == _shot_at - 60:   # round 24: a craft-marked weapon in hand, another on the floor, then a swing
			nour.weapon = "broom"; nour.mark = _mark_for_shot
			combat.lv.items.append({kind = "w", id = "pan", mark = "lucky", x = nour.x + 120, y = nour.y + 10, gone = false, block = false})
		if _mark_for_shot != "" and _shot_frames == _shot_at - 5:
			nour.face = 1; nour.atk = null; combat.on_attack()
		if _hex_for_shot and _shot_frames == _shot_at - 60:   # round 23: a hexed parcel ahead, Sotouhy already hexed, a streak going, a spirit rising
			room.lv.hex = {x = nour.x + 160, y = nour.y + 4, open = false, msg = true}
			nour.curse = 7
			combat.streak = 6; combat.streak_t = 2.0
		if _hex_for_shot and _shot_frames == _shot_at - 10:
			var ek := {type = "smoke", x = nour.x + 70, y = nour.y - 6, w = 24, h = 40, dead = false}
			combat._soul(ek)
		if _tags_for_shot and _shot_frames == _shot_at - 60:   # round 22: a sprayed tag and a blank one, the sky busy, then an air dash
			room.lv.tags = [{x = nour.x + 150, y = nour.y - 40, done = true, t = 3.0, w = 0, c = 0, seed = 7}, {x = nour.x + 380, y = nour.y - 40, done = false, t = 0.0, w = 1, c = 1, seed = 9}]
			if true:
				backdrop.sky_life.append({kind = "flock", x = 300.0, y = 110.0, v = 60.0, b = [Vector3(0, 0, 0), Vector3(-30, 10, 1), Vector3(24, -8, 2), Vector3(-12, -16, 3), Vector3(40, 14, 4), Vector3(-44, -4, 5), Vector3(10, 18, 6)], t = 0.0})
				backdrop.sky_life.append({kind = "star", x = 760.0, y = 40.0, v = 420.0, life = 3.0, t = 0.3})
				backdrop.sky_life.append({kind = "plane", x = 560.0, y = 50.0, v = 18.0, t = 0.0})
		if _tags_for_shot and _shot_frames == _shot_at - 26:
			nour.face = 1; nour.inp.right = true; nour.on_jump()
		if _tags_for_shot and _shot_frames == _shot_at - 16:
			nour.on_dash()
		if _flock_for_shot and _shot_frames == _shot_at - 14:
			nour.skill = "flock"; nour.skill_cd = 0.0; nour.mana = nour.mana_max
			combat.on_skill()
		if _ball_for_shot and _shot_frames == _shot_at - 12:   # kick the football just before the shot
			nour.sec = "ball"; nour.sec_cd = 0.0; nour.face = 1
			combat.on_secondary()
		if _take_for_shot and _shot_frames == _shot_at - 30:   # photo mode saves a photo (checks the saving works)
			photo.take()
		if _goal_for_shot and _shot_frames == _shot_at - 80:
			combat.goal()
		if _dish_e != null and _shot_frames == _shot_at - 3:
			_dish_e.state = "wind" if _dish_for_shot == "wind" else "beam"; _dish_e.t = 0.0; _dish_e.beam_len = combat._beam_len(_dish_e)
			if _dish_for_shot == "beam":   # Sotouhy jumping over it
				nour.y -= 70; nour.vy = -200.0; nour.ground = false
		if _fight_for_shot and _shot_frames == _shot_at - 9:
			Input.action_press("attack")
		elif _fight_for_shot and _shot_frames == _shot_at - 8:
			Input.action_release("attack")
		if _shot_frames == _shot_at:
			if _no_hud_for_shot:
				hud.visible = false
				await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(_shot)
			get_tree().quit()

## rim light on Sotouhy and the afareet from the district's sun or moon (lit() on the web; shaders/rim.gdshader)
var _rim_mat: ShaderMaterial
func _rim() -> void:
	if _rim_mat == null:
		_rim_mat = ShaderMaterial.new()
		_rim_mat.shader = load("res://shaders/rim.gdshader")
		if nour.sprite:
			nour.sprite.material = _rim_mat
		combat.material = _rim_mat
	var D: Dictionary = data.districts[di] if di < data.districts.size() else {}
	var lit: bool = state in ["play", "deliver", "dying"] and not Save.settings.get("light", false) and D.has("rim")
	_rim_mat.set_shader_parameter("str", 1.0 if lit else 0.0)
	if lit:
		var p: PackedStringArray = str(D.rim).split(",")
		_rim_mat.set_shader_parameter("rim_col", Color(float(p[0]) / 255.0, float(p[1]) / 255.0, float(p[2]) / 255.0))
		var orb_x: float = float(D.get("orb", {}).get("x", 0.5)) * 960.0
		_rim_mat.set_shader_parameter("dir", 1.0 if orb_x > hud.cine.nour_screen().x else -1.0)

func _cam_target() -> Vector2:
	var look: float = nour.face * 70 + nour.vx * 0.15
	return Vector2(_clamp_x(nour.x - VIEW_W * 0.38 + look), _clamp_y(nour.y - VIEW_H * 0.58))

func _clamp_x(v: float) -> float:
	return clampf(v, room.bounds.x0, maxf(room.bounds.x0, room.bounds.x1 - VIEW_W))

func _clamp_y(v: float) -> float:
	return clampf(v, room.bounds.y0, room.bounds.y1 - VIEW_H)

func _apply_cam() -> void:
	var s := Vector2.ZERO
	var sh := shake * Save.shake_mul()
	if sh > 0:
		s = Vector2(randf_range(-sh, sh), randf_range(-sh, sh))   # cosmetic, so randf is fine
	# Camera2D looks at its centre; snap to 2 world px (one screen pixel), like SN() on the web
	var c := cam_tl + Vector2(VIEW_W, VIEW_H) * 0.5 + s
	cam.position = (c / 2.0).round() * 2.0
	cam.zoom = Vector2(world_viewport.size) / Vector2(VIEW_W, VIEW_H) * zoom

# ---------------------------------------------------------------- screenshots for AIs and CI
## `godot -- --shot=out.png [--district=2] [--seed=7] [--lang=ar] [--run] [--map] [--boss] [--room=in|under] [--touch] [--fight] [--mid] [--event=power|wedding] [--lowhp] [--kettle] [--cb] [--nocard] [--nohud] [--wp] [--frames=90]` saves a
## screenshot after --frames rendered frames (about 1.5 s) and quits. --boss starts in Giza next to the Great Afreet (needs a display; on Linux servers use xvfb-run). --run holds right.
var _shot := ""
var _shot_frames := 0
var _mid_for_shot := false
var _event_for_shot := ""
var _lowhp_for_shot := false
var _kettle_for_shot := false
var _fanous_for_shot := false
var _tower_for_shot := false
var _flock_for_shot := false
var _tags_for_shot := false
var _hex_for_shot := false
var _mark_for_shot := ""
var _cats_for_shot := false
var _arena_for_shot := false
var _gas_for_shot := false
var _tuk_for_shot := ""
var _doors_for_shot := false
var _props_for_shot := false
var _qulla_for_shot := false
var _rigl_for_shot := ""
var _rigl_e = null
var _cb_for_shot := false
var _auto_run := false

func _parse_args() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			_shot = a.substr(7)
		elif a.begins_with("--district="):
			di = clampi(int(a.substr(11)), 0, data.districts.size() - 1)
		elif a.begins_with("--seed="):
			seed_value = int(a.substr(7))
		elif a == "--lang=ar" and not Lang.is_ar():
			Lang.toggle()
		elif a == "--lang=en" and Lang.is_ar():
			Lang.toggle()
		elif a == "--run":
			_auto_run = true
		elif a == "--map":
			_show_map_for_shot = true
		elif a == "--boss":
			_boss_for_shot = true
			di = 3
		elif a == "--nadaha":   # Giza on night 2, next to En-Nadaha
			_boss_for_shot = true
			_nadaha_for_shot = true
			di = 3
		elif a.begins_with("--menu="):
			_menu_for_shot = a.substr(7)
		elif a == "--touch":   # show the on-screen buttons even without a touch screen
			hud.pad.force = true
			hud._refresh()
		elif a.begins_with("--room="):
			_room_for_shot = a.substr(7)
		elif a.begins_with("--event="):   # force tonight's event: power or wedding
			_event_for_shot = a.substr(8)
		elif a == "--kettle":
			_kettle_for_shot = true
		elif a == "--tower":   # a haunted pigeon tower in front of Sotouhy, its pigeons diving
			_tower_for_shot = true
		elif a == "--qulla":   # throw the clay pot at a smoke afreet just before the shot
			_qulla_for_shot = true
		elif a.begins_with("--tuktuk="):   # round 28: a phantom tuk-tuk in state wind|charge|rec
			_tuk_for_shot = a.substr(9)
		elif a == "--props":   # round 30: this district's prop (vent, pool or haystack) right ahead, in use
			_props_for_shot = true
		elif a == "--doors":   # round 29: Downtown's two delivery doors with the signs naming where they go
			_doors_for_shot = true
		elif a == "--gas":   # round 27: a gas cylinder blowing up next to three afareet
			_gas_for_shot = true
		elif a == "--arena":   # round 26: a rooftop arena with its first wave coming out
			_arena_for_shot = true
		elif a == "--cats":   # round 25: rooftop cats, an express chest about to shut
			_cats_for_shot = true
		elif a.begins_with("--mark="):   # round 24: hold a weapon with this craft mark (hot|sharp|heavy|lucky|thirsty) and swing it
			_mark_for_shot = a.substr(7)
		elif a == "--hex":   # round 23: the hexed parcel, the hex aura and HUD, a kill streak and a spirit column
			_hex_for_shot = true
		elif a == "--tags":   # round 22: graffiti walls, a busy sky and an air dash with afterimages
			_tags_for_shot = true
		elif a == "--flock":   # cast Teta's flock just before the shot
			_flock_for_shot = true
		elif a == "--fanous":
			_fanous_for_shot = true
		elif a.begins_with("--rigl="):   # Abu Rigl Maslukha in front of Sotouhy: wind (crouch), leap or rec
			_rigl_for_shot = a.substr(7)
		elif a == "--cb":   # colour-blind friendly colours (not saved)
			_cb_for_shot = true
		elif a == "--lowhp":   # low life (shows the heartbeat edge) and the FPS counter
			_lowhp_for_shot = true
		elif a == "--mid":   # district 2 next to El-Ghaffir, the mid-boss
			_mid_for_shot = true
			di = 1
		elif a == "--fight":
			_fight_for_shot = true
		elif a == "--ball":   # the football in the throwable slot, kicked just before the shot
			_ball_for_shot = true
		elif a == "--take":   # with --menu=photo: take a photo before the screenshot
			_take_for_shot = true
		elif a == "--goal":   # match night, a goal just before the shot (fireworks, frozen afareet)
			_goal_for_shot = true
			_event_for_shot = "match"
		elif a.begins_with("--dish="):   # next to a satellite dish afreet: --dish=wind (aiming) or --dish=beam
			_dish_for_shot = a.substr(7)
		elif a == "--nohud":   # only the world (for the itch.io cover)
			_no_hud_for_shot = true
		elif a == "--wp":   # a waypoint on the delivery door (shows the guide arrow)
			_wp_for_shot = true
		elif a == "--nocard":   # no district card, iris or radio call in the shot
			_no_card_for_shot = true
		elif a.begins_with("--frames="):
			_shot_at = int(a.substr(9))

var _show_map_for_shot := false
var _fight_for_shot := false
var _dish_for_shot := ""
var _goal_for_shot := false
var _take_for_shot := false
var _ball_for_shot := false
var _nadaha_for_shot := false
var _dish_e = null
var _no_card_for_shot := false
var _no_hud_for_shot := false
var _wp_for_shot := false
var _boss_for_shot := false
var _menu_for_shot := ""
var _room_for_shot := ""   # --room=in|under|roof: start in the first room of that kind
var _shot_at := 90
