class_name Contracts
extends RefCounted
## العقود والبضائع والمنافسين
## كل حمولة تحدد نوع المقطورة، وزنها يأثر على التسارع والفرامل وتغيير المسار

const CARGO := {
	"dates": {"name": "تمور", "trailer": "box", "mass": 16000.0, "fragile": 0.25, "pay": 420000, "desc": "تمر بصناديق من بساتين بغداد"},
	"electronics": {"name": "أجهزة كهربائية", "trailer": "box", "mass": 9000.0, "fragile": 0.9, "pay": 560000, "desc": "قابلة للكسر: سوق بهدوء"},
	"fish": {"name": "أسماك ولحوم مبردة", "trailer": "reefer", "mass": 14000.0, "fragile": 0.4, "pay": 520000, "time": 600.0, "desc": "مبرّدة: لازم توصل بسرعة"},
	"fuel": {"name": "وقود (ديزل)", "trailer": "tanker", "mass": 24000.0, "fragile": 0.5, "pay": 640000, "high": 0.2, "desc": "سائل: يتموّج بالفرامل والمنعطفات"},
	"cement": {"name": "إسمنت", "trailer": "flatbed", "load": "cement", "mass": 26000.0, "fragile": 0.1, "pay": 480000, "desc": "ثقيل: تسارع أبطأ وفرامل أطول"},
	"steel": {"name": "حديد تسليح", "trailer": "flatbed", "load": "steel", "mass": 28000.0, "fragile": 0.05, "pay": 500000, "desc": "أثقل حمولة"},
	"container": {"name": "حاوية من الميناء", "trailer": "container", "mass": 20000.0, "fragile": 0.35, "pay": 580000, "high": 0.5, "desc": "عالية: تميل بالمنعطفات وتتأثر بالرياح"},
}

const RIVALS := {
	"abu_jasim": {"name": "أبو جاسم", "title": "ذيب الطريق السريع", "city": "بغداد", "persona": "aggressive", "color": Color(0.1, 0.25, 0.6), "wins": 48, "power": 4},
	"sayed_hamza": {"name": "سيد حمزة", "title": "ملك طريق الجنوب", "city": "الحلة", "persona": "pro", "color": Color(0.08, 0.08, 0.09), "wins": 63, "power": 5},
	"haji_karim": {"name": "حجي كريم", "title": "شيخ الصحراء", "city": "الرمادي", "persona": "calm", "color": Color(0.85, 0.82, 0.75), "wins": 21, "power": 2},
	"abu_ali": {"name": "أبو علي البصراوي", "title": "صقر أم قصر", "city": "البصرة", "persona": "reckless", "color": Color(0.15, 0.5, 0.25), "wins": 35, "power": 3},
}

const TIMES := {"morning": [9.0, "صباح"], "afternoon": [16.6, "عصر"], "sunset": [17.7, "غروب"], "night": [21.5, "ليل"]}
const WEATHER := {"clear": "صافي", "dust": "غبار", "rain": "مطر"}


static func default_trip() -> Dictionary:
	return make_trip("dates", "abu_jasim", "afternoon", "clear", "delivery")


static func make_trip(cargo: String, rival: String, time: String, weather: String, mode: String) -> Dictionary:
	var c: Dictionary = CARGO[cargo]
	var t := {
		"mode": mode,
		"cargo": cargo,
		"cargo_name": c.name,
		"from": "بغداد",
		"to": "الحلة",
		"pay": c.pay,
		"rival": rival if mode == "delivery" else "",
		"hour": TIMES[time][0],
		"weather": weather,
		"time_limit": c.get("time", 780.0) if mode == "delivery" else -1.0,
		"prize": 200000 if rival != "" else 0,
	}
	return t


## قائمة عقود عشوائية حسب السمعة
static func offers(seed_v: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var keys := CARGO.keys()
	var rivals := RIVALS.keys()
	var times := TIMES.keys()
	var out: Array = []
	var used := {}
	while out.size() < 4:
		var k: String = keys[rng.randi() % keys.size()]
		if used.has(k):
			continue
		used[k] = true
		var w := "clear"
		var r := rng.randf()
		if r < 0.18:
			w = "dust"
		elif r < 0.32:
			w = "rain"
		out.append(make_trip(k, rivals[rng.randi() % rivals.size()], times[rng.randi() % times.size()], w, "delivery"))
	return out
