class_name WorldBuilder
extends RefCounted
## يبني الطريق والأرض والجزرة الوسطية والأرصفة والنخيل والبيوت واللوحات على طول الطريق

const RoadShader := preload("res://truck/shaders/road.gdshader")
const TerrainShader := preload("res://truck/shaders/terrain.gdshader")
const CHUNK := 250.0

var road: Road
var root: Node3D
var road_mat: ShaderMaterial
var ramp_mat: ShaderMaterial
var terrain_mat: ShaderMaterial
var pads: Array = []          # مناطق مستوية للمنشآت: [s_a, s_b, d_a, d_b, y]
var lamps: Array = []         # مواقع أعمدة الإنارة (للأضواء الحقيقية القريبة)
var mobile := false
var vis_range := 1400.0


func _init(r: Road, parent: Node3D) -> void:
	road = r
	root = Node3D.new()
	root.name = "World"
	parent.add_child(root)
	mobile = TGame.is_mobile()
	if mobile:
		vis_range = 950.0
	road_mat = ShaderMaterial.new()
	road_mat.shader = RoadShader
	ramp_mat = ShaderMaterial.new()
	ramp_mat.shader = RoadShader
	ramp_mat.set_shader_parameter("ramp_mode", 1.0)
	terrain_mat = ShaderMaterial.new()
	terrain_mat.shader = TerrainShader


func add_pad(s_a: float, s_b: float, d_a: float, d_b: float) -> void:
	pads.append([s_a, s_b, d_a, d_b, road.center((s_a + s_b) * 0.5).y])


func pad_y(s: float, d: float) -> Variant:
	for p in pads:
		if s > p[0] - 30.0 and s < p[1] + 30.0 and d > p[2] - 30.0 and d < p[3] + 30.0:
			var w: float = minf(minf(smoothstep(p[0] - 30.0, p[0], s), 1.0 - smoothstep(p[1], p[1] + 30.0, s)),
				minf(smoothstep(p[2] - 30.0, p[2], d), 1.0 - smoothstep(p[3], p[3] + 30.0, d)))
			return [w, p[4]]
	return null


func ground_y(s: float, d: float) -> float:
	var y := road.height_at(s, d)
	var pp = pad_y(s, d)
	if pp != null:
		y = lerpf(y, pp[1] - 0.02, pp[0])
	return y


# ================================================================== الطريق
func build_all() -> void:
	var s := road.s0 + 4.0
	var end := road.length + 300.0
	while s < end:
		var e := minf(s + CHUNK, end)
		var chunk := Node3D.new()
		chunk.name = "chunk_%d" % int(s)
		root.add_child(chunk)
		_road_strip(chunk, s, e)
		_median(chunk, s, e)
		_terrain(chunk, s, e, 1.0)
		_terrain(chunk, s, e, -1.0)
		_props(chunk, s, e)
		s = e
	for r in road.ramps:
		_ramp_strip(r)


func _vr(gi: GeometryInstance3D, far := -1.0) -> void:
	gi.visibility_range_end = vis_range if far < 0.0 else far
	gi.visibility_range_end_margin = 60.0


func _road_strip(parent: Node3D, s_a: float, s_b: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half := Road.edge_right() + Road.SHOULDER + 0.6
	var cols := [-half, -Road.edge_right(), -Road.MEDIAN, 0.0, Road.MEDIAN, Road.edge_right(), half]
	var s := s_a
	var rows: Array = []
	while true:
		var row: Array = []
		for d in cols:
			row.append([road.point(s, d) + Vector3(0, 0.03, 0), Vector2(d, s)])
		rows.append(row)
		if s >= s_b - 0.01:
			break
		# آخر صف بالضبط على نهاية القطعة (حتى ما يصير فراغ بين القطع)
		s = minf(s + Road.STEP * 2.0, s_b)
	for i in rows.size() - 1:
		for j in cols.size() - 1:
			var a = rows[i][j]
			var b = rows[i][j + 1]
			var c = rows[i + 1][j]
			var dd = rows[i + 1][j + 1]
			for v in [a, c, b, b, c, dd]:
				st.set_normal(Vector3.UP)
				st.set_uv(v[1])
				st.add_vertex(v[0])
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = road_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_vr(mi)
	parent.add_child(mi)


## حاجز كونكريتي (نيو جيرسي) بنص الجزرة + أعمدة إنارة بذراعين كل 50 م
func _median(parent: Node3D, s_a: float, s_b: float) -> void:
	var prof := [Vector2(-0.32, 0.0), Vector2(-0.22, 0.25), Vector2(-0.09, 0.82), Vector2(0.09, 0.82), Vector2(0.22, 0.25), Vector2(0.32, 0.0)]
	_extrude(parent, prof, s_a, s_b, 0.0, Models.mat(Color(0.62, 0.61, 0.58), 0.0, 0.85), true)
	var poles: Array = []
	var s := ceilf(s_a / 50.0) * 50.0
	while s < s_b:
		var p := road.point(s, 0.0)
		p.y = road.center(s).y
		poles.append(Transform3D(Basis(Vector3.UP, road.heading(s)), p))
		s += 50.0
	_mm(parent, lamp_pole_mesh(), poles, true)
	_mm(parent, lamp_head_mesh(), poles, false)


func _extrude(parent: Node3D, prof: Array, s_a: float, s_b: float, d0, m: Material, shadow := false, ramp: Dictionary = {}) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var s := s_a
	var prev: Array = []
	while true:
		var dc: float = road.ramp_d(ramp, s) + float(d0) if not ramp.is_empty() else float(d0)
		var c := road.point(s, 0.0)
		var rgt := road.right(s)
		var cur: Array = []
		for p in prof:
			var pos: Vector3 = c + rgt * (dc + p.x)
			pos.y = ground_y(s, dc + p.x) + p.y if not ramp.is_empty() else c.y + p.y
			cur.append(pos)
		if not prev.is_empty():
			for k in prof.size() - 1:
				var a: Vector3 = prev[k]
				var b: Vector3 = prev[k + 1]
				var cc: Vector3 = cur[k]
				var dd: Vector3 = cur[k + 1]
				for v in [a, cc, b, b, cc, dd]:
					st.add_vertex(v)
		prev = cur
		if s >= s_b - 0.01:
			break
		s = minf(s + Road.STEP * 2.0, s_b)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_vr(mi)
	parent.add_child(mi)
	return mi


## شارع المخرج: تبليط + رصيف (كربستون) على الجانبين بعد ما ينفصل
## أطوال الموديلات الحقيقية (نفس قياسات IBRA DRIVE)
const PROP_H := {
	"bld_house": 7.5, "bld_shanasheel": 9.0, "bld_shops": 5.5, "bld_office": 14.0, "bld_rural": 5.5, "bld_checkpoint": 3.6,
	"rocks_set_lo": 1.6, "st_twall": 3.6, "st_sandbags": 1.1, "st_generator": 2.4, "st_pole": 9.0, "oil_pump": 7.0, "oil_tank": 16.0,
	"soldier_iq_1": 1.78, "soldier_iq_2": 1.8, "soldier_iq_3": 1.76,
	"lm_tower": 85.0, "lm_freedom": 11.0, "lm_ishtar": 22.0, "lm_ziggurat": 24.0, "lm_malwiya": 52.0, "lm_hadba": 45.0, "lm_citadel": 26.0,
	"wheel_01": 1.05, "wheel_lo": 1.05, "barrel_03": 0.0, "canisters": 0.0, "pallets": 0.0, "eucalyptus": 11.0,
}
static var _hmesh := {}
var bucket := {}


## مجسم موديل بالطول الحقيقي، قاعدته على الأرض ومركزه بالنص
static func sized_mesh(name: String) -> Mesh:
	if _hmesh.has(name):
		return _hmesh[name]
	var m: Mesh = Models.prop_mesh(name)
	if m == null and ResourceLoader.exists("res://truck/models/%s.glb" % name):
		m = Models.prop_mesh(name)
	if m == null:
		_hmesh[name] = null
		return null
	var ab := m.get_aabb()
	var h: float = float(PROP_H.get(name, 0.0))
	var k := h / maxf(ab.size.y, 0.001) if h > 0.0 else 1.0
	var out := ArrayMesh.new()
	for i in m.get_surface_count():
		var arr := m.surface_get_arrays(i)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		for j in v.size():
			v[j] = Vector3(v[j].x - (ab.position.x + ab.size.x * 0.5), v[j].y - ab.position.y, v[j].z - (ab.position.z + ab.size.z * 0.5)) * k
		arr[Mesh.ARRAY_VERTEX] = v
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		out.surface_set_material(i, m.surface_get_material(i))
	_hmesh[name] = out
	return out


## يحط نسخة من موديل حقيقي على الأرض (ترسم كلها سوية بعدين)
func _put(name: String, s: float, d: float, yaw: float, sc := 1.0, lie := false, sink := 0.05) -> void:
	if _blocked(s, d):
		return
	var p := road.point(s, d)
	p.y = ground_y(s, d) - sink
	var bs := Basis(Vector3.UP, yaw)
	if lie:
		bs = bs * Basis(Vector3.FORWARD, PI / 2)
	if not bucket.has(name):
		bucket[name] = []
	bucket[name].append(Transform3D(bs.scaled(Vector3(sc, sc, sc)), p))


func _flush_bucket(parent: Node3D) -> void:
	for name in bucket:
		var m := sized_mesh(name)
		if m:
			var big: bool = name.begins_with("bld_") or name.begins_with("lm_") or name.begins_with("oil_")
			_mm(parent, m, bucket[name], big or name in ["rocks_set_lo", "st_twall"], 2200.0 if name.begins_with("lm_") else (1300.0 if big else 520.0))
	bucket.clear()


static var _euc: Mesh


## شجرة يوكالبتوز بطول 12 متر
static func euc_mesh() -> Mesh:
	if _euc:
		return _euc
	var m := Models.prop_mesh("eucalyptus")
	if m == null:
		return null
	var ab := m.get_aabb()
	var k := 12.0 / maxf(ab.size.y, 0.01)
	var out := ArrayMesh.new()
	for i in m.get_surface_count():
		var arr := m.surface_get_arrays(i)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		for j in v.size():
			v[j] = Vector3(v[j].x - (ab.position.x + ab.size.x * 0.5), v[j].y - ab.position.y, v[j].z - (ab.position.z + ab.size.z * 0.5)) * k
		arr[Mesh.ARRAY_VERTEX] = v
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		out.surface_set_material(i, m.surface_get_material(i))
	_euc = out
	return out


static var _pads := {}


## تبليط الساحات: أسفلت حقيقي بحبيبات وبقع (أو مقرنص فاتح)، مو لون مسطح
static func pad_mat(col: Color) -> ShaderMaterial:
	var key := col.to_html()
	if _pads.has(key):
		return _pads[key]
	var sh := Shader.new()
	sh.code = """shader_type spatial;
#include "res://truck/shaders/noise.gdshaderinc"
uniform vec3 base : source_color;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float n = vnoise(wp.xz * 2.7) * 0.5 + vnoise(wp.xz * 0.3) * 0.5;
	float g = vnoise(wp.xz * 19.0);
	vec3 c = base * (0.8 + n * 0.3 + g * 0.14);
	float oil = smoothstep(0.78, 0.9, vnoise(wp.xz * 0.12 + 3.0));
	c *= 1.0 - oil * 0.25;
	ALBEDO = c;
	ROUGHNESS = 0.88;
}"""
	var m := ShaderMaterial.new()
	m.shader = sh
	# الأسفلت الغامق يصير رمادي مشمس مثل طرق العراق
	var b := col
	if col.r < 0.3 and absf(col.r - col.b) < 0.05:
		b = Color(0.235, 0.228, 0.22)
	m.set_shader_parameter("base", b)
	_pads[key] = m
	return m


static var _gore: ShaderMaterial


## أسفلت منطقة الفصل بخطوط بيضاء مائلة
static func gore_mat() -> ShaderMaterial:
	if _gore:
		return _gore
	var sh := Shader.new()
	sh.code = """shader_type spatial;
varying vec2 q;
void vertex() { q = UV; }
void fragment() {
	float st = step(0.82, fract((q.y + q.x * 1.2) / 5.0));
	vec3 asph = vec3(0.235, 0.228, 0.22);
	ALBEDO = mix(asph, vec3(0.86), st);
	ROUGHNESS = 0.85;
}"""
	_gore = ShaderMaterial.new()
	_gore.shader = sh
	return _gore


func _ramp_strip(r: Dictionary) -> void:
	var node := Node3D.new()
	node.name = "ramp_" + r.id
	root.add_child(node)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hw := Road.RAMP_W * 0.5
	var s: float = r.s_start
	var prev: Array = []
	while s <= r.s_end:
		var dc := road.ramp_d(r, s)
		var c := road.point(s, 0.0)
		var rgt := road.right(s)
		var cur: Array = []
		for k in 5:
			var u := -hw + k * hw * 0.5
			var p := c + rgt * (dc + u)
			p.y = road.center(s).y + 0.045
			cur.append([p, Vector2(u, s)])
		if not prev.is_empty():
			for k in 4:
				for v in [prev[k], cur[k], prev[k + 1], prev[k + 1], cur[k], cur[k + 1]]:
					st.set_normal(Vector3.UP)
					st.set_uv(v[1])
					st.add_vertex(v[0])
		prev = cur
		s += Road.STEP
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = ramp_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_vr(mi)
	node.add_child(mi)
	# منطقة الفصل (Gore) مبلطة بخطوط مائلة، حتى المقطورة ما تنزل للتراب وهي تلحك المخرج
	var gst := SurfaceTool.new()
	gst.begin(Mesh.PRIMITIVE_TRIANGLES)
	var gprev: Array = []
	var gs: float = r.s_start
	var gore_w := 12.0
	while gs <= r.s_end:
		var inner := road.ramp_d(r, gs) - hw
		var outer := Road.edge_right() + Road.SHOULDER - 0.2
		var w := inner - outer
		var cur2: Array = []
		if w > 0.05 and w < gore_w:
			var c2 := road.point(gs, 0.0)
			var rg := road.right(gs)
			for dd in [outer, inner + 0.1]:
				var p2: Vector3 = c2 + rg * dd
				p2.y = road.center(gs).y + 0.04
				cur2.append([p2, Vector2(dd, gs)])
		if not gprev.is_empty() and not cur2.is_empty():
			for v in [gprev[0], cur2[0], gprev[1], gprev[1], cur2[0], cur2[1]]:
				gst.set_normal(Vector3.UP)
				gst.set_uv(v[1])
				gst.add_vertex(v[0])
		gprev = cur2
		gs += Road.STEP
	var gm := gst.commit()
	if gm and gm.get_surface_count() > 0:
		var gmi := MeshInstance3D.new()
		gmi.mesh = gm
		gmi.material_override = gore_mat()
		gmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_vr(gmi)
		node.add_child(gmi)
	# الرصيف يبدي بس بعد ما يبتعد شارع المخرج عن الطريق (منطقة الفصل)
	var curb_m := Models.mat(Color(0.78, 0.76, 0.7), 0.0, 0.8)
	var paint_m := Models.mat(Color(0.85, 0.75, 0.12), 0.0, 0.7)
	var sa := -1.0
	var ss: float = r.s_start
	while ss <= r.s_end:
		var sep := road.ramp_d(r, ss) - Road.edge_right() - Road.RAMP_W * 0.5
		var ok := sep > 12.0
		if ok and sa < 0.0:
			sa = ss
		if (not ok or ss + Road.STEP > r.s_end) and sa >= 0.0:
			if ss - sa > 6.0:
				for side in [-1.0, 1.0]:
					var prof := [Vector2(side * hw, 0.0), Vector2(side * (hw + 0.02), 0.18), Vector2(side * (hw + 0.3), 0.18), Vector2(side * (hw + 0.32), 0.0)]
					if side < 0.0:
						prof.reverse()
					_extrude(node, prof, sa, ss, 0.0, curb_m, false, r)
				# رصيف ملوّن (أصفر وأسود) عند رأس الفصل
				var nose := Models.box(node, Vector3(1.2, 0.2, 6.0), Vector3.ZERO, paint_m)
				var ns := sa + 3.0
				var np := road.point(ns, road.ramp_d(r, ns) - hw - 1.0)
				np.y = road.center(ns).y + 0.1
				nose.position = np
				nose.rotation.y = road.heading(ns)
			sa = -1.0
		ss += Road.STEP


# ================================================================== الأرض
## نوع المنطقة حسب المحافظة: center الوسط، south الجنوب (نخيل وأهوار)، desert البادية، north الشمال (تلال خضرة)، mountain كردستان
var biome := "center"
const BIOME_ZONES := {
	"center": ["farm", "grove", "farm", "desert", "grove"],
	"south": ["grove", "marsh", "grove", "farm", "marsh"],
	"desert": ["desert", "desert", "farm", "desert", "desert"],
	"north": ["hills", "farm", "hills", "desert", "hills"],
	"mountain": ["hills", "hills", "forest", "hills", "forest"],
}


func zone(s: float) -> String:
	if s < 1600.0:
		return "city"
	if s > road.length - 1400.0:
		return "city"
	var z := int(floor(s / 900.0)) % 5
	return BIOME_ZONES.get(biome, BIOME_ZONES.center)[z]


func _zone_color(s: float, d: float) -> Color:
	var ad := absf(d)
	var p := road.point(s, d)
	var n := Road.terrain_noise(p) / 2.2
	var z := zone(s)
	var dirt := Color(0.5, 0.42, 0.32, 0.0)
	var c := dirt
	match z:
		"farm":
			var f := 0.5 + 0.5 * sin(p.x * 0.013 + p.z * 0.011)
			c = Color(0.28, 0.38, 0.16, 1.0).lerp(Color(0.52, 0.48, 0.24, 1.0), f * 0.7 + n * 0.3)
		"grove":
			c = Color(0.34, 0.33, 0.21, 0.2)
		"desert":
			c = Color(0.72, 0.6, 0.42, 0.0).lerp(Color(0.62, 0.5, 0.36, 0.0), n * 0.5 + 0.5)
		"city":
			c = Color(0.55, 0.5, 0.42, 0.0)
		"marsh":
			var f2 := 0.5 + 0.5 * sin(p.x * 0.02 + p.z * 0.017)
			# أهوار: قصب أخضر باهت وطين رطب (مو لون فاقع)
			c = Color(0.36, 0.38, 0.24, 0.0).lerp(Color(0.3, 0.3, 0.24, 0.0), f2 * 0.8)
		"hills", "forest":
			c = Color(0.3, 0.42, 0.18, 0.0).lerp(Color(0.42, 0.46, 0.24, 0.0), n * 0.5 + 0.5)
	# قرب الطريق تراب وحصى
	return dirt.lerp(c, smoothstep(18.0, 40.0, ad))


func _terrain(parent: Node3D, s_a: float, s_b: float, side: float) -> void:
	var cols := [16.4, 18.0, 20.5, 24.0, 30.0, 40.0, 55.0, 75.0, 100.0, 135.0, 180.0, 240.0, 320.0, 420.0, 600.0]
	if mobile:
		cols = [16.4, 18.5, 24.0, 34.0, 50.0, 75.0, 110.0, 160.0, 240.0, 360.0, 560.0]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows: Array = []
	var s := s_a
	var step := 8.0 if not mobile else 12.0
	while true:
		var row: Array = []
		for dd in cols:
			var d: float = dd * side
			var p := road.point(s, d)
			p.y = ground_y(s, d)
			row.append([p, _zone_color(s, d)])
		rows.append(row)
		if s >= s_b - 0.01:
			break
		s = minf(s + step, s_b)
	for i in rows.size() - 1:
		for j in cols.size() - 1:
			var a = rows[i][j]
			var b = rows[i][j + 1]
			var c = rows[i + 1][j]
			var dd2 = rows[i + 1][j + 1]
			# Godot يعتبر الوجه الأمامي باتجاه عقارب الساعة
			var tri := [a, c, b, b, c, dd2] if side > 0.0 else [a, b, c, b, dd2, c]
			for v in tri:
				st.set_color(v[1])
				st.add_vertex(v[0])
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = terrain_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_vr(mi, vis_range + 400.0)
	parent.add_child(mi)


# ================================================================== النخيل والبيوت والأعمدة
static var _palm: Mesh
static var _house: Mesh
static var _bush: Mesh
static var _pole: Mesh


static func palm_mesh() -> Mesh:
	if _palm:
		return _palm
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var trunk := Color(0.42, 0.32, 0.22)
	var leaf := Color(0.22, 0.38, 0.12)
	var h := 9.0
	# الجذع (مخروط بستة أضلاع)
	for i in 6:
		var a0 := TAU * i / 6.0
		var a1 := TAU * (i + 1) / 6.0
		var r0 := 0.32
		var r1 := 0.22
		var p00 := Vector3(cos(a0) * r0, 0, sin(a0) * r0)
		var p01 := Vector3(cos(a1) * r0, 0, sin(a1) * r0)
		var p10 := Vector3(cos(a0) * r1, h, sin(a0) * r1)
		var p11 := Vector3(cos(a1) * r1, h, sin(a1) * r1)
		for v in [p00, p10, p01, p01, p10, p11]:
			st.set_color(trunk)
			st.add_vertex(v)
	# السعف: شرائط متدلية
	for i in 12:
		var a := TAU * i / 12.0 + (0.2 if i % 2 else 0.0)
		var dir := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-dir.z, 0, dir.x)
		var up := 0.6 if i % 2 else 0.2
		var pts: Array = []
		for k in 5:
			var u := k / 4.0
			var p := Vector3(0, h, 0) + dir * (u * 4.0) + Vector3(0, up * u * 2.0 - u * u * 3.4, 0)
			pts.append(p)
		for k in 4:
			var w0 := 0.55 * sin((k / 4.0) * PI + 0.3)
			var w1 := 0.55 * sin(((k + 1) / 4.0) * PI + 0.3)
			var a0: Vector3 = pts[k] - side * w0
			var b0: Vector3 = pts[k] + side * w0
			var a1: Vector3 = pts[k + 1] - side * w1
			var b1: Vector3 = pts[k + 1] + side * w1
			var lc := leaf.lerp(Color(0.5, 0.5, 0.2), k * 0.12)
			for v in [a0, a1, b0, b0, a1, b1, a0, b0, a1, b0, b1, a1]:
				st.set_color(lc)
				st.add_vertex(v)
	# عذوق تمر
	for i in 3:
		var a := TAU * i / 3.0
		var c := Vector3(cos(a) * 0.45, h - 0.5, sin(a) * 0.45)
		for k in 3:
			var q := c + Vector3(0, -k * 0.2, 0)
			for v in [q + Vector3(-0.15, 0, 0), q + Vector3(0, -0.3, 0), q + Vector3(0.15, 0, 0)]:
				st.set_color(Color(0.75, 0.42, 0.1))
				st.add_vertex(v)
	st.generate_normals()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.85
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.backlight_enabled = true
	m.backlight = Color(0.25, 0.3, 0.1)
	_palm = st.commit()
	_palm.surface_set_material(0, m)
	return _palm


static func house_mesh() -> Mesh:
	if _house:
		return _house
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wall := Color(0.78, 0.7, 0.56)
	_cube(st, Vector3(0, 1.6, 0), Vector3(8.0, 3.2, 7.0), wall)
	_cube(st, Vector3(0, 3.35, 0), Vector3(8.2, 0.3, 7.2), wall.darkened(0.1))
	# سياج السطح
	_cube(st, Vector3(0, 3.7, -3.5), Vector3(8.0, 0.5, 0.15), wall)
	_cube(st, Vector3(0, 3.7, 3.5), Vector3(8.0, 0.5, 0.15), wall)
	# خزان الماي الأسود على السطح (تفصيل عراقي)
	_cube(st, Vector3(2.5, 4.1, 1.8), Vector3(1.2, 1.1, 1.2), Color(0.12, 0.12, 0.13))
	_cube(st, Vector3(2.5, 3.55, 1.8), Vector3(1.3, 0.1, 1.3), Color(0.35, 0.35, 0.35))
	# باب وشبابيك
	_cube(st, Vector3(0, 1.1, -3.52), Vector3(1.2, 2.2, 0.06), Color(0.35, 0.22, 0.14))
	for x in [-2.6, 2.6]:
		_cube(st, Vector3(x, 1.9, -3.52), Vector3(1.3, 1.1, 0.06), Color(0.15, 0.2, 0.25))
	st.generate_normals()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.9
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_house = st.commit()
	_house.surface_set_material(0, m)
	return _house


static var _lpole: Mesh
static var _lhead: Mesh
static var lamp_head_mat: StandardMaterial3D


static func lamp_pole_mesh() -> Mesh:
	if _lpole:
		return _lpole
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var g := Color(0.55, 0.56, 0.58)
	_cube(st, Vector3(0, 5.8, 0), Vector3(0.24, 11.6, 0.24), g)
	for sx in [-1.0, 1.0]:
		_cube(st, Vector3(sx * 2.7, 11.4, 0), Vector3(5.4, 0.14, 0.14), g)
		_cube(st, Vector3(sx * 5.3, 11.25, 0), Vector3(0.9, 0.22, 0.45), Color(0.3, 0.3, 0.32))
	st.generate_normals()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.metallic = 0.5
	m.roughness = 0.5
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_lpole = st.commit()
	_lpole.surface_set_material(0, m)
	return _lpole


static func lamp_head_mesh() -> Mesh:
	if _lhead:
		return _lhead
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for sx in [-1.0, 1.0]:
		_cube(st, Vector3(sx * 5.3, 11.12, 0), Vector3(0.75, 0.05, 0.35), Color.WHITE)
	lamp_head_mat = StandardMaterial3D.new()
	lamp_head_mat.albedo_color = Color(1.0, 0.85, 0.6)
	lamp_head_mat.emission_enabled = true
	lamp_head_mat.emission = Color(1.0, 0.82, 0.55)
	lamp_head_mat.emission_energy_multiplier = 0.0
	lamp_head_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_lhead = st.commit()
	_lhead.surface_set_material(0, lamp_head_mat)
	return _lhead


static var _rocks: Array = []


static func rock_mesh(i: int) -> Mesh:
	if _rocks.is_empty():
		_rocks = [Models.prop_mesh("moon_rock_05"), Models.prop_mesh("moon_rock_06")]
	return _rocks[i]


static func bush_mesh() -> Mesh:
	if _bush:
		return _bush
	var sm := SphereMesh.new()
	sm.radius = 0.9
	sm.height = 1.2
	sm.radial_segments = 8
	sm.rings = 4
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.36, 0.38, 0.2)
	m.roughness = 1.0
	sm.material = m
	_bush = sm
	return _bush


static func pole_mesh() -> Mesh:
	if _pole:
		return _pole
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_cube(st, Vector3(0, 5.0, 0), Vector3(0.22, 10.0, 0.22), Color(0.55, 0.55, 0.55))
	_cube(st, Vector3(0, 9.4, 0), Vector3(2.6, 0.14, 0.14), Color(0.4, 0.4, 0.4))
	st.generate_normals()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.7
	m.metallic = 0.4
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_pole = st.commit()
	_pole.surface_set_material(0, m)
	return _pole


static func _cube(st: SurfaceTool, c: Vector3, sz: Vector3, col: Color) -> void:
	var h := sz * 0.5
	var faces := [
		[Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1)],
		[Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, -1)],
		[Vector3(0, 1, 0), Vector3(0, 0, 1), Vector3(1, 0, 0)],
		[Vector3(0, -1, 0), Vector3(0, 0, -1), Vector3(1, 0, 0)],
		[Vector3(0, 0, 1), Vector3(-1, 0, 0), Vector3(0, 1, 0)],
		[Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(0, 1, 0)],
	]
	for f in faces:
		var n: Vector3 = f[0]
		var u: Vector3 = f[1]
		var v: Vector3 = f[2]
		var o := c + n * h
		var uu := u * h
		var vv := v * h
		var p := [o - uu - vv, o + uu - vv, o + uu + vv, o - uu + vv]
		for k in [0, 1, 2, 0, 2, 3]:
			st.set_color(col)
			st.set_normal(n)
			st.add_vertex(p[k])


func _mm(parent: Node3D, mesh: Mesh, xfs: Array, shadow := true, far := -1.0) -> void:
	if xfs.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xfs.size()
	for i in xfs.size():
		mm.set_instance_transform(i, xfs[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow and not mobile else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_vr(mi, far)
	parent.add_child(mi)


func _blocked(s: float, d: float) -> bool:
	if pad_y(s, d) != null:
		return true
	return false


func _props(parent: Node3D, s_a: float, s_b: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(s_a) * 31 + 5
	var palms: Array = []
	var trees: Array = []
	var trees2: Array = []
	var trees3: Array = []
	var eucs: Array = []
	var apples: Array = []
	var cliffs: Array = []
	var adobes: Array = []
	var houses: Array = []
	var bushes: Array = []
	var poles: Array = []
	var dens := 0.55 if mobile else 1.0
	var s := s_a
	while s < s_b:
		var z := zone(s)
		for side in [-1.0, 1.0]:
			var n_palm: float = {"grove": 9, "farm": 3, "desert": 0, "city": 2, "marsh": 5, "hills": 0, "forest": 0}[z] * dens
			for i in int(n_palm + rng.randf()):
				var d: float = side * rng.randf_range(32.0, 380.0)
				var ss := s + rng.randf_range(0.0, 40.0)
				if _blocked(ss, d):
					continue
				var p := road.point(ss, d)
				p.y = ground_y(ss, d) - 0.1
				var sc := rng.randf_range(0.75, 1.25)
				palms.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, sc * rng.randf_range(0.85, 1.2), sc)), p))
			# تفاصيل صغيرة: صخور، تايرات قديمة، جلكانات، براميل، طبليات خشب، مضخات نفط
			if z in ["desert", "hills", "farm", "grove"] and rng.randf() < 0.55 * dens:
				_put("rocks_set_lo", s + rng.randf_range(0.0, 40.0), side * rng.randf_range(24.0, 320.0), rng.randf() * TAU, rng.randf_range(0.5, 1.6), false, 0.2)
			var dn: float = side * rng.randf_range(Road.edge_right() + Road.SHOULDER + 2.0, Road.edge_right() + 22.0)
			var sn := s + rng.randf_range(0.0, 40.0)
			var rr := rng.randf()
			if rr < 0.07:
				_put("wheel_lo", sn, dn, rng.randf() * TAU, rng.randf_range(0.8, 1.0), true, -0.02)
			elif rr < 0.12:
				_put("canisters", sn, dn, rng.randf() * TAU)
			elif rr < 0.15:
				_put("barrel_03", sn, dn, rng.randf() * TAU)
			elif rr < 0.17 and z in ["farm", "grove", "city"]:
				_put("pallets", sn, dn, rng.randf() * TAU)
			if biome in ["desert", "south"] and z == "desert" and rng.randf() < 0.05:
				var dop: float = side * rng.randf_range(90.0, 420.0)
				_put("oil_pump", s + 20.0, dop, rng.randf() * TAU)
				if rng.randf() < 0.3:
					_put("oil_tank", s + 40.0, dop + side * 30.0, 0.0)
			# صفوف أشجار اليوكالبتوز على جانب الطريق (مثل طرق العراق)
			if z in ["farm", "grove", "city"] and biome in ["center", "south"] and int(s / 400.0) % 3 == 0:
				for i in 2:
					var de: float = side * rng.randf_range(34.0, 44.0)
					var se := s + i * 20.0 + rng.randf_range(-2.0, 2.0)
					if _blocked(se, de):
						continue
					var pe := road.point(se, de)
					pe.y = ground_y(se, de) - 0.1
					var sce := rng.randf_range(0.85, 1.2)
					eucs.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sce, sce, sce)), pe))
			# بساتين تفاح بمزارع الشمال
			if z == "farm" and biome in ["north", "mountain"]:
				for i in int(4.0 * dens + rng.randf()):
					var da: float = side * rng.randf_range(40.0, 260.0)
					var sa2 := s + rng.randf_range(0.0, 40.0)
					if _blocked(sa2, da):
						continue
					var pa := road.point(sa2, da)
					pa.y = ground_y(sa2, da) - 0.05
					var sca := rng.randf_range(0.8, 1.2)
					apples.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sca, sca, sca)), pa))
			# صخور الجبال (جروف) على جوانب طريق كردستان
			if biome == "mountain" and z in ["hills", "forest"] and rng.randf() < 0.22:
				var dc: float = side * rng.randf_range(70.0, 180.0)
				var sc5 := s + rng.randf_range(0.0, 40.0)
				if not _blocked(sc5, dc):
					var pc := road.point(sc5, dc)
					pc.y = ground_y(sc5, dc) - 2.5
					var scc := rng.randf_range(0.9, 1.5)
					cliffs.append(Transform3D(Basis(Vector3.UP, road.heading(sc5) + (PI / 2 if side > 0 else -PI / 2) + rng.randf_range(-0.3, 0.3)).scaled(Vector3(scc * 1.4, scc * rng.randf_range(0.55, 0.8), scc)), pc))
			var n_tree: float = {"hills": 3, "forest": 7}.get(z, 0.0) * dens
			for i in int(n_tree + rng.randf()):
				var dt2: float = side * rng.randf_range(30.0, 360.0)
				var st2 := s + rng.randf_range(0.0, 40.0)
				if _blocked(st2, dt2):
					continue
				var pt := road.point(st2, dt2)
				pt.y = ground_y(st2, dt2) - 0.1
				var sct := rng.randf_range(2.2, 4.0)
				var pick := rng.randi() % 3
				if pick == 0:
					trees.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sct, sct, sct)), pt))
				else:
					var sc6 := rng.randf_range(0.8, 1.25)
					(trees2 if pick == 1 else trees3).append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc6, sc6, sc6)), pt))
			var n_house: float = {"grove": 0.25, "farm": 0.35, "desert": 0.05, "city": 1.6, "marsh": 0.15, "hills": 0.3, "forest": 0.2}[z] * dens
			if rng.randf() < n_house:
				var d2: float = side * rng.randf_range(45.0, 260.0 if z != "city" else 160.0)
				var ss2 := s + rng.randf_range(0.0, 40.0)
				if not _blocked(ss2, d2):
					var p2 := road.point(ss2, d2)
					p2.y = ground_y(ss2, d2) - 0.05
					var sc2 := rng.randf_range(0.8, 1.5)
					var hb := Basis(Vector3.UP, road.heading(ss2) + (0.0 if rng.randf() < 0.7 else PI / 2) + rng.randf_range(-0.1, 0.1))
					# بيوت طين بالريف (تصميم حقيقي) وبيوت طابوق بالمدن
					var r2 := rng.randf()
					if z != "city" and biome in ["desert", "south", "center"] and r2 < 0.4:
						adobes.append(Transform3D(hb, p2))
					elif r2 < 0.85:
						# بيوت ومحلات حقيقية من IBRA DRIVE (شناشيل، محلات، بيوت، عمارات)
						var pool: Array = (["bld_house", "bld_shops", "bld_office"] if biome in ["north", "mountain"] else ["bld_shanasheel", "bld_shops", "bld_house", "bld_office"]) if z == "city" else ["bld_rural", "bld_house"]
						var bn: String = pool[rng.randi() % pool.size()]
						if not bucket.has(bn):
							bucket[bn] = []
						bucket[bn].append(Transform3D(hb, p2 - Vector3(0, 0.1, 0)))
						if rng.randf() < 0.25:
							_put("st_generator", s + rng.randf_range(-6.0, 6.0), d2 + side * 9.0, rng.randf() * TAU)
					else:
						houses.append(Transform3D(hb.scaled(Vector3(sc2, rng.randf_range(0.9, 1.4) if z == "city" else 1.0, sc2)), p2))
			for i in int(({"grove": 1, "farm": 2, "desert": 4, "city": 1, "marsh": 9, "hills": 3, "forest": 2}[z]) * dens + rng.randf()):
				var d3: float = side * rng.randf_range(19.0, 300.0)
				var ss3 := s + rng.randf_range(0.0, 40.0)
				if _blocked(ss3, d3):
					continue
				var p3 := road.point(ss3, d3)
				p3.y = ground_y(ss3, d3) - 0.3
				var sc3 := rng.randf_range(0.4, 1.3)
				bushes.append(Transform3D(Basis().scaled(Vector3(sc3, sc3 * 0.8, sc3)), p3))
		# أعمدة الكهرباء على اليمين كل 60 متر
		if int(s) % 60 < 40 and not _blocked(s, 26.0):
			var pp := road.point(s, 26.0)
			pp.y = ground_y(s, 26.0)
			poles.append(Transform3D(Basis(Vector3.UP, road.heading(s) + PI / 2), pp))
		s += 40.0
	# صخور (Poly Haven) بالصحراء وجنب الطريق
	var rocks: Array = []
	var z0 := zone(s_a)
	var n_rock: float = {"desert": 14, "farm": 2, "grove": 1, "city": 1, "marsh": 0, "hills": 8, "forest": 5}[z0] * dens
	for i in int(n_rock):
		var side2 := -1.0 if rng.randf() < 0.5 else 1.0
		var d4: float = side2 * rng.randf_range(20.0, 350.0)
		var ss4 := rng.randf_range(s_a, s_b)
		if _blocked(ss4, d4):
			continue
		var p4 := road.point(ss4, d4)
		p4.y = ground_y(ss4, d4) - 0.15
		var sc4 := rng.randf_range(6.0, 28.0) * (1.0 if rng.randf() < 0.85 else 2.5)
		rocks.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc4, sc4 * rng.randf_range(0.6, 1.1), sc4)), p4))
	if not rocks.is_empty():
		var half := rocks.size() / 2
		var rm1 := rock_mesh(0)
		var rm2 := rock_mesh(1)
		if rm1:
			_mm(parent, rm1, rocks.slice(0, half), true, 900.0)
		if rm2:
			_mm(parent, rm2, rocks.slice(half), true, 900.0)
	_mm(parent, palm_mesh(), palms, true)
	if not cliffs.is_empty():
		var cm := Models.prop_mesh("cliff")
		if cm:
			_mm(parent, cm, cliffs, true, 1300.0)
	for pair in [[trees2, "aspen"], [trees3, "cypress"]]:
		if not (pair[0] as Array).is_empty():
			var tm2 := Models.prop_mesh(pair[1])
			if tm2:
				_mm(parent, tm2, pair[0], true, 1000.0)
	if not eucs.is_empty():
		var em := euc_mesh()
		if em:
			_mm(parent, em, eucs, true, 1100.0)
	if not apples.is_empty():
		var am := Models.prop_mesh("apple_tree")
		if am:
			_mm(parent, am, apples, true, 900.0)
	if not adobes.is_empty():
		var hm := Models.prop_mesh("adobe_house")
		if hm:
			_mm(parent, hm, adobes, true, 1100.0)
	if not trees.is_empty():
		var tm := Models.prop_mesh("tree_small_02")
		if tm:
			_mm(parent, tm, trees, true, 1100.0)
	_mm(parent, house_mesh(), houses, true)
	_flush_bucket(parent)
	_mm(parent, bush_mesh(), bushes, false, 600.0)
	_mm(parent, pole_mesh(), poles, false)


# ================================================================== اللوحات الإرشادية
func sign(s: float, d: float, lines: Array, col := Color(0.05, 0.38, 0.2), w := 5.0, h := 2.4) -> Node3D:
	# اللوحة دائماً برّا الكتف، وإذا أكو مخرج بنفس المكان تنحط ورا رصيفه
	if d > 0.0:
		d = maxf(d, Road.edge_right() + Road.SHOULDER + w * 0.5 + 1.8)
		for r in road.ramps:
			if s > r.s_start - 10.0 and s < r.s_end + 10.0 and (not r.from_side):
				d = maxf(d, road.ramp_d(r, s) + Road.RAMP_W * 0.5 + w * 0.5 + 2.0)
	var n := Node3D.new()
	root.add_child(n)
	var p := road.point(s, d)
	p.y = ground_y(s, d)
	n.position = p
	n.rotation.y = road.heading(s)
	var post := Models.mat(Color(0.6, 0.6, 0.62), 0.7, 0.4)
	for x in [-w * 0.35, w * 0.35]:
		Models.box(n, Vector3(0.15, 4.2, 0.15), Vector3(x, 2.1, 0.0), post)
	Models.box(n, Vector3(w, h, 0.08), Vector3(0, 4.2 + h * 0.5 - 0.6, 0), Models.mat(col, 0.1, 0.5))
	Models.box(n, Vector3(w + 0.12, h + 0.12, 0.06), Vector3(0, 4.2 + h * 0.5 - 0.6, -0.02), Models.mat(Color.WHITE, 0.1, 0.5))
	var y := 4.2 + h - 0.95
	for l in lines:
		# اللوحة تواجه السايق الجاي من ورا (+Z)
		var lb := Models.label(n, l[0], Vector3(0, y, 0.06), l[1], Color.WHITE, Vector3.ZERO, 0.012)
		lb.shaded = false
		y -= l[1] * 0.012 * 1.35
	Models.merge(n)
	return n
