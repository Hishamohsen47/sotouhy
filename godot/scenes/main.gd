extends Node
## Phase 2: Nour explores the real seeded district mazes, built by scripts/maze.gd exactly like the web.
## Route: Downtown → (exit door picks) Islamic Cairo or Zamalek → Giza → the next, harder night.
## There are no enemies or kiosk perks yet (Phases 3 and 4), so a "delivery" just takes you on.
##
## The world is drawn into a 480×270 SubViewport and scaled ×2 (chunky pixels, like the web's low-res
## buffer); the HUD sits on a CanvasLayer at full 960×540 so text, and Arabic above all, stays sharp.

const MazeGen = preload("res://scripts/maze.gd")
const VIEW_W := 960.0
const VIEW_H := 540.0

@onready var room: Node2D = $WorldView/Viewport/Room
@onready var nour: Node2D = $WorldView/Viewport/Nour
@onready var cam: Camera2D = $WorldView/Viewport/Camera
@onready var hud: CanvasLayer = $HUD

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

func _ready() -> void:
	data = {rooms = _load_json("res://data/rooms.json"), districts = _load_json("res://data/districts.json"), sizes = _load_json("res://data/maze_sizes.json")}
	room_names = _load_json("res://data/room_names.json")
	nour.room = room
	nour.fell.connect(func(_d): shake = 8.0)
	nour.hurt.connect(func(_d, _c): shake = 12.0)
	nour.landed.connect(func(hard): if hard: shake = maxf(shake, 3.0))
	hud.setup(room, nour)
	randomize()
	seed_value = randi_range(1, 999999)
	_parse_args()
	start_district()
	if _show_map_for_shot:
		room.lv.maze.seen.fill(1)   # reveal every room so the screenshot shows the whole maze
		_open_map(false)

func _load_json(path: String):
	return JSON.parse_string(FileAccess.get_file_as_string(path))

func start_district() -> void:
	has_key = false
	map_open = false
	room.load_level(MazeGen.new().generate(di, loop, seed_value, data))
	nour.place(room.spawn_point())
	cam_tl = _cam_target(); _apply_cam()
	var D: Dictionary = data.districts[di]
	hud.district_card(D, loop, seed_value)
	hud.close_map()

func room_label(i: int) -> Array:
	var c: Dictionary = room.cells[i]
	return room_names.get(c.tpl, [c.tpl, c.tpl])

# ---------------------------------------------------------------- the tick

func _physics_process(dt: float) -> void:
	if map_open or delivering > 0:
		if delivering > 0:
			delivering -= dt
			if delivering <= 0:
				_advance()
		return
	nour.inp.left = Input.is_action_pressed("move_left")
	nour.inp.right = Input.is_action_pressed("move_right") or _auto_run
	nour.inp.down = Input.is_action_pressed("move_down")
	nour.inp.jump = Input.is_action_pressed("jump")
	if Input.is_action_just_pressed("jump"):
		nour.on_jump()
	if Input.is_action_just_released("jump"):
		nour.on_jump_up()
	if Input.is_action_just_pressed("dash"):
		nour.on_dash()
	nour.step(dt)
	_upd_maze()
	# camera: same lead and easing as the web (look ahead where Nour faces)
	var t := _cam_target()
	cam_tl.x = _clamp_x(lerpf(cam_tl.x, t.x, dt * 4))
	cam_tl.y = _clamp_y(lerpf(cam_tl.y, t.y, dt * 3))
	shake = maxf(0.0, shake - dt * 30)

## updMaze on the web: rooms seen, the key, locks, chests, kiosks, and the exit doors
func _upd_maze() -> void:
	var lv: Dictionary = room.lv
	var m: Dictionary = lv.maze
	var ci: int = room.cell_of(nour.x + 10, nour.y + 17)
	if not m.seen[ci]:
		m.seen[ci] = 1
	var key = lv.key
	if key and not key.got and Vector2(nour.x + 10 - key.x, nour.y + 17 - key.y).length() < 28:
		key.got = true
		has_key = true
		room.refresh()
		Controls.rumble(0.3, 0.5, 160)
		hud.say("Teta's roof key! It opens a locked shutter somewhere in this district.", "مفتاح سطوح تيتا! بيفتح باب صاج مقفول في حتة هنا.", 4.0)
	for lk in lv.locks:
		if lk.get("open", false):
			continue
		var near: bool = nour.x + nour.W > lk.x - 26 and nour.x < lk.x + lk.w + 26 and nour.y + nour.H > lk.y - 40 and nour.y < lk.y + lk.h + 40
		if not near:
			continue
		if has_key:
			lk.open = true
			lv.solids.erase(lk)
			room.refresh_all()
			shake = 5.0
			Controls.rumble(0.4, 0.6, 200)
			hud.say("Unlocked", "اتفتح", 2.0)
		elif not lk.get("msg", false):
			lk.msg = true
			hud.say("Locked. The key is somewhere in this district.", "مقفول. المفتاح في حتة هنا في المنطقة.", 3.0)
	for c in lv.chests:
		if not c.open and nour._overlap(c):
			c.open = true
			var n := 24 if c.big else randi_range(5, 10)   # after generation, so not seeded (same as the web)
			nour.coins += n
			room.refresh()
			shake = 4.0
			Controls.rumble(0.3, 0.4, 140)
			if c.big:
				hud.say("Teta's trunk: something she saved for you.", "صندوق تيتا: حاجة كانت شايلاهالك.", 3.0)
			else:
				hud.say("+%d coins" % n, "+%d فلوس" % n, 1.5)
	for k in lv.kiosks:
		var on: bool = nour._overlap(k)
		if on and not k.on:
			k.on = true
			room.refresh()
			hud.say("Kiosk found. Stand at any kiosk and press ↓ to travel.", "لقيت كشك. اقف عند أي كشك ودوس ↓ عشان تتنقّل.", 4.0)
		k.here = on
	for ex in lv.exits:
		if nour._overlap(ex.zone):
			_deliver(ex)
			return

func _deliver(ex: Dictionary) -> void:
	delivering = 1.4
	shake = 3.0
	hud.say("Delivered!", "اتسلّم!", 1.4)
	if di == 0:
		_next_di = int(ex.to)
	elif di == 3:
		_next_di = -1
	else:
		_next_di = 3

var _next_di := 0

func _advance() -> void:
	if _next_di < 0:
		loop += 1
		di = 0
		hud.say("The night is done. Another night, harder.", "الليلة خلصت. ليلة كمان، أصعب.", 3.0)
	else:
		di = _next_di
	start_district()

# ---------------------------------------------------------------- buttons

func _unhandled_input(e: InputEvent) -> void:
	if map_open:
		if e.is_action_pressed("map") or e.is_action_pressed("ui_cancel") or e.is_action_pressed("dash"):
			_close_map()
		elif hud.map_full.travel and e.is_action_pressed("move_left"):
			_move_sel(-1)
		elif hud.map_full.travel and e.is_action_pressed("move_right"):
			_move_sel(1)
		elif hud.map_full.travel and e.is_action_pressed("jump"):
			_travel()
		return
	if e.is_action_pressed("map"):
		_open_map(false)
	elif e.is_action_pressed("move_down") and _can_travel():
		_open_map(true)
	elif e.is_action_pressed("new_night"):
		seed_value = randi_range(1, 999999); di = 0; loop = 0
		start_district()
	elif e.is_action_pressed("toggle_lang"):
		Lang.toggle()
	elif e.is_action_pressed("respawn"):
		nour.place(room.spawn_point())
	elif e is InputEventKey and e.pressed and not e.echo and e.physical_keycode >= KEY_1 and e.physical_keycode <= KEY_4:
		di = e.physical_keycode - KEY_1   # testing shortcut: 1–4 jump straight to a district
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
	cam_tl = _cam_target()
	Controls.rumble(0.3, 0.3, 120)

# ---------------------------------------------------------------- camera

func _process(_dt: float) -> void:
	_apply_cam()
	hud.update_stats(nour, room_label(room.cell_of(nour.x + 10, nour.y + 17)), has_key)
	if _shot != "":
		_shot_frames += 1
		if _shot_frames == 90:
			get_viewport().get_texture().get_image().save_png(_shot)
			get_tree().quit()

func _cam_target() -> Vector2:
	var look: float = nour.face * 70 + nour.vx * 0.15
	return Vector2(_clamp_x(nour.x - VIEW_W * 0.38 + look), _clamp_y(nour.y - VIEW_H * 0.58))

func _clamp_x(v: float) -> float:
	return clampf(v, room.bounds.x0, maxf(room.bounds.x0, room.bounds.x1 - VIEW_W))

func _clamp_y(v: float) -> float:
	return clampf(v, room.bounds.y0, room.bounds.y1 - VIEW_H)

func _apply_cam() -> void:
	var s := Vector2.ZERO
	if shake > 0:
		s = Vector2(randf_range(-shake, shake), randf_range(-shake, shake))   # cosmetic, so randf is fine
	# Camera2D looks at its centre; snap to 2 world px (one screen pixel), like SN() on the web
	var c := cam_tl + Vector2(VIEW_W, VIEW_H) * 0.5 + s
	cam.position = (c / 2.0).round() * 2.0

# ---------------------------------------------------------------- screenshots for AIs and CI
## `godot -- --shot=out.png [--district=2] [--seed=7] [--lang=ar] [--run] [--map]` saves a screenshot
## after about 1.5 s and quits (needs a display; on Linux servers use xvfb-run). --run holds right.
var _shot := ""
var _shot_frames := 0
var _auto_run := false

func _parse_args() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			_shot = a.substr(7)
		elif a.begins_with("--district="):
			di = clampi(int(a.substr(11)), 0, 3)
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

var _show_map_for_shot := false
