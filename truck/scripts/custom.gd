class_name Custom
extends RefCounted
## الكراج والمحل (مثل Bakusou Dekotora): قطع الأداء (محرك، كير، تايرات، فرامل، خزان)
## وقطع الزينة (دعامية، تاج السقف، نيون، أضواء، رسوم المقطورة، صبغ، هورن، كماليات الكابينة)
## كل قطعة تنشترى بالفلوس اللي تجمعها من التوصيل، وتنركب فوراً على التريلة بالكراج وبالطريق

## الفئات بالترتيب اللي تبين بالمحل
const CATS := [
	["engine", "المحرك", "perf"], ["gearbox", "الكير", "perf"], ["tires", "التايرات", "perf"], ["brakes", "الفرامل", "perf"], ["tank", "خزان الوقود", "perf"],
	["tractor", "القاطرة", "look"], ["paint", "صبغ القاطرة", "look"], ["trailer", "المقطورة", "look"], ["mural", "رسوم المقطورة", "look"],
	["rims", "الجنط والعجلات", "look"], ["bumper", "الدعامية الأمامية", "deco"], ["visor", "تاج السقف", "deco"], ["neon", "النيون والأضواء", "deco"], ["lamps", "مصابيح الزينة", "deco"],
	["led", "نقشة الأضواء", "deco"], ["horn", "الهورن", "deco"], ["interior", "كماليات الكابينة", "deco"],
]

## كل قطعة: id، الاسم، السعر، الوصف، وقيم تأثيرها
const PARTS := {
	"engine": [
		{"id": "e0", "name": "محرك أصلي 380 حصان", "price": 0, "desc": "المحرك اللي إجت بيه التريلة", "torque": 1.0, "power": 1.0, "top": 118.0},
		{"id": "e1", "name": "محرك 450 حصان (توربو)", "price": 650000, "desc": "عزم أكثر بالطلعات وتسارع أسرع", "torque": 1.14, "power": 1.16, "top": 124.0},
		{"id": "e2", "name": "محرك 560 حصان V8", "price": 1600000, "desc": "يسحب الحمل الثقيل بسهولة", "torque": 1.3, "power": 1.36, "top": 130.0},
		{"id": "e3", "name": "محرك الأسطورة 700 حصان", "price": 3800000, "desc": "أقوى محرك بالسوق، صوته يرجف الشارع", "torque": 1.5, "power": 1.62, "top": 138.0},
	],
	"gearbox": [
		{"id": "g0", "name": "كير أصلي 9 غيارات", "price": 0, "desc": "تبديل عادي", "shift": 0.35},
		{"id": "g1", "name": "كير 12 غيار سريع", "price": 450000, "desc": "تبديل أسرع، والدفع ما ينقطع هواية", "shift": 0.22},
		{"id": "g2", "name": "كير سباق (تبديل فوري)", "price": 1300000, "desc": "تبديل بلمح البصر", "shift": 0.1},
	],
	"tires": [
		{"id": "t0", "name": "تايرات عادية", "price": 0, "desc": "تمشي الحال", "grip": 1.0, "lc": 1.0},
		{"id": "t1", "name": "تايرات رياضية", "price": 380000, "desc": "ثبات أكثر بالمنعطفات وتغيير مسار أسرع", "grip": 1.12, "lc": 0.88},
		{"id": "t2", "name": "تايرات سباق", "price": 1100000, "desc": "تلزك بالشارع حتى بالسرعة العالية", "grip": 1.26, "lc": 0.76},
	],
	"brakes": [
		{"id": "b0", "name": "فرامل أصلية", "price": 0, "desc": "", "brake": 0.62},
		{"id": "b1", "name": "فرامل هوائية مزدوجة", "price": 300000, "desc": "توكف بمسافة أقصر", "brake": 0.74},
		{"id": "b2", "name": "فرامل سيراميك", "price": 900000, "desc": "أقوى فرامل", "brake": 0.88},
	],
	"tank": [
		{"id": "k0", "name": "خزان 400 لتر", "price": 0, "desc": "", "tank": 400.0},
		{"id": "k1", "name": "خزان مزدوج 600 لتر", "price": 350000, "desc": "تعبّي أقل", "tank": 600.0},
		{"id": "k2", "name": "خزانات كروم 800 لتر", "price": 800000, "desc": "توصل للمحافظة الثانية بتعبئة وحدة", "tank": 800.0},
	],
	"tractor": [
		{"id": "rafidain", "name": "قاطرة الرافدين (كاب أوفر)", "price": 0, "desc": "تصميمك T01", "style": 0},
		{"id": "classic", "name": "القاطرة الكلاسيكية", "price": 900000, "desc": "تصميمك: كاب أوفر أبيض لؤلؤي بخطوط ذهبية وسقف نوم عالي", "style": 12},
		{"id": "longnose", "name": "القاطرة الأمريكية (مقدمة طويلة)", "price": 1900000, "desc": "تصميمك: زرقة كوبالت بمداخن كروم وسقف نوم", "style": 13},
		{"id": "father", "name": "قاطرة أبوي القديمة (1980)", "price": 0, "gift": 11, "desc": "تصميمك: حمرة باهتة، رفيقة الطريق من زمان", "style": 15},
		{"id": "kingtruck", "name": "قاطرة ملك الطرق الذهبية", "price": 0, "gift": 12, "desc": "تصميمك: ذهب ولهب ونجوم ومصابيح. تنفتح من تغلب الملك", "style": 14},
		{"id": "euro", "name": "القاطرة الأوروبية", "price": 1500000, "desc": "تصميمك: كابينة حديثة تنصبغ بأي لون", "style": 5},
		{"id": "volvo", "name": "قاطرة فولفو FH (مستعملة)", "price": 1200000, "desc": "شاصي طويل 6×4، شغل ثقيل", "style": 7},
		{"id": "scania", "name": "قاطرة سكانيا", "price": 2600000, "desc": "قاطرة السفر الطويل الأشهر بطرق العراق (لونها الأصلي)", "style": 6},
	],
	"paint": [
		{"id": "red", "name": "أحمر", "price": 0, "col": [0.62, 0.08, 0.06]},
		{"id": "white", "name": "أبيض", "price": 40000, "col": [0.92, 0.92, 0.9]},
		{"id": "black", "name": "أسود ملكي", "price": 60000, "col": [0.05, 0.05, 0.06]},
		{"id": "blue", "name": "أزرق", "price": 60000, "col": [0.08, 0.22, 0.62]},
		{"id": "green", "name": "أخضر", "price": 60000, "col": [0.06, 0.42, 0.2]},
		{"id": "orange", "name": "برتقالي", "price": 60000, "col": [0.95, 0.42, 0.05]},
		{"id": "yellow", "name": "أصفر", "price": 60000, "col": [0.95, 0.75, 0.08]},
		{"id": "purple", "name": "بنفسجي", "price": 90000, "col": [0.4, 0.1, 0.55]},
		{"id": "pearl", "name": "أبيض لؤلؤي", "price": 250000, "col": [0.95, 0.93, 0.98], "metal": 0.8},
		{"id": "gold", "name": "ذهبي", "price": 600000, "col": [1.0, 0.72, 0.22], "metal": 1.0},
		{"id": "chrome", "name": "كروم مراية", "price": 900000, "col": [0.92, 0.92, 0.95], "metal": 1.0},
		{"id": "babylon", "name": "أزرق بابلي لماع", "price": 0, "gift": 4, "col": [0.06, 0.2, 0.62], "metal": 0.7},
		{"id": "legend", "name": "أحمر الأسطورة (كاندي)", "price": 0, "gift": 11, "col": [0.55, 0.02, 0.04], "metal": 0.85},
	],
	"trailer": [
		{"id": "white", "name": "مقطورة بيضاء", "price": 0, "desc": "", "col": [0.92, 0.92, 0.9], "metal": 0.2},
		{"id": "steel", "name": "مقطورة ستانلس لماعة", "price": 500000, "desc": "مثل تريلات الديكوترا", "col": [0.85, 0.87, 0.9], "metal": 1.0},
		{"id": "gold", "name": "مقطورة ذهبية", "price": 1500000, "desc": "تلفت الأنظار", "col": [1.0, 0.75, 0.3], "metal": 1.0},
		{"id": "black", "name": "مقطورة سودة", "price": 300000, "desc": "", "col": [0.06, 0.06, 0.07], "metal": 0.5},
		{"id": "mirror", "name": "مقطورة كروم مراية", "price": 0, "gift": 9, "desc": "تلمع مثل المراية", "col": [0.95, 0.95, 0.97], "metal": 1.0},
	],
	"mural": [
		{"id": "none", "name": "بدون رسم", "price": 0},
		{"id": "sunset", "name": "دجلة والفرات (غروب النخيل)", "price": 150000},
		{"id": "ishtar", "name": "بوابة عشتار – بابل", "price": 250000},
		{"id": "flames", "name": "النار – أسطورة الطريق", "price": 200000},
		{"id": "callig", "name": "خط عربي ذهبي", "price": 180000},
		{"id": "marsh", "name": "الأهوار والمشحوف", "price": 220000},
		{"id": "mountains", "name": "جبال كردستان", "price": 220000},
		{"id": "flag", "name": "علم العراق", "price": 150000},
		{"id": "night", "name": "ليل الصحراء والجمال", "price": 240000},
		{"id": "arabesque", "name": "زخارف عربية", "price": 260000},
		{"id": "speed", "name": "ملك الطرق السريعة", "price": 400000},
		{"id": "goldpalm", "name": "عراق الذهب (نخيل ذهبي)", "price": 0, "gift": 1},
		{"id": "malwiya", "name": "ملوية سامراء", "price": 0, "gift": 6},
		{"id": "father", "name": "على خطى أبوي", "price": 0, "gift": 11, "desc": "رسمة تريلة أبوك"},
		{"id": "custom", "name": "صورتك أنت (من جهازك)", "price": 500000, "desc": "اختار أي صورة وتنطبع على جوانب المقطورة"},
	],
	"rims": [
		{"id": "std", "name": "العجلات الأصلية", "price": 0, "deco": 0},
		{"id": "gold", "name": "عجلات ديكوترا ذهبية", "price": 700000, "deco": 3, "desc": "تصميمك: جنط ذهب مراية بنجمة كروم، للقاطرة والمقطورة"},
	],
	"bumper": [
		{"id": "none", "name": "الدعامية الأصلية", "price": 0, "deco": 0},
		{"id": "chrome", "name": "دعامية كروم بأضواء", "price": 350000, "deco": 2},
		{"id": "big", "name": "دعامية ديكوترا كبيرة", "price": 900000, "deco": 4, "desc": "بارزة لكدام وبيها صفوف نيون"},
		{"id": "monster", "name": "دعامية الأسطورة بجناحين", "price": 2200000, "deco": 6, "desc": "أكبر دعامية: أجنحة كروم وشاشات نيون"},
	],
	"visor": [
		{"id": "none", "name": "بدون تاج", "price": 0, "deco": 0},
		{"id": "lamps", "name": "مظلة بأضواء كهرمانية", "price": 250000, "deco": 2},
		{"id": "stars", "name": "تاج النجوم", "price": 800000, "deco": 4, "desc": "إطار كروم فوق الكابينة بنجوم تضوي"},
		{"id": "king", "name": "تاج الملك (نجوم + أبواق كروم)", "price": 2000000, "deco": 6, "desc": "أبواق كروم طويلة ونجوم ونيون فوق السقف"},
	],
	"neon": [
		{"id": "none", "name": "بدون نيون", "price": 0, "deco": 0},
		{"id": "side", "name": "نيون جانبي", "price": 200000, "deco": 2},
		{"id": "under", "name": "نيون جانبي + إضاءة أرضية", "price": 600000, "deco": 4},
		{"id": "full", "name": "نيون كامل للمقطورة", "price": 1400000, "deco": 6, "desc": "حواف المقطورة كلها نيون"},
	],
	"lamps": [
		{"id": "white", "name": "مصابيح بيضاء", "price": 0, "col": [1.0, 1.0, 1.0]},
		{"id": "blue", "name": "مصابيح زرقة", "price": 120000, "col": [0.2, 0.6, 1.0]},
		{"id": "green", "name": "مصابيح خضرة", "price": 120000, "col": [0.15, 1.0, 0.35]},
		{"id": "pink", "name": "مصابيح وردية", "price": 120000, "col": [1.0, 0.25, 0.7]},
		{"id": "amber", "name": "مصابيح كهرمانية", "price": 120000, "col": [1.0, 0.6, 0.1]},
		{"id": "rainbow", "name": "مصابيح قوس قزح", "price": 450000, "col": [1.0, 1.0, 1.0], "rainbow": true},
		{"id": "golden", "name": "مصابيح ذهبية", "price": 0, "gift": 7, "col": [1.0, 0.78, 0.3]},
	],
	"led": [
		{"id": "p1", "name": "نقشة: تلألؤ", "price": 0, "pattern": 1},
		{"id": "p2", "name": "نقشة: موجة", "price": 150000, "pattern": 2},
		{"id": "p3", "name": "نقشة: مطاردة", "price": 200000, "pattern": 3},
		{"id": "p4", "name": "نقشة: نبض", "price": 250000, "pattern": 4},
		{"id": "p0", "name": "نقشة: ثابت", "price": 50000, "pattern": 0},
	],
	"horn": [
		{"id": "basic", "name": "بوري عادي", "price": 0, "file": ""},
		{"id": "air", "name": "بوري هوائي", "price": 150000, "file": "horn_air.ogg"},
		{"id": "heavy", "name": "بوري ثقيل (نغمتين)", "price": 300000, "file": "horn_rival.ogg"},
		{"id": "song", "name": "هورن الأغنية العراقي", "price": 700000, "file": "", "song": true, "desc": "زر J أو «أغنية»، وينحسب ويه بوريك"},
	],
	"interior": [
		{"id": "beads", "name": "سبحة على المراية", "price": 0, "deco": 0},
		{"id": "curtain", "name": "ستارة مخمل مخرّمة", "price": 90000, "deco": 1},
		{"id": "fur", "name": "فرو على الطبلون", "price": 120000, "deco": 1},
		{"id": "flowers", "name": "ورد صناعي", "price": 60000, "deco": 1},
		{"id": "wheel", "name": "غطاء مقود فرو", "price": 80000, "deco": 1},
		{"id": "chandelier", "name": "ثريا كريستال بالسقف", "price": 400000, "deco": 2},
		{"id": "light", "name": "إضاءة داخلية ملونة", "price": 250000, "deco": 2},
	],
}

## الكماليات الداخلية تتركب سوية (مو وحدة بس)
const MULTI := ["interior"]


static func defaults() -> Dictionary:
	var owned := {}
	var equip := {}
	for c in CATS:
		var first: Dictionary = PARTS[c[0]][0]
		owned[c[0]] = [first.id]
		equip[c[0]] = [first.id] if c[0] in MULTI else first.id
	return {"owned": owned, "equip": equip, "plate": "أساطير الطرق", "custom_img": ""}


static func data() -> Dictionary:
	if not TGame.data.has("custom"):
		TGame.data["custom"] = defaults()
	var d: Dictionary = TGame.data.custom
	var df := defaults()
	for k in df.owned:
		if not d.owned.has(k):
			d.owned[k] = df.owned[k]
		if not d.equip.has(k):
			d.equip[k] = df.equip[k]
	# هدايا الفصول اللي عبرتها قبل هالتحديث
	# هدايا كل الفصول اللي عبرتها (حتى الهدايا اللي انضافت بتحديث جديد)
	var ch := mini(int(TGame.data.get("chapter", 0)), GIFTS.size())
	for done in ch:
		for g in GIFTS[done]:
			if d.owned.has(g[0]) and not g[1] in d.owned[g[0]]:
				d.owned[g[0]].append(g[1])
	d["gifts_done"] = maxi(ch, int(d.get("gifts_done", 0)))
	return d


static func part(cat: String, id: String) -> Dictionary:
	for p in PARTS.get(cat, []):
		if p.id == id:
			return p
	return PARTS[cat][0]


static func eq(cat: String) -> Dictionary:
	var e = data().equip.get(cat, "")
	if e is Array:
		return {}
	return part(cat, str(e))


static func has_eq(cat: String, id: String) -> bool:
	var e = data().equip.get(cat, "")
	return (id in e) if e is Array else str(e) == id


## هدايا القصة: كل فصل تعبره ينطيك أشياء ببلاش، وبعضها ما ينباع بالمحل أبداً
const GIFTS := [
	[["mural", "goldpalm"], ["interior", "flowers"]],
	[["lamps", "amber"], ["horn", "air"]],
	[["neon", "side"], ["visor", "lamps"]],
	[["paint", "babylon"], ["interior", "curtain"]],
	[["bumper", "chrome"], ["led", "p2"]],
	[["mural", "malwiya"], ["tires", "t1"]],
	[["lamps", "golden"], ["neon", "under"]],
	[["visor", "stars"], ["interior", "fur"]],
	[["trailer", "mirror"], ["led", "p3"]],
	[["bumper", "big"], ["horn", "heavy"]],
	[["mural", "father"], ["paint", "legend"], ["tractor", "father"]],
	[["visor", "king"], ["neon", "full"], ["horn", "song"], ["tractor", "kingtruck"]],
]


## يعطي هدايا الفصل ci (يبدي من 0) ويرجع قائمة [فئة، رقم] الجديدة
static func give_gifts(ci: int) -> Array:
	var out: Array = []
	if ci < 0 or ci >= GIFTS.size():
		return out
	data()["gifts_done"] = maxi(int(data().get("gifts_done", 0)), ci + 1)
	for g in GIFTS[ci]:
		if part(g[0], g[1]).is_empty():
			continue
		if not owns(g[0], g[1]):
			data().owned[g[0]].append(g[1])
			out.append(g)
	return out


static func gift_names(list: Array) -> String:
	var names: Array = []
	for g in list:
		names.append(str(part(g[0], g[1]).get("name", g[1])))
	return "، ".join(names)


static func owns(cat: String, id: String) -> bool:
	return id in data().owned.get(cat, [])


## شراء: يرجع نص الخطأ أو "" إذا تم
static func buy(cat: String, id: String) -> String:
	if owns(cat, id):
		return ""
	var p := part(cat, id)
	if p.has("gift"):
		return "هذي هدية: تنفتح من تعبر الفصل %d بالقصة" % int(p.gift)
	if int(TGame.data.money) < int(p.price):
		return "فلوسك ما تكفي (تحتاج %s)" % TGame.money_str(int(p.price))
	TGame.data.money = int(TGame.data.money) - int(p.price)
	data().owned[cat].append(id)
	equip(cat, id)
	return ""


static func equip(cat: String, id: String) -> void:
	var d := data()
	if cat in MULTI:
		var arr: Array = d.equip[cat]
		if id in arr:
			arr.erase(id)
		else:
			arr.append(id)
	else:
		d.equip[cat] = id
	if cat == "paint":
		TGame.data.truck_color = part("paint", id).col
	TGame.save_game()


## نسبة الأداء والزينة (مثل اللعبة الأصلية)
static func perf_pct() -> int:
	var tot := 0.0
	var mx := 0.0
	for c in ["engine", "gearbox", "tires", "brakes", "tank"]:
		var list: Array = PARTS[c]
		var i := 0
		for k in list.size():
			if list[k].id == str(data().equip[c]):
				i = k
		tot += float(i) / float(list.size() - 1)
		mx += 1.0
	return int(round(tot / mx * 100.0))


static func deco_pct() -> int:
	var pts := 0.0
	for c in ["bumper", "visor", "neon"]:
		pts += float(eq(c).get("deco", 0))
	for id in data().equip.interior:
		pts += float(part("interior", id).get("deco", 0))
	if str(data().equip.mural) != "none":
		pts += 3.0
	if str(data().equip.lamps) != "white":
		pts += 1.0
	if str(data().equip.paint) in ["gold", "chrome", "pearl"]:
		pts += 2.0
	if str(data().equip.trailer) != "white":
		pts += 1.0
	return clampi(int(round(pts / 34.0 * 100.0)), 0, 100)


## مواصفات المحرك للتريلة
static func apply_sim(sim: TruckSim) -> void:
	var e := eq("engine")
	sim.torque_nm = 2300.0 * float(e.torque)
	sim.power_kw = 330.0 * float(e.power)
	sim.top_kmh = float(e.top)
	sim.shift_time = float(eq("gearbox").shift)
	sim.grip = float(eq("tires").grip)
	sim.lc_mult = float(eq("tires").lc)
	sim.brake_k = float(eq("brakes").brake)
	sim.tank_l = float(eq("tank").tank)


static func paint_color() -> Color:
	var c: Array = eq("paint").col
	return Color(c[0], c[1], c[2])


static func lamp_color() -> Color:
	var c: Array = eq("lamps").col
	return Color(c[0], c[1], c[2])


static func horn_file() -> String:
	return str(eq("horn").get("file", ""))


static func has_song() -> bool:
	return owns("horn", "song")


# ================================================================== التركيب على المجسم
static var _mural_cache := {}


static func mural_tex(id: String) -> Texture2D:
	if id == "none" or id == "":
		return null
	if id == "custom":
		var path := str(data().get("custom_img", ""))
		if path == "" or not FileAccess.file_exists(path):
			return null
		if _mural_cache.has(path):
			return _mural_cache[path]
		var img := Image.load_from_file(path)
		if img == null:
			return null
		if img.get_width() > 2048:
			img.resize(2048, int(2048.0 * img.get_height() / img.get_width()))
		var t := ImageTexture.create_from_image(img)
		_mural_cache[path] = t
		return t
	var p := "res://truck/murals/mural_%s.jpg" % id
	return load(p) if ResourceLoader.exists(p) else null


## نجمة مسطحة بخمس رؤوس (زينة التاج والدعامية)
static func star_mesh(r: float, thick := 0.04) -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts: Array = []
	for k in 10:
		var a := PI / 2 + k * PI / 5
		var rr := r if k % 2 == 0 else r * 0.45
		pts.append(Vector2(cos(a) * rr, sin(a) * rr))
	for face in [-1.0, 1.0]:
		for k in 10:
			var a2: Vector2 = pts[k]
			var b2: Vector2 = pts[(k + 1) % 10]
			var verts := [Vector3(0, 0, face * thick * 0.5), Vector3(a2.x, a2.y, face * thick * 0.5), Vector3(b2.x, b2.y, face * thick * 0.5)]
			if face < 0:
				verts = [verts[0], verts[2], verts[1]]
			st.set_normal(Vector3(0, 0, face))
			for v in verts:
				st.add_vertex(v)
	return st.commit()


## قطعة زينة مصممة (models/deco) — الكروم ياخذ مادة الكروم مال اللعبة حتى يعكس السما
static func _deco(parent: Node3D, name: String, pos: Vector3, sc: Vector3, rot := Vector3.ZERO) -> Node3D:
	var n := Models.try_glb("deco/%s.glb" % name)
	if n == null:
		return null
	var chrome := Models.chrome()
	for c in n.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		for si in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(si)
			if m and m.resource_name.begins_with("chrome"):
				mi.set_surface_override_material(si, chrome)
	n.position = pos
	n.rotation = rot
	n.scale = sc
	parent.add_child(n)
	return n


## مصباح زينة بإطار كروم (L1): العدسة تضوي والإطار حولها
static func _lamp(parent: Node3D, r: float, pos: Vector3, m: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var lens := Models.sphere(parent, r, pos, m, 8)
	lens.scale = Vector3(1, 1, 0.55)
	lens.rotation = rot
	var k := r / 0.055
	if _deco(parent, "L1", pos + Basis.from_euler(rot) * Vector3(0, 0, 0.012 * k), Vector3(k, k, k), rot) == null:
		lens.scale = Vector3.ONE
	return lens


static func _star(parent: Node3D, r: float, pos: Vector3, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = star_mesh(r)
	mi.position = pos
	mi.material_override = m
	parent.add_child(mi)
	return mi


## حدود القاطرة (حتى القطع تنركب صح على أي تصميم)
static var _roof_cache := {}


static func tractor_bounds(tr: Dictionary) -> Dictionary:
	if tr.has("glb_node"):
		var ab: AABB = Models._aabb(tr.glb_node, tr.glb_node.transform)
		var res := {"front": ab.position.z, "top": ab.position.y + ab.size.y, "hw": ab.size.x * 0.5}
		var rf := _cab_roof(tr.glb_node, ab)
		res["roof"] = rf.y
		res["roof_front"] = rf.z
		return res
	return {"front": -5.6, "top": 3.9, "hw": 1.25, "roof": 3.9, "roof_front": -5.3}


## سقف الكابينة الحقيقي وحافته الأمامية من نقاط الموديل (مو أعلى نقطة، لأن الأنتين والهورن أعلى من السقف)
static func _cab_roof(node: Node3D, ab: AABB) -> Vector3:
	var key: String = str(node.scene_file_path) + str(ab)
	if _roof_cache.has(key):
		return _roof_cache[key]
	var ys: Array = []
	var pts: Array = []
	var stack: Array = [[node, node.transform]]
	var cx := ab.position.x + ab.size.x * 0.5
	var hw := ab.size.x * 0.5
	while not stack.is_empty():
		var it: Array = stack.pop_back()
		var n: Node = it[0]
		var xf: Transform3D = it[1]
		if n is MeshInstance3D and (n as MeshInstance3D).mesh:
			var m: Mesh = (n as MeshInstance3D).mesh
			for si in m.get_surface_count():
				var v: PackedVector3Array = m.surface_get_arrays(si)[Mesh.ARRAY_VERTEX]
				var step := maxi(1, v.size() / 2500)
				for k in range(0, v.size(), step):
					var p: Vector3 = xf * v[k]
					if absf(p.x - cx) < hw * 0.6 and p.z < ab.position.z + ab.size.z * 0.55:
						pts.append(p)
						ys.append(p.y)
		for c in n.get_children():
			if c is Node3D:
				stack.append([c, xf * (c as Node3D).transform])
	var out := Vector3(0, ab.position.y + ab.size.y, ab.position.z + 0.3)
	if ys.size() > 50:
		ys.sort()
		var top: float = ys[int(ys.size() * 0.985)]
		var y_lo: float = ab.position.y + (top - ab.position.y) * 0.6
		# وجه الكابينة الأمامي بالنص الفوكاني
		var zf := INF
		for p in pts:
			if p.y > y_lo and p.y <= top:
				zf = minf(zf, p.z)
		# أعلى نقطة على الوجه الأمامي = نهاية الجامة (مو سبويلر السقف اللي ورا)
		# الجامة ممكن تكون مايلة لورا لحد 35 درجة
		var yf := y_lo
		var zt := zf
		for p in pts:
			if p.y <= top + 0.02 and p.z < zf + 0.3 + maxf(p.y - y_lo, 0.0) * 0.7 and p.y > yf:
				yf = p.y
				zt = p.z
		out = Vector3(0, yf, zt if zf < INF else out.z)
	_roof_cache[key] = out
	return out


## يركب الزينة على القاطرة والمقطورة • يرجع مصابيح الزينة الجديدة (تنضاف لشيدر الأضواء)
static func dress(tr: Dictionary, trl: Dictionary, trailer_kind: String, look: Dictionary = {}) -> Array:
	var e: Dictionary = look if not look.is_empty() else data().equip
	var leds: Array = []
	var body: Node3D = tr.body
	var b := tractor_bounds(tr)
	var fz: float = b.front
	var top: float = b.roof
	var roof_fz: float = b.roof_front
	var hw: float = b.hw
	var chrome := Models.chrome()
	var white := Models.mat(Color.WHITE, 0, 0.3, 0.0)
	var dark := Models.mat(Color(0.05, 0.05, 0.06), 0.4, 0.4)
	# ---------------- الدعامية الأمامية
	match str(e.bumper):
		"chrome":
			if _deco(body, "B1", Vector3(0, 0.95, fz - 0.2), Vector3(hw, 1, 1)) == null:
				Models.box(body, Vector3(hw * 2.1, 0.34, 0.3), Vector3(0, 0.95, fz - 0.2), chrome)
			for i in 9:
				leds.append(_lamp(body, 0.05, Vector3(-hw + 0.1 + i * hw * 0.24, 0.95, fz - 0.37), white))
		"big", "monster":
			var big: bool = str(e.bumper) == "monster"
			var w := hw * (2.6 if big else 2.25)
			Models.box(body, Vector3(w, 0.62, 0.55), Vector3(0, 0.9, fz - 0.35), chrome)
			Models.box(body, Vector3(w * 0.96, 0.5, 0.04), Vector3(0, 0.9, fz - 0.64), dark)
			# شاشات نيون مثل الصورة
			for row in 2:
				for i in 7:
					var p := Models.box(body, Vector3(w * 0.12, 0.17, 0.03), Vector3(-w * 0.42 + i * w * 0.14, 0.8 + row * 0.22, fz - 0.67), white)
					leds.append(p)
			for i in 12:
				leds.append(Models.sphere(body, 0.045, Vector3(-w * 0.47 + i * w * 0.0855, 1.25, fz - 0.62), white, 6))
			if big:
				# أجنحة كروم على الجنبين وأبواق صغيرة
				for sx in [-1.0, 1.0]:
					var wing := Models.box(body, Vector3(0.5, 0.9, 0.2), Vector3(sx * (w * 0.5 + 0.15), 1.1, fz - 0.3), chrome, Vector3(0, sx * 0.35, sx * 0.25))
					for k in 4:
						leds.append(Models.sphere(body, 0.05, Vector3(sx * (w * 0.5 + 0.2), 0.8 + k * 0.2, fz - 0.42), white, 6))
				for i in 3:
					var st := _star(body, 0.16, Vector3(-0.6 + i * 0.6, 1.5, fz - 0.62), white)
					leds.append(st)
	# ---------------- تاج السقف
	match str(e.visor):
		"lamps":
			# مظلة الشمس من تصميمك (Truck-Visor): عرضها 2.36 م، تنمسك ورا حافة السقف وتطلع لكدام فوك الجامة
			# الموديل واجهته لـ +Z فنلفه، والجلدة (Roof seal) قاعدتها على ارتفاع 0.142 فتنكعد على السقف بالضبط
			var vz := _deco(body, "V1", Vector3(0, top - 0.142, roof_fz - 0.2), Vector3(hw * 1.9 / 2.36, 1, 1), Vector3(0, PI, 0))
			var lenses: Array = []
			if vz:
				for c in vz.find_children("Lens*", "MeshInstance3D", true, false):
					lenses.append(c)
				# زجاج النقشة جوة العدسة: كهرماني بدون ضوه حتى العدسة بس تضوي وتطفى ويه النقشة
				var prism := Models.mat(Color(1.0, 0.45, 0.05), 0.2, 0.15)
				for c in vz.find_children("Fresnel*", "MeshInstance3D", true, false):
					(c as MeshInstance3D).material_override = prism
			if lenses.size() > 0:
				# عدسات تصميمك نفسها تضوي بنقشة الأضواء
				leds.append_array(lenses)
			else:
				if vz == null:
					Models.box(body, Vector3(hw * 2.0, 0.07, 0.45), Vector3(0, top - 0.05, roof_fz + 0.05), chrome, Vector3(0.25, 0, 0))
				for i in 6:
					leds.append(_lamp(body, 0.065, Vector3(-hw * 0.8 + i * hw * 0.32, top - 0.15, roof_fz - 0.15), white, Vector3(0.25, 0, 0)))
		"stars", "king":
			var king: bool = str(e.visor) == "king"
			var y0 := top + 0.05
			Models.box(body, Vector3(hw * 2.1, 0.08, 0.6), Vector3(0, y0, roof_fz + 0.15), chrome)
			Models.box(body, Vector3(hw * 2.1, 0.55, 0.06), Vector3(0, y0 + 0.3, roof_fz - 0.12), chrome, Vector3(-0.2, 0, 0))
			for i in 9:
				leds.append(Models.box(body, Vector3(hw * 0.18, 0.12, 0.03), Vector3(-hw * 0.9 + i * hw * 0.225, y0 + 0.2, roof_fz - 0.17), white, Vector3(-0.2, 0, 0)))
			for i in 5:
				leds.append(_star(body, 0.17, Vector3(-hw * 0.8 + i * hw * 0.4, y0 + 0.75, roof_fz - 0.05), white))
			if king:
				# أبواق كروم طويلة (أندون) فوق السقف مثل الديكوترا
				for i in 6:
					var x := -hw * 0.85 + i * hw * 0.34
					var hrn := Models.cyl(body, 0.07, 1.3, Vector3(x, y0 + 0.35, roof_fz + 0.6), chrome, Vector3(PI / 2 - 0.35, 0, 0), 10, 0.16)
					leds.append(Models.sphere(body, 0.06, Vector3(x, y0 + 0.6, roof_fz - 0.05), white, 6))
				for sx in [-1.0, 1.0]:
					leds.append(_star(body, 0.24, Vector3(sx * hw * 1.05, y0 + 0.55, roof_fz + 0.1), white))
	# ---------------- النيون
	var neon: String = str(e.neon)
	var thw: float = float(trl.get("hw", 1.285)) if trl else 1.285
	var ttop: float = float(trl.get("top", 4.12)) if trl else 4.12
	if neon != "none":
		for sx in [-1.0, 1.0]:
			leds.append(Models.box(body, Vector3(0.03, 0.05, 4.8), Vector3(sx * (hw + 0.02), 0.62, fz + 2.6), white))
			if trl:
				leds.append(Models.box(trl.body, Vector3(0.03, 0.06, Models.TRAILER_LEN - 0.6), Vector3(sx * (thw + 0.02), 1.0, Models.TRAILER_LEN * 0.5), white))
	if neon in ["under", "full"]:
		var ol := OmniLight3D.new()
		ol.position = Vector3(0, 0.25, fz + 2.5)
		ol.omni_range = 4.5
		ol.light_energy = 1.6
		var lc: Array = part("lamps", str(e.lamps)).col
		ol.light_color = Color(lc[0], lc[1], lc[2])
		ol.set_meta("underglow", true)
		body.add_child(ol)
		if trl:
			var ol2 := ol.duplicate()
			ol2.position = Vector3(0, 0.3, 6.5)
			ol2.omni_range = 7.0
			trl.body.add_child(ol2)
	if neon == "full" and trl and trailer_kind in ["box", "reefer"]:
		var L := Models.TRAILER_LEN
		for sx in [-1.0, 1.0]:
			leds.append(Models.box(trl.body, Vector3(0.03, 0.06, L), Vector3(sx * (thw + 0.02), ttop - 0.03, L * 0.5), white))
			for z in [0.1, L - 0.1]:
				leds.append(Models.box(trl.body, Vector3(0.03, ttop - 1.4, 0.06), Vector3(sx * (thw + 0.02), (ttop + 1.4) * 0.5, z), white))
		for i in 16:
			leds.append(Models.sphere(trl.body, 0.06, Vector3(-1.1 + (i % 8) * 0.31, ttop + 0.04, L + 0.05 if i < 8 else -0.05), white, 6))
	# ---------------- لوحة الاسم على الواجهة
	var plate := str(e.get("plate", data().get("plate", "") if look.is_empty() else ""))
	if plate != "" and str(e.visor) in ["stars", "king"]:
		var lb := Models.label(body, plate, Vector3(0, top + 0.32, roof_fz - 0.2), 64, Color(1, 0.85, 0.35), Vector3(-0.2, PI, 0), 0.0042)
		lb.shaded = false
	# ---------------- لون ومعدن المقطورة + الرسوم
	if trl and trailer_kind in ["box", "reefer"]:
		var tp := part("trailer", str(e.trailer))
		var tc: Array = tp.col
		var side := Models.mat(Color(tc[0], tc[1], tc[2]), float(tp.get("metal", 0.2)), 0.25 if float(tp.get("metal", 0.2)) > 0.5 else 0.45)
		var L2 := Models.TRAILER_LEN
		if str(e.trailer) != "white":
			for sx in [-1.0, 1.0]:
				Models.box(trl.body, Vector3(0.02, ttop - 1.45, L2 - 0.1), Vector3(sx * (thw + 0.006), (ttop + 1.4) * 0.5, L2 * 0.5), side)
		var tex := mural_tex(str(e.mural))
		if tex:
			# الرسم يغطي كتابة الشركة
			for ch in trl.body.get_children():
				if ch is Label3D:
					ch.queue_free()
			for sx in [-1.0, 1.0]:
				var q := MeshInstance3D.new()
				var qm := QuadMesh.new()
				qm.size = Vector2(L2 - 0.6, ttop - 1.8)
				q.mesh = qm
				var m := StandardMaterial3D.new()
				m.albedo_texture = tex
				m.roughness = 0.4
				m.metallic = 0.1
				# الجهتين تقرا صح (الكتابة ما تنقلب)
				q.material_override = m
				q.position = Vector3(sx * (thw + 0.02), (ttop + 1.4) * 0.5, L2 * 0.5)
				q.rotation.y = sx * PI / 2
				trl.body.add_child(q)
	# ---------------- الألوان والنقشة
	return leds


## كماليات الكابينة من الداخل
static func dress_cab(cab: Cab) -> void:
	var root: Node3D = cab.root
	var list: Array = data().equip.interior
	# تصاميم إبراهيم للكابينة (I2 مقود فرو، I3 طبلون فرو بالورد، I4 ستارة مخمل بالكركوشات)
	if "curtain" in list and _cab_glb(root, "I4", Vector3(0, 3.1, -5.17), Vector3.ZERO):
		list = list.filter(func(x): return x != "curtain")
	if "fur" in list and _cab_glb(root, "I3", Vector3(0, 2.05, -5.0), Vector3.ZERO):
		list = list.filter(func(x): return x != "fur" and x != "flowers")
	if "wheel" in list and cab.wheel and _cab_glb(cab.wheel, "I2", Vector3.ZERO, Vector3(PI / 2, 0, 0)):
		for ch2 in cab.wheel.get_children():
			if ch2 is MeshInstance3D:
				(ch2 as MeshInstance3D).visible = false
		list = list.filter(func(x): return x != "wheel")
	if "curtain" in list:
		var vel := Models.mat(Color(0.55, 0.03, 0.12), 0.0, 0.9)
		for sx in [-1.0, 1.0]:
			Models.box(root, Vector3(0.03, 0.42, 0.16), Vector3(sx * 1.12, 3.0, -5.15), vel)
		Models.box(root, Vector3(2.2, 0.16, 0.04), Vector3(0, 3.28, -5.18), vel)
		for i in 22:
			Models.sphere(root, 0.02, Vector3(-1.0 + i * 0.095, 3.18, -5.19), Models.mat(Color(1, 0.8, 0.25), 0.8, 0.3), 6)
	if "fur" in list:
		var fur := Models.mat(Color(0.95, 0.92, 0.88), 0.0, 1.0)
		Models.box(root, Vector3(2.2, 0.05, 0.5), Vector3(0, 2.09, -5.05), fur)
	if "flowers" in list:
		for i in 5:
			var c: Color = [Color(1, 0.2, 0.3), Color(1, 0.8, 0.2), Color(0.9, 0.3, 0.9)][i % 3]
			Models.cyl(root, 0.006, 0.18, Vector3(0.45 + i * 0.07, 2.2, -5.0), Models.mat(Color(0.1, 0.5, 0.15)), Vector3.ZERO, 5)
			Models.sphere(root, 0.035, Vector3(0.45 + i * 0.07, 2.3, -5.0), Models.mat(c, 0, 0.6), 6)
	if "wheel" in list and cab.wheel:
		var tm := TorusMesh.new()
		tm.inner_radius = 0.19
		tm.outer_radius = 0.255
		var wm := MeshInstance3D.new()
		wm.mesh = tm
		wm.material_override = Models.mat(Color(0.95, 0.9, 0.85), 0.0, 1.0)
		cab.wheel.add_child(wm)
	if "chandelier" in list:
		var gold := Models.mat(Color(1, 0.8, 0.35), 1.0, 0.2)
		var ch := Models.try_glb("deco/I1.glb")
		if ch:
			# ثريا إبراهيم: معلقة بسلسلة من سقف الكابينة (قطرها 22 سم حتى ما تضرب راس السايق)
			var ab := Models._aabb(ch, ch.transform)
			var k := 0.22 / maxf(ab.size.x, 0.01)
			ch.scale = Vector3.ONE * k
			ab = Models._aabb(ch, ch.transform)
			ch.position = Vector3(-(ab.position.x + ab.size.x * 0.5), 3.48 - (ab.position.y + ab.size.y), -4.3 - (ab.position.z + ab.size.z * 0.5))
			root.add_child(ch)
		else:
			Models.cyl(root, 0.1, 0.03, Vector3(0, 3.44, -4.3), gold, Vector3.ZERO, 12)
		Models.cyl(root, 0.01, 0.08, Vector3(0, 3.52, -4.3), gold, Vector3.ZERO, 6)
		var ol := OmniLight3D.new()
		ol.position = Vector3(0, 3.35, -4.3)
		ol.omni_range = 1.6
		ol.light_energy = 0.6
		ol.light_color = Color(1, 0.9, 0.7)
		root.add_child(ol)
	if "light" in list:
		var ol2 := OmniLight3D.new()
		ol2.position = Vector3(0, 2.6, -4.6)
		ol2.omni_range = 2.2
		ol2.light_energy = 0.7
		ol2.light_color = lamp_color()
		root.add_child(ol2)
		for sx in [-1.0, 1.0]:
			Models.box(root, Vector3(0.02, 0.02, 1.8), Vector3(sx * 1.15, 3.35, -4.2), Models.mat(lamp_color(), 0, 0.3, 2.5))
	if not ("beads" in list) and cab.beads:
		cab.beads.visible = false


## قطعة كابينة من تصاميمك بقياسها الحقيقي (المجسم مركّز على الأصل)
static func _cab_glb(parent: Node3D, code: String, pos: Vector3, rot: Vector3) -> bool:
	var g := Models.try_glb("deco/%s.glb" % code)
	if g == null:
		return false
	var hold := Node3D.new()
	hold.position = pos
	hold.rotation = rot
	hold.add_child(g)
	var ab := Models._aabb(g, g.transform)
	g.position = -ab.get_center()
	parent.add_child(hold)
	return true


const RepaintShader := preload("res://truck/shaders/repaint.gdshader")


## صبغ قاطرة التصميم (GLB): الأحمر يتحول للون المختار
const BODY_MATS := ["Pearl ivory", "Midnight cobalt", "Cobalt highlight", "Oxide red", "Show gold"]


static func repaint(n: Node, col: Color, metal: float) -> void:
	if n is MeshInstance3D and (n as MeshInstance3D).mesh:
		var mi := n as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var m0 = mi.get_surface_override_material(i)
			if m0 == null:
				m0 = mi.mesh.surface_get_material(i)
			if m0 is StandardMaterial3D and (m0 as StandardMaterial3D).albedo_texture == null:
				# تصاميم إبراهيم بدون صور: نصبغ مادة جسم القاطرة بس (الكروم والزجاج والمصابيح تبقى)
				var mn: String = str(m0.resource_name)
				for bn in BODY_MATS:
					if mn.begins_with(bn):
						mi.set_surface_override_material(i, Models.mat(col, maxf(metal, 0.35), 0.28))
						break
				continue
			if not (m0 is StandardMaterial3D):
				continue
			var sm: StandardMaterial3D = m0
			var sh := ShaderMaterial.new()
			sh.shader = RepaintShader
			sh.set_shader_parameter("albedo_tex", sm.albedo_texture)
			if sm.normal_enabled and sm.normal_texture:
				sh.set_shader_parameter("normal_tex", sm.normal_texture)
				sh.set_shader_parameter("has_normal", true)
			if sm.roughness_texture:
				sh.set_shader_parameter("orm_tex", sm.roughness_texture)
				sh.set_shader_parameter("has_orm", true)
			sh.set_shader_parameter("base_rough", sm.roughness)
			sh.set_shader_parameter("base_metal", sm.metallic)
			sh.set_shader_parameter("paint", col)
			sh.set_shader_parameter("paint_metal", metal)
			mi.set_surface_override_material(i, sh)
	for c in n.get_children():
		repaint(c, col, metal)


## مظهر المنافسين: تريلاتهم مزيّنة بالكامل (مثل اللعبة الأصلية)
const RIVAL_LOOKS := {
	"aggressive": {"bumper": "big", "visor": "stars", "neon": "side", "lamps": "blue", "trailer": "steel", "mural": "flames", "plate": "ذيب الطريق"},
	"pro": {"bumper": "monster", "visor": "king", "neon": "full", "lamps": "rainbow", "trailer": "black", "mural": "speed", "plate": "ملك الجنوب"},
	"calm": {"bumper": "chrome", "visor": "lamps", "neon": "none", "lamps": "amber", "trailer": "white", "mural": "night", "plate": ""},
	"reckless": {"bumper": "big", "visor": "stars", "neon": "under", "lamps": "green", "trailer": "steel", "mural": "marsh", "plate": "صقر أم قصر"},
	"defensive": {"bumper": "chrome", "visor": "stars", "neon": "side", "lamps": "pink", "trailer": "gold", "mural": "arabesque", "plate": "الحارس"},
	"king": {"bumper": "monster", "visor": "king", "neon": "full", "lamps": "rainbow", "trailer": "gold", "mural": "ishtar", "plate": "ملك الطرق السريعة"},
}
