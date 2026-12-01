extends RefCounted
## Workshop gear and its shared pixel art for pickups, the HUD and combat.

const GEAR := {
	matwa = {name = "Matwa", ar = "مطاوة", d = "Fast close-range cuts. The third hit slows the afreet.", dA = "ضربات قريبة وسريعة. التالتة بتبطّأ العفريت.", col = "#d5e5f1", cost = 30, art = ["..211...","...121..","...11...","..11....",".33.....","33......"], dmg = [8,8,15], combo = 3, reach = 38, h = 34, wind = 0.045, act = 0.085, rec = 0.12, kb = 100, slow = 1.3},
	senga = {name = "Senga", ar = "سنجة", d = "A wide sweep followed by a heavy shove.", dA = "ضربة واسعة وبعدها زقّة تقيلة.", col = "#e8daab", cost = 45, art = ["..11111.","..12222.","...111..","..11....",".33.....","33......"], dmg = [14,24], combo = 2, reach = 67, h = 49, wind = 0.13, act = 0.13, rec = 0.25, kb = 280},
	tanaya = {name = "Tanaya", ar = "تناية", d = "A hooked swing that pulls afareet toward you.", dA = "ضربة معقوفة بتشدّ العفاريت ناحيتك.", col = "#99c5ff", cost = 40, art = ["....111.","...1..1.","...1.11.","..1.....",".33.....","33......"], dmg = [11,15], combo = 2, reach = 61, h = 43, wind = 0.09, act = 0.12, rec = 0.2, kb = -160},
	kazlak = {name = "Kazlak", ar = "كازلك", d = "A narrow thrust. The finisher deals extra damage.", dA = "طعنة ضيّقة. آخر ضربة ضررها أعلى.", col = "#e8ac69", cost = 45, art = ["......12","....121.","..121...","..31....",".33.....","3......."], dmg = [10,17], combo = 2, reach = 68, h = 24, wind = 0.075, act = 0.09, rec = 0.19, kb = 135, critLast = true},
	kanzaya = {name = "Kanzaya", ar = "كانزاية", d = "A rattling finisher knocks nearby afareet back.", dA = "آخر خبطة بترجّ وبتزقّ العفاريت اللي حواليك.", col = "#a0dc9f", cost = 50, art = [".1.1.1..",".333331.","1332233.",".332233.","1333331.","..111..."], dmg = [11,19], combo = 2, reach = 48, h = 43, wind = 0.09, act = 0.1, rec = 0.23, kb = 170, shock = true},
	saforya = {name = "Saforya", ar = "سافوريا", d = "A quick blade that rewards interrupting an attack.", dA = "نصل سريع ضرره أعلى لما تقطع هجمة عفريت.", col = "#c2f0ff", cost = 45, art = ["....122.","....112.","...11...","..11....",".133....",".33....."], dmg = [10,12], combo = 2, reach = 45, h = 34, wind = 0.055, act = 0.09, rec = 0.15, kb = 130, counter = 2.1},
	maqroota = {name = "Maqroota", ar = "مقروطة", d = "A short-range burst of Noor with a long recovery.", dA = "دفعة نور على مسافة قريبة وبعدها وقفة طويلة.", col = "#ffad76", cost = 65, art = ["..11111.","..32222.",".333....","333.....","33......","........"], dmg = [31], combo = 1, reach = 57, h = 48, wind = 0.18, act = 0.11, rec = 0.44, kb = 320, pulse = true},
	seif = {name = "Sword", ar = "سيف", d = "A long, rising slash that catches afareet overhead.", dA = "ضربة طويلة طالعة لفوق بتلحق العفاريت اللي فوقك.", col = "#c9ddfa", cost = 70, art = ["......12",".....12.","....12..",".3.12...","..33....","33.3...."], dmg = [16,23], combo = 2, reach = 78, h = 74, wind = 0.13, act = 0.13, rec = 0.27, kb = 225},
	ali = {name = "Ali", ar = "آلي", d = "Three quick Noor pulses build a combo.", dA = "تلات دفعات نور سريعة بتعمل كومبو.", col = "#79ecde", cost = 80, art = ["..111112","..33311.","333.33..",".3..3...","........","........"], dmg = [6,7,12], combo = 3, reach = 105, h = 28, wind = 0.055, act = 0.08, rec = 0.13, kb = 105, pulse = true},
	motaaded = {name = "Motaaded", ar = "متعدد", d = "The second hit sweeps behind Abu Saree too.", dA = "الضربة التانية بتلفّ وتضرب ورا أبو سريع كمان.", col = "#da9cf0", cost = 70, art = ["1..11..1",".121121.","..2222..","...33...","...33...","...33..."], dmg = [13,19], combo = 2, reach = 62, h = 49, wind = 0.1, act = 0.12, rec = 0.24, kb = 225, back_sweep = true},
	bricks = {name = "Sack of bricks", ar = "شوال طوب", d = "A heavy throw that knocks afareet away from where it lands.", dA = "رمية تقيلة بتزقّ العفاريت بعيد عن مكان ما تقع.", col = "#e6a281", cost = 55, art = ["...33...","..3333..",".322233.",".322233.",".333333.","..3333.."], cd = 3.8, dmg = 25, radius = 69},
	molotov = {name = "Molotov wick", ar = "فتيل مولوتوف", d = "Throws a ghostly flame that singes afareet over time.", dA = "بيرمي شعلة عفاريت بتحرقهم شوية بشوية.", col = "#ff8958", cost = 65, art = ["...12...","..121...","...33...","..3333..","..3223..","..3333.."], cd = 4.5, dmg = 12, radius = 59},
	pepsi = {name = "Pepsi bottles", ar = "ازايز بيبسي", d = "Three fizzy throws fan out and briefly slow afareet.", dA = "تلات إزازات بيفرّقوا وبيبطّأوا العفاريت شوية.", col = "#79aaff", cost = 50, art = [".3...3..",".13..13.",".22..22.",".11..11.",".22..22.",".11..11."], cd = 3.1, dmg = 7, radius = 29},
}

static func unlocks() -> Array:
	var entries := []
	for id in GEAR:
		var gear: Dictionary = GEAR[id]
		entries.append({id = id, g = "◇", name = gear.name, an = gear.ar, d = gear.d, dA = gear.dA, max = 1, cost = [gear.cost]})
	return entries

static var _textures: Dictionary = {}

static func icon_texture(id: String) -> Texture2D:
	if _textures.has(id):
		return _textures[id]
	var gear: Dictionary = GEAR[id]
	var accent := Color(gear.col)
	var grip := Color("633e4c")
	match id:
		"kanzaya": grip = Color("307858")
		"maqroota", "ali": grip = Color("3d4858")
		"bricks": grip = Color("a16f55")
		"molotov": grip = Color("75477f")
		"pepsi": grip = Color("bcc8d1")
	var colors := [accent.darkened(0.24), accent.lightened(0.55), grip]
	var image := Image.create_empty(10, 8, false, Image.FORMAT_RGBA8)
	var ink := Color("1a1124")
	for y in gear.art.size():
		var row: String = gear.art[y]
		for x in row.length():
			if row[x] != ".":
				var point := Vector2i(x + 1, y + 1)
				for edge in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
					image.set_pixelv(point + edge, ink)
	for y in gear.art.size():
		var row: String = gear.art[y]
		for x in row.length():
			if row[x] != ".":
				image.set_pixel(x + 1, y + 1, colors[int(row[x]) - 1])
	var texture := ImageTexture.create_from_image(image)
	_textures[id] = texture
	return texture

static func draw_icon(canvas: CanvasItem, id: String, center: Vector2, pixel: float) -> void:
	var extent := Vector2(10, 8) * pixel
	canvas.draw_texture_rect(icon_texture(id), Rect2(center - extent / 2, extent), false)
