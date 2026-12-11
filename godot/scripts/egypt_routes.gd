extends RefCounted
## Append-only district IDs. Both saved runs and receipts store them as integers.
const FIFTH := 9
const OCTOBER := 10
const ALEXANDRIA := 11
const SINAI := 12
const ASWAN := 13
const GATEWAYS := {FIFTH: SINAI, OCTOBER: ALEXANDRIA, 5: ASWAN, 6: ASWAN}
const REGIONAL_CHOICES := [OCTOBER, FIFTH, 5]
const TRANSFERS := {
	ALEXANDRIA: ["The courier van heads northwest. By the time Sotouhy sees the Mediterranean, the harbour lamps are coming on.",
		"عربية التوصيل طلعت ناحية الشمال الغربي. لما سطوحي شاف البحر، لمبات المينا كانت لسه بتنور."],
	SINAI: ["The coach crosses the Suez Canal and turns south toward the highlands.",
		"الأتوبيس عدّى قناة السويس ولفّ جنوب ناحية الجبال."],
	ASWAN: ["Sotouhy takes the southbound transfer up the Nile Valley. His last stop is the island landing in Aswan.",
		"سطوحي ركب المواصلة اللي نازلة جنوب على وادي النيل. آخر محطة ليه مرسى الجزيرة في أسوان."],
}

static func gateway_for(destination: int, discovered_gateway := -1) -> int:
	if not TRANSFERS.has(destination):
		return -1
	if GATEWAYS.get(discovered_gateway, -1) == destination:
		return discovered_gateway
	for gateway in REGIONAL_CHOICES:
		if GATEWAYS[gateway] == destination:
			return gateway
	return -1

const PLACES := [
	{base = 4, size = Vector2i(6, 3), art = "avenue", platform = "maintenance", speed = 82.0,
		name = "Fifth Settlement", ar = "التجمع الخامس", sub = "Glass roofs off Teseen Street", subA = "سطوح زجاج جنب شارع التسعين",
		warn = "Ride the maintenance cradles over the shopping blocks.", warnA = "اركب منصات الصيانة فوق المولات.",
		sky = ["#17233c", "#436078", "#d7a68f"], far = "#42546b", mid = "#25374e", win = "#8eece6",
		bld = ["#a5b6bf", "#8199aa", "#bbc4c3", "#91aab7", "#8c95ae"],
		signs = ["التسعين", "صيدلية", "مخبز", "قهوة", "موقف", "خدمات"],
		call = ["Look for the eastbound coach door if you want the Sinai delivery.",
			"لو عايز توصيلة سينا، دوّر على باب أتوبيس الشرق."]},
	{base = 5, size = Vector2i(5, 3), art = "workshops", platform = "cargo", speed = 52.0,
		name = "6th of October City", ar = "٦ أكتوبر", sub = "Workshops on the desert edge", subA = "ورش على طرف الصحرا",
		warn = "Cargo lifts move slowly. Time your jump around the vents.", warnA = "منصات البضاعة بتمشي بالراحة. ظبّط نطّتك جنب فتحات البخار.",
		sky = ["#201a31", "#684451", "#d89068"], far = "#624b56", mid = "#3b303e", win = "#f9c487",
		bld = ["#b27f66", "#a36b53", "#ca9674", "#937067", "#b58764"],
		signs = ["الحي السادس", "مخزن", "ورشة", "موقف", "قطع غيار", "أفران"],
		call = ["The Alexandria van is loading near the west-road door.",
			"عربية إسكندرية بتحمّل عند باب طريق الغرب."]},
	{base = 4, size = Vector2i(7, 2), art = "harbour", platform = "dock", speed = 104.0,
		name = "Alexandria", ar = "الإسكندرية", sub = "A parcel for the Eastern Harbour", subA = "طرد للمينا الشرقي",
		warn = "Follow the harbour lights and ride the sliding dock planks.", warnA = "امشي ورا نور المينا واركب ألواح الرصيف المتحرّكة.",
		sky = ["#0e2136", "#315d77", "#8cbfc5"], far = "#2b5361", mid = "#173743", win = "#a9f4ed",
		bld = ["#a7babb", "#c3c9be", "#7d9da5", "#9caaa2", "#98b4c5"],
		signs = ["بحري", "الأنفوشي", "سمك", "المينا", "قهوة", "ورش مراكب"],
		call = ["The harbour keeper is waiting under the last lamp.",
			"عمّ المينا مستنيك تحت آخر لمبة."],
		ending = ["At the Eastern Harbour, the keeper opens the parcel and fits a new glass lens in the dock lantern. From the sea, the light finally looks steady.",
			"في المينا الشرقي، عمّ المينا فتح الطرد وركّب عدسة جديدة في فانوس الرصيف. من البحر، النور أخيرًا بقى ثابت."]},
	{base = 5, size = Vector2i(4, 4), art = "ridge", platform = "rig", speed = 66.0,
		name = "Sinai", ar = "سيناء", sub = "South Sinai · granite ridges and wadis", subA = "جنوب سينا · جبال جرانيت ووديان",
		warn = "Above: the longer ridge and a coin. Below: tea and the wadi guide. His staff knocks three times.", warnA = "فوق: سكة الجبل الأطول وفيها عملة. تحت: شاي ودليل الوادي. عصايته بتخبط تلات مرات.",
		sky = ["#100f2c", "#4e405a", "#be806c"], far = "#554454", mid = "#34283d", win = "#ffc277",
		bld = ["#9d746f", "#b18876", "#a07467", "#785a60", "#c09783"], brick = false,
		signs = ["استراحة", "مؤن", "دليل الوادي", "مياه", "الطريق", "شاي"],
		call = ["Am Sayed heard three knocks in the wadi. The guide swears he only made two. Take the ridge or meet him below.",
			"عم سيد سمع تلات خبطات في الوادي. الدليل بيقول إنه خبط مرتين بس. خد سكة الجبل أو قابله تحت."],
		ending = ["The ridge guide unfolds Mona’s weather log, marks the safe crossing for dawn, and asks Sotouhy to stay for tea.",
			"دليل الجبل فتح دفتر الطقس بتاع منى وعلّم على المعبر الآمن للفجر، وقال لسطوحي يقعد يشرب شاي."]},
	{base = 6, size = Vector2i(6, 2), art = "islands", platform = "ferry", speed = 73.0,
		name = "Aswan", ar = "أسوان", sub = "Nile islands and the granite shore", subA = "جزر النيل والشط الجرانيت",
		warn = "Ride the ferry decks between the landings. Watch the pigeon towers.", warnA = "اركب ألواح المعدّيات بين المراسي وخد بالك من أبراج الحمام.",
		sky = ["#182841", "#496477", "#e1a068"], far = "#57535d", mid = "#303a49", win = "#ffda92",
		bld = ["#d5a66e", "#d7bc91", "#b78161", "#d2a187", "#93b4ad"],
		signs = ["المعدّية", "مرسى", "السوق", "تمور", "نخل", "جزيرة"],
		call = ["Find the island ferry keeper and hand her the parcel before dawn.",
			"دوّر على صاحبة معدّية الجزيرة وسلّمها الطرد قبل الفجر."],
		ending = ["At the island landing, the ferry keeper pulls a repaired radio out of the parcel. The first voice it catches is Mona, asking how far the light travels.",
			"عند مرسى الجزيرة، صاحبة المعدّية طلّعت راديو متصلّح من الطرد. أول صوت طلع منه كان منى، بتسأل النور بيوصل لحد فين."]},
]

static func append_to(data: Dictionary, story: Dictionary, routes: Array) -> void:
	for place in PLACES:
		var district: Dictionary = data.districts[place.base].duplicate(true)
		district.merge(place, true)
		district.len = place.size.x * 960
		district.far_h = [12, 45] if place.art in ["ridge", "islands"] else [22, 75]
		district.mid_h = [20, 65] if place.art in ["ridge", "islands", "harbour"] else [60, 125]
		var id: int = data.districts.size()
		data.districts.append(district)
		data.sizes.append({c = place.size.x, r = place.size.y})
		story.dist.append([["", place.sub, place.subA, "skyline"], ["", place.call[0], place.call[1], "radio"]])
		story.calls.append(place.call)
		routes.append({d = id, g = "◇", t = place.sub, tA = place.subA, txt = place.warn, txtA = place.warnA})
