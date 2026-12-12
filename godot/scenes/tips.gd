extends RefCounted
## First-time tips (Godot only): each tip shows once, the first time its moment comes up, and is remembered in
## Save.meta.tips. At most one every 14 s, only while playing. Settings → Tips turns them off.
## To add a tip: add an entry to TIPS (id, English, Masri; {attack} and the like become the player's keys)
## and a line in `_due()` that says when it is due.

const TIPS := [
	["counter", "Tip: hit an afreet while it winds up (the !) for a COUNTER. It does much more damage.", "نصيحة: اضرب العفريت وهو بيجهّز ضربته (العلامة !) عشان تعمل مرتدّة. بتوجع أكتر بكتير."],
	["roll", "Tip: {dash} rolls through attacks. Roll just as a hit lands for a perfect dodge, which fills your mana.", "نصيحة: {dash} بيدحرجك من وسط الضرب. اتدحرج لحظة الضربة تعمل زوغة حلوة وتملا المانا."],
	["wall", "Tip: press {jump} against a wall to climb it, or jump away to cross a gap.", "نصيحة: دوس {jump} وانت لازق في الحيطة عشان تطلع عليها، أو نط بعيد عشان تعدّي فجوة."],
	["heavy", "Tip: hold {attack} for a heavy hit that knocks afareet flying.", "نصيحة: اضغط {attack} كتير عشان ضربة تقيلة بتطيّر العفاريت."],
	["map", "Tip: {map} opens the map. Move the cursor to a room and press {jump} to set a waypoint.", "نصيحة: {map} بيفتح الخريطة. حرّك المؤشر لأوضة ودوس {jump} عشان تحط علامة."],
	["skill", "Tip: your mana is full. Press {skill} for a Noor skill.", "نصيحة: المانا مليانة. دوس {skill} عشان مهارة النور."],
	["slam", "Tip: in the air, hold {move_down} and press {attack} to slam down on the afareet below.", "نصيحة: وانت في الهوا، اضغط {move_down} ودوس {attack} عشان تدبّ على العفاريت اللي تحتك."],
	["spark", "Tip: a spark afreet sends sparks along the floor. Jump over them.", "نصيحة: عفريت الكهربا بيبعت شرارة على الأرض. نط فوقها."],
	["dish", "Tip: a satellite dish afreet turns slowly. When the red line shows, jump or roll, or get behind it.", "نصيحة: عفريت الدش بيلف بالراحة. لما الخط الأحمر يبان، نط أو اعمل رول، أو لف وراه."],
	["rigl", "Tip: when Abu Rigl Maslukha crouches, he's about to leap at you. Keep running, then hit him while he catches his breath.", "نصيحة: لما أبو رجل مسلوخة يوطّي يبقى هينط عليك. فضّل تجري، واضربه وهو بياخد نفسه."],
	["tower", "Tip: a haunted pigeon tower coos before its pigeons dive. They fly in a straight line, so step aside, then break the tower.", "نصيحة: برج الحمام الملبوس بيهدل قبل ما الحمام ينزل. الحمام بيطير في خط مستقيم، فاتحرك على جنب، واكسر البرج."],
	["props", "Tip: some districts have their own tricks. Watch for Helwan steam vents, rest in a Maadi pool, or land safely on an El-Shobak haystack.", "نصيحة: فيه أحياء ليها حركاتها. خلي بالك من فتحات بخار حلوان، وريّح في حمام سباحة المعادي، وانزل بأمان على كومة قش الشوبك."],
	["tuktuk", "Tip: a phantom tuk-tuk honks and flashes its light before it charges. Jump over it, then hit it while it's stalled.", "نصيحة: توكتوك العفاريت بيزمّر ونوره بيرعش قبل ما يجري. نط من فوقه، واضربه وهو عطلان."],
	["airdash", "Tip: you can dash once in mid-air. Press {jump}, then {dash} to clear a wide gap, and press {attack} during a dash for a dash strike.", "نصيحة: تقدر تزق مرة وإنت في الهوا. دوس {jump} وبعدين {dash} عشان تعدّي فجوة واسعة، ودوس {attack} وإنت بتزق عشان تعمل زقّة ضاربة."],
	["wraith", "Tip: a laundry wraith drops on you from above. Keep moving, or hit it while it shivers.", "نصيحة: عفريت الغسيل بينزل عليك من فوق. خليك بتتحرك، أو اضربه وهو بيترعش."],
]

var _cool := 4.0
var _last_hp := -1
var _hurt := false

func _text(s: String) -> String:
	var ctl: Node = Engine.get_main_loop().root.get_node_or_null("Controls")
	for a in ["attack", "jump", "dash", "map", "skill", "move_down"]:
		s = s.replace("{%s}" % a, ctl.key_name(a) if ctl else a)
	return s

## call every physics tick while playing
func update(main: Node, dt: float) -> void:
	var P = main.nour
	if _last_hp >= 0 and P.hp < _last_hp:
		_hurt = true
	_last_hp = P.hp
	_cool -= dt
	if _cool > 0 or not Save.settings.get("tips", true) or main.hud.has_message():
		return
	var seen: Array = Save.meta.get("tips", [])
	for tp in TIPS:
		if seen.has(tp[0]) or not _due(main, tp[0]):
			continue
		seen.append(tp[0])
		Save.meta.tips = seen
		Save.save_meta()
		main.hud.say(_text(tp[1]), _text(tp[2]), 6.0, true)
		_cool = 14.0
		return

func _near(main: Node, type: String, r: float, state := "") -> bool:
	var P = main.nour
	for e in main.combat.lv.enemies:
		if not e.dead and (type == "" or e.type == type) and (state == "" or e.state == state) and Vector2(e.x - P.x, e.y - P.y).length() < r:
			return true
	return false

func _due(main: Node, id: String) -> bool:
	var P = main.nour
	match id:
		"counter": return _near(main, "", 240, "wind")
		"roll": return _hurt
		"wall": return P.wall_dir != 0 and not P.ground
		"heavy": return main.run.delivered > 0 and P.weapon != "motaaded" and main.run.time > 30
		"map": return main.run.rooms >= 4
		"skill": return P.skill != "" and P.mana >= P.mana_max - 0.5
		"slam": return main.run.delivered > 0 and not P.ground and main.run.time > 75
		"spark": return _near(main, "spark", 420)
		"wraith": return _near(main, "wraith", 380)
		"dish": return _near(main, "dish", 440)
		"rigl": return _near(main, "rigl", 460)
		"tower": return _near(main, "tower", 460)
		"tuktuk": return _near(main, "tuktuk", 460)
		"props": return main.room.lv.get("props", []).any(func(o): return absf(o.x - main.nour.x) < 360 and absf(o.y - main.nour.y) < 200)
		"airdash": return main.run.delivered > 0 and main.run.time > 25 and not P.ground
	return false
