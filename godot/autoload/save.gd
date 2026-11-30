extends Node
## Saves (autoload "Save"): the workshop progress and run history ("meta" on the web, same field names)
## in user://save.json, and the settings (SET on the web) in user://settings.cfg next to the language.
## On Windows user:// is %APPDATA%\Godot\app_userdata\Sotouhy.
##
## meta: noor (unspent), noorAll (ever banked), lv {workshop id: level}, deaths, wins, best, daily {date: best},
## log [run rows, newest last, at most 300], kioskSeen.

var PATH := "user://save.json"   # tests point this at user://test_save.json
var SET_PATH := "user://settings.cfg"

var meta := {noor = 0, lv = {}}
var settings := {music = 100, sfx = 100, shake = 100, flash = false, rumble = true, speed = 100, light = false, station = "auto"}

func _ready() -> void:
	settings.light = OS.has_feature("mobile")   # phones start in light graphics; the player can turn it off
	load_all()

func load_all() -> void:
	if FileAccess.file_exists(PATH):
		var d = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if d is Dictionary:
			meta.merge(d, true)
	if not meta.lv is Dictionary:
		meta.lv = {}
	var cfg := ConfigFile.new()
	if cfg.load(SET_PATH) == OK:
		for k in settings:
			settings[k] = cfg.get_value("settings", k, settings[k])

func save_meta() -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(meta, " "))

func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.load(SET_PATH)   # keep the language line Lang wrote
	for k in settings:
		cfg.set_value("settings", k, settings[k])
	cfg.save(SET_PATH)

## ml(id) on the web: the workshop level of an upgrade (0 when not bought)
func ml(id: String) -> int:
	return int(meta.lv.get(id, 0))

## the weapons ('w') or throwables ('s') the workshop has unlocked (pool() on the web)
func pool(kind: String) -> Array:
	if kind == "w":
		return ["stick"] + ["tray", "keys", "broom", "pan", "umbrella"].filter(func(w): return ml(w) > 0)
	return ["slipper"] + (["cracker"] if ml("cracker") > 0 else [])

func buy(def: Dictionary) -> bool:
	var lv := ml(def.id)
	if lv >= def.max or meta.noor < def.cost[lv]:
		return false
	meta.noor -= def.cost[lv]
	meta.lv[def.id] = lv + 1
	save_meta()
	return true

func log_run(row: Dictionary) -> void:
	if not meta.has("log"):
		meta.log = []
	meta.log.append(row)
	if meta.log.size() > 300:
		meta.log = meta.log.slice(meta.log.size() - 300)
	save_meta()

## the run log as CSV (exportCSV on the web), saved next to the save file; returns the path
func export_csv() -> String:
	var cols := ["date", "seed", "daily", "night", "route", "delivered", "kills", "banked", "coins", "score", "time", "rooms", "chests", "secrets", "elites", "result", "diedIn"]
	var lines := [",".join(cols)]
	for r in meta.get("log", []):
		var vals := []
		for c in cols:
			var v := str(r.get(c, ""))
			if v.contains(",") or v.contains("\"") or v.contains("\n"):
				v = "\"" + v.replace("\"", "\"\"") + "\""
			vals.append(v)
		lines.append(",".join(vals))
	var p := "user://sotouhy-runs.csv"
	var f := FileAccess.open(p, FileAccess.WRITE)
	if f:
		f.store_string("\n".join(lines) + "\n")
	return ProjectSettings.globalize_path(p)

## setting helpers used all over the game
func shake_mul() -> float:
	return settings.shake / 100.0

func speed_mul() -> float:
	return settings.speed / 100.0
