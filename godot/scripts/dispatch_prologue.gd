extends RefCounted

const STOPS := [
	{x = 350.0, person = ["Teta Zeinab", "تيتا زينب"], color = "c296bd", location = ["Teta's rooftop", "سطح تيتا"],
		controls = [], cards = [
			["teta", "Leila's trapped under the old radio room. The street flooded and the lights went out. I heard her knock three times before the line died.", "ليلى محبوسة تحت أوضة الراديو القديمة. الشارع غرق والنور قطع. سمعتها بتخبط تلات مرات قبل ما الخط يفصل.", "teta"],
			["teta", "Take this battery to Am Sayed's stockroom. If she knocks again, tell her we're coming.", "خد البطارية دي لمخزن عم سيد. لو سمعتها بتخبط تاني قول لها إحنا جايين.", "teta"]]},
	{x = 745.0, person = ["Am Sayed", "عم سيد"], color = "dbab74", location = ["Am Sayed's stockroom", "مخزن عم سيد"],
		controls = [{x = 470.0, y = 330.0, n = ["spare fuse", "الفيوز الاحتياطي"]}], cards = [
			["sayed", "Good, you found a fuse. The old one blew when the water reached the meter. I'll fit this one to the battery and seal it.", "كويس إنك لقيت فيوز. القديم اتحرق لما الميّه وصلت للعدّاد. هركّب ده في البطارية وأقفّلها كويس.", "sayed"],
			["sayed", "Take the roof passage to Mona. The street stairs are underwater. My kiosks are safe stops if you need to change your gear.", "خد ممر السطوح لحد منى. سلم الشارع تحت الميّه. أكشاكي محطات أمان لو احتجت تغيّر العِدّة.", "sayed"]]},
	{x = 795.0, person = ["Mona", "منى"], color = "85bec1", location = ["Mona's relay rooftop", "سطح محطة منى"],
		controls = [{x = 365.0, y = 480.0, n = ["relay switch", "مفتاح المحطة"]},
			{x = 590.0, y = 330.0, n = ["dish controls", "مفاتيح الدش"]}], cards = [
			["mona", "That got us a signal. Three knocks. She's still there. The rescue crew is waiting by the stairs, but the basement feeder is dead.", "كده الإشارة رجعت. تلات خبطات. هي لسه هناك. فريق الإنقاذ مستني عند السلم بس خط البدروم فاصل.", "mona"],
			["mona", "Get the battery to a live station across the roofs. As soon as Leila hears us clearly, we'll guide the crew in. I'll stay on the radio with you.", "وصّل البطارية لمحطة شغّالة من فوق السطوح. أول ما ليلى تسمعنا كويس، هوصّل الفريق ليها. هافضل معاك ع الراديو.", "mona"]]},
]

static func layout(stop: int) -> Array:
	var rows: Array = []
	for row in 18:
		rows.append("################################" if row >= 16 else "#..............................#")
	match stop:
		0:
			ledge(rows, 12, 16, 5)
		1:
			ledge(rows, 14, 8, 5)
			ledge(rows, 13, 11, 6)
			ledge(rows, 11, 13, 6)
			ledge(rows, 14, 21, 5)
		2:
			ledge(rows, 14, 14, 5)
			ledge(rows, 13, 16, 6)
			ledge(rows, 11, 18, 6)
			ledge(rows, 14, 25, 5)
	return rows

static func ledge(rows: Array, row: int, column: int, length: int) -> void:
	var line: String = rows[row]
	rows[row] = line.left(column) + "=".repeat(length) + line.substr(column + length)
