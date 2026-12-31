class_name Traffic
extends RefCounted
## حركة المرور: سيارات تمشي بالمسارات، تتبع اللي قدامها (IDM)، تغيّر مسار وتتجاوز،
## تشغّل الإشارة، تتفاعل ويه البوري، والاتجاه المعاكس على الجهة الثانية من الجزرة

const KINDS := ["sedan", "sedan", "sedan", "taxi", "taxi", "suv", "suv", "pickup", "pickup", "kia_bus", "coaster", "coach", "kia_cargo", "oil_tanker", "lorry", "lorry", "stuta", "ambulance"]
const COLORS := [Color(0.92, 0.92, 0.92), Color(0.12, 0.12, 0.13), Color(0.7, 0.7, 0.72), Color(0.55, 0.08, 0.06), Color(0.15, 0.25, 0.45), Color(0.85, 0.83, 0.78)]

var road: Road
var parent: Node3D
var cars: Array = []          # كل سيارة dict
var rng := RandomNumberGenerator.new()
var count_fwd := 26
var count_back := 18
var checkpoint_s := -1.0
var island: Array = []


func _init(r: Road, p: Node3D) -> void:
	road = r
	parent = p
	rng.seed = 991
	if TGame.is_mobile():
		count_fwd = 16
		count_back = 10


func spawn_all(player_s: float) -> void:
	for i in count_fwd:
		_new_car(1, player_s + rng.randf_range(-250.0, 900.0))
	for i in count_back:
		_new_car(-1, player_s + rng.randf_range(-200.0, 1100.0))


func _new_car(dir: int, s: float) -> Dictionary:
	var kind: String = KINDS[rng.randi() % KINDS.size()]
	var col: Color = COLORS[rng.randi() % COLORS.size()]
	if kind == "taxi":
		col = Color(0.95, 0.95, 0.95)
	if kind == "oil_tanker":
		col = Color(0.85, 0.85, 0.85)
	var m := Models.car(kind, col)
	parent.add_child(m.root)
	var spec: Dictionary = Models.CAR_TYPES[kind]
	var lane := rng.randi_range(0, Road.LANES - 1)
	if spec.v < 0.85:
		lane = rng.randi_range(1, Road.LANES - 1)
	var vd: float = rng.randf_range(78.0, 112.0) / 3.6 * spec.v
	var c := {"m": m, "kind": kind, "dir": dir, "s": s, "lane": lane, "d": Road.lane_center(lane), "v": vd * 0.9,
		"v_des": vd, "len": float(m.get("len", spec.len)), "w": float(m.get("w", spec.w)), "lc_t": rng.randf_range(1.0, 4.0), "blink": 0, "blink_t": 0.0,
		"brake": false, "spin": 0.0, "hold": 0.0}
	_place(c)
	cars.append(c)
	return c


func _place(c: Dictionary) -> void:
	var dd: float = c.d * c.dir
	var p := road.point(c.s, dd)
	p.y = road.center(c.s).y + 0.03
	var root: Node3D = c.m.root
	root.position = p
	var yaw := road.heading(c.s) + (PI if c.dir < 0 else 0.0)
	root.rotation = Vector3(atan(road.slope(c.s)) * c.dir, yaw - c.get("dvis", 0.0) * c.dir + float(c.get("yaw_off", 0.0)), float(c.get("tilt", 0.0)))


## أقرب سيارة قدام بنفس المسار (يشمل التريلات)
func _leader(c: Dictionary, lane: int, trucks: Array) -> Array:
	var best_gap := 9999.0
	var best_v := 0.0
	var front: float = c.s + c.len * 0.5 * c.dir
	for o in cars:
		if o == c or o.dir != c.dir:
			continue
		if absf(o.d - Road.lane_center(lane)) > 2.4:
			continue
		var gap: float = (o.s - c.s) * c.dir - (o.len + c.len) * 0.5
		if gap > -1.0 and gap < best_gap:
			best_gap = gap
			best_v = o.v
	if c.dir > 0:
		for t in trucks:
			var ts: TruckSim = t
			if absf(ts.d - Road.lane_center(lane)) > 2.6:
				continue
			var gap := ts.rect_s_min() - front
			if gap > -1.0 and gap < best_gap:
				best_gap = gap
				best_v = ts.v
	return [best_gap, best_v]


func _lane_free(c: Dictionary, lane: int, trucks: Array) -> bool:
	if lane < 0 or lane >= Road.LANES:
		return false
	var dl := Road.lane_center(lane)
	for o in cars:
		if o == c or o.dir != c.dir:
			continue
		if absf(o.d - dl) < 2.2 and absf(o.s - c.s) < (o.len + c.len) * 0.5 + 14.0:
			return false
	if c.dir > 0:
		for t in trucks:
			var ts: TruckSim = t
			if absf(ts.d - dl) < 2.6 and c.s > ts.rect_s_min() - 18.0 and c.s < ts.rect_s_max() + 14.0:
				return false
	# الجزيرة والصبات قرب السيطرة
	if checkpoint_s > 0.0 and c.dir > 0 and absf(c.s - checkpoint_s) < 200.0 and lane == 0:
		return false
	return true


func honk_from(ts: TruckSim) -> void:
	# البوري: السيارة اللي قدامك بنفس المسار تفسح إذا تكدر
	for c in cars:
		if c.dir < 0:
			continue
		var gap: float = c.s - ts.rect_s_max()
		if gap > -2.0 and gap < 130.0 and absf(c.d - ts.d) < 3.0:
			c.lc_t = minf(c.lc_t, 0.15)
			c.honked = true
			c.honk_t = 4.0


func update(dt: float, player: TruckSim, trucks: Array) -> void:
	for c in cars:
		if not (c.get("rp", {}) as Dictionary).is_empty():
			_ramp_step(c, dt, trucks)
		else:
			_road_step(c, dt, trucks)
		# إعادة تدوير السيارات البعيدة
		var rel: float = (c.s - player.s)
		if rel < -350.0 or rel > 1300.0:
			_recycle(c, player)
		c.spin += c.v * dt / 0.34
		_place(c)
		for w in c.m.wheels:
			(w.get_node("spin") as Node3D).rotation.x = -c.spin
		var t := Time.get_ticks_msec() / 1000.0
		if c.kind == "ambulance" and c.m.siren.size() == 2:
			var on := fmod(t * 3.0, 1.0) < 0.5
			(c.m.siren[0] as MeshInstance3D).material_override = Models.mat(Color(1, 0.1, 0.1), 0, 0.3, 5.0 if on else 0.0)
			(c.m.siren[1] as MeshInstance3D).material_override = Models.mat(Color(0.1, 0.3, 1), 0, 0.3, 0.0 if on else 5.0)
		for i in c.m.brake.size():
			var haz: bool = c.get("broken", false) and fmod(t * 1.4, 1.0) < 0.5
			(c.m.brake[i] as MeshInstance3D).material_override = Models.mat(Color(0.9, 0.06, 0.04), 0, 0.3, 3.0 if (c.brake or haz) else 0.35)


func _road_step(c: Dictionary, dt: float, trucks: Array) -> void:
	# منطقة السيطرة: كل السيارات تخفف وتطلع من المسار الأيسر
	var v_des: float = c.v_des
	if c.get("broken", false):
		# عطلانة: توكف على الكتف
		v_des = 0.0
	# بعد البوري: يسرّع شوية حتى يبتعد عنك لحد ما يلكى مجال يفسح
	c.yield_t = maxf(float(c.get("yield_t", 0.0)) - dt, 0.0)
	if c.yield_t > 0.0:
		v_des *= 0.7
	c.honk_t = maxf(float(c.get("honk_t", 0.0)) - dt, 0.0)
	if c.honk_t > 0.0:
		v_des *= 1.3
	if checkpoint_s > 0.0 and c.dir > 0:
		var k: float = c.s - checkpoint_s
		if k > -260.0 and k < 30.0:
			v_des = minf(v_des, lerpf(v_des, 4.0, smoothstep(-200.0, -20.0, k)))
			if c.lane == 0 and k > -240.0:
				c.lc_t = 0.0
	var ld := _leader(c, c.lane, trucks)
	var gap: float = ld[0]
	var lv: float = ld[1]
	# IDM: تسارع ناعم ومسافة أمان
	var s_star: float = 4.0 + c.v * 1.4 + c.v * (c.v - lv) / (2.0 * sqrt(1.6 * 3.0))
	var acc := 1.6 * (1.0 - pow(c.v / maxf(v_des, 1.0), 4.0) - pow(maxf(s_star, 0.0) / maxf(gap, 0.5), 2.0))
	acc = clampf(acc, -8.0, 1.8)
	c.brake = acc < -1.0
	c.v = maxf(c.v + acc * dt, 0.0)
	c.s += c.v * dt * c.dir
	# تغيير المسار للتجاوز
	c.lc_t -= dt
	if c.lc_t <= 0.0 and not c.get("broken", false):
		c.lc_t = rng.randf_range(1.5, 4.0)
		var want := 0
		var slow: bool = gap < 60.0 and lv < c.v_des * 0.9
		var honked: bool = c.get("honked", false)
		if honked:
			slow = true
			c.honked = false
		var fast: bool = c.v_des > 25.0
		# تريلة داخلة للطريق من مخرج قريب: اللي بالمسار الأيمن يفسح
		var merging := false
		if c.dir > 0 and c.lane == Road.LANES - 1:
			for t in trucks:
				var tm: TruckSim = t
				if not tm.ramp.is_empty() and tm.ramp.get("rejoin", false) and tm.s > float(tm.ramp.s_end) - 320.0 and absf(tm.s - c.s) < 90.0:
					merging = true
		if checkpoint_s > 0.0 and c.dir > 0 and c.lane == 0 and absf(c.s - checkpoint_s) < 260.0:
			want = 1
		elif merging:
			want = -1 if _lane_free(c, c.lane - 1, trucks) else 0
			if want == 0:
				c.honk_t = 0.0
				c.yield_t = 3.0
		elif c.lane == 0 and not fast:
			# المسار الأيسر للسريعين بس
			want = 1
		elif c.lane == 0 and rng.randf() < 0.45 and _lane_free(c, 1, trucks):
			# التجاوز خلص: يرجع يمين
			want = 1
		elif slow:
			var can_left: bool = c.lane - 1 >= (0 if fast else 1)
			want = -1 if (can_left and _lane_free(c, c.lane - 1, trucks)) else (1 if _lane_free(c, c.lane + 1, trucks) else 0)
		elif c.lane < Road.LANES - 1 and rng.randf() < 0.3 and _lane_free(c, c.lane + 1, trucks):
			want = 1
		if honked and want == 0:
			# يفسح للجهة الثانية إذا الأولى مشغولة، وإذا ما كو مكان يسرّع ويبعد
			want = 1 if _lane_free(c, c.lane + 1, trucks) else (-1 if (c.lane - 1 >= (0 if fast else 1) and _lane_free(c, c.lane - 1, trucks)) else 0)
			if want == 0:
				c.lc_t = 0.4
		if want != 0 and _lane_free(c, c.lane + want, trucks):
			c.lane += want
			c.blink = want
			c.blink_t = 2.5
			c.honk_t = 0.0
	var dt_d := Road.lane_center(c.lane)
	if c.get("broken", false):
		dt_d = Road.lane_center(Road.LANES - 1) + Road.LANE_W * 0.95
	var prev_d: float = c.d
	c.d = move_toward(c.d, dt_d, dt * 1.6)
	c.dvis = clampf((c.d - prev_d) / maxf(c.v * dt, 0.01), -0.25, 0.25)
	c.blink_t = maxf(c.blink_t - dt, 0.0)
	_maybe_exit(c)


## سيارات الناس تسوي مثلك: تنزل للمحطة تعبي، للمطعم تاكل، وتوكف عند البياعين، وبعدين ترجع للطريق
const EXIT_KINDS := {"fuel": 0.2, "rest": 0.16, "vendor": 0.12}


func _maybe_exit(c: Dictionary) -> void:
	if c.dir < 0 or c.lane != Road.LANES - 1 or c.get("broken", false) or c.kind in ["ambulance", "oil_tanker"]:
		return
	for r in road.ramps:
		if not EXIT_KINDS.has(r.kind) or r.from_side:
			continue
		if c.s > r.s_start + 12.0 and c.s < r.s_start + 45.0 and c.get("rp_seen", "") != r.id:
			c.rp_seen = r.id
			if rng.randf() < float(EXIT_KINDS[r.kind]) * (0.5 if c.kind == "coach" and r.kind == "vendor" else 1.0):
				c.rp = r
				var stops: Array = r.get("car_stop", [r.s_start + 240.0, r.s_start + 260.0])
				c.stop_s = rng.randf_range(stops[0], stops[1])
				c.park = rng.randf_range(10.0, 20.0) if r.kind == "fuel" else (rng.randf_range(25.0, 55.0) if r.kind == "rest" else rng.randf_range(8.0, 16.0))
				# بالبسطة توكف بالمسار الداخلي حتى ما تسد مكان التريلة
				c.rp_lane = -Road.RAMP_LANE * 0.5 if r.kind == "vendor" else Road.RAMP_LANE * 0.5
				c.blink = 1
				c.blink_t = 3.0
			return


func _ramp_step(c: Dictionary, dt: float, trucks: Array) -> void:
	var r: Dictionary = c.rp
	var base: float = road.ramp_d(r, c.s) + float(c.rp_lane) + Road.pocket_off(r.get("car_pocket", {}), c.s)
	# اللي قدامها بنفس المخرج (سيارة أو تريلة)
	var gap := 9999.0
	var lv := 0.0
	for o in cars:
		if o == c or (o.get("rp", {}) as Dictionary).get("id", "") != r.id:
			continue
		if absf(o.d - c.d) > 2.4:
			continue
		var g: float = (o.s - c.s) - (o.len + c.len) * 0.5
		if g > -1.0 and g < gap:
			gap = g
			lv = o.v
	for t in trucks:
		var ts: TruckSim = t
		if ts.ramp.get("id", "") != r.id or absf(ts.d - c.d) > 2.6:
			continue
		var g2: float = ts.rect_s_min() - (c.s + c.len * 0.5)
		if g2 > -1.0 and g2 < gap:
			gap = g2
			lv = ts.v
	var v_des := 9.0
	if float(c.park) > 0.0:
		var to_stop: float = float(c.stop_s) - c.s
		v_des = minf(v_des, sqrt(maxf(to_stop, 0.0) * 2.0 * 1.6))
		if to_stop < 1.0 and c.v < 0.5:
			c.park = float(c.park) - dt
			c.v = 0.0
			v_des = 0.0
	var s_star: float = 3.0 + c.v * 1.2 + c.v * (c.v - lv) / (2.0 * sqrt(1.6 * 3.0))
	var acc := 1.6 * (1.0 - pow(c.v / maxf(v_des, 0.5), 4.0) - pow(maxf(s_star, 0.0) / maxf(gap, 0.5), 2.0))
	if v_des <= 0.0:
		acc = -8.0
	acc = clampf(acc, -8.0, 1.8)
	c.brake = acc < -1.0 or float(c.park) > 0.0 and c.v < 0.5
	c.v = maxf(c.v + acc * dt, 0.0)
	c.s += c.v * dt
	var prev_d: float = c.d
	c.d = move_toward(c.d, base, dt * 3.2)
	c.dvis = clampf((c.d - prev_d) / maxf(c.v * dt, 0.01), -0.35, 0.35)
	c.blink_t = maxf(c.blink_t - dt, 0.0)
	if c.s > float(r.s_end) - 3.0:
		c.rp = {}
		c.lane = Road.LANES - 1
		c.blink = -1
		c.blink_t = 2.5


## سيارة انضربت: تتعوج وتتوسخ وتطلع دخان، وإذا الضربة قوية تعطل وتنسحب للكتف
func damage(c: Dictionary, sev: float) -> void:
	var first: bool = float(c.get("dmg", 0.0)) <= 0.0
	c.dmg = clampf(float(c.get("dmg", 0.0)) + sev * 0.05, 0.0, 1.0)
	var root: Node3D = c.m.root
	if first:
		# آثار الضربة على الجسم: طبقة غامقة مخدوشة فوك الصبغ
		var ov := StandardMaterial3D.new()
		ov.albedo_color = Color(0.12, 0.1, 0.08, 0.38)
		ov.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		ov.roughness = 1.0
		for mi in root.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).material_overlay = ov
	if c.dmg > 0.3 and not c.get("broken", false):
		c.broken = true
		# واكفة عطلانة على الكتف: مايلة شوية على جنب (مو وهي تمشي)
		c.tilt = rng.randf_range(-0.04, 0.04)
		c.yaw_off = rng.randf_range(-0.08, 0.08)
		# تطلع برا المسارات (الكتف) حتى اللي وراها ما يوكف
		c.lane = Road.LANES
		var smoke := CPUParticles3D.new()
		smoke.name = "smoke"
		smoke.amount = 18
		smoke.lifetime = 2.2
		smoke.position = Vector3(0, 1.2, -float(c.len) * 0.38)
		smoke.direction = Vector3(0, 1, 0)
		smoke.spread = 18.0
		smoke.initial_velocity_min = 0.6
		smoke.initial_velocity_max = 1.4
		smoke.gravity = Vector3(0, 0.25, 0)
		smoke.scale_amount_min = 0.6
		smoke.scale_amount_max = 1.4
		var sm := SphereMesh.new()
		sm.radius = 0.35
		sm.height = 0.7
		sm.radial_segments = 6
		sm.rings = 3
		var smat := StandardMaterial3D.new()
		smat.albedo_color = Color(0.25, 0.24, 0.23, 0.45)
		smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sm.material = smat
		smoke.mesh = sm
		root.add_child(smoke)


func _clear_damage(c: Dictionary) -> void:
	if float(c.get("dmg", 0.0)) <= 0.0:
		return
	c.dmg = 0.0
	c.broken = false
	c.tilt = 0.0
	c.yaw_off = 0.0
	var root: Node3D = c.m.root
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_overlay = null
	var sk := root.get_node_or_null("smoke")
	if sk:
		sk.queue_free()


func _recycle(c: Dictionary, player: TruckSim) -> void:
	_clear_damage(c)
	c.rp = {}
	var ahead := rng.randf() < 0.72
	if c.dir > 0:
		c.s = player.s + (rng.randf_range(650.0, 1200.0) if ahead else rng.randf_range(-320.0, -250.0))
	else:
		c.s = player.s + rng.randf_range(800.0, 1250.0)
	c.s = clampf(c.s, road.s0 + 20.0, road.length + 250.0)
	c.lane = rng.randi_range(0 if c.v_des > 25.0 else 1, Road.LANES - 1)
	c.d = Road.lane_center(c.lane)
	c.v = c.v_des * 0.9
