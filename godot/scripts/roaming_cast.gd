extends RefCounted
## Roaming groups use a small shared pool. Every district keeps its signature enemy.
const CLASSIC := ["smoke", "lantern", "shisha", "ghoul", "kite", "spark"]
const NEW := ["qahwa_chair", "coal_iron", "bike_bell", "jumping_basket"]
const BODY := {
	smoke = Vector3i(24, 40, 30), lantern = Vector3i(24, 32, 24),
	shisha = Vector3i(28, 44, 36), ghoul = Vector3i(42, 58, 66), kite = Vector3i(26, 30, 26), spark = Vector3i(24, 38, 31),
	qahwa_chair = Vector3i(32, 34, 44), coal_iron = Vector3i(31, 28, 34), bike_bell = Vector3i(30, 29, 28), jumping_basket = Vector3i(32, 31, 38),
}
const FLYERS := ["lantern", "shisha", "kite"]
const CampaignSections = preload("res://scripts/campaign_sections.gd")

static func place(room: Node, seed_value: int, district: int, night: int) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = hash([seed_value, district, night, "touring_afareet"])
	var level: Dictionary = room.lv
	var candidates: Array = level.enemies.filter(func(enemy):
		return (enemy.type == "smoke" and not enemy.get("elite", false)
			and _safe(room, Vector2(enemy.x + enemy.w * 0.5, enemy.y + enemy.h))))
	var cast: Array = [NEW[random.randi_range(0, NEW.size() - 1)]]
	var classic := CLASSIC.duplicate()
	var count := 2 if level.has("landscape") or level.has("relays") else 3
	for i in range(1, count):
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
