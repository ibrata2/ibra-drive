class_name HumanoidRig
extends Node3D
## متحكم الشخصيات المتحركة (مجسم GLB/FBX بعظام وحركات).
## منقول لـ Godot من فكرة HumanoidRigController.js بمستودع nexu-io/opengame
## (templates/game-kits/vendor) — رخصة Apache-2.0، النص الكامل بـ third_party/LICENSE-opengame-Apache-2.0.txt
##
## الاستخدام:
##   var rig := HumanoidRig.create(load("res://characters/C06_rig.glb"), 1.78)
##   add_child(rig)
##   rig.retarget_clips_from(load("res://characters/anims_walk.glb"))   # اختياري: حركات من ملف ثاني بنفس العظام
##   rig.attach_to_bone("RightHand", rifle_node)                        # سلاح/غرض بيد الشخصية
##   كل فريم: rig.sync_transform(pos, yaw, dt, speed01)   (يختار وقوف/مشي/ركض تلقائياً وبانتقال ناعم)
##   rig.play_once("wave") / rig.play_once("hurt")         (حركة وحدة وبعدين يرجع للحركة المستمرة)

const CANONICAL := [
	["Hips", "^(hips?|pelvis|root_?hips?)$"],
	["Spine", "^(spine|spine0|abdomen|torso)$"],
	["Spine1", "^(spine1|spine_?01|lowerchest|midspine)$"],
	["Spine2", "^(spine2|spine_?02|chest|upperchest)$"],
	["Neck", "^(neck|neck0?1?)$"],
	["Head", "^(head)$"],
	["LeftShoulder", "^(left_?shoulder|shoulder_?l|clavicle_?l|l_?clavicle|l_?shoulder)$"],
	["LeftArm", "^(left_?(upper_?)?arm|upper_?arm_?l|arm_?l|l_?upper_?arm|l_?arm)$"],
	["LeftForeArm", "^(left_?(fore_?|lower_?)arm|fore_?arm_?l|lower_?arm_?l|l_?fore_?arm)$"],
	["LeftHand", "^(left_?hand|hand_?l|wrist_?l|l_?hand)$"],
	["RightShoulder", "^(right_?shoulder|shoulder_?r|clavicle_?r|r_?clavicle|r_?shoulder)$"],
	["RightArm", "^(right_?(upper_?)?arm|upper_?arm_?r|arm_?r|r_?upper_?arm|r_?arm)$"],
	["RightForeArm", "^(right_?(fore_?|lower_?)arm|fore_?arm_?r|lower_?arm_?r|r_?fore_?arm)$"],
	["RightHand", "^(right_?hand|hand_?r|wrist_?r|r_?hand)$"],
	["LeftUpLeg", "^(left_?up(per)?_?leg|left_?thigh|up(per)?_?leg_?l|thigh_?l|l_?thigh|l_?up(per)?_?leg)$"],
	["LeftLeg", "^(left_?(lower_?)?leg|left_?shin|left_?calf|lower_?leg_?l|leg_?l|shin_?l|calf_?l|l_?shin|l_?leg)$"],
	["LeftFoot", "^(left_?foot|foot_?l|ankle_?l|l_?foot)$"],
	["RightUpLeg", "^(right_?up(per)?_?leg|right_?thigh|up(per)?_?leg_?r|thigh_?r|r_?thigh|r_?up(per)?_?leg)$"],
	["RightLeg", "^(right_?(lower_?)?leg|right_?shin|right_?calf|lower_?leg_?r|leg_?r|shin_?r|calf_?r|r_?shin|r_?leg)$"],
	["RightFoot", "^(right_?foot|foot_?r|ankle_?r|r_?foot)$"],
]

## أسماء بديلة لكل حركة (Mixamo / KayKit / غيرها) — أول اسم يطابق يُستخدم
const CLIP_ALIASES := {
	"idle": ["idle", "breathing", "stand"],
	"walk": ["walk", "walking"],
	"run": ["run", "running", "jog"],
	"wave": ["wave", "waving", "salute", "cheer", "greet", "point"],
	"hurt": ["hurt", "hit", "flinch", "react", "dodge"],
	"attack": ["slash", "attack", "chop", "punch", "melee"],
}

static var _re_cache := {}

var model: Node3D
var skeleton: Skeleton3D
var player: AnimationPlayer
var bones := {}              # الاسم الموحّد ← رقم العظم
var height := 1.78
var active_clip := ""
var loop_clip := ""
var _pending_return := ""
var _return_fade := 0.2
var _once := false
var _walk01 := 0.0
var _yaw := 0.0
var _gait := "idle"
var _first_sync := true
## سرعة المشي/الركض الطبيعية بالمتر/ثانية (حتى سرعة الحركة تطابق الخطوات وما تزحلق)
var walk_speed := 1.4
var run_speed := 3.6
var max_speed := 4.0


## يرجع null إذا الملف ما بيه عظام أو حركات (وقتها نستخدم المجسم الثابت)
static func create(scene: PackedScene, h := 1.78) -> HumanoidRig:
	if scene == null:
		return null
	var inst: Node = scene.instantiate()
	var sk := _find(inst, "Skeleton3D") as Skeleton3D
	var ap := _find(inst, "AnimationPlayer") as AnimationPlayer
	if sk == null or ap == null or ap.get_animation_list().is_empty():
		inst.free()
		return null
	var rig := HumanoidRig.new()
	rig.name = "HumanoidRig"
	rig.height = h
	rig.model = inst as Node3D
	rig.skeleton = sk
	rig.player = ap
	rig._setup()
	return rig


static func _find(n: Node, cls: String) -> Node:
	if n.is_class(cls):
		return n
	for c in n.get_children():
		var r := _find(c, cls)
		if r != null:
			return r
	return null


static func canonical_bone(raw: String) -> String:
	var s := raw
	var i := s.to_lower().find("mixamorig")
	if i >= 0:
		s = s.substr(i + 9).lstrip(":_")
	for sep in [":", "|", "/"]:
		if s.contains(sep):
			s = s.get_slice(sep, s.get_slice_count(sep) - 1)
	s = s.replace(".", "_")
	if s.length() > 4 and s.substr(s.length() - 4, 1) == "_" and s.right(3).is_valid_int():
		s = s.left(s.length() - 4)
	for pair in CANONICAL:
		var re: RegEx = _re_cache.get(pair[1])
		if re == null:
			re = RegEx.create_from_string("(?i)" + String(pair[1]))
			_re_cache[pair[1]] = re
		if re.search(s) != null:
			return pair[0]
	return ""


func _setup() -> void:
	var mount := Node3D.new()
	mount.name = "Mount"
	add_child(mount)
	mount.add_child(model)
	for b in skeleton.get_bone_count():
		var c := canonical_bone(skeleton.get_bone_name(b))
		if c != "" and not bones.has(c):
			bones[c] = b
	# الوجه للأمام (-Z بـ Godot): نحسب اتجاه الكتفين ونلف المجسم
	if bones.has("LeftArm") and bones.has("RightArm"):
		var skx := _rel_xf(model, skeleton)
		var lp := skx * skeleton.get_bone_global_rest(bones["LeftArm"]).origin
		var rp := skx * skeleton.get_bone_global_rest(bones["RightArm"]).origin
		var across := lp - rp
		across.y = 0.0
		if across.length() > 0.0001:
			var fwd := across.cross(Vector3.UP)  # اتجاه الوجه
			model.rotation.y -= atan2(fwd.x, fwd.z)
			model.rotation.y += PI
	# الطول والأرضية
	var bb := _bounds(model, Transform3D(Basis(Vector3.UP, model.rotation.y), Vector3.ZERO))
	var sc := height / maxf(bb.size.y, 0.001)
	mount.scale = Vector3.ONE * sc
	var c := bb.get_center()
	mount.position = Vector3(-c.x * sc, -bb.position.y * sc, -c.z * sc)
	# الحركات المستمرة تتكرر، والحركات الوحدة تخلص وترجع
	for lib_name in player.get_animation_library_list():
		var lib := player.get_animation_library(lib_name)
		for an in lib.get_animation_list():
			var anim := lib.get_animation(an)
			var key := _kind_of(String(an))
			anim.loop_mode = Animation.LOOP_LINEAR if key in ["idle", "walk", "run", ""] else Animation.LOOP_NONE
	player.animation_finished.connect(_on_finished)
	play_clip("idle", 0.0)


## تحويل العقدة بالنسبة لجذر المجسم (يشتغل حتى قبل ما تنضاف للمشهد)
static func _rel_xf(root: Node, n: Node) -> Transform3D:
	var t := Transform3D.IDENTITY
	var cur := n
	while cur != null and cur != root:
		if cur is Node3D:
			t = (cur as Node3D).transform * t
		cur = cur.get_parent()
	return t


static func _bounds(n: Node, xf: Transform3D) -> AABB:
	var acc: Variant = null
	var stack := [[n, xf]]
	while not stack.is_empty():
		var it: Array = stack.pop_back()
		var node: Node = it[0]
		var t: Transform3D = it[1]
		if node is Node3D:
			t = t * (node as Node3D).transform
		if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
			var b: AABB = t * (node as MeshInstance3D).mesh.get_aabb()
			acc = b if acc == null else (acc as AABB).merge(b)
		for ch in node.get_children():
			stack.append([ch, t])
	return acc if acc != null else AABB(Vector3(-0.3, 0, -0.3), Vector3(0.6, 1.8, 0.6))


func _kind_of(anim_name: String) -> String:
	var low := anim_name.to_lower()
	for k in CLIP_ALIASES:
		for w in CLIP_ALIASES[k]:
			if low.contains(w):
				return k
	return ""


## يلكَى اسم الحركة الحقيقي من اسم عام (idle/walk/run/wave/hurt/attack) أو الاسم نفسه
func resolve_clip(query: String) -> String:
	if player.has_animation(query):
		return query
	var low := query.to_lower()
	var list := player.get_animation_list()
	for an in list:
		if String(an).to_lower() == low:
			return an
	var words: Array = CLIP_ALIASES.get(low, [low])
	for w in words:
		for an in list:
			if String(an).to_lower().contains(w):
				return an
	return ""


func has_clip(query: String) -> bool:
	return resolve_clip(query) != ""


## يشغل حركة مستمرة بانتقال ناعم (fade بالثواني) — ما يرجع للوضع الأصلي فجأة أبداً
func play_clip(query: String, fade := 0.2, time_scale := 1.0) -> bool:
	var r := resolve_clip(query)
	if r == "":
		return false
	_once = false
	_pending_return = ""
	loop_clip = r
	if active_clip != r:
		player.play(r, fade, time_scale)
		active_clip = r
	else:
		player.speed_scale = time_scale
	return true


## حركة وحدة (تلويح، إصابة، ضربة) وبعدها يرجع للحركة المستمرة السابقة بانتقال ناعم
func play_once(query: String, fade := 0.15, hold_end := false, return_fade := 0.25) -> bool:
	var r := resolve_clip(query)
	if r == "":
		return false
	player.play(r, fade, 1.0)
	player.seek(0.0, true)
	active_clip = r
	_once = true
	_pending_return = "" if hold_end else (loop_clip if loop_clip != "" else resolve_clip("idle"))
	_return_fade = return_fade
	return true


func is_busy() -> bool:
	return _once


func _on_finished(anim_name: StringName) -> void:
	if String(anim_name) != active_clip or not _once:
		return
	_once = false
	if _pending_return != "":
		var back := _pending_return
		_pending_return = ""
		player.play(back, _return_fade)
		active_clip = back


## يحرك الشخصية بنعومة (تخميد أُسّي للمكان والاتجاه) ويختار وقوف/مشي/ركض حسب السرعة (0..1)
func sync_transform(pos: Vector3, yaw: float, dt: float, speed01: float) -> void:
	dt = minf(dt, 1.0 / 30.0)
	if _first_sync:
		global_position = pos
		_yaw = yaw
		_first_sync = false
	else:
		global_position = global_position.lerp(pos, 1.0 - exp(-14.0 * dt))
		_yaw += angle_difference(_yaw, yaw) * (1.0 - exp(-10.0 * dt))
	rotation.y = _yaw
	# مشي مستمر بدون رجفة: تخميد + حدود دخول/طلوع مختلفة (hysteresis)
	_walk01 += (clampf(speed01, 0.0, 1.0) - _walk01) * (1.0 - exp(-8.0 * dt))
	var g := _gait
	if _gait == "idle" and _walk01 > 0.12:
		g = "walk"
	elif _gait == "walk":
		if _walk01 < 0.06:
			g = "idle"
		elif _walk01 > 0.62 and has_clip("run"):
			g = "run"
	elif _gait == "run" and _walk01 < 0.5:
		g = "walk"
	if _once:
		_gait = g
		return
	var speed := _walk01 * max_speed
	match g:
		"idle":
			play_clip("idle", 0.25)
		"walk":
			if not play_clip("walk", 0.2, clampf(speed / walk_speed, 0.6, 1.6)):
				play_clip("idle", 0.25)
		"run":
			play_clip("run", 0.2, clampf(speed / run_speed, 0.7, 1.4))
	_gait = g


## يثبت شي (سلاح، علم، صينية...) على عظم اليد أو أي عظم حقيقي ويتحرك وياه
func attach_to_bone(bone: String, node: Node3D, offset := Transform3D.IDENTITY) -> bool:
	var idx: int = bones.get(bone, skeleton.find_bone(bone))
	if idx < 0:
		return false
	var ba := BoneAttachment3D.new()
	ba.bone_idx = idx
	skeleton.add_child(ba)
	ba.add_child(node)
	# العظم بقياس المجسم الأصلي: نعوّض حتى الغرض يبقى بحجمه الحقيقي
	var s := (get_child(0) as Node3D).scale.x
	node.transform = offset
	node.scale = node.scale / maxf(s, 0.0001)
	return true


## ينقل الحركات من ملف ثاني (نفس عائلة العظام مثل Mixamo) لهذي الشخصية
func retarget_clips_from(scene: PackedScene, names: Array = []) -> Array:
	var added := []
	if scene == null:
		return added
	var inst: Node = scene.instantiate()
	var src_ap := _find(inst, "AnimationPlayer") as AnimationPlayer
	var src_sk := _find(inst, "Skeleton3D") as Skeleton3D
	if src_ap == null or src_sk == null:
		inst.free()
		return added
	var lib: AnimationLibrary
	if player.has_animation_library("retarget"):
		lib = player.get_animation_library("retarget")
	else:
		lib = AnimationLibrary.new()
		player.add_animation_library("retarget", lib)
	var sk_path := player.get_node(player.root_node).get_path_to(skeleton)
	for an in src_ap.get_animation_list():
		if not names.is_empty() and not names.has(String(an)):
			continue
		var src := src_ap.get_animation(an)
		var anim := Animation.new()
		anim.length = src.length
		var key := _kind_of(String(an))
		anim.loop_mode = Animation.LOOP_LINEAR if key in ["idle", "walk", "run", ""] else Animation.LOOP_NONE
		for t in src.get_track_count():
			var tp := String(src.track_get_path(t))
			var bone_raw := tp.get_slice(":", 1) if tp.contains(":") else ""
			if bone_raw == "":
				continue
			var c := canonical_bone(bone_raw)
			var dst_idx: int = bones.get(c, skeleton.find_bone(bone_raw)) if c != "" else skeleton.find_bone(bone_raw)
			if dst_idx < 0:
				continue
			var ty := src.track_get_type(t)
			# نخلي حركة الورك بالمكان (ما نسحب الشخصية من موضعها) ونستخدم الدوران لباقي العظام
			if ty == Animation.TYPE_POSITION_3D and c != "Hips":
				continue
			var nt := anim.add_track(ty)
			anim.track_set_path(nt, NodePath(String(sk_path) + ":" + skeleton.get_bone_name(dst_idx)))
			anim.track_set_interpolation_type(nt, src.track_get_interpolation_type(t))
			for kk in src.track_get_key_count(t):
				anim.track_insert_key(nt, src.track_get_key_time(t, kk), src.track_get_key_value(t, kk), src.track_get_key_transition(t, kk))
		var nm := String(an).get_file()
		lib.add_animation(nm, anim)
		added.append("retarget/" + nm)
	inst.free()
	return added


# ================================================================ تحميل شخصيات اللعبة
## ملف الشخصية المتحركة: models/<الرمز>_rig.glb (أو .fbx). الحركات المشتركة (اختياري):
## models/anims/idle|walk|run|wave|hurt|attack .glb/.fbx — تنضاف لأي شخصية ناقصتها (نفس عظام Mixamo)
const ANIM_FILES := ["idle", "walk", "run", "wave", "hurt", "attack"]
static var _scene_cache := {}


static func _try_load(base: String) -> PackedScene:
	if _scene_cache.has(base):
		return _scene_cache[base]
	var ps: PackedScene = null
	for ext in ["glb", "gltf", "fbx"]:
		var p := "%s.%s" % [base, ext]
		if ResourceLoader.exists(p):
			ps = load(p)
			break
	_scene_cache[base] = ps
	return ps


static func has_character(code: String) -> bool:
	return _try_load("res://models/%s_rig" % code) != null


static func load_character(code: String, h := 1.78) -> HumanoidRig:
	var rig := create(_try_load("res://models/%s_rig" % code), h)
	if rig == null:
		return null
	for a in ANIM_FILES:
		if not rig.has_clip(a):
			var ps := _try_load("res://models/anims/%s" % a)
			if ps != null:
				for nm in rig.retarget_clips_from(ps):
					# نسمي الحركة باسمها العام حتى resolve_clip يلكاها
					var lib := rig.player.get_animation_library("retarget")
					var short := String(nm).get_slice("/", 1)
					if short != a and not lib.has_animation(a):
						lib.add_animation(a, lib.get_animation(short))
	return rig
