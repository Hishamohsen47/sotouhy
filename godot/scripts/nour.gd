extends Node2D
## Abu Saree, the night courier. Movement is a line-by-line port of step() in game/index.html (web 0.6.0),
## so the jump arc, coyote time, wall jump, mantle and fast-fall feel exactly the same.
## Don't swap this for CharacterBody2D / move_and_slide: the level fairness rules depend on these numbers.
##
## Variables keep the web names (x, y = top-left of a 20×34 box in world pixels; vx, vy = speed).
## Combat (attacks, slam, heavy) is Phase 3; the slots are here so the port stays line-for-line.

signal jumped
signal landed(hard: bool)
signal hurt(amount: int, cause: String)
signal fell(amount: int)
signal coin

const TS := 30
const W := 20.0
const H := 34.0
const GRAVITY := 1900.0
const JUMP_V := -680.0
const MAX_FALL := 950.0
const COYOTE := 0.1
const BUFFER := 0.13
## wall jump tuning: same = jumps per wall, total = per airtime, grace = seconds you can still jump after leaving the wall
const WALL := {same = 3, total = 8, grace = 0.16, slide = 120.0, climb_vx = 150.0, cross_vx = 430.0}

var room: Node2D   # scripts/room.gd

var x := 0.0
var y := 0.0
var vx := 0.0
var vy := 0.0
var ground := false
var face := 1
var coyote := 0.0
var buffer := 0.0
var air := 0
var dash_t := 0.0
var roll_cd := 0.0
var can_dash := true   # kept for the web port's slam bounce; air dashes are counted in air_dashes
var air_dashes := 0     # dashes used since leaving the ground (Godot: one free air dash per jump, two with "Tuk-tuk burst")
var dodged := false
var inv := 0.0
const MAX_FLASKS := 3
const FLASK_HEAL := 35
const MANA_PER_SECOND := 1.0

var flasks := MAX_FLASKS
var outfit := 0
var hp := 100
var max_hp := 100
var wall_t := 0.0
var wall_dir := 0
var wall_j := 0
var wall_all := 0
var wall_s = null
var wall_lock := 0.0
var sliding := false
var bounced := false
var slam := false
var atk = null
var on = null
var safe := Vector2.ZERO
var safe_t := 0.0
var floor_safe := {}
var sx := 1.0
var sy := 1.0
var anim := 0.0
var mantles := 0
var coins := 0
var noor := 0

# combat state (Phase 3), same names as the web's P
var combat: Node2D            # scripts/combat.gd, or null in movement-only tests
var weapon := "stick"
var weapon_alt := ""
var weapon_slot := 0
var weapon_cd := 0.0
var weapon_alt_cd := 0.0
var sec := ""                 # legacy scripted projectile tests and photo presets
var sec_cd := 0.0
var skill := "nova"
var skill_cd := 0.0
var skill_alt := ""
var skill_alt_cd := 0.0
var mana := 60.0
var mana_max := 100.0
var mana_flash := 0.0
var ward := 0.0
var rush := 0.0   # a goal on match night: faster for a moment (Godot only)
var wrap := 0.0   # wrapped in a laundry wraith's sheet: slower while > 0 (Godot only)
var chg := -1.0               # charge time while attack is held (-1 = not charging)
var charge_slot := 0
var combo := 0
var combo_t := 0.0
var combo_pop := 0.0
var trail := 100.0            # the life bar's damage trail
var hp_flash := 0.0
var hp_hold := 0.0
var glide := false
var time := 0.0

## this run's kiosk perks (perks on the web; newRun resets them). Movement ones are read here, the rest in combat.gd and main.gd
var perks := {}
const PERKS0 := {second = false, lock = false, shatta = false, pogo = false, cat = false, regen = 0, double = false, dash = false,
	glide = false, magnet = false, spring = 0, charm = false, mult = 1, dmg = 0, cdMul = 1.0, feast = false}

func _init() -> void:
	reset_perks()

func reset_perks() -> void:
	perks = PERKS0.duplicate()

## held inputs, set every tick by main.gd (or by tests)
var inp := {left = false, right = false, down = false, jump = false, attack = false, weapon_alt = false}
var touch_x := 0.0

func weapon_at(slot: int) -> String:
	return weapon_alt if slot == 1 else weapon

func weapon_slot_cd(slot: int) -> float:
	return weapon_alt_cd if slot == 1 else weapon_cd

func set_weapon_slot_cd(slot: int, cooldown: float) -> void:
	if slot == 1:
		weapon_alt_cd = cooldown
	else:
		weapon_cd = cooldown

func mark_at(slot: int) -> String:
	return mark_alt if slot == 1 else mark

func held_weapon() -> String:
	if atk:
		return atk.get("weapon", weapon_at(weapon_slot))
	var held := weapon_at(weapon_slot)
	return weapon if held.is_empty() else held

func attack_held(slot: int) -> bool:
	return bool(inp.get("weapon_alt" if slot == 1 else "attack", false))

@onready var sprite: Sprite2D = get_node_or_null("Sprite")

func place(p: Vector2) -> void:
	ghosts.clear()
	x = p.x; y = p.y; vx = 0; vy = 0; safe = p; wrap = 0.0; rush = 0.0
	floor_safe.clear()
	safe_t = 0.0
	ground = false; dash_t = 0; wall_t = 0; sliding = false; on = null

# ---------------------------------------------------------------- button presses (onJump, onJumpUp, onDash)

func drink_flask() -> bool:
	if flasks <= 0 or hp <= 0 or hp >= max_hp:
		return false
	flasks -= 1
	hp = mini(max_hp, hp + FLASK_HEAL)
	trail = hp
	hp_flash = 1.0
	return true

func regenerate_mana(dt: float) -> void:
	mana = minf(mana_max, mana + dt * MANA_PER_SECOND)

func on_jump() -> void:
	buffer = BUFFER

func on_jump_up() -> void:
	if vy < -260 and not bounced:
		vy = -260

## how many dashes you get in the air before you land: one always, two with the "Tuk-tuk burst" kiosk perk
func air_dash_max() -> int:
	return 2 if perks.dash else 1

func on_dash() -> void:
	if dash_t > 0 or roll_cd > 0:
		return
	if not ground and air_dashes >= air_dash_max():
		return
	if not ground:
		air_dashes += 1
		can_dash = false
		sx = 1.3; sy = 0.75   # a stretch for the burst
	dodged = false
	_sfx("dash")
	dash_t = 0.3
	roll_cd = 0.45
	atk = null
	chg = -1
	vy = 0.0 if ground else minf(vy, 0.0)
	if inp.left:
		face = -1
	elif inp.right:
		face = 1
	elif not is_zero_approx(touch_x):
		face = int(signf(touch_x))
	vx = face * 450.0
	_rumble(0.2, 0.4, 110)

# ---------------------------------------------------------------- the step (one 1/120 s tick)

func step(dt: float) -> void:
	time += dt
	if roll_cd > 0:
		roll_cd -= dt
	if sec_cd > 0: sec_cd -= dt
	if weapon_cd > 0: weapon_cd = maxf(0.0, weapon_cd - dt)
	if weapon_alt_cd > 0: weapon_alt_cd = maxf(0.0, weapon_alt_cd - dt)
	if skill_cd > 0: skill_cd -= dt
	if skill_alt_cd > 0: skill_alt_cd -= dt
	if ward > 0: ward -= dt
	mana = minf(mana_max, mana + dt * 2.5 * (1 + perks.regen))
	if hp_hold > 0:
		hp_hold -= dt
	elif trail > hp:
		trail = maxf(hp, trail - dt * maxf(40.0, (trail - hp) * 3))
	if trail < hp:
		trail = hp
	hp_flash = maxf(0.0, hp_flash - dt * 3)
	mana_flash = maxf(0.0, mana_flash - dt * 3)
	if combat:
		# charged heavy attack: hold attack for CHARGE seconds, then let go
		if chg >= 0:
			if attack_held(charge_slot) and dash_t <= 0:
				chg += dt
			else:
				if chg >= combat.CHARGE and dash_t <= 0:
					combat.start_heavy(charge_slot)
				chg = -1
		combat.update(dt)
	# horizontal
	var want := (1 if inp.right else 0) - (1 if inp.left else 0)
	var strength := 1.0
	if not inp.left and not inp.right:
		want = int(signf(touch_x))
		strength = absf(touch_x)
	if dash_t > 0:
		dash_t -= dt
		if dash_t <= 0:
			vx *= 0.45
	else:
		var acc := 3400.0 if ground else 1950.0
		var mx := 110.0 if (atk and ground) else 270.0
		if atk and ground and combat:
			match held_weapon():
				"ali": mx = 220.0
				"motaaded": mx = 55.0 if atk.ph == "act" else 85.0
		if wrap > 0:
			wrap -= dt
			mx *= 0.55
		if rush > 0:
			rush -= dt
			mx *= 1.35
		if perks.get("runner", false):   # the "Rooftop runner" kiosk perk (Godot only)
			mx *= 1.12
		if wall_lock > 0:
			wall_lock -= dt
		elif want != 0:
			mx *= strength
			face = want
			if absf(vx) > mx and signf(vx) == want:
				vx = want * maxf(mx, absf(vx) - 2400 * dt)
			else:
				var turning := vx * want < 0.0
				vx = move_toward(vx, want * mx, acc * dt * (1.35 if turning and ground else 1.0))
		else:
			var fr := (3200.0 if ground else 500.0) * dt
			if ground and combat != null and combat.lv.get("event", "") == "rain":   # rain night: wet roofs, you slide a little
				fr *= 0.3
			vx = 0.0 if absf(vx) <= fr else vx - signf(vx) * fr
	# vertical
	coyote = COYOTE if ground else coyote - dt
	buffer -= dt
	var jv: float = JUMP_V * (1 + perks.spring * 0.12)
	var same_max: int = WALL.same + (1 if perks.cat else 0)
	if buffer > 0:
		if coyote > 0:
			vy = jv; coyote = 0; buffer = 0; air = 1 if perks.double else 0; bounced = false
			sx = 0.8; sy = 1.25
			_sfx("jump")
			jumped.emit()
		elif wall_t > 0 and wall_j < same_max and wall_all < WALL.total:
			var cross := want == -wall_dir
			if cross:
				vy = jv * 0.98; vx = -wall_dir * WALL.cross_vx; wall_lock = 0.2
			else:
				vy = jv; vx = -wall_dir * WALL.climb_vx; wall_lock = 0.07
			face = -wall_dir; wall_t = 0; wall_j += 1; wall_all += 1; buffer = 0; bounced = false; sliding = false
			sx = 0.8; sy = 1.2
			_sfx("jump")
			jumped.emit()
		elif air > 0:
			vy = jv * 0.9; air -= 1; buffer = 0; bounced = false
			_sfx("djump")
			jumped.emit()
	if dash_t <= 0:
		var gravity_scale := 1.15 if vy > 65.0 and not ground else 1.0
		vy += GRAVITY * gravity_scale * dt
		if atk and not ground and vy > 0 and not slam:
			vy *= exp(-5.0 * dt)
		glide = (perks.glide or (combat != null and combat.weapon_spec(held_weapon()).get("float", false))) and inp.jump and vy > 0
		sliding = wall_t > 0 and vy > 0 and want != -wall_dir and wall_j < same_max and wall_all < WALL.total
		var ff: bool = inp.down and vy > 0 and not sliding and not glide and not slam   # fast-fall: hold down in the air
		if ff:
			vy += 1100 * dt
		var max_fall: float = WALL.slide * (0.7 if perks.cat else 1.0) if sliding else (150.0 if glide else (1250.0 if ff else MAX_FALL))
		if vy > max_fall:
			vy = max_fall
	# move & collide
	var was_ground := ground
	var prev_vy := vy
	room.update_movers(dt, self)
	if sliding and want == 0 and wall_lock <= 0:
		vx = wall_dir * 60
	x += vx * dt
	var hit_w := 0
	var hit_s = null
	if wall_t > 0:
		wall_t -= dt
	for s in room.solids:
		if s.x > x + 60 or s.x + s.w < x - 60:
			continue
		if _overlap(s):
			if vx > 0:
				x = s.x - W; hit_w = 1; hit_s = s
			elif vx < 0:
				x = s.x + s.w; hit_w = -1; hit_s = s
			vx = 0
	# ledge mantle: pushing into a wall whose top is at head or chest height pulls Abu Saree up onto it
	if hit_w != 0 and not ground and room.maze and dash_t <= 0 and want == hit_w and vy > -300 and not slam and not atk:
		var wx := x + W + 3 if hit_w > 0 else x - 3
		var nx := x + W - 3 if hit_w > 0 else x + 3
		var r := int(ceil((y - 12) / TS))
		while r * TS <= y + 22:
			var ty: float = r * TS
			if room.tile_at(wx, ty + 4) == "#" and _open(wx, ty - TS + 4) and _open(wx, ty - 2 * TS + 4) \
					and _open(nx, ty - TS + 4) and _open(nx, ty - 2 * TS + 4) and not _prop_blocks(x + hit_w * 10, ty - H):
				y = ty - H; x += hit_w * 10; vy = 0; vx = hit_w * 90; hit_w = 0; mantles += 1
				sx = 1.15; sy = 0.85
				landed.emit(false)
				break
			r += 1
	if hit_w != 0 and not ground and dash_t <= 0 and (want == hit_w or (want == 0 and sliding)):
		if not is_same(hit_s, wall_s) or hit_w != wall_dir:
			wall_j = 0; wall_s = hit_s
		wall_t = WALL.grace; wall_dir = hit_w
	var prev_bottom := y + H
	y += vy * dt
	ground = false
	on = null
	var landed_on = null
	for s in room.solids:
		if s.x > x + 60 or s.x + s.w < x - 60:
			continue
		if _overlap(s):
			if vy > 0:
				y = s.y - H; vy = 0; ground = true; landed_on = s
			elif vy < 0:
				y = s.y + s.h; vy = 0
	var drop: bool = inp.down and not slam
	if vy >= 0:
		for o in room.oneway:
			if drop and (o.get("plat", false) or o.get("springy", false)):
				continue
			if x + W > o.x and x < o.x + o.w and prev_bottom <= o.y + 2 and y + H >= o.y:
				y = o.y - H
				if o.get("springy", false):
					vy = -560 * (1 + perks.spring * 0.12); bounced = true; o.wob = 1.0
					_sfx("bounce", 0.7)
				else:
					vy = 0; ground = true; on = o
	if not ground and vy >= 0 and y + H >= room.bounds.y1:
		y = room.bounds.y1 - H; vy = 0; ground = true
		x = clampf(x, room.bounds.x0, room.bounds.x1 - W)
	# down-slam: bounce off whatever you land on
	if slam and combat:
		combat.slam_step(prev_bottom)
	# satellite dishes launch you
	for d in room.dishes:
		if vy >= 0 and x + W > d.x + 6 and x < d.x + d.w - 6 and y + H >= d.y and prev_bottom <= d.y + 16:
			y = d.y - H; vy = -1120 * (1 + perks.spring * 0.12); bounced = true; ground = false; air = 1 if perks.double else 0
			_sfx("bounce")
			d.glint = 1.0
			_rumble(0.5, 0.3, 140)
	if ground:
		can_dash = true; air_dashes = 0; slam = false; wall_j = 0; wall_all = 0; wall_s = null; wall_t = 0; sliding = false
		if not was_ground:
			if prev_vy > 500:
				sx = 1.25; sy = 0.78
				_rumble(0.25, 0.35, 90)
			landed.emit(prev_vy > 500)
			air = 1 if perks.double else 0
		if landed_on and landed_on.get("wall", false) and room.maze:
			safe_t += dt
			if safe_t > 0.25 and room.tile_at(x - 6, y + H + 4) == "#" and room.tile_at(x + W + 6, y + H + 4) == "#" and not _hazard_near():
				safe = Vector2(x, y)
				floor_safe[_recovery_floor(y)] = safe
	else:
		safe_t = 0
	sx = lerpf(sx, 1, dt * 10)
	sy = lerpf(sy, 1, dt * 10)
	anim += dt * (absf(vx) / 270.0 if ground else 0.5)
	if inv > 0:
		inv -= dt
	# A cistern is a hazard; a marked gap on a rooftop is an opening.
	var in_pit := false
	for p in room.pits:
		if not p.get("surface", false) and _overlap(p):
			in_pit = true
			break
	if in_pit:
		var recovery := _pit_recovery()
		var fd := 20 if combat == null else maxi(1, roundi(20 * combat.assist_mul()))   # the assist setting covers falls too
		hp -= fd
		if hp <= 0 and perks.charm:
			perks.charm = false
			hp = 1
			if combat:
				combat.float_text(x, y - 30, combat.T("Blue eye charm saved you", "الخرزة الزرقا نجّدتك"), "#7fd8ff")
		if hp <= 0:
			if combat:
				hp = 0
				combat.died.emit("Fell into an old cistern")
				return
			hp = max_hp   # movement-only tests: no death
		if not recovery.is_finite():
			if combat:
				hp = 0
				combat.died.emit("Fell into an old cistern")
			return
		x = recovery.x; y = recovery.y - 4; vx = 0; vy = 0; inv = 1.6
		_rumble(0.7, 0.5, 250)
		fell.emit(fd)
	# rebar
	var hb := {x = x + 3, y = y + 4, w = W - 6, h = H - 6}
	for z in room.hazards:
		if _rects(hb, z):
			take_hit(z.x + z.w / 2.0, "Stepped on rebar", 10)
	if combat:
		combat.after_step(dt, prev_bottom)
	# coins: "Exact change" pulls them in, "Tip jar" counts each one twice
	var moved := false
	for c in room.coins:
		if c.taken:
			continue
		var dx: float = x + 10 - c.x
		var dy: float = y + 17 - c.y
		var d := sqrt(dx * dx + dy * dy)
		if perks.magnet and d < 130:
			c.x += dx * dt * 8; c.y += dy * dt * 8
			moved = true
		if d < 22:
			c.taken = true; coins += perks.mult
			moved = true
			coin.emit()
	if moved:
		room.refresh()

## hurt(fromX, cause, dmg) on the web: combat.gd does the full version (ward, combo, perfect dodge, death)
func take_hit(from_x: float, cause: String, dmg: int) -> void:
	if combat:
		combat.hurt(from_x, cause, dmg)
		return
	if inv > 0 or dash_t > 0:
		return
	hp -= dmg
	if hp <= 0:
		hp = max_hp
	inv = 1.4
	vx = (-1 if x < from_x else 1) * 300.0
	vy = -430
	_rumble(0.9, 0.6, 280)
	hurt.emit(dmg, cause)

# ---------------------------------------------------------------- helpers

func _sfx(name: String, vol := 1.0) -> void:
	var au: Node = get_node_or_null("/root/Audio") if is_inside_tree() else null
	if au:
		au.sfx(name, vol)

func _rumble(weak: float, strong: float, ms: int) -> void:
	if not is_inside_tree():
		return
	var c := get_node_or_null("/root/Controls")
	if c:
		c.rumble(weak, strong, ms)

func _overlap(b) -> bool:
	return x < b.x + b.w and x + W > b.x and y < b.y + b.h and y + H > b.y

func _rects(a, b) -> bool:
	return a.x < b.x + b.w and a.x + a.w > b.x and a.y < b.y + b.h and a.y + a.h > b.y

func _open(px: float, py: float) -> bool:
	var t: String = room.tile_at(px, py)
	return t != "#" and t != "w"

func _prop_blocks(px: float, py: float) -> bool:
	var box := {x = px, y = py, w = W, h = H - 1}
	for o in room.solids:
		if not o.get("wall", false) and _rects(box, o):
			return true
	return false

func _recovery_floor(at_y: float) -> int:
	return room.cell_of(x + W * 0.5, at_y + H * 0.5) / int(room.lv.maze.cols)

func _pit_recovery() -> Vector2:
	var floor_index := _recovery_floor(y)
	if floor_safe.has(floor_index):
		return floor_safe[floor_index]
	if _recovery_floor(safe.y) == floor_index:
		return safe
	var cell: Dictionary = room.cell_at(x + W * 0.5, y + H * 0.5)
	var best := Vector2.INF
	var distance := INF
	for row in range(4, room.TROW):
		var foot_y: float = cell.y + row * room.TS
		for col in range(1, room.TCOL - 1):
			var foot_x: float = cell.x + (col + 0.5) * room.TS
			if (room.tile_at(foot_x, foot_y + 4) != "#"
					or room.tile_at(foot_x, foot_y - 5) != "."
					or room.tile_at(foot_x, foot_y - H) != "."):
				continue
			var point := Vector2(foot_x - W * 0.5, foot_y - H)
			var offset := point.distance_squared_to(Vector2(x, y))
			if offset < distance:
				best = point
				distance = offset
	return best

func _hazard_near() -> bool:
	for z in room.hazards:
		if absf(z.x - x) < 70 and absf(z.y - y - H) < 40:
			return true
	return false

# ---------------------------------------------------------------- drawing (drawCourier on the web)

## afterimages: while dashing, a fading copy of the current frame is dropped every 35 ms (cyan on the
## ground, gold in the air, warm white for the dash strike). They stay where they were left in the world.
func _ghost_step(dt: float) -> void:
	var dashing: bool = dash_t > 0 or (atk != null and atk.get("dash", false))
	_ghost_t -= dt
	if dashing and _ghost_t <= 0 and sprite.visible:
		_ghost_t = 0.035
		var col := Color(1.0, 0.95, 0.8) if atk != null else (Color(0.45, 0.85, 1.0) if air_dashes == 0 else Color(1.0, 0.78, 0.3))
		ghosts.append({p = Vector2(x, y), f = sprite.frame, fl = sprite.flip_h, sc = sprite.scale, a = 0.55, col = col})
		if ghosts.size() > 7:
			ghosts.pop_front()
	for g in ghosts:
		g.a -= dt * 2.6
	ghosts = ghosts.filter(func(g): return g.a > 0)
	if not ghosts.is_empty() or dashing or curse > 0 or _was_hexed:
		queue_redraw()
	_was_hexed = curse > 0

func _draw() -> void:
	if outfit != 0 and sprite != null and sprite.visible:
		var shade := Color("244650") if outfit == 1 else Color("703e36")
		var light := Color("8be4d9") if outfit == 1 else Color("f8c779")
		draw_colored_polygon(PackedVector2Array([Vector2(4, 14), Vector2(15, 13), Vector2(17, 29), Vector2(5, 29)]), shade)
		if outfit == 1:
			draw_arc(Vector2(10, 10), 9, PI, TAU, 13, shade, 4)
			draw_line(Vector2(5, 8), Vector2(16, 8), light, 2)
		else:
			draw_rect(Rect2(4, 3, 12, 5), shade)
			draw_line(Vector2(8, 16), Vector2(15, 28), light, 3)
	if sprite != null and sprite.visible and (absf(vx) > 30.0 or not ground):
		var collar := Vector2(W / 2.0 - face * 3.0, 12.0)
		var tail := collar + Vector2(-face * (10.0 + minf(absf(vx) / 22.0, 16.0)), -4.0 + sin(time * 15.0) * 3.0)
		var fold := collar.lerp(tail, 0.55) + Vector2(0, 3)
		draw_polyline(PackedVector2Array([collar, fold, tail]), Color("582636"), 5)
		draw_polyline(PackedVector2Array([collar, fold, tail]), Color(["e89468", "8be4d9", "f8c779"][outfit]), 2)
	if curse > 0:   # hexed: violet wisps circle him and an eye glows over his head
		for k in 5:
			var a := time * 2.2 + k * TAU / 5
			var pc := Vector2(W / 2.0 + cos(a) * 18, H / 2.0 + sin(a * 1.3) * 16)
			draw_circle(pc, 2.5 + sin(time * 6 + k) * 0.8, Color(0.62, 0.35, 1.0, 0.75))
			draw_circle(pc - Vector2(cos(a), sin(a * 1.3)) * 4, 1.5, Color(0.62, 0.35, 1.0, 0.35))
		var ey := -14.0 + sin(time * 3) * 2
		draw_colored_polygon(PackedVector2Array([Vector2(W / 2.0 - 7, ey), Vector2(W / 2.0, ey - 4), Vector2(W / 2.0 + 7, ey), Vector2(W / 2.0, ey + 4)]), Color(0.75, 0.55, 1.0, 0.85))
		draw_circle(Vector2(W / 2.0, ey), 2.0, Color(0.15, 0.05, 0.25))
	if sprite == null or sprite.texture == null or ghosts.is_empty():
		return
	var tex: Texture2D = sprite.texture
	var fw: float = tex.get_width() / float(sprite.hframes)
	var fh: float = tex.get_height()
	for g in ghosts:
		draw_set_transform(g.p - position + sprite.position, 0.0, g.sc)
		var dst := Rect2(sprite.offset.x + (fw if g.fl else 0.0), sprite.offset.y, -fw if g.fl else fw, fh)
		draw_texture_rect_region(tex, dst, Rect2(g.f * fw, 0, fw, fh), Color(g.col, g.a))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

var mark := ""          # Godot round 24: the craft mark on the weapon you hold (combat.MARKS), "" for none
var mark_n := 0         # hits landed, for the Sharp mark
var mark_alt := ""
var mark_alt_n := 0
var curse := 0          # Godot round 23: afareet left to defeat before a hexed parcel's curse lifts (0 = not hexed)
var ghosts: Array = []   # Godot round 22: afterimages left behind by a dash (and the dash strike)
var _ghost_t := 0.0
var _was_hexed := false

func _process(_dt: float) -> void:
	position = Vector2(x, y)
	if sprite == null:
		return
	_ghost_step(_dt)
	sprite.show_behind_parent = outfit != 0
	if sprite.show_behind_parent:
		queue_redraw()
	# frames, per docs/SPRITES.md: 0–1 idle · 2–7 run · 8 jump · 9 fall · 10–13 roll · 14–15 attack
	var f := 0
	var fc := face
	if slam:
		f = 15
	elif dash_t > 0:
		f = 10 + mini(3, int(floor((1 - dash_t / 0.3) * 4)))
	elif atk:
		f = 14 if atk.ph == "wind" else 15
	elif not ground:
		f = 8 if vy < 0 else 9
	elif absf(vx) > 20:
		f = 2 + int(floor(anim * 11 / TAU * 6)) % 6
	else:
		f = int(floor(time * 2)) % 2
	if sliding:
		f = 9
		fc = -wall_dir
	sprite.frame = f
	sprite.flip_h = fc < 0
	sprite.scale = Vector2(2 * sx, 2 * sy)
	var lean := clampf(vx / 1700.0, -0.17, 0.17) if not slam and dash_t <= 0.0 and not sliding else 0.0
	if sliding:
		lean = -wall_dir * 0.18
	elif dash_t > 0.0:
		lean = face * 0.16
	if not ground and not slam and dash_t <= 0.0 and not sliding:
		lean += fc * clampf(vy / 5000.0, -0.07, 0.08)
	sprite.rotation = lerp_angle(sprite.rotation, lean, minf(_dt * 16.0, 1.0))
	queue_redraw()
	# blink while invincible after a hit
	# (with "Reduced flashing" he goes see-through instead of blinking, and the charge glow is steady)
	var soft: bool = combat != null and combat.soft_flash()
	var hurt_blink: bool = inv > 0 and dash_t <= 0
	sprite.visible = soft or not (hurt_blink and int(time * 20) % 2 == 0)
	# glowing while a heavy attack is fully charged
	var charged: bool = combat != null and chg >= combat.CHARGE
	if charged and (soft or int(time * 18) % 2 == 0):
		sprite.modulate = Color(1.25, 1.15, 0.95) if soft else Color(1.6, 1.4, 0.9)
	else:
		sprite.modulate = Color.WHITE
	if soft and hurt_blink:
		sprite.modulate.a = 0.6
