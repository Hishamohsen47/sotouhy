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

func steps(main: Node, secs: float) -> void:
	for i in int(secs * 120):
		main._physics_process(1.0 / 120)

func _ready() -> void:
	Save.PATH = "user://test_save.json"
	Save.SET_PATH = "user://test_settings.cfg"
	Save.meta = {noor = 0, lv = {}}
	print("Run loop")
	var main: Node = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	check(main.state == "title" and main.menus.page == "title", "the game opens on the title screen")
	# workshop
	Save.meta.noor = 100
	var soles: Dictionary = main.META_DEF.filter(func(m): return m.id == "soles")[0]
	var slip: Dictionary = main.META_DEF.filter(func(m): return m.id == "slipper")[0]
	check(Save.buy(soles) and Save.buy(slip) and Save.meta.noor == 40 and Save.ml("soles") == 1, "the workshop spends banked noor (40 + 20)")
	check(not Save.buy(main.META_DEF.filter(func(m): return m.id == "network")[0]), "you can't buy what you can't afford")
	# a run
	main.start_run(false)
	var P = main.nour
	check(main.state == "play" and main.menus.page == "" and P.max_hp == 125 and P.sec == "slipper", "a run starts with the workshop upgrades (125 life, shibshib)")
	steps(main, 0.5)
	P.noor = 17; P.coins = 80
	main._deliver(main.room.lv.exits[0])
	check(main.state == "deliver" and Save.meta.noor == 57 and P.noor == 0, "delivering banks the run's noor")
	steps(main, 2.6)
	check(main.state == "kiosk" and main.menus.page == "kiosk" and main.menus.perk_opts.size() == 3, "then Am Sayed's kiosk offers 3 perks")
	# the stall
	P.hp = 60
	var shai: Dictionary = main.SHOP.filter(func(i): return i.id == "shai")[0]
	main.menus._buy(shai)
	check(P.coins == 80 - 12 and P.hp == 95, "a glass of shai costs 12 gineih and heals 35")
	check(main.menus.money(250) == "2 big bareezas + 50 gineih" or Lang.is_ar(), "money reads in gineih and big bareezas")
	# perks
	var dbl: Dictionary = main.PERKS.filter(func(p): return p.id == "double")[0]
	main.pick_perk(dbl)
	var routed: bool = main.run.route[1] >= 0
	if not routed:
		check(main.menus.page == "routes", "with no route picked yet, the kiosk asks where to go next")
		main.pick_route(2)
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
	# charm
	main.start_run(false)
	P.perks.charm = true; P.inv = 0; P.hp = 3
	main.combat.hurt(P.x + 40, "Stepped on rebar", 10)
	check(P.hp == 1 and main.state == "play" and not P.perks.charm, "the blue eye charm saves you once")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_save.json"))
	print("\n%d passed, %d failed" % [passes, fails])
	get_tree().quit(1 if fails else 0)
