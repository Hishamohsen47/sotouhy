extends RefCounted
## Each finale has two authored attack cycles. The second starts below half life.
const GUARDS := {
	"harbour": ["The Breakwater Lantern", "فانوس كاسر الموج", "64d7e9", 180.0, 11,
		[[[-0.32, 225, 0, 230], [-0.32, 225, 0.30, 230]], [[-0.18, 320, 0], [0.18, 320, 0]]],
		[[[-0.52, 280, 0, 280], [-0.42, 290, 0.24, 280], [-0.32, 300, 0.48, 280]], [[-0.3, 320, 0], [0, 370, 0.24], [0.3, 320, 0]]]],
	"ridge": ["The Wadi Sand Caller", "ندّاهة رمل الوادي", "ecaf79", 195.0, 12,
		[[[-0.7, 215, 0, 420], [-0.35, 260, 0.24, 420]], [[0, 410, 0]]],
		[[[-0.76, 225, 0, 520], [-0.48, 270, 0.2, 520], [-0.3, 290, 0.4, 520]], [[-0.22, 430, 0], [0.22, 430, 0.25]]]],
	"islands": ["Keeper of the Granite Gate", "شيخ بوّابة الجرانيت", "edc370", 220.0, 13,
		[[[-0.53, 240, 0], [-0.2, 260, 0], [0.2, 260, 0], [0.53, 240, 0]], [[-0.4, 210, 0, 490], [0, 330, 0.39]]],
		[[[-0.7, 240, 0], [-0.36, 290, 0], [0, 340, 0], [0.36, 290, 0], [0.7, 240, 0]], [[-0.48, 250, 0, 540], [-0.24, 270, 0.28, 540], [0, 340, 0.6]]]],
	"signal": ["The Jammer of Afareet Radio", "مشوِّش إذاعة العفاريت", "d3a1ee", 205.0, 10,
		[[[0, 350, 0], [0, 350, 0.25]], [[-0.44, 270, 0], [0.44, 270, 0], [0, 340, 0.3]]],
		[[[-0.3, 350, 0], [0, 370, 0.18], [0.3, 350, 0.36]], [[-0.5, 310, 0], [-0.15, 310, 0], [0.15, 310, 0], [0.5, 310, 0]]]],
}

static func place(level: Dictionary, night: int) -> Dictionary:
	var key: String = "signal" if level.has("tower_guard") else level.landscape
	var spec: Array = GUARDS[key]
	var door: Dictionary = level.door
	var hp: float = spec[3] + 36.0 * night
	var guard: Dictionary = level.get("tower_guard", {})
	var at: Vector2 = Vector2(guard.x, door.bld.top - 64.0) if not guard.is_empty() else Vector2(door.x - 105.0, door.bld.top - 65.0)
	guard.merge({type = "finale", name = [spec[0], spec[1]], native = {en = spec[0], ar = spec[1], color = spec[2], wind = 0.98, shots = [], style = spec[4]},
		cycles = [spec[5], spec[6]], attack_index = 0, x = at.x, y = at.y, home_y = at.y, w = 48, h = 60,
		hp = hp, max = hp, vx = 0.0, vy = 0.0, face = -1.0, state = "idle", t = 0.0, cd = 1.15, flash = 0.0, anim = 0.0, dead = false}, true)
	if not level.has("tower_guard"):
		level.enemies.append(guard)
	level.finale_guard = guard
	return guard
