extends RefCounted
## Salma's optional relay route. Positions come from walkable pickups so the
## quest uses the district's real routes and stays repeatable on Continue.

const INK := Color("241b32")
const SIGNAL := Color("71eadb")
const GOLD := Color("ffc079")

static func place(room: Node, seed_value: int) -> Dictionary:
	var maze: Dictionary = room.lv.maze
	var by_cell := {}
	for coin in room.lv.coins:
		var cell: int = room.cell_of(coin.x, coin.y)
		if cell != 0 and cell != maze.vault and maze.cells[cell].r <= 1 and not by_cell.has(cell):
			by_cell[cell] = Vector2(coin.x, coin.y)
	if by_cell.size() < 2 or room.lv.kiosks.is_empty():
		return {}
	var slots := by_cell.keys()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var first: Vector2 = by_cell[slots.pop_at(rng.randi_range(0, slots.size() - 1))]
	var second: Vector2 = by_cell[slots[rng.randi_range(0, slots.size() - 1)]]
	var kiosk: Dictionary = room.lv.kiosks[0]
	var desk := Vector2(kiosk.x + kiosk.w / 2.0, kiosk.y + kiosk.h - 16.0)
	return {desk = desk, relays = [first, second], stage = 0}

static func draw_world(canvas: CanvasItem, mission: Dictionary, time: float) -> void:
	if mission.is_empty():
		return
	var desk: Vector2 = mission.desk
	var origin := desk + Vector2(-22, -3)
	canvas.draw_rect(Rect2(origin + Vector2(-5, 13), Vector2(54, 7)), Color(0.08, 0.05, 0.12, 0.6))
	canvas.draw_rect(Rect2(origin + Vector2(0, -20), Vector2(14, 20)), INK)
	canvas.draw_rect(Rect2(origin + Vector2(2, -18), Vector2(10, 10)), Color("d98c57"))
	canvas.draw_rect(Rect2(origin + Vector2(4, -14), Vector2(9, 8)), Color("ad694c"))
	canvas.draw_rect(Rect2(origin + Vector2(6, -12), Vector2(2, 2)), INK)
	canvas.draw_rect(Rect2(origin + Vector2(2, -7), Vector2(13, 22)), Color("a85c6b"))
	canvas.draw_rect(Rect2(origin + Vector2(2, -7), Vector2(5, 19)), Color("de936c"))
	canvas.draw_rect(Rect2(origin + Vector2(4, 13), Vector2(4, 5)), INK)
	canvas.draw_rect(Rect2(origin + Vector2(11, 13), Vector2(5, 5)), INK)
	canvas.draw_rect(Rect2(origin + Vector2(18, -3), Vector2(27, 15)), INK)
	canvas.draw_rect(Rect2(origin + Vector2(20, -1), Vector2(23, 3)), GOLD)
	_draw_relay(canvas, origin + Vector2(31, 2), mission.stage == 3, time)
	for index in mission.relays.size():
		_draw_relay(canvas, mission.relays[index], mission.stage == 4 or mission.stage > index + 1, time + index * 0.7)

static func _draw_relay(canvas: CanvasItem, point: Vector2, tuned: bool, time: float) -> void:
	var tint := SIGNAL if tuned else GOLD
	canvas.draw_rect(Rect2(point - Vector2(11, 4), Vector2(22, 12)), INK)
	canvas.draw_rect(Rect2(point - Vector2(8, 2), Vector2(16, 3)), Color("665478"))
	canvas.draw_rect(Rect2(point + Vector2(-7, 3), Vector2(5, 2)), tint)
	canvas.draw_line(point + Vector2(4, -4), point + Vector2(8, -20), tint, 2)
	var top := point + Vector2(8, -20)
	var pulse := fposmod(time * 14.0, 18.0)
	canvas.draw_circle(top, 2, tint)
	canvas.draw_arc(top, 5 + pulse, -2.8, -0.35, 12, Color(tint, 0.65 * (1.0 - pulse / 18.0)), 1.5)
