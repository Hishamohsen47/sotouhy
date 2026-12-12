extends Node
## Dev entry point. The command wrapper gives each invocation its own save profile.
const MainScene := preload("res://scenes/main.tscn")

func _ready() -> void:
	if OS.get_environment("SOTOUHY_PLAYTEST_PROFILE").is_empty():
		push_error("Start this scene with tools/godot-check.js to use an isolated profile.")
		get_tree().quit(2)
		return
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		push_error("Choose ardi, sinai-oasis, second-night-receipt, or lantern-maze.")
		get_tree().quit(2)
		return
	var main := MainScene.instantiate()
	add_child(main)
	await get_tree().process_frame
	main.menus.close()
	main.hud.show()
	var ready := false
	match args[0]:
		"ardi":
			ready = _ardi(main)
		"sinai-oasis":
			ready = _oasis(main)
		"second-night-receipt":
			ready = _receipt(main)
		"lantern-maze":
			var seed_value := int(args[1]) if args.size() > 1 and args[1].is_valid_int() else 7
			_start(main, seed_value, 1, 1, 0)
			ready = not main.room.lv.maze.lantern_plan.is_empty()
	if not ready:
		push_error("Could not start preset: " + args[0])
		_stop_test_audio()
		main.free()
		await get_tree().process_frame
		get_tree().quit(1)
		return
	main.hud._card_t = main.hud._card_len
	print("Playtest ready: ", args[0])
	if "--smoke" in args:
		_stop_test_audio()
		main.free()
		await get_tree().process_frame
		get_tree().quit()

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

func _start(main: Node, seed_value: int, district: int, stage: int, night := 1) -> void:
	main.new_run(seed_value, false)
	main.loop = night
	main.di = district
	main.run.stage = stage
	main.run.route[1] = district if stage == 1 else 9
	main.run.route[2] = district if stage == 2 else 3
	main.start_district()

func _ardi(main: Node) -> bool:
	for seed_value in range(1, 26):
		if posmod(hash([seed_value, 1, "ardi"]), 4) != 0:
			continue
		_start(main, seed_value, 2, 1)
		var site: Dictionary = main.room.lv.get("ardi_site", {})
		if not site.is_empty():
			main.nour.place(Vector2(site.x - 136.0, site.y - main.nour.H))
			return true
	return false

func _oasis(main: Node) -> bool:
	_start(main, 7, main.EgyptRoutes.SINAI, 2)
	var oasis: Dictionary = main.room.lv.landmark
	main.nour.hp = main.nour.max_hp - 30
	main.nour.trail = main.nour.hp
	main.nour.place(Vector2(oasis.x - 50.0, oasis.y + oasis.h - main.nour.H))
	return not oasis.visited

func _receipt(main: Node) -> bool:
	_start(main, 7, main.EgyptRoutes.SINAI, 2)
	main.run.delivered = 6
	main.run.district_times = [22.0, 23.0, 24.0, 25.0, 26.0, 27.0]
	main._show_over(true)
	return main.menus.page == "over"
