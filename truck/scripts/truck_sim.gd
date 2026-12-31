class_name TruckSim
extends RefCounted
## نموذج قيادة التريلة (أركيد + فيزياء مبسطة):
## سرعة من محرك/غيارات/مقاومة هواء/ميلان الطريق، وحركة جانبية بين المسارات
## بالاستدارة الآلية التريلة تبقى بين الخطوط وتلف مع الطريق، واللاعب يتحكم بالسرعة وتغيير المسار

const G := 9.81
const GEARS := [9.6, 7.0, 5.1, 3.8, 2.8, 2.05, 1.5, 1.18, 1.0]
const FINAL := 3.4
const WHEEL_R := 0.52
const WHEELBASE := 3.9

var road: Road
var s := 0.0
var d := 0.0
var v := 0.0
var d_vel := 0.0
var psi := 0.0                # زاوية الرأس نسبة للطريق
var lane := 2
var ramp: Dictionary = {}     # المخرج الحالي (فارغ = على الطريق الرئيسي)
var ramp_armed := ""          # اللاعب طلب النزول للمخرج القادم
var ramp_lane := 0            # مسار داخل المخرج: 0 الداخلي، 1 الخارجي
var pref_ramp_lane := 0       # المسار المفضل من يدخل (اللاعب الخارجي، المنافس الداخلي)
var other: TruckSim = null    # التريلة الثانية: إذا أخذت مسار ندخل بالمسار الفاضي
var fatigue := 0.0
var gear := 1
var rpm := 700.0
var shift_t := 0.0
var fuel := 1.0               # 0..1
var health := 1.0
var cargo_hp := 1.0
var boost := 1.0
var slip := 0.0               # مقدار الانزلاق بالمنعطف (للصوت والدخان)
var offroad := 0.0
var steer_vis := 0.0          # زاوية المقود للعرض
var lane_dir := 0             # اتجاه آخر تغيير مسار (للإشارة)
var blink_t := 0.0
var stopped_t := 0.0
var mode := 0                 # TGame.STEER_*
var auto_gear := true
var reverse := false
var scripted := false         # لقطات الركن والربط
var reverse_t := 0.0

# المواصفات
var power_kw := 330.0
var torque_nm := 2300.0
var mass_head := 8200.0
var mass_trailer := 6800.0
var mass_cargo := 18000.0
var brake_k := 0.62
var grip := 1.0
var cargo_high := 0.0         # الحمولات العالية تميل أكثر
var slosh := 0.0              # الصهاريج: تموّج السائل
var slosh_v := 0.0
var fragile := 0.3
var top_kmh := 118.0
var fuel_lph := 34.0          # لتر/ساعة بالحمل المتوسط
var tank_l := 400.0
var shift_time := 0.35        # وقت تبديل الغيار (الكير الأسرع = أقل)
var lc_mult := 1.0            # التايرات الأحسن = تغيير مسار أسرع
var draft := 0.0              # السحب ورا المنافس (يقلل الهوا ويشحن التعزيز)

# إدخال
var in_gas := 0.0
var in_brake := 0.0
var in_ebrake := false
var in_boost := false
var in_steer := 0.0


func mass() -> float:
	return mass_head + mass_trailer + mass_cargo


func kmh() -> float:
	return v * 3.6


func setup_spec(spec: Dictionary) -> void:
	for k in spec:
		set(k, spec[k])


## مدة تغيير المسار 0.55 – 1.2 ثانية حسب الوزن والسرعة
func lane_change_time() -> float:
	var mf := clampf((mass() - 12000.0) / 30000.0, 0.0, 1.0)
	# التعب يبطّئ ردة الفعل
	return clampf(0.55 + mf * 0.45 + v / 34.0 * 0.2, 0.55, 1.2) * (1.0 + maxf(fatigue - 0.7, 0.0) * 1.5) * lc_mult


func request_lane(dir: int) -> bool:
	if scripted:
		return false
	if not ramp.is_empty():
		# داخل المخرج مسارين: يمين/يسار بيناتهم، ويسار من الداخلي قبل الانفصال يرجعك للطريق
		if dir > 0 and ramp_lane == 0:
			ramp_lane = 1
			lane_dir = 1
			blink_t = 1.6
			return true
		if dir < 0 and ramp_lane == 1:
			ramp_lane = 0
			lane_dir = -1
			blink_t = 1.6
			return true
		if dir < 0 and road.ramp_d(ramp, s) - Road.edge_right() - Road.RAMP_W * 0.5 < Road.LANE_W * 1.2 and s < ramp.s_start + 200.0 and not ramp.from_side:
			ramp = {}
			lane = Road.LANES - 1
			lane_dir = -1
			blink_t = 2.0
			return true
		return false
	var nl := clampi(lane + dir, 0, Road.LANES - 1)
	if dir > 0 and lane == Road.LANES - 1:
		# يمين من المسار الأيمن = النزول للمخرج إذا اكو مخرج قريب
		return try_take_exit()
	if nl == lane:
		return false
	lane = nl
	lane_dir = dir
	blink_t = 1.6
	return true


func next_exit(max_ahead := 450.0) -> Dictionary:
	for r in road.ramps:
		if r.from_side:
			continue
		var start: float = r.s_start + 40.0
		if s < start + 120.0 and start - s < max_ahead:
			return r
	return {}


func try_take_exit() -> bool:
	var r := next_exit()
	if r.is_empty():
		return false
	ramp_armed = r.id
	lane = Road.LANES - 1
	lane_dir = 1
	blink_t = 3.0
	return true


func target_d() -> float:
	if not ramp.is_empty():
		# المحطة والاستراحة على جنب: تدخل الجيب الجانبي لوحدها (قيادة آلية)
		return road.ramp_d(ramp, s) + (ramp_lane - 0.5) * Road.RAMP_LANE + Road.pocket_off(ramp.get("pocket", {}), s)
	return Road.lane_center(lane)


func step(dt: float) -> void:
	if scripted:
		return
	var m := mass()
	# ---------------- المخرج: ندخله إذا اللاعب طالبه ووصلنا بدايته
	if ramp.is_empty() and ramp_armed != "":
		for r in road.ramps:
			if r.id == ramp_armed and s >= r.s_start + 8.0 and s < r.s_start + 160.0:
				ramp = r
				ramp_armed = ""
				ramp_lane = pref_ramp_lane
				# كل محطة بيها مكانين: إذا التريلة الثانية بالمكان، ناخذ الثاني
				if other and not other.ramp.is_empty() and other.ramp.get("id", "") == r.id and other.ramp_lane == ramp_lane and absf(other.s - s) < 160.0:
					ramp_lane = 1 - ramp_lane
				break
			if r.id == ramp_armed and s > r.s_start + 160.0:
				ramp_armed = ""
	if not ramp.is_empty() and s > ramp.s_end - 2.0:
		if ramp.rejoin:
			ramp = {}
			lane = Road.LANES - 1
	# ---------------- المحرك والغيارات
	shift_t = maxf(shift_t - dt, 0.0)
	var ratio: float = GEARS[gear - 1] * FINAL
	var wheel_rpm := v / (TAU * WHEEL_R) * 60.0
	rpm = clampf(wheel_rpm * ratio, 650.0, 2500.0)
	if auto_gear and shift_t <= 0.0:
		if rpm > 1950.0 and gear < GEARS.size():
			gear += 1
			shift_t = shift_time
		elif rpm < 1050.0 and gear > 1:
			gear -= 1
			shift_t = shift_time * 0.85
	var gas := in_gas
	if fuel <= 0.0:
		gas = 0.0
	var boosting := in_boost and boost > 0.02 and gas > 0.1
	var tq := torque_nm * _torque_curve(rpm) * (1.35 if boosting else 1.0)
	var f_drive := 0.0
	if shift_t <= 0.0:
		f_drive = gas * tq * ratio / WHEEL_R
		var p_lim := power_kw * 1000.0 * (1.35 if boosting else 1.0) / maxf(v, 2.0)
		f_drive = minf(f_drive, p_lim * gas)
	f_drive = minf(f_drive, m * G * 0.55 * 0.6 * grip)
	if kmh() > top_kmh * (1.12 if boosting else 1.0):
		f_drive = 0.0
	var f_drag := 0.5 * 1.2 * 6.2 * v * v * (1.0 - draft * 0.45)
	var f_roll := 0.0065 * m * G * (1.0 + offroad * 4.0)
	var f_grade := m * G * road.slope(s)
	var f_brake := (in_brake * brake_k + (0.9 if in_ebrake else 0.0)) * m * G
	# فرامل المحرك لما ترفع رجلك عن البنزين
	var f_eng := (1.0 - gas) * (m * 0.18) * clampf(v / 10.0, 0.0, 1.0)
	var a := (f_drive - f_drag - f_roll - f_grade - f_eng) / m
	# الريوس: إذا واكف وضاغط فرامل نص ثانية، التريلة ترجع لورا ببطء
	if v <= 0.05 and in_brake > 0.5 and in_gas < 0.1:
		reverse_t += dt
	elif in_brake < 0.2:
		reverse_t = 0.0
	if reverse_t > 0.5:
		reverse = true
		v = maxf(v - 1.4 * dt, -2.2)
		a = 0.0
	elif v < 0.0:
		# رجوع للأمام: يوكف أول
		v = minf(v + (2.5 + in_gas * 2.0) * dt, 0.0)
		if v >= 0.0:
			reverse = false
		a = 0.0
	else:
		v += a * dt
		if f_brake > 0.0:
			v = maxf(v - f_brake / m * dt, 0.0)
		v = maxf(v, 0.0)
		reverse = false
	if boosting:
		boost = maxf(boost - dt * 0.12, 0.0)
	else:
		boost = minf(boost + dt * (0.03 + draft * 0.12), 1.0)
	fuel = maxf(fuel - fuel_lph * (0.25 + gas * 0.9) * (m / 33000.0) * dt / 3600.0 / tank_l * 18.0, 0.0)
	stopped_t = stopped_t + dt if absf(v) < 0.4 else 0.0
	# ---------------- الحمولة السائلة تتموّج مع الفرامل والتسارع
	if slosh > 0.0:
		slosh_v += (-a * 0.08 - slosh_v * 1.3 - _slosh_pos * 6.0) * dt
		_slosh_pos += slosh_v * dt
	# ---------------- الحركة الجانبية
	var k_road := road.curvature(s)
	var k_extra := 0.0
	if not ramp.is_empty():
		# المخرج اللي ينحرف يمين = انحناء سالب
		k_extra = -road.ramp_curv(ramp, s)
		var pk: Dictionary = ramp.get("pocket", {})
		if not pk.is_empty():
			k_extra -= (Road.pocket_off(pk, s + 3.0) - 2.0 * Road.pocket_off(pk, s) + Road.pocket_off(pk, s - 3.0)) / 9.0
	var a_lat := v * v * (k_road + k_extra)
	var a_max := 3.3 * grip * (1.0 - cargo_high * 0.22) * (1.0 - offroad * 0.4) * (1.0 - absf(_slosh_pos) * 0.5)
	slip = maxf(absf(a_lat) - a_max, 0.0)
	var dtgt := target_d()
	var T := lane_change_time()
	var w := 4.74 / T
	# داخل جيب المحطة/الاستراحة التحكم آلي حتى بالمقود الحر (يدخل المكان ويطلع لوحده)
	var in_pocket := not ramp.is_empty() and Road.pocket_w(ramp.get("pocket", {}), s + 30.0) + Road.pocket_w(ramp.get("pocket", {}), s) > 0.0
	if mode == TGame.STEER_FREE and not in_pocket:
		psi += in_steer * 0.55 * dt * clampf(1.4 - v / 40.0, 0.5, 1.4)
		psi -= k_road * v * dt
		psi = clampf(psi, -0.6, 0.6)
		d_vel = v * sin(psi)
	else:
		var wk := w if (mode == TGame.STEER_AUTO or in_pocket) else w * 0.55
		var acc := wk * wk * (dtgt - d) - 2.0 * wk * d_vel
		if mode == TGame.STEER_ASSIST and not in_pocket:
			acc += in_steer * 9.0
		# بالسرعة العالية بالمنعطف التريلة تطلع لبرّه: الاستدارة آلية بس السرعة مسؤوليتك
		if slip > 0.0:
			acc = acc * clampf(1.0 - slip * 0.6, 0.15, 1.0) + signf(k_road + k_extra) * slip * 2.2
		d_vel += acc * dt
		d_vel = clampf(d_vel, -6.0, 6.0)
		psi = atan2(d_vel, maxf(v, 2.0))
	d += d_vel * dt
	s += v * cos(psi) * dt
	# ---------------- حدود الطريق: الجزرة الوسطية والكتف
	var min_d := Road.MEDIAN + 1.35
	if d < min_d:
		if v > 3.0 and absf(d_vel) > 0.3:
			hit_wall(absf(d_vel) * 0.6 + v * 0.05)
		d = min_d
		d_vel = maxf(d_vel, 0.0)
		psi = maxf(psi, 0.0)
	var edge := Road.edge_right() + Road.SHOULDER
	if ramp.is_empty():
		offroad = clampf((d - edge) / 4.0, 0.0, 1.0)
	else:
		offroad = clampf((absf(d - road.ramp_d(ramp, s) - Road.pocket_off(ramp.get("pocket", {}), s)) - Road.RAMP_W * 0.5 - 0.3) / 3.0, 0.0, 1.0)
	if ramp.is_empty() and d > edge + 30.0:
		d = edge + 30.0
		v *= 0.98
	# المقود يدور مع الطريق ومع تغيير المسار
	var k_total := k_road + k_extra + (d_vel - _last_dvel) / maxf(v * v, 4.0) * 3.0
	_last_dvel = d_vel
	steer_vis = lerpf(steer_vis, clampf(atan(k_total * WHEELBASE) * 16.0 + psi * 8.0, -2.6, 2.6), clampf(dt * 8.0, 0.0, 1.0))
	blink_t = maxf(blink_t - dt, 0.0)
	if blink_t <= 0.0:
		lane_dir = 0


var _last_dvel := 0.0
var _slosh_pos := 0.0


func slosh_amount() -> float:
	return _slosh_pos


func _torque_curve(r: float) -> float:
	# أقصى عزم بين 1000 و1500 دورة
	if r < 1000.0:
		return lerpf(0.55, 1.0, (r - 650.0) / 350.0)
	if r < 1500.0:
		return 1.0
	return lerpf(1.0, 0.72, (r - 1500.0) / 1000.0)


var on_hit: Callable


func hit_wall(sev: float) -> void:
	# التريلة قوية: تتحمل ضربات هواي قبل ما تتضرر الحمولة
	health = maxf(health - sev * 0.0015, 0.0)
	cargo_hp = maxf(cargo_hp - sev * 0.002 * fragile, 0.0)
	v *= clampf(1.0 - sev * 0.01, 0.85, 1.0)
	if on_hit.is_valid():
		on_hit.call(sev, 1)


func impact(dv: float, kind := 0) -> void:
	var sev := absf(dv)
	health = maxf(health - sev * 0.002, 0.0)
	cargo_hp = maxf(cargo_hp - sev * 0.0035 * (0.4 + fragile), 0.0)
	if on_hit.is_valid():
		on_hit.call(sev, kind)


## مستطيل التصادم بإحداثيات الطريق (رأس + مقطورة)
func rect_s_min() -> float:
	return s - 11.5


## طول المقدمة الزايد (القاطرة الأمريكية أطول بمترين)
var nose_extra := 0.0


func rect_s_max() -> float:
	return s + WHEELBASE + 1.7 + nose_extra
