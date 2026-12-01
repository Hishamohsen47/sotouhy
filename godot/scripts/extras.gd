extends RefCounted
## Godot-only additions to a level that MazeGen just built. MazeGen stays a bit-for-bit port of the web
## (tests/run_tests.gd checks the same seed builds the same maze), so anything new happens here, afterwards,
## with its own seeded stream: the same seed still gives the same night every time.
##
## What it adds:
## - spark afreet (عفريت الكهربا): some smoke afareet on long floors become tangled power cables that send
##   a spark along the floor. Jump over it. From the second district on.
## - laundry wraith (عفريت الغسيل): some lanterns over the roofs become a haunted bedsheet that waits above you
##   and drops. Getting caught wraps you up and slows you for a moment.
## - satellite dish afreet (عفريت الدش): some smoke afareet on roofs, in Zamalek and Giza and everywhere from night 2,
##   become a possessed dish that turns slowly, aims (a red line) and fires a beam at chest height. Jump, roll or get behind it.
## - Abu Rigl Maslukha (أبو رجل مسلوخة), the bogeyman from Egyptian folklore: some smoke afareet on wide floors become
##   a tall figure who crouches, leaps at you and stomps where you stood, then stops to catch his breath. Get out from under him.
## - haunted pigeon tower (برج الحمام الملبوس): some smoke afareet on roofs become a wooden coop on stilts that stays put,
##   coos, and sends pigeons diving along a line at you. Step out of the line, then break the tower.
## - El-Ghaffir (الغفير), the mid-boss: he guards the delivery door in the middle district of every night,
##   whichever route you took (Islamic Cairo or Zamalek).
## - tonight's event (lv.event): "power" (a power cut), "wedding" (guests throw money) or "match" (Egypt plays,
##   and every goal freezes the afareet for a moment), "ramadan" (lanterns, and the iftar cannon dazzles the afareet), "rain" (slippery roofs, lightning, fire fizzles),
##   or "" for none.
## To add another Godot-only enemy: convert or append it here, give it a branch in combat.gd _upd_enemy
## (or _upd_walker for one that walks), and a drawing in combat.gd _draw.

const Rng = preload("res://autoload/rng.gd")
const SALT := 0x5A7E   # keeps this stream apart from MazeGen's

const MID_STAGE := 1   # where El-Ghaffir waits: the middle stop of the route (run.stage 0, 1, 2)

## stage: the route stop (run.stage); -1 when there is no run (tests), which counts district 1 or 2 as the middle
static func apply(lv: Dictionary, di: int, loop: int, seed_value: int, D: Dictionary, stage := -1) -> void:
	var rng := Rng.new(((seed_value if seed_value != 0 else 1) + di * 7919 + loop * 104729) ^ SALT)
	var diff: int = int(D.get("diff", di)) + loop * 2
	var cells: Array = lv.maze.cells if lv.has("maze") else []
	for e in lv.enemies:   # elites can turn too: an elite spark afreet or laundry wraith keeps its trait
		if e.type == "smoke" and diff >= 1 and e.max_x - e.min_x >= 150 and rng.next() < 0.22 + 0.04 * mini(diff, 4):
			var bottom: float = e.y + e.h
			e.type = "spark"
			e.w = 26; e.h = 34
			e.y = bottom - e.h
			e.hp = roundf(e.hp * 1.15); e.max = e.hp
			e.cd = rng.range_f(0.8, 1.6)
		elif e.type == "lantern" and rng.next() < {"roof": 0.6, "arena": 0.6, "in": 0.2}.get(_kind_at(lv, cells, e), 0.0):   # washing lines: mostly roofs, some hallways
			e.type = "wraith"
			e.w = 28; e.h = 34
			e.hp = roundf(e.hp * 1.2); e.max = e.hp
			e.cd = rng.range_f(0.6, 1.4)
	# tonight's event: none in the very first district of the first night
	var ev := rng.next()
	lv.event = ""
	if di > 0 or loop > 0:
		if ev < 0.2 and not D.get("storm", false):
			lv.event = "power"   # power cut: darker everywhere, lamps and lit huts off (lights.gd)
		elif ev >= 0.2 and ev < 0.4:   # the same odds in Giza, which has no power cuts
			lv.event = "wedding"   # every afreet drops coins (combat.gd kill_enemy)
		elif ev >= 0.4 and ev < 0.55:
			lv.event = "match"   # a football match: every goal freezes the afareet (main.gd, combat.goal)
		elif ev >= 0.55 and ev < 0.68:
			lv.event = "ramadan"   # lanterns on the roofs; the iftar cannon dazzles the afareet (main.gd, combat.iftar)
		elif ev >= 0.68 and ev < 0.78 and not D.get("storm", false):
			lv.event = "rain"   # a winter storm: slippery roofs, lightning, fireballs fizzle (nour.gd, backdrop.gd, combat.gd)
	# satellite dish afareet (عفريت الدش): some smoke afareet on long floors, in Zamalek and Giza and everywhere from
	# night 2. This pass comes last, so the draws above (and the cities people share by seed) stay the same.
	if diff >= 2:
		for e in lv.enemies:
			if e.type == "smoke" and e.max_x - e.min_x >= 120 and rng.next() < 0.3:
				var bottom: float = e.y + e.h
				e.type = "dish"
				e.w = 30; e.h = 42
				e.y = bottom - e.h
				e.hp = roundf(e.hp * 1.3); e.max = e.hp
				e.cd = rng.range_f(0.8, 1.8)
				e.state = "idle"
				e.beam_len = 0.0
	# Abu Rigl Maslukha (أبو رجل مسلوخة): a few smoke afareet on wide floors, from the second district on. Appended after
	# the dish pass for the same reason.
	if diff >= 1:
		for e in lv.enemies:
			if e.type == "smoke" and e.max_x - e.min_x >= 180 and rng.next() < 0.14 + 0.03 * mini(diff, 4):
				var bottom: float = e.y + e.h
				e.type = "rigl"
				e.w = 26; e.h = 60
				e.y = bottom - e.h
				e.hp = roundf(e.hp * 1.6); e.max = e.hp
				e.cd = rng.range_f(0.8, 1.6)
				e.state = "chase"
	# haunted pigeon towers (برج الحمام الملبوس): a few smoke afareet on roofs, from the second district on. Appended last.
	if diff >= 1:
		for e in lv.enemies:
			if e.type == "smoke" and _kind_at(lv, cells, e) in ["roof", "arena"] and rng.next() < 0.3:
				var bottom: float = e.y + e.h
				e.type = "tower"
				e.w = 34; e.h = 56
				e.y = bottom - e.h
				e.hp = roundf(e.hp * 1.5); e.max = e.hp
				e.cd = rng.range_f(0.6, 1.4)
				e.state = "idle"
	# the phantom tuk-tuk (توكتوك العفاريت, Godot round 28): a few smoke afareet on long floors, from the second
	# district on. Appended last, so every draw above stays the same.
	if diff >= 1:
		for e in lv.enemies:
			if e.type == "smoke" and e.max_x - e.min_x >= 260 and rng.next() < 0.12:
				var bottom: float = e.y + e.h
				e.type = "tuktuk"
				e.w = 46; e.h = 36
				e.y = bottom - e.h
				e.max_x = maxf(e.min_x, e.max_x - 22)
				e.hp = roundf(e.hp * 1.4); e.max = e.hp
				e.cd = rng.range_f(0.8, 1.6)
				e.state = "idle"
	# Godot round 29: each new district has its own afareet (D.flavor). Appended last, so every draw above stays the same.
	match D.get("flavor", ""):
		"dish":   # Maadi: a satellite dish on every villa, and they're haunted
			for e in lv.enemies:
				if e.type == "smoke" and e.max_x - e.min_x >= 100 and rng.next() < 0.45:
					var bottom: float = e.y + e.h
					e.type = "dish"; e.w = 30; e.h = 42; e.y = bottom - e.h
					e.hp = roundf(e.hp * 1.3); e.max = e.hp
					e.cd = rng.range_f(0.8, 1.8); e.state = "idle"; e.beam_len = 0.0
		"sha3bi":   # Helwan: tangled cables sparking, and tuk-tuks in every street
			for e in lv.enemies:
				if e.type == "smoke" and e.max_x - e.min_x >= 260 and rng.next() < 0.35:
					var bottom: float = e.y + e.h
					e.type = "tuktuk"; e.w = 46; e.h = 36; e.y = bottom - e.h
					e.max_x = maxf(e.min_x, e.max_x - 22)
					e.hp = roundf(e.hp * 1.4); e.max = e.hp
					e.cd = rng.range_f(0.8, 1.6); e.state = "idle"
				elif e.type == "smoke" and e.max_x - e.min_x >= 150 and rng.next() < 0.4:
					var bottom: float = e.y + e.h
					e.type = "spark"; e.w = 26; e.h = 34; e.y = bottom - e.h
					e.hp = roundf(e.hp * 1.15); e.max = e.hp
					e.cd = rng.range_f(0.8, 1.6)
		"rif":   # El-Shobak: pigeon towers on the roofs and Abu Rigl in the fields
			for e in lv.enemies:
				if e.type == "smoke" and _kind_at(lv, cells, e) in ["roof", "arena"] and rng.next() < 0.45:
					var bottom: float = e.y + e.h
					e.type = "tower"; e.w = 34; e.h = 56; e.y = bottom - e.h
					e.hp = roundf(e.hp * 1.5); e.max = e.hp
					e.cd = rng.range_f(0.6, 1.4); e.state = "idle"
				elif e.type == "smoke" and e.max_x - e.min_x >= 180 and rng.next() < 0.3:
					var bottom: float = e.y + e.h
					e.type = "rigl"; e.w = 26; e.h = 60; e.y = bottom - e.h
					e.hp = roundf(e.hp * 1.6); e.max = e.hp
					e.cd = rng.range_f(0.8, 1.6); e.state = "chase"
	var middle: bool = stage == MID_STAGE if stage >= 0 else (di != 0 and di != 3)
	lv.mid_pending = middle and not D.get("storm", false) and not lv.exits.is_empty()

static func _kind_at(lv: Dictionary, cells: Array, e: Dictionary) -> String:
	if cells.is_empty():
		return "roof"
	var cw: float = lv.bounds.x1 / lv.maze.cols if lv.has("bounds") else 960.0
	var ch: float = lv.bounds.y1 / lv.maze.rows if lv.has("bounds") else 540.0
	var c := int(floor((e.x + e.w / 2.0) / cw))
	var r := int(floor((e.y + e.h / 2.0) / ch))
	var i: int = r * int(lv.maze.cols) + c
	return cells[i].kind if i >= 0 and i < cells.size() else "roof"
