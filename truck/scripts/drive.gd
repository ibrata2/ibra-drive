extends Node3D
## الرحلة: بغداد ← الحلة على الطريق الدولي
## ربط المقطورة بالمخزن، عد تنازلي، منافسة، حركة مرور، محطات بانزين، استراحة، سيطرة، تسليم بالمخزن

const ROUTE_LEN := 14800.0
const S_FUEL1 := 3300.0
const S_CP := 6200.0
const S_REST := 8600.0
const S_FUEL2 := 11500.0
const S_DEPOT := 14300.0
## بسطات يمين الطريق (توكف عليها) — بعيدة عن المحطات واللوحات
const VENDOR_S := [1500.0, 7300.0, 13050.0]

var road: Road
var wb: WorldBuilder
var fac: Facilities
var traffic: Traffic
var player: TruckSim
var pv: TruckVisual
var rival: TruckSim
var rv: TruckVisual
var ai: RivalAI
var cam: Camera3D
var rig: CamRig
var cab: Cab
var hud: Hud
var touch: TouchControls
var audio: TruckAudio
var env: Environment
var sun: DirectionalLight3D
var sky_mat: ShaderMaterial
var night := 0.0
var hour := 16.0
var rain := 0.0
var dusty := 0.0
var rain_fx: GPUParticles3D
var pool_lights: Array = []

var trip: Dictionary
var state := "intro"          # intro, countdown, drive, stopped_panel, park, done
var state_t := 0.0
var race := true
var trucks: Array = []
var depot_start: Dictionary
var depot_end: Dictionary
var checkpoint: Dictionary
var fuel_stations: Array = []
var vendors: Array = []
var want_repair := false
var rest: Dictionary
var fines := 0
var fuel_spent := 0
var fatigue := 0.0
var cp_state := "none"        # none, approach, waiting, talk, inspect, cleared, violation, chase
var cp_t := 0.0
var police: Dictionary = {}
var chase_t := 0.0
var rival_done_t := -1.0
var player_done_t := -1.0
var elapsed := 0.0
var lane_hold_t := 0.0
var auto_gas := false
var shot_path := ""
var shot_time := 6.0
var paused := false
var hit_cd := 0.0
var honk_cd := 0.0
var drafting := false
var last_brake := false
var busy_facility := ""
var deco_patterns := [0, 1, 2, 3, 4]
var deco_i := 0
var dock: Dictionary = {}
var park_path: Array = []
var test_mode := false
var test_log: Array = []
var test_in := {}               # الاختبارات التلقائية تتحكم بالدواسات من هنا


func _ready() -> void:
	trip = TGame.trip.duplicate(true)
	if trip.is_empty():
		trip = Contracts.default_trip()
	race = trip.get("rival", "") != "" and trip.get("mode", "delivery") == "delivery"
	hour = float(TGame.arg("hour", str(trip.get("hour", 16.5))))
	rain = 1.0 if trip.get("weather", "") == "rain" else 0.0
	dusty = 1.0 if trip.get("weather", "") == "dust" else 0.0
	shot_path = TGame.arg("shot", "")
	shot_time = float(TGame.arg("shot-time", "6"))
	auto_gas = TGame.arg("auto") != ""
	test_mode = TGame.arg("test") != "" or TGame.arg("legends-test") != ""
	_build_world()
	_spawn()
	_road_music.call_deferred()
	_build_ui()
	_setup_env()
	if ai:
		ai.bays = {}
		for f in fuel_stations:
			ai.bays[f.id] = f.bay
			ai.shop_bays[f.id] = f.shop_bay
		ai.bays[rest.id] = rest.bay
		ai.fatigue = randf_range(0.15, 0.3)
		rival.fuel = randf_range(0.3, 0.38)
	if ai:
		ai.bays = {}
		for f in fuel_stations:
			ai.bays[f.id] = f.bay
			ai.shop_bays[f.id] = f.shop_bay
		ai.bays[rest.id] = rest.bay
		ai.fatigue = randf_range(0.15, 0.3)
		rival.fuel = randf_range(0.3, 0.36)
	var skip := TGame.arg("s") != "" or TGame.arg("skipintro") != ""
	if TGame.arg("s") != "":
		_teleport(float(TGame.arg("s")), int(TGame.arg("lane", "1")))
		state = "drive"
	elif skip:
		_finish_coupling()
		state = "drive"
	else:
		_start_intro()
	if TGame.arg("park") != "":
		# للتجربة: يبدي الركن مباشرة قدام الباب
		(func():
			await get_tree().create_timer(0.3).timeout
			_finish_coupling()
			state = "drive"
			dock = depot_end.docks[2]
			player.ramp = depot_end.ramp
			player.ramp_lane = 1
			player.s = dock.s + 14.0
			player.d = depot_end.dr + 2.0
			player.v = 0.0
			for k in 30:
				pv.update(0.05)
			_start_park()).call()
	if TGame.arg("exit") != "":
		# للتجربة: ينزل للمخرج الجاي تلقائياً
		(func(): await get_tree().create_timer(0.5).timeout; player.try_take_exit()).call()
	if TGame.arg("cam") != "":
		rig.set_mode(int(TGame.arg("cam")))
		rig.blend = 1.0
	if test_mode and TGame.arg("diag") != "":
		_ramp_diag.call_deferred()
	elif test_mode:
		_run_tests.call_deferred()


# ================================================================== بناء العالم
func _build_world() -> void:
	road = Road.new()
	var feats := [[-150.0, 450.0], [S_FUEL1, S_FUEL1 + 720.0], [S_CP - 300.0, S_CP + 80.0], [S_REST, S_REST + 760.0],
		[S_FUEL2, S_FUEL2 + 720.0], [S_DEPOT - 100.0, S_DEPOT + 700.0]]
	for vs in VENDOR_S:
		feats.append([vs, vs + 460.0])
	var biome: String = trip.get("biome", "center")
	Road.far_hills = {"north": 22.0, "mountain": 70.0}.get(biome, 0.0)
	road.build(ROUTE_LEN, int(trip.get("seed", 2027)), feats)
	wb = WorldBuilder.new(road, self)
	wb.biome = biome
	fac = Facilities.new(road, wb)
	fac.city = trip.get("to", "الحلة")
	depot_start = fac.depot("dep_a", 0.0, ("ميناء أم قصر – البصرة" if trip.get("from_id", "") == "basra" else "مخازن أساطير الطرق – " + str(trip.get("from", "بغداد"))), true)
	fuel_stations.append(fac.fuel_station("fuel_1", S_FUEL1, "محطة وقود الرافدين"))
	checkpoint = fac.checkpoint(S_CP)
	rest = fac.rest_stop("rest_1", S_REST)
	fuel_stations.append(fac.fuel_station("fuel_2", S_FUEL2, "محطة وقود بابل"))
	depot_end = fac.depot("dep_b", S_DEPOT, ("ميناء أم قصر – البصرة" if trip.get("to_id", "") == "basra" else "علوة ومخازن " + str(trip.get("to", "الحلة"))), false)
	fac.landmarks(str(trip.get("from", "بغداد")), str(trip.get("to", "الحلة")), ROUTE_LEN)
	for i in VENDOR_S.size():
		vendors.append(fac.vendor_stop("vendor_%d" % i, VENDOR_S[i]))
	fac.far_side_stalls([2900.0, 5600.0, 9800.0, 12300.0])
	fac.countryside(biome, [2300.0, 4300.0, 6900.0, 9200.0, 11000.0, 12900.0] if biome != "mountain" else [4300.0, 9200.0])
	fac.scenery(biome, 5200.0, [4500.0, 12600.0] if int(trip.get("seed", 0)) % 2 == 0 else [10200.0], S_DEPOT - 900.0)
	wb.build_all()
	# لوحات المسافات وعلامات الكيلومترات
	for km in range(1, int(ROUTE_LEN / 1000.0) + 1):
		var s := km * 1000.0
		if _near_feature(s, 120.0):
			continue
		var post := Node3D.new()
		Models.box(post, Vector3(0.35, 1.0, 0.12), Vector3(0, 0.5, 0), Models.mat(Color(0.95, 0.95, 0.95)))
		Models.label(post, str(km), Vector3(0, 0.7, 0.07), 70, Color(0.05, 0.05, 0.05), Vector3.ZERO, 0.004)
		var p := road.point(s, Road.edge_right() + Road.SHOULDER + 0.8)
		p.y = wb.ground_y(s, Road.edge_right() + Road.SHOULDER + 0.8)
		post.position = p
		post.rotation.y = road.heading(s)
		Models.merge(post)
		wb.root.add_child(post)
	for s in [1800.0, 5200.0, 9800.0, 12800.0]:
		var left := int((S_DEPOT - s) / 1000.0)
		wb.sign(s, Road.edge_right() + 4.0, [[str(trip.get("to", "الحلة")) + "  " + str(left) + " كم", 120], [str(trip.get("to_latin", "HILLA")) + "  " + str(left) + " km", 90]], Color(0.05, 0.38, 0.2), 5.2, 2.6)
	traffic = Traffic.new(road, self)
	traffic.checkpoint_s = S_CP
	for f in fac.items:
		pass


func _near_feature(s: float, m: float) -> bool:
	for f in [0.0, S_FUEL1 + 260.0, S_CP, S_REST + 310.0, S_FUEL2 + 260.0, S_DEPOT, 5200.0, 4500.0, 12600.0, 10200.0]:
		if absf(s - f) < m + 300.0:
			return true
	return false


func _spawn() -> void:
	var cargo: Dictionary = Contracts.CARGO.get(trip.get("cargo", "dates"), Contracts.CARGO.dates)
	player = _make_sim(cargo, 1.0)
	# البانزين والأضرار تبقى من الرحلة اللي قبلها (تعبي وتصلح بالكراج قبل ما تطلع)
	if not test_mode:
		player.fuel = clampf(float(TGame.data.get("truck_fuel", 0.36)), 0.05, 1.0)
		player.health = clampf(float(TGame.data.get("truck_health", 1.0)), 0.2, 1.0)
	var paint := Color(TGame.data.truck_color[0], TGame.data.truck_color[1], TGame.data.truck_color[2])
	Custom.apply_sim(player)
	Models.wheel_style = str(Custom.eq("rims").get("id", "std"))
	player.nose_extra = 2.0 if int(Custom.eq("tractor").style) == 13 else 0.0
	pv = TruckVisual.new(player, road, self, Custom.paint_color(), cargo.trailer, cargo.get("load", ""), int(Custom.eq("tractor").style))
	Models.wheel_style = ""
	pv.dress()
	player.on_hit = _on_player_hit
	trucks.append(player)
	cab = Cab.new(pv.tractor.body)
	Custom.dress_cab(cab)
	if race:
		var rd: Dictionary = Contracts.RIVALS.get(trip.rival, Contracts.RIVALS.values()[0])
		rival = _make_sim(cargo, 1.0)
		rival.mode = TGame.STEER_AUTO
		ai = RivalAI.new(rival, rd.persona)
		# الملك يسوق قاطرته الذهبية بعجلات ذهب
		var king: bool = str(rd.persona) == "king"
		Models.wheel_style = "gold" if king else ""
		rv = TruckVisual.new(rival, road, self, rd.color, cargo.trailer, cargo.get("load", ""), 14 if king else 1)
		Models.wheel_style = ""
		rv.dress(Custom.RIVAL_LOOKS.get(rd.persona, Custom.RIVAL_LOOKS.calm))
		# كل فصل المنافسين تريلاتهم أقوى
		var rb: float = float(trip.get("rival_boost", 0.0))
		if rb > 0.0:
			ai.persona = ai.persona.duplicate()
			ai.persona.top = minf(float(ai.persona.top) * (1.0 + rb * 0.45), 140.0)
			rival.top_kmh = ai.persona.top
			rival.torque_nm *= 1.0 + rb
			rival.power_kw *= 1.0 + rb
		trucks.append(rival)
		player.pref_ramp_lane = 1
		rival.pref_ramp_lane = 0
		player.other = rival
		rival.other = player
	traffic.spawn_all(400.0)


func _make_sim(cargo: Dictionary, _k: float) -> TruckSim:
	var s := TruckSim.new()
	s.road = road
	s.mass_cargo = cargo.mass
	s.mass_trailer = cargo.get("trailer_mass", 6800.0)
	s.fragile = cargo.get("fragile", 0.3)
	s.cargo_high = cargo.get("high", 0.0)
	s.slosh = 1.0 if cargo.trailer == "tanker" else 0.0
	s.mode = int(TGame.setting("steer_mode", TGame.STEER_AUTO))
	s.auto_gear = bool(TGame.setting("gearbox_auto", true))
	s.fuel = 0.36
	return s


func _teleport(s: float, lane: int) -> void:
	player.ramp = {}
	player.s = s
	player.lane = lane
	player.d = Road.lane_center(lane)
	player.v = 70.0 / 3.6
	player.gear = 7
	player.reverse_t = 0.0
	pv.attached = true
	pv.reset_trailer()
	if rival:
		rival.ramp = {}
		rival.s = s + 60.0
		rival.lane = 1
		rival.d = Road.lane_center(1)
		rival.v = player.v
		rival.gear = 7
		rv.reset_trailer()
	for c in traffic.cars:
		traffic._recycle(c, player)


# ================================================================== البداية: ربط المقطورة بالمخزن
func _start_intro() -> void:
	state = "intro"
	state_t = 0.0
	var r: Dictionary = depot_start.ramp
	player.ramp = r
	player.ramp_lane = 1
	player.s = r.s_start + 22.0
	player.d = player.target_d()
	player.scripted = true
	# المقطورة واقفة ورا الرأس وتستنى
	pv.attached = false
	var tp := road.point(r.s_start + 2.0, road.ramp_d(r, r.s_start + 2.0) + Road.RAMP_LANE * 0.5)
	tp.y = road.center(r.s_start).y + 0.045
	pv.tr_node.global_transform = Transform3D(Basis(Vector3.UP, road.heading(r.s_start)), tp)
	(pv.trailer.legs as Node3D).visible = true
	if rival:
		rival.ramp = r
		rival.ramp_lane = 0
		rival.s = r.s_start + 2.0
		rival.d = rival.target_d()
		rv.reset_trailer()
	hud.say("ربط المقطورة: " + trip.get("cargo_name", ""), 3.0)


func _finish_coupling() -> void:
	var r: Dictionary = depot_start.ramp
	player.ramp = r
	player.ramp_lane = 1
	player.s = r.s_start + 2.0
	player.d = player.target_d()
	player.scripted = false
	player.v = 0.0
	pv.attached = true
	pv.reset_trailer()
	(pv.trailer.legs as Node3D).visible = false
	if rival:
		rival.ramp = r
		rival.ramp_lane = 0
		rival.s = r.s_start + 2.0
		rival.d = rival.target_d()
		rv.reset_trailer()


# ================================================================== الواجهة
func _build_ui() -> void:
	cam = Camera3D.new()
	cam.far = 2600.0
	add_child(cam)
	cam.current = true
	rig = CamRig.new(cam)
	var cl := CanvasLayer.new()
	add_child(cl)
	hud = Hud.new()
	hud.theme = TGame.theme
	cl.add_child(hud)
	hud.sim = player
	hud.rival = rival
	hud.road = road
	hud.dest_s = S_DEPOT + 460.0
	hud.features = [
		{"s": S_FUEL1 + 260.0, "kind": "fuel", "label": "وقود"},
		{"s": S_CP, "kind": "checkpoint", "label": "سيطرة"},
		{"s": S_REST + 310.0, "kind": "rest", "label": "استراحة"},
		{"s": S_FUEL2 + 260.0, "kind": "fuel", "label": "وقود"},
		{"s": S_DEPOT + 460.0, "kind": "depot", "label": ("ميناء أم قصر" if trip.get("to_id", "") == "basra" else "مخزن " + str(trip.get("to", "الحلة")))},
	]
	hud.time_left = float(trip.get("time_limit", -1.0))
	touch = TouchControls.new()
	cl.add_child(touch)
	touch.visible = TGame.is_mobile() or TGame.arg("touch") != ""
	touch.on_look = func(rel: Vector2): rig.head_look(rel)
	audio = TruckAudio.new()
	add_child(audio)


func _setup_env() -> void:
	var we := WorldEnvironment.new()
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	sky_mat = ShaderMaterial.new()
	sky_mat.shader = preload("res://truck/shaders/sky.gdshader")
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_white = 7.0
	env.glow_enabled = true
	env.glow_intensity = 0.7
	env.glow_bloom = 0.08
	env.glow_hdr_threshold = 1.1
	env.fog_enabled = true
	env.fog_sky_affect = 0.35
	env.fog_density = 0.0009
	env.ssao_enabled = not TGame.is_mobile() and int(TGame.setting("gfx", 2)) >= 2
	env.ssao_intensity = 1.4
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = int(TGame.setting("gfx", 2)) >= 1
	sun.directional_shadow_max_distance = 140.0 if not TGame.is_mobile() else 80.0
	sun.shadow_blur = 1.2
	# بدون خط بين طبقات الظل (كان يبين شريط عرضي على الطريق)
	sun.directional_shadow_blend_splits = true
	sun.directional_shadow_fade_start = 0.65
	sun.shadow_normal_bias = 1.6
	sun.shadow_bias = 0.06
	sun.light_angular_distance = 0.6 if not TGame.is_mobile() else 0.0
	add_child(sun)
	# أضواء حقيقية قريبة من اللاعب (تنقل لأقرب أعمدة إنارة بالليل)
	for i in (8 if not TGame.is_mobile() else 4):
		var o := OmniLight3D.new()
		o.omni_range = 26.0
		o.light_energy = 0.0
		o.light_color = Color(1.0, 0.82, 0.55)
		o.omni_attenuation = 1.2
		add_child(o)
		pool_lights.append(o)
	if rain > 0.0:
		rain_fx = _rain()
		add_child(rain_fx)
		wb.road_mat.set_shader_parameter("wet", 0.9)
		wb.ramp_mat.set_shader_parameter("wet", 0.9)
		wb.terrain_mat.set_shader_parameter("wet", 0.6)
	_apply_time()


func _rain() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(30, 1, 30)
	pm.direction = Vector3(0.1, -1, 0)
	pm.spread = 3.0
	pm.initial_velocity_min = 18.0
	pm.initial_velocity_max = 22.0
	pm.gravity = Vector3.ZERO
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.02, 0.55)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.75, 0.8, 0.9, 0.35)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	q.material = m
	p.draw_pass_1 = q
	p.amount = 2500 if not TGame.is_mobile() else 900
	p.lifetime = 1.2
	p.visibility_aabb = AABB(Vector3(-40, -30, -40), Vector3(80, 40, 80))
	return p


func _apply_time() -> void:
	# الشمس حسب الساعة
	var a := (hour - 6.0) / 12.0 * PI
	var elev := sin(a)
	night = clampf(1.0 - smoothstep(-0.12, 0.18, elev), 0.0, 1.0)
	var warm := 1.0 - smoothstep(0.0, 0.45, absf(elev))
	sun.rotation = Vector3(-maxf(elev, 0.06) * 1.2 - 0.05, deg_to_rad(-35.0) + a * 0.3, 0)
	sun.light_energy = lerpf(1.35, 0.06, night) * (0.75 if rain > 0.0 else 1.0)
	sun.light_color = Color(1.0, 0.96, 0.88).lerp(Color(1.0, 0.62, 0.35), warm * (1.0 - night)).lerp(Color(0.55, 0.65, 0.95), night)
	var top := Color(0.22, 0.45, 0.82).lerp(Color(0.02, 0.03, 0.08), night)
	var hor := Color(0.75, 0.8, 0.85).lerp(Color(0.95, 0.6, 0.35), warm * (1.0 - night)).lerp(Color(0.06, 0.07, 0.12), night)
	if dusty > 0.0:
		top = top.lerp(Color(0.75, 0.6, 0.4), 0.6)
		hor = hor.lerp(Color(0.85, 0.7, 0.48), 0.8)
	if rain > 0.0:
		top = top.lerp(Color(0.35, 0.37, 0.4), 0.7)
		hor = hor.lerp(Color(0.5, 0.52, 0.55), 0.7)
	sky_mat.set_shader_parameter("top_color", top)
	sky_mat.set_shader_parameter("horizon_color", hor)
	sky_mat.set_shader_parameter("ground_color", Color(0.4, 0.36, 0.3).lerp(Color(0.03, 0.03, 0.04), night))
	sky_mat.set_shader_parameter("sun_color", sun.light_color * 1.4)
	sky_mat.set_shader_parameter("stars", night)
	sky_mat.set_shader_parameter("clouds", 0.85 if rain > 0.0 else 0.15)
	sky_mat.set_shader_parameter("sun_visible", 1.0 - night)
	env.fog_light_color = hor
	env.fog_density = 0.0008 + dusty * 0.006 + rain * 0.0025 + night * 0.0004
	env.ambient_light_energy = lerpf(1.0, 0.25, night)
	env.tonemap_exposure = lerpf(1.0, 1.35, night)
	# إنارة الشارع: الأعمدة تضوي والضو يبين على الأسفلت
	wb.road_mat.set_shader_parameter("night", night)
	if WorldBuilder.lamp_head_mat:
		WorldBuilder.lamp_head_mat.emission_energy_multiplier = 6.0 * night
	var lights := night > 0.4 or rain > 0.0
	pv.lights_on = lights
	if rv:
		rv.lights_on = lights
		rv.deco_on = night > 0.4
	if night > 0.4:
		pv.deco_on = true


# ================================================================== الإدخال
func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and rig.mode == CamRig.CAB and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and not TGame.is_mobile():
		rig.head_look((e as InputEventMouseMotion).relative)


func _read_input(dt: float) -> void:
	if player.scripted or state == "park" or state == "done":
		player.in_gas = 0.0
		return
	var gas := Input.get_action_strength(TGame.act("gas"))
	if auto_gas:
		gas = 1.0
	if test_in.has("gas"):
		gas = test_in.gas
	player.in_gas = gas if state == "drive" and not paused else 0.0
	player.in_brake = test_in.get("brake", Input.get_action_strength(TGame.act("brake")))
	_stop_assist()
	player.in_ebrake = Input.is_action_pressed(TGame.act("ebrake"))
	player.in_boost = Input.is_action_pressed(TGame.act("boost"))
	player.in_steer = Input.get_action_strength(TGame.act("right")) - Input.get_action_strength(TGame.act("left"))
	if player.in_brake > 0.3 and not last_brake:
		pass
	if last_brake and player.in_brake < 0.1 and player.v < 3.0:
		audio.air_brake()
	last_brake = player.in_brake > 0.3
	if player.mode != TGame.STEER_FREE:
		# ضغطة وحدة = مسار واحد، والضغط المستمر يكمل تغيير مسارات بالتتابع
		var dir := 0
		if Input.is_action_just_pressed(TGame.act("left")):
			dir = -1
			lane_hold_t = 0.0
		elif Input.is_action_just_pressed(TGame.act("right")):
			dir = 1
			lane_hold_t = 0.0
		elif Input.is_action_pressed(TGame.act("left")) or Input.is_action_pressed(TGame.act("right")):
			lane_hold_t += dt
			if lane_hold_t > player.lane_change_time() * 0.95:
				lane_hold_t = 0.0
				dir = -1 if Input.is_action_pressed(TGame.act("left")) else 1
		if dir != 0:
			_try_lane(dir)


func _try_lane(dir: int) -> void:
	# الجزيرة بالسيطرة تمنع العبور بين ممر السيارات والتريلات
	if checkpoint.has("island") and player.s > checkpoint.island[0] - 25.0 and player.s < checkpoint.island[1] and player.ramp.is_empty():
		if (dir < 0 and player.lane == 2) or (dir > 0 and player.lane == 1):
			hud.warning("ممنوع! جزيرة السيطرة")
			return
	if dir < 0 and player.lane == 1 and absf(player.s - S_CP) < 200.0 and player.ramp.is_empty():
		hud.warning("المسار الأيسر مسدود بالصبات")
		return
	var was_ramp := player.ramp_armed
	if player.request_lane(dir) and player.ramp_armed != "" and was_ramp == "":
		hud.say("راح تنزل للمخرج الجاي ⬈", 2.0)


func _handle_actions() -> void:
	if Input.is_action_just_pressed(TGame.act("pause")):
		_toggle_pause()
	if paused:
		return
	if Input.is_action_just_pressed(TGame.act("camera")):
		rig.next()
		hud.say("الكاميرا: " + CamRig.NAMES[rig.mode], 1.2)
	if Input.is_action_just_pressed(TGame.act("cab")):
		rig.toggle_cab()
		hud.say("الكاميرا: " + CamRig.NAMES[rig.mode], 1.2)
	rig.look_back = Input.is_action_pressed(TGame.act("look_back"))
	if Input.is_action_just_pressed(TGame.act("lights")):
		pv.lights_on = not pv.lights_on
	if Input.is_action_just_pressed(TGame.act("deco")):
		pv.deco_on = not pv.deco_on
		hud.say("الإضاءة الاستعراضية: " + ("شغّالة" if pv.deco_on else "طافية"), 1.2)
	if Input.is_action_just_pressed(TGame.act("steer_mode")):
		player.mode = (player.mode + 1) % 3
		TGame.data.settings.steer_mode = player.mode
		hud.say("وضع القيادة: " + TGame.STEER_NAMES[player.mode], 1.6)
	if Input.is_action_just_pressed(TGame.act("map")):
		hud.map_open = not hud.map_open
	honk_cd -= get_process_delta_time()
	if Input.is_action_pressed(TGame.act("horn")) and honk_cd <= 0.0:
		traffic.honk_from(player)
		honk_cd = 0.35
	audio.horn = Input.is_action_pressed(TGame.act("horn"))
	if Input.is_action_just_pressed(TGame.act("horn_song")) and not Custom.has_song():
		hud.say("هورن الأغنية تشتريه من الكراج ← الهورن", 2.0)
	elif Input.is_action_just_pressed(TGame.act("horn_song")):
		if audio.play_song():
			traffic.honk_from(player)
			hud.say("🎺 هورن الأغنية!", 1.2)
	if Input.is_action_just_pressed(TGame.act("reset")) and state == "drive":
		_reset_to_road()
	if Input.is_action_just_pressed(TGame.act("interact")):
		_interact()


## موسيقى الطريق حسب المنطقة والوقت (نهار/ليل)، أوطى من موسيقى القائمة حتى يبين المحرك
const ROAD_MUSIC := {"center": "center", "south": "south", "marsh": "south", "desert": "desert", "north": "north", "mountain": "mountain"}


func _road_music() -> void:
	if test_mode or not get_parent() or not get_parent().has_method("music"):
		return
	var reg: String = ROAD_MUSIC.get(str(trip.get("biome", "center")), "center")
	var hr := float(trip.get("hour", 12.0))
	var night := hr >= 19.0 or hr < 5.5
	var order := ["night", "day"] if night else ["day", "night"]
	for tod in order:
		var f := "road_%s_%s.ogg" % [reg, tod]
		if ResourceLoader.exists("res://truck/sounds/" + f):
			get_parent().call("music", f, -5.0)
			return


func _toggle_pause() -> void:
	paused = not paused
	# وقت الإيقاف يسكت صوت المحرك والبوري والمطر وكل شي، ويرجع وقت المتابعة
	_set_quiet(paused)
	if paused:
		hud.show_panel("إيقاف مؤقت", "", [
			["متابعة", func(): _toggle_pause()],
			["إعادة الرحلة", func(): _set_quiet(false); TGame.save_game(); get_tree().reload_current_scene()],
			["القائمة الرئيسية", func(): _set_quiet(false); TGame.save_game(); get_parent().call("goto_menu")],
		])
	else:
		hud.hide_panel()


var _quiet_tw: Tween


func _set_quiet(on: bool) -> void:
	if audio:
		audio.horn = false
	if _quiet_tw:
		_quiet_tw.kill()
	var bus := AudioServer.get_bus_index("Master")
	if on:
		_quiet_tw = create_tween()
		_quiet_tw.tween_method(func(v: float): AudioServer.set_bus_volume_db(bus, v), AudioServer.get_bus_volume_db(bus), -60.0, 0.25)
		_quiet_tw.tween_callback(func(): AudioServer.set_bus_mute(bus, true))
	else:
		AudioServer.set_bus_mute(bus, false)
		AudioServer.set_bus_volume_db(bus, _master_db())


func _master_db() -> float:
	var v: float = TGame.setting("volume", 0.8)
	return linear_to_db(maxf(v, 0.001))


func _exit_tree() -> void:
	if paused:
		_set_quiet(false)


func _reset_to_road() -> void:
	if not player.ramp.is_empty():
		player.d = player.target_d()
	else:
		player.d = Road.lane_center(player.lane)
	player.d_vel = 0.0
	player.psi = 0.0
	player.v = 0.0
	pv.reset_trailer()
	hud.say("رجعت التريلة للطريق", 1.5)


# ================================================================== التفاعل: المخارج والمنشآت
func _interact() -> void:
	if hud.panel.visible:
		return
	if player.ramp.is_empty():
		var ex := player.next_exit(600.0)
		if not ex.is_empty():
			if player.lane != Road.LANES - 1:
				player.lane = Road.LANES - 1
				player.lane_dir = 1
				player.blink_t = 2.0
			player.ramp_armed = ex.id
			hud.say("راح تنزل للمخرج الجاي ⬈", 2.0)
		return
	_facility_panel()


func _facility_panel() -> void:
	if player.v > 0.8:
		return
	for f in fuel_stations:
		if player.ramp.get("id", "") == f.id and player.s > f.bay[0] and player.s < f.bay[1]:
			_fuel_panel(f)
			return
	if player.ramp.get("id", "") == rest.id and player.s > rest.bay[0] - 40.0 and player.s < rest.bay[1] + 40.0:
		_rest_panel()


func _fuel_panel(f: Dictionary) -> void:
	busy_facility = f.id
	var liters := int((1.0 - player.fuel) * player.tank_l)
	var cost := liters * 400
	var rep_cost := int((1.0 - player.health) * 150000.0)
	f.attendant.state = "walk"
	hud.show_panel(f.name, "الخزان: %d%%  •  تحتاج %d لتر\nسعر الديزل: %s لكل 10 لتر" % [int(player.fuel * 100), liters, TGame.money_str(4000)], [
		["تعبئة كاملة (" + TGame.money_str(cost) + ")", func():
			if TGame.data.money >= cost:
				TGame.data.money -= cost
				fuel_spent += cost
				player.fuel = 1.0
				hud.say("تعبّت الخزان ✓", 2.0)
			else:
				hud.say("ما عندك فلوس كافية", 2.0)
			_close_facility(f), Color(0.05, 0.45, 0.25)],
		["تعبئة + ورشة التصليح (" + TGame.money_str(cost + rep_cost) + ")", func():
			if TGame.data.money >= cost:
				TGame.data.money -= cost
				fuel_spent += cost
				player.fuel = 1.0
			want_repair = true
			hud.say("تعبّت ✓ هسه تدخل الورشة لوحدها", 2.5)
			_close_facility(f), Color(0.2, 0.3, 0.5)],
		["مواصلة الطريق", func(): _close_facility(f)],
	])


## الورشة: الميكانيكي يفحص ويصلح (التريلة واكفة جوه الورشة)
func _shop_panel(f: Dictionary) -> void:
	busy_facility = f.id + "_shop"
	var rep_cost := int((1.0 - player.health) * 150000.0)
	if f.has("mechanic"):
		f.mechanic.state = "work"
	hud.show_panel("ورشة التصليح", "حالة التريلة: %d%%\nالميكانيكي يفحص المحرك والتايرات والبريكات" % int(player.health * 100), [
		["صلّح كلشي (" + TGame.money_str(rep_cost) + ")", func():
			if TGame.data.money >= rep_cost:
				TGame.data.money -= rep_cost
				player.health = 1.0
				hud.say("صلّحوا التريلة ✓ رجعت مثل الجديدة", 2.5)
			else:
				hud.say("ما عندك فلوس كافية", 2.0)
			_close_facility({"id": f.id + "_shop"}), Color(0.2, 0.3, 0.5)],
		["فحص بس ومواصلة", func():
			hud.say("الفحص سليم، الله وياك", 2.0)
			_close_facility({"id": f.id + "_shop"})],
	])


## البسطة: أشياء بسيطة للطريق (الحب والجاي يخلونك صاحي شوية)
func _vendor_panel(vf: Dictionary) -> void:
	busy_facility = vf.id
	var buy := func(price: int, tired: float, msg: String) -> void:
		if TGame.data.money >= price:
			TGame.data.money -= price
			fatigue = maxf(fatigue - tired, 0.0)
			hud.say(msg, 2.2)
		else:
			hud.say("ما عندك فلوس كافية", 2.0)
		_close_facility({"id": vf.id})
	hud.show_panel(vf.name, "البياع: «هلا عمي، تفضل، كلشي طازة»", [
		["كيس حب ونساتل (" + TGame.money_str(1500) + ")", func(): buy.call(1500, 0.08, "حب ونساتل للطريق ✓ تكسر وتسوق"), Color(0.55, 0.4, 0.15)],
		["علبة جكاير (" + TGame.money_str(2500) + ")", func(): buy.call(2500, 0.05, "اشتريت جكاير ✓"), Color(0.4, 0.3, 0.25)],
		["رقية باردة (" + TGame.money_str(3000) + ")", func(): buy.call(3000, 0.12, "رقية باردة ✓ ترد الروح"), Color(0.15, 0.45, 0.15)],
		["استكان جاي (" + TGame.money_str(750) + ")", func(): buy.call(750, 0.15, "جاي مهيّل ✓"), Color(0.5, 0.25, 0.1)],
		["لا شكراً", func(): _close_facility({"id": vf.id})],
	])


func _close_facility(f: Dictionary) -> void:
	hud.hide_panel()
	busy_facility = ""
	served[f.get("id", "")] = true
	if f.has("attendant"):
		f.attendant.state = "idle"
	for fs in fuel_stations:
		if fs.has("mechanic"):
			fs.mechanic.state = "idle"
	TGame.save_game()


func _rest_panel() -> void:
	busy_facility = rest.id
	hud.show_panel(rest.name, "التعب: %d%%\nاستريح شوية وكمّل الطريق" % int(fatigue * 100), [
		["استكان جاي (" + TGame.money_str(1000) + ")", func():
			TGame.data.money -= 1000
			fatigue = maxf(fatigue - 0.35, 0.0)
			hud.say("جاي مهيّل ✓ التعب نزل", 2.0)
			_close_facility({"id": rest.id}), Color(0.5, 0.25, 0.1)],
		["لفة كباب وجاي (" + TGame.money_str(6000) + ")", func():
			TGame.data.money -= 6000
			fatigue = 0.0
			player.boost = 1.0
			hud.say("شبعت واسترحت ✓", 2.0)
			_close_facility({"id": rest.id}), Color(0.55, 0.2, 0.08)],
		["حفظ ومواصلة", func():
			TGame.save_game()
			hud.say("تم الحفظ ✓", 1.5)
			_close_facility({"id": rest.id})],
	])


# ================================================================== الحلقة الرئيسية
func _physics_process(dt: float) -> void:
	if paused:
		return
	state_t += dt
	match state:
		"intro":
			_intro_step(dt)
		"countdown":
			hud.countdown = 3.0 - state_t
			if state_t >= 3.0:
				hud.countdown = -1.0
				hud.big("انطلق!", 1.2)
				audio.horn = false
				state = "drive"
				state_t = 0.0
		"drive":
			elapsed += dt
			if hud.time_left > 0.0:
				hud.time_left = maxf(hud.time_left - dt, 0.0)
			fatigue = minf(fatigue + dt / 700.0, 1.0)
			player.fatigue = fatigue
		"park":
			_park_step(dt)
	_read_input(dt)
	if state == "drive" or state == "countdown":
		player.step(dt)
	if rival:
		if state == "drive":
			if not ai.cp_done and absf(rival.s - S_CP) < 300.0:
				pass
			if rival_done_t < 0.0:
				# المنافس ياخذ مخرج المخزن
				if rival.ramp.is_empty() and rival.s > S_DEPOT - 380.0 and rival.ramp_armed == "":
					rival.lane = Road.LANES - 1
					rival.ramp_armed = depot_end.ramp.id
				var was_ramp: String = rival.ramp.get("id", "")
				ai.update(dt, player, traffic, S_CP, trucks)
				# السحب الهوائي (مثل اللعبة الأصلية): ورا المنافس بنفس المسار تنسحب وتشحن التعزيز
				var gap_r: float = rival.rect_s_min() - player.rect_s_max()
				var in_draft: bool = player.ramp.is_empty() and rival.ramp.is_empty() and absf(rival.d - player.d) < 1.6 and gap_r > 2.0 and gap_r < 38.0
				player.draft = move_toward(player.draft, 1.0 if in_draft else 0.0, dt * 1.5)
				if in_draft and not drafting:
					hud.say("💨 سحب هوائي ورا المنافس! التعزيز ينشحن", 1.4)
				drafting = in_draft
				var gap_p: float = player.rect_s_min() - rival.rect_s_max()
				rival.draft = move_toward(rival.draft, 1.0 if (absf(rival.d - player.d) < 1.6 and gap_p > 2.0 and gap_p < 38.0) else 0.0, dt * 1.5)
				if ai.honk:
					traffic.honk_from(rival)
					audio.rival_honk(rival.s - player.s)
				# المنافس ما يسد عليك: إذا إنت بنفس مساره بالمحطة يتحول للمكان الثاني
				if not rival.ramp.is_empty() and rival.ramp.get("id", "") == player.ramp.get("id", "-") and rival.ramp_lane == player.ramp_lane and absf(rival.s - player.s) < 60.0 and rival.ramp.id != depot_end.ramp.id:
					rival.ramp_lane = 1 - player.ramp_lane
				var now_ramp: String = rival.ramp.get("id", "")
				if now_ramp != was_ramp and now_ramp != "":
					var why: String = {"fuel": "يعبّي بانزين", "rest": "يستريح وياكل"}.get(rival.ramp.kind, "")
					if why != "":
						hud.say("المنافس نزل للمحطة " + why + "! فرصتك تسبقه", 3.0)
				if ai.status != "":
					hud.say(ai.status, 2.5)
					ai.status = ""
				if not rival.ramp.is_empty() and rival.ramp.id == depot_end.ramp.id:
					# المنافس يركن بالمسار الخارجي حتى ما يسد الطريق عليك
					rival.ramp_lane = 1
					if rival.s > depot_end.ramp.s_end + 70.0:
						rival.in_gas = 0.0
						rival.in_brake = 1.0
						if rival.v < 0.5:
							rival_done_t = elapsed
							hud.say("المنافس وصل المخزن!", 2.5)
			else:
				rival.in_gas = 0.0
				rival.in_brake = 1.0
			rival.step(dt)
	traffic.update(dt, player, trucks)
	_collisions(dt)
	if state == "drive":
		_checkpoint_logic(dt)
		_police_logic(dt)
		_facility_logic(dt)
		_depot_logic(dt)


func _intro_step(_dt: float) -> void:
	var r: Dictionary = depot_start.ramp
	# الرأس يرجع لورا تحت المقطورة
	var t := clampf(state_t / 3.2, 0.0, 1.0)
	player.s = lerpf(r.s_start + 22.0, r.s_start + 2.0, smoothstep(0.0, 1.0, t))
	player.d = player.target_d()
	player.v = 0.0
	if state_t > 3.2 and not pv.attached:
		pv.attached = true
		pv.reset_trailer()
		audio.impact(8.0)
		hud.say("انربطت المقطورة ✓ الخراطيم والكهرباء موصولة", 2.0)
	if state_t > 4.4:
		(pv.trailer.legs as Node3D).visible = false
	if state_t > 5.0:
		player.scripted = false
		state = "countdown"
		state_t = 0.0
		if rival:
			var rd: Dictionary = Contracts.RIVALS.get(trip.rival, {})
			hud.say("المنافس: " + rd.get("name", "") + " – " + rd.get("title", ""), 3.0)


func _collisions(dt: float) -> void:
	hit_cd = maxf(hit_cd - dt, 0.0)
	for t in trucks:
		var ts: TruckSim = t
		for c in traffic.cars:
			if c.dir < 0:
				continue
			if absf(c.d - ts.d) > (c.w * 0.5 + 1.3):
				continue
			var cmin: float = c.s - c.len * 0.5
			var cmax: float = c.s + c.len * 0.5
			if cmax < ts.rect_s_min() or cmin > ts.rect_s_max():
				continue
			# صدمة: السيارة قدام التريلة
			if c.s > ts.s + 2.0:
				var dv: float = ts.v - c.v
				if dv > 0.0:
					c.v = ts.v + 1.0
					c.s = ts.rect_s_max() + c.len * 0.5 + 0.2
					ts.v -= dv * 0.12
					traffic.damage(c, dv * 3.6 * 0.3)
					if ts == player and hit_cd <= 0.0:
						ts.impact(dv * 3.6 * 0.3, 0)
						hit_cd = 0.5
			else:
				# من الجانب: تندفع للمسار الثاني
				var push := signf(c.d - ts.d)
				c.d += push * 0.15
				if ts == player and hit_cd <= 0.0:
					traffic.damage(c, 4.0)
					ts.impact(4.0, 1)
					hit_cd = 0.8
	# اللاعب ويه المنافس
	if rival:
		if absf(rival.d - player.d) < 2.6 and rival.rect_s_max() > player.rect_s_min() and rival.rect_s_min() < player.rect_s_max():
			var front := rival if rival.s > player.s else player
			var back := player if front == rival else rival
			if absf(rival.s - player.s) > 8.0:
				var dv := back.v - front.v
				if dv > 0.0:
					var avg := (back.v + front.v) * 0.5
					back.v = avg - 0.5
					front.v = avg + 0.5
					back.s = minf(back.s, front.rect_s_min() - (back.rect_s_max() - back.s) - 0.3)
					if hit_cd <= 0.0:
						player.impact(dv * 3.6 * 0.25, 2)
						hit_cd = 0.6
			else:
				var push2 := signf(player.d - rival.d)
				player.d += push2 * 0.08
				rival.d -= push2 * 0.08
				if hit_cd <= 0.0:
					player.impact(5.0, 1)
					hit_cd = 0.8


func _on_player_hit(sev: float, kind: int) -> void:
	audio.impact(sev)
	rig.shake = clampf(rig.shake + sev * 0.05, 0.0, 1.0)
	pv.shake = 1.0
	if sev > 3.0:
		pv.emit_sparks(pv.tractor_xf * Vector3(0, 1.0, -5.6 if kind == 0 else -2.0))
	if sev > 6.0:
		hud.warning("صدمة! الحمولة: %d%%" % int(player.cargo_hp * 100))


# ================================================================== السيطرة
func _checkpoint_logic(dt: float) -> void:
	var line := S_CP - 6.0
	var front := player.rect_s_max()
	cp_t += dt
	match cp_state:
		"none":
			if front > line - 400.0 and front < line:
				cp_state = "approach"
				hud.say("سيطرة قدامك: خفف واوكف عند الخط (الممر الأيمن أو الوسطي)", 3.0)
		"approach":
			if front > line - 80.0 and player.kmh() > 30.0:
				hud.warning("خفف السرعة! سيطرة")
			if player.v < 0.6 and front > line - 30.0 and front < line + 8.0:
				cp_state = "talk"
				cp_t = 0.0
				checkpoint.officer.state = "walk"
				hud.say("الشرطي جاي يمّك...", 2.0)
			elif front > line + 12.0 and player.kmh() > 8.0:
				_cp_violation()
		"talk":
			if cp_t > 2.0 and not hud.panel.visible:
				checkpoint.officer.state = "idle"
				var inspect := randf() < 0.35
				hud.show_panel("سيطرة الطريق الدولي", "الشرطي: السلام عليكم. أوراق الحمولة رجاءً.\nالحمولة: " + trip.get("cargo_name", ""), [
					["تفضل الأوراق", func():
						hud.hide_panel()
						cp_state = "inspect" if inspect else "cleared"
						cp_t = 0.0
						if inspect:
							hud.say("الشرطي: خلّي أشوف الحمولة...", 3.0)
						, Color(0.1, 0.3, 0.6)],
				])
		"inspect":
			if cp_t > 4.0:
				cp_state = "cleared"
				cp_t = 0.0
		"cleared":
			if cp_t < 0.1:
				hud.say("الشرطي: الله وياك، اتفضل ✓", 2.0)
				checkpoint.officer.state = "wave_go"
			checkpoint.arm_open = 1.0
			if front > line + 40.0:
				cp_state = "passed"
				checkpoint.arm_open = 0.0
				checkpoint.officer.state = "stop_sign"
		"passed":
			pass
	# المنافس يعبر السيطرة بعد ما يوكف
	if rival and ai.cp_done and absf(rival.rect_s_max() - line) < 30.0 and cp_state != "cleared":
		checkpoint.arm_open = 1.0
	elif rival and cp_state != "cleared" and cp_state != "talk" and not checkpoint.get("broken", false):
		checkpoint.arm_open = 0.0 if absf(player.rect_s_max() - line) < 60.0 else checkpoint.arm_open
	# الذراع المغلق يصد التريلة. إذا ضربته بسرعة ينكسر وتصير مخالفة
	if checkpoint.arm_open < 0.5 and not checkpoint.get("broken", false) and player.lane == 2 and cp_state in ["approach", "talk", "inspect"]:
		if front > line + 1.5 and front < line + 4.0:
			if player.kmh() > 15.0:
				checkpoint.broken = true
				checkpoint.arm_open = 1.0
				player.v *= 0.7
				player.impact(10.0, 0)
				fines += 15000
				_cp_violation()
			else:
				player.s = line + 1.5 - (player.rect_s_max() - player.s)
				player.v = 0.0


func _cp_violation() -> void:
	cp_state = "violation"
	fines += 25000
	TGame.data.rep = int(TGame.data.rep) - 5
	hud.warning("عبرت السيطرة بدون توقف!", 2.5)
	hud.say("سيارة شرطة تلاحقك! اوكف على اليمين", 4.0)
	# سيارة شرطة تطلع وراك
	var c := traffic._new_car(1, player.rect_s_min() - 60.0)
	c.m.root.queue_free()
	var pm := Models.car("police", Color(0.95, 0.95, 0.95))
	add_child(pm.root)
	c.m = pm
	c.kind = "police"
	c.v = player.v + 6.0
	c.v_des = 40.0
	c.lane = 1
	c.d = Road.lane_center(1)
	police = c
	chase_t = 0.0


func _police_logic(dt: float) -> void:
	if police.is_empty():
		return
	chase_t += dt
	var t := Time.get_ticks_msec() / 1000.0
	var on := fmod(t * 3.0, 1.0) < 0.5
	if police.m.siren.size() == 2:
		(police.m.siren[0] as MeshInstance3D).material_override = Models.mat(Color(1, 0.1, 0.1), 0, 0.3, 5.0 if on else 0.0)
		(police.m.siren[1] as MeshInstance3D).material_override = Models.mat(Color(0.1, 0.3, 1), 0, 0.3, 0.0 if on else 5.0)
	# تلاحقك وتوكف جنبك
	var target_s := player.s + 4.0
	police.v_des = clampf(player.v + (target_s - police.s) * 0.4, 0.0, 45.0)
	police.lane = 1 if player.lane != 1 else 0
	if chase_t > 45.0 and player.v > 3.0:
		fines += 10000
		chase_t = 0.0
		hud.warning("ما وكفت! الغرامة زادت", 2.0)
	if player.v < 0.8 and absf(police.s - player.s) < 25.0:
		var f := fines
		var pc := police
		hud.show_panel("شرطة المرور", "مخالفة: عبور السيطرة بدون توقف\nالغرامة: " + TGame.money_str(f), [
			["دفع الغرامة", func():
				hud.hide_panel()
				hud.say("دفعت الغرامة. لا تعيدها!", 2.0)
				pc.v_des = 0.0
				pc.v = 0.0, Color(0.6, 0.1, 0.08)],
		])
		police = {}
		cp_state = "passed"


# ================================================================== المنشآت والمخارج
var served := {}               # المحطات اللي خلصت خدمتها بهالنزلة


## القيادة الآلية للتوقف: بالسيطرة وبالمحطة والاستراحة يخفف ويوكف بالمكان الصح لوحده
func _stop_assist() -> void:
	if state != "drive" or not bool(TGame.setting("auto_stop", true)):
		return
	var dist := -999.0
	if player.ramp.is_empty():
		served.clear()
		want_repair = false
		var line := S_CP - 6.0
		if cp_state == "approach" and player.rect_s_max() > line - 320.0 and player.rect_s_max() < line + 2.0:
			dist = (line - 1.5) - player.rect_s_max()
	else:
		var rid: String = player.ramp.get("id", "")
		if not served.has(rid) and busy_facility == "":
			for f in fuel_stations:
				if f.id == rid:
					dist = (f.bay[0] + f.bay[1]) * 0.5 - player.s
			if rid == rest.id:
				dist = (rest.bay[0] + rest.bay[1]) * 0.5 - player.s
			for vf in vendors:
				if vf.id == rid:
					dist = (vf.bay[0] + vf.bay[1]) * 0.5 - player.s
		# بعد البانزين: إذا طلبت تصليح يمشي لوحده لورشة التصليح ويوكف بيها
		elif want_repair and not served.has(rid + "_shop") and busy_facility == "":
			for f in fuel_stations:
				if f.id == rid:
					dist = (f.shop_bay[0] + f.shop_bay[1]) * 0.5 - player.s
		# المخزن: يوكف بالمربع الأخضر قدام الباب
		if rid == depot_end.ramp.id and not dock.is_empty() and player.s > depot_end.ramp.s_end - 200.0:
			dist = float(dock.s) + 26.0 - player.rect_s_max()
	if dist < -6.0:
		return
	if dist < 0.0:
		dist = 0.0
	var v_allow := sqrt(dist * 2.0 * 1.3) + (0.0 if dist < 3.0 else 0.6)
	if player.v > v_allow:
		player.in_gas = 0.0
		player.in_brake = maxf(player.in_brake, clampf((player.v - v_allow) / 3.0 + 0.25, 0.25, 1.0))
	elif dist < 1.5:
		player.in_gas = 0.0
		player.in_brake = maxf(player.in_brake, 1.0 if player.v > 0.05 else 0.0)
		player.reverse_t = 0.0
	if Engine.get_process_frames() % 40 == 0 and dist > 3.0:
		hud.say("قيادة آلية: يخفف ويوكف بالمكان", 0.8)


func _facility_logic(_dt: float) -> void:
	# تنبيه المخرج القادم
	var ex := player.next_exit(520.0) if player.ramp.is_empty() else {}
	touch.show_interact = false
	if not ex.is_empty() and player.ramp_armed == "":
		var nm := {"fuel": "محطة الوقود والتصليح", "rest": "الاستراحة والمطعم", "depot_in": "مخزن التسليم", "vendor": "البسطة (جاي، جكاير، حب، رقي)"}.get(ex.kind, "")
		if nm != "":
			hud.prompt = ("اضغط E أو يمين للنزول إلى " if not TGame.is_mobile() else "اضغط نزول للدخول إلى ") + nm
			hud.prompt_t = 0.2
			touch.show_interact = true
	if not player.ramp.is_empty() and player.v < 0.3 and busy_facility == "" and not served.has(player.ramp.id) and not hud.panel.visible:
		# وقفت بالمكان: الخدمة تفتح لوحدها
		for f in fuel_stations:
			if player.ramp.id == f.id and player.s > f.bay[0] and player.s < f.bay[1]:
				_fuel_panel(f)
		if player.ramp.id == rest.id and player.s > rest.bay[0] - 40.0 and player.s < rest.bay[1] + 40.0:
			_rest_panel()
		for vf in vendors:
			if player.ramp.id == vf.id and player.s > vf.bay[0] - 10.0 and player.s < vf.bay[1] + 10.0:
				_vendor_panel(vf)
	# وصلت للورشة: الميكانيكي يصلح
	if not player.ramp.is_empty() and player.v < 0.3 and busy_facility == "" and want_repair and not served.has(player.ramp.id + "_shop") and not hud.panel.visible:
		for f in fuel_stations:
			if player.ramp.id == f.id and player.s > f.shop_bay[0] and player.s < f.shop_bay[1]:
				_shop_panel(f)
	if not player.ramp.is_empty() and player.v < 0.8 and busy_facility == "":
		for f in fuel_stations:
			if player.ramp.id == f.id and player.s > f.bay[0] and player.s < f.bay[1]:
				hud.prompt = "E / تفاعل: تعبئة وخدمات"
				hud.prompt_t = 0.2
				touch.show_interact = true
		if player.ramp.id == rest.id and player.s > rest.bay[0] - 40.0 and player.s < rest.bay[1] + 40.0:
			hud.prompt = "E / تفاعل: استراحة ومطعم"
			hud.prompt_t = 0.2
			touch.show_interact = true
	# فاتك مخرج المخزن
	if player.ramp.is_empty() and player.s > S_DEPOT + 520.0:
		hud.say("فاتك مخرج المخزن! رجعناك قبله", 3.0)
		_teleport(S_DEPOT - 450.0, 2)
		player.v = 12.0


func _depot_logic(_dt: float) -> void:
	if player.ramp.get("id", "") != depot_end.ramp.id:
		return
	var r: Dictionary = depot_end.ramp
	# الباب المخصص
	if dock.is_empty():
		dock = depot_end.docks[2]
		(dock.lamp as MeshInstance3D).material_override = Models.mat(Color(0.1, 1, 0.2), 0, 0.3, 3.0)
		hud.say("ادخل الساحة واوكف بالمربع الأخضر قدام الباب " + str(dock.n), 3.5)
	var zone_s: float = dock.s + 26.0
	if player.s > r.s_end - 10.0:
		hud.prompt = "اوكف قدام الباب %d (باقي %d م)" % [dock.n, int(maxf(zone_s - player.rect_s_max(), 0.0))]
		hud.prompt_t = 0.2
	if player.rect_s_max() > zone_s - 18.0 and player.rect_s_max() < zone_s + 14.0 and absf(player.v) < 0.6 and player.reverse_t < 0.3:
		_start_park()
	elif player.rect_s_max() > zone_s + 14.0:
		hud.prompt = "عبرت الباب! ارجع لورا: اضغط فرامل وانت واكف"
		hud.prompt_t = 0.2
		if player.rect_s_max() > zone_s + 60.0:
			player.v = 0.0


# ================================================================== الركن على رصيف التحميل (تلقائي)
func _start_park() -> void:
	state = "park"
	state_t = 0.0
	player.scripted = true
	player.v = 0.0
	pv.attached = false
	var dr: float = depot_end.dr
	var dock_s: float = dock.s
	# إطار الباب: u على طول الساحة، w باتجاه الرصيف (يمين)
	var o := road.point(dock_s, 0.0)
	o.y = road.center(dock_s).y + 0.045
	var u := Road.fwd_of(road.heading(dock_s))
	var w := road.right(dock_s)
	# وين محور المقطورة هسه (بالإطار المحلي)
	var axle_w: Vector3 = pv.tr_node.global_transform * Vector3(0, 0, Models.TRAILER_AXLE)
	var q0 := Vector2((axle_w - o).dot(u), (axle_w - o).dot(w))
	var tr_fwd: Vector3 = -(pv.tr_node.global_transform.basis.z)
	var h0 := Vector2(tr_fwd.dot(u), tr_fwd.dot(w)).normalized()
	# النهاية: ظهر المقطورة على الرصيف، والمقطورة عمودية عليه
	var w_end: float = dr + 37.2 - (Models.TRAILER_LEN - Models.TRAILER_AXLE)
	var q_end := Vector2(0.0, w_end)
	# المرحلة 1: يتقدم ويلف يسار (عكس الرصيف) حتى ياخذ زاوية
	var ang := deg_to_rad(38.0)
	var h1 := Vector2(cos(ang), -sin(ang))
	var q1 := Vector2(maxf(q0.x + 16.0, 26.0), q0.y - 6.0)
	var fwd := [q0, q0 + h0 * 9.0, q1 - h1 * 9.0, q1]
	# المرحلة 2: ريوس، المقطورة تدخل بظهرها للباب
	var rev := [q1, q1 - h1 * 12.0, q_end - Vector2(0, 1) * 14.0, q_end]
	park_path = [o, u, w, fwd, rev, Vector2.ZERO, 0.0, 0.0]
	hud.say("ركن على الباب %d: يتقدم ويلف، وبعدين ريوس للرصيف" % dock.n, 3.5)


static func _bez(p: Array, t: float) -> Vector2:
	var a: Vector2 = p[0]
	var b: Vector2 = p[1]
	var c: Vector2 = p[2]
	var d: Vector2 = p[3]
	var mt := 1.0 - t
	return a * mt * mt * mt + b * 3.0 * mt * mt * t + c * 3.0 * mt * t * t + d * t * t * t


## نقطة محور المقطورة واتجاهها (المقطورة ما بيها ستيرنك: تمشي على مماس مسارها)
func _park_pose(tt: float) -> Array:
	var T1 := 6.0
	var T2 := 11.0
	var reverse := tt > T1
	var pts: Array = park_path[4] if reverse else park_path[3]
	var k := clampf((tt - T1) / T2, 0.0, 1.0) if reverse else clampf(tt / T1, 0.0, 1.0)
	k = smoothstep(0.0, 1.0, k)
	var q := _bez(pts, k)
	var q2 := _bez(pts, minf(k + 0.01, 1.0))
	var qb := _bez(pts, maxf(k - 0.01, 0.0))
	var tan := (q2 - qb).normalized()
	var heading := -tan if reverse else tan
	return [q, heading, reverse]


func _park_step(_dt: float) -> void:
	var o: Vector3 = park_path[0]
	var u: Vector3 = park_path[1]
	var w: Vector3 = park_path[2]
	var tt := state_t
	var p := _park_pose(minf(tt, 17.0))
	var q: Vector2 = p[0]
	var h: Vector2 = p[1]
	var to3 := func(v: Vector2) -> Vector3: return o + u * v.x + w * v.y
	var hd3: Vector3 = (u * h.x + w * h.y).normalized()
	var axle: Vector3 = to3.call(q)
	var kp: Vector3 = axle + hd3 * Models.TRAILER_AXLE
	var tr_yaw := atan2(-hd3.x, -hd3.z)
	pv.tr_node.global_transform = Transform3D(Basis(Vector3.UP, tr_yaw), kp)
	# الرأس: محوره الخلفي (الكلّاب) يمشي باتجاه حركته، فاتجاهه = اتجاه سرعة الكلّاب
	var pn := _park_pose(minf(tt + 0.05, 17.0))
	var qn: Vector2 = pn[0]
	var hn: Vector2 = pn[1]
	var hn3: Vector3 = (u * hn.x + w * hn.y).normalized()
	var kp_n: Vector3 = to3.call(qn) + hn3 * Models.TRAILER_AXLE
	var vel := kp_n - kp
	var t_yaw: float = park_path[6]
	if vel.length() > 0.004:
		var vd := vel.normalized()
		if p[2]:
			vd = -vd
		t_yaw = atan2(-vd.x, -vd.z)
		park_path[6] = t_yaw
	elif park_path[7] == 0.0:
		t_yaw = tr_yaw
	park_path[7] = 1.0
	# حد أقصى للزاوية بين الرأس والمقطورة، وبالنهاية الرأس يتعدل ويه المقطورة
	var art := clampf(wrapf(t_yaw - tr_yaw, -PI, PI), -1.0, 1.0) * (1.0 - smoothstep(15.5, 17.0, tt))
	t_yaw = tr_yaw + art
	var t_pos := kp - Basis(Vector3.UP, t_yaw) * Vector3(0, 0, -0.3)
	pv.update(0.0, Transform3D(Basis(Vector3.UP, t_yaw), t_pos))
	player.reverse = p[2]
	if TGame.arg("parklog") != "" and state_t > 18.0:
		get_tree().quit()
	if TGame.arg("parklog") != "" and Engine.get_process_frames() % 30 == 0:
		var rear_end: Vector3 = pv.tr_node.global_transform * Vector3(0, 0, Models.TRAILER_LEN)
		print("PARK t=%.1f rev=%s q=(%.1f,%.1f) trailer_yaw=%.0f art=%.0f rear_w=%.1f rear_u=%.1f" % [state_t, str(p[2]), q.x, q.y, rad_to_deg(wrapf(tr_yaw - road.heading(dock.s), -PI, PI)), rad_to_deg(art), (rear_end - o).dot(w) - depot_end.dr, (rear_end - o).dot(u)])
	audio.blink = fmod(state_t * 2.0, 1.0) < 0.5
	audio.rpm = 900.0 + (300.0 if state_t < 17.0 else 0.0)
	audio.load = 0.3 if state_t < 17.0 else 0.0
	if absf(state_t - 6.0) < 0.05:
		audio.air_brake()
		hud.say("ريوس... 🔙", 2.0)
	if state_t > 17.2 and depot_end.forklift and not depot_end.forklift.active:
		depot_end.forklift.active = true
		audio.air_brake()
		hud.say("الفورك لفت دا ينزّل الحمولة...", 3.0)
	if state_t > 22.0 and state != "done":
		_finish_trip()


func _finish_trip() -> void:
	state = "done"
	TGame.data["truck_fuel"] = player.fuel
	TGame.data["truck_health"] = player.health
	depot_end.forklift.active = false
	player_done_t = elapsed
	var base: int = trip.get("pay", 400000)
	var cond := player.cargo_hp
	# الحمولة المتضررة تنقص الأجرة بس ما تمحيها
	var pay := int(base * (0.65 + 0.35 * cond))
	var time_bonus := 0
	var tl: float = trip.get("time_limit", -1.0)
	if tl > 0.0:
		time_bonus = int(base * 0.15) if hud.time_left > 0.0 else -int(base * 0.05)
	var race_bonus := 0
	var won := false
	if race:
		won = rival_done_t < 0.0 or player_done_t < rival_done_t
		race_bonus = int(trip.get("prize", 150000)) if won else 0
	# الغرامات ما تاخذ أكثر من ربع الأجرة، والرحلة دائماً تطلعك بربح
	var fine_paid := mini(fines, int(base * 0.25))
	fines = fine_paid
	var total := maxi(pay + time_bonus + race_bonus - fine_paid, int(base * 0.5))
	TGame.data.money = int(TGame.data.money) + total
	TGame.data.xp = int(TGame.data.xp) + int(100 + cond * 100 + (80 if won else 0))
	TGame.data.rep = int(TGame.data.rep) + (10 if won else 3) + int(cond * 5)
	TGame.data.deliveries = int(TGame.data.deliveries) + 1
	if won:
		TGame.data.wins = int(TGame.data.wins) + 1
	var ch_txt := ""
	var gifts: Array = []
	if trip.has("chapter"):
		var ci: int = int(trip.chapter)
		if won and ci == int(TGame.data.get("chapter", 0)):
			gifts = Custom.give_gifts(ci)
			TGame.data.chapter = ci + 1
			ch_txt = "\n\n" + str(Contracts.CHAPTERS[ci].outro)
			if not gifts.is_empty():
				ch_txt += "\n\n🎁 هداياك: " + Custom.gift_names(gifts)
			if ci + 1 < Contracts.CHAPTERS.size():
				ch_txt += "\n\n🔓 انفتح: " + str(Contracts.CHAPTERS[ci + 1].title) + "  (" + Contracts.route_name(Contracts.CHAPTERS[ci + 1].from, Contracts.CHAPTERS[ci + 1].to) + ")"
		elif not won:
			ch_txt = "\n\nلازم تعبر المنافس حتى تكمل القصة. طوّر تريلتك بالكراج وارجع حاول!"
	TGame.save_game()
	var m := int(elapsed) / 60
	var body := "الوقت: %d:%02d\nسلامة الحمولة: %d%%\nالأجر: %s\n" % [m, int(elapsed) % 60, int(cond * 100), TGame.money_str(pay)]
	if tl > 0.0:
		body += ("مكافأة الوقت: " if time_bonus >= 0 else "تأخير: ") + TGame.money_str(time_bonus) + "\n"
	if race:
		body += ("فزت على المنافس! الجائزة: " + TGame.money_str(race_bonus) if won else "المنافس وصل قبلك") + "\n"
	if fines > 0:
		body += "الغرامات: -" + TGame.money_str(fines) + "\n"
	body += "المجموع: " + TGame.money_str(total) + "\nرصيدك: " + TGame.money_str(int(TGame.data.money)) + ch_txt
	var btns: Array = []
	if not gifts.is_empty():
		btns.append(["🎁 ركّب الهدايا وروح للكراج", func():
			for g in gifts:
				if not (g[0] in Custom.MULTI and Custom.has_eq(g[0], g[1])):
					Custom.equip(g[0], g[1])
			TGame.save_game()
			get_parent().call("goto_garage"), Color(0.6, 0.35, 0.05)])
	btns.append_array([
		["رحلة جديدة", func(): get_parent().call("goto_contracts"), Color(0.05, 0.45, 0.25)],
		["الكراج", func(): get_parent().call("goto_garage"), Color(0.45, 0.25, 0.05)],
		["القائمة الرئيسية", func(): get_parent().call("goto_menu")],
	])
	hud.show_panel("تم التسليم ✓" if not race else ("فزت! 🏆" if won else "تم التسليم"), body, btns)
	if test_mode:
		test_log.append("DONE pay=%d won=%s" % [total, won])


# ================================================================== الرسم
func _process(dt: float) -> void:
	if state != "park":
		pv.update(dt)
	if rv:
		rv.update(dt)
	var cab_on := rig.mode == CamRig.CAB
	cab.set_visible(cab_on)
	# تصميم GLB مصمت من داخل: نخفيه بالكاميرا الداخلية حتى تبين الكابينة من الداخل
	if pv.tractor.has("glb_node"):
		(pv.tractor.glb_node as Node3D).visible = not cab_on
	touch.cab_mode = cab_on
	rig.update(dt, pv, rv)
	cab.update(dt, player, pv.tractor_xf, rain)
	fac.update(dt, night)
	# الأضواء الحقيقية القريبة بالليل
	if night > 0.2 and Engine.get_process_frames() % 20 == 0:
		var near: Array = []
		for l in fac.lamp_posts:
			var dd: float = (l.pos as Vector3).distance_squared_to(cam.global_position)
			if dd < 260.0 * 260.0:
				# أضواء المحطات والمطاعم القوية لها أولوية على أعمدة الطريق
				near.append([dd / pow(float(l.get("e", 2.2)) / 2.2, 2.0), l.pos, l])
		near.sort_custom(func(a, b): return a[0] < b[0])
		for i in pool_lights.size():
			var o: OmniLight3D = pool_lights[i]
			if i < near.size():
				o.global_position = near[i][1]
				o.light_energy = float(near[i][2].get("e", 2.2)) * night
				o.light_color = near[i][2].get("col", Color(1.0, 0.82, 0.55))
				o.omni_range = 26.0 * sqrt(float(near[i][2].get("e", 2.2)) / 2.2)
			else:
				o.light_energy = 0.0
	if rain_fx:
		rain_fx.global_position = cam.global_position + Vector3(0, 14, 0) + Road.fwd_of(cam.global_rotation.y) * 10.0
	# HUD
	hud.money = int(TGame.data.money)
	hud.fatigue = fatigue
	hud.steer_name = TGame.STEER_NAMES[player.mode]
	# الصوت
	audio.rpm = player.rpm
	audio.load = player.in_gas
	audio.screech = clampf(player.slip * 0.5, 0.0, 1.0)
	audio.inside = cab_on
	if state != "park":
		audio.blink = player.lane_dir != 0
	_handle_actions()
	if shot_path != "":
		_shot_tick()
	if TGame.arg("film") != "":
		_film_tick()


var _shot_done := false
var _film_t := 0.0
var _film_n := 0
var _film_busy := false


## وضع التصوير (--film=مجلد --every=ثواني): اللعبة تلعب وحدها رحلة كاملة وتحفظ صورة كل فترة
func _film_tick() -> void:
	auto_gas = true
	if _film_n == 0 and not _film_busy and _film_t == 0.0:
		RenderingServer.render_loop_enabled = false
	_film_t += get_process_delta_time()
	# ياخذ كل مخرج (بانزين/استراحة) لما يقرب
	if state == "drive" and player.ramp.is_empty() and player.ramp_armed == "" and Engine.get_physics_frames() % 60 == 0:
		player.try_take_exit()
	if _film_t < float(TGame.arg("every", "6")) or _film_busy:
		return
	_film_t = 0.0
	_film_busy = true
	RenderingServer.render_loop_enabled = true
	for k in 3:
		await RenderingServer.frame_post_draw
	_film_n += 1
	var fn := "%s/f%03d.png" % [TGame.arg("film"), _film_n]
	get_viewport().get_texture().get_image().save_png(fn)
	print("FILM ", fn, " s=", int(player.s), " kmh=", int(player.kmh()), " lane=", player.lane, " d=", snappedf(player.d, 0.1), " state=", state, " cp=", cp_state, " ramp=", player.ramp.get("id", ""), " fuel=", snappedf(player.fuel, 0.01), " money=", TGame.data.money)
	# بين الصور ما نرسم (أسرع بالتجربة؛ يحتاج --fixed-fps)
	RenderingServer.render_loop_enabled = false
	_film_busy = false
	if state == "done" or _film_n >= int(TGame.arg("frames", "400")):
		await get_tree().create_timer(0.5).timeout
		get_tree().quit()


func _shot_tick() -> void:
	if _shot_done:
		return
	var tnow := Time.get_ticks_msec() / 1000.0
	if TGame.arg("gtime") != "":
		tnow = float(Engine.get_process_frames()) / float(maxi(Engine.physics_ticks_per_second, 1)) if Engine.max_fps == 0 else 0.0
		tnow = state_t if state == "park" else -1.0
	if tnow > shot_time:
		_shot_done = true
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shot_path)
		print("SHOT ", shot_path, " s=", int(player.s), " kmh=", int(player.kmh()), " lane=", player.lane, " d=", snappedf(player.d, 0.1), " state=", state, " fps=", Engine.get_frames_per_second())
		var info := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		print("STATS draw_calls=", info, " prims=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
		get_tree().quit()



# ================================================================== اختبارات تلقائية (--test)
func _wait(sec: float) -> void:
	var n := int(sec * 60.0)
	for i in n:
		await get_tree().physics_frame


## زاوية المحور الطويل للموديل نسبة لخط السير (درجة)
func _yaw_of(root: Node3D) -> float:
	var sxx := 0.0
	var szz := 0.0
	var sxz := 0.0
	var pts := PackedVector3Array()
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var m: Mesh = (mi as MeshInstance3D).mesh
		if m == null or String(mi.name).to_lower().contains("wheel"):
			continue
		var xf: Transform3D = Transform3D.IDENTITY
		var n: Node = mi
		while n != root and n != null:
			xf = (n as Node3D).transform * xf
			n = n.get_parent()
		for si in m.get_surface_count():
			var a := m.surface_get_arrays(si)
			if a.is_empty():
				continue
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			for k in range(0, v.size(), maxi(1, v.size() / 600)):
				pts.append(xf * v[k])
	if pts.size() < 10:
		return 0.0
	var mx := 0.0
	var mz := 0.0
	for p in pts:
		mx += p.x
		mz += p.z
	mx /= pts.size()
	mz /= pts.size()
	for p in pts:
		sxx += (p.x - mx) * (p.x - mx)
		szz += (p.z - mz) * (p.z - mz)
		sxz += (p.x - mx) * (p.z - mz)
	return rad_to_deg(0.5 * atan2(2.0 * sxz, szz - sxx))


func _check(name: String, ok: bool, info := "") -> void:
	var line := ("PASS " if ok else "FAIL ") + name + ("  " + info if info != "" else "")
	test_log.append(line)
	print(line)


func _press(a: String, sec := 0.1) -> void:
	Input.action_press(TGame.act(a))
	await _wait(sec)
	Input.action_release(TGame.act(a))


func _teleport_player_far() -> void:
	state = "drive"
	hud.hide_panel()
	player.ramp = {}
	player.s = 1000.0
	player.lane = 1
	player.d = Road.lane_center(1)
	player.v = 0.0
	player.scripted = false
	pv.attached = true
	pv.reset_trailer()


## تشخيص: التريلة وين تمشي بالمخرج نسبة للتبليط
func _ramp_diag() -> void:
	await _wait(0.5)
	_finish_coupling()
	state = "drive"
	await _wait(0.5)
	_teleport(S_FUEL1 - 300.0, 2)
	player.v = 18.0
	player.try_take_exit()
	var r: Dictionary = {}
	for i in 60:
		test_in.gas = 0.5 if player.v < 13.0 else 0.0
		await _wait(0.5)
		if r.is_empty() and not player.ramp.is_empty():
			r = player.ramp
		if r.is_empty():
			continue
		var ss := player.s
		var head: Vector3 = pv.tractor.root.global_position
		var rear: Vector3 = pv.tr_node.global_transform * Vector3(0, 0, Models.TRAILER_AXLE + 1.3)
		var ph := road.project(head, ss)
		var pr := road.project(rear, ss - 12.0)
		var rd_h := road.ramp_d(r, ph.x)
		var rd_r := road.ramp_d(r, pr.x)
		print("DIAG s=%.0f lane=%d head_d=%.1f rampd=%.1f off=%.1f | rear_s=%.0f rear_d=%.1f rampd=%.1f off=%.1f v=%.1f onramp=%s" % [ss, player.ramp_lane, ph.y, rd_h, ph.y - rd_h, pr.x, pr.y, rd_r, pr.y - rd_r, player.v, str(not player.ramp.is_empty())])
		if player.ramp.is_empty() and i > 10:
			break
	get_tree().quit()


func _run_tests() -> void:
	await _wait(0.5)
	# 1) البداية: ربط المقطورة والعد التنازلي
	_check("intro_coupling", state == "intro" and not pv.attached)
	await _wait(5.5)
	_check("coupled", pv.attached, state)
	await _wait(3.5)
	_check("countdown_to_drive", state == "drive", state)
	# 2) البنزين يحرك التريلة فعلاً
	Input.action_press(TGame.act("gas"))
	await _wait(4.0)
	_check("gas_moves_truck", player.v > 3.0 and player.in_gas > 0.9, "v=%.1f" % player.v)
	Input.action_release(TGame.act("gas"))
	# 3) على الطريق: تغيير مسار أثناء الضغط على البنزين
	_teleport(2000.0, 1)
	Input.action_press(TGame.act("gas"))
	await _wait(0.2)
	await _press("right")
	await _wait(1.6)
	_check("lane_change_right_with_gas", player.lane == 2 and absf(player.d - Road.lane_center(2)) < 0.4, "d=%.2f" % player.d)
	# الضغط المستمر يغير عدة مسارات
	Input.action_press(TGame.act("left"))
	await _wait(2.6)
	Input.action_release(TGame.act("left"))
	await _wait(1.4)
	_check("hold_multi_lane", player.lane == 0, "lane=%d" % player.lane)
	# البقاء بين الخطوط على منعطف لمدة طويلة (استدارة آلية)
	var max_dev := 0.0
	for i in 600:
		await get_tree().physics_frame
		if player.lane_dir == 0:
			max_dev = maxf(max_dev, absf(player.d - Road.lane_center(player.lane)))
	_check("auto_steer_stays_in_lane", max_dev < 0.35, "max_dev=%.2f v=%.0f" % [max_dev, player.kmh()])
	Input.action_release(TGame.act("gas"))
	# 4) اللمس المتعدد: إصبع على البنزين + إصبع على اليمين بنفس الوقت
	_teleport(2600.0, 0)
	player.v = 10.0
	touch.visible = true
	await _wait(0.1)
	var gas_r: Rect2 = touch._rect(touch.buttons.filter(func(b): return b.id == "gas")[0])
	var right_r: Rect2 = touch._rect(touch.buttons.filter(func(b): return b.id == "right")[0])
	var t1 := InputEventScreenTouch.new()
	t1.index = 0
	t1.position = gas_r.get_center()
	t1.pressed = true
	touch._input(t1)
	await _wait(0.3)
	var t2 := InputEventScreenTouch.new()
	t2.index = 1
	t2.position = right_r.get_center()
	t2.pressed = true
	touch._input(t2)
	await _wait(0.1)
	var both := Input.is_action_pressed(TGame.act("gas")) and Input.is_action_pressed(TGame.act("right"))
	t2.pressed = false
	touch._input(t2)
	var v0 := player.v
	await _wait(1.5)
	_check("multitouch_gas_and_lane", both and player.lane == 1 and player.v > v0, "lane=%d v=%.1f" % [player.lane, player.v])
	t1.pressed = false
	touch._input(t1)
	touch.visible = TGame.is_mobile()
	# 5) النزول لمحطة البانزين والتعبئة
	_teleport(S_FUEL1 - 300.0, 2)
	player.v = 16.0
	_interact()
	var bay: Array = fuel_stations[0].bay
	var ok_ramp := false
	for i in 6000:
		await get_tree().physics_frame
		if not player.ramp.is_empty():
			ok_ramp = true
		var to_bay: float = (bay[0] + bay[1]) * 0.5 - player.s
		test_in.gas = 0.6 if player.v < 9.0 and to_bay > 30.0 else 0.0
		test_in.brake = 1.0 if to_bay < player.v * player.v / 6.0 + 3.0 else 0.0
		if player.v < 0.1 and to_bay < 12.0:
			break
	_check("take_fuel_exit", ok_ramp and player.ramp.get("id", "") == "fuel_1", "s=%.0f ramp=%s" % [player.s, player.ramp.get("id", "-")])
	_check("stopped_in_fuel_bay", player.s > bay[0] and player.s < bay[1], "s=%.0f bay=%s" % [player.s, str(bay)])
	player.fuel = 0.3
	var money0 := int(TGame.data.money)
	_fuel_panel(fuel_stations[0])
	await _wait(0.2)
	var btn: Button = null
	for c in hud.panel_box.get_children():
		if c is Button:
			btn = c
			break
	btn.pressed.emit()
	test_in.brake = 0.0
	_check("refuel", player.fuel > 0.99 and int(TGame.data.money) < money0, "money %d→%d" % [money0, int(TGame.data.money)])
	test_in.brake = 0.0
	# المحطة على جنب: التريلة واكفة برا مسار المخرج (مو بالطريق الضيق)
	var side_off: float = player.d - road.ramp_d(player.ramp, player.s)
	_check("fuel_bay_beside_ramp", side_off > 8.0, "off=%.1f" % side_off)
	# الورشة: تمشي لوحدها للورشة وتوكف، والميكانيكي يصلح
	player.health = 0.6
	want_repair = true
	var shop_open := false
	for i in 3600:
		await get_tree().physics_frame
		test_in.gas = 0.5 if player.v < 6.0 else 0.0
		if hud.panel.visible and busy_facility.ends_with("_shop"):
			shop_open = true
			break
	if shop_open:
		for c in hud.panel_box.get_children():
			if c is Button:
				(c as Button).pressed.emit()
				break
	var sb: Array = fuel_stations[0].shop_bay
	_check("workshop_repair", shop_open and player.health > 0.99 and player.s > sb[0] and player.s < sb[1], "s=%.0f bay=%s hp=%.2f" % [player.s, str(sb), player.health])
	test_in.gas = 0.0
	# يرجع للطريق
	for i in 2400:
		await get_tree().physics_frame
		test_in.gas = 0.8
		if player.ramp.is_empty():
			break
	_check("rejoin_highway", player.ramp.is_empty() and player.lane == 2, "s=%.0f" % player.s)
	# 6) السيطرة: توقف، أوراق، عبور
	_teleport(S_CP - 450.0, 2)
	player.v = 18.0
	cp_state = "none"
	var line := S_CP - 6.0
	for i in 3600:
		await get_tree().physics_frame
		var rem := line - player.rect_s_max()
		test_in.gas = 0.5 if rem > 60.0 and player.v < 14.0 else (0.25 if rem > 6.0 and player.v < 2.0 else 0.0)
		test_in.brake = clampf((player.v * player.v / maxf(rem - 3.0, 0.5)) / 6.0, 0.0, 1.0) if rem < 90.0 else 0.0
		if cp_state == "talk":
			break
	_check("checkpoint_stop", cp_state == "talk", "state=%s gap=%.1f" % [cp_state, line - player.rect_s_max()])
	await _wait(2.5)
	for c in hud.panel_box.get_children():
		if c is Button:
			(c as Button).pressed.emit()
			break
	await _wait(5.0)
	_check("checkpoint_cleared", cp_state == "cleared" and checkpoint.arm_open > 0.5, cp_state)
	test_in.brake = 0.0
	for i in 900:
		await get_tree().physics_frame
		test_in.gas = 1.0
	_check("checkpoint_passed", cp_state == "passed", cp_state)
	# 7) مخالفة: عبور السيطرة بسرعة (بدون التوقف الآلي)
	TGame.data.settings.auto_stop = false
	_teleport(S_CP - 300.0, 2)
	player.v = 20.0
	cp_state = "none"
	for i in 900:
		await get_tree().physics_frame
		test_in.gas = 1.0
		test_in.brake = 0.0
		if cp_state == "violation":
			break
	_check("checkpoint_violation_police", cp_state == "violation" and not police.is_empty(), cp_state)
	for i in 1800:
		await get_tree().physics_frame
		test_in.gas = 0.0
		test_in.brake = 1.0
		if hud.panel.visible:
			break
	_check("police_fine_panel", hud.panel.visible and fines > 0, "fines=%d" % fines)
	for c in hud.panel_box.get_children():
		if c is Button:
			(c as Button).pressed.emit()
			break
	TGame.data.settings.auto_stop = true
	checkpoint.arm_open = 0.0
	# 8) الصدمة ويه سيارة
	_teleport(4200.0, 1)
	player.v = 25.0
	var c0: Dictionary = traffic.cars[0]
	c0.dir = 1
	c0.s = player.rect_s_max() + 8.0
	c0.lane = 1
	c0.d = Road.lane_center(1)
	c0.v = 5.0
	c0.v_des = 5.0
	var hp0 := player.cargo_hp
	for i in 240:
		await get_tree().physics_frame
		test_in.gas = 1.0
		c0.lane = 1
	_check("collision_damage", player.cargo_hp < hp0, "cargo %.2f→%.2f" % [hp0, player.cargo_hp])
	c0.v_des = 25.0
	# 9) التسليم بالمخزن والركن والأجر
	_teleport(S_DEPOT - 200.0, 2)
	player.v = 14.0
	if rival:
		rival.s = S_DEPOT - 2000.0
	_interact()
	var money1 := int(TGame.data.money)
	for i in 7200:
		await get_tree().physics_frame
		if state == "park" or state == "done":
			break
		var zone: float = (dock.s + 26.0 if not dock.is_empty() else S_DEPOT + 600.0) - player.rect_s_max()
		test_in.gas = 0.5 if player.v < 10.0 and zone > 50.0 else (0.3 if player.v < 2.0 and zone > 4.0 else 0.0)
		test_in.brake = 1.0 if zone < player.v * player.v / 5.0 + 2.0 else 0.0
	_check("depot_exit_and_park", state == "park" or state == "done", "state=%s s=%.0f ramp=%s" % [state, player.s, player.ramp.get("id", "-")])
	await _wait(24.0)
	_check("delivery_paid", state == "done" and int(TGame.data.money) > money1, "money %d→%d" % [money1, int(TGame.data.money)])
	# 10) المنافس يحتاج بانزين: ينزل للمحطة، يعبّي، ويرجع للطريق
	if rival:
		rival_done_t = -1.0
		rival.ramp = {}
		rival.ramp_armed = ""
		rival.s = S_FUEL2 - 700.0
		rival.lane = 1
		rival.d = Road.lane_center(1)
		rival.v = 20.0
		rival.fuel = 0.2
		rival.scripted = false
		rv.reset_trailer()
		_teleport_player_far()
		var took := false
		var served := false
		for i in 60 * 120:
			await get_tree().physics_frame
			if rival.ramp.get("id", "") == "fuel_2":
				took = true
			if took and rival.fuel > 0.99:
				served = true
			if served and rival.ramp.is_empty():
				break
		_check("rival_takes_fuel_exit", took, "s=%.0f" % rival.s)
		_check("rival_refuels_and_returns", served and rival.ramp.is_empty(), "fuel=%.2f ramp=%s" % [rival.fuel, rival.ramp.get("id", "-")])
	# 11) المخرج بمسارين: تكدر تنتقل بينهم
	test_in = {}
	player.reverse_t = 0.0
	_teleport(S_FUEL1 - 260.0, 2)
	player.v = 14.0
	_interact()
	for i in 2400:
		await get_tree().physics_frame
		test_in.gas = 0.6 if player.v < 12.0 else 0.0
		if not player.ramp.is_empty():
			break
	await _wait(4.0)
	var d0 := player.d - road.ramp_d(player.ramp, player.s)
	var start_lane := player.ramp_lane
	player.request_lane(-1 if start_lane == 1 else 1)
	await _wait(2.5)
	var d1 := (player.d - road.ramp_d(player.ramp, player.s)) if not player.ramp.is_empty() else 0.0
	_check("ramp_has_two_lanes", player.ramp_lane != start_lane and not player.ramp.is_empty() and absf(d1 - d0) > 3.2, "dd=%.1f lane=%d" % [d1 - d0, player.ramp_lane])
	# 12) الحفظ والاسترجاع
	TGame.data.money = 777777
	TGame.save_game()
	TGame.data.money = 0
	TGame.load_game()
	_check("save_load", int(TGame.data.money) == 777777)
	# كل السيارات والقاطرات عدلة على خط السير (ما بيها ميلان)
	var bad: Array = []
	for st in [0, 1, 2, 5, 6, 7, 12, 13, 14, 15]:
		var tr := Models.tractor(Color.WHITE, st)
		var yw := _yaw_of(tr.root)
		if absf(yw) > 3.0:
			bad.append("tractor%d:%.1f" % [st, yw])
		tr.root.free()
	var seen := {}
	for kind in Models.CAR_GLB.keys():
		for i in 24:
			var rc: Dictionary = Models.car(kind)
			var code := str(rc.get("glb", ""))
			if code != "" and not seen.has(code):
				seen[code] = true
				var yw2 := _yaw_of(rc.root)
				if absf(yw2) > 3.0:
					bad.append("%s:%.1f" % [code, yw2])
			rc.root.free()
	_check("vehicles_straight", bad.is_empty() and seen.size() > 30, "%d checked, bad=%s" % [seen.size(), str(bad)])
	# سيارات الناس تنزل للمحطات والبسطات
	var visited := 0
	for c in traffic.cars:
		if c.get("rp_seen", "") != "":
			visited += 1
	_check("traffic_uses_exits", visited > 0, "cars that reached an exit=%d" % visited)
	test_in = {}
	var fails := test_log.filter(func(l): return l.begins_with("FAIL")).size()
	print("TESTS DONE: %d passed, %d failed" % [test_log.size() - fails, fails])
	get_tree().quit(1 if fails > 0 else 0)
