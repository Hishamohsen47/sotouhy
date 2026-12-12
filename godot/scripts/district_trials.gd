extends RefCounted
## The signature roofs share the arena lifecycle, with their own
## landmark, enemy formations, and reward.

const TRIALS := {
	8: {kind = "antel", title = ["The Heavyweight", "العنتيل"], tag = ["Face the heavyweight below", "واجه العنتيل تحت"],
		task = ["Clear the first wave, then beat the heavyweight.", "غلّب الموجة الأولى وبعدين واجه العنتيل."],
		color = "ef9d7e", waves = [["spark", "smoke"], ["antel"]], mark = "heavy"},
	1: {kind = "lanterns", title = ["Lantern roof", "سطح الفوانيس"], tag = ["Light both lanterns", "نوّر الفانوسين"],
		task = ["Reach the lantern on each side of the roof and clear both waves.", "روح للفانوس اللي على كل ناحية من السطح وغلّب الموجتين."],
		color = "ffd68a", page = "lantern_roof", waves = [["lantern", "smoke"], ["lantern", "lantern", "ghoul"]], mark = "sharp"},
	2: {kind = "relay", title = ["The Nile relay", "محطة النيل"], tag = ["Keep the signal alive", "خلّي الإشارة شغّالة"],
		task = ["Stay near the relay to tune it, and clear both waves.", "خليك جنب المحطة عشان تظبّطها، وغلّب الموجتين."],
		color = "8ccfff", width = 92.0, tune_secs = 6.0, page = "nile_relay",
		waves = [["dish", "lantern"], ["dish", "spark", "lantern"]], mark = "hot"},
	3: {kind = "observatory", title = ["Moon mirror roof", "سطح مرايات القمر"], tag = ["Catch the moonlight", "الحق ضي القمر"],
		task = ["Jump into all three moon marks and clear both waves.", "نطّ لعلامات القمر التلاتة وغلّب الموجتين."],
		color = "cabdff", page = "moon_mirrors", waves = [["dish", "wraith"], ["wraith", "spark", "dish"]], mark = "thirsty"},
	4: {kind = "pool", title = ["Poolside ambush", "كمين حمّام السباحة"], tag = ["Heal and counter", "عالج نفسك وصدّ الهجوم"],
		task = ["Step into the pool, then clear both waves.", "انزل حمّام السباحة وغلّب الموجتين."],
		color = "77e6f2", width = 96.0, waves = [["lantern", "dish"], ["dish", "lantern", "smoke"]], mark = "thirsty"},
	5: {kind = "vent", title = ["Boiler roof", "سطح الغلاية"], tag = ["Stand over active steam", "اقف فوق البخار"],
		task = ["Stand over the vent while it blows and clear both waves.", "اقف فوق فتحة البخار وهي بتنفّس وغلّب الموجتين."],
		color = "ffc27e", width = 26.0, waves = [["spark", "spark"], ["spark", "ghoul", "smoke"]], mark = "heavy"},
	6: {kind = "hay", title = ["Haystack lookout", "مرصد القش"], tag = ["Land on the haystack", "انزل على كومة القش"],
		task = ["Land on the haystack and clear both waves.", "انزل على كومة القش وغلّب الموجتين."],
		color = "f4dc83", width = 44.0, waves = [["tower", "smoke"], ["tower", "rigl", "smoke"]], mark = "lucky"},
}

const ENEMIES := {
	antel = {w = 62, h = 82, hp = 180.0},
	lantern = {w = 24, h = 32, hp = 24.0}, smoke = {w = 24, h = 40, hp = 30.0},
	dish = {w = 30, h = 42, hp = 34.0}, spark = {w = 26, h = 34, hp = 27.0},
	ghoul = {w = 42, h = 58, hp = 65.0}, tower = {w = 34, h = 56, hp = 40.0},
	rigl = {w = 26, h = 60, hp = 37.0}, wraith = {w = 28, h = 34, hp = 30.0},
}

const MASTERY_NOOR := 20
const MASTERY_SCORE := 350
const TIME_TARGETS := {1: 45.0, 2: 50.0, 5: 45.0}

static func mastery_rule(district: int) -> Dictionary:
	return {seconds = TIME_TARGETS.get(district, 0.0)}

static func mastery_met(arena: Dictionary) -> bool:
	var seconds: float = arena.mastery.seconds
	return arena.elapsed <= seconds if seconds > 0.0 else not arena.took_hit

static func place(room: Node, di: int, seed_value: int) -> Dictionary:
	var spec: Dictionary = TRIALS.get(di, {})
	if spec.is_empty():
		return {}
	var candidates: Array[Vector3] = []
	var maze: Dictionary = room.lv.maze
	var spawn: Vector2 = room.spawn_point()
	var underground: bool = spec.kind == "antel"
	var candidate_cells: int = maze.cells.size() if underground else maze.cols
	for span in [5, 4, 3, 2]:
		for cell in candidate_cells:
			if underground and maze.cells[cell].kind != "under":
				continue
			if cell == maze.vault or maze.exits.any(func(e): return e.cell == cell):
				continue
			for tx in range(span + 1, 31 - span):
				var center: float = maze.cells[cell].x + (tx + 0.5) * room.TS
				if cell == 0 and absf(center - spawn.x) < 205:
					continue
				for row in range(5, 17):
					var floor_y: float = maze.cells[cell].y + row * room.TS
					if _clear_roof(room, center, floor_y, span, spec.kind in ["observatory", "antel"]):
						candidates.append(Vector3(center, floor_y, span * room.TS - 8))
		if not candidates.is_empty():
			break
	if candidates.is_empty():
		return {}
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var spot := candidates[rng.randi_range(0, candidates.size() - 1)]
	var arena := {x = spot.x, y = spot.y, st = "idle", wave = 0, t = 0.0, l = spot.x - spot.z, r = spot.x + spot.z,
		msg = false, trial = spec, baseline = 0, nudge = false}
	arena.cell = room.cell_of(spot.x, spot.y - 18.0)
	arena.mastery = mastery_rule(di)
	room.lv.props = room.lv.props.filter(func(o): return absf(o.x - spot.x) > 145 or absf(o.y - spot.y) > 40)
	room.lv.gas = room.lv.get("gas", []).filter(func(g): return absf(g.x - spot.x) > 175 or absf(g.y - spot.y) > 40)
	if spec.has("tune_secs"):
		arena.tuned = 0.0
	elif spec.kind == "lanterns":
		arena.lanterns = [{x = arena.l + 22.0, lit = false}, {x = arena.r - 22.0, lit = false}]
	elif spec.kind == "observatory":
		arena.mirrors = [
			{at = Vector2(arena.l + 26.0, arena.y - 68.0), lit = false},
			{at = Vector2(arena.x, arena.y - 92.0), lit = false},
			{at = Vector2(arena.r - 26.0, arena.y - 68.0), lit = false},
		]
	elif spec.kind == "antel":
		pass
	else:
		var prop := {kind = spec.kind, x = spot.x, y = spot.y, w = spec.width, t = 0.0, on = false, used = false, wob = 0.0, landings = 0}
		room.lv.props.append(prop)
		arena.landmark = prop
	return arena

static func objective_progress(arena: Dictionary) -> float:
	if arena.trial.kind == "antel":
		return 1.0
	if arena.has("tuned"):
		return clampf(arena.tuned / arena.trial.tune_secs, 0.0, 1.0)
	var lights: Array = arena.get("mirrors", arena.get("lanterns", []))
	if not lights.is_empty():
		var lit := 0
		for light_source in lights:
			lit += int(light_source.lit)
		return float(lit) / lights.size()
	return float(arena.landmark.landings > arena.baseline)

static func _clear_roof(room: Node, center: float, y: float, span: int, high_clearance: bool) -> bool:
	var heights := [5, 35, 65, 95, 115] if high_clearance else [5, 35, 65]
	for dx in range(-span, span + 1):
		if room.tile_at(center + dx * 30, y + 5) != "#":
			return false
		for height in heights:
			if room.tile_at(center + dx * 30, y - height) in ["#", "p", "^", "P", "~", "=", "D"]:
				return false
	var half := float(span * 30 - 7)
	var clearance := 116.0 if high_clearance else 66.0
	var space := Rect2(center - half, y - clearance, half * 2, clearance)
	for solid in room.solids:
		if not solid.get("wall", false) and space.intersects(Rect2(solid.x, solid.y, solid.w, solid.h)):
			return false
	return true
