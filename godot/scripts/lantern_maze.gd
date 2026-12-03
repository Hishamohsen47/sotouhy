extends RefCounted
## Plan the district's routes before selecting any room templates. Blank positions
## are solid city blocks. The roof and alley routes share only fork and junction.

static func build(cols: int, rng, split_finale: bool) -> Dictionary:
	var fork := int(rng.next() * 2.0)
	var join := mini(cols - 2, fork + 3 + int(rng.next() * 3.0))
	var dip: bool = rng.next() < 0.55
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
	var reward := 2 * cols + fork
	var cache := [fork + cols, reward]
	if fork > 0 and rng.next() < 0.5:
		reward -= 1
		cache.append(reward)
	var links: Array = []
	for path in [range(0, fork + 1), roofs, alley, range(join, cols), cache]:
		_append_path(links, path)
	var shortcut_candidates: Array = []
	for col in range(fork + 1, join):
		if alley.has(col + cols):
			shortcut_candidates.append(col)
	var shortcut_col: int = shortcut_candidates[int(rng.next() * shortcut_candidates.size())]
	var shortcut := [shortcut_col, shortcut_col + cols]
	links.append(shortcut)
	var alternate := -1
	if split_finale:
		alternate = join + cols + 1
		links.append([join + cols, alternate])
	return {links = links, fork = fork, join = join, roofs = roofs, alley = alley,
		reward = reward, cache = cache, shortcut = shortcut, exit = cols - 1, alternate = alternate}

static func _append_path(links: Array, path: Array) -> void:
	for i in range(1, path.size()):
		links.append([path[i - 1], path[i]])
