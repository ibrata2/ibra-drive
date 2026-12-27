class_name Cab
extends RefCounted
## داخل الكابينة: طبلون بعدادات تشتغل، مقود يدور، مقاعد، ستارة مخرّمة، مسبحة تتمرجح،
## مرايا جانبية تعرض اللي ورا فعلياً (حسب قدرة الجهاز)، ماسحات بالمطر

var root: Node3D
var wheel: Node3D
var needle_speed: Node3D
var needle_rpm: Node3D
var needle_fuel: Node3D
var needle_air: Node3D
var beads: Node3D
var beads_a := 0.0
var beads_v := 0.0
var wipers: Array = []
var wipe_t := 0.0
var mirrors: Array = []       # [{vp, cam, side}]
var gear_label: Label3D
var mirror_on := true
var frame := 0


func _init(body: Node3D) -> void:
	root = Node3D.new()
	root.name = "cab_interior"
	body.add_child(root)
	var dark := Models.mat(Color(0.1, 0.1, 0.11), 0.1, 0.7)
	var fabric := Models.mat(Color(0.32, 0.12, 0.08), 0.0, 0.95)
	var trim := Models.mat(Color(0.25, 0.22, 0.2), 0.1, 0.7)
	var gold := Models.mat(Color(1, 0.78, 0.3), 1.0, 0.25)
	# جدران داخلية (ألواح رقيقة تنشاف من الداخل) مع ترك فتحات الشبابيك
	Models.box(root, Vector3(2.36, 0.05, 2.1), Vector3(0, 1.28, -4.2), Models.mat(Color(0.18, 0.17, 0.16), 0, 0.9))
	Models.box(root, Vector3(2.3, 0.05, 2.0), Vector3(0, 3.6, -4.15), fabric)
	Models.box(root, Vector3(2.36, 2.3, 0.05), Vector3(0, 2.45, -3.12), fabric)
	for sx in [-1.0, 1.0]:
		Models.box(root, Vector3(0.05, 1.05, 2.1), Vector3(sx * 1.2, 1.82, -4.2), trim)
		Models.box(root, Vector3(0.05, 0.4, 2.1), Vector3(sx * 1.2, 3.38, -4.2), trim)
		Models.box(root, Vector3(0.05, 0.75, 1.1), Vector3(sx * 1.2, 2.75, -3.65), trim)
		# الأعمدة الأمامية
		Models.box(root, Vector3(0.12, 1.1, 0.12), Vector3(sx * 1.12, 2.78, -5.22), dark)
	Models.box(root, Vector3(2.3, 0.14, 0.14), Vector3(0, 3.3, -5.25), dark)
	Models.box(root, Vector3(2.3, 0.2, 0.12), Vector3(0, 2.22, -5.27), dark)
	# الطبلون
	Models.box(root, Vector3(2.3, 0.5, 0.55), Vector3(0, 1.82, -5.0), dark)
	Models.box(root, Vector3(0.9, 0.36, 0.06), Vector3(-0.55, 2.12, -4.8), Models.mat(Color(0.05, 0.05, 0.06), 0.2, 0.4), Vector3(-0.35, 0, 0))
	needle_speed = _gauge(Vector3(-0.75, 2.14, -4.76), Color(0.9, 0.95, 1.0))
	needle_rpm = _gauge(Vector3(-0.35, 2.14, -4.76), Color(1.0, 0.85, 0.4))
	needle_fuel = _gauge(Vector3(-0.98, 2.02, -4.78), Color(0.4, 1.0, 0.5), 0.05)
	needle_air = _gauge(Vector3(-0.12, 2.02, -4.78), Color(0.5, 0.8, 1.0), 0.05)
	gear_label = Models.label(root, "1", Vector3(-0.55, 2.02, -4.76), 48, Color(1, 0.7, 0.2), Vector3(-0.35, 0, 0), 0.002)
	gear_label.shaded = false
	# المقود (يدور مع الاستدارة)
	var col := Node3D.new()
	col.position = Vector3(-0.55, 2.28, -4.82)
	col.rotation.x = -1.05
	root.add_child(col)
	wheel = Node3D.new()
	col.add_child(wheel)
	var tm := TorusMesh.new()
	tm.inner_radius = 0.2
	tm.outer_radius = 0.24
	tm.rings = 24
	tm.ring_segments = 8
	var wm := MeshInstance3D.new()
	wm.mesh = tm
	wm.material_override = Models.mat(Color(0.08, 0.06, 0.05), 0.0, 0.6)
	wheel.add_child(wm)
	for a in [0.0, 2.1, -2.1]:
		Models.box(wheel, Vector3(0.025, 0.02, 0.2), Vector3(sin(a) * 0.1, 0, cos(a) * 0.1), gold, Vector3(0, a, 0))
	Models.cyl(wheel, 0.05, 0.04, Vector3.ZERO, gold, Vector3.ZERO, 12)
	Models.cyl(col, 0.035, 0.4, Vector3(0, -0.2, 0), dark, Vector3.ZERO, 8)
	# المقاعد
	for sx in [-0.55, 0.55]:
		Models.box(root, Vector3(0.55, 0.12, 0.55), Vector3(sx, 1.85, -3.85), fabric)
		Models.box(root, Vector3(0.55, 0.75, 0.12), Vector3(sx, 2.3, -3.55), fabric, Vector3(-0.15, 0, 0))
	# ناقل الحركة
	Models.cyl(root, 0.015, 0.45, Vector3(-0.05, 1.95, -4.35), Models.chrome(), Vector3(0.3, 0, 0), 6)
	Models.sphere(root, 0.04, Vector3(-0.05, 2.16, -4.29), gold, 8)
	# ستارة مخرّمة فوق الزجاج (زينة التريلات العراقية): صف كرات ملونة
	var cols := [Color(0.9, 0.1, 0.1), Color(1, 0.8, 0.2), Color(0.1, 0.6, 0.3), Color(0.15, 0.35, 0.9)]
	for i in 26:
		var x := -1.05 + i * 0.084
		Models.sphere(root, 0.014, Vector3(x, 3.2 - (i % 2) * 0.025, -5.2), Models.mat(cols[i % 4], 0.3, 0.4), 6)
	Models.box(root, Vector3(2.2, 0.08, 0.05), Vector3(0, 3.24, -5.2), Models.mat(Color(0.6, 0.05, 0.08), 0, 0.8))
	# المسبحة على المراية الوسطية
	var mirror := Models.box(root, Vector3(0.3, 0.09, 0.03), Vector3(0, 3.15, -5.1), Models.chrome())
	beads = Node3D.new()
	beads.position = Vector3(0.1, 3.12, -5.12)
	root.add_child(beads)
	for i in 7:
		Models.sphere(beads, 0.009, Vector3(0, -0.03 - i * 0.02, 0), Models.mat(Color(0.25, 0.1, 0.05), 0.2, 0.4), 6)
	Models.cyl(beads, 0.008, 0.04, Vector3(0, -0.19, 0), Models.mat(Color(0.95, 0.85, 0.3), 0.8, 0.3), Vector3.ZERO, 6)
	# الماسحات
	for x in [-0.6, 0.35]:
		var pv := Node3D.new()
		pv.position = Vector3(x, 2.28, -5.36)
		pv.rotation.z = -1.45
		root.add_child(pv)
		Models.box(pv, Vector3(0.02, 0.8, 0.02), Vector3(0, 0.4, 0), dark)
		wipers.append(pv)
	# المرايا الجانبية: شاشة صغيرة تعرض كاميرا لورا
	mirror_on = bool(TGame.setting("mirrors", true)) and not TGame.is_mobile()
	for sx in [-1.0, 1.0]:
		var frame_m := Models.box(body, Vector3(0.05, 0.62, 0.26), Vector3(sx * 1.6, 2.75, -5.18), Models.mat(Color(0.05, 0.05, 0.05)))
		if not mirror_on:
			continue
		var vp := SubViewport.new()
		vp.size = Vector2i(128, 288)
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		vp.msaa_3d = Viewport.MSAA_DISABLED
		root.add_child(vp)
		var mc := Camera3D.new()
		mc.fov = 34.0
		mc.far = 400.0
		vp.add_child(mc)
		var q := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(0.22, 0.58)
		q.mesh = qm
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_texture = vp.get_texture()
		m.uv1_scale = Vector3(-1, 1, 1)
		m.uv1_offset = Vector3(1, 0, 0)
		q.material_override = m
		q.position = Vector3(sx * 1.6 + (0.03 if sx < 0 else -0.03), 2.75, -5.18)
		q.rotation.y = sx * -1.35
		body.add_child(q)
		mirrors.append({"vp": vp, "cam": mc, "side": sx})
	set_visible(false)


func _gauge(pos: Vector3, col: Color, r := 0.11) -> Node3D:
	var face := Models.cyl(root, r, 0.02, pos, Models.mat(Color(0.03, 0.03, 0.04), 0.1, 0.4), Vector3(PI / 2 - 0.35, 0, 0), 20)
	face.name = "gauge"
	var ring := Models.cyl(root, r * 1.06, 0.015, pos + Vector3(0, 0, -0.003), Models.chrome(), Vector3(PI / 2 - 0.35, 0, 0), 20)
	var piv := Node3D.new()
	piv.position = pos + Vector3(0, 0, 0.015)
	piv.rotation.x = -0.35
	root.add_child(piv)
	var n := Node3D.new()
	piv.add_child(n)
	Models.box(n, Vector3(0.008, r * 0.85, 0.006), Vector3(0, r * 0.4, 0), Models.mat(col, 0, 0.3, 2.0))
	# علامات
	for i in 9:
		var a := lerpf(-2.3, 2.3, i / 8.0)
		Models.box(piv, Vector3(0.006, 0.018, 0.004), Vector3(sin(a) * r * 0.82, cos(a) * r * 0.82, -0.004), Models.mat(Color(0.85, 0.85, 0.85), 0, 0.3, 1.0), Vector3(0, 0, -a))
	return n


func set_visible(v: bool) -> void:
	root.visible = v
	for m in mirrors:
		(m.vp as SubViewport).render_target_update_mode = SubViewport.UPDATE_ALWAYS if v else SubViewport.UPDATE_DISABLED


func update(dt: float, sim: TruckSim, xf: Transform3D, rain: float) -> void:
	if not root.visible:
		return
	frame += 1
	wheel.rotation.y = -sim.steer_vis
	needle_speed.rotation.z = -lerpf(-2.3, 2.3, clampf(sim.kmh() / 140.0, 0.0, 1.0))
	needle_rpm.rotation.z = -lerpf(-2.3, 2.3, clampf(sim.rpm / 2800.0, 0.0, 1.0))
	needle_fuel.rotation.z = -lerpf(-1.2, 1.2, sim.fuel)
	needle_air.rotation.z = -lerpf(-1.2, 1.2, 0.8 + sin(Time.get_ticks_msec() / 2000.0) * 0.05)
	gear_label.text = str(sim.gear)
	# المسبحة: بندول يتأثر بالتسارع والمنعطفات
	var a_lat := sim.v * sim.v * sim.road.curvature(sim.s) + sim.d_vel * 0.6
	beads_v += (-beads_a * 18.0 - beads_v * 1.2 + a_lat * 0.12) * dt
	beads_a += beads_v * dt
	beads.rotation.z = beads_a
	beads.rotation.x = clampf((sim.in_brake - sim.in_gas * 0.3) * 0.3, -0.4, 0.4)
	# الماسحات بالمطر
	if rain > 0.05:
		wipe_t += dt * 2.4
		var w := (sin(wipe_t) * 0.5 + 0.5) * 1.6
		for i in wipers.size():
			(wipers[i] as Node3D).rotation.z = -1.45 + w
	# المرايا (كل فريمين حتى ما يثكل)
	for m in mirrors:
		var c: Camera3D = m.cam
		var pos := xf * Vector3(m.side * 1.6, 2.75, -5.1)
		var look := xf * Vector3(m.side * 3.5, 2.0, 25.0)
		c.global_transform = Transform3D(Basis.looking_at(look - pos, Vector3.UP), pos)
		(m.vp as SubViewport).render_target_update_mode = SubViewport.UPDATE_ALWAYS if frame % 2 == 0 else SubViewport.UPDATE_DISABLED
