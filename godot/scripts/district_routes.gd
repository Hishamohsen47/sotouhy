extends RefCounted
## Build a long connected delivery route, then attach side rooms and one short
## loop. Districts favor different kinds of turns and keep separate seed sets.
## Profiles are in campaign order. The regional stages have their own authored tracks.
const PROFILES := [
	["courtyards", 1.8, 1.5, 2, 6],
	["arches", 0.9, 2.0, 3, 8],
	["river_steps", 2.5, 0.9, 1, 7],
	["terraces", 1.9, 1.0, 2, 5],
	["garden_walls", 1.35, 1.6, 2, 7],
	["factory_shafts", 0.62, 1.1, 1, 5],
	["canal_banks", 2.75, 0.85, 2, 9],
	["loft_steps", 0.72, 2.2, 1, 6],
	["scaffold_bays", 0.53, 1.45, 1, 4],
	["arcades", 1.25, 1.9, 3, 7],
	["workshop_spans", 2.2, 1.1, 2, 8],
]

static func build(cols: int, rows: int, district: int, seed_value: int, split: bool, regional: bool) -> Dictionary:
	var profile: Array = PROFILES[district]
	var random := RandomNumberGenerator.new()
	random.seed = hash([seed_value, district, cols, rows])
	var variant := posmod(posmod(seed_value, 1000) - 1, 3)
	var path := _backbone(cols, rows, profile, random, variant)
	var links: Array = []
	var ranks := {}
	for i in path.size():
		ranks[path[i]] = i
		if i > 0:
			links.append([path[i - 1], path[i]])
	var join: int = path[path.size() / 2]
	var branches := _add_branches(cols, rows, path, ranks, links, random)
	var last_turn := path.size() - (3 if regional else 2 if split else 1)
	var shortcut := _add_loop(cols, rows, path, ranks, links, random) if last_turn - 2 >= ceili(cols * rows * 0.55) else []
	var reward: int = path[path.size() - 4] if branches.is_empty() else branches.back()
	return {links = links, fork = -1, join = join, roofs = path.filter(func(i): return i < cols),
		alley = path.filter(func(i): return i >= cols), reward = reward, cache = branches, shortcut = shortcut,
		exit = path[-1], alternate = path[-2] if split else -1, departure = path[-3] if regional else -1,
		profile = profile[0], backbone = path}

static func _neighbors(cell: int, cols: int, rows: int) -> Array[int]:
	var next: Array[int] = []
	if cell % cols > 0: next.append(cell - 1)
	if cell % cols < cols - 1: next.append(cell + 1)
	if cell >= cols: next.append(cell - cols)
	if cell + cols < rows * cols: next.append(cell + cols)
	return next

static func _backbone(cols: int, rows: int, profile: Array, random: RandomNumberGenerator, variant: int) -> Array[int]:
	var area := cols * rows
	var target := area - maxi(2, area / 8)
	var prefixes: Array = [[0, 1, 2], [0, 1, cols + 1], [0, cols, 2 * cols if rows >= 3 else cols + 1]]
	var best: Array[int] = []
	var best_score := -1
	for attempt in 48:
		var path: Array[int] = []
		path.assign(prefixes[variant])
		var seen := {path[0]: true, path[1]: true, path[2]: true}
		var direction := path[2] - path[1]
		var turns := int(direction != path[1])
		while path.size() < target:
			var cell: int = path.back()
			var winner := -1
			var winner_score := -INF
			for candidate in _neighbors(cell, cols, rows):
				if seen.has(candidate):
					continue
				var exits := 0
				for step in _neighbors(candidate, cols, rows):
					if not seen.has(step):
						exits += 1
				if exits == 0 and path.size() < target - 1:
					continue
				var axis := absi(candidate - cell)
				var score: float = random.randf_range(0.0, 4.0) - exits * 0.75
				if axis == 1:
					score += profile[1]
				if direction != 0 and direction != axis:
					score += profile[2]
				if score > winner_score:
					winner = candidate
					winner_score = score
			if winner < 0:
				break
			var step_axis := absi(winner - cell)
			turns += int(direction != 0 and direction != step_axis)
			direction = step_axis
			seen[winner] = true
			path.append(winner)
		var score := path.size() * 30 + turns
		if score > best_score:
			best_score = score
			best = path
		if best.size() >= target and turns >= target / 3 and attempt >= 4:
			break
	if best.size() < target - 1:
		best = _fallback(cols, rows, variant)
		best.resize(mini(best.size(), target))
	return best

static func _fallback(cols: int, rows: int, variant: int) -> Array[int]:
	# Each entrance pattern has a connected fallback on crowded seeds.
	var path: Array[int] = []
	if variant == 0:
		for row in rows:
			for x in (range(cols) if row % 2 == 0 else range(cols - 1, -1, -1)):
				path.append(row * cols + x)
		return path
	if variant == 1:
		path.append(0)
	for x in range(1 if variant == 1 else 0, cols):
		var down := x % 2 == (1 if variant == 1 else 0)
		for row in (range(rows) if down else range(rows - 1, -1, -1)):
			path.append(row * cols + x)
	return path

static func _add_branches(cols: int, rows: int, path: Array[int], ranks: Dictionary, links: Array, random: RandomNumberGenerator) -> Array[int]:
	var occupied := ranks.duplicate()
	var branches: Array[int] = []
	while occupied.size() < cols * rows:
		var sides: Array = []
		var endings: Array = []
		for cell in occupied:
			for next in _neighbors(cell, cols, rows):
				if occupied.has(next):
					continue
				var rank: int = ranks.get(cell, -1)
				if rank != 0 and rank < path.size() - 3:
					sides.append([cell, next])
				else:
					endings.append([cell, next])
		var options := sides if not sides.is_empty() else endings
		var link: Array = options[random.randi_range(0, options.size() - 1)]
		links.append(link)
		occupied[link[1]] = -1
		branches.append(link[1])
	return branches

static func _add_loop(cols: int, rows: int, path: Array[int], ranks: Dictionary, links: Array, random: RandomNumberGenerator) -> Array:
	var candidates: Array = []
	for i in range(1, path.size() - 6):
		for neighbor in _neighbors(path[i], cols, rows):
			if ranks.get(neighbor, -1) == i + 3:
				candidates.append([path[i], neighbor])
	if candidates.is_empty():
		return []
	var shortcut: Array = candidates[random.randi_range(0, candidates.size() - 1)]
	links.append(shortcut)
	return shortcut
