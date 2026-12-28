class_name CamRig
extends RefCounted
## الكاميرات: خلفية قريبة/متوسطة/بعيدة، مرتفعة، داخل الكابينة، مقدمة التريلة، جانبية، سينمائية، مراقبة المنافس
## التبديل ناعم (أقل من نص ثانية) واسم الكاميرا يطلع لثانية

const NAMES := ["خلفية قريبة", "خلفية متوسطة", "خلفية بعيدة", "مرتفعة خلف التريلة", "داخل الكابينة",
	"مقدمة التريلة", "جانبية", "سينمائية", "مراقبة المنافس"]
const CAB := 4

var cam: Camera3D
var mode := 1
var prev_mode := 1
var blend := 1.0
var from_xf := Transform3D.IDENTITY
var cur_xf := Transform3D.IDENTITY
var smooth_yaw := 0.0
var look_yaw := 0.0
var look_pitch := 0.0
var look_back := false
var cine_pos := Vector3.ZERO
var cine_t := 0.0
var fov_base := 62.0
var shake := 0.0
var toast_t := 0.0
var first := true


func _init(c: Camera3D) -> void:
	cam = c
	mode = int(TGame.setting("camera", 1))


func set_mode(m: int) -> void:
	if m == mode:
		return
	prev_mode = mode
	from_xf = cur_xf
	mode = m
	blend = 0.0
	toast_t = 1.4
	look_yaw = 0.0
	look_pitch = 0.0
	TGame.data.settings.camera = m


func next() -> void:
	set_mode((mode + 1) % NAMES.size())


func toggle_cab() -> void:
	set_mode(prev_mode if mode == CAB else CAB)
	if mode == CAB:
		pass


func head_look(rel: Vector2) -> void:
	var sens: float = TGame.setting("look_sens", 1.0)
	look_yaw = clampf(look_yaw - rel.x * 0.005 * sens, -2.2, 2.2)
	look_pitch = clampf(look_pitch - rel.y * 0.004 * sens, -0.6, 0.5)


func update(dt: float, tv: TruckVisual, rival_tv: TruckVisual = null) -> void:
	var sim := tv.sim
	var txf := tv.tractor_xf
	var yaw := txf.basis.get_euler().y
	smooth_yaw = lerp_angle(smooth_yaw, yaw, clampf(dt * 3.0, 0.0, 1.0)) if not first else yaw
	var target := Transform3D.IDENTITY
	var fwd := Road.fwd_of(smooth_yaw)
	var center := txf.origin + Vector3(0, 2.0, 0) + Road.fwd_of(yaw) * 2.0
	var speed_fx: float = clampf(sim.kmh() / 120.0, 0.0, 1.0) if TGame.setting("fov_fx", true) else 0.0
	var fov := fov_base + speed_fx * 10.0
	toast_t = maxf(toast_t - dt, 0.0)
	match mode:
		0, 1, 2, 3:
			var back: float = [13.0, 19.5, 28.0, 17.0][mode]
			var up: float = [4.2, 7.2, 10.5, 17.0][mode]
			if look_back:
				fwd = -fwd
			var pos := center - fwd * (back + speed_fx * 2.0) + Vector3(0, up, 0)
			var gy := sim.road.center(sim.s - back).y + 2.0
			pos.y = maxf(pos.y, gy)
			# تحت مظلة البانزين أو السيطرة: الكاميرا تنزل تحت السقف حتى ما يغطي الشاشة
			for rf in Facilities.roofs:
				var lp: Vector3 = (pos - (rf[0] as Vector3)).rotated(Vector3.UP, -float(rf[3]))
				var hs: Vector2 = rf[1]
				if absf(lp.x) < hs.x + 3.0 and absf(lp.z) < hs.y + 10.0 and pos.y > float(rf[2]) - 0.8:
					pos.y = float(rf[2]) - 0.8
					break
			var aim := center + fwd * (14.0 + speed_fx * 10.0) + Vector3(0, -1.0 if mode < 3 else -3.0, 0)
			target = Transform3D(Basis.looking_at(aim - pos, Vector3.UP), pos)
		CAB:
			# عيون السايق داخل الكابينة (يسار)
			var eye := txf * Vector3(-0.55, 2.72, -4.55)
			var by := yaw + look_yaw + (PI if look_back else 0.0)
			var b := Basis(Vector3.UP, by) * Basis(Vector3.RIGHT, look_pitch - 0.08)
			var body_roll: float = tv.roll
			b = b * Basis(Vector3.FORWARD, -body_roll * 0.6)
			target = Transform3D(b, eye + Vector3(0, (tractor_bob(tv)), 0))
			fov = 70.0 + speed_fx * 6.0
		5:
			var eye2 := txf * Vector3(0, 1.4, -6.1)
			target = Transform3D(Basis(Vector3.UP, yaw), eye2)
			fov = 72.0
		6:
			var side := Road.right_of(yaw)
			var pos2 := txf.origin + side * 9.0 + Vector3(0, 2.6, 0) + Road.fwd_of(yaw) * -4.0
			target = Transform3D(Basis.looking_at((txf.origin + Road.fwd_of(yaw) * -3.0 + Vector3(0, 1.6, 0)) - pos2, Vector3.UP), pos2)
		7:
			# كاميرات على جانب الطريق تتبدل
			cine_t -= dt
			if cine_t <= 0.0 or cine_pos.distance_to(txf.origin) > 160.0:
				cine_t = 6.0
				var ahead := sim.s + 70.0 + sim.v * 2.0
				cine_pos = sim.road.point(ahead, Road.edge_right() + 6.0 + randf() * 6.0) + Vector3(0, 1.6 + randf() * 3.0, 0)
			target = Transform3D(Basis.looking_at(txf.origin + Vector3(0, 2.0, 0) - cine_pos, Vector3.UP), cine_pos)
			fov = clampf(30.0 + cine_pos.distance_to(txf.origin) * 0.35, 28.0, 70.0)
		8:
			# خلف التريلة وتشوف المنافس
			var pos3 := center - fwd * 20.0 + Vector3(0, 6.5, 0)
			var aim3 := center + fwd * 18.0
			if rival_tv:
				aim3 = rival_tv.tractor_xf.origin + Vector3(0, 2.5, 0)
			target = Transform3D(Basis.looking_at(aim3 - pos3, Vector3.UP), pos3)
	if first:
		first = false
		from_xf = target
		cur_xf = target
		blend = 1.0
	if mode != CAB and mode != 5 and mode != 7:
		# ملاحقة ناعمة
		var k := clampf(dt * 6.0, 0.0, 1.0)
		target.origin = cur_xf.origin.lerp(target.origin, k) if blend >= 1.0 else target.origin
	blend = minf(blend + dt / 0.4, 1.0)
	var bk := smoothstep(0.0, 1.0, blend)
	cur_xf = from_xf.interpolate_with(target, bk) if bk < 1.0 else target
	if bk < 1.0:
		from_xf = from_xf.interpolate_with(target, clampf(dt * 2.0, 0.0, 1.0))
	var xf := cur_xf
	# اهتزاز خفيف قابل للإلغاء
	shake = maxf(shake - dt * 1.5, 0.0)
	if TGame.setting("shake", true):
		var s := shake * 0.25 + speed_fx * 0.012 + sim.offroad * 0.03
		xf.origin += Vector3(randf_range(-s, s), randf_range(-s, s), randf_range(-s, s))
	cam.global_transform = xf
	cam.fov = lerpf(cam.fov, fov, clampf(dt * 3.0, 0.0, 1.0))
	cam.near = 0.08 if mode == CAB else 0.25


func tractor_bob(tv: TruckVisual) -> float:
	return (tv.tractor.body as Node3D).position.y
