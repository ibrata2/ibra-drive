class_name Road
extends RefCounted
## الطريق الدولي بغداد ← الحلة: خط مركزي (Spline) + مسارات (Lane Offsets) + مخارج
## الإحداثيات: s = المسافة على الطريق بالمتر، d = البعد الجانبي عن نص الجزرة الوسطية
## d موجب = جهة اليمين (اتجاه سيرنا، السير باليمين مثل العراق)، d سالب = الاتجاه المعاكس

const STEP := 2.0
const LANE_W := 3.6
const MEDIAN := 1.4          # نص عرض الجزرة الوسطية + المسافة للخط الأصفر
const LANES := 3
const SHOULDER := 2.6
const RAMP_W := 8.4            # كل مخرج بمسارين (حتى ما يسدّ واحد على الثاني)
const RAMP_LANE := 4.2

var length := 0.0
var s0 := -300.0             # الطريق يبدي قبل نقطة البداية
var pts: PackedVector3Array = []
var heads: PackedFloat32Array = []
var kappa: PackedFloat32Array = []
var ramps: Array = []        # [{id, kind, s_start, s_end, gap, taper_in, taper_out, rejoin}]
var flats: Array = []        # [s_a, s_b] مناطق مستوية للمنشآت


static func lane_center(i: int) -> float:
	return MEDIAN + LANE_W * (i + 0.5)


static func edge_right() -> float:
	return MEDIAN + LANE_W * LANES


func build(total: float, seed_v: int, features: Array) -> void:
	length = total
	flats.clear()
	for f in features:
		flats.append([f[0] - 120.0, f[1] + 120.0])
	# مقاطع: مستقيم / منعطف (طول، زاوية بالدرجات). المنشآت تكون على مستقيمات
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var segs: Array = []
	var s := s0
	while s < total + 400.0:
		var in_flat := _flat_w(s + 300.0) > 0.0 or _flat_w(s) > 0.0
		var L := rng.randf_range(280.0, 650.0)
		if in_flat:
			segs.append([L, 0.0])
		elif rng.randf() < 0.62:
			var ang := rng.randf_range(10.0, 34.0) * (1.0 if rng.randf() < 0.5 else -1.0)
			if rng.randf() < 0.18:
				ang *= 1.9
			segs.append([rng.randf_range(260.0, 520.0), ang])
		else:
			segs.append([L, 0.0])
		s += segs[-1][0]
	# تكامل الانحناء
	var n := int((total + 400.0 - s0) / STEP) + 2
	pts.resize(n)
	heads.resize(n)
	kappa.resize(n)
	var p := Vector3.ZERO
	var th := 0.0
	var si := 0
	var seg_start := s0
	var hn := FastNoiseLite.new()
	hn.seed = seed_v + 7
	hn.frequency = 0.0011
	for i in n:
		var ss := s0 + i * STEP
		while si < segs.size() - 1 and ss > seg_start + segs[si][0]:
			seg_start += segs[si][0]
			si += 1
		var seg: Array = segs[si]
		var k := 0.0
		if seg[1] != 0.0:
			var u := clampf((ss - seg_start) / seg[0], 0.0, 1.0)
			# انحناء ناعم (sin²) يبدي من صفر ويرجع صفر: بدون تغيير مفاجئ بالمقود
			k = deg_to_rad(seg[1]) / seg[0] * 2.0 * pow(sin(u * PI), 2.0)
		kappa[i] = k
		heads[i] = th
		var flat := _flat_w(ss)
		p.y = lerpf(hn.get_noise_1d(ss) * 9.0, _flat_h(ss, hn), flat)
		pts[i] = p
		th += k * STEP
		p += Vector3(-sin(th), 0, -cos(th)) * STEP
	# تنعيم الارتفاع حتى الصعود والنزول ناعم
	for pass_i in 3:
		var ys := PackedFloat32Array()
		ys.resize(n)
		for i in n:
			var a := pts[maxi(i - 6, 0)].y
			var b := pts[mini(i + 6, n - 1)].y
			ys[i] = (a + b + pts[i].y * 2.0) * 0.25
		for i in n:
			pts[i].y = ys[i]


func _flat_w(ss: float) -> float:
	var w := 0.0
	for f in flats:
		if ss > f[0] - 200.0 and ss < f[1] + 200.0:
			var a := smoothstep(f[0] - 200.0, f[0], ss)
			var b := 1.0 - smoothstep(f[1], f[1] + 200.0, ss)
			w = maxf(w, minf(a, b))
	return w


func _flat_h(ss: float, hn: FastNoiseLite) -> float:
	for f in flats:
		if ss > f[0] - 200.0 and ss < f[1] + 200.0:
			return hn.get_noise_1d((f[0] + f[1]) * 0.5) * 9.0
	return hn.get_noise_1d(ss) * 9.0


# ------------------------------------------------------------------ أخذ العينات
func _idx(s: float) -> Vector2:
	var f := clampf((s - s0) / STEP, 0.0, pts.size() - 1.001)
	var i := int(f)
	return Vector2(i, f - i)


func center(s: float) -> Vector3:
	var t := _idx(s)
	return pts[int(t.x)].lerp(pts[int(t.x) + 1], t.y)


func heading(s: float) -> float:
	var t := _idx(s)
	return lerpf(heads[int(t.x)], heads[int(t.x) + 1], t.y)


func curvature(s: float) -> float:
	var t := _idx(s)
	return lerpf(kappa[int(t.x)], kappa[int(t.x) + 1], t.y)


func slope(s: float) -> float:
	return (center(s + 4.0).y - center(s - 4.0).y) / 8.0


static func fwd_of(th: float) -> Vector3:
	return Vector3(-sin(th), 0, -cos(th))


static func right_of(th: float) -> Vector3:
	return Vector3(cos(th), 0, -sin(th))


func forward(s: float) -> Vector3:
	return fwd_of(heading(s))


func right(s: float) -> Vector3:
	return right_of(heading(s))


func point(s: float, d: float) -> Vector3:
	var th := heading(s)
	var c := center(s)
	# على المنعطف المسافة الحقيقية جهة الداخل أقصر شوية (تصحيح بسيط)
	return c + right_of(th) * d


func height_at(s: float, d: float) -> float:
	var y := center(s).y
	var ad := absf(d)
	var edge := edge_right() + SHOULDER
	if ad > edge:
		# الأرض تنزل شوية بعد الكتف (ساقية) وترجع
		var k := ad - edge
		var pt := point(s, d)
		y += -0.55 * smoothstep(0.0, 3.0, k) * (1.0 - smoothstep(6.0, 14.0, k)) + terrain_noise(pt) * smoothstep(10.0, 60.0, k)
		# تلال وجبال بعيدة (الشمال وكردستان)
		if far_hills > 0.0:
			y += far_hills * (0.5 + 0.5 * _hill_noise(pt)) * smoothstep(70.0, 420.0, k)
	# المخارج مرتفعة شوية عن الأرض
	for r in ramps:
		if s > r.s_start and s < r.s_end:
			var dr := ramp_d(r, s)
			if d > dr - RAMP_W * 0.5 - 1.2 and d < dr + RAMP_W * 0.5 + 1.2 + float(r.get("wide", 0.0)):
				return center(s).y
	return y


static var _tn: FastNoiseLite


static var far_hills := 0.0
static var _hn: FastNoiseLite


static func _hill_noise(p: Vector3) -> float:
	if _hn == null:
		_hn = FastNoiseLite.new()
		_hn.seed = 5
		_hn.frequency = 0.0028
		_hn.fractal_octaves = 4
	return _hn.get_noise_2d(p.x, p.z)


static func terrain_noise(p: Vector3) -> float:
	if _tn == null:
		_tn = FastNoiseLite.new()
		_tn.seed = 77
		_tn.frequency = 0.012
		_tn.fractal_octaves = 3
	return _tn.get_noise_2d(p.x, p.z) * 2.2


# ------------------------------------------------------------------ تحويل العالم ← (s, d)
func project(pos: Vector3, s_guess: float) -> Vector2:
	var best_s := s_guess
	var best := INF
	var s := s_guess - 60.0
	while s <= s_guess + 60.0:
		var c := center(s)
		var dd := Vector2(pos.x - c.x, pos.z - c.z).length_squared()
		if dd < best:
			best = dd
			best_s = s
		s += STEP
	# تحسين بخطوة أصغر
	for it in 6:
		var f := forward(best_s)
		var c2 := center(best_s)
		best_s += (pos - c2).dot(f)
	var d := (pos - center(best_s)).dot(right(best_s))
	return Vector2(best_s, d)


# ------------------------------------------------------------------ المخارج (مسار ينفصل عن الطريق ويرجع)
func add_ramp(id: String, kind: String, s_start: float, s_end: float, gap: float, taper_in := 140.0, taper_out := 140.0, rejoin := true, from_side := false) -> Dictionary:
	var r := {"id": id, "kind": kind, "s_start": s_start, "s_end": s_end, "gap": gap,
		"taper_in": taper_in, "taper_out": taper_out, "rejoin": rejoin, "from_side": from_side}
	ramps.append(r)
	return r


## نص مسار المخرج: يبدي ملاصق للمسار الأيمن (مسار تباطؤ) وبعدين ينفصل بانسيابية
func ramp_d(r: Dictionary, s: float) -> float:
	var base := edge_right() + RAMP_W * 0.5 + 0.4
	var g := 0.0
	if not r.rejoin and s > r.s_end:
		s = r.s_end
	if r.from_side:
		# مخرج يبدي من الجانب (مثل باب المخزن) وينضم للطريق
		g = r.gap * (1.0 - smoothstep(r.s_start, r.s_start + r.taper_in, s))
	else:
		var a := smoothstep(r.s_start + 60.0, r.s_start + 60.0 + r.taper_in, s)
		var b := 1.0
		if r.rejoin:
			b = 1.0 - smoothstep(r.s_end - 60.0 - r.taper_out, r.s_end - 60.0, s)
		g = r.gap * minf(a, b)
	return base + g


## انحناء إضافي بسبب انفصال المخرج (حتى نحسب الانزلاق بالسرعة العالية)
func ramp_curv(r: Dictionary, s: float) -> float:
	var h := 3.0
	return (ramp_d(r, s + h) - 2.0 * ramp_d(r, s) + ramp_d(r, s - h)) / (h * h)


func ramp_at(s: float, kind := "") -> Dictionary:
	for r in ramps:
		if s >= r.s_start and (s <= r.s_end or not r.rejoin) and (kind == "" or r.kind == kind):
			return r
	return {}


## الجيب الجانبي بالمحطة/الاستراحة: التريلة تطلع من مسار المخرج يمين وتدخل المكان، وبعدين ترجع له
## p = {"a","b","c","e","off"}: يبدي يميل من a، كامل من b لحد c، ويرجع لحد e
static func pocket_w(p: Dictionary, s: float) -> float:
	if p.is_empty():
		return 0.0
	return smoothstep(float(p.a), float(p.b), s) * (1.0 - smoothstep(float(p.c), float(p.e), s))


static func pocket_off(p: Dictionary, s: float) -> float:
	return float(p.get("off", 0.0)) * pocket_w(p, s)
