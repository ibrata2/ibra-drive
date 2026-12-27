class_name TouchControls
extends Control
## أزرار اللمس المتعدد (آيفون وأندرويد): كل إصبع يتتبع لحاله، فتكدر تدوس بنزين وتغيّر مسار وتضرب بوري بنفس الوقت
## إضاءة الزر تتبع حالة الأمر الحقيقية بالـ Input (يعني تضوي بس لما الأمر وصل للمحرك)

var buttons: Array = []        # {id, action, rect (نسبي), label, hold, shape}
var touches := {}              # index -> button id
var scale_k := 1.0
var alpha := 0.55
var show_interact := false
var cab_mode := false
var look_touch := -1
var look_last := Vector2.ZERO
var on_look: Callable


func _ready() -> void:
	layout_direction = Control.LAYOUT_DIRECTION_LTR
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	scale_k = TGame.setting("touch_scale", 1.0)
	alpha = TGame.setting("touch_alpha", 0.55)
	_layout()


func _layout() -> void:
	buttons.clear()
	var k := scale_k
	# يسار تحت: سهمين كبار
	_add("left", "left", Vector2(0.03, 0.66), Vector2(0.12, 0.28) * k, "◀", true)
	_add("right", "right", Vector2(0.17, 0.66), Vector2(0.12, 0.28) * k, "▶", true)
	# يمين تحت: بنزين، فرامل، تعزيز
	_add("gas", "gas", Vector2(0.86, 0.52), Vector2(0.11, 0.42) * k, "بنزين", true)
	_add("brake", "brake", Vector2(0.73, 0.66), Vector2(0.11, 0.28) * k, "فرامل", true)
	_add("boost", "boost", Vector2(0.73, 0.5), Vector2(0.11, 0.13) * k, "تعزيز", true)
	# فوق: الكاميرا، الاستدارة، البوري، الأضواء، الزينة، الخريطة، الإيقاف
	var top := [["camera", "camera", "كاميرا"], ["cab", "cab", "كابينة"], ["steer_mode", "steer_mode", "استدارة"], ["horn", "horn", "بوري"], ["horn_song", "horn_song", "أغنية"],
		["lights", "lights", "أضواء"], ["deco", "deco", "زينة"], ["map", "map", "خريطة"], ["pause", "pause", "إيقاف"]]
	for i in top.size():
		_add(top[i][0], top[i][1], Vector2(0.40 + i * 0.066, 0.19), Vector2(0.058, 0.085), top[i][2], top[i][0] == "horn")
	_add("interact", "interact", Vector2(0.42, 0.66), Vector2(0.16, 0.12) * k, "نزول / تفاعل", false)


func _add(id: String, action: String, pos: Vector2, sz: Vector2, label: String, hold: bool) -> void:
	buttons.append({"id": id, "action": TGame.act(action), "pos": pos, "size": sz, "label": label, "hold": hold})


func _rect(b: Dictionary) -> Rect2:
	return Rect2(b.pos * size, b.size * size)


func _hit(p: Vector2) -> Dictionary:
	for b in buttons:
		if b.id == "interact" and not show_interact:
			continue
		if _rect(b).grow(10).has_point(p):
			return b
	return {}


func _input(e: InputEvent) -> void:
	if not visible:
		return
	if e is InputEventScreenTouch:
		var t := e as InputEventScreenTouch
		if t.pressed:
			var b := _hit(t.position)
			if not b.is_empty():
				touches[t.index] = b.id
				Input.action_press(b.action)
				get_viewport().set_input_as_handled()
			elif cab_mode:
				look_touch = t.index
				look_last = t.position
		else:
			if touches.has(t.index):
				var id: String = touches[t.index]
				touches.erase(t.index)
				# نطلق الأمر بس إذا ما اكو إصبع ثاني ماسك نفس الزر
				var still := false
				for k in touches:
					if touches[k] == id:
						still = true
				if not still:
					for b in buttons:
						if b.id == id:
							Input.action_release(b.action)
			if t.index == look_touch:
				look_touch = -1
	elif e is InputEventScreenDrag:
		var d := e as InputEventScreenDrag
		if d.index == look_touch and on_look.is_valid():
			on_look.call(d.position - look_last)
			look_last = d.position
		elif touches.has(d.index):
			# الإصبع زحف لزر ثاني (مثلاً من يسار ليمين)
			var b := _hit(d.position)
			var cur: String = touches[d.index]
			if not b.is_empty() and b.id != cur and b.hold:
				for ob in buttons:
					if ob.id == cur:
						Input.action_release(ob.action)
				touches[d.index] = b.id
				Input.action_press(b.action)


func _process(_dt: float) -> void:
	queue_redraw()


func _draw() -> void:
	for b in buttons:
		if b.id == "interact" and not show_interact:
			continue
		var r := _rect(b)
		var on := Input.is_action_pressed(b.action)
		var base := Color(0.08, 0.1, 0.13, alpha)
		var edge := Color(1, 1, 1, alpha * 0.8)
		if b.id == "gas":
			base = Color(0.05, 0.35, 0.15, alpha)
		elif b.id == "brake":
			base = Color(0.4, 0.06, 0.05, alpha)
		elif b.id == "interact":
			base = Color(0.55, 0.36, 0.05, 0.85)
		if on:
			base = base.lightened(0.45)
			base.a = minf(alpha + 0.35, 0.95)
			edge = Color(1, 0.85, 0.3, 1)
		var sb := StyleBoxFlat.new()
		sb.bg_color = base
		sb.border_color = edge
		sb.set_border_width_all(3 if on else 2)
		sb.set_corner_radius_all(int(minf(r.size.x, r.size.y) * 0.25))
		draw_style_box(sb, r)
		var fs := int(clampf(minf(r.size.x * 0.26, r.size.y * 0.32), 12.0, 40.0))
		draw_string(TGame.font, Vector2(r.position.x, r.position.y + r.size.y * 0.5 + fs * 0.35), b.label, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs, Color(1, 1, 1, minf(alpha + 0.3, 1.0)))
