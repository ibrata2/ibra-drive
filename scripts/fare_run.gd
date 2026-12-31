extends Node
## شفت الأجرة داخل عالم درايف: تكسي (ناس تأشر بالشارع أو طلبات التطبيق)، خط كوستر (مدارس، كليات، موظفين)،
## أو كراوي بين المحافظات. الناس تمشي للباب وتصعد، وتنزل بمكانها وتمشي لبيتها.

var world                      # drive_world
var spec: Dictionary
var mode := "taxi"             # taxi / line / intercity
var app := false
var car_id := ""
var seats := 3
var stops: Array = []          # [{s, name, kind, node, waiting:[riders]}]
var riders: Array = []         # كل راكب: {rig, state, s, u, stop, dest, dest_name, fare, t, kid}
var onboard: Array = []
var requests: Array = []       # طلبات التطبيق
var accepted: Dictionary = {}
var city := "baghdad"
var names: Array = []
var earned := 0
var tips := 0
var rides := 0
var served_riders := 0
var rating_sum := 0.0
var rating_n := 0
var dmg0 := 0.0
var rng := RandomNumberGenerator.new()
var hail_t := 2.0
var req_t := 4.0
var busy_t := 0.0
var line_done := false
var due := -1.0
var finished_line := false
var ui: CanvasLayer
var info_l: Label
var req_box: VBoxContainer
var btn_auto: Button
var btn_end: Button
var beacon: MeshInstance3D
var beacon_lbl: Label3D
var codes: Array = []
var hard_brake_t := 0.0
var elapsed := 0.0
var budget := -1.0             # وقت الدوام (ثواني): لازم توصلهم قبله
var last_v := 0.0
var harsh := 0

const DOOR_WALK := 1.5


func setup() -> void:
	spec = world.spec
	mode = str(spec.get("fare", "taxi"))
	app = bool(spec.get("app", false))
	car_id = str(spec.get("car", "taxi"))
	seats = Fares.seats(car_id)
	city = str(spec.get("city", spec.get("from", "baghdad")))
	names = Fares.districts(city)
	names.shuffle()
	rng.seed = int(spec.get("seed", 7))
	due = float(spec.get("due", -1.0))
	dmg0 = float(world.car_damage)
	for c in ["C01", "C02", "C03", "C04", "C05", "C06"]:
		if HumanoidRig.has_character(c):
			codes.append(c)
	if codes.is_empty():
		codes = ["C01", "C03", "C04", "C05"]
	world.auto_kmh = 48.0 if mode != "intercity" else 85.0
	# دقيقتين حقيقية = ساعة باللعبة بالمدينة
	world.time_mult = 0.25 if mode != "intercity" else 0.5
	_build_ui()
	_beacon_make()
	match mode:
		"taxi":
			_district_signs()
		"line":
			_setup_line()
		"intercity":
			_setup_intercity()


# ================================================================== البناء
func _district_signs() -> void:
	var k := 0
	var s := 120.0
	while s < float(world.route_len) - 200.0:
		world._road_sign(world, s, float(world.road_half) + 3.2, names[k % names.size()], Color(0.08, 0.3, 0.55), 4.4, 1.6)
		k += 1
		s += 600.0


func district_at(s: float) -> String:
	return names[int(clampf(s, 0.0, 1e9) / 600.0) % names.size()]


func _stop_node(s: float, title: String, big := false) -> Node3D:
	# موقف بمظلة وبنكة ولوحة باسم المنطقة
	var n := Node3D.new()
	world.add_child(n)
	var u := float(world.road_half) + 2.6
	var p: Vector3 = world._route_pos(s, u)
	var gy: float = world.ground_h(p.x, p.z)
	n.global_transform = Transform3D(Basis(Vector3.UP, world.road_yaw(s)), Vector3(p.x, gy, p.z))
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.25, 0.27, 0.3)
	metal.metallic = 0.6
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.7, 0.85, 0.95, 0.35)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var roof := StandardMaterial3D.new()
	roof.albedo_color = Color(0.1, 0.35, 0.6)
	var w := 6.0 if big else 4.0
	_mb(n, Vector3(1.6, 0.08, w), Vector3(0.4, 2.5, 0), roof)
	for z in [-w * 0.45, w * 0.45]:
		_mb(n, Vector3(0.08, 2.5, 0.08), Vector3(1.1, 1.25, z), metal)
	_mb(n, Vector3(0.04, 1.6, w * 0.9), Vector3(1.15, 1.4, 0), glass)
	_mb(n, Vector3(0.4, 0.06, w * 0.7), Vector3(0.8, 0.5, 0), metal)
	var lamp := StandardMaterial3D.new()
	lamp.albedo_color = Color(1, 1, 0.9)
	lamp.emission_enabled = true
	lamp.emission = Color(1, 0.97, 0.85)
	lamp.emission_energy_multiplier = 2.5
	_mb(n, Vector3(0.9, 0.04, w * 0.8), Vector3(0.5, 2.44, 0), lamp)
	var lb := Label3D.new()
	lb.text = title
	lb.font_size = 72
	lb.pixel_size = 0.01
	lb.outline_size = 14
	lb.modulate = Color(1, 0.95, 0.7)
	lb.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	lb.position = Vector3(0.4, 3.3, 0)
	if Game.arabic_font:
		lb.font = Game.arabic_font
	n.add_child(lb)
	return n


func _mb(parent: Node3D, size: Vector3, pos: Vector3, m: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = m
	mi.position = pos
	parent.add_child(mi)


func _place_gate(s: float, title: String) -> void:
	# بوابة المكان (مدرسة/كلية/دائرة) ولوحة كبيرة
	var n := Node3D.new()
	world.add_child(n)
	var u := float(world.road_half) + 9.0
	var p: Vector3 = world._route_pos(s, u)
	n.global_transform = Transform3D(Basis(Vector3.UP, world.road_yaw(s)), Vector3(p.x, world.ground_h(p.x, p.z), p.z))
	var wall := StandardMaterial3D.new()
	wall.albedo_color = Color(0.85, 0.78, 0.6)
	var green := StandardMaterial3D.new()
	green.albedo_color = Color(0.1, 0.45, 0.25)
	for z in [-5.0, 5.0]:
		_mb(n, Vector3(1.2, 5.0, 1.2), Vector3(0, 2.5, z), wall)
	_mb(n, Vector3(1.4, 1.2, 11.2), Vector3(0, 5.6, 0), green)
	for z in [-14.0, 14.0]:
		_mb(n, Vector3(0.5, 2.4, 17.0), Vector3(0, 1.2, z * 0.98), wall)
	var lb := Label3D.new()
	lb.text = title
	lb.font_size = 110
	lb.pixel_size = 0.012
	lb.outline_size = 18
	lb.modulate = Color(1, 1, 0.85)
	lb.position = Vector3(-0.75, 5.6, 0)
	lb.rotation.y = -PI / 2
	if Game.arabic_font:
		lb.font = Game.arabic_font
	n.add_child(lb)


func _setup_line() -> void:
	var L: Dictionary = Fares.LINES[spec.get("line", "school")]
	var morning: bool = spec.get("morning", true)
	var place: String = spec.get("place", "المدرسة")
	var kid: bool = "kid" in (L["riders"] as Array)
	var route_len: float = world.route_len
	var n_stops := 7
	var cap := seats
	var place_s := route_len - 160.0 if morning else 70.0
	_place_gate(place_s, place)
	stops.append({"s": place_s, "name": place, "kind": "place", "waiting": []})
	_stop_node(place_s, place, true)
	var homes: Array = []
	for i in n_stops:
		var hs := 420.0 + i * (route_len - 900.0) / float(n_stops - 1)
		if not morning:
			hs += 160.0
		var nm: String = names[i % names.size()]
		var st := {"s": hs, "name": nm, "kind": "home", "waiting": []}
		_stop_node(hs, nm)
		stops.append(st)
		homes.append(st)
	stops.sort_custom(func(a, b): return float(a.s) < float(b.s))
	# وقت الدوام: الطريق بسرعة المدينة + نص دقيقة لكل موقف + دقيقة احتياط
	if morning:
		budget = route_len / 9.0 + n_stops * 30.0 + 60.0
	# توزيع الركاب على البيوت (تعداد حقيقي: مو أكثر من المقاعد)
	var total := mini(cap, rng.randi_range(int(cap * 0.7), cap))
	var per: Array = []
	for i in homes.size():
		per.append(0)
	for k in total:
		per[k % homes.size()] = int(per[k % homes.size()]) + 1
	for i in homes.size():
		for k in int(per[i]):
			if morning:
				# الصبح: طالعين من بيوتهم، واكفين بالموقف
				var r := _rider(float(homes[i].s) + rng.randf_range(-3.0, 3.0), kid)
				r.stop = homes[i]
				r.dest_name = place
				r.dest = place_s
				(homes[i].waiting as Array).append(r)
			else:
				# الظهر: كلهم واكفين بباب المكان وكل واحد ينزل ببيته
				var r2 := _rider(place_s + rng.randf_range(-6.0, 6.0), kid)
				r2.stop = stops[0]
				r2.dest = float(homes[i].s)
				r2.dest_name = str(homes[i].name)
				(stops[0].waiting as Array).append(r2)
	_update_info()


func _setup_intercity() -> void:
	var cap := seats
	var n := rng.randi_range(int(cap * 0.6), cap)
	var st := {"s": -6.0, "name": "كراج " + Jobs.city_name(str(spec.get("from", ""))), "kind": "garage", "waiting": []}
	stops.append(st)
	_stop_node(-6.0, str(st.name), true)
	var dest_name := "كراج " + Jobs.city_name(str(spec.get("to", "")))
	for k in n:
		# طابور بالكراج يم باب الباص
		var r := _rider(-26.0 + rng.randf_range(-7.0, 7.0), false)
		r.u = float(world.road_half) + rng.randf_range(2.0, 6.0)
		r.stop = st
		r.dest = float(world.route_len)
		r.dest_name = dest_name
		(st.waiting as Array).append(r)
		_put_rig(r)
	_update_info()


# ================================================================== الناس
func _rider(s: float, kid := false) -> Dictionary:
	var code: String = codes[rng.randi() % codes.size()]
	var rig: Node3D = world._place_model(world, code, s, float(world.road_half) + 1.8, -PI / 2.0, null, 220.0, "")
	# نتحكم بيه احنا (مو حركة المشاة العادية)
	world.npcs = (world.npcs as Array).filter(func(e): return e["rig"] != rig)
	if rig and kid:
		rig.scale = Vector3.ONE * 0.72
	var r := {"rig": rig, "state": "wait", "s": s, "u": float(world.road_half) + 1.8, "stop": {}, "dest": 0.0, "dest_name": "",
		"fare": 0, "t": rng.randf() * 3.0, "kid": kid, "wave_t": 0.0, "from_s": s}
	riders.append(r)
	_put_rig(r)
	return r


func _put_rig(r: Dictionary, speed01 := 0.0, dt := 0.016, yaw_override := 999.0) -> void:
	var rig: Node3D = r.rig
	if rig == null or not is_instance_valid(rig):
		return
	var p: Vector3 = world._route_pos(float(r.s), float(r.u))
	var gy: float = world.ground_h(p.x, p.z)
	# الواكف يباوع على الشارع
	var yaw: float = _yaw_to(r, Vector2(0.0, -1.0)) if yaw_override > 900.0 else yaw_override
	if rig is HumanoidRig:
		(rig as HumanoidRig).sync_transform(Vector3(p.x, gy, p.z), yaw, dt, speed01)
	else:
		rig.global_transform = Transform3D(Basis(Vector3.UP, yaw) * Basis().scaled(rig.scale), Vector3(p.x, gy, p.z))


## باب الركاب: التكسي الباب الخلفي اليمين، الكوستر الباب القدامي اليمين
func _door_pos() -> Vector3:
	var car: Node3D = world.car
	var box: Vector3 = world.car.model["box_size"]
	var local := Vector3(box.x * 0.5 + 0.55, 0.0, -box.z * 0.5 + 1.1) if seats > 4 else Vector3(box.x * 0.5 + 0.6, 0.0, 0.35)
	return car.global_transform * local


# ================================================================== الحلقة
func _process(dt: float) -> void:
	if world == null or world.car == null or world.finished:
		return
	var car_s: float = world.car_s
	var kmh: float = absf(float(world.car.speed)) * 3.6
	elapsed += dt
	# قيادة خشنة: فرامل قوية والركاب داخل
	var v: float = float(world.car.speed)
	if not onboard.is_empty() and (last_v - v) / maxf(dt, 0.001) > 7.5:
		hard_brake_t += dt
		if hard_brake_t > 0.25:
			harsh += 1
			hard_brake_t = -1.5
			world.hud.toast("الراكب: «عمي على كيفك!»", Color(1, 0.75, 0.5), 2.0)
	else:
		hard_brake_t = maxf(hard_brake_t - dt, 0.0) if hard_brake_t > 0.0 else minf(hard_brake_t + dt, 0.0)
	last_v = v
	if mode == "taxi" and onboard.is_empty():
		_taxi_spawn(dt, car_s)
	_service(dt, car_s, kmh)
	_animate(dt)
	_update_beacon()
	if Engine.get_process_frames() % 10 == 0:
		_update_info()


func _taxi_spawn(dt: float, car_s: float) -> void:
	if onboard.size() >= seats:
		return
	var waiting := 0
	for r in riders:
		if r.state == "wait":
			waiting += 1
	if app:
		req_t -= dt
		if req_t <= 0.0 and requests.size() < 3 and accepted.is_empty() and onboard.is_empty():
			req_t = rng.randf_range(10.0, 22.0)
			var ps := car_s + rng.randf_range(260.0, 900.0)
			var ds := ps + rng.randf_range(500.0, 2000.0)
			if ds < float(world.route_len) - 120.0:
				var km := (ds - ps) / 1000.0
				var price := int((14.0 + km * 26.0) * (1.0 + Fares.level(car_id, "meter") * 0.12) * (1.15 + Fares.comfort(car_id) * 0.4))
				requests.append({"from_s": ps, "to_s": ds, "from": district_at(ps), "to": district_at(ds), "price": price,
					"name": ["أبو حسن", "أم زينب", "مصطفى", "سارة", "علي", "نور", "حيدر", "مريم", "كرار", "زهراء"][rng.randi() % 10], "ttl": 45.0})
				_fill_requests()
		for q in requests:
			q.ttl = float(q.ttl) - dt
		if requests.any(func(q): return float(q.ttl) <= 0.0):
			requests = requests.filter(func(q): return float(q.ttl) > 0.0)
			_fill_requests()
		return
	# بالشارع: ناس تأشر على الرصيف قدامك
	hail_t -= dt
	if hail_t <= 0.0 and waiting < 2:
		hail_t = rng.randf_range(5.0, 11.0)
		var s := car_s + rng.randf_range(180.0, 520.0)
		if s < float(world.route_len) - 500.0:
			var r := _rider(s)
			r.state = "wait"
			r.hail = true
			var ds := s + rng.randf_range(450.0, 1800.0)
			r.dest = minf(ds, float(world.route_len) - 120.0)
			r.dest_name = district_at(float(r.dest))
	# اللي فاتهم ورا يختفون
	for r in riders:
		if r.state == "wait" and float(r.s) < car_s - 160.0:
			_drop_rig(r)


func accept(i: int) -> void:
	if i < 0 or i >= requests.size() or not accepted.is_empty():
		return
	var q: Dictionary = requests[i]
	requests.clear()
	accepted = q
	var r := _rider(float(q.from_s))
	r.dest = float(q.to_s)
	r.dest_name = str(q.to)
	r.fixed = int(q.price)
	r.app_name = str(q.name)
	accepted.rider = r
	world.hud.toast("قبلت طلب %s: من %s إلى %s" % [q.name, q.from, q.to], Color(0.6, 1, 0.7), 3.0)
	_fill_requests()


## الصعود والنزول: توكف قريب من الموقف/الراكب والناس تمشي للباب
func _service(dt: float, car_s: float, kmh: float) -> void:
	var stopped := kmh < 3.0
	busy_t = maxf(busy_t - dt, 0.0)
	# النزول: اللي وصلوا وجهتهم
	for r in onboard.duplicate():
		# ينزل إذا وكفت قريب من مكانه (حتى لو عديته شوية يمشي رجعة)
		if float(r.dest) - car_s < 16.0 and car_s - float(r.dest) < _win() and stopped and busy_t <= 0.0:
			if mode == "intercity" and not world._in_end_zone():
				continue
			_alight(r)
			busy_t = 0.7
			return
	# الصعود (التكسي ياخذ كروة وحدة بالمرة)
	if not stopped or onboard.size() >= seats or busy_t > 0.0:
		return
	if mode == "taxi" and (not onboard.is_empty() or riders.any(func(x): return x.state == "walk_in")):
		return
	for r in riders:
		if r.state != "wait":
			continue
		if mode == "taxi" and app and (accepted.is_empty() or accepted.get("rider") != r):
			continue
		# إذا عديت الموقف شوية الناس تمشي لحد الباب (الكوستر أطول)
		if float(r.s) - car_s < 26.0 and car_s - float(r.s) < _win() and float(world.car_u) > -1.0:
			r.state = "walk_in"
			r.t = 0.0
			busy_t = 0.6
			if mode == "taxi":
				world.hud.toast(("«عمي %s الله يخليك»" % r.dest_name) if not r.has("app_name") else ("صعد %s ← %s" % [r.app_name, r.dest_name]), Color(0.9, 0.95, 1.0), 2.6)
			return


func _alight(r: Dictionary) -> void:
	onboard.erase(r)
	r.state = "walk_out"
	r.t = 0.0
	var dp := _door_pos()
	var ru: Vector2 = world.to_route(dp.x, dp.z)
	r.s = ru.x
	r.u = ru.y
	if r.rig and is_instance_valid(r.rig):
		(r.rig as Node3D).visible = true
	served_riders += 1
	match mode:
		"taxi":
			var km := maxf(float(r.dest) - float(r.from_s), 200.0) / 1000.0
			var fare := int(r.get("fixed", int((10.0 + km * 22.0) * (1.0 + Fares.level(car_id, "meter") * 0.12))))
			var dmg := float(world.car_damage) - float(r.get("dmg0", dmg0))
			var stars := clampf(5.0 - harsh * 0.6 - dmg * 12.0 + Fares.comfort(car_id) * 1.5 - 0.3, 1.0, 5.0)
			var tip := int(maxf(stars - 3.5, 0.0) * 6.0 + Fares.comfort(car_id) * 10.0)
			earned += fare
			tips += tip
			rides += 1
			rating_sum += stars
			rating_n += 1
			harsh = 0
			Game.data["coins"] = int(Game.data["coins"]) + fare + tip
			world.hud.toast("الكروة %d فلوس%s  • تقييم %s" % [fare, (" + إكرامية %d" % tip) if tip > 0 else "", "★".repeat(int(round(stars)))], Color(1, 0.86, 0.4), 3.5)
			if r.has("app_name"):
				accepted = {}
		"line", "intercity":
			pass
	world.audio.play("rare", 0.0)
	_check_line_done()


func _check_line_done() -> void:
	if mode == "taxi" or finished_line:
		return
	var left := 0
	for r in riders:
		if r.state in ["wait", "walk_in", "in"]:
			left += 1
	if left == 0 and onboard.is_empty():
		finished_line = true
		get_tree().create_timer(2.5).timeout.connect(func(): world._deliver())


func _animate(dt: float) -> void:
	var door := _door_pos()
	var dru: Vector2 = world.to_route(door.x, door.z)
	for r in riders.duplicate():
		r.t = float(r.t) + dt
		match str(r.state):
			"wait":
				# التكسي: يأشر بإيده للسيارات
				if r.get("hail", false) or r.has("app_name"):
					r.wave_t = float(r.wave_t) - dt
					var rig: Node3D = r.rig
					if r.wave_t <= 0.0 and rig is HumanoidRig:
						(rig as HumanoidRig).play_once("wave")
						r.wave_t = 3.0
				_put_rig(r)
			"walk_in":
				# يمشي للباب ويصعد
				var to := Vector2(dru.x, dru.y) - Vector2(float(r.s), float(r.u))
				var d := to.length()
				if d < 0.6 or float(r.t) > 12.0:
					r.state = "in"
					if r.rig and is_instance_valid(r.rig):
						(r.rig as Node3D).visible = false
					onboard.append(r)
					r.dmg0 = float(world.car_damage)
					if r.stop is Dictionary and not (r.stop as Dictionary).is_empty():
						((r.stop as Dictionary).waiting as Array).erase(r)
					if mode == "taxi":
						r.from_s = float(world.car_s)
				else:
					var step := minf(DOOR_WALK * dt, d)
					r.s = float(r.s) + to.x / d * step
					r.u = float(r.u) + to.y / d * step
					_put_rig(r, 0.33, dt, _yaw_to(r, to))
			"walk_out":
				# ينزل ويمشي لبيته (بعيد عن الشارع)
				r.u = float(r.u) + DOOR_WALK * dt
				_put_rig(r, 0.33, dt, _yaw_to(r, Vector2(0.0, 1.0)))
				if float(r.t) > 7.0:
					_drop_rig(r)


func _yaw_to(r: Dictionary, to: Vector2) -> float:
	# اتجاه المشي نحو الباب بإحداثيات العالم
	var a: Vector3 = world._route_pos(float(r.s), float(r.u))
	var b: Vector3 = world._route_pos(float(r.s) + to.x, float(r.u) + to.y)
	var dv := b - a
	return atan2(-dv.x, -dv.z)


func _drop_rig(r: Dictionary) -> void:
	if r.rig and is_instance_valid(r.rig):
		(r.rig as Node3D).queue_free()
	r.rig = null
	r.state = "gone"
	riders.erase(r)


# ================================================================== القيادة الآلية: وين توكف
func stop_target() -> float:
	var car_s: float = world.car_s
	var best := -1.0
	for r in onboard:
		var ds := float(r.dest)
		if ds > car_s - _win() and (best < 0.0 or ds < best):
			best = ds
	if mode == "taxi" and not onboard.is_empty():
		return best
	for r in riders:
		if r.state == "wait" and float(r.s) > car_s - _win() and onboard.size() < seats:
			if mode == "taxi" and app and (accepted.is_empty() or accepted.get("rider") != r):
				continue
			if best < 0.0 or float(r.s) < best:
				best = float(r.s)
	if mode == "intercity":
		# بالكراج يستنى لحد ما يصعدون كلهم، وبعدين لآخر الخط
		for r in riders:
			if r.state in ["wait", "walk_in"]:
				return car_s
		return float(world.route_len) if not onboard.is_empty() else -1.0
	return best


## إذا عديت المكان شوية الناس تمشي/تركض للسيارة (الكوستر يستنى أكثر)
func _win() -> float:
	return 40.0 if mode == "taxi" else 70.0


## لا تمشي وبعد اكو ناس يصعدون أو ينزلون
func boarding_now() -> bool:
	var car_s: float = world.car_s
	if busy_t > 0.0:
		return true
	for r in riders:
		if r.state == "walk_in" or (r.state == "walk_out" and float(r.t) < 1.5):
			return true
		if r.state == "wait" and onboard.size() < seats and absf(float(r.s) - car_s) < 26.0:
			if mode != "taxi" or (not app and onboard.is_empty()) or (app and accepted.get("rider") == r):
				return true
	for r in onboard:
		if float(r.dest) - car_s < 16.0 and car_s - float(r.dest) < _win():
			if mode != "intercity" or world._in_end_zone():
				return true
	return false


# ================================================================== الواجهة
func _build_ui() -> void:
	ui = CanvasLayer.new()
	ui.layer = 6
	add_child(ui)
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.06, 0.09, 0.85)
	sb.set_corner_radius_all(12)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	p.add_theme_stylebox_override("panel", sb)
	p.position = Vector2(14, 150)
	p.custom_minimum_size = Vector2(380, 0)
	p.layout_direction = Control.LAYOUT_DIRECTION_RTL
	ui.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	p.add_child(v)
	# صورة العداد (تكسي) أو الموبايل (التطبيق) — من تصاميمك
	var ic_path := "res://models/taxi_phone.png" if app else ("res://models/taxi_meter.png" if mode == "taxi" else "")
	if ic_path != "" and ResourceLoader.exists(ic_path):
		var tr := TextureRect.new()
		tr.texture = load(ic_path)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.custom_minimum_size = Vector2(0, 64)
		v.add_child(tr)
	info_l = Label.new()
	info_l.add_theme_font_size_override("font_size", 18)
	info_l.add_theme_color_override("font_color", Color(1, 0.92, 0.7))
	if Game.arabic_font:
		info_l.add_theme_font_override("font", Game.arabic_font)
	v.add_child(info_l)
	req_box = VBoxContainer.new()
	req_box.add_theme_constant_override("separation", 4)
	v.add_child(req_box)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	v.add_child(h)
	btn_auto = _btn("قيادة آلية (G)", Color(0.15, 0.4, 0.6), func(): toggle_auto())
	h.add_child(btn_auto)
	if mode == "taxi":
		btn_end = _btn("إنهاء الشفت", Color(0.55, 0.2, 0.12), func():
			if onboard.is_empty():
				world._deliver()
			else:
				world.hud.toast("وصّل الراكب أول", Color(1, 0.8, 0.5), 2.0))
		h.add_child(btn_end)


func _btn(t: String, col: Color, cb: Callable) -> Button:
	var b := Button.new()
	b.text = t
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 16)
	var st := StyleBoxFlat.new()
	st.bg_color = col
	st.set_corner_radius_all(8)
	st.content_margin_left = 10
	st.content_margin_right = 10
	b.add_theme_stylebox_override("normal", st)
	var st2 := st.duplicate()
	st2.bg_color = col.lightened(0.15)
	b.add_theme_stylebox_override("hover", st2)
	b.add_theme_stylebox_override("pressed", st2)
	b.custom_minimum_size = Vector2(0, 40)
	if Game.arabic_font:
		b.add_theme_font_override("font", Game.arabic_font)
	b.pressed.connect(cb)
	return b


func toggle_auto() -> void:
	world.autopilot = not world.autopilot
	if not world.autopilot:
		for a in ["steer_left", "steer_right", "accelerate", "brake"]:
			Input.action_release(a)
	world.hud.toast("القيادة الآلية: " + ("شغالة — تستدير وتوكف بالمواقف لوحدها" if world.autopilot else "طافية"), Color(0.6, 0.9, 1.0), 2.0)


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		match (e as InputEventKey).keycode:
			KEY_G:
				toggle_auto()
			KEY_1:
				accept(0)
			KEY_2:
				accept(1)
			KEY_3:
				accept(2)


func _fill_requests() -> void:
	for c in req_box.get_children():
		c.queue_free()
	if not app:
		return
	if not accepted.is_empty():
		var l := Label.new()
		l.text = "📱 رايح تجيب %s من %s" % [accepted.name, accepted.from]
		l.add_theme_color_override("font_color", Color(0.6, 1, 0.75))
		if Game.arabic_font:
			l.add_theme_font_override("font", Game.arabic_font)
		req_box.add_child(l)
		return
	for i in requests.size():
		var q: Dictionary = requests[i]
		var b := _btn("%d) %s: %s ← %s • %d فلوس" % [i + 1, q.name, q.to, q.from, int(q.price)], Color(0.12, 0.35, 0.2), func(): accept(i))
		req_box.add_child(b)
	if requests.is_empty():
		var l2 := Label.new()
		l2.text = "📱 تنتظر طلبات التطبيق..."
		l2.add_theme_color_override("font_color", Color(0.75, 0.8, 0.9))
		if Game.arabic_font:
			l2.add_theme_font_override("font", Game.arabic_font)
		req_box.add_child(l2)


func _update_info() -> void:
	if info_l == null:
		return
	var car_s: float = world.car_s
	var txt := ""
	match mode:
		"taxi":
			txt = "التكسي • %s\nالركاب: %d/%d   الكروات: %d   المكسب: %d فلوس" % [district_at(car_s), onboard.size(), seats, rides, earned + tips]
			if not onboard.is_empty():
				var r: Dictionary = onboard[0]
				txt += "\nالوجهة: %s  (%.1f كم)" % [r.dest_name, maxf(float(r.dest) - car_s, 0.0) / 1000.0]
				var km := maxf(car_s - float(r.from_s), 0.0) / 1000.0
				txt += "\nالعداد: %d فلوس" % int(r.get("fixed", int((10.0 + km * 22.0) * (1.0 + Fares.level(car_id, "meter") * 0.12))))
			elif not app:
				txt += "\nدوّر على ناس تأشر على الرصيف ووكّف يمهم"
		"line":
			var nxt := ""
			var nd := 0.0
			for st in stops:
				if float(st.s) > car_s - 10.0:
					var has := (st.waiting as Array).size() > 0 or onboard.any(func(r): return absf(float(r.dest) - float(st.s)) < 1.0)
					if has:
						nxt = st.name
						nd = float(st.s) - car_s
						break
			var waiting_total := 0
			for st in stops:
				waiting_total += (st.waiting as Array).size()
			txt = "%s • %s\nبالكوستر: %d/%d   ينتظرون: %d   نزلوا: %d" % [spec.get("title", ""), Fares.LINES[spec.get("line", "school")]["who"], onboard.size(), seats, waiting_total, served_riders]
			if nxt != "":
				txt += "\nالموقف الجاي: %s (%d م)" % [nxt, int(maxf(nd, 0.0))]
			if budget > 0.0:
				var left := budget - elapsed
				txt += ("\nباقي على الدوام: %d:%02d دقيقة" % [int(left / 60.0), int(fmod(left, 60.0))]) if left > 0.0 else "\nتأخرت على الدوام! أسرع"
		"intercity":
			var waiting2 := 0
			for r in riders:
				if r.state == "wait":
					waiting2 += 1
			txt = "%s\nالركاب: %d/%d" % [spec.get("title", ""), onboard.size(), seats]
			if waiting2 > 0:
				txt += "   بالكراج ينتظرون: %d" % waiting2
			else:
				txt += "\nالباص مليان، توكل على الله ← %s" % Jobs.city_name(str(spec.get("to", "")))
	info_l.text = txt
	if btn_auto:
		btn_auto.text = "قيادة آلية: " + ("شغالة" if world.autopilot else "طافية") + " (G)"


func _beacon_make() -> void:
	beacon = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 1.3
	cm.bottom_radius = 1.3
	cm.height = 9.0
	cm.radial_segments = 16
	beacon.mesh = cm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.2, 1.0, 0.45, 0.22)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	beacon.material_override = m
	beacon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(beacon)
	beacon_lbl = Label3D.new()
	beacon_lbl.font_size = 96
	beacon_lbl.pixel_size = 0.014
	beacon_lbl.outline_size = 18
	beacon_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	beacon_lbl.no_depth_test = true
	beacon_lbl.modulate = Color(0.7, 1, 0.75)
	beacon_lbl.position = Vector3(0, 6.2, 0)
	if Game.arabic_font:
		beacon_lbl.font = Game.arabic_font
	beacon.add_child(beacon_lbl)


func _update_beacon() -> void:
	var t := stop_target()
	beacon.visible = t >= 0.0
	if t < 0.0:
		return
	var p: Vector3 = world._route_pos(t, float(world.road_half) + 1.2)
	beacon.global_position = Vector3(p.x, world.ground_h(p.x, p.z) + 4.5, p.z)
	var dropping := false
	for r in onboard:
		if absf(float(r.dest) - t) < 1.0:
			dropping = true
	beacon_lbl.text = ("نزول هنا" if dropping else "صعود هنا") + "\n%d م" % int(maxf(t - float(world.car_s), 0.0))


# ================================================================== النتيجة
func summary() -> Dictionary:
	var lines: Array = []
	var total := 0
	var title := ""
	var st: Dictionary = Fares.store()
	match mode:
		"taxi":
			title = "انتهى الشفت • %d كروة" % rides
			lines.append(["الكروات (%d)" % rides, earned])
			if tips > 0:
				lines.append(["الإكراميات", tips])
			total = earned + tips
			if rating_n > 0:
				var avg := rating_sum / rating_n
				st["rating"] = clampf(float(st["rating"]) * 0.8 + avg * 0.2, 1.0, 5.0)
				lines.append(["تقييمك %.1f ★" % float(st["rating"]), 0])
			st["rides"] = int(st["rides"]) + rides
			# الفلوس انحسبت وقت كل كروة
		"line":
			var L: Dictionary = Fares.LINES[spec.get("line", "school")]
			var rate := int(L["rate"]) + Fares.level(car_id, "meter") * 2
			var base := served_riders * rate
			title = "خلص الخط • وصّلت %d %s" % [served_riders, L["who"]]
			lines.append(["%d راكب × %d" % [served_riders, rate], base])
			total = base
			if budget > 0.0:
				if elapsed <= budget:
					lines.append(["وصلتهم بالوقت", int(base * 0.25)])
					total += int(base * 0.25)
				else:
					lines.append(["تأخرت عليهم", -int(base * 0.3)])
					total -= int(base * 0.3)
			var dmg := float(world.car_damage) - dmg0
			if dmg > 0.02:
				lines.append(["ضربات بالكوستر", -int(base * minf(dmg, 0.5))])
				total -= int(base * minf(dmg, 0.5))
			total = maxi(total, 0)
			Game.data["coins"] = int(Game.data["coins"]) + total
			st["riders"] = int(st["riders"]) + served_riders
		"intercity":
			var km := float(world.total_km)
			var per := int(6.0 + km * 0.09)
			title = "وصلت %s • نزّلت %d راكب" % [Jobs.city_name(str(spec.get("to", ""))), served_riders]
			lines.append(["%d راكب × %d" % [served_riders, per], served_riders * per])
			total = served_riders * per
			var dmg2 := float(world.car_damage) - dmg0
			if dmg2 > 0.02:
				lines.append(["ضربات بالباص", -int(total * minf(dmg2, 0.5))])
				total -= int(total * minf(dmg2, 0.5))
			total = maxi(total, 0)
			Game.data["coins"] = int(Game.data["coins"]) + total
			st["riders"] = int(st["riders"]) + served_riders
			if Jobs.CITIES.has(str(spec.get("to", ""))):
				st["city"] = str(spec.get("to", ""))
	st["earned"] = int(st["earned"]) + total
	Game.save_game()
	return {"ok": true, "title": title, "lines": lines, "total": total}
