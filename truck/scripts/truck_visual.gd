class_name TruckVisual
extends RefCounted
## يرسم التريلة من حالة TruckSim: الرأس، المقطورة (تتأخر خلف الرأس بشكل طبيعي)،
## ميلان الجسم، اهتزاز التعليق، دوران العجلات، الأضواء، الإشارات، الزينة، الدخان

const DecoShader := preload("res://truck/shaders/deco.gdshader")

var sim: TruckSim
var road: Road
var root: Node3D
var tractor: Dictionary
var trailer: Dictionary
var tr_node: Node3D
var axle_pos := Vector3.ZERO     # موقع محاور المقطورة (يتبع نقطة الربط)
var has_trailer := true
var roll := 0.0
var roll_v := 0.0
var pitch := 0.0
var bounce_t := 0.0
var spin := 0.0
var lights_on := false
var deco_on := false
var deco_pattern := 1
var deco_color := Color(0.2, 0.65, 1.0)
var extra_deco: Array = []      # مصابيح الزينة اللي ركبتها من المحل
var trailer_kind := ""
var deco_mat: ShaderMaterial
var head_l: Array = []
var smoke: GPUParticles3D
var dust: GPUParticles3D
var sparks: GPUParticles3D
var tractor_xf := Transform3D.IDENTITY
var trailer_xf := Transform3D.IDENTITY
var trailer_yaw_rel := 0.0
var shake := 0.0
var attached := true


func _init(s: TruckSim, r: Road, parent: Node3D, paint: Color, trailer_kind: String, cargo: String, style := 0) -> void:
	sim = s
	road = r
	root = Node3D.new()
	parent.add_child(root)
	tractor = Models.tractor(paint, style)
	root.add_child(tractor.root)
	tr_node = Node3D.new()
	root.add_child(tr_node)
	set_trailer(trailer_kind, cargo)
	deco_mat = ShaderMaterial.new()
	deco_mat.shader = DecoShader
	_apply_deco_mat()
	# مصابيح أمامية حقيقية
	for sx in [-0.95, 0.95]:
		var sl := SpotLight3D.new()
		sl.position = Vector3(sx, 1.05, -5.7)
		sl.spot_range = 85.0
		sl.spot_angle = 34.0
		sl.spot_attenuation = 0.6
		sl.spot_angle_attenuation = 1.6
		sl.light_energy = 0.0
		sl.light_color = Color(1, 0.96, 0.86)
		sl.rotation.x = -0.06
		sl.shadow_enabled = not TGame.is_mobile() and sx < 0.0
		(tractor.body as Node3D).add_child(sl)
		head_l.append(sl)
	smoke = _particles(Color(0.25, 0.25, 0.27, 0.5), 0.35, 1.6, 40)
	(tractor.body as Node3D).add_child(smoke)
	smoke.position = tractor.exhaust + Vector3(0, 0.1, 0)
	dust = _particles(Color(0.7, 0.6, 0.45, 0.35), 1.6, 2.2, 60)
	root.add_child(dust)
	sparks = _sparks()
	root.add_child(sparks)


func set_trailer(kind: String, cargo: String) -> void:
	trailer_kind = kind
	for c in tr_node.get_children():
		c.queue_free()
	has_trailer = kind != ""
	if not has_trailer:
		trailer = {}
		return
	trailer = Models.trailer(kind, cargo)
	tr_node.add_child(trailer.root)
	_apply_deco_mat()


func _apply_deco_mat() -> void:
	if deco_mat == null:
		return
	var i := 0
	var all: Array = tractor.deco.duplicate()
	if not trailer.is_empty():
		all.append_array(trailer.deco)
	for x in extra_deco:
		if is_instance_valid(x):
			all.append(x)
	for d in all:
		var mi: MeshInstance3D = d
		mi.material_override = deco_mat
		mi.set_instance_shader_parameter("idx", float(i))
		i += 1


func _particles(col: Color, size: float, life: float, amount: int) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 25.0
	pm.initial_velocity_min = 0.6
	pm.initial_velocity_max = 1.6
	pm.gravity = Vector3(0, 0.4, 0)
	pm.damping_min = 0.4
	pm.damping_max = 0.9
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.4))
	curve.add_point(Vector2(1, 1.0))
	var ct := CurveTexture.new()
	ct.curve = curve
	pm.scale_curve = ct
	var g := Gradient.new()
	g.set_color(0, Color(col.r, col.g, col.b, col.a))
	g.set_color(1, Color(col.r, col.g, col.b, 0.0))
	var gt := GradientTexture1D.new()
	gt.gradient = g
	pm.color_ramp = gt
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	var rg := Gradient.new()
	rg.set_color(0, Color(1, 1, 1, 1))
	rg.set_color(1, Color(1, 1, 1, 0))
	var rt := GradientTexture2D.new()
	rt.gradient = rg
	rt.fill = GradientTexture2D.FILL_RADIAL
	rt.fill_from = Vector2(0.5, 0.5)
	rt.fill_to = Vector2(0.5, 0.0)
	m.albedo_texture = rt
	q.material = m
	p.draw_pass_1 = q
	p.amount = amount
	p.lifetime = life
	p.local_coords = false
	p.amount_ratio = 0.0
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-30, -10, -30), Vector3(60, 30, 60))
	return p


func _sparks() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 70.0
	pm.initial_velocity_min = 3.0
	pm.initial_velocity_max = 9.0
	pm.gravity = Vector3(0, -9.8, 0)
	pm.color = Color(1, 0.7, 0.25)
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.06, 0.06)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(1, 0.75, 0.3)
	m.emission_enabled = true
	m.emission = Color(1, 0.6, 0.2)
	m.emission_energy_multiplier = 4.0
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	q.material = m
	p.draw_pass_1 = q
	p.amount = 60
	p.lifetime = 0.6
	p.one_shot = true
	p.explosiveness = 0.9
	p.emitting = false
	p.local_coords = false
	return p


func emit_sparks(at: Vector3) -> void:
	sparks.global_position = at
	sparks.restart()
	sparks.emitting = true


func reset_trailer() -> void:
	var xf := _tractor_transform()
	axle_pos = xf * Vector3(0, 0, Models.TRAILER_AXLE - 0.3)


func _tractor_transform() -> Transform3D:
	var p := road.point(sim.s, sim.d)
	var pf := road.point(sim.s + TruckSim.WHEELBASE, sim.d)
	p.y = road.height_at(sim.s, sim.d)
	pf.y = road.height_at(sim.s + TruckSim.WHEELBASE, sim.d)
	if not sim.ramp.is_empty():
		p.y = road.center(sim.s).y + 0.045
		pf.y = road.center(sim.s + TruckSim.WHEELBASE).y + 0.045
	var yaw := road.heading(sim.s) - sim.psi
	var fwd := Road.fwd_of(yaw)
	var up := Vector3.UP
	var pit := atan2(pf.y - p.y, TruckSim.WHEELBASE)
	var b := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pit)
	return Transform3D(b, p)


func update(dt: float, override: Variant = null) -> void:
	var xf: Transform3D
	if override is Transform3D:
		xf = override
	else:
		xf = _tractor_transform()
	tractor_xf = xf
	(tractor.root as Node3D).global_transform = xf
	# ميلان الجسم مع التسارع الجانبي والاهتزاز (نابض مخمّد)
	var a_lat := sim.v * sim.v * road.curvature(sim.s) + sim.d_vel * 0.0
	var target_roll := clampf(-a_lat * 0.012 - sim.d_vel * 0.018, -0.09, 0.09) * (1.0 + sim.cargo_high * 0.5)
	roll_v += ((target_roll - roll) * 40.0 - roll_v * 7.0) * dt
	roll += roll_v * dt
	bounce_t += dt * (1.0 + sim.v * 0.12)
	var rough := 0.004 + sim.offroad * 0.03 + shake * 0.02
	var bob := (sin(bounce_t * 9.3) * 0.5 + sin(bounce_t * 13.7) * 0.5) * rough * clampf(sim.v / 8.0, 0.0, 1.0)
	var acc_pitch := clampf(-(sim.in_brake - sim.in_gas * 0.3) * 0.012, -0.02, 0.02)
	pitch = lerpf(pitch, acc_pitch, clampf(dt * 3.0, 0.0, 1.0))
	var body: Node3D = tractor.body
	body.rotation = Vector3(pitch + bob * 0.5, 0, roll)
	body.position.y = bob
	shake = maxf(shake - dt * 2.0, 0.0)
	# العجلات
	spin += sim.v * dt / TruckSim.WHEEL_R
	for w in tractor.wheels:
		(w.get_node("spin") as Node3D).rotation.x = -spin
	for w in tractor.front_wheels:
		(w as Node3D).rotation.y = sim.steer_vis * 0.18
	# المقطورة: نقطة الربط على الرأس، والمحاور تتبعها بمسافة ثابتة (تأخر طبيعي بالمنعطفات)
	if has_trailer and attached:
		var hitch := xf * Vector3(0, 0, -0.3)
		var dir := axle_pos - hitch
		dir.y = 0.0
		var L := Models.TRAILER_AXLE
		if dir.length() < 0.1 or dir.length() > L * 1.5:
			dir = xf.basis.z
		axle_pos = hitch + dir.normalized() * L
		var sd := road.project(axle_pos, sim.s - L)
		axle_pos.y = road.height_at(sd.x, sd.y)
		if not sim.ramp.is_empty() or sim.scripted:
			axle_pos.y = road.center(sd.x).y + 0.045
		var back := (axle_pos - hitch)
		var yaw_t := atan2(back.x, back.z)
		var hy := hitch.y - xf.origin.y
		var tb := Basis(Vector3.UP, yaw_t) * Basis(Vector3.RIGHT, -atan2(axle_pos.y - hitch.y + hy * 0.0, L))
		trailer_xf = Transform3D(tb, Vector3(hitch.x, xf.origin.y, hitch.z))
		tr_node.global_transform = trailer_xf
		var tbody: Node3D = trailer.body
		tbody.rotation = Vector3(0, 0, roll * 1.2 + sim.slosh_amount() * 0.3)
		trailer_yaw_rel = wrapf(yaw_t - (xf.basis.get_euler().y), -PI, PI)
		for w in trailer.wheels:
			(w.get_node("spin") as Node3D).rotation.x = -spin
		(trailer.legs as Node3D).visible = sim.scripted and sim.v < 0.01 and false
	# الأضواء
	var night_k := 1.0 if lights_on else 0.0
	for l in head_l:
		(l as SpotLight3D).light_energy = 22.0 * night_k
	for l in tractor.lights:
		(l as MeshInstance3D).material_override = Models.mat(Color(1, 0.97, 0.85), 0, 0.2, 4.0 if lights_on else 0.6)
	var braking := sim.in_brake > 0.05 or sim.in_ebrake
	var tail := Models.mat(Color(0.9, 0.05, 0.03), 0, 0.3, 5.0 if braking else (1.2 if lights_on else 0.2))
	for b in tractor.brake:
		(b as MeshInstance3D).material_override = tail
	if has_trailer:
		for b in trailer.brake:
			(b as MeshInstance3D).material_override = tail
	var t := Time.get_ticks_msec() / 1000.0
	var blink_on := fmod(t * 1.6, 1.0) < 0.5
	var bm_on := Models.mat(Color(1, 0.55, 0.05), 0, 0.3, 4.0)
	var bm_off := Models.mat(Color(1, 0.55, 0.05), 0, 0.3, 0.0)
	for b in tractor.blink_l:
		(b as MeshInstance3D).material_override = bm_on if (sim.lane_dir < 0 and blink_on) else bm_off
	for b in tractor.blink_r:
		(b as MeshInstance3D).material_override = bm_on if (sim.lane_dir > 0 and blink_on) else bm_off
	deco_mat.set_shader_parameter("on", 1.0 if deco_on else 0.0)
	deco_mat.set_shader_parameter("pattern", deco_pattern)
	deco_mat.set_shader_parameter("base_color", deco_color)
	# الدخان والغبار
	smoke.amount_ratio = clampf(0.15 + sim.in_gas * 0.7 + (0.5 if sim.in_boost else 0.0), 0.0, 1.0) if not sim.scripted else 0.1
	var dusty := clampf(sim.offroad * 1.5 + sim.slip * 0.4, 0.0, 1.0) * clampf(sim.v / 6.0, 0.0, 1.0)
	dust.amount_ratio = dusty
	dust.global_position = xf * Vector3(0, 0.4, 1.0)


## يلبّس التريلة زينتها: look فارغ = زينة اللاعب من الكراج
func dress(look: Dictionary = {}) -> void:
	extra_deco = Custom.dress(tractor, trailer, trailer_kind, look)
	_apply_deco_mat()
	var lamps: Dictionary = Custom.part("lamps", str(look.get("lamps", Custom.data().equip.lamps)))
	var lc: Array = lamps.col
	deco_color = Color(lc[0], lc[1], lc[2])
	deco_pattern = 4 if lamps.get("rainbow", false) else (int(Custom.eq("led").pattern) if look.is_empty() else 3)
	if look.is_empty() and tractor.has("glb_node"):
		var pid := str(Custom.data().equip.paint)
		if pid != "red":
			var pp := Custom.part("paint", pid)
			var c: Array = pp.col
			Custom.repaint(tractor.glb_node, Color(c[0], c[1], c[2]), float(pp.get("metal", 0.3)))
