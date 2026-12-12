extends Node
## Phase 4 test: plays the run loop through the real main scene, with the autoloads (Lang, Controls, Save).
## Run from godot/:  godot --headless res://tests/flow_test.tscn
## It uses user://test_save.json, never your real save. Exits 0 when everything passes, 1 otherwise.

var fails := 0
var passes := 0

func check(ok: bool, what: String) -> void:
	if ok:
		passes += 1
		print("  ok   ", what)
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

func _test_round91_ticket_recovery_boundaries(main: Node, usher: Dictionary, partner: Dictionary) -> void:
	var previous := usher.duplicate()
	var recovery: float = preload("res://scripts/district_afareet.gd").TICKET_RECOVERY
	# Use a zero-origin clock to isolate the exact threshold from floating-point subtraction.
	usher.last_cast = 0.0
	usher.cd = 2.1
	usher.state = "rewind"
	usher.t = recovery - 0.001
	usher.anim = usher.t
	main.combat._update_ticket_usher(usher, usher.x + 58.0, usher.ticket_floor - 30.0)
	check(usher.state == "rewind" and not main.combat._ticket_partner_can_attack(partner), "Round 91: ticket recovery protects the player just before the boundary")
	usher.t = recovery
	usher.anim = recovery
	main.combat._update_ticket_usher(usher, usher.x + 58.0, usher.ticket_floor - 30.0)
	check(usher.state == "idle" and main.combat._ticket_partner_can_attack(partner), "Round 91: ticket recovery releases the partner exactly at the boundary")
	usher.clear()
	usher.merge(previous)

func _test_round91_express_boundaries(main: Node) -> void:
	var previous_run: Dictionary = main.run
	var previous_coins: int = main.nour.coins
	main.run = previous_run.duplicate(true)
	main.run.stage = 1
	for c in [
		{far = false, factor = 1.0, extra = 0.0, outcome = "on_time", coins = 25, label = "at the deadline"},
		{far = false, factor = 1.0, extra = 0.001, outcome = "late", coins = 0, label = "just after the deadline"},
		{far = true, factor = 0.7, extra = 0.0, outcome = "on_time", coins = 35, label = "at the far-exit 70% threshold"},
		{far = true, factor = 0.7, extra = 0.001, outcome = "on_time", coins = 25, label = "just after the far-exit 70% threshold"}
	]:
		main.run.far_exits = c.far
		main.run.shift = {kind = "express", started = 0.0}
		main.run.time = main._express_deadline() * c.factor + c.extra
		main.nour.coins = 0
		main._settle_shift()
		check(main.run.shift.outcome == c.outcome and main.nour.coins == c.coins, "Round 91: Express %s awards %d coins and records %s" % [c.label, c.coins, c.outcome])
	main.run = previous_run
	main.nour.coins = previous_coins

func _test_round91_supply_skip(main: Node) -> void:
	var previous_run: Dictionary = main.run
	var previous_hp = main.nour.hp
	var previous_trail = main.nour.trail
	var previous_flasks = main.nour.flasks
	main.run = previous_run.duplicate(true)
	main.run.stage = 1
	main.run.shift = {kind = "supplies", picked_up = false}
	main._settle_shift()
	check(main.run.shift.outcome == "skipped", "Round 91: an uncollected Supplies cache records skipped")
	main.run.stage = 2
	main.nour.hp = 20
	main.nour.trail = 20
	main.nour.flasks = 0
	main._prepare_shift_entry()
	check(main.nour.hp == 20 and main.nour.flasks == 0 and main.nour.trail == 20, "Round 91: skipped Supplies grants no finale aid")
	main._prepare_shift_entry()
	check(main.nour.hp == 20 and main.nour.flasks == 0 and main.nour.trail == 20, "Round 91: re-entering the finale still grants no skipped Supplies aid")
	main.run = previous_run
	main.nour.hp = previous_hp
	main.nour.trail = previous_trail
	main.nour.flasks = previous_flasks

func _test_round91_invalid_suspend_numbers(main: Node) -> void:
	var valid: Dictionary = Save.meta.suspend
	check(main.can_continue(), "Round 91: baseline Continue snapshot is valid")
	Save.meta.suspend = valid.duplicate(true)
	Save.meta.suspend.di = NAN
	check(not main.can_continue(), "Round 91: Continue rejects a NaN district ID")
	Save.meta.suspend = valid.duplicate(true)
	Save.meta.suspend.loop = INF
	check(not main.can_continue(), "Round 91: Continue rejects an infinite night")
	for invalid_time in [NAN, INF, -INF]:
		Save.meta.suspend = valid.duplicate(true)
		Save.meta.suspend.run.district_times = [invalid_time]
		check(not main.can_continue(), "Round 91: Continue rejects non-finite district time %s" % str(invalid_time))
	Save.meta.suspend = valid
	check(main.can_continue(), "Round 91: valid Continue snapshot is restored")

func _test_round92_policy_lifecycle(main: Node) -> void:
	var required := ["_begin_policy_night", "_policy_active", "_policy_prefix", "_policy_terminal", "_validate_policy_snapshot", "_policy_offers"]
	var api_ok := true
	for method in required:
		api_ok = api_ok and main.has_method(method)
	check(api_ok, "Round 92 Task 4: the policy lifecycle API exists")
	if not api_ok:
		return
	var P = preload("res://scripts/route_policy.gd")
	var old_path: String = Save.PATH
	var old_settings_path: String = Save.SET_PATH
	var old_meta: Dictionary = Save.meta.duplicate(true)
	var old_slot: int = Save.current_slot
	var old_run: Dictionary = main.run.duplicate(true)
	var old_di: int = main.di
	var old_loop: int = main.loop
	var old_seed: int = main.seed_value
	var old_state: String = main.state
	var old_practice: bool = main.practice
	var folder := "user://round92_policy_test_%d" % OS.get_process_id()
	var absolute_folder := ProjectSettings.globalize_path(folder)
	check(DirAccess.make_dir_recursive_absolute(absolute_folder) == OK, "Round 92 Task 4: isolated lifecycle save directory")
	Save.PATH = folder + "/profile.json"
	Save.SET_PATH = folder + "/settings.cfg"
	Save.current_slot = 0
	Save.meta = {noor = 0, lv = {}}
	main.practice = false
	main.new_run(42, false)
	var begin_error: Error = main._begin_policy_night()
	check(begin_error == OK and main._policy_active(), "Round 92 Task 4: a fresh normal night explicitly freezes guided policy")
	check(main._policy_prefix() == [0] and main.run.route == [0] and main.run.stage == 0 and main.di == 0,
		"Round 92 Task 4: the guided prefix starts at Downtown without legacy placeholders")
	var guided_offers: Array = main._policy_offers()
	check(guided_offers.size() == 1 and guided_offers[0].to == 1 and guided_offers[0].contract == "",
		"Round 92 Task 4: guided Downtown exposes one Islamic Cairo door without a contract")
	main.run.live = true
	main.start_district(false)
	var physical: Array = main.room.lv.exits
	check(physical.size() == 1 and physical[0].to == 1 and physical[0].contract == "" and main.run.route_doors == guided_offers,
		"Round 92 Task 4: the generated physical door matches the frozen descriptor")
	var guided_snapshot: Dictionary = Save.meta.get("suspend", {})
	check(main.can_continue() and main._validate_policy_snapshot(guided_snapshot),
		"Round 92 Task 4: the post-generation active snapshot is safe to Continue")
	var stray_marker: Dictionary = guided_snapshot.duplicate(true)
	stray_marker.route_doors = []
	Save.meta.suspend = stray_marker
	check(not main.can_continue(), "Round 92 Task 4: stray top-level policy markers cannot fall through to legacy Continue")
	Save.meta.suspend = guided_snapshot
	var forged_policy: Dictionary = guided_snapshot.run.route_policy.duplicate(true)
	forged_policy.guided = false
	forged_policy.delivered_at_start = [2]
	forged_policy.allowed_ids = [0, 1, 2, 3, 4, 10, 11]
	var forged_snapshot: Dictionary = guided_snapshot.duplicate(true)
	forged_snapshot.run.route_policy = forged_policy
	forged_snapshot.run.route_doors = P.offer([0], forged_policy, 42, 0)
	check(P.valid_policy(forged_policy) and not main._validate_policy_snapshot(forged_snapshot),
		"Round 92 Task 4: internally consistent forged unlocks still fail against the saved profile")
	var frozen: Dictionary = main.run.route_policy.duplicate(true)
	var frozen_offers: Array = main.run.route_doors.duplicate(true)
	var duplicate_begin: Error = main._begin_policy_night()
	check(duplicate_begin == ERR_INVALID_PARAMETER and main.run.route_policy == frozen and main.run.route == [0],
		"Round 92 Task 4: an active policy cannot be reinitialized to erase its route")
	check(Save.record_route_discovery(3, true, true) == OK and Save.record_route_discovery(2, true) == OK,
		"Round 92 Task 4: isolated profile receives later discovery without changing this night's policy")
	var delivered_profile: Dictionary = Save.route_discovery().duplicate(true)
	check(Save.record_route_discovery(3, true, true) == OK and Save.record_route_discovery(2, true) == OK and Save.route_discovery() == delivered_profile,
		"Round 92 Task 4: repeated entry and delivery events are idempotent")
	check(main.can_continue(), "Round 92 Task 4: a frozen Continue snapshot survives later profile unlocks")
	main.continue_run()
	check(main._policy_active() and main.run.route_policy == frozen and main.run.route == [0] and main.run.route_doors == frozen_offers,
		"Round 92 Task 4: Continue restores the frozen policy, prefix and offers")
	main.loop = 2
	main.start_district(false)
	var replay_policy: Dictionary = main.run.route_policy.duplicate(true)
	var replay_offers: Array = main.run.route_doors.duplicate(true)
	main._on_died("afareet")
	check(main._policy_active() and Save.route_discovery() == delivered_profile and not Save.meta.has("suspend"),
		"Round 92 Task 4: death clears the suspended run without rolling back persistent discovery")
	main.replay()
	check(main.loop == 2 and main.seed_value == 42 and main.run.route_policy == replay_policy and main.run.route == [0] and main.run.route_doors == replay_offers,
		"Round 92 Task 4: Replay retains this night's frozen policy, seed and loop")
	main.new_run(42, false)
	var fresh_error: Error = main._begin_policy_night()
	check(fresh_error == OK and not main.run.route_policy.guided and 10 in main.run.route_policy.allowed_ids and 11 in main.run.route_policy.allowed_ids,
		"Round 92 Task 4: a subsequent new night freezes newly earned profile eligibility")
	main.run.live = true
	main.start_district(false)
	var later_snapshot: Dictionary = Save.meta.get("suspend", {})
	check(main.can_continue() and main._validate_policy_snapshot(later_snapshot),
		"Round 92 Task 4: a later-night snapshot validates JSON-normalized delivered eligibility")
	var progressed_discovery: Dictionary = Save.route_discovery().duplicate(true)
	var all_discovery := {v = 1, intro_completed = false, legacy_open = true, visited_ids = [], delivered_ids = []}
	Save.meta.route_discovery = all_discovery.duplicate(true)
	var all_policy: Dictionary = P.freeze(all_discovery)
	var route := [0, 1, 2, 10, 11]
	check(P.valid_policy(all_policy) and not P.paths(route, all_policy).is_empty(),
		"Round 92 Task 4: the five-stop fixture is a valid terminal journey")
	var stage_zero_active: Dictionary = {}
	for stage in range(5):
		var prefix: Array = route.slice(0, stage + 1)
		var doors: Array = P.offer(prefix, all_policy, 42, 1)
		var times := []
		for _i in range(stage):
			times.append(20.0)
		var active_run := {daily = false, seed = 42, time = 90.0, delivered = stage, district_times = times,
			route = prefix, stage = stage, route_policy = all_policy.duplicate(true), route_doors = doors.duplicate(true), final_signal = false}
		var active := {v = 1, run = active_run, di = prefix[-1], loop = 1, seed = 42, nour = {}, combat = {}, kiosk = false}
		if stage == 0:
			stage_zero_active = active.duplicate(true)
		check(main._validate_policy_snapshot(active), "Round 92 Task 4: active snapshot validates at stage %d" % stage)
		if stage < 4:
			var selected: Dictionary = {}
			for descriptor in doors:
				if descriptor.get("to") != null:
					selected = descriptor
					break
			if not selected.is_empty():
				var kiosk_run: Dictionary = active_run.duplicate(true)
				kiosk_run.route = prefix + [int(selected.to)]
				kiosk_run.district_times.append(20.0)
				kiosk_run.delivered = stage + 1
				kiosk_run.final_signal = selected.final_signal
				var kiosk_snapshot: Dictionary = active.duplicate(true)
				kiosk_snapshot.run = kiosk_run
				kiosk_snapshot.kiosk = true
				check(main._validate_policy_snapshot(kiosk_snapshot), "Round 92 Task 4: kiosk snapshot validates after stage %d" % stage)
			else:
				check(false, "Round 92 Task 4: stage %d has a selectable kiosk destination" % stage)
		else:
			check(P.is_terminal(prefix[-1]) and doors.size() == 1 and doors[0].to == null,
				"Round 92 Task 4: stage four is a terminal with one null destination")
	var signal_policy: Dictionary = P.freeze(all_discovery, 3, true)
	var incoming: Array = P.offer([0, 1], signal_policy, 42, 1)
	var signal_offered := incoming.any(func(descriptor): return descriptor.to == 3 and descriptor.final_signal)
	var giza_run := {daily = false, seed = 42, time = 60.0, delivered = 2, district_times = [20.0, 20.0],
		route = [0, 1, 3], stage = 2, route_policy = signal_policy, route_doors = P.offer([0, 1, 3], signal_policy, 42, 1),
		final_signal = true}
	var giza_snapshot := {v = 1, run = giza_run, di = 3, loop = 1, seed = 42, nour = {}, combat = {}, kiosk = false}
	check(signal_offered and main._validate_policy_snapshot(giza_snapshot),
		"Round 92 Task 4: Last Call validates only when the frozen selector offered its Giza variant")
	var bad := stage_zero_active.duplicate(true)
	bad.run.route_policy.v = 99
	check(not main._validate_policy_snapshot(bad), "Round 92 Task 4: an unknown policy version fails closed")
	bad = stage_zero_active.duplicate(true)
	bad.run.route_policy.allowed_ids.append(13)
	check(not main._validate_policy_snapshot(bad), "Round 92 Task 4: forged unlocks cannot bypass the frozen policy")
	bad = stage_zero_active.duplicate(true)
	bad.run.route_doors[0].to = 13
	check(not main._validate_policy_snapshot(bad), "Round 92 Task 4: mutated or stale door descriptors are rejected")
	bad = stage_zero_active.duplicate(true)
	bad.run.time = NAN
	check(not main._validate_policy_snapshot(bad), "Round 92 Task 4: non-finite run time is rejected")
	bad = stage_zero_active.duplicate(true)
	bad.seed = INF
	check(not main._validate_policy_snapshot(bad), "Round 92 Task 4: non-finite snapshot seed is rejected")
	bad = stage_zero_active.duplicate(true)
	bad.loop = INF
	check(not main._validate_policy_snapshot(bad), "Round 92 Task 4: non-finite loop is rejected")
	bad = stage_zero_active.duplicate(true)
	bad.run.final_signal = true
	check(not main._validate_policy_snapshot(bad), "Round 92 Task 4: a non-Giza snapshot cannot carry the Last Call flag")
	bad = stage_zero_active.duplicate(true)
	bad.run.route = [0, -1]
	bad.kiosk = true
	check(not main._validate_policy_snapshot(bad), "Round 92 Task 4: a placeholder or unoffered kiosk route is rejected")
	bad = stage_zero_active.duplicate(true)
	bad.run.route_doors = {}
	check(not main._validate_policy_snapshot(bad), "Round 92 Task 4: malformed door arrays are rejected")
	bad = stage_zero_active.duplicate(true)
	bad.run.route = [0, 1, 0]
	bad.run.stage = 2
	bad.run.district_times = [20.0, 20.0]
	bad.run.delivered = 2
	bad.di = 0
	bad.run.route_doors = []
	check(not main._validate_policy_snapshot(bad), "Round 92 Task 4: repeated districts and illegal prefixes are rejected")
	# Full-scene lifecycle checks load the three existing campaign terminal generators.
	# Local rooftop terminals 7/8 remain covered by Task 3's explicit MazeGen layout tests.
	check(P.is_terminal(7) and P.is_terminal(8), "Round 92 Task 4: both local rooftop IDs remain terminal")
	var terminal_cases := [
		{route = [0, 1, 3], id = 3, final_signal = false, kind = "giza"},
		{route = [0, 1, 3], id = 3, final_signal = true, kind = "tower"},
		{route = [0, 2, 10, 11], id = 11, final_signal = false, kind = "regional"}
	]
	for item in terminal_cases:
		main.new_run(42, false)
		main.loop = 1 if item.final_signal else 0
		main.run.route_policy = signal_policy if item.final_signal else all_policy
		main.run.route = item.route.duplicate()
		main.run.stage = item.route.size() - 1
		main.run.delivered = item.route.size() - 1
		main.run.district_times = []
		for _time_index in range(item.route.size() - 1):
			main.run.district_times.append(20.0)
		main.di = item.id
		main.run.final_signal = item.final_signal
		main.run.route_doors = main._policy_offers()
		main.start_district(false)
		var exits: Array = main.room.lv.get("exits", [])
		var terminal_ok: bool = main._policy_terminal() and exits.size() == 1 and exits[0].get("to") == null
		if item.kind == "tower":
			terminal_ok = terminal_ok and main.room.lv.get("relays", []).size() == 3
		elif item.kind == "regional":
			terminal_ok = terminal_ok and main.room.lv.has("landscape")
		check(terminal_ok, "Round 92 Task 4: %s district %d uses its actual terminal generator" % [item.kind, item.id])
	Save.meta.route_discovery = progressed_discovery
	main.new_run(77, false)
	main.run.live = true
	main.start_district(false)
	var legacy_order: Array = main.room.lv.exits.map(func(door): return door.to)
	check(main.can_continue() and not main._policy_active(), "Round 92 Task 4: a legacy normal snapshot remains on the legacy validator")
	check(Save.record_route_discovery(4, true) == OK, "Round 92 Task 4: later profile unlock persists beside a legacy suspend")
	main.new_run(77, false)
	main.run.live = true
	main.start_district(false)
	var legacy_after_unlock: Array = main.room.lv.exits.map(func(door): return door.to)
	check(main.can_continue() and legacy_order == legacy_after_unlock,
		"Round 92 Task 4: legacy Continue and seeded door order survive profile unlock changes")
	main.new_run(78, true)
	var daily_begin: Error = main._begin_policy_night()
	check(daily_begin == ERR_INVALID_PARAMETER and not main._policy_active(),
		"Round 92 Task 4: Daily City cannot initialize the guided campaign")
	main.run.live = true
	main.start_district(false)
	check(main.can_continue() and main.run.daily and not main._policy_active(),
		"Round 92 Task 4: Daily City remains isolated on the legacy snapshot path")
	var before_practice_discovery: Dictionary = Save.route_discovery().duplicate(true)
	main.practice = true
	main.new_run(89, false)
	var practice_begin: Error = main._begin_policy_night()
	check(practice_begin == ERR_INVALID_PARAMETER and not main._policy_active() and Save.route_discovery() == before_practice_discovery,
		"Round 92 Task 5: practice runs cannot initialize or unlock the geography policy")
	main.practice = false
	var blocker := folder + "/not_directory"
	var blocker_file := FileAccess.open(blocker, FileAccess.WRITE)
	if blocker_file:
		blocker_file.store_string("block")
		blocker_file.close()
	Save.PATH = blocker + "/profile.json"
	Save.meta = {noor = 0, lv = {}}
	main.new_run(88, false)
	var route_before: Array = main.run.route.duplicate(true)
	var failed_begin: Error = main._begin_policy_night()
	check(failed_begin != OK and not main.run.has("route_policy") and main.run.route == route_before and not Save.meta.has("route_discovery"),
		"Round 92 Task 4: failed profile initialization blocks activation without mutating the run")
	for path in [folder + "/profile.json", Save._slot_path(0), Save._slot_path(1), Save._slot_path(2), Save.SET_PATH, blocker]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(absolute_folder)
	Save.PATH = old_path
	Save.SET_PATH = old_settings_path
	Save.current_slot = old_slot
	Save.meta = old_meta
	main.run = old_run
	main.di = old_di
	main.loop = old_loop
	main.seed_value = old_seed
	main.state = old_state
	main.practice = old_practice

func _test_round92_delivery_contracts(main: Node) -> void:
	var required := ["_policy_accept_delivery", "_policy_record_entry", "_policy_record_delivery"]
	var api_ok := true
	for method in required:
		api_ok = api_ok and main.has_method(method)
	check(api_ok, "Round 92 Task 5: delivery acceptance and discovery transaction helpers exist")
	var old_path: String = Save.PATH
	var old_settings_path: String = Save.SET_PATH
	var old_meta: Dictionary = Save.meta.duplicate(true)
	var old_slot: int = Save.current_slot
	var old_run: Dictionary = main.run.duplicate(true)
	var old_di: int = main.di
	var old_loop: int = main.loop
	var old_seed: int = main.seed_value
	var old_state: String = main.state
	var old_practice: bool = main.practice
	var old_hp: float = main.nour.hp
	var old_flasks: int = main.nour.flasks
	var old_coins: int = main.nour.coins
	var folder := "user://round92_delivery_test_%d" % OS.get_process_id()
	var absolute_folder := ProjectSettings.globalize_path(folder)
	check(DirAccess.make_dir_recursive_absolute(absolute_folder) == OK, "Round 92 Task 5: isolated delivery save directory")
	Save.PATH = folder + "/profile.json"
	Save.SET_PATH = folder + "/settings.cfg"
	Save.current_slot = 0
	Save.meta = {noor = 0, lv = {}, nickSeen = 1}
	main.practice = false
	main.new_run(42, false)
	check(main._begin_policy_night() == OK, "Round 92 Task 5: fresh guided night initializes")
	main.run.live = true
	main.start_district(false)
	var entry: Dictionary = Save.route_discovery()
	check(entry.visited_ids.has(0) and entry.delivered_ids.is_empty(),
		"Round 92 Task 5: actual Downtown entry records a visit but not a delivery")
	if api_ok:
		var door: Dictionary = main.room.lv.exits[0]
		var preview_lang: String = Lang.lang
		for language in ["en", "ar"]:
			Lang.lang = language
			var guided_preview: String = main.door_preview(door)
			check(not guided_preview.contains("Express") and not guided_preview.contains("إكسبريس") and not guided_preview.contains("+15") and not guided_preview.contains("+١٥"),
				"Round 92 Task 6: %s guided single-door preview does not promise an unavailable contract or bonus" % language)
		Lang.lang = preview_lang
		var flasks_at_entry: int = main.nour.flasks
		var forged_door: Dictionary = door.duplicate(true)
		forged_door.to = 3
		main._deliver(forged_door)
		check(main.run.delivered == 0 and main.run.route == [0] and main.nour.flasks == flasks_at_entry,
			"Round 92 Task 5: a forged unavailable destination cannot consume the physical door or award a delivery")
		var frozen_descriptors: Array = main.run.route_doors.duplicate(true)
		main.run.route_doors[0].to = 3
		main._deliver(door)
		check(main.run.delivered == 0 and main.run.route == [0] and main.nour.flasks == flasks_at_entry,
			"Round 92 Task 5: a stale frozen door descriptor is rejected without changing run state")
		main.run.route_doors = frozen_descriptors
		main.run.explore_delivery = false
		main.room.lv.boss_pending = false
		main.room.lv.mid_pending = false
		main.combat.boss = null
		main.nour.coins = 0
		main.nour.place(Vector2(door.zone.x + door.zone.w / 2.0 - main.nour.W / 2.0, door.zone.y + door.zone.h - main.nour.H - 1.0))
		var interacted: bool = main._try_delivery_door()
		var discovery_after: Dictionary = Save.route_discovery()
		check(interacted and main.state == "deliver" and main.run.delivered == 1,
			"Round 92 Task 5: a real generated guided exit accepts its legitimate delivery interaction")
		check(main.run.route.size() == 2 and main.run.route[0] == 0 and main.run.route[1] == 1,
			"Round 92 Task 5: guided delivery appends its selected next district to the route prefix")
		check(not main.run.has("shift") and main.nour.coins == 0,
			"Round 92 Task 5: the single guided door creates no Express/Supplies contract or first-Express bonus")
		check(discovery_after.visited_ids.has(0) and discovery_after.delivered_ids.has(0) and not discovery_after.intro_completed,
			"Round 92 Task 5: Downtown delivery is persisted exactly as delivered without completing the introduction")
		var delivered_count: int = main.run.delivered
		main._deliver(door)
		check(main.run.delivered == delivered_count,
			"Round 92 Task 5: a stale or duplicate delivery interaction cannot pay twice")
		main.nour.hp = 50.0
		main.nour.trail = 50.0
		main.nour.mana = 0.0
		main._after_deliver()
		var kiosk_labels: Array[Node] = main.menus._page_scroll.find_children("*", "Label", true, false)
		var delivery_label: String = main.menus.T("1 delivered this night", "1 توصيلات اتسلّمت الليلة")
		check(kiosk_labels.any(func(label): return label.text == delivery_label),
			"Round 92 Task 6: policy kiosk shows the actual delivery count without a predicted total")
		var kiosk_hp: float = main.nour.hp
		var kiosk_flasks: int = main.nour.flasks
		var kiosk_snapshot: Dictionary = Save.meta.suspend
		check(kiosk_hp == 75.0 and kiosk_snapshot.kiosk and kiosk_snapshot.nour.hp == kiosk_hp and kiosk_snapshot.run.get("policy_kiosk_settled", false),
			"Round 92 Task 5: kiosk healing and mana refill are checkpointed after settlement")
		main.continue_run()
		check(main.nour.hp == kiosk_hp and main.nour.flasks == kiosk_flasks and main.nour.mana == main.nour.mana_max,
			"Round 92 Task 5: Continue at a paid kiosk does not heal or refill twice")
		main._advance()
		main.start_district(false)
		var next_entry: Dictionary = Save.route_discovery()
		check(main.di == 1 and main.run.stage == 1 and main.run.route == [0, 1] and main.run.get("policy_entry_saved", false) and next_entry.visited_ids.has(1),
			"Round 92 Task 5: kiosk selection advances the prefix and records the next actual district entry")
		var guided_second_door: Dictionary = main.room.lv.exits[0]
		main.run.explore_delivery = false
		main.room.lv.boss_pending = false
		main.room.lv.mid_pending = false
		main.combat.boss = null
		main.nour.place(Vector2(guided_second_door.zone.x + guided_second_door.zone.w / 2.0 - main.nour.W / 2.0,
			guided_second_door.zone.y + guided_second_door.zone.h - main.nour.H - 1.0))
		var second_interacted: bool = main._try_delivery_door()
		var before_guided_terminal: Dictionary = Save.route_discovery()
		check(second_interacted and main.run.delivered == 2 and main.run.route == [0, 1, 3] and
			before_guided_terminal.delivered_ids.has(0) and before_guided_terminal.delivered_ids.has(1) and not before_guided_terminal.intro_completed,
			"Round 92 Task 5: guided Islamic Cairo delivery advances to Giza without completing the introduction early")
		main._after_deliver()
		main._advance()
		main.start_district(false)
		var guided_terminal: Dictionary = main.room.lv.exits[0]
		check(main._policy_terminal() and guided_terminal.get("to", null) == null,
			"Round 92 Task 5: the guided three-stop journey generates a real terminal Giza exit")
		main._deliver(guided_terminal)
		var guided_completion: Dictionary = Save.route_discovery()
		check(main.run.delivered == 3 and guided_completion.intro_completed and guided_completion.delivered_ids.has(3),
			"Round 92 Task 5: only the guided Giza terminal delivery completes the introduction")
	# Restore the harness-owned state and isolated profile.
	for path in [folder + "/profile.json", Save._slot_path(0), Save._slot_path(1), Save._slot_path(2), Save.SET_PATH]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(absolute_folder)
	Save.PATH = old_path
	Save.SET_PATH = old_settings_path
	Save.current_slot = old_slot
	Save.meta = old_meta
	main.run = old_run
	main.di = old_di
	main.loop = old_loop
	main.seed_value = old_seed
	main.state = old_state
	main.practice = old_practice
	main.nour.hp = old_hp
	main.nour.flasks = old_flasks
	main.nour.coins = old_coins

func _round92_make_save_blocker(path: String) -> bool:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string("not a directory")
	file.close()
	return true

func _test_round92_save_retry(main: Node) -> void:
	var old_path: String = Save.PATH
	var old_settings_path: String = Save.SET_PATH
	var old_meta: Dictionary = Save.meta.duplicate(true)
	var old_slot: int = Save.current_slot
	var old_run: Dictionary = main.run.duplicate(true)
	var old_di: int = main.di
	var old_loop: int = main.loop
	var old_seed: int = main.seed_value
	var old_state: String = main.state
	var old_practice: bool = main.practice
	var old_hp: float = main.nour.hp
	var old_trail: float = main.nour.trail
	var old_mana: float = main.nour.mana
	var old_flasks: int = main.nour.flasks
	var old_coins: int = main.nour.coins
	var folder := "user://round92_retry_test_%d" % OS.get_process_id()
	var absolute_folder := ProjectSettings.globalize_path(folder)
	check(DirAccess.make_dir_recursive_absolute(absolute_folder) == OK, "Round 92 Task 5: isolated retry save directory")
	Save.PATH = folder + "/profile.json"
	Save.SET_PATH = folder + "/settings.cfg"
	Save.current_slot = 0
	var blocker := folder + "/not_directory"
	check(_round92_make_save_blocker(blocker), "Round 92 Task 5: deterministic save-failure fixture")
	main.practice = false

	# A failed entry checkpoint must be retryable at the real delivery door.
	Save.meta = {noor = 0, lv = {}, nickSeen = 1}
	main.new_run(42, false)
	check(main._begin_policy_night() == OK, "Round 92 Task 5: entry-retry guided night initializes")
	main.run.live = true
	Save.PATH = blocker + "/profile.json"
	main.start_district(false)
	check(not main.run.get("policy_entry_saved", false) and Save.route_discovery().visited_ids.is_empty(),
		"Round 92 Task 5: failed entry persistence does not claim the district visit")
	var entry_door: Dictionary = main.room.lv.exits[0]
	main.run.explore_delivery = false
	main.room.lv.boss_pending = false
	main.room.lv.mid_pending = false
	main.combat.boss = null
	main.nour.place(Vector2(entry_door.zone.x + entry_door.zone.w / 2.0 - main.nour.W / 2.0,
		entry_door.zone.y + entry_door.zone.h - main.nour.H - 1.0))
	main._try_delivery_door()
	check(main.run.delivered == 0 and Save.route_discovery().delivered_ids.is_empty(),
		"Round 92 Task 5: delivery remains blocked while the entry checkpoint cannot be saved")
	Save.PATH = folder + "/profile.json"
	main._try_delivery_door()
	check(main.run.delivered == 1 and Save.route_discovery().visited_ids.has(0) and Save.route_discovery().delivered_ids.has(0),
		"Round 92 Task 5: the same door retries entry persistence and then commits the delivery")
	main._after_deliver()
	main._advance()
	main.start_district(false)
	main._on_died("afareet")
	check(Save.route_discovery().delivered_ids.has(0) and not Save.meta.has("suspend"),
		"Round 92 Task 5: death after a real delivery clears Continue but preserves the earned profile discovery")

	# A failed delivery transaction restores route, rewards and discovery before a safe retry.
	Save.meta = {noor = 0, lv = {}, nickSeen = 1}
	main.new_run(43, false)
	check(main._begin_policy_night() == OK, "Round 92 Task 5: delivery-retry guided night initializes")
	main.run.live = true
	Save.PATH = folder + "/profile.json"
	main.start_district(false)
	main.nour.flasks = 2
	var delivery_door: Dictionary = main.room.lv.exits[0]
	var flasks_before: int = main.nour.flasks
	var coins_before: int = main.nour.coins
	var route_before: Array = main.run.route.duplicate(true)
	Save.PATH = blocker + "/profile.json"
	main._deliver(delivery_door)
	check(main.run.delivered == 0 and main.run.route == route_before and
		main.nour.flasks == flasks_before and main.nour.coins == coins_before and
		Save.route_discovery().delivered_ids.is_empty() and Save.meta.suspend.run.delivered == 0,
		"Round 92 Task 5: failed delivery persistence rolls back route, rewards, discovery and suspend")
	Save.PATH = folder + "/profile.json"
	main._deliver(delivery_door)
	check(main.run.delivered == 1 and main.run.route.size() == 2 and
		main.nour.flasks == flasks_before + 1 and Save.route_discovery().delivered_ids.has(0),
		"Round 92 Task 5: retry commits the delivery and its normal flask exactly once")

	# A failed kiosk checkpoint cannot grant unsaved healing; a retry commits it once.
	main.nour.hp = 40.0
	main.nour.trail = 40.0
	main.nour.mana = 0.0
	Save.PATH = blocker + "/profile.json"
	main._after_deliver()
	check(main.nour.hp == 40.0 and main.nour.mana == 0.0 and not main.run.get("policy_kiosk_settled", false),
		"Round 92 Task 5: failed kiosk persistence rolls back healing and its settled flag")
	Save.PATH = folder + "/profile.json"
	main._show_kiosk()
	var healed_hp: float = main.nour.hp
	check(healed_hp == 65.0 and main.nour.mana == main.nour.mana_max and main.run.get("policy_kiosk_settled", false),
		"Round 92 Task 5: kiosk retry commits the ordinary heal and mana refill")
	main._show_kiosk()
	check(main.nour.hp == healed_hp, "Round 92 Task 5: a repeated paid kiosk cannot heal twice")

	# A Supplies pickup must remain available if its policy checkpoint cannot be written.
	var discovery := {v = 1, intro_completed = true, legacy_open = true, visited_ids = [0], delivered_ids = [0]}
	Save.meta = {noor = 0, lv = {}, nickSeen = 1, route_discovery = discovery.duplicate(true)}
	main.new_run(44, false)
	check(main._begin_policy_night() == OK, "Round 92 Task 5: Supplies persistence night initializes")
	main.run.live = true
	main.start_district(false)
	var supplies_door: Dictionary = main.room.lv.exits.filter(func(door): return door.contract == "supplies")[0]
	main._deliver(supplies_door)
	main._after_deliver()
	main.run.stage = 1
	main.di = int(main.run.route[1])
	main.run.policy_kiosk_settled = false
	main.run.policy_entry_saved = false
	main.start_district(false)
	var pickup: Dictionary = main.room.lv.get("shift_pickup", {})
	check(not pickup.is_empty(), "Round 92 Task 5: Supplies persistence fixture contains a physical cache")
	if not pickup.is_empty():
		main.nour.flasks = 0
		main.nour.place(Vector2(pickup.x + pickup.w / 2.0 - main.nour.W / 2.0,
			pickup.y + pickup.h / 2.0 - main.nour.H / 2.0))
		Save.PATH = blocker + "/profile.json"
		main._update_shift_pickup()
		check(not main.run.shift.get("picked_up", false) and main.nour.flasks == 0 and main.room.lv.has("shift_pickup"),
			"Round 92 Task 5: failed cache persistence restores pickup, flag and flask")
		Save.PATH = folder + "/profile.json"
		main._update_shift_pickup()
		check(main.run.shift.get("picked_up", false) and main.nour.flasks == 1 and not main.room.lv.has("shift_pickup"),
			"Round 92 Task 5: retry commits the Supplies cache and one flask")
		check(main.can_continue(), "Round 92 Task 5: a saved Supplies pickup has a valid Continue snapshot")
		main.continue_run()
		check(main.run.shift.get("picked_up", false) and main.nour.flasks == 1 and not main.room.lv.has("shift_pickup"),
			"Round 92 Task 5: Continue restores the cache without respawning or paying twice")

	main.new_run(45, false)
	main.run.shift = {kind = "express", outcome = "on_time", started = 12.0}
	check(main._begin_policy_night() == OK and not main.run.has("shift"),
		"Round 92 Task 5: a new night clears stale Express/Supplies contract state")
	# Restore the harness-owned state and isolated profile.
	for file_path in [folder + "/profile.json", Save._slot_path(0), Save._slot_path(1), Save._slot_path(2), Save.SET_PATH, blocker]:
		if FileAccess.file_exists(file_path):
			DirAccess.remove_absolute(file_path)
	DirAccess.remove_absolute(absolute_folder)
	Save.PATH = old_path
	Save.SET_PATH = old_settings_path
	Save.current_slot = old_slot
	Save.meta = old_meta
	main.run = old_run
	main.di = old_di
	main.loop = old_loop
	main.seed_value = old_seed
	main.state = old_state
	main.practice = old_practice
	main.nour.hp = old_hp
	main.nour.trail = old_trail
	main.nour.mana = old_mana
	main.nour.flasks = old_flasks
	main.nour.coins = old_coins

func _test_round92_contracts_and_local_terminals(main: Node) -> void:
	var P = preload("res://scripts/route_policy.gd")
	var old_path: String = Save.PATH
	var old_settings_path: String = Save.SET_PATH
	var old_meta: Dictionary = Save.meta.duplicate(true)
	var old_slot: int = Save.current_slot
	var old_run: Dictionary = main.run.duplicate(true)
	var old_di: int = main.di
	var old_loop: int = main.loop
	var old_seed: int = main.seed_value
	var old_state: String = main.state
	var old_practice: bool = main.practice
	var old_hp: float = main.nour.hp
	var old_trail: float = main.nour.trail
	var old_flasks: int = main.nour.flasks
	var old_coins: int = main.nour.coins
	var folder := "user://round92_contract_test_%d" % OS.get_process_id()
	var absolute_folder := ProjectSettings.globalize_path(folder)
	check(DirAccess.make_dir_recursive_absolute(absolute_folder) == OK, "Round 92 Task 5: isolated contract and terminal save directory")
	Save.PATH = folder + "/profile.json"
	Save.SET_PATH = folder + "/settings.cfg"
	Save.current_slot = 0
	var discovery := {v = 1, intro_completed = true, legacy_open = true, visited_ids = [0], delivered_ids = [0]}
	Save.meta = {noor = 0, lv = {}, nickSeen = 1, wins = 4, story = [], route_discovery = discovery.duplicate(true)}
	main.practice = false
	main.new_run(42, false)
	main.run.far_exits = true
	check(main._begin_policy_night() == OK, "Round 92 Task 5: an established profile freezes branching eligibility")
	var offers: Array = main._policy_offers()
	check(offers.size() == 2 and offers[0].contract == "express" and offers[1].contract == "supplies" and offers[0].to != offers[1].to,
		"Round 92 Task 5: two distinct Downtown destinations receive explicit Express and Supplies contracts")
	main.run.live = true
	main.start_district(false)
	var express_door: Dictionary = main.room.lv.exits.filter(func(door): return door.contract == "express")[0]
	var preview_lang: String = Lang.lang
	for door in main.room.lv.exits:
		_test_round92_route_preview(main, door, 0 if door.contract == "express" else 1)
		for language in ["en", "ar"]:
			Lang.lang = language
			var district: Dictionary = main.data.districts[door.to]
			var destination: String = district.name if language == "en" else district.ar
			check(main.door_preview(door).begins_with(destination + " · "),
				"Round 92 Task 6: %s branch preview names the offered destination" % language)
	Lang.lang = preview_lang
	main.run.explore_delivery = false
	main.room.lv.boss_pending = false
	main.room.lv.mid_pending = false
	main.combat.boss = null
	main.nour.coins = 0
	main.nour.place(Vector2(express_door.zone.x + express_door.zone.w / 2.0 - main.nour.W / 2.0, express_door.zone.y + express_door.zone.h - main.nour.H - 1.0))
	var express_interacted: bool = main._try_delivery_door()
	check(express_interacted and main.run.shift.kind == "express" and main.nour.coins == 15,
		"Round 92 Task 5: choosing the Express descriptor starts that contract and awards its loop-zero +15 once")
	main._after_deliver()
	main._advance()
	main.start_district(false)
	var started: float = main.run.shift.started
	var deadline: float = main._express_deadline()
	main.run.time = started + deadline * 0.7
	main.nour.coins = 15
	main._settle_shift()
	main._settle_shift()
	check(main.run.shift.outcome == "on_time" and main.nour.coins == 50,
		"Round 92 Task 5: Express settles +25 and the eligible far-exit +10 once at the first post-Downtown delivery")
	main.new_run(42, false)
	main.run.far_exits = true
	check(main._begin_policy_night() == OK, "Round 92 Task 5: a separate Supplies branch initializes")
	main.run.live = true
	main.start_district(false)
	var supplies_door: Dictionary = main.room.lv.exits.filter(func(door): return door.contract == "supplies")[0]
	main.run.explore_delivery = false
	main.room.lv.boss_pending = false
	main.room.lv.mid_pending = false
	main.combat.boss = null
	main.nour.coins = 0
	main.nour.place(Vector2(supplies_door.zone.x + supplies_door.zone.w / 2.0 - main.nour.W / 2.0, supplies_door.zone.y + supplies_door.zone.h - main.nour.H - 1.0))
	var supplies_interacted: bool = main._try_delivery_door()
	check(supplies_interacted and main.run.shift.kind == "supplies" and main.nour.coins == 0,
		"Round 92 Task 5: choosing Supplies starts the cache contract without Express coins")
	# Aid is based on the actual terminal, not the old fixed third slot.
	var all_policy: Dictionary = P.freeze(discovery)
	var route_cases := [
		{route = [0, 1, 3], stage = 2, id = 3},
		{route = [0, 4, 5, 13], stage = 3, id = 13},
		{route = [0, 1, 2, 10, 11], stage = 4, id = 11}
	]
	for item in route_cases:
		main.run = {seed = 42, daily = false, live = false, stage = item.stage, route = item.route.duplicate(),
			route_policy = all_policy.duplicate(true), route_doors = [], shift = {kind = "supplies", outcome = "stocked", picked_up = true}}
		main.seed_value = 42
		main.loop = 1
		main.di = item.id
		var terminal_door := {to = null}
		for language in ["en", "ar"]:
			Lang.lang = language
			var marker := "Final delivery" if language == "en" else "آخر تسليم"
			check(main.door_preview(terminal_door) == main.door_destination(terminal_door) + " · " + marker,
				"Round 92 Task 6: %s district %d labels its terminal delivery" % [language, item.id])
		Lang.lang = preview_lang
		main.nour.hp = 20.0
		main.nour.trail = 20.0
		main.nour.flasks = 0
		main._prepare_shift_entry()
		check(main.nour.hp == 55.0 and main.nour.flasks == 1 and main.run.shift.aid_delivered,
			"Round 92 Task 5: Supplies aid is delivered once on the actual terminal at stage %d" % item.stage)
		main._prepare_shift_entry()
		check(main.nour.hp == 55.0 and main.nour.flasks == 1,
			"Round 92 Task 5: terminal re-entry does not repeat Supplies aid at stage %d" % item.stage)
	# A nonterminal stage two in a five-stop route must not receive the old finale aid.
	main.run = {seed = 42, daily = false, live = false, stage = 2, route = [0, 1, 2, 10, 11],
		route_policy = all_policy.duplicate(true), route_doors = [], shift = {kind = "supplies", outcome = "stocked", picked_up = true}}
	main.seed_value = 42
	main.loop = 1
	main.di = 2
	main.nour.hp = 20.0
	main.nour.trail = 20.0
	main.nour.flasks = 0
	main._prepare_shift_entry()
	check(main.nour.hp == 20.0 and main.nour.flasks == 0 and not main.run.shift.get("aid_delivered", false),
		"Round 92 Task 5: a nonterminal middle stop receives no premature Supplies aid")
	var signal_policy: Dictionary = P.freeze(discovery, 3, true)
	main.new_run(42, false)
	main.run.route_policy = signal_policy
	main.run.route = [0, 1, 3]
	main.run.stage = 2
	main.run.live = true
	main.run.delivered = 2
	main.run.district_times = [20.0, 20.0]
	main.run.time = 40.0
	main.run.final_signal = true
	main.run.shift = {kind = "express", outcome = "on_time"}
	main.di = 3
	main.loop = 1
	main.run.route_doors = main._policy_offers()
	main.start_district(false)
	check(main.room.lv.has("relays") and main.room.lv.relays_lit == 1 and main.room.lv.relays[0].lit,
		"Round 92 Task 5: only the on-time Last Call terminal pre-lights its first relay")
	main.room.lv.relays[0].lit = false
	main.room.lv.relays_lit = 0
	main.room.lv.tower_guard.dead = false
	main.run.explore_delivery = false
	var signal_door: Dictionary = main.room.lv.exits[0]
	main.nour.place(Vector2(signal_door.zone.x + signal_door.zone.w / 2.0 - main.nour.W / 2.0, signal_door.zone.y + signal_door.zone.h - main.nour.H - 1.0))
	var guard: Dictionary = main.room.lv.tower_guard
	main.combat.boss = guard  # Match the rendered encounter after the guardian wakes.
	var guard_glow := Rect2(guard.x + 32 - 140, guard.y + 30 - 140, 280, 280)
	main.lights._glows.clear()
	main.lights._collect_glows(guard_glow)
	check(main.lights._glows.any(func(glow): return glow[0] == guard_glow),
		"Round 92 Task 7: the Last Call guardian has a glow without a boss phase")
	main.hud._card_t = main.hud._card_len
	main.hud._process(0.0)
	var terminal_prompt: Label = main.hud.door_action
	var before_boss_name := terminal_prompt.visible
	for glyph in terminal_prompt.text.length():
		var bounds: Rect2 = terminal_prompt.get_character_bounds(glyph)
		if bounds.has_area():
			before_boss_name = before_boss_name and terminal_prompt.position.y + bounds.end.y < 430.0
	check(before_boss_name, "Round 92 Task 7: terminal prompt stays clear of the boss name and health bar")
	var signal_before: int = main.run.delivered
	main._try_delivery_door()
	check(main.run.delivered == signal_before, "Round 92 Task 5: Last Call refuses delivery while relays remain untuned")
	main.room.lv.relays_lit = main.room.lv.relays.size()
	main.room.lv.tower_guard.dead = false
	main._try_delivery_door()
	check(main.run.delivered == signal_before, "Round 92 Task 5: Last Call still requires the antenna guardian")
	main.room.lv.tower_guard.dead = true
	main._try_delivery_door()
	check(main.run.delivered == signal_before + 1, "Round 92 Task 5: Last Call accepts delivery after its relays and guardian gates")
	# Local rooftop terminals complete the night without borrowing Giza's story.
	for item in [
		{route = [0, 4, 5, 6, 7], id = 7},
		{route = [0, 4, 9, 8], id = 8}
	]:
		main.new_run(42, false)
		main.run.live = true
		main.run.route_policy = all_policy.duplicate(true)
		main.run.route = item.route.duplicate()
		main.run.stage = item.route.size() - 1
		main.run.delivered = main.run.stage
		main.run.district_times = []
		for _time_index in range(main.run.stage):
			main.run.district_times.append(20.0)
		main.run.time = float(main.run.stage) * 20.0
		main.di = item.id
		main.run.route_doors = main._policy_offers()
		main.start_district(false)
		var local_door: Dictionary = main.room.lv.exits[0]
		main.run.explore_delivery = false
		main.room.lv.boss_pending = false
		main.room.lv.mid_pending = false
		main.combat.boss = null
		main.nour.place(Vector2(local_door.zone.x + local_door.zone.w / 2.0 - main.nour.W / 2.0, local_door.zone.y + local_door.zone.h - main.nour.H - 1.0))
		var local_interacted: bool = main._try_delivery_door()
		var wins_before: int = int(Save.meta.get("wins", 0))
		check(local_interacted and main.can_continue(),
			"Round 92 Task 5: local terminal %d persists a valid delivered result checkpoint" % item.id)
		main.continue_run()
		check(main.state == "over" and main.menus.page == "over",
			"Round 92 Task 5: local rooftop terminal %d opens the existing result screen" % item.id)
		check(int(Save.meta.get("wins", 0)) == wins_before and not Save.meta.get("leila_rescued", false) and not Save.meta.get("route_journal", {}).has(str(item.id)),
			"Round 92 Task 5: local rooftop terminal %d grants no Giza rescue, ending win or journal ending" % item.id)
	var atlas_lang: String = Lang.lang
	var atlas_discovery: Dictionary = Save.route_discovery()
	Save.meta.route_discovery = {v = 1, intro_completed = true, legacy_open = false,
		visited_ids = [0, 2], delivered_ids = [0]}
	for language in ["en", "ar"]:
		Lang.lang = language
		main.menus.show_route_journal(main.menus.show_title, true)
		var labels: Array[Node] = main.menus._page_scroll.find_children("*", "Label", true, false)
		var buttons: Array[Node] = main.menus._page_scroll.find_children("*", "Button", true, false)
		check(not buttons.is_empty() and buttons[0].text == main.menus.T("Back", "رجوع"),
			"Round 92 Task 7: %s atlas first focus target is at the top" % language)
		for id in P.DISTRICT_COUNT:
			var district: Dictionary = main.data.districts[id]
			var title: String = district.name if language == "en" else district.ar
			check(labels.any(func(label): return label.text.begins_with(title + " · ")),
				"Round 92 Task 6: %s atlas shows district %d" % [language, id])
		var downtown: Dictionary = main.data.districts[0]
		var zamalek: Dictionary = main.data.districts[2]
		var delivered_text: String = main.menus.T(downtown.name, downtown.ar) + " · " + main.menus.T("Available", "متاحة") + " · " + main.menus.T("Delivered", "تم التسليم")
		var visited_text: String = main.menus.T(zamalek.name, zamalek.ar) + " · " + main.menus.T("Available", "متاحة") + " · " + main.menus.T("Visited", "اتزارت")
		check(labels.any(func(label): return label.text == delivered_text) and labels.any(func(label): return label.text == visited_text),
			"Round 92 Task 6: %s atlas distinguishes a visit from a delivery" % language)
		var alex: Dictionary = main.data.districts[11]
		var locked_title: String = main.menus.T(alex.name, alex.ar)
		check(labels.any(func(label): return label.text == locked_title + " · " + main.menus.T("Locked", "مقفولة")),
			"Round 92 Task 6: %s atlas marks Alexandria locked" % language)
		check(not buttons.any(func(button): return button.text == main.menus.T("Choose " + locked_title, "اختار " + locked_title)),
			"Round 92 Task 6: %s atlas offers no button for locked Alexandria" % language)
		check(buttons.any(func(button): return button.text == main.menus.T("Choose Last Call", "اختار اخر ندا")),
			"Round 92 Task 6: %s atlas offers reachable Last Call separately" % language)
	Lang.lang = atlas_lang
	var before_pick: Dictionary = main.run.duplicate(true)
	var before_loop: int = main.loop
	main.next_night(false, false, 11)
	main.pick_route(11)
	main.menus.show_routes()
	check(main.run == before_pick and main.loop == before_loop and main.menus.page == "route_journal",
		"Round 92 Task 6: locked preference and legacy fallback leave a policy run and its journal intact")
	Save.meta.route_discovery = atlas_discovery
	main.menus.show_route_journal(main.menus.show_title, true)
	var full_atlas: Array[Node] = main.menus._page_scroll.find_children("*", "Label", true, false)
	for kind in [main.menus.T("Local road", "طريق محلي"), main.menus.T("Highway shortcut", "اختصار على الطريق السريع"),
			main.menus.T("Regional transfer", "سفر بين المحافظات")]:
		check(full_atlas.any(func(label): return label.text.begins_with(kind + " → ")),
			"Round 92 Task 6: atlas labels connection type %s" % kind)
	main.next_night(false, true, 3)
	check(main.loop == before_loop + 1 and main.run.route == [0] and main.run.route_policy.preferred_terminal == 3
		and main.run.route_policy.requested_signal and not main.run.get("policy_terminal_delivered", false),
		"Round 92 Task 6: a reachable Last Call preference starts a new policy night with the variant frozen")
	var stats = preload("res://scenes/stats_view.gd")
	Save.meta.best = 999999
	Save.meta.daily = {}
	Save.meta.daily[main._today()] = 777777
	Save.meta.log = [{score = 900, daily = 0}, {score = 1000, daily = 1}]
	Save.meta.erase("best_route_v1")
	main.run.route = [0, 4, 5, 6, 7]
	main.run.stage = 4
	main.run.delivered = 8
	main.run.district_times = [11.0, 22.0, 33.0, 44.0]
	main.di = 7
	main.start_district(false)
	var raw_score: int = main.score()
	var score_lang: String = Lang.lang
	Lang.lang = "en"
	main._show_over(false)
	var history: Dictionary = Save.meta.log[-1]
	check(history.get("route_policy_version") == 1 and history.get("night_length") == 5 and history.delivered == 4,
		"Round 92 Task 6: stage-four death records four deliveries across five reached districts in the campaign log")
	check(history.score == raw_score and Save.meta.get("best_route_v1") == raw_score
		and Save.meta.best == 999999 and Save.meta.daily[main._today()] == 777777,
		"Round 92 Task 6: campaign best preserves the raw score and leaves legacy and Daily records intact")
	var receipt_labels: Array[Node] = main.menus._page_scroll.find_children("*", "Label", true, false)
	var expected_receipt := ["11.0 s", "22.0 s", "33.0 s", "44.0 s", "not delivered", "Campaign new best"]
	for line in expected_receipt:
		check(receipt_labels.any(func(label): return label.text == line), "Round 92 Task 6: death receipt shows %s" % line)
	check(stats.score_series(Save.meta.log, stats.ScoreMode.LEGACY).size() == 1
		and stats.score_series(Save.meta.log, stats.ScoreMode.DAILY).size() == 1
		and stats.score_series(Save.meta.log, stats.ScoreMode.CAMPAIGN).size() == 1,
		"Round 92 Task 6: stats charts keep campaign, legacy and Daily scores separate")
	Lang.lang = score_lang
	# Restore the harness-owned state and isolated profile.
	for file_path in [folder + "/profile.json", Save._slot_path(0), Save._slot_path(1), Save._slot_path(2), Save.SET_PATH]:
		if FileAccess.file_exists(file_path):
			DirAccess.remove_absolute(file_path)
	DirAccess.remove_absolute(absolute_folder)
	Save.PATH = old_path
	Save.SET_PATH = old_settings_path
	Save.current_slot = old_slot
	Save.meta = old_meta
	main.run = old_run
	main.di = old_di
	main.loop = old_loop
	main.seed_value = old_seed
	main.state = old_state
	main.practice = old_practice
	main.nour.hp = old_hp
	main.nour.trail = old_trail
	main.nour.flasks = old_flasks
	main.nour.coins = old_coins

func _test_round92_finale_gates(main: Node) -> void:
	var P = preload("res://scripts/route_policy.gd")
	var old_path: String = Save.PATH
	var old_settings_path: String = Save.SET_PATH
	var old_meta: Dictionary = Save.meta.duplicate(true)
	var old_slot: int = Save.current_slot
	var old_run: Dictionary = main.run.duplicate(true)
	var old_di: int = main.di
	var old_loop: int = main.loop
	var old_seed: int = main.seed_value
	var old_state: String = main.state
	var old_practice: bool = main.practice
	var folder := "user://round92_finale_gate_test_%d" % OS.get_process_id()
	var absolute_folder := ProjectSettings.globalize_path(folder)
	check(DirAccess.make_dir_recursive_absolute(absolute_folder) == OK, "Round 92 Task 5: isolated finale gate directory")
	Save.PATH = folder + "/profile.json"
	Save.SET_PATH = folder + "/settings.cfg"
	Save.current_slot = 0
	var discovery := {v = 1, intro_completed = true, legacy_open = true, visited_ids = [0], delivered_ids = [0]}
	Save.meta = {noor = 0, lv = {}, nickSeen = 1, wins = 0, story = [], route_discovery = discovery.duplicate(true), leila_rescued = false}
	var all_policy: Dictionary = P.freeze(discovery)
	main.practice = false
	# Regular Giza remains gated by its boss and keeps the first rescue.
	main.new_run(42, false)
	main.run.route_policy = all_policy.duplicate(true)
	main.run.route = [0, 1, 3]
	main.run.stage = 2
	main.run.delivered = 2
	main.run.district_times = [20.0, 20.0]
	main.run.time = 40.0
	main.run.live = true
	main.di = 3
	main.run.route_doors = main._policy_offers()
	main.start_district(false)
	var giza_door: Dictionary = main.room.lv.exits[0]
	main.run.explore_delivery = false
	main.room.lv.boss_pending = true
	main.room.lv.mid_pending = false
	main.combat.boss = null
	main.nour.place(Vector2(giza_door.zone.x + giza_door.zone.w / 2.0 - main.nour.W / 2.0,
		giza_door.zone.y + giza_door.zone.h - main.nour.H - 1.0))
	main._try_delivery_door()
	check(main.run.delivered == 2, "Round 92 Task 5: regular Giza cannot be delivered while its boss remains pending")
	main.room.lv.boss_pending = false
	main._try_delivery_door()
	check(main.run.delivered == 3 and main.can_continue(), "Round 92 Task 5: regular Giza accepts the saved terminal after its boss gate clears")
	main._after_deliver()
	check(main.state in ["cut", "over"] and Save.meta.wins == 1 and Save.meta.leila_rescued,
		"Round 92 Task 5: Giza retains its existing ending and first Leila rescue semantics")
	var giza_wins: int = int(Save.meta.wins)
	if main.can_continue():
		main.continue_run()
	check(int(Save.meta.wins) == giza_wins and main.state == "over",
		"Round 92 Task 5: Continue after a committed Giza story cannot count the same win twice")
	# Harbour's existing landmark requirement remains in force for a regional terminal.
	main.new_run(42, false)
	main.run.route_policy = all_policy.duplicate(true)
	main.run.route = [0, 2, 10, 11]
	main.run.stage = 3
	main.run.delivered = 3
	main.run.district_times = [20.0, 20.0, 20.0]
	main.run.time = 60.0
	main.run.live = true
	main.di = 11
	main.run.route_doors = main._policy_offers()
	main.start_district(false)
	var harbour_door: Dictionary = main.room.lv.exits[0]
	main.run.explore_delivery = false
	main.room.lv.boss_pending = false
	main.room.lv.mid_pending = false
	main.combat.boss = null
	main.room.lv.landmark.visited = false
	main.nour.place(Vector2(harbour_door.zone.x + harbour_door.zone.w / 2.0 - main.nour.W / 2.0,
		harbour_door.zone.y + harbour_door.zone.h - main.nour.H - 1.0))
	main._try_delivery_door()
	check(main.run.delivered == 3, "Round 92 Task 5: Harbour regional transfer still requires its landmark visit")
	main.room.lv.landmark.visited = true
	var harbour_guard: Dictionary = main.room.lv.get("finale_guard", {})
	check(not harbour_guard.is_empty() and not harbour_guard.dead,
		"Round 92 Task 5: Harbour retains its existing regional finale guardian")
	main._try_delivery_door()
	check(main.run.delivered == 3,
		"Round 92 Task 5: the Harbour guardian still blocks delivery after the landmark")
	if not harbour_guard.is_empty():
		harbour_guard.dead = true
	main._try_delivery_door()
	check(main.run.delivered == 4 and main.can_continue(),
		"Round 92 Task 5: Harbour regional transfer accepts its terminal after landmark and guardian gates")
	var regional_wins: int = int(Save.meta.wins)
	if main.run.get("policy_terminal_delivered", false):
		main._after_deliver()
	check(main.state in ["cut", "over"] and int(Save.meta.wins) == regional_wins + 1 and Save.meta.leila_rescued,
		"Round 92 Task 5: regional transfer retains its own ending without repeating the first rescue")
	var committed_wins: int = int(Save.meta.wins)
	if main.can_continue():
		main.continue_run()
	check(int(Save.meta.wins) == committed_wins and main.state == "over",
		"Round 92 Task 5: Continue after a committed regional story cannot count the same win twice")
	for file_path in [folder + "/profile.json", Save._slot_path(0), Save._slot_path(1), Save._slot_path(2), Save.SET_PATH]:
		if FileAccess.file_exists(file_path):
			DirAccess.remove_absolute(file_path)
	DirAccess.remove_absolute(absolute_folder)
	Save.PATH = old_path
	Save.SET_PATH = old_settings_path
	Save.current_slot = old_slot
	Save.meta = old_meta
	main.run = old_run
	main.di = old_di
	main.loop = old_loop
	main.seed_value = old_seed
	main.state = old_state
	main.practice = old_practice

func _test_round91_prop_guidance() -> void:
	var sections := preload("res://scripts/campaign_sections.gd")
	var trials := preload("res://scripts/district_trials.gd")
	var steam: Array = sections.STOPS[5]
	var hay: Array = sections.STOPS[6]
	var pump: Array = sections.PHOTO_STOPS[6]
	check(steam[2].contains("walk") and steam[3].contains("امشي"), "Round 91: Helwan stop directs a walking route instead of a steam launch (EN/AR)")
	check(hay[2].contains("landing") and hay[3].contains("النزلة"), "Round 91: El-Shobak stop describes a soft landing instead of a bounce (EN/AR)")
	check(pump[2].contains("Jump onto the loft deck") and pump[3].contains("نطّ على منصة الغيّة"), "Round 91: pump stop directs an ordinary jump onto the deck (EN/AR)")
	var vent_trial: Dictionary = trials.TRIALS[5]
	var hay_trial: Dictionary = trials.TRIALS[6]
	check(vent_trial.task[0].contains("while it blows") and vent_trial.task[1].contains("وهي بتنفّس"), "Round 91: Boiler roof teaches the actual active-vent objective (EN/AR)")
	check(hay_trial.task[0].contains("Land on the haystack") and hay_trial.task[1].contains("انزل على كومة القش"), "Round 91: Haystack lookout teaches the actual landing objective (EN/AR)")
	var achievement: Dictionary = Save.ACH.filter(func(item): return item.id == "local")[0]
	check(achievement.d[0].contains("heal") and achievement.d[0].contains("land on") and achievement.d[1].contains("رجّع صحتك") and achievement.d[1].contains("انزل على"), "Round 91: Local knowledge teaches healing and landing instead of removed boosts (EN/AR)")

func _test_round92_route_preview(main: Node, door: Dictionary, route: int) -> void:
	var old_run: Dictionary = main.run
	var old_loop: int = main.loop
	var old_lang: String = Lang.lang
	main.run = old_run.duplicate(true)
	for language in ["en", "ar"]:
		Lang.lang = language
		main.loop = 0
		main.run.delivered = 0
		main.run.daily = false
		main.run.far_exits = true
		var preview: String = main.door_preview(door)
		if route == 0:
			check("25" in preview and ("on time" in preview if language == "en" else "المعاد" in preview), "Round 92: %s Express explains the base timed reward" % language)
			check("+10" in preview and "70%" in preview, "Round 92: %s far-exit Express explains the extra 10 by 70%% of deadline" % language)
			check("15" in preview and ("now" in preview if language == "en" else "دلوقتي" in preview), "Round 92: %s first-night Express separates immediate 15" % language)
			main.run.far_exits = false
			preview = main.door_preview(door)
			check("25" in preview and not "+10" in preview and not "70%" in preview, "Round 92: %s non-far Express does not promise an unavailable bonus" % language)
			main.run.far_exits = true
			main.loop = 1
			preview = main.door_preview(door)
			check("25" in preview and not "15" in preview, "Round 92: %s later night omits first-night reward" % language)
			main.loop = 0
			main.run.delivered = 1
			preview = main.door_preview(door)
			check("25" in preview and not "15" in preview, "Round 92: %s repeat delivery omits first-night reward" % language)
		else:
			check(not "25" in preview and not "+10" in preview and not "15" in preview, "Round 92: %s Supplies does not advertise Express coins" % language)
			check(("collect" in preview.to_lower() and "flask" in preview) if language == "en" else ("لو" in preview and "جمع" in preview and "قارورة" in preview), "Round 92: %s Supplies makes flask conditional on cache collection" % language)
		main.run.daily = true
		check(main.door_preview(door) == main.door_destination(door), "Round 92: %s daily route %d omits contract preview" % [language, route])
	main.run = old_run
	main.loop = old_loop
	Lang.lang = old_lang

func _test_round92_door_layout(main: Node, route: int) -> void:
	var old_lang: String = Lang.lang
	var old_touch: bool = main.hud.pad.force
	var had_far: bool = main.run.has("far_exits")
	var old_far: bool = main.run.get("far_exits", false)
	main.run.far_exits = true
	for language in ["en", "ar"]:
		Lang.lang = language
		main.hud._refresh()
		for touch in [false, true]:
			main.hud.pad.force = touch
			main.hud.pad._process(0.0)
			main.hud.say("Explore more rooms before delivering (1/3).", "اكتشف أوض أكتر قبل التسليم (1/3).", 4.0)
			main.hud._process(0.0)
			var label: Label = main.hud.door_action
			var safe := label.visible and label.get_line_count() == label.get_visible_line_count()
			for i in label.text.length():
				var r: Rect2 = label.get_character_bounds(i)
				if r.size.x <= 0 or r.size.y <= 0:
					continue
				r.position += label.position
				safe = safe and not r.intersects(main.hud.msg.get_rect())
				if main.hud.hint.visible:
					safe = safe and not r.intersects(main.hud.hint.get_rect())
				if touch:
					for button in main.hud.pad._buttons:
						if button.visible and button.texture_normal != null:
							safe = safe and not r.intersects(Rect2(button.position, Vector2(button.texture_normal.get_size())))
			check(safe, "Round 92: %s route %d prompt fits without notice, hint or touch overlap (touch=%s)" % [language, route, str(touch)])
	if had_far:
		main.run.far_exits = old_far
	else:
		main.run.erase("far_exits")
	Lang.lang = old_lang
	main.hud.pad.force = old_touch
	main.hud._refresh()
	main.hud.pad._process(0.0)
	main.hud._process(0.0)

func steps(main: Node, secs: float) -> void:
	for i in int(secs * 120):
		main._physics_process(1.0 / 120)

func place_nour_at_hud_screen(main: Node, screen: Vector2) -> void:
	var hud_scale: Vector2 = main.cam.zoom * Vector2(960.0, 540.0) / Vector2(main.cam.get_viewport_rect().size)
	var world_point: Vector2 = main.cam.get_screen_center_position() + (screen - Vector2(480.0, 270.0)) / hud_scale
	main.nour.place(world_point - Vector2(10.0, 12.0))

func climb_lantern_shaft(room: Node, upper: Dictionary) -> bool:
	var courier: Node = load("res://scripts/nour.gd").new()
	courier.room = room
	courier.reset_perks()
	var x: float = upper.x + 465.0 - courier.W * 0.5
	var lower_y: float = upper.y + room.CH
	courier.place(Vector2(x, lower_y + 390.0 - courier.H))
	for frame in 4:
		courier.step(1.0 / 60.0)
	for expected in [300.0, 210.0, 120.0, 30.0, -60.0]:
		courier.on_jump()
		for frame in 45:
			courier.step(1.0 / 60.0)
			if courier.ground and is_equal_approx(courier.y + courier.H, lower_y + expected):
				break
		if not courier.ground or not is_equal_approx(courier.y + courier.H, lower_y + expected):
			courier.free()
			return false
	courier.inp.down = true
	for frame in 26:
		courier.step(1.0 / 60.0)
		if courier.y + courier.H > lower_y:
			courier.free()
			return true
	courier.free()
	return false

func jump_onto_landmark(room: Node, stop: Dictionary) -> bool:
	var courier: Node = load("res://scripts/nour.gd").new()
	courier.room = room
	courier.reset_perks()
	courier.place(Vector2(stop.x - courier.W * 0.5, stop.y - courier.H))
	for frame in 4:
		courier.step(1.0 / 120.0)
	courier.inp.jump = true
	courier.on_jump()
	for frame in 100:
		courier.step(1.0 / 120.0)
		if courier.ground and is_equal_approx(courier.y + courier.H, stop.deck.y):
			courier.free()
			return true
	courier.free()
	return false

func _ready() -> void:
	Save.PATH = "user://test_save.json"
	Save.SET_PATH = "user://test_settings.cfg"
	Save.meta = {noor = 0, lv = {}, nickSeen = 1}   # the nickname story has its own check (round 19)
	print("Run loop")
	var main: Node = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	var main_ref: WeakRef = weakref(main)
	await get_tree().process_frame
	_test_explicit_maze_exits(main)
	check(main.state == "title" and main.menus.page == "title", "the game opens on the title screen")
	main.menus.show_run_menu()
	check(main.state == "title" and main.menus.page == "run_menu", "Play opens a separate menu before a run starts")
	main.menus._back.call()
	check(main.menus.page == "title", "the Play menu returns to the home screen")
	check(Audio._song == "menu_theme" and Audio._a.stream is AudioStreamWAV, "the title plays its dedicated theme")
	check(Audio._old.stream == null and Audio._old_b.stream == null, "opening the game never queues the district music")
	main.menus.show_credits(main.menus.show_title)
	check(main.menus.page == "credits", "the title opens the credits")
	main.menus.show_title()
	# workshop
	Save.meta.noor = 100
	var soles: Dictionary = main.META_DEF.filter(func(m): return m.id == "soles")[0]
	var slip: Dictionary = main.META_DEF.filter(func(m): return m.id == "slipper")[0]
	check(Save.buy(soles) and Save.buy(slip) and Save.meta.noor == 40 and Save.ml("soles") == 1, "the workshop spends banked noor (40 + 20)")
	check(not Save.buy(main.META_DEF.filter(func(m): return m.id == "network")[0]), "you can't buy what you can't afford")
	Save.meta.route_discovery = {v = -1}
	main.start_run(false)
	check(main.state == "title" and main.menus.page == "run_menu" and not main.run.get("live", false),
		"Round 92 Task 6: invalid discovery blocks a normal start and leaves a usable menu")
	Save.meta.erase("route_discovery")
	# a run: the very first one starts with the prologue cards
	main.start_run(false)
	check(main.menus.page == "story" and main.state == "cut", "the first run starts with the story")
	check(main.menus._story.cards[0] == main.OPENING[0], "the original opening precedes the prologue")
	main.menus._story_end()
	var P = main.nour
	check(main.dispatch_step == 0 and main.practice, "the campaign starts on the playable dispatch roof")
	var dispatch_layouts := {}
	for actor73 in main.DISPATCH:
		dispatch_layouts[str(main.room.lv.maze.tiles)] = true
		P.place(Vector2(actor73.x - 10.0, 480.0 - P.H))
		if not actor73.controls.is_empty():
			check(not main._dispatch_talk(), "the dispatcher waits for the local objective")
		for control76 in actor73.controls:
			P.place(Vector2(control76.x - 10.0, control76.y - P.H))
			check(main._dispatch_talk(), "the prologue objective can be used at its own height")
		P.place(Vector2(actor73.x - 10.0, 480.0 - P.H))
		check(main._dispatch_talk(), "each dispatcher can be spoken to in order")
		check(main.menus._story.cards.size() == 2, "each encounter contains two dialogue beats")
		main.menus._story_end()
	check(dispatch_layouts.size() == 3, "Teta, Am Sayed and Mona use three distinct room layouts")
	check(Save.meta.get("dispatch_intro", false) and not main.practice, "Mona starts the run after the rescue briefing")
	check(Save.meta.story.has("city"), "and unlocks the first notebook page")
	check(main.state == "play" and main.menus.page == "" and P.max_hp == 125 and P.weapon_alt == "slipper", "a run starts with workshop health and shibshib in the second weapon slot")
	check(main.run.route == [0] and main.run.route_policy.guided and main.can_continue()
		and main.room.lv.exits.size() == 1 and main.room.lv.exits[0].to == 1,
		"Round 92 Task 6: the New run entry starts and saves a guided Downtown night")
	var delivery_map = main.hud.map_full
	var delivery_door: Dictionary = main.first_delivery_door()
	check(not delivery_door.is_empty() and delivery_map.wp_aim().get("delivery", false), "the first courier has a route to the delivery door")
	delivery_map.wp = main.room.cell_of(P.x + 10, P.y + 17)
	check(not delivery_map.wp_aim().get("delivery", false), "a manual waypoint takes priority over the delivery guide")
	check(main.hud.map_mini.route_waypoint() == delivery_map.wp and not main.hud.map_mini.wp_aim().get("delivery", false),
		"both maps use the manual waypoint")
	delivery_map.wp = -1
	# The paused District Journal may guide only to a target the ordinary map already knows.
	var meta81: Dictionary = Save.meta.duplicate(true)
	var kiosks81: Array = main.room.lv.kiosks.duplicate(true)
	var seen81: Array = main.room.lv.maze.seen.duplicate()
	var here81: int = main.room.cell_of(P.x + 10, P.y + 17)
	var target81 := -1
	for cell81 in main.room.lv.maze.cells.size():
		if cell81 != here81:
			target81 = cell81
			break
	Save.meta = {noor = 0, lv = {}, district_progress = {}}
	main.room.lv.maze.seen.fill(1)
	main.room.lv.kiosks = [{cell = target81, on = false}]
	main.state = "paused"; get_tree().paused = true
	main.menus.show_pause(); main.menus.show_district_journal(main.menus.show_pause)
	check(main.menus.page == "district_journal" and main.menus.district_objective_cell() == target81,
		"the current District Journal finds a known kiosk objective")
	main.menus.mark_district_objective()
	check(main.state == "play" and not get_tree().paused and main.map_open and delivery_map.wp == target81,
		"marking a district objective resumes to the map with its waypoint")
	main._close_map()
	delivery_map.wp = -1
	main.room.lv.maze.seen.fill(0); main.room.lv.maze.seen[here81] = 1
	var hidden81 := -1
	for cell81 in main.room.lv.maze.cells.size():
		if cell81 != here81 and not delivery_map.known(cell81):
			hidden81 = cell81
			break
	main.room.lv.kiosks = [{cell = hidden81, on = false}]
	main.state = "paused"; get_tree().paused = true
	main.menus.show_pause()
	check(hidden81 >= 0 and main.menus.district_objective_cell() == -1,
		"an unexplored kiosk stays hidden from District Journal waypoints")
	main.resume()
	main.room.lv.kiosks = kiosks81
	main.room.lv.maze.seen = seen81
	Save.meta = meta81
	var tips_enabled: bool = Save.settings.get("tips", true)
	Save.settings.tips = false
	check(delivery_map.wp_aim().is_empty(), "turning off tips hides the delivery guide")
	Save.settings.tips = tips_enabled
	main.run.delivered = 1
	check(delivery_map.wp_aim().is_empty(), "the guide ends after the first delivery")
	main.run.delivered = 0
	# touch controls: the on-screen jump button presses the same "jump" action as the keyboard
	var pad = main.hud.pad
	pad.force = true
	await get_tree().process_frame
	var acts := []
	for b in pad._buttons:
		acts.append(b.action)
	var jb: TouchScreenButton = pad._buttons[acts.find("jump")]
	var old_nour_pos := Vector2(P.x, P.y)
	var jump_center: Vector2 = pad.to_global(jb.position + jb.texture_normal.get_size() * 0.5)
	place_nour_at_hud_screen(main, jump_center)
	check(main.hud.cine.nour_screen().distance_to(jump_center) < 1.0, "the overlap test places Abu Saree at the touch button")
	pad._process(0.0)
	check(jb.modulate.a < 0.3 and jb.visible and jb.action == "jump", "the overlapped jump button fades without changing its visibility or action")
	var down_button: TouchScreenButton = pad._buttons[acts.find("move_down")]
	var down_center: Vector2 = pad.to_global(down_button.position + down_button.texture_normal.get_size() * 0.5)
	place_nour_at_hud_screen(main, down_center)
	pad._process(0.0)
	check(down_button.modulate.a < 0.3 and down_button.visible and down_button.action == "move_down", "the smaller Down button fades using its own size")
	place_nour_at_hud_screen(main, down_center + Vector2(73.0, 0.0))
	pad._process(0.0)
	check(down_button.modulate.a > 0.3 and down_button.modulate.a < 1.0, "touch-control opacity eases smoothly back to full")
	place_nour_at_hud_screen(main, jump_center)
	pad._process(0.0)
	var at: Vector2 = get_viewport().get_final_transform() * (jb.get_global_transform_with_canvas() * Vector2(32, 32))
	var tch := InputEventScreenTouch.new()
	tch.index = 0; tch.position = at; tch.pressed = true
	Input.parse_input_event(tch)
	await get_tree().process_frame
	var held := Input.is_action_pressed("jump")
	tch = tch.duplicate(); tch.pressed = false
	Input.parse_input_event(tch)
	await get_tree().process_frame
	check(acts.size() == 13 and ["move_left", "move_right", "jump", "attack", "weapon_alt", "dash", "skill", "skill_alt", "pause", "flask"].all(func(a): return acts.has(a)) and held and not Input.is_action_pressed("jump"),
		"touch buttons cover every action, and tapping ▲ presses jump")
	place_nour_at_hud_screen(main, Vector2(480.0, 270.0))
	pad._process(0.0)
	check(is_equal_approx(jb.modulate.a, 1.0), "a distant touch button returns to full opacity")
	P.place(old_nour_pos)
	pad._process(0.0)
	var map_up: TouchScreenButton = pad._buttons[acts.find("move_up")]
	check(not map_up.visible, "the map up control stays hidden while running")
	main._open_map(false)
	await get_tree().process_frame
	var maze: Dictionary = main.room.lv.maze
	var old_seen: Array = maze.seen.duplicate()
	maze.seen.fill(1)
	main.hud.map_full.cur = maze.cols
	var map_touch := InputEventScreenTouch.new()
	map_touch.index = 0
	map_touch.position = get_viewport().get_final_transform() * (map_up.get_global_transform_with_canvas() * Vector2(22, 22))
	map_touch.pressed = true
	Input.parse_input_event(map_touch)
	await get_tree().process_frame
	check(map_up.visible and main.hud.map_full.cur == 0, "touch can move the map cursor up a row")
	var alt_weapon_button: TouchScreenButton = pad._buttons[acts.find("weapon_alt")]
	var alt_skill_button: TouchScreenButton = pad._buttons[acts.find("skill_alt")]
	check(alt_weapon_button.visible and not alt_skill_button.visible, "weapon two clears the map waypoint and the alternate skill hides")
	map_touch = map_touch.duplicate()
	map_touch.pressed = false
	Input.parse_input_event(map_touch)
	await get_tree().process_frame
	maze.seen = old_seen
	main._close_map()
	pad.force = false
	steps(main, 0.5)
	P.noor = 17; P.coins = 80
	main._deliver(main.room.lv.exits[0])
	check(main.state == "deliver" and Save.meta.noor == 57 and P.noor == 0, "delivering banks the run's noor")
	check(Save.meta.story.has("downtown"), "delivering in Downtown unlocks its notebook page")
	steps(main, 2.6)
	check(main.state == "kiosk" and main.menus.page == "kiosk" and main.menus.perk_opts.size() == 3, "then Am Sayed's kiosk offers 3 perks")
	var offered61: Array = main.menus.perk_opts.duplicate()
	check(main.menus.has_method("show_stall"), "the kiosk provides a separate shop screen")
	if main.menus.has_method("show_stall"):
		main.menus.show_stall()
		check(main.menus.page == "kiosk_stall", "the shop opens separately")
		main.menus._back.call()
		check(main.menus.page == "kiosk" and main.menus.perk_opts == offered61, "returning from the shop keeps the original ability choices")
	# the stall
	P.hp = 60
	var shai: Dictionary = main.SHOP.filter(func(i): return i.id == "shai")[0]
	var wallet_before_shai: int = P.coins
	main.menus._buy(shai)
	check(P.coins == wallet_before_shai - 12 and P.hp == 95, "a glass of shai costs 12 gineih and heals 35")
	check(main.menus.money(250) == "2 big bareezas + 50 gineih" or Lang.is_ar(), "money reads in gineih and big bareezas")
	# perks
	var dbl: Dictionary = main.PERKS.filter(func(p): return p.id == "double")[0]
	main.pick_perk(dbl)
	var routed: bool = main.run.route[1] >= 0
	if not routed:
		check(main.menus.page == "routes", "with no route picked yet, the kiosk asks where to go next")
		main.pick_route(2)
	if main.menus.page == "story":   # the first visit to a district has its own cards
		check(main.state == "cut", "a new district plays its story first")
		main.menus._story_end()
	check(P.perks.double and main.state == "play" and main.di == main.run.route[1], "the perk applies and the next district starts")
	check(not main.perk_ok(dbl), "a perk you own isn't offered again")
	# death and the receipt
	var runs_before: int = Save.meta.get("log", []).size()
	P.inv = 0; P.dash_t = 0; P.hp = 3; P.noor = 9
	main.combat.hurt(P.x + 40, "Burned by a possessed lantern", 10)
	check(main.state == "dying", "life at 0 starts the death beat")
	steps(main, 1.4)
	check(main.state == "over" and main.menus.page == "over", "then the receipt shows")
	var log: Array = Save.meta.log
	check(log.size() == runs_before + 1 and log[-1].result == "Burned by a possessed lantern" and log[-1].delivered == 1, "the run is logged with its cause of death")
	check(main.run.lost == 9, "noor you were carrying is lost")
	check(main.score() >= 500 + (68 + 12) * 10, "the score counts the delivery and the money")
	# finishing the night: the ending cards, then the receipt with "Next night"
	main.start_run(false)
	for district in [0, 1, 3]:
		check(main.di == district and main.room.lv.exits.size() == 1,
			"Round 92 Task 6: the guided campaign physically reaches district %d" % district)
		main._deliver(main.room.lv.exits[0])
		steps(main, 2.6)
		if district != 3:
			main._advance()
			if main.menus.page == "story":
				main.menus._story_end()
	check(main.menus.page == "story" and main.menus._story.cards.size() == main.STORY.ending.size() + 2 and Save.meta.leila_rescued, "the first finished night includes the rescue resolution")
	main.menus._story_end()
	check(main.state == "over" and int(Save.meta.wins) == 1, "then the receipt, and the win is saved")
	main.next_night(true)
	check(main.loop == 1 and main.di == 0 and main.state == "play" and Save.meta.story.has("repeat"),
		"Next night starts night 2 in Downtown")
	check(main.run.get("late_shift", false) and not main.run.route_policy.guided
		and main.room.lv.exits.size() == 2 and main.run.route == [0] and main.run.district_times.is_empty(),
		"Round 92 Task 6: the first guided win opens branching routes for the blackout next night")
	main._deliver(main.room.lv.exits[0])
	steps(main, 2.6)
	main._advance()
	if main.menus.page == "story":
		main.menus._story_end()
	check(main.room.lv.event == "power", "the blackout shift changes the middle district")
	var blackout_seed: int = main.seed_value
	var blackout_policy: Dictionary = main.run.route_policy.duplicate(true)
	main.replay()
	check(main.seed_value == blackout_seed and main.loop == 1 and main.run.route_policy == blackout_policy
		and main.run.route == [0] and main.run.late_shift,
		"Round 92 Task 6: Replay keeps the same seed, night, frozen route rules and blackout")
	main.start_run(true)
	check(main.run.daily and not main.run.has("route_policy") and main.run.route.size() == 3,
		"Round 92 Task 6: Daily City still starts through its fixed rules")
	# charm
	main.start_run(false)
	P.perks.charm = true; P.inv = 0; P.hp = 3
	main.combat.hurt(P.x + 40, "Stepped on rebar", 10)
	check(P.hp == 1 and main.state == "play" and not P.perks.charm, "the blue eye charm saves you once")
	# waypoints: pick a room next to Sotouhy's on the map, the arrow points at the doorway, walking in clears it
	main.start_run(false)
	var mv: Control = main.hud.map_full
	var here: int = main.room.cell_of(P.x + 10, P.y + 17)
	var nb: int = main.room.lv.maze.adj[here][0]
	main._upd_maze()   # marks Sotouhy's room as seen, so the rooms next to it are known
	var set_ok: bool = mv.set_wp(nb)
	var aim: Dictionary = mv.wp_aim()
	check(set_ok and mv.wp_path() == [here, nb] and aim.n == 1, "a waypoint next door gives a one-room route and an arrow target")
	var c: Dictionary = main.room.lv.maze.cells[nb]
	P.place(Vector2(c.x + 480, c.y + 60))
	main._upd_maze()
	check(mv.wp == -1, "walking into the waypoint room clears it")
	# Teta's radio: N switches from the district theme to the next station and back round to "auto"
	Save.settings.station = "auto"
	Audio.district_song(1)
	var first: String = Audio._song
	Audio.next_station()
	var second: String = Audio._song
	for i in Audio.STATIONS.size() - 1:
		Audio.next_station()
	check(first == "islamic" and second == "st_cassette" and Audio._song == "islamic" and Audio.station() == "auto", "the radio cycles through every station and back to the district theme")
	# achievements and stats: a delivery awards "First delivery" once, and the stats sum the run log
	var had: bool = Save.has_ach("first_delivery")
	main.start_run(false)
	main._deliver(main.room.lv.exits[0])
	check(Save.has_ach("first_delivery") and (had or main.hud._ach_t > 0), "the first delivery earns an achievement and a pop-up")
	var SV = load("res://scenes/stats_view.gd")
	var sm: Dictionary = SV.summary([{result = "won", delivered = 3, kills = 10, score = 900}, {result = "Stepped on rebar", delivered = 1, kills = 4, score = 300}])
	check(sm.runs == 2 and sm.wins == 1 and sm.delivered == 4 and sm.kills == 14 and sm.best == 900 and SV.top_causes([{result = "a"}, {result = "a"}, {result = "won"}, {result = "b"}])[0] == ["a", 2], "the stats page adds up the run log")
	# Godot-only stall items and the "Am Sayed's friend" discount
	var ful: Dictionary = main.SHOP.filter(func(q): return q.id == "ful")[0]
	var base_pr: int = main.menus.stall_price(ful)
	Save.meta.lv["friend"] = 2
	var cheap_pr: int = main.menus.stall_price(ful)
	Save.meta.lv.erase("friend")
	P.mana = 0
	main.shop_buy(ful)
	check(cheap_pr == roundi(base_pr * 0.8) and P.mana == P.mana_max and main.META_DEF.any(func(m): return m.id == "friend"), "the ful sandwich fills mana and Am Sayed's friend makes the stall cheaper")
	Controls.rebind("jump", KEY_U)
	var alt_keys := InputMap.action_get_events("weapon_alt").filter(func(ev): return ev is InputEventKey).map(func(ev): return ev.physical_keycode)
	check(Controls.main_key("jump") == KEY_U and not alt_keys.has(KEY_U) and not alt_keys.is_empty(), "a rebound key moves to its new action and leaves the old one")
	Controls.reset_keys()
	check(Controls.main_key("jump") == KEY_SPACE and Controls.main_key("weapon_alt") == KEY_U, "reset brings the standard keys back")
	# Godot-only afareet: spark afreet and laundry wraith appear across seeds; El-Ghaffir guards the door in district 2
	var types := {}
	for sd in range(1, 9):
		for d in [1, 2]:
			var lvx: Dictionary = main.MazeGen.new().generate(d, 0, sd, main.data)
			main.Extras.apply(lvx, d, 0, sd, main.data.districts[d])
			for e in lvx.enemies:
				types[e.type] = true
	check(types.has("spark") and types.has("wraith") and types.has("smoke") and types.has("lantern"), "spark afareet and laundry wraiths join the old afareet")
	# The encounter tests below jump between districts. Use an explicit legacy fixture.
	main.new_run(42, false)
	main.run.live = true
	main.run.route = [0, 2, 3]
	main.di = 2   # Zamalek: El-Ghaffir waits in the middle stop of either route
	main.run.stage = 1
	main.start_district()
	var lv2: Dictionary = main.room.lv
	check(lv2.get("mid_pending", false), "the middle district has El-Ghaffir waiting, on either route")
	P.hp = P.max_hp
	P.place(Vector2(lv2.door.x + 4, lv2.door.y + 70 - P.H))
	main._upd_maze()
	var wb = main.combat.boss
	check(wb != null and wb.type == "watch" and not lv2.mid_pending and main.state == "cut" and main.menus._story.cards == main.GODOT_STORY.ghaffir, "he steps out near the door, with his story the first time")
	main.menus._story_end()
	main._upd_maze()
	main._try_delivery_door()
	check(main.state == "play", "and the door stays shut while he stands")
	main.combat.kill_enemy(wb, true)
	main._upd_maze()
	check(Save.has_ach("watchman") and lv2.get("mid_done", false) and Save.meta.story.has("ghaffir") and main.state == "cut", "beating him earns an achievement, his goodbye and Teta's page about him")
	main.menus._story_end()
	P.place(Vector2(lv2.door.x + 4, lv2.door.y + 70 - P.H))
	main._upd_maze()
	check(main.state == "play", "walking through an unlocked door does not deliver")
	for visited2 in lv2.maze.dist.size():
		if lv2.maze.dist[visited2] >= 0:
			lv2.maze.seen[visited2] = 1
	var delivery_press := InputEventAction.new()
	delivery_press.action = "move_down"
	delivery_press.pressed = true
	main._unhandled_input(delivery_press)
	check(main.state == "deliver", "pressing Down at the unlocked door delivers")
	var fork: Dictionary = main.MazeGen.new().generate(2, 1, 7, main.data, true, true)
	check(fork.exits.size() == 2 and fork.exits[0].cell != fork.exits[1].cell and fork.exits[1].get("final_signal", false),
		"later-night middle maps can lead to either Giza ending from two different rooms")
	# district events: seeded, never in the first district of night 1, and the wedding pays out
	var evs := {}
	for sd in range(1, 40):
		var lvx: Dictionary = main.MazeGen.new().generate(1, 0, sd, main.data)
		main.Extras.apply(lvx, 1, 0, sd, main.data.districts[1])
		evs[lvx.event] = true
	var lv0: Dictionary = main.MazeGen.new().generate(0, 0, 5, main.data)
	main.Extras.apply(lv0, 0, 0, 5, main.data.districts[0])
	check(evs.has("power") and evs.has("wedding") and evs.has("") and lv0.event == "", "power cuts and weddings happen some nights, never in the first district")
	main.combat.lv.event = "wedding"
	var coins0: int = main.combat.lv.coins.size()
	var we := {type = "smoke", x = P.x + 200, y = P.y, w = 24, h = 40, hp = 1.0, max = 30.0, vx = 0.0, vy = 0.0, face = 1, state = "idle", t = 0.0, cd = 1.0, min_x = 0.0, max_x = 9999.0, flash = 0.0, kb_t = 0.0, anim = 0.0, dead = false}
	main.combat.lv.enemies.append(we)
	main.combat.kill_enemy(we, true)
	check(main.combat.lv.coins.size() >= coins0 + 2, "at a wedding every afreet drops money")
	# a wraith's drop wraps Sotouhy up and slows them down; a floor spark hurts
	main.di = 1
	main.start_district()
	P.hp = P.max_hp; P.inv = 0.0
	var wr := {type = "wraith", x = P.x - 4, y = P.y - 10, w = 28, h = 34, hp = 30.0, max = 30.0, vx = 0.0, vy = 200.0, face = 1, state = "drop", t = 0.0,
		cd = 1.0, min_x = 0.0, max_x = 9999.0, flash = 0.0, kb_t = 0.0, anim = 0.0, dead = false, home_y = P.y - 200}
	main.combat.lv.enemies.append(wr)
	main.combat._upd_enemies(1.0 / 120)
	check(P.wrap > 0 and P.hp < P.max_hp, "a laundry wraith dropping on Sotouhy wraps Sotouhy up")
	P.inv = 0.0; P.wrap = 0.0; P.dash_t = 0.0
	var hp0: int = P.hp
	main.combat.lv.proj.append({kind = "spark", x = P.x + 10, y = P.y + P.H, vx = 0.0, t = 0.0})
	main.combat._upd_proj(1.0 / 120)
	check(P.hp < hp0, "a spark running along the floor hurts")
	# round 8: the kettle burns, Teta's pigeon pecks, extra sugar and patience heal
	var C2 = main.combat
	C2.lv.enemies.clear(); C2.lv.proj.clear()
	var be := {type = "lantern", home_y = P.y - 60, x = P.x + 300, y = P.y - 60, w = 24, h = 32, hp = 30.0, max = 30.0, vx = 0.0, vy = 0.0, face = 1, state = "idle", t = 0.0, cd = 9.0, min_x = 0.0, max_x = 9999.0, flash = 0.0, kb_t = 0.0, anim = 0.0, dead = false, burn = 2.0}
	C2.lv.enemies.append(be)
	for i in 130:
		C2._upd_enemy(be, 1.0 / 60, P, P.y + P.H, P.x + 10)
	check(be.hp <= 30.0 - 12 and be.burn <= 0 and C2.WEAPONS.has("kettle") and C2.WEAPONS.kettle.get("burn", false), "the brass kettle's burn ticks for 2 seconds")
	Save.meta.lv.kettle = 1
	check(Save.pool("w").has("kettle") and main.PERKS.any(func(p): return p.id == "pigeon"), "the kettle unlocks in the workshop and the new perks are offered")
	Save.meta.lv.erase("kettle")
	P.perks.pigeon = true
	var pe := {type = "smoke", x = P.x + 40, y = P.y - 6, w = 24, h = 40, hp = 30.0, max = 30.0, vx = 0.0, vy = 0.0, face = 1, state = "idle", t = 0.0, cd = 9.0, min_x = 0.0, max_x = 9999.0, flash = 0.0, kb_t = 0.0, anim = 0.0, dead = false}
	C2.lv.enemies = [pe]
	C2.pigeon.cd = 0.0
	for i in 120:
		C2._upd_pigeon(1.0 / 60)
	check(pe.hp < 30.0 and C2.pigeon.on, "Teta's pigeon flies to the nearest afreet and pecks it")
	P.perks.erase("pigeon")
	P.perks.sugar = true
	P.hp = P.max_hp - 60
	C2.lv.teas = [{x = P.x + 10, y = P.y + 17, taken = false}]
	C2.after_step(1.0 / 60, P.y + P.H)
	check(P.hp == P.max_hp - 10, "extra sugar: a glass of shai heals 50")
	P.perks.sabr = true
	P.hp = P.max_hp - 20; P.dash_t = 0.2; P.dodged = false
	C2.hurt(P.x + 40, "test", 10)
	check(P.hp == P.max_hp - 14, "patience: a perfect dodge heals 6")
	P.perks.erase("sugar"); P.perks.erase("sabr"); P.dash_t = 0.0
	# round 10: first-time tips and the daily twist
	Save.meta.tips = []
	main.tips._cool = 0.0
	C2.lv.enemies = [{type = "smoke", x = P.x + 60, y = P.y, w = 24, h = 40, hp = 30.0, max = 30.0, vx = 0.0, vy = 0.0, face = -1, state = "wind", t = 0.0, cd = 9.0, min_x = 0.0, max_x = 9999.0, flash = 0.0, kb_t = 0.0, anim = 0.0, dead = false}]
	main.hud.say("Delivery", "Delivery", 4.0)
	main.tips.update(main, 0.01)
	check(not Save.meta.tips.has("counter"), "tips wait for an active HUD message")
	main.hud.say("", "", 0.0)
	main.tips.update(main, 0.01)
	var first_tip: bool = Save.meta.tips.has("counter") and main.hud._msg[0].begins_with("Tip:")
	main.tips._cool = 0.0
	main.tips.update(main, 0.01)
	check(first_tip and Save.meta.tips.count("counter") == 1, "a tip shows the first time its moment comes, and only once")
	var rule: Dictionary = main.daily_rule()
	check(main.DAILY_RULES.has(rule) and main.daily_rule() == rule, "the daily city has one twist per day")
	main.new_run(77, false)
	var plain: float = main.combat.mul()
	main.run.rule = "glass"; main.combat.rule = "glass"
	check(is_equal_approx(main.combat.mul(), plain * 2), "Glass courier doubles your damage")
	main.combat.rule = ""
	# round 11: El-Ghaffir's lantern, pad rebinding, elite new afareet
	P.hp = P.max_hp; P.inv = 0.0; P.dash_t = 0.0
	var floor_y: float = P.y + P.H
	var home_y: float = P.y
	P.y = -5000.0   # out of the way while the lantern falls where Sotouhy stands
	C2.lv.proj = [{kind = "lamp", x = P.x + 10, y = floor_y - 40, vx = 0.0, vy = 300.0, t = 0.0, floor = floor_y}]
	for i in 30:
		C2._upd_proj(1.0 / 60)
	var pooled: bool = C2.lv.proj.any(func(p): return p.kind == "pool")
	P.y = home_y
	for i in 30:
		C2._upd_proj(1.0 / 60)
	check(pooled and P.hp < P.max_hp, "El-Ghaffir's lantern hurts and leaves fire on the floor")
	C2.lv.proj.clear()
	Controls.rebind_button("attack", JOY_BUTTON_Y)
	check(Controls.main_button("attack") == JOY_BUTTON_Y and Controls.main_button("weapon_alt") == -1 and Controls.button_name("attack") in ["Y", "△"], "a pad button can be rebound, and the old action loses it")
	Controls.reset_keys()
	check(Controls.main_button("attack") == JOY_BUTTON_X and Controls.main_button("weapon_alt") == JOY_BUTTON_Y, "reset maps weapon slots to X and Y")
	check(Controls.main_button("skill") == JOY_BUTTON_RIGHT_SHOULDER and Controls.main_button("skill_alt") == JOY_BUTTON_LEFT_SHOULDER, "reset maps the Noor skills to RB and LB")
	check(not InputMap.has_action("secondary"), "throwing is part of the two weapon actions and has no left-trigger action")
	var elite_new := false
	for sd in range(1, 30):
		var lvx: Dictionary = main.MazeGen.new().generate(2, 1, sd, main.data)
		main.Extras.apply(lvx, 2, 1, sd, main.data.districts[2], 1)
		if lvx.enemies.any(func(e): return e.get("elite", false) and e.type in ["spark", "wraith"]):
			elite_new = true
	check(elite_new, "elite spark afareet and laundry wraiths can appear")
	check(["zap", "whistle", "flap", "party"].all(func(n): return ResourceLoader.exists("res://audio/sfx/%s.ogg" % n)) and ResourceLoader.exists("res://audio/music/mid.ogg"), "the new sounds and El-Ghaffir's fight music are there")
	# round 12: the afareet guide, new achievements, Masri death causes
	main.new_run(78, false)
	var sp := {type = "spark", x = P.x + 60, y = P.y, w = 26, h = 34, hp = 1.0, max = 30.0, vx = 0.0, vy = 0.0, face = -1, state = "chase", t = 0.0, cd = 9.0, min_x = 0.0, max_x = 9999.0, flash = 0.0, kb_t = 0.0, anim = 0.0, dead = false, burn = 1.0}
	Save.meta.beasts = {spark = 19}
	Save.meta.burnKills = 29
	C2.kill_enemy(sp, false)
	main._bank_beasts()
	main._check_totals(false)
	check(int(Save.meta.beasts.spark) == 20 and Save.meta.met.has("spark") and Save.has_ach("sparks20") and Save.has_ach("kettle30"), "beaten afareet are counted by kind for the guide, and burning kills count for the kettle")
	C2.lv.enemies = [{type = "wraith", x = P.x + 100, y = P.y - 80, w = 28, h = 34, dead = false}]
	main._seen_t = 0.0
	main._look_around(0.1)
	check(C2.seen.has("wraith"), "an afreet near Sotouhy counts as met")
	C2.lv.enemies.clear()
	check(["Zapped by a spark afreet", "Wrapped up by a laundry wraith", "Stomped by the watchman"].all(func(k): return main.causes_ar.get(k, k) != k), "the new death causes have Masri text")
	main.menus.show_stats()
	check(main.menus.BEASTS.size() == 17 and main.menus.root.find_child("GuideTitle", true, false) != null,
		"stats show the established afareet and all four roaming additions")
	# round 13: the satellite dish afreet
	main.new_run(79, false)
	# Use the original uninterrupted rooftop for this combat fixture.
	main.run.lantern_layout = 0
	main.start_district()
	P.hp = P.max_hp; P.inv = 0.0; P.dash_t = 0.0
	var fy: float = P.y + P.H
	var dish := {type = "dish", x = P.x + 160, y = fy - 42, w = 30, h = 42, hp = 40.0, max = 40.0, vx = 0.0, vy = 0.0, face = -1, state = "idle", t = 0.0, cd = 0.0, min_x = 0.0, max_x = 99999.0, flash = 0.0, kb_t = 0.0, anim = 0.0, dead = false, beam_len = 0.0}
	C2.lv.enemies = [dish]
	C2.lv.proj.clear()
	var aimed := false
	for i in 120:
		P.vx = 0.0
		C2._upd_enemies(1.0 / 60)
		if dish.state == "wind": aimed = true
	check(aimed and P.hp < P.max_hp, "a satellite dish afreet aims, then its beam hurts Sotouhy")
	dish.state = "idle"; dish.cd = 0.0; dish.face = 1; dish.turn_t = 0.0
	P.inv = 9.0
	for i in 20:
		C2._upd_enemies(1.0 / 60)
	var slow_turn: bool = dish.face == 1
	for i in 60:
		C2._upd_enemies(1.0 / 60)
	check(slow_turn and dish.face == -1, "it takes a moment to turn round when Sotouhy gets behind it")
	C2.lv.enemies.clear()
	P.inv = 0.0
	# round 17: En-Nadaha
	main.new_run(83, false)
	main.di = 3; main.loop = 1; main.run.stage = 2
	main.start_district()
	P.hp = P.max_hp; P.inv = 0.0; P.dash_t = 0.0
	C2.lv.enemies.clear(); C2.lv.proj.clear()
	C2.spawn_boss()
	var nd = C2.boss
	var b2: Dictionary = C2.lv.door.bld
	P.place(Vector2(nd.x - 160, b2.top - P.H - 1))
	var seen_atk := {}
	var pulled := false
	for i in 900:
		var px0: float = P.x
		C2._upd_enemies(1.0 / 60)
		C2._upd_proj(1.0 / 60)
		if nd.state in ["call", "mist", "water"]: seen_atk[nd.state] = true
		if nd.state == "call" and P.vx > 0: pulled = true
		P.inv = 0.0; P.hp = P.max_hp
	check(nd.type == "nadaha" and seen_atk.size() == 3 and pulled, "on night 2 En-Nadaha waits in Giza: she calls (pulling Sotouhy in), sends mist and raises water")
	C2.damage_enemy(nd, 99999.0, 0, true, "")
	check(nd.dead and C2.nadaha_kills == 1 and not C2.lv.enemies.any(func(e): return not e.dead), "beating her clears the roof and counts for the score")
	C2.lv.proj.clear()
	# round 16: the football
	main.new_run(82, false)
	main.start_district()
	P.sec = "ball"; P.sec_cd = 0.0; P.face = 1
	var fy2: float = P.y + P.H
	var mk := func(dx: float) -> Dictionary:
		return {type = "smoke", x = P.x + dx, y = fy2 - 40, w = 24, h = 40, hp = 200.0, max = 200.0, vx = 0.0, vy = 0.0, face = -1, state = "chase", t = 0.0, cd = 9.0, min_x = P.x + dx, max_x = P.x + dx, flash = 0.0, kb_t = 0.0, anim = 0.0, dead = false}
	C2.lv.enemies = [mk.call(60), mk.call(130), mk.call(200)]
	C2.lv.proj.clear()
	C2.on_secondary()
	var bounced := false
	for i in 150:
		C2._upd_proj(1.0 / 60)
		for q in C2.lv.proj:
			if q.kind == "ball" and q.bounces > 0: bounced = true
	var hits: int = C2.lv.enemies.filter(func(e): return e.hp < 200.0).size()
	check(P.sec_cd > 0 and hits >= 2 and bounced, "the football bounces and hits more than one afreet")
	C2.lv.enemies.clear(); C2.lv.proj.clear()
	check(Save.pool("s").has("ball") == (Save.ml("ball") > 0), "the football joins the throwables once it's unlocked in the workshop")
	# round 15: photo mode
	main.new_run(81, false)
	main.start_district()
	var cam_before: Vector2 = main.cam_tl
	main.state = "paused"
	main.photo.open()
	var ev := InputEventAction.new(); ev.action = "attack"; ev.pressed = true
	main.photo._input(ev)
	var ev2 := InputEventAction.new(); ev2.action = "dash"; ev2.pressed = true
	main.photo._input(ev2)
	main.photo.offs = Vector2(200, 0); main.photo._apply()
	var opened: bool = main.state == "photo" and not main.hud.visible and main.photo.filt == 1 and main.photo.zoom_i == 1 and main.cam_tl.x == cam_before.x + 200
	main.photo.close()
	check(opened and main.state == "paused" and main.hud.visible and main.cam_tl == cam_before, "photo mode moves the camera and changes the filter, and closing puts everything back")
	main.menus.close()
	# round 14: match night and the assist setting
	main.new_run(80, false)
	main.start_district()
	P.hp = P.max_hp; P.inv = 0.0; P.dash_t = 0.0
	var fan := {type = "smoke", x = P.x + 200, y = P.y, w = 24, h = 40, hp = 30.0, max = 30.0, vx = 0.0, vy = 0.0, face = -1, state = "chase", t = 0.0, cd = 9.0, min_x = 0.0, max_x = 99999.0, flash = 0.0, kb_t = 0.0, anim = 0.0, dead = false}
	C2.lv.enemies = [fan]
	main.room.lv.event = "match"
	main._goal_t = 0.01
	main._physics_process(1.0 / 60)
	var fx0: float = fan.x
	for i in 30:
		C2._upd_enemies(1.0 / 60)
	check(C2.goals == 1 and C2.freeze > 0 and fan.x == fx0 and P.rush > 0, "a goal on match night freezes the afareet and speeds Sotouhy up")
	for i in 120:
		C2.update(1.0 / 60)
	check(C2.freeze == 0.0 and C2.fireworks.is_empty(), "the freeze ends and the fireworks go off")
	main.room.lv.event = ""
	C2.lv.enemies.clear()
	Save.settings.assist = 2
	P.hp = P.max_hp; P.inv = 0.0; P.dash_t = 0.0; P.ward = 0.0
	C2.loop = 0
	C2.hurt(P.x + 40, "test", 20)
	check(P.max_hp - P.hp == 10, "Damage taken 50% halves the damage")
	Save.settings.assist = 0
	P.inv = 0.0
	# round 13: continue a run
	main.new_run(4242, false)
	main.run.live = true
	main.di = 1; main.loop = 1; main.run.stage = 1; main.run.route = [0, 1, 3]
	P.coins = 77; P.hp = 61; P.weapon = "kettle"; P.perks.mult = 2; P.perks.cdMul = 0.85
	main.combat.kills = 33
	main.start_district()
	var saved_ok: bool = main.can_continue() and main.continue_label()[2] == 2
	P.coins = 0; P.hp = 5; P.weapon = "stick"; main.combat.kills = 0
	main.state = "title"
	main.continue_run()
	check(saved_ok and main.state == "play" and main.di == 1 and main.loop == 1 and P.coins == 77 and P.hp == 61 and P.weapon == "kettle" and P.perks.mult == 2 and is_equal_approx(P.perks.cdMul, 0.85) and main.combat.kills == 33 and main.seed_value == 4242 and main.run.route[1] == 1, "a run saved at the start of a district continues with the same district, life, money, weapon and perks")
	var valid_suspend60: Dictionary = Save.meta.suspend.duplicate(true)
	Save.meta.suspend = {v = 1, di = 1, run = {}}
	check(not main.can_continue(), "an incomplete save does not offer a broken Continue button")
	Save.meta.suspend = valid_suspend60.duplicate(true)
	Save.meta.suspend.run.route = [0, 1, 999]
	check(not main.can_continue(), "a save with an impossible destination is rejected safely")
	Save.meta.suspend = valid_suspend60
	_test_round91_invalid_suspend_numbers(main)
	main._show_kiosk()
	main.state = "title"
	main.continue_run()
	check(main.state == "kiosk" and main.di == 1, "quitting at Am Sayed's kiosk continues at the kiosk")
	main.menus.close()
	main.state = "play"
	main.combat.died.emit("test")
	check(not main.can_continue(), "losing the run deletes the save")
	# round 18: Teta's challenges
	Save.meta.heat = []
	main.toggle_heat("tough"); main.toggle_heat("hitters"); main.toggle_heat("notea"); main.toggle_heat("dark"); main.toggle_heat("rush")
	main.toggle_heat("rush")
	check(main.heat_on() == ["tough", "hitters", "notea", "dark"], "challenges switch on and off")
	main.new_run(77, true)
	check(main.run.heat.is_empty(), "the daily city ignores Teta's challenges")
	main.new_run(77, false)
	main.start_district()
	var tough_ok: bool = C2.lv.enemies.size() > 0 and C2.lv.enemies.all(func(e): return e.dead or is_equal_approx(e.hp, e.max)) and main.room.lv.event == "power"
	var e1: Dictionary = C2.lv.enemies[0] if C2.lv.enemies.size() else {}
	check(tough_ok, "with challenges on, the district has a blackout")
	var hmax0: float = e1.get("max", 0.0)
	main.run.heat = []; C2.heat = []
	main.start_district()
	var e2: Dictionary = C2.lv.enemies[0] if C2.lv.enemies.size() else {}
	check(e2.size() and is_equal_approx(hmax0, e2.max * 1.5), "Tough afareet: 50%% more life (%.0f vs %.0f)" % [hmax0, e2.get("max", 0.0)])
	main.run.heat = ["hitters", "notea"]; C2.heat = main.run.heat
	C2.lv.enemies.clear()
	P.hp = P.max_hp; P.inv = 0.0; P.dash_t = 0.0; P.ward = 0.0; C2.loop = 0
	C2.hurt(P.x + 40, "test", 20)
	check(P.max_hp - P.hp == 26, "Hard hitters: 30%% more damage (%d)" % (P.max_hp - P.hp))
	var hp_k: int = P.hp
	main._show_kiosk()
	check(P.hp == hp_k, "No tea breaks: the kiosk doesn't heal")
	main.menus.close()
	main.state = "play"
	check(main.score() == roundi(main.base_score() * 1.4), "two challenges: score ×1.4")
	main.run.live = false
	Save.meta.heat = []
	P.inv = 0.0
	# round 19: Abu Rigl Maslukha, the fanous, Ramadan night, the nickname story
	var rigls := 0
	var ramadans := 0
	for sd in range(1, 41):
		var lvr: Dictionary = main.MazeGen.new().generate(1, 0, sd, main.data)
		main.Extras.apply(lvr, 1, 0, sd, main.data.districts[1])
		rigls += lvr.enemies.filter(func(e): return e.type == "rigl").size()
		if lvr.event == "ramadan": ramadans += 1
	check(rigls >= 10 and ramadans >= 2, "Abu Rigl Maslukha and Ramadan nights turn up (%d rigls, %d Ramadan nights in 40 cities)" % [rigls, ramadans])
	main.new_run(91, false)
	# Use the original uninterrupted rooftop for this combat fixture.
	main.run.lantern_layout = 0
	main.start_district()
	main.state = "play"
	P.hp = P.max_hp; P.inv = 0.0; P.dash_t = 0.0; P.ward = 0.0; C2.loop = 0
	var fy19: float = P.y + P.H
	var rg := {type = "rigl", x = P.x + 160, y = fy19 - 60, w = 26, h = 60, hp = 60.0, max = 60.0, vx = 0.0, vy = 0.0, face = -1, state = "chase", t = 0.0,
		cd = 0.0, min_x = P.x - 300, max_x = P.x + 400, flash = 0.0, kb_t = 0.0, anim = 0.0, dead = false, ground = true}
	C2.lv.enemies = [rg]
	var rstates := {}
	for i in 240:
		C2._upd_enemies(1.0 / 60)
		rstates[rg.state] = true
		P.ground = true
		P.inv = 0.0 if not rstates.has("slam") else P.inv
	check(rstates.has("wind") and rstates.has("leap") and rstates.has("rec") and P.hp < P.max_hp, "Abu Rigl crouches, leaps and stomps where you stand, then rests (states %s)" % str(rstates.keys()))
	check(absf(rg.x + 13 - (P.x + 10)) < 60, "he lands next to you, not off his roof")
	C2.kill_enemy(rg, false)
	check(Save.meta.story.has("rigl") and C2.kinds.get("rigl", 0) == 1, "beating him unlocks Teta's page about him")
	var dz := {type = "smoke", x = P.x + 200, y = fy19 - 40, w = 24, h = 40, hp = 30.0, max = 30.0, vx = 0.0, vy = 0.0, face = -1, state = "wind", t = 0.0, cd = 9.0, min_x = 0.0, max_x = 99999.0, flash = 0.0, kb_t = 0.0, anim = 0.0, dead = false, ground = true}
	C2.lv.enemies = [dz]
	main.room.lv.event = "ramadan"
	main._iftar_t = 0.01
	main._physics_process(1.0 / 60)
	var dx0: float = dz.x
	for i in 60:
		C2._upd_enemies(1.0 / 60)
	check(C2.iftars == 1 and dz.stun > 0 and dz.state != "lunge" and absf(dz.x - dx0) < 2, "on Ramadan night the iftar cannon dazzles the afareet")
	main.room.lv.event = ""
	dz.stun = 0.0
	check("fanous" in C2.WEAPONS and C2.WEAPONS.fanous.stun and Save.pool("w").has("fanous") == (Save.ml("fanous") > 0), "Teta's fanous is a weapon you unlock in the workshop")
	P.weapon = "fanous"
	dz.state = "chase"; dz.hp = 999.0; dz.max = 999.0; dz.x = P.x + 30; dz.y = fy19 - 40
	P.face = 1
	P.chg = -1
	C2.start_swing(2)
	for i in 12:
		C2.update(1.0 / 60)
	check(dz.hp < 999.0 and dz.get("stun", 0.0) > 0, "the fanous's last hit dazzles")
	P.weapon = "stick"
	C2.lv.enemies.clear()
	Save.meta.nickSeen = 0
	main.run.delivered = 1
	main._show_kiosk()
	check(main.state == "cut" and main.menus.page == "story", "after the first delivery Am Sayed tells how Sotouhy got his name")
	main.menus._story_end()
	check(main.state == "kiosk" and Save.meta.story.has("abusaree"), "then the kiosk opens, with Teta's page about the name")
	main.menus.close()
	main.state = "play"
	main.run.live = false
	# round 20: Teta's flock, the haunted pigeon tower, Mona's side orders
	var towers := 0
	for sd in range(1, 41):
		var lvt: Dictionary = main.MazeGen.new().generate(1, 0, sd, main.data)
		main.Extras.apply(lvt, 1, 0, sd, main.data.districts[1])
		towers += lvt.enemies.filter(func(e): return e.type == "tower").size()
	check(towers >= 8, "haunted pigeon towers turn up (%d in 40 cities)" % towers)
	main.new_run(93, false)
	# Use the original uninterrupted rooftop for this combat fixture.
	main.run.lantern_layout = 0
	main.start_district()
	main.state = "play"
	P.hp = P.max_hp; P.inv = 0.0; P.dash_t = 0.0; P.ward = 0.0; C2.loop = 0; P.ground = true
	var fy20: float = P.y + P.H
	var tw := {type = "tower", x = P.x + 220, y = fy20 - 56, w = 34, h = 56, hp = 50.0, max = 50.0, vx = 0.0, vy = 0.0, face = -1, state = "idle", t = 0.0,
		cd = 0.0, min_x = P.x - 300, max_x = P.x + 600, flash = 0.0, kb_t = 0.0, anim = 0.0, dead = false, ground = true}
	C2.lv.enemies = [tw]
	C2.lv.proj.clear()
	var tx0: float = tw.x
	var dived := false
	for i in 200:
		C2._upd_enemies(1.0 / 60); C2._upd_proj(1.0 / 60)
		if C2.lv.proj.any(func(q): return q.kind == "dive"): dived = true
	check(dived and P.hp < P.max_hp and tw.x == tx0, "the pigeon tower stays put and its pigeons dive at you (hp %d)" % P.hp)
	C2.damage_enemy(tw, 10, 300, false)
	check(tw.x == tx0, "and knockback doesn't move it")
	C2.lv.proj.clear()
	var f1 := {type = "smoke", x = P.x + 120, y = fy20 - 40, w = 24, h = 40, hp = 99.0, max = 99.0, vx = 0.0, vy = 0.0, face = -1, state = "chase", t = 0.0, cd = 9.0, min_x = 0.0, max_x = 99999.0, flash = 0.0, kb_t = 0.0, anim = 0.0, dead = false, ground = true}
	var f2 := f1.duplicate(); f2.x = P.x + 260
	C2.lv.enemies = [f1, f2]
	P.skill = "flock"; P.skill_cd = 0.0; P.mana = P.mana_max; P.face = 1
	C2.on_skill()
	for i in 90:
		C2._upd_proj(1.0 / 60)
	check(f1.hp < 99.0 and f2.hp < 99.0 and P.mana < P.mana_max, "Teta's flock sweeps the roof and hits every afreet in its way")
	P.skill = "nova"
	C2.lv.enemies.clear()
	var sdo: Dictionary = main.room.lv.get("side", {})
	if sdo.is_empty():   # this city has no side order: make one by hand
		main.room.lv.side = {x = P.x + 300, y = P.y + 10, got = false, done = false, k = 1 if main.room.lv.kiosks.size() > 1 else 0}
		sdo = main.room.lv.side
	check(main.room.lv.kiosks.size() >= 1, "the district has kiosks for side orders")
	var c0: int = P.coins
	P.x = sdo.x - 10; P.y = sdo.y - 17
	main._upd_side(0.016)
	var kk: Dictionary = main.room.lv.kiosks[sdo.k]
	P.x = kk.x + 20; P.y = kk.y + kk.h - P.H
	main._upd_side(0.016)
	check(sdo.got and sdo.done and P.coins == c0 + 25 and main.run.sides == 1, "a side order is picked up and delivered to its kiosk for a tip")
	check(main.score() >= main.base_score() and main.base_score() >= 300, "side orders count for the score")
	main.run.live = false
	# round 21: rain night, the clay water pot, Rooftop runner and Khamsa
	var rains := 0
	for sd in range(1, 41):
		var lvq: Dictionary = main.MazeGen.new().generate(2, 0, sd, main.data)
		main.Extras.apply(lvq, 2, 0, sd, main.data.districts[2])
		if lvq.event == "rain": rains += 1
	check(rains >= 2, "rain nights turn up (%d in 40 cities)" % rains)
	main.new_run(95, false)
	# Keep the runway clear for the wet-floor and clay-pot measurements.
	main.run.lantern_layout = 0
	main.start_district()
	main.state = "play"
	P.hp = P.max_hp; P.inv = 0.0; P.dash_t = 0.0; P.ward = 0.0; C2.loop = 0
	for wet in [false, true]:
		main.room.lv.event = "rain" if wet else ""
		P.place(main.room.spawn_point())
		P.vx = 0.0
		for i in 240: P.step(1.0 / 120)
		P.inp.right = true
		for i in 30: P.step(1.0 / 120)
		P.inp.right = false
		var x0: float = P.x
		var on_ground: bool = P.ground
		for i in 60: P.step(1.0 / 120)
		if wet: check(P.x - x0 > main.get_meta("dry_slide", 0.0) + 4, "on a rain night you slide further when you stop (%.0f vs %.0f px, ground %s)" % [P.x - x0, main.get_meta("dry_slide", 0.0), str(on_ground)])
		else: main.set_meta("dry_slide", P.x - x0)
	main.room.lv.event = ""
	var fy21: float = P.y + P.H
	var wq := {type = "smoke", x = P.x + 200, y = fy21 - 40, w = 24, h = 40, hp = 99.0, max = 99.0, vx = 0.0, vy = 0.0, face = -1, state = "chase", t = 0.0, cd = 9.0, min_x = 0.0, max_x = 99999.0, flash = 0.0, kb_t = 0.0, anim = 0.0, dead = false, ground = true}
	C2.lv.enemies = [wq]
	C2.lv.proj = [{kind = "fire", x = P.x + 215, y = fy21 - 20, vx = 0.0, vy = 0.0, t = 0.0}]
	P.sec = "qulla"; P.sec_cd = 0.0; P.face = 1
	C2.on_secondary()
	for i in 90:
		C2._upd_proj(1.0 / 60)
	check(wq.hp < 99.0 and wq.get("slow", 0.0) > 0 and not C2.lv.proj.any(func(q): return q.kind == "fire"), "the clay pot splashes: it hurts, soaks (slows) the afreet and puts out fire")
	check(Save.pool("s").has("qulla") == (Save.ml("qulla") > 0) and "qulla" in C2.SECONDS, "the clay pot is a throwable you unlock in the workshop")
	P.sec = "slipper"
	C2.lv.enemies.clear(); C2.lv.proj.clear()
	main.apply_perk({id = "khamsa"}); main.apply_perk({id = "runner"})
	var blocked := 0
	for i in 60:
		P.hp = P.max_hp; P.inv = 0.0; P.dash_t = 0.0
		C2.hurt(P.x + 40, "test", 10)
		if P.hp == P.max_hp: blocked += 1
	check(blocked > 2 and blocked < 25 and P.perks.runner, "Khamsa stops about one hit in six (%d of 60)" % blocked)
	P.perks.khamsa = false; P.perks.runner = false
	P.hp = P.max_hp; P.inv = 0.0
	# round 22: controller buttons in menus, the air dash, the dash strike and graffiti
	var pad_a := InputMap.action_get_events("ui_accept").any(func(e): return e is InputEventJoypadButton and e.button_index == JOY_BUTTON_A)
	var pad_b := InputMap.action_get_events("ui_cancel").any(func(e): return e is InputEventJoypadButton and e.button_index == JOY_BUTTON_B)
	check(pad_a and pad_b, "a controller's A confirms and B goes back in every menu (ui_accept / ui_cancel)")
	P.perks.dash = false
	P.place(main.room.spawn_point())
	for i in 240: P.step(1.0 / 120)
	P.roll_cd = 0.0; P.on_jump()
	for i in 12: P.step(1.0 / 120)
	P.on_dash()
	var first22: bool = P.dash_t > 0 and not P.ground
	for i in 50: P.step(1.0 / 120)
	P.roll_cd = 0.0
	if not P.ground: P.on_dash()
	check(first22 and P.dash_t <= 0, "one air dash per jump without the Tuk-tuk perk, no second")
	P.perks.dash = true
	P.place(main.room.spawn_point())
	for i in 240: P.step(1.0 / 120)
	P.on_jump()
	for i in 10: P.step(1.0 / 120)
	P.roll_cd = 0.0; P.on_dash()
	for i in 40: P.step(1.0 / 120)
	P.roll_cd = 0.0; P.dash_t = 0.0
	var second22 := false
	if not P.ground:
		P.on_dash(); second22 = P.dash_t > 0
	check(second22 and P.air_dashes == 2, "with Tuk-tuk burst you get a second air dash")
	P.perks.dash = false
	P.place(main.room.spawn_point())
	for i in 240: P.step(1.0 / 120)
	var fy22: float = P.y + P.H
	var wd22 := {type = "smoke", x = P.x + 40, y = fy22 - 40, w = 24, h = 40, hp = 999.0, max = 999.0, vx = 0.0, vy = 0.0, face = -1, state = "chase", t = 0.0, cd = 9.0, min_x = 0.0, max_x = 99999.0, flash = 0.0, kb_t = 0.0, anim = 0.0, dead = false, ground = true}
	C2.lv.enemies = [wd22]
	P.face = 1; P.atk = null; P.roll_cd = 0.0; P.inp.right = false
	P.on_dash()
	for i in 3: P.step(1.0 / 120)
	C2.on_attack()
	var dash_atk: bool = P.atk != null and P.atk.get("dash", false)
	for i in 60:
		C2.update(1.0 / 120); P.step(1.0 / 120)
	check(dash_atk and wd22.hp < 999.0, "attacking during a dash does a dash strike (%.0f damage)" % (999.0 - wd22.hp))
	C2.lv.enemies.clear()
	main.room.lv.tags = []
	main._setup_tags()
	check(main.room.lv.tags.size() == 2, "each maze district has two blank walls for graffiti")
	var tg22: Dictionary = main.room.lv.tags[0]
	var tags0 := int(main.run.get("tags", 0)); var noor0: int = P.noor
	P.place(Vector2(tg22.x - 10, tg22.y - 17)); P.dash_t = 0.0; P.atk = null
	main._upd_tags(0.01)
	check(not tg22.done, "walking past a blank wall does not spray it")
	P.dash_t = 0.2
	main._upd_tags(0.01)
	check(tg22.done and int(main.run.tags) == tags0 + 1 and P.noor == noor0 + 6, "dashing through a blank wall sprays a tag (+6 noor)")
	P.dash_t = 0.0
	# round 23: the hexed parcel and the kill streak
	var hexes := 0
	var di23: int = main.di
	main._setup_hex()
	check(main.di != 0 or main.loop != 0 or main.room.lv.hex.is_empty(), "no hexed parcel in the very first district")
	main.di = 1
	for sd in range(1, 21):
		main.seed_value = sd
		main._setup_hex()
		if not main.room.lv.hex.is_empty(): hexes += 1
	main.di = di23
	check(hexes >= 4 and hexes <= 16, "hexed parcels turn up in about half the districts (%d of 20)" % hexes)
	main.room.lv.hex = {x = P.x + 10, y = P.y + 17, open = false, msg = true}
	var c23: int = P.coins; var n23: int = P.noor
	check(main._hex_near(), "standing on a hexed parcel lets you open it")
	main.open_hex()
	check(P.curse == main.hex_kills() and P.coins > c23 and P.noor == n23 + 25, "opening it pays a big tip and hexes you")
	P.inv = 0.0; P.dash_t = 0.0; P.hp = P.max_hp; P.perks.charm = true
	C2.hurt(P.x + 40, "test", 1)
	check(P.hp == 1 and not P.perks.charm, "while hexed a 1-damage hit takes all your life (the blue eye charm saved this one)")
	P.hp = P.max_hp; P.inv = 0.0
	var dummy23 := {type = "smoke", x = P.x + 300, y = P.y, w = 24, h = 40, hp = 1.0, max = 1.0, dead = false}
	C2.streak = 0; C2.streak_t = 0.0
	var curse0: int = P.curse
	for k in curse0:
		var d23 := dummy23.duplicate(); C2.lv.enemies.append(d23)
		C2.kill_enemy(d23, false)
	check(P.curse == 0 and C2.streak == curse0, "each kill counts down the hex until it lifts, and quick kills chain a streak (×%d)" % C2.streak)
	var hp23: int = P.max_hp - 30
	P.hp = hp23
	for k in 10 - C2.streak:
		var d23b := dummy23.duplicate(); C2.lv.enemies.append(d23b)
		C2.kill_enemy(d23b, false)
	check(C2.streak == 10 and P.hp == hp23 + 10, "a 10-kill streak brings the zaghrouta, which heals 10")
	P.inv = 0.0; P.dash_t = 0.0
	C2.hurt(P.x + 40, "test", 5)
	check(C2.streak == 0, "getting hit breaks the streak")
	C2.update(C2.STREAK_T + 0.1)
	C2.lv.enemies.clear(); C2.lv.fx.clear(); main.room.lv.hex = {}
	P.hp = P.max_hp; P.inv = 0.0
	# round 24: craft marks on weapons
	var marked := 0
	for k in 100:
		if C2.roll_mark(k / 100.0, fmod(k * 0.37, 1.0)) != "": marked += 1
	check(marked > 40 and marked < 80, "about 60%% of found weapons carry a craft mark (%d of 100)" % marked)
	P.weapon = "stick"; P.mark = ""
	C2.lv.items = [{kind = "w", id = "broom", mark = "hot", x = P.x + 10, y = P.y + 17, gone = false, block = false}]
	main.state = "play"
	C2._upd_items()
	check(main.state == "loadout" and P.weapon == "stick", "a ground weapon offers both loadout slots before replacing anything")
	main.menus._loadout_done.call(0)
	check(P.weapon == "broom" and P.mark == "hot" and C2.lv.items[0].id == "stick" and C2.lv.items[0].mark == "", "picking up a weapon takes its mark, and the old weapon is left with yours")
	check(C2.weapon_label("broom", "hot") != C2.weapon_label("broom", ""), "a marked weapon has its own name")
	P.weapon_alt = ""
	C2.lv.items = [{kind = "w", id = "pan", mark = "lucky", x = P.x + 10, y = P.y + 17, gone = false, block = false}]
	C2._upd_items()
	main.menus._loadout_done.call(1)
	check(P.weapon == "broom" and P.weapon_alt == "pan" and P.mark_alt == "lucky" and C2.lv.items[0].gone,
		"the same ground pickup can fill the other weapon slot while keeping its mark")
	var skill77 := {kind = "k", id = "bolts", x = P.x + 10, y = P.y + 17, gone = false, block = false}
	P.skill = "nova"; P.skill_alt = "ward"
	C2.lv.items = [skill77]
	C2._upd_items()
	main.menus._loadout_done.call(-1)
	check(P.skill_alt == "ward" and skill77.id == "bolts" and skill77.block, "leaving a ground skill keeps the skill and dismisses its chooser")
	skill77.block = false
	C2._upd_items()
	main.menus._loadout_done.call(1)
	check(P.skill == "nova" and P.skill_alt == "bolts" and skill77.id == "ward", "choosing LB replaces only the second ability")
	C2.lv.items.clear()
	var e24 := {type = "smoke", x = P.x + 30, y = P.y, w = 24, h = 40, hp = 999.0, max = 999.0, vx = 0.0, vy = 0.0, face = -1, state = "chase", t = 0.0, cd = 9.0, min_x = 0.0, max_x = 99999.0, flash = 0.0, kb_t = 0.0, anim = 0.0, dead = false, ground = true}
	C2.lv.enemies = [e24]
	P.face = 1; P.atk = null; P.dash_t = 0.0
	C2.on_attack()
	for i in 60: C2.update(1.0 / 120)
	check(e24.get("burn", 0.0) > 0 and e24.hp < 999.0, "a Hot weapon sets the afreet burning")
	check("mark" in main.NOUR_KEEP and "curse" in main.NOUR_KEEP, "a saved run keeps the craft mark and the hex")
	C2.lv.enemies.clear(); P.mark = ""; P.weapon = "stick"
	# round 25: the express chest and rooftop cats
	main.state = "play"
	var ec25 := {x = P.x + 2000, y = P.y, w = 32, h = 24, open = false, big = false, cell = 0}
	main.room.lv.chests = [ec25]
	main.room.lv.spawn = {x = P.x, y = P.y}
	main._setup_express()
	check(ec25.get("express", false) and ec25.limit >= 35.0 and ec25.limit <= 95.0, "the far small chest becomes an express chest (%.0f s)" % ec25.get("limit", 0.0))
	main._upd_express(ec25.limit + 1.0)
	check(ec25.get("shut", false), "its shutter comes down when the timer runs out")
	P.place(Vector2(ec25.x + 4, ec25.y)); main._upd_maze()
	check(not ec25.open, "a shut express chest can't be opened")
	var ec25b := {x = P.x, y = P.y, w = 32, h = 24, open = false, big = false, cell = 0, express = true, limit = 40.0, left = 20.0}
	main.room.lv.chests = [ec25b]
	var n25: int = P.noor
	main._upd_maze()
	check(ec25b.open and P.noor == n25 + 15, "reaching it in time opens it with the express bonus")
	main.room.lv.chests = []
	P.place(main.room.spawn_point())
	for i in 240: P.step(1.0 / 120)
	var cat := {x = P.x + 20, y = P.y + P.H, vx = 0.0, st = "sit", t = 0.0, pet = 0.0, petted = false, col = 0, face = 1, ph = 0.0}
	main.room.lv.cats = [cat]
	C2.lv.enemies.clear(); P.atk = null; P.dash_t = 0.0; P.vx = 0.0
	P.hp = P.max_hp - 10
	for i in 120: main._upd_cats(1.0 / 60)
	check(cat.petted and P.hp == P.max_hp - 7, "standing next to a cat pets it (+3 life)")
	var cat2 := {x = P.x + 60, y = P.y + P.H, vx = 0.0, st = "sit", t = 0.0, pet = 0.0, petted = false, col = 1, face = 1, ph = 0.0}
	main.room.lv.cats = [cat2]
	P.dash_t = 0.2
	main._upd_cats(1.0 / 60)
	check(cat2.st == "run", "a dash nearby makes a cat bolt")
	P.dash_t = 0.0; main.room.lv.cats = []
	# round 26: the rooftop arena
	var arenas := 0
	var sv26: int = main.seed_value
	for sd in range(1, 21):
		main.seed_value = sd
		main._setup_arena()
		if not main.room.lv.arena.is_empty(): arenas += 1
	main.seed_value = sv26
	check(arenas >= 3, "rooftop arenas turn up on flat roofs (%d of 20)" % arenas)
	P.place(main.room.spawn_point())
	for i in 240: P.step(1.0 / 120)
	C2.lv.enemies.clear(); C2.lv.items.clear()
	var fy26: float = P.y + P.H
	main.room.lv.arena = {x = P.x + 10, y = fy26, st = "idle", wave = 0, t = 0.0, l = P.x - 160.0, r = P.x + 180.0, msg = true}
	check(main._arena_near(), "standing on the rug lets you start the arena")
	main.start_arena()
	var w1: int = C2.lv.enemies.filter(func(e): return e.get("arena", false)).size()
	check(main.room.lv.arena.st == "fight" and w1 == main.ARENA_WAVES[0] + (1 if main.loop > 0 else 0), "wave 1 comes out (%d afareet)" % w1)
	var waves_seen := 1
	for step in 400:
		for e in C2.lv.enemies:
			if e.get("arena", false) and not e.dead:
				C2.kill_enemy(e, false)
		var wv: int = main.room.lv.arena.wave
		main._upd_arena(0.1)
		if main.room.lv.arena.wave != wv and main.room.lv.arena.st == "fight": waves_seen += 1
		if main.room.lv.arena.st != "fight": break
	check(main.room.lv.arena.st == "won" and waves_seen == 3 and C2.lv.items.any(func(it): return it.kind == "w" and it.get("mark", "") != ""), "beating 3 waves wins the arena and drops a crafted weapon")
	main.room.lv.arena = {x = P.x + 10, y = fy26, st = "idle", wave = 0, t = 0.0, l = P.x - 160.0, r = P.x + 180.0, msg = true}
	main.start_arena()
	P.place(Vector2(P.x + 400, P.y))
	main._upd_arena(0.1)
	check(main.room.lv.arena.st == "fight", "the rooftop arena stays active outside its rug")
	C2.lv.enemies.clear(); C2.lv.items.clear(); C2.lv.fx.clear(); main.room.lv.arena = {}
	# round 27: gas cylinders
	main._setup_gas()
	check(main.room.lv.gas.size() <= 3, "a district has up to 3 gas cylinders (%d here)" % main.room.lv.gas.size())
	P.place(main.room.spawn_point())
	for i in 240: P.step(1.0 / 120)
	var fy27: float = P.y + P.H
	var g27 := {x = P.x + 200, y = fy27, st = "idle", t = 0.0, fuse = 1.1}
	var g27b := {x = P.x + 300, y = fy27, st = "idle", t = 0.0, fuse = 1.1}
	main.room.lv.gas = [g27, g27b]
	var es27: Array = []
	for k in 3:
		var e27 := {type = "smoke", x = P.x + 180 + k * 20, y = fy27 - 40, w = 24, h = 40, hp = 30.0, max = 30.0, vx = 0.0, vy = 0.0, face = -1, state = "chase", t = 0.0, cd = 9.0, min_x = 0.0, max_x = 99999.0, flash = 0.0, kb_t = 0.0, anim = 0.0, dead = false, ground = true}
		es27.append(e27)
	C2.lv.enemies = es27
	Save.meta.ach = {}
	C2.ignite(g27)
	check(g27.st == "hiss", "hitting a gas cylinder sets it hissing")
	var hp27: int = P.hp
	for i in 20: C2._upd_gas(0.1)
	check(g27.st == "gone" and es27.all(func(e): return e.dead), "it blows up, taking out the afareet around it")
	check(g27b.st != "idle", "the blast sets off the cylinder next to it")
	check(P.hp >= hp27, "Sotouhy is safe at 200 px (%d -> %d, curse %d)" % [hp27, P.hp, P.curse])
	check(Save.has_ach("gasboom"), "three afareet in one blast earns Butagaz!")
	C2.lv.enemies.clear(); C2.lv.fx.clear(); main.room.lv.gas = []
	main.room.lv.cats = []
	main._setup_cats()
	check(main.room.lv.cats.size() <= 3, "a district has up to 3 cats (%d here)" % main.room.lv.cats.size())
	# round 28: the phantom tuk-tuk, two new perks, and Teta's sketchbook
	P.place(main.room.spawn_point())
	for i in 240: P.step(1.0 / 120)
	P.inv = 0.0
	var fy28: float = P.y + P.H
	var tk28 := {type = "tuktuk", x = P.x - 20, y = fy28 - 36, w = 46, h = 36, hp = 60.0, max = 60.0, vx = 520.0, vy = 0.0, face = 1, state = "charge", t = 0.0, cd = 0.0, min_x = P.x - 200, max_x = P.x + 60, flash = 0.0, kb_t = 0.0, anim = 0.0, dead = false, ground = true}
	C2.lv.enemies = [tk28]
	var hp28: int = P.hp
	for i in 60:
		C2.update(1.0 / 60)
		if tk28.state == "rec": break
	check(P.hp < hp28, "a charging tuk-tuk runs Sotouhy over (%d -> %d)" % [hp28, P.hp])
	check(tk28.state == "rec", "it stalls at the end of its run (state %s)" % tk28.state)
	var thp28: float = tk28.hp
	C2.damage_enemy(tk28, 10.0, 0.0, false)
	check(tk28.hp < thp28, "a stalled tuk-tuk takes damage")
	var tk28b := tk28.duplicate(); tk28b.state = "charge"; tk28b.hp = 60.0
	C2.damage_enemy(tk28b, 10.0, 0.0, false)
	check(tk28b.state == "charge", "a hit doesn't stop a charging tuk-tuk")
	C2.lv.enemies.clear(); C2.lv.fx.clear()
	P.perks["drum"] = true
	C2._streak_kill()
	check(C2.streak_t > C2.STREAK_T * 1.5, "Wedding drummer stretches the streak timer")
	P.perks.erase("drum")
	P.perks["fuse"] = true
	P.inv = 0.0
	var e28 := {type = "smoke", x = P.x + 130, y = fy28 - 40, w = 24, h = 40, hp = 30.0, max = 30.0, vx = 0.0, vy = 0.0, face = -1, state = "chase", t = 0.0, cd = 9.0, min_x = 0.0, max_x = 99999.0, flash = 0.0, kb_t = 0.0, anim = 0.0, dead = false, ground = true}
	C2.lv.enemies = [e28]
	main.room.lv.gas = []
	var hp28b: int = P.hp
	C2._gas_blast({x = P.x + 10, y = fy28, st = "hiss", t = 0.0, fuse = 0.0})
	check(P.hp == hp28b, "with Short fuse a blast at your feet doesn't hurt you")
	check(e28.dead or e28.hp < 30.0, "and the wider blast reaches an afreet 130 px away")
	P.perks.erase("fuse")
	C2.lv.enemies.clear(); C2.lv.fx.clear()
	check(main.menus.person_known("teta") and main.menus.person_known("hak") == Save.has_ach("boss"), "the sketchbook knows who you've met")
	var bi28 := true
	for p28 in main.menus.PEOPLE: bi28 = bi28 and p28.n.size() == 2 and p28.d.size() == 2 and p28.d[1] != ""
	for g28 in main.menus.GUIDE: bi28 = bi28 and g28.size() == 4 and g28[3] != ""
	for b28 in main.menus.BEASTS: bi28 = bi28 and main.menus.BEAST_SC.has(b28.id)
	check(bi28, "every sketchbook person, guide section and afreet has both languages and a sketch")
	main.menus.show_sketchbook("guide", main.menus.show_title)
	check(main.menus.page == "sketchbook", "the sketchbook opens on the guide tab")
	var delivery_guide: Array = main.menus.GUIDE.filter(func(entry): return entry[0] == "Delivering")[0]
	check("25" in delivery_guide[2] and "+10" in delivery_guide[2] and "70%" in delivery_guide[2] and "far-exit" in delivery_guide[2], "Round 92: English guide explains the conditional Express bonus")
	check("25" in delivery_guide[3] and "+10" in delivery_guide[3] and "70%" in delivery_guide[3] and "البعيدة" in delivery_guide[3], "Round 92: Masri guide explains the conditional Express bonus")
	check("if the finale has relays" in delivery_guide[2] and "لو النهاية فيها محطات" in delivery_guide[3], "Round 92: guide makes the relay assistance conditional in both languages")
	check("up to 35 HP" in delivery_guide[2] and "لحد 35 صحة" in delivery_guide[3] and "collect the cache" in delivery_guide[2] and "لو جمعت المؤن" in delivery_guide[3] and "flask" in delivery_guide[2] and "قارورة" in delivery_guide[3], "Round 92: guide explains collected-cache finale healing and flask in both languages")
	main.menus.show_sketchbook("afareet", main.menus.show_title)
	check(main.menus.page == "sketchbook", "and on the afareet tab")
	var sketches: Array[Node] = main.menus.root.find_children("EnemySketch*", "Control", true, false)
	check(sketches.size() == 22, "the sketchbook includes all district enemies, hostile wildlife, special encounters and regional guardians")
	var old_sketches: Array[Node] = main.menus.root.find_children("LegacyEnemySketch*", "Control", true, false)
	check(old_sketches.size() == 17 and old_sketches.all(func(sketch):
		return sketch.notebook_portrait and sketch.custom_minimum_size == sketches[0].custom_minimum_size),
		"classic and district enemy portraits use the same notebook page size")
	main.menus.close()
	# round 29: Maadi, Helwan and El-Shobak El-Gharbi, and the fork out of Downtown
	check(main.data.districts.size() == 14 and main.data.sizes.size() == 14 and main.ROUTES.size() == 12, "fourteen locations have maze sizes and route descriptions")
	var tos29 := {}
	for sd29 in [3, 7, 11, 42, 99, 1234, 5, 8]:
		var lv29: Dictionary = main.MazeGen.new().generate(0, 0, sd29, main.data)
		main.seed_value = sd29; main.di = 0; main.loop = 0
		main._pick_doors(lv29)
		var a29: int = lv29.exits[0].to; var b29: int = lv29.exits[1].to
		if not (a29 != b29 and a29 in main.MIDDLE and b29 in main.MIDDLE):
			check(false, "Downtown's doors lead to two different middle districts (seed %d: %d, %d)" % [sd29, a29, b29])
		tos29[a29] = true; tos29[b29] = true
	check(true, "Downtown's doors always lead to two different middle districts")
	check(tos29.size() >= 4, "over a few nights the fork reaches most of the five (%d)" % tos29.size())
	var fl29 := {4: "dish", 5: "tuktuk", 6: "tower"}
	for d29 in [4, 5, 6]:
		var n29 := 0
		for sd29 in [3, 7, 11, 42]:
			var lv29: Dictionary = main.MazeGen.new().generate(d29, 0, sd29, main.data)
			main.Extras.apply(lv29, d29, 0, sd29, main.data.districts[d29], 1)
			n29 += lv29.enemies.filter(func(e): return e.type == fl29[d29] or (d29 == 6 and e.type == "rigl") or (d29 == 5 and e.type == "spark")).size()
			if d29 == 4 and sd29 == 3: check(lv29.mid_pending, "El-Ghaffir guards the door in the new middle districts too")
		check(n29 >= 2, "%s has its own afareet (%d %s over 4 nights)" % [main.data.districts[d29].name, n29, fl29[d29]])
	var volume60: int = Save.settings.sfx
	Save.settings.sfx = 0
	Audio._process(1.0 / 60.0)
	check(AudioServer.is_bus_mute(AudioServer.get_bus_index("SFX")), "zero sound effects volume mutes voices already in flight")
	Save.settings.sfx = volume60
	Audio._process(1.0 / 60.0)
	check(AudioServer.is_bus_mute(AudioServer.get_bus_index("SFX")) == (volume60 == 0), "restoring the volume updates the effects bus")
	check(Audio.DISTRICT_SONGS.size() == main.data.districts.size() and ResourceLoader.exists("res://audio/music/shobak_fight.ogg"), "every district has a music assignment")
	Save.meta.ach = {}; Save.meta.newd = {"4": true, "5": true}
	main.new_run(7, false); main.di = 6; main.run.stage = 1; main.run.route[1] = 6
	main.start_district()
	main._deliver(main.room.lv.exits[0])
	check(Save.has_ach("beyond"), "delivering in all three new districts earns Beyond Cairo")
	main.delivering = 0.0
	# round 30: steam vents, rooftop pools and haystacks
	var np30 := 0
	for sd30 in [3, 7, 11, 42]:
		main.new_run(sd30, false); main.di = 5; main.run.stage = 1; main.run.route[1] = 5
		main.start_district()
		np30 += main.room.lv.props.size()
		if not main.room.lv.props.all(func(o): return o.kind == "vent"): check(false, "Helwan's props are steam vents")
	check(np30 >= 4, "Helwan has steam vents on its roofs (%d over 4 nights)" % np30)
	main.new_run(7, false); main.di = 0; main.run.stage = 0
	main.start_district()
	check(main.room.lv.props.is_empty(), "Downtown has none of them")
	var C30 = main.combat
	P.place(main.room.spawn_point())
	for i in 240: P.step(1.0 / 120)
	var fy30: float = P.y + P.H
	Save.meta.ach = {}; Save.meta.props = {}
	main.room.lv.props = [{kind = "vent", x = P.x + P.W / 2, y = fy30, w = 26.0, t = C30.VENT_CYCLE - C30.VENT_ON + 0.05, on = false, used = false, wob = 0.0}]
	P.vy = 0.0; P.ground = true
	C30._upd_props(0.02)
	check(P.vy == 0.0, "a blowing steam vent no longer launches Sotouhy")
	P.place(Vector2(P.x, fy30 - P.H)); P.vy = 0.0; P.ground = true
	P.hp = 50
	var pool30 := {kind = "pool", x = P.x + P.W / 2, y = fy30, w = 96.0, t = 0.0, on = false, used = false, wob = 0.0}
	main.room.lv.props = [pool30]
	for i in 60: C30._upd_props(0.1)
	check(P.hp >= 62 and P.hp <= 65, "standing in a pool heals, up to 15 per pool (%d)" % P.hp)
	for i in 60: C30._upd_props(0.1)
	check(P.hp <= 65, "and then it's spent (%d)" % P.hp)
	var hay30 := {kind = "hay", x = P.x + P.W / 2, y = fy30, w = 44.0, t = 0.0, on = false, used = false, wob = 0.0}
	main.room.lv.props = [hay30]
	P.y = fy30 - 24 - P.H; P.vy = 400.0; P.ground = false
	C30._upd_props(0.01)
	check(P.vy == 0.0 and P.ground, "landing on a haystack no longer launches Sotouhy")
	check(Save.has_ach("local"), "a vent, a pool and a haystack earn Local knowledge")
	_test_round91_prop_guidance()
	# Round 31: every Workshop entry unlocks into the matching loot pool.
	var gear31 := preload("res://scripts/workshop_gear.gd").GEAR
	for id in gear31:
		var kind := "s" if gear31[id].has("cd") else "w"
		var def: Dictionary = main.META_DEF.filter(func(m): return m.id == id).front()
		Save.meta.noor = 100
		check(not Save.pool(kind).has(id) and Save.buy(def) and Save.pool(kind).has(id), "%s unlocks into its loot pool" % id)
		var icon := preload("res://scripts/workshop_gear.gd").icon_texture(id)
		check(icon.get_size() == Vector2(10, 8) and icon.get_image().get_used_rect().has_area(), "%s has a visible inventory icon" % id)
	P.place(main.room.spawn_point())
	P.face = 1; P.mark = ""; P.dash_t = 0.0
	for id in gear31:
		var enemy := e24.duplicate()
		enemy.x = P.x + 25; enemy.y = P.y; enemy.hp = 999.0; enemy.dead = false; enemy.state = "chase"
		enemy.erase("burn"); enemy.erase("slow")
		C30.lv.enemies = [enemy]
		C30.lv.proj.clear()
		if gear31[id].has("cd"):
			P.sec = id; P.sec_cd = 0.0
			C30.on_secondary()
			check(C30.lv.proj.size() == (3 if id == "pepsi" else 1), "%s launches its expected projectiles" % id)
			for tick in 180:
				C30._upd_proj(1.0 / 120.0)
				if enemy.hp < 999.0:
					break
			check(enemy.hp < 999.0 and (id != "molotov" or enemy.get("burn", 0.0) > 0) and (id != "pepsi" or enemy.get("slow", 0.0) > 0), "%s deals its expected impact" % id)
		else:
			P.weapon = id
			C30.start_swing(gear31[id].combo - 1)
			C30._upd_attack(gear31[id].wind + 0.01)
			check(enemy.hp < 999.0, "%s lands its finisher" % id)
			if id == "matwa":
				check(enemy.get("slow", 0.0) > 0, "Matwa's finisher slows the target")
			elif id == "motaaded":
				var behind := enemy.duplicate()
				behind.x = P.x - 45; behind.hp = 999.0
				C30.lv.enemies.append(behind)
				var first_hit: float = enemy.hp
				for tick in 50:
					C30._upd_attack(0.01)
				check(enemy.hp < first_hit - 16 and behind.hp == 999.0, "Motaaded repeatedly hits the forward lane without sweeping behind")
				C30._upd_attack(0.2)
				check(P.atk != null and P.atk.ph == "rec", "Motaaded has a recovery window after the burst")
				var saved_solids: Array = main.room.solids
				main.room.solids = [{x = P.x + 45, y = P.y - 20, w = 30, h = 80}]
				enemy.x = P.x + 100; enemy.hp = 999.0
				C30.start_swing(0)
				C30._upd_attack(gear31[id].wind + 0.01)
				check(enemy.hp == 999.0, "A wall blocks Motaaded's lane")
				var visible_shot: Dictionary = P.atk.get("pulse_box", {})
				check(not visible_shot.is_empty() and is_equal_approx(visible_shot.x + visible_shot.w, P.x + 45.0),
					"Motaaded's visible shot stops at the same wall as its damage")
				main.room.solids = saved_solids
	var weapon_solids: Array = main.room.solids
	main.room.solids = []
	for weapon_id in ["maqroota", "ali", "motaaded"]:
		var targets := []
		for distance in [25, 100, 160]:
			var target := e24.duplicate()
			target.x = P.x + distance; target.y = P.y
			target.hp = 999.0; target.dead = false; target.state = "chase"
			targets.append(target)
		C30.lv.enemies = targets
		P.weapon = weapon_id
		C30.start_swing(0)
		C30._upd_attack(gear31[weapon_id].wind + 0.01)
		check(targets[0].hp < 999.0 and (targets[1].hp < 999.0) == (weapon_id != "maqroota")
			and (targets[2].hp < 999.0) == (weapon_id == "motaaded"), "%s has its own forward range against the same targets" % weapon_id)
	main.room.solids = weapon_solids
	# Round 32: a roof gap lets the player land on a lower floor or the street.
	var roof_x: float = 150.0
	main.room.solids = [{x = roof_x - 90, y = 95.0, w = 90.0, h = 18.0}, {x = roof_x, y = 260.0, w = 200.0, h = 20.0}]
	main.room.oneway = []; main.room.dishes = []; main.room.hazards = []
	main.room.pits = [{x = roof_x, y = 110.0, w = 250.0, h = 38.0, surface = true}]
	P.place(Vector2(roof_x - P.W - 8, 95.0 - P.H))
	P.hp = 12; P.slam = false; P.atk = null
	P.inp = {left = false, right = true, down = false, jump = false, attack = false}
	for tick in 120:
		P.step(1.0 / 120.0)
		if P.ground and is_equal_approx(P.y + P.H, 260.0):
			break
	check(P.ground and is_equal_approx(P.y + P.H, 260.0) and P.hp == 12, "Walking off a roof lands on a lower floor without damage")
	main.new_run(7, false); main.di = 1; main.run.stage = 1; main.start_district()
	var surface_pits: Array = main.room.pits.filter(func(pit): return pit.surface)
	check(not surface_pits.is_empty(), "A generated district has open roof gaps")
	if not surface_pits.is_empty():
		var pit: Dictionary = surface_pits[0]
		P.place(Vector2(pit.x + (pit.w - P.W) / 2, pit.y - P.H - 4))
		P.hp = 12
		P.inp = {left = false, right = false, down = false, jump = false, attack = false}
		for tick in 150:
			P.step(1.0 / 120.0)
			if P.ground and P.y > main.room.CH:
				break
		check(P.ground and P.y > main.room.CH and P.hp == 12, "A real rooftop gap lands in the generated lower room without damage")
		var lower_y: float = P.y
		P.on_jump()
		check(P.y == lower_y and P.buffer > 0, "Jump stays in the lower room")
	main.menus.show_sketchbook("gear", main.menus.show_title)
	check(main.menus.page == "sketchbook" and main.menus.root.find_child("Tab_gear", true, false) != null, "Gear catalog opens from the guide")
	main.menus.show_sketchbook("progress", main.menus.show_title)
	check(main.menus.root.find_child("Tab_progress", true, false) != null, "Progress catalog opens from the guide")
	main.menus.close()
	var signal_route: Dictionary = main.room.lv.signal_route
	check(not signal_route.is_empty(), "Salma and two relays spawn in the middle district")
	if not signal_route.is_empty():
		var routes: Array = [signal_route.desk] + signal_route.relays + [signal_route.desk]
		var old_coins: int = P.coins
		var old_noor: int = P.noor
		for target: Vector2 in routes:
			P.place(target - Vector2(10, 17))
			main._upd_signal()
		main._upd_signal()
		check(signal_route.stage == 4 and main.menus.person_known("salma") and P.coins == old_coins + 30 and P.noor == old_noor + 18, "Salma's route pays once and unlocks her sketch and story")
		main._setup_signal()
		check(main.room.lv.signal_route.stage == 4 and main.room.lv.signal_route.relays == signal_route.relays, "Salma's route restores deterministically")
	var song := preload("res://autoload/signal_music.gd").render()
	var peak := 0
	for offset in range(0, song.data.size(), 64):
		peak = maxi(peak, absi(song.data.decode_s16(offset)))
	check(song.loop_mode == AudioStreamWAV.LOOP_FORWARD and peak > 3000 and peak < 32000, "Between Roofs loops with audible headroom")
	# Round 35: every signature roof generates and requires both its objective and waves.
	main.menus.close()
	for district in [4, 5, 6]:
		var spec: Dictionary = main.route_trial(district)
		var spawned := 0
		for seed_value in [3, 7, 11, 42, 99, 1234]:
			main.new_run(seed_value, false); main.di = district; main.run.stage = 1; main.start_district()
			if main.room.lv.arena.has("trial"):
				spawned += 1
		check(spawned == 6, "%s spawns on all six district seeds" % spec.title[0])
		var ar35: Dictionary = main.room.lv.arena
		if not ar35.has("trial"):
			continue
		P.place(Vector2(ar35.x - 10, ar35.y - P.H))
		main.start_arena()
		var active35: Array = main.combat.lv.enemies.filter(func(e): return e.get("arena", false))
		check(active35.map(func(e): return e.type) == spec.waves[0], "%s opens with its own enemies" % spec.title[0])
		for wave in spec.waves.size():
			for e in main.combat.lv.enemies:
				if e.get("arena", false):
					e.dead = true
			main._upd_arena(1.1)
		check(ar35.st == "fight" and ar35.nudge, "%s still requires the landmark after the waves" % spec.title[0])
		match spec.kind:
			"pool": P.ground = true
			"vent": ar35.landmark.t = 2.9
			"hay": P.y -= 24; P.vy = 300
		main.combat._upd_props(0.02)
		main._upd_arena(1.1)
		var prize35: Array = main.combat.lv.items.filter(func(it): return it.get("trial_prize", false))
		check(ar35.st == "won" and prize35.size() == 1 and prize35[0].mark == spec.mark, "%s pays out its own craft mark" % spec.title[0])
		if prize35.size() == 1:
			var old_prize: String = prize35[0].id
			main.start_district()
			var restored35: Array = main.combat.lv.items.filter(func(it): return it.get("trial_prize", false))
			check(main.room.lv.arena.st == "won" and restored35.size() == 1 and restored35[0].id == old_prize, "%s restores its unclaimed reward" % spec.title[0])
	main.run.live = false
	var observatories := 0
	for city_seed in [3, 7, 11, 42, 99, 1234]:
		main.new_run(city_seed, false)
		main.di = 3
		main.run.stage = 2
		main.start_district()
		if main.room.lv.arena.has("mirrors"):
			observatories += 1
	check(observatories == 6, "Moon Mirror Roof generates across the tested Giza seeds")
	var observatory: Dictionary = main.room.lv.arena
	if observatory.has("mirrors"):
		main.start_arena()
		P.hurt.emit(1, "test")
		P.place(Vector2(observatory.x - 10, observatory.y - P.H))
		for wave in observatory.trial.waves.size():
			for enemy in main.combat.lv.enemies:
				if enemy.get("arena", false):
					enemy.dead = true
			main._upd_arena(1.1)
		check(observatory.st == "fight", "Giza's trial still needs the moon marks after combat")
		for mirror in observatory.mirrors:
			P.place(mirror.at - Vector2(P.W / 2.0, P.H / 2.0))
			P.ground = false
			main._upd_arena(1.1)
		check(observatory.st == "won" and Save.meta.story.has("moon_mirrors"), "all three moon marks unlock the Giza reward and story")
		check(not observatory.get("mastered", false), "taking damage loses clean mastery but keeps the normal trial reward")
		main.start_district()
		check(main.room.lv.arena.st == "won" and main.room.lv.arena.has("prize"), "the Moon Mirror Roof reward survives district restoration")
	main.new_run(7, false)
	main.di = 1
	main.run.stage = 1
	main.start_district()
	var lantern_trial: Dictionary = main.room.lv.arena
	check(lantern_trial.has("lanterns"), "Islamic Cairo generates a lantern trial")
	if lantern_trial.has("lanterns"):
		main.start_arena()
		P.place(Vector2(lantern_trial.x - 10, lantern_trial.y - P.H))
		for wave in lantern_trial.trial.waves.size():
			for enemy in main.combat.lv.enemies:
				if enemy.get("arena", false):
					enemy.dead = true
			main._upd_arena(1.1)
		check(lantern_trial.st == "fight", "clearing the waves alone does not finish the lantern trial")
		for lantern in lantern_trial.lanterns:
			P.place(Vector2(lantern.x - 10, lantern_trial.y - P.H))
			P.ground = true
			main._upd_arena(1.1)
		check(lantern_trial.st == "won" and Save.meta.story.has("lantern_roof"), "lighting both lanterns finishes the trial and unlocks its story")
	main.new_run(7, false)
	main.di = 2
	main.run.stage = 1
	main.start_district()
	var relay: Dictionary = main.room.lv.arena
	check(relay.has("tuned"), "Zamalek has a Nile relay trial")
	if relay.has("tuned"):
		main.start_arena()
		var local_count: int = main.combat.lv.enemies.filter(func(enemy): return not enemy.get("arena", false)).size()
		P.place(Vector2(relay.r + 50, relay.y - P.H))
		main._upd_arena(0.02)
		check(relay.st == "lost" and main.combat.lv.enemies.size() == local_count, "leaving a trial removes its wave and keeps local afareet")
		check(main.hud.map_full.known(relay.cell), "the trial room can be selected on the map")
		relay.tuned = 2.0
		P.place(Vector2(relay.x - 10, relay.y - P.H))
		check(main._arena_near(), "the rug offers a retry after the first forfeit")
		main.start_arena()
		check(relay.st == "fight" and relay.wave == 0 and relay.tuned == 0.0, "the retry starts with a fresh wave and objective")
		P.place(Vector2(relay.r + 50, relay.y - P.H))
		main._upd_arena(0.02)
		main.start_arena()
		check(relay.st == "lost", "a second forfeit closes that trial for the visit")
		main.start_district()
		relay = main.room.lv.arena
		main.start_arena()
		P.place(Vector2(relay.r - 25, relay.y - P.H))
		P.ground = true
		main._upd_arena(2.0)
		check(relay.tuned == 0.0, "the relay only tunes while standing close")
		P.place(Vector2(relay.x - 10, relay.y - P.H))
		P.ground = true
		main._upd_arena(relay.trial.tune_secs)
		check(relay.tuned == relay.trial.tune_secs and relay.st == "fight", "tuning the relay still leaves both waves to clear")
		for wave in relay.trial.waves.size():
			for enemy in main.combat.lv.enemies:
				if enemy.get("arena", false):
					enemy.dead = true
			main._upd_arena(1.1)
		check(relay.st == "won" and Save.meta.story.has("nile_relay"), "finishing the relay unlocks Leila's notebook page")
		check(relay.get("mastered", false) and main.run.get("trial_masteries", []).size() == 1 and P.noor == 40,
			"finishing the timed trial earns the mastery bonus once")
		main.start_district()
		check(main.room.lv.arena.get("mastered", false) and P.noor == 40, "continuing restores mastery without paying the bonus again")
		check(main.room.lv.arena.st == "won", "continuing a district preserves the cleared relay")
		var restored_prize: Dictionary = main.room.lv.arena.get("prize", {})
		check(not restored_prize.is_empty() and main.combat.lv.items.has(restored_prize), "the map reward marker tracks the restored weapon")
	main.new_run(7, false)
	Save.meta.story = ["salma"]
	Save.meta.nickSeen = 1
	main._show_kiosk()
	check(not Save.meta.story.has("second_broadcast"), "The follow-up waits for a later night")
	main.loop = 1
	main._show_kiosk()
	check(main.state == "cut" and Save.meta.story.has("second_broadcast"), "The later Downtown kiosk plays the follow-up and unlocks the page")
	main._show_kiosk()
	check(main.state == "kiosk", "The follow-up does not repeat")
	for district_id in [7, 8]:
		main.new_run(7, false)
		main.di = district_id
		main.run.stage = 1
		main.loop = 1
		main.start_district()
		check(main.room.oneway.any(func(platform): return platform.has("route_platform")), "the new district has a rideable route platform")
	check(main.room.lv.arena.get("trial", {}).get("kind") == "antel", "the Scaffold offers the heavyweight trial on a later night")
	main.next_night(false, true)
	check(main.run.get("final_signal", false) and main.di == 0, "the optional broadcast night starts in Downtown")
	main.new_run(7, false)
	main.di = 2
	main.loop = 1
	main.run.stage = 1
	main.start_district()
	var doors: Array = main.room.lv.exits
	if doors.size() == 2:
		main.room.lv.mid_pending = false
		var broadcast_door: Dictionary = doors[1]
		P.place(Vector2(broadcast_door.x + 4, broadcast_door.y + broadcast_door.h - P.H))
		main._try_delivery_door()
		check(main.state == "deliver" and main.run.final_signal, "using the alternate door selects the broadcast epilogue")
	main.di = 3
	main.run.stage = 2
	main.run.final_signal = true
	main.start_district()
	var tower: Dictionary = main.room.lv
	check(tower.D.name == "Last Call" and tower.maze.rows == 3, "the broadcast door leads to a distinct vertical finale")
	check(not tower.enemies.any(func(enemy): return enemy.type == "kite"), "kite enemies stay out of active districts")
	steps(main, 0.2)
	# Exercise every transfer with the normal jump and collision code, without upgrades.
	var jumper: Node = load("res://scripts/nour.gd").new()
	jumper.room = main.room
	jumper.reset_perks()
	var takeoff := main.room.spawn_point() as Vector2
	var cleared := 0
	for landing in tower.oneway:
		jumper.place(takeoff)
		for frame in 4:
			jumper.step(1.0 / 60)
		jumper.on_jump()
		for frame in 45:
			var shift: float = landing.x + landing.w * 0.5 - (jumper.x + jumper.W * 0.5)
			jumper.inp.left = shift < -25.0
			jumper.inp.right = shift > 25.0
			jumper.step(1.0 / 60)
			if jumper.ground and is_equal_approx(jumper.y + jumper.H, landing.y):
				cleared += 1
				break
		jumper.inp.left = false
		jumper.inp.right = false
		takeoff = Vector2(landing.x + minf(landing.w * 0.5, 56.0) - jumper.W * 0.5, landing.y - jumper.H)
	jumper.free()
	check(cleared == tower.oneway.size(), "every tower landing is reachable with an unupgraded jump")
	var summit: Dictionary = tower.door
	P.place(Vector2(summit.x + 4, summit.y + summit.h - P.H))
	main._unhandled_input(delivery_press)
	check(main.state == "play", "the summit is locked before tuning the relays")
	for tower_relay in tower.relays:
		P.place(Vector2(tower_relay.x - P.W / 2.0, tower_relay.y - P.H))
		for frame in 4:
			P.step(1.0 / 60)
		main._unhandled_input(delivery_press)
		main._unhandled_input(delivery_press)
	check(tower.relays_lit == 3, "Down tunes each relay once from its landing")
	P.place(Vector2(summit.x + 4, summit.y + summit.h - P.H))
	main._unhandled_input(delivery_press)
	check(main.state == "play", "the summit is locked while the haunted dish lives")
	main.combat.damage_enemy(tower.tower_guard, 2000.0, 0.0, false)
	main._unhandled_input(delivery_press)
	check(main.state == "deliver", "the cleared tower accepts the parcel")
	if main.state == "deliver":
		main._after_deliver()
	check(main.state == "cut", "the tower delivery opens the ending")
	main.run.final_signal = false
	main.start_district()
	check(not main.room.lv.has("relays") and main.room.lv.boss_pending, "the regular Giza door keeps its own finale")
	var egypt = main.EgyptRoutes
	var explored_gateways := {}
	for sd52 in [3, 7, 11, 42, 99, 1234, 5, 8, 16, 32, 64, 128]:
		main.new_run(sd52, false)
		main.loop = 1
		var downtown52: Dictionary = main.MazeGen.new().generate(0, 1, sd52, main.data, true)
		main._pick_doors(downtown52)
		check(downtown52.exits[0].to in main.MIDDLE and downtown52.exits[1].to in egypt.GATEWAYS
			and downtown52.exits[0].to != downtown52.exits[1].to, "later nights offer two distinct signed doors from Downtown")
		explored_gateways[downtown52.exits[1].to] = true
	check(explored_gateways.has(egypt.FIFTH) and explored_gateways.has(egypt.OCTOBER), "both new Cairo gateways appear across seeds")
	var daily52: Dictionary = main.MazeGen.new().generate(0, 1, 7, main.data, true)
	main.new_run(7, true)
	main.loop = 1
	main._pick_doors(daily52)
	check(daily52.exits.all(func(door): return door.to in main.MIDDLE), "daily routes keep the classic Cairo pool")
	for source in egypt.GATEWAYS:
		var destination: int = egypt.GATEWAYS[source]
		main.new_run(7, false)
		main.loop = 1
		main.di = source
		main.run.stage = 1
		main.run.route[1] = source
		main.start_district()
		var departure: Array = main.room.lv.exits
		check(departure.size() == 3 and departure[0].to == 3 and departure[1].get("final_signal", false)
			and departure[2].to == destination and departure[2].cell != departure[0].cell
			and departure[2].cell != departure[1].cell, "the gateway has three distinct destinations")
		if departure.size() != 3:
			continue
		main.room.lv.mid_pending = false
		var intercity: Dictionary = departure[2]
		P.place(Vector2(intercity.x + 4, intercity.y + intercity.h - P.H))
		main._unhandled_input(delivery_press)
		check(main.state == "deliver" and main.run.route[2] == destination and not main.run.final_signal, "Down books the signed intercity route")
		# Advance through the same kiosk transition and first-visit cards used on a real run.
		main._advance()
		check(main.state == "cut" and main.menus._story.cards[0][1] == egypt.TRANSFERS[destination][0],
			"the intercity transition explains how Sotouhy gets there")
		if main.state == "cut":
			main.menus._story_end()
		check(main.di == destination and main.run.stage == 2 and main.state == "play", "the intercity route loads its regional finale")
		var final_door: Dictionary = main.room.lv.exits[0]
		check(final_door.to == null and not main.room.lv.boss_pending and not main.room.lv.has("relays"),
			"regional finales have their own terminal delivery")
		check(main.room.oneway.any(func(platform): return platform.get("route_platform") == main.room.lv.D.platform),
			"each regional finale puts its traversal equipment in the playable maze")
		var site: Dictionary = main.room.lv.landmark
		if destination == egypt.ALEXANDRIA:
			P.place(Vector2(final_door.x + 4, final_door.y + final_door.h - P.H))
			main._unhandled_input(delivery_press)
			check(main.state == "play", "the harbour delivery waits for the lantern")
			var raft: Dictionary = main.room.oneway.filter(func(deck): return deck.get("route_platform") == "dock")[0]
			var initial_height: float = raft.y
			main.room.update_movers(0.15, P)
			check(not is_equal_approx(raft.y, initial_height), "the harbour raft rises and falls")
		if destination == egypt.SINAI:
			P.hp = P.max_hp - 30
		P.place(Vector2(site.x + 12, site.y + site.h - P.H))
		main._update_landscape()
		check(site.visited, "the landscape landmark can be reached and activated")
		if destination == egypt.SINAI:
			check(P.hp == P.max_hp - 5, "the oasis restores 25 health")
			main._update_landscape()
			check(P.hp == P.max_hp - 5, "the oasis only restores health once")
		P.place(Vector2(final_door.x + 4, final_door.y + final_door.h - P.H))
		main._unhandled_input(delivery_press)
		check(main.state == "play", "the regional finale waits for its guardian")
		var guardian68: Dictionary = main.room.lv.finale_guard
		main.combat.damage_enemy(guardian68, 3000.0, 0.0, false)
		main._unhandled_input(delivery_press)
		if main.state == "deliver":
			main.run.live = true
			main._after_deliver()
		check(not main.journal_entry(str(destination)).get("cards", []).is_empty(), "the delivery stores its ending in the route journal")
		check(main.state == "cut" and main.menus._story.cards[0][1] == main.room.lv.D.ending[0],
			"the final delivery plays the destination's own ending")
	# Reproduce a Round 52 save that retained the previous night's split times.
	main.run.district_times = [22.0, 23.0, 24.0, 25.0, 26.0, 27.0]
	main.run.delivered = 6
	main.menus._story_end()
	check(main.state == "over" and main.menus.page == "over", "a later-night receipt survives extra times from an old save")
	main.next_night()
	check(main.run.district_times.is_empty(), "a new night starts fresh receipt times")
	Save.meta.route_journal = {}
	main.menus.show_route_journal(main.menus.show_title)
	check(main.menus.page == "route_journal", "the route journal opens")
	# The District Journal derives its three states from the existing profile and route journal.
	var district_meta81: Dictionary = Save.meta.duplicate(true)
	Save.meta = {noor = 0, lv = {}, district_progress = {}, route_journal = {}}
	check(main.menus.district_state(1) == "unvisited", "a fresh profile marks Islamic Cairo unvisited")
	Save.record_district_step(1, "discovered")
	check(main.menus.district_state(1) == "progress", "a saved discovery marks Islamic Cairo in progress")
	Save.record_district_step(1, "objective"); Save.record_district_step(1, "collected"); Save.record_district_step(1, "delivered")
	check(main.menus.district_state(1) == "complete", "all saved district steps mark Islamic Cairo complete")
	check(main.menus.district_state(12) == "unvisited", "a region with no route record stays unvisited")
	Save.meta.route_journal["12"] = {gateway = 2, cards = []}
	check(main.menus.district_state(12) == "progress", "a discovered regional route shows in progress")
	Save.meta.route_journal["12"].cards = [["", "Ending", "نهاية", "radio"]]
	check(main.menus.district_state(12) == "complete", "a recorded regional ending marks its district complete")
	Save.meta.district_progress["3"] = ["discovered"]
	Save.meta.route_journal["3"] = {gateway = 1, cards = [["", "Ending", "نهاية", "radio"]]}
	check(main.menus.district_state(3) == "progress", "an ending does not skip the district's incomplete checklist")
	main.menus.show_district_journal(main.menus.show_title)
	check(main.menus.page == "district_journal", "the District Journal opens from the title")
	Save.meta = district_meta81
	main.new_run(7, false)
	main.loop = 1
	main.run.live = true
	main.run.stage = 1
	main.run.route[1] = egypt.FIFTH
	main.di = egypt.FIFTH
	main.start_district()
	var sinai_door53: Dictionary = main.room.lv.exits.filter(func(door): return door.get("regional", false))[0]
	main._discover_exits(sinai_door53.cell)
	check(main.journal_entry(str(egypt.SINAI)).gateway == egypt.FIFTH and main.journal_entry(str(egypt.SINAI)).cards.is_empty(),
		"discovering the Sinai door records its gateway")
	main._mark_journal(str(egypt.SINAI), egypt.FIFTH, [["", "A tested ending", "نهاية", "radio"]])
	main._discover_exits(sinai_door53.cell)
	check(main.journal_entry(str(egypt.SINAI)).cards.size() == 1, "rediscovery preserves a completed route")
	main.next_night(false, false, egypt.SINAI)
	check(main.room.lv.exits.any(func(door): return door.to == egypt.FIFTH), "choosing completed Sinai guarantees Fifth Settlement at Downtown")
	check(main.room.lv.exits[0].to != main.room.lv.exits[1].to, "the guaranteed route still has a distinct alternate")
	main.continue_run()
	check(main.room.lv.exits.any(func(door): return door.to == egypt.FIFTH), "Continue preserves the guaranteed gateway")
	# Compare the same Downtown seed with and without the optional later-night opening.
	var shortcut_count55 := 0
	for seed55 in [3, 7, 11, 42, 99, 1234]:
		var plain55: Dictionary = main.MazeGen.new().generate(0, 1, seed55, main.data, true)
		var shortcut55: Dictionary = main.MazeGen.new().generate(0, 1, seed55, main.data, true, false, -1, true)
		var link55: Array = shortcut55.maze.courier_shortcut
		if link55.size() == 2 and shortcut55.maze.adj[link55[0]].has(link55[1]) and not plain55.maze.adj[link55[0]].has(link55[1]):
			shortcut_count55 += 1
	check(shortcut_count55 >= 4, "later regular nights carve real Downtown shortcuts across the sampled seeds")
	var stops55 := 0
	for district55 in range(1, 11):
		main.new_run(7, false)
		main.di = district55
		main.loop = 1
		main.run.stage = 2 if district55 == 3 else 1
		main.start_district()
		var stop55: Dictionary = main.room.lv.get("campaign_stop", {})
		if stop55.is_empty():
			print("Missing district stop %d" % district55)
			continue
		stops55 += 1
		P.place(Vector2(stop55.x - P.W * 0.5, stop55.y - P.H))
		var money55: int = P.coins
		main._update_campaign_section()
		var reward55: int = P.coins
		main._update_campaign_section()
		check(stop55.claimed and P.coins == reward55 and reward55 >= money55, "the district stop grants its reward once")
	check(stops55 == 10, "all ten older districts and gateways expose a signature stop on the tested route")
	main.new_run(7, false)
	main.di = 3
	main.run.stage = 2
	main.start_district()
	main.combat.spawn_boss()
	var boss55: Dictionary = main.combat.boss
	boss55.cd = 0.0
	var target55: float = boss55.min_x + 100.0
	main.combat._upd_boss(boss55, 0.1, target55)
	var aim55: float = boss55.get("dive_target", -1.0)
	check(boss55.state == "wind" and is_equal_approx(aim55, target55), "Giza marks the target as the dive winds up")
	boss55.t = 1.0
	main.combat._upd_boss(boss55, 0.1, target55 + 350.0)
	check(boss55.state == "dive" and is_equal_approx(aim55, float(boss55.dive_target)), "moving away during the tell does not redirect the dive")
	check(main.WHO.nour == ["Sotouhy", "سطوحي"], "cutscene speaker names use Sotouhy in both languages")
	var ardi_count56 := 0
	for seed56 in range(1, 26):
		if posmod(hash([seed56, 1, "ardi"]), 4) != 0:
			continue
		main.new_run(seed56, false)
		main.loop = 1
		main.run.stage = 1
		main.di = 2
		main.start_district()
		var origin56: Dictionary = main.room.lv.get("ardi_site", {})
		if origin56.is_empty():
			continue
		ardi_count56 += 1
		check(main.room.cells[origin56.cell].kind == "under", "Ardi waits underneath Sotouhy's rooftops")
		P.place(Vector2(origin56.x - 60.0, origin56.y - P.H))
		main._update_ardi()
		main._update_ardi()
		var matches56: Array = main.room.lv.enemies.filter(func(enemy): return enemy.get("ardi", false))
		check(matches56.size() == 1 and matches56[0].state == "rise", "Ardi emerges once when the player approaches")
		var noor56: int = P.noor
		main.combat.kill_enemy(matches56[0], false)
		check(P.noor == noor56 + 12, "defeating Ardi pays the encounter bonus")
		main.start_district()
		check(not main.room.lv.has("ardi_site"), "the defeated Ardi encounter stays cleared after reload")
		break
	check(ardi_count56 == 1, "a sampled later-night seed has an eligible rare encounter")
	main.hud._process(0.0)
	check(main.hud.door_action.offset_top > 400.0 and main.hud.msg.offset_top > 350.0, "gameplay prompts and notices stay in the lower HUD")
	main.new_run(7, false)
	main.start_district()
	var pad58: Node2D = main.hud.pad
	pad58.force = true
	pad58._process(0.0)
	var old_nour_pos58 := Vector2(P.x, P.y)
	place_nour_at_hud_screen(main, pad58.to_global(pad58.STICK_CENTER))
	pad58._process(0.0)
	var has_stick_alpha58: bool = pad58.get_property_list().any(func(prop): return prop.name == "_stick_alpha")
	var stick_alpha58: float = float(pad58.get("_stick_alpha")) if has_stick_alpha58 else 1.0
	check(has_stick_alpha58 and stick_alpha58 < 0.3, "the overlapped analog stick artwork fades")
	var touch58 := InputEventScreenTouch.new()
	touch58.index = 0
	touch58.pressed = true
	touch58.position = pad58.STICK_CENTER
	pad58._input(touch58)
	check(is_zero_approx(pad58.movement_axis()), "touching the centre of the stick does not move Sotouhy")
	var drag58 := InputEventScreenDrag.new()
	drag58.index = 0
	drag58.position = pad58.STICK_CENTER + Vector2(33, 0)
	pad58._input(drag58)
	check(pad58.movement_axis() > 0.2 and pad58.movement_axis() < 0.85 and stick_alpha58 < 0.3, "a faded stick still gives proportional movement")
	drag58.index = 1
	drag58.position = pad58.STICK_CENTER - Vector2(55, 0)
	pad58._input(drag58)
	check(pad58.movement_axis() > 0.0, "a second finger does not take over the movement stick")
	main.map_open = true
	pad58._process(0.0)
	var map_stick_alpha58: float = float(pad58.get("_stick_alpha")) if has_stick_alpha58 else 0.0
	check(is_equal_approx(map_stick_alpha58, 1.0) and is_equal_approx(jb.modulate.a, 1.0) and map_up.visible and is_equal_approx(map_up.modulate.a, 1.0),
		"opening the map restores control opacity without changing map-button visibility")
	main.map_open = false
	check(is_zero_approx(pad58.movement_axis()), "opening the map clears touch movement")
	pad58._input(touch58)
	drag58.index = 0
	pad58._input(drag58)
	check(pad58.movement_axis() < -0.8, "full-left drag gives full left movement")
	touch58.pressed = false
	pad58._input(touch58)
	check(is_zero_approx(pad58.movement_axis()), "lifting the movement thumb stops motion")
	P.place(old_nour_pos58)
	pad58.force = false
	pad58._process(0.0)
	for action59 in ["jump", "attack", "weapon_alt", "dash"]:
		main._open_map(false)
		var confirm59 := InputEventAction.new()
		confirm59.action = action59
		confirm59.pressed = true
		Input.action_press(action59)
		main._unhandled_input(confirm59)
		check(not main.map_open and not main._gameplay_action_ready(action59), "closing the map consumes the %s press" % action59)
		Input.action_release(action59)
		await get_tree().process_frame
		await get_tree().process_frame
		check(main._gameplay_action_ready(action59), "the %s action works again after release" % action59)
	Input.action_press("jump")
	main.resume()
	check(not main._gameplay_action_ready("jump"), "a held menu-confirm button does not jump when play resumes")
	Input.action_release("jump")
	await get_tree().process_frame
	await get_tree().process_frame
	check(main._gameplay_action_ready("jump"), "jump is restored after releasing the menu-confirm button")
	var fingerprints62 := {}
	for seed62 in [3, 7, 42]:
		main.new_run(seed62, false)
		main.di = 1
		main.run.stage = 1
		main.run.route[1] = 1
		main.run.live = true
		main.start_district()
		var maze62: Dictionary = main.room.lv.maze
		var plan62: Dictionary = maze62.lantern_plan
		fingerprints62[str(plan62.links)] = true
		check(plan62.roofs.front() == plan62.alley.front() and plan62.roofs.back() == plan62.alley.back(),
			"both Islamic Cairo routes meet at the same fork and kiosk")
		var connected62 := true
		for path62 in [plan62.roofs, plan62.alley, plan62.cache]:
			for i62 in range(1, path62.size()):
				var a62: int = path62[i62 - 1]
				var b62: int = path62[i62]
				connected62 = connected62 and maze62.adj[a62].has(b62) and maze62.adj[b62].has(a62)
				var ax62: int = a62 % maze62.cols
				var ay62: int = a62 / maze62.cols
				if absi(a62 - b62) == maze62.cols:
					var top62 := mini(a62, b62)
					var top_cell62: Dictionary = maze62.cells[top62]
					connected62 = connected62 and top_cell62.down and maze62.cells[maxi(a62, b62)].up
					connected62 = connected62 and main.room.tile_at(top_cell62.x + 450, top_cell62.y + 481) == "="
				else:
					var left62 := mini(ax62, b62 % maze62.cols)
					connected62 = connected62 and main.room.tile_at((left62 + 1) * 960 - 15, ay62 * 540 + 465) == "."
		check(connected62, "all planned branch and cache edges have reciprocal paths and carved landings")
		check(climb_lantern_shaft(main.room, maze62.cells[plan62.fork]), "the fork shaft can be climbed with the starting jump and dropped back through")
		check(climb_lantern_shaft(main.room, maze62.cells[plan62.join]), "the alley exit shaft has the same two-way physical traversal")
		check(maze62.adj[plan62.reward].size() == 1 and main.room.lv.chests.any(func(chest): return chest.cell == plan62.reward),
			"the dead end contains its treasure")
		check(main.room.lv.kiosks.any(func(kiosk): return kiosk.cell == plan62.join)
			and main.room.lv.door.cell == plan62.exit, "the routes reach the actual kiosk and delivery")
		main.continue_run()
		check(main.room.lv.maze.lantern_plan == plan62, "Continue rebuilds the exact lantern maze")
	check(fingerprints62.size() == 3, "three lantern-maze seeds have different layouts")
	Save.meta.suspend.run.erase("lantern_layout")
	main.continue_run()
	check(main.room.lv.maze.lantern_plan.is_empty(), "a pre-prototype save keeps its original district layout")
	main.new_run(7, true)
	main.di = 1
	main.run.stage = 1
	main.run.route[1] = 1
	main.start_district()
	check(main.room.lv.maze.lantern_plan.is_empty(), "Daily City keeps the original Islamic Cairo generator")
	main.new_run(64, false)
	P.hp = 60
	check(P.flasks == 3 and P.drink_flask() and P.hp == 95 and P.flasks == 2, "fresh runs carry three flasks and drinking restores 35 life")
	P.hp = P.max_hp
	check(not P.drink_flask() and P.flasks == 2, "full life does not waste a charge")
	P.mana = P.mana_max - 2.0
	P.regenerate_mana(1.0)
	check(is_equal_approx(P.mana, P.mana_max - 1.0), "mana recovers one point per active gameplay second")
	P.regenerate_mana(3.0)
	check(P.mana == P.mana_max, "passive mana stops at the cap")
	main.start_district()
	P.flasks = 1
	main._suspend()
	P.flasks = 0
	main.continue_run()
	check(P.flasks == 1, "Continue restores flask charges from the checkpoint")
	Save.meta.suspend.nour.erase("flasks")
	main.continue_run()
	check(P.flasks == 3, "a save from before flasks starts with three charges")
	check(main.combat.SECONDS.has("kanzaya") and main.combat.weapon_ids().has("kanzaya"), "Kanzaya is a throwing weapon available to either slot")
	main.new_run(3, false)
	main.start_district()
	P.sec = "kanzaya"
	main.combat.on_secondary()
	check(main.room.lv.proj.back().id == "kanzaya", "throwing Kanzaya launches the can")
	var dog63 := {x = 40, y = 100, w = 30, h = 20}
	var bird63 := {x = 55, y = 105, w = 18, h = 12}
	main.room.lv.dogs = [dog63]
	main.room.lv.birds = [bird63]
	var animal_money67: int = main.room.lv.coins.size()
	var animal_noor67: int = main.room.lv.orbs.size()
	main.combat._hit_animals({x = 20, y = 80, w = 80, h = 50}, 15, [])
	check(dog63.hp == 13 and bird63.defeated, "a hit reduces dog health and can defeat a pigeon")
	main.combat._hit_animals({x = 20, y = 80, w = 80, h = 50}, 15, [])
	check(dog63.defeated, "dogs can be defeated after taking damage")
	main.combat._hit_animals({x = 20, y = 80, w = 80, h = 50}, 15, [])
	check(main.room.lv.coins.size() == animal_money67 + 3 and main.room.lv.orbs.size() == animal_noor67 + 1, "wildlife loot is granted exactly once")
	_check_wildlife_abilities(main)
	var layout_seeds63 := preload("res://scripts/lantern_maze.gd")
	var distinct_seeds63 := {}
	for map63 in range(layout_seeds63.LAST_CALL + 1):
		for variant63 in range(3):
			distinct_seeds63[layout_seeds63.seed_for(map63, variant63)] = true
	check(distinct_seeds63.size() == 45, "each campaign map has its own three seeds")
	for district63 in main.data.districts.size():
		var variants63 := {}
		for seed63 in [3, 7, 42]:
			main.new_run(seed63, false)
			main.di = district63
			main.run.stage = 0 if district63 == 0 else (2 if district63 == 3 or district63 >= 11 else 1)
			if main.run.stage > 0:
				main.run.route[1] = district63
			main.loop = 1
			main.start_district()
			var layout63: Dictionary = main.room.lv
			check(layout63.exits.all(func(door): return layout63.maze.dist[door.cell] >= 0), "district %d seed %d connects every exit" % [district63, seed63])
			if district63 in [12, 13]:
				var lower: String = "wadi_ledge" if district63 == 12 else "quay_steps"
				var upper: String = "oasis_terrace" if district63 == 12 else "temple_gallery"
				check(layout63.oneway.any(func(deck): return deck.route_platform == lower) and layout63.oneway.any(func(deck): return deck.route_platform == upper),
					"the regional course has distinct low and high photo landmark platforms")
			if layout63.has("landscape"):
				var geometry63: Array = layout63.oneway.map(func(deck): return [deck.x, deck.y, deck.get("mover", {}).get("sp", 0)])
				variants63[str(geometry63)] = true
			else:
				var rooms63: Array = layout63.maze.cells.map(func(cell): return cell.tpl)
				variants63[str([rooms63, layout63.maze.adj])] = true
		check(variants63.size() == 3, "district %d differs across all three gallery seeds" % district63)
	var tower_variants63 := {}
	for seed63 in [3, 7, 42]:
		main.new_run(seed63, false)
		main.di = 3
		main.run.stage = 2
		main.run.final_signal = true
		main.start_district()
		var decks63: Array = main.room.lv.oneway.map(func(deck): return [deck.x, deck.y])
		tower_variants63[str(decks63)] = true
	check(tower_variants63.size() == 3, "Last Call has three distinct platform layouts")
	main.new_run(7, false)
	main.di = 1
	main.start_district()
	var drop63: Dictionary = main.room.lv.maze.drops
	var source63: int = drop63.keys()[0]
	var point63 := Vector2(drop63[source63], main.room.CH * 2.0 - 62.0)
	P.safe = main.room.spawn_point()
	P.floor_safe.clear()
	P.x = point63.x
	P.y = point63.y
	var safe63: Vector2 = P._pit_recovery()
	check(safe63.is_finite() and safe63.y >= main.room.CH, "bottom-floor recovery never returns to a rooftop checkpoint")
	for protected_ticket_enemy in [{type = "smoke", roaming = true}, {type = "lantern", elite = true}, {type = "smoke", arena = true}, {type = "rigl"}, {type = "tuktuk"}, {type = "tower"}]:
		check(not main._ticket_regular_enemy(protected_ticket_enemy), "ticket spacing preserves protected %s encounters" % protected_ticket_enemy.type)
	check(main._ticket_regular_enemy({type = "lantern"}), "ticket spacing can clear ordinary projectile enemies")
	for ticket_seed in [3, 42, 65]:
		main.new_run(ticket_seed, false)
		main.start_district()
		var cast: Array = main.room.lv.enemies
		var ushers := cast.filter(func(enemy): return enemy.has("ticket_floor"))
		var partners := cast.filter(func(enemy): return enemy.get("ticket_partner", false))
		check(ushers.size() == 1 and partners.size() == 1, "Downtown seed %d pairs the usher with one smoke afreet" % ticket_seed)
		if ushers.size() != 1 or partners.size() != 1:
			continue
		var usher: Dictionary = ushers[0]
		var ticket_center := Vector2(usher.x + usher.w * 0.5, usher.ticket_floor)
		var ticket_cell: int = main.room.cell_of(ticket_center.x, ticket_center.y - 20.0)
		check(main.room.cells[ticket_cell].kind == "roof", "Downtown seed %d puts Fathy on an open rooftop" % ticket_seed)
		check(ticket_center.distance_to(main.room.spawn_point()) >= 400.0, "Downtown seed %d leaves room to learn the controls before Fathy" % ticket_seed)
		var interference := cast.filter(func(enemy):
			return enemy != usher and enemy != partners[0] and absf(enemy.x + enemy.w * 0.5 - ticket_center.x) < 420.0 and absf(enemy.y + enemy.h - ticket_center.y) < 250.0)
		check(interference.is_empty(), "Downtown seed %d has a clear ticket teaching space" % ticket_seed)
		var booth89: Dictionary = main.room.lv.get("ticket_booth", {})
		check(not booth89.is_empty(), "Downtown generates Fathy's old ticket booth")
		if not booth89.is_empty():
			check(absf(booth89.x - ticket_center.x) < 100.0 and is_equal_approx(booth89.y, ticket_center.y), "ticket booth belongs to the same encounter landing")
			check(main.room.tile_at(booth89.x, booth89.y + 4.0) == "#" and main.room.tile_at(booth89.x, booth89.y - 30.0) == ".", "ticket booth sits on the roof without blocking the approach")
		var lang89: String = Lang.lang
		var tips89: bool = Save.settings.get("tips", true)
		Save.settings.tips = true
		Lang.lang = "en"
		main.hud._card_t = main.hud._card_len + 1.0
		main.hud.map_full.wp = ticket_cell
		P.place(Vector2(ticket_center.x - 230.0 - P.W * 0.5, ticket_center.y - P.H))
		main.hud._process(0.0)
		var clue89: String = main.hud.ticket_hint.text
		check(main.hud.ticket_hint.visible and "paper roll" in clue89, "approaching Fathy gives a diegetic clue before he attacks")
		main.hud.cine._process(0.0)
		check(not main.hud.cine._arrow.is_empty(), "the approach clue does not suppress navigation")
		Lang.lang = "ar"
		main.hud._process(0.0)
		check(main.hud.ticket_hint.visible and not main.hud.ticket_hint.text.is_empty() and main.hud.ticket_hint.text != clue89, "the booth approach clue is localized")
		Save.settings.tips = false
		main.hud._process(0.0)
		check(not main.hud.ticket_hint.visible, "the approach clue respects disabled tips")
		Save.settings.tips = tips89
		Lang.lang = lang89
		P.place(Vector2(ticket_center.x - 230.0 - P.W * 0.5, ticket_center.y + 540.0 - P.H))
		main.hud._process(0.0)
		check(not main.hud.ticket_hint.visible, "the approach clue does not leak through floors")
		main.hud.map_full.wp = -1
		var combat = main.combat
		var target: float = usher.x + 58.0
		var feet: float = usher.ticket_floor
		usher.cd = 0.0
		P.x = target - 10.0
		P.y = feet - P.H
		P.hp = 100
		combat._update_ticket_usher(usher, target, feet)
		check(usher.state == "wind" and P.hp == 100 and not combat._ticket_partner_can_attack(partners[0]),
			"the ticket warning is safe and the smoke partner waits")
		var intro: String = Lang.t(usher.native.en, usher.native.ar)
		check(combat.floaters.filter(func(f): return f.txt == intro).size() == 1, "Fathy announces his name on the first warning")
		var cine88 = main.hud.cine
		var bars88 = main.hud.bars
		main.hud.map_full.wp = ticket_cell
		check(not main.hud.map_full.wp_aim().is_empty(), "a waypoint remains available during the ticket encounter")
		cine88._process(0.0)
		check(cine88._arrow.is_empty(), "the route arrow yields during the ticket warning")
		var lang88: String = Lang.lang
		for language88 in ["en", "ar"]:
			Lang.lang = language88
			var name88: String = Lang.t(usher.native.en, usher.native.ar)
			for x88 in [18.0, 480.0, 942.0]:
				var layout88: Dictionary = bars88._floater_layout(Vector2(x88, 220.0), name88, true) if bars88.has_method("_floater_layout") else {x = x88 - 100.0, width = 200.0, font_size = 26}
				var needed88: float = bars88._font().get_string_size(name88, HORIZONTAL_ALIGNMENT_LEFT, -1, layout88.font_size).x
				check(layout88.width >= needed88 and layout88.x >= 0 and layout88.x + layout88.width <= 960.0, "full introduction fits on screen in %s at x=%d" % [language88, int(x88)])
		Lang.lang = lang88
		main.hud._card_t = main.hud._card_len + 1.0
		main.hud.say("Tip: unrelated", "اختبار", 4.0)
		main.hud._process(0.25)
		check(not main.hud.msg.visible and is_equal_approx(main.hud._msg_t, 4.0), "the ticket warning suspends optional notifications")
		if usher.state == "wind":
			usher.t = usher.native.wind
			P.y -= 30.0
			var particles_before: int = combat.parts.size()
			combat._update_ticket_usher(usher, target, feet - 30.0)
			check(usher.state == "rewind" and P.hp == 100, "a jump clears the ticket strip and leaves a recovery window")
			cine88._process(0.0)
			check(cine88._arrow.is_empty(), "the route arrow stays hidden during the counterattack window")
			check(combat.parts.size() > particles_before, "a missed ticket snap still scatters paper fragments")
			usher.t = 0.60
			usher.anim = usher.last_cast + 0.60
			check(not combat._ticket_partner_can_attack(partners[0]), "the partner leaves a full landing and counterattack opportunity")
			usher.state = "hurt"
			check(not combat._ticket_partner_can_attack(partners[0]), "a counterattack does not prematurely release the smoke partner")
			usher.state = "rewind"
			usher.t = 0.90
			usher.anim = usher.last_cast + 0.90
			combat._update_ticket_usher(usher, target, feet - 30.0)
			check(usher.state == "idle" and combat._ticket_partner_can_attack(partners[0]), "the recovery ends before the partner resumes")
			_test_round91_ticket_recovery_boundaries(main, usher, partners[0])
			cine88._process(0.0)
			check(not cine88._arrow.is_empty() and main.hud.map_full.wp == ticket_cell, "the route arrow returns without losing the selected waypoint")
			P.place(Vector2(ticket_center.x - 230.0 - P.W * 0.5, ticket_center.y - P.H))
			main.hud._process(0.0)
			check(not main.hud.ticket_hint.visible, "the introduction clue ends after the first ticket attack")
			P.x = target - 10.0
		usher.cd = 0.0
		P.y = feet - P.H
		P.inv = 0.0
		combat._update_ticket_usher(usher, target, feet)
		if usher.state == "wind":
			usher.t = usher.native.wind
			combat._update_ticket_usher(usher, target, feet)
		check(P.hp < 100, "standing in the marked ticket strip until the snap deals damage")
		check(combat.floaters.filter(func(f): return f.txt == intro).size() == 1, "Fathy does not repeat his introduction on subsequent attacks")
	for route65 in [0, 1]:
		main.new_run(65, false)
		main.start_district()
		var door65: Dictionary = main.room.lv.exits[route65]
		check(main.door_preview(door65) != main.door_destination(door65), "the door previews its route reward")
		var prev_lang: String = Lang.lang
		Lang.lang = "en"
		var preview_en: String = main.door_preview(door65)
		if route65 == 0:
			check("on time" in preview_en and "now" in preview_en and "25" in preview_en and "15" in preview_en, "Express separates immediate money from the timed reward")
		else:
			check("collect" in preview_en.to_lower() and "flask" in preview_en and "finale" in preview_en, "Supplies explains that collecting the cache unlocks the rewards")
		Lang.lang = "ar"
		var preview_ar: String = main.door_preview(door65)
		check(preview_ar != preview_en and ("25" in preview_ar if route65 == 0 else "لو" in preview_ar or "جمع" in preview_ar), "the route condition is also explained in Masri")
		_test_round92_route_preview(main, door65, route65)
		Lang.lang = "en"
		main.hud._card_t = main.hud._card_len + 1.0
		P.place(Vector2(door65.zone.x + 2.0, door65.zone.y + 2.0))
		_test_round92_door_layout(main, route65)
		main.hud.say("Tip: unrelated", "اختبار", 4.0)
		main.hud._process(0.25)
		check(main.hud.door_action.visible and not main.hud.msg.visible and is_equal_approx(main.hud._msg_t, 4.0), "door prompts suspend optional notices without losing their reading time")
		main.hud.say("Delivery blocked", "اختبار", 4.0)
		main.hud._process(0.25)
		check(main.hud.msg.visible and main.hud._msg_t < 4.0, "important delivery notices remain visible at a door")
		P.place(main.room.spawn_point())
		main.hud.say("Tip: resume", "اختبار", 4.0)
		main.hud._process(0.25)
		check(main.hud.msg.visible and main.hud._msg_t < 4.0 and not main.hud.door_action.visible, "optional notices show normally away from a door")
		Lang.lang = prev_lang
		P.coins = 0
		P.flasks = 1
		main._deliver(door65)
		check(main.run.route[1] == door65.to, "the selected route is recorded")
		check(P.coins == (15 if route65 == 0 else 0) and P.flasks == 2,
			"the selected route grants its matching reward")
	main.new_run(66, false)
	main.start_district()
	main._deliver(main.room.lv.exits[0])
	check(main.run.get("shift", {}).get("kind") == "express", "the rooftop door selects the express contract")
	main.new_run(66, false)
	main.start_district()
	main._deliver(main.room.lv.exits[1])
	check(main.run.get("shift", {}).get("kind") == "supplies", "the lower door selects the supply contract")
	for district66 in [1, 2, 4, 5, 6, 7, 8, 9, 10]:
		for seed66 in [3, 7, 42]:
			main.new_run(seed66, false)
			main.di = district66
			main.loop = 1
			main.run.stage = 1
			main.run.route[1] = district66
			main.run.shift = {kind = "supplies"}
			main.start_district(false)
			var pickup66: Dictionary = main.room.lv.get("shift_pickup", {})
			check(not pickup66.is_empty() and main.room.lv.maze.dist[pickup66.cell] >= 0,
				"district %d seed %d has a reachable supply cache" % [district66, seed66])
			if pickup66.is_empty():
				continue
			P.flasks = 0
			P.place(Vector2(pickup66.x, pickup66.y))
			main._update_shift_pickup()
			main._update_shift_pickup()
			check(P.flasks == 1 and main.run.shift.picked_up, "the cache pays once")
			main._settle_shift()
			check(main.run.shift.outcome == "stocked", "a collected cache records a stocked delivery")
	_test_round91_express_boundaries(main)
	_test_round91_supply_skip(main)
	main.run.stage = 2
	main.di = 3
	P.flasks = 0
	P.hp = 20
	main.start_district(false)
	main.start_district(false)
	check(P.flasks == 1 and P.hp == 55, "entering the finale grants supply aid once")
	main.run.stage = 1
	main.run.shift = {kind = "express", started = 0.0}
	main.run.time = 0.0
	P.coins = 0
	main._settle_shift()
	main._settle_shift()
	check(P.coins == 25 and main.run.shift.outcome == "on_time", "express pays only once")
	main.run.stage = 2
	main.run.final_signal = true
	main.start_district(false)
	check(main.room.lv.relays_lit == 1 and main.room.lv.relays[0].lit, "on-time express pre-tunes the first Last Call relay")
	main.run.stage = 1
	main.run.shift = {kind = "express", started = 0.0}
	main.run.time = 600.0
	main._settle_shift()
	check(P.coins == 25 and main.run.shift.outcome == "late", "late deliveries finish without the bonus")
	main.menus.show_title()
	check(main.menus.root.find_child("PatchNotesTab", true, false) != null, "the title menu exposes a patch notes side tab")
	main.menus.show_patch_notes()
	check(main.menus.page == "patch_notes", "the patch notes tab opens")
	main.menus._back.call()
	check(main.menus.page == "title", "patch notes return to the title")
	var signatures67 := {}
	var patterns67 := {}
	for district67 in main.data.districts.size():
		main.new_run(67, false)
		main.di = district67
		main.start_district(false)
		var natives67: Array = main.room.lv.enemies.filter(func(enemy): return enemy.type == "district")
		check(natives67.size() == 1, "district %d has one native normal enemy" % district67)
		if natives67.size() == 1:
			signatures67[natives67[0].native.ar] = true
			var enemy67: Dictionary = natives67[0]
			patterns67[str(enemy67.native.shots)] = true
			enemy67.cd = 0.0
			var aim67 := Vector2(enemy67.x + 90.0, enemy67.y + 15.0)
			main.combat._update_district_afreet(enemy67, aim67)
			enemy67.t = enemy67.native.wind
			var before67: int = main.room.lv.proj.size()
			main.combat._update_district_afreet(enemy67, aim67)
			check(main.room.lv.proj.size() - before67 == enemy67.native.shots.size(), "the district attack emits its programmed pattern")
	check(signatures67.size() == 14 and patterns67.size() == 14, "native names and attacks are distinct across all districts")
	for region68 in [11, 12, 13]:
		main.new_run(68, false)
		main.di = region68
		main.run.stage = 2
		main.start_district(false)
		check(main.room.lv.has("finale_guard"), "each regional ending has a boss")
		var final68: Dictionary = main.room.lv.finale_guard
		main.combat._update_finale_afreet(final68, Vector2(final68.x - 70.0, final68.y + 20.0))
		var initial68: Array = final68.native.shots
		final68.hp = final68.max * 0.45
		main.combat._update_finale_afreet(final68, Vector2(final68.x - 70.0, final68.y + 20.0))
		check(final68.second_phase and final68.native.shots != initial68, "the guardian switches to its second attack cycle")
	main.new_run(68, false)
	main.start_district(false)
	P.flasks = 0
	main._deliver(main.room.lv.exits[0])
	check(P.flasks == 1, "clearing a district refills one flask")
	P.flasks = 0
	main.next_night()
	check(P.flasks == P.MAX_FLASKS, "starting a harder night refills all flasks")
	main.new_run(70, false)
	main.run.explore_delivery = true
	main.start_district(false)
	var door70: Dictionary = main.room.lv.exits[0]
	P.place(Vector2(door70.x + 4, door70.y + door70.h - P.H))
	main._try_delivery_door()
	check(main.state == "play", "a newly discovered door is locked before the exploration threshold")
	var maze70: Dictionary = main.room.lv.maze
	var required70: int = main.delivery_exploration().y
	var added70 := 0
	maze70.seen.fill(0)
	for cell70 in maze70.dist.size():
		if maze70.dist[cell70] >= 0 and added70 < required70:
			maze70.seen[cell70] = 1
			added70 += 1
	main._try_delivery_door()
	check(main.state == "deliver", "a regular delivery unlocks with the required reachable rooms")
	check(main.combat.WEAPONS.has("signal_mirror") and main.combat.SECONDS.has("thread_spool"), "both ranged workshop tools are registered")
	for district71 in range(11):
		for seed71 in [3, 7, 42]:
			main.new_run(seed71, false)
			main.run.far_exits = true
			main.run.stage = 0 if district71 == 0 else (2 if district71 == 3 else 1)
			main.run.route[1] = district71
			main.di = district71
			main.loop = 0 if district71 in [0, 3] else 1
			main.start_district(false)
			var maze71: Dictionary = main.room.lv.maze
			var minimum71 := ceili(maze71.dist.size() * 0.75)
			check(main.room.lv.exits.all(func(door): return maze71.dist[door.cell] + 1 >= minimum71),
				"district %d seed %d puts every exit at least three quarters through the maze" % [district71, seed71])
			check(main.delivery_exploration() == Vector2i.ZERO, "the far-exit run never shows the old discovery quota")
	var old_resolution72: int = Save.settings.display_size
	main.new_run(72, false)
	main.run.far_exits = true
	main.run.varied_rooms = true
	main.start_district(false)
	Save.settings.display_size = 0
	main.apply_display_quality()
	main._apply_cam()
	var width72: float = main.world_viewport.size.x / main.cam.zoom.x
	check(main.world_viewport.size == Vector2i(1280, 720), "720p sets the world render target")
	Save.settings.display_size = 3
	main.apply_display_quality()
	main._apply_cam()
	check(main.world_viewport.size == Vector2i(2560, 1440) and is_equal_approx(width72, main.world_viewport.size.x / main.cam.zoom.x),
		"1440p doubles pixel dimensions without changing world framing")
	Save.settings.display_size = old_resolution72
	main.apply_display_quality()
	for district72 in range(11):
		for seed72 in [3, 7, 42]:
			main.new_run(seed72, false)
			main.run.far_exits = true
			main.run.varied_rooms = true
			main.run.stage = 0 if district72 == 0 else (2 if district72 == 3 else 1)
			main.run.route[1] = district72
			main.di = district72
			main.loop = int(district72 not in [0, 3])
			main.start_district(false)
			var maze72: Dictionary = main.room.lv.maze
			var minimum72 := ceili(maze72.dist.size() * 0.75)
			check(main.room.lv.exits.all(func(door): return maze72.dist[door.cell] + 1 >= minimum72),
				"the varied hall route keeps all delivery doors in the final part of the maze")
			check(maze72.cells.any(func(cell): return cell.left and cell.right), "the varied map has a long cross-room hallway")
	var blocked_seams73 := true
	for cell73 in main.room.cells:
		if cell73.kind == "closed":
			continue
		for side73 in [[cell73.left, 0], [cell73.right, main.room.TCOL - 1]]:
			if not side73[0]:
				for row73 in main.room.TROW:
					if main.room.tile_at(cell73.x + (side73[1] + 0.5) * main.room.TS, cell73.y + (row73 + 0.5) * main.room.TS) != "#":
						blocked_seams73 = false
	check(blocked_seams73, "wall seams with no connection are solid from floor to ceiling")
	var wall75 := {x = 120.0, y = 420.0, w = 30, h = 30, crack = true, hp = 2}
	main.room.solids.append(wall75)
	main.room.refresh_all()
	check(main.room._cracked_walls.has(wall75), "a cracked wall is included when the room refreshes")
	main.combat.hit_crack(wall75, 1)
	check(wall75.hp == 1 and main.room._cracked_walls.has(wall75), "damage updates the same cracked wall the room draws")
	main.combat.hit_crack(wall75, 1)
	check(not main.room._cracked_walls.has(wall75) and not main.room.solids.has(wall75), "breaking a cracked wall removes it from rendering and collision")
	_test_crossroads(main)
	var saved_run: Dictionary = Save.meta.get("suspend", {}).duplicate(true)
	main.start_practice("motaaded", "slipper")
	check(main.practice and main.state == "play" and P.weapon == "motaaded" and P.weapon_alt == "slipper", "weapon practice places the chosen throwing weapon in Y")
	check(main.combat.lv.enemies.size() == 3, "the practice room has three targets")
	var target: Dictionary = main.combat.lv.enemies[0]
	main.combat.damage_enemy(target, 2000, 1.0, true, "")
	steps(main, 0.3)
	check(not target.dead and target.hp == target.max, "practice targets survive hits")
	main.to_title()
	check(not main.practice and Save.meta.get("suspend", {}) == saved_run, "practice preserves the saved run")
	main.new_run(77, false)
	main.run.live = true
	main.start_district(false)
	P.weapon_alt = "broom"; P.mark_alt = "hot"; P.skill_alt = "bolts"
	main._suspend()
	main.continue_run()
	check(P.weapon_alt == "broom" and P.mark_alt == "hot" and P.skill_alt == "bolts", "continuing a run restores the Y weapon, its mark and LB ability")
	var legacy78: Dictionary = Save.meta.suspend.duplicate(true)
	legacy78.nour.weapon = "tanaya"
	legacy78.nour.sec = "kanzaya"
	Save.meta.suspend = legacy78
	main.continue_run()
	check(P.weapon == "matwa" and P.weapon_alt == "broom" and main.room.lv.items.any(func(it): return it.id == "kanzaya" and it.get("recovered_weapon", false)),
		"Round 77 loadouts retain both weapons and recover the former LT weapon on the ground")
	legacy78.nour.weapon_alt = ""
	Save.meta.suspend = legacy78
	main.continue_run()
	check(P.weapon == "matwa" and P.weapon_alt == "kanzaya", "an old LT weapon fills an empty Y slot")
	var retired78 := {noor = 7, lv = {tanaya = 1}, beasts = {qahwa_chair = 3}, met = {bike_bell = 1}}
	Save._upgrade_legacy_profile(retired78)
	Save._upgrade_legacy_profile(retired78)
	check(retired78.noor == 47 and not retired78.lv.has("tanaya") and retired78.beasts == {salawa = 3} and retired78.met == {jathoom = 1},
		"old unlocks are refunded once and previous bestiary discoveries follow the folklore replacements")
	main.to_title()
	_test_round92_policy_lifecycle(main)
	_test_round92_delivery_contracts(main)
	_test_round92_contracts_and_local_terminals(main)
	_test_round92_finale_gates(main)
	_test_round92_save_retry(main)
	_test_save_slots(main)
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_save.json"))
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_settings.cfg"))
	_stop_test_audio()
	main.free()
	await get_tree().process_frame
	check(main_ref.get_ref() == null, "the flow test releases its main scene before exit")
	print("\n%d passed, %d failed" % [passes, fails])
	get_tree().quit(1 if fails else 0)

func _test_save_slots(main: Node) -> void:
	var original := [Save.PATH, Save.SET_PATH, Save.meta, Save.settings.duplicate(true), Save.current_slot]
	Save.PATH = "user://test_slots_%d.json" % OS.get_process_id()
	Save.SET_PATH = "user://test_slot_settings_%d.cfg" % OS.get_process_id()
	Save.current_slot = 0
	Save.meta = {noor = 27, lv = {soles = 1}, story = ["city"], suspend = {seed = 23},
		ach = {boss = "2026-12-04"}, route_journal = {"11": {cards = [["ending"]]}, "12": {cards = []}}}
	Save.save_meta()
	Save.load_all()
	check(Save.current_slot == 0 and int(Save.meta.noor) == 27 and int(Save.meta.suspend.seed) == 23,
		"the legacy save path continues to be slot one")
	check(Save.select_slot(1) == OK and Save.meta == {noor = 0, lv = {}}, "a new slot has no progress or suspended run")
	Save.meta.noor = 8
	Save.save_run({seed = 52})
	Save.settings.music = 67
	Save.save_settings()
	Save.load_all()
	check(Save.current_slot == 1 and int(Save.meta.suspend.seed) == 52 and int(Save.settings.music) == 67,
		"reloading restores the active slot, its saved run and shared settings")
	check(Save.select_slot(2) == OK and Save.meta == {noor = 0, lv = {}}, "the third slot is independent")
	check(Save.select_slot(0) == OK and int(Save.meta.suspend.seed) == 23 and int(Save.settings.music) == 67,
		"returning to slot one restores its own run and keeps shared settings")
	var progress: Dictionary = Save.slot_progress(Save.meta, main.PAGES, main.META_DEF)
	check(progress.percent > 0 and progress.endings.x == 1 and progress.pages.x == 1
		and progress.workshop.x == 1 and progress.achievements.x == 1, "save progress counts each recorded completion category")
	main.menus.show_save_slots()
	var option: Button = main.menus.root.find_child("SaveSlot2", true, false)
	var third: Button = main.menus.root.find_child("SaveSlot3", true, false)
	check(option != null and third != null and "%" in option.text and "0%" in third.text, "title save slots display percentage and allow selecting every slot")
	if option != null:
		option.pressed.emit()
	check(Save.current_slot == 1 and int(Save.meta.noor) == 8 and main.menus.page == "title",
		"selecting a different save slot returns to that profile's title")
	for slot in Save.SLOT_COUNT:
		DirAccess.remove_absolute(Save._slot_path(slot))
	DirAccess.remove_absolute(Save.SET_PATH)
	Save.PATH = original[0]
	Save.SET_PATH = original[1]
	Save.meta = original[2]
	Save.settings = original[3]
	Save.current_slot = original[4]

func _test_crossroads(main: Node) -> void:
	var profiles := {}
	for district in 11:
		var layouts := {}
		for city in [3, 4, 5]:
			main.new_run(city, false)
			main.run.far_exits = true
			main.run.varied_rooms = true
			main.run.crossroads = true
			main.run.stage = 0 if district == 0 else (2 if district == 3 else 1)
			main.run.route[1] = district
			main.di = district
			main.loop = int(main.EgyptRoutes.GATEWAYS.has(district))
			main.start_district(false)
			var maze: Dictionary = main.room.lv.maze
			var plan: Dictionary = maze.lantern_plan
			layouts[str(plan.backbone)] = true
			profiles[plan.profile] = true
			var minimum := ceili(maze.dist.size() * 0.55)
			check(not maze.dist.has(-1) and maze.exits.all(func(door): return maze.dist[door.cell] >= minimum),
				"crossroads district %d city %d connects all rooms and puts doors past the side routes" % [district, city])
			check(maze.adj.any(func(neighbors): return neighbors.size() >= 3) and not plan.cache.is_empty(),
				"a crossroads district has a junction and a side room")
			check(main.room.lv.lamps.all(func(lamp): return lamp.has("ground_y") and main.room.tile_at(lamp.x, lamp.ground_y + 1) in ["#", "="]),
				"courtyard lamps sit on physical supports")
			if district in [0, 5, 6]:
				var stop: Dictionary = main.room.lv.get("campaign_stop", {})
				var deck: Dictionary = stop.get("deck", {})
				var style: String = {0: "corner_balcony", 5: "metro_walkway", 6: "canal_loft"}[district]
				check(deck.get("route_platform") == style and main.room.oneway.has(deck),
					"district %d seed %d has a playable photo landmark deck" % [district, city])
				if not deck.is_empty():
					check(jump_onto_landmark(main.room, stop), "the starting jump lands on the landmark deck")
			if district in [0, 1] and city == 5:
				var shaft_rooms: Array = maze.cells.filter(func(cell): return cell.r == 0 and cell.down)
				check(not shaft_rooms.is_empty() and climb_lantern_shaft(main.room, shaft_rooms[0]),
					"an original jump can climb a crossroads shaft back to the roof")
		check(layouts.size() == 3, "the three plans for district %d use different paths" % district)
	check(profiles.size() == 11, "each Cairo district has its own crossroads profile")
	for night in [0, 1, 2]:
		main.new_run(79, false)
		main.run.crossroads = true
		main.run.far_exits = true
		main.run.varied_rooms = true
		main.run.stage = 1
		main.run.route[1] = 6
		main.di = 6
		main.loop = night
		main.start_district(false)
		var stop: Dictionary = main.room.lv.get("campaign_stop", {})
		check(stop.has("deck") and jump_onto_landmark(main.room, stop),
			"El-Shobak has a working pump stop as the map grows on night %d" % [night + 1])
	var journal: Dictionary = Save.meta.get("route_journal", {}).duplicate(true)
	Save.meta.route_journal = {}
	for destination in [main.EgyptRoutes.ALEXANDRIA, main.EgyptRoutes.SINAI, main.EgyptRoutes.ASWAN]:
		main.new_run(108, false)
		main.run.crossroads = true
		main.run.far_exits = true
		main.run.varied_rooms = true
		main.next_night(false, false, destination)
		var gateway: int = main.run.preferred_gateway
		check(main.room.lv.exits.any(func(door): return door.to == gateway), "an unexplored regional choice appears in Downtown")
		main.di = gateway
		main.run.stage = 1
		main.run.route[1] = gateway
		main.start_district(false)
		check(main.room.lv.exits.any(func(door): return door.get("regional", false) and door.to == destination),
			"the selected gateway has a real departure door for the destination")
	Save.meta.route_journal = journal

func _check_wildlife_abilities(main: Node) -> void:
	var combat: Node = main.combat
	var player: Node = main.nour
	var level: Dictionary = main.room.lv
	player.place(Vector2(100, 111))
	player.face = 1
	level.enemies = []
	level.birds = []
	level.perch = []
	for skill in ["nova", "bolts", "flock", "ward"]:
		# Bolts must home backward. A stray forward projectile cannot satisfy this check.
		var dog := {x = (22.0 if skill == "bolts" else 186.0), y = 117.0, w = 34, h = 22, hp = 28.0}
		level.dogs = [dog]
		level.proj = []
		player.skill = skill
		player.skill_cd = 0.0
		player.mana = player.mana_max
		combat.on_skill()
		for frame in 75:
			combat._upd_proj(1.0 / 120)
		check(dog.hp == 28.0 if skill == "ward" else dog.hp < 28.0, "RB %s %s the dog" % [skill, "leaves alone" if skill == "ward" else "hits"])
	for item in ["slipper", "ball", "qulla", "cracker", "kanzaya", "bricks", "molotov", "pepsi", "thread_spool"]:
		var dog := {x = 186.0, y = 117.0, w = 34, h = 22, hp = 28.0}
		level.dogs = [dog]
		level.proj = []
		player.sec = item
		player.sec_cd = 0.0
		combat.on_secondary()
		var hit: Dictionary = level.proj.front()
		level.proj = [hit]
		hit.x = dog.x + 10.0
		hit.y = dog.y + 11.0
		if item in ["qulla", "cracker"]:
			hit.x = dog.x - 35.0
			hit.t = 1.5
		combat._upd_proj(1.0 / 120)
		var expected := maxf(0.0, 28.0 - combat.SECONDS[item].dmg * combat.mul())
		check(is_equal_approx(dog.hp, expected), "LB %s deals its listed impact damage to the dog" % item)

# Task 3: exercise real district data and all existing maze planners.
func _test_explicit_maze_exits(main: Node) -> void:
	var cases := [
		[0,[1]], [0,[2,4]], [1,[2,4]], [2,[3,10]], [4,[5,9]],
		[5,[6,9]], [6,[7,13]], [9,[8,12]], [10,[3,11]],
		[7,[null]], [8,[null]], [3,[null]], [1,[3,3]]
	]
	# Each planner's old output is fingerprinted before the new argument exists.
	var modes := [
		[false,false,false,false], # original random maze
		[true,false,false,false], # lantern forks
		[true,true,false,false], # far route
		[true,true,true,false], # hall route
		[true,true,true,true] # district crossroads
	]
	var seeds := [3,42,65]
	var fingerprints := []
	for item in cases:
		for mode in modes:
			for seed in seeds:
				var district: int = item[0]
				var regional: int = {5:13,6:13,9:12,10:11}.get(district,-1)
				var lv: Dictionary = main.MazeGen.new().generate(district,1,seed,main.data,true,true,regional,false,mode[0],mode[0],-1,mode[1],mode[2],mode[3])
				fingerprints.append(JSON.stringify([lv.maze.adj,lv.maze.cells,lv.maze.tiles,lv.maze.exits,lv.exits,lv.maze.kiosk_cells,lv.maze.vault,lv.maze.key_cell,lv.spawn]).sha256_text())
	var fingerprint := JSON.stringify(fingerprints).sha256_text()
	print("Explicit maze legacy fingerprint: ",fingerprint," cases=",fingerprints.size())
	check(fingerprint == "c229fa1bd333c702a8a47741ceb4ae5e304a9f7daf9884623b37b67b0f05b7bf", "Explicit maze: 195 legacy layouts preserve exact topology and door fingerprints")
	# Baseline hash is captured from the RED run and fixed as a literal before implementation.
	var gen = main.MazeGen.new()
	var argument_count := 0
	for method in gen.get_method_list():
		if method.name == "generate":
			argument_count = method.args.size()
	check(argument_count == 15, "Explicit maze: generator accepts exit specifications")
	if argument_count != 15:
		return
	var passed_cases := 0
	var total := 0
	for item in cases:
		for mode in modes:
			for seed in seeds:
				var district: int = item[0]
				var specs: Array = []
				for destination in item[1]:
					specs.append({to=destination,final_signal=destination == 3 and specs.size() > 0 and item[1][0] == 3,regional=[district,destination] in [[5,13],[6,13],[9,12],[10,11]],contract="express" if district == 0 and item[1].size() == 2 and specs.is_empty() else ("supplies" if district == 0 and item[1].size() == 2 else "")})
				# Deliberately pass old split/region hints to ensure explicit policy wins.
				var lv: Dictionary = gen.callv("generate",[district,1,seed,main.data,true,true,13,false,mode[0],mode[0],-1,mode[1],mode[2],mode[3],specs])
				total += 1
				var ok := _check_explicit_level(lv,specs)
				if not ok:
					print("Explicit maze failed case: district=",district," seed=",seed," mode=",mode," specs=",specs)
				else:
					passed_cases += 1
	check(passed_cases == total, "Explicit maze: %d/%d generated layouts have exact reachable physical/metadata exits and non-conflicting vaults/kiosks" % [passed_cases,total])
	var giza_variants := [{to=3,final_signal=false,regional=false,contract=""},{to=3,final_signal=true,regional=false,contract=""}]
	var giza_variant_level: Dictionary = gen.callv("generate",[0,1,42,main.data,true,true,13,false,true,true,-1,true,true,true,giza_variants])
	check(_check_explicit_level(giza_variant_level,giza_variants),"Explicit maze: two Giza variant doors do not receive Downtown Express/Supplies contracts")
	var invalid_ok := true
	for specs in [[{to=1}], [{to=1,final_signal=false,regional=false,contract=""},{to=1,final_signal=false,regional=false,contract=""}], [{to=99,final_signal=false,regional=false,contract=""}], [{to=null,final_signal=false,regional=false,contract=""}], [{to=1,final_signal=false,regional=true,contract=""}], [{to=1,final_signal=false,regional=false,contract=""},{to=2,final_signal=false,regional=false,contract=""},{to=4,final_signal=false,regional=false,contract=""}]]:
		var lv: Dictionary = gen.callv("generate",[0,0,42,main.data,true,false,-1,false,true,true,-1,true,true,true,specs])
		invalid_ok = invalid_ok and lv.is_empty()
	check(invalid_ok,"Explicit maze: invalid or conflicting descriptors rejected")
	var giza_terminal_specs := [{to=null,final_signal=false,regional=false,contract=""}]
	var giza_terminal: Dictionary = gen.callv("generate",[3,0,42,main.data,true,false,-1,false,true,true,-1,false,false,false,giza_terminal_specs])
	check(not giza_terminal.is_empty() and giza_terminal.boss_pending == main.data.districts[3].get("storm",false) and giza_terminal.maze.exits.size() == 1 and giza_terminal.door.to == null,"Explicit maze: Giza terminal preserves its original boss flag and single landscape-facing exit")
	var regional_ok := true
	for district in [11,12,13]:
		var lv: Dictionary = main.MazeGen.new().landscape_finale(main.data.districts[district],district,1,42)
		regional_ok = regional_ok and lv.exits.size() == 1 and lv.door.to == null and lv.has("landscape")
	var tower: Dictionary = main.MazeGen.new().broadcast_tower(main.data.districts[3])
	check(regional_ok and tower.exits.size() == 1 and tower.door.to == null and tower.relays.size() == 3,"Explicit maze: existing regional landscape and relay tower remain terminal")

func _check_explicit_level(lv: Dictionary,specs: Array) -> bool:
	if lv.is_empty() or lv.exits.size() != specs.size() or lv.maze.exits.size() != specs.size() or lv.door != lv.exits[0]:
		return false
	var maze: Dictionary = lv.maze
	var ids := []
	for i in specs.size():
		var door: Dictionary = lv.exits[i]
		var cell: int = door.cell
		var meta: Dictionary = maze.exits[i]
		if cell <= 0 or cell >= maze.cells.size() or maze.dist[cell] < 0 or maze.cells[cell].kind == "closed" or cell in ids or meta.cell != cell or cell in maze.kiosk_cells or cell == maze.vault or cell == maze.key_cell:
			return false
		for field in ["to","regional","final_signal","contract"]:
			if not door.has(field) or not meta.has(field) or door[field] != specs[i][field] or meta[field] != specs[i][field]:
				return false
		if door.w <= 0 or door.h <= 0 or door.zone.w <= 0 or door.zone.h <= 0:
			return false
		if floori((door.x + door.w/2.0)/960.0) != maze.cells[cell].c or floori((door.y + door.h - 1.0)/540.0) != maze.cells[cell].r:
			return false
		ids.append(cell)
	# Every map marker and its physical kiosk share one reachable, non-exit cell.
	for cell in maze.kiosk_cells:
		if cell < 0 or cell >= maze.cells.size() or maze.dist[cell] < 0 or cell in ids or not lv.kiosks.any(func(kiosk): return kiosk.cell == cell):
			return false
	for kiosk in lv.kiosks:
		if kiosk.cell not in maze.kiosk_cells or kiosk.cell in ids or maze.dist[kiosk.cell] < 0:
			return false
	# Vault, key, lock and map data must agree, and remain outside exit cells.
	if maze.vault >= 0:
		if maze.vault >= maze.cells.size() or maze.dist[maze.vault] < 0 or maze.vault in ids or maze.key_cell < 0 or maze.key_cell >= maze.cells.size() or maze.key_cell == maze.vault or maze.key_cell in ids or maze.dist[maze.key_cell] < 0 or lv.key == null or lv.key.cell != maze.key_cell or not lv.locks.any(func(lock): return lock.cell == maze.vault):
			return false
	elif maze.key_cell != -1 or not lv.locks.is_empty() or lv.key != null:
		return false
	return true
