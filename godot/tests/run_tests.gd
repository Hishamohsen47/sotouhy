extends SceneTree
## Headless tests for the Godot port. Run from the godot/ folder:
##   godot --headless --import            (first time, or after adding files)
##   godot --headless --script res://tests/run_tests.gd
## Exits with code 0 when everything passes, 1 otherwise. Numbers mirror tests/feel.js and
## docs/TECHNICAL.md (jump height 118.85 px with 1/120 s steps, the web docs round it to about 121, wall slide at most 120 px/s, roll speed 450).

const Rng = preload("res://autoload/rng.gd")
const RoomScript = preload("res://scripts/room.gd")
const NourScript = preload("res://scripts/nour.gd")
const DT := 1.0 / 120.0

var fails := 0
var passes := 0

func _initialize() -> void:
	test_rng_parity()
	test_rooms_data()
	test_jump_height()
	test_variable_jump()
	test_run_speed()
	test_roll()
	test_wall_slide_and_jump()
	test_mantle()
	test_fall_respawn()
	test_strips_spawn()
	print("\n%d passed, %d failed" % [passes, fails])
	quit(1 if fails else 0)

func check(ok: bool, what: String) -> void:
	if ok:
		passes += 1
		print("  ok   ", what)
	else:
		fails += 1
		print("  FAIL ", what)

# ---------------------------------------------------------------- helpers

func load_json(path: String):
	return JSON.parse_string(FileAccess.get_file_as_string(path))

## a world from template rows (32 chars × 18), plus Nour standing at the spawn point
func make_world(rows: Array, kind := "in") -> Array:
	var room = RoomScript.new()
	root.add_child(room)
	room.build([{id = "test", kind = kind, rows = rows}])
	var nour = NourScript.new()
	root.add_child(nour)
	nour.room = room
	return [room, nour]

func free_world(w: Array) -> void:
	w[0].queue_free(); w[1].queue_free()

func run(nour, secs: float) -> void:
	for i in int(round(secs / DT)):
		nour.step(DT)

func flat_rows() -> Array:
	var r: Array = []
	for y in 18:
		r.append("################################" if y >= 16 else "#..............................#")
	return r

# ---------------------------------------------------------------- tests

func test_rng_parity() -> void:
	print("RNG parity with the web's mulberry")
	var ref: Dictionary = load_json("res://data/rng_reference.json")
	for seed_key in ref:
		var r = Rng.new(int(seed_key))
		var bad := -1
		var vals: Array = ref[seed_key]
		for i in vals.size():
			if int(r.next() * 4294967296.0) != int(vals[i]):
				bad = i
				break
		check(bad == -1, "seed %s: 1000 values identical%s" % [seed_key, "" if bad == -1 else " (first mismatch at %d)" % bad])

func test_rooms_data() -> void:
	print("Room templates")
	var rooms: Array = load_json("res://data/rooms.json")
	check(rooms.size() >= 33, "rooms.json has %d templates (expect 33 or more)" % rooms.size())
	var ok := true
	for t in rooms:
		if t.rows.size() != 18:
			ok = false
		for row in t.rows:
			if row.length() != 32:
				ok = false
	check(ok, "every template is 18 rows of 32 tiles")

func test_jump_height() -> void:
	print("Jump")
	var w := make_world(flat_rows())
	var nour = w[1]
	nour.place(Vector2(15 * 30, 16 * 30 - 34))
	run(nour, 0.3)
	check(nour.ground, "Nour stands on the floor")
	var y0: float = nour.y
	nour.inp.jump = true
	nour.on_jump()
	var top: float = y0
	for i in 120:
		nour.step(DT)
		top = minf(top, nour.y)
	var h := y0 - top
	# measured in the web game with the same 1/120 s steps: 118.854 px
	check(absf(h - 118.854) < 0.05, "full jump height %.3f px (web: 118.854)" % h)
	run(nour, 1.0)
	check(nour.ground and is_equal_approx(nour.y, y0), "lands back on the floor")
	free_world(w)

func test_variable_jump() -> void:
	var w := make_world(flat_rows())
	var nour = w[1]
	nour.place(Vector2(15 * 30, 16 * 30 - 34))
	run(nour, 0.3)
	var y0: float = nour.y
	nour.on_jump()
	nour.step(DT)
	run(nour, 0.08)
	nour.on_jump_up()
	var top: float = y0
	for i in 120:
		nour.step(DT)
		top = minf(top, nour.y)
	check(y0 - top < 80, "letting go early gives a short hop (%.1f px)" % (y0 - top))
	free_world(w)

func test_run_speed() -> void:
	print("Run and roll")
	var w := make_world(flat_rows())
	var nour = w[1]
	nour.place(Vector2(5 * 30, 16 * 30 - 34))
	run(nour, 0.2)
	nour.inp.right = true
	run(nour, 0.5)
	check(is_equal_approx(nour.vx, 270.0), "top run speed 270 px/s (got %.1f)" % nour.vx)
	nour.inp.right = false
	run(nour, 0.3)
	check(nour.vx == 0.0, "stops when you let go")
	free_world(w)

func test_roll() -> void:
	var w := make_world(flat_rows())
	var nour = w[1]
	nour.place(Vector2(5 * 30, 16 * 30 - 34))
	run(nour, 0.2)
	nour.on_dash()
	check(is_equal_approx(nour.vx, 450.0) and nour.dash_t > 0, "roll bursts to 450 px/s")
	run(nour, 0.35)
	check(nour.dash_t <= 0 and nour.vx < 250, "roll ends and slows down")
	nour.on_jump(); nour.step(DT); run(nour, 0.1)
	nour.on_dash()
	check(nour.dash_t <= 0, "no roll in the air without the Tuk-tuk perk")
	free_world(w)

func test_wall_slide_and_jump() -> void:
	print("Wall slide and wall jump (same check as tests/feel.js)")
	var rows := flat_rows()
	for y in range(2, 16):   # a tall wall at column 20
		rows[y] = rows[y].substr(0, 20) + "#" + rows[y].substr(21)
	var w := make_world(rows)
	var nour = w[1]
	nour.place(Vector2(20 * 30 - 21, 6 * 30))
	nour.vx = 100; nour.vy = 300
	nour.inp.right = true
	run(nour, 0.15)
	check(nour.sliding, "pushing into the wall while falling starts a slide")
	check(nour.vy <= 170, "slide speed is capped (vy %.0f)" % nour.vy)
	nour.on_jump()
	run(nour, 0.03)
	check(nour.vx < 0 and nour.vy < 0, "wall jump kicks away and up (vx %.0f, vy %.0f)" % [nour.vx, nour.vy])
	check(nour.wall_j == 1, "counts one wall jump")
	free_world(w)
	# cross jump: holding away from the wall kicks hard to the other side
	w = make_world(rows)
	nour = w[1]
	nour.place(Vector2(20 * 30 - 21, 6 * 30))
	nour.vx = 100; nour.vy = 300
	nour.inp.right = true
	run(nour, 0.15)
	nour.inp.right = false; nour.inp.left = true
	nour.on_jump()
	nour.step(DT)
	check(nour.vx <= -400, "cross jump kicks at about 430 px/s (vx %.0f)" % nour.vx)
	free_world(w)

func test_mantle() -> void:
	print("Ledge mantle")
	var rows := flat_rows()
	for y in range(12, 16):   # a 4-tile-high block (120 px) from column 18 to the right wall
		rows[y] = rows[y].substr(0, 18) + "#############" + rows[y].substr(31)
	var w := make_world(rows)
	var nour = w[1]
	nour.place(Vector2(16 * 30, 16 * 30 - 34))
	run(nour, 0.2)
	nour.inp.right = true
	nour.on_jump()
	run(nour, 1.0)
	check(nour.mantles >= 1, "a jump into a 120 px ledge mantles up onto it")
	check(nour.y + nour.H <= 12 * 30 + 0.5 and nour.ground, "Nour ends up standing on top")
	free_world(w)

func test_fall_respawn() -> void:
	print("Falling")
	var rows := flat_rows()
	rows[16] = "#############pppp###############"
	rows[17] = "#############....###############"
	var w := make_world(rows)
	var nour = w[1]
	nour.place(Vector2(5 * 30, 16 * 30 - 34))
	run(nour, 0.5)
	var safe: Vector2 = nour.safe
	nour.inp.right = true
	var fell := false
	for i in 400:
		nour.step(DT)
		if nour.hp < 100:
			fell = true
			break
	check(fell and nour.hp == 80, "falling in a pit costs 20 life (hp %d)" % nour.hp)
	check(nour.x < 13 * 30, "and puts Nour back on a safe spot")
	free_world(w)

func test_strips_spawn() -> void:
	print("Every room strip builds and Nour can stand at the start")
	var rooms: Array = load_json("res://data/rooms.json")
	for kind in ["roof", "in", "under"]:
		var room = RoomScript.new()
		root.add_child(room)
		room.build(rooms.filter(func(r): return r.kind == kind))
		var nour = NourScript.new()
		root.add_child(nour)
		nour.room = room
		nour.place(room.spawn_point())
		run(nour, 1.0)
		check(nour.ground and nour.hp == 100, "%s strip (%d rooms): standing at the start" % [kind, room.cells.size()])
		room.queue_free(); nour.queue_free()
