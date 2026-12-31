class_name Models
extends RefCounted
## مجسمات إجرائية مؤقتة (لحد ما توصل تصاميم GLB من المطور):
## رأس تريلة مزيّن، مقطورات حسب الحمولة، سيارات الشارع العراقي، شخصيات، أغراض الطريق
## إذا موجود ملف بنفس الاسم بمجلد models/ (مثل head_03_old.glb) ينستخدم بداله تلقائياً

static var _mats := {}


static func mat(c: Color, metal := 0.0, rough := 0.7, emis := 0.0) -> StandardMaterial3D:
	var key := "%s|%.2f|%.2f|%.2f" % [c.to_html(), metal, rough, emis]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.metallic = metal
	m.roughness = rough
	if emis > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = emis
	if c.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mats[key] = m
	return m


static func chrome() -> StandardMaterial3D:
	return mat(Color(0.86, 0.87, 0.9), 1.0, 0.12)


static func glass() -> StandardMaterial3D:
	var k := "glass"
	if _mats.has(k):
		return _mats[k]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.08, 0.11, 0.14, 0.82)
	m.metallic = 0.6
	m.roughness = 0.05
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mats[k] = m
	return m


static func box(parent: Node3D, size: Vector3, pos: Vector3, m: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.material_override = m
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


static func cyl(parent: Node3D, r: float, h: float, pos: Vector3, m: Material, rot := Vector3.ZERO, seg := 16, r2 := -1.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = r if r2 < 0.0 else r2
	c.bottom_radius = r
	c.height = h
	c.radial_segments = seg
	c.rings = 1
	mi.mesh = c
	mi.material_override = m
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


static func sphere(parent: Node3D, r: float, pos: Vector3, m: Material, seg := 10) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = seg
	sm.rings = seg / 2
	mi.mesh = sm
	mi.material_override = m
	mi.position = pos
	parent.add_child(mi)
	return mi


static func label(parent: Node3D, text: String, pos: Vector3, size := 64, col := Color.WHITE, rot := Vector3.ZERO, px := 0.01) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = TGame.font_black
	l.font_size = size
	l.pixel_size = px
	l.modulate = col
	l.outline_size = 0
	l.position = pos
	l.rotation = rot
	l.shaded = true
	l.double_sided = false
	parent.add_child(l)
	return l


## أغراض جاهزة (Poly Haven, CC0) من مجلد models/props
static var _props := {}


static func prop(name: String) -> Node3D:
	var p := "res://truck/models/props/" + name + ".glb"
	if not ResourceLoader.exists(p):
		# نفس موديلات IBRA DRIVE (ما ننسخها مرتين)
		p = "res://models/" + name + ".glb"
	if not _props.has(name):
		_props[name] = load(p) if ResourceLoader.exists(p) else null
	var ps: PackedScene = _props[name]
	return ps.instantiate() if ps else null


static var _pmesh := {}


## كل أجزاء الموديل بمجسم واحد (حتى المتعدد الأجزاء مثل الشجرة) للرسم الجماعي
static func prop_mesh(name: String) -> Mesh:
	if _pmesh.has(name):
		return _pmesh[name]
	var n := prop(name)
	if n == null:
		return null
	var out := ArrayMesh.new()
	var stack: Array = [[n, Transform3D.IDENTITY]]
	while not stack.is_empty():
		var it: Array = stack.pop_back()
		var c: Node = it[0]
		var xf: Transform3D = it[1]
		if c is Node3D:
			xf = xf * (c as Node3D).transform if c != n else Transform3D.IDENTITY
		if c is MeshInstance3D and (c as MeshInstance3D).mesh:
			var m: Mesh = (c as MeshInstance3D).mesh
			for i in m.get_surface_count():
				var arr := m.surface_get_arrays(i)
				var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
				for k in v.size():
					v[k] = xf * v[k]
				arr[Mesh.ARRAY_VERTEX] = v
				if arr[Mesh.ARRAY_NORMAL] != null:
					var nn: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
					for k in nn.size():
						nn[k] = (xf.basis * nn[k]).normalized()
					arr[Mesh.ARRAY_NORMAL] = nn
				arr[Mesh.ARRAY_TANGENT] = null
				# الموديلات المربوطة بعظام: نشيل بيانات العظام لأن القطعة ثابتة
				arr[Mesh.ARRAY_BONES] = null
				arr[Mesh.ARRAY_WEIGHTS] = null
				for ca in [Mesh.ARRAY_CUSTOM0, Mesh.ARRAY_CUSTOM1, Mesh.ARRAY_CUSTOM2, Mesh.ARRAY_CUSTOM3]:
					arr[ca] = null
				var before := out.get_surface_count()
				out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
				if out.get_surface_count() == before:
					continue
				var mt := (c as MeshInstance3D).get_surface_override_material(i)
				out.surface_set_material(out.get_surface_count() - 1, mt if mt else m.surface_get_material(i))
		for ch in c.get_children():
			stack.append([ch, xf])
	n.free()
	_pmesh[name] = out if out.get_surface_count() > 0 else null
	return _pmesh[name]


static func try_glb(file: String) -> Node3D:
	var p := "res://truck/models/" + file
	if not ResourceLoader.exists(p):
		# داخل IBRA DRIVE: نفس التصاميم موجودة بمجلد مجسماته فما نكررها
		p = "res://" + "models/" + file.get_file()
	if ResourceLoader.exists(p):
		var ps: PackedScene = load(p)
		if ps:
			return ps.instantiate()
	return null


## إعدادات تركيب تصاميم GLB (الاتجاه والطول الحقيقي ومكان الواجهة)
const GLB_FIT := {
	"T01.glb": {"flip": true, "len": 6.9, "front": -5.75},
	"T05.glb": {"flip": true, "len": 6.6, "front": -5.7, "zones": true},
	"T06.glb": {"flip": true, "len": 6.5, "front": -5.75, "own_wheels": true, "yaw_fix": true},
	"T07.glb": {"flip": true, "len": 8.2, "front": -5.75, "own_wheels": true},
	# تصاميم إبراهيم (بالحجم الحقيقي، واجهتها +Z): مكان العجلات مقاس من فتحات الرفارف نفسها
	"H02.glb": {"flip": true, "len": 6.76, "front": -5.75, "wheels": {"f": -4.05, "r": [-1.05, 0.25]}},
	"H03.glb": {"flip": true, "len": 8.77, "front": -7.75, "wheels": {"f": -6.45, "r": [-0.8, 0.4]}},
	"H04.glb": {"flip": true, "len": 7.09, "front": -5.75, "wheels": {"f": -3.75, "r": [-0.7, 0.55]}},
	"H05.glb": {"flip": true, "len": 6.76, "front": -5.75, "wheels": {"f": -4.05, "r": [-1.05, 0.25]}},
}

## عجلات الزينة: "gold" = عجلة الديكوترا الذهبية (W3) لتريلة اللاعب
static var wheel_style := ""


## يحجّم مجسم GLB على طول محدد ويقعده على الأرض والواجهة باتجاه -Z
static func fit_glb(n: Node3D, length: float, front_z: float, flip := false) -> Node3D:
	var root := Node3D.new()
	root.add_child(n)
	if flip:
		n.rotation.y = PI
	var ab := _aabb(n, n.transform)
	if ab.size.length() < 0.001:
		return root
	var sc := length / maxf(ab.size.z, ab.size.x)
	n.scale = Vector3.ONE * sc
	ab = _aabb(n, n.transform)
	n.position += Vector3(-(ab.position.x + ab.size.x * 0.5), -ab.position.y, front_z - ab.position.z)
	return root


static func _aabb(n: Node, xf: Transform3D) -> AABB:
	var out := AABB()
	var first := true
	if n is MeshInstance3D and n.mesh:
		out = xf * n.mesh.get_aabb()
		first = false
	for c in n.get_children():
		if c is Node3D:
			var a := _aabb(c, xf * c.transform)
			if a.size != Vector3.ZERO:
				out = a if first else out.merge(a)
				first = false
	return out


# ================================================================== العجلات
static func wheel(r: float, w: float, dual := false) -> Node3D:
	var root := Node3D.new()
	var spin := Node3D.new()
	spin.name = "spin"
	root.add_child(spin)
	if wheel_style == "gold":
		var gg := try_glb("deco/W3.glb")
		if gg:
			# عجلة الديكوترا الذهبية (تصميمك): محورها على X، قطرها 1.05 م
			var offs2 := [0.0] if not dual else [-w * 0.55, w * 0.55]
			for o in offs2:
				var gi2 := gg if o == offs2[0] else try_glb("deco/W3.glb")
				var k := r * 2.0 / 1.05
				gi2.scale = Vector3(k, k, k)
				# الوجه الذهبي للبرة (اليمين واليسار)
				gi2.position = Vector3(o, 0, 0)
				spin.add_child(gi2)
			return root
	var g := try_glb("wheel_01.glb")
	if g:
		# عجلة التريلة الحقيقية (تصميمك): محورها على X
		var offs := [0.0] if not dual else [-w * 0.55, w * 0.55]
		for o in offs:
			var gi := g if o == offs[0] else try_glb("wheel_01.glb")
			gi.rotation.y = PI / 2
			var f := fit_glb(gi, r * 2.0, -r)
			f.position = Vector3(o, -r, 0)
			spin.add_child(f)
		return root
	var tire := mat(Color(0.07, 0.07, 0.075), 0.0, 0.92)
	var rim := chrome()
	var hub := mat(Color(0.25, 0.25, 0.27), 0.7, 0.4)
	var off := [0.0] if not dual else [-w * 0.55, w * 0.55]
	for o in off:
		cyl(spin, r, w, Vector3(o, 0, 0), tire, Vector3(0, 0, PI / 2), 20)
		cyl(spin, r * 0.62, w + 0.02, Vector3(o, 0, 0), rim, Vector3(0, 0, PI / 2), 16)
		cyl(spin, r * 0.25, w + 0.06, Vector3(o, 0, 0), hub, Vector3(0, 0, PI / 2), 10)
		# صواميل حتى يبين الدوران
		for i in 8:
			var a := TAU * i / 8.0
			box(spin, Vector3(w + 0.08, 0.035, 0.035), Vector3(o, sin(a) * r * 0.4, cos(a) * r * 0.4), hub)
	merge(spin)
	return root


# ================================================================== رأس التريلة
## الأصل = نص المحور الخلفي على الأرض، الواجهة باتجاه -Z
static func tractor(paint: Color, style := 0) -> Dictionary:
	var root := Node3D.new()
	var body := Node3D.new()
	body.name = "body"
	root.add_child(body)
	var res := {"root": root, "body": body, "wheels": [], "front_wheels": [], "lights": [], "deco": [], "brake": [], "blink_l": [], "blink_r": [], "exhaust": Vector3(1.05, 3.7, -2.9)}
	# تصاميم المطور (GLB): T01 قاطرة الرافدين للاعب، والباقي لما توصل
	var files: Array = [["T01.glb", "head_03_old.glb"], ["head_01_legend.glb", "T02.glb"], ["head_05_king.glb", "T03.glb"]][clampi(style, 0, 2)]
	if style == 5:
		files = ["T05.glb"]
	elif style == 6:
		files = ["T06.glb"]
	elif style == 7:
		files = ["T07.glb"]
	elif style >= 12 and style <= 15:
		files = ["H0%d.glb" % (style - 10)]
	var g: Node3D = null
	var gfile := ""
	for f in files:
		g = try_glb(f)
		if g:
			gfile = f
			break
	var paint_m := mat(paint, 0.55, 0.32)
	var dark := mat(Color(0.08, 0.08, 0.09), 0.3, 0.6)
	var frame_m := mat(Color(0.12, 0.12, 0.13), 0.5, 0.5)
	if g:
		var cfg: Dictionary = GLB_FIT.get(gfile, {})
		if cfg.get("yaw_fix", false):
			# الموديل مخزون مايل بزاوية: نعدله حتى طوله يصير على خط السير
			var hold := Node3D.new()
			g.rotation.y += _yaw_fix(g)
			hold.add_child(g)
			g = hold
		var fitted := fit_glb(g, cfg.get("len", 6.4), cfg.get("front", -5.4), cfg.get("flip", false))
		body.add_child(fitted)
		res.glb = true
		res.glb_node = fitted
		if cfg.get("zones", false):
			paint_zones(fitted, paint)
	else:
		# الشاصي
		box(body, Vector3(0.9, 0.3, 6.6), Vector3(0, 0.95, -1.9), frame_m)
		# الكابينة (كاب أوفر)
		box(body, Vector3(2.48, 2.05, 2.25), Vector3(0, 2.2, -4.2), paint_m)
		box(body, Vector3(2.4, 0.5, 2.1), Vector3(0, 3.45, -4.15), paint_m)
		# سقف عالي (سليبر)
		box(body, Vector3(2.3, 0.35, 1.6), Vector3(0, 3.85, -3.9), paint_m)
		# الزجاج الأمامي والجانبي
		box(body, Vector3(2.2, 0.95, 0.06), Vector3(0, 2.75, -5.33), glass(), Vector3(-0.08, 0, 0))
		for sx in [-1.0, 1.0]:
			box(body, Vector3(0.05, 0.75, 0.95), Vector3(sx * 1.245, 2.75, -4.7), glass())
			# المرايا
			box(body, Vector3(0.06, 0.06, 0.55), Vector3(sx * 1.32, 2.9, -5.05), dark, Vector3(0, 0, 0))
			box(body, Vector3(0.05, 0.62, 0.24), Vector3(sx * 1.58, 2.75, -5.2), chrome())
			# درجات الصعود
			box(body, Vector3(0.12, 0.06, 0.5), Vector3(sx * 1.2, 1.0, -4.5), chrome())
			box(body, Vector3(0.12, 0.06, 0.5), Vector3(sx * 1.2, 0.65, -4.5), chrome())
			# خزانات الوقود
			cyl(body, 0.33, 1.5, Vector3(sx * 0.95, 0.85, -2.5), chrome(), Vector3(PI / 2, 0, 0), 18)
			# واقيات الطين
			box(body, Vector3(0.62, 0.55, 0.04), Vector3(sx * 0.95, 0.5, 1.35), dark)
		# الواجهة: شبك كروم بخطوط
		box(body, Vector3(2.1, 0.75, 0.05), Vector3(0, 1.75, -5.34), dark)
		for i in 5:
			box(body, Vector3(2.0, 0.05, 0.04), Vector3(0, 1.48 + i * 0.13, -5.37), chrome())
		# الصدام الأمامي كروم
		box(body, Vector3(2.5, 0.42, 0.25), Vector3(0, 1.0, -5.42), chrome())
		box(body, Vector3(2.45, 0.12, 0.28), Vector3(0, 0.72, -5.4), dark)
		# مظلة السقف بأضواء كهرمانية
		box(body, Vector3(2.5, 0.08, 0.45), Vector3(0, 3.66, -5.45), chrome(), Vector3(0.25, 0, 0))
		var amber := mat(Color(1.0, 0.55, 0.1), 0.2, 0.3, 1.6)
		for i in 5:
			sphere(body, 0.07, Vector3(-0.9 + i * 0.45, 3.58, -5.62), amber, 8)
		# العادم (مدخنة كروم)
		cyl(body, 0.09, 1.6, Vector3(1.05, 2.9, -2.9), chrome(), Vector3.ZERO, 12)
		# الكلّاب (فيفث ويل)
		cyl(body, 0.6, 0.12, Vector3(0, 1.18, -0.3), frame_m, Vector3.ZERO, 16)
		# خطوط زينة على الكابينة (ذهبية)
		var gold := mat(Color(1.0, 0.76, 0.25), 1.0, 0.2)
		for sx in [-1.0, 1.0]:
			box(body, Vector3(0.02, 0.07, 2.2), Vector3(sx * 1.25, 1.62, -4.2), gold)
			box(body, Vector3(0.02, 0.04, 2.2), Vector3(sx * 1.25, 1.75, -4.2), gold)
		# اسم على الواجهة
		label(body, "أساطير الطرق", Vector3(0, 3.42, -5.32), 44, Color(1, 0.85, 0.4), Vector3(0, PI, 0), 0.008)
	# الأضواء الأمامية
	var hl := mat(Color(1, 0.97, 0.85), 0.0, 0.2, 3.0)
	for sx in [-1.0, 1.0]:
		var l := cyl(body, 0.13, 0.06, Vector3(sx * 0.95, 1.05, -5.56), hl, Vector3(PI / 2, 0, 0), 12)
		res.lights.append(l)
		var bl := sphere(body, 0.06, Vector3(sx * 1.2, 1.05, -5.55), mat(Color(1, 0.5, 0.05), 0, 0.3, 0.0), 8)
		(res.blink_l if sx < 0 else res.blink_r).append(bl)
		var tl := box(body, Vector3(0.25, 0.12, 0.05), Vector3(sx * 0.9, 0.85, 1.42), mat(Color(0.6, 0.04, 0.03), 0, 0.3, 0.0))
		res.brake.append(tl)
	# إضاءة استعراضية (LED): صف أضواء صغيرة على الصدام وجوانب الكابينة
	for i in 11:
		var x := -1.15 + i * 0.23
		res.deco.append(sphere(body, 0.035, Vector3(x, 1.24, -5.56), mat(Color.WHITE, 0, 0.3, 0.0), 6))
	for sx in [-1.0, 1.0]:
		for i in 6:
			res.deco.append(sphere(body, 0.035, Vector3(sx * 1.27, 1.25, -5.2 + i * 0.4), mat(Color.WHITE, 0, 0.3, 0.0), 6))
	# العجلات (بعض التصاميم عجلاتها منها وبيها)
	if res.has("glb_node") and GLB_FIT.get(gfile, {}).get("own_wheels", false):
		var keep0: Array = res.lights + res.brake + res.blink_l + res.blink_r + res.deco + [res.glb_node]
		merge(body, keep0)
		return res
	var fw_r := 0.52
	var wcfg: Dictionary = GLB_FIT.get(gfile, {}).get("wheels", {}) if res.has("glb_node") else {}
	var fz: float = wcfg.get("f", -TruckSim.WHEELBASE)
	var rzs: Array = wcfg.get("r", [-0.68, 0.68])
	for sx in [-1.0, 1.0]:
		var w := wheel(fw_r, 0.32)
		w.position = Vector3(sx * 1.05, fw_r, fz)
		root.add_child(w)
		res.wheels.append(w)
		res.front_wheels.append(w)
		for z in rzs:
			var rw := wheel(fw_r, 0.26, true)
			rw.position = Vector3(sx * 0.92, fw_r, z)
			root.add_child(rw)
			res.wheels.append(rw)
	var keep: Array = res.lights + res.brake + res.blink_l + res.blink_r + res.deco
	if res.has("glb_node"):
		keep.append(res.glb_node)
	merge(body, keep)
	return res


# ================================================================== المقطورات
const TRAILER_LEN := 13.2
const TRAILER_AXLE := 10.05   # وسط المحاور الثلاث بمقطورات إبراهيم (مقاسة من الأقواس)


## الأصل = نقطة الربط (Kingpin)، المقطورة ممتدة باتجاه +Z
static func trailer(kind: String, cargo: String = "") -> Dictionary:
	var root := Node3D.new()
	var body := Node3D.new()
	body.name = "body"
	root.add_child(body)
	var res := {"root": root, "body": body, "wheels": [], "deco": [], "brake": [], "legs": null, "cargo": null}
	var frame_m := mat(Color(0.1, 0.1, 0.11), 0.5, 0.5)
	var white := mat(Color(0.92, 0.92, 0.9), 0.2, 0.45)
	var L := TRAILER_LEN
	var file := {"box": "R1.glb", "tanker": "trailer_02_tanker.glb", "container": "R5.glb",
		"flatbed": "R4.glb", "reefer": "R2.glb", "carrier": "R6.glb"}.get(kind, "")
	var g := try_glb(file) if file != "" else null
	# مقطورات إبراهيم (R1 صندوق، R2 تبريد، R4 مسطحة، R5 حاوية، R6 ناقلة سيارات): نفس الشاصي وبقياسها الحقيقي،
	# واجهتها على +Z، والمحاور الثلاث مقاسة من أقواس العجلات
	var mine: bool = str(file).begins_with("R")
	# الشاصي والأرجل
	box(body, Vector3(1.0, 0.28, L - 0.6), Vector3(0, 1.08, L * 0.5 - 0.3), frame_m)
	var legs := Node3D.new()
	legs.position = Vector3(0, 1.0, 1.9)
	body.add_child(legs)
	for sx in [-0.85, 0.85]:
		box(legs, Vector3(0.14, 0.95, 0.14), Vector3(sx, -0.47, 0), frame_m)
		box(legs, Vector3(0.3, 0.05, 0.3), Vector3(sx, -0.95, 0), frame_m)
	res.legs = legs
	var own_wheels := false
	if g and mine:
		var hold := Node3D.new()
		hold.add_child(g)
		g.rotation.y = PI
		g.position = Vector3(0, 0, 6.5)
		body.add_child(hold)
		res.hw = 1.27
		res.top = 3.98 if kind in ["box", "reefer"] else 2.6
		res.glb = true
		res.mine = true
		legs.visible = false
		if kind == "flatbed":
			var cg2 := Node3D.new()
			cg2.position = Vector3(0, 1.42, 0)
			body.add_child(cg2)
			res.cargo = cg2
			_flat_cargo(cg2, cargo)
	elif g:
		own_wheels = kind == "tanker"
		var tf := fit_glb(g, L, 0.0, kind in ["box", "tanker"])
		body.add_child(tf)
		var tab := _aabb(tf, tf.transform)
		if tab.size.x > 2.62:
			# العرض القانوني للمقطورة 2.55 متر
			tf.scale.x = 2.55 / tab.size.x
			tab = _aabb(tf, tf.transform)
		res.hw = tab.size.x * 0.5
		res.top = tab.position.y + tab.size.y
		res.glb = true
		# المقطورة بدون تكستشر: نلبسها خامة بيضاء نظيفة
		if kind == "box":
			_override_all(tf, mat(Color(0.92, 0.92, 0.9), 0.2, 0.45))
	elif kind == "tanker":
		var steel := mat(Color(0.8, 0.82, 0.85), 1.0, 0.22)
		var t := cyl(body, 1.2, L - 1.2, Vector3(0, 2.45, L * 0.5), steel, Vector3(PI / 2, 0, 0), 28)
		t.scale = Vector3(1.0, 1.0, 0.85)
		for zz in [0.6, L - 0.6]:
			sphere(body, 1.0, Vector3(0, 2.45, zz), steel, 18).scale = Vector3(1.2, 1.02, 0.35)
		box(body, Vector3(0.6, 0.06, L - 3.0), Vector3(0, 3.5, L * 0.5), frame_m)
		for i in 4:
			cyl(body, 0.28, 0.12, Vector3(0, 3.55, 2.5 + i * 2.8), frame_m, Vector3.ZERO, 12)
		var red := mat(Color(0.75, 0.08, 0.05), 0.2, 0.5)
		for sx in [-1.0, 1.0]:
			box(body, Vector3(0.02, 0.12, L - 2.0), Vector3(sx * 1.02, 2.3, L * 0.5), red)
		label(body, "وقود – قابل للاشتعال", Vector3(1.03, 2.0, L * 0.5), 64, Color(0.75, 0.08, 0.05), Vector3(0, PI / 2, 0), 0.012)
	elif kind == "flatbed" or kind == "container":
		box(body, Vector3(2.5, 0.18, L), Vector3(0, 1.32, L * 0.5), mat(Color(0.32, 0.3, 0.28), 0.4, 0.6))
		for i in 12:
			for sx in [-1.0, 1.0]:
				box(body, Vector3(0.06, 0.25, 0.06), Vector3(sx * 1.22, 1.5, 0.6 + i * 1.1), frame_m)
		var cg := Node3D.new()
		cg.position = Vector3(0, 1.41, 0)
		body.add_child(cg)
		res.cargo = cg
		_flat_cargo(cg, cargo if kind == "flatbed" else "container")
	else:
		var side := white if kind != "reefer" else mat(Color(0.96, 0.97, 0.98), 0.1, 0.35)
		box(body, Vector3(2.55, 2.75, L), Vector3(0, 2.75, L * 0.5), side)
		# أضلاع جانبية
		for i in 14:
			for sx in [-1.0, 1.0]:
				box(body, Vector3(0.03, 2.7, 0.05), Vector3(sx * 1.285, 2.75, 0.4 + i * 0.95), mat(Color(0.8, 0.8, 0.8), 0.6, 0.3))
		var stripe := mat(Color(0.7, 0.06, 0.05), 0.3, 0.4) if kind == "box" else mat(Color(0.1, 0.45, 0.8), 0.3, 0.4)
		for sx in [-1.0, 1.0]:
			box(body, Vector3(0.03, 0.22, L - 0.4), Vector3(sx * 1.29, 1.7, L * 0.5), stripe)
			var rot := Vector3(0, PI / 2 * sx, 0)
			label(body, "أساطير الطرق للنقل", Vector3(sx * 1.31, 3.35, L * 0.5), 56, Color(0.12, 0.14, 0.2), rot, 0.012)
			label(body, "بغداد • الحلة • البصرة", Vector3(sx * 1.31, 2.6, L * 0.5), 32, stripe.albedo_color, rot, 0.012)
		# الأبواب الخلفية
		box(body, Vector3(2.4, 2.6, 0.06), Vector3(0, 2.75, L + 0.02), mat(Color(0.85, 0.85, 0.83), 0.3, 0.4))
		box(body, Vector3(0.04, 2.6, 0.08), Vector3(0, 2.75, L + 0.05), chrome())
		if kind == "reefer":
			box(body, Vector3(1.9, 1.3, 0.6), Vector3(0, 3.1, -0.25), mat(Color(0.85, 0.86, 0.88), 0.3, 0.4))
			box(body, Vector3(1.6, 1.0, 0.04), Vector3(0, 3.1, -0.56), mat(Color(0.2, 0.2, 0.22), 0.3, 0.6))
	# أضواء خلفية وزينة على الحواف
	for sx in [-1.0, 1.0]:
		res.brake.append(box(body, Vector3(0.3, 0.14, 0.05), Vector3(sx * 0.95, 1.05, L + 0.05), mat(Color(0.6, 0.04, 0.03), 0, 0.3, 0.0)))
		for i in 12:
			res.deco.append(sphere(body, 0.04, Vector3(sx * 1.3, 1.25, 0.6 + i * 1.08), mat(Color.WHITE, 0, 0.3, 0.0), 6))
	# حماية جانبية
	for sx in ([] if (own_wheels or mine and g) else [-1.0, 1.0]):
		box(body, Vector3(0.04, 0.12, 5.0), Vector3(sx * 1.2, 0.75, 4.6), mat(Color(0.75, 0.75, 0.75), 0.7, 0.3))
	if own_wheels:
		# الموديل بعجلاته وأرجله
		legs.visible = false
		merge(body, res.brake + res.deco + [legs])
		return res
	# ثلاث محاور
	var r := 0.5
	for z in [TRAILER_AXLE - 1.35, TRAILER_AXLE, TRAILER_AXLE + 1.3]:
		for sx in [-1.0, 1.0]:
			var w := wheel(r, 0.25, true)
			w.position = Vector3(sx * 0.95, r, z)
			root.add_child(w)
			res.wheels.append(w)
	merge(body, res.brake + res.deco + [legs])
	return res


static func _flat_cargo(cg: Node3D, cargo: String) -> void:
	match cargo:
		"cement":
			var bag := mat(Color(0.72, 0.7, 0.66), 0.0, 0.95)
			var pal := mat(Color(0.45, 0.32, 0.2), 0.0, 0.9)
			for i in 5:
				box(cg, Vector3(2.2, 0.12, 2.0), Vector3(0, 0.06, 1.4 + i * 2.3), pal)
				box(cg, Vector3(2.1, 1.1, 1.9), Vector3(0, 0.7, 1.4 + i * 2.3), bag)
		"steel":
			var st := mat(Color(0.42, 0.28, 0.2), 0.8, 0.55)
			for row in 3:
				for i in 6:
					cyl(cg, 0.09, 12.0, Vector3(-0.75 + i * 0.3, 0.12 + row * 0.18, 6.6), st, Vector3(PI / 2, 0, 0), 8)
			var strap := mat(Color(1, 0.8, 0.1), 0, 0.6)
			for z in [2.0, 6.6, 11.0]:
				box(cg, Vector3(2.3, 0.05, 0.08), Vector3(0, 0.62, z), strap)
		"container":
			var cols := [Color(0.1, 0.35, 0.6), Color(0.65, 0.12, 0.08), Color(0.12, 0.45, 0.25), Color(0.85, 0.5, 0.1)]
			var c := mat(cols[randi() % cols.size()], 0.4, 0.55)
			box(cg, Vector3(2.44, 2.59, 12.19), Vector3(0, 1.3, 6.5), c)
			var rib := mat(c.albedo_color.darkened(0.2), 0.4, 0.55)
			for i in 30:
				for sx in [-1.0, 1.0]:
					box(cg, Vector3(0.04, 2.5, 0.12), Vector3(sx * 1.23, 1.3, 0.6 + i * 0.4), rib)
			label(cg, "IBRA LINE", Vector3(1.25, 1.9, 6.5), 110, Color(1, 1, 1, 0.9), Vector3(0, PI / 2, 0), 0.012)


# ================================================================== سيارات الشارع
const CAR_TYPES := {
	"sedan": {"len": 4.6, "w": 1.8, "h": 1.45, "v": 1.0},
	"taxi": {"len": 4.4, "w": 1.75, "h": 1.45, "v": 0.95},
	"suv": {"len": 4.9, "w": 1.95, "h": 1.8, "v": 1.05},
	"pickup": {"len": 5.2, "w": 1.85, "h": 1.75, "v": 0.95},
	"kia_bus": {"len": 5.3, "w": 1.9, "h": 2.2, "v": 0.85},
	"coaster": {"len": 7.0, "w": 2.1, "h": 2.7, "v": 0.8},
	"kia_cargo": {"len": 5.2, "w": 1.9, "h": 2.3, "v": 0.75},
	"oil_tanker": {"len": 18.5, "w": 2.55, "h": 3.8, "v": 0.7},
	"police": {"len": 5.2, "w": 1.9, "h": 1.85, "v": 1.1},
	"explorer": {"len": 7.2, "w": 2.4, "h": 3.0, "v": 0.8},
	"monster": {"len": 5.0, "w": 2.6, "h": 2.8, "v": 0.9},
	"buggy": {"len": 3.6, "w": 1.8, "h": 1.6, "v": 1.0},
	"stuta": {"len": 3.4, "w": 1.4, "h": 1.8, "v": 0.5},
	"lorry": {"len": 7.2, "w": 2.4, "h": 3.0, "v": 0.75},
	"coach": {"len": 12.25, "w": 2.55, "h": 3.6, "v": 0.9},
	"ambulance": {"len": 6.0, "w": 2.2, "h": 2.8, "v": 1.15},
	"classic": {"len": 5.2, "w": 1.95, "h": 1.4, "v": 0.95},
	"muscle": {"len": 4.9, "w": 1.9, "h": 1.35, "v": 1.1},
}


## تصاميمك (مكتبة IBRA) لكل نوع سيارة بالشارع • nw = التصميم بدون عجلات فنضيفها
const CAR_GLB := {
	"sedan": ["A02", "A03", "A05", "A06", "A04", "classic_coupe", "bmw_e30", "bmw_e36", "bmw_g80", "pack_sedan", "pack_compact", "pack_hatchback", "pack_wagon", "pack_coupe", "bmw_e34", "oldsmobile"],
	"taxi": ["V04", "car_taxi"],
	"suv": ["A01", "car_suv", "D04", "pack_suv", "pack_offroad", "pack_minivan", "gclass"],
	"pickup": ["D01", "V03", "pack_pickup"],
	"kia_bus": ["bus_kia", "car_minibus"],
	"coaster": ["car_minibus", "bus_kia"],
	"coach": ["bus_coach"],
	"kia_cargo": ["V03"],
	"police": ["police_pickup", "police_raptor"],
	"explorer": ["D06"], "monster": ["D07"], "buggy": ["D02"], "stuta": ["V02"], "lorry": ["truck_dump", "truck_water", "car_truck"],
	"ambulance": ["ambulance"], "classic": ["oldsmobile", "classic_coupe"], "muscle": ["muscle_car"],
}
const CAR_NW := {"D01": [0.42, -1.45, 1.55, 0.86], "D02": [0.4, -1.2, 1.15, 0.8], "D04": [0.44, -1.4, 1.4, 0.86],
	"D06": [0.55, -2.4, 2.1, 1.0], "D07": [0.85, -1.5, 1.5, 1.1]}
static var _car_pick := 0
## التصاميم اللي طولها على العرض: 1 أو -1 حسب جهة الواجهة
## الطول الحقيقي لكل تصميم (متر) — مقاس من الموديل حتى العرض والارتفاع والتايرات تطلع صح نسبة للمسار 3.6 م
const CAR_LEN := {"pack_compact": 4.0, "pack_hatchback": 4.25, "pack_sedan": 4.7, "pack_wagon": 4.6, "pack_coupe": 4.4, "pack_suv": 5.0,
	"pack_offroad": 4.3, "pack_minivan": 4.8, "pack_pickup": 5.3, "A01": 4.6, "D04": 4.5, "car_suv": 4.6, "gclass": 4.7, "V03": 4.8,
	"D06": 6.8, "car_truck": 6.2, "car_minibus": 6.4, "police_raptor": 5.9, "car_taxi": 4.3, "V04": 4.3, "bmw_e30": 4.33, "bmw_e36": 4.43,
	"bmw_g80": 4.79, "bmw_e34": 4.72, "oldsmobile": 5.2, "muscle_car": 4.8, "classic_coupe": 4.7, "A06": 4.8, "A04": 4.7,
	"bus_coach": 12.25, "bus_kia": 7.27, "police_pickup": 5.42, "truck_dump": 7.95, "truck_water": 8.02}
## تصاميم إبراهيم بدون عجلات: الرفعة عن الأرض، ونص قطر العجلة، والمحاور [مكانها على الطول، دبل؟]، ونص عرض المسار — كلها مقاسة من فتحات الرفارف
const CAR_WHEELS := {
	"bus_coach": {"lift": 0.28, "r": 0.5, "x": 1.12, "axles": [[-3.45, false], [3.1, true]]},
	"bus_kia": {"lift": 0.21, "r": 0.4, "x": 0.98, "axles": [[-2.05, false], [1.95, true]]},
	"police_pickup": {"lift": 0.33, "r": 0.4, "x": 0.84, "axles": [[-1.55, false], [1.55, false]]},
	"truck_dump": {"lift": 0.19, "r": 0.5, "x": 1.1, "axles": [[-2.75, false], [1.45, true], [2.75, true]]},
	"truck_water": {"lift": 0.19, "r": 0.5, "x": 1.1, "axles": [[-2.75, false], [2.35, true]]},
}
const CAR_FLIP := ["pack_sedan", "pack_coupe", "pack_suv", "pack_offroad", "pack_pickup"]
const CAR_SIDE := {"oldsmobile": PI, "pack_compact": -PI / 2, "pack_hatchback": -PI / 2, "pack_wagon": PI, "pack_coupe": -PI / 2, "pack_suv": -PI / 2, "pack_offroad": -PI / 2, "pack_minivan": -PI / 2, "pack_pickup": PI, "D06": PI / 2}


## سيارة بتصميم GLB من مكتبتك؛ إذا ما لكيناه نرجع للمربعات
static func _car_glb(kind: String, L: float, W: float) -> Dictionary:
	var list: Array = CAR_GLB.get(kind, [])
	if list.is_empty():
		return {}
	_car_pick += 1
	var code: String = list[_car_pick % list.size()]
	var g := try_glb("cars/%s.glb" % code)
	if g == null:
		return {}
	# بعض التصاميم واجهتها على جنب: ندورها
	g.rotation.y = PI + float(CAR_SIDE.get(code, 0.0))
	# بعض موديلات الباكيت مايلة بزاوية: نعدلها حتى طولها يصير على خط السير
	if code.begins_with("pack_"):
		g.rotation.y += _yaw_fix(g)
	# هذني واجهتها كانت للخلف (الضوء الأحمر كان قدام)
	if code in CAR_FLIP:
		g.rotation.y += PI
	_drop_flat(g)
	L = float(CAR_LEN.get(code, L))
	var f := fit_glb(g, L, -L * 0.5, false)
	var res := {"node": f, "code": code, "len": L}
	if CAR_WHEELS.has(code):
		var cw: Dictionary = CAR_WHEELS[code]
		var inner: Node3D = f.get_child(0)
		inner.position.y += float(cw.lift)
		var wr: float = cw.r
		for ax in cw.axles:
			for sx in [-1.0, 1.0]:
				var w := wheel(wr, wr * 0.55, bool(ax[1]))
				w.position = Vector3(sx * float(cw.x), wr, float(ax[0]))
				f.add_child(w)
	if CAR_NW.has(code):
		var nw: Array = CAR_NW[code]
		var wr: float = nw[0] * L / 4.6 if code != "D07" else nw[0]
		for z in [nw[1], nw[2]]:
			for sx in [-1.0, 1.0]:
				var w := wheel(wr, wr * 0.6)
				w.position = Vector3(sx * nw[3] * W / 1.8, wr, z * L / 4.6)
				f.add_child(w)
	return res


static var _yaw_cache := {}


## زاوية تصحيح من توزيع نقاط المجسم (المحور الطويل لازم يكون على Z)
static func _yaw_fix(g: Node3D) -> float:
	var key := g.scene_file_path
	if _yaw_cache.has(key):
		return _yaw_cache[key]
	var pts: Array = []
	var stack: Array = [[g, g.transform]]
	while not stack.is_empty():
		var it: Array = stack.pop_back()
		var n: Node = it[0]
		var xf: Transform3D = it[1]
		if n is MeshInstance3D and (n as MeshInstance3D).mesh:
			var m: Mesh = (n as MeshInstance3D).mesh
			for si in m.get_surface_count():
				var v: PackedVector3Array = m.surface_get_arrays(si)[Mesh.ARRAY_VERTEX]
				var step := maxi(1, v.size() / 400)
				for k in range(0, v.size(), step):
					pts.append(xf * v[k])
		for c in n.get_children():
			if c is Node3D:
				stack.append([c, xf * (c as Node3D).transform])
	var mx := 0.0
	var mz := 0.0
	for p in pts:
		mx += p.x
		mz += p.z
	mx /= maxf(pts.size(), 1)
	mz /= maxf(pts.size(), 1)
	var cxx := 0.0
	var czz := 0.0
	var cxz := 0.0
	for p in pts:
		cxx += (p.x - mx) * (p.x - mx)
		czz += (p.z - mz) * (p.z - mz)
		cxz += (p.x - mx) * (p.z - mz)
	# زاوية المحور الرئيسي نسبة لـ X، والمطلوب يكون على Z
	var ang := 0.5 * atan2(2.0 * cxz, cxx - czz)
	var fix := ang - PI / 2.0
	while fix > PI / 2.0:
		fix -= PI
	while fix < -PI / 2.0:
		fix += PI
	if absf(fix) < 0.05:
		fix = 0.0
	_yaw_cache[key] = fix
	return fix


## نشيل اللوحات المسطحة اللي جوة بعض الموديلات (مثل لوحة الاسم تحت الأولدزموبيل) لأنها تخرب القياس
static func _drop_flat(g: Node) -> void:
	for c in g.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		if mi.mesh == null:
			continue
		var a := mi.mesh.get_aabb().size
		var big := maxf(a.x, maxf(a.y, a.z))
		var small := minf(a.x, minf(a.y, a.z))
		if big > 0.0 and small / big < 0.004 and mi.mesh.get_surface_count() == 1:
			var v: PackedVector3Array = mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			if v.size() <= 8:
				mi.get_parent().remove_child(mi)
				mi.free()


static var _lamp_cache := {}


## مكان الضوء الخلفي والسقف من نقاط جسم السيارة نفسها (مو من أرقام ثابتة) حتى يلزك عليها
static func _body_marks(code: String, node: Node3D) -> Dictionary:
	if _lamp_cache.has(code):
		return _lamp_cache[code]
	var pts: Array = []
	var stack: Array = [[node, Transform3D.IDENTITY]]
	while not stack.is_empty():
		var it: Array = stack.pop_back()
		var n: Node = it[0]
		var xf: Transform3D = it[1]
		if n is MeshInstance3D and (n as MeshInstance3D).mesh and n.is_queued_for_deletion() == false:
			var m: Mesh = (n as MeshInstance3D).mesh
			for si in m.get_surface_count():
				var v: PackedVector3Array = m.surface_get_arrays(si)[Mesh.ARRAY_VERTEX]
				var step := maxi(1, v.size() / 3000)
				for k in range(0, v.size(), step):
					pts.append(xf * v[k])
		for c in n.get_children():
			if c is Node3D:
				stack.append([c, xf * (c as Node3D).transform])
	var ab := _aabb(node, Transform3D.IDENTITY)
	var W := ab.size.x
	var H := ab.size.y
	var x0 := ab.position.x + W * 0.5
	var y0 := ab.position.y
	var best := [Vector3(-INF, 0, -INF), Vector3(-INF, 0, -INF)]
	var top := -INF
	for p in pts:
		var hy: float = (p.y - y0) / maxf(H, 0.01)
		if hy > 0.33 and hy < 0.72:
			for si in 2:
				var sx := -1.0 if si == 0 else 1.0
				var ax: float = (p.x - x0) * sx
				if ax > W * 0.22 and ax < W * 0.45 and p.z > best[si].z:
					best[si] = p
		top = maxf(top, p.y)
	var roof := Vector3(x0, top, 0)
	var n_roof := 0
	var zsum := 0.0
	var zfront := INF
	for p in pts:
		if p.y > top - 0.12 and absf(p.x - x0) < W * 0.3:
			zsum += p.z
			n_roof += 1
			zfront = minf(zfront, p.z)
	if n_roof > 0:
		roof.z = zsum / n_roof
	var res := {"rear": best, "roof": roof, "roof_front": zfront if zfront < INF else roof.z, "W": W, "H": H, "L": ab.size.z}
	_lamp_cache[code] = res
	return res


static func car(kind: String, col := Color.WHITE) -> Dictionary:
	var t: Dictionary = CAR_TYPES[kind]
	var root := Node3D.new()
	var L: float = t.len
	var W: float = t.w
	var H: float = t.h
	var paint := mat(col, 0.5, 0.35)
	var res := {"root": root, "wheels": [], "brake": [], "siren": [], "len": L, "w": W}
	var dark := mat(Color(0.06, 0.06, 0.07), 0.2, 0.6)
	var r := 0.34 if L < 6.0 else 0.48
	if kind == "oil_tanker":
		# صهريج حقيقي بالشارع: قاطرة من تصاميمك + مقطورة الصهريج الستانلس
		_car_pick += 1
		var tk := tractor(col, [5, 6, 7][_car_pick % 3])
		var tr := trailer("tanker")
		var combo := Node3D.new()
		combo.add_child(tk.root)
		tr.root.position = Vector3(0, 0, -0.3)
		combo.add_child(tr.root)
		var cab := _aabb(combo, Transform3D.IDENTITY)
		combo.position.z = -(cab.position.z + cab.size.z * 0.5)
		root.add_child(combo)
		res.len = cab.size.z
		res.w = cab.size.x
		res.glb = "tanker_combo"
		var back := cab.position.z + cab.size.z + combo.position.z
		for sx in [-1.0, 1.0]:
			res.brake.append(box(root, Vector3(0.26, 0.12, 0.03), Vector3(sx * 1.05, 1.0, back - 0.05), mat(Color(0.6, 0.04, 0.03), 0, 0.3, 0.3)))
		merge(root, res.brake)
		return res
	var gl := _car_glb(kind, L, W)
	if not gl.is_empty():
		root.add_child(gl.node)
		res.glb = gl.code
		var mk := _body_marks(str(gl.code), gl.node)
		if kind == "ambulance":
			var ry: float = mk.roof.y
			var ra := box(root, Vector3(0.5, 0.12, 0.25), Vector3(-0.3, ry + 0.04, mk.roof_front + 0.2), mat(Color(1, 0.1, 0.1), 0, 0.3, 0.0))
			var ba := box(root, Vector3(0.5, 0.12, 0.25), Vector3(0.3, ry + 0.04, mk.roof_front + 0.2), mat(Color(0.1, 0.3, 1), 0, 0.3, 0.0))
			res.siren = [ra, ba]
		res.len = mk.L
		res.w = mk.W
		if kind == "police":
			# الرابتر بيه بار أضواء: نخلي الأحمر والأزرق يلمعون فوكه بالضبط
			var rp: Vector3 = mk.roof
			var rl2 := box(root, Vector3(0.42, 0.09, 0.2), Vector3(rp.x - 0.26, rp.y - 0.02, rp.z), mat(Color(1, 0.1, 0.1), 0, 0.3, 0.0))
			var bl2 := box(root, Vector3(0.42, 0.09, 0.2), Vector3(rp.x + 0.26, rp.y - 0.02, rp.z), mat(Color(0.1, 0.3, 1), 0, 0.3, 0.0))
			res.siren = [rl2, bl2]
		# ضوء الفرامل لازك على الجسم الخلفي بالضبط
		for si in 2:
			var rp2: Vector3 = mk.rear[si]
			if rp2.z > -INF:
				res.brake.append(box(root, Vector3(0.22, 0.09, 0.02), Vector3(rp2.x, rp2.y, rp2.z - 0.004), mat(Color(0.6, 0.04, 0.03), 0, 0.3, 0.3)))
		return res
	match kind:
		"sedan", "taxi", "police_car":
			box(root, Vector3(W, 0.62, L), Vector3(0, 0.62, 0), paint)
			box(root, Vector3(W * 0.88, 0.5, L * 0.48), Vector3(0, 1.17, 0.1), paint)
			box(root, Vector3(W * 0.84, 0.44, L * 0.46), Vector3(0, 1.17, 0.1), glass())
			if kind == "taxi":
				box(root, Vector3(W + 0.01, 0.16, L * 0.9), Vector3(0, 0.74, 0), mat(Color(1, 0.78, 0.05), 0.3, 0.4))
				box(root, Vector3(0.55, 0.16, 0.25), Vector3(0, 1.5, 0.1), mat(Color(1, 0.85, 0.2), 0, 0.4, 0.6))
		"suv", "police":
			box(root, Vector3(W, 0.85, L), Vector3(0, 0.78, 0), paint)
			box(root, Vector3(W * 0.92, 0.65, L * 0.62), Vector3(0, 1.5, 0.25), paint)
			box(root, Vector3(W * 0.9, 0.55, L * 0.6), Vector3(0, 1.5, 0.25), glass())
			if kind == "police":
				var blue := mat(Color(0.05, 0.2, 0.65), 0.3, 0.4)
				for sx in [-1.0, 1.0]:
					box(root, Vector3(0.02, 0.18, L * 0.95), Vector3(sx * (W * 0.5 + 0.005), 0.85, 0), blue)
					label(root, "شرطة", Vector3(sx * (W * 0.5 + 0.02), 1.05, 0.2), 80, Color(0.05, 0.2, 0.65), Vector3(0, PI / 2 * sx, 0), 0.01)
				box(root, Vector3(1.2, 0.14, 0.3), Vector3(0, 1.9, 0.0), dark)
				var rl := box(root, Vector3(0.55, 0.13, 0.28), Vector3(-0.3, 1.97, 0.0), mat(Color(1, 0.1, 0.1), 0, 0.3, 0.0))
				var bl := box(root, Vector3(0.55, 0.13, 0.28), Vector3(0.3, 1.97, 0.0), mat(Color(0.1, 0.3, 1), 0, 0.3, 0.0))
				res.siren = [rl, bl]
		"pickup":
			box(root, Vector3(W, 0.7, L), Vector3(0, 0.72, 0), paint)
			box(root, Vector3(W * 0.95, 0.75, 1.9), Vector3(0, 1.42, -0.9), paint)
			box(root, Vector3(W * 0.92, 0.6, 1.85), Vector3(0, 1.45, -0.9), glass())
			box(root, Vector3(W * 0.92, 0.3, 2.3), Vector3(0, 1.15, 1.25), dark)
		"kia_bus", "coaster":
			box(root, Vector3(W, H - 0.4, L), Vector3(0, H * 0.5 + 0.2, 0), paint)
			box(root, Vector3(W + 0.01, 0.6, L * 0.8), Vector3(0, H * 0.68, 0.2), glass())
			box(root, Vector3(W + 0.01, 0.18, L), Vector3(0, H * 0.4, 0), mat(Color(0.1, 0.35, 0.75), 0.3, 0.4))
		"kia_cargo":
			box(root, Vector3(W, 1.55, 1.6), Vector3(0, 1.25, -L * 0.5 + 0.8), paint)
			box(root, Vector3(W * 0.95, 0.6, 0.04), Vector3(0, 1.55, -L * 0.5 - 0.02), glass())
			box(root, Vector3(W, 0.25, L - 1.6), Vector3(0, 0.85, 0.8), mat(Color(0.3, 0.3, 0.32), 0.4, 0.6))
			box(root, Vector3(W, 0.4, L - 1.6), Vector3(0, 1.15, 0.8), mat(Color(0.75, 0.75, 0.75), 0.3, 0.5))
			box(root, Vector3(1.6, 0.8, 2.6), Vector3(0, 1.7, 1.2), mat(Color(0.25, 0.55, 0.3), 0.0, 0.9))
		"oil_tanker":
			box(root, Vector3(W, 1.7, 2.0), Vector3(0, 1.85, -L * 0.5 + 1.0), paint)
			box(root, Vector3(W * 0.95, 0.7, 0.04), Vector3(0, 2.2, -L * 0.5 - 0.02), glass())
			box(root, Vector3(1.0, 0.3, L - 2.0), Vector3(0, 1.0, 1.0), dark)
			var tk := cyl(root, 1.05, L - 2.4, Vector3(0, 2.15, 1.1), mat(Color(0.88, 0.88, 0.85), 0.6, 0.35), Vector3(PI / 2, 0, 0), 18)
			tk.scale = Vector3(1.05, 1, 0.9)
			box(root, Vector3(0.02, 0.25, L - 2.6), Vector3(W * 0.52, 2.15, 1.1), mat(Color(0.1, 0.5, 0.2), 0.2, 0.5))
	# أضواء
	for sx in [-1.0, 1.0]:
		box(root, Vector3(0.3, 0.12, 0.04), Vector3(sx * (W * 0.5 - 0.25), 0.75, -L * 0.5 - 0.01), mat(Color(1, 0.97, 0.85), 0, 0.2, 1.5))
		res.brake.append(box(root, Vector3(0.28, 0.12, 0.04), Vector3(sx * (W * 0.5 - 0.22), 0.8, L * 0.5 + 0.01), mat(Color(0.6, 0.04, 0.03), 0, 0.3, 0.3)))
	var axles := [-L * 0.32, L * 0.32]
	if L > 6.5:
		axles = [-L * 0.36, L * 0.25, L * 0.38]
	for z in axles:
		for sx in [-1.0, 1.0]:
			var w := wheel(r, 0.22, L > 8.0 and z > 0)
			w.position = Vector3(sx * (W * 0.5 - 0.12), r, z)
			root.add_child(w)
			res.wheels.append(w)
	# عجلات سيارات الشارع تندمج ويه الجسم (أداء)، الدوران يبين بس بالتريلات
	merge(root, res.brake + res.siren)
	res.wheels = []
	return res


# ================================================================== الشخصيات
## شخصية بسيطة بمفاصل (ورك، كتف، ركبة) حتى تتحرك: وقوف، مشي، تأشير، قعدة
## الشرطي الحقيقي (تصميمك) + شاخصة «قف» بإيده تتحرك
static func _person_glb(kind: String, file: String, h: float) -> Dictionary:
	var g := try_glb(file)
	if g == null:
		return {}
	var root := Node3D.new()
	var holder := Node3D.new()
	root.add_child(holder)
	holder.add_child(g)
	var ab := _aabb(g, g.transform)
	var sc := h / maxf(ab.size.y, 0.01)
	g.scale = Vector3.ONE * sc
	ab = _aabb(g, g.transform)
	g.position = Vector3(-(ab.position.x + ab.size.x * 0.5), -ab.position.y, -(ab.position.z + ab.size.z * 0.5))
	var res := {"root": root, "kind": kind, "static": true, "body": holder}
	if kind == "police":
		var pad := Node3D.new()
		pad.position = Vector3(0.28, 1.25, 0.12)
		root.add_child(pad)
		cyl(pad, 0.015, 0.45, Vector3(0, -0.2, 0), mat(Color(0.2, 0.2, 0.2)), Vector3.ZERO, 6)
		var disc := cyl(pad, 0.16, 0.02, Vector3(0, 0.1, 0), mat(Color(0.85, 0.08, 0.06), 0, 0.5, 0.4), Vector3(PI / 2, 0, 0), 16)
		var lb := label(pad, "قف", Vector3(0, 0.1, 0.015), 48, Color.WHITE, Vector3.ZERO, 0.004)
		lb.no_depth_test = false
		res.paddle = pad
	return res


## تصاميم إبراهيم للناس (بأطوالهم الحقيقية)
const PERSON_GLB := {"police": ["people/police_officer.glb", 1.78], "attendant": ["people/attendant.glb", 1.75],
	"driver": ["people/driver.glb", 1.74], "worker": ["people/worker.glb", 1.76], "mechanic": ["people/mechanic.glb", 1.75],
	"tea_seller": ["people/tea_seller.glb", 1.72], "shepherd": ["people/shepherd.glb", 1.76], "vendor": ["people/driver.glb", 1.72]}


static func person(kind: String, allow_glb := true) -> Dictionary:
	if allow_glb and PERSON_GLB.has(kind):
		var gp := _person_glb(kind, PERSON_GLB[kind][0], PERSON_GLB[kind][1])
		if not gp.is_empty():
			return gp
	var root := Node3D.new()
	var skin := mat(Color(0.72, 0.52, 0.38), 0.0, 0.7)
	var shirt := mat(Color(0.85, 0.85, 0.85))
	var pants := mat(Color(0.2, 0.22, 0.28))
	var hat: Material = null
	var vest: Material = null
	match kind:
		"police":
			shirt = mat(Color(0.2, 0.3, 0.55))
			pants = mat(Color(0.1, 0.14, 0.25))
			hat = mat(Color(0.08, 0.12, 0.25))
			vest = mat(Color(0.85, 1.0, 0.1), 0, 0.5, 0.25)
		"attendant":
			shirt = mat(Color(0.12, 0.45, 0.22))
			pants = shirt
			hat = mat(Color(0.12, 0.45, 0.22))
		"worker":
			shirt = mat(Color(0.15, 0.25, 0.5))
			pants = shirt
			vest = mat(Color(1.0, 0.5, 0.05), 0, 0.5, 0.2)
			hat = mat(Color(1, 0.8, 0.1))
		"driver":
			shirt = mat(Color(0.82, 0.8, 0.74))
			pants = shirt
		"guard":
			shirt = mat(Color(0.35, 0.36, 0.3))
			pants = shirt
			hat = mat(Color(0.25, 0.26, 0.2))
	var res := {"root": root, "kind": kind}
	var hips := Node3D.new()
	hips.position = Vector3(0, 0.95, 0)
	root.add_child(hips)
	res.hips = hips
	if kind == "driver":
		# دشداشة
		cyl(hips, 0.24, 1.05, Vector3(0, -0.4, 0), shirt, Vector3.ZERO, 10, 0.2)
	var torso := box(hips, Vector3(0.42, 0.6, 0.24), Vector3(0, 0.33, 0), shirt)
	if vest:
		box(hips, Vector3(0.44, 0.45, 0.26), Vector3(0, 0.33, 0), vest)
	var head := sphere(hips, 0.12, Vector3(0, 0.78, 0), skin, 10)
	if hat:
		cyl(hips, 0.13, 0.08, Vector3(0, 0.88, 0), hat, Vector3.ZERO, 12)
		if kind == "police":
			box(hips, Vector3(0.2, 0.02, 0.12), Vector3(0, 0.84, -0.13), hat)
	if kind == "driver":
		# يشماغ
		cyl(hips, 0.135, 0.1, Vector3(0, 0.87, 0), mat(Color(0.95, 0.95, 0.95)), Vector3.ZERO, 12)
	res.head = head
	res.torso = torso
	for side in [-1, 1]:
		var sh := Node3D.new()
		sh.position = Vector3(side * 0.27, 0.58, 0)
		hips.add_child(sh)
		box(sh, Vector3(0.11, 0.6, 0.11), Vector3(0, -0.28, 0), shirt)
		sphere(sh, 0.055, Vector3(0, -0.6, 0), skin, 6)
		var hip := Node3D.new()
		hip.position = Vector3(side * 0.11, 0, 0)
		hips.add_child(hip)
		if kind != "driver":
			box(hip, Vector3(0.14, 0.9, 0.15), Vector3(0, -0.45, 0), pants)
		box(hip, Vector3(0.13, 0.08, 0.26), Vector3(0, -0.92, -0.05), mat(Color(0.08, 0.07, 0.06)))
		res["arm_l" if side < 0 else "arm_r"] = sh
		res["leg_l" if side < 0 else "leg_r"] = hip
	return res


## تحريك الشخصية حسب الحالة
static func animate_person(p: Dictionary, state: String, t: float) -> void:
	if p.get("static", false):
		# الموديل الحقيقي ثابت: الشاخصة ترتفع (قف) أو تتمرجح (اعبر)، والجسم يتنفس شوية
		var pad: Node3D = p.get("paddle", null)
		if pad:
			match state:
				"stop_sign":
					pad.position.y = lerpf(pad.position.y, 1.75, 0.15)
					pad.rotation.z = 0.0
				"wave_go":
					pad.position.y = lerpf(pad.position.y, 1.45, 0.15)
					pad.rotation.z = sin(t * 5.0) * 0.7
				_:
					pad.position.y = lerpf(pad.position.y, 1.0, 0.15)
					pad.rotation.z = 0.25
		(p.body as Node3D).rotation.y = sin(t * 0.5) * 0.06
		return
	var al: Node3D = p.arm_l
	var ar: Node3D = p.arm_r
	var ll: Node3D = p.leg_l
	var lr: Node3D = p.leg_r
	var hips: Node3D = p.hips
	match state:
		"walk":
			var w := sin(t * 7.0)
			ll.rotation.x = w * 0.55
			lr.rotation.x = -w * 0.55
			al.rotation.x = -w * 0.45
			ar.rotation.x = w * 0.45
			al.rotation.z = 0.0
			ar.rotation.z = 0.0
			hips.position.y = 0.95 + absf(cos(t * 7.0)) * 0.04
		"stop_sign":
			# الشرطي يرفع إيده: أوكف
			ar.rotation = Vector3(-2.9, 0, 0.15)
			al.rotation = Vector3(0, 0, 0.12)
			ll.rotation.x = 0.0
			lr.rotation.x = 0.0
		"wave_go":
			# يأشّر: اتفضل اعبر
			ar.rotation = Vector3(-1.4 + sin(t * 5.0) * 0.6, 0, -0.5 + sin(t * 5.0) * 0.5)
			al.rotation = Vector3(0, 0, 0.1)
			ll.rotation.x = 0.0
			lr.rotation.x = 0.0
		"sit":
			ll.rotation.x = -1.5
			lr.rotation.x = -1.5
			hips.position.y = 0.5
			al.rotation.x = -0.6 + sin(t * 0.8) * 0.05
			ar.rotation.x = -0.9 + maxf(sin(t * 0.6), 0.0) * 0.6
		"work":
			ar.rotation.x = -0.9 + sin(t * 3.0) * 0.4
			al.rotation.x = -0.8 + cos(t * 3.0) * 0.4
			ll.rotation.x = 0.0
			lr.rotation.x = 0.0
		_:
			var b := sin(t * 1.3) * 0.03
			ll.rotation.x = 0.0
			lr.rotation.x = 0.0
			al.rotation = Vector3(b, 0, 0.08)
			ar.rotation = Vector3(-b, 0, -0.08)
			hips.position.y = 0.95


# ================================================================== دمج المجسمات (أداء: أقل عدد رسم)
## يدمج كل المجسمات الثابتة تحت root بمجسم واحد لكل خامة. اللي بالقائمة keep (وأبناءها) يبقون منفصلين
static func merge(root: Node3D, keep: Array = []) -> void:
	var groups := {}
	var victims: Array = []
	var inv := root.global_transform.affine_inverse() if root.is_inside_tree() else Transform3D.IDENTITY
	_collect(root, Transform3D.IDENTITY, keep, groups, victims, true)
	for key in groups:
		var g: Dictionary = groups[key]
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for it in g.items:
			st.append_from(it[0], it[1], it[2])
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = g.mat
		mi.cast_shadow = g.shadow
		root.add_child(mi)
	for v in victims:
		v.get_parent().remove_child(v)
		v.free()


static func _collect(n: Node, xf: Transform3D, keep: Array, groups: Dictionary, victims: Array, is_root := false) -> void:
	if not is_root and keep.has(n):
		return
	for c in n.get_children():
		if keep.has(c) or c.has_meta("dyn"):
			continue
		if c is Node3D and not (c as Node3D).visible:
			continue
		var cx: Transform3D = xf * (c as Node3D).transform if c is Node3D else xf
		if c is MeshInstance3D and (c as MeshInstance3D).mesh and c.get_child_count() == 0:
			var mi := c as MeshInstance3D
			var ok := true
			var mats: Array = []
			for si in mi.mesh.get_surface_count():
				var m: Material = mi.material_override
				if m == null:
					m = mi.get_active_material(si)
				if m == null or (m is BaseMaterial3D and (m as BaseMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED and m != glass()) or m is ShaderMaterial:
					ok = false
				mats.append(m)
			if not ok:
				continue
			for si in mi.mesh.get_surface_count():
				var m2: Material = mats[si]
				var key := str(m2.get_instance_id()) + "_" + str(mi.cast_shadow)
				if not groups.has(key):
					groups[key] = {"mat": m2, "items": [], "shadow": mi.cast_shadow}
				groups[key].items.append([mi.mesh, si, cx])
			victims.append(mi)
		elif c is Node3D and not (c is Label3D) and not (c is Light3D) and not (c is GPUParticles3D) and not (c is Camera3D) and not (c is SubViewport):
			_collect(c, cx, keep, groups, victims)


static func _override_all(n: Node, m: Material) -> void:
	if n is MeshInstance3D:
		(n as MeshInstance3D).material_override = m
	for c in n.get_children():
		_override_all(c, m)


const ZoneShader := preload("res://truck/shaders/tractor_zones.gdshader")


## قاطرة بدون تكستشر: صبغ للكابينة، شاصي غامق، زجاج للشبابيك
static func paint_zones(n: Node, paint: Color) -> void:
	if n is MeshInstance3D and (n as MeshInstance3D).mesh:
		var mi := n as MeshInstance3D
		var ab: AABB = mi.mesh.get_aabb()
		var sm := ShaderMaterial.new()
		sm.shader = ZoneShader
		sm.set_shader_parameter("paint", paint)
		sm.set_shader_parameter("box_min", ab.position)
		sm.set_shader_parameter("box_size", ab.size)
		mi.material_override = sm
	for c in n.get_children():
		paint_zones(c, paint)
