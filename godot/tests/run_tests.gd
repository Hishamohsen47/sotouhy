extends SceneTree
## Headless tests for the Godot port. Run from the godot/ folder:
##   godot --headless --import            (first time, or after adding files)
##   godot --headless --script res://tests/run_tests.gd
## Exits with code 0 when everything passes, 1 otherwise. Numbers mirror tests/feel.js and
## docs/TECHNICAL.md (jump height 118.85 px with 1/120 s steps, the web docs round it to about 121, wall slide at most 120 px/s, roll speed 450).

const Rng = preload("res://autoload/rng.gd")
const RoomScript = preload("res://scripts/room.gd")
const NourScript = preload("res://scripts/nour.gd")
const MazeGen = preload("res://scripts/maze.gd")
const CombatScript = preload("res://scripts/combat.gd")
const RoamingAfareet = preload("res://scripts/roaming_afareet.gd")
const DT := 1.0 / 120.0

var fails := 0
var passes := 0

func _initialize() -> void:
	test_rng_parity()
	test_rooms_data()
	test_free_world_immediate()
	test_jump_height()
	test_variable_jump()
	test_run_speed()
	test_roll()
	test_wall_slide_and_jump()
	test_mantle()
	test_fall_respawn()
	test_no_launch_pads()
	test_strips_spawn()
	test_maze_parity()
	test_maze_play()
	test_combat()
	test_finale_phase()
	test_dual_loadout()
	test_throwable_weapon_slots()
	test_roaming_afareet()
	test_strings()
	test_audio_files()
	test_backdrop()
	test_pigeons()
	test_district_progress()
	test_route_policy()
	test_route_discovery_save()
	print("\n%d passed, %d failed" % [passes, fails])
	quit(1 if fails else 0)

func check(ok: bool, what: String) -> void:
	if ok:
		passes += 1
		print("  ok   ", what)
	else:
		fails += 1
		print("  FAIL ", what)

func test_district_progress() -> void:
	var save := root.get_node_or_null("Save")
	if not check_district_api(save):
		return
	var original: Dictionary = save.meta
	var original_path: String = save.PATH
	var test_path := "user://district_progress_test.json"
	save.PATH = test_path
	save.current_slot = 0
	save.meta = {noor = 7, lv = {}}
	check(save.record_district_step(1, "delivered") == 0, "delivery alone does not complete Islamic Cairo")
	save.record_district_step(1, "discovered")
	save.record_district_step(1, "objective")
	check(save.district_progress(1).size() == 3, "partial district progress is visible before the prize")
	save.meta = save._read_slot(0)
	check(save.district_progress(1).size() == 3, "partial district progress survives reload")
	check(save.record_district_step(1, "collected") == 10, "all four steps grant 10 workshop Noor")
	save.meta = save._read_slot(0)
	check(save.record_district_step(1, "collected") == 0 and int(save.meta.noor) == 17, "reloading and repeating the prize cannot pay twice")
	check(save._read_slot(1).get("district_progress", {}).is_empty(), "district progress belongs to the active profile")
	DirAccess.remove_absolute(test_path)
	save.PATH = original_path
	save.meta = original

func check_district_api(save: Node) -> bool:
	var available := save != null and save.has_method("record_district_step")
	check(available, "district progress is recorded by the profile save system")
	return available

# ---------------------------------------------------------------- helpers

func load_json(path: String):
	return JSON.parse_string(FileAccess.get_file_as_string(path))

## a world from template rows (32 chars × 18), plus Abu Saree standing at the spawn point
func make_world(rows: Array, kind := "in") -> Array:
	var room = RoomScript.new()
	root.add_child(room)
	room.build([{id = "test", kind = kind, rows = rows}])
	var nour = NourScript.new()
	root.add_child(nour)
	nour.room = room
	return [room, nour]

func free_world(w: Array) -> void:
	w[0].free(); w[1].free()

func test_free_world_immediate() -> void:
	var first := Node.new()
	var second := Node.new()
	root.add_child(first)
	root.add_child(second)
	free_world([first, second])
	check(not is_instance_valid(first) and not is_instance_valid(second), "free_world immediately releases both temporary nodes")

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
	check(nour.ground, "Abu Saree stands on the floor")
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
	check(nour.dash_t > 0 and nour.air_dashes == 1, "one free dash in the air (Godot round 22)")
	run(nour, 0.5)
	if not nour.ground:
		nour.on_dash()
		check(nour.dash_t <= 0, "no second air dash without the Tuk-tuk perk")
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
	check(nour.y + nour.H <= 12 * 30 + 0.5 and nour.ground, "Abu Saree ends up standing on top")
	free_world(w)

func test_fall_respawn() -> void:
	print("Falling")
	var rows := flat_rows()
	rows[16] = "#############pppp###############"
	rows[17] = "#############....###############"
	var w := make_world(rows, "roof")
	var nour = w[1]
	nour.place(Vector2(5 * 30, 16 * 30 - 34))
	run(nour, 0.5)
	nour.inp.right = true
	for i in 400:
		nour.step(DT)
		if nour.ground and is_equal_approx(nour.y + nour.H, w[0].bounds.y1):
			break
	check(nour.ground and is_equal_approx(nour.y + nour.H, w[0].bounds.y1), "a surface gap in the single-room fixture stops at the level floor")
	check(nour.hp == 100, "a surface fall costs no life")
	nour.inp.right = false
	nour.x = 400; nour.y = w[0].CH - 40
	w[0].pits = [{x = 390.0, y = w[0].CH - 25.0, w = 120.0, h = 30.0, surface = false}]
	nour.step(DT)
	check(nour.hp == 80 and nour.x < 390, "an underground cistern still costs life and returns you to a safe spot")
	free_world(w)
	var multi := RoomScript.new()
	root.add_child(multi)
	multi.build([
		{id = "safe_left", kind = "roof", rows = flat_rows()},
		{id = "fall_right", kind = "roof", rows = flat_rows()},
	])
	var courier := NourScript.new()
	root.add_child(courier)
	courier.room = multi
	courier.place(Vector2(300.0, 430.0))
	courier.floor_safe[0] = courier.safe
	courier.x = multi.CW + 300.0
	courier.y = 430.0
	var nearby: Vector2 = courier._pit_recovery()
	check(nearby.x >= multi.CW and nearby.x < multi.CW * 2.0,
		"a lower-level fall uses a safe landing in its own room instead of the previous room")
	multi.oneway = [{x = multi.CW + 90.0, y = 480.0, w = 150.0, h = 6.0, plat = true, clothesline = true}]
	courier.place(Vector2(multi.CW + 110.0, 445.0))
	courier.vy = 600.0
	courier.step(DT)
	check(courier.ground and is_zero_approx(courier.vy), "clotheslines remain safe platforms without launching the player")
	multi.dishes = [{x = multi.CW + 100.0, y = 460.0, w = 46.0, h = 14.0, glint = 0.0}]
	courier.place(Vector2(multi.CW + 110.0, 435.0))
	courier.vy = 400.0
	courier.step(DT)
	check(courier.vy > 0.0, "satellite dishes no longer act as jumping pads")
	free_world([multi, courier])

func test_no_launch_pads() -> void:
	var world := combat_world(0)
	var P = world[1]
	var C = world[2]
	var floor_y: float = P.y + P.H
	C.lv.props = [{kind = "vent", x = P.x + P.W * 0.5, y = floor_y, w = 26.0,
		t = C.VENT_CYCLE - C.VENT_ON + 0.05, on = false, used = false, wob = 0.0}]
	P.vy = 0.0; P.ground = true
	C._upd_props(0.02)
	check(is_zero_approx(P.vy), "steam vents no longer launch the player")
	C.lv.props = [{kind = "hay", x = P.x + P.W * 0.5, y = floor_y, w = 44.0, t = 0.0, on = false, used = false, wob = 0.0}]
	P.y = floor_y - P.H - 24.0; P.vy = 400.0; P.ground = false
	C._upd_props(0.01)
	check(is_zero_approx(P.vy) and P.ground, "haystacks remain soft landings without a launch bounce")
	for n in world: n.queue_free()

func test_strips_spawn() -> void:
	print("Every room strip builds and Abu Saree can stand at the start")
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

func game_data() -> Dictionary:
	return {rooms = load_json("res://data/rooms.json"), districts = load_json("res://data/districts.json"), sizes = load_json("res://data/maze_sizes.json")}

## compares two values loosely (numbers within 0.002, arrays item by item); returns "" or where they differ
func diff_of(a, b, where: String) -> String:
	if (a is float or a is int) and (b is float or b is int):
		return "" if absf(float(a) - float(b)) < 0.002 else "%s: web %s, godot %s" % [where, a, b]
	if a is Array and b is Array:
		if a.size() != b.size():
			return "%s: web has %d, godot %d" % [where, a.size(), b.size()]
		for i in a.size():
			var d := diff_of(a[i], b[i], "%s[%d]" % [where, i])
			if d != "":
				return d
		return ""
	if a == null and b == null:
		return ""
	return "" if str(a) == str(b) else "%s: web %s, godot %s" % [where, a, b]

func r3(v) -> float:
	return roundf(float(v) * 1000.0) / 1000.0

func test_maze_parity() -> void:
	print("Maze parity: the same seeds build the same mazes as the web (data/maze_reference.json)")
	var data := game_data()
	var refs: Array = load_json("res://data/maze_reference.json")
	var ok_count := 0
	for ref in refs:
		var lv: Dictionary = MazeGen.new().generate(int(ref.di), int(ref.loop), int(ref.seed), data)
		var m: Dictionary = lv.maze
		var mine := {
			cells = m.cells.map(func(c): return [c.tpl, 1 if c.flip else 0, c.col]),
			exits = m.exits.map(func(e): return [e.cell, e.to]), vault = m.vault, key = m.key_cell, kiosks = m.kiosk_cells,
			tiles = m.tiles.map(func(row): return "".join(row)),
			doors = lv.exits.map(func(d): return [r3(d.x), r3(d.y)]),
			kioskSpots = lv.kiosks.map(func(k): return [r3(k.x), r3(k.y), k.cell]),
			chests = lv.chests.map(func(c): return [r3(c.x), r3(c.y), 1 if c.big else 0, c.cell]),
			keySpot = [r3(lv.key.x), r3(lv.key.y)] if lv.key else null,
			locks = lv.locks.map(func(l): return [r3(l.x), r3(l.y), r3(l.w), r3(l.h)]),
			enemies = lv.enemies.map(func(e): return [e.type, r3(e.x), r3(e.y), 1 if e.get("elite", false) else 0, e.get("trait", ""), r3(e.anim)]),
			dogs = lv.dogs.map(func(d): return [r3(d.x), r3(d.y), r3(d.vx)]),
			crates = lv.crates.map(func(c): return [r3(c.x), r3(c.y)]),
			birds = lv.birds.map(func(b): return [r3(b.x), r3(b.y), r3(b.vx)]),
			lamps = lv.lamps.size(), coins = lv.coins.size(),
			spawn = [r3(lv.spawn.x), r3(lv.spawn.y)], solids = lv.solids.size(),
		}
		var problem := ""
		for k in mine:
			problem = diff_of(ref[k], mine[k], k)
			if problem != "":
				break
		if problem == "":
			ok_count += 1
		else:
			check(false, "district %d loop %d seed %d: %s" % [ref.di, ref.loop, ref.seed, problem])
	check(ok_count == refs.size(), "%d of %d mazes identical to the web" % [ok_count, refs.size()])

func test_maze_play() -> void:
	print("Playing the mazes")
	var data := game_data()
	for d in 4:
		var room = RoomScript.new()
		root.add_child(room)
		room.load_level(MazeGen.new().generate(d, 0, 4242, data))
		var nour = NourScript.new()
		root.add_child(nour)
		nour.room = room
		nour.place(room.spawn_point())
		run(nour, 1.0)
		var lv: Dictionary = room.lv
		check(nour.ground and nour.hp == 100, "district %d: Abu Saree stands at the spawn point" % d)
		check(lv.kiosks.size() >= 1 and lv.kiosks[0].on and lv.exits.size() >= 1, "district %d: has a starting kiosk and %d exit(s)" % [d, lv.exits.size()])
		# opening the vault: a lock is a solid until it opens
		if lv.locks.size() > 0:
			var lk: Dictionary = lv.locks[0]
			check(lv.solids.has(lk), "district %d: the vault lock blocks the way" % d)
		room.queue_free(); nour.queue_free()

# ---------------------------------------------------------------- combat (Phase 3)

## a real district with Abu Saree on the ground at the spawn and combat wired up (no main scene)
func combat_world(d: int) -> Array:
	var room = RoomScript.new()
	root.add_child(room)
	room.load_level(MazeGen.new().generate(d, 0, 4242, game_data()))
	var nour = NourScript.new()
	root.add_child(nour)
	nour.room = room
	var c = CombatScript.new()
	root.add_child(c)
	c.setup(null, room, nour)
	c.reset(room.lv, 0)
	room.lv.enemies.clear()
	nour.place(room.spawn_point())
	run(nour, 1.0)
	nour.face = 1
	return [room, nour, c]

func smoke_at(nour, dx: float, state := "chase") -> Dictionary:
	return {type = "smoke", x = nour.x + dx, y = nour.y + nour.H - 26.0, w = 18, h = 26, hp = 500.0, max = 500.0, vx = 0.0, vy = 0.0,
		face = -1, state = state, t = 0.0, cd = 9.0, min_x = nour.x - 400, max_x = nour.x + 400, flash = 0.0, dead = false, anim = 0.0,
		home_y = nour.y, elite = false, armor = 0, kb_t = 0.0}

func test_combat() -> void:
	print("Combat")
	var w := combat_world(0)
	var nour = w[1]
	var c = w[2]
	var W: Dictionary = c.WEAPONS.stick
	check(nour.ground and nour.hp == 100, "combat world: Abu Saree on the ground with full life")
	# a plain swing
	var e := smoke_at(nour, 30)
	c.lv.enemies.append(e)
	c.on_attack()
	run(nour, 0.25)
	check(is_equal_approx(e.max - e.hp, W.dmg[0]), "a stick swing hits a smoke afreet for %d (did %.1f)" % [W.dmg[0], e.max - e.hp])
	# counter: hitting an afreet while it winds up does ×1.6
	c.lv.enemies.clear(); nour.atk = null; nour.combo = 0; nour.combo_t = 0.0
	e = smoke_at(nour, 30, "wind")
	c.lv.enemies.append(e)
	c.on_attack()
	run(nour, 0.12)
	check(is_equal_approx(e.max - e.hp, W.dmg[0] * 1.6), "a counter hit does ×1.6 (%.1f)" % (e.max - e.hp))
	# charged heavy: hold attack past CHARGE, let go
	run(nour, 0.6)
	c.lv.enemies.clear(); nour.atk = null; nour.combo = 0; nour.combo_t = 0.0
	e = smoke_at(nour, 30)
	c.lv.enemies.append(e)
	nour.chg = c.CHARGE + 0.01; nour.inp.attack = false
	run(nour, 0.2)
	check(is_equal_approx(e.max - e.hp, W.dmg.max() * 2), "a charged heavy does twice the best hit (%.1f)" % (e.max - e.hp))
	# Noor burst: costs 35 mana and hits everything nearby
	run(nour, 0.6)
	c.lv.enemies.clear()
	e = smoke_at(nour, 90)
	c.lv.enemies.append(e)
	nour.mana = 60.0; nour.skill = "nova"; nour.skill_cd = 0.0
	c.on_skill()
	check(is_equal_approx(nour.mana, 25.0) and e.max - e.hp >= 42, "Noor burst costs 35 mana and blasts a nearby afreet")
	# getting hurt, the perfect dodge, death
	c.lv.enemies.clear()
	nour.inv = 0.0; nour.dash_t = 0.0; nour.ward = 0.0
	c.hurt(nour.x + 40, "Stepped on rebar", 10)
	check(nour.hp == 90 and nour.inv > 0, "a hit takes 10 life and gives a moment of safety")
	nour.inv = 0.0; nour.roll_cd = 0.0; nour.mana = 0.0
	nour.on_dash()
	c.hurt(nour.x + 40, "Lunged at by a smoke afreet", 16)
	check(nour.hp == 90 and nour.mana >= 12, "rolling through a hit is a perfect dodge (no damage, +12 mana)")
	var causes := []
	c.died.connect(func(why): causes.append(why))
	nour.dash_t = 0.0; nour.inv = 0.0; nour.hp = 5
	c.hurt(nour.x + 40, "Burned by a possessed lantern", 10)
	check(nour.hp == 0 and causes == ["Burned by a possessed lantern"], "life at 0 reports the cause of death")
	for n in w: n.queue_free()
	# the Great Afreet in Giza
	w = combat_world(3)
	nour = w[1]; c = w[2]
	check(c.lv.boss_pending, "Giza waits for the Great Afreet")
	c.spawn_boss()
	var b = c.boss
	check(b != null and c.lv.enemies.has(b) and not c.lv.boss_pending, "the Great Afreet appears")
	var minion := smoke_at(nour, 300)
	c.lv.enemies.append(minion)
	run(nour, 2.0)
	check(not b.dead and b.hp == b.max, "the boss fights for 2 seconds without errors")
	while not b.dead:
		c.damage_enemy(b, 50, 0, false)
	check(b.dead and minion.dead and c.lv.orbs.size() >= 25, "beating the boss clears its minions and drops noor orbs")
	for n in w: n.queue_free()

func test_finale_phase() -> void:
	var combat := CombatScript.new()
	combat.lv = {proj = [], fx = []}
	var first_pattern := [[-0.3, 350, 0], [0.0, 370, 0.18], [0.3, 350, 0.36]]
	var second_pattern := [[-0.5, 310, 0], [-0.15, 310, 0], [0.15, 310, 0], [0.5, 310, 0]]
	var guard := {type = "finale", dead = false, hp = 45.0, max = 100.0, second_phase = false, native = {color = "d3a1ee", en = "Jammer", ar = "مشوش", wind = 0.84, shots = [], style = 10},
		cycles = [[[[0.0, 350, 0]], [[-0.3, 350, 0], [0.3, 350, 0]]], [first_pattern, second_pattern]], attack_index = 0,
		x = 100.0, y = 100.0, home_y = 100.0, w = 48.0, h = 60.0, anim = 0.0, state = "idle", t = 0.0, cd = 0.0, aim = 0.0, introduced = true}
	combat._update_finale_afreet(guard, Vector2(140.0, 120.0))
	var phase_ok: bool = guard.second_phase and guard.native.shots.size() == 3 and guard.state == "wind"
	guard.t = guard.native.wind
	combat._update_finale_afreet(guard, Vector2(140.0, 120.0))
	guard.state = "idle"
	combat._update_finale_afreet(guard, Vector2(140.0, 120.0))
	check(phase_ok and combat.lv.proj.size() == 3 and guard.native.shots.size() == 4,
		"the broadcast guardian survives phase two and cycles to its four-shot pattern")
	combat.free()

# ---------------------------------------------------------------- every player-facing string in both languages (Phase 5)

func test_dual_loadout() -> void:
	print("Dual loadout")
	var world := combat_world(0)
	var nour = world[1]
	var combat = world[2]
	nour.weapon_alt = "kettle"
	nour.mark_alt = "hot"
	combat.on_attack()
	combat.on_attack(1)
	check(nour.atk.weapon == "stick" and nour.atk.next_slot == 1, "Y queues a different weapon without changing the current X swing")
	for frame in 90:
		combat._upd_attack(DT)
		if nour.atk and nour.atk.slot == 1:
			break
	check(nour.atk and nour.atk.weapon == "kettle" and nour.atk.mark == "hot" and nour.atk.i == 0,
		"the queued Y weapon starts at the beginning of its own combo and uses its own mark")
	nour.atk = null
	nour.inp.weapon_alt = true
	combat.on_attack(1)
	run(nour, combat.CHARGE + 0.1)
	nour.inp.weapon_alt = false
	nour.step(DT)
	check(nour.atk and nour.atk.get("heavy", false) and nour.atk.weapon == "kettle", "holding and releasing Y charges the Y weapon")
	combat.on_skill(1)
	check(nour.skill_alt_cd == 0.0, "an empty LB slot does not cast")
	nour.skill_alt = "bolts"
	nour.mana = 100.0
	combat.on_skill()
	combat.on_skill(1)
	var mana: float = nour.mana
	var expected: float = 100.0 - combat.SKILLS.nova.cost - combat.SKILLS.bolts.cost
	check(nour.skill_cd > 0.0 and nour.skill_alt_cd > 0.0 and is_equal_approx(mana, expected),
		"RB and LB each cast their own skill with independent cooldowns and one mana pool")
	combat.on_skill(1)
	check(nour.mana == mana, "LB cannot cast again while its skill is cooling down")
	for n in world: n.queue_free()

func test_throwable_weapon_slots() -> void:
	print("Throwable weapon slots")
	var world := combat_world(0)
	var nour = world[1]
	var combat = world[2]
	var level: Dictionary = world[0].lv
	level.proj.clear()
	nour.weapon = "kanzaya"
	nour.weapon_alt = "pepsi"
	check(combat.weapon_ids().has("kanzaya") and not combat.weapon_ids().has("tanaya"),
		"the weapon catalog includes throwable weapons and omits Tanaya")
	combat.on_attack(0)
	for frame in 20:
		combat._upd_attack(DT)
	check(level.proj.size() == 1 and level.proj[0].id == "kanzaya" and
		nour.weapon_slot_cd(0) > 0.0 and nour.weapon_slot_cd(1) == 0.0,
		"X throws its own weapon and starts only its own cooldown")
	combat.on_attack(0)
	combat.on_attack(1)
	for frame in 80:
		combat._upd_attack(DT)
	check(level.proj.size() == 4 and level.proj[3].id == "pepsi" and nour.weapon_slot_cd(1) > 0.0,
		"Y can throw a different weapon while X is cooling down")
	combat.on_attack(0)
	check(nour.atk == null, "the same throwable cannot launch again before it is ready")
	var pickup := {kind = "w", id = "maqroota", x = nour.x, y = nour.y, gone = false, block = false}
	level.items.append(pickup)
	var old_cooldown: float = nour.weapon_slot_cd(0)
	combat.equip_pickup(pickup, 0)
	check(nour.weapon == "maqroota" and pickup.kind == "s" and pickup.id == "kanzaya" and
		nour.weapon_slot_cd(0) == 0.0, "equipping a weapon correctly drops the previous throwable")
	combat.on_attack(0)
	var bursts := 0
	for frame in 100:
		combat._upd_attack(DT)
		if nour.atk:
			bursts = int(nour.atk.get("pulse_count", 0))
	check(bursts == 2, "the Maqroota fires exactly two pulses per tap")
	combat.equip_pickup(pickup, 0)
	check(nour.weapon == "kanzaya" and pickup.kind == "w" and pickup.id == "maqroota" and
		is_equal_approx(nour.weapon_slot_cd(0), old_cooldown), "a dropped throwable retains its remaining cooldown")
	for node in world:
		node.queue_free()

func test_roaming_afareet() -> void:
	print("Roaming afareet")
	var world := combat_world(0)
	var nour = world[1]
	var combat = world[2]
	for type in RoamingAfareet.SPEC:
		var enemy := smoke_at(nour, 85, "idle")
		enemy.type = type
		enemy.ground = true
		enemy.cd = 0.0
		RoamingAfareet.step(combat, enemy, DT, 340.0, -1.0, true)
		check(absf(enemy.vx) > 0.0, "%s patrols instead of waiting in place" % type)
		RoamingAfareet.step(combat, enemy, DT, 83.0, -1.0, true)
		check(enemy.state == "wind" and enemy.face < 0, "%s telegraphs toward Sotouhy" % type)
		enemy.t = RoamingAfareet.SPEC[type].wind + DT
		combat.lv.proj.clear()
		RoamingAfareet.step(combat, enemy, DT, 83.0, -1.0, true)
		match type:
			"salawa": check(enemy.state == "lunge" and enemy.vx < -300.0, "the Salawa charges across the roof")
			"abu_fanous": check(combat.lv.proj.size() == 2 and combat.lv.proj[0].gravity > 0.0 and combat.lv.proj[1].t < 0.0, "Abu Fanous throws two staggered flames")
			"jathoom": check(combat.lv.proj.size() == 2 and combat.lv.proj[0].vx < 0.0 and combat.lv.proj[1].vx > 0.0,
				"Al-Jathoom sends rings in opposite directions")
			"omna_ghoula": check(enemy.state == "leap" and enemy.vy < -400.0, "Omna El-Ghoula leaps before slamming")
	var first := smoke_at(nour, 85, "wind")
	first.type = "jathoom"
	var second := smoke_at(nour, 105, "idle")
	second.merge({type = "salawa", ground = true, cd = 0.0}, true)
	combat.lv.enemies = [first, second]
	RoamingAfareet.step(combat, second, DT, 102.0, -1.0, true)
	check(second.state == "idle", "a nearby folklore enemy waits while another winds up")
	first.state = "rec"
	RoamingAfareet.step(combat, second, DT, 102.0, -1.0, true)
	check(second.state == "wind", "the next folklore enemy can start after the first attack")
	for n in world: n.queue_free()

func test_strings() -> void:
	print("Strings")
	var missing := []
	var pairs := {perks = [["name", "an"], ["d", "dA"], ["tag", "tA"]], shop = [["name", "an"], ["d", "dA"]], meta_def = [["name", "an"], ["d", "dA"]],
		pages = [["n", "nA"], ["t", "tA"], ["h", "hA"]], routes = [["t", "tA"], ["txt", "txtA"]]}
	for file in pairs:
		for o in load_json("res://data/%s.json" % file):
			for pr in pairs[file]:
				if str(o.get(pr[0], "")) == "" or str(o.get(pr[1], "")) == "":
					missing.append("%s %s %s" % [file, o.get("id", "?"), pr[1]])
	var story: Dictionary = load_json("res://data/story.json")
	var cards := []
	for k in story:
		var v = story[k]
		if v is Array and v.size() > 0 and v[0] is String:
			cards.append(v)   # a single line like kioskFirst
		elif v is Array:
			for c in v:
				if c is Array and c.size() > 0 and c[0] is Array:
					cards.append_array(c)
				elif c is Array:
					cards.append(c)
	for c in cards:
		var en: String = c[1] if c.size() > 2 else c[0]
		var ar: String = c[2] if c.size() > 2 else c[1]
		if en == "" or ar == "":
			missing.append("story " + str(c))
	check(cards.size() > 60 and missing.is_empty(), "%d story lines and every table entry have English and Masri text%s" % [cards.size(), "" if missing.is_empty() else ": missing " + ", ".join(missing)])

# ---------------------------------------------------------------- audio (Phase 6)

## every music track and every sound the code asks for has a file (made by tools/render_audio.js)
func test_audio_files() -> void:
	print("Audio")
	var missing := []
	for t in ["downtown", "downtown_fight", "islamic", "islamic_fight", "zamalek", "zamalek_fight", "giza", "giza_fight", "boss", "title", "kiosk"]:
		if not FileAccess.file_exists("res://audio/music/%s.ogg" % t):
			missing.append("music/" + t)
	var used := {}
	var re := RegEx.create_from_string("sfx\\(\"([a-z]+)\"")
	for f in ["res://scripts/combat.gd", "res://scripts/nour.gd", "res://scenes/main.gd", "res://scenes/menus.gd"]:
		for m in re.search_all(FileAccess.get_file_as_string(f)):
			used[m.get_string(1)] = true
	for n in used:
		if not FileAccess.file_exists("res://audio/sfx/%s.ogg" % n) and not FileAccess.file_exists("res://audio/sfx/%s.wav" % n):
			missing.append("sfx/" + n)
	check(used.size() >= 15 and missing.is_empty(), "%d sounds and 11 music tracks have files%s" % [used.size(), "" if missing.is_empty() else ": missing " + ", ".join(missing)])

# ---------------------------------------------------------------- art (Phase 7)

## every district builds its parallax layers, the colour strings parse, and the same seed gives the same city
func test_backdrop() -> void:
	print("Backdrop")
	var Backdrop = load("res://scripts/backdrop.gd")
	var c: Color = Backdrop.css("rgba(255,140,90,.16)")
	check(is_equal_approx(c.r, 1.0) and is_equal_approx(c.a, 0.16) and Backdrop.css("#ffcf6e") == Color("ffcf6e"), "web colour strings parse")
	var ok := true
	var sizes := []
	for D in load_json("res://data/districts.json"):
		var b = Backdrop.new()
		b.setup(D, 7)
		sizes.append(b._lists.far.size())
		ok = ok and b._lists.far.size() > 20 and b._lists.mid.size() > 20 and b._lists.fore.size() > 3 and b._lists.fog.size() == 70 and b._sky.texture != null
		var again = Backdrop.new()
		again.setup(D, 7)
		ok = ok and again._lists.far.size() == b._lists.far.size() and again._lists.mid[5][1] == b._lists.mid[5][1]
		b.free(); again.free()
	check(ok, "all 4 districts build sky, far, mid, fog and near layers, the same for the same seed (far: %s)" % str(sizes))

## a pigeon flock hurts for 8 and scatters; rolling through scatters it without a hit; perched pigeons fly off
func test_pigeons() -> void:
	print("Pigeons")
	var w := combat_world(0)
	var nour = w[1]
	var c = w[2]
	c.lv.enemies.clear()
	var by: float = nour.y + 10
	c.lv.birds = [{x = nour.x + 60, y = by, base_y = by, w = 18, h = 12, vx = -80.0, phase = 0.0}]
	nour.inv = 0.0
	run(nour, 1.2)
	check(nour.hp == 92 and c.lv.birds[0].get("scat", 0.0) > 0, "a flock flying into Abu Saree hurts for 8 and scatters (hp %d)" % nour.hp)
	nour.hp = 100; nour.inv = 0.0
	nour.place(w[0].spawn_point()); run(nour, 1.0); nour.face = 1; nour.roll_cd = 0.0
	by = nour.y + 10
	c.lv.birds = [{x = nour.x + 40, y = by, base_y = by, w = 18, h = 12, vx = -80.0, phase = 0.0}]
	nour.on_dash()
	run(nour, 0.2)
	check(nour.hp == 100 and c.lv.birds[0].get("scat", 0.0) > 0, "rolling through a flock scatters it with no damage (hp %d, dash %.2f, bird x %.0f vs %.0f)" % [nour.hp, nour.dash_t, c.lv.birds[0].x, nour.x])
	c.lv.perch = [{x = nour.x + 50, y = nour.y, t = 0.0}]
	run(nour, 0.5)
	check(c.lv.perch.is_empty() or c.lv.perch[0].get("st", 0) == 1, "a pigeon on a hut takes off when Abu Saree comes close")

# Route-policy tests use literal expectations and independent edge fixtures.
func test_route_policy() -> void:
	var path := "res://scripts/route_policy.gd"
	check(ResourceLoader.exists(path), "Route policy: pure helper exists")
	if not ResourceLoader.exists(path):
		return
	var P = load(path)
	if P == null:
		return
	var fresh := {v = 1, intro_completed = false, legacy_open = false, visited_ids = [], delivered_ids = []}
	var intro = P.freeze(fresh)
	check(P.valid_discovery(fresh) and P.valid_policy(intro) and intro.guided, "Route policy: fresh profile guided")
	check(P.available_ids(fresh) == [0, 1, 3] and P.paths([0], intro) == [[0, 1, 3]], "Route policy: exact guided graph")
	var guided_ok := true
	for prefix in [[0], [0, 1], [0, 1, 3]]:
		var expected = 1 if prefix.size() == 1 else (3 if prefix.size() == 2 else null)
		var doors: Array = P.offer(prefix, intro, 42, 0)
		guided_ok = guided_ok and doors.size() == 1 and doors[0].to == expected and doors[0].contract == "" and not doors[0].final_signal
	check(guided_ok, "Route policy: guided one door and no contract at every stop")
	var base := {v = 1, intro_completed = true, legacy_open = false, visited_ids = [0, 1, 3], delivered_ids = [0, 1, 3]}
	var gates := [
		[[], [0, 1, 2, 3, 4]],
		[[2], [0, 1, 2, 3, 4, 10, 11]],
		[[4], [0, 1, 2, 3, 4, 5, 9, 12, 13]],
		[[4, 5], [0, 1, 2, 3, 4, 5, 6, 9, 12, 13]],
		[[4, 5, 6], [0, 1, 2, 3, 4, 5, 6, 7, 9, 12, 13]],
		[[4, 9], [0, 1, 2, 3, 4, 5, 8, 9, 12, 13]]]
	for gate in gates:
		var d := base.duplicate(true)
		d.delivered_ids.append_array(gate[0])
		d.visited_ids = d.delivered_ids.duplicate()
		check(P.available_ids(d) == gate[1], "Route policy: delivery gates %s" % str(gate[0]))
	var visited := base.duplicate(true)
	visited.visited_ids.append(4)
	check(P.available_ids(visited) == [0, 1, 2, 3, 4], "Route policy: visits alone never unlock")
	var legacy := base.duplicate(true)
	legacy.legacy_open = true
	var all_ids := range(14)
	check(P.available_ids(legacy) == all_ids and P.freeze(legacy).delivered_at_start == [0, 1, 3], "Route policy: legacy access without fabricated delivery")
	var bad := false
	for value in [NAN, INF, -INF, 1.5, "4", 14, -1, true, null, 0]:
		var d := base.duplicate(true)
		d.delivered_ids.append(value)
		bad = bad or P.valid_discovery(d) or not P.freeze(d).is_empty()
	check(not bad, "Route policy: invalid or duplicate discovery IDs rejected")
	var incomplete := base.duplicate(true)
	incomplete.erase("visited_ids")
	check(not P.valid_discovery(incomplete) and P.freeze(incomplete).is_empty(), "Route policy: missing discovery fields fail closed")
	var mismatch := base.duplicate(true)
	mismatch.delivered_ids.append(2)
	check(not P.valid_discovery(mismatch), "Route policy: delivered implies visited")
	var json_base := base.duplicate(true)
	json_base.v = 1.0
	json_base.visited_ids = [0.0, 1.0, 3.0]
	json_base.delivered_ids = [0.0, 1.0, 3.0]
	check(P.valid_discovery(json_base) and P.freeze(json_base) == P.freeze(base), "Route policy: integral JSON numeric IDs normalize")
	var full := base.duplicate(true)
	full.visited_ids = all_ids.duplicate()
	full.delivered_ids = all_ids.duplicate()
	var policy: Dictionary = P.freeze(full)
	var restored = JSON.parse_string(JSON.stringify(policy))
	check(P.valid_policy(restored) and P.paths([0.0],restored) == P.paths([0],policy) and P.offer([0.0],restored,42,1) == P.offer([0],policy,42,1), "Route policy: saved JSON snapshot preserves paths and exact offers")
	var initial_frozen: Dictionary = P.freeze(base)
	var later := base.duplicate(true)
	later.delivered_ids.append(4)
	later.visited_ids.append(4)
	check(initial_frozen.allowed_ids == [0,1,2,3,4] and 9 in P.freeze(later).allowed_ids, "Route policy: later deliveries do not mutate frozen availability")
	var unknown_version := policy.duplicate(true)
	unknown_version.v = 2
	check(not P.valid_policy(unknown_version) and P.offer([0],unknown_version,42,0).is_empty(), "Route policy: unknown policy version fails closed")
	var paths: Array = P.paths([0], policy)
	check(paths.size() == 54, "Route policy: 54 fully unlocked journeys")
	var core := [[0,1],[0,2],[0,3],[0,4],[1,2],[1,3],[1,4],[2,3],[2,10],[3,10],[3,4],[3,6],[4,5],[4,9],[5,9],[5,6],[6,7],[9,8]]
	var shortcuts := [[5,10],[9,10],[6,10],[0,9]]
	var transfers := [[10,11],[9,12],[5,13],[6,13]]
	var ends := [3,7,8,11,12,13]
	var seen := {}
	var edges := {}
	var valid := true
	var prefixes := {}
	for p in paths:
		valid = valid and p.size() >= 3 and p.size() <= 5 and p[0] == 0 and p[-1] in ends
		var unique := {}
		for i in p.size():
			seen[p[i]] = true
			valid = valid and not unique.has(p[i]) and (i == p.size() - 1 or p[i] not in ends)
			unique[p[i]] = true
			prefixes[str(p.slice(0, i+1))] = p.slice(0, i+1)
			if i > 0:
				var e := [p[i-1], p[i]]
				var rev := [p[i], p[i-1]]
				valid = valid and (e in core or rev in core or e in shortcuts or rev in shortcuts or e in transfers)
				e.sort()
				edges[str(e)] = true
	check(valid and seen.size() == 14, "Route policy: all paths legal, simple, bounded, all 14 districts represented")
	check(not edges.has(str([0,3])) and P.paths([0,3], policy).is_empty(), "Route policy: direct two-stop Giza path excluded")
	var all_short := true
	for e in shortcuts:
		e.sort()
		all_short = all_short and edges.has(str(e))
		for endpoint in e:
			var d := full.duplicate(true)
			d.delivered_ids.erase(endpoint)
			var partial = P.freeze(d)
			var partial_paths: Array = P.paths([0], partial)
			all_short = all_short and P.valid_policy(partial) and not partial_paths.is_empty()
			for p in partial_paths:
				for i in range(1,p.size()):
					all_short = all_short and [p[i-1],p[i]] != e and [p[i],p[i-1]] != e
	check(all_short, "Route policy: all four shortcuts require both endpoint deliveries")
	check(P.paths([0,1,3,4], policy).is_empty() and P.paths([0,1,0], policy).is_empty() and P.paths([0,2,10,11,13], policy).is_empty(), "Route policy: no repeats, post-terminal or reverse regional edges")
	var tampered: Dictionary = P.freeze(base)
	tampered.allowed_ids.append(13)
	check(not P.valid_policy(tampered) and P.offer([0],tampered,42,0).is_empty(), "Route policy: tampered availability cannot bypass gates")
	check(P.freeze(base, 13).preferred_terminal == -1 and not P.freeze(base, 13, true).requested_signal, "Route policy: locked preference cleared")
	var offers_ok := true
	var cases := 0
	for prefix in prefixes.values():
		for seed in [3,7,11,42,65,99,1234]:
			for loop in [0,1,2]:
				cases += 1
				var offers: Array = P.offer(prefix,policy,seed,loop)
				offers_ok = offers_ok and offers.size() >= 1 and offers.size() <= 2 and offers == P.offer(prefix,policy,seed,loop)
				var next_ids := []
				for door in offers:
					offers_ok = offers_ok and P.can_select(prefix,policy,seed,loop,door)
					if door.to == null:
						offers_ok = offers_ok and prefix[-1] in ends
					else:
						var nxt: Array = prefix + [door.to]
						offers_ok = offers_ok and not P.paths(nxt,policy).is_empty() and (door.to not in next_ids or door.to == 3)
						offers_ok = offers_ok and (not door.final_signal or (door.to == 3 and loop > 0))
						offers_ok = offers_ok and (door.regional == ([prefix[-1],door.to] in transfers))
						next_ids.append(door.to)
					offers_ok = offers_ok and ((door.contract in ["express","supplies"]) == (prefix.size() == 1 and offers.size() == 2))
				if offers.size() == 2 and prefix.size() == 1:
					offers_ok = offers_ok and offers[0].contract == "express" and offers[1].contract == "supplies"
	check(offers_ok, "Route policy: %d prefix/seed/night offers deterministic and viable" % cases)
	var variants := {}
	var actual_paths := {}
	for seed in range(1,257):
		for loop in [0,1]:
			_route_policy_walk(P,policy,seed,loop,[0],false,actual_paths,variants)
	check(actual_paths.size() == 54 and variants.has("signal") and variants.has("3") and variants.has("7") and variants.has("8") and variants.has("11") and variants.has("12") and variants.has("13"), "Route policy: actual selector reaches all 54 paths and 7 ending variants across seeds 1..256")
	var preference_ok := true
	for target in [3,7,8,11,12,13]:
		var prefer: Dictionary = P.freeze(full,target,target == 3)
		var found_paths := {}
		var found_variants := {}
		_route_policy_walk(P,prefer,42,1,[0],false,found_paths,found_variants)
		preference_ok = preference_ok and found_variants.has("signal" if target == 3 else str(target))
	check(preference_ok, "Route policy: requested terminal reserved through actual offers")
	var progressive := base.duplicate(true)
	var witnesses := []
	for night in range(2,14):
		var frozen: Dictionary = P.freeze(progressive)
		var actual := {}
		var ignored := {}
		for seed in range(1,257):
			_route_policy_walk(P,frozen,seed,0,[0],false,actual,ignored)
		var best: Array = []
		var count := 0
		for p in actual.values():
			var new_count: int = p.filter(func(id): return id not in progressive.delivered_ids).size()
			if new_count > count:
				count = new_count
				best = p
		if best.is_empty():
			break
		witnesses.append(best)
		for id in best:
			if id not in progressive.delivered_ids:
				progressive.delivered_ids.append(id)
				progressive.visited_ids.append(id)
		if progressive.delivered_ids.size() == 14:
			break
	check(progressive.delivered_ids.size() == 14, "Route policy: actual offered paths progressively reach 14/14")
	print("Route policy coverage: ", cases, " offer cases; ", actual_paths.size(), " journeys; ", variants.size(), " ending variants; progression=", witnesses)
	var first: Dictionary = P.offer([0],policy,42,0)[0]
	var wrong := first.duplicate()
	wrong.contract = "invalid"
	check(not P.can_select([0],policy,42,0,wrong) and not P.can_select([0],policy,42,0,{to=13,final_signal=false,regional=true,contract="express"}), "Route policy: reject forged or stale descriptor")

func _route_policy_walk(P, policy: Dictionary, seed: int, loop: int, prefix: Array, signal_variant: bool, paths: Dictionary, variants: Dictionary) -> void:
	for door in P.offer(prefix,policy,seed,loop):
		if door.to == null:
			paths[str(prefix)] = prefix
			variants["signal" if signal_variant else str(prefix[-1])] = true
		elif prefix.size() < 5:
			_route_policy_walk(P,policy,seed,loop,prefix + [door.to],door.final_signal,paths,variants)

func test_route_discovery_save() -> void:
	var save := root.get_node_or_null("Save")
	var api := save != null and save.has_method("route_discovery") and save.has_method("init_route_discovery") and save.has_method("record_route_discovery")
	check(api, "Route discovery: profile persistence API exists")
	if not api:
		return
	var P = load("res://scripts/route_policy.gd")
	var original: Dictionary = save.meta
	var original_path: String = save.PATH
	var original_settings_path: String = save.SET_PATH
	var original_slot: int = save.current_slot
	var original_revision: int = save.slot_revision
	var folder := "user://route_discovery_test_%d" % OS.get_process_id()
	check(DirAccess.make_dir_recursive_absolute(folder) == OK, "Route discovery: isolated fixture directory")
	save.PATH = folder + "/profile.json"
	save.SET_PATH = folder + "/settings.cfg"
	save.current_slot = 0
	var path: String = save.PATH
	var clean := {noor=7,noorAll=12,lv={stick=1},district_progress={"0":["discovered"]},route_journal={}}
	save.meta = clean.duplicate(true)
	var derived: Dictionary = save.route_discovery()
	check(P.valid_discovery(derived) and P.freeze(derived).guided and not derived.legacy_open and not save.meta.has("route_discovery") and not FileAccess.file_exists(path), "Route discovery: fresh read is guided and does not write")
	check(save.init_route_discovery() == OK and FileAccess.file_exists(path) and save.meta.has("route_discovery"), "Route discovery: explicit initialization persists")
	check(save.record_route_discovery(0,true) == OK and save.record_route_discovery(1,true) == OK, "Route discovery: delivery records visited and delivered")
	check(save.record_route_discovery(3,true,true) == OK and save.route_discovery().intro_completed, "Route discovery: completed guided Giza unlocks branching")
	var intro: Dictionary = save.route_discovery()
	check(intro.visited_ids == [0,1,3] and intro.delivered_ids == [0,1,3] and P.available_ids(intro) == [0,1,2,3,4], "Route discovery: introduction retains exact IDs and initial branch pool")
	check(save.record_route_discovery(4,false) == OK and 4 in save.route_discovery().visited_ids and not 4 in save.route_discovery().delivered_ids and not 9 in P.available_ids(save.route_discovery()), "Route discovery: visit alone does not unlock Fifth Settlement")
	var before: Dictionary = save.meta.duplicate(true)
	var bytes := FileAccess.get_file_as_string(path)
	var invalid_ok := true
	for args in [[-1,true,false],[14,true,false],[4,true,true],[3,false,true]]:
		invalid_ok = invalid_ok and save.record_route_discovery(args[0],args[1],args[2]) != OK
	check(invalid_ok and save.meta == before and FileAccess.get_file_as_string(path) == bytes, "Route discovery: invalid IDs and completion flags leave save unchanged")
	check(save.record_route_discovery(4,true) == OK and 9 in P.available_ids(save.route_discovery()) and 5 in P.available_ids(save.route_discovery()), "Route discovery: delivered Maadi opens east and south")
	var saved: Dictionary = save.route_discovery()
	save.meta = save._read_slot(0)
	check(save.route_discovery() == saved and P.valid_discovery(save.route_discovery()), "Route discovery: persisted JSON round-trip retains canonical IDs")
	var stable := FileAccess.get_file_as_string(path)
	var record_copy: Dictionary = save.route_discovery()
	record_copy.visited_ids.clear()
	check(save.route_discovery() == saved, "Route discovery: read result cannot mutate stored profile")
	check(int(save.meta.noor) == 7 and int(save.meta.noorAll) == 12 and save.district_progress(0) == ["discovered"] and save.meta.route_journal.is_empty() and int(save.meta.lv.stick) == 1, "Route discovery: no Noor, checklist, journal or workshop change")
	# A file in place of the directory deterministically forces a real write failure.
	var blocker := folder + "/not_directory"
	var f := FileAccess.open(blocker,FileAccess.WRITE)
	if f:
		f.store_string("block")
		f.close()
		save.PATH = blocker + "/profile.json"
		before = save.meta.duplicate(true)
		check(save.init_route_discovery() == OK and save.record_route_discovery(4,true) == OK and save.meta == before, "Route discovery: repeated init and delivery are no-op even with unavailable storage")
		check(save.record_route_discovery(5,true) != OK and save.meta == before and save.route_discovery() == saved, "Route discovery: failed delivery write rolls back whole profile")
		save.meta = clean.duplicate(true)
		before = save.meta.duplicate(true)
		check(save.init_route_discovery() != OK and save.meta == before and not save.meta.has("route_discovery"), "Route discovery: failed init rolls back")
		save.PATH = path
		save.meta = save._read_slot(0)
		check(FileAccess.get_file_as_string(path) == stable and save.route_discovery() == saved, "Route discovery: failed writes cannot alter last good disk save")
	else:
		check(false, "Route discovery: write-failure fixture created")
	# Real slot switch uses isolated settings and distinct slot files.
	check(save.select_slot(1) == OK and P.freeze(save.route_discovery()).guided and not save.meta.has("route_discovery"), "Route discovery: second profile starts fresh")
	check(save.init_route_discovery() == OK and save.record_route_discovery(0,false) == OK, "Route discovery: second profile independently records visit")
	check(save.select_slot(2) == OK and P.freeze(save.route_discovery()).guided and save.route_discovery().visited_ids.is_empty(), "Route discovery: third profile remains independent")
	check(save.select_slot(0) == OK and save.route_discovery() == saved, "Route discovery: returning to first profile restores its unlocks")
	check(save.select_slot(1) == OK and save.route_discovery().visited_ids == [0] and save.route_discovery().delivered_ids.is_empty(), "Route discovery: second slot retains only its own progress")
	save.current_slot = 0
	# Legacy evidence is not necessarily completion. A journal with no cards
	# proves a door was seen, not that the destination was visited.
	var old_snapshot := {v=1,run={daily=false,route=[0,2,3],stage=1,district_times=[30.0]},di=2,loop=0,seed=42,nour={},combat={},kiosk=false}
	var cases := [
		[{wins=1},[],[]],
		[{seenD=[0.0,2.0,99,"5",2]},[0,2],[]],
		[{district_progress={"4":["delivered"],"1":["delivered"],"2":["discovered"]}},[1,2],[1]],
		[{route_journal={"11":{gateway=10,cards=[]}}},[],[]],
		[{route_journal={"signal":{gateway=2,cards=[["teta","en","ar","radio"]]}}},[3],[3]],
		[{suspend=old_snapshot},[],[]],
	]
	for item in cases:
		save.meta = {noor=19,lv={}}
		save.meta.merge(item[0],true)
		before = save.meta.duplicate(true)
		var d: Dictionary = save.route_discovery()
		check(P.valid_discovery(d) and d.legacy_open and P.available_ids(d) == range(14) and d.visited_ids == item[1] and d.delivered_ids == item[2] and save.meta == before, "Route discovery: conservative legacy migration %s" % str(item[0].keys()))
	var old_profile := {noor=19,noorAll=50,lv={stick=2},wins=3,seenD=[2],route_journal={"12":{gateway=9,cards=[]}},suspend=old_snapshot,log=[{score=1200}]}
	save.meta = old_profile.duplicate(true)
	check(save.init_route_discovery() == OK, "Route discovery: established profile migration persists")
	var untouched: Dictionary = save.meta.duplicate(true)
	untouched.erase("route_discovery")
	check(untouched == old_profile and save.route_discovery().legacy_open, "Route discovery: migration preserves legacy suspend, records and economy")
	save.meta = save._read_slot(0)
	check(save.route_discovery().legacy_open and save.route_discovery().visited_ids == [2] and save.route_discovery().delivered_ids.is_empty(), "Route discovery: grandfathered access survives reload without false deliveries")
	var daily := old_snapshot.duplicate(true)
	daily.run.daily = true
	var broken := old_snapshot.duplicate(true)
	broken.run.route = [0,2]
	var invalid_times := old_snapshot.duplicate(true)
	invalid_times.run.district_times = [INF]
	var invalid_policy := old_snapshot.duplicate(true)
	invalid_policy.run.route_policy = {v=99}
	for item in [{seenD=[0,99,"2"]},{suspend=daily},{suspend=broken},{suspend=invalid_times},{suspend=invalid_policy},{wins=-1},{route_journal={"11":{gateway=99,cards=[]}}}]:
		save.meta = {noor=0,lv={}}
		save.meta.merge(item,true)
		var d: Dictionary = save.route_discovery()
		check(P.valid_discovery(d) and not d.legacy_open and P.freeze(d).guided, "Route discovery: insufficient or malformed legacy evidence stays guided %s" % str(item.keys()))
	for malformed in [null,[],{v=2,intro_completed=true,legacy_open=true,visited_ids=[],delivered_ids=[]},{v=1,intro_completed=true,legacy_open=true,visited_ids=[0],delivered_ids=[2]}]:
		save.meta = {noor=19,lv={},wins=5,route_discovery=malformed}
		before = save.meta.duplicate(true)
		check(save.route_discovery().is_empty() and save.init_route_discovery() != OK and save.record_route_discovery(0,true) != OK and save.meta == before, "Route discovery: malformed explicit metadata never falls back to legacy")
	var fixture_paths := [save._slot_path(0),save._slot_path(1),save._slot_path(2),save.SET_PATH,blocker]
	for filename in fixture_paths:
		if FileAccess.file_exists(filename):
			DirAccess.remove_absolute(filename)
	DirAccess.remove_absolute(folder)
	save.PATH = original_path
	save.SET_PATH = original_settings_path
	save.current_slot = original_slot
	save.slot_revision = original_revision
	save.meta = original
