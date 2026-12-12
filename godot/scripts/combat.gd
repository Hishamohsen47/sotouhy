extends Node2D
## Combat: weapons and combos, the charged heavy attack, the down-slam, throwables, the three Noor skills,
## every enemy (smoke afreet, possessed lantern, shisha afreet, tank ghoul, wild kite, elites) and the
## Great Afreet boss. A port of onAttack, updAttack, damageEnemy, killEnemy, comboHit, hurt, updEnemies,
## updBoss, updProj, breakCrate, updItems and the dog/tea parts of step() in game/index.html (web 0.6.0).
##
## Numbers are the web's (damage, timings, speeds), read from data/weapons.json, seconds.json and skills.json.
## Randomness here is cosmetic or happens after level generation (the web uses Math.random there too),
## so randf() is fine in this file. Never use it in scripts/maze.gd.

signal died(cause: String)
signal secret_found   # the first cracked wall broken in a district (run.secrets on the web)

const CHARGE := 0.42
const TS := 30
const THROW_WIND := 0.10
const THROW_RECOVERY := 0.23

var WEAPONS: Dictionary = {}
const WorkshopGear = preload("res://scripts/workshop_gear.gd")
const RoamingAfareet = preload("res://scripts/roaming_afareet.gd")
const DistrictAfareet = preload("res://scripts/district_afareet.gd")
var SECONDS: Dictionary = {}
var SKILLS: Dictionary = {}
var SHOUTS: Array = []

var main: Node            # scenes/main.gd: shake, hitstop, slowmo, say()
var room: Node2D
var nour: Node2D
var lv: Dictionary = {}
var parts: Array = []     # particles (cosmetic)
var floaters: Array = []  # floating numbers and words; drawn by the HUD so text stays sharp
var boss = null
var loop := 0
var kills := 0
var elites := 0     # run stats for the score (run.elites, run.offroof, run.boops, run.boss on the web)
var offroof := 0
var boops := 0
var boss_kills := 0
var mid_kills := 0   # El-Ghaffir beaten this run (Godot only)
var nadaha_kills := 0   # En-Nadaha beaten this run (Godot only)
var kinds := {}      # afareet beaten this run by type, and the ones seen (for the afareet guide; Godot only)
var seen := {}
var burn_kills := 0  # beaten while burning (the kettle)
var streak := 0      # Godot round 23: kills chained within STREAK_T seconds of each other (a hit breaks it)
var streak_t := 0.0
var best_streak := 0
const STREAK_T := 3.0
var freeze := 0.0    # a goal on match night: the afareet stop to look (Godot only)
var goals := 0       # goals seen in this district
var fireworks: Array = []   # bursts still to come: {t, x, y, col}
var thunders := 0    # lightning strikes seen this district (rain night)
var iftars := 0      # iftar cannon booms heard this district (Ramadan night)
var rule := ""       # the daily city's twist (main.DAILY_RULES); "glass" doubles damage both ways
var heat: Array = [] # Teta's challenges this run (main.HEAT): tough, hitters, rush... (Godot only)

var _front: Node2D
var sheets := {}
const SHEET := {smoke = [18, 26], lantern = [14, 20], ghoul = [26, 30], boss = [44, 56], shisha = [18, 28]}
var tex_icons: Texture2D = preload("res://sprites/icons.png")
var tex_icons2: Texture2D = load("res://sprites/icons_godot.png") if ResourceLoader.exists("res://sprites/icons_godot.png") else null   # Godot-only icons

func _init() -> void:
	WEAPONS = _json("res://data/weapons.json")
	WEAPONS.kettle = {name = "Brass kettle", ar = "برّاد نحاس", dmg = [15, 15, 24], combo = 3, reach = 52, h = 40, wind = 0.08, act = 0.1, rec = 0.22, kb = 240, col = "#d0a040", burn = true}   # Godot only
	SECONDS = _json("res://data/seconds.json")
	WEAPONS.fanous = {name = "Teta's fanous", ar = "فانوس تيتا", dmg = [12, 12, 22], combo = 3, reach = 54, h = 40, wind = 0.06, act = 0.1, rec = 0.2, kb = 220, col = "#ffb347", stun = true, light = true}   # Godot only
	SECONDS.qulla = {name = "Clay water pot", ar = "قلّة", cd = 3.2, dmg = 14}   # Godot only: splashes, slows the afareet, puts out fire
	SECONDS.ball = {name = "Football", ar = "كورة", cd = 2.8, dmg = 18}   # Godot only
	for id in WorkshopGear.GEAR:
		var gear: Dictionary = WorkshopGear.GEAR[id]
		if gear.has("cd"):
			SECONDS[id] = gear
		else:
			WEAPONS[id] = gear
	SKILLS = _json("res://data/skills.json")
	SKILLS.flock = {name = "Teta's flock", ar = "حمام تيتا", cost = 45, cd = 1.0, dmg = 16, d = "Teta's pigeons sweep across the roof in front of you, hitting every afreet in their way.", dA = "حمام تيتا بيكنس السطح اللي قدامك، وبيضرب كل عفريت في سكته."}   # Godot only
	SHOUTS = _json("res://data/shouts.json")
	for k in SHEET:
		sheets[k] = load("res://sprites/%s.png" % k)
	_front = Node2D.new()
	_front.z_index = 5
	add_child(_front)
	_front.draw.connect(_draw_front)

func _json(p: String):
	return JSON.parse_string(FileAccess.get_file_as_string(p))

func setup(m: Node, r: Node2D, n: Node2D) -> void:
	main = m; room = r; nour = n
	nour.combat = self

func reset(level: Dictionary, night: int) -> void:
	lv = level
	loop = night
	lv.proj = []
	lv.fx = []
	lv.orbs = []
	lv.items = []
	boss = null
	parts.clear()
	floaters.clear()
	streak = 0; streak_t = 0.0
	pigeon.on = false; pigeon.tgt = null
	for e in lv.enemies:
		_tough(e)

## "Tough afareet" (one of Teta's challenges): half as much life again
func _tough(e: Dictionary) -> void:
	if heat.has("tough"):
		e.hp = float(e.hp) * 1.5; e.max = float(e.max) * 1.5

## Lang.t through the tree, so this file also compiles in the headless tests (no autoloads there)
func T(en: String, ar: String) -> String:
	var l: Node = get_node_or_null("/root/Lang") if is_inside_tree() else null
	return l.t(en, ar) if l else en

## the "Reduced flashing" setting (SET.flash on the web); off in the headless tests
func soft_flash() -> bool:
	var sv: Node = get_node_or_null("/root/Save") if is_inside_tree() else null
	return sv != null and sv.settings.get("flash", false)

## the workshop level of an upgrade (Save.ml), 0 in the headless tests where there are no autoloads
func ml(id: String) -> int:
	var sv: Node = get_node_or_null("/root/Save") if is_inside_tree() else null
	return sv.ml(id) if sv else 0

## damage multiplier from the workshop ("Tahtib training") and the kiosk ("Tahtib master")
func mul() -> float:
	return (1 + 0.15 * ml("grip")) * (1 + 0.25 * nour.perks.dmg) * (2.0 if rule == "glass" else 1.0)

func pool(kind: String) -> Array:
	var sv: Node = get_node_or_null("/root/Save") if is_inside_tree() else null
	if sv:
		return sv.pool(kind)
	return WEAPONS.keys() if kind == "w" else SECONDS.keys()

func weapon_ids() -> Array:
	return WEAPONS.keys() + SECONDS.keys()

func weapon_spec(id: String) -> Dictionary:
	return WEAPONS.get(id, SECONDS.get(id, {}))

func weapon_pool() -> Array:
	return pool("w") + pool("s")

## a sound through the Audio autoload (silent in the headless tests)
func sfx(name: String, vol := 1.0) -> void:
	var au: Node = get_node_or_null("/root/Audio") if is_inside_tree() else null
	if au:
		au.sfx(name, vol)

func R(a: float, b: float) -> float:
	return randf_range(a, b)

func _ov(a, b) -> bool:
	if b is Object:   # Sotouhy himself: his box is x, y, W, H
		b = {x = b.x, y = b.y, w = b.W, h = b.H}
	return a.x < b.x + b.w and a.x + a.w > b.x and a.y < b.y + b.h and a.y + a.h > b.y

func _has(arr: Array, o) -> bool:
	for x in arr:
		if is_same(x, o):
			return true
	return false

func shake(v: float) -> void:
	if main:
		main.shake = maxf(main.shake, v)

func hitstop(v: float) -> void:
	if main:
		main.hitstop = v

func rumble(a: float, b: float, ms: int) -> void:
	nour._rumble(a, b, ms)

func say(en: String, ar: String, secs := 3.0) -> void:
	if main:
		main.hud.say(en, ar, secs)

func float_text(x: float, y: float, txt: String, col: String, big := false, t := 1.0) -> void:
	floaters.append({x = x, y = y, txt = txt, col = Color(col), t = t, big = big})

func puff(x: float, y: float, n: int, col, spd := 80.0, grav := 200.0, size := 3.0, life := 0.5) -> void:
	var c: Color = col if col is Color else Color(col)
	for i in n:
		parts.append({x = x, y = y, vx = R(-spd, spd), vy = R(-spd, spd * 0.3), g = grav, life = R(life * 0.6, life), max = life, col = c, s = R(size * 0.6, size)})

## hit sparks (Godot only): bright streaks that fly out the way the hit goes, plus a quick white pop
func sparks(x: float, y: float, dir: float, n: int, col: Color) -> void:
	for i in n:
		var a := (0.0 if dir >= 0 else PI) + R(-0.9, 0.9)
		var spd := R(220, 420)
		parts.append({x = x, y = y, vx = cos(a) * spd, vy = sin(a) * spd - 60, g = 500.0, life = R(0.12, 0.24), max = 0.24, col = col, s = R(1.5, 2.5), streak = true})
	lv.fx.append({kind = "pop", x = x, y = y, r = 4.0, max = 16.0, t = 0.0, col = Color(1, 1, 1, 0.9)})

## dust where Sotouhy lands (Godot only): two little clouds rolling out to the sides
func land_dust(x: float, y: float, hard: bool) -> void:
	var col := Color(0.86, 0.78, 0.67, 0.8)
	for side in [-1.0, 1.0]:
		for i in (5 if hard else 3):
			parts.append({x = x + side * R(2, 8), y = y - R(0, 3), vx = side * R(40, 110 if hard else 70), vy = R(-50, -10), g = 60.0, life = R(0.25, 0.45), max = 0.45, col = col, s = R(2.5, 4.5 if hard else 3.5)})

# ---------------------------------------------------------------- buttons

## onAttack: tap to swing (taps queue the combo), hold to charge a heavy, down + attack in the air to slam
func on_attack(slot := 0) -> void:
	var P := nour
	var weapon: String = P.weapon_at(slot)
	if weapon.is_empty():
		return
	if SECONDS.has(weapon):
		if P.weapon_slot_cd(slot) > 0.0:
			return
		P.chg = -1.0
		if P.atk == null:
			start_swing(0, slot)
		elif not P.atk.get("heavy", false):
			P.atk.queue = true
			P.atk.next_slot = slot
		return
	if P.dash_t > 0:
		if P.atk == null:   # a dash strike (Godot only): attack during a dash ends it with a strong swing
			P.dash_t = 0.0
			P.vx = P.face * 300.0
			start_swing(0, slot)
			P.atk.dash = true
		return
	if not P.ground and P.inp.down and not P.slam:
		P.slam = true
		P.vy = maxf(P.vy, 760); P.vx *= 0.3; P.atk = null; P.chg = -1; P.wall_t = 0; P.sliding = false
		sfx("dash")
		rumble(0.2, 0.3, 80)
		return
	P.charge_slot = slot
	P.chg = -1 if weapon == "motaaded" else 0
	if P.atk == null:
		start_swing(0, slot)
	elif not P.atk.get("heavy", false):
		P.atk.queue = true
		P.atk.next_slot = slot

func cur_w(a) -> Dictionary:
	var W := weapon_spec(a.get("weapon", nour.weapon) if a else nour.held_weapon())
	if a and a.get("heavy", false):
		var h := W.duplicate()
		h.reach = W.reach * 1.4; h.h = W.h * 1.3; h.wind = 0.08; h.act = 0.14; h.rec = 0.32; h.kb = W.kb * 2.2; h.combo = 1
		h.dmg = [W.dmg.max() * 2]
		return h
	return W

func start_heavy(slot := 0) -> void:
	if not WEAPONS.has(nour.weapon_at(slot)):
		return
	sfx("swing", 1.3)
	_begin_swing(0, slot)
	nour.atk.heavy = true
	rumble(0.3, 0.5, 120)

func start_swing(i: int, slot := 0) -> void:
	var id: String = nour.weapon_at(slot)
	if id.is_empty() or (SECONDS.has(id) and nour.weapon_slot_cd(slot) > 0.0):
		return
	if not SECONDS.has(id):
		sfx("swing", 1.12 if id in ["saforya", "seif"] else 0.78 if id in ["matwa", "kazlak"] else 1.0)
	_begin_swing(i, slot)

func _begin_swing(i: int, slot: int) -> void:
	nour.weapon_slot = slot
	nour.atk = {i = i, t = 0.0, ph = "wind", hit = [], queue = false, slot = slot,
		weapon = nour.weapon_at(slot), mark = nour.mark_at(slot)}

func on_secondary() -> void:
	var P := nour
	if not SECONDS.has(P.sec) or P.sec_cd > 0:
		return
	P.sec_cd = _launch_throw(P.sec)

func _launch_throw(id: String) -> float:
	var P := nour
	var cooldown: float = SECONDS[id].cd * P.perks.cdMul
	sfx("throw")
	if WorkshopGear.GEAR.has(id):
		var angles := [-195.0, -290.0, -385.0] if id == "pepsi" else ([-100.0] if id == "thread_spool" else [-325.0])
		for rise: float in angles:
			lv.proj.append({kind = "workshop_throw", id = id, x = P.x + 10 + P.face * 12, y = P.y + 10,
				vx = P.face * (560.0 if id == "thread_spool" else (310.0 if id == "bricks" else 380.0)), vy = rise, t = 0.0})
	elif id == "slipper":
		lv.proj.append({kind = "slip", x = P.x + 10 + P.face * 12, y = P.y + 14, vx = P.face * 560.0, vy = 0.0, t = 0.0, ret = false, hit = [], spin = 0.0})
	elif id == "ball":   # the football (Godot only): bounces off floors and walls, can hit several afareet
		lv.proj.append({kind = "ball", x = P.x + 10 + P.face * 10, y = P.y + 22, vx = P.face * 430 + P.vx * 0.3, vy = -170.0, t = 0.0, hit = [], hitn = 0, bounces = 0, spin = 0.0})
		if lv.get("event", "") == "match":   # match night: everyone's in the mood, so it's ready twice as fast
			cooldown *= 0.5
	elif id == "qulla":   # the clay water pot (Godot only): an arc, then a splash that slows the afareet for 3 s
		lv.proj.append({kind = "qulla", x = P.x + 10 + P.face * 8, y = P.y + 8, vx = P.face * 300 + P.vx * 0.3, vy = -380.0, t = 0.0, spin = 0.0})
	else:
		lv.proj.append({kind = "crack", x = P.x + 10, y = P.y + 8, vx = P.face * 320 + P.vx * 0.3, vy = -400.0, t = 0.0})
	return cooldown

func on_skill(slot := 0) -> void:
	var P := nour
	var skill: String = P.skill_alt if slot == 1 else P.skill
	var cooldown: float = P.skill_alt_cd if slot == 1 else P.skill_cd
	if skill.is_empty() or cooldown > 0:
		return
	var S: Dictionary = SKILLS[skill]
	if P.mana < S.cost:
		P.mana_flash = 1
		float_text(P.x + 10, P.y - 22, T("Not enough mana", "المانا مش مكفّية"), "#8fb4ff")
		return
	P.mana -= S.cost
	if slot == 1:
		P.skill_alt_cd = S.cd
	else:
		P.skill_cd = S.cd
	var cx: float = P.x + 10
	var cy: float = P.y + 16
	if skill == "nova":
		lv.fx.append({kind = "ring", x = cx, y = cy, r = 10.0, max = 160.0, t = 0.0, col = Color("bfe9ff")})
		shake(9); hitstop(0.05); rumble(0.6, 0.8, 220)
		sfx("boom")
		puff(cx, cy, 26, "#bfe9ff", 260, 0, 4, 0.6)
		for e in lv.enemies:
			if e.dead:
				continue
			var d := Vector2(e.x + e.w / 2.0 - cx, e.y + e.h / 2.0 - cy).length()
			if d < 160:
				damage_enemy(e, S.dmg * mul(), signf(e.x + e.w / 2.0 - cx if e.x + e.w / 2.0 != cx else 1.0) * 380, true, "")
		_hit_animals_in_radius(Vector2(cx, cy), 160.0, S.dmg * mul())
		for p in lv.proj:
			if (p.kind == "fire" or p.kind == "ring") and Vector2(p.x - cx, p.y - cy).length() < 170:
				p.dead = true
				puff(p.x, p.y, 8, "#bfe9ff", 100, 0, 3, 0.4)
	elif skill == "bolts":
		for k in 3:
			lv.proj.append({kind = "bolt", x = cx, y = cy - 6, vx = P.face * R(160, 260), vy = -260.0 + k * 130, t = k * -0.06})
		rumble(0.2, 0.5, 120)
	elif skill == "flock":   # a wave of pigeons from behind you, across the roof ahead
		sfx("flap", 1.2)
		rumble(0.3, 0.4, 200)
		for k in 9:
			lv.proj.append({kind = "flock", x = cx - P.face * (80 + R(0, 60)), y = cy - 50 + k * 13 + R(-5, 5), vx = P.face * R(520, 640), vy = 0.0,
				t = -k * 0.05, ph = R(0, TAU), hit = []})
	elif skill == "ward":
		P.ward = 4.0
		lv.fx.append({kind = "ring", x = cx, y = cy, r = 6.0, max = 60.0, t = 0.0, col = Color(0.29, 0.66, 1.0)})
		rumble(0.2, 0.3, 120)

# ---------------------------------------------------------------- the tick (called from nour.step)

var _dust_t := 0.0

func update(dt: float) -> void:
	freeze = maxf(0.0, freeze - dt)
	_feet_fx(dt)
	if streak_t > 0:
		streak_t -= dt
		if streak_t <= 0:
			streak = 0
	_upd_attack(dt)
	_upd_gas(dt)
	_upd_props(dt)
	_upd_enemies(dt * (1.2 if heat.has("rush") else 1.0))   # "Rush hour": the afareet move 20% faster
	_upd_proj(dt)
	_upd_items()
	_upd_birds(dt)
	_upd_pigeon(dt)
	_upd_parts(dt)
	_front.queue_redraw()
	queue_redraw()

## pigeons: flocks that fly at you across open roofs (hurt unless you roll through them, then they scatter),
## and the ones sitting on stair huts that take off when you run past (L.birds and updPerch on the web)
## Teta's pigeon (Godot-only perk): flies by Sotouhy's shoulder and every 1.6 s pecks the nearest afreet within reach
var pigeon := {x = 0.0, y = 0.0, cd = 1.0, tgt = null, t = 0.0, on = false}

func _upd_pigeon(dt: float) -> void:
	var P := nour
	if not P.perks.get("pigeon", false):
		pigeon.on = false
		return
	if not pigeon.on:
		pigeon.on = true; pigeon.x = P.x - 20; pigeon.y = P.y - 30
	pigeon.t += dt
	pigeon.cd -= dt
	var home := Vector2(P.x + 10 - P.face * 22, P.y - 18 + sin(pigeon.t * 3) * 4)
	var tg = pigeon.tgt
	if tg != null and (tg.dead or pigeon.cd < -1.2):
		tg = null
	if tg == null and pigeon.cd <= 0:
		var bd := 230.0
		for e in lv.enemies:
			if e.dead or e.type == "boss" and e.state == "dive":
				continue
			var d := Vector2(e.x + e.w / 2.0 - P.x - 10, e.y + e.h / 2.0 - P.y - 17).length()
			if d < bd:
				bd = d; tg = e
	pigeon.tgt = tg
	var aim := home if tg == null else Vector2(tg.x + tg.w / 2.0, tg.y + 6)
	var to := aim - Vector2(pigeon.x, pigeon.y)
	var sp := 9.0 if tg != null else 6.0
	pigeon.x += to.x * minf(1.0, dt * sp); pigeon.y += to.y * minf(1.0, dt * sp)
	if tg != null and to.length() < 14:
		# a light peck: no hit-stop, shake or knockback (those are for Sotouhy's own hits)
		var dm := 6 * mul()
		tg.hp -= dm; tg.flash = 0.08
		float_text(tg.x + tg.w / 2.0, tg.y - 6, str(roundi(dm)), "#c8cad8", false, 0.7)
		if tg.hp <= 0:
			kill_enemy(tg, true)
		pigeon.tgt = null; pigeon.cd = 1.6
		puff(pigeon.x, pigeon.y, 5, "#c8cad8", 80, 100, 2, 0.3)

func _draw_pigeon(t: float) -> void:
	if not pigeon.on:
		return
	var d := -1.0 if (pigeon.tgt != null and pigeon.tgt.x < pigeon.x) or (pigeon.tgt == null and nour.face > 0) else 1.0
	var o := Vector2(pigeon.x, pigeon.y)
	var fl := sin(t * 22)
	draw_colored_polygon(Room2.ell_pts(o, 7, 4), Color("a4a6b6"))
	draw_circle(o + Vector2(6 * d, -3), 3, Color("a4a6b6"))
	draw_rect(Rect2(o.x + (8.5 if d > 0 else -11.5), o.y - 3.5, 3, 1.5), Color("e8a33a"))
	draw_rect(Rect2(o.x + (6 if d > 0 else -7), o.y - 4, 1, 1), Color("1a1020"))
	var wing_tip := o + Vector2(-8 * d, -1 - fl * 9)
	draw_line(o + Vector2(2 * d, -1), wing_tip, Color("7c7e8e"), 3.0)
	draw_rect(Rect2(o.x - 2, o.y - 1, 4, 2), Color("78b8a0"))   # the green neck sheen of Teta's birds

func _animal_box(animal: Dictionary, bird: bool) -> Dictionary:
	if not bird:
		return animal
	return {x = animal.x - 9, y = animal.y - 8, w = animal.get("w", 18), h = animal.get("h", 14)}

const WILDLIFE_GROUPS := ["dogs", "birds", "perch"]

func _damage_animal(animal: Dictionary, group: String, damage: float) -> void:
	var bird := group != "dogs"
	animal.hp = maxf(0.0, animal.get("hp", 14.0 if bird else 28.0) - damage)
	float_text(animal.x, animal.y - 10, str(roundi(damage)), "#f3d59a")
	puff(animal.x, animal.y, 4, "#cbd2d8", 65, 90, 2, 0.3)
	if is_zero_approx(animal.hp):
		animal.defeated = true
		var ground_y: float = _ground_top(animal.x, animal.y, animal.y + 340.0)
		var reward_y: float = ground_y - 16.0 if is_finite(ground_y) and ground_y <= animal.y + 340.0 else animal.y
		for coin_index in (1 if bird else 2):
			lv.coins.append({x = animal.x + coin_index * 13, y = reward_y, taken = false})
		if not bird:
			lv.orbs.append({x = animal.x, y = animal.y, vx = 0.0, vy = -150.0, t = 0.0, mana = 0})
	elif group == "birds":
		animal.scat = 0.85
	elif not bird:
		animal.stun = 0.65

func _animal_hit(box: Dictionary, target: Dictionary, radius: float) -> bool:
	if radius == 0.0:
		return _ov(box, target)
	return Vector2(box.x, box.y).distance_squared_to(Vector2(target.x + target.w * 0.5, target.y + target.h * 0.5)) < radius * radius

func _hit_animals_in_radius(center: Vector2, radius: float, damage: float) -> void:
	_hit_animals({x = center.x, y = center.y}, damage, [], radius)

func _hit_animals(box: Dictionary, damage: float, already_hit: Array, radius := 0.0) -> bool:
	var landed := false
	for group in WILDLIFE_GROUPS:
		var bird: bool = group != "dogs"
		for animal in lv.get(group, []):
			if animal.get("defeated", false) or _has(already_hit, animal) or not _animal_hit(box, _animal_box(animal, bird), radius):
				continue
			already_hit.append(animal)
			landed = true
			_damage_animal(animal, group, damage)
	for projectile in lv.get("proj", []):
		if projectile.kind != "dive" or projectile.t < 0 or projectile.get("dead", false):
			continue
		if _animal_hit(box, _animal_box(projectile, true), radius):
			_scatter_dive(projectile)
			landed = true
	return landed

func _scatter_dive(projectile: Dictionary) -> void:
	projectile.dead = true
	puff(projectile.x, projectile.y, 5, "#d8d8e0", 100, 60, 2, 0.4)

func _wildlife_overlap(box: Dictionary) -> bool:
	for group in WILDLIFE_GROUPS:
		for animal in lv.get(group, []):
			if not animal.get("defeated", false) and _ov(box, _animal_box(animal, group != "dogs")):
				return true
	for projectile in lv.get("proj", []):
		if projectile.kind == "dive" and projectile.t >= 0 and not projectile.get("dead", false) and _ov(box, _animal_box(projectile, true)):
			return true
	return false

func _upd_birds(dt: float) -> void:
	var P := nour
	var cam_x: float = main.cam_tl.x if main else P.x - 400
	var hb := {x = P.x, y = P.y, w = P.W, h = P.H}
	for b in lv.get("birds", []):
		if b.get("defeated", false):
			continue
		if not b.get("active", false) and b.x - cam_x < 960 + 120:
			b.active = true
		if not b.get("active", false):
			continue
		b.phase += dt * 14
		if b.get("scat", 0.0) > 0:
			b.scat -= dt; b.y -= 200 * dt; b.x += b.vx * dt * 2
			continue
		b.x += b.vx * dt
		b.y = b.base_y + sin(b.phase * 0.18) * 24
		if _ov(hb, {x = b.x - 9, y = b.y - 6, w = b.w, h = b.h}):
			if P.dash_t > 0:
				puff(b.x, b.y, 6, "#cfd2dc", 80, 60, 2, 0.6)
			else:
				hurt(b.x, "Hit by a pigeon flock", 8)
			b.scat = 3.0
	var flap := false
	var perch: Array = lv.get("perch", [])
	for b in perch:
		if b.get("defeated", false):
			continue
		b.t += dt
		if not b.get("st", 0):
			if absf(b.x - P.x - 10) < 110 and absf(b.y - P.y - 17) < 130:
				b.st = 1
				flap = true
				b.vx = (-1 if b.x < P.x + 10 else 1) * randf_range(140, 240)
				b.vy = -randf_range(180, 280)
				if main and main.run.get("far_exits", false):
					b.dive_wait = 0.22
					b.t = 0.0
		else:
			if b.has("dive_wait") and not b.get("dived", false):
				b.dive_wait -= dt
				if b.dive_wait <= 0.0:
					var line := Vector2(P.x + 10 - b.x, P.y + 17 - b.y).normalized()
					b.vx = line.x * 245.0
					b.vy = line.y * 245.0
					b.dived = true
				else:
					continue
			b.x += b.vx * dt; b.y += b.vy * dt; b.vy -= 60 * dt
			if b.get("dived", false) and not b.get("pecked", false) and _ov(hb, _animal_box(b, true)):
				b.pecked = true
				b.vy = -180.0
				hurt(b.x, "Hit by a pigeon flock", 8)
	if flap:
		sfx("wingbeat")
	lv.perch = perch.filter(func(b): return not b.get("st", 0) or (b.t < 40 and b.y > room.bounds.y0 - 200))

func atk_box(W: Dictionary) -> Dictionary:
	var P := nour
	var origin: float = P.x + P.W / 2.0 + P.face * (P.W / 2.0 - 6)
	var center: float = P.y + P.H / 2.0 - 4
	var reach: float = W.reach
	if W.get("pulse", false):
		for solid in room.solids:
			if center <= solid.y or center >= solid.y + solid.h:
				continue
			var distance: float = solid.x - origin if P.face > 0 else origin - (solid.x + solid.w)
			if distance >= 0:
				reach = minf(reach, distance)
	return {x = origin if P.face > 0 else origin - reach, y = center - W.h / 2.0, w = reach, h = W.h}

func _upd_attack(dt: float) -> void:
	var P := nour
	if P.combo_t > 0: P.combo_t -= dt
	if P.combo_pop > 0: P.combo_pop -= dt * 4
	var a = P.atk
	if a == null:
		return
	var weapon: String = a.get("weapon", P.weapon)
	var mark: String = a.get("mark", P.mark)
	var slot: int = a.get("slot", 0)
	a.t += dt
	if SECONDS.has(weapon):
		_update_throw_attack(a, weapon, slot)
		return
	var W := cur_w(a)
	if a.ph == "wind" and a.t >= W.wind:
		a.ph = "act"; a.t = 0.0
		if P.ground and not W.get("pulse", false):
			P.vx += P.face * (260 if a.get("heavy", false) else 90)
		if a.get("heavy", false):
			shake(5)
			puff(P.x + 10 + P.face * 30, P.y + P.H, 8, "#dcc8aa", 90, 120, 3, 0.4)
	if a.ph == "act":
		if W.get("pulse", false):
			if a.t >= W.act:
				a.ph = "rec"; a.t = 0.0
				return
			if a.t < a.get("next_pulse", 0.0):
				return
			a.next_pulse = a.t + W.get("cadence", W.act)
			a.pulse_t = a.t
			a.hit.clear()
			a.pulse_count = a.get("pulse_count", 0) + 1
			if weapon == "maqroota":
				sfx("boom", 0.52 if a.pulse_count == 1 else 0.68)
				shake(2.2 if a.pulse_count == 1 else 3.4)
			elif weapon == "motaaded":
				sfx("fire", 0.48)
			else:
				sfx("fire", 0.36 if W.has("cadence") else 0.55)
			if W.has("cadence"):
				rumble(0.17, 0.24, 55)
		var hb := atk_box(W)
		if W.get("pulse", false):
			a.pulse_box = hb
			a.pulse_face = P.face
		for e in lv.enemies:
			if hb.w <= 0 or e.dead or _has(a.hit, e) or not _ov(hb, e):
				continue
			a.hit.append(e)
			var dmg: float = W.dmg[a.i] * mul() * combo_hit()
			if W.get("falloff", false):
				dmg *= lerpf(1.0, 0.48, clampf((absf(e.x + e.w / 2.0 - P.x - P.W / 2.0) - 35.0) / W.reach, 0, 1))
			var crit := false
			var label := ""
			if e.state == "wind":
				dmg *= W.get("counter", 1.6); crit = true; label = T("COUNTER", "مرتدّة!")
			elif a.get("heavy", false):
				crit = true; label = T("HEAVY", "تقيلة!")
			elif a.get("dash", false):
				dmg *= 1.5; crit = true; label = T("DASH", "زقّة!")
				lv.fx.append({kind = "ring", x = e.x + e.w / 2.0, y = e.y + e.h / 2.0, r = 8.0, max = 70.0, t = 0.0, col = Color(1, 0.86, 0.5)})
			elif W.get("critLast", false) and a.i == W.combo - 1:
				dmg *= 1.5; crit = true
			var kbm := 1.0
			match mark:
				"sharp":
					if slot == 1:
						P.mark_alt_n += 1
					else:
						P.mark_n += 1
					var sharp_hits: int = P.mark_alt_n if slot == 1 else P.mark_n
					if sharp_hits % 3 == 0 and not crit:
						dmg *= 1.5; crit = true
				"heavy":
					dmg *= 1.1; kbm = 1.5
				"thirsty":
					P.mana = minf(P.mana_max, P.mana + 2.5)
			damage_enemy(e, dmg, P.face * W.kb * kbm * (1.4 if a.i == W.combo - 1 else 1.0), crit, label, a)
			if a.i == W.combo - 1 and W.has("slow") and not e.dead and not is_boss(e):
				e.slow = maxf(e.get("slow", 0.0), W.slow)
			if mark == "hot" and not e.dead:
				e.burn = maxf(e.get("burn", 0.0), 1.5)
			if W.get("burn", false) and not e.dead:   # the kettle: the afreet burns for 2 s
				e.burn = 2.0
			if W.get("stun", false) and a.i == W.combo - 1 and not e.dead and not is_boss(e):   # the fanous: the last hit dazzles
				stun(e, 1.2)
			if a.get("heavy", false):
				hitstop(0.11); shake(9); rumble(0.7, 0.5, 180)
		_hit_animals(hb, float(W.dmg[a.i]) * mul(), a.hit)
		for c in lv.crates:
			if not c.broken and _ov(hb, c):
				break_crate(c)
		for o in lv.get("props", []):   # round 30: a haystack spills coins the first time you hit it
			if o.kind == "hay" and not o.used and _ov(hb, {x = o.x - o.w / 2, y = o.y - 30, w = o.w, h = 30}):
				o.used = true; o.wob = 1.0
				nour.coins += 4 * nour.perks.mult
				float_text(o.x, o.y - 40, "+%d" % (4 * nour.perks.mult), "#ffd36b")
				sfx("coin"); puff(o.x, o.y - 16, 16, "#e8c870", 160, 300, 3, 0.6)
				_prop_used("hay")
		for g in lv.get("gas", []):   # round 27: hitting a gas cylinder sets it hissing
			if g.st == "idle" and _ov(hb, gas_box(g)):
				ignite(g)
		for s in lv.solids.duplicate():
			if s.get("crack", false) and not _has(a.hit, s) and _ov(hb, s):
				a.hit.append(s)
				hit_crack(s, 1)
		for c in lv.chests:
			if not c.open and _ov(hb, c):
				if main:
					main.open_chest(c)
				else:
					c.open = true
		for p in lv.proj:
			if not W.get("pulse", false) and p.kind == "ring" and not p.get("dead", false) and p.t >= 0 and _ov(hb, {x = p.x - p.r, y = p.y - p.r, w = p.r * 2, h = p.r * 2}):
				p.dead = true
				puff(p.x, p.y, 10, "#dcd7eb", 90, -30, 3, 0.5)
		for p in lv.proj:
			if p.kind == "fire" and not p.get("dead", false) and W.get("reflect", false) and _ov(hb, {x = p.x - 9, y = p.y - 9, w = 18, h = 18}):
				p.kind = "rfire"; p.t = 0.0
				p.vx = P.face * maxf(380, Vector2(p.vx, p.vy).length() * 1.7); p.vy = -20.0
				float_text(p.x, p.y - 10, T("Clang!", "طاااخ!"), "#9fe8ff")
				hitstop(0.07); rumble(0.4, 0.6, 120)
				continue
			if not W.get("pulse", false) and p.kind == "fire" and not p.get("dead", false) and _ov(hb, {x = p.x - 7, y = p.y - 7, w = 14, h = 14}):
				p.dead = true
				puff(p.x, p.y, 10, "#ffb347", 120, 0, 3, 0.4)
				float_text(p.x, p.y - 10, T("Parried", "صدّيتها"), "#bff3ea")
				hitstop(0.04)
		if a.t >= W.act:
			a.ph = "rec"; a.t = 0.0
	if a.ph == "rec":
		var next_slot: int = a.get("next_slot", slot)
		if a.get("heavy", false):
			if a.t >= W.rec:
				P.atk = null
		elif a.queue and next_slot == slot and weapon == P.weapon_at(slot) and a.i + 1 < W.combo and a.t > W.rec * 0.35:
			start_swing(a.i + 1, slot)
		elif a.t >= W.rec:
			var q: bool = a.queue
			P.atk = null
			if q:
				start_swing(0, next_slot)

func _update_throw_attack(attack: Dictionary, weapon: String, slot: int) -> void:
	if attack.ph == "wind" and attack.t >= THROW_WIND:
		nour.set_weapon_slot_cd(slot, _launch_throw(weapon))
		attack.ph = "rec"
		attack.t = 0.0
	elif attack.ph == "rec" and attack.t >= THROW_RECOVERY:
		nour.atk = null
		if attack.queue:
			start_swing(0, attack.get("next_slot", slot))

## 0.6 combo: hits within 2.4 s chain; from the 4th hit each one adds 4% damage (up to +40%). Getting hurt breaks it.
const COMBO_SHOUTS := [["Nice combo!", "كومبو حلو!"], ["On fire!", "نار يا حبيبي نار!"], ["Unstoppable!", "محدش يقدر يوقفك!"], ["Rooftop legend!", "أسطورة السطوح!"]]

func combo_hit() -> float:
	var P := nour
	P.combo = (P.combo if P.combo_t > 0 else 0) + 1
	P.combo_t = 2.4
	P.combo_pop = 1.0
	if P.combo % 10 == 0:
		var c: Array = COMBO_SHOUTS[mini(COMBO_SHOUTS.size() - 1, P.combo / 10 - 1)]
		float_text(P.x + 10, P.y - 40, T(c[0], c[1]), "#ff9ad0", true, 1.3)
		P.mana = minf(P.mana_max, P.mana + 10)
		P.mana_flash = 1
	return 1.0 + minf(0.4, maxf(0, P.combo - 3) * 0.04)

func damage_enemy(e: Dictionary, dmg: float, kb: float, crit: bool, label := "", attack: Dictionary = {}) -> void:
	if e.dead:
		return
	if e.get("practice_dummy", false):
		e.flash = 0.12
		sfx("hit", 1.2 if crit else 1.0)
		float_text(e.x + e.w / 2, e.y - 8, label + " " + str(roundi(dmg)), "#ffd36b" if crit else "#ffffff", crit)
		sparks(e.x + e.w / 2, e.y + e.h / 2, kb, 8 if crit else 5, Color("ffe08a"))
		hitstop(0.07 if crit else 0.04)
		return
	if e.get("armor", 0) > 0:
		if crit:
			e.armor = 0
			float_text(e.x + e.w / 2.0, e.y - 20, T("Armour broken!", "الدرع اتكسر!"), "#9fe8ff", true, 1.2)
		else:
			e.armor -= 1
			e.flash = 0.06
			float_text(e.x + e.w / 2.0 + R(-6, 6), e.y - 6, T("Blocked", "اتصدّت"), "#9fb8c8", false, 0.8)
			puff(e.x + e.w / 2.0, e.y + e.h / 2.0, 6, "#c8d8e8", 120, 0, 2, 0.25)
			return
	e.hp -= dmg
	e.flash = 0.12
	var weapon_tint := Color(WorkshopGear.GEAR.get(attack.get("weapon", nour.held_weapon()), {}).get("col", "#f5d0a5"))
	lv.fx.append({kind = "impact", x = e.x + e.w / 2.0, y = e.y + e.h / 2.0,
		r = 8.0, max = 39.0 if crit else 21.0, t = 0.0, col = weapon_tint, dir = -1.0 if kb < 0 else 1.0})
	sfx("hit", 1.2 if crit else 1.0)
	var armored: bool = e.type == "boss" or e.type == "watch" or e.type == "nadaha" or e.type == "finale" or e.type == "tower" or (e.type == "tuktuk" and e.state == "charge") or (e.type == "ghoul" and (e.state == "wind" or e.state == "slam") and not crit)
	if not armored:
		e.vx = kb * (0.4 if e.type == "ghoul" else 1.0)
		e.kb_t = 0.2
		if e.state != "lunge" and e.state != "leap":   # a leaping Abu Rigl keeps flying
			e.state = "hurt"; e.t = 0.0
	float_text(e.x + e.w / 2.0 + R(-6, 6), e.y - 6, (label + " " if label != "" else "") + str(roundi(dmg)), "#ffd36b" if crit else "#ffffff", crit)
	hitstop(0.09 if crit else 0.05)
	shake(7 if crit else 4)
	rumble(0.35, 0.25, 60)
	puff(e.x + e.w / 2.0, e.y + e.h / 2.0, 12 if crit else 7, "#ffd36b" if crit else "#ffffff", 150, 200, 2.5, 0.3)
	sparks(e.x + e.w / 2.0, e.y + e.h / 2.0, kb if kb != 0 else float(nour.face), 8 if crit else 5, Color("ffe08a") if crit else Color("fff4dc"))
	if e.hp <= 0:
		kill_enemy(e, true, attack)

func kill_enemy(e: Dictionary, drops: bool, attack: Dictionary = {}) -> void:
	e.dead = true
	kills += 1
	sfx("kill")
	if e.get("elite", false):
		elites += 1
	if e.get("ardi", false) and main:
		main._defeat_ardi()
	if e.type == "boss":
		boss_kills += 1
	if e.type == "watch":
		mid_kills += 1
	if e.type == "nadaha":
		nadaha_kills += 1
	if e.type == "rigl" and main:
		main.unlock_page("rigl")
	if e.type == "tuktuk" and main:   # round 28
		main.unlock_page("tuktuk")
		Save_meta_add("tuktuks", 1)
		var sv28: Node = get_node_or_null("/root/Save")
		if sv28 and int(sv28.meta.get("tuktuks", 0)) >= 5: main._ach("tuktuk5")
	kinds[e.type] = int(kinds.get(e.type, 0)) + 1
	seen[e.type] = true
	_soul(e)
	_streak_kill()
	if nour.curse > 0:   # a hexed parcel's curse: each afreet you defeat brings it closer to lifting
		nour.curse -= 1
		if nour.curse == 0:
			nour.noor += 15
			sfx("party", 0.8)
			float_text(nour.x + 10, nour.y - 44, T("The hex is lifted! +15 noor", "العمل اتفك! +15 نور"), "#c89bff", true, 2.0)
			puff(nour.x + 10, nour.y + 16, 30, Color("c89bff"), 200, -60, 4, 0.9)
			if main:
				Save_meta_add("hexes", 1)
				main._ach("unhexed")
	if e.get("burn", 0.0) > 0:
		burn_kills += 1
	if nour.perks.feast and kills % 10 == 0 and nour.hp < nour.max_hp:
		var a := mini(20, nour.max_hp - nour.hp)
		nour.hp += a
		float_text(nour.x + 10, nour.y - 24, T("Ful medames +%d" % a, "فول مدمس +%d" % a), "#ffb36b")
	if randf() < 0.28 or e.type == "ghoul":
		float_text(nour.x + 10, nour.y - 30, SHOUTS[randi() % SHOUTS.size()], "#ffe08a", true, 1.1)
	puff(e.x + e.w / 2.0, e.y + e.h / 2.0, 22, "#ffb347" if e.type == "lantern" else Color(0.27, 0.16, 0.35, 0.9), 140, -40, 5, 0.8)
	if e.get("trait", "") == "fiery":
		for k in 6:
			var ang := k / 6.0 * TAU
			lv.proj.append({kind = "fire", x = e.x + e.w / 2.0, y = e.y + e.h / 2.0, vx = cos(ang) * 170, vy = sin(ang) * 170, t = 0.0})
	if e.get("elite", false):
		float_text(e.x + e.w / 2.0, e.y - 34, T("Elite down!", "المعلّم وقع!"), "#ffd36b", true, 1.4)
		shake(9)
		if drops:
			lv.teas.append({x = e.x + e.w / 2.0, y = e.y + e.h - 16, taken = false})
			for i in 4:
				lv.coins.append({x = e.x + e.w / 2.0 + R(-20, 20), y = e.y + e.h / 2.0 - 10 - i * 8, taken = false})
	if drops:
		var n: int = (7 if e.type == "ghoul" else (3 if e.type in ["lantern", "shisha", "kite", "spark", "wraith", "dish", "tower", "tuktuk"] else (4 if e.type == "rigl" else 2))) * (3 if e.get("elite", false) else 1)
		var mana_drop := randf() < 0.18
		for i in n:
			lv.orbs.append({x = e.x + e.w / 2.0, y = e.y + e.h / 2.0, vx = R(-140, 140), vy = R(-320, -160), t = 0.0, mana = 6 if mana_drop and i == 0 else 0})
		if randf() < 0.85:
			lv.coins.append({x = e.x + e.w / 2.0, y = e.y + e.h / 2.0 - 10, taken = false})
		if attack.get("mark", nour.mark_at(nour.weapon_slot)) == "lucky" and randf() < 0.6:
			lv.coins.append({x = e.x + e.w / 2.0 + R(-12, 12), y = e.y + e.h / 2.0 - 18, taken = false})
		if lv.get("event", "") == "wedding":   # the wedding guests' "nuqta": money for every afreet
			sfx("party", 0.7)
			for i in 2:
				lv.coins.append({x = e.x + e.w / 2.0 + R(-14, 14), y = e.y + e.h / 2.0 - 18 - i * 10, taken = false})
			for i in 10:
				parts.append({x = e.x + e.w / 2.0, y = e.y, vx = R(-120, 120), vy = R(-260, -120), g = 400.0, life = 0.9, max = 0.9,
					col = [Color("ff5fa2"), Color("ffd36b"), Color("7fe8ff"), Color("9fff8a")][i % 4], s = 3.0})
		room.refresh()
	if e.type == "watch":
		_watch_down(e)
	if e.type == "nadaha":
		_nadaha_down(e)
	if e.type == "boss":
		if main:
			main.slowmo = 0.3
		shake(16); rumble(1, 1, 800)
		for i in 25:
			lv.orbs.append({x = e.x + 32, y = e.y + 40, vx = R(-260, 260), vy = R(-420, -160), t = 0.0})
		for m in lv.enemies:
			if not m.dead and not is_same(m, e):
				m.dead = true
				puff(m.x + 12, m.y + 20, 10, Color(0.27, 0.16, 0.35, 0.9), 100, -40, 4, 0.6)
		puff(e.x + 32, e.y + 48, 60, Color(0.35, 0.12, 0.24, 0.9), 300, -60, 7, 1.2)
		say("The Great Afreet is beaten. Deliver the order!", "العفريت الكبير اتهزم. وصّل الأوردر!", 4.0)
	nour.mana = minf(nour.mana_max, nour.mana + 6)

## hurt(fromX, why, dmg) on the web
## Settings → Damage taken (assist): 100%, 75% or 50% (Godot only)
func assist_mul() -> float:
	var sv: Node = get_node_or_null("/root/Save") if is_inside_tree() else null
	return [1.0, 0.75, 0.5][clampi(int(sv.settings.get("assist", 0)), 0, 2)] if sv else 1.0

## match night (Godot only): Egypt scores. The afareet freeze, Sotouhy gets a burst of speed, fireworks go up.
func goal() -> void:
	goals += 1
	freeze = 0.0 if main and main.run.get("far_exits", false) else 1.6
	nour.rush = 3.0

func hurt(from_x: float, why: String, dmg: int) -> void:

	var P := nour
	if P.dash_t > 0 and not P.dodged and why != "Stepped on rebar":
		P.dodged = true
		P.mana = minf(P.mana_max, P.mana + 12); P.mana_flash = 1
		if main:
			main.slowmo = 0.3
		hitstop(0.04); rumble(0.2, 0.5, 90)
		float_text(P.x + 10, P.y - 24, T("Perfect dodge!", "زوغة حلوة!"), "#7fd8ff")
		if P.perks.get("sabr", false) and P.hp < P.max_hp:   # Patience: a perfect dodge heals
			var hl := mini(6, P.max_hp - P.hp)
			P.hp += hl
			float_text(P.x + 10, P.y - 40, "+%d" % hl, "#9fff8a")
		puff(P.x + 10, P.y + 16, 12, "#7fd8ff", 120, 0, 2.5, 0.4)
		return
	if P.inv > 0 or P.dash_t > 0:
		return
	if P.perks.get("khamsa", false) and randf() < 1.0 / 6.0:   # the Khamsa kiosk perk: the hit just doesn't land
		P.inv = 0.5
		float_text(P.x + 10, P.y - 24, T("Khamsa!", "خمسة وخميسة!"), "#9fe8ff")
		puff(P.x + 10, P.y + 15, 10, "#9fe8ff", 120, 0, 2.5, 0.4)
		return
	if P.ward > 0:
		P.ward = maxf(0.0, P.ward - 1.3); P.inv = 0.45
		hitstop(0.03)
		puff(P.x + 10, P.y + 15, 14, "#7fd8ff", 160, 0, 3, 0.5)
		float_text(P.x + 10, P.y - 22, T("Blocked", "اتصدّت"), "#7fd8ff")
		return
	var hexed: bool = P.curse > 0   # hexed: any hit that lands takes all your life (Godot round 23; the blue eye charm still saves you)
	if hexed:
		why = "The hex caught up with you"
		float_text(P.x + 10, P.y - 44, T("The hex!", "العمل!"), "#c89bff", true, 1.2)
		puff(P.x + 10, P.y + 15, 30, Color("8a4dff"), 200, 0, 4, 0.8)
	if streak >= 3:
		float_text(P.x + 10, P.y - 44, T("Streak lost", "السلسلة اتقطعت"), "#c8b8d8")
	streak = 0; streak_t = 0.0
	if P.combo >= 5:
		float_text(P.x + 10, P.y - 30, T("Combo broken", "الكومبو اتقطع"), "#c8b8d8")
	P.combo = 0; P.combo_t = 0
	var d := maxi(1, roundi(dmg * (1 + 0.15 * loop) * (2.0 if rule == "glass" else 1.0) * (1.3 if heat.has("hitters") else 1.0) * assist_mul()))
	if hexed:
		d = maxi(d, P.hp)
	P.hp -= d; P.hp_flash = 1; P.hp_hold = 0.55
	float_text(P.x + 10, P.y - 14, "-%d" % d, "#ff7a7a")
	P.inv = 1.4; P.chg = -1
	P.vx = (-1 if P.x < from_x else 1) * 300.0
	P.vy = -430
	shake(12); rumble(0.9, 0.6, 280)
	puff(P.x + 10, P.y + 15, 12, "#ff8f8f", 120, 300, 3, 0.6)
	P.hurt.emit(d, why)
	if P.perks.shatta:   # "Hot sauce": afareet right next to you take 20
		for e in lv.enemies:
			if not e.dead and absf(e.x + e.w / 2.0 - P.x - 10) < 90 and absf(e.y + e.h / 2.0 - P.y - 17) < 80:
				damage_enemy(e, 20, 200, false)
				puff(e.x + e.w / 2.0, e.y + e.h / 2.0, 10, "#ff5a2a", 120, 0, 3, 0.4)
	if P.hp <= 0:
		if P.perks.charm:
			P.perks.charm = false
			P.hp = 1; P.inv = 2.0
			float_text(P.x, P.y - 30, T("Blue eye charm saved you", "الخرزة الزرقا نجّدتك"), "#7fd8ff")
			return
		P.hp = 0
		died.emit(why)

# ---------------------------------------------------------------- slam, dogs and tea (parts of step on the web)

func slam_step(_prev_bottom: float) -> void:
	var P := nour
	P.vy = maxf(P.vy, 900)
	for e in lv.enemies:
		if e.dead or not P._overlap(e):
			continue
		damage_enemy(e, 22 * mul() * (2 if P.perks.pogo else 1), 0, true, T("SLAM", "دبّة!"))
		P.vy = -640; P.slam = false; P.inv = maxf(P.inv, 0.3); P.can_dash = true; P.air_dashes = 0; P.air = 0
		shake(7)
		puff(P.x + 10, P.y + P.H, 12, "#ffd36b", 140, 100, 3, 0.4)
		break
	if P.slam and P.ground:
		P.slam = false
		var r2 := 120.0 if P.perks.pogo else 80.0
		shake(6); rumble(0.5, 0.4, 140)
		puff(P.x + 10, P.y + P.H, 16, "#dcc8aa", 160, 80, 3.5, 0.5)
		lv.fx.append({kind = "ring", x = P.x + 10, y = P.y + P.H, r = 6.0, max = r2, t = 0.0, col = Color("ffd36b")})
		for e in lv.enemies:
			if e.dead:
				continue
			var ex: float = e.x + e.w / 2.0
			if absf(ex - (P.x + 10)) < r2 and absf((e.y + e.h) - (P.y + P.H)) < 70:
				damage_enemy(e, 14 * mul() * (2 if P.perks.pogo else 1), signf(ex - P.x - 10 if ex != P.x + 10 else 1.0) * 260, false, "")

func after_step(dt: float, prev_bottom: float) -> void:
	var P := nour
	# roof dogs: they chase you along their roof; land on one to boop it
	for g in lv.dogs:
		if g.get("defeated", false):
			continue
		if absf(g.x - P.x) > 900:
			continue
		g.phase = g.get("phase", 0.0) + dt * (absf(g.vx) / 40.0)
		g.bite_t = maxf(0.0, g.get("bite_t", 0.0) - dt)
		g.bite_wind = maxf(0.0, g.get("bite_wind", 0.0) - dt)
		if g.get("stun", 0.0) > 0:
			g.stun -= dt; g.vx = 0.0
		else:
			var same_roof: bool = absf((g.y + g.h) - (P.y + P.H)) < 50 and P.x > g.min_x - 60 and P.x < g.max_x + 60
			if same_roof and absf(P.x - g.x) < 240:
				var dir := signf(P.x - g.x) if P.x != g.x else 1.0
				if absf(P.x - g.x) < 105 and g.bite_t <= 0.0:
					g.bite_t = 0.9
					g.bite_wind = 0.24
					g.bite_dir = dir
					sfx("bark", 0.62)
				if g.bite_wind > 0.0:
					g.vx = 0.0
				elif g.bite_t > 0.41:
					g.vx = 252.0 * g.get("bite_dir", dir)
				else:
					g.vx = lerpf(g.vx, dir * 145, dt * 3)
				if g.get("state", "") != "chase":
					g.state = "chase"
			else:
				g.state = "patrol"
				if absf(g.vx) < 30:
					g.vx = g.face * 45.0
			g.x += g.vx * dt
			if g.x < g.min_x:
				g.x = g.min_x; g.vx = absf(g.vx)
			if g.x > g.max_x:
				g.x = g.max_x; g.vx = -absf(g.vx)
			if absf(g.vx) > 5:
				g.face = signf(g.vx)
		if P._overlap(g):
			if P.vy > 0 and prev_bottom <= g.y + 10 and g.get("stun", 0.0) <= 0:
				P.vy = -560; P.bounced = true; g.stun = 1.8
				boops += 1
				sfx("boop")
				float_text(g.x + 10, g.y - 16, T("boop +25", "دلّعته +25"), "#ffd27e")
				shake(3)
				puff(g.x + 17, g.y, 6, "#ffffff", 60, 100, 2, 0.4)
			elif g.get("stun", 0.0) <= 0:
				if g.bite_wind <= 0.0 and g.bite_t > 0.41:
					g.bite_t = 0.35
					hurt(g.x + g.w / 2.0, "Chased by a roof dog", 10)
	# shai: heals 25 (or gives coins at full life)
	for t in lv.teas:
		if t.taken:
			continue
		if Vector2(P.x + 10 - t.x, P.y + 17 - t.y).length() < 22:
			t.taken = true
			sfx("teasip", 0.78)
			if P.hp < P.max_hp:
				var a := mini(50 if P.perks.get("sugar", false) else 25, P.max_hp - P.hp)
				P.hp += a
				float_text(t.x, t.y - 14, "شاي  +%d" % a, "#ffb36b")
			else:
				P.coins += 5 * P.perks.mult
				float_text(t.x, t.y - 14, T("Shai  +%d" % (5 * P.perks.mult), "شاي  +%d" % (5 * P.perks.mult)), "#ffd36b")
			puff(t.x, t.y, 8, Color(1, 1, 1, 0.7), 40, -60, 2, 0.7)

# ---------------------------------------------------------------- crates, cracked walls, items

func break_crate(c: Dictionary) -> void:
	c.broken = true
	sfx("crate")
	shake(4)
	puff(c.x + 15, c.y + 12, 16, "#b07a44", 140, 300, 4, 0.7)
	room.queue_redraw()
	# Only unlocked weapons can drop; both X/Y slots draw from the same pool.
	var w_opts: Array = weapon_pool().filter(func(w): return w != nour.weapon and w != nour.weapon_alt)
	var k_opts: Array = SKILLS.keys().filter(func(k): return k != nour.skill and k != nour.skill_alt)
	var item = null
	if k_opts.size() > 0 and randf() < 0.22:
		item = {kind = "k", id = k_opts.pick_random()}
	elif not w_opts.is_empty():
		var id: String = w_opts.pick_random()
		item = {kind = "s" if SECONDS.has(id) else "w", id = id}
	if item:
		item.x = c.x + 15; item.y = c.y + 4; item.block = false; item.gone = false
		lv.items.append(item)
	else:
		for i in 8:
			lv.orbs.append({x = c.x + 15, y = c.y + 10, vx = R(-140, 140), vy = R(-320, -160), t = 0.0})

func hit_crack(s: Dictionary, n: int) -> void:
	s.hp -= n
	puff(s.x + 15, s.y + 15, 8, "#c9b9a0", 90, 140, 3, 0.4)
	if s.hp <= 0:
		lv.solids.erase(s)
		s.gone = true
		shake(5)
		puff(s.x + 15, s.y + 15, 20, "#b8a58a", 160, 240, 4, 0.7)
		var ty := roundi(s.y / TS)
		var tx: int = roundi(s.x / TS)
		if ty >= 0 and ty < room.tiles.size():
			room.tiles[ty][tx] = "."
		room.refresh_all()
		if not lv.get("secret_msg", false):
			lv.secret_msg = true
			float_text(s.x + 15, s.y - 12, T("Secret!", "سرّ!"), "#bff3ea")
			secret_found.emit()

## Godot round 24: craft marks (صنعة). Weapons found on the roofs often carry one, from whichever
## workshop made them. The mark goes with the weapon when you swap, and shows as a coloured glow.
const MARKS := {
	hot = {n = "Hot", a = "حامية", col = "ff7a3d", d = ["Hits set afareet burning.", "الضرب بيولّع في العفاريت."]},
	sharp = {n = "Sharp", a = "مسنونة", col = "dff3ff", d = ["Every third hit is a critical.", "كل ضربة تالتة بتبقى قاضية."]},
	heavy = {n = "Heavy", a = "تقيلة", col = "c8a070", d = ["10% more damage and much more knockback.", "بتوجع 10% أكتر وبتزق العفاريت أبعد."]},
	lucky = {n = "Lucky", a = "مبروكة", col = "7dff9b", d = ["Afareet drop more money.", "العفاريت بتوقّع فلوس أكتر."]},
	thirsty = {n = "Thirsty", a = "عطشانة", col = "6fa8ff", d = ["Every hit fills a little mana.", "كل ضربة بتملا شوية مانا."]},
}

static func roll_mark(r: float, k: float) -> String:
	if r > 0.6:
		return ""
	var ks := MARKS.keys()
	return ks[int(k * ks.size()) % ks.size()]

func weapon_label(id: String, mark: String) -> String:
	var W := weapon_spec(id)
	if W.is_empty():
		return id
	if mark == "" or not MARKS.has(mark):
		return T(W.name, W.ar)
	var M: Dictionary = MARKS[mark]
	return T("%s %s" % [M.n, W.name], "%s · صنعة %s" % [W.ar, M.a])

func item_name(it: Dictionary) -> String:
	match it.kind:
		"w", "s": return weapon_label(it.id, it.get("mark", ""))
		_: return T(SKILLS[it.id].name, SKILLS[it.id].ar)

func equip_pickup(it: Dictionary, slot: int) -> void:
	if it.gone or not lv.items.has(it) or slot not in [0, 1]:
		return
	var P := nour
	var old: String
	match it.kind:
		"k":
			var prop := "skill" if slot == 0 else "skill_alt"
			old = P.get(prop)
			P.set(prop, it.id)
			float_text(it.x, it.y - 24, item_name(it), "#bfe9ff")
		"w", "s":
			if weapon_spec(it.id).is_empty():
				return
			var prop := "weapon" if slot == 0 else "weapon_alt"
			var mark_prop := "mark" if slot == 0 else "mark_alt"
			var mark: String = "" if SECONDS.has(it.id) else it.get("mark", "")
			old = P.get(prop)
			var old_cooldown: float = P.weapon_slot_cd(slot)
			var next_cooldown: float = maxf(0.0, float(it.get("ready_at", 0.0)) - P.time)
			P.set(prop, it.id)
			P.set_weapon_slot_cd(slot, next_cooldown)
			it.ready_at = P.time + old_cooldown
			it.mark = P.get(mark_prop)
			P.set(mark_prop, mark)
			P.set("mark_n" if slot == 0 else "mark_alt_n", 0)
			P.atk = null
			P.chg = -1.0
			float_text(it.x, it.y - 24, weapon_label(it.id, mark), "#" + MARKS[mark].col if MARKS.has(mark) else "#ffd36b")
			if it.get("trial_prize", false) and main:
				it.erase("trial_prize")
				main._trial_prize_taken()
			if MARKS.has(mark):
				float_text(it.x, it.y - 44, T(MARKS[mark].d[0], MARKS[mark].d[1]), "#e8dcc8", false, 2.2)
		_:
			return
	if old.is_empty():
		it.gone = true
	else:
		it.id = old
		if it.kind != "k":
			it.kind = "s" if SECONDS.has(old) else "w"
	it.block = true

func _upd_items() -> void:
	var P := nour
	for it in lv.items:
		if it.gone:
			continue
		if it.kind == "w" and SECONDS.has(it.id):
			it.kind = "s"
		if it.kind == "w" and not it.has("mark"):   # after generation, so not seeded (like the chests' money)
			it.mark = roll_mark(randf(), randf())
		var on: bool = P._overlap({x = it.x - 14, y = it.y - 14, w = 28, h = 28})
		if not on:
			it.block = false
			continue
		if it.block:
			continue
		if it.kind in ["k", "w", "s"]:
			if main and main.offer_loadout(it):
				it.block = true
				return
			if not main:
				equip_pickup(it, 0)

# ---------------------------------------------------------------- enemies (updEnemies)

func _ground_top(x: float, y0: float, y1: float) -> float:
	var ty := int(floor((y0 - 10) / TS))
	while ty <= int(floor(y1 / TS)) + 1:
		if room.tile_at(x, ty * TS + 1) == "#":
			return ty * TS
		ty += 1
	return 1e9

func _upd_enemies(dt: float) -> void:
	var P := nour
	var pf: float = P.y + P.H
	var pcx: float = P.x + 10
	var i := 0
	while i < lv.enemies.size():   # by index: the boss can add enemies while we loop (like for...of on the web)
		var e: Dictionary = lv.enemies[i]
		i += 1
		if e.dead or absf(e.x - P.x) > 1150 or absf(e.y - P.y) > 620:
			continue
		if freeze > 0 and not is_boss(e):   # watching the goal replay
			if e.flash > 0: e.flash -= dt
			continue
		var was: String = e.state
		var nproj: int = lv.proj.size()
		_upd_enemy(e, dt, P, pf, pcx)
		# sounds from what the enemy just started: a wind-up "tell", a lunge, a fireball
		if e.state != was:
			if e.state == "wind": sfx("tell")
			elif e.state == "drop" and e.type == "wraith": sfx("flap")
			elif e.state == "lunge" or e.state == "dive" or e.state == "drop": sfx("dash", 0.7)
		for k in range(nproj, lv.proj.size()):
			if lv.proj[k].kind == "fire":
				sfx("fire")
				break

func _update_finale_afreet(e: Dictionary, target: Vector2) -> void:
	var phase := 1 if e.hp <= e.max * 0.5 else 0
	if phase == 1 and not e.get("second_phase", false):
		e.second_phase = true
		puff(e.x + e.w * 0.5, e.y + e.h * 0.5, 24, e.native.color, 140, 50, 3, 0.5)
		sfx("tell", 1.2)
	if e.state != "wind":
		var cycles: Array = e.get("cycles", [])
		if cycles.is_empty():
			return
		var cycle: Array = cycles[mini(phase, cycles.size() - 1)]
		if cycle.is_empty():
			return
		e.native.shots = cycle[posmod(int(e.get("attack_index", 0)), cycle.size())]
		e.native.wind = 0.84 if phase else 1.03
	var previous: String = e.state
	_update_district_afreet(e, target)
	if previous == "wind" and e.state == "idle":
		e.attack_index += 1

func _update_ticket_usher(e: Dictionary, player_x: float, player_feet: float) -> void:
	if e.state == "hurt" and e.t < 0.28:
		return
	if e.state == "wind":
		if e.t >= e.native.wind:
			e.state = "rewind"
			e.t = 0.0
			e.cd = 2.1
			e.last_cast = e.anim
			sfx("ticket_snap", 0.9)
			var strip: Rect2 = e.ticket_strip
			for i in 5:
				puff(lerpf(strip.position.x, strip.end.x, (i + 0.5) / 5.0), strip.end.y - 4.0, 2, "#fff0c5", 65.0, 220.0, 3.0, 0.35)
			var player := Rect2(nour.x + 3.0, player_feet - 21.0, nour.W - 6.0, 21.0)
			if strip.intersects(player):
				hurt(strip.get_center().x, T("Caught by the last ticket", "شريط آخر تذكرة خبطك"), 10)
		return
	if e.state == "rewind" and e.t >= DistrictAfareet.TICKET_RECOVERY:
		e.state = "idle"
		e.t = 0.0
	if e.cd > 0.0 or absf(player_feet - e.ticket_floor) >= 55.0:
		return
	var center: float = e.x + e.w * 0.5
	if absf(player_x - center) > 165.0:
		return
	for enemy in lv.enemies:
		if enemy.get("ticket_partner", false) and not enemy.dead and enemy.state in ["wind", "lunge"]:
			return
	var left := 0.0
	var right := 0.0
	for distance in [15.0, 30.0, 45.0, 60.0]:
		if room.tile_at(player_x - distance, e.ticket_floor + 2.0) != "#":
			break
		left = distance
	for distance in [15.0, 30.0, 45.0, 60.0]:
		if room.tile_at(player_x + distance, e.ticket_floor + 2.0) != "#":
			break
		right = distance
	if left + right < 45.0:
		return
	e.face = -1.0 if player_x < center else 1.0
	e.ticket_strip = Rect2(player_x - left, e.ticket_floor - 20.0, left + right, 20.0)
	e.state = "wind"
	e.t = 0.0
	if not e.get("introduced", false):
		e.introduced = true
		float_text(center, e.y - 24.0, T(e.native.en, e.native.ar), e.native.color, true, 1.8)

func _update_district_afreet(e: Dictionary, target: Vector2) -> void:
	var spec: Dictionary = e.native
	e.y = e.home_y + sin(e.anim * 3.0) * 4.0
	var origin := Vector2(e.x + e.w * 0.5, e.y + e.h * 0.45)
	if e.state == "wind":
		if e.t >= spec.wind:
			e.last_cast = e.anim
			for shot in spec.shots:
				var aim := Vector2.from_angle(e.aim + float(shot[0])) * float(shot[1])
				lv.proj.append({kind = "fire", x = origin.x, y = origin.y, vx = aim.x, vy = aim.y, t = -float(shot[2]),
					district_style = spec.style if e.type == "district" else -1,
					gravity = shot[3] if shot.size() > 3 else 0, col = Color(spec.color), damage = 15 if e.type == "finale" else 10, cause = T("Caught by " + spec.en, "مسكه " + spec.ar)})
			e.state = "idle"
			e.cd = (1.25 if e.hp <= e.max * 0.5 else 1.65) if e.type == "finale" else 2.1
		return
	if e.state == "hurt" and e.t < 0.28:
		return
	if e.cd <= 0.0 and target.distance_to(origin) < 330.0 and absf(target.y - origin.y) < 125.0:
		e.state = "wind"
		e.t = 0.0
		e.face = -1.0 if target.x < origin.x else 1.0
		e.aim = origin.angle_to_point(target)
		if not e.get("introduced", false):
			e.introduced = true
			float_text(origin.x, origin.y - 18.0, T(spec.en, spec.ar), spec.color, true, 1.8)

func _upd_enemy(e: Dictionary, dt: float, P, pf: float, pcx: float) -> void:
	if e.get("practice_dummy", false):
		e.flash = maxf(0.0, e.flash - dt)
		return
	if e.get("slow", 0.0) > 0:   # soaked by the clay pot: everything it does takes twice as long
		e.slow -= dt * 2
		dt *= 0.5
		if randf() < 0.15:
			parts.append({x = e.x + R(0, e.w), y = e.y + R(0, e.h * 0.5), vx = 0.0, vy = 40.0, g = 300.0, life = 0.4, max = 0.4, col = Color("8fd0ff"), s = 2.0})
	e.t += dt; e.anim += dt
	if e.get("burn", 0.0) > 0:   # burning (the kettle): 3 damage every 0.4 s, with steam
		var before: float = e.burn
		e.burn -= dt
		if randf() < 0.4:
			parts.append({x = e.x + R(0, e.w), y = e.y + R(0, e.h), vx = R(-10, 10), vy = R(-60, -30), g = 0.0, life = 0.5, max = 0.5, col = Color(1, 0.7, 0.4, 0.7), s = 3.0})
		if int(before / 0.4) != int(maxf(e.burn, 0.0) / 0.4):
			e.hp -= 3
			float_text(e.x + e.w / 2.0 + R(-6, 6), e.y - 4, "3", "#ffb36b", false, 0.6)
			if e.hp <= 0:
				kill_enemy(e, true)
				return
	if e.flash > 0: e.flash -= dt
	if e.get("kb_t", 0.0) > 0: e.kb_t -= dt
	if e.get("stun", 0.0) > 0:   # dazzled (the fanous or the iftar cannon): it stands still, falling if it was in the air
		e.stun -= dt
		e.vx *= 0.85
		if not e.type in ["lantern", "kite", "shisha", "wraith", "nadaha", "boss", "watch"]:
			e.vy += 1900 * dt
			var prev_b: float = e.y + e.h
			e.y += e.vy * dt
			var gt := _ground_top(e.x + e.w / 2.0, prev_b, e.y + e.h)
			if e.y + e.h >= gt and prev_b <= gt + 10:
				e.y = gt - e.h; e.vy = 0.0; e.ground = true
		e.x += e.vx * dt
		if e.state in ["wind", "leap", "lunge", "slam", "beam"]:
			e.state = "chase" if e.type != "dish" else "idle"; e.t = 0.0
		return
	if e.cd > 0:
		e.cd -= dt * ((2.0 if e.get("trait", "") == "quick" else 1.45) if e.get("elite", false) else 1.0)
	var ecx: float = e.x + e.w / 2.0
	var dx := pcx - ecx
	var adx := absf(dx)
	var dir := signf(dx) if dx != 0 else 1.0
	match e.type:
		"finale":
			_update_finale_afreet(e, Vector2(pcx, pf - 16.0))
		"district":
			if e.has("ticket_floor"):
				_update_ticket_usher(e, pcx, pf)
			else:
				_update_district_afreet(e, Vector2(pcx, pf - 16.0))
		"boss":
			_upd_boss(e, dt, pcx)
		"watch":
			_upd_watch(e, dt, pcx)
		"nadaha":
			_upd_nadaha(e, dt, pcx)
		"wraith":
			_upd_wraith(e, dt, P, pcx, ecx, adx)
		"lantern":
			var same: bool = absf(P.y - e.y) < 260 and adx < 520
			if e.state == "hurt":
				if e.t > 0.3: e.state = "idle"; e.t = 0.0
			elif e.state == "wind":
				e.vx *= 0.9
				if e.t > 0.65:
					e.state = "idle"; e.t = 0.0; e.cd = R(2, 2.8)
					var ang := atan2(P.y + 16 - (e.y + 16), dx)
					lv.proj.append({kind = "fire", x = ecx, y = e.y + 16, vx = cos(ang) * 250, vy = sin(ang) * 250, t = 0.0})
			else:
				var want := pcx - dir * 230
				e.vx = lerpf(e.vx, clampf((want - ecx) * 1.2, -95, 95), dt * 2); e.face = dir
				if same and e.cd <= 0:
					e.state = "wind"; e.t = 0.0
			if e.get("kb_t", 0.0) > 0: e.vx *= 0.92
			e.x += e.vx * dt
			e.y = lerpf(e.y, e.home_y + sin(e.anim * 2) * 12, dt * 3)
		"kite":
			var near: bool = adx < 420 and P.y > e.y - 40 and P.y - e.y < 340
			if e.state == "hurt":
				e.vx *= 0.9; e.vy *= 0.9
				if e.t > 0.3: e.state = "rise"; e.t = 0.0
			elif e.state == "wind":
				e.vx *= 0.85; e.vy = -35.0
				if e.t > 0.55:
					e.state = "dive"; e.t = 0.0
					var ang := atan2(P.y + 18 - (e.y + 15), dx)
					e.vx = cos(ang) * 430; e.vy = sin(ang) * 430; e.face = signf(e.vx) if e.vx != 0 else 1.0
			elif e.state == "dive":
				if P._overlap(e): hurt(ecx, "Dived on by a wild kite", 14)
				var wt: String = room.tile_at(ecx + e.vx * 0.04, e.y + e.h / 2.0 + e.vy * 0.04)
				if e.t > 0.65 or wt == "#" or wt == "w":
					e.state = "rise"; e.t = 0.0; e.vx *= 0.2; e.vy = 0.0
			elif e.state == "rise":
				e.vx *= 0.95; e.vy = lerpf(e.vy, -90, dt * 3)
				if e.y <= e.home_y or e.t > 2.2:
					e.state = "idle"; e.t = 0.0; e.cd = R(1.6, 2.4)
			else:
				var want := pcx - dir * 150
				e.vx = lerpf(e.vx, clampf((want - ecx) * 1.3, -110, 110), dt * 2); e.face = dir
				e.vy = (e.home_y + sin(e.anim * 2.4) * 14 - e.y) * 3
				if near and e.cd <= 0:
					e.state = "wind"; e.t = 0.0
			if e.get("kb_t", 0.0) > 0: e.vx *= 0.92
			e.x += e.vx * dt; e.y += e.vy * dt
		"shisha":
			var near: bool = absf(P.y - e.y) < 300 and adx < 470
			if e.state == "hurt":
				if e.t > 0.3: e.state = "idle"; e.t = 0.0
			elif e.state == "wind":
				e.vx *= 0.9
				if e.t > 0.7:
					e.state = "blow"; e.t = 0.0
					for k in 3:
						lv.proj.append({kind = "ring", x = ecx + dir * 12, y = e.y + 30, vx = dir * (105 + k * 30), vy = (k - 1) * 22.0, t = -k * 0.2, r = 7.0})
			elif e.state == "blow":
				if e.t > 0.45: e.state = "idle"; e.t = 0.0; e.cd = 3.4
			else:
				var want := pcx - dir * 270
				e.vx = lerpf(e.vx, clampf((want - ecx) * 1.1, -80, 80), dt * 2); e.face = dir
				if near and e.cd <= 0:
					e.state = "wind"; e.t = 0.0
			if e.get("kb_t", 0.0) > 0: e.vx *= 0.92
			e.x += e.vx * dt
			e.y = lerpf(e.y, e.home_y + sin(e.anim * 1.6) * 10, dt * 3)
		_:
			_upd_walker(e, dt, pf, pcx, ecx, adx, dir)

func _ticket_partner_can_attack(e: Dictionary) -> bool:
	if not e.get("ticket_partner", false):
		return true
	for usher in lv.enemies:
		if usher.has("ticket_floor") and not usher.dead:
			return usher.has("last_cast") and usher.state != "wind" and usher.anim - usher.last_cast >= DistrictAfareet.TICKET_RECOVERY
	return true

func _upd_walker(e: Dictionary, dt: float, pf: float, _pcx: float, ecx: float, adx: float, dir: float) -> void:
	var P := nour
	e.vy += 1900 * dt
	var prev_b: float = e.y + e.h
	e.y += e.vy * dt
	var gt := _ground_top(ecx, prev_b, e.y + e.h)
	if e.y + e.h >= gt and prev_b <= gt + 10:
		e.y = gt - e.h; e.vy = 0.0; e.ground = true
	else:
		e.ground = false
	var in_pit := false
	for p in room.pits:
		if _ov(e, p):
			in_pit = true
	if e.y > room.bounds.y1 + 100 or in_pit:
		e.dead = true
		var n := 7 if e.type == "ghoul" else 2
		nour.noor += n
		offroof += 1
		float_text(ecx, e.y - 20, T("Off the roof! +%d noor" % n, "وقع من على السطح! +%d نور" % n), "#9fe8ff")
		return
	var same: bool = absf(pf - (e.y + e.h)) < 70
	if e.get("kb_t", 0.0) <= 0 and e.get("ground", false) and e.state != "lunge" and e.state != "leap":
		var lim := jclamp(e.x, e.min_x, e.max_x)
		if e.x != lim and e.state != "hurt":
			e.x = lim
	if RoamingAfareet.SPEC.has(e.type):
		RoamingAfareet.step(self, e, dt, adx, dir, same)
	elif e.type == "smoke":
		if e.state == "chase" and not _ticket_partner_can_attack(e):
			e.vx = 0.0
		elif e.state == "hurt":
			e.vx *= 0.88
			if e.t > 0.3: e.state = "chase"; e.t = 0.0
		elif e.state == "wind":
			e.vx = 0.0
			if e.t > 0.5: e.state = "lunge"; e.t = 0.0; e.vx = e.face * 400.0
		elif e.state == "lunge":
			if _ov({x = e.x - 2, y = e.y, w = e.w + 4, h = e.h}, P): hurt(ecx, "Lunged at by a smoke afreet", 16)
			if e.t > 0.24: e.state = "rec"; e.t = 0.0
		elif e.state == "rec":
			e.vx *= 0.85
			if e.t > 0.7: e.state = "chase"; e.t = 0.0; e.cd = 0.6
		else:
			if same and adx < 380:
				e.face = dir; e.vx = lerpf(e.vx, dir * 75, dt * 4)
				if adx < 85 and e.cd <= 0 and _ticket_partner_can_attack(e):
					e.state = "wind"
					e.t = 0.0
			else:
				e.vx = lerpf(e.vx, (e.face if e.face != 0 else -1) * 28.0, dt * 2)
				if e.x <= e.min_x: e.face = 1
				if e.x >= e.max_x: e.face = -1
	elif e.type == "spark":
		if e.state == "hurt":
			e.vx *= 0.88
			if e.t > 0.3: e.state = "chase"; e.t = 0.0
		elif e.state == "wind":
			e.vx = 0.0
			if e.t > 0.7:
				e.state = "rec"; e.t = 0.0
				lv.proj.append({kind = "spark", x = ecx + e.face * 14, y = e.y + e.h, vx = e.face * (300.0 if e.get("elite", false) else 250.0), t = 0.0})
				sparks(ecx + e.face * 12, e.y + e.h - 6, e.face, 6, Color("9fe8ff"))
				sfx("zap")
		elif e.state == "rec":
			e.vx *= 0.85
			if e.t > 0.8: e.state = "chase"; e.t = 0.0; e.cd = 2.4
		else:
			if same and adx < 380:
				e.face = dir
				# it keeps its distance: close enough to zap you, too far to be hit easily
				e.vx = lerpf(e.vx, dir * (40.0 if adx > 230 else (-34.0 if adx < 150 else 0.0)), dt * 4)
				if adx < 360 and e.cd <= 0: e.state = "wind"; e.t = 0.0
			else:
				e.vx = lerpf(e.vx, (e.face if e.face != 0 else -1) * 24.0, dt * 2)
				if e.x <= e.min_x: e.face = 1
				if e.x >= e.max_x: e.face = -1
	elif e.type == "dish":   # satellite dish afreet (Godot only): turns slowly, aims, then a beam at chest height
		e.vx *= 0.85
		if e.state == "hurt":
			if e.t > 0.3: e.state = "idle"; e.t = 0.0
		elif e.state == "wind":   # aiming: the red line shows where the beam goes
			e.beam_len = _beam_len(e)
			if e.t > (0.7 if e.get("elite", false) else 0.9):
				e.state = "beam"; e.t = 0.0
				sfx("zap")
				shake(3)
		elif e.state == "beam":
			var by: float = e.y + 16
			var x0: float = ecx + e.face * 16
			var r := {x = minf(x0, x0 + e.face * e.beam_len), y = by - 6, w = e.beam_len, h = 12}
			if _ov(r, P): hurt(ecx, "Fried by a satellite dish beam", 14)
			if e.t > 0.35: e.state = "rec"; e.t = 0.0
		elif e.state == "rec":
			if e.t > 0.9: e.state = "idle"; e.t = 0.0; e.cd = 2.4
		else:
			# it turns slowly: get behind it and it takes a moment to face you again
			if dir != e.face and same and adx < 460:
				e.turn_t = e.get("turn_t", 0.0) + dt
				if e.turn_t > (0.5 if e.get("elite", false) else 0.8):
					e.face = dir; e.turn_t = 0.0
			else:
				e.turn_t = 0.0
			if same and adx < 420 and dir == e.face and e.cd <= 0:
				e.state = "wind"; e.t = 0.0
	elif e.type == "tuktuk":   # the phantom tuk-tuk (Godot round 28): flashes its headlight and honks, then charges along the floor
		var P2 := nour
		var level: bool = absf(P2.y + P2.H - (e.y + e.h)) < 44
		if e.state == "wind":
			e.vx = 0.0
			if e.t > (0.6 if e.get("elite", false) else 0.85):
				e.state = "charge"; e.t = 0.0
				e.vx = e.face * (600.0 if e.get("elite", false) else 520.0)
				sfx("dash", 0.9)
		elif e.state == "charge":
			if P2._overlap(e) and P2.inv <= 0:
				hurt(ecx, "Run over by a phantom tuk-tuk", 16)
			if randf() < 0.5:
				parts.append({x = ecx - e.face * 24, y = e.y + e.h - 4, vx = -e.face * R(40, 90), vy = R(-40, -10), g = 60.0, life = 0.35, max = 0.35, col = Color(0.6, 1.0, 0.75, 0.5), s = R(2.5, 4.0)})
			if (e.face > 0 and e.x >= e.max_x) or (e.face < 0 and e.x <= e.min_x) or absf(e.vx) < 1 or e.t > 2.0:
				e.x = clampf(e.x, e.min_x, e.max_x)
				e.state = "rec"; e.t = 0.0; e.vx = 0.0
				shake(4); puff(ecx + e.face * 22, e.y + e.h - 10, 10, "#c8aa82", 120, 80, 3, 0.4)
		elif e.state == "rec":   # stalled: this is when to hit it
			e.vx = 0.0
			if e.t > 1.5: e.state = "idle"; e.t = 0.0; e.cd = 0.9
		elif e.state == "hurt":
			e.vx *= 0.85
			if e.t > 0.25: e.state = "idle"; e.t = 0.0
		else:
			e.vx = 0.0; e.face = dir
			if level and adx < 440 and e.cd <= 0:
				e.state = "wind"; e.t = 0.0
				sfx("honk")
	elif e.type == "tower":   # the haunted pigeon tower (Godot only): stands still, coos, and sends two pigeons diving at you
		e.vx = 0.0
		var near: bool = adx < 440 and absf(P.y - e.y) < 280
		if e.state == "wind":
			if e.t > (0.55 if e.get("elite", false) else 0.75):
				e.state = "rec"; e.t = 0.0
				sfx("flap", 0.9)
				for k in (3 if e.get("elite", false) else 2):
					var sx: float = ecx + (k - 0.5) * 14
					var ang := atan2(P.y + 14 - (e.y - 10), P.x + 10 - sx)
					lv.proj.append({kind = "dive", x = sx, y = e.y - 4, vx = cos(ang) * 60.0, vy = -170.0, t = -k * 0.18, aim = ang, ph = R(0, TAU)})
		elif e.state == "rec":
			if e.t > 2.6: e.state = "idle"; e.t = 0.0; e.cd = 0.6
		elif e.state == "hurt":
			if e.t > 0.25: e.state = "idle"; e.t = 0.0
		else:
			e.face = dir
			if near and e.cd <= 0:
				e.state = "wind"; e.t = 0.0
	elif e.type == "rigl":   # Abu Rigl Maslukha (Godot only): crouches, leaps at you and stomps where you stood
		if e.state == "hurt":
			e.vx *= 0.85
			if e.t > 0.3: e.state = "chase"; e.t = 0.0
		elif e.state == "wind":   # the crouch: this is the warning
			e.vx = 0.0
			if e.t > (0.45 if e.get("elite", false) else 0.6):
				e.state = "leap"; e.t = 0.0
				var tx := clampf(P.x + 10 - e.w / 2.0, e.min_x, e.max_x)   # never off its own roof
				e.vy = -720.0; e.ground = false
				e.vx = clampf((tx - e.x) / 0.76, -460, 460)
				sfx("dash", 0.8)
				puff(ecx, e.y + e.h, 8, "#c8aa82", 120, 60, 3, 0.4)
		elif e.state == "leap":
			if e.t > 0.15 and e.get("ground", false):
				e.state = "slam"; e.t = 0.0; e.vx = 0.0
				sfx("boom", 1.2)
				shake(8); rumble(0.5, 0.4, 180)
				puff(ecx, e.y + e.h, 20, "#c8aa82", 220, 80, 4, 0.6)
				lv.fx.append({kind = "ring", x = ecx, y = e.y + e.h - 4, r = 6.0, max = 80.0, t = 0.0, col = Color("c8aa82")})
				var box := {x = ecx - 70, y = e.y + e.h - 40, w = 140, h = 40}
				if _ov(box, P) and P.ground: hurt(ecx, "Stomped by Abu Rigl Maslukha", 20)
		elif e.state == "slam":
			if e.t > 0.12: e.state = "rec"; e.t = 0.0
		elif e.state == "rec":   # tired after the stomp: the moment to hit him
			e.vx *= 0.8
			if e.t > 1.1: e.state = "chase"; e.t = 0.0; e.cd = 1.6
		else:
			if same and adx < 420:
				e.face = dir; e.vx = lerpf(e.vx, dir * (55.0 if adx > 120 else -30.0), dt * 3)
				if adx < 380 and adx > 70 and e.cd <= 0: e.state = "wind"; e.t = 0.0
			else:
				e.vx = lerpf(e.vx, (e.face if e.face != 0 else -1) * 30.0, dt * 2)
				if e.x <= e.min_x: e.face = 1
				if e.x >= e.max_x: e.face = -1
	elif e.type == "ghoul":
		if e.state == "rise" and e.get("ardi", false):
			e.vx = 0.0
			if e.t >= 0.65:
				e.state = "chase"
				e.t = 0.0
		elif e.state == "hurt":
			e.vx *= 0.85
			if e.t > 0.25: e.state = "chase"; e.t = 0.0
		elif e.state == "wind":
			e.vx = 0.0
			if e.t > 0.85:
				e.state = "slam"; e.t = 0.0
				sfx("boom")
				shake(9); rumble(0.6, 0.4, 200)
				puff(ecx + e.face * 50, e.y + e.h, 18, "#c8aa82", 200, 100, 4, 0.6)
		elif e.state == "slam":
			var box := {x = e.x + 10 if e.face > 0 else e.x - 100, y = e.y + e.h - 60, w = 130, h = 60}
			if e.get("ardi", false):
				box = {x = ecx - 125.0, y = e.y + e.h - 17.0, w = 250.0, h = 18.0}
			if _ov(box, P):
				hurt(ecx, "Caught by Ardi's ground shock" if e.get("ardi", false) else "Flattened by a tank ghoul", 26)
			if e.t > 0.15: e.state = "rec"; e.t = 0.0
		elif e.state == "rec":
			if e.t > 1.0: e.state = "chase"; e.t = 0.0; e.cd = 0.8
		else:
			if same and adx < 340:
				e.face = dir; e.vx = lerpf(e.vx, dir * 48, dt * 3)
				if adx < 105 and e.cd <= 0: e.state = "wind"; e.t = 0.0
			else:
				e.vx = lerpf(e.vx, 0, dt * 3)
	if e.get("kb_t", 0.0) > 0: e.vx *= 0.94
	e.x += e.vx * dt
	if room.tile_at(e.x + e.w if e.vx > 0 else e.x, e.y + e.h - 8) == "#":
		e.x -= e.vx * dt; e.vx = 0.0

## dazzles an afreet for a while (the fanous's last hit, the iftar cannon); bosses shrug it off
func stun(e: Dictionary, secs: float) -> void:
	if e.dead or is_boss(e):
		return
	e.stun = maxf(e.get("stun", 0.0), secs)
	if e.state == "wind": e.state = "chase" if e.type != "dish" else "idle"
	float_text(e.x + e.w / 2.0, e.y - 16, T("Dazzled", "اتبهر"), "#ffd36b", false, 0.9)

## Ramadan night: the iftar cannon (مدفع الإفطار) booms and every afreet near you stops, dazzled, for 2.5 s
func iftar() -> void:
	sfx("cannon")
	shake(10); rumble(0.6, 0.6, 400)
	hitstop(0.06)
	for e in lv.enemies:
		if not e.dead and not is_boss(e) and absf(e.x - nour.x) < 900 and absf(e.y - nour.y) < 520:
			stun(e, 2.5)
	float_text(nour.x + 10, nour.y - 40, T("IFTAR! Boom!", "مدفع الإفطار! بووم!"), "#ffd36b", true, 2.0)
	for i in 3:   # sparks in the sky over the minarets
		fireworks.append({t = 0.3 + i * 0.35, x = nour.x + R(-300, 300), y = nour.y - R(160, 260), col = [Color("ffd36b"), Color("9fff8a"), Color("ff9f5f")][i]})

## how far a dish afreet's beam reaches before a wall stops it (at most 400 px)
func _beam_len(e: Dictionary) -> float:
	var x0: float = e.x + e.w / 2.0 + e.face * 16
	var by: float = e.y + 16
	var n := 0.0
	while n < 400:
		var x: float = x0 + e.face * n
		if room.tile_at(x, by) == "#" or _in_wall(x, by):
			break
		n += 8
	return n

static func jclamp(v: float, a: float, b: float) -> float:
	return a if v < a else (b if v > b else v)

# ---------------------------------------------------------------- the Great Afreet (spawnBoss, updBoss)

## El-Ghaffir, En-Nadaha and the Great Afreet: no knockback, no goal freeze, their own life bar
static func is_boss(e: Dictionary) -> bool:
	return e.type in ["boss", "watch", "nadaha", "finale"]

func spawn_boss() -> void:
	if loop % 2 == 1:   # night 2, 4...: En-Nadaha waits on the last roof instead (Godot only)
		spawn_nadaha()
		return
	lv.boss_pending = false
	var b: Dictionary = lv.door.bld
	var hp := 560.0 + 175 * loop
	boss = {type = "boss", x = b.x + b.w * 0.55, y = b.top - 300, w = 64, h = 96, hp = hp, max = hp, vx = 0.0, vy = 0.0, face = -1, state = "idle", t = 0.0,
		cd = 2.2, min_x = b.x + 30, max_x = b.x + b.w - 290, flash = 0.0, kb_t = 0.0, anim = 0.0, dead = false, home_y = b.top - 250, top = b.top, phase = 1, next = 0}
	_tough(boss)
	lv.enemies.append(boss)
	shake(10); rumble(0.8, 0.8, 500)
	sfx("bosswake")
	say("The Great Afreet, Al-Mansi!", "العفريت الكبير، المنسي!", 3.0)

func _upd_boss(e: Dictionary, dt: float, pcx: float) -> void:
	var P := nour
	var ecx: float = e.x + e.w / 2.0
	var dir := signf(pcx - ecx) if pcx != ecx else 1.0
	if e.phase == 1 and e.hp < e.max * 0.65:
		e.phase = 2
		sfx("boom")
		float_text(ecx, e.y - 20, "غضبان!", "#ff5f6d"); shake(12); rumble(0.7, 0.7, 300)
	if e.phase == 2 and e.hp < e.max * 0.32:
		e.phase = 3; e.next = 0
		sfx("boom")
		float_text(ecx, e.y - 20, T("Remember me!", "افتكروني!"), "#ffd36b"); shake(14); rumble(0.8, 0.8, 400)
		say("Al-Mansi throws his memories at you. Watch the shadows!", "المنسي بيرمي عليك ذكرياته. خلّي بالك من الضل!", 3.5)
	var sp := 1.50 if e.phase == 3 else (1.27 if e.phase == 2 else 1.0)
	if e.state == "idle":
		var want := jclamp(pcx - dir * 190, e.min_x, e.max_x)
		e.vx = lerpf(e.vx, clampf((want - e.x) * 1.5, -140, 140) * sp, dt * 2); e.face = dir
		e.y = lerpf(e.y, e.home_y + sin(e.anim * 1.6) * 16, dt * 2.5)
		e.cd -= dt * sp
		if e.cd <= 0:
			var order := ["photos", "dive", "volley", "photos", "summon", "dive"] if e.phase == 3 else ["dive", "volley", "summon", "dive", "volley", "dive"]
			var a: String = order[e.next % 6]
			e.next += 1
			if a == "summon" and lv.enemies.filter(func(x): return not x.dead and x.type == "smoke").size() >= 3:
				a = "volley"
			e.atk = a; e.state = "wind"; e.t = 0.0
			if a == "dive":
				e.dive_target = clampf(pcx, e.min_x + e.w * 0.5, e.max_x + 260.0)
	elif e.state == "wind":
		e.vx *= 0.9; e.face = dir
		if e.t > (0.85 if e.atk == "dive" else 0.65) / sp:
			if e.atk == "dive":
				e.state = "dive"; e.t = 0.0
				var tx: float = e.get("dive_target", pcx) - e.w / 2.0
				var ty: float = e.top - e.h
				var ang := atan2(ty - e.y, tx - e.x)
				e.vx = cos(ang) * 560 * sp; e.vy = sin(ang) * 560 * sp
			elif e.atk == "photos":
				for k in 9:
					var px := jclamp(pcx + (k - 4) * 62 + R(-14, 14), e.min_x - 40, e.max_x + 280)
					lv.proj.append({kind = "photo", x = px, y = e.top - 470, vx = 0.0, vy = 0.0, t = -(0.75 + (k % 3) * 0.28 + R(0, 0.2)), gy = e.top, spin = R(-1, 1)})
				e.state = "idle"; e.cd = 2.0
			elif e.atk == "volley":
				_boss_volley(e, pcx)
				if e.phase >= 2 and not e.get("twice", false):
					e.twice = true; e.t = 0.65 / sp - 0.32
				else:
					e.twice = false; e.state = "idle"; e.cd = 1.5
			else:
				for s2 in [-90, 90]:
					var sx := jclamp(ecx + s2, e.min_x, e.max_x + 200)
					lv.enemies.append({type = "smoke", x = sx, y = e.top - 40, w = 24, h = 40, hp = 30.0, max = 30.0, vx = 0.0, vy = 0.0, face = -dir, state = "chase", t = 0.0, cd = 1.0,
						min_x = e.min_x - 20, max_x = e.max_x + 220, flash = 0.0, kb_t = 0.0, anim = 0.0, dead = false})
					puff(sx + 12, e.top - 20, 16, Color(0.27, 0.16, 0.35, 0.9), 100, -60, 5, 0.7)
				e.state = "idle"; e.cd = 1.7
	elif e.state == "dive":
		e.x += e.vx * dt; e.y += e.vy * dt
		if _ov({x = e.x + 8, y = e.y + 10, w = e.w - 16, h = e.h - 10}, P):
			hurt(ecx, "Crushed by the Great Afreet", 34)
		if e.y + e.h >= e.top:
			e.y = e.top - e.h; e.vx = 0.0; e.vy = 0.0; e.state = "stunned"; e.t = 0.0
			sfx("boom")
			shake(13); rumble(0.9, 0.6, 300)
			puff(ecx, e.top, 30, "#c8aa82", 260, 100, 5, 0.7)
			if P.ground and absf(pcx - ecx) < 170 and absf(P.y + P.H - e.top) < 12:
				hurt(ecx, "Knocked down by the shockwave", 22)
		return
	elif e.state == "stunned":
		e.vx = 0.0
		if e.t > 1.4: e.state = "rise"; e.t = 0.0
	elif e.state == "rise":
		e.y = lerpf(e.y, e.home_y, dt * 3)
		if e.t > 0.8: e.state = "idle"; e.cd = 1.1
	e.x = jclamp(e.x + e.vx * dt, e.min_x, e.max_x)

func _boss_volley(e: Dictionary, pcx: float) -> void:
	var n := 7 if e.phase >= 2 else 5
	var cx: float = e.x + e.w / 2.0
	var cy: float = e.y + 40
	var base := atan2(nour.y + 16 - cy, pcx - cx)
	for k in n:
		var ang := base + (k - (n - 1) / 2.0) * 0.17
		lv.proj.append({kind = "fire", x = cx, y = cy, vx = cos(ang) * 240, vy = sin(ang) * 240, t = 0.0})

# ---------------------------------------------------------------- projectiles, rings, orbs (updProj)

func _upd_proj(dt: float) -> void:
	var P := nour
	var hb := {x = P.x + 3, y = P.y + 4, w = P.W - 6, h = P.H - 6}
	for p in lv.proj:
		if p.get("dead", false):
			continue
		p.t += dt
		match p.kind:
			"workshop_throw":
				_update_gear_throw(p, dt)
			"fire":
				if p.t < 0.0:
					continue
				p.vy += p.get("gravity", 0.0) * dt
				p.x += p.vx * dt; p.y += p.vy * dt
				if randf() < 0.5:
					parts.append({x = p.x, y = p.y, vx = R(-20, 20), vy = R(-40, 0), g = 0.0, life = 0.3, max = 0.3, col = Color("ffb347"), s = 3.0})
				if _ov(hb, {x = p.x - 6, y = p.y - 6, w = 12, h = 12}):
					p.dead = true; hurt(p.x, p.get("cause", "Burned by a possessed lantern"), p.get("damage", 14))
				if p.t > 3.5 or _in_wall(p.x, p.y) or (lv.get("event", "") == "rain" and p.t > 0.9):   # in the rain a fireball fizzles out early
					p.dead = true
					if lv.get("event", "") == "rain":
						puff(p.x, p.y, 6, "#e0e8f0", 50, -50, 3, 0.4)
			"spark":
				p.x += p.vx * dt
				if randf() < 0.7:
					parts.append({x = p.x, y = p.y - R(2, 12), vx = R(-30, 30), vy = R(-90, -20), g = 300.0, life = 0.25, max = 0.25, col = Color("bfefff"), s = 2.0})
				if _ov(hb, {x = p.x - 7, y = p.y - 14, w = 14, h = 14}):
					p.dead = true; hurt(p.x, "Zapped by a spark afreet", 12)
				var gt := _ground_top(p.x, p.y - 6, p.y + 6)
				if p.t > 2.4 or absf(gt - p.y) > 8 or room.tile_at(p.x + signf(p.vx) * 6, p.y - 8) == "#" or _in_wall(p.x, p.y - 8):
					p.dead = true
					puff(p.x, p.y - 6, 6, "#bfefff", 90, 100, 2, 0.3)
			"dive":   # a haunted pigeon from the tower: it climbs, then dives along a line it picks then (roll or jump aside)
				if p.t < 0:
					continue
				if p.t < 0.35:
					p.vy = lerpf(p.vy, -60.0, dt * 4); p.vx *= 0.98
				else:
					if not p.get("locked", false):   # it picks its line once, when the dive starts: step out of it
						p.locked = true
						p.aim = atan2(P.y + 14 - p.y, P.x + 10 - p.x)
						sfx("tell", 0.6)
					var spd := 380.0
					p.vx = lerpf(p.vx, cos(p.aim) * spd, dt * 6); p.vy = lerpf(p.vy, sin(p.aim) * spd, dt * 6)
				p.x += p.vx * dt; p.y += p.vy * dt
				if _ov(hb, {x = p.x - 6, y = p.y - 5, w = 12, h = 10}):
					p.dead = true; hurt(p.x, "Pecked by a haunted pigeon", 10)
					puff(p.x, p.y, 8, "#d8d8e0", 100, 60, 2, 0.4)
				elif p.t > 2.4 or _in_wall(p.x, p.y) or room.tile_at(p.x, p.y) == "#":
					p.dead = true
					puff(p.x, p.y, 6, "#d8d8e0", 80, 60, 2, 0.3)
			"lamp":   # El-Ghaffir's thrown lantern: an arc, then a pool of fire where it lands
				p.vy += 900 * dt; p.x += p.vx * dt; p.y += p.vy * dt
				if _ov(hb, {x = p.x - 7, y = p.y - 7, w = 14, h = 14}):
					p.dead = true; hurt(p.x, "Hit by the watchman's lantern", 14)
				var gl := _ground_top(p.x, p.y - 8, p.y + 8)
				if p.vy > 0 and absf(gl - p.y) < 10:
					p.dead = true
					sfx("fire")
					puff(p.x, gl - 6, 14, "#ffb347", 140, 100, 3, 0.5)
					lv.proj.append({kind = "pool", x = p.x, y = gl, t = 0.0})
				elif p.t > 3:
					p.dead = true
			"mist":   # En-Nadaha's veil: a wave of river mist along the roof. Jump it.
				p.x += p.vx * dt
				if randf() < 0.8:
					parts.append({x = p.x + R(-10, 10), y = p.y - R(0, 24), vx = R(-20, 20), vy = R(-40, -10), g = 0.0, life = 0.5, max = 0.5, col = Color(0.75, 0.85, 0.95, 0.6), s = 4.0})
				if _ov(hb, {x = p.x - 12, y = p.y - 26, w = 24, h = 26}):
					p.dead = true; hurt(p.x, "Swept away by En-Nadaha's mist", 12)
				if p.t > 2.2 or room.tile_at(p.x + signf(p.vx) * 10, p.y - 10) == "#" or absf(_ground_top(p.x, p.y - 8, p.y + 8) - p.y) > 10:
					p.dead = true
			"ripple":   # a ring on the roof, then a column of river water shoots up
				if p.t > 0.8 and p.t < 1.25 and _ov(hb, {x = p.x - 14, y = p.y - 96, w = 28, h = 96}):
					hurt(p.x, "Pulled under by En-Nadaha's water", 16)
				if p.t > 0.8 and not p.get("up", false):
					p.up = true
					sfx("land", 0.8)
					for k in 10:
						parts.append({x = p.x + R(-10, 10), y = p.y - R(0, 90), vx = R(-60, 60), vy = R(-160, -40), g = 500.0, life = 0.6, max = 0.6, col = Color("9fd8ff"), s = 3.0})
				if p.t > 1.4:
					p.dead = true
			"pool":
				if randf() < 0.6:
					parts.append({x = p.x + R(-34, 34), y = p.y - 2, vx = R(-10, 10), vy = R(-90, -40), g = 0.0, life = 0.4, max = 0.4, col = Color("ffb347"), s = 3.0})
				if p.t > 0.25 and _ov(hb, {x = p.x - 36, y = p.y - 14, w = 72, h = 14}):
					hurt(p.x, "Burned by the watchman's lantern", 8)
				if p.t > 3.2:
					p.dead = true
			"photo":
				if p.t < 0:
					continue
				p.vy = minf(430, p.vy + 900 * dt); p.y += p.vy * dt; p.x += sin(p.t * 7 + p.spin * 3) * 40 * dt
				if _ov(hb, {x = p.x - 9, y = p.y - 11, w = 18, h = 22}):
					p.dead = true; hurt(p.x, "Buried under old photographs", 12)
				if p.y >= p.gy - 8:
					p.dead = true; puff(p.x, p.gy - 4, 6, Color(0.94, 0.9, 0.82, 0.9), 90, -40, 2.5, 0.4)
			"ring":
				if p.t < 0:
					continue
				p.x += p.vx * dt; p.y += p.vy * dt + sin(p.t * 4) * 12 * dt
				p.vx *= pow(0.55, dt); p.vy *= pow(0.4, dt); p.r = minf(15, p.r + dt * 10)
				if _ov(hb, {x = p.x - p.r, y = p.y - p.r, w = p.r * 2, h = p.r * 2}):
					p.dead = true; hurt(p.x, p.get("cause", "Choked by shisha smoke"), p.get("damage", 12))
				if p.t > 3.4:
					p.dead = true
			"rfire":
				p.x += p.vx * dt; p.y += p.vy * dt
				for e in lv.enemies:
					if e.dead or not _ov({x = p.x - 8, y = p.y - 8, w = 16, h = 16}, e):
						continue
					p.dead = true
					damage_enemy(e, 32 * mul(), signf(p.vx) * 220, true, T("RETURN TO SENDER", "رجّعتهاله!"))
					break
				if p.t > 2:
					p.dead = true
			"slip":
				p.spin += dt * 22
				if not p.ret:
					p.vx -= signf(p.vx) * 1100 * dt
					if absf(p.vx) < 40 or p.t > 0.7:
						p.ret = true; p.hit.clear()
					p.x += p.vx * dt
				else:
					var tx: float = P.x + 10
					var ty: float = P.y + 14
					var ang := atan2(ty - p.y, tx - p.x)
					p.x += cos(ang) * 600 * dt; p.y += sin(ang) * 600 * dt
					if Vector2(tx - p.x, ty - p.y).length() < 20 or p.t > 3:
						p.dead = true
				var hitbox := {x = p.x - 9, y = p.y - 6, w = 18, h = 12}
				_hit_animals(hitbox, SECONDS.slipper.dmg * mul(), p.hit)
				for e in lv.enemies:
					if e.dead or _has(p.hit, e) or not _ov(hitbox, e):
						continue
					p.hit.append(e)
					damage_enemy(e, SECONDS.slipper.dmg * mul(), signf(e.x - p.x if e.x != p.x else 1.0) * 130, false, "")
			"ball":
				p.spin += p.vx * dt / 6.0
				p.vy += 1200 * dt
				var nx: float = p.x + p.vx * dt
				if room.tile_at(nx + signf(p.vx) * 6, p.y) == "#" or _in_wall(nx + signf(p.vx) * 6, p.y):   # off a wall
					p.vx = -p.vx * 0.85; p.bounces += 1; p.hit.clear()
					sfx("land", 0.5)
				else:
					p.x = nx
				var prev_b: float = p.y + 6
				p.y += p.vy * dt
				var gt := _ground_top(p.x, prev_b, p.y + 6)
				if p.vy > 0 and p.y + 6 >= gt and prev_b <= gt + 10:   # off the floor
					p.y = gt - 6
					if p.vy > 120:
						p.bounces += 1; p.hit.clear()
						sfx("land", 0.4)
					p.vy = -p.vy * 0.62 if p.vy > 120 else 0.0
					p.vx *= 0.97
				var hitbox := {x = p.x - 6, y = p.y - 6, w = 12, h = 12}
				if _hit_animals(hitbox, SECONDS.ball.dmg * mul(), p.hit):
					p.vy = -260.0; p.vx *= 0.85
				for e in lv.enemies:
					if e.dead or _has(p.hit, e) or not _ov(hitbox, e):
						continue
					p.hit.append(e)
					p.hitn += 1
					damage_enemy(e, SECONDS.ball.dmg * mul(), signf(p.vx if p.vx != 0 else 1.0) * 220, false, "")
					p.vy = -260.0; p.vx *= 0.85
					if p.hitn >= 3 and main and main.has_method("_ach"):
						main._ach("golazo")
				if p.t > 2.6 or p.bounces > 5 or p.y > room.bounds.y1 + 60:
					p.dead = true
					puff(p.x, p.y, 6, "#f4f0e6", 60, 0, 2, 0.3)
			"qulla":
				p.vy += 1200 * dt; p.x += p.vx * dt; p.y += p.vy * dt; p.spin += dt * 9
				var hitbox := {x = p.x - 7, y = p.y - 7, w = 14, h = 14}
				var q_hit := _wildlife_overlap(hitbox)
				for e in lv.enemies:
					if not e.dead and _ov(hitbox, e):
						q_hit = true
						break
				if not q_hit:
					for s in lv.solids:
						if p.x > s.x and p.x < s.x + s.w and p.y > s.y and p.y < s.y + s.h + 4:
							q_hit = true
							break
				if p.t > 1.4 or q_hit or _in_wall(p.x, p.y):
					p.dead = true
					sfx("crate", 1.2)
					for k in 16:   # the splash
						parts.append({x = p.x, y = p.y, vx = R(-180, 180), vy = R(-280, -60), g = 900.0, life = 0.6, max = 0.6, col = Color("8fd0ff") if k % 3 else Color("c8a070"), s = 3.0})
					for q in lv.proj:   # water puts out fire
						if q.kind in ["fire", "lamp"] and Vector2(q.x - p.x, q.y - p.y).length() < 110:
							q.dead = true
							puff(q.x, q.y, 6, "#e0f0ff", 60, -40, 3, 0.4)
					_hit_animals_in_radius(Vector2(p.x, p.y), 80.0, SECONDS.qulla.dmg * mul())
					for e in lv.enemies:
						if e.dead:
							continue
						if Vector2(e.x + e.w / 2.0 - p.x, e.y + e.h / 2.0 - p.y).length() < 80:
							damage_enemy(e, SECONDS.qulla.dmg * mul(), signf(e.x + e.w / 2.0 - p.x if e.x + e.w / 2.0 != p.x else 1.0) * 180, false, "")
							if not e.dead:
								e.slow = 3.0
								e.burn = 0.0
							if e.type == "lantern" and not e.dead:   # a soaked lantern sputters
								e.cd = maxf(e.cd, 2.5)
			"crack":
				p.vy += 1200 * dt; p.x += p.vx * dt; p.y += p.vy * dt
				if randf() < 0.7:
					parts.append({x = p.x, y = p.y, vx = R(-30, 30), vy = R(-30, 30), g = 0.0, life = 0.25, max = 0.25, col = Color("ffe08a"), s = 2.0})
				var hitbox := {x = p.x - 5, y = p.y - 5, w = 10, h = 10}
				var hit_e := _wildlife_overlap(hitbox)
				for e in lv.enemies:
					if not e.dead and _ov(hitbox, e):
						hit_e = true
						break
				var hit_g := false
				for s in lv.solids:
					if p.x > s.x and p.x < s.x + s.w and p.y > s.y:
						hit_g = true
						break
				if p.t > 1.1 or hit_e or hit_g:
					p.dead = true
					shake(9); rumble(0.5, 0.5, 180)
					sfx("boom")
					puff(p.x, p.y, 26, "#ffb347", 220, 150, 4, 0.6)
					puff(p.x, p.y, 14, "#ff5f6d", 160, 100, 3, 0.5)
					for s in lv.solids.duplicate():
						if s.get("crack", false) and Vector2(s.x + 15 - p.x, s.y + 15 - p.y).length() < 90:
							hit_crack(s, 9)
					_hit_animals_in_radius(Vector2(p.x, p.y), 85.0, SECONDS.cracker.dmg * mul())
					for e in lv.enemies:
						if e.dead:
							continue
						var d := Vector2(e.x + e.w / 2.0 - p.x, e.y + e.h / 2.0 - p.y).length()
						if d < 85:
							damage_enemy(e, SECONDS.cracker.dmg * mul(), signf(e.x + e.w / 2.0 - p.x if e.x + e.w / 2.0 != p.x else 1.0) * 320, true, "")
	# Teta's flock: each pigeon flies straight on and hits every afreet it passes once
	for p in lv.proj:
		if p.get("dead", false) or p.kind != "flock":
			continue
		p.t += dt
		if p.t < 0:
			continue
		p.x += p.vx * dt
		p.y += sin(p.t * 9 + p.ph) * 40 * dt
		var hitbox := {x = p.x - 8, y = p.y - 6, w = 16, h = 12}
		_hit_animals(hitbox, SKILLS.flock.dmg * mul(), p.hit)
		for e in lv.enemies:
			if e.dead or _has(p.hit, e):
				continue
			if _ov(hitbox, e):
				p.hit.append(e)
				damage_enemy(e, SKILLS.flock.dmg * mul(), signf(p.vx) * 160, false, "")
				for k in 3:
					parts.append({x = p.x, y = p.y, vx = R(-60, 60), vy = R(-80, 0), g = 200.0, life = 0.6, max = 0.6, col = Color("e8e8f0"), s = 2.0})
		if p.t > 1.6:
			p.dead = true
	# homing sparks (the bolts skill)
	for p in lv.proj:
		if p.get("dead", false) or p.kind != "bolt":
			continue
		p.t += dt
		if p.t < 0:
			continue
		var target := _bolt_target(Vector2(p.x, p.y))
		var target_box: Dictionary = target.get("box", {})
		if not target_box.is_empty() and p.t > 0.12:
			var ang := atan2(target_box.y + target_box.h / 2.0 - p.y, target_box.x + target_box.w / 2.0 - p.x)
			var spd := minf(720, 300 + p.t * 900)
			p.vx = lerpf(p.vx, cos(ang) * spd, dt * 7); p.vy = lerpf(p.vy, sin(ang) * spd, dt * 7)
		else:
			p.vy += 200 * dt
		p.x += p.vx * dt; p.y += p.vy * dt
		if randf() < 0.8:
			parts.append({x = p.x, y = p.y, vx = R(-20, 20), vy = R(-20, 20), g = 0.0, life = 0.3, max = 0.3, col = Color("bfe9ff"), s = 2.5})
		var hitbox := {x = p.x - 6, y = p.y - 6, w = 12, h = 12}
		if not target_box.is_empty() and _ov(hitbox, target_box):
			p.dead = true
			if target.group.is_empty():
				damage_enemy(target.actor, SKILLS.bolts.dmg * mul(), signf(p.vx if p.vx != 0 else 1.0) * 120, false, "")
			else:
				_damage_animal(target.actor, target.group, SKILLS.bolts.dmg * mul())
			puff(p.x, p.y, 8, "#bfe9ff", 120, 0, 3, 0.4)
		elif _hit_animals(hitbox, SKILLS.bolts.dmg * mul(), []):
			p.dead = true
		if p.t > 2.4:
			p.dead = true
	lv.proj = lv.proj.filter(func(p): return not p.get("dead", false))
	for f in lv.fx:
		f.t += dt
		f.r = lerpf(f.r, f.max, dt * 9)
	lv.fx = lv.fx.filter(func(f): return f.t < 0.5)
	# noor orbs fly to Sotouhy
	for o in lv.orbs:
		o.t += dt
		if o.t < 0.45:
			o.vy += 700 * dt; o.x += o.vx * dt; o.y += o.vy * dt
		else:
			var tx: float = P.x + 10
			var ty: float = P.y + 14
			var ang := atan2(ty - o.y, tx - o.x)
			var spd: float = 320 + o.t * 400
			o.x += cos(ang) * spd * dt; o.y += sin(ang) * spd * dt
			if Vector2(tx - o.x, ty - o.y).length() < 16:
				o.got = true
				P.noor += 1
				sfx("orb", 0.6)
				P.mana = minf(P.mana_max, P.mana + float(o.get("mana", 2)))
	lv.orbs = lv.orbs.filter(func(o): return not o.get("got", false))

func _bolt_target(origin: Vector2) -> Dictionary:
	var target := {}
	var nearest := 520.0 * 520.0
	for enemy in lv.enemies:
		if enemy.dead:
			continue
		var distance := origin.distance_squared_to(Vector2(enemy.x + enemy.w * 0.5, enemy.y + enemy.h * 0.5))
		if distance < nearest:
			nearest = distance
			target = {actor = enemy, box = enemy, group = ""}
	for group in WILDLIFE_GROUPS:
		for animal in lv.get(group, []):
			if animal.get("defeated", false):
				continue
			var box := _animal_box(animal, group != "dogs")
			var distance := origin.distance_squared_to(Vector2(box.x + box.w * 0.5, box.y + box.h * 0.5))
			if distance < nearest:
				nearest = distance
				target = {actor = animal, box = box, group = group}
	return target

func _update_gear_throw(p: Dictionary, dt: float) -> void:
	p.vy += 980.0 * dt
	p.x += p.vx * dt
	p.y += p.vy * dt
	var hit := _in_wall(p.x, p.y)
	for solid in lv.solids:
		if Rect2(solid.x, solid.y, solid.w, solid.h + 4).has_point(Vector2(p.x, p.y)):
			hit = true
			break
	for enemy in lv.enemies:
		if not enemy.dead and _ov({x = p.x - 6, y = p.y - 6, w = 12, h = 12}, enemy):
			hit = true
			break
	if hit or p.t > 1.5 or _wildlife_overlap({x = p.x - 6, y = p.y - 6, w = 12, h = 12}):
		p.dead = true
		_gear_impact(p.id, Vector2(p.x, p.y))

func _gear_impact(id: String, center: Vector2, excluded: Dictionary = {}) -> void:
	var gear: Dictionary = WorkshopGear.GEAR[id]
	var radius: float = gear.get("radius", 65.0)
	var color := Color(gear.col)
	lv.fx.append({kind = "ring", x = center.x, y = center.y, r = 5.0, max = radius, t = 0.0, col = color})
	var impact_particles := 14
	var gravity := 220.0
	match id:
		"molotov": gravity = -140.0
		"pepsi": gravity = -55.0
		"bricks": gravity = 440.0
	puff(center.x, center.y, impact_particles, gear.col, 150, gravity, 3, 0.44)
	_hit_animals_in_radius(center, radius, float(gear.dmg) * mul())
	if id == "kanzaya":
		puff(center.x, center.y, 11, "#e0e4e5", 200, 90, 2, 0.45)
		sfx("crate", 1.35)
	for enemy in lv.enemies:
		var offset := Vector2(enemy.x + enemy.w / 2.0, enemy.y + enemy.h / 2.0) - center
		if enemy.dead or is_same(enemy, excluded) or offset.length_squared() > radius * radius:
			continue
		var damage: float = float(gear.dmg)
		damage_enemy(enemy, damage * mul(), signf(offset.x) * (360 if id == "bricks" else 155), false, "")
		if not enemy.dead:
			if id == "molotov":
				enemy.burn = maxf(enemy.get("burn", 0.0), 3.2)
			elif id in ["pepsi", "thread_spool"] and not is_boss(enemy):
				enemy.slow = maxf(enemy.get("slow", 0.0), 1.2)

func _in_wall(x: float, y: float) -> bool:
	for s in lv.solids:
		if s.get("wall", false) and x > s.x and x < s.x + s.w and y > s.y and y < s.y + s.h:
			return true
	return false

func _upd_parts(dt: float) -> void:
	for fw in fireworks:   # match-night fireworks: each one bursts when its time comes
		fw.t -= dt
		if fw.t <= 0:
			for k in 40:
				var a := k / 40.0 * TAU
				var sp := R(110, 190)
				parts.append({x = fw.x, y = fw.y, vx = cos(a) * sp, vy = sin(a) * sp, g = 90.0, life = R(1.1, 1.7), max = 1.7, col = fw.col, s = 4.0, glow = true})
			for k in 10:   # a white core
				parts.append({x = fw.x, y = fw.y, vx = R(-50, 50), vy = R(-50, 50), g = 40.0, life = 0.5, max = 0.5, col = Color("fff6e0"), s = 5.0})
	fireworks = fireworks.filter(func(fw): return fw.t > 0)
	for p in parts:
		p.life -= dt
		p.vy += p.g * dt
		p.x += p.vx * dt
		p.y += p.vy * dt
	parts = parts.filter(func(p): return p.life > 0)
	if parts.size() > 600:   # a cap, so a big fight can't pile up particles
		parts = parts.slice(parts.size() - 600)
	for f in floaters:
		f.t -= dt
		f.y -= 40 * dt
	floaters = floaters.filter(func(f): return f.t > 0)

# ---------------------------------------------------------------- drawing

func _sprite(sheet: String, f: int, cx: float, by: float, flip: bool, col := Color.WHITE, sprite_scale := 1.0) -> void:
	var sz: Array = SHEET[sheet]
	var w: float = sz[0] * 2 * sprite_scale
	var h: float = sz[1] * 2 * sprite_scale
	var r := Rect2(cx - w / 2, by - h, w, h)
	var src := Rect2(f * sz[0], 0, sz[0], sz[1])
	if flip:
		draw_set_transform(Vector2(cx * 2, 0), 0, Vector2(-1, 1))
		draw_texture_rect_region(sheets[sheet], r, src, col)
		draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	else:
		draw_texture_rect_region(sheets[sheet], r, src, col)

class Room2:
	static func ell_pts(c: Vector2, rx: float, ry: float) -> PackedVector2Array:
		var p := PackedVector2Array()
		for i in 12:
			p.append(c + Vector2(cos(i * TAU / 12) * rx, sin(i * TAU / 12) * ry))
		return p

func _draw() -> void:
	if lv.is_empty():
		return
	var t: float = nour.time if nour else 0.0
	_draw_tags(t)
	_draw_door_signs(t)
	_draw_express(t)
	_draw_cats(t)
	_draw_arena(t)
	_draw_gas(t)
	_draw_props(t)
	# dogs (drawDog on the web)
	for g in lv.dogs:
		if main == null or absf(g.x - main.cam_tl.x - 480) < 700:
			if not g.get("defeated", false):
				_draw_dog(g, t)
	var supply: Dictionary = lv.get("shift_pickup", {})
	if not supply.is_empty():
		var box := Rect2(supply.x + 4, supply.y + 7, 30, 24)
		draw_rect(box, Color("254435"))
		draw_rect(box, Color("96ecb8"), false, 2)
		draw_line(box.get_center() - Vector2(6, 0), box.get_center() + Vector2(6, 0), Color("96ecb8"), 2)
		draw_line(box.get_center() - Vector2(0, 6), box.get_center() + Vector2(0, 6), Color("96ecb8"), 2)
	# teas, items, orbs
	for te in lv.teas:
		if not te.taken:
			draw_texture_rect_region(tex_icons, Rect2(te.x - 14, te.y - 16 + sin(t * 3 + te.x) * 2, 28, 28), Rect2(10 * 14, 0, 14, 14))
	for it in lv.items:
		if it.gone:
			continue
		var icon := _item_icon(it)
		var mk: String = it.get("mark", "")
		var pickup_col := Color("ffdd8a") if it.kind == "w" else (Color("7be8d9") if it.kind == "s" else Color("b7afff"))
		draw_circle(Vector2(it.x, it.y), 18, Color(Color(MARKS[mk].col) if mk != "" else pickup_col, 0.18 + 0.08 * sin(t * 5)))
		var base := Vector2(it.x, it.y + 17)
		draw_line(base - Vector2(9, 0), base + Vector2(9, 0), Color("1a1423"), 5)
		draw_line(base - Vector2(7, 0), base + Vector2(7, 0), pickup_col, 2)
		if it.kind == "s":
			draw_line(base - Vector2(4, 3), base + Vector2(4, 3), pickup_col, 2)
		elif it.kind != "w":
			draw_line(base - Vector2(0, 4), base + Vector2(0, 4), pickup_col, 2)
		if mk != "":
			draw_arc(Vector2(it.x, it.y), 20 + sin(t * 4) * 2, t * 2, t * 2 + 4.2, 16, Color(MARKS[mk].col), 2)
		if WorkshopGear.GEAR.has(it.id):
			WorkshopGear.draw_icon(self, it.id, Vector2(it.x, it.y + sin(t * 3) * 2), 3.0)
		elif icon >= 100:   # Godot-only icons (sprites/icons_godot.png)
			draw_texture_rect_region(tex_icons2, Rect2(it.x - 14, it.y - 14 + sin(t * 3) * 2, 28, 28), Rect2((icon - 100) * 14, 0, 14, 14))
		elif icon >= 0:
			draw_texture_rect_region(tex_icons, Rect2(it.x - 14, it.y - 14 + sin(t * 3) * 2, 28, 28), Rect2(icon * 14, 0, 14, 14))
		else:
			draw_rect(Rect2(it.x - 10, it.y - 10, 20, 20), Color("2a6fd6"))
	for o in lv.orbs:
		draw_circle(Vector2(o.x, o.y), 4, Color("9fe8ff"))
		if o.get("mana", 0) > 0:
			draw_arc(Vector2(o.x, o.y), 7, 0, TAU, 12, Color("a193ff"), 2)
	var sd: Dictionary = lv.get("side", {})   # Mona's side order (Godot only): the parcel, then a box over the kiosk it goes to
	if not sd.is_empty() and not sd.done:
		var px: float = sd.x
		var py: float = sd.y + sin(t * 3) * 2
		if sd.got:
			var tk: Dictionary = lv.kiosks[sd.k]
			px = tk.x + 30; py = tk.y - 26 + sin(t * 4) * 4
			draw_colored_polygon(PackedVector2Array([Vector2(px - 6, py + 12), Vector2(px + 6, py + 12), Vector2(px, py + 20)]), Color("ff9f43"))
		else:
			draw_circle(Vector2(px, py), 20, Color(1, 0.62, 0.26, 0.16 + 0.08 * sin(t * 5)))
		draw_rect(Rect2(px - 10, py - 8, 20, 16), Color("2a1e22"))
		draw_rect(Rect2(px - 9, py - 7, 18, 14), Color("c8894a"))
		draw_rect(Rect2(px - 1.5, py - 7, 3, 14), Color("ff5f6d"))
		draw_rect(Rect2(px - 9, py - 1.5, 18, 3), Color("ff5f6d"))
		draw_rect(Rect2(px + 2, py + 2, 5, 3), Color("f4ecd8"))
	var hx: Dictionary = lv.get("hex", {})   # the hexed parcel (Godot round 23): a dark parcel, an eye seal, violet smoke
	if not hx.is_empty() and not hx.open:
		var hy: float = hx.y + sin(t * 2) * 2
		draw_circle(Vector2(hx.x, hy), 24 + sin(t * 3) * 3, Color(0.45, 0.2, 0.8, 0.14))
		for k in 4:
			var q := fmod(t * 0.6 + k * 0.25, 1.0)
			draw_circle(Vector2(hx.x + sin(t * 2 + k * 1.7) * 8, hy - 8 - q * 28), 3.5 * (1.0 - q) + 1, Color(0.6, 0.35, 1.0, 0.5 * (1.0 - q)))
		draw_rect(Rect2(hx.x - 12, hy - 9, 24, 18), Color("120a1c"))
		draw_rect(Rect2(hx.x - 11, hy - 8, 22, 16), Color("3a2350"))
		draw_line(Vector2(hx.x - 11, hy - 8), Vector2(hx.x + 11, hy + 8), Color("8a6a50"), 1.5)
		draw_line(Vector2(hx.x + 11, hy - 8), Vector2(hx.x - 11, hy + 8), Color("8a6a50"), 1.5)
		draw_circle(Vector2(hx.x, hy), 5, Color("c89bff"))
		draw_circle(Vector2(hx.x, hy), 2, Color("1a0a2a"))
	# pigeons on the huts (drawPerch) and flying flocks (drawBird)
	for b in lv.get("perch", []):
		if b.get("defeated", false):
			continue
		var X := roundf(b.x / 2) * 2
		var Y := roundf(b.y / 2) * 2
		draw_rect(Rect2(X - 4, Y - 6, 8, 5), Color("9a9ca8"))
		if not b.get("st", 0):
			draw_rect(Rect2(X + (3 if sin(b.t * 2) > 0.6 else 2), Y - 9, 3, 3), Color("5a5c6a")); draw_rect(Rect2(X + 5, Y - 8, 1, 1), Color("e0a050"))
		else:
			var up := sin(b.t * 30) > 0
			var wc := Color("5a5c6a")
			draw_rect(Rect2(X - 7, Y - (11 if up else 4), 5, 6 if up else 3), wc); draw_rect(Rect2(X + 2, Y - (11 if up else 4), 5, 6 if up else 3), wc)
			draw_rect(Rect2(X + (3 if b.vx > 0 else -6), Y - 8, 3, 3), wc)
	for b in lv.get("birds", []):
		if b.get("defeated", false):
			continue
		if not b.get("active", false):
			continue
		var d := -1.0 if b.vx < 0 else 1.0
		var o := Vector2(b.x, b.y)
		var fl := sin(b.phase)
		draw_colored_polygon(Room2.ell_pts(o, 8, 4.5), Color("8f93a3"))
		draw_circle(o + Vector2(7 * d, -3), 3.2, Color("8f93a3"))
		draw_rect(Rect2(o.x + (9.5 if d > 0 else -12.5), o.y - 3.5, 3, 1.5), Color("e8a33a"))
		draw_line(o + Vector2(2 * d, -1), o + Vector2(-8 * d, -1 - fl * 11), Color("6f7383"), 3)
	# enemies (only the ones near the screen)
	var view := Rect2(main.cam_tl - Vector2(160, 160), Vector2(1280, 860)) if main else Rect2(-1e6, -1e6, 2e6, 2e6)
	var sv: Node = get_node_or_null("/root/Save") if is_inside_tree() else null
	var tells: bool = sv == null or sv.settings.get("tells", true)
	var cb: bool = sv != null and sv.settings.get("cb", false)
	var soft_flash: bool = sv != null and sv.settings.get("flash", false)
	_draw_shadows(view)
	for e in lv.enemies:
		if e.dead or not view.has_point(Vector2(e.x, e.y)):
			continue
		if e.get("practice_dummy", false):
			var center := Vector2(e.x + e.w / 2.0, e.y + e.h / 2.0)
			draw_rect(Rect2(center.x - 4, center.y, 8, 29), Color("714931"))
			draw_circle(center, 23, Color("392437"))
			draw_circle(center, 19, Color("fff0bb") if e.flash > 0.0 else Color("daaa66"))
			draw_arc(center, 13, 0.0, TAU, 18, Color("862f45"), 3)
			draw_circle(center, 5, Color("862f45"))
			continue
		var col := (Color(1.6, 1.5, 1.4) if soft_flash() else Color(3, 3, 3)) if e.flash > 0 else (Color(1.25, 1.1, 0.7) if e.get("elite", false) else Color.WHITE)
		var a: float = e.anim
		var f := 0
		match e.type:
			"smoke":
				f = (4 + int(t * 12) % 2) if e.state == "wind" else (6 if e.state == "lunge" else int(a * 5) % 4)
			"lantern":
				f = 2 if e.state == "wind" else int(t * 6) % 2
			"shisha":
				f = 4 if e.state == "wind" else (5 if e.state == "blow" else int(a * 4) % 4)
			"ghoul":
				f = 4 if e.state == "wind" else (5 if e.state == "slam" else int(a * 4) % 4)
			"boss":
				f = (4 if e.state == "wind" else (5 if e.state == "dive" else (6 if e.state in ["stunned", "rise"] else int(a * 3) % 4))) + (7 if e.phase >= 2 else 0)
		if e.type in ["district", "finale"]:
			preload("res://scripts/district_afareet.gd").draw(self, e)
		elif RoamingAfareet.SPEC.has(e.type):
			RoamingAfareet.draw(self, e)
		elif e.type == "kite":
			_draw_kite(e, t)
		elif e.type == "spark":
			_draw_spark(e, t)
		elif e.type == "wraith":
			_draw_wraith(e, t)
		elif e.type == "watch":
			_draw_watch(e, t)
		elif e.type == "dish":
			_draw_dish(e, t)
		elif e.type == "rigl":
			_draw_rigl(e, t)
		elif e.type == "tower":
			_draw_tower(e, t)
		elif e.type == "tuktuk":
			_draw_tuktuk(e, t)
		elif e.type == "nadaha":
			_draw_nadaha(e, t)
		else:
			var by: float = e.y + e.h + (4 if e.type == "lantern" else 2)
			if e.get("ardi", false) and e.state == "rise":
				# Scale the emergence in place so the feet stay planted at the crack.
				var reveal := clampf(e.t / 0.65, 0.0, 1.0)
				draw_set_transform(Vector2(0, by * (1.0 - reveal)), 0, Vector2(1.0, maxf(0.05, reveal)))
			_draw_enemy_motion(e, t)
			if e.type == "lantern":
				by += sin(t * 5.5 + a) * 3.0
			_sprite(e.type, f, e.x + e.w / 2.0, by, e.type != "lantern" and e.face < 0, col, 1.35 if e.get("antel", false) else 1.0)
		if e.get("ardi", false):
			draw_set_transform(Vector2.ZERO)
			_draw_ardi(e, t)
		if e.get("burn", 0.0) > 0:
			draw_circle(Vector2(e.x + e.w / 2.0, e.y + e.h / 2.0), maxf(e.w, e.h) * 0.6, Color(1, 0.55, 0.2, 0.15 + 0.08 * sin(t * 20)))
		if e.get("elite", false):
			_draw_elite_badge(e)
		if tells and is_boss(e) and e.state in ["rec", "stunned"]:
			var width := maxf(8.0, e.w * 0.28)
			var foot := Vector2(e.x + e.w * 0.5, e.y + e.h - 2)
			for side in [-1, 1]:
				var outer := foot + Vector2(side * width, 0)
				draw_line(outer, outer + Vector2(-side * 6, 0), Color("d7edf5"), 2)
				draw_line(outer, outer - Vector2(0, 4), Color("d7edf5"), 2)
		if freeze > 0 and not is_boss(e) or e.get("stun", 0.0) > 0:   # stopped to watch the goal, or dazzled: little stars
			for k in 3:
				var sa: float = t * 5 + k * TAU / 3
				draw_circle(Vector2(e.x + e.w / 2.0 + cos(sa) * 10, e.y - 6 + sin(sa) * 3), 2, Color("ffd36b"))
		if tells and cb and e.state == "wind":   # colour-blind friendly: a white ring as well as the !
			var pulse := 0.0 if soft_flash else sin(t * 18) * 2.0
			draw_arc(Vector2(e.x + e.w / 2.0, e.y + e.h / 2.0), maxf(e.w, e.h) * 0.75 + pulse, 0, TAU, 20, Color(1, 1, 1, 0.85), 2)
		if tells and e.type == "boss" and e.state == "wind" and e.get("atk") == "dive" and e.has("dive_target"):
			var ring := Vector2(e.dive_target, e.top - 2.0)
			draw_line(ring - Vector2(170, 0), ring + Vector2(170, 0), Color("df875e"), 3)
			for tick in [-170, -85, 0, 85, 170]:
				var mark := ring + Vector2(tick, 0)
				draw_line(mark, mark - Vector2(0, 7), Color("ffe3a4"), 2)
		if tells and e.state == "wind":   # attack warning: a ! that pops over the afreet (Settings → Attack warnings)
			var wx: float = e.x + e.w / 2.0
			var wy: float = e.y - (24 if e.get("elite", false) else 14) - minf(e.t * 40, 4)
			var pop := 1.4 if soft_flash else 1.4 + maxf(0.0, 0.15 - e.t) * 4
			draw_line(Vector2(wx - 11, wy + 9), Vector2(wx + 11, wy + 9), Color("2b1630"), 4)
			draw_line(Vector2(wx - 8, wy + 9), Vector2(wx + 8, wy + 9), Color("ffe3a4"), 2)
			draw_set_transform(Vector2(wx, wy), 0, Vector2(pop, pop))
			draw_colored_polygon(PackedVector2Array([Vector2(0, -10), Vector2(8, 4), Vector2(-8, 4)]), Color("1a1222"))
			draw_colored_polygon(PackedVector2Array([Vector2(0, -8), Vector2(6, 3), Vector2(-6, 3)]), Color("ffd36b"))
			draw_rect(Rect2(-1, -5, 2, 5), Color("1a1222")); draw_rect(Rect2(-1, 1, 2, 1.5), Color("1a1222"))
			draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
			if e.type == "watch":
				_draw_watch_warning(e, wx, wy - 28)
		if not is_boss(e) and e.hp < e.max:
			draw_rect(Rect2(e.x, e.y - 6, e.w, 3), Color(0, 0, 0, 0.5))
			draw_rect(Rect2(e.x, e.y - 6, e.w * maxf(0, e.hp / e.max), 3), Color("f0e442") if cb else Color("ff5f6d"))

	_draw_pigeon(t)

func _draw_elite_badge(e: Dictionary) -> void:
	var center := Vector2(e.x + e.w * 0.5, e.y - 9)
	var ink := Color("1a1222")
	var gold := Color("ffd36b")
	draw_circle(center, 7, ink)
	match e.get("trait", ""):
		"quick":
			draw_polyline(PackedVector2Array([center + Vector2(-4, -3), center, center + Vector2(-4, 3)]), gold, 1.5)
			draw_polyline(PackedVector2Array([center + Vector2(0, -3), center + Vector2(4, 0), center + Vector2(0, 3)]), gold, 1.5)
		"armor":
			draw_colored_polygon(PackedVector2Array([center + Vector2(-4, -3), center + Vector2(4, -3), center + Vector2(3, 1), center + Vector2(0, 4), center + Vector2(-3, 1)]), gold)
		"fiery":
			draw_colored_polygon(PackedVector2Array([center + Vector2(-4, 2), center + Vector2(-2, -2), center + Vector2(0, 0), center + Vector2(2, -5), center + Vector2(4, 2), center + Vector2(0, 4)]), gold)
		_:
			draw_arc(center, 4, 0, TAU, 12, gold, 1.5)

func _draw_ardi(e: Dictionary, time: float) -> void:
	var feet := Vector2(e.x + e.w / 2.0, e.y + e.h)
	var reveal := clampf(e.t / 0.65, 0.0, 1.0) if e.state == "rise" else 1.0
	var mask := feet - Vector2(0, (e.h - 12.0) * reveal)
	draw_colored_polygon(PackedVector2Array([mask + Vector2(-14, -5), mask + Vector2(13, -4),
		mask + Vector2(9, 14), mask + Vector2(-10, 13)]), Color("72503f"))
	draw_line(mask - Vector2(9, -2), mask + Vector2(8, 2), Color("9ae3bc"), 3)
	if e.state in ["rise", "wind", "slam"]:
		var reach := 125.0 if e.state != "rise" else 42.0
		var accent := Color("eda778") if e.state == "wind" else Color("98d5ab")
		for side in [-1, 1]:
			draw_polyline(PackedVector2Array([feet, feet + Vector2(side * reach * 0.35, -3),
				feet + Vector2(side * reach * 0.62, -1), feet + Vector2(side * reach, -3)]), Color(accent, 0.72), 2)
		for i in 8:
			var mote := feet + Vector2((i - 3.5) * reach / 4.0, -4.0 - fposmod(time * 32.0 + i * 7.0, 22.0))
			draw_circle(mote, 1.75, Color(accent, 0.5))

func _draw_enemy_motion(e: Dictionary, t: float) -> void:
	var center := Vector2(e.x + e.w / 2.0, e.y + e.h / 2.0)

	if e.type == "smoke" and e.state in ["wind", "lunge"]:
		for i in 3:
			var drift := fposmod(t * 30.0 + i * 9.0, 27.0)
			var wisp := center + Vector2(-e.face * (8 + drift), -drift * 0.35 + i * 3)
			draw_circle(wisp, 5.0 - i, Color(0.60, 0.49, 0.78, 0.27 * (1.0 - drift / 27.0)))
	elif e.type == "lantern":
		var ember := center + Vector2(sin(t * 5.5 + e.anim) * 4.0, -13.0)
		draw_circle(ember, 12.0 if e.state == "wind" else 8.0, Color("f6ae542f"))
		draw_rect(Rect2(ember - Vector2.ONE, Vector2(2, 2)), Color("ffdb94"))
	elif e.type == "ghoul" and e.state == "slam":
		var feet := center + Vector2(0, e.h / 2.0 - 3)
		for side in [-1, 1]:
			draw_line(feet + Vector2(side * 8, 0), feet + Vector2(side * 24, -4), Color("c69a695e"), 2)

func _rline(a: Vector2, b: Vector2, c: Color, w: float) -> void:   # a round-capped line (lineCap round)
	draw_line(a, b, c, w)
	draw_circle(a, w / 2, c); draw_circle(b, w / 2, c)

## a roof dog, a port of drawDog(): legs that swing as it runs, curled tail, ears; stunned it lies down with stars
## Godot round 22: graffiti walls (main._setup_tags). A blank one is a pale plaster patch with a spray
## can bobbing in front of it; a sprayed one is a cloud of paint, a Masri slogan in Lalezar with a dark
## outline, and paint drips that run down for a couple of seconds. Sprayed tags fade in over 0.4 s.
var font_tag: Font = preload("res://fonts/Lalezar-Regular.ttf")
const TAG_W := 150.0
const TAG_H := 58.0

func _draw_tags(t: float) -> void:
	for tg in lv.get("tags", []):
		var x: float = tg.x; var y: float = tg.y
		var r := Rect2(x - TAG_W / 2, y - TAG_H / 2, TAG_W, TAG_H)
		if not tg.done:
			draw_rect(r, Color(0.86, 0.8, 0.68, 0.22))
			draw_rect(r, Color(0.95, 0.9, 0.8, 0.35), false, 2.0)
			var by := y + sin(t * 3 + x) * 3
			draw_circle(Vector2(x, by), 16, Color(1, 1, 1, 0.08 + 0.06 * sin(t * 5)))
			draw_rect(Rect2(x - 5, by - 8, 10, 18), Color("d94b6a"))
			draw_rect(Rect2(x - 5, by - 2, 10, 4), Color("f4ecd8"))
			draw_rect(Rect2(x - 3, by - 12, 6, 4), Color("9aa0aa"))
			draw_rect(Rect2(x - 1, by - 14, 2, 2), Color("2a2a30"))
			continue
		var cols: Array = main.TAG_COLS[tg.c] if main else [["ff5f9e", "ffe14d"]][0]
		var ca := Color(cols[0]); var cb := Color(cols[1])
		var a: float = clampf(tg.t / 0.4, 0, 1)
		var rr := RandomNumberGenerator.new(); rr.seed = tg.seed
		for k in 9:   # the spray cloud behind the letters
			draw_circle(Vector2(x + rr.randf_range(-62, 62), y + rr.randf_range(-14, 14)), rr.randf_range(14, 26), Color(ca, 0.22 * a))
		var txt: String = main.TAG_WORDS[tg.w][0] if main else "سطوحي"
		var fs := 36 if txt.length() < 12 else (30 if txt.length() < 17 else 26)
		var tw := font_tag.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var tp := Vector2(x - tw / 2, y + fs * 0.32)
		draw_string_outline(font_tag, tp + Vector2(2, 2), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 6, Color(0.05, 0.03, 0.08, 0.7 * a))
		draw_string_outline(font_tag, tp, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 3, Color(ca.darkened(0.5), a))
		draw_string(font_tag, tp, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(cb, a))
		for k in 4:   # drips run down, then stop
			var dx := x + rr.randf_range(-tw / 2, tw / 2)
			var ln := rr.randf_range(6, 18) * clampf(tg.t / 2.0, 0, 1)
			draw_line(Vector2(dx, y + 10), Vector2(dx, y + 10 + ln), Color(cb, 0.85 * a), 2.0)
			draw_circle(Vector2(dx, y + 11 + ln), 1.8, Color(cb, 0.85 * a))
		if rr.randf() < 0.5:   # Sotouhy's mark: a little lightning bolt
			var mx := x + tw / 2 + 8; var my := y - 10
			draw_colored_polygon(PackedVector2Array([Vector2(mx, my), Vector2(mx + 7, my), Vector2(mx + 2, my + 7), Vector2(mx + 8, my + 7), Vector2(mx - 2, my + 18), Vector2(mx + 1, my + 9), Vector2(mx - 4, my + 9)]), Color(cb, a))

## Godot round 23: a kill streak (سلسلة). Kills within 3 s of each other chain up; at 3 a few coins,
## at 6 noor and mana, at 10 (and every 5 after) a zaghrouta from the neighbours' balconies heals you.
func _streak_kill() -> void:
	streak = streak + 1 if streak_t > 0 else 1
	streak_t = STREAK_T * (5.0 / 3.0 if nour.perks.get("drum", false) else 1.0)
	best_streak = maxi(best_streak, streak)
	if streak == 3:
		nour.coins += 3 * nour.perks.mult
		float_text(nour.x + 10, nour.y - 52, T("Streak ×3  +%s" % str(3 * nour.perks.mult), "سلسلة ×3  +%s" % str(3 * nour.perks.mult)), "#ffb347", true, 1.2)
	elif streak == 6:
		nour.noor += 8; nour.mana = minf(nour.mana_max, nour.mana + 20); nour.mana_flash = 1
		float_text(nour.x + 10, nour.y - 52, T("Streak ×6  +8 noor", "سلسلة ×6  +8 نور"), "#ffd36b", true, 1.4)
	elif streak >= 10 and streak % 5 == 0:
		var hl := mini(10, nour.max_hp - nour.hp)
		nour.hp += hl
		sfx("zaghrouta")
		float_text(nour.x + 10, nour.y - 56, T("ZAGHROUTA! ×%d  +%d life" % [streak, hl], "زغروطة! ×%d  +%d صحة" % [streak, hl]), "#ff8fd0", true, 1.8)
		shake(5)
		if main and streak >= 10:
			main._ach("zaghrouta")

## a kill sends the afreet's spirit up in a thin column of light, with embers (Godot round 23)
func _soul(e: Dictionary) -> void:
	var cx: float = e.x + e.w / 2.0
	var col := Color(1, 0.7, 0.35) if e.type in ["lantern", "spark"] else (Color(0.55, 0.95, 1.0) if e.type in ["dish", "watch", "nadaha"] else Color(0.8, 0.6, 1.0))
	lv.fx.append({kind = "pillar", x = cx, y = e.y + e.h, r = 0.0, max = 0.0, t = 0.0, col = col, h = 120.0 + e.h * 2})
	for k in 12:
		parts.append({x = cx + R(-e.w / 2.0, e.w / 2.0), y = e.y + R(0, e.h), vx = R(-25, 25), vy = R(-160, -60), g = -40.0, life = R(0.5, 0.9), max = 0.9, col = col.lightened(0.3), s = R(1.5, 3.0)})

func Save_meta_add(k: String, n: int) -> void:
	if main and main.practice:
		return
	var sv: Node = get_node_or_null("/root/Save") if is_inside_tree() else null
	if sv:
		sv.meta[k] = int(sv.meta.get(k, 0)) + n

## round 24: soft contact shadows under Sotouhy and every afreet standing on something, so you can
## read where they are at a glance. In the air, his shadow shrinks with the height above the floor below.
func _draw_shadows(view: Rect2) -> void:
	var P := nour
	if P:
		var fy: float = P.y + P.H
		var h := 0.0
		if not P.ground and room_ref():
			for k in 10:
				if room_ref().tile_at(P.x + 10, fy + k * 16) in ["#", "w", "="]:
					break
				h += 16
		if P.ground or h < 160:
			_ellipse(Vector2(P.x + 10, fy + h), 13.0 * (1.0 - h / 220.0), Color(0, 0, 0, 0.32 * (1.0 - h / 170.0)))
	for e in lv.enemies:
		if e.dead or not e.get("ground", false) or not view.has_point(Vector2(e.x, e.y)) or e.type in ["kite", "lantern", "wraith", "tower"]:
			continue
		_ellipse(Vector2(e.x + e.w / 2.0, e.y + e.h), e.w * 0.6, Color(0, 0, 0, 0.28))

func _ellipse(c: Vector2, r: float, col: Color) -> void:
	draw_set_transform(c, 0, Vector2(1, 0.28))
	draw_circle(Vector2.ZERO, r, col)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)

func room_ref():
	return nour.room if nour else null

## round 25: little puffs of roof dust behind Sotouhy's heels when he runs, and grit scraping off the
## wall while he slides down it. Respects Light graphics (fewer puffs).
func _feet_fx(dt: float) -> void:
	var P := nour
	if P == null:
		return
	_dust_t -= dt
	if _dust_t > 0:
		return
	var sv: Node = get_node_or_null("/root/Save") if is_inside_tree() else null
	var light: bool = sv != null and sv.settings.get("light", false)
	if P.ground and absf(P.vx) > 200 and P.dash_t <= 0:
		_dust_t = 0.24 if light else 0.12
		parts.append({x = P.x + 10 - signf(P.vx) * 6, y = P.y + P.H - 2, vx = -signf(P.vx) * R(20, 50), vy = R(-30, -10), g = 40.0, life = R(0.25, 0.4), max = 0.4, col = Color(0.86, 0.78, 0.66, 0.55), s = R(2.0, 3.5)})
	elif P.sliding:
		_dust_t = 0.12 if light else 0.06
		var wx: float = P.x + (P.W if P.wall_dir > 0 else 0.0)
		parts.append({x = wx, y = P.y + R(4, P.H - 4), vx = -P.wall_dir * R(10, 40), vy = R(-20, 20), g = 200.0, life = 0.3, max = 0.3, col = Color(0.9, 0.82, 0.7, 0.7), s = 2.0})

## round 25: the express chest's shutter and countdown (main._setup_express)
func _draw_express(t: float) -> void:
	for c in lv.chests:
		if not c.get("express", false) or c.open:
			continue
		var X: float = c.x; var Y: float = c.y
		if c.get("shut", false):   # Am Sayed's corrugated shop shutter, padlocked
			draw_rect(Rect2(X - 4, Y - 10, c.w + 8, c.h + 10), Color("5a5e66"))
			for k in 6:
				draw_rect(Rect2(X - 4, Y - 8 + k * 5.5, c.w + 8, 2), Color("3a3d44"))
			draw_rect(Rect2(X - 6, Y - 13, c.w + 12, 4), Color("2a2c32"))
			draw_rect(Rect2(X + c.w / 2 - 4, Y + c.h - 9, 8, 7), Color("c9a24a"))
			draw_arc(Vector2(X + c.w / 2, Y + c.h - 9), 3, PI, TAU, 8, Color("c9a24a"), 1.5)
			continue
		var q: float = c.left / c.limit
		var col := Color("7dff9b").lerp(Color("ff5f5f"), 1.0 - q)
		var cc := Vector2(X + c.w / 2, Y + c.h / 2)
		var urgent: bool = c.left < 10
		draw_arc(cc, 26, -PI / 2, -PI / 2 + TAU * q, 32, Color(col, 0.9), 3)
		var half: float = (c.h + 10) * (1.0 - q)   # the shutter creeps down as time runs out
		if half > 1:
			draw_rect(Rect2(X - 4, Y - 10, c.w + 8, half), Color(0.35, 0.37, 0.4, 0.85))
		var txt := "%d" % ceili(c.left)
		var fs := 18 if not urgent else int(18 + 4 * absf(sin(t * 8)))
		var f: Font = ThemeDB.fallback_font
		var tw := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string_outline(f, Vector2(cc.x - tw / 2, Y - 18), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, Color(0.05, 0.03, 0.08, 0.9))
		draw_string(f, Vector2(cc.x - tw / 2, Y - 18), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)

## round 30: the new districts' props (main._setup_props). A steam vent puffs for 0.9 s every 3.2 s and
## damages and knocks up eligible afareet but does not launch the player; a pool heals 4 a second (up to 15 per pool)
## (a slow, safe heal); a haystack softens a landing without launching the player.
const VENT_CYCLE := 3.2
const VENT_ON := 0.9
func _upd_props(dt: float) -> void:
	var P := nour
	if P == null:
		return
	var pcx: float = P.x + P.W / 2
	for o in lv.get("props", []):
		o.wob = maxf(0.0, o.wob - dt * 2.5)
		var over: bool = absf(pcx - o.x) < o.w / 2 + 4
		match o.kind:
			"vent":
				o.t += dt
				var ph: float = fmod(o.t, VENT_CYCLE)
				var was: bool = o.on
				o.on = ph > VENT_CYCLE - VENT_ON
				if o.on and not was:
					o.hits = []
					if main and absf(pcx - o.x) < 500:
						sfx("steam", 0.8)
				if o.on:
					if randf() < 0.9:
						parts.append({x = o.x + R(-8, 8), y = o.y - 6, vx = R(-20, 20), vy = R(-420, -260), g = -40.0, life = 0.7, max = 0.7, col = Color(0.92, 0.9, 0.88, 0.55), s = R(3.0, 6.0)})
					if over and P.y + P.H > o.y - 200 and P.y + P.H <= o.y + 6:
						if o.has("landings"):
							o.landings += 1
						if not o.used:
							o.used = true; _prop_used("vent")
					if not o.has("hits"):
						o.hits = []
					for e in lv.enemies:
						if not e.dead and not _has(o.hits, e) and absf(e.x + e.w / 2.0 - o.x) < o.w / 2 + 6 and absf(e.y + e.h - o.y) < 30 and e.type in ["smoke", "spark", "rigl", "tuktuk", "lantern", "shisha", "ghoul"]:
							o.hits.append(e)
							damage_enemy(e, 6.0, 0.0, false, T("STEAM", "بخار"))
							e.vy = -420.0
			"pool":
				var inside: bool = over and absf(P.y + P.H - o.y) < 6 and P.ground
				if inside and not o.on:
					puff(pcx, o.y - 2, 12, "#9ff4ff", 140, 400, 3, 0.5); sfx("splash", 0.8)
					if o.has("landings"):
						o.landings += 1
				o.on = inside
				if inside:
					if P.hp < P.max_hp and o.t < 15.0:
						o.wob += dt * 4
						var before: float = o.t
						o.t = minf(15.0, o.t + 4.0 * dt)
						if int(o.t) > int(before):
							P.hp = mini(P.max_hp, P.hp + 1); P.trail = maxf(P.trail, P.hp)
							float_text(pcx, P.y - 6, "+1", "#9ff4ff")
						if not o.used:
							o.used = true; _prop_used("pool")
			"hay":
				if over and P.vy > 120 and P.y + P.H >= o.y - 30 and P.y + P.H <= o.y - 18:
					P.y = o.y - 30 - P.H
					P.vy = 0.0; P.ground = true; P.air_dashes = 0
					if o.has("landings"):
						o.landings += 1
					o.wob = 0.0
					if not o.on:
						o.on = true; _prop_used("hay")

## an achievement for using all three kinds (Save.meta.props: vent, pool, hay)
func _prop_used(kind: String) -> void:
	if main == null:
		return
	var sv := main.get_node_or_null("/root/Save")
	if sv == null:
		return
	var got: Dictionary = sv.meta.get("props", {})
	got[kind] = true
	sv.meta.props = got
	if got.size() >= 3:
		main._ach("local")

func _draw_props(t: float) -> void:
	for o in lv.get("props", []):
		if main and absf(o.x - main.cam_tl.x - 480) > 700:
			continue
		var X: float = o.x; var Y: float = o.y; var w: float = o.w
		match o.kind:
			"vent":   # a rusty grate with a pipe; it glows and shakes just before it blows
				var ph: float = fmod(o.t, VENT_CYCLE)
				var warn: bool = ph > VENT_CYCLE - VENT_ON - 0.6 and not o.on
				var sh: float = sin(t * 60) * 1.5 if warn else 0.0
				draw_rect(Rect2(X - w / 2 + sh, Y - 8, w, 8), Color("4a3a32"))
				for k in 4:
					draw_rect(Rect2(X - w / 2 + 3 + k * 6 + sh, Y - 7, 3, 6), Color("1e1614"))
				draw_rect(Rect2(X - 4 + sh, Y - 16, 8, 8), Color("6a5446"))
				if warn or o.on:
					draw_rect(Rect2(X - w / 2 + sh, Y - 9, w, 2), Color(1, 0.55, 0.3, 0.6 + 0.4 * sin(t * 20)))
				if o.on:
					for k in 5:
						var r: float = 8.0 + k * 6.0
						draw_circle(Vector2(X + sin(t * 7 + k) * 4, Y - 20 - k * 34 - fmod(t * 120, 34.0)), r, Color(0.94, 0.92, 0.9, 0.34 - k * 0.05))
			"pool":   # a small rooftop pool: tiles, glowing water with ripples, a ladder
				draw_rect(Rect2(X - w / 2 - 4, Y - 12, w + 8, 12), Color("e8e2d4"))
				draw_rect(Rect2(X - w / 2, Y - 9, w, 9), Color("3fc6d8"))
				draw_rect(Rect2(X - w / 2, Y - 9, w, 2), Color("bff8ff"))
				for k in 4:
					var rx: float = X - w / 2 + fmod(t * 18 + k * w / 4.0, w)
					draw_line(Vector2(rx, Y - 5), Vector2(minf(X + w / 2, rx + 10), Y - 5), Color(1, 1, 1, 0.45), 1)
				draw_rect(Rect2(X + w / 2 - 10, Y - 26, 2, 16), Color("c8ccd2")); draw_rect(Rect2(X + w / 2 - 4, Y - 26, 2, 16), Color("c8ccd2"))
				draw_rect(Rect2(X + w / 2 - 10, Y - 22, 8, 1.5), Color("c8ccd2")); draw_rect(Rect2(X + w / 2 - 10, Y - 16, 8, 1.5), Color("c8ccd2"))
				var gl: float = 0.18 + 0.08 * sin(t * 2) + (0.15 if o.on else 0.0)
				draw_circle(Vector2(X, Y - 6), w * 0.6, Color(0.4, 0.95, 1.0, gl * 0.4))
			"hay":   # a haystack, squashing when you land on it; flattened once you've raided it
				var sq: float = sin(o.wob * PI * 3) * o.wob * 5
				var hh: float = (20.0 if o.used else 30.0) - sq
				var pts := PackedVector2Array()
				for k in 13:
					var a := PI + k * PI / 12.0
					pts.append(Vector2(X + cos(a) * (w / 2 + sq * 0.5), Y + sin(a) * hh))
				draw_colored_polygon(pts, Color("c9a24e"))
				for k in 7:
					var sx: float = X - w / 2 + 6 + k * (w - 12) / 6.0
					draw_line(Vector2(sx, Y - 2), Vector2(sx + 3, Y - hh * 0.8), Color("8a6a2a"), 1)
				draw_line(Vector2(X - w / 2, Y - 1), Vector2(X + w / 2, Y - 1), Color("8a6a2a"), 2)
				if not o.used and sin(t * 3 + X) > 0.9:
					draw_rect(Rect2(X + 6, Y - hh * 0.6, 2, 2), Color("ffe08a"))

## round 29: a hanging sign over each of Downtown's two delivery doors, naming the district it leads to
func _draw_door_signs(t: float) -> void:
	if main == null:
		return
	for d in lv.get("exits", []):
		if d.get("to", null) == null or int(d.to) >= main.data.districts.size():
			continue
		if int(d.to) == 3 and lv.exits.size() < 2:
			continue
		var D: Dictionary = main.data.districts[int(d.to)]
		var txt: String = main.door_destination(d)
		var fs := 26
		var tw: float = font_tag.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var cx: float = d.x + d.w / 2.0
		var y: float = d.y - 58 + sin(t * 2 + d.x) * 1.5
		var bw: float = tw + 18
		draw_line(Vector2(cx - bw / 2 + 6, y - 18), Vector2(cx - 10, y - 30), Color(0.1, 0.08, 0.06), 1.5)
		draw_line(Vector2(cx + bw / 2 - 6, y - 18), Vector2(cx + 10, y - 30), Color(0.1, 0.08, 0.06), 1.5)
		draw_rect(Rect2(cx - bw / 2, y - 18, bw, 32), Color("2a1a14"))
		draw_rect(Rect2(cx - bw / 2 + 2, y - 16, bw - 4, 28), Color(D.bld[0]).darkened(0.6))
		draw_rect(Rect2(cx - bw / 2 + 2, y - 16, bw - 4, 2), Color(D.win, 0.8))
		draw_string_outline(font_tag, Vector2(cx - tw / 2, y + 7), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 2, Color(0.05, 0.03, 0.08, 0.9))
		draw_string(font_tag, Vector2(cx - tw / 2, y + 7), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(D.win).lightened(0.5))
		var trial: Dictionary = main.route_trial(int(d.to))
		if not trial.is_empty():
			var hint := T(trial.tag[0], trial.tag[1])
			var width: float = font_tag.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
			draw_rect(Rect2(cx - width / 2 - 7, y + 14, width + 14, 23), Color("261e2d"))
			draw_string(font_tag, Vector2(cx - width / 2, y + 31), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(trial.color))

## round 27: gas cylinders (أنبوبة بوتاجاز), placed by main._setup_gas(). Hit one (or let an afreet's fire
## touch it) and it hisses for about a second, then blows: 40 damage (more on later nights) to every
## afreet within 110 px, 18 to Sotouhy within 80 px unless he's dashing, and it sets off any other
## cylinder close by. Three afareet in one blast earns "Butagaz!".
func gas_box(g: Dictionary) -> Dictionary:
	return {x = g.x - 9, y = g.y - 28, w = 18, h = 28}

func ignite(g: Dictionary, fuse := 1.1) -> void:
	if g.st != "idle":
		return
	g.st = "hiss"; g.t = 0.0; g.fuse = fuse
	sfx("fire", 0.6)
	float_text(g.x, g.y - 40, T("Hsss…", "فسسس…"), "#e8f4ff", false, 0.9)

func _upd_gas(dt: float) -> void:
	for g in lv.get("gas", []):
		if g.st == "idle":
			for q in lv.proj:
				if q.kind == "fire" and absf(q.x - g.x) < 14 and absf(q.y - (g.y - 14)) < 18:
					ignite(g)
			continue
		if g.st != "hiss":
			continue
		g.t += dt
		if randf() < 0.6:
			parts.append({x = g.x + 3, y = g.y - 30, vx = R(-30, 30), vy = R(-90, -50), g = -20.0, life = 0.4, max = 0.4, col = Color(0.92, 0.95, 1.0, 0.6), s = R(2.0, 3.5)})
		if g.t >= g.fuse:
			_gas_blast(g)

func _gas_blast(g: Dictionary) -> void:
	g.st = "gone"
	var cx: float = g.x; var cy: float = g.y - 14
	var killed := 0
	for e in lv.enemies:
		if e.dead:
			continue
		var d := Vector2(e.x + e.w / 2.0 - cx, e.y + e.h / 2.0 - cy).length()
		if d < (165.0 if nour.perks.get("fuse", false) else 110.0):
			damage_enemy(e, 40.0 * (1 + 0.25 * loop), signf(e.x + e.w / 2.0 - cx) * 380.0, true, T("BOOM", "بووم!"))
			if e.dead:
				killed += 1
	var P := nour
	if P and Vector2(P.x + 10 - cx, P.y + P.H / 2.0 - cy).length() < 80 and not P.perks.get("fuse", false):
		hurt(cx, "Caught in a gas blast", 18)
	for c in lv.crates:
		if not c.broken and absf(c.x + c.w / 2.0 - cx) < 100 and absf(c.y - cy) < 80:
			break_crate(c)
	for o in lv.get("gas", []):
		if o.st == "idle" and absf(o.x - cx) < 130 and absf(o.y - g.y) < 80:
			ignite(o, 0.35)
	sfx("boom")
	shake(14); hitstop(0.08); rumble(1.0, 0.8, 350)
	lv.fx.append({kind = "pop", x = cx, y = cy, r = 60.0, max = 16.0, t = 0.0, col = Color(1, 0.9, 0.6, 0.9)})
	lv.fx.append({kind = "ring", x = cx, y = cy, r = 12.0, max = 120.0, t = 0.0, col = Color("ffb347")})
	puff(cx, cy, 30, "#ff7a2a", 260, -60, 6, 0.7)
	puff(cx, cy, 20, "#ffd36b", 180, -40, 4, 0.5)
	puff(cx, cy - 10, 18, Color(0.25, 0.22, 0.26, 0.7), 90, -120, 9, 1.4)
	for k in 6:   # scraps of the cylinder flying off
		parts.append({x = cx, y = cy, vx = R(-260, 260), vy = R(-420, -180), g = 900.0, life = 0.9, max = 0.9, col = Color("2f6db5") if k % 2 else Color("9aa0aa"), s = 3.0})
	if killed >= 3 and main:
		main._ach("gasboom")
		float_text(cx, cy - 60, T("Butagaz! ×%d" % killed, "بوتاجاز! ×%d" % killed), "#ffb347", true, 1.6)

func _draw_gas(t: float) -> void:
	for g in lv.get("gas", []):
		if g.st == "gone":
			continue
		var hiss: bool = g.st == "hiss"
		var X: float = g.x + (sin(t * 60) * 1.5 if hiss else 0.0); var Y: float = g.y
		draw_rect(Rect2(X - 9, Y - 24, 18, 24), Color("1e4a80"))
		draw_rect(Rect2(X - 8, Y - 25, 16, 24), Color("2f6db5"))
		draw_rect(Rect2(X - 8, Y - 18, 16, 2), Color("1e4a80"))
		draw_rect(Rect2(X - 8, Y - 8, 16, 2), Color("1e4a80"))
		draw_rect(Rect2(X - 6, Y - 23, 3, 18), Color(1, 1, 1, 0.18))
		draw_rect(Rect2(X - 4, Y - 29, 8, 4), Color("9aa0aa"))
		draw_rect(Rect2(X + 2, Y - 31, 4, 3), Color("c9a24a"))
		draw_rect(Rect2(X - 9, Y - 2, 18, 2), Color("15335a"))
		if hiss:
			var q: float = g.t / g.fuse
			if fmod(t, 0.2 - q * 0.12) < 0.06:
				draw_circle(Vector2(X, Y - 12), 22, Color(1, 0.3, 0.2, 0.25 + 0.3 * q))
			draw_circle(Vector2(X, Y - 12), 110 * q, Color(1, 0.4, 0.2, 0.06))

## round 26: the rooftop arena (main._setup_arena): a patterned rug, two lamp posts at the edges, and
## while the fight is on a shimmering curtain of light between them and the ground.
func _draw_arena(t: float) -> void:
	var ar: Dictionary = lv.get("arena", {})
	if ar.is_empty():
		return
	var X: float = ar.x; var Y: float = ar.y
	var trial: Dictionary = ar.get("trial", {})
	var accent := Color(trial.get("color", "e8c46a"))
	# the rug: deep red with a gold border, a medallion and a fringe
	draw_rect(Rect2(X - 46, Y - 4, 92, 4), Color("7a1e2a"))
	draw_rect(Rect2(X - 46, Y - 4, 92, 1.5), accent)
	if not trial.is_empty() and ar.st == "idle":
		var caption := T(trial.title[0], trial.title[1])
		var tw: float = font_tag.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x
		draw_rect(Rect2(X - tw / 2 - 10, Y - 103, tw + 20, 30), Color("272037"))
		draw_rect(Rect2(X - tw / 2 - 10, Y - 103, tw + 20, 2), accent)
		draw_string(font_tag, Vector2(X - tw / 2, Y - 82), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 21, accent)
		for side in [-1, 1]:
			var x: float = X + 55 * side
			draw_line(Vector2(x, Y - 18), Vector2(x + 12 * side, Y - 18), accent, 2)
	for k in 5:
		draw_rect(Rect2(X - 36 + k * 16, Y - 3, 8, 2), Color("1e4a6a") if k % 2 else Color("e8c46a"))
	for k in 12:
		draw_line(Vector2(X - 46 + k * 8.2, Y), Vector2(X - 46 + k * 8.2, Y + 2), Color("e8dcc8"), 1.0)
	var on: bool = ar.st == "fight"
	for px in ([] if trial.is_empty() else [ar.l, ar.r]):   # trial lamp posts
		draw_rect(Rect2(px - 2, Y - 70, 4, 70), Color("2a2c32"))
		draw_rect(Rect2(px - 7, Y - 76, 14, 7), Color("3a3d44"))
		var lc := Color(1, 0.4, 0.3) if on else (Color(0.5, 1, 0.6) if ar.st == "won" else accent)
		if ar.get("mastered", false):
			lc = Color("ffda92")
		draw_circle(Vector2(px, Y - 68), 16 + (sin(t * 8) * 3 if on else 0.0), Color(lc, 0.18))
		draw_circle(Vector2(px, Y - 68), 4, lc)
		if on:   # the curtain: thin rising light at the edges
			for k in 6:
				var q := fmod(t * 0.8 + k / 6.0, 1.0)
				draw_rect(Rect2(px - 1, Y - q * 160, 2, 18), Color(1, 0.45, 0.35, 0.5 * (1.0 - q)))
	if ar.has("tuned"):
		_draw_trial_relay(ar, accent)
	for mirror in ar.get("mirrors", []):
		var point: Vector2 = mirror.at
		var lit: bool = mirror.lit or ar.st == "won"
		var color := accent.lightened(0.30) if lit else accent
		draw_line(Vector2(point.x, Y - 4), point + Vector2(0, 9), Color(color, 0.20), 2)
		draw_rect(Rect2(point.x - 10, Y - 7, 20, 7), Color("554769"))
		if lit:
			draw_circle(point, 16.0, Color(color, 0.15))
		var outline := PackedVector2Array([point + Vector2(0, -10), point + Vector2(8, 0), point + Vector2(0, 10), point + Vector2(-8, 0), point + Vector2(0, -10)])
		draw_colored_polygon(outline.slice(0, 4), Color("2c2543"))
		draw_polyline(outline, color, 2)
		if lit:
			draw_circle(point, 3.0, color.lightened(0.35))
	for lantern in ar.get("lanterns", []):
		var point := Vector2(lantern.x, Y - 32)
		var lit: bool = lantern.lit or ar.st == "won"
		draw_line(point, point + Vector2(0, 32), Color("38313d"), 4)
		if lit:
			draw_circle(point, 20, Color(accent, 0.20))
		draw_rect(Rect2(point - Vector2(8, 12), Vector2(16, 24)), Color("493233"))
		draw_rect(Rect2(point - Vector2(5, 8), Vector2(10, 16)), accent if lit else accent.darkened(0.65))
	if ar.st == "idle" or (ar.st == "lost" and ar.has("trial") and not ar.get("retried", false)):
		var by := Y - 40 + sin(t * 4) * 4
		draw_colored_polygon(PackedVector2Array([Vector2(X - 6, by), Vector2(X + 6, by), Vector2(X, by + 8)]), Color("ffd36b"))

func _draw_trial_relay(ar: Dictionary, accent: Color) -> void:
	var base := Vector2(ar.x, ar.y)
	var progress := 1.0 if ar.st == "won" else clampf(ar.tuned / ar.trial.tune_secs, 0.0, 1.0)
	var panel := Color("232937")
	draw_rect(Rect2(base + Vector2(-22, -27), Vector2(44, 25)), panel)
	draw_rect(Rect2(base + Vector2(-4, -55), Vector2(8, 29)), panel)
	draw_line(base + Vector2(-18, -54), base + Vector2(18, -66), accent, 3)
	draw_line(base + Vector2(-12, -64), base + Vector2(-7, -50), accent, 3)
	draw_line(base + Vector2(10, -71), base + Vector2(15, -57), accent, 3)
	for i in 6:
		var lit := i < floori(progress * 6.0)
		draw_rect(Rect2(base + Vector2(-17 + i * 6, -19), Vector2(4, 6)), accent if lit else accent.darkened(0.75))

## round 25: rooftop cats (main._setup_cats). Sitting: tail swaying, ears up; running: stretched out.
const CAT_COLS := [["d9894a", "f0b070"], ["2a2430", "4a4058"], ["8a8a94", "b0b0ba"], ["e8e0d0", "c8783a"]]
func _draw_cats(t: float) -> void:
	for ct in lv.get("cats", []):
		if ct.st == "gone":
			continue
		var cs: Array = CAT_COLS[ct.col]
		var bc := Color(cs[0]); var ac := Color(cs[1])
		var a := 1.0 if ct.st == "sit" else clampf(1.0 - (ct.t - 0.6) / 0.6, 0, 1)
		bc.a = a; ac.a = a
		var X: float = roundf(ct.x / 2) * 2; var Y: float = ct.y
		var f: float = ct.face
		if ct.st == "sit":
			var sw := sin(t * 2 + ct.ph) * 3
			draw_line(Vector2(X - f * 6, Y - 2), Vector2(X - f * 12, Y - 8 + sw), bc, 2.5)   # tail
			draw_rect(Rect2(X - 6, Y - 12, 12, 12), bc)                                       # body
			draw_rect(Rect2(X - 4, Y - 8, 8, 6), ac)                                          # chest patch
			draw_rect(Rect2(X + f * 2 - 5, Y - 20, 10, 9), bc)                                # head
			draw_colored_polygon(PackedVector2Array([Vector2(X + f * 2 - 5, Y - 20), Vector2(X + f * 2 - 3, Y - 25), Vector2(X + f * 2 - 1, Y - 20)]), bc)
			draw_colored_polygon(PackedVector2Array([Vector2(X + f * 2 + 1, Y - 20), Vector2(X + f * 2 + 3, Y - 25), Vector2(X + f * 2 + 5, Y - 20)]), bc)
			var blink: bool = fmod(t + ct.ph, 3.5) < 0.12 or ct.petted   # a petted cat sits with its eyes shut, content
			if not blink:
				draw_rect(Rect2(X + f * 2 - 3, Y - 17, 2, 2), Color(0.6, 1, 0.4, a))
				draw_rect(Rect2(X + f * 2 + 1, Y - 17, 2, 2), Color(0.6, 1, 0.4, a))
			if ct.pet > 0 and not ct.petted:   # leaning into the pat
				draw_arc(Vector2(X + f * 10, Y - 24), 4, 0, PI, 6, Color(1, 0.6, 0.75, 0.8), 1.5)
		else:
			var leg := sin(ct.t * 30) * 3
			draw_rect(Rect2(X - 9, Y - 9, 18, 6), bc)
			draw_rect(Rect2(X + f * 8 - 4, Y - 13, 8, 7), bc)
			draw_line(Vector2(X - f * 9, Y - 7), Vector2(X - f * 17, Y - 12), bc, 2.5)
			draw_rect(Rect2(X - 7 + leg, Y - 3, 2, 3), bc); draw_rect(Rect2(X + 5 - leg, Y - 3, 2, 3), bc)

func _draw_dog(g: Dictionary, t: float) -> void:
	var col := Color("b98a5a")
	var dk := Color("8a6440")
	var stun: bool = g.get("stun", 0.0) > 0
	var a := 0.0 if stun else sin(g.get("phase", 0.0) * 3) * 0.6
	draw_set_transform(Vector2(g.x + 17, g.y + 22), 0, Vector2(g.face, 1))
	if stun:
		draw_colored_polygon(Room2.ell_pts(Vector2(0, -6), 15, 7), col)
		draw_colored_polygon(Room2.ell_pts(Vector2(13, -12), 7, 6), col)
		for k in 3:
			var an := t * 4 + k * 2.1
			draw_rect(Rect2(13 + cos(an) * 12 - 1.5, -26 + sin(an) * 4, 3, 3), Color("ffe08a"))
	else:
		for L in [[-10, 1, dk], [9, -1, dk], [-7, -1, col], [12, 1, col]]:
			_rline(Vector2(L[0], -10), Vector2(L[0] + sin(a * L[1]) * 7, 0), L[2], 3.5)
		draw_colored_polygon(Room2.ell_pts(Vector2(0, -13), 15, 6.5), col)
		draw_colored_polygon(PackedVector2Array([Vector2(10, -15), Vector2(16, -24), Vector2(22, -18), Vector2(16, -12)]), col)
		var head := Room2.ell_pts(Vector2.ZERO, 6, 4.5)
		for i in head.size():
			head[i] = head[i].rotated(0.3) + Vector2(18, -21)
		draw_colored_polygon(head, col)
		draw_colored_polygon(PackedVector2Array([Vector2(22, -21), Vector2(27, -19), Vector2(22, -17)]), col)
		draw_colored_polygon(PackedVector2Array([Vector2(15, -24), Vector2(17, -31), Vector2(19, -24)]), dk)
		var tail := PackedVector2Array()
		var p0 := Vector2(-14, -15)
		var p1 := Vector2(-22, -24 + sin(t * 12) * 3)
		var p2 := Vector2(-18, -28)
		for i in 9:
			var u := i / 8.0
			tail.append(p0.lerp(p1, u).lerp(p1.lerp(p2, u), u))
		draw_polyline(tail, col, 2.5)
		draw_rect(Rect2(19, -23, 3, 2), Color("ffd091") if g.get("bite_wind", 0.0) > 0 else Color("1a1010"))
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)

func _draw_kite(e: Dictionary, t: float) -> void:
	var fl: bool = e.flash > 0
	var c1 := (Color("f6b0a0") if soft_flash() else Color.WHITE) if fl else (Color("d8a020") if e.get("elite", false) else Color("e05a4a"))
	var c2 := (Color("f8e0a0") if soft_flash() else Color.WHITE) if fl else Color("f2c14e")
	var tilt := (atan2(e.vy, e.vx) - PI / 2) if e.state == "dive" else (sin(t * 40) * 0.2 if e.state == "wind" else sin(e.anim * 3) * 0.25)
	draw_set_transform(Vector2(e.x + 13, e.y + 12), tilt, Vector2.ONE)
	draw_colored_polygon(PackedVector2Array([Vector2(0, -14), Vector2(12, 0), Vector2(0, 18), Vector2(-12, 0)]), c1)
	draw_colored_polygon(PackedVector2Array([Vector2(0, -14), Vector2(12, 0), Vector2(0, 0)]), c2)
	draw_colored_polygon(PackedVector2Array([Vector2(0, 18), Vector2(-12, 0), Vector2(0, 0)]), c2)
	draw_rect(Rect2(-1, -14, 2, 32), Color("2a1a20"))
	draw_rect(Rect2(-12, -1, 24, 2), Color("2a1a20"))
	var eye := Color("ff3a2a") if e.state == "wind" else Color("1a1020")
	draw_rect(Rect2(-7, -5, 4, 3), eye)
	draw_rect(Rect2(3, -5, 4, 3), eye)
	for i in 5:
		draw_rect(Rect2(sin(e.anim * 5 + i * 0.9) * 5 - 2, 20 + i * 6, 4, 3), Color("f4efe6") if i % 2 else c1)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)

func _item_icon(it: Dictionary) -> int:
	match it.kind:
		"w": return {stick = 0, tray = 1, keys = 2, broom = 11, pan = 12, umbrella = 1, kettle = 100, fanous = 103}.get(it.id, -1)
		"s": return {slipper = 3, cracker = 4, ball = 102, qulla = 104}.get(it.id, 4)
		_: return {nova = 5, bolts = 6, ward = 7, flock = 101}.get(it.id, -1)

func _draw_front() -> void:
	if lv.is_empty():
		return
	var P := nour
	var weapon: String = P.held_weapon()
	var throwing := SECONDS.has(weapon)
	if weapon != "fanous" and main and main.state in ["play", "deliver", "kiosk"]:
		var stride := sin(P.anim * 11.0) * clampf(absf(P.vx) / 100.0, 0.0, 2.5)
		var hand := Vector2(P.x + 10 + P.face * 14, P.y + 15 + stride)
		var angle := stride * 0.08
		if P.atk:
			var gear := cur_w(P.atk)
			if throwing:
				if P.atk.ph == "wind":
					var lift := smoothstep(0.0, THROW_WIND, P.atk.t)
					hand += Vector2(-P.face * 22.0, -21.0) * lift
					angle = -1.45 * lift
			elif gear.get("pulse", false):
				var shot_age: float = P.atk.t - P.atk.get("pulse_t", -1.0)
				var recoil := clampf(1.0 - shot_age / 0.09, 0.0, 1.0) if P.atk.ph == "act" else 0.0
				var kick := 9.0
				match weapon:
					"maqroota": kick = 15.0
					"ali": kick = 6.0
					"motaaded": kick = 8.0
				hand.x += P.face * (4.0 - kick * recoil)
				angle = -0.032 * kick * recoil
			else:
				var heavy: bool = P.atk.get("heavy", false)
				var long_weapon: bool = gear.reach >= 65.0
				var thrust := weapon == "kazlak"
				var wind_angle := -0.22 if thrust else (-1.60 if heavy else (-1.34 if long_weapon else -0.95))
				var follow_angle := 0.04 if thrust else (-0.68 if weapon == "seif" else (1.34 if heavy else (1.18 if long_weapon else 0.78)))
				if weapon == "saforya":
					wind_angle = -1.86 if P.atk.i == 0 else 0.92
					follow_angle = 0.92 if P.atk.i == 0 else -1.86
				elif weapon == "matwa" and not heavy:
					wind_angle = -0.57
					follow_angle = 0.52
				match P.atk.ph:
					"wind": angle = lerpf(0.0, wind_angle, smoothstep(0.0, gear.wind, P.atk.t))
					"act": angle = lerpf(wind_angle, follow_angle, smoothstep(0.0, gear.act, P.atk.t))
					"rec": angle = lerpf(follow_angle, 0.0, smoothstep(0.0, gear.rec, P.atk.t))
				if thrust and P.atk.ph == "act":
					hand.x += P.face * sin(clampf(P.atk.t / gear.act, 0.0, 1.0) * PI) * 16.0
				hand += Vector2(P.face * cos(angle) * 5.0, sin(angle) * 7.0)
		if not (throwing and P.atk and P.atk.ph == "rec"):
			_front.draw_set_transform(hand.round(), angle * P.face, Vector2(P.face, 1))
			if WorkshopGear.GEAR.has(weapon):
				var scale_factor := 2.65 if weapon in ["seif", "senga", "saforya", "motaaded"] else 2.25
				WorkshopGear.draw_icon(_front, weapon, Vector2.ZERO, scale_factor)
			else:
				var icon := _item_icon({kind = "s" if throwing else "w", id = weapon})
				if icon >= 100:
					_front.draw_texture_rect_region(tex_icons2, Rect2(-5, -10, 20, 20), Rect2((icon - 100) * 14, 0, 14, 14))
				elif icon >= 0:
					_front.draw_texture_rect_region(tex_icons, Rect2(-5, -10, 20, 20), Rect2(icon * 14, 0, 14, 14))
			_front.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if weapon == "fanous" and main and main.state in ["play", "deliver", "kiosk"]:   # Teta's fanous, swinging from Sotouhy's hand
		var hx: float = P.x + 10 + P.face * 12
		var hy: float = P.y + P.H / 2.0 + 2 + sin(P.time * 6) * 1.5
		_front.draw_circle(Vector2(hx, hy + 6), 16, Color(1, 0.75, 0.35, 0.12))
		_front.draw_line(Vector2(hx, hy - 6), Vector2(hx, hy - 1), Color("4a3020"), 1)
		_front.draw_colored_polygon(PackedVector2Array([Vector2(hx - 2, hy - 1), Vector2(hx + 2, hy - 1), Vector2(hx + 5, hy + 4), Vector2(hx, hy + 13), Vector2(hx - 5, hy + 4)]), Color("c89030"))
		_front.draw_colored_polygon(PackedVector2Array([Vector2(hx - 1, hy + 1), Vector2(hx + 1, hy + 1), Vector2(hx + 3, hy + 4), Vector2(hx, hy + 10), Vector2(hx - 3, hy + 4)]), Color("ffe08a"))
	# the swing: an arc in the weapon's colour while the hit is active
	if P.atk and P.atk.ph == "act" and not throwing:
		var W := cur_w(P.atk)
		var mark: String = P.atk.get("mark", P.mark)
		var c := Color(W.col)
		c.a = 0.75
		var cx: float = P.x + 10
		var cy: float = P.y + P.H / 2 - 4
		var rad: float = W.reach + 6
		var a0 := -1.1 if P.face > 0 else PI - 1.1
		if W.get("pulse", false):
			var hb: Dictionary = P.atk.get("pulse_box", {})
			var age: float = P.atk.t - P.atk.get("pulse_t", -1.0)
			if age < 0.07 and not hb.is_empty() and hb.w > 0:
				_draw_noor_shot(hb, P.atk.pulse_face, c, age, weapon, P.atk.get("pulse_count", 1))
		else:
			var heavy: bool = P.atk.get("heavy", false)
			var center := Vector2(cx, cy)
			var opacity := 0.60 if soft_flash() else 1.0
			var phase := clampf(float(P.atk.t) / float(W.act), 0.0, 1.0)
			var sweep := 0.65 + 1.55 * smoothstep(0.0, 1.0, phase)
			if weapon == "kazlak":
				a0 = -0.21 if P.face > 0 else PI + 0.21
				sweep = P.face * 0.42
				rad *= 0.54 + phase * 0.48
			elif weapon == "saforya":
				var reverse: bool = P.atk.i > 0
				var start_angle := 0.9 if reverse else -1.74
				a0 = start_angle if P.face > 0 else PI - start_angle
				sweep *= P.face * (-1.25 if reverse else 1.25)
			elif weapon == "matwa":
				sweep *= 0.75
			elif weapon == "seif":
				a0 = (-1.94 if P.face > 0 else PI - 1.94)
			elif weapon in ["pan", "tray"]:
				_front.draw_arc(center + Vector2(P.face * 22, 0), 13 + phase * 24, 0, TAU, 22, Color(c, (1.0-phase) * 0.55), 2)
			var sweep_direction := signf(sweep)
			var tip := center + Vector2.from_angle(a0 + sweep) * rad
			_front.draw_circle(tip, 3.0 if heavy else 2.0, Color(c.lightened(0.35), 0.65 * opacity))
			_front.draw_arc(center, rad, a0, a0 + sweep, 24, Color(c, 0.27 * opacity), 12 if heavy else 8)
			_front.draw_arc(center, rad - 2, a0 + 0.12 * sweep_direction, a0 + sweep, 24, Color(c, 0.85 * opacity), 5 if heavy else 3)
			_front.draw_arc(center, rad - 6, a0 + 0.35 * sweep_direction, a0 + sweep, 16, Color(c.lightened(0.27), 0.65 * opacity), 2)
			for spark_index in range(3 if heavy else 2):
				var direction := Vector2.from_angle(a0 + sweep - (spark_index + 1) * 0.26 * sweep_direction)
				_front.draw_line(center + direction * (rad - 5), center + direction * (rad + 6 + 8 * phase), Color(c.lightened(0.4), opacity * (1.0 - phase * 0.7)), 2.0, true)
		if MARKS.has(mark) and not W.get("pulse", false):
			var mc := Color(MARKS[mark].col)
			_front.draw_arc(Vector2(cx, cy), rad - 6, a0 + 0.2, a0 + 2.0, 14, Color(mc, 0.8), 3)
			if mark == "hot" and randf() < 0.5:
				var aa := a0 + randf() * 2.2
				parts.append({x = cx + cos(aa) * rad, y = cy + sin(aa) * rad, vx = R(-20, 20), vy = R(-80, -30), g = -30.0, life = 0.35, max = 0.35, col = Color("ffb347"), s = 2.0})
	if P.wrap > 0:   # caught by a laundry wraith: a sheet wrapped round Sotouhy
		var wy: float = P.y + 6 + sin(P.time * 9) * 1.5
		_front.draw_rect(Rect2(P.x - 3, wy, P.W + 6, 18), Color(0.95, 0.94, 0.9, 0.85))
		_front.draw_line(Vector2(P.x - 3, wy + 6), Vector2(P.x + P.W + 3, wy + 9), Color(0.7, 0.68, 0.75, 0.8), 1)
	if P.ward > 0:
		_front.draw_arc(Vector2(P.x + 10, P.y + 17), 26, 0, TAU, 24, Color(0.29, 0.66, 1.0, 0.6), 2)
	for p in lv.proj:
		match p.kind:
			"workshop_throw":
				var trail := Vector2(p.vx, p.vy).limit_length(420.0) * 0.075
				var tint := Color(WorkshopGear.GEAR[p.id].col)
				_front.draw_line(Vector2(p.x, p.y), Vector2(p.x, p.y) - trail, Color(tint, 0.4), 4.0, true)
				_front.draw_set_transform(Vector2(p.x, p.y), p.t * signf(p.vx) * 6, Vector2.ONE)
				WorkshopGear.draw_icon(_front, p.id, Vector2.ZERO, 2.0)
				_front.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			"fire":
				if p.t < 0.0:
					continue
				if p.get("district_style", -1) in [1, 11, 12]:
					preload("res://scripts/district_afareet.gd").draw_projectile(_front, p)
				else:
					_front.draw_circle(Vector2(p.x, p.y), 6, p.get("col", Color("ffb347")))
					_front.draw_circle(Vector2(p.x, p.y), 3, Color("fff1b0"))
			"rfire":
				_front.draw_circle(Vector2(p.x, p.y), 6, Color("9fe8ff"))
			"ring":
				if p.t >= 0:
					_front.draw_arc(Vector2(p.x, p.y), p.r, 0, TAU, 16, p.get("col", Color(0.86, 0.84, 0.92, 0.8)), 3)
			"photo":
				if p.t < 0:
					# the shadow on the ground warns where it will land
					_front.draw_rect(Rect2(p.x - 10, p.gy - 4, 20, 4), Color(0, 0, 0, 0.35))
				else:
					_front.draw_rect(Rect2(p.x - 9, p.y - 11, 18, 22), Color("f0e6d2"))
					_front.draw_rect(Rect2(p.x - 6, p.y - 8, 12, 12), Color("8a7a6a"))
			"slip":
				_front.draw_set_transform(Vector2(p.x, p.y), p.spin, Vector2.ONE)
				_front.draw_rect(Rect2(-9, -4, 18, 8), Color("2fb7a6"))
				_front.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
			"crack":
				_front.draw_rect(Rect2(p.x - 3, p.y - 6, 6, 12), Color("e0566b"))
			"qulla":   # a clay pot: round belly, narrow neck, a handle
				_front.draw_set_transform(Vector2(p.x, p.y), p.spin, Vector2.ONE)
				_front.draw_circle(Vector2(0, 2), 7, Color("2a1e22"))
				_front.draw_circle(Vector2(0, 2), 6, Color("c8784a"))
				_front.draw_rect(Rect2(-2.5, -8, 5, 6), Color("a8603a"))
				_front.draw_arc(Vector2(4, -3), 3, -1.2, 1.6, 6, Color("a8603a"), 1.5)
				_front.draw_line(Vector2(-4, 1), Vector2(4, 1), Color("e8a878"), 1)
				_front.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
			"ball":
				_front.draw_circle(Vector2(p.x, p.y), 6.5, Color("1e1a28"))
				_front.draw_circle(Vector2(p.x, p.y), 5.5, Color("f4f0e6"))
				for k in 3:   # patches that turn as it rolls
					var a: float = p.spin + k * TAU / 3
					_front.draw_circle(Vector2(p.x + cos(a) * 3, p.y + sin(a) * 3), 1.6, Color("1e1a28"))
			"bolt":
				if p.t >= 0:
					_front.draw_circle(Vector2(p.x, p.y), 4, Color("bfe9ff"))
			"dive":
				if p.t >= 0:
					var d := signf(p.vx) if p.vx != 0 else 1.0
					var o := Vector2(p.x, p.y)
					var fl := sin(p.t * 34 + p.ph)
					_front.draw_colored_polygon(Room2.ell_pts(o, 7, 4), Color("6a5a7a"))
					_front.draw_circle(o + Vector2(6 * d, -3), 3, Color("6a5a7a"))
					_front.draw_rect(Rect2(o.x + 6 * d - 1, o.y - 4, 2, 2), Color("ff4a3a"))
					_front.draw_colored_polygon(PackedVector2Array([o + Vector2(2 * d, -1), o + Vector2(-6 * d, -1 - fl * 10), o + Vector2(-8 * d, 1)]), Color("4a3a5a"))
			"flock":
				if p.t >= 0:
					var d := signf(p.vx)
					var o := Vector2(p.x, p.y)
					var fl := sin(p.t * 30 + p.ph)
					_front.draw_colored_polygon(Room2.ell_pts(o, 7, 4), Color("a8acbc"))
					_front.draw_circle(o + Vector2(6 * d, -3), 3, Color("a8acbc"))
					_front.draw_rect(Rect2(o.x + (8.5 if d > 0 else -11.5), o.y - 3.5, 3, 1.5), Color("e8a33a"))
					_front.draw_colored_polygon(PackedVector2Array([o + Vector2(2 * d, -1), o + Vector2(-6 * d, -1 - fl * 10), o + Vector2(-8 * d, 1)]), Color("7f8393"))
					_front.draw_line(o + Vector2(-8 * d, 0), o + Vector2(-30 * d, 0), Color(1, 1, 1, 0.15), 2)
			"lamp":
				_front.draw_line(Vector2(p.x, p.y - 9), Vector2(p.x, p.y - 5), Color("2a2030"), 1.5)
				_front.draw_rect(Rect2(p.x - 4, p.y - 5, 8, 10), Color("ffb347"))
				_front.draw_circle(Vector2(p.x, p.y), 9, Color(1, 0.7, 0.3, 0.3))
			"mist":
				for k in 4:
					_front.draw_circle(Vector2(p.x - signf(p.vx) * k * 8, p.y - 8 - k * 3 + sin(p.t * 9 + k) * 3), 10 - k, Color(0.8, 0.9, 1.0, 0.45 - k * 0.08))
			"ripple":
				if p.t >= 0 and p.t < 0.8:   # the warning: rings on the roof
					for k in 2:
						var r: float = fmod(p.t * 30 + k * 12, 24) + 4
						_front.draw_arc(Vector2(p.x, p.y - 2), r, PI, TAU, 12, Color(0.6, 0.85, 1.0, 0.8 - r / 40.0), 2)
				elif p.t >= 0.8:
					var h: float = 96.0 * clampf((p.t - 0.8) * 6, 0, 1) * clampf((1.4 - p.t) * 4, 0, 1)
					_front.draw_rect(Rect2(p.x - 12, p.y - h, 24, h), Color(0.55, 0.8, 1.0, 0.75))
					_front.draw_rect(Rect2(p.x - 6, p.y - h, 12, h), Color(0.85, 0.95, 1.0, 0.8))
			"pool":
				var fade := clampf(3.2 - p.t, 0, 1)
				_front.draw_rect(Rect2(p.x - 36, p.y - 4, 72, 4), Color(1, 0.45, 0.15, 0.7 * fade))
				for k in 6:
					var fx: float = p.x - 30 + k * 12
					var fh: float = 8 + sin(p.t * 14 + k * 1.7) * 4
					_front.draw_colored_polygon(PackedVector2Array([Vector2(fx - 5, p.y), Vector2(fx, p.y - fh), Vector2(fx + 5, p.y)]), Color(1, 0.7, 0.25, 0.85 * fade))
			"spark":
				var pts := PackedVector2Array()
				for k in 6:
					pts.append(Vector2(p.x - 7 + k * 2.8, p.y - 2 - randf() * 12))
				_front.draw_polyline(pts, Color("e8fbff"), 2)
				_front.draw_circle(Vector2(p.x, p.y - 5), 5, Color(0.6, 0.9, 1.0, 0.45))
	for f in lv.fx:
		var c: Color = f.get("col", Color("bfe9ff"))
		if f.kind == "impact":
			_draw_impact(f, c)
			continue
		if f.kind == "portal":   # round 26: a swirling smoke portal an afreet steps out of
			var q2: float = clampf(f.t / 0.5, 0, 1)
			var pr: float = 26.0 * sin(q2 * PI)
			_front.draw_circle(Vector2(f.x, f.y), pr, Color(0.12, 0.05, 0.2, 0.6 * (1.0 - q2)))
			for k in 3:
				_front.draw_arc(Vector2(f.x, f.y), pr * (0.5 + k * 0.22), f.t * 9 + k * 2.0, f.t * 9 + k * 2.0 + 3.6, 12, Color(c, 0.8 * (1.0 - q2)), 2)
			continue
		if f.kind == "pillar":   # the spirit's column: thins and fades as it rises
			var q: float = clampf(f.t / 0.5, 0, 1)
			var pw: float = 12.0 * (1.0 - q) + 1.0
			var top: float = f.y - f.h * (0.4 + q)
			_front.draw_rect(Rect2(f.x - pw / 2, top, pw, f.y - top), Color(c, 0.35 * (1.0 - q)))
			_front.draw_rect(Rect2(f.x - pw / 6, top, pw / 3, f.y - top), Color(1, 1, 1, 0.5 * (1.0 - q)))
			continue
		if f.kind == "pop":
			if f.t < 0.08:
				_front.draw_circle(Vector2(f.x, f.y), f.r * (0.6 if soft_flash() else 1.0), Color(c, c.a * (1.0 - f.t / 0.08) * (0.5 if soft_flash() else 1.0)))
			continue
		c.a = clampf(1.0 - f.t * 2, 0, 1)
		_front.draw_arc(Vector2(f.x, f.y), f.r, 0, TAU, 32, c, 4)
	for p in parts:
		var c: Color = p.col
		c.a *= clampf(p.life / p.max, 0, 1)
		if p.get("streak", false):
			_front.draw_line(Vector2(p.x, p.y), Vector2(p.x - p.vx * 0.025, p.y - p.vy * 0.025), c, p.s)
		else:
			if p.get("heart", false):   # round 25: a petted cat's hearts
				_front.draw_circle(Vector2(p.x - 1.5, p.y), 2.0, c); _front.draw_circle(Vector2(p.x + 1.5, p.y), 2.0, c)
				_front.draw_colored_polygon(PackedVector2Array([Vector2(p.x - 3.4, p.y + 0.6), Vector2(p.x + 3.4, p.y + 0.6), Vector2(p.x, p.y + 4.5)]), c)
				continue
			if p.get("glow", false):   # fireworks: a soft halo so they read against the night sky
				_front.draw_circle(Vector2(p.x, p.y), p.s * 1.8, Color(c.r, c.g, c.b, c.a * 0.3))
			_front.draw_rect(Rect2(p.x - p.s / 2, p.y - p.s / 2, p.s, p.s), c)

# ---------------------------------------------------------------- Godot-only afareet (scripts/extras.gd places them)

## the laundry wraith (عفريت الغسيل): floats above you, shivers, then drops. A hit wraps Sotouhy up (slower for a moment)
func _upd_wraith(e: Dictionary, dt: float, P, pcx: float, ecx: float, adx: float) -> void:
	var below: bool = P.y > e.y + 10 and P.y - e.y < 340
	if e.state == "hurt":
		e.vx *= 0.9; e.vy = 0.0
		if e.t > 0.3: e.state = "rise"; e.t = 0.0
	elif e.state == "wind":
		e.vx *= 0.8; e.vy = -20.0
		if e.t > 0.5:
			e.state = "drop"; e.t = 0.0; e.vy = 80.0; e.vx = 0.0
	elif e.state == "drop":
		e.vy = minf(580, e.vy + 1500 * dt)
		if P._overlap(e) and P.inv <= 0 and P.dash_t <= 0:
			var hp0: int = P.hp
			hurt(ecx, "Wrapped up by a laundry wraith", 10)
			if P.hp < hp0:   # only a real hit wraps you (not one the ward blocked)
				P.wrap = 1.4
		var below_t: String = room.tile_at(ecx, e.y + e.h + 4)
		if e.t > 1.0 or below_t == "#":
			e.state = "rise"; e.t = 0.0; e.vy = 0.0
			puff(ecx, e.y + e.h, 8, Color(0.95, 0.94, 0.9, 0.8), 90, -20, 3, 0.4)
	elif e.state == "rise":
		e.vx *= 0.9
		e.vy = lerpf(e.vy, -130, dt * 3)
		if e.y <= e.home_y or e.t > 2.5:
			e.state = "idle"; e.t = 0.0; e.cd = R(1.8, 2.6)
	else:
		e.vx = lerpf(e.vx, clampf((pcx - ecx) * 1.4, -105, 105), dt * 2)
		e.vy = (e.home_y + sin(e.anim * 2) * 10 - e.y) * 3
		e.face = signf(pcx - ecx) if pcx != ecx else e.face
		if below and adx < 40 and e.cd <= 0:
			e.state = "wind"; e.t = 0.0
	if e.get("kb_t", 0.0) > 0: e.vx *= 0.92
	e.x += e.vx * dt; e.y += e.vy * dt

## El-Ghaffir, the sleepless watchman (الغفير): the mid-boss who guards the door in the second district
func spawn_watchman() -> void:
	lv.mid_pending = false
	var b: Dictionary = lv.door.bld
	var hp := 260.0 + 110 * loop
	boss = {type = "watch", name = ["El-Ghaffir, the sleepless watchman", "الغفير اللي مابينامش"], x = b.x + b.w * 0.5, y = b.top - 380, w = 40, h = 84,
		hp = hp, max = hp, vx = 0.0, vy = 0.0, face = -1, state = "drop", t = 0.0, cd = 1.4, min_x = b.x + 24, max_x = b.x + b.w - 60, flash = 0.0,
		kb_t = 0.0, anim = 0.0, dead = false, top = b.top, phase = 1, next = 0}
	_tough(boss)
	lv.enemies.append(boss)
	say("El-Ghaffir won't let anyone near the door tonight!", "الغفير مش هيسيب حد يقرّب من الباب الليلة!", 3.0)

func _upd_watch(e: Dictionary, dt: float, pcx: float) -> void:
	var P := nour
	var ecx: float = e.x + e.w / 2.0
	var dir := signf(pcx - ecx) if pcx != ecx else 1.0
	if e.phase == 1 and e.hp < e.max * 0.65:
		e.phase = 2
		sfx("boom")
		float_text(ecx, e.y - 20, T("Who goes there?!", "مين هناك؟!"), "#ffd36b", true); shake(10); rumble(0.6, 0.6, 250)
	var sp := 1.3 if e.phase >= 2 else 1.0
	match e.state:
		"drop":
			e.vy += 1900 * dt; e.y += e.vy * dt
			if e.y + e.h >= e.top:
				e.y = e.top - e.h; e.vy = 0.0; e.state = "idle"; e.t = 0.0
				sfx("boom"); shake(10); rumble(0.7, 0.5, 250)
				puff(ecx, e.top, 24, "#c8aa82", 220, 100, 4, 0.6)
			return
		"idle":
			var want := pcx - dir * 70
			e.vx = lerpf(e.vx, clampf((want - ecx) * 2, -95, 95) * sp, dt * 3); e.face = dir
			e.cd -= dt * sp
			if e.cd <= 0:
				var order := ["sweep", "stomp", "whistle", "sweep", "stomp"] if e.phase >= 2 else ["sweep", "stomp", "sweep", "whistle"]
				if loop >= 1:   # from night 2 he also throws his lantern, which leaves fire on the floor
					order.insert(2, "lantern")
				var a: String = order[e.next % order.size()]
				e.next += 1
				if a == "whistle" and lv.enemies.filter(func(x): return not x.dead and x.type == "wraith").size() >= 2:
					a = "sweep"
				e.atk = a; e.state = "wind"; e.t = 0.0
		"wind":
			e.vx *= 0.8
			if e.atk != "sweep" or e.t < 0.2:
				e.face = dir
			if e.t > {sweep = 0.55, stomp = 0.7, whistle = 0.5, lantern = 0.6}[e.atk] / sp:
				e.t = 0.0
				if e.atk == "sweep":
					e.state = "sweep"; e.vx = e.face * 170.0
					sfx("swing", 0.9)
				elif e.atk == "lantern":
					var tx: float = clampf(pcx - ecx, -320, 320)
					lv.proj.append({kind = "lamp", x = ecx + e.face * 20, y = e.y + 10, vx = tx / 0.9, vy = -420.0, t = 0.0, floor = e.top})
					sfx("throw")
					e.state = "rec"
				elif e.atk == "stomp":
					e.state = "jump"; e.vy = -600.0; e.vx = clampf((pcx - ecx) * 1.3, -240, 240)
					sfx("jump", 0.8)
				else:
					for s2 in [-80, 80]:
						var wx := jclamp(pcx + s2, e.min_x - 20, e.max_x + 40)
						var w := {type = "wraith", x = wx, y = e.top - 230, w = 28, h = 34, hp = 30.0, max = 30.0, vx = 0.0, vy = 0.0, face = 1, state = "idle", t = 0.0,
							cd = 1.2, min_x = e.min_x, max_x = e.max_x, flash = 0.0, kb_t = 0.0, anim = R(0, 6), dead = false, home_y = e.top - 230}
						lv.enemies.append(w)
						puff(wx + 14, e.top - 214, 12, Color(0.95, 0.94, 0.9, 0.8), 100, -40, 4, 0.6)
					float_text(ecx, e.y - 20, T("*whistle*", "*صفّارة*"), "#e8f0ff")
					sfx("whistle")
					e.state = "rec"
		"sweep":
			var box := _watch_sweep_box(e)
			if _ov(box, P): hurt(ecx, "Swept by the watchman's stick", 18)
			e.vx *= 0.9
			if e.t > 0.25:
				if e.phase >= 2 and not e.get("twice", false):
					e.twice = true; e.state = "wind"; e.atk = "sweep"; e.t = 0.55 / sp - 0.22
				else:
					e.twice = false; e.state = "rec"; e.t = 0.0
		"jump":
			e.vy += 1900 * dt; e.y += e.vy * dt
			if e.vy > 0 and e.y + e.h >= e.top:
				e.y = e.top - e.h; e.vy = 0.0; e.vx = 0.0; e.state = "rec"; e.t = 0.0
				sfx("boom"); shake(11); rumble(0.8, 0.5, 250)
				puff(ecx, e.top, 26, "#c8aa82", 240, 100, 4, 0.6)
				sfx("zap")
				for d in [-1.0, 1.0]:
					lv.proj.append({kind = "spark", x = ecx + d * 20, y = e.top, vx = d * (240.0 if e.phase == 1 else 300.0), t = 0.0})
				if P.ground and absf(pcx - ecx) < 80 and absf(P.y + P.H - e.top) < 12:
					hurt(ecx, "Stomped by the watchman", 20)
		"rec":
			e.vx *= 0.85
			if e.t > 0.75: e.state = "idle"; e.t = 0.0; e.cd = R(0.9, 1.4)
	# he walks on the roof, never over a gap: a step with no floor under it is refused (jumps can cross)
	var nx := jclamp(e.x + e.vx * dt, e.min_x, e.max_x)
	if e.state == "jump" or absf(_ground_top(nx + e.w / 2.0, e.top - 12, e.top + 12) - e.top) < 14:
		e.x = nx
	else:
		e.vx = 0.0

func _watch_down(e: Dictionary) -> void:
	if main:
		main.slowmo = 0.35
	shake(13); rumble(0.9, 0.9, 500)
	for m in lv.enemies:
		if not m.dead and m.type == "wraith" and not is_same(m, e):
			m.dead = true
			puff(m.x + 14, m.y + 17, 10, Color(0.95, 0.94, 0.9, 0.8), 100, -40, 4, 0.6)
	for i in 14:
		lv.orbs.append({x = e.x + 18, y = e.y + 30, vx = R(-240, 240), vy = R(-400, -160), t = 0.0})
	for i in 6:
		lv.coins.append({x = e.x + 18 + R(-30, 30), y = e.y + 30 - i * 6, taken = false})
	lv.teas.append({x = e.x + 18, y = e.top - 16, taken = false})
	room.refresh()
	puff(e.x + 18, e.y + 36, 40, Color(0.2, 0.25, 0.45, 0.9), 260, -60, 6, 1.0)
	say("El-Ghaffir finally falls asleep. The door is open!", "الغفير نام أخيرًا. الباب اتفتح!", 4.0)

# ---------------------------------------------------------------- En-Nadaha (النداهة), the second full boss (Godot only)
## On night 2, 4... she waits on the last roof in Giza instead of the Great Afreet. From Egyptian folklore: a voice
## by the river that calls your name. She floats, keeps her distance, and between attacks she is open to hits.
## Attacks: "call" (pulls Sotouhy towards her; roll to break free), "mist" (two waves along the roof; jump),
## "water" (rings on the roof where Sotouhy stands, then columns of water). At half life she is faster and calls harder.

func spawn_nadaha() -> void:
	lv.boss_pending = false
	var b: Dictionary = lv.door.bld
	var hp := 380.0 + 150 * loop
	boss = {type = "nadaha", name = ["En-Nadaha, the voice by the river", "النداهة، الصوت اللي عند النيل"], x = b.x + b.w * 0.55, y = b.top - 120, w = 40, h = 92,
		hp = hp, max = hp, vx = 0.0, vy = 0.0, face = -1, state = "rise", t = 0.0, cd = 1.2, min_x = b.x + 30, max_x = b.x + b.w - 70, flash = 0.0,
		kb_t = 0.0, anim = 0.0, dead = false, top = b.top, phase = 1, next = 0, atk = ""}
	_tough(boss)
	lv.enemies.append(boss)
	shake(6)
	sfx("whistle", 0.5)
	say("A voice from the river is calling your name...", "صوت من ناحية النيل بينادي على اسمك...", 3.0)

func _upd_nadaha(e: Dictionary, dt: float, pcx: float) -> void:
	var P := nour
	var ecx: float = e.x + e.w / 2.0
	var dir := signf(pcx - ecx) if pcx != ecx else 1.0
	if e.phase == 1 and e.hp < e.max * 0.65:
		e.phase = 2
		say("Sotouhy... come to the river...", "يا سطوحي... تعالى عند النيل...", 2.0)
		shake(8); rumble(0.5, 0.5, 250)
	var sp := 1.25 if e.phase >= 2 else 1.0
	var hover: float = e.top - e.h - 14 + sin(e.anim * 2) * 8
	e.y = lerpf(e.y, hover + (10.0 if e.state == "rec" else 0.0), dt * 3)
	e.face = dir
	match e.state:
		"rise":
			if e.t > 1.2: e.state = "idle"; e.t = 0.0
		"idle":
			var want := pcx - dir * 170   # she keeps her distance
			e.vx = lerpf(e.vx, clampf((want - ecx) * 1.5, -110, 110) * sp, dt * 2)
			e.x = clampf(e.x + e.vx * dt, e.min_x, e.max_x)
			if e.cd <= 0:
				var order := ["call", "mist", "water"] if e.phase == 1 else ["water", "call", "mist", "water"]
				e.atk = order[e.next % order.size()]; e.next += 1
				e.state = "wind"; e.t = 0.0; e.vx = 0.0
				if e.atk == "water":   # the rings appear now, so there's time to move
					var n := 3 if e.phase == 1 else 5
					for k in n:
						var x: float = pcx + (k - (n - 1) / 2.0) * 64
						lv.proj.append({kind = "ripple", x = x, y = _ground_top(x, e.top - 40, e.top + 300), t = -0.12 * absf(k - (n - 1) / 2.0)})
		"wind":
			if e.t > 0.7 / sp:
				e.state = e.atk; e.t = 0.0
				match e.atk:
					"call":
						say("Sotouhy...", "يا سطوحي...", 1.4)
						sfx("whistle", 0.4)
					"mist":
						for s in [-1, 1]:
							lv.proj.append({kind = "mist", x = ecx + s * 16, y = e.top, vx = s * 250.0 * sp, t = 0.0})
						sfx("dash", 0.8)
		"call":   # pulls Sotouhy in unless they roll
			if P.dash_t <= 0:
				P.vx += signf(ecx - pcx) * 950.0 * sp * dt
				P.vx = clampf(P.vx, -320, 320)
			if _ov({x = e.x, y = e.y, w = e.w, h = e.h}, P): hurt(ecx, "Drawn in by En-Nadaha", 14)
			if e.t > 1.6: e.state = "rec"; e.t = 0.0
		"mist", "water":
			if e.t > (0.4 if e.atk == "mist" else 1.3): e.state = "rec"; e.t = 0.0
		"rec":   # tired: she sinks a little, and this is the moment to hit her
			if e.t > 1.0:
				e.state = "idle"; e.t = 0.0; e.cd = 1.6 / sp

func _nadaha_down(e: Dictionary) -> void:
	if main:
		main.slowmo = 0.3
	shake(14); rumble(1, 1, 700)
	for m in lv.enemies:
		if not m.dead and not is_same(m, e):
			m.dead = true
			puff(m.x + 12, m.y + 20, 10, Color(0.6, 0.8, 1.0, 0.8), 100, -40, 4, 0.6)
	for p in lv.proj:
		if p.kind in ["mist", "ripple"]:
			p.dead = true
	for i in 25:
		lv.orbs.append({x = e.x + 20, y = e.y + 40, vx = R(-260, 260), vy = R(-420, -160), t = 0.0})
	for i in 6:
		lv.coins.append({x = e.x + 20 + R(-30, 30), y = e.top - 20 - i * 6, taken = false})
	room.refresh()
	puff(e.x + 20, e.y + 46, 50, Color(0.55, 0.8, 1.0, 0.9), 260, -60, 6, 1.1)
	say("En-Nadaha's voice sinks into the river. Deliver the order!", "صوت النداهة غطس في النيل. وصّل الأوردر!", 4.0)

func _draw_nadaha(e: Dictionary, t: float) -> void:
	var fl: bool = e.flash > 0
	var cx: float = e.x + e.w / 2.0
	var by: float = e.y + e.h
	var f: float = e.face
	var a: float = clampf(e.t / 1.2, 0, 1) if e.state == "rise" else 1.0
	var wrap := (Color("f0f6ff") if not soft_flash() else Color("c8d8f0")) if fl else (Color("1c2a4a") if e.phase == 1 else Color("2a2050"))
	wrap.a = a
	var veil := Color(0.75, 0.85, 1.0, 0.35 * a)
	# the call: rings going out from her
	if e.state == "call":
		for k in 3:
			var r: float = fmod(e.t * 160 + k * 50, 150)
			draw_arc(Vector2(cx, e.y + 24), r, 0, TAU, 32, Color(0.6, 0.85, 1.0, (1.0 - r / 150.0) * 0.6), 2)
	# a hem of mist and water drops under her
	for k in 5:
		draw_circle(Vector2(cx - 16 + k * 8, by - 2 + sin(t * 4 + k) * 3), 7, Color(0.7, 0.85, 1.0, 0.3 * a))
	for k in 3:
		var dy: float = fmod(t * 60 + k * 23, 40)
		draw_rect(Rect2(cx - 10 + k * 10, by + dy, 2, 3), Color(0.6, 0.85, 1.0, (1.0 - dy / 40.0) * a))
	# the long black melaya, wider at the bottom, moving like water
	var sway: float = sin(t * 2.5) * 3
	draw_colored_polygon(PackedVector2Array([Vector2(cx - 18 + sway, by - 4), Vector2(cx + 18 + sway, by - 4), Vector2(cx + 9, e.y + 24), Vector2(cx - 9, e.y + 24)]), wrap)
	# arms: raised while she winds up or calls, otherwise held in
	var up: bool = e.state in ["wind", "call"]
	for s in [-1, 1]:
		var sh := Vector2(cx + s * 8, e.y + 30)
		var hand := sh + (Vector2(s * 16, -18) if up else Vector2(s * 6, 22))
		_rline(sh, hand, wrap, 4)
		draw_circle(hand, 2.5, Color(0.8, 0.85, 0.95, a))
	# head under the veil, long hair falling down the back, two pale eyes
	draw_circle(Vector2(cx, e.y + 16), 10, wrap)
	draw_colored_polygon(PackedVector2Array([Vector2(cx - f * 4, e.y + 8), Vector2(cx - f * 14, e.y + 50), Vector2(cx - f * 6, e.y + 52)]), Color(0.05, 0.05, 0.1, a))
	draw_colored_polygon(Room2.ell_pts(Vector2(cx, e.y + 18), 13, 16), veil)
	var eye := Color(0.85, 0.95, 1.0, a) if e.state != "rec" else Color(0.6, 0.7, 0.8, a)
	draw_rect(Rect2(cx + f * 2 - 5, e.y + 15, 3, 2), eye)
	draw_rect(Rect2(cx + f * 2 + 2, e.y + 15, 3, 2), eye)
	if e.state == "rec":   # tired
		draw_arc(Vector2(cx, e.y - 6), 4, PI, TAU, 8, Color(0.7, 0.85, 1.0, 0.6), 1)

func _draw_spark(e: Dictionary, t: float) -> void:
	var fl: bool = e.flash > 0
	var cx: float = e.x + e.w / 2.0
	var by: float = e.y + e.h
	var hot: bool = e.state == "wind"
	var body := (Color("f0f6ff") if not soft_flash() else Color("c8d8f0")) if fl else (Color("4a3a20") if e.get("elite", false) else Color("2a2438"))
	var wire := Color("ffe08a") if e.get("elite", false) else Color("7fe8ff")
	if hot:
		draw_circle(Vector2(cx, by - 18), 20 + sin(t * 40) * 2, Color(0.5, 0.9, 1.0, 0.22))
	for L in [-1, 1]:   # two cable legs
		draw_line(Vector2(cx + L * 5, by - 8), Vector2(cx + L * 8 + sin(e.anim * 8 + L) * 2, by), Color("1a1622"), 3)
	draw_colored_polygon(Room2.ell_pts(Vector2(cx, by - 19), 12, 13), body)
	for k in 4:   # loose cables crackling round it
		var a0: float = k * 1.6 + e.anim * (6.0 if hot else 2.0)
		var pts := PackedVector2Array()
		for j in 4:
			var a := a0 + j * 0.5
			var r := 13.0 + (randf() * 4 if hot else sin(a * 3) * 2)
			pts.append(Vector2(cx + cos(a) * r, by - 19 + sin(a) * r))
		draw_polyline(pts, wire, 1.5)
	var eye := Color("ff5a3a") if hot else Color("fff6c0")
	var ex: float = e.face * 3.0
	draw_rect(Rect2(cx - 6 + ex, by - 23, 4, 4), eye)
	draw_rect(Rect2(cx + 2 + ex, by - 23, 4, 4), eye)

func _draw_dish(e: Dictionary, t: float) -> void:
	var fl: bool = e.flash > 0
	var cx: float = e.x + e.w / 2.0
	var by: float = e.y + e.h
	var f: float = e.face
	var body := (Color("f0f6ff") if not soft_flash() else Color("c8d8f0")) if fl else (Color("e6cf86") if e.get("elite", false) else Color("d9dce2"))
	var inner := body.darkened(0.28)
	var dark := Color("2a2438")
	var my: float = e.y + 16   # the middle of the dish
	var fx: float = cx + f * 16   # the receiver on its arm, where the beam comes out
	# the beam, or the aiming line before it
	if e.state == "wind":
		var n := int(e.get("beam_len", 0.0) / 12)
		for k in n:
			if (k + int(t * 20)) % 2 == 0:
				draw_line(Vector2(fx + f * k * 12, my), Vector2(fx + f * (k * 12 + 6), my), Color(1, 0.3, 0.25, 0.8), 2)
	elif e.state == "beam":
		var L: float = e.get("beam_len", 0.0)
		draw_line(Vector2(fx, my), Vector2(fx + f * L, my), Color(0.6, 0.95, 1.0, 0.35), 14)
		var pts := PackedVector2Array()
		var k := 0.0
		while k <= L:
			pts.append(Vector2(fx + f * k, my + sin(k * 0.15 + t * 60) * 3))
			k += 10
		if pts.size() >= 2:
			draw_polyline(pts, Color("e8fbff"), 3)
	# cable roots, base and pole
	for r in [-1, 1]:
		draw_line(Vector2(cx + r * 6, by - 3), Vector2(cx + r * 12 + sin(e.anim * 5 + r) * 2, by), dark, 2)
	draw_rect(Rect2(cx - 8, by - 6, 16, 6), dark)
	draw_line(Vector2(cx, by - 5), Vector2(cx - f * 3, my + 8), dark, 4)
	# the dish, seen three-quarters on, turned towards where it aims; it shudders while it aims
	var wob: float = sin(t * 30) * 1.5 if e.state == "wind" else 0.0
	var c := Vector2(cx - f * 2, my + wob)
	draw_colored_polygon(Room2.ell_pts(c, 10, 18), dark)
	draw_colored_polygon(Room2.ell_pts(c, 9, 17), body)
	draw_colored_polygon(Room2.ell_pts(c + Vector2(f * 2, 0), 6, 13), inner)
	# the arm and the receiver
	draw_line(Vector2(c.x + f * 3, my + 12 + wob), Vector2(fx, my), dark, 2)
	draw_line(Vector2(c.x + f * 3, my - 12 + wob), Vector2(fx, my), dark, 1)
	draw_circle(Vector2(fx, my), 3, Color("ff5a3a") if e.state in ["wind", "beam"] else Color("fff6c0"))
	# eyes in the bowl
	var eye := Color("ff3a2a") if e.state in ["wind", "beam"] else Color("1a1020")
	draw_rect(Rect2(c.x + f * 2 - 4, my - 6 + wob, 3, 4), eye)
	draw_rect(Rect2(c.x + f * 2 + 1, my - 6 + wob, 3, 4), eye)
	draw_line(Vector2(c.x + f * 2 - 3, my + 4 + wob), Vector2(c.x + f * 2 + 3, my + 3 + wob), Color("1a1020"), 1)

## Abu Rigl Maslukha (أبو رجل مسلوخة), the bogeyman Egyptian kids are warned about: a tall, thin figure in a
## dark galabeya and a ragged scarf, with one leg wrapped in pale bandages. He crouches, leaps, and stomps.
func _draw_rigl(e: Dictionary, t: float) -> void:
	var fl: bool = e.flash > 0
	var cx: float = e.x + e.w / 2.0
	var by: float = e.y + e.h
	var f: float = e.face
	var robe := (Color("f4ecff") if not soft_flash() else Color("d8cce8")) if fl else (Color("7a5a32") if e.get("elite", false) else Color("5e4460"))
	var dark := Color("1a1222")
	var skin := Color("8a6a5a")
	var band := Color("e8dcc0")
	var crouch: float = 12.0 if e.state == "wind" else (6.0 if e.state in ["slam", "rec"] else 0.0)
	var air: bool = e.state == "leap"
	var walk: float = sin(e.anim * 6) * 4 if e.state == "chase" and absf(e.vx) > 5 else 0.0
	var hip := Vector2(cx, by - 22 + crouch * 0.5)
	# legs: the near one in bandages (striped), the far one bare and bony; tucked up in the air
	var kneeA := hip + Vector2(f * (8 if air else 4) + walk, 10 - (6 if air else 0) - crouch * 0.3)
	var kneeB := hip + Vector2(-f * (4 if air else 2) - walk, 10 - (6 if air else 0) - crouch * 0.3)
	var footA := Vector2(cx + f * 6 + walk * 1.5, by - (10 if air else 0))
	var footB := Vector2(cx - f * 4 - walk * 1.5, by - (12 if air else 0))
	_rline(hip, kneeB, dark, 5); _rline(kneeB, footB, dark, 4)
	draw_line(kneeB, footB, skin, 2)
	_rline(hip, kneeA, dark, 6); _rline(kneeA, footA, dark, 6)
	draw_line(kneeA, footA, band, 4)
	for k in 4:   # the bandage wraps
		var q: Vector2 = kneeA.lerp(footA, (k + 0.5) / 4.0)
		draw_line(q + Vector2(-3, -1), q + Vector2(3, 1), Color("b8a888"), 1)
	if int(t * 3 + e.x) % 3 == 0:   # a loose strip flapping
		draw_line(footA + Vector2(0, -8), footA + Vector2(-f * 8, -6 + sin(t * 12) * 2), band, 1)
	# the galabeya: a long tapering robe, flaring when he leaps
	var top := Vector2(cx, e.y + 14 + crouch)
	var flare: float = 16.0 if air else 11.0
	var robe_pts := PackedVector2Array([top + Vector2(-7, 0), top + Vector2(7, 0), hip + Vector2(flare, 4), hip + Vector2(-flare, 4)])
	draw_colored_polygon(robe_pts, dark)
	draw_colored_polygon(PackedVector2Array([robe_pts[0] + Vector2(1, 1), robe_pts[1] + Vector2(-1, 1), robe_pts[2] + Vector2(-2, -1), robe_pts[3] + Vector2(2, -1)]), robe)
	# long arms: raised high in the crouch and the leap, hanging otherwise
	var sh := top + Vector2(0, 4)
	var up: bool = e.state in ["wind", "leap"]
	for s2 in [-1, 1]:
		var hand: Vector2 = sh + (Vector2(s2 * 14, -16) if up else Vector2(s2 * 9 + f * 3, 26 + sin(e.anim * 3 + s2) * 2))
		_rline(sh, hand, dark, 4)
		draw_line(sh, hand, robe.lightened(0.1), 2)
		for c2 in 3:   # bony fingers
			draw_line(hand, hand + Vector2(s2 * (1 + c2), 4 + c2), skin, 1)
	# head: a ragged scarf, a long face, two lit eyes
	var hc := Vector2(cx + f * 2, e.y + 8 + crouch)
	draw_colored_polygon(Room2.ell_pts(hc, 7, 9), dark)
	draw_colored_polygon(Room2.ell_pts(hc + Vector2(f * 1, 1), 5, 7), skin.darkened(0.3))
	draw_colored_polygon(PackedVector2Array([hc + Vector2(-8, -3), hc + Vector2(8, -3), hc + Vector2(6, -9), hc + Vector2(-6, -10)]), robe.darkened(0.2))
	draw_line(hc + Vector2(-f * 6, -4), hc + Vector2(-f * 14, 2 + sin(t * 6) * 3), robe.darkened(0.2), 2)   # the scarf's tail
	var eye := Color("ffcf4a") if e.state not in ["wind", "leap"] else Color("ff4a2a")
	draw_rect(Rect2(hc.x + f * 1 - 3, hc.y - 1, 2, 2), eye)
	draw_rect(Rect2(hc.x + f * 1 + 1, hc.y - 1, 2, 2), eye)
	if e.state == "rec":   # catching his breath
		for k in 2:
			draw_circle(hc + Vector2(f * 9 + k * f * 4, -2 - k * 4 - fmod(t * 8, 4)), 1.5 + k, Color(1, 1, 1, 0.35))

## the haunted pigeon tower (برج الحمام الملبوس): a wooden lattice coop on stilts, with a flag, red eyes in the
## gaps, and pigeons on the roof until it sends them diving
## the phantom tuk-tuk: a see-through, sickly green three-wheeler with a cracked headlight. Winding up, the
## light flickers and a beam shows the lane it will charge down; charging, it leans forward and smears.
func _draw_tuktuk(e: Dictionary, t: float) -> void:
	var X: float = roundf(e.x / 2) * 2; var Y: float = e.y
	var f: float = e.face
	var hurt: bool = e.flash > 0
	var body := Color(0.55, 0.12, 0.16, 0.85) if not hurt else Color(1, 1, 1, 0.95)
	var glow := Color(0.55, 1.0, 0.7)
	var cx: float = X + e.w / 2.0
	if e.state == "wind" and (soft_flash() or int(t * 14) % 2 == 0):   # the lane it's about to charge down
		var bx: float = cx + f * 22
		draw_colored_polygon(PackedVector2Array([Vector2(bx, Y + 14), Vector2(bx + f * 380, Y - 6), Vector2(bx + f * 380, Y + 38), Vector2(bx, Y + 22)]), Color(1, 1, 0.75, 0.14))
	var lean: float = f * (4.0 if e.state == "charge" else 0.0)
	if e.state == "charge":
		for k in 3:
			draw_rect(Rect2(X - f * (10 + k * 12), Y + 8, e.w, 20), Color(glow, 0.12 - k * 0.03))
	draw_circle(Vector2(cx, Y + 18), 34, Color(glow, 0.06 + 0.03 * sin(t * 5)))
	draw_colored_polygon(PackedVector2Array([Vector2(X + 4 + lean, Y + 2), Vector2(X + e.w - 6 + lean, Y + 2), Vector2(X + e.w, Y + 14), Vector2(X + e.w, Y + 28), Vector2(X, Y + 28), Vector2(X, Y + 10)]), body)
	draw_rect(Rect2(X + 3 + lean, Y, e.w - 10, 3), Color(0.15, 0.05, 0.08, 0.9))
	var wx: float = X + (e.w - 18 if f > 0 else 6)
	draw_rect(Rect2(wx, Y + 8, 12, 10), Color(glow, 0.35))
	draw_rect(Rect2(X + 4, Y + 18, e.w - 8, 2), Color(1, 0.85, 0.4, 0.6))
	var rear_wheel := Vector2(cx - f * (e.w * 0.5 - 8.0), Y + 30)
	draw_circle(rear_wheel, 5, Color(0.08, 0.06, 0.1, 0.9))
	draw_circle(rear_wheel, 2, Color(glow, 0.7))
	var hx: float = X + (e.w - 2 if f > 0 else 2)
	var rear: float = cx - f * 11.0
	draw_rect(Rect2(rear - 8, Y - 5, 16, 6), body)
	draw_line(Vector2(rear - 6, Y - 3), Vector2(rear - 6, Y + 18), Color("362032"), 3)
	draw_circle(Vector2(hx - f * 4, Y + 33), 5, Color("1b1421"))
	draw_arc(Vector2(hx - f * 4, Y + 33), 4, PI, TAU, 12, Color("e6a66e"), 1.3)
	var on: bool = e.state != "wind" or int(t * 14) % 2 == 0
	draw_circle(Vector2(hx, Y + 16), 4, Color(1, 1, 0.75) if on else Color(0.3, 0.3, 0.2))
	if e.state == "rec":   # stalled: smoke from the engine
		draw_circle(Vector2(X + (4 if f > 0 else e.w - 4), Y + 4 - fmod(t * 20, 14)), 3 + fmod(t * 6, 3), Color(0.7, 0.7, 0.75, 0.5))

func _draw_tower(e: Dictionary, t: float) -> void:
	var fl: bool = e.flash > 0
	var cx: float = e.x + e.w / 2.0
	var by: float = e.y + e.h
	var wood := (Color("fff2d8") if not soft_flash() else Color("e0d0b0")) if fl else (Color("c89a4a") if e.get("elite", false) else Color("8a6a4a"))
	var dark := Color("2a1e22")
	var shiver: float = sin(t * 40) * 1.5 if e.state == "wind" else 0.0
	# stilts and a cross brace
	for s2 in [-1, 1]:
		draw_line(Vector2(cx + s2 * 12, by), Vector2(cx + s2 * 9, by - 18), dark, 3)
	draw_line(Vector2(cx - 11, by - 4), Vector2(cx + 10, by - 16), dark, 1)
	draw_line(Vector2(cx + 11, by - 4), Vector2(cx - 10, by - 16), dark, 1)
	# the lattice box
	var bx: float = cx - 16 + shiver
	var top: float = e.y + 14
	var hh: float = by - 18 - top
	draw_rect(Rect2(bx - 1, top - 1, 34, hh + 2), dark)
	draw_rect(Rect2(bx, top, 32, hh), wood.darkened(0.45))
	for k in 5:   # slats
		draw_line(Vector2(bx + 3 + k * 6.5, top), Vector2(bx + 3 + k * 6.5, top + hh), wood, 2)
	for k in 3:
		draw_line(Vector2(bx, top + 4 + k * hh / 3.0), Vector2(bx + 32, top + 4 + k * hh / 3.0), wood, 1)
	# eyes glowing in the gaps
	var eye := Color("ff4a3a") if e.state in ["wind", "rec"] else Color("ffcf4a")
	for k in 2:
		draw_rect(Rect2(bx + 9 + k * 11, top + hh * 0.45, 3, 2), eye)
	# the roof cap and the flag on its pole
	draw_colored_polygon(PackedVector2Array([Vector2(bx - 4, top), Vector2(bx + 36, top), Vector2(cx + shiver, top - 10)]), dark)
	draw_colored_polygon(PackedVector2Array([Vector2(bx - 2, top - 1), Vector2(bx + 34, top - 1), Vector2(cx + shiver, top - 8)]), wood)
	draw_line(Vector2(cx + shiver, top - 9), Vector2(cx + shiver, e.y - 6), dark, 1)
	var wave: float = sin(t * 6) * 2
	draw_colored_polygon(PackedVector2Array([Vector2(cx + shiver, e.y - 6), Vector2(cx + 10 + shiver, e.y - 3 + wave), Vector2(cx + shiver, e.y)]), Color("d84a4a"))
	# pigeons perched on the cap while it's calm
	if e.state == "idle" or e.state == "hurt":
		for k in 2:
			var px: float = bx + 6 + k * 18
			var py: float = top - 3 - k * 2
			draw_colored_polygon(Room2.ell_pts(Vector2(px, py), 4, 2.5), Color("9a9ca8"))
			draw_circle(Vector2(px + (3 if k == 0 else -3), py - 2), 1.8, Color("9a9ca8"))
	elif e.state == "wind":   # cooing: little notes
		for k in 2:
			var ny: float = top - 14 - fmod(t * 30 + k * 8, 16)
			draw_circle(Vector2(cx + (k * 2 - 1) * 8, ny), 1.5, Color(1, 1, 1, 0.6))

func _draw_wraith(e: Dictionary, t: float) -> void:
	var fl: bool = e.flash > 0
	var cx: float = e.x + e.w / 2.0
	var ty: float = e.y
	var c := (Color("ffffff") if not soft_flash() else Color("e8e8f0")) if fl else (Color("f2dca0") if e.get("elite", false) else Color("ece9e0"))
	var shake_x: float = sin(t * 50) * 2 if e.state == "wind" else 0.0
	var flap: float = 6.0 if e.state == "drop" else 3.0
	var pts := PackedVector2Array([Vector2(cx - 12 + shake_x, ty + 4), Vector2(cx + 12 + shake_x, ty + 4)])
	for k in 7:   # the wavy hem
		var u := 1.0 - k / 6.0
		pts.append(Vector2(cx - 14 + u * 28 + shake_x, ty + e.h - 2 + sin(e.anim * 6 + k) * flap * (1 if k % 2 else -0.5)))
	draw_colored_polygon(pts, c)
	draw_line(Vector2(cx - 12 + shake_x, ty + 12), Vector2(cx + 12 + shake_x, ty + 16), Color(0.75, 0.72, 0.78, 0.7), 1)
	# clothespins still on it
	draw_rect(Rect2(cx - 9 + shake_x, ty, 3, 6), Color("c87a4a"))
	draw_rect(Rect2(cx + 6 + shake_x, ty, 3, 6), Color("4a8ac8"))
	var eye := Color("ff3a2a") if e.state == "wind" or e.state == "drop" else Color("2a1a30")
	draw_rect(Rect2(cx - 7 + shake_x, ty + 13, 5, 6), eye)
	draw_rect(Rect2(cx + 2 + shake_x, ty + 13, 5, 6), eye)

static func _watch_sweep_box(e: Dictionary) -> Dictionary:
	var center: float = e.x + e.w / 2.0
	return {x = center if e.face > 0 else center - 100.0, y = e.y + 8.0, w = 100.0, h = e.h - 8.0}

func _draw_watch_warning(e: Dictionary, x: float, y: float) -> void:
	var origin := Vector2(x, y)
	var ink := Color("21172b")
	var accent := Color("ffd78f")
	draw_circle(origin, 11, ink)
	match e.get("atk", ""):
		"sweep":
			var box := _watch_sweep_box(e)
			var lane := Rect2(box.x, box.y, box.w, box.h)
			draw_rect(lane, Color(accent, 0.11))
			draw_rect(lane, Color(accent, 0.6), false, 2)
			var direction: float = e.face
			draw_polyline(PackedVector2Array([origin + Vector2(-3 * direction, -5), origin + Vector2(4 * direction, 0), origin + Vector2(-3 * direction, 5)]), accent, 2)
		"stomp":
			draw_polyline(PackedVector2Array([origin + Vector2(-5, -4), origin + Vector2(0, 3), origin + Vector2(5, -4)]), accent, 2)
			draw_line(origin + Vector2(-6, 7), origin + Vector2(6, 7), accent, 2)
		"whistle":
			for radius in [4.0, 7.0]:
				draw_arc(origin, radius, -0.85, 0.85, 8, accent, 1.5)
			draw_circle(origin, 2, accent)
		"lantern":
			draw_colored_polygon(PackedVector2Array([origin + Vector2(0, -7), origin + Vector2(5, 1), origin + Vector2(0, 7), origin + Vector2(-5, 1)]), accent)

func _draw_impact(effect: Dictionary, tint: Color) -> void:
	var fade := clampf(1.0 - effect.t / 0.22, 0.0, 1.0) * (0.55 if soft_flash() else 1.0)
	if fade <= 0.0:
		return
	var center := Vector2(effect.x, effect.y)
	var radius: float = effect.r
	for sector in [-1, 0, 1]:
		var angle: float = sector * 0.75
		var ray := Vector2(cos(angle) * effect.dir, sin(angle))
		var cross := ray.orthogonal() * (2.0 if sector else 4.0)
		var inner := center + ray * (radius * 0.30)
		var outer := center + ray * radius
		var middle := inner.lerp(outer, 0.42)
		_front.draw_colored_polygon(PackedVector2Array([inner, middle + cross, outer, middle - cross]), Color(tint, fade))

func _draw_noor_shot(box: Dictionary, direction: float, tint: Color, age: float, weapon: String, pulse: int) -> void:
	var y: float = box.y + box.h / 2.0
	var start := Vector2(box.x if direction > 0 else box.x + box.w, y)
	var end := Vector2(box.x + box.w if direction > 0 else box.x, y)
	var strength := clampf(1.0 - age / 0.07, 0.0, 1.0) * (0.55 if soft_flash() else 1.0)
	var spread := minf(12.0, box.h * 0.32) if weapon == "maqroota" else 2.0
	_front.draw_colored_polygon(PackedVector2Array([start + Vector2(0, -3), end + Vector2(0, -spread), end + Vector2(0, spread), start + Vector2(0, 3)]), Color(tint, strength * 0.30))
	match weapon:
		"maqroota":
			start.y += -3.0 if pulse == 1 else 3.0
			_front.draw_arc(start, 4.0 + age * 100.0, -PI * 0.65, PI * 0.65, 12, Color(tint, strength * 0.55), 2.0)
			for offset in [-spread, 0.0, spread]:
				_front.draw_line(start, end + Vector2(0, offset), Color(tint.lightened(0.35), strength * 0.75), 1.5)
		"ali":
			var dash_a := start.lerp(end, 0.18 + age * 5.0)
			var dash_b := start.lerp(end, 0.58 + age * 5.0)
			_front.draw_line(start, dash_a, Color(tint, strength * 0.75), 1.5)
			_front.draw_line(dash_b, end, Color(tint.lightened(0.35), strength), 2.0)
		"motaaded":
			_front.draw_line(start, end, Color(tint.lightened(0.35), strength), 3.0)
			_front.draw_circle(start, 6.0, Color(tint, strength * 0.37))
			for offset in [-3.0, 3.0]:
				_front.draw_line(start + Vector2(0, offset), end, Color(tint, strength * 0.45), 1)
		_:
			_front.draw_line(start, end, Color(tint.lightened(0.35), strength), 2.0)
	_front.draw_circle(start, 4.0, Color(tint, strength * 0.7))

func _draw_watch(e: Dictionary, t: float) -> void:
	var fl: bool = e.flash > 0
	var cx: float = e.x + e.w / 2.0
	var by: float = e.y + e.h
	var f: float = e.face
	var robe := (Color("f0f0ff") if not soft_flash() else Color("c8c8e0")) if fl else (Color("5a3a8a") if e.phase >= 2 else Color("3a4f8f"))
	var skin := Color("a898c0")
	draw_set_transform(Vector2(cx, by), 0, Vector2(f * 1.2, 1.2))
	# ghostly hem fading into smoke
	for k in 4:
		draw_circle(Vector2(-10 + k * 7, -4 + sin(t * 5 + k) * 2), 6, Color(robe, 0.5))
	draw_colored_polygon(PackedVector2Array([Vector2(-14, -6), Vector2(14, -6), Vector2(11, -52), Vector2(-11, -52)]), robe)
	draw_rect(Rect2(-12, -34, 24, 4), Color("1a1430"))   # sash
	draw_circle(Vector2(0, -59), 9, skin)
	draw_colored_polygon(Room2.ell_pts(Vector2(0, -68), 11, 5), Color("ece6da"))   # turban
	draw_rect(Rect2(-6, -55, 12, 2), Color("2a2030"))   # moustache
	var eye := Color("ff6a3a") if e.state == "wind" else Color("ffe08a")
	draw_rect(Rect2(1, -62, 3, 3), eye); draw_rect(Rect2(-5, -62, 3, 3), eye)
	# the stick (nabboot) with a lantern hung on it
	var ang := -2.3 if e.state == "wind" else (0.2 if e.state == "sweep" else -1.2)
	if e.state == "wind" and e.atk == "whistle":
		ang = -1.2
		draw_rect(Rect2(6, -58, 6, 3), Color("d8d8e0"))   # the whistle
	var hand := Vector2(10, -40)
	var tip := hand + Vector2(cos(ang), sin(ang)) * 46
	_rline(hand, tip, Color("7a5a3a"), 3)
	draw_circle(tip + Vector2(0, 6), 5, Color("ffb347"))
	draw_circle(tip + Vector2(0, 6), 9, Color(1, 0.7, 0.3, 0.25))
	if e.state == "sweep":
		draw_arc(hand, 50, -0.9, 0.5, 12, Color(1, 0.85, 0.5, 0.6), 4)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
