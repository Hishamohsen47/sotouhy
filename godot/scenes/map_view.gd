extends Control
## The minimap (top right) and the full map screen (Tab / View / Back), drawn at full resolution.
## Port of drawMinimap / drawMapScreen: rooms you've seen are solid, rooms next to them show "?",
## found kiosks, exits, chests and the key are marked, and the room you're in blinks. Mona's side order
## (the parcel, then its kiosk) is an orange square you can always see (Godot only).
## In travel mode (stand at a found kiosk and press down), left/right picks a kiosk and jump travels.
## Otherwise the arrows move a cursor over the rooms you know and jump sets a waypoint there (MAP.cur, MAP.wp,
## setWaypoint, wpPath, wpAim and drawWpPath on the web): a dashed route on the map and a guide arrow by Abu Saree.

var room: Node2D
var nour: Node2D
var full := false
var travel := false
var sel := 0
var t := 0.0
var cur := 0        # the room under the map cursor (MAP.cur)
var wp := -1        # the waypoint room, or -1 (MAP.wp)
var waypoint_source: Control
const LANDMARKS := {
	vent = ["Steam vent", "فتحة بخار", Color("d3e5ed")],
	pool = ["Rooftop pool", "حمّام سباحة", Color("69dcf3")],
	hay = ["Haystack", "كومة قش", Color("edbd63")],
}
var namer: Callable # room index -> [en, ar] (main.room_label)
var delivery_door: Callable
const C_WP := Color("bff3ea")

const C_SEEN := Color("3e3657")
const C_KNOWN := Color("2b2338")
const C_LINK := Color("736682")
const C_HERE := Color("ffd36b")
const C_KIOSK := Color("2fb7a6")
const C_EXIT := Color("ffcf6e")
const C_CHEST := Color("c88a46")

func _process(dt: float) -> void:
	t += dt
	queue_redraw()

func known(i: int) -> bool:
	var m: Dictionary = room.lv.maze
	if m.seen[i]:
		return true
	var arena: Dictionary = room.lv.get("arena", {})
	if i == arena.get("cell", -1):
		return true
	if i >= m.cols and m.get("drops", {}).has(i - m.cols) and m.seen[i - m.cols]:
		return true
	for j in m.adj[i]:
		if m.seen[j]:
			return true
	return false

func wp_path() -> Array:
	return _route(route_waypoint(), false)

func route_waypoint() -> int:
	return waypoint_source.wp if waypoint_source != null else wp

func _delivery_door() -> Dictionary:
	return delivery_door.call() if route_waypoint() < 0 and delivery_door.is_valid() and not travel else {}

## The first delivery can route through unexplored rooms. Manual waypoints keep the usual fog rules.
func _route(target: int, allow_unseen: bool) -> Array:
	var m: Dictionary = room.lv.maze
	if target < 0 or m.is_empty():
		return []
	var s0: int = room.cell_of(nour.x + 10, nour.y + 17)
	var prev := []
	prev.resize(m.cells.size()); prev.fill(-2)
	prev[s0] = -1
	var q := [s0]
	while not q.is_empty():
		var i: int = q.pop_front()
		if i == target:
			break
		var neighbors: Array = m.adj[i]
		if m.get("drops", {}).has(i) and not neighbors.has(i + m.cols):
			neighbors = neighbors + [i + m.cols]
		for j in neighbors:
			if prev[j] == -2 and (allow_unseen or known(j)):
				prev[j] = i; q.append(j)
	if prev[target] == -2:
		return []
	var p := []
	var i := target
	while i != -1:
		p.push_front(i); i = prev[i]
	return p

## where to head in this room for the next step of the route: a doorway, the shaft ladder or the hatch (wpAim)
## returns {x, y, n}: n = rooms left, -1 when no known route exists yet (then it points straight at the room)
func wp_aim() -> Dictionary:
	var m: Dictionary = room.lv.maze
	var door := _delivery_door()
	var target: int = route_waypoint() if door.is_empty() else door.cell
	if target < 0 or m.is_empty():
		return {}
	var p := _route(target, not door.is_empty())
	var CW: float = room.CW
	var CH: float = room.CH
	var TS: float = room.TS
	if p.is_empty():
		if not door.is_empty():
			return {}
		var w: Dictionary = m.cells[target]
		return {x = w.x + CW / 2, y = w.y + CH * 0.7, n = -1}
	if p.size() < 2:
		if not door.is_empty():
			return {x = door.x + door.w / 2.0, y = door.y + door.h / 2.0, n = 0, delivery = true}
		var c: Dictionary = m.cells[p[0]]
		return {x = c.x + CW / 2, y = c.y + CH * 0.7, n = 0}
	var a: Dictionary = m.cells[p[0]]
	var b: int = p[1]
	var cols: int = m.cols
	var x: float; var y: float
	if b == a.i + 1:
		x = a.x + CW; y = a.y + 14 * TS
	elif b == a.i - 1:
		x = a.x; y = a.y + 14 * TS
	elif b == a.i - cols:
		x = a.x + 15.5 * TS; y = a.y
	elif m.get("drops", {}).has(a.i) and not m.adj[a.i].has(b):
		x = m.drops[a.i]; y = a.y + CH - TS
	else:
		x = a.x + 15.5 * TS; y = a.y + 16 * TS
	return {x = x, y = y, n = p.size() - 1, delivery = not door.is_empty()}

## arrows on the map: jump to the next known room in that direction (mapMove)
func move_cur(dx: int, dy: int) -> bool:
	var m: Dictionary = room.lv.maze
	var cols: int = m.cols
	var c := cur % cols
	var r := cur / cols
	for k in maxi(cols, m.rows):
		c += dx; r += dy
		if c < 0 or c >= cols or r < 0 or r >= m.rows:
			return false
		var i := r * cols + c
		if known(i):
			cur = i
			return true
	return false

## setWaypoint: true when a waypoint was set, false when it was cleared
func set_wp(i: int) -> bool:
	if i < 0 or not known(i) or i == room.cell_of(nour.x + 10, nour.y + 17) or i == wp:
		wp = -1
		return false
	wp = i
	return true

func kiosk_list() -> Array:
	var ks: Array = room.lv.kiosks.filter(func(k): return k.on)
	ks.sort_custom(func(a, b): return a.cell < b.cell or (a.cell == b.cell and a.x < b.x))
	return ks

func _draw() -> void:
	if room == null or room.lv.is_empty() or room.lv.maze.adj.is_empty():
		return
	var m: Dictionary = room.lv.maze
	var cols: int = m.cols
	var rows: int = m.rows
	var cw: float
	var ch: float
	var origin: Vector2
	if full:
		draw_rect(Rect2(Vector2.ZERO, size), Color("100d1beb"))
		cw = minf(96.0, 760.0 / cols)
		ch = cw * 0.5625
		origin = (size - Vector2(cw * cols, ch * rows)) / 2 + Vector2(0, 10)
		var plate := Rect2(origin, Vector2(cw * cols, ch * rows)).grow(18.0)
		draw_rect(plate, Color("191426"))
		draw_rect(plate, Color("584862"), false, 1)
		draw_line(plate.position + Vector2(0, 2), plate.position + Vector2(plate.size.x, 2), Color("a68476"), 2)
	else:
		cw = 22.0
		ch = 13.0
		origin = Vector2(size.x - 24 - cw * cols, 20)
		var plate := Rect2(origin - Vector2(6, 6), Vector2(cw * cols + 12, ch * rows + 12))
		draw_rect(plate, Color("120e23d6"))
		draw_rect(plate, Color("655270"), false, 1)
	var cur: int = room.cell_of(nour.x + 10, nour.y + 17)
	var selected_details: Array[String] = []
	var gap := 7.0 if full else 2.0
	var plan: Dictionary = m.get("lantern_plan", {})
	# Links in the pilot show a stub when only one side has been explored.
	for i in m.cells.size():
		if not known(i):
			continue
		var a := origin + Vector2((i % cols + 0.5) * cw, (i / cols + 0.5) * ch)
		for j in m.adj[i]:
			if j > i and known(j):
				var b := origin + Vector2((j % cols + 0.5) * cw, (j / cols + 0.5) * ch)
				var tint := C_LINK
				var from := a
				var to := b
				if not plan.is_empty():
					if not m.seen[i] and not m.seen[j]:
						continue
					var mid := a.lerp(b, 0.5)
					if not m.seen[i]:
						from = mid
					if not m.seen[j]:
						to = mid
					if i in plan.shortcut and j in plan.shortcut:
						draw_dashed_line(from, to, Color("ffe197"), 3 if full else 1, 4.0)
						continue
					if i in plan.roofs and j in plan.roofs:
						tint = Color("73c3d7")
					elif i in plan.alley and j in plan.alley:
						tint = Color("dfa266")
				draw_line(from, to, tint, 6 if full else 2)
	for i in m.cells.size():
		var r := Rect2(origin + Vector2((i % cols) * cw + gap, (i / cols) * ch + gap), Vector2(cw - gap * 2, ch - gap * 2))
		if m.seen[i]:
			draw_rect(r, C_SEEN)
			if full:
				draw_line(r.position, r.position + Vector2(r.size.x, 0), Color("6a5b81"), 2)
		elif known(i):
			draw_rect(r, C_KNOWN)
			if full:
				draw_string(ThemeDB.fallback_font, r.get_center() + Vector2(-5, 7), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(1, 1, 1, 0.5))
		if i == cur:
			draw_rect(r, C_HERE, false, 2.0)
		if m.seen[i] and m.get("drops", {}).has(i):
			var marker := _pos(origin, m.drops[i], (i / cols + 1) * room.CH - 22, cw, ch)
			var half := 5.0 if full else 2.0
			draw_polyline(PackedVector2Array([marker + Vector2(-half, -half), marker, marker + Vector2(half, -half)]), Color("a6cfca"), 1.5)
	# markers in rooms you've seen
	var s := 7.0 if full else 3.0
	for e in room.lv.exits:
		if m.seen[e.cell]:
			if full and e.cell == self.cur and namer.is_valid():
				var main := namer.get_object()
				selected_details.append(Lang.t("Door to ", "باب لـ ") + main.door_preview(e))
				var requirement: Vector2i = main.delivery_exploration()
				if requirement.y > 0:
					selected_details.append(Lang.t("Exit discovery: %d/%d" % [requirement.x, requirement.y], "اكتشاف طريق الباب: %d/%d" % [requirement.x, requirement.y]))
			var end := _pos(origin, e.x + e.w / 2.0, e.y + e.h / 2.0, cw, ch)
			draw_rect(Rect2(end - Vector2(s * 0.65, s), Vector2(s * 1.3, s * 2)), Color("20172d"))
			draw_rect(Rect2(end - Vector2(s * 0.65, s), Vector2(s * 1.3, s * 2)), C_EXIT, false, 1.5)
	for relay in room.lv.get("relays", []):
		var floor_index: int = room.cell_of(relay.x, relay.y - 20.0)
		if m.seen[floor_index]:
			_dot(origin, relay.x, relay.y - 20.0, cw, ch, s * 0.6, Color("71eadb") if relay.lit else Color("ffc079"))
	var supply: Dictionary = room.lv.get("shift_pickup", {})
	if not supply.is_empty():
		_dot(origin, supply.x + supply.w * 0.5, supply.y, cw, ch, s * 0.78, Color("96ecb8"))
		if full and self.cur == supply.cell:
			selected_details.append(Lang.t("Courier supplies", "تموين الطيّار"))
	var landmarks := {}
	var stop: Dictionary = room.lv.get("campaign_stop", {})
	if not stop.is_empty() and m.seen[stop.cell]:
		landmarks[stop.cell] = Lang.t(stop.info[0], stop.info[1])
		_dot(origin, stop.x, stop.y - 21.0, cw, ch, s * 0.68, Color(stop.info[4]))
	var shortcut: Array = m.get("courier_shortcut", [])
	if full and shortcut.size() == 2 and (m.seen[shortcut[0]] or m.seen[shortcut[1]]):
		var a := origin + Vector2((shortcut[0] % cols + 0.5) * cw, (int(shortcut[0]) / cols + 0.5) * ch)
		var b := origin + Vector2((shortcut[1] % cols + 0.5) * cw, (int(shortcut[1]) / cols + 0.5) * ch)
		draw_dashed_line(a, b, Color("ffd085"), 2.0, 5.0)
		if self.cur in shortcut:
			selected_details.append(Lang.t("Courier shortcut", "اختصار الطيّار"))
	var site: Dictionary = room.lv.get("landmark", {})
	if not site.is_empty():
		var center := Vector2(site.x + site.w * 0.5, site.y + site.h * 0.5)
		var site_cell: int = room.cell_of(center.x, center.y)
		if m.seen[site_cell]:
			var titles := {"harbour": ["Harbour lantern", "فانوس المينا"],
				"ridge": ["Oasis", "الواحة"], "islands": ["Temple terraces", "مصاطب المعبد"]}
			var title: Array = titles[room.lv.landscape]
			landmarks[site_cell] = Lang.t(title[0], title[1])
			_dot(origin, center.x, center.y, cw, ch, s * 0.65, Color("7ae0bc") if site.visited else Color("ffd38a"))
	for prop in room.lv.get("props", []):
		var cell: int = room.cell_of(prop.x, prop.y - 8)
		if cell < 0 or cell >= m.seen.size() or not m.seen[cell] or landmarks.has(cell):
			continue
		var info: Array = LANDMARKS[prop.kind]
		landmarks[cell] = Lang.t(info[0], info[1])
		var point := origin + Vector2((cell % cols + 0.8) * cw, (cell / cols + 0.25) * ch)
		var marker := 5.0 if full else 2.0
		draw_colored_polygon(PackedVector2Array([
			point + Vector2(0, -marker), point + Vector2(marker, 0),
			point + Vector2(0, marker), point - Vector2(marker, 0)
		]), info[2])
	for c in room.lv.chests:
		if c.get("express", false) and not c.open and not c.get("shut", false):   # round 25: the express chest always shows, pulsing gold
			var ep := _pos(origin, c.x + 16, c.y + 12, cw, ch)
			draw_circle(ep, (6.0 if full else 2.6) + sin(t * 8) * (1.5 if full else 0.6), Color("ffd36b"))
			draw_arc(ep, (9.0 if full else 4.0), 0, TAU, 16, Color.WHITE, 1.0)
		elif m.seen[c.cell] and not c.open:
			var chest := _pos(origin, c.x + 16, c.y + 12, cw, ch)
			draw_rect(Rect2(chest - Vector2(s * 0.8, s * 0.55), Vector2(s * 1.6, s * 1.1)), C_CHEST)
	var key = room.lv.key
	if key and not key.got and m.seen[key.cell]:
		_dot(origin, key.x, key.y, cw, ch, s * 0.8, C_HERE)
	var sd: Dictionary = room.lv.get("side", {})   # Mona's side order: the parcel, then the kiosk it goes to (Godot only)
	var signal_route: Dictionary = room.lv.get("signal_route", {})
	var trial_arena: Dictionary = room.lv.get("arena", {})
	var trial_prize: Dictionary = trial_arena.get("prize", {})
	var prize_waiting: bool = not trial_prize.is_empty() and not trial_prize.gone
	var retry_ready: bool = trial_arena.get("st") == "lost" and not trial_arena.get("retried", false)
	if trial_arena.has("trial") and (trial_arena.st in ["idle", "fight"] or prize_waiting or retry_ready):
		var marker := Vector2(trial_prize.x, trial_prize.y) if prize_waiting else Vector2(trial_arena.x, trial_arena.y - 18)
		var position_on_map := _pos(origin, marker.x, marker.y, cw, ch)
		var radius := 7.0 if full else 3.0
		var color := C_CHEST.lightened(0.25) if prize_waiting else Color(trial_arena.trial.color)
		draw_circle(position_on_map, radius + 2, Color("242033"))
		if prize_waiting:
			draw_rect(Rect2(position_on_map - Vector2(radius, radius * 0.65), Vector2(radius * 2, radius * 1.3)), color, false, 2)
		else:
			draw_arc(position_on_map, radius, 0.0, TAU, 16, color, 2.0)
			draw_line(position_on_map - Vector2(0, radius - 2), position_on_map + Vector2(0, radius - 2), color, 2.0)
		if full and room.cell_of(marker.x, marker.y) == self.cur:
			var caption := Lang.t("Trial reward", "جايزة التحدّي") if prize_waiting else Lang.t(trial_arena.trial.title[0], trial_arena.trial.title[1])
			selected_details.append(caption)
			if retry_ready:
				selected_details.append(Lang.t("Retry available", "تقدر تحاول تاني"))
	if not signal_route.is_empty() and signal_route.stage < 4:
		var stage: int = signal_route.stage
		var target: Vector2 = signal_route.relays[stage - 1] if stage == 1 or stage == 2 else signal_route.desk
		var beacon := _pos(origin, target.x, target.y, cw, ch)
		var radius := 7.0 if full else 3.0
		draw_colored_polygon(PackedVector2Array([beacon + Vector2(0, -radius), beacon + Vector2(radius, 0),
			beacon + Vector2(0, radius), beacon + Vector2(-radius, 0)]), Color("71eadb"))
		if full and room.cell_of(target.x, target.y) == self.cur:
			var caption := Lang.t("Relay %d / 2" % stage, "محطة %d / ٢" % stage) if stage == 1 or stage == 2 else Lang.t("Salma", "سلمى")
			selected_details.append(caption)
	if not sd.is_empty() and not sd.done:
		var sp: Vector2
		if not sd.got:
			sp = _pos(origin, sd.x, sd.y, cw, ch)
		else:
			var tk: Dictionary = room.lv.kiosks[sd.k]
			sp = _pos(origin, tk.x + 30, tk.y + 40, cw, ch)
		var rs := (6.0 if full else 2.5) + sin(t * 6) * (1.5 if full else 0.6)
		draw_rect(Rect2(sp - Vector2(rs, rs), Vector2(rs * 2, rs * 2)), Color("ff9f43"))
		draw_rect(Rect2(sp - Vector2(rs, rs), Vector2(rs * 2, rs * 2)), Color.WHITE, false, 1.0)
	var ks := kiosk_list()
	for n in ks.size():
		var k: Dictionary = ks[n]
		_dot(origin, k.x + 30, k.y + 40, cw, ch, s, C_KIOSK)
		if full and travel and n == sel:
			var p := _pos(origin, k.x + 30, k.y + 40, cw, ch)
			draw_arc(p, s + 6 + sin(t * 8) * 2, 0, TAU, 24, Color.WHITE, 2.0)
	# the waypoint route (dashed) and its diamond
	var door := _delivery_door()
	var target: int = route_waypoint() if door.is_empty() else door.cell
	if target >= 0:
		var color := C_WP if door.is_empty() else C_EXIT
		var pts := PackedVector2Array([_pos(origin, nour.x + 10, nour.y + 17, cw, ch)])
		var path := _route(target, not door.is_empty())
		for k in range(1, path.size()):
			var c: Dictionary = m.cells[path[k]]
			pts.append(_pos(origin, c.x + room.CW / 2.0, c.y + room.CH * 0.7, cw, ch))
		for k in range(pts.size() - 1):
			draw_dashed_line(pts[k], pts[k + 1], Color(color, 0.85), 3.0 if full else 1.5, 8.0 if full else 3.0)
		var w: Dictionary = m.cells[target]
		var wpp := _pos(origin, w.x + room.CW / 2.0, w.y + room.CH * 0.7, cw, ch)
		if not door.is_empty():
			wpp = _pos(origin, door.x + door.w / 2.0, door.y + door.h / 2.0, cw, ch)
		var r := 8.0 if full else 3.5
		draw_colored_polygon(PackedVector2Array([wpp + Vector2(0, -r * 1.6), wpp + Vector2(r, -r * 0.2), wpp + Vector2(0, r), wpp + Vector2(-r, -r * 0.2)]), color)
	# the cursor and the room's name (not in travel mode)
	if full and not travel:
		var pu := 2.0 + sin(t * 6) * 1.5
		var cr := Rect2(origin + Vector2((cur % cols) * cw, (cur / cols) * ch), Vector2(cw, ch)).grow(pu)
		draw_rect(cr, C_WP, false, 2.0)
		var nm: String = Lang.t("Unexplored room", "أوضة لسه ماكتشفتهاش")
		if m.seen[cur] and namer.is_valid():
			var lab: Array = namer.call(cur)
			nm = Lang.t(lab[0], lab[1])
		if landmarks.has(cur):
			selected_details.push_front(landmarks[cur])
		selected_details.push_front(nm)
		nm = " · ".join(selected_details)
		var f: Font = get_theme_default_font()
		var available := size.x - 48.0
		var natural_width := f.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		var font_size := clampi(floori(16.0 * available / maxf(natural_width, 1.0)), 11, 16)
		draw_string(f, Vector2(24, origin.y - 29), nm, HORIZONTAL_ALIGNMENT_CENTER, available, font_size, C_WP)
	# Abu Saree
	var np := _pos(origin, nour.x + 10, nour.y + 17, cw, ch)
	draw_circle(np, 7.0 if full else 3.5, Color("20172d"))
	draw_circle(np, 5.0 if full else 2.5, Color("e8643a"))

func _pos(origin: Vector2, x: float, y: float, cw: float, ch: float) -> Vector2:
	return origin + Vector2(x / room.CW * cw, y / room.CH * ch)

func _dot(origin: Vector2, x: float, y: float, cw: float, ch: float, s: float, col: Color) -> void:
	draw_circle(_pos(origin, x, y, cw, ch), s, col)
