class_name RivalAI
extends RefCounted
## السائق المنافس: نفس فيزياء تريلة اللاعب بالضبط (بدون غش بالسرعة)
## يتجاوز السيارات، يختار المسار الأسرع، يدافع عن مكانه، يستعمل البوري، ويغلط أحياناً مثل البشر

const PERSONAS := {
	"aggressive": {"name": "السائق العدواني", "top": 116.0, "block": 0.75, "mistake": 0.04, "gap": 22.0, "horn": 0.6},
	"calm": {"name": "السائق الهادئ", "top": 104.0, "block": 0.1, "mistake": 0.02, "gap": 40.0, "horn": 0.1},
	"pro": {"name": "السائق المحترف", "top": 114.0, "block": 0.45, "mistake": 0.005, "gap": 28.0, "horn": 0.25},
	"reckless": {"name": "السائق المتهور", "top": 122.0, "block": 0.35, "mistake": 0.09, "gap": 14.0, "horn": 0.9},
	"defensive": {"name": "السائق الدفاعي", "top": 110.0, "block": 0.95, "mistake": 0.02, "gap": 30.0, "horn": 0.3},
	"king": {"name": "ملك الطرق السريعة", "top": 120.0, "block": 0.6, "mistake": 0.008, "gap": 24.0, "horn": 0.5},
}

var sim: TruckSim
var persona: Dictionary
var think_t := 0.0
var mistake_t := 0.0
var block_cd := 0.0
var cp_wait := 0.0
var cp_done := false
var honk := false
# المنافس مثلك: يحتاج بانزين وراحة وأكل
var bays: Dictionary = {}
var shop_bays: Dictionary = {}   # ورشة التصليح جنب كل محطة
var fatigue := 0.2
var stop_t := 0.0
var service := ""
var status := ""
var rng := RandomNumberGenerator.new()


func _init(s: TruckSim, persona_id: String) -> void:
	sim = s
	persona = PERSONAS.get(persona_id, PERSONAS.pro)
	sim.top_kmh = persona.top
	rng.seed = hash(persona_id)


func _plan_stop() -> void:
	if not sim.ramp.is_empty() or sim.ramp_armed != "":
		return
	var need := ""
	if sim.fuel < 0.26:
		need = "fuel"
	elif fatigue > 0.62:
		need = "rest"
	if need == "":
		return
	for r in sim.road.ramps:
		if r.kind != need:
			continue
		var to: float = r.s_start + 40.0 - sim.s
		if to > 80.0 and to < 650.0:
			if sim.lane < Road.LANES - 1:
				sim.request_lane(1)
			else:
				sim.ramp_armed = r.id
			return


## داخل المخرج: يوكف بالمحطة، يعبّي أو يستريح، ويرجع للطريق
func _ramp_drive(dt: float) -> bool:
	if sim.ramp.is_empty() or not bays.has(sim.ramp.id):
		return false
	var bay: Array = bays[sim.ramp.id]
	# بعد البانزين: إذا التريلة تعبانة (أو فحص دوري) يدخل الورشة مثلك
	if service == "repair" and shop_bays.has(sim.ramp.id):
		bay = shop_bays[sim.ramp.id]
	var mid: float = (bay[0] + bay[1]) * 0.5
	var to_bay: float = mid - sim.s
	if service == "done" or to_bay < -15.0:
		sim.in_gas = 0.8
		sim.in_brake = 0.0
		return true
	if to_bay > 0.0:
		var vd := sqrt(maxf(to_bay, 0.0) * 2.0 * 1.3)
		sim.in_gas = 0.5 if sim.v < minf(vd, 12.0) - 0.5 else 0.0
		sim.in_brake = clampf((sim.v - vd) / 4.0, 0.0, 1.0)
	else:
		sim.in_gas = 0.0
		sim.in_brake = 1.0
	if absf(sim.v) < 0.3 and absf(to_bay) < 14.0:
		stop_t += dt
		if service == "":
			service = sim.ramp.kind
		var need_t: float = {"fuel": 9.0, "repair": 12.0}.get(service, 14.0)
		if stop_t > need_t:
			stop_t = 0.0
			if service == "fuel":
				sim.fuel = 1.0
				if shop_bays.has(sim.ramp.id) and (sim.health < 0.92 or rng.randf() < 0.35):
					service = "repair"
					status = "المنافس دخل ورشة التصليح"
					return true
			elif service == "repair":
				sim.health = 1.0
			else:
				fatigue = 0.0
				sim.boost = 1.0
			service = "done"
			status = "المنافس طلع من المحطة ورجع للطريق!"
	return true


func update(dt: float, player: TruckSim, traffic: Traffic, checkpoint_s: float, trucks: Array) -> void:
	honk = false
	think_t -= dt
	fatigue = minf(fatigue + dt / 700.0, 1.0)
	sim.fatigue = fatigue
	if sim.ramp.is_empty() and service == "done":
		service = ""
	_plan_stop()
	if _ramp_drive(dt):
		return
	# بدون بانزين يوكف بمكانه
	if sim.fuel <= 0.0:
		sim.in_gas = 0.0
		sim.in_brake = 0.3
		if status == "" and sim.v < 0.5 and stop_t == 0.0:
			status = "المنافس خلص بانزينه ووكف!"
			stop_t = 1.0
		return
	block_cd = maxf(block_cd - dt, 0.0)
	mistake_t = maxf(mistake_t - dt, 0.0)
	# السرعة المطلوبة: أقل بالمنعطفات حسب الانحناء القادم (نفس حد الانزلاق مال اللاعب)
	var v_des: float = persona.top / 3.6
	var look := sim.s + 40.0
	while look < sim.s + 260.0:
		var k := absf(sim.road.curvature(look))
		if k > 0.0001:
			v_des = minf(v_des, sqrt(3.0 * sim.grip / k))
		look += 20.0
	# السيطرة: يوكف ويستنى
	if checkpoint_s > 0.0 and not cp_done:
		var dcp := checkpoint_s - 7.0 - (sim.s + TruckSim.WHEELBASE + 1.5)
		if dcp < 120.0 and dcp > -5.0:
			v_des = minf(v_des, maxf(sqrt(maxf(dcp, 0.0) * 2.0 * 1.2), 0.0))
			if sim.lane != Road.LANES - 1 and think_t <= 0.0:
				sim.request_lane(1)
			if sim.v < 0.5 and dcp < 6.0:
				cp_wait += dt
				if cp_wait > 4.5:
					cp_done = true
		elif dcp <= -5.0:
			cp_done = true
	# اللي قدامه
	var lead := _leader(sim.lane, traffic, player, trucks)
	var gap: float = lead[0]
	var lv: float = lead[1]
	var safe: float = persona.gap + sim.v * 0.9
	var gas := 1.0
	var brake := 0.0
	if sim.v > v_des:
		gas = 0.0
		brake = clampf((sim.v - v_des) / 6.0, 0.0, 1.0)
	elif sim.v > v_des - 2.0:
		gas = 0.35
	if gap < safe:
		var closing := sim.v - lv
		if closing > 0.0:
			gas = 0.0
			brake = maxf(brake, clampf(closing / 5.0 + (safe - gap) / safe * 0.6, 0.0, 1.0))
	# غلطة بشرية: تأخير بالفرامل أو رفع رجله لحظة
	if mistake_t <= 0.0 and rng.randf() < persona.mistake * (1.0 + maxf(fatigue - 0.6, 0.0) * 6.0) * dt:
		mistake_t = rng.randf_range(0.6, 1.6)
	if mistake_t > 0.0:
		gas *= 0.3
		brake *= 0.4
	sim.in_gas = gas
	sim.in_brake = brake
	sim.in_boost = gas > 0.9 and gap > 120.0 and sim.boost > 0.5 and rng.randf() < 0.5
	if think_t > 0.0:
		return
	think_t = rng.randf_range(0.35, 0.8)
	if checkpoint_s > 0.0 and absf(checkpoint_s - sim.s) < 260.0:
		return
	if not sim.ramp.is_empty() or sim.ramp_armed != "":
		return
	# تجاوز: إذا اللي قدامه أبطأ ينتقل لمسار فاضي
	if gap < safe + 30.0 and lv < v_des - 2.5:
		for dir in [-1, 1]:
			var nl: int = sim.lane + dir
			if nl >= 0 and nl < Road.LANES and _free(nl, traffic, player, trucks):
				var g2: float = _leader(nl, traffic, player, trucks)[0]
				if g2 > gap + 25.0:
					sim.request_lane(dir)
					if rng.randf() < persona.horn:
						honk = true
					return
	# الدفاع: اللاعب جاي يتجاوز من مسار جنبه → يسدّ عليه
	var rel := player.s - sim.s
	if block_cd <= 0.0 and rel < -22.0 and rel > -55.0 and player.lane != sim.lane and absi(player.lane - sim.lane) == 1:
		if rng.randf() < persona.block and _free(player.lane, traffic, player, trucks, true):
			sim.request_lane(player.lane - sim.lane)
			block_cd = rng.randf_range(4.0, 8.0)
			honk = rng.randf() < persona.horn
			return
	# يرجع للمسار الأيمن/الوسط إذا فاضي
	if sim.lane == 0 and _free(1, traffic, player, trucks) and rng.randf() < 0.3:
		sim.request_lane(1)


func _leader(lane: int, traffic: Traffic, player: TruckSim, trucks: Array) -> Array:
	var front := sim.rect_s_max()
	var best := 9999.0
	var bv := 0.0
	var dl := Road.lane_center(lane)
	for c in traffic.cars:
		if c.dir < 0 or absf(c.d - dl) > 2.4:
			continue
		var g: float = c.s - c.len * 0.5 - front
		if g > -2.0 and g < best:
			best = g
			bv = c.v
	for t in trucks:
		if t == sim:
			continue
		var ts: TruckSim = t
		if absf(ts.d - dl) > 2.6:
			continue
		var g2 := ts.rect_s_min() - front
		if g2 > -2.0 and g2 < best:
			best = g2
			bv = ts.v
	return [best, bv]


func _free(lane: int, traffic: Traffic, player: TruckSim, trucks: Array, ignore_player := false) -> bool:
	var dl := Road.lane_center(lane)
	for c in traffic.cars:
		if c.dir < 0 or absf(c.d - dl) > 2.2:
			continue
		if c.s > sim.rect_s_min() - 10.0 and c.s < sim.rect_s_max() + 12.0:
			return false
	for t in trucks:
		if t == sim or (ignore_player and t == player):
			continue
		var ts: TruckSim = t
		if absf(ts.d - dl) < 2.6 and ts.rect_s_max() > sim.rect_s_min() - 6.0 and ts.rect_s_min() < sim.rect_s_max() + 6.0:
			return false
	return true
