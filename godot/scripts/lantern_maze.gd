extends RefCounted
## Plan the district's routes before selecting any room templates. Blank positions
## are solid city blocks. The roof and alley routes share only fork and junction.

# Three layout seeds per map. Last Call has its own entry after the districts.
const LAST_CALL := 14

static func variant_for(run_seed: int) -> int:
	return posmod(run_seed + floori(run_seed / 3.0), 3)

static func seed_for(map_id: int, variant: int) -> int:
	return (map_id + 1) * 1000 + variant + 1

static func build(cols: int, rng, split_finale: bool, rows := 3, regional := false, shift_variant := -1) -> Dictionary:
	var fork := int(rng.next() * 2.0) if rows >= 3 else 1
	var join := mini(cols - (3 if rows == 2 and regional else 2), fork + 3 + int(rng.next() * 3.0))
	var dip_roll: float = rng.next()
	var dip: bool = (dip_roll < 0.55 if shift_variant < 0 else shift_variant == 2) and rows >= 3 and join - fork >= 3
	var roofs := range(fork, join + 1)
	var alley: Array = [fork, fork + cols]
	for col in range(fork + 1, join + 1):
		var under: bool = dip and col == join - 2
		alley.append(col + cols)
		if under:
			alley.append(col + 2 * cols)
			alley.append(col + 1 + 2 * cols)
			alley.append(col + 1 + cols)
			break
	if alley.back() != join + cols:
		alley.append(join + cols)
	alley.append(join)
	var reward := 2 * cols + fork if rows >= 3 else cols
	var cache := [fork + cols, reward]
	if rows >= 3 and fork > 0 and rng.next() < 0.5:
		reward -= 1
		cache.append(reward)
	if rows > 3:
		reward += cols
		cache.append(reward)
	var links: Array = []
	for path in [range(0, fork + 1), roofs, alley, range(join, cols), cache]:
		_append_path(links, path)
	var shortcut_candidates: Array = []
	for col in range(fork + 1, join):
		if alley.has(col + cols):
			shortcut_candidates.append(col)
	var shortcut: Array = []
	if not shortcut_candidates.is_empty():
		var shortcut_index: int = int(rng.next() * shortcut_candidates.size())
		if shift_variant >= 0:
			shortcut_index = 0 if shift_variant == 0 else shortcut_candidates.size() - 1
		var shortcut_col: int = shortcut_candidates[shortcut_index]
		shortcut = [shortcut_col, shortcut_col + cols]
		links.append(shortcut)
	var alternate := -1
	if split_finale:
		alternate = join + cols + 1
		links.append([join + cols, alternate])
	var departure := -1
	if regional and alternate >= 0:
		departure = alternate + cols if rows >= 3 else alternate + 1
		if departure < cols * rows:
			links.append([alternate, departure])
		else:
			departure = -1
	return {links = links, fork = fork, join = join, roofs = roofs, alley = alley,
		reward = reward, cache = cache, shortcut = shortcut, exit = cols - 1, alternate = alternate, departure = departure}

static func _append_path(links: Array, path: Array) -> void:
	for i in range(1, path.size()):
		links.append([path[i - 1], path[i]])

## The courier starts at one end of an alternating route. All exits sit on
## the last column. A small optional loop gives the opening rooms a return route.
static func far_route(cols: int, rows: int, split_finale: bool, regional: bool, variant: int) -> Dictionary:
	var route: Array = []
	for col in range(cols - 1):
		var floors := range(rows) if col % 2 == 0 else range(rows - 1, -1, -1)
		for floor in floors:
			route.append(floor * cols + col)
	var far_column := cols - 1
	var end_floor: int = int(route.back()) / cols
	var last_floors := range(rows) if end_floor == 0 else range(rows - 1, -1, -1)
	for floor in last_floors:
		route.append(floor * cols + far_column)
	var links: Array = []
	_append_path(links, route)
	var shortcut: Array = []
	if rows >= 3 and cols >= 6:
		var floor := rows - 2
		var left := posmod(variant, 2)
		# The loop jumps across two short floor links near the start.
		shortcut = [floor * cols + left, floor * cols + left + 1] if left == 0 else [cols + 1, cols + 2]
		links.append(shortcut)
	return {links = links, fork = -1, join = route[cols], roofs = route.filter(func(cell): return cell < cols),
		alley = route.filter(func(cell): return cell >= cols), reward = route[route.size() - rows - 1], cache = [],
		shortcut = shortcut, exit = far_column, alternate = far_column + cols if split_finale else -1,
		departure = far_column + 2 * cols if regional and rows > 2 else -1}

## Cross each floor as a long passage before taking the stair to the next floor.
## All deliveries sit past the last climb, on the roof that loops back toward town.
static func hall_route(cols: int, rows: int, split_finale: bool, regional: bool) -> Dictionary:
	var path: Array = []
	for row in rows:
		path.append(row * cols)
	for row in range(rows - 1, -1, -1):
		var left_to_right := (rows - 1 - row) % 2 == 0
		var columns := range(1, cols) if left_to_right else range(cols - 1, 0, -1)
		for col in columns:
			path.append(row * cols + col)
	var links: Array = []
	_append_path(links, path)
	return {links = links, fork = -1, join = path[cols], roofs = path.filter(func(cell): return cell < cols),
		alley = path.filter(func(cell): return cell >= cols), reward = path[path.size() / 2],
		cache = [], shortcut = [], exit = path[-1], alternate = path[-2] if split_finale else -1,
		departure = path[-3] if regional else -1}
