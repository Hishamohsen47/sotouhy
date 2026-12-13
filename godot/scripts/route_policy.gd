extends RefCounted
## Pure campaign graph: no scene, save, or global RNG side effects.
## IDs are append-only; see the approved geography-led progression design.
const CORE := [[0,1],[0,2],[0,3],[0,4],[1,2],[1,3],[1,4],[2,3],[2,10],[3,10],[3,4],[3,6],[4,5],[4,9],[5,9],[5,6],[6,7],[9,8]]
const SHORTCUTS := [[5,10],[9,10],[6,10],[0,9]]
const TRANSFERS := [[10,11],[9,12],[5,13],[6,13]]
const TERMINALS := [3,7,8,11,12,13]
const MIN := 3
const MAX := 5
const INTRO := [0,1,3]
const DISTRICT_COUNT := 14
const VERSION := 1

static func _integer(value: Variant, low: int, high: int) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and value == floorf(float(value)) and value >= low and value < high

static func _valid_ids(value: Variant) -> bool:
	if not value is Array or value.size() > DISTRICT_COUNT:
		return false
	var seen := {}
	for id in value:
		if not _integer(id, 0, DISTRICT_COUNT) or seen.has(int(id)):
			return false
		seen[int(id)] = true
	return true

static func _sorted_ids(value: Array) -> Array:
	var ids := value.map(func(id): return int(id))
	ids.sort()
	return ids

static func valid_discovery(value: Variant) -> bool:
	if not value is Dictionary or value.size() != 5 or not _integer(value.get("v"), VERSION, VERSION + 1):
		return false
	if not value.get("intro_completed") is bool or not value.get("legacy_open") is bool:
		return false
	if not _valid_ids(value.get("visited_ids")) or not _valid_ids(value.get("delivered_ids")):
		return false
	var visited := _sorted_ids(value.visited_ids)
	for id in value.delivered_ids:
		if int(id) not in visited:
			return false
	return true

static func _available(guided: bool, legacy: bool, delivered: Array) -> Array:
	if guided:
		return INTRO.duplicate()
	if legacy:
		return range(DISTRICT_COUNT)
	var ids := [0,1,2,3,4]
	if 2 in delivered:
		ids.append_array([10,11])
	if 4 in delivered:
		ids.append_array([5,9,12,13])
	if 5 in delivered:
		ids.append(6)
		if 13 not in ids:
			ids.append(13)
	if 6 in delivered:
		ids.append(7)
		if 13 not in ids:
			ids.append(13)
	if 9 in delivered:
		ids.append(8)
	ids.sort()
	return ids

static func available_ids(discovery: Dictionary) -> Array:
	if not valid_discovery(discovery):
		return []
	return _available(not discovery.intro_completed and not discovery.legacy_open, discovery.legacy_open, _sorted_ids(discovery.delivered_ids))

static func freeze(discovery: Dictionary, preferred_terminal := -1, requested_signal := false) -> Dictionary:
	if not valid_discovery(discovery):
		return {}
	var policy := {
		v = VERSION,
		guided = not discovery.intro_completed and not discovery.legacy_open,
		allowed_ids = available_ids(discovery),
		delivered_at_start = _sorted_ids(discovery.delivered_ids),
		legacy_open = discovery.legacy_open,
		preferred_terminal = -1,
		requested_signal = false,
	}
	if not policy.guided and preferred_terminal in TERMINALS and preferred_terminal in policy.allowed_ids:
		var routes := _paths_for([0], policy)
		if routes.any(func(path): return path[-1] == preferred_terminal):
			policy.preferred_terminal = preferred_terminal
			policy.requested_signal = requested_signal and preferred_terminal == 3
	return policy

# JSON reloads integral numbers as floats; normalize only after validating
# type, range and uniqueness. Never use float/int Array membership for IDs.
static func _canonical_policy(policy: Dictionary) -> Dictionary:
	var normalized := policy.duplicate()
	normalized.v = int(policy.v)
	normalized.allowed_ids = _sorted_ids(policy.allowed_ids)
	normalized.delivered_at_start = _sorted_ids(policy.delivered_at_start)
	normalized.preferred_terminal = int(policy.preferred_terminal)
	return normalized

static func _ordered_ids(value: Array, sorted: Array) -> bool:
	for i in value.size():
		if int(value[i]) != sorted[i]:
			return false
	return true

static func valid_policy(policy: Variant) -> bool:
	if not policy is Dictionary or policy.size() != 7 or not _integer(policy.get("v"), VERSION, VERSION + 1):
		return false
	if not policy.get("guided") is bool or not policy.get("legacy_open") is bool or not policy.get("requested_signal") is bool:
		return false
	if policy.guided and policy.legacy_open:
		return false
	if not _valid_ids(policy.get("allowed_ids")) or not _valid_ids(policy.get("delivered_at_start")):
		return false
	var allowed := _sorted_ids(policy.allowed_ids)
	var delivered := _sorted_ids(policy.delivered_at_start)
	if not _ordered_ids(policy.allowed_ids, allowed) or not _ordered_ids(policy.delivered_at_start, delivered) or allowed != _available(policy.guided, policy.legacy_open, delivered):
		return false
	var preferred = policy.get("preferred_terminal")
	if not _integer(preferred, -1, DISTRICT_COUNT):
		return false
	if preferred != -1:
		if policy.guided or int(preferred) not in TERMINALS or int(preferred) not in allowed:
			return false
		if not _paths_for([0], _canonical_policy(policy)).any(func(path): return path[-1] == int(preferred)):
			return false
	return not policy.requested_signal or preferred == 3

static func is_terminal(id: int) -> bool:
	return id in TERMINALS

static func _neighbors(id: int, policy: Dictionary) -> Array:
	if is_terminal(id):
		return []
	var neighbors := []
	for edge in CORE + SHORTCUTS:
		if id not in edge:
			continue
		if edge in SHORTCUTS and not policy.legacy_open and not (edge[0] in policy.delivered_at_start and edge[1] in policy.delivered_at_start):
			continue
		var next: int = edge[1] if edge[0] == id else edge[0]
		if next in policy.allowed_ids:
			neighbors.append(next)
	for edge in TRANSFERS:
		if edge[0] == id and edge[1] in policy.allowed_ids:
			neighbors.append(edge[1])
	neighbors.sort()
	return neighbors

static func _extend(prefix: Array, policy: Dictionary, result: Array) -> void:
	var id: int = prefix[-1]
	if is_terminal(id):
		if prefix.size() >= MIN:
			result.append(prefix)
		return
	if prefix.size() >= MAX:
		return
	for next in _neighbors(id, policy):
		if next not in prefix:
			_extend(prefix + [next], policy, result)

static func _paths_for(prefix: Array, policy: Dictionary) -> Array:
	if prefix.is_empty() or prefix.size() > MAX or prefix[0] != 0 or not _valid_ids(prefix):
		return []
	var ids := prefix.map(func(id): return int(id))
	if policy.guided:
		return [INTRO.duplicate()] if ids == INTRO.slice(0, ids.size()) else []
	for i in ids.size():
		if ids[i] not in policy.allowed_ids or (i > 0 and ids[i] not in _neighbors(ids[i-1], policy)):
			return []
	var result := []
	_extend(ids, policy, result)
	return result

static func paths(prefix: Array, policy: Dictionary) -> Array:
	return _paths_for(prefix, _canonical_policy(policy)) if valid_policy(policy) else []

static func _descriptor(current: int, destination: Variant, final_signal := false) -> Dictionary:
	return {to = destination, final_signal = final_signal, regional = [current, destination] in TRANSFERS, contract = ""}

static func offer(prefix: Array, policy: Dictionary, seed: int, loop: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not valid_policy(policy):
		return result
	policy = _canonical_policy(policy)
	var completions := _paths_for(prefix, policy)
	if completions.is_empty() or loop < 0:
		return result
	var current: int = int(prefix[-1])
	if is_terminal(current):
		result.append(_descriptor(current, null))
		return result
	var candidates := {}
	for path in completions:
		var next: int = path[prefix.size()]
		if not candidates.has(next):
			candidates[next] = []
		candidates[next].append(path)
	var remaining: Array = candidates.keys()
	remaining.sort()
	var rr := RandomNumberGenerator.new()
	rr.seed = hash([seed, loop, prefix.map(func(id): return int(id)), "route-policy-v1"])
	# Use a local RNG and a deterministic Fisher-Yates shuffle.
	for i in range(remaining.size() - 1, 0, -1):
		var j := rr.randi_range(0, i)
		var temp = remaining[i]
		remaining[i] = remaining[j]
		remaining[j] = temp
	var chosen := []
	# A requested reachable ending gets a reserved door.
	if policy.preferred_terminal != -1:
		for next in remaining:
			if candidates[next].any(func(path): return path[-1] == policy.preferred_terminal):
				chosen.append(next)
				break
	# Reserve discovery opportunity, without forcing a specific unknown district.
	var novelty := func(next):
		return candidates[next].any(func(path): return path.slice(prefix.size()).any(func(id): return id not in policy.delivered_at_start))
	if not chosen.any(novelty):
		for next in remaining:
			if next not in chosen and novelty.call(next):
				chosen.append(next)
				break
	for next in remaining:
		if chosen.size() >= 2:
			break
		if next not in chosen:
			chosen.append(next)
	for next in chosen:
		var tower: bool = next == 3 and not policy.guided and loop > 0
		var use_signal: bool = tower and (policy.requested_signal or (chosen.size() > 1 and rr.randi_range(0,1) == 1))
		result.append(_descriptor(current, next, use_signal))
	# A sole Giza route can expose its existing later-night variant as the other door.
	if result.size() == 1 and result[0].to == 3 and not policy.guided and loop > 0:
		result.append(_descriptor(current, 3, not result[0].final_signal))
	if current == 0 and result.size() == 2 and result[0].to != result[1].to:
		result[0].contract = "express"
		result[1].contract = "supplies"
	return result

static func can_select(prefix: Array, policy: Dictionary, seed: int, loop: int, descriptor: Dictionary) -> bool:
	if not descriptor.has("to") or not descriptor.get("final_signal") is bool or not descriptor.get("regional") is bool or not descriptor.get("contract") is String:
		return false
	if descriptor.to != null and not _integer(descriptor.to, 0, DISTRICT_COUNT):
		return false
	for door in offer(prefix, policy, seed, loop):
		if door.to == (null if descriptor.to == null else int(descriptor.to)) and door.final_signal == descriptor.final_signal and door.regional == descriptor.regional and door.contract == descriptor.contract:
			return true
	return false
