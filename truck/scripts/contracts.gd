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
	"abu_haider": {"name": "أبو حيدر", "title": "ريح البادية", "city": "السماوة", "persona": "defensive", "color": Color(0.75, 0.6, 0.3), "wins": 29, "power": 3},
	"abu_saif": {"name": "أبو سيف", "title": "سور الكوت", "city": "الكوت", "persona": "defensive", "color": Color(0.4, 0.1, 0.45), "wins": 40, "power": 4},
	"abu_mustafa": {"name": "أبو مصطفى الموصلي", "title": "حارس أم الربيعين", "city": "الموصل", "persona": "pro", "color": Color(0.9, 0.9, 0.92), "wins": 52, "power": 4},
	"kak_aras": {"name": "كاك آراس", "title": "نسر الجبال", "city": "أربيل", "persona": "pro", "color": Color(0.1, 0.45, 0.6), "wins": 70, "power": 5},
	"king": {"name": "الملك", "title": "ملك الطرق السريعة", "city": "السليمانية", "persona": "king", "color": Color(0.95, 0.72, 0.2), "wins": 99, "power": 5},
	"abu_ali": {"name": "أبو علي البصراوي", "title": "صقر أم قصر", "city": "البصرة", "persona": "reckless", "color": Color(0.15, 0.5, 0.25), "wins": 35, "power": 3},
}

# ================================================================== المحافظات والطرق
## pos = مكان المدينة على خريطة العراق (0..1) • biome = شكل الطريق
const CITIES := {
	"baghdad": {"name": "بغداد", "latin": "BAGHDAD", "pos": Vector2(0.52, 0.46), "biome": "center"},
	"hilla": {"name": "الحلة", "latin": "HILLA", "pos": Vector2(0.55, 0.56), "biome": "center"},
	"diwaniya": {"name": "الديوانية", "latin": "DIWANIYA", "pos": Vector2(0.6, 0.64), "biome": "south"},
	"samawa": {"name": "السماوة", "latin": "SAMAWA", "pos": Vector2(0.62, 0.74), "biome": "desert"},
	"nasiriya": {"name": "الناصرية", "latin": "NASIRIYA", "pos": Vector2(0.72, 0.76), "biome": "south"},
	"basra": {"name": "البصرة", "latin": "BASRA", "pos": Vector2(0.86, 0.84), "biome": "south"},
	"amara": {"name": "العمارة", "latin": "AMARAH", "pos": Vector2(0.8, 0.66), "biome": "south"},
	"kut": {"name": "الكوت", "latin": "KUT", "pos": Vector2(0.68, 0.57), "biome": "center"},
	"ramadi": {"name": "الرمادي", "latin": "RAMADI", "pos": Vector2(0.38, 0.45), "biome": "desert"},
	"tikrit": {"name": "تكريت", "latin": "TIKRIT", "pos": Vector2(0.47, 0.32), "biome": "north"},
	"mosul": {"name": "الموصل", "latin": "MOSUL", "pos": Vector2(0.43, 0.16), "biome": "north"},
	"erbil": {"name": "أربيل", "latin": "ERBIL", "pos": Vector2(0.55, 0.15), "biome": "mountain"},
	"sulaymaniyah": {"name": "السليمانية", "latin": "SULAYMANIYAH", "pos": Vector2(0.67, 0.22), "biome": "mountain"},
}

## القصة: مسيرة الأسطورة — كل فصل طريق بين محافظتين ومنافس يحكم ذاك الطريق
const CHAPTERS := [
	{"from": "baghdad", "to": "hilla", "rival": "haji_karim", "cargo": "dates", "time": "afternoon", "weather": "clear",
		"title": "الفصل 1: أول نقلة",
		"intro": "أبوك الله يرحمه كان من أساطير الطرق، وخلّالك تريلته الحمرة. اليوم أول نقلة إلك: تمر من بغداد للحلة.\nحجي كريم، شيخ الصحراء، سايق قديم ويعرف أبوك. يريد يشوف إذا ابنه يسوكها لو لا.",
		"outro": "حجي كريم ضحك ونزل من تريلته: «والله طلعت مثل أبوك!». وصار اسمك ينذكر بالكراجات."},
	{"from": "hilla", "to": "diwaniya", "rival": "abu_jasim", "cargo": "cement", "time": "morning", "weather": "clear",
		"title": "الفصل 2: ذيب الطريق",
		"intro": "خبر فوزك وصل لأبو جاسم، ذيب الطريق السريع. هذا ما يحب أحد يعبره، ويسد الطريق على اللي وراه.\nالحمل إسمنت ثقيل. انتبه للتعب والبانزين.",
		"outro": "أبو جاسم ما توقع أحد يعبره. «المرة الجاية ما أخليك!»"},
	{"from": "diwaniya", "to": "samawa", "rival": "abu_haider", "cargo": "fuel", "time": "afternoon", "weather": "dust",
		"title": "الفصل 3: عاصفة البادية",
		"intro": "طريق السماوة يمر بالبادية، والغبار ما يخليك تشوف قدامك. أبو حيدر يعرف كل منعطف بيه.\nالحمل صهريج ديزل: السائل يتموّج بالفرامل.",
		"outro": "وصلت السماوة والغبار مغطي التريلة. الناس صاروا يسألون: منو صاحب التريلة الحمرة؟"},
	{"from": "samawa", "to": "nasiriya", "rival": "sayed_hamza", "cargo": "electronics", "time": "night", "weather": "clear",
		"title": "الفصل 4: ليل الجنوب",
		"intro": "سيد حمزة، ملك طريق الجنوب، تحداك بالليل. تريلته مليانة أضواء وتبين من بعيد.\nالحمل أجهزة كهربائية: كل ضربة تخسرك من الأجر. نصيحة: طوّر المحرك والتايرات بالكراج.",
		"outro": "سيد حمزة رفع يده إلك من الشباك. هاي أول مرة أحد يعبره بطريقه."},
	{"from": "nasiriya", "to": "basra", "rival": "abu_ali", "cargo": "container", "time": "sunset", "weather": "clear",
		"title": "الفصل 5: صقر أم قصر",
		"intro": "البصرة والميناء. أبو علي البصراوي متهور، يسوق بسرعة جنونية ويغلط هواية.\nالحاوية عالية وتميل بالمنعطفات.",
		"outro": "وصلت الحاوية سليمة للبصرة. الطريق بين المحافظات صار يعرفك."},
	{"from": "basra", "to": "amara", "rival": "abu_jasim", "cargo": "fish", "time": "morning", "weather": "rain",
		"title": "الفصل 6: طريق الأهوار",
		"intro": "أبو جاسم رجع وجاب تريلة جديدة. يريد ثاره بطريق العمارة جنب الأهوار، والمطر نازل.\nالسمك مبرد ولازم يوصل بوقته.",
		"outro": "حتى بالمطر عبرته. أبو جاسم سكت هالمرة."},
	{"from": "amara", "to": "kut", "rival": "abu_saif", "cargo": "steel", "time": "afternoon", "weather": "clear",
		"title": "الفصل 7: أبو سيف",
		"intro": "أبو سيف من الكوت، سايق دفاعي. ما يخليك تعبره بسهولة، ويغلق المسار اللي تريده.\nالحديد أثقل حمولة. استخدم السحب الهوائي وراه.",
		"outro": "عبرت أبو سيف. صار عندك اسم من البصرة لبغداد."},
	{"from": "kut", "to": "baghdad", "rival": "sayed_hamza", "cargo": "dates", "time": "night", "weather": "clear",
		"title": "الفصل 8: الرجعة لبغداد",
		"intro": "سيد حمزة طوّر تريلته ويريد يرجع اعتباره. سباق الليل لبغداد.",
		"outro": "رجعت لبغداد مرفوع الراس. وصلتك رسالة: «إذا رجل تعال الشمال.. ملك الطرق السريعة يستناك»."},
	{"from": "baghdad", "to": "tikrit", "rival": "abu_mustafa", "cargo": "cement", "time": "morning", "weather": "rain",
		"title": "الفصل 9: طريق الشمال",
		"intro": "أول مرة تطلع للشمال. أبو مصطفى الموصلي هادئ بس ما يغلط.\nالطريق بيه تلال وطلعات: المحرك القوي يفرق.",
		"outro": "تكريت وراك، والتلال تكبر كدامك."},
	{"from": "tikrit", "to": "mosul", "rival": "abu_mustafa", "cargo": "electronics", "time": "afternoon", "weather": "clear",
		"title": "الفصل 10: أم الربيعين",
		"intro": "أبو مصطفى يريد يوصلك للموصل قبلك. الطريق أخضر وبيه طلعات طويلة.",
		"outro": "الموصل استقبلتك. باقي الجبال."},
	{"from": "mosul", "to": "erbil", "rival": "kak_aras", "cargo": "fish", "time": "sunset", "weather": "clear",
		"title": "الفصل 11: كاك آراس",
		"intro": "كاك آراس، صاحب أسرع تريلة بأربيل. يعرف كل طلعة ونزلة بالجبال.",
		"outro": "كاك آراس: «ملك الطرق السريعة بالسليمانية.. ما أحد غلبه لهسه»."},
	{"from": "erbil", "to": "sulaymaniyah", "rival": "king", "cargo": "container", "time": "night", "weather": "clear",
		"title": "الفصل الأخير: ملك الطرق السريعة",
		"intro": "هذا هو اللي غلب أبوك قبل سنين. تريلته ذهبية وأقوى تريلة بالعراق.\nإذا عبرته تصير أنت: أسطورة الطرق.",
		"outro": "عبرت ملك الطرق السريعة!\nكل الكراجات من البصرة للسليمانية تحجي عنك. أبوك لو موجود جان فرحان بيك.\nصرت أسطورة الطرق."},
]


static func route_name(a: String, b: String) -> String:
	return "%s ← %s" % [CITIES[a].name, CITIES[b].name]


## الطرق المفتوحة للعقود الحرة: كل طريق فزت بيه بالقصة (والطريق الأول مفتوح من البداية)
static func open_routes() -> Array:
	var ch := int(TGame.data.get("chapter", 0))
	var out: Array = []
	for i in mini(ch + 1, CHAPTERS.size()):
		out.append([CHAPTERS[i].from, CHAPTERS[i].to])
	return out


static func chapter_trip(i: int) -> Dictionary:
	var c: Dictionary = CHAPTERS[i]
	var t := make_trip(c.cargo, c.rival, c.time, c.weather, "delivery", c.from, c.to)
	t.chapter = i
	t.prize = 450000 + i * 150000
	t.pay = int(t.pay * (1.0 + i * 0.12))
	# المنافسين يقوون كل فصل (تريلاتهم مطوّرة)
	t.rival_boost = i * 0.045
	return t


const TIMES := {"morning": [9.0, "صباح"], "afternoon": [16.6, "عصر"], "sunset": [17.7, "غروب"], "night": [21.5, "ليل"]}
const WEATHER := {"clear": "صافي", "dust": "غبار", "rain": "مطر"}


static func default_trip() -> Dictionary:
	return make_trip("dates", "abu_jasim", "afternoon", "clear", "delivery")


static func make_trip(cargo: String, rival: String, time: String, weather: String, mode: String, from := "baghdad", to := "hilla") -> Dictionary:
	var c: Dictionary = CARGO[cargo]
	var t := {
		"mode": mode,
		"cargo": cargo,
		"cargo_name": c.name,
		"from_id": from,
		"to_id": to,
		"from": CITIES[from].name,
		"to": CITIES[to].name,
		"to_latin": CITIES[to].latin,
		"biome": CITIES[to].biome if CITIES[to].biome != "center" else CITIES[from].biome,
		"seed": 2027 + absi(hash(from + to)) % 9000,
		# الأجرة أعلى حتى تكدر تطور تريلتك بسرعة
		"pay": int(c.pay * 1.5),
		"rival": rival if mode == "delivery" else "",
		"hour": TIMES[time][0],
		"weather": weather,
		"time_limit": c.get("time", 780.0) if mode == "delivery" else -1.0,
		"prize": 200000 if rival != "" else 0,
	}
	return t


## قائمة عقود عشوائية حسب السمعة
static func offers(seed_v: int, from := "baghdad", to := "hilla") -> Array:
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
		out.append(make_trip(k, rivals[rng.randi() % 4], times[rng.randi() % times.size()], w, "delivery", from, to))
	return out
