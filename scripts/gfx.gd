extends Node
## IBRA DRIVE — حزمة الرسوم المتقدمة (12 تقنية):
## ضوضاء إجرائية، إزاحة، نورمال، خشونة (بشيدر الأرض) • ظلال ناعمة PCSS • إضاءة HDR من السما
## تشتت تحت السطح (الجلد والأوراق) • جزيئات (رمل، دخان، شرار) • ضباب حجمي وأشعة الشمس
## ضبابية حركة • محاكاة الرمل والثلج تحت التايرات • ACES
## الحاسبة تاخذ كل شي، الموبايل ياخذ الخفيف بس حتى الأداء ما ينزل

const MotionBlur := preload("res://scripts/motion_blur.gd")

var world: Node3D
var hq := true          # حاسبة + جودة عالية
var forward_plus := true
# --- محاكاة الرمل: خريطة إزاحة تتبع السيارة
var trail_res := 512
var trail_size := 64.0
var trail_img: Image
var trail_tex: ImageTexture
var trail_origin := Vector2.ZERO
var trail_dirty := false
var trail_last: Array = [Vector3.INF, Vector3.INF, Vector3.INF, Vector3.INF]
var deform := 0.0
var trail_mats: Array = []
# --- جزيئات
var grains: Array = []
var exhaust: GPUParticles3D
var heightfield: GPUParticlesCollisionHeightField3D
var exhaust_z := 2.0
# --- ضبابية الحركة
var blur: CompositorEffect
var frame := 0


static func high_quality() -> bool:
	return not Game.is_mobile() and bool(Game.data.get("gfx_hq", true))


## 07 Subsurface Scattering للشخصيات: الضو يتشتت تحت الجلد (الأذن والوجه يحمرون شوية ضد الشمس)
static func skin_sss(root: Node) -> void:
	if not high_quality():
		return
	var stack: Array = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			if mi.mesh == null:
				continue
			for i in mi.mesh.get_surface_count():
				var m := mi.get_active_material(i)
				if m is StandardMaterial3D:
					var sm := (m as StandardMaterial3D).duplicate() as StandardMaterial3D
					sm.subsurf_scatter_enabled = true
					sm.subsurf_scatter_strength = 0.22
					sm.subsurf_scatter_skin_mode = true
					mi.set_surface_override_material(i, sm)


func setup(w: Node3D) -> void:
	world = w
	name = "Gfx"
	hq = high_quality()
	forward_plus = RenderingServer.get_current_rendering_method() == "forward_plus"
	if Game.is_mobile():
		trail_res = 256
		trail_size = 44.0
	_setup_lighting()
	_setup_ground()
	_setup_trail()
	_setup_particles()
	_setup_blur()


# ================================================================ 05 ظلال ناعمة + 06 HDRI + 09 ضباب حجمي + 12 ACES
func _setup_lighting() -> void:
	var env: Environment = world.env
	var sun: DirectionalLight3D = world.sun
	# ACES: مدى أبيض أعلى حتى الشمس والأضواء القوية تنضغط بنعومة بدل ما تحترك
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_white = 8.0
	if hq:
		# PCSS: الظل حاد قرب الجسم وينعم كل ما يبعد (حجم قرص الشمس الحقيقي تقريباً)
		sun.light_angular_distance = 0.7
		sun.shadow_blur = 1.0
		world.moon.light_angular_distance = 1.2
		var sky: Sky = env.sky
		sky.radiance_size = Sky.RADIANCE_SIZE_256
		if forward_plus:
			# إضاءة غير مباشرة من الشاشة: الرمل يعكس لونه على السيارة والجدران
			env.ssil_enabled = true
			env.ssil_radius = 4.0
			env.ssil_intensity = 0.8
			env.ssao_intensity = 1.6
			# ضباب حجمي: أشعة الشمس تبين بالجو، وأضواء السيارة تبين كحزم بالليل
			env.volumetric_fog_enabled = true
			env.volumetric_fog_density = 0.004
			env.volumetric_fog_anisotropy = 0.6
			env.volumetric_fog_length = 140.0
			env.volumetric_fog_detail_spread = 1.6
			env.volumetric_fog_gi_inject = 0.4
			env.volumetric_fog_sky_affect = 0.1
			env.volumetric_fog_ambient_inject = 0.15
			env.volumetric_fog_temporal_reprojection_enabled = true
			sun.light_volumetric_fog_energy = 1.4
			for l in world.car.headlights if world.car else []:
				(l as Light3D).light_volumetric_fog_energy = 2.5
	# مصابيح السيارة ظلها ناعم
	if world.car:
		for l in world.car.headlights:
			(l as Light3D).shadow_blur = 1.5 if hq else 1.0


func _setup_ground() -> void:
	var gm: ShaderMaterial = world.ground_mat
	if gm == null:
		return
	gm.set_shader_parameter("hq", 1.0 if hq else 0.0)
	gm.set_shader_parameter("pom_steps", 10 if hq else 0)


# ================================================================ 11 محاكاة الرمل
func _setup_trail() -> void:
	var b: Dictionary = world.biome
	if b.is_empty():
		return
	var grip: float = b.get("grip", 1.0)
	var dusty: float = b.get("dusty", 0.5)
	deform = clampf((1.0 - grip) * 2.4, 0.0, 1.0) * clampf(dusty * 1.2, 0.3, 1.0)
	if deform < 0.12:
		return
	trail_img = Image.create(trail_res, trail_res, false, Image.FORMAT_L8)
	trail_img.fill(Color(128.0 / 255.0, 0, 0))
	trail_tex = ImageTexture.create_from_image(trail_img)
	if world.car:
		trail_origin = Vector2(world.car.global_position.x, world.car.global_position.z)
	var gm: ShaderMaterial = world.ground_mat
	var tc: Color = b.get("track", Color(0.5, 0.4, 0.3))
	var lc: Color = b.get("low", Color(0.7, 0.6, 0.5))
	# لون الأخدود = نسبة لون الأثر إلى لون الأرض (أغمق شوية من الرمل)
	var tint := Color(clampf(tc.r / maxf(lc.r, 0.05), 0.55, 0.95), clampf(tc.g / maxf(lc.g, 0.05), 0.55, 0.95), clampf(tc.b / maxf(lc.b, 0.05), 0.55, 0.95))
	gm.set_shader_parameter("trail_tex", trail_tex)
	gm.set_shader_parameter("trail_size", trail_size)
	gm.set_shader_parameter("trail_texel", 1.5 / trail_res)
	gm.set_shader_parameter("trail_on", deform)
	gm.set_shader_parameter("trail_tint", tint)
	gm.set_shader_parameter("trail_origin", trail_origin)
	# آثار التايرات القديمة (ملصقات) تخف لأن الأخدود الحقيقي صار يبين
	if "track_mat" in world and world.track_mat:
		var m: StandardMaterial3D = world.track_mat
		m.albedo_color.a *= lerpf(1.0, 0.25, deform)


func _recenter(p: Vector2) -> void:
	var mpp := trail_size / trail_res
	var off := Vector2i(roundi((p.x - trail_origin.x) / mpp), roundi((p.y - trail_origin.y) / mpp))
	if off == Vector2i.ZERO:
		return
	var ni := Image.create(trail_res, trail_res, false, Image.FORMAT_L8)
	ni.fill(Color(128.0 / 255.0, 0, 0))
	var w := trail_res - absi(off.x)
	var h := trail_res - absi(off.y)
	if w > 0 and h > 0:
		ni.blit_rect(trail_img, Rect2i(maxi(off.x, 0), maxi(off.y, 0), w, h), Vector2i(maxi(-off.x, 0), maxi(-off.y, 0)))
	trail_img = ni
	trail_origin += Vector2(off) * mpp
	trail_dirty = true
	(world.ground_mat as ShaderMaterial).set_shader_parameter("trail_origin", trail_origin)


func _stamp(p: Vector3, half_w: float, depth: float) -> void:
	var mpp := trail_size / trail_res
	var cx := (p.x - trail_origin.x) / mpp + trail_res * 0.5
	var cy := (p.z - trail_origin.y) / mpp + trail_res * 0.5
	var r := half_w / mpp
	var rr := r * 2.2
	var x0 := maxi(int(cx - rr), 0)
	var x1 := mini(int(cx + rr) + 1, trail_res - 1)
	var y0 := maxi(int(cy - rr), 0)
	var y1 := mini(int(cy + rr) + 1, trail_res - 1)
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var d := Vector2(x - cx, y - cy).length()
			if d > rr:
				continue
			var cur := trail_img.get_pixel(x, y).r
			var v := cur
			if d <= r:
				# الأخدود: عميق بالنص (شكل حرف U)
				var k := 1.0 - (d / r) * (d / r) * 0.6
				v = minf(cur, 0.5 - depth * k)
			elif cur >= 0.499:
				# الرمل المزاح يتكوم على الجوانب
				var e := 1.0 - absf((d - r) / (rr - r) * 2.0 - 1.0)
				v = maxf(cur, 0.502 + depth * 0.5 * e)
			if absf(v - cur) > 0.002:
				trail_img.set_pixel(x, y, Color(v, v, v))
	trail_dirty = true


func _update_trail() -> void:
	var car = world.car
	if trail_img == null or car == null:
		return
	var cp := Vector2(car.global_position.x, car.global_position.z)
	if cp.distance_to(trail_origin) > trail_size * 0.22:
		_recenter(cp)
	var spd: float = car.linear_velocity.length()
	var snow: float = clampf(float(world.base_snow) + float(world.snow_acc), 0.0, 1.0) if "snow_acc" in world else 0.0
	var depth := clampf(deform + snow * 0.4, 0.0, 1.0) * clampf(car.mass / 1400.0, 0.6, 1.7) * 0.3
	var half_w := clampf(car.wheel_r * 0.75, 0.2, 0.5)
	for i in mini(car.wheels.size(), 4):
		var w: Dictionary = car.wheels[i]
		var last: Vector3 = trail_last[i]
		# التاير يرتفع لحظة بالمطبات: نكمل الخط من آخر نقطة بدل ما ينقطع
		if not w["grounded"] or spd < 0.3:
			continue
		var cpos: Vector3 = w["contact"]
		if world.has_method("on_road") and world.on_road(cpos.x, cpos.z):
			trail_last[i] = Vector3.INF
			continue
		if world.has_water and cpos.y < world.water_level + 0.05:
			trail_last[i] = Vector3.INF
			continue
		if last == Vector3.INF or last.distance_to(cpos) > 4.0:
			_stamp(cpos, half_w, depth)
		else:
			var dist := last.distance_to(cpos)
			var steps := int(dist / (trail_size / trail_res)) + 1
			if dist < 0.05:
				continue
			for s in range(1, steps + 1):
				_stamp(last.lerp(cpos, float(s) / steps), half_w, depth)
		trail_last[i] = cpos


# ================================================================ 08 جزيئات: رمل يطير ويرجع يكع + دخان الإكزوز
func _soft_tex() -> Texture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(0.5, 0.0)
	gt.width = 32
	gt.height = 32
	return gt


func _setup_particles() -> void:
	var car = world.car
	if car == null:
		return
	var b: Dictionary = world.biome
	var soft := _soft_tex()
	# حبيبات رمل/ثلج تنرمي من التايرات الخلفية وتصطدم بالأرض (فيزياء جزيئات على GPU)
	if deform >= 0.12:
		var gc: Color = b.get("dust", Color(0.85, 0.75, 0.55))
		for i in 2:
			var pm := ParticleProcessMaterial.new()
			pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
			pm.emission_box_extents = Vector3(0.18, 0.05, 0.1)
			pm.direction = Vector3(0, 0.75, 1)
			pm.spread = 22.0
			pm.initial_velocity_min = 1.5
			pm.initial_velocity_max = 5.5
			pm.inherit_velocity_ratio = 0.25
			pm.gravity = Vector3(0, -9.8, 0)
			pm.scale_min = 0.5
			pm.scale_max = 1.3
			pm.color = gc.lightened(0.06)
			pm.collision_mode = ParticleProcessMaterial.COLLISION_RIGID
			pm.collision_bounce = 0.08
			pm.collision_friction = 0.9
			pm.collision_use_scale = true
			var q := QuadMesh.new()
			q.size = Vector2(0.055, 0.055)
			var m := StandardMaterial3D.new()
			m.vertex_color_use_as_albedo = true
			m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
			m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
			m.albedo_texture = soft
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			m.alpha_scissor_threshold = 0.45
			m.roughness = 1.0
			q.material = m
			var p := GPUParticles3D.new()
			p.amount = 500 if hq else 220
			p.lifetime = 1.6
			p.draw_pass_1 = q
			p.process_material = pm
			p.local_coords = false
			p.amount_ratio = 0.0
			p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			p.visibility_aabb = AABB(Vector3(-20, -10, -20), Vector3(40, 20, 40))
			p.collision_base_size = 0.04
			world.add_child(p)
			grains.append(p)
		heightfield = GPUParticlesCollisionHeightField3D.new()
		heightfield.size = Vector3(40, 30, 40)
		heightfield.resolution = GPUParticlesCollisionHeightField3D.RESOLUTION_256
		heightfield.update_mode = GPUParticlesCollisionHeightField3D.UPDATE_MODE_WHEN_MOVED
		heightfield.follow_camera_enabled = false
		world.add_child(heightfield)
	# دخان الإكزوز: يبين أكثر لما تدوس بنزين وبالبرد
	var epm := ParticleProcessMaterial.new()
	epm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	epm.emission_sphere_radius = 0.06
	epm.direction = Vector3(0, 0.3, 1)
	epm.spread = 15.0
	epm.initial_velocity_min = 0.8
	epm.initial_velocity_max = 1.8
	epm.gravity = Vector3(0, 0.35, 0)
	epm.damping_min = 0.5
	epm.damping_max = 1.0
	epm.turbulence_enabled = hq
	epm.turbulence_noise_strength = 0.6
	var curve := Curve.new()
	curve.max_value = 4.0
	curve.add_point(Vector2(0, 0.4))
	curve.add_point(Vector2(1, 3.2))
	var ct := CurveTexture.new()
	ct.curve = curve
	epm.scale_curve = ct
	var grad := Gradient.new()
	grad.set_color(0, Color(0.55, 0.55, 0.57, 0.0))
	grad.set_color(1, Color(0.7, 0.7, 0.72, 0.0))
	grad.add_point(0.1, Color(0.45, 0.45, 0.47, 0.32))
	var gtex := GradientTexture1D.new()
	gtex.gradient = grad
	epm.color_ramp = gtex
	var eq := QuadMesh.new()
	eq.size = Vector2(0.35, 0.35)
	var em := StandardMaterial3D.new()
	em.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	em.vertex_color_use_as_albedo = true
	em.albedo_texture = soft
	em.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	em.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	eq.material = em
	exhaust = GPUParticles3D.new()
	exhaust.amount = 70
	exhaust.lifetime = 1.8
	exhaust.draw_pass_1 = eq
	exhaust.process_material = epm
	exhaust.local_coords = false
	exhaust.amount_ratio = 0.2
	exhaust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	exhaust.visibility_aabb = AABB(Vector3(-10, -5, -10), Vector3(20, 10, 20))
	world.add_child(exhaust)
	# مكان الإكزوز: ورا التايرات الخلفية
	var zmax := 1.6
	for w in car.wheels:
		var pv: Node3D = w["pivot"]
		zmax = maxf(zmax, car.to_local(pv.global_position).z)
	exhaust_z = zmax + car.wheel_r + 0.35


func _update_particles() -> void:
	var car = world.car
	if car == null:
		return
	var spd: float = car.linear_velocity.length()
	var xf: Transform3D = car.global_transform
	if exhaust:
		exhaust.global_transform = Transform3D(xf.basis, xf * Vector3(0.45, 0.32, exhaust_z))
		var cold := 0.0
		if "season" in world and world.season == "winter":
			cold = 0.4
		exhaust.amount_ratio = clampf(0.12 + car.throttle_in * 0.6 + cold - spd * 0.02, 0.05, 1.0)
	if grains.is_empty():
		return
	heightfield.global_position = Vector3(snappedf(car.global_position.x, 4.0), car.global_position.y, snappedf(car.global_position.z, 4.0))
	var rear: Array = []
	for w in car.wheels:
		if not w["front"]:
			rear.append(w)
	for i in grains.size():
		var p: GPUParticles3D = grains[i]
		if i >= rear.size():
			p.amount_ratio = 0.0
			continue
		var w: Dictionary = rear[i]
		var cpos: Vector3 = w["contact"]
		var on_rd: bool = world.has_method("on_road") and world.on_road(cpos.x, cpos.z)
		var amt := 0.0
		if w["grounded"] and not on_rd:
			amt = clampf((spd - 2.5) / 16.0 + absf(float(w["lat_v"])) * 0.1 + car.throttle_in * 0.25 * float(spd < 6.0), 0.0, 1.0) * deform
		p.global_transform = Transform3D(xf.basis, cpos + Vector3(0, 0.12, 0))
		p.amount_ratio = clampf(amt * 1.4, 0.0, 1.0)


# ================================================================ 10 ضبابية الحركة
func _setup_blur() -> void:
	if not hq or not forward_plus or OS.get_cmdline_user_args().has("--noblur"):
		return
	blur = MotionBlur.new()
	var comp := Compositor.new()
	comp.compositor_effects = [blur]
	world.cam.compositor = comp


func _update_blur() -> void:
	if blur == null or world.car == null:
		return
	var kmh: float = world.car.linear_velocity.length() * 3.6
	var drone: bool = "mode" in world.cam and int(world.cam.mode) == 0
	var s := clampf((kmh - 35.0) / 110.0, 0.0, 1.0) * 0.55
	if drone:
		s *= 0.4
	if OS.get_cmdline_user_args().has("--blur-test"):
		s = 1.0
	blur.strength = s


# ================================================================ تحديث كل فريم
func _physics_process(_delta: float) -> void:
	if world == null:
		return
	_update_trail()


func _process(_delta: float) -> void:
	if world == null:
		return
	frame += 1
	if trail_dirty and (frame % 2 == 0 or not Game.is_mobile()):
		trail_tex.update(trail_img)
		trail_dirty = false
	_update_particles()
	_update_blur()
	if frame % 4 == 0:
		_update_atmosphere()


func _update_atmosphere() -> void:
	var env: Environment = world.env
	var day: float = world._day_factor()
	var e := sin(world._sun_angle())
	var warm := (1.0 - smoothstep(0.0, 0.45, absf(e))) * smoothstep(-0.25, 0.0, e)
	var wc: Dictionary = world.wcur
	# ACES: تعريض أعلى بالليل وأوطى بالظهر حتى تبقى الصورة متوازنة
	env.tonemap_exposure = lerpf(1.18, 0.98, day) + warm * 0.05
	if env.volumetric_fog_enabled:
		var fogw: float = wc.get("fog", 0.0)
		var sand: float = wc.get("sand", 0.0)
		var rain: float = wc.get("rain", 0.0)
		env.volumetric_fog_density = 0.0035 + warm * 0.006 + (1.0 - day) * 0.004 + fogw * 0.35 + sand * 0.012 + rain * 0.004
		var fc: Color = env.fog_light_color
		if sand > 0.01:
			var dc: Color = world.biome.get("dust", fc)
			fc = fc.lerp(dc, clampf(sand, 0.0, 1.0))
		env.volumetric_fog_albedo = fc.lerp(Color(1, 1, 1), 0.35)
	# الأرض المبللة تعكس (SSR) بس لما يكون مطر
	if hq and forward_plus:
		var wet: float = world.wet_acc
		var want := wet > 0.25
		if env.ssr_enabled != want:
			env.ssr_enabled = want
			env.ssr_max_steps = 48
			env.ssr_fade_in = 0.2
			env.ssr_fade_out = 2.0
