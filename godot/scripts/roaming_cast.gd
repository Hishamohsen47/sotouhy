extends RefCounted
## Roaming groups use a small shared pool. Every district keeps its signature enemy.
const CLASSIC := ["smoke", "lantern", "shisha", "ghoul", "kite", "spark"]
const NEW := ["salawa", "abu_fanous", "jathoom", "omna_ghoula"]
const BODY := {
	smoke = Vector3i(24, 40, 30), lantern = Vector3i(24, 32, 24),
	shisha = Vector3i(28, 44, 36), ghoul = Vector3i(42, 58, 66), kite = Vector3i(26, 30, 26), spark = Vector3i(24, 38, 31),
	salawa = Vector3i(49, 35, 35), abu_fanous = Vector3i(33, 47, 34), jathoom = Vector3i(39, 42, 34), omna_ghoula = Vector3i(45, 53, 56),
}
const FLYERS := ["lantern", "shisha", "kite"]
const CampaignSections = preload("res://scripts/campaign_sections.gd")
const NIGHT_HAUNTS := {
	1: "abu_fanous", 3: "jathoom", 4: "salawa", 5: "omna_ghoula", 6: "salawa",
	7: "abu_fanous", 8: "jathoom", 10: "omna_ghoula", 11: "abu_fanous", 12: "salawa", 13: "jathoom",
}

static func place(room: Node, seed_value: int, district: int, night: int) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = hash([seed_value, district, night, "touring_afareet"])
	var level: Dictionary = room.lv
	var candidates: Array = level.enemies.filter(func(enemy):
		return (enemy.type == "smoke" and not enemy.get("elite", false)
			and _safe(room, Vector2(enemy.x + enemy.w * 0.5, enemy.y + enemy.h))))
	var folklore := NEW.duplicate()
	var haunt: String = NIGHT_HAUNTS.get(district, "")
	var lead: String = haunt if not haunt.is_empty() and random.randf() < 0.43 else folklore[random.randi_range(0, folklore.size() - 1)]
	folklore.erase(lead)
	var cast: Array = [lead]
	var classic := CLASSIC.duplicate()
	var count := 2 if level.has("landscape") or level.has("relays") else 3
	if count == 3 and night > 0 and random.randf() < 0.4:
		cast.append(folklore[random.randi_range(0, folklore.size() - 1)])
	for i in range(cast.size(), count):
		cast.append(classic.pop_at(random.randi_range(0, classic.size() - 1)))
	var occupied: Array[int] = []
	for kind in cast:
		var existing := _select_smoke(room, candidates, occupied, random)
		var foot := _floor(room, occupied, random) if existing.is_empty() else Vector2(existing.x + existing.w * 0.5, existing.y + existing.h)
		if foot == Vector2.ZERO:
			continue
		occupied.append(room.cell_of(foot.x, foot.y - 15.0))
		var entry := _enemy(room, kind, foot, night, random)
		if existing.is_empty():
			level.enemies.append(entry)
		else:
			existing.clear()
			existing.merge(entry)

static func _select_smoke(room: Node, candidates: Array, occupied: Array[int], random: RandomNumberGenerator) -> Dictionary:
	while not candidates.is_empty():
		var old: Dictionary = candidates.pop_at(random.randi_range(0, candidates.size() - 1))
		if not occupied.has(room.cell_of(old.x, old.y)):
			return old
	return {}

static func _safe(room: Node, foot: Vector2) -> bool:
	if foot.distance_to(room.spawn_point()) < 235.0:
		return false
	for door in room.lv.exits:
		if absf(door.x - foot.x) < 135.0 and absf(door.y + door.h - foot.y) < 100.0:
			return false
	return true

static func _floor(room: Node, occupied: Array[int], random: RandomNumberGenerator) -> Vector2:
	var options: Array[Vector2] = []
	if room.lv.has("landscape") or room.lv.has("relays"):
		for deck in room.oneway:
			var foot := Vector2(deck.x + deck.w * 0.5, deck.y)
			if deck.w >= 120 and not deck.has("mover") and _safe(room, foot) and not occupied.has(room.cell_of(foot.x, foot.y - 15.0)):
				options.append(foot)
	else:
		for cell in room.cells:
			if cell.kind in ["closed", "arena"] or cell.i == 0 or occupied.has(cell.i):
				continue
			var foot := CampaignSections._find_floor(room, cell, 2)
			if foot != Vector2.ZERO and _safe(room, foot):
				options.append(foot)
	return Vector2.ZERO if options.is_empty() else options[random.randi_range(0, options.size() - 1)]

static func _enemy(room: Node, kind: String, foot: Vector2, night: int, random: RandomNumberGenerator) -> Dictionary:
	var body: Vector3i = BODY[kind]
	var x := foot.x - body.x / 2.0
	var y := foot.y - body.y
	if kind in FLYERS and room.tile_at(foot.x, y - 45.0) == ".":
		y -= 45.0
	var hp := float(body.z + night * 5)
	return {type = kind, x = x, y = y, home_y = y, w = body.x, h = body.y, hp = hp, max = hp,
		vx = 0.0, vy = 0.0, face = -1, state = "idle", t = 0.0, cd = 0.7 + random.randf_range(0, 0.6),
		min_x = x - 64.0, max_x = x + 64.0, flash = 0.0, anim = random.randf_range(0, 6), dead = false, roaming = true}
