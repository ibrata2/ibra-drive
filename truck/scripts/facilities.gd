class_name Facilities
extends RefCounted
## المنشآت على الطريق: محطات البانزين، الاستراحة والمطعم، السيطرة، مخازن الاستلام والتسليم
## كل منشأة مبنية واقعياً: شارع نزول، رصيف، تبليط، أضواء، شخصيات تتحرك

var road: Road
var wb: WorldBuilder
var root: Node3D
var people: Array = []        # [{p (dict), state, t, ...}]
var police_cars: Array = []
var lamp_posts: Array = []    # مواقع الأضواء (للإضاءة الحقيقية بالليل)
var city := "الحلة"
var items: Array = []         # كل منشأة: dict
## سقوف المظلات [مركز، نص الحجم، الارتفاع من الأسفل] حتى الكاميرا تنزل تحتها
static var roofs: Array = []


func _init(r: Road, b: WorldBuilder) -> void:
	roofs.clear()
	road = r
	wb = b
	root = Node3D.new()
	root.name = "Facilities"
	b.root.add_child(root)


# ------------------------------------------------------------------ أدوات
var _top: Node3D


func _begin() -> void:
	_top = root
	root = Node3D.new()
	_top.add_child(root)


## دمج كل الأجزاء الثابتة بالمنشأة (أقل عدد رسم = أداء أحسن بالموبايل)
func _end() -> void:
	Models.merge(root)
	for c in root.get_children():
		if c is GeometryInstance3D:
			(c as GeometryInstance3D).visibility_range_end = 1300.0
	root = _top
func _place(n: Node3D, s: float, d: float, yaw := 0.0, dy := 0.0) -> Node3D:
	var p := road.point(s, d)
	p.y = wb.ground_y(s, d) + dy
	n.position = p
	n.rotation.y = road.heading(s) + yaw
	if n.get_parent() == null:
		root.add_child(n)
	return n


func _paved(s_a: float, s_b: float, d_a: float, d_b: float, col := Color(0.2, 0.2, 0.21), dy := 0.04, lines := true) -> void:
	# تبليط (إسفلت أو مقرنص) بمساحة مستطيلة تتبع الطريق
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var s := s_a
	var prev: Array = []
	while s <= s_b + 0.01:
		var cur: Array = []
		var d := d_a
		while d <= d_b + 0.01:
			var p := road.point(s, d)
			p.y = road.center(s).y + dy
			cur.append(p)
			d += (d_b - d_a) / 4.0
		if not prev.is_empty():
			for k in cur.size() - 1:
				for v in [prev[k], cur[k], prev[k + 1], prev[k + 1], cur[k], cur[k + 1]]:
					st.set_normal(Vector3.UP)
					st.add_vertex(v)
		prev = cur
		s += 4.0
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = WorldBuilder.pad_mat(col)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	# رصيف حوالين التبليط
	var curb := Models.mat(Color(0.78, 0.76, 0.7), 0.0, 0.8)
	var cs := (s_a + s_b) * 0.5
	for dd in [d_a, d_b]:
		var c := Models.box(root, Vector3(0.3, 0.2, s_b - s_a), Vector3.ZERO, curb)
		_place(c, cs, dd, 0.0, 0.1)


func _stripe(s: float, d: float, len_s: float, w: float, col: Color, yaw := 0.0) -> void:
	var b := Models.box(root, Vector3(w, 0.02, len_s), Vector3.ZERO, Models.mat(col, 0, 0.6))
	_place(b, s, d, yaw, 0.06)


func _person(kind: String, s: float, d: float, yaw: float, state: String) -> Dictionary:
	# الجالس يبقى بالموديل المتحرك (يكعد على التخت)، والباقين بتصاميمك الحقيقية
	var p := Models.person(kind, state != "sit")
	if p.get("static", false) and state in ["walk", "work"]:
		state = "idle"
	p.root.set_meta("dyn", true)
	_place(p.root, s, d, yaw, 0.04)
	var e := {"p": p, "state": state, "t": randf() * 10.0, "home": p.root.position, "s": s, "d": d}
	people.append(e)
	return e


func _lamp(s: float, d: float, h := 8.0) -> void:
	var n := Node3D.new()
	Models.cyl(n, 0.1, h, Vector3(0, h * 0.5, 0), Models.mat(Color(0.5, 0.5, 0.52), 0.7, 0.4), Vector3.ZERO, 8)
	Models.box(n, Vector3(0.12, 0.12, 1.6), Vector3(0, h, -0.7), Models.mat(Color(0.5, 0.5, 0.52), 0.7, 0.4))
	var head := Models.box(n, Vector3(0.45, 0.12, 0.7), Vector3(0, h - 0.06, -1.4), Models.mat(Color(1.0, 0.85, 0.6), 0, 0.3, 0.0))
	head.set_meta("dyn", true)
	_place(n, s, d)
	lamp_posts.append({"pos": n.to_global(Vector3(0, h - 0.3, -1.4)), "head": head})


func _prop(name: String, s: float, d: float, yaw := 0.0, sc := 1.0) -> Node3D:
	var n := Models.prop(name)
	if n == null:
		return null
	n.scale = Vector3.ONE * sc
	_place(n, s, d, yaw, 0.04)
	return n


## موديل بطوله الحقيقي (قياسات IBRA DRIVE)
func _prop_h(name: String, s: float, d: float, yaw := 0.0, h := 0.0) -> Node3D:
	var m := WorldBuilder.sized_mesh(name)
	if m == null:
		return null
	var mi := MeshInstance3D.new()
	mi.mesh = m
	if h > 0.0:
		var k := h / maxf(m.get_aabb().size.y, 0.01)
		mi.scale = Vector3.ONE * k
	_place(mi, s, d, yaw, 0.0)
	return mi


## معالم المدن (نفس معالم IBRA DRIVE): برج بغداد، نصب الحرية، بوابة عشتار، زقورة أور، الملوية، الحدباء، قلعة أربيل
const LANDMARKS := {"بغداد": ["lm_tower", "lm_freedom"], "الحلة": ["lm_ishtar"], "الناصرية": ["lm_ziggurat"],
	"تكريت": ["lm_malwiya"], "الموصل": ["lm_hadba"], "أربيل": ["lm_citadel"]}


func landmarks(from: String, to: String, total: float) -> void:
	_begin()
	var k := 0
	for pair in [[from, 950.0], [to, total - 1500.0]]:
		for lm in LANDMARKS.get(pair[0], []):
			var side := 1.0 if k % 2 == 0 else -1.0
			var n := _prop_h(lm, pair[1] + k * 260.0, side * (Road.edge_right() + 230.0 + k * 40.0), PI / 2 * side)
			if n:
				wb.add_pad(pair[1] + k * 260.0 - 60.0, pair[1] + k * 260.0 + 60.0, side * (Road.edge_right() + 170.0), side * (Road.edge_right() + 300.0))
			k += 1
	# ملوية سامراء بنص طريق بغداد – تكريت
	if (from == "بغداد" and to == "تكريت") or (from == "تكريت" and to == "بغداد"):
		_prop_h("lm_malwiya", total * 0.45, Road.edge_right() + 320.0, 0.0)
	_end()


func _tree(s: float, d: float) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = WorldBuilder.palm_mesh()
	_place(mi, s, d, randf() * TAU)


## مخرج + تسجيل منطقة مستوية حتى الأرض والمنشأة على نفس المستوى
func _ramp(id: String, kind: String, s_a: float, s_b: float, gap: float, t_in := 140.0, t_out := 140.0, rejoin := true, side := false) -> Dictionary:
	var r := road.add_ramp(id, kind, s_a, s_b, gap, t_in, t_out, rejoin, side)
	if not side:
		# لوحات العد التنازلي للمخرج 300 / 200 / 100 متر (مثل الطرق الحقيقية)
		for k in [[300.0, "brake300"], [200.0, "brake200"], [100.0, "brake100"]]:
			_prop(k[1], s_a - k[0], Road.edge_right() + Road.SHOULDER + 2.6, PI, 1.0)
	var extra := 60.0 if kind != "depot_in" and kind != "depot_out" else 70.0
	var sa := s_a - (140.0 if side else 0.0)
	var sb := s_b + (150.0 if not rejoin else 0.0)
	wb.add_pad(sa, sb, Road.edge_right() + 1.0, road.ramp_d(r, (s_a + s_b) * 0.5 if not side else s_a) + extra)
	return r


# ================================================================== محطة البانزين
## المحطة على جنب يمين المخرج: التريلة تطلع من المسار وتدخل تحت المظلة (مسارين بين جزر المضخات)،
## وبعدها ورشة التصليح بنفس الخط. مسار المخرج يبقى فارغ للي يمرون.
const FUEL_OFF := 12.5


func fuel_station(id: String, s_a: float, name: String) -> Dictionary:
	_begin()
	var r := _ramp(id, "fuel", s_a, s_a + 720.0, 34.0, 140.0, 240.0)
	var mid := s_a + 260.0
	var dr := road.ramp_d(r, mid)
	var off := FUEL_OFF
	var dc := dr + off
	r.pocket = {"a": mid - 75.0, "b": mid - 24.0, "c": mid + 70.0, "e": mid + 125.0, "off": off}
	# سيارات الناس توكف قدام السوبر ماركت (أبعد من مسار التريلات)
	r.car_pocket = {"a": mid - 95.0, "b": mid - 35.0, "c": mid + 72.0, "e": mid + 132.0, "off": off + 9.0}
	r.car_stop = [mid + 16.0, mid + 34.0]
	r.wide = off + 30.0
	var f := {"type": "fuel", "id": id, "ramp": r, "bay": [mid - 14.0, mid + 10.0], "shop_bay": [mid + 40.0, mid + 66.0], "name": name}
	# التبليط: المخرج والمحطة والورشة والمحل
	_paved(mid - 130.0, mid + 140.0, dr - 12.0, dc + 30.0)
	var can := Node3D.new()
	_place(can, mid, dc)
	var white := Models.mat(Color(0.95, 0.95, 0.95), 0.2, 0.4)
	var green := Models.mat(Color(0.05, 0.5, 0.25), 0.2, 0.4)
	Models.box(can, Vector3(16.0, 0.9, 36.0), Vector3(0, 7.2, 0), white)
	roofs.append([can.position, Vector2(8.0, 18.0), can.position.y + 6.7, can.rotation.y])
	Models.box(can, Vector3(16.05, 0.35, 36.05), Vector3(0, 6.9, 0), green)
	for x in [-7.6, 7.6]:
		for z in [-14.0, 0.0, 14.0]:
			Models.box(can, Vector3(0.5, 6.8, 0.5), Vector3(x, 3.4, z), white)
	# إضاءة المظلة: ألواح بيضاء قوية تبين من بعيد بالليل
	for z in [-14.0, -7.0, 0.0, 7.0, 14.0]:
		Models.box(can, Vector3(14.0, 0.05, 1.2), Vector3(0, 6.7, z), Models.mat(Color(1, 1, 0.95), 0, 0.2, 3.0))
	for z in [-9.0, 9.0]:
		_light(can.to_global(Vector3(0, 6.2, z)), 3.2, Color(1.0, 0.97, 0.9))
	# جزرة بالنص بين المسارين وجزرتين على الجوانب، فوكها المضخات
	for x in [-5.0, 0.0, 5.0]:
		var isl := Models.box(can, Vector3(1.2, 0.22, 22.0), Vector3(x, 0.11, 0), Models.mat(Color(0.75, 0.72, 0.66), 0, 0.8))
		isl.name = "island"
		for z in [-7.0, 0.0, 7.0]:
			var pump := Node3D.new()
			pump.position = Vector3(x, 0.22, z)
			can.add_child(pump)
			Models.box(pump, Vector3(0.8, 1.9, 0.6), Vector3(0, 0.95, 0), white)
			Models.box(pump, Vector3(0.82, 0.5, 0.62), Vector3(0, 1.65, 0), green)
			Models.box(pump, Vector3(0.02, 0.35, 0.5), Vector3(-0.41, 1.25, 0), Models.mat(Color(0.1, 0.9, 0.4), 0, 0.3, 1.0))
			Models.box(pump, Vector3(0.02, 0.35, 0.5), Vector3(0.41, 1.25, 0), Models.mat(Color(0.1, 0.9, 0.4), 0, 0.3, 1.0))
			Models.cyl(pump, 0.03, 1.1, Vector3(0, 0.9, -0.35), Models.mat(Color(0.05, 0.05, 0.05)), Vector3(0.2, 0, 0), 6)
	# خطوط مربع التعبئة بالمسارين
	for x in [-2.1, 2.1]:
		_stripe(f.bay[0], dc + x, 0.3, 3.4, Color(1, 0.85, 0.1))
		_stripe(f.bay[1], dc + x, 0.3, 3.4, Color(1, 0.85, 0.1))
	# أسهم على الأرض: المحطة يمين
	for k in 3:
		_stripe(mid - 95.0 + k * 6.0, dr + 2.1, 2.4, 0.35, Color(1, 1, 1), 0.5)
	# ================= ورشة التصليح والبنچر (تدخلها التريلة من قدام وتطلع من ورا)
	var ws_s: float = (f.shop_bay[0] + f.shop_bay[1]) * 0.5
	var ws := Node3D.new()
	_place(ws, ws_s, road.ramp_d(r, ws_s) + off)
	var wall_m := Models.mat(Color(0.78, 0.76, 0.72), 0, 0.85)
	var blue := Models.mat(Color(0.1, 0.25, 0.55), 0.2, 0.5)
	for x in [-6.4, 6.4]:
		Models.box(ws, Vector3(0.4, 6.5, 28.0), Vector3(x, 3.25, 0), wall_m)
	Models.box(ws, Vector3(13.4, 0.5, 28.6), Vector3(0, 6.75, 0), Models.mat(Color(0.55, 0.56, 0.58), 0.6, 0.45))
	Models.box(ws, Vector3(13.4, 1.0, 0.3), Vector3(0, 6.1, -14.2), blue)
	roofs.append([ws.position, Vector2(6.6, 14.0), ws.position.y + 6.4, ws.rotation.y])
	var ws_lb := Models.label(ws, "ورشة تصليح • بنچر • تبديل دهن", Vector3(0, 6.1, -14.4), 110, Color.WHITE, Vector3(0, PI, 0), 0.012)
	ws_lb.shaded = false
	var ws_lb2 := Models.label(ws, "ورشة تصليح التريلات", Vector3(-6.65, 4.6, 0), 130, Color(1, 0.9, 0.3), Vector3(0, -PI / 2, 0), 0.014)
	ws_lb2.shaded = false
	for z in [-8.0, 0.0, 8.0]:
		Models.box(ws, Vector3(10.0, 0.05, 0.5), Vector3(0, 6.45, z), Models.mat(Color(1, 1, 0.95), 0, 0.2, 2.6))
	_light(ws.to_global(Vector3(0, 5.6, 0)), 2.6, Color(1.0, 0.95, 0.85))
	# عدة الشغل: تايرات مرصوصة، صندوق عدة، جك، برميل دهن
	var tire_m := Models.mat(Color(0.05, 0.05, 0.05), 0, 0.9)
	for k in 5:
		Models.cyl(ws, 0.52, 0.32, Vector3(5.3, 0.16 + k * 0.33, -10.0), tire_m, Vector3.ZERO, 14)
		Models.cyl(ws, 0.52, 0.32, Vector3(5.3, 0.16 + k * 0.33, -8.8), tire_m, Vector3.ZERO, 14)
	Models.box(ws, Vector3(0.6, 1.0, 1.4), Vector3(5.6, 0.5, 4.0), Models.mat(Color(0.75, 0.1, 0.08), 0.4, 0.5))
	Models.box(ws, Vector3(0.7, 0.3, 0.5), Vector3(-5.6, 0.15, 6.0), Models.mat(Color(0.9, 0.7, 0.05), 0.4, 0.5))
	Models.cyl(ws, 0.3, 0.9, Vector3(5.6, 0.45, 9.0), Models.mat(Color(0.1, 0.3, 0.6), 0.3, 0.5), Vector3.ZERO, 12)
	f.mechanic = _person("mechanic", ws_s - 3.0, road.ramp_d(r, ws_s) + off + 4.6, -PI / 2, "idle")
	# ================= السوبر ماركت والحمامات
	var shop := Node3D.new()
	_place(shop, mid + 25.0, dc + 21.0, PI / 2)
	Models.box(shop, Vector3(18.0, 4.2, 9.0), Vector3(0, 2.1, 0), Models.mat(Color(0.88, 0.86, 0.8), 0, 0.8))
	Models.box(shop, Vector3(18.2, 0.7, 9.2), Vector3(0, 4.4, 0), green)
	Models.box(shop, Vector3(12.0, 2.2, 0.06), Vector3(0, 1.6, 4.52), Models.glass())
	Models.box(shop, Vector3(12.0, 2.2, 0.06), Vector3(0, 1.6, -4.52), Models.mat(Color(1, 0.95, 0.8), 0, 0.3, 1.2))
	Models.label(shop, "سوبر ماركت • حمامات • مصلى", Vector3(0, 4.4, -4.62), 90, Color.WHITE, Vector3(0, PI, 0), 0.012).shaded = false
	_light(shop.to_global(Vector3(0, 3.6, -6.0)), 2.2, Color(1.0, 0.92, 0.75))
	# برج الإعلان والأسعار (مضوي)
	var tw := Node3D.new()
	_place(tw, s_a + 60.0, Road.edge_right() + 9.0)
	Models.box(tw, Vector3(0.6, 9.0, 0.6), Vector3(0, 4.5, 0), white)
	Models.box(tw, Vector3(3.6, 4.6, 0.5), Vector3(0, 9.6, 0), Models.mat(Color(0.05, 0.5, 0.25), 0.2, 0.4, 0.6))
	var l1 := Models.label(tw, name, Vector3(0, 11.0, 0.27), 90, Color.WHITE, Vector3.ZERO, 0.012)
	l1.shaded = false
	var l2 := Models.label(tw, "ديزل 400\nبنزين 650", Vector3(0, 9.1, 0.27), 80, Color(1, 0.9, 0.3), Vector3.ZERO, 0.012)
	l2.shaded = false
	# عامل المحطة واقف على الجزرة + زباين وسيارات واكفة قدام المحل
	f.attendant = _person("attendant", mid - 4.0, dc + 5.0, -PI / 2, "idle")
	f.attendant.p.root.position.y += 0.22
	_person("driver", mid + 22.0, dc + 15.5, PI / 2, "idle")
	for i in 3:
		var c := Models.car(["sedan", "taxi", "pickup"][i], [Color(0.75, 0.75, 0.78), Color.WHITE, Color(0.85, 0.85, 0.82)][i])
		_place(c.root, mid + 40.0 + i * 7.0, dc + 15.5, 0.0)
	for ss in [mid - 60.0, mid + 90.0]:
		_lamp(ss, dr - 6.0)
	_lamp(mid + 100.0, dc + 10.0)
	_lamp(mid - 40.0, dc + 12.0)
	# قناني غاز، كومبريسر هوا، صناديق كهرباء وبراميل يم المحل
	for i in 10:
		_prop("propane_tank", mid + 12.0 + (i % 5) * 0.45, dc + 17.0 + (i / 5) * 0.45, randf() * TAU, 1.6)
	_prop("old_military_compressor", mid + 8.0, dc + 16.5, PI / 2, 1.2)
	for k in 3:
		_prop("canisters", mid + 36.0 + k * 1.2, dc + 26.5, k * 0.7)
	_prop("pallets", mid + 38.0, dc + 28.0, 0.4)
	_prop("utility_box_01", mid + 13.0, dc + 26.0, PI, 1.5)
	_prop("utility_box_01", mid + 14.2, dc + 26.0, PI, 1.5)
	for i in 4:
		_prop("barrel_03", mid - 40.0 + i * 0.75, dc + 22.0, randf() * TAU, 1.0)
	# لوحات قبل المخرج
	wb.sign(s_a - 900.0, Road.edge_right() + 4.0, [["محطة وقود", 120], ["1 كم", 110]], Color(0.05, 0.38, 0.6), 4.6, 2.6)
	wb.sign(s_a - 400.0, Road.edge_right() + 4.0, [["محطة وقود", 120], ["500 م", 110]], Color(0.05, 0.38, 0.6), 4.6, 2.6)
	wb.sign(s_a + 40.0, Road.edge_right() + 4.0, [["⬈ مخرج", 130], ["وقود • تصليح • خدمات", 80]], Color(0.05, 0.38, 0.6), 4.6, 2.6)
	_end()
	items.append(f)
	return f


# ================================================================== بياعين على جانب الطريق
## بسطة يمين الطريق بمخرج قصير (توكف عليها وتشتري جكاير وحب ونساتل ورقي)، وبسطات على الجهة الثانية للزينة
func vendor_stop(id: String, s_a: float, goods := "all") -> Dictionary:
	_begin()
	var r := road.add_ramp(id, "vendor", s_a, s_a + 460.0, 10.0, 100.0, 120.0, true, false)
	r.wide = 14.0
	var mid := s_a + 220.0
	var dr := road.ramp_d(r, mid)
	r.car_stop = [mid + 20.0, mid + 34.0]
	wb.add_pad(s_a + 60.0, s_a + 400.0, Road.edge_right() + 1.0, dr + 22.0)
	var f := {"type": "vendor", "id": id, "ramp": r, "bay": [mid - 16.0, mid + 16.0], "name": "بسطة على الطريق"}
	_paved(mid - 60.0, mid + 60.0, dr + 4.3, dr + 12.0, Color(0.42, 0.38, 0.32), 0.03, false)
	_stall_row(mid, dr + 8.0, 1.0, goods)
	wb.sign(s_a - 500.0, Road.edge_right() + 4.0, [["بسطة • جاي • رقي", 100], ["500 م", 110]], Color(0.35, 0.3, 0.1), 4.6, 2.4)
	_end()
	items.append(f)
	return f


## صف بسطات: رقي، كشك جاي وجكاير، ميز حب ونساتل، مع البياعين والكلوبات
func _stall_row(mid: float, d: float, side: float, goods := "all") -> void:
	var yaw := PI if side > 0.0 else 0.0
	var melons := _prop("melon_stall", mid - 9.0, d + side * 0.6, yaw, 1.0)
	_kiosk_lit(mid + 1.0, d + side * 0.8, yaw, "جاي • جكاير")
	# ميز الحب والنساتل: أكياس جوت ملونة وصواني
	var tb := Node3D.new()
	_place(tb, mid + 10.0, d)
	tb.rotation.y += yaw
	Models.box(tb, Vector3(2.6, 0.08, 1.1), Vector3(0, 0.85, 0), Models.mat(Color(0.5, 0.34, 0.2), 0, 0.8))
	for x in [-1.2, 1.2]:
		for z in [-0.5, 0.5]:
			Models.box(tb, Vector3(0.07, 0.85, 0.07), Vector3(x, 0.42, z), Models.mat(Color(0.35, 0.24, 0.14)))
	var sack_cols := [Color(0.85, 0.75, 0.5), Color(0.25, 0.2, 0.15), Color(0.75, 0.55, 0.25), Color(0.9, 0.85, 0.75), Color(0.55, 0.35, 0.2)]
	for k in 5:
		Models.cyl(tb, 0.22, 0.3, Vector3(-1.0 + k * 0.5, 1.04, 0.0), Models.mat(Color(0.7, 0.6, 0.42), 0, 0.95), Vector3.ZERO, 10)
		Models.sphere(tb, 0.2, Vector3(-1.0 + k * 0.5, 1.2, 0.0), Models.mat(sack_cols[k], 0, 0.9), 8)
	# مظلة قماش
	Models.box(tb, Vector3(3.2, 0.05, 2.0), Vector3(0, 2.3, 0), Models.mat(Color(0.8, 0.15, 0.1), 0, 0.9))
	for x in [-1.5, 1.5]:
		Models.box(tb, Vector3(0.05, 2.3, 0.05), Vector3(x, 1.15, -0.9), Models.mat(Color(0.3, 0.3, 0.3), 0.6, 0.5))
	var lb := Models.label(tb, "حب • نساتل • كرزات", Vector3(0, 2.0, -1.0), 60, Color(1, 0.95, 0.6), Vector3(0, PI, 0), 0.008)
	lb.shaded = false
	lb.outline_size = 8
	# كلوبات معلقة على حبل (تضوي بالليل)
	for k in 7:
		Models.sphere(tb, 0.09, Vector3(-1.5 + k * 0.5, 2.22, -0.95), Models.mat(Color(1, 0.85, 0.5), 0, 0.2, 4.5), 6)
	_light(tb.to_global(Vector3(0, 2.0, -1.6)), 1.8, Color(1.0, 0.8, 0.5))
	if melons:
		_light(melons.to_global(Vector3(0, 2.2, 1.6)), 1.4, Color(1.0, 0.85, 0.6))
	# البياعين واقفين قدام البسطات
	_person("vendor", mid - 9.0, d - side * 1.6, yaw, "idle")
	_person("tea_seller", mid + 1.0, d - side * 1.4, yaw, "idle")
	_person("driver", mid + 10.0, d - side * 1.5, yaw, "idle")
	# صندوق ثلج (ماي بارد)
	var ice := Node3D.new()
	_place(ice, mid + 4.5, d)
	Models.box(ice, Vector3(0.9, 0.6, 0.6), Vector3(0, 0.3, 0), Models.mat(Color(0.2, 0.45, 0.85), 0, 0.5))
	Models.box(ice, Vector3(0.92, 0.08, 0.62), Vector3(0, 0.62, 0), Models.mat(Color(0.95, 0.95, 0.95), 0, 0.5))


## بسطات للزينة على الجهة الثانية من الطريق (ما توكف عليها، بس تشوفها وانت ماشي)
func far_side_stalls(list: Array) -> void:
	_begin()
	for ss in list:
		var d := -(Road.edge_right() + Road.SHOULDER + 9.0)
		wb.add_pad(ss - 40.0, ss + 40.0, d - 10.0, d + 6.0)
		_paved(ss - 30.0, ss + 30.0, d - 4.0, d + 4.0, Color(0.42, 0.38, 0.32), 0.03, false)
		_stall_row(ss, d, -1.0)
		# سيارة واكفة يم البسطة
		var c := Models.car(["pickup", "sedan", "kia_cargo"][int(ss) % 3], Color(0.85, 0.85, 0.82))
		_place(c.root, ss + 22.0, d + 2.5, PI)
	_end()


## الحياة بالبر: قطيع غنم ويه الراعي، جمال بالبادية، عربانة حمار بالقرى، وتناكي ماي وستلايتات
func countryside(biome: String, spots: Array) -> void:
	_begin()
	var rng := RandomNumberGenerator.new()
	rng.seed = int(spots.size() * 77 + biome.length())
	for k in spots.size():
		var ss: float = spots[k]
		var side := 1.0 if k % 2 == 0 else -1.0
		var d0 := side * (Road.edge_right() + rng.randf_range(38.0, 70.0))
		if biome in ["desert"] or (biome == "south" and k % 3 == 1):
			for i in 4:
				_prop("camel", ss + rng.randf_range(-14.0, 14.0), d0 + rng.randf_range(-8.0, 8.0), rng.randf() * TAU, 1.0)
		else:
			for i in 9:
				_prop("sheep", ss + rng.randf_range(-12.0, 12.0), d0 + rng.randf_range(-7.0, 7.0), rng.randf() * TAU, rng.randf_range(0.9, 1.05))
		_person("shepherd", ss + 6.0, d0 - side * 8.0, (PI / 2) * -side, "idle")
		if biome in ["south", "center"] and k % 2 == 1:
			_prop("donkey_cart", ss - 30.0, side * (Road.edge_right() + Road.SHOULDER + 6.0), 0.0 if side > 0 else PI, 1.0)
		# بيت ريفي بتانكي ماي وستلايت
		var hd := side * (Road.edge_right() + rng.randf_range(80.0, 110.0))
		var h := Node3D.new()
		_place(h, ss + 40.0, hd, rng.randf_range(-0.2, 0.2))
		Models.box(h, Vector3(9.0, 3.4, 8.0), Vector3(0, 1.7, 0), Models.mat(Color(0.82, 0.74, 0.6), 0, 0.9))
		Models.box(h, Vector3(9.3, 0.4, 8.3), Vector3(0, 3.55, 0), Models.mat(Color(0.7, 0.62, 0.5), 0, 0.9))
		var tk := Models.prop("roof_tank")
		if tk:
			tk.position = Vector3(2.5, 3.75, 1.5)
			h.add_child(tk)
		var sd := Models.prop("sat_dish")
		if sd:
			sd.position = Vector3(-2.8, 3.75, -2.0)
			sd.rotation.y = PI * 0.8
			h.add_child(sd)
	_end()


## كشك (تصميمك) بضوء: لمبة فلورسنت قدامه + ضوء حقيقي بالليل حتى ينشاف من الطريق
func _kiosk_lit(s: float, d: float, yaw: float, sign_txt := "") -> Node3D:
	var k := _prop("tea_kiosk", s, d, yaw, 1.0)
	if k == null:
		return null
	Models.box(k, Vector3(2.0, 0.06, 0.06), Vector3(0, 2.12, 1.32), Models.mat(Color(0.9, 1.0, 0.95), 0, 0.2, 5.0))
	if sign_txt != "":
		var lb := Models.label(k, sign_txt, Vector3(0, 2.45, 1.32), 70, Color(1, 0.9, 0.4), Vector3.ZERO, 0.008)
		lb.shaded = false
		lb.outline_size = 10
	_light(k.to_global(Vector3(0, 2.0, 2.2)), 1.8, Color(0.95, 1.0, 0.92))
	return k


## ضوء حقيقي بالليل (يدخل بمجموعة الأضواء القريبة من الكاميرا)
func _light(pos: Vector3, energy := 2.2, col := Color(1.0, 0.82, 0.55)) -> void:
	lamp_posts.append({"pos": pos, "e": energy, "col": col})


# ================================================================== الاستراحة والمطعم
func rest_stop(id: String, s_a: float) -> Dictionary:
	_begin()
	var r := _ramp(id, "rest", s_a, s_a + 760.0, 46.0, 140.0, 280.0)
	var mid := s_a + 310.0
	var dr := road.ramp_d(r, mid)
	var f := {"type": "rest", "id": id, "ramp": r, "bay": [mid - 18.0, mid + 18.0], "name": "استراحة ومطعم الطريق"}
	# الكراج على جنب: التريلة تطلع من مسار المخرج وتصف ويه التريلات الواكفة (مو بالطريق الضيق)
	var off := 12.0
	var dc := dr + off
	r.pocket = {"a": mid - 85.0, "b": mid - 25.0, "c": mid + 22.0, "e": mid + 80.0, "off": off}
	# سيارات الناس تصف بموقف السيارات قدام المطعم
	r.car_pocket = {"a": mid - 100.0, "b": mid - 58.0, "c": mid + 42.0, "e": mid + 100.0, "off": 27.0}
	r.car_stop = [mid - 30.0, mid + 30.0]
	r.wide = 50.0
	_paved(mid - 150.0, mid + 150.0, dr - 10.0, dr + 34.0, Color(0.2, 0.2, 0.21))
	# مقرنص قدام المطعم
	_paved(mid - 30.0, mid + 30.0, dr + 34.0, dr + 46.0, Color(0.62, 0.55, 0.45), 0.08, false)
	# مواقف التريلات: خطوط طولية بين الصفوف ومربع مكانك
	for x in [-4.2, 0.0, 4.2, 8.6]:
		_stripe(mid, dc + x, 200.0, 0.15, Color(1, 1, 1))
	for x in [-2.1, 2.1]:
		_stripe(f.bay[0], dc + x, 0.3, 3.8, Color(1, 0.85, 0.1))
		_stripe(f.bay[1], dc + x, 0.3, 3.8, Color(1, 0.85, 0.1))
	for k in 3:
		_stripe(mid - 105.0 + k * 6.0, dr + 2.1, 2.4, 0.35, Color(1, 1, 1), 0.5)
	# تريلات واكفة: صف كامل جنب مكانك، ووحدة قبل ووحدة بعد بنفس الصف
	var parked := [[mid - 8.0, dc + 6.5], [mid + 32.0, dc + 6.5], [mid - 48.0, dc + 6.5], [mid - 130.0, dc + 2.1], [mid + 112.0, dc + 2.1], [mid + 112.0, dc - 2.1]]
	var cols := [Color(0.1, 0.25, 0.6), Color(0.85, 0.85, 0.85), Color(0.15, 0.4, 0.2), Color(0.6, 0.1, 0.1), Color(0.9, 0.75, 0.2), Color(0.3, 0.3, 0.32)]
	for i in parked.size():
		var t := Models.tractor(cols[i], [0, 12, 1, 15, 2, 0][i])
		var tr := Models.trailer(["box", "flatbed", "tanker", "box", "flatbed", "tanker"][i], "cement")
		var n := Node3D.new()
		n.add_child(t.root)
		tr.root.position = Vector3(0, 0, -0.3)
		n.add_child(tr.root)
		_place(n, parked[i][0], parked[i][1], 0.0)
	# سيارات الزبائن واقفة بالساحة (تصاميمك)
	var lot := ["explorer", "muscle", "buggy", "pickup", "suv", "stuta", "classic"]
	for i in lot.size():
		var c := Models.car(lot[i], Color.WHITE)
		_place(c.root, mid - 27.0 + i * 8.5, dr + 40.0, PI * 0.5 if i % 2 == 0 else -PI * 0.5)
	# المطعم: بناية بأقواس ولوحة نيون
	var rest := Node3D.new()
	_place(rest, mid, dr + 52.0, PI)
	var wall := Models.mat(Color(0.86, 0.78, 0.62), 0, 0.85)
	Models.box(rest, Vector3(30.0, 5.5, 12.0), Vector3(0, 2.75, 0), wall)
	Models.box(rest, Vector3(30.4, 0.6, 12.4), Vector3(0, 5.8, 0), Models.mat(Color(0.55, 0.32, 0.18), 0, 0.8))
	# مبردات (سبلت) على حيطان المطعم مثل كل مطاعم الطريق بالعراق
	for k in [[Vector3(10.0, 1.6, 6.15), 0.0], [Vector3(-9.0, 1.6, 6.15), 0.0], [Vector3(15.15, 2.2, 0.0), PI / 2]]:
		var ac := Models.prop("ac_unit_group" if k[1] == 0.0 else "ac_unit_on_wall")
		if ac:
			ac.position = k[0]
			ac.rotation.y = k[1]
			rest.add_child(ac)
	for i in 7:
		var x := -12.0 + i * 4.0
		Models.box(rest, Vector3(2.4, 3.0, 0.06), Vector3(x, 2.0, -6.02), Models.glass())
		Models.cyl(rest, 1.2, 0.08, Vector3(x, 3.5, -6.03), Models.mat(Color(0.55, 0.32, 0.18)), Vector3(PI / 2, 0, 0), 12)
	var neon := Models.label(rest, "مطعم واستراحة أبو علي", Vector3(0, 6.8, -6.3), 200, Color(1.0, 0.4, 0.2), Vector3(0, PI, 0), 0.012)
	neon.shaded = false
	neon.outline_size = 24
	neon.outline_modulate = Color(0.6, 0.05, 0.02)
	f.neon = neon
	# إضاءة قوية للمطعم حتى تجذب السايق من بعيد: كشافات على الواجهة وشريط نيون على السطح
	for x in [-12.0, -4.0, 4.0, 12.0]:
		Models.box(rest, Vector3(0.6, 0.3, 0.4), Vector3(x, 5.2, -6.4), Models.mat(Color(1, 0.95, 0.8), 0, 0.2, 4.0))
	Models.box(rest, Vector3(30.6, 0.12, 0.12), Vector3(0, 6.15, -6.25), Models.mat(Color(1.0, 0.45, 0.15), 0, 0.2, 5.0))
	Models.box(rest, Vector3(30.6, 0.12, 0.12), Vector3(0, 0.25, -6.25), Models.mat(Color(0.2, 0.9, 0.4), 0, 0.2, 3.0))
	for x in [-9.0, 0.0, 9.0]:
		_light(rest.to_global(Vector3(x, 4.8, -9.0)), 4.0, Color(1.0, 0.8, 0.55))
	# لوحة عمودية مضوية على الطريق
	var tw := Node3D.new()
	_place(tw, s_a + 70.0, Road.edge_right() + 10.0)
	Models.box(tw, Vector3(0.6, 11.0, 0.6), Vector3(0, 5.5, 0), Models.mat(Color(0.3, 0.3, 0.32), 0.6, 0.4))
	Models.box(tw, Vector3(5.0, 3.4, 0.5), Vector3(0, 11.6, 0), Models.mat(Color(0.55, 0.12, 0.05), 0.2, 0.5, 0.9))
	var tl := Models.label(tw, "مطعم أبو علي\nكباب • تكة • جاي", Vector3(0, 11.6, 0.28), 100, Color(1, 0.92, 0.5), Vector3.ZERO, 0.012)
	tl.shaded = false
	_light(tw.to_global(Vector3(0, 10.0, 2.0)), 3.0, Color(1.0, 0.6, 0.3))
	# مصلى بقبة صغيرة
	var mos := Node3D.new()
	_place(mos, mid + 48.0, dr + 50.0)
	Models.box(mos, Vector3(8.0, 4.0, 8.0), Vector3(0, 2.0, 0), Models.mat(Color(0.92, 0.9, 0.86), 0, 0.8))
	Models.sphere(mos, 2.6, Vector3(0, 4.0, 0), Models.mat(Color(0.2, 0.55, 0.6), 0.4, 0.4), 14)
	Models.cyl(mos, 0.5, 9.0, Vector3(3.2, 4.5, 3.2), Models.mat(Color(0.92, 0.9, 0.86), 0, 0.8), Vector3.ZERO, 10)
	# جايخانة: سماور وتخوت وسواقين قاعدين
	_prop("melon_stall", mid - 36.0, dr + 38.5, PI, 1.0)
	var chai := Node3D.new()
	_place(chai, mid - 22.0, dr + 40.0)
	Models.box(chai, Vector3(6.0, 0.08, 4.0), Vector3(0, 3.0, 0), Models.mat(Color(0.75, 0.2, 0.15), 0, 0.8))
	for x in [-2.8, 2.8]:
		for z in [-1.8, 1.8]:
			Models.box(chai, Vector3(0.1, 3.0, 0.1), Vector3(x, 1.5, z), Models.mat(Color(0.35, 0.25, 0.15)))
	Models.cyl(chai, 0.3, 0.8, Vector3(0, 1.4, 0), Models.chrome(), Vector3.ZERO, 12)
	Models.box(chai, Vector3(1.6, 0.9, 0.8), Vector3(0, 0.45, 0), Models.mat(Color(0.4, 0.28, 0.16)))
	# كشك الجاي (تصميمك) وبياع الجاي، وكلوب معلق يضوي
	_kiosk_lit(mid - 46.0, dr + 38.5, PI, "جاي مهيّل")
	_person("tea_seller", mid - 46.0, dr + 36.6, PI, "idle")
	for x in [-2.4, 0.0, 2.4]:
		Models.sphere(chai, 0.12, Vector3(x, 2.85, 0), Models.mat(Color(1, 0.85, 0.5), 0, 0.2, 4.0), 8)
	_light(chai.to_global(Vector3(0, 2.6, 0)), 2.0, Color(1.0, 0.75, 0.4))
	for i in 4:
		var bench := Models.box(root, Vector3(2.4, 0.45, 0.9), Vector3.ZERO, Models.mat(Color(0.5, 0.35, 0.2)))
		_place(bench, mid - 30.0 + i * 5.0, dr + 37.0, 0.0, 0.22)
		_person("driver", mid - 30.0 + i * 5.0, dr + 37.3, PI, "sit")
	_person("driver", mid - 22.0, dr + 40.0, 0.0, "work")
	_person("driver", mid + 10.0, dr + 30.0, -PI / 2, "walk")
	for s in [mid - 100.0, mid - 50.0, mid, mid + 50.0, mid + 100.0]:
		_lamp(s, dr + 8.0)
	for s in [mid - 40.0, mid + 40.0]:
		_tree(s, dr + 44.0)
	for i in 8:
		_prop("planter_box_02", mid - 21.0 + i * 6.0, dr + 34.6, 0.0, 1.5)
	wb.sign(s_a - 1500.0, Road.edge_right() + 4.0, [["استراحة ومطعم", 110], ["2 كم", 110]], Color(0.4, 0.22, 0.1), 5.0, 2.6)
	wb.sign(s_a - 700.0, Road.edge_right() + 4.0, [["استراحة ومطعم", 110], ["1 كم", 110]], Color(0.4, 0.22, 0.1), 5.0, 2.6)
	wb.sign(s_a + 40.0, Road.edge_right() + 4.0, [["⬈ مخرج", 130], ["مطعم • جاي • مصلى", 80]], Color(0.4, 0.22, 0.1), 5.0, 2.6)
	_end()
	items.append(f)
	return f


# ================================================================== السيطرة
func checkpoint(s_cp: float) -> Dictionary:
	_begin()
	# مثل سيطرات IBRA DRIVE: بناية السيطرة، صبات، أكياس رمل، وجنود واكفين
	var er := Road.edge_right() + Road.SHOULDER
	_prop_h("bld_checkpoint", s_cp + 18.0, er + 9.0, -PI / 2)
	for i in 4:
		_prop_h("st_twall", s_cp - 40.0 + i * 3.0, er + 4.5, PI / 2)
		_prop_h("st_twall", s_cp + 40.0 + i * 3.0, er + 4.5, PI / 2)
	_prop_h("st_sandbags", s_cp - 12.0, er + 3.2, PI / 2)
	_prop_h("st_sandbags", s_cp - 12.0, -(Road.MEDIAN + 1.2), PI / 2)
	_prop_h("st_generator", s_cp + 30.0, er + 12.0, 0.3)
	for k in 3:
		_prop_h("soldier_iq_%d" % (k + 1), s_cp - 6.0 + k * 9.0, er + (2.0 if k != 1 else 6.5), -PI / 2 + (0.4 if k == 2 else 0.0))
	var f := {"type": "checkpoint", "s": s_cp, "arm": null, "arm_open": 0.0, "state": "idle", "t": 0.0,
		"cleared": false, "officer": null, "cars": []}
	var tw := Models.mat(Color(0.66, 0.65, 0.6), 0.0, 0.85)
	var stripe_m := Models.mat(Color(0.9, 0.85, 0.1), 0.0, 0.7)
	# صبات (T-wall) تسد المسار الأيسر تدريجياً وتفصل الممرات
	var lane0 := Road.lane_center(0)
	for i in 30:
		var s := s_cp - 200.0 + i * 7.0
		var d := lerpf(Road.MEDIAN + 0.4, lane0 + 0.9, clampf(i / 8.0, 0.0, 1.0))
		var b := Node3D.new()
		Models.box(b, Vector3(0.5, 3.4, 1.4), Vector3(0, 1.7, 0), tw)
		Models.box(b, Vector3(1.6, 0.4, 1.4), Vector3(0, 0.2, 0), tw)
		Models.box(b, Vector3(0.52, 0.3, 1.42), Vector3(0, 2.4, 0), stripe_m)
		_place(b, s, d, 0.0, 0.0)
	# حواجز كونكريتية (نيو جيرسي، Poly Haven) على الكتف قبل السيطرة
	# حاجز إبراهيم (2.5 م، مخطط أصفر وأسود) وإذا ما موجود حاجز Poly Haven
	var jb := "jersey_barrier" if Models.prop("jersey_barrier") else "concrete_road_barrier"
	var step := 2.5 if jb == "jersey_barrier" else 1.6
	for i in int(38.0 / step):
		_prop(jb, s_cp - 60.0 + i * step, Road.edge_right() + 0.9, PI / 2, 1.0)
	for i in int(19.0 / step):
		_prop(jb, s_cp + 20.0 + i * step, Road.MEDIAN + Road.LANE_W * 2.0, PI / 2, 1.0)
	# براميل وأقماع
	for i in 14:
		var s := s_cp - 320.0 + i * 9.0
		var cone := Models.cyl(root, 0.22, 0.75, Vector3.ZERO, Models.mat(Color(1, 0.4, 0.05), 0, 0.6), Vector3.ZERO, 10, 0.03)
		_place(cone, s, lerpf(Road.MEDIAN + 0.5, lane0 + 1.2, i / 13.0), 0.0, 0.37)
	# براميل زرقة على الكتف
	for i in 6:
		_prop("barrel_03", s_cp - 140.0 + i * 22.0, Road.edge_right() + 1.6, randf() * TAU, 1.0)
	_prop("utility_box_01", s_cp + 4.0, Road.edge_right() + 3.2, -PI / 2, 1.5)
	# جزيرة بين ممر السيارات وممر التريلات + الكشك
	var isl_d := Road.MEDIAN + Road.LANE_W * 2.0
	var isl := Models.box(root, Vector3(1.2, 0.25, 34.0), Vector3.ZERO, Models.mat(Color(0.8, 0.78, 0.7), 0, 0.8))
	_place(isl, s_cp, isl_d, 0.0, 0.12)
	f.island = [s_cp - 17.0, s_cp + 17.0, isl_d]
	var booth := Node3D.new()
	_place(booth, s_cp - 2.0, Road.edge_right() + 5.0)
	var olive := Models.mat(Color(0.42, 0.44, 0.32), 0, 0.8)
	Models.box(booth, Vector3(3.2, 2.8, 3.2), Vector3(0, 1.4, 0), Models.mat(Color(0.85, 0.83, 0.76), 0, 0.8))
	Models.box(booth, Vector3(3.0, 1.0, 0.05), Vector3(0, 1.8, -1.62), Models.glass())
	Models.box(booth, Vector3(0.05, 1.0, 2.4), Vector3(-1.62, 1.8, 0), Models.glass())
	# مظلة كبيرة فوق الممرات
	var can := Node3D.new()
	_place(can, s_cp, Road.MEDIAN + Road.LANE_W * 1.8)
	Models.box(can, Vector3(Road.LANE_W * 2.6, 0.6, 9.0), Vector3(0, 6.3, 0), Models.mat(Color(0.9, 0.9, 0.88), 0.2, 0.5))
	roofs.append([can.position, Vector2(Road.LANE_W * 1.3, 4.5), can.position.y + 5.95, can.rotation.y])
	Models.box(can, Vector3(Road.LANE_W * 2.62, 0.25, 9.02), Vector3(0, 6.05, 0), Models.mat(Color(0.05, 0.25, 0.55), 0.2, 0.5))
	var sl := Models.label(can, "سيطرة الطريق الدولي – أهلاً بكم", Vector3(0, 6.3, 4.52), 110, Color.WHITE, Vector3.ZERO, 0.012)
	sl.shaded = false
	for x in [-Road.LANE_W * 1.25, Road.LANE_W * 0.2, Road.LANE_W * 1.25]:
		Models.box(can, Vector3(0.5, 6.0, 0.5), Vector3(x, 3.0, 0), olive)
	for z in [-3.0, 0.0, 3.0]:
		Models.box(can, Vector3(Road.LANE_W * 2.4, 0.05, 0.6), Vector3(0, 5.98, z), Models.mat(Color(1, 1, 0.95), 0, 0.3, 2.0))
	# علم العراق
	var flag := Node3D.new()
	_place(flag, s_cp + 6.0, Road.edge_right() + 7.0)
	Models.cyl(flag, 0.06, 8.0, Vector3(0, 4.0, 0), Models.chrome(), Vector3.ZERO, 8)
	var cols := [Color(0.8, 0.05, 0.05), Color(0.97, 0.97, 0.97), Color(0.05, 0.05, 0.05)]
	for i in 3:
		Models.box(flag, Vector3(0.02, 0.4, 1.8), Vector3(0, 7.6 - i * 0.4, 0.95), Models.mat(cols[i], 0, 0.8))
	var tk := Models.label(flag, "الله أكبر", Vector3(0.02, 7.2, 0.95), 40, Color(0.0, 0.48, 0.24), Vector3(0, PI / 2, 0), 0.008)
	tk.shaded = false
	# ذراع الحاجز لممر التريلات
	var arm_pivot := Node3D.new()
	arm_pivot.set_meta("dyn", true)
	_place(arm_pivot, s_cp, Road.edge_right() + 0.6)
	Models.box(arm_pivot, Vector3(0.4, 1.1, 0.4), Vector3(0, 0.55, 0), Models.mat(Color(0.9, 0.9, 0.9)))
	var arm := Node3D.new()
	arm.position = Vector3(0, 1.0, 0)
	arm_pivot.add_child(arm)
	for i in 6:
		Models.box(arm, Vector3(0.6, 0.12, 0.12), Vector3(-0.3 - i * 0.6, 0, 0), Models.mat(Color(0.9, 0.1, 0.1) if i % 2 == 0 else Color.WHITE, 0, 0.5))
	f.arm = arm
	# خط التوقف والمطبات
	_stripe(s_cp - 6.0, Road.lane_center(2), 0.5, Road.LANE_W, Color.WHITE)
	_stripe(s_cp - 6.0, Road.lane_center(1), 0.5, Road.LANE_W, Color.WHITE)
	for k in 3:
		for ln in [1, 2]:
			var bump := Models.box(root, Vector3(Road.LANE_W - 0.2, 0.08, 0.6), Vector3.ZERO, Models.mat(Color(0.95, 0.8, 0.1), 0, 0.7))
			_place(bump, s_cp - 90.0 + k * 6.0, Road.lane_center(ln), 0.0, 0.05)
	f.bumps = [s_cp - 90.0, s_cp - 78.0]
	# الشرطة: واحد يأشّر للتريلات، واحد بممر السيارات، واحد يم الكشك
	f.officer = _person("police", s_cp - 4.0, Road.edge_right() + 1.6, -PI / 2, "stop_sign")
	_person("police", s_cp + 2.0, isl_d - 0.3, PI / 2, "wave_go")
	_person("police", s_cp - 3.0, Road.edge_right() + 3.8, PI, "idle")
	# سيارات شرطة بأضواء تومض
	for i in 2:
		var pc := Models.car("police", Color(0.95, 0.95, 0.95))
		pc.root.set_meta("dyn", true)
		_place(pc.root, s_cp + 12.0 + i * 8.0, Road.edge_right() + 6.0 + i * 0.4, 0.15)
		police_cars.append(pc)
	for s in [s_cp - 40.0, s_cp + 40.0]:
		_lamp(s, Road.edge_right() + 3.0)
	wb.sign(s_cp - 800.0, Road.edge_right() + 4.0, [["سيطرة", 140], ["خفف السرعة", 100]], Color(0.65, 0.08, 0.05), 4.4, 2.6)
	wb.sign(s_cp - 350.0, Road.edge_right() + 4.0, [["سيطرة بعد 300 م", 100], ["التريلات ← اليمين", 90]], Color(0.65, 0.08, 0.05), 5.0, 2.6)
	_end()
	items.append(f)
	return f


# ================================================================== مخزن الاستلام / التسليم
func depot(id: String, s_a: float, name: String, start := false) -> Dictionary:
	_begin()
	var gap := 48.0
	var r: Dictionary
	if start:
		r = _ramp(id, "depot_out", s_a, s_a + 420.0, gap, 360.0, 0.0, true, true)
	else:
		r = _ramp(id, "depot_in", s_a, s_a + 460.0, gap, 220.0, 0.0, false)
	var yard_s: float = (s_a - 60.0) if start else (s_a + 460.0)
	var dr := road.ramp_d(r, s_a if start else s_a + 459.0)
	var f := {"type": "depot", "id": id, "ramp": r, "name": name, "start": start, "yard_s": yard_s, "dr": dr,
		"docks": [], "forklift": null}
	var y0 := yard_s - 90.0
	var y1 := yard_s + 110.0
	_paved(y0, y1, dr - 12.0, dr + 46.0, Color(0.24, 0.24, 0.25))
	_prop("bobcat", y0 + 20.0, dr + 30.0, 0.8)
	for k in 6:
		_prop("pallets", y1 - 20.0 - (k % 3) * 2.4, dr + 40.0 + int(k / 3) * 2.4, 0.0)
	for k in 4:
		_prop("canisters", y0 + 34.0 + k * 1.1, dr + 42.0, k * 0.9)
	if name.find("ميناء") >= 0:
		# الميناء: صفوف حاويات مكدسة جنب الساحة
		var stacks := ["cont40x2", "cont40x4", "cont20x3", "cont40x2"]
		for blk in [[y0 - 75.0, y0 - 12.0], [y1 + 12.0, y1 + 80.0]]:
			_paved(blk[0], blk[1], dr - 12.0, dr + 46.0, Color(0.3, 0.3, 0.31), 0.04, false)
			var k := 0
			var ss: float = blk[0] + 8.0
			while ss < blk[1] - 6.0:
				for dd in [dr - 2.0, dr + 12.0, dr + 26.0, dr + 40.0]:
					_prop(stacks[k % stacks.size()], ss, dd, PI / 2, 1.0)
					k += 1
				ss += 14.0
		# رصيف الميناء والماي وسفينة حاويات راسية
		var qd: float = dr + 70.0
		wb.add_pad(y0 - 220.0, y1 + 220.0, qd - 10.0, qd + 260.0)
		_paved(y0 - 90.0, y1 + 90.0, dr + 46.0, qd, Color(0.5, 0.5, 0.48), 0.05, false)
		var water := Node3D.new()
		_place(water, yard_s + 10.0, qd + 120.0, 0.0, 0.08)
		var wm := Models.mat(Color(0.06, 0.2, 0.26), 0.0, 0.08)
		Models.box(water, Vector3(240.0, 0.05, 520.0), Vector3.ZERO, wm)
		var ship := Models.prop("container_ship")
		if ship:
			var sab := Models._aabb(ship, Transform3D.IDENTITY)
			var sl := maxf(sab.size.x, sab.size.z)
			ship.scale = Vector3.ONE * (150.0 / maxf(sl, 0.01))
			_place(ship, yard_s + 10.0, qd + 32.0, 0.0 if sab.size.z >= sab.size.x else PI / 2, -2.0)
	# المخزن: بناية طويلة بأبواب تحميل مرقمة فوق كل باب لمبة (حمرة مشغول / خضرة جاهز)
	var wh := Node3D.new()
	_place(wh, yard_s + 10.0, dr + 40.0, -PI / 2)
	var wall := Models.mat(Color(0.78, 0.78, 0.76), 0.2, 0.6)
	Models.box(wh, Vector3(120.0, 10.0, 18.0), Vector3(0, 5.0, 9.0), wall)
	Models.box(wh, Vector3(120.4, 0.6, 18.4), Vector3(0, 10.2, 9.0), Models.mat(Color(0.12, 0.3, 0.55), 0.3, 0.5))
	# رصيف التحميل بارتفاع المقطورة
	Models.box(wh, Vector3(120.0, 1.25, 3.0), Vector3(0, 0.62, -1.5), Models.mat(Color(0.6, 0.6, 0.58), 0, 0.85))
	var nl := Models.label(wh, name, Vector3(0, 8.4, -0.05), 260, Color(0.1, 0.2, 0.45), Vector3(0, PI, 0), 0.014)
	nl.shaded = true
	for i in 6:
		var x := -40.0 + i * 16.0
		var door := Models.box(wh, Vector3(4.0, 4.4, 0.08), Vector3(x, 3.4, -0.02), Models.mat(Color(0.55, 0.57, 0.6), 0.6, 0.4))
		door.name = "door_%d" % i
		var lamp := Models.sphere(wh, 0.22, Vector3(x, 6.1, -0.2), Models.mat(Color(1, 0.1, 0.1), 0, 0.3, 2.0), 8)
		lamp.set_meta("dyn", true)
		var num := Models.label(wh, str(i + 1), Vector3(x, 7.0, -0.1), 160, Color.WHITE, Vector3(0, PI, 0), 0.012)
		num.shaded = false
		# مصدّات مطاط
		for sx in [-1.6, 1.6]:
			Models.box(wh, Vector3(0.3, 0.5, 0.25), Vector3(x + sx, 1.1, -3.1), Models.mat(Color(0.05, 0.05, 0.05)))
		# خطوط إرشاد على الأرض للركن
		var dock_s: float = yard_s + 10.0 + x
		f.docks.append({"s": dock_s, "lamp": lamp, "door": door, "n": i + 1})
		_stripe(dock_s - 1.8, dr + 23.0, 0.15, 30.0, Color(1, 0.85, 0.1), PI / 2)
		_stripe(dock_s + 1.8, dr + 23.0, 0.15, 30.0, Color(1, 0.85, 0.1), PI / 2)
	# بوابة بحارس وحاجز
	var gate_s: float = (s_a - 10.0) if start else (s_a + 440.0)
	var g := Node3D.new()
	_place(g, gate_s, dr)
	Models.box(g, Vector3(0.5, 5.5, 0.5), Vector3(-3.4, 2.75, 0), Models.mat(Color(0.12, 0.3, 0.55)))
	Models.box(g, Vector3(0.5, 5.5, 0.5), Vector3(3.4, 2.75, 0), Models.mat(Color(0.12, 0.3, 0.55)))
	Models.box(g, Vector3(7.4, 1.0, 0.5), Vector3(0, 5.5, 0), Models.mat(Color(0.12, 0.3, 0.55)))
	var gl := Models.label(g, name, Vector3(0, 5.5, 0.27 if not start else -0.27), 70, Color.WHITE, Vector3(0, 0 if not start else PI, 0), 0.012)
	gl.shaded = false
	var gb := Node3D.new()
	gb.position = Vector3(5.6, 0, 0)
	g.add_child(gb)
	Models.box(gb, Vector3(2.2, 2.6, 2.2), Vector3(0, 1.3, 0), Models.mat(Color(0.85, 0.84, 0.8)))
	Models.box(gb, Vector3(2.0, 0.9, 0.05), Vector3(0, 1.7, -1.12), Models.glass())
	f.guard = _person("guard", gate_s + 2.0, dr + 4.2, -PI / 2, "idle")
	# سياج
	var fence := Models.mat(Color(0.5, 0.52, 0.55), 0.6, 0.5)
	for side in [dr - 13.0, dr + 47.0]:
		var fb := Models.box(root, Vector3(0.08, 2.2, y1 - y0), Vector3.ZERO, fence)
		_place(fb, (y0 + y1) * 0.5, side, 0.0, 1.1)
	# رافعة شوكية (فورك لفت)
	var fk := Node3D.new()
	fk.set_meta("dyn", true)
	var yel := Models.mat(Color(1, 0.72, 0.05), 0.3, 0.5)
	Models.box(fk, Vector3(1.2, 1.1, 2.2), Vector3(0, 0.8, 0), yel)
	Models.box(fk, Vector3(1.0, 1.0, 0.8), Vector3(0, 1.8, 0.4), Models.glass())
	Models.box(fk, Vector3(1.1, 0.08, 1.4), Vector3(0, 2.3, 0.3), Models.mat(Color(0.1, 0.1, 0.1)))
	var mast := Node3D.new()
	mast.position = Vector3(0, 0, -1.2)
	fk.add_child(mast)
	Models.box(mast, Vector3(0.9, 2.6, 0.12), Vector3(0, 1.3, 0), Models.mat(Color(0.15, 0.15, 0.15), 0.6, 0.4))
	var forks := Node3D.new()
	mast.add_child(forks)
	for sx in [-0.3, 0.3]:
		Models.box(forks, Vector3(0.12, 0.06, 1.1), Vector3(sx, 0.2, -0.6), Models.mat(Color(0.2, 0.2, 0.2), 0.7, 0.4))
	var palt := Models.box(forks, Vector3(1.1, 1.0, 1.1), Vector3(0, 0.75, -0.6), Models.mat(Color(0.65, 0.5, 0.32)))
	palt.visible = false
	_place(fk, yard_s, dr + 30.0, PI / 2, 0.05)
	f.forklift = {"node": fk, "forks": forks, "pallet": palt, "home": fk.position, "t": 0.0, "active": false}
	# مقطورات واقفة وعمال
	for i in 2:
		var tr := Models.trailer(["box", "reefer"][i])
		_place(tr.root, yard_s + 70.0 + i * 16.0, dr + 37.0, -PI / 2)
	for i in 8:
		_prop("barrel_03", yard_s - 70.0 + (i % 4) * 0.75, dr + 40.0 + (i / 4) * 0.75, randf() * TAU, 1.0)
	_prop("utility_box_01", yard_s - 80.0, dr + 44.5, PI, 1.5)
	_prop("old_military_compressor", yard_s - 60.0, dr + 41.0, 0.0, 1.2)
	_person("worker", yard_s - 20.0, dr + 34.0, 0.0, "work")
	_person("worker", yard_s + 25.0, dr + 35.0, PI, "idle")
	for s in [y0 + 20.0, yard_s, y1 - 20.0]:
		_lamp(s, dr - 8.0)
		_lamp(s, dr + 30.0)
	if not start:
		wb.sign(s_a - 1200.0, Road.edge_right() + 4.0, [[city, 140], ["مخازن " + city + " ← 1 كم", 90]], Color(0.05, 0.38, 0.2), 5.0, 2.6)
		wb.sign(s_a + 40.0, Road.edge_right() + 4.0, [["⬈ مخرج المخازن", 110], [city + " – منطقة صناعية", 80]], Color(0.05, 0.38, 0.2), 5.4, 2.6)
	_end()
	items.append(f)
	return f


# ================================================================== مناظر جنب الطريق (تصاميم حقيقية)
## محطة وقود مهجورة بالبادية، شغل طرق بحفارة، مخازن قديمة قرب المدينة
func scenery(biome: String, s_fuel_old: float, s_works: Array, s_city: float) -> void:
	_begin()
	if biome in ["desert", "center", "south"]:
		_prop("abandoned_fuel_station", s_fuel_old, Road.edge_right() + 48.0, -PI / 2, 1.0)
		wb.add_pad(s_fuel_old - 30.0, s_fuel_old + 30.0, Road.edge_right() + 25.0, Road.edge_right() + 75.0)
	for sw in s_works:
		# شغل طريق: حفارة وراء الكتف، أقماع وبراميل
		_prop("excavator", sw, Road.edge_right() + 14.0, PI * 0.35, 1.0)
		_prop("mini_excavator", sw + 22.0, Road.edge_right() + 11.0, -0.6, 1.0)
		for i in 8:
			var cone := Node3D.new()
			Models.cyl(cone, 0.16, 0.7, Vector3(0, 0.35, 0), Models.mat(Color(1, 0.4, 0.05), 0, 0.6), Vector3.ZERO, 8, 0.02)
			Models.box(cone, Vector3(0.4, 0.04, 0.4), Vector3(0, 0.02, 0), Models.mat(Color(0.1, 0.1, 0.1)))
			_place(cone, sw - 28.0 + i * 8.0, Road.edge_right() + Road.SHOULDER - 0.6, 0.0, 0.0)
		_prop("barrel_03", sw + 12.0, Road.edge_right() + 9.0, 0.0, 1.0)
		for i in 3:
			_prop("sawhorse", sw - 10.0 + i * 9.0, Road.edge_right() + Road.SHOULDER + 1.6, 0.0, 1.0)
		wb.sign(sw - 220.0, Road.edge_right() + 4.0, [["⚠ أعمال طرق", 120], ["خفف السرعة", 90]], Color(0.85, 0.45, 0.05), 4.6, 2.2)
	_prop("abandoned_warehouse", s_city, Road.edge_right() + 95.0, -PI / 2, 1.0)
	# محطة تصفية ماء قرب المدينة
	_prop("water_plant", s_city - 950.0, -(Road.edge_right() + 140.0), PI / 2, 1.0)
	wb.add_pad(s_city - 1050.0, s_city - 850.0, -(Road.edge_right() + 80.0), -(Road.edge_right() + 200.0))
	# جملونات بالمنطقة الصناعية قرب المدن
	for k in 4:
		var hs: float = [700.0, 1100.0, s_city + 200.0, s_city - 500.0][k]
		var hd: float = (Road.edge_right() + 70.0 + k * 12.0) * (-1.0 if k % 2 == 0 else 1.0)
		_prop("hangar", hs, hd, PI / 2 if hd < 0.0 else -PI / 2, 1.0)
	# محطة وقود قديمة ثانية بالطريق الطويل
	if biome in ["desert", "south", "north"]:
		_prop("abandoned_fuel_station", s_fuel_old + 5600.0, -(Road.edge_right() + 52.0), PI / 2, 1.0)
	# بالمدينة: عمارات سكنية ولوحات إعلانات
	for k in 5:
		_prop("apartment", 500.0 + k * 210.0, (Road.edge_right() + 110.0 + (k % 2) * 40.0) * (1.0 if k % 3 != 1 else -1.0), -PI / 2 if k % 3 != 1 else PI / 2, 1.0)
	# لوحات إعلانات عراقية (شركات اتصالات ومولات حسب المدينة)
	var ads := ["ad_asiacell", "ad_zain", "ad_ibra", "ad_korek", "ad_watani", "ad_tea", "ad_garage"]
	match city:
		"بغداد", "الحلة", "الكوت":
			ads.append_array(["ad_iraqmall", "ad_baghdadmall", "ad_mansourmall"])
		"أربيل", "السليمانية", "الموصل":
			ads.append("ad_familymall")
		"البصرة", "الناصرية", "العمارة":
			ads.append("ad_basrats")
	ads.shuffle()
	var bpos := [1300.0, 2600.0, 5000.0, 7900.0, 10600.0, s_city - 300.0]
	for k in bpos.size():
		var side := 1.0 if k % 3 != 2 else -1.0
		var bb := _prop("billboard", bpos[k], side * (Road.edge_right() + 28.0), -PI / 2 * side, 1.0)
		if bb:
			_ad(bb, ads[k % ads.size()])
	if biome in ["desert", "south"]:
		# بقايا قاطرة محروكة بالبادية
		_prop("burnt_cab", s_fuel_old + 2300.0, -(Road.edge_right() + 45.0), 0.8, 1.0)
	# سيارة قديمة متروكة جنب الطريق
	var wr := _prop("wreck_e30", s_fuel_old - 1700.0, Road.edge_right() + 22.0, 2.2, 1.0)
	if wr:
		var wab := Models._aabb(wr, Transform3D.IDENTITY)
		wr.scale = Vector3.ONE * (4.3 / maxf(maxf(wab.size.x, wab.size.z), 0.01))
	_end()


## إعلان على اللوحة (صورة جاهزة) — يتحط على وجه اللوحة باتجاه الطريق
func _ad(bb: Node3D, ad: String) -> void:
	var ab := Models._aabb(bb, Transform3D.IDENTITY)
	var tex: Texture2D = load("res://truck/murals/%s.jpg" % ad) if ResourceLoader.exists("res://truck/murals/%s.jpg" % ad) else null
	if tex == null:
		return
	var q := MeshInstance3D.new()
	var qm := QuadMesh.new()
	var w := maxf(ab.size.x, ab.size.z) * 0.92
	qm.size = Vector2(w, w * 0.36)
	q.mesh = qm
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.emission_enabled = true
	m.emission_texture = tex
	m.emission_energy_multiplier = 0.25
	q.material_override = m
	q.set_meta("ad", true)
	bb.add_child(q)
	q.position = Vector3(ab.position.x + ab.size.x * 0.5, ab.position.y + ab.size.y - w * 0.36 * 0.5 - 0.35, ab.position.z + ab.size.z * 0.5)
	if ab.size.x >= ab.size.z:
		q.position.z = ab.position.z + ab.size.z + 0.03
	else:
		q.rotation.y = PI / 2
		q.position.x = ab.position.x + ab.size.x + 0.03


# ================================================================== تحديث الحركة
func update(dt: float, night: float) -> void:
	for e in people:
		e.t += dt
		var p: Dictionary = e.p
		if e.state == "walk" and not p.get("static", false):
			# يمشي رايح جاي
			var k := sin(e.t * 0.25)
			p.root.position = e.home + p.root.basis.z * k * 6.0
			p.root.rotation.y += 0.0
		Models.animate_person(p, e.state, e.t)
	var t := Time.get_ticks_msec() / 1000.0
	for pc in police_cars:
		if pc.siren.size() == 2:
			var on := fmod(t * 2.4, 1.0) < 0.5
			(pc.siren[0] as MeshInstance3D).material_override = Models.mat(Color(1, 0.1, 0.1), 0, 0.3, 4.0 if on else 0.0)
			(pc.siren[1] as MeshInstance3D).material_override = Models.mat(Color(0.1, 0.3, 1), 0, 0.3, 0.0 if on else 4.0)
	for l in lamp_posts:
		if not l.has("head"):
			continue
		(l.head as MeshInstance3D).material_override = Models.mat(Color(1.0, 0.85, 0.6), 0, 0.3, 4.0 * night)
	for f in items:
		if f.type == "checkpoint" and f.arm:
			(f.arm as Node3D).rotation.z = lerpf((f.arm as Node3D).rotation.z, -f.arm_open * 1.45, clampf(dt * 3.0, 0.0, 1.0))
		if f.type == "rest" and f.has("neon"):
			(f.neon as Label3D).modulate = Color(1.0, 0.4, 0.2) * (1.0 + night * 1.5)
		if f.type == "depot" and f.forklift and f.forklift.active:
			var fk: Dictionary = f.forklift
			fk.t += dt
			var n: Node3D = fk.node
			var ph := fmod(fk.t, 6.0)
			# يروح للمقطورة ويرجع بالبضاعة
			var off := sin(ph / 6.0 * TAU) * 7.0
			n.position = fk.home + n.basis.z * -off
			(fk.forks as Node3D).position.y = 0.6 if ph > 1.5 and ph < 4.5 else 0.0
			(fk.pallet as Node3D).visible = ph > 1.5 and ph < 4.5
