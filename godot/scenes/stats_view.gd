extends Control
## "Your stats" (Godot only): charts drawn from the run log (Save.meta.log, the same rows as the CSV export).
## - score of your last 30 runs as bars (gold: night finished, red: you fell), with your best as a line
## - how you fell: the top causes of death
## - where you fell: deaths per district
## Everything is drawn in _draw so it needs no chart library. Set `rows`, `causes_ar` and `districts`, then add it.

enum ScoreMode { ALL, CAMPAIGN, LEGACY, DAILY }

var rows: Array = []
var score_mode: int = ScoreMode.ALL
var causes_ar: Dictionary = {}
var districts: Array = []   # [[en, ar], ...] in route order

const C_TEXT := Color("f3e6c8")
const C_DIM := Color("c8b8d8")
const C_GOLD := Color("ffd36b")
const C_RED := Color("e8643a")
const C_GRID := Color(1, 1, 1, 0.08)
const C_PANEL := Color(0.05, 0.03, 0.08, 0.6)

func _init() -> void:
	custom_minimum_size = Vector2(860, 560)
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _t(en: String, ar: String) -> String:
	return Lang.t(en, ar)

func _text(p: Vector2, s: String, size: int, col: Color, align := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0) -> void:
	draw_string(get_theme_default_font(), p, s, align, w, size, col)

func _tw(s: String, size: int) -> float:
	return get_theme_default_font().get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x

## the summary numbers (also used by the tests)
static func summary(log: Array) -> Dictionary:
	var s := {runs = log.size(), wins = 0, delivered = 0, kills = 0, rooms = 0, chests = 0, best = 0, time = 0}
	for r in log:
		if r.get("result", "") == "won":
			s.wins += 1
		s.delivered += int(r.get("delivered", 0))
		s.kills += int(r.get("kills", 0))
		s.rooms += int(r.get("rooms", 0))
		s.chests += int(r.get("chests", 0))
		s.best = maxi(s.best, int(r.get("score", 0)))
		s.time += int(r.get("time", 0))
	return s

## [cause, count] for the top n causes of death, most first
static func top_causes(log: Array, n := 5) -> Array:
	var c := {}
	for r in log:
		var k: String = r.get("result", "")
		if k != "won" and k != "quit" and k != "":
			c[k] = c.get(k, 0) + 1
	var out := []
	for k in c:
		out.append([k, c[k]])
	out.sort_custom(func(a, b): return a[1] > b[1])
	return out.slice(0, n)

static func score_series(log: Array, mode: int) -> Array:
	if mode == ScoreMode.ALL:
		return log
	var series := []
	for row in log:
		var row_mode := ScoreMode.LEGACY
		if bool(row.get("daily", false)):
			row_mode = ScoreMode.DAILY
		elif int(row.get("route_policy_version", 0)) > 0:
			row_mode = ScoreMode.CAMPAIGN
		if row_mode == mode:
			series.append(row)
	return series

func _draw() -> void:
	var W := size.x
	var s := summary(rows)
	var score_rows := score_series(rows, score_mode)
	var score_best := int(summary(score_rows).best)
	# tiles
	var tiles := [
		[_t("Runs", "جولات"), str(s.runs)], [_t("Nights finished", "ليالي خلّصتها"), str(s.wins)],
		[_t("Deliveries", "توصيلات"), str(s.delivered)], [_t("Afareet", "عفاريت"), str(s.kills)],
		[_t("Rooms explored", "أوض اكتشفتها"), str(s.rooms)], [_t("Best score", "أحسن سكور"), str(score_best)]]
	var tw := (W - 5 * 10) / 6.0
	for i in tiles.size():
		var r := Rect2(i * (tw + 10), 0, tw, 64)
		draw_rect(r, C_PANEL)
		_text(Vector2(r.position.x, 30), tiles[i][1], 26, C_GOLD, HORIZONTAL_ALIGNMENT_CENTER, tw)
		_text(Vector2(r.position.x, 54), tiles[i][0], 14, C_DIM, HORIZONTAL_ALIGNMENT_CENTER, tw)
	if rows.is_empty():
		_text(Vector2(0, 130), _t("Play a run and your charts show up here.", "العب جولة والرسومات هتظهر هنا."), 20, C_TEXT, HORIZONTAL_ALIGNMENT_CENTER, W)
		return
	# score per run
	var top := 84.0
	var ch := Rect2(0, top, W, 220)
	draw_rect(ch, C_PANEL)
	_text(Vector2(12, top + 22), _t("Score, last 30 runs", "السكور، آخر 30 جولة"), 16, C_TEXT)
	var l1 := _t("night finished", "خلّصت الليلة")
	var l2 := _t("fell", "وقعت")
	var lx := W - 24 - _tw(l1, 14) - _tw(l2, 14) - 44
	draw_rect(Rect2(lx, top + 12, 10, 10), C_GOLD)
	_text(Vector2(lx + 14, top + 22), l1, 14, C_DIM)
	lx += 14 + _tw(l1, 14) + 16
	draw_rect(Rect2(lx, top + 12, 10, 10), C_RED)
	_text(Vector2(lx + 14, top + 22), l2, 14, C_DIM)
	var last := score_rows.slice(maxi(0, score_rows.size() - 30))
	var mx := 100
	for r in last:
		mx = maxi(mx, int(r.get("score", 0)))
	mx = int(ceil(mx / 500.0)) * 500   # round the top of the chart up to a tidy number
	var plot := Rect2(40, top + 36, W - 56, 160)
	for g in 5:
		var gy := plot.end.y - plot.size.y * g / 4.0
		draw_line(Vector2(plot.position.x, gy), Vector2(plot.end.x, gy), C_GRID)
		_text(Vector2(0, gy + 5), str(roundi(mx * g / 4.0)), 11, C_DIM, HORIZONTAL_ALIGNMENT_RIGHT, 36)
	var bw := plot.size.x / 30.0
	for i in last.size():
		var r: Dictionary = last[i]
		var h := plot.size.y * int(r.get("score", 0)) / float(mx)
		var col := C_GOLD if r.get("result", "") == "won" else C_RED
		draw_rect(Rect2(plot.position.x + i * bw + 2, plot.end.y - h, bw - 4, h), col)
	# causes and districts side by side
	var y2 := top + 236
	var half := (W - 16) / 2.0
	var p1 := Rect2(0, y2, half, 200)
	var p2 := Rect2(half + 16, y2, half, 200)
	draw_rect(p1, C_PANEL); draw_rect(p2, C_PANEL)
	_text(p1.position + Vector2(12, 22), _t("How you fell", "وقعت إزاي"), 16, C_TEXT)
	var causes := top_causes(rows, 5)
	var cmax := 1
	for c in causes:
		cmax = maxi(cmax, c[1])
	for i in causes.size():
		var c: Array = causes[i]
		var yy := p1.position.y + 44 + i * 30
		var name: String = _t(c[0], str(causes_ar.get(c[0], c[0])))
		_text(Vector2(p1.position.x + 12, yy + 12), name, 13, C_DIM)
		var bl: float = (half - 40) * c[1] / float(cmax)
		draw_rect(Rect2(p1.position.x + 12, yy + 16, bl, 8), C_RED)
		_text(Vector2(p1.position.x + 18 + bl, yy + 25), str(c[1]), 12, C_TEXT)
	if causes.is_empty():
		_text(p1.position + Vector2(12, 60), _t("You haven't fallen yet. Nice.", "لسه ماوقعتش. حلو."), 14, C_DIM)
	_text(p2.position + Vector2(12, 22), _t("Where you fell", "وقعت فين"), 16, C_TEXT)
	var by := {}
	for r in rows:
		var d: String = r.get("diedIn", "")
		if d != "":
			by[d] = by.get(d, 0) + 1
	var dmax := 1
	for k in by:
		dmax = maxi(dmax, by[k])
	for i in districts.size():
		var en: String = districts[i][0]
		var n: int = by.get(en, 0)
		var yy := p2.position.y + 44 + i * 36
		_text(Vector2(p2.position.x + 12, yy + 12), _t(en, districts[i][1]), 13, C_DIM)
		var bl: float = (half - 40) * n / float(dmax)
		draw_rect(Rect2(p2.position.x + 12, yy + 16, bl, 10), Color("7da8ff"))
		_text(Vector2(p2.position.x + 18 + bl, yy + 26), str(n), 12, C_TEXT)
