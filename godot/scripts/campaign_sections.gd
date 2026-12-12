extends RefCounted
## Seeded landmarks in the existing mazes. Every stop has a walkable approach;
## the main delivery route stays open when a player skips a stop.
const STOPS := {
	0: ["Courier’s shortcut", "اختصار الطيّار", "Look for the dashed shortcut on your map near the start.", "دوّر على الاختصار المتقطّع على الخريطة جنب البداية.", "ffd085"],
	1: ["Lantern alley", "حارة الفوانيس", "Follow the lamps through the lower alley. There’s tea under the last lamp.", "امشي ورا الفوانيس في الحارة اللي تحت. الشاي تحت آخر فانوس.", "f5ad57"],
	2: ["Nile pulleys", "بكر النيل", "Wait for the first plank, then step across to the second.", "استنى اللوح الأول وبعدين عدّي على التاني.", "8edddd"],
	3: ["Before the pyramids", "قدّام الأهرامات", "Take a breath. Watch the Afreet’s wind-up and move before it lands.", "خد نفسك. راقب العفريت وهو بيحضّر الضربة واتحرّك قبل ما تنزل.", "ffb16b"],
	4: ["Villa garden", "جنينة الفيلا", "The raised planter gives you a higher route past the villa garden.", "حوض الزرع العالي بيدّيك سكة فوق جنينة الفيلا.", "9ad995"],
	5: ["Steam roofs", "سطوح البخار", "The vents fire in sequence. Catch the first burst and land past the second.", "فتحات البخار بتشتغل ورا بعض. اركب أول دفعة وانزل بعد التانية.", "b7e0de"],
	6: ["Canal and lofts", "الترعة والغيّات", "Stay low by the canal or bounce up to the pigeon loft.", "امشي واطي جنب الترعة أو نطّ من القش لحد الغيّة.", "e3ce83"],
	7: ["Mint garden", "جنينة النعناع", "The planters move slowly. Use the middle deck to change lifts.", "الأحواض بتمشي بالراحة. بدّل المنصّة من اللوح اللي في النص.", "91d5a6"],
	8: ["Scaffold crossing", "معدّية السقالات", "The hanging decks move quickly. Stop on the fixed landing to time the next jump.", "السقالات بتتحرّك بسرعة. اقف على البسطة الثابتة وظبّط النطّة.", "f7b381"],
	9: ["Teseen service roofs", "سطوح خدمات التسعين", "Take the service cradles above the avenue before heading east.", "اركب منصات الصيانة فوق الشارع قبل ما تروح شرق.", "8edddd"],
	10: ["Workshop loading roof", "سطح تحميل الورش", "The cargo lift pauses at each end. Step on while it loads.", "رافعة البضاعة بتقف عند كل طرف. اركبها وهي بتحمّل.", "e8ad76"],
}

const PHOTO_STOPS := {
	0: ["Corner balconies", "بلكونات الناصية", "The balconies climb over the shopfront. You can also pass at street level.", "اطلع من بلكونات الناصية فوق المحلات، أو كمّل من الشارع.", "ffd085", "corner_balcony"],
	5: ["Metro footbridge", "كوبري المترو", "Climb to the blue walkway or pass under the canopy.", "اطلع للمعدّية الزرقا، أو كمّل من تحت المظلة.", "9ed3f2", "metro_walkway"],
	6: ["Irrigation pump", "طلمبة الري", "Follow the canal below the pump or use the haystack to reach the loft.", "امشي جنب الترعة تحت الطلمبة، أو نط من القش للغيّة.", "c9dfa0", "canal_loft"],
}

static func stop_at(room: Node, district: int, night: int, references := false) -> Dictionary:
	var photo: bool = references and PHOTO_STOPS.has(district)
	if not STOPS.has(district) or (district == 0 and night == 0 and not photo) or room.lv.has("relays"):
		return {}
	var finish: int = room.lv.door.cell
	var best: Dictionary = {}
	var best_score := -INF
	for cell in room.cells:
		if cell.kind == "closed" or cell.i == 0 or cell.i == finish or cell.i == room.lv.maze.vault:
			continue
		if photo and room.lv.exits.any(func(door): return door.cell == cell.i):
			continue
		var indoor := district in [0, 1]
		var preferred_elevation: bool = (cell.kind == "roof") != indoor
		if not photo and not preferred_elevation:
			continue
		var point := _find_photo_floor(room, cell, district) if photo else _find_floor(room, cell, 5)
		if point == Vector2.ZERO and not photo:
			point = _find_floor(room, cell, 2)
		if point == Vector2.ZERO:
			continue
		var distance: float = room.lv.maze.dist[cell.i]
		var rank := -absf(distance - 3.0) if district == 0 else -absf(distance - 5.0)
		if photo and preferred_elevation:
			rank += 6.0
		if rank > best_score:
			best_score = rank
			best = {x = point.x, y = point.y, cell = cell.i, info = PHOTO_STOPS[district] if photo else STOPS[district], kind = district}
	if photo and not best.is_empty():
		best.deck = _photo_deck(Vector2(best.x, best.y), district)
	return best

static func _photo_deck(feet: Vector2, district: int) -> Dictionary:
	var rise := 84.0 if district == 6 else 69.0 if district == 5 else 61.0
	var width := 108.0 if district == 6 else 160.0 if district == 5 else 118.0
	return {x = feet.x - width * 0.5, y = feet.y - rise, w = width, h = 8.0,
		plank = true, route_platform = PHOTO_STOPS[district][5]}

static func _find_photo_floor(room: Node, cell: Dictionary, district: int) -> Vector2:
	for row in range(17, 8, -1):
		for col in [14, 18, 10, 22, 7, 24, 12, 20, 16, 5, 26]:
			var feet := Vector2(cell.x + col * room.TS + 15.0, cell.y + row * room.TS)
			var deck := _photo_deck(feet, district)
			var clear := true
			for dx in range(4, int(deck.w), 12):
				var x: float = deck.x + dx
				var floor: bool = room.tile_at(x, feet.y + 4) == "#"
				var headroom: bool = room.tile_at(x, deck.y - 38) == "." and room.tile_at(x, deck.y - 5) == "."
				if not floor or not headroom or room.tile_at(x, feet.y - 17) != ".":
					clear = false
					break
			if clear:
				return feet
	return Vector2.ZERO

static func _find_floor(room: Node, cell: Dictionary, right_tiles := 5) -> Vector2:
	for row in range(9, 18):
		for col in [14, 18, 10, 22, 6, 25]:
			var feet := Vector2(cell.x + col * room.TS + 15.0, cell.y + row * room.TS)
			if _flat(room, feet, right_tiles):
				return feet
	return Vector2.ZERO

static func _flat(room: Node, foot: Vector2, right_tiles: int) -> bool:
	for dx in range(-mini(3, right_tiles) * 30, right_tiles * 30 + 1, 30):
		if room.tile_at(foot.x + dx, foot.y + 4) != "#" or room.tile_at(foot.x + dx, foot.y - 18) != "." 			or room.tile_at(foot.x + dx, foot.y - 105) != ".":
			return false
	return true

static func draw_stop(canvas: CanvasItem, stop: Dictionary) -> void:
	var x: float = stop.x
	var y: float = stop.y
	var glow := Color(stop.info[4])
	for offset in [-54, 54]:
		var origin := Vector2(x + offset, y)
		canvas.draw_rect(Rect2(origin - Vector2(2, 49), Vector2(4, 49)), Color("403241"))
		canvas.draw_circle(origin - Vector2(0, 47), 15, Color(glow, 0.14))
		canvas.draw_rect(Rect2(origin - Vector2(6, 51), Vector2(12, 8)), glow)
	canvas.draw_rect(Rect2(x - 15, y - 26, 30, 17), Color("332739"))
	canvas.draw_line(Vector2(x - 8, y - 18), Vector2(x + 9, y - 18), glow, 2)

static func space_encounters(room: Node, district: int, night: int) -> void:
	var level: Dictionary = room.lv
	var start: Vector2 = room.spawn_point()
	var stop: Dictionary = level.get("campaign_stop", {})
	var kept: Array = []
	for enemy in level.enemies:
		var position := Vector2(enemy.x, enemy.y)
		if district == 0 and night == 0 and position.distance_to(start) < 205.0 and not enemy.has("ticket_floor"):
			continue
		if enemy.type == "smoke" and not enemy.get("elite", false):
			if stop.has("deck") and absf(position.x - stop.x) < stop.deck.w * 0.5 and absf(enemy.y + enemy.h - stop.y) < 34.0:
				continue
			var count := 0
			for other in kept:
				if other.type == "smoke" and Vector2(other.x, other.y).distance_to(position) < 132.0:
					count += 1
					if count >= 2:
						break
			if count >= 2:
				continue
		kept.append(enemy)
	level.enemies.assign(kept)
