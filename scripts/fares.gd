class_name Fares
extends RefCounted
## طور الأجرة: تكسي (كراوي من الشارع أو من التطبيق) وكوستر (خطوط مدارس وكليات وموظفين، وكراوي بين المحافظات)
## البيانات بـ Game.data["fares"]، والفلوس نفس فلوس IBRA DRIVE

## سيارات الأجرة (تنشرى من كراج الأجرة) — الأرقام بالفلوس
const VEHICLES := {
	"taxi": {"kind": "taxi", "seats": 3, "price": 0, "comfort": 0.0, "name": "تاكسي سايبا", "desc": "التكسي الأصفر المعروف. بيه تبدي، اقتصادي بالبانزين."},
	"taxi_white": {"kind": "taxi", "seats": 3, "price": 2500, "comfort": 0.1, "name": "تكسي أبيض وبرتقالي", "desc": "تكسي بغداد المعروف. الناس ترتاحله وتعطي إكرامية أكثر."},
	"taxi_modern": {"kind": "taxi", "seats": 3, "price": 6500, "comfort": 0.25, "name": "تكسي حديث للتطبيقات", "desc": "سيدان حديثة ونظيفة. كروات التطبيقات أغلى وتقييمك يصعد أسرع."},
	"coaster": {"kind": "bus", "seats": 22, "price": 9000, "comfort": 0.0, "name": "كوستر أبيض", "desc": "كوستر الخطوط: مدارس وكليات وموظفين وبين المحافظات. 22 راكب."},
	"kia_bus": {"kind": "bus", "seats": 25, "price": 14000, "comfort": 0.15, "name": "كيا 25 راكب", "desc": "كيا كبيرة ومريحة، تشيل 25 راكب وتمشي بالطرق الطويلة."},
	"coach": {"kind": "bus", "seats": 45, "price": 32000, "comfort": 0.3, "name": "باص سفر كبير", "desc": "باص السفر بين المحافظات. 45 راكب ومكيف."},
}

## التطوير لكل سيارة أجرة: مستوى 0..3
const UPGRADES := [
	{"id": "ac", "name": "تبريد (مكيف)", "desc": "الركاب يرتاحون: إكرامية أكثر وتقييم أعلى", "cost": [600, 1400, 3000]},
	{"id": "clean", "name": "تنظيف وفرش جديد", "desc": "شكل السيارة من جوة: كروات التطبيق تجيك أكثر", "cost": [400, 900, 2000]},
	{"id": "meter", "name": "عداد وموبايل التطبيقات", "desc": "سعر أحسن لكل كيلو، وطلبات أبعد وأغلى", "cost": [800, 1800, 3600]},
	{"id": "engine", "name": "المحرك", "desc": "سرعة وتسارع أكثر (نفس تطوير الكراج)", "cost": [900, 2000, 4200]},
]

## الأحياء والأماكن بكل مدينة (أسماء حقيقية للمناطق)
const DISTRICTS := {
	"baghdad": ["المنصور", "الكرادة", "باب المعظم", "الأعظمية", "الكاظمية", "زيونة", "الجادرية", "شارع فلسطين", "بغداد الجديدة", "الدورة", "الشعلة", "حي الجامعة", "السيدية", "اليرموك", "الحارثية", "الباب الشرقي"],
	"basra": ["العشار", "الجزائر", "الجمعيات", "البراضعية", "المعقل", "الطويسة", "الجبيلة", "حي الحسين", "الأصمعي", "التحسينية"],
	"mosul": ["الدواسة", "باب الطوب", "الزهور", "المجموعة الثقافية", "حي الشرطة", "النبي يونس", "الموصل الجديدة", "حي العربي"],
	"erbil": ["عنكاوا", "شارع الستين", "القلعة", "بختياري", "شورش", "إسكان", "دريم سيتي", "شارع المئة"],
	"najaf": ["الكوفة", "حي السعد", "حي الأمير", "الجديدة", "حي الأنصار", "حي العدالة", "شارع الروان"],
	"karbala": ["حي الحسين", "حي العباس", "حي البلدية", "الإسكان", "حي النقيب", "باب بغداد"],
	"hillah": ["حي بابل", "الجمعية", "حي الإمام", "باب الحسين", "الطيارة", "حي الحسين", "الثورة"],
}
const DISTRICTS_ANY := ["حي الجمهورية", "حي العسكري", "حي السلام", "حي الأمير", "حي الشرطة", "حي المعلمين", "حي الحسين", "السوق الكبير", "حي الصناعة", "حي الزهراء", "حي الجامعة", "حي النصر"]

## الخطوط (الكوستر)
const LINES := {
	"school": {"name": "خط مدرسة", "places": ["مدرسة الرافدين الابتدائية", "ثانوية المتميزين", "مدرسة دجلة للبنات", "متوسطة النهرين"],
		"am": [6.5, 7.75], "pm": [12.75, 13.5], "rate": 14, "who": "طلاب", "riders": ["kid"]},
	"college": {"name": "خط كلية", "places": ["الجامعة التكنولوجية", "الجامعة المستنصرية", "كلية الطب", "كلية الهندسة"],
		"am": [7.25, 8.5], "pm": [14.0, 15.0], "rate": 18, "who": "طلاب كلية", "riders": ["adult"]},
	"office": {"name": "خط موظفين", "places": ["وزارة النفط", "مديرية التربية", "دائرة الكهرباء", "مستشفى المدينة"],
		"am": [7.0, 8.0], "pm": [14.5, 15.25], "rate": 20, "who": "موظفين", "riders": ["adult"]},
}


static func store() -> Dictionary:
	var d: Dictionary = Game.data
	if not d.has("fares") or not d["fares"] is Dictionary:
		d["fares"] = {}
	var f: Dictionary = d["fares"]
	if not f.has("owned"):
		f["owned"] = ["taxi"]
	if not f.has("taxi"):
		f["taxi"] = "taxi"
	if not f.has("bus"):
		f["bus"] = ""
	if not f.has("up"):
		f["up"] = {}
	if not f.has("rating"):
		f["rating"] = 4.2
	if not f.has("rides"):
		f["rides"] = 0
	if not f.has("riders"):
		f["riders"] = 0
	if not f.has("earned"):
		f["earned"] = 0
	if not f.has("city"):
		f["city"] = "baghdad"
	# التكسي السايبا يجي مع الكراج القديم: إذا تملكه هناك فهو مالك هنا
	return f


static func owns(id: String) -> bool:
	return (store()["owned"] as Array).has(id)


static func level(id: String, up: String) -> int:
	var u: Dictionary = store()["up"]
	return int((u.get(id, {}) as Dictionary).get(up, 0))


static func comfort(id: String) -> float:
	var v: Dictionary = VEHICLES.get(id, {})
	return float(v.get("comfort", 0.0)) + level(id, "ac") * 0.12 + level(id, "clean") * 0.06


static func buy(id: String) -> bool:
	var v: Dictionary = VEHICLES[id]
	if owns(id) or int(Game.data["coins"]) < int(v["price"]):
		return false
	Game.data["coins"] = int(Game.data["coins"]) - int(v["price"])
	(store()["owned"] as Array).append(id)
	if v["kind"] == "bus" and str(store()["bus"]) == "":
		store()["bus"] = id
	if not Game.owns(id):
		(Game.data["owned"] as Array).append(id)
	Game.save_game()
	return true


static func upgrade(id: String, up: String) -> bool:
	var lv := level(id, up)
	if lv >= 3:
		return false
	var cost := 0
	for u in UPGRADES:
		if u["id"] == up:
			cost = int(u["cost"][lv])
	if int(Game.data["coins"]) < cost:
		return false
	Game.data["coins"] = int(Game.data["coins"]) - cost
	var all: Dictionary = store()["up"]
	if not all.has(id):
		all[id] = {}
	all[id][up] = lv + 1
	if up == "engine":
		# نفس نظام تطوير الكراج حتى السرعة تتبدل فعلاً
		var gu: Dictionary = Game.data["upgrades"]
		if not gu.has(id):
			gu[id] = {}
		gu[id]["engine"] = lv + 1
	Game.save_game()
	return true


static func districts(city: String) -> Array:
	var a: Array = (DISTRICTS.get(city, DISTRICTS_ANY) as Array).duplicate()
	return a


## مهمة شفت تكسي داخل المدينة
static func taxi_spec(city: String, app: bool, hour: float) -> Dictionary:
	var car: String = store()["taxi"]
	return {"kind": "fare", "fare": "taxi", "app": app, "style": "city", "city": city, "region": Jobs.CITIES.get(city, {}).get("region", "middle"),
		"length": 7200.0, "car": car, "hour": hour, "trailers": 0, "seed": randi() % 100000,
		"title": ("تكسي التطبيقات" if app else "تكسي بالشارع") + " • " + Jobs.city_name(city), "dest": "آخر الشارع"}


## خط كوستر بالمدينة: الصبح من البيوت للمكان، والظهر من المكان للبيوت
static func line_spec(city: String, line: String, morning: bool) -> Dictionary:
	var L: Dictionary = LINES[line]
	var places: Array = L["places"]
	var t: Array = L["am"] if morning else L["pm"]
	return {"kind": "fare", "fare": "line", "line": line, "morning": morning, "place": places[randi() % places.size()],
		"style": "city", "city": city, "region": Jobs.CITIES.get(city, {}).get("region", "middle"), "length": 6400.0,
		"car": store()["bus"], "hour": float(t[0]), "due": float(t[1]), "trailers": 0, "seed": randi() % 100000,
		"title": "%s %s • %s" % [L["name"], "الصبح" if morning else "الظهر", Jobs.city_name(city)], "dest": "نهاية الخط"}


## كراوي بين المحافظات: صعود بالكراج وبس، والنزول بنهاية الخط
static func intercity_spec(from: String, to: String) -> Dictionary:
	return {"kind": "fare", "fare": "intercity", "from": from, "to": to, "style": "highway", "car": store()["bus"],
		"hour": 8.0, "trailers": 0, "seed": randi() % 100000,
		"title": "كراوي %s ← %s" % [Jobs.city_name(to), Jobs.city_name(from)]}


static func seats(car: String) -> int:
	return int(VEHICLES.get(car, {"seats": 3})["seats"])
