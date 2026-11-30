extends Node
## Phase 1 slice: Nour runs through a strip of real room templates from the web game.
## N (or RB / R1) switches strip: rooftops, interiors, underground. T (or View / Create) switches language.
## R (or Y / △) puts Nour back at the start.
##
## The world is drawn into a 480×270 SubViewport and scaled ×2 (chunky pixels, like the web's low-res
## buffer); the HUD sits on a CanvasLayer at full 960×540 so text, and Arabic above all, stays sharp.

const STRIPS := [["roof", "Rooftops", "السطوح"], ["in", "Inside the buildings", "جوّه العماير"], ["under", "Underground", "تحت الأرض"]]
const VIEW_W := 960.0
const VIEW_H := 540.0

@onready var room: Node2D = $WorldView/Viewport/Room
@onready var nour: Node2D = $WorldView/Viewport/Nour
@onready var cam: Camera2D = $WorldView/Viewport/Camera
@onready var hud: CanvasLayer = $HUD

var rooms: Array = []
var room_names: Dictionary = {}
var strip := 0
var cam_tl := Vector2.ZERO   # camera top-left, like cam.x / cam.y on the web
var shake := 0.0

func _ready() -> void:
	rooms = _load_json("res://data/rooms.json")
	room_names = _load_json("res://data/room_names.json")
	nour.room = room
	nour.fell.connect(func(_d): shake = 8.0)
	nour.hurt.connect(func(_d, _c): shake = 12.0)
	nour.landed.connect(func(hard): if hard: shake = maxf(shake, 3.0))
	build_strip()
	_parse_args()

## For AIs and CI: `godot -- --shot=out.png [--strip=1] [--lang=ar] [--run]` saves a screenshot after
## about 1.5 s and quits (needs a display; on Linux servers use xvfb-run). --run holds right.
var _shot := ""
var _shot_frames := 0
var _auto_run := false

func _parse_args() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			_shot = a.substr(7)
		elif a.begins_with("--strip="):
			strip = int(a.substr(8)) % STRIPS.size()
			build_strip()
		elif a == "--lang=ar" and not Lang.is_ar():
			Lang.toggle()
		elif a == "--run":
			_auto_run = true

func _load_json(path: String):
	var f := FileAccess.open(path, FileAccess.READ)
	return JSON.parse_string(f.get_as_text())

func build_strip() -> void:
	var kind: String = STRIPS[strip][0]
	var list := rooms.filter(func(r): return r.kind == kind)
	room.build(list)
	nour.place(room.spawn_point())
	cam_tl = _cam_target(); _apply_cam()
	hud.set_strip(STRIPS[strip][1], STRIPS[strip][2], list.size())

func room_label(id: String) -> Array:
	return room_names.get(id, [id, id])

func _physics_process(dt: float) -> void:
	# held inputs, then edge-triggered presses (the web's keydown/keyup handlers)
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
	# camera: same lead and easing as the web (look ahead where Nour faces)
	var t := _cam_target()
	cam_tl.x = _clamp_x(lerpf(cam_tl.x, t.x, dt * 4))
	cam_tl.y = _clamp_y(lerpf(cam_tl.y, t.y, dt * 3))
	shake = maxf(0.0, shake - dt * 30)

func _process(_dt: float) -> void:
	_apply_cam()
	hud.update_stats(nour, room_label(room.cell_at(nour.x + 10).id))
	if _shot != "":
		_shot_frames += 1
		if _shot_frames == 90:
			get_viewport().get_texture().get_image().save_png(_shot)
			get_tree().quit()

func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("next_strip"):
		strip = (strip + 1) % STRIPS.size()
		build_strip()
	elif e.is_action_pressed("toggle_lang"):
		Lang.toggle()
	elif e.is_action_pressed("respawn"):
		nour.place(room.spawn_point())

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
