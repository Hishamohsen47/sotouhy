extends Node
## Saves (autoload "Save"): the workshop progress and run history ("meta" on the web, same field names)
## Slot 1 keeps user://save.json. Other slots have separate progress and resumed runs.
## Settings (SET on the web) and the language are shared through user://settings.cfg.
## On Windows user:// is %APPDATA%\Godot\app_userdata\Sotouhy.
##
## meta: noor (unspent), noorAll (ever banked), lv {workshop id: level}, deaths, wins, best, daily {date: best},
## log [run rows, newest last, at most 300], kioskSeen.

var PATH := "user://save.json"   # tests point this at user://test_save.json
var SET_PATH := "user://settings.cfg"
const SLOT_COUNT := 3
const ENDING_KEYS := ["3", "signal", "11", "12", "13"]
const DISTRICT_STEPS := {
	0: ["discovered", "collected", "delivered"],
	1: ["discovered", "objective", "collected", "delivered"],
	2: ["discovered", "objective", "collected", "delivered"],
	3: ["discovered", "objective", "collected", "delivered"],
	9: ["discovered", "collected", "delivered"],
	10: ["discovered", "collected", "delivered"],
	11: ["discovered", "delivered"],
}
const DISTRICT_REWARD := 10
const LEGACY_AFAREET := {qahwa_chair = "salawa", coal_iron = "abu_fanous", bike_bell = "jathoom", jumping_basket = "omna_ghoula"}
var current_slot := 0
var slot_revision := 0

var meta := {noor = 0, lv = {}}
var settings := {music = 100, sfx = 100, shake = 100, flash = false, rumble = true, speed = 100, light = false, station = "auto", tells = true, fps = false, cb = false, tips = true, assist = 0, courier_outfit = 0, graphics_1440 = false, display_size = -1}

func _ready() -> void:
	settings.light = OS.has_feature("mobile")   # phones start in light graphics; the player can turn it off
	load_all()

func load_all() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SET_PATH) == OK:
		for k in settings:
			settings[k] = cfg.get_value("settings", k, settings[k])
	var previous = cfg.get_value("profiles", "active_slot", 0)
	current_slot = clampi(previous, 0, SLOT_COUNT - 1) if previous is int else 0
	meta = _read_slot(current_slot)

func _slot_path(slot: int) -> String:
	return PATH if slot == 0 else PATH.get_basename() + "_slot_%d.json" % (slot + 1)

func slot_data(slot: int) -> Dictionary:
	return meta if slot == current_slot else _read_slot(slot)

func _read_slot(slot: int) -> Dictionary:
	var result := {noor = 0, lv = {}}
	var path := _slot_path(slot)
	if FileAccess.file_exists(path):
		var data = JSON.parse_string(FileAccess.get_file_as_string(path))
		if data is Dictionary:
			result.merge(data, true)
	if not result.lv is Dictionary:
		result.lv = {}
	_upgrade_legacy_profile(result)
	return result

func _upgrade_legacy_profile(profile: Dictionary) -> void:
	if int(profile.lv.get("tanaya", 0)) > 0:
		profile.noor = int(profile.noor) + 40
	profile.lv.erase("tanaya")
	_migrate_afareet(profile.get("beasts", {}), true)
	_migrate_afareet(profile.get("met", {}), false)
	var snapshot = profile.get("suspend", {})
	if snapshot is Dictionary and snapshot.get("combat") is Dictionary:
		_migrate_afareet(snapshot.combat.get("kinds", {}), true)
		_migrate_afareet(snapshot.combat.get("seen", {}), false)

func _migrate_afareet(records, count: bool) -> void:
	if not records is Dictionary:
		return
	for old in LEGACY_AFAREET:
		if not records.has(old):
			continue
		var replacement: String = LEGACY_AFAREET[old]
		if count:
			records[replacement] = int(records.get(replacement, 0)) + int(records[old])
		elif not records.has(replacement):
			records[replacement] = records[old]
		records.erase(old)

func select_slot(slot: int) -> Error:
	if slot < 0 or slot >= SLOT_COUNT:
		return ERR_INVALID_PARAMETER
	if current_slot == slot:
		return OK
	if meta != {noor = 0, lv = {}}:
		var save_error := _write_meta()
		if save_error != OK:
			return save_error
	var cfg := ConfigFile.new()
	if FileAccess.file_exists(SET_PATH):
		var config_error := cfg.load(SET_PATH)
		if config_error != OK:
			return config_error
	cfg.set_value("profiles", "active_slot", slot)
	var error := cfg.save(SET_PATH)
	if error != OK:
		return error
	current_slot = slot
	slot_revision += 1
	meta = _read_slot(slot)
	return OK

func save_meta() -> void:
	_write_meta()

func district_progress(district: int) -> Array:
	var records = meta.get("district_progress", {})
	var entry = records.get(str(district), []) if records is Dictionary else []
	var required: Array = DISTRICT_STEPS.get(district, [])
	return required.filter(func(step): return entry is Array and entry.has(step))

## Returns the bonus only when this step completes the district for this profile.
func record_district_step(district: int, step: String) -> int:
	var required: Array = DISTRICT_STEPS.get(district, [])
	var steps := district_progress(district)
	if step not in required or step in steps:
		return 0
	var backup := meta.duplicate(true)
	var records = meta.get("district_progress", {})
	if not records is Dictionary:
		records = {}
	steps.append(step)
	records[str(district)] = steps
	meta.district_progress = records
	var reward := DISTRICT_REWARD if steps.size() == required.size() else 0
	if reward > 0:
		meta.noor = int(meta.noor) + reward
		meta.noorAll = int(meta.get("noorAll", 0)) + reward
	if _write_meta() != OK:
		meta = backup
		return 0
	return reward

# Campaign discovery is independent of checklist rewards and ending cards.
const RoutePolicy = preload("res://scripts/route_policy.gd")

func route_discovery() -> Dictionary:
	if meta.has("route_discovery"):
		var stored = meta.route_discovery
		if not RoutePolicy.valid_discovery(stored):
			return {}
		# JSON integral IDs become floats. Return a detached, canonical copy.
		var result: Dictionary = ints(stored)
		result.visited_ids.sort()
		result.delivered_ids.sort()
		return result
	return _legacy_route_discovery()

func _legacy_route_discovery() -> Dictionary:
	var result := {v = 1, intro_completed = false, legacy_open = false, visited_ids = [], delivered_ids = []}
	var wins = meta.get("wins", 0)
	result.legacy_open = _route_integer(wins, 1, 2147483648)
	var seen = meta.get("seenD", [])
	if seen is Array:
		for id in seen:
			if _route_integer(id, 0, RoutePolicy.DISTRICT_COUNT):
				_add_route_id(result.visited_ids, int(id))
	var steps = meta.get("district_progress", {})
	if steps is Dictionary:
		for id in DISTRICT_STEPS:
			var records = steps.get(str(id), [])
			if not records is Array:
				continue
			if DISTRICT_STEPS[id].any(func(step): return step in records):
				_add_route_id(result.visited_ids, id)
			if "delivered" in records:
				_add_route_id(result.delivered_ids, id)
	var journal = meta.get("route_journal", {})
	if journal is Dictionary:
		for key in ENDING_KEYS:
			var entry = journal.get(key)
			if not entry is Dictionary or not _route_integer(entry.get("gateway"), 0, RoutePolicy.DISTRICT_COUNT) or not entry.get("cards") is Array:
				continue
			# Empty cards mean only that the exit was discovered.
			result.legacy_open = true
			if not entry.cards.is_empty() and entry.cards.all(func(card): return card is Array and card.size() >= 4):
				var id := 3 if key == "signal" else int(key)
				_add_route_id(result.visited_ids, id)
				_add_route_id(result.delivered_ids, id)
	if result.visited_ids.any(func(id): return id != 0) or _legacy_normal_suspend(meta.get("suspend")):
		result.legacy_open = true
	result.visited_ids.sort()
	result.delivered_ids.sort()
	return result

static func _add_route_id(ids: Array, id: int) -> void:
	if id not in ids:
		ids.append(id)

static func _route_integer(value: Variant, low: int, high: int) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and value == floorf(float(value)) and value >= low and value < high

## Match the existing three-slot Continue envelope without instantiating Main.
## This is evidence of established access, not a claim of completed deliveries.
static func _legacy_normal_suspend(snapshot: Variant) -> bool:
	if not snapshot is Dictionary or not _route_integer(snapshot.get("v"), 1, 2):
		return false
	var run = snapshot.get("run")
	if not run is Dictionary or run.has("route_policy") or run.get("daily", false) != false:
		return false
	if not snapshot.get("nour") is Dictionary or not snapshot.get("combat") is Dictionary:
		return false
	if not _route_integer(snapshot.get("di"), 0, RoutePolicy.DISTRICT_COUNT) or not _route_integer(snapshot.get("loop"), 0, 1000000) or not _route_integer(snapshot.get("seed"), -2147483648, 2147483648):
		return false
	var route = run.get("route")
	if not route is Array or route.size() != 3 or not _route_integer(run.get("stage"), 0, 3):
		return false
	for id in route:
		if not _route_integer(id, -1, RoutePolicy.DISTRICT_COUNT):
			return false
	if route[0] < 0 or route[2] < 0 or (run.stage > 0 and route[1] < 0):
		return false
	var times = run.get("district_times", [])
	return times is Array and times.all(func(seconds): return (seconds is int or seconds is float) and is_finite(float(seconds)))

func init_route_discovery() -> Error:
	var discovery := route_discovery()
	if discovery.is_empty():
		return ERR_INVALID_DATA
	if meta.has("route_discovery"):
		return OK
	return _write_route_discovery(discovery)

## Called only by the new normal campaign at actual entry or settlement.
## No reward or checklist side effect; repeated calls are idempotent.
func record_route_discovery(district: int, delivered: bool, guided_complete := false) -> Error:
	if district < 0 or district >= RoutePolicy.DISTRICT_COUNT or (guided_complete and (district != 3 or not delivered)):
		return ERR_INVALID_PARAMETER
	var discovery := route_discovery()
	if discovery.is_empty():
		return ERR_INVALID_DATA
	if guided_complete and discovery.legacy_open:
		return ERR_INVALID_PARAMETER
	var before := discovery.duplicate(true)
	_add_route_id(discovery.visited_ids, district)
	if delivered:
		_add_route_id(discovery.delivered_ids, district)
	if guided_complete:
		discovery.intro_completed = true
	discovery.visited_ids.sort()
	discovery.delivered_ids.sort()
	if meta.has("route_discovery") and discovery == before:
		return OK
	return _write_route_discovery(discovery)

func _write_route_discovery(discovery: Dictionary) -> Error:
	if not RoutePolicy.valid_discovery(discovery):
		return ERR_INVALID_DATA
	var backup := meta.duplicate(true)
	meta.route_discovery = discovery
	var error := _write_meta()
	if error != OK:
		meta = backup
	return error

func _write_meta() -> Error:
	var path := _slot_path(current_slot)
	var temporary := "%s.%d.tmp" % [path, OS.get_process_id()]
	var f := FileAccess.open(temporary, FileAccess.WRITE)
	if not f:
		return FileAccess.get_open_error()
	f.store_string(JSON.stringify(meta, " "))
	var error := f.get_error()
	f.close()
	if error != OK:
		return error
	return DirAccess.rename_absolute(temporary, path)

func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.load(SET_PATH)   # keep the language line Lang wrote
	for k in settings:
		cfg.set_value("settings", k, settings[k])
	cfg.save(SET_PATH)

## Each finished ending, notebook page, workshop level and achievement counts once.
func slot_progress(profile: Dictionary, pages: Array, workshop: Array) -> Dictionary:
	var journal = profile.get("route_journal", {})
	var story = profile.get("story", [])
	var achievements = profile.get("ach", {})
	var levels = profile.get("lv", {})
	var endings := 0
	if journal is Dictionary:
		for key in ENDING_KEYS:
			var entry = journal.get(key, {})
			if entry is Dictionary:
				var cards = entry.get("cards", [])
				endings += int(cards is Array and not cards.is_empty())
	var notebook := pages.filter(func(page): return story is Array and story.has(page.id)).size()
	var awarded := ACH.filter(func(achievement): return achievements is Dictionary and achievements.has(achievement.id)).size()
	var bought := Vector2i.ZERO
	for upgrade in workshop:
		var maximum := int(upgrade.max)
		var level = levels.get(upgrade.id, 0) if levels is Dictionary else 0
		if level is int or level is float:
			bought.x += clampi(int(level), 0, maximum)
		bought.y += maximum
	var goal := ENDING_KEYS.size() + pages.size() + bought.y + ACH.size()
	var completed := endings + notebook + bought.x + awarded
	var percent := 100 if completed == goal else clampi(roundi(100.0 * completed / goal), int(completed > 0), 99)
	return {percent = percent, endings = Vector2i(endings, ENDING_KEYS.size()),
		pages = Vector2i(notebook, pages.size()), workshop = bought, achievements = Vector2i(awarded, ACH.size())}

## ml(id) on the web: the workshop level of an upgrade (0 when not bought)
func ml(id: String) -> int:
	return int(meta.lv.get(id, 0))

## the weapons ('w') or throwables ('s') the workshop has unlocked (pool() on the web)
func pool(kind: String) -> Array:
	var gear := preload("res://scripts/workshop_gear.gd").GEAR
	var extra := gear.keys().filter(func(id): return gear[id].has("cd") == (kind == "s") and ml(id) > 0)
	if kind == "w":
		return ["stick"] + ["tray", "keys", "broom", "pan", "umbrella", "kettle", "fanous"].filter(func(w): return ml(w) > 0) + extra
	return ["slipper"] + ["cracker", "ball", "qulla"].filter(func(s): return ml(s) > 0) + extra

func buy(def: Dictionary) -> bool:
	var lv := ml(def.id)
	if lv >= def.max or meta.noor < def.cost[lv]:
		return false
	meta.noor -= def.cost[lv]
	meta.lv[def.id] = lv + 1
	save_meta()
	return true

# ---------------------------------------------------------------- achievements (Godot only)
## Kept in meta.ach {id: date}. The ids are stable so they can map to Steam achievements later (GodotSteam).
## main.gd checks them after deliveries, at the end of a run, on coins, pages and workshop buys.
const ACH := [
	{id = "first_delivery", n = ["First delivery", "أول توصيلة"], d = ["Deliver a package.", "وصّل أوردر."]},
	{id = "night_one", n = ["Night shift", "وردية الليل"], d = ["Finish a whole night: all three deliveries.", "خلّص ليلة كاملة: التلات توصيلات."]},
	{id = "boss", n = ["Al-Mansi down", "المنسي وقع"], d = ["Beat the Great Afreet.", "اغلب العفريت الكبير."]},
	{id = "night3", n = ["Third night", "تالت ليلة"], d = ["Reach night 3.", "وصّل لليلة التالتة."]},
	{id = "fast", n = ["Express delivery", "توصيل إكسبريس"], d = ["Deliver a district in under 60 seconds.", "وصّل حي في أقل من 60 ثانية."]},
	{id = "rich", n = ["Big bareeza", "بريزة كبيرة"], d = ["Carry 100 gineih at once.", "شيل 100 جنيه مرة واحدة."]},
	{id = "afareet100", n = ["Afreet hunter", "صياد عفاريت"], d = ["Beat 100 afareet in total.", "اغلب 100 عفريت في المجموع."]},
	{id = "afareet500", n = ["Legend of the roofs", "أسطورة السطوح"], d = ["Beat 500 afareet in total.", "اغلب 500 عفريت في المجموع."]},
	{id = "elites10", n = ["Mo'allem breaker", "كسّار المعلّمين"], d = ["Beat 10 elite afareet in total.", "اغلب 10 معلّمين في المجموع."]},
	{id = "boops10", n = ["Good boy", "كلب شاطر"], d = ["Boop 10 roof dogs in total.", "دلّع 10 كلاب سطوح في المجموع."]},
	{id = "rooms40", n = ["Know every roof", "عارف كل سطح"], d = ["Explore 40 rooms in one run.", "اكتشف 40 أوضة في جولة واحدة."]},
	{id = "secret", n = ["Secret keeper", "شايل السر"], d = ["Find a secret room.", "لاقي أوضة سرّية."]},
	{id = "chests25", n = ["Treasure hunter", "صياد الكنوز"], d = ["Open 25 chests in total.", "افتح 25 صندوق في المجموع."]},
	{id = "daily", n = ["Same city, everyone", "نفس المدينة للكل"], d = ["Play the daily city.", "العب مدينة النهارده."]},
	{id = "notebook", n = ["Teta's whole notebook", "كشكول تيتا كله"], d = ["Unlock all 12 notebook pages.", "افتح الـ12 صفحة في الكشكول."]},
	{id = "watchman", n = ["Lights out, Ghaffir", "تصبح على خير يا غفير"], d = ["Beat El-Ghaffir, the watchman who guards the door.", "اغلب الغفير اللي واقف على الباب."]},
	{id = "sparks20", n = ["Fuse box", "علبة الكهربا"], d = ["Beat 20 spark afareet in total.", "اغلب 20 عفريت كهربا في المجموع."]},
	{id = "laundry15", n = ["Laundry day", "يوم الغسيل"], d = ["Beat 15 laundry wraiths in total.", "اغلب 15 عفريت غسيل في المجموع."]},
	{id = "dish10", n = ["Bad reception", "الإرسال ضعيف"], d = ["Beat 10 satellite dish afareet in total.", "اغلب 10 عفاريت دش في المجموع."]},
	{id = "hattrick", n = ["Hat-trick", "هاتريك"], d = ["See Egypt score 3 goals in one district on a match night.", "شوف مصر بتجيب 3 جوان في حتة واحدة في ليلة ماتش."]},
	{id = "photo", n = ["Rooftop photographer", "مصوّر السطوح"], d = ["Take a photo in photo mode (pause, then Photo mode).", "صوّر صورة في وضع التصوير (استراحة، وبعدين وضع التصوير)."]},
	{id = "golazo", n = ["Golazo", "جون عالمي"], d = ["Hit 3 afareet with one kick of the football.", "اضرب 3 عفاريت بشوطة واحدة بالكورة."]},
	{id = "nadaha", n = ["Never answer", "ماتردّش"], d = ["Beat En-Nadaha, who waits in Giza on the second night.", "اغلب النداهة اللي مستنية في الجيزة في الليلة التانية."]},
	{id = "kettle30", n = ["Boiling point", "درجة الغليان"], d = ["Beat 30 afareet while they burn from the brass kettle.", "اغلب 30 عفريت وهما بيولّعوا من البرّاد النحاس."]},
	{id = "twist", n = ["Whatever the city throws", "مهما المدينة رمت"], d = ["Finish a whole daily city night, twist and all.", "خلّص ليلة كاملة في مدينة النهارده، بالمفاجأة بتاعتها."]},
	{id = "bogeyman", n = ["Not scared any more", "مابقتش أخاف"], d = ["Beat Abu Rigl Maslukha 5 times in total.", "اغلب أبو رجل مسلوخة 5 مرات في المجموع."]},
	{id = "iftar", n = ["Ramadan kareem", "رمضان كريم"], d = ["Hear the iftar cannon three times in one district.", "اسمع مدفع الإفطار تلات مرات في حتة واحدة."]},
	{id = "sides5", n = ["Extra mile", "مشوار زيادة"], d = ["Deliver 5 of Mona's side orders.", "وصّل 5 أوردرات جانبية لمنى."]},
	{id = "coop10", n = ["Coop cleaner", "نضّفت الغية"], d = ["Break 10 haunted pigeon towers in total.", "اكسر 10 أبراج حمام ملبوسة في المجموع."]},
	{id = "storm", n = ["Wet to the bone", "مبلول لحد العضم"], d = ["Stay out through 5 lightning strikes in one rainy district.", "فضّل برّه لحد خامس برق في حتة مطرة واحدة."]},
	{id = "teta3", n = ["Teta would be proud", "تيتا هتبقى فخورة بيك"], d = ["Finish a night with three or more of Teta's challenges on.", "خلّص ليلة وإنت مشغّل تلات تحديات من تحديات تيتا أو أكتر."]},
	{id = "tags12", n = ["Rooftop artist", "فنان السطوح"], d = ["Spray 12 tags on blank rooftop walls by dashing through them.", "ارسم 12 جرافيتي على حيطان السطوح الفاضية وإنت بتزق فيها."]},
	{id = "unhexed", n = ["Hex breaker", "فكّاك الأعمال"], d = ["Open a hexed parcel and lift its curse.", "افتح طرد معمول له عمل وفكّ العمل."]},
	{id = "zaghrouta", n = ["Balcony cheers", "زغروطة البلكونة"], d = ["Defeat 10 afareet in one unbroken streak.", "اغلب 10 عفاريت ورا بعض من غير ما السلسلة تتقطع."]},
	{id = "express5", n = ["Before the shutter", "قبل الرولّا ما تنزل"], d = ["Open 5 express chests before their shutters come down.", "افتح 5 صناديق إكسبريس قبل ما الرولّا تنزل."]},
	{id = "cats10", n = ["Friend of the roof cats", "صاحب قطط السطوح"], d = ["Pet 10 rooftop cats.", "دلّع 10 قطط على السطوح."]},
	{id = "arena3", n = ["Rooftop champion", "بطل السطوح"], d = ["Clear 3 rooftop arenas.", "خلّص 3 حلبات سطح."]},
	{id = "gasboom", n = ["Butagaz!", "بوتاجاز!"], d = ["Defeat 3 afareet with one gas cylinder blast.", "اغلب 3 عفاريت بفرقعة أنبوبة واحدة."]},
	{id = "tuktuk5", n = ["Traffic police", "مرور السطوح"], d = ["Defeat 5 phantom tuk-tuks.", "اغلب 5 توكتوكات عفاريت."]},
	{id = "beyond", n = ["Beyond Cairo", "برّه القاهرة"], d = ["Deliver in Maadi, Helwan and El-Shobak El-Gharbi.", "وصّل في المعادي وحلوان والشوبك الغربي."]},
	{id = "local", n = ["Local knowledge", "ابن البلد"], d = ["Stand over a blowing Helwan vent, heal in a Maadi pool and land on an El-Shobak haystack.", "اقف فوق فتحة البخار في حلوان وهي بتنفّس، ورجّع صحتك في حمام سباحة في المعادي، وانزل على كومة قش في الشوبك."]},
	{id = "workshop10", n = ["Teta's apprentice", "صبي تيتا"], d = ["Buy 10 workshop levels.", "اشتري 10 مستويات في الورشة."]},
]

func has_ach(id: String) -> bool:
	return meta.get("ach", {}).has(id)

## award an achievement; true when it's new
func award(id: String) -> bool:
	if has_ach(id):
		return false
	if not meta.has("ach") or not meta.ach is Dictionary:
		meta.ach = {}
	var t := Time.get_date_dict_from_system()
	meta.ach[id] = "%04d-%02d-%02d" % [t.year, t.month, t.day]
	save_meta()
	return true

## totals over every logged run plus `extra` (the run that's still going)
func total(field: String, extra := 0) -> int:
	var n := extra
	for r in meta.get("log", []):
		n += int(r.get(field, 0))
	return n

## the run that can be continued (main._suspend writes it at the start of each district)
func save_run(d: Dictionary) -> void:
	meta.suspend = JSON.parse_string(JSON.stringify(d))   # a plain copy, so later changes to the run don't leak in
	save_meta()

func clear_run() -> void:
	if meta.has("suspend"):
		meta.erase("suspend")
		save_meta()

## JSON gives every number back as a float; this turns whole numbers back into ints (route indexes, coins, hp)
static func ints(v):
	if v is float and v == floorf(v) and absf(v) < 1e15:
		return int(v)
	if v is Array:
		return v.map(func(x): return ints(x))
	if v is Dictionary:
		var o := {}
		for k in v:
			o[k] = ints(v[k])
		return o
	return v

func log_run(row: Dictionary) -> void:
	if not meta.has("log"):
		meta.log = []
	meta.log.append(row)
	if meta.log.size() > 300:
		meta.log = meta.log.slice(meta.log.size() - 300)
	save_meta()

## the run log as CSV (exportCSV on the web), saved next to the save file; returns the path
func export_csv() -> String:
	var cols := ["date", "seed", "daily", "night", "route", "delivered", "kills", "banked", "coins", "score", "heat", "sides", "time", "rooms", "chests", "secrets", "elites", "result", "diedIn", "route_policy_version", "night_length"]
	var lines := [",".join(cols)]
	for r in meta.get("log", []):
		var vals := []
		for c in cols:
			var v := str(r.get(c, ""))
			if v.contains(",") or v.contains("\"") or v.contains("\n"):
				v = "\"" + v.replace("\"", "\"\"") + "\""
			vals.append(v)
		lines.append(",".join(vals))
	var p := "user://sotouhy-runs.csv" if current_slot == 0 else "user://sotouhy-runs-slot-%d.csv" % (current_slot + 1)
	var f := FileAccess.open(p, FileAccess.WRITE)
	if f:
		f.store_string("\n".join(lines) + "\n")
	return ProjectSettings.globalize_path(p)

## setting helpers used all over the game
func shake_mul() -> float:
	return settings.shake / 100.0

func speed_mul() -> float:
	return settings.speed / 100.0
