extends Node
## Random play: starts every district on many seeds (with each district event and El-Ghaffir), then mashes
## random inputs for a while and checks nothing breaks: no script errors (the run aborts on one), Abu Saree stays
## inside the level, and the state is one the game knows. Run from godot/:  godot --headless res://tests/fuzz_test.tscn
## Uses user://test_save.json, never your real save. Exits 0 when everything passes, 1 otherwise.

var fails := 0
var passes := 0
const STATES := ["play", "paused", "deliver", "kiosk", "dying", "over", "cut", "title"]

func check(ok: bool, what: String) -> void:
	if ok:
		passes += 1
	else:
		fails += 1
		print("  FAIL ", what)

func _stop_test_audio() -> void:
	for player in [Audio._a, Audio._b, Audio._old, Audio._old_b]:
		player.stop()
		player.stream = null
	for player in Audio._pool:
		player.stop()
		player.stream = null
	Audio._cache.clear()
	# AudioServer releases stopped playback references on its mix thread.
	OS.delay_msec(200)

func _log_memory_snapshot(label: String) -> void:
	print("MEMORY %s static=%d objects=%d resources=%d nodes=%d orphan_nodes=%d" % [
		label,
		int(Performance.get_monitor(Performance.MEMORY_STATIC)),
		int(Performance.get_monitor(Performance.OBJECT_COUNT)),
		int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)),
		int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	])

const RoutePolicy = preload("res://scripts/route_policy.gd")

func _walk_policy_offers(policy: Dictionary, prefix: Array, route_seed: int, night: int,
		final_signal: bool, coverage: Dictionary) -> void:
	var id: int = prefix[-1]
	var offers := RoutePolicy.offer(prefix, policy, route_seed, night)
	var fixture_key := "%d:%d:%s:%s" % [id, prefix.size(), policy.guided, final_signal]
	if not coverage.fixtures.has(fixture_key):
		coverage.fixtures[fixture_key] = {policy = policy, prefix = prefix, seed = route_seed,
			night = night, final_signal = final_signal, offers = offers}
	coverage.ids[id] = true
	check(not offers.is_empty() and offers.size() <= 2, "selector offers one or two doors for %s" % str(prefix))
	for door in offers:
		check(RoutePolicy.can_select(prefix, policy, route_seed, night, door),
			"selector accepts its own door for %s" % str(prefix))
		if door.to == null:
			coverage.lengths[prefix.size()] = true
			coverage.endings["signal" if final_signal else str(id)] = true
			check(RoutePolicy.is_terminal(id) and prefix.size() in [3, 4, 5],
				"selector only ends at an eligible terminal after 3–5 districts")
		else:
			check(door.to not in prefix and prefix.size() < 5, "selector never backtracks or exceeds five stops")
			if door.to not in prefix and prefix.size() < 5:
				_walk_policy_offers(policy, prefix + [door.to], route_seed, night, door.final_signal, coverage)

func _check_policy_fixtures(main: Node) -> void:
	var guided := {v = 1, intro_completed = false, legacy_open = false, visited_ids = [], delivered_ids = []}
	var branching := {v = 1, intro_completed = true, legacy_open = true, visited_ids = [], delivered_ids = []}
	var coverage := {fixtures = {}, ids = {}, lengths = {}, endings = {}}
	_walk_policy_offers(RoutePolicy.freeze(guided), [0], 42, 0, false, coverage)
	for route_seed in range(1, 25):
		_walk_policy_offers(RoutePolicy.freeze(branching), [0], route_seed, route_seed % 3, false, coverage)
	check(coverage.ids.size() == RoutePolicy.DISTRICT_COUNT, "physical door selector reaches all 14 district IDs")
	check(coverage.lengths.has_all([3, 4, 5]), "physical door selector permits nights of three, four and five stops")
	check(coverage.endings.has_all(["3", "7", "8", "11", "12", "13", "signal"]),
		"physical door selector reaches six terminal IDs and Last Call")
	for fixture in coverage.fixtures.values():
		main.new_run(fixture.seed, false)
		main.loop = fixture.night
		var id: int = fixture.prefix[-1]
		main.di = id
		main.run.stage = fixture.prefix.size() - 1
		main.run.route = fixture.prefix.duplicate()
		main.run.route_policy = fixture.policy.duplicate(true)
		main.run.route_doors = []
		main.run.final_signal = fixture.final_signal
		main.run.far_exits = true
		main.run.varied_rooms = true
		main.run.crossroads = true
		main.start_district(false)
		var exits: Array = main.room.lv.get("exits", [])
		var expected: Array = fixture.offers
		var matches: bool = main.run.route_doors == expected and exits.size() == expected.size()
		if matches:
			for index in exits.size():
				matches = matches and main._policy_descriptor_matches(exits[index], expected[index])
		check(matches, "generated exits match selector at district %d stage %d variant %s" %
			[id, main.run.stage, fixture.final_signal])
		for frame in 60:
			main._physics_process(1.0 / 120)
		var bounds: Dictionary = main.room.lv.bounds
		check(main.nour.x > bounds.x0 - 50 and main.nour.x < bounds.x1 + 50 and main.nour.y < bounds.y1 + 200,
			"policy spawn stays inside generated district %d" % id)
		await get_tree().process_frame
		check(int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)) == 0,
			"policy fixture releases queued nodes")
	print("POLICY COVERAGE districts=%d lengths=%s endings=%s generated_fixtures=%d" %
		[coverage.ids.size(), str(coverage.lengths.keys()), str(coverage.endings.keys()), coverage.fixtures.size()])

func _ready() -> void:
	Save.PATH = "user://test_save.json"
	Save.SET_PATH = "user://test_settings.cfg"
	Save.meta = {noor = 0, lv = {}, bossSeen = 1, ghaffirSeen = 1, story = ["city"]}
	# The fuzz workload checks gameplay state, not audio playback; keep the asynchronous audio server out of its memory profile.
	Save.settings.music = 0
	Save.settings.sfx = 0
	var main: Node = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	var main_ref: WeakRef = weakref(main)
	await get_tree().process_frame
	main.menus.close()
	await get_tree().process_frame
	_stop_test_audio()
	check(int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)) == 0, "fuzz fixture releases the title menu before memory profiling")
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	var P = main.nour
	var seen := {}   # what the random play ran into, printed at the end
	var weapons := ["stick", "kettle", "broom", "pan", "fanous", "matwa", "senga", "kazlak", "saforya", "maqroota", "seif", "ali", "motaaded", "signal_mirror"]
	var throws := ["slipper", "cracker", "ball", "qulla", "bricks", "molotov", "pepsi", "kanzaya", "thread_spool"]
	print("Fuzz: %d districts × 6 seeds × 4 events, 12 s of random input each" % main.data.districts.size())
	for sd in [3, 7, 11, 42, 99, 1234]:
		for d in main.data.districts.size():
			for ev in ["", "power", "wedding", "match"]:
				main.new_run(sd, false)
				var crossroads: bool = (sd + d) % 2 == 0
				main.run.far_exits = crossroads
				main.run.varied_rooms = crossroads
				main.run.crossroads = crossroads
				main.di = d
				main.loop = 1 if (d == 3 and sd % 2 == 1) else 0   # some Giza runs on night 2, to meet En-Nadaha
				main.run.stage = 0 if d == 0 else (2 if d == 3 else 1)
				main.start_district(false)
				main.room.lv.event = "ramadan" if ev == "wedding" and sd % 2 == 0 else ("rain" if ev == "match" and sd % 2 == 0 else ev)   # even seeds play Ramadan night and rain instead of the wedding and the match
				main._iftar_t = 4.0   # and the iftar cannon booms early
				main._goal_t = 3.0   # on match night, a goal (and its freeze and fireworks) early in the 12 s
				P.perks.pigeon = rng.randf() < 0.5
				P.weapon = weapons[rng.randi_range(0, weapons.size() - 1)]
				P.weapon_alt = throws[rng.randi_range(0, throws.size() - 1)]
				main.menus.close()
				main.state = "play"
				var where := "district %d seed %d event '%s'" % [d, sd, main.room.lv.event]
				if main.loop == 1 and main.room.lv.get("boss_pending", false):   # meet En-Nadaha straight away
					var bb: Dictionary = main.room.lv.door.bld
					P.place(Vector2(bb.x + 200, bb.top - P.H - 1))
					main.combat.spawn_boss()
				if main.room.lv.get("mid_pending", false):   # meet El-Ghaffir straight away
					var dr: Dictionary = main.room.lv.door
					P.place(Vector2(dr.x - 120, dr.y + dr.h - P.H - 1))
				for i in 12 * 120:
					if i % 20 == 0:
						P.inp.left = rng.randf() < 0.3
						P.inp.right = not P.inp.left and rng.randf() < 0.6
						P.inp.jump = rng.randf() < 0.3
						if P.inp.jump: P.on_jump()
						if rng.randf() < 0.4: main.combat.on_attack()
						if rng.randf() < 0.08: P.on_dash()
						if rng.randf() < 0.05: main.combat.on_attack(1)
						if rng.randf() < 0.03: main.combat.on_skill()
					P.hp = maxi(P.hp, 40)   # keep going: this is about errors, not survival
					main._physics_process(1.0 / 120)
					if main.combat.boss != null: seen[main.combat.boss.type] = true
					for e in main.combat.lv.enemies:
						if e.state == "wind": seen[e.type + " attacks"] = true
					if P.wrap > 0: seen["wrapped"] = true
					if main.state != "play":
						main.menus.close()
						main.state = "play"
				var b: Dictionary = main.room.lv.bounds
				check(P.x > b.x0 - 50 and P.x < b.x1 + 50 and P.y < b.y1 + 200, where + ": Abu Saree stays inside the level (%d, %d)" % [P.x, P.y])
				check(STATES.has(main.state), where + ": a known state")
				var bad: Array = main.combat.lv.enemies.filter(func(e): return not e.dead and (is_nan(e.x) or is_nan(e.y)))
				check(bad.is_empty(), where + ": no afreet with a broken position")
				# Flush queued menu/control deletions from this simulation before measuring the next cycle.
				await get_tree().process_frame
				check(int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)) == 0, where + ": queued menu/control nodes are released before the next cycle")
				_log_memory_snapshot("seed %d district %d event %s" % [sd, d, ev])
	await _check_policy_fixtures(main)
	print("Ran into: ", ", ".join(seen.keys()))
	check(seen.has("watch"), "El-Ghaffir showed up during random play")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_save.json"))
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_settings.cfg"))
	_stop_test_audio()
	main.free()
	await get_tree().process_frame
	check(main_ref.get_ref() == null, "the fuzz test releases its main scene before exit")
	print("\n%d passed, %d failed" % [passes, fails])
	get_tree().quit(1 if fails else 0)
