class_name Hud
extends Control
## واجهة القيادة بأسلوب عدادات الشاحنات (نيون + لمسات معدنية):
## سرعة، دورات، غيار، وقود، صحة التريلة، سلامة الحمولة، المسافة، الوقت، المنافس، شريط الطريق

var sim: TruckSim
var rival: TruckSim
var road: Road
var trip_len := 1.0
var dest_s := 0.0
var time_left := -1.0
var fatigue := 0.0
var money := 0
var prompt := ""
var prompt_t := 0.0
var toast := ""
var toast_t := 0.0
var warn := ""
var warn_t := 0.0
var steer_name := ""
var cam_name := ""
var features: Array = []      # [{s, kind}]
var big_msg := ""
var big_t := 0.0
var countdown := -1.0
var panel: PanelContainer
var panel_box: VBoxContainer
var vignette := 0.0
var map_open := false

const NEON := Color(0.25, 0.85, 1.0)
const AMBER := Color(1.0, 0.68, 0.2)
const RED := Color(1.0, 0.25, 0.2)
const GREEN := Color(0.35, 0.95, 0.5)


func _ready() -> void:
	# الرسم اليدوي بإحداثيات ثابتة (النصوص العربية تنكتب صح من محرك النصوص)
	layout_direction = Control.LAYOUT_DIRECTION_LTR
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.05, 0.07, 0.92)
	sb.border_color = Color(1.0, 0.72, 0.25)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(14)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 14
	sb.content_margin_bottom = 14
	panel.add_theme_stylebox_override("panel", sb)
	panel.visible = false
	add_child(panel)
	panel_box = VBoxContainer.new()
	panel_box.add_theme_constant_override("separation", 8)
	panel.add_child(panel_box)


## لوحة بأزرار (المحطة، الاستراحة، السيطرة، نهاية الرحلة)
func show_panel(title: String, body: String, buttons: Array) -> void:
	if TGame.arg("film") != "" and not buttons.is_empty():
		# وضع التصوير: يختار أول زر وحده بعد ثانيتين ونص
		var cb: Callable = buttons[0][1]
		get_tree().create_timer(2.5).timeout.connect(func(): if panel.visible: cb.call())
	for c in panel_box.get_children():
		c.queue_free()
	var t := Label.new()
	t.text = title
	t.add_theme_font_size_override("font_size", 28)
	t.add_theme_color_override("font_color", AMBER)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel_box.add_child(t)
	if body != "":
		var b := Label.new()
		b.text = body
		b.add_theme_font_size_override("font_size", 20)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.custom_minimum_size = Vector2(440, 0)
		b.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		panel_box.add_child(b)
	for bt in buttons:
		var btn := Button.new()
		btn.text = bt[0]
		btn.add_theme_font_size_override("font_size", 22)
		btn.custom_minimum_size = Vector2(0, 54)
		btn.focus_mode = Control.FOCUS_ALL
		var col: Color = bt[2] if bt.size() > 2 else Color(0.14, 0.3, 0.45)
		for st in ["normal", "hover", "pressed", "focus"]:
			var s := StyleBoxFlat.new()
			s.bg_color = col.lightened(0.15) if st == "hover" or st == "focus" else (col.darkened(0.2) if st == "pressed" else col)
			s.set_corner_radius_all(10)
			btn.add_theme_stylebox_override(st, s)
		btn.pressed.connect(bt[1])
		panel_box.add_child(btn)
	panel.visible = true
	panel.reset_size()
	await get_tree().process_frame
	panel.position = (size - panel.size) * 0.5
	if panel_box.get_child_count() > 0:
		for c in panel_box.get_children():
			if c is Button:
				(c as Button).grab_focus()
				break


func hide_panel() -> void:
	panel.visible = false


func say(t: String, secs := 2.5) -> void:
	toast = t
	toast_t = secs


func big(t: String, secs := 2.2) -> void:
	big_msg = t
	big_t = secs


func warning(t: String, secs := 1.5) -> void:
	warn = t
	warn_t = secs


func _process(dt: float) -> void:
	toast_t = maxf(toast_t - dt, 0.0)
	warn_t = maxf(warn_t - dt, 0.0)
	big_t = maxf(big_t - dt, 0.0)
	prompt_t = maxf(prompt_t - dt, 0.0)
	if panel.visible:
		panel.position = (size - panel.size) * 0.5
	queue_redraw()


func _txt(t: String, pos: Vector2, sz: int, col: Color, align := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0, f: Font = null) -> void:
	var font: Font = f if f else TGame.font
	draw_string(font, pos, t, align, w, sz, col)


func _draw() -> void:
	if sim == null:
		return
	var sc := clampf(size.y / 720.0, 0.75, 1.6)
	var mob := TGame.is_mobile()
	# ---------------- العداد (يسار فوق)
	var c := Vector2(120, 118) * sc
	var r := 86.0 * sc
	draw_circle(c, r + 8 * sc, Color(0.03, 0.04, 0.06, 0.78))
	draw_arc(c, r + 6 * sc, 0, TAU, 64, Color(0.55, 0.58, 0.62, 0.9), 3.0 * sc)
	var a0 := PI * 0.75
	var a1 := PI * 2.25
	draw_arc(c, r - 6 * sc, a0, a1, 48, Color(0.15, 0.2, 0.25), 9.0 * sc)
	var rf := clampf((sim.rpm - 600.0) / 1900.0, 0.0, 1.0)
	var rc := NEON if sim.rpm < 1900.0 else RED
	draw_arc(c, r - 6 * sc, a0, lerpf(a0, a1, rf), 48, rc, 9.0 * sc)
	_txt(str(int(sim.kmh())), c + Vector2(-60, 14) * sc, int(46 * sc), Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 120 * sc, TGame.font_black)
	_txt("كم/س", c + Vector2(-60, 40) * sc, int(15 * sc), Color(0.7, 0.75, 0.8), HORIZONTAL_ALIGNMENT_CENTER, 120 * sc)
	_txt("غيار " + str(sim.gear) + ("  تعزيز" if sim.in_boost and sim.boost > 0.02 else ""), c + Vector2(-60, -30) * sc, int(16 * sc), AMBER, HORIZONTAL_ALIGNMENT_CENTER, 120 * sc)
	# ---------------- الأشرطة
	# تحت العداد بلوحة غامقة، حتى ما تنطبق على شريط الوجهة وتنقرا فوق الرمل
	var bx := 26.0 * sc
	var by := 232.0 * sc
	var bars := [["وقود", sim.fuel, AMBER], ["التريلة", sim.health, GREEN], ["الحمولة", sim.cargo_hp, NEON], ["تعزيز", sim.boost, Color(0.8, 0.5, 1.0)], ["تعب", fatigue, RED]]
	draw_rect(Rect2(bx - 12 * sc, by - 14 * sc, 280 * sc, 5 * 26 * sc + 44 * sc), Color(0.03, 0.04, 0.06, 0.62))
	for i in bars.size():
		var b: Array = bars[i]
		var y := by + i * 26.0 * sc
		draw_rect(Rect2(bx, y, 150 * sc, 12 * sc), Color(0.03, 0.04, 0.06, 0.8))
		var v: float = clampf(b[1], 0.0, 1.0)
		var col: Color = b[2]
		if (i < 3 and v < 0.25) or (i == 4 and v > 0.75):
			col = RED if fmod(Time.get_ticks_msec() / 400.0, 1.0) < 0.5 else col.darkened(0.3)
		draw_rect(Rect2(bx, y, 150 * sc * v, 12 * sc), col)
		_txt(b[0] + "  " + str(int(v * 100)) + "%", Vector2(bx + 156 * sc, y + 12 * sc), int(15 * sc), Color(0.85, 0.88, 0.92))
	_txt(TGame.money_str(money), Vector2(bx, by + 5 * 26 * sc + 14 * sc), int(17 * sc), Color(1, 0.86, 0.4))
	# ---------------- فوق بالنص: المسافة، الوقت، المنافس
	var mid := size.x * 0.5
	var remain := maxf(dest_s - sim.s, 0.0)
	var top := "الوجهة: " + (str(snappedf(remain / 1000.0, 0.1)) + " كم" if remain > 1000.0 else str(int(remain)) + " م")
	if time_left >= 0.0:
		var m := int(time_left) / 60
		var s := int(time_left) % 60
		top += "    الوقت: %d:%02d" % [m, s]
	draw_rect(Rect2(mid - 260 * sc, 8 * sc, 520 * sc, 40 * sc), Color(0.03, 0.04, 0.06, 0.7))
	_txt(top, Vector2(mid - 260 * sc, 36 * sc), int(20 * sc), Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 520 * sc)
	if rival:
		var gap := rival.s - sim.s
		var gt := ("المنافس قدامك " if gap > 0.0 else "المنافس وراك ") + (str(snappedf(absf(gap) / 1000.0, 0.01)) + " كم" if absf(gap) > 1000.0 else str(int(absf(gap))) + " م")
		_txt(gt, Vector2(mid - 260 * sc, 70 * sc), int(18 * sc), RED if gap > 0.0 else GREEN, HORIZONTAL_ALIGNMENT_CENTER, 520 * sc)
	# ---------------- شريط الطريق (خريطة مصغرة)
	var mx0 := mid - 240 * sc
	var mw := 480.0 * sc
	var my := 88.0 * sc if rival else 60.0 * sc
	draw_rect(Rect2(mx0, my, mw, 6 * sc), Color(0.3, 0.32, 0.35, 0.8))
	for f in features:
		var fx: float = mx0 + clampf(f.s / maxf(dest_s, 1.0), 0.0, 1.0) * mw
		var fc: Color = {"fuel": Color(0.2, 0.8, 0.4), "rest": Color(1, 0.55, 0.2), "checkpoint": Color(0.3, 0.5, 1.0), "depot": AMBER}.get(f.kind, Color.WHITE)
		draw_circle(Vector2(fx, my + 3 * sc), 6 * sc, fc)
		_txt(f.label, Vector2(fx - 40 * sc, my + 24 * sc), int(12 * sc), fc, HORIZONTAL_ALIGNMENT_CENTER, 80 * sc)
	if rival:
		draw_circle(Vector2(mx0 + clampf(rival.s / maxf(dest_s, 1.0), 0.0, 1.0) * mw, my + 3 * sc), 7 * sc, RED)
	draw_circle(Vector2(mx0 + clampf(sim.s / maxf(dest_s, 1.0), 0.0, 1.0) * mw, my + 3 * sc), 8 * sc, Color.WHITE)
	# ---------------- يمين فوق: وضع الاستدارة والكاميرا
	var rx := size.x - 20 * sc
	if not mob:
		_txt(steer_name + "  (G)", Vector2(rx - 300 * sc, 34 * sc), int(17 * sc), NEON, HORIZONTAL_ALIGNMENT_RIGHT, 300 * sc)
		_txt("C كاميرا • F الكابينة • E نزول/تفاعل • H بوري • J هورن أغنية • K زينة • L أضواء • M خريطة", Vector2(16 * sc, size.y - 16 * sc), int(14 * sc), Color(0.75, 0.78, 0.82, 0.8))
	else:
		_txt(steer_name, Vector2(rx - 300 * sc, 104 * sc), int(15 * sc), NEON, HORIZONTAL_ALIGNMENT_RIGHT, 300 * sc)
	# ---------------- الرسائل
	if toast_t > 0.0:
		var a := clampf(toast_t * 2.0, 0.0, 1.0)
		var tw := 640.0 * sc
		draw_rect(Rect2(mid - tw * 0.5, size.y * 0.7, tw, 44 * sc), Color(0.03, 0.04, 0.06, 0.78 * a))
		_txt(toast, Vector2(mid - tw * 0.5, size.y * 0.7 + 31 * sc), int(21 * sc), Color(1, 1, 1, a), HORIZONTAL_ALIGNMENT_CENTER, tw)
	if prompt_t > 0.0 and prompt != "":
		var tw2 := 620.0 * sc
		var py := size.y * 0.6
		draw_rect(Rect2(mid - tw2 * 0.5, py, tw2, 46 * sc), Color(0.35, 0.22, 0.03, 0.85))
		_txt(prompt, Vector2(mid - tw2 * 0.5, py + 32 * sc), int(21 * sc), Color(1, 0.92, 0.6), HORIZONTAL_ALIGNMENT_CENTER, tw2)
	if warn_t > 0.0 and fmod(Time.get_ticks_msec() / 300.0, 1.0) < 0.6:
		_txt(warn, Vector2(mid - 300 * sc, size.y * 0.32), int(30 * sc), RED, HORIZONTAL_ALIGNMENT_CENTER, 600 * sc, TGame.font_black)
	if big_t > 0.0:
		_txt(big_msg, Vector2(0, size.y * 0.45), int(64 * sc), Color(1, 0.85, 0.35, clampf(big_t * 2.0, 0.0, 1.0)), HORIZONTAL_ALIGNMENT_CENTER, size.x, TGame.font_black)
	if countdown > 0.0:
		var n := int(ceil(countdown))
		_txt(str(n), Vector2(0, size.y * 0.5), int(140 * sc), AMBER, HORIZONTAL_ALIGNMENT_CENTER, size.x, TGame.font_black)
	# تعب السائق: ظلمة خفيفة على الأطراف
	if fatigue > 0.7:
		var k := (fatigue - 0.7) / 0.3 * (0.5 + 0.5 * sin(Time.get_ticks_msec() / 700.0))
		draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.25 * k))
	if map_open:
		_draw_map(sc)


func _draw_map(sc: float) -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.03, 0.05, 0.88))
	_txt("خريطة الرحلة: " + str(TGame.trip.get("from", "بغداد")) + " ← " + str(TGame.trip.get("to", "الحلة")), Vector2(0, 70 * sc), int(34 * sc), AMBER, HORIZONTAL_ALIGNMENT_CENTER, size.x, TGame.font_black)
	# رسم الطريق الحقيقي من فوق
	var pts := PackedVector2Array()
	var mn := Vector2(INF, INF)
	var mxv := Vector2(-INF, -INF)
	var s := 0.0
	while s <= dest_s:
		var p := road.center(s)
		var v := Vector2(p.x, p.z)
		pts.append(v)
		mn = mn.min(v)
		mxv = mxv.max(v)
		s += 50.0
	var area := Rect2(size.x * 0.15, 110 * sc, size.x * 0.7, size.y - 190 * sc)
	var span := (mxv - mn)
	var k := minf(area.size.x / maxf(span.x, 1.0), area.size.y / maxf(span.y, 1.0))
	var off := area.position + (area.size - span * k) * 0.5
	var tp := func(v: Vector2) -> Vector2: return off + (v - mn) * k
	var lp := PackedVector2Array()
	for v in pts:
		lp.append(tp.call(v))
	draw_polyline(lp, Color(0.6, 0.62, 0.66), 5.0 * sc)
	for f in features:
		var p: Vector3 = road.center(f.s)
		var q: Vector2 = tp.call(Vector2(p.x, p.z))
		var fc: Color = {"fuel": Color(0.2, 0.8, 0.4), "rest": Color(1, 0.55, 0.2), "checkpoint": Color(0.3, 0.5, 1.0), "depot": AMBER}.get(f.kind, Color.WHITE)
		draw_circle(q, 9 * sc, fc)
		_txt(f.label, q + Vector2(14, 6) * sc, int(16 * sc), fc)
	if rival:
		var rp := road.center(rival.s)
		draw_circle(tp.call(Vector2(rp.x, rp.z)), 9 * sc, RED)
	var pp := road.center(sim.s)
	draw_circle(tp.call(Vector2(pp.x, pp.z)), 11 * sc, Color.WHITE)
	_txt("M أو زر الخريطة للرجوع", Vector2(0, size.y - 40 * sc), int(18 * sc), Color(0.8, 0.8, 0.85), HORIZONTAL_ALIGNMENT_CENTER, size.x)
