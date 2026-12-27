extends Node3D
## القائمة الرئيسية: تريلة اللاعب بزينتها داخل كراج ليلي، والقوائم بالعربي (Cairo + RTL)

const DecoShader := preload("res://truck/shaders/deco.gdshader")

var ui: Control
var page: VBoxContainer
var cam: Camera3D
var truck_root: Node3D
var deco_mat: ShaderMaterial
var t := 0.0
var offers: Array = []
var sel_mode := "delivery"


func _ready() -> void:
	_build_garage()
	var cl := CanvasLayer.new()
	add_child(cl)
	ui = Control.new()
	ui.theme = TGame.theme
	ui.layout_direction = Control.LAYOUT_DIRECTION_LTR
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cl.add_child(ui)
	var side := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.04, 0.06, 0.82)
	sb.border_color = Color(1, 0.7, 0.25, 0.6)
	sb.border_width_left = 2
	sb.content_margin_left = 26
	sb.content_margin_right = 26
	sb.content_margin_top = 22
	sb.content_margin_bottom = 22
	side.add_theme_stylebox_override("panel", sb)
	side.layout_direction = Control.LAYOUT_DIRECTION_LTR
	side.anchor_left = 0.58
	side.anchor_right = 1.0
	side.anchor_top = 0.0
	side.anchor_bottom = 1.0
	ui.add_child(side)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	side.add_child(scroll)
	page = VBoxContainer.new()
	page.layout_direction = Control.LAYOUT_DIRECTION_RTL
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.add_theme_constant_override("separation", 10)
	scroll.add_child(page)
	offers = Contracts.offers(int(TGame.data.deliveries) * 7 + 3)
	if TGame.arg("contracts") != "":
		show_contracts()
	elif TGame.arg("settings") != "":
		show_settings()
	elif TGame.arg("about") != "":
		show_about()
	else:
		show_main()


# ------------------------------------------------------------------ الكراج
func _build_garage() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.02, 0.02, 0.03)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.25, 0.27, 0.32)
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	env.glow_intensity = 0.9
	env.glow_hdr_threshold = 1.0
	env.ssao_enabled = not TGame.is_mobile()
	we.environment = env
	add_child(we)
	var floor_m := StandardMaterial3D.new()
	floor_m.albedo_color = Color(0.12, 0.12, 0.13)
	floor_m.roughness = 0.25
	floor_m.metallic = 0.2
	Models.box(self, Vector3(60, 0.1, 60), Vector3(0, -0.05, 0), floor_m)
	var wall := Models.mat(Color(0.18, 0.17, 0.16), 0, 0.9)
	Models.box(self, Vector3(60, 14, 0.4), Vector3(0, 7, -16), wall)
	Models.box(self, Vector3(0.4, 14, 60), Vector3(-18, 7, 0), wall)
	Models.box(self, Vector3(0.4, 14, 60), Vector3(18, 7, 0), wall)
	# خطوط الكراج الصفرة + لوحة نيون
	for x in [-6.0, 6.0]:
		Models.box(self, Vector3(0.2, 0.02, 30), Vector3(x, 0.01, 0), Models.mat(Color(1, 0.8, 0.1), 0, 0.6))
	var neon := Models.label(self, "أساطير الطرق", Vector3(-4, 10.0, -15.7), 300, Color(1, 0.45, 0.15) * 2.2, Vector3.ZERO, 0.012)
	neon.shaded = false
	var neon2 := Models.label(self, "IBRA TRUCK", Vector3(-4, 7.8, -15.7), 160, Color(0.3, 0.8, 1.0) * 2.2, Vector3.ZERO, 0.012)
	neon2.shaded = false
	for p in [Vector3(-8, 10, 4), Vector3(8, 10, 4), Vector3(0, 10, -8)]:
		var o := OmniLight3D.new()
		o.position = p
		o.omni_range = 24.0
		o.light_energy = 2.4
		o.light_color = Color(1.0, 0.85, 0.65)
		o.shadow_enabled = p.z < 0.0
		add_child(o)
		Models.box(self, Vector3(3.0, 0.1, 0.4), p + Vector3(0, 0.4, 0), Models.mat(Color(1, 0.95, 0.85), 0, 0.3, 3.0))
	truck_root = Node3D.new()
	add_child(truck_root)
	var col := Color(TGame.data.truck_color[0], TGame.data.truck_color[1], TGame.data.truck_color[2])
	var tr := Models.tractor(col, 0)
	truck_root.add_child(tr.root)
	tr.root.position = Vector3(0, 0, -2.0)
	var trl := Models.trailer("box")
	truck_root.add_child(trl.root)
	trl.root.position = Vector3(0, 0, -2.3)
	deco_mat = ShaderMaterial.new()
	deco_mat.shader = DecoShader
	deco_mat.set_shader_parameter("pattern", 4)
	var i := 0
	for d in tr.deco + trl.deco:
		(d as MeshInstance3D).material_override = deco_mat
		(d as MeshInstance3D).set_instance_shader_parameter("idx", float(i))
		i += 1
	for l in tr.lights:
		(l as MeshInstance3D).material_override = Models.mat(Color(1, 0.97, 0.85), 0, 0.2, 4.0)
	cam = Camera3D.new()
	cam.fov = 50.0
	add_child(cam)
	cam.current = true


func _process(dt: float) -> void:
	t += dt
	if TGame.arg("icon") != "":
		ui.visible = false
		truck_root.rotation.y = -0.65
		cam.fov = 34.0
		cam.position = Vector3(-7.5, 3.2, -14.5)
		cam.look_at(Vector3(0.2, 2.1, -5.0))
		return
	truck_root.rotation.y = t * 0.18
	var p := Vector3(-6.0, 3.6, 17.0)
	cam.position = p
	cam.look_at(Vector3(4.2, 2.6, 0.0))


# ------------------------------------------------------------------ أدوات
func _clear() -> void:
	for c in page.get_children():
		c.queue_free()


func _title(text: String, sz := 40, col := Color(1, 0.75, 0.3)) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", TGame.font_black)
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	page.add_child(l)
	return l


func _text(text: String, sz := 18, col := Color(0.82, 0.85, 0.9)) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	page.add_child(l)
	return l


func _btn(text: String, cb: Callable, col := Color(0.12, 0.2, 0.3), h := 56.0) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", 22)
	b.custom_minimum_size = Vector2(0, h)
	b.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	for st in ["normal", "hover", "pressed", "focus"]:
		var s := StyleBoxFlat.new()
		s.bg_color = col.lightened(0.18) if st in ["hover", "focus"] else (col.darkened(0.2) if st == "pressed" else col)
		s.set_corner_radius_all(10)
		s.content_margin_left = 16
		s.content_margin_right = 16
		if st in ["hover", "focus"]:
			s.border_color = Color(1, 0.75, 0.3)
			s.set_border_width_all(2)
		b.add_theme_stylebox_override(st, s)
	b.pressed.connect(cb)
	page.add_child(b)
	return b


func _space(h := 8.0) -> void:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	page.add_child(c)


# ------------------------------------------------------------------ الصفحات
func show_main() -> void:
	_clear()
	_title("IBRA TRUCK", 52, Color(0.35, 0.8, 1.0))
	_title("أساطير الطرق", 44)
	_text("الطريق الدولي: بغداد ← الحلة (المرحلة الأولى)", 18)
	_text("الفلوس: %s   •   التوصيلات: %d   •   الفوز: %d   •   السمعة: %d" % [TGame.money_str(int(TGame.data.money)), int(TGame.data.deliveries), int(TGame.data.wins), int(TGame.data.rep)], 16, Color(1, 0.85, 0.45))
	_space(10)
	var first := _btn("رحلة توصيل ومنافسة", func(): sel_mode = "delivery"; show_contracts(), Color(0.55, 0.3, 0.05), 64)
	_btn("قيادة حرة (بدون منافس ولا وقت)", func(): _start(Contracts.make_trip("dates", "", "afternoon", "clear", "free")), Color(0.1, 0.32, 0.22))
	_btn("الإعدادات", func(): show_settings())
	_btn("حول اللعبة", func(): show_about())
	if TGame.embedded:
		_btn("رجوع إلى IBRA DRIVE", func(): TGame.exit_to_host(), Color(0.25, 0.08, 0.06))
	elif not TGame.is_mobile():
		_btn("خروج", func(): get_tree().quit(), Color(0.25, 0.08, 0.06))
	_space(14)
	_text("برمجة وتطوير ابراهيم الخزرجي  •  v" + TGame.VERSION, 14, Color(0.6, 0.63, 0.68))
	first.grab_focus()


func show_contracts() -> void:
	_clear()
	_title("عقود النقل: بغداد ← الحلة", 32)
	_text("اختار حمولة. نوع المقطورة يتغير حسب الحمل، والوزن يأثر على القيادة.", 16)
	var first: Button = null
	for o in offers:
		var c: Dictionary = Contracts.CARGO[o.cargo]
		var r: Dictionary = Contracts.RIVALS.get(o.rival, {})
		var tr_name: String = {"box": "مقطورة صندوق", "reefer": "مقطورة تبريد", "tanker": "صهريج", "flatbed": "مسطحة", "container": "ناقلة حاويات"}[c.trailer]
		var tm := "–"
		for k in Contracts.TIMES:
			if is_equal_approx(Contracts.TIMES[k][0], o.hour):
				tm = Contracts.TIMES[k][1]
		var txt := "%s  •  %s  •  %d طن\nالأجر: %s  •  الوقت: %d دقيقة  •  %s  •  %s\nالمنافس: %s «%s» (%s) – قوته %d/5 – فاز %d مرة" % [
			c.name, tr_name, int(c.mass / 1000.0), TGame.money_str(o.pay), int(o.time_limit / 60.0), tm, Contracts.WEATHER[o.weather],
			r.get("name", ""), r.get("title", ""), r.get("city", ""), r.get("power", 0), r.get("wins", 0)]
		var b := _btn(txt, func(): _start(o), Color(0.1, 0.16, 0.24), 104)
		b.add_theme_font_size_override("font_size", 17)
		_text(c.desc, 14, Color(0.6, 0.75, 0.85))
		if first == null:
			first = b
	_space(6)
	_btn("رجوع", func(): show_main(), Color(0.2, 0.2, 0.22))
	if first:
		first.grab_focus()


func show_settings() -> void:
	_clear()
	_title("الإعدادات", 36)
	var sm: int = TGame.setting("steer_mode", 0)
	_btn("وضع القيادة: " + TGame.STEER_NAMES[sm], func(): TGame.set_setting("steer_mode", (sm + 1) % 3); show_settings())
	var gx: int = TGame.setting("gfx", 2)
	_btn("الرسوم: " + ["منخفضة جداً", "منخفضة", "متوسطة", "عالية", "ألترا"][clampi(gx, 0, 4)], func(): TGame.set_setting("gfx", (gx + 1) % 5); show_settings())
	_btn("اهتزاز الكاميرا: " + ("شغّال" if TGame.setting("shake", true) else "طافي"), func(): TGame.set_setting("shake", not TGame.setting("shake", true)); show_settings())
	_btn("تأثير السرعة (FOV): " + ("شغّال" if TGame.setting("fov_fx", true) else "طافي"), func(): TGame.set_setting("fov_fx", not TGame.setting("fov_fx", true)); show_settings())
	_btn("المرايا بالكابينة: " + ("شغّالة" if TGame.setting("mirrors", true) else "طافية"), func(): TGame.set_setting("mirrors", not TGame.setting("mirrors", true)); show_settings())
	_btn("ناقل الحركة: " + ("أوتوماتيك" if TGame.setting("gearbox_auto", true) else "يدوي (قريباً)"), func(): pass)
	var ts: float = TGame.setting("touch_scale", 1.0)
	_btn("حجم أزرار اللمس: %d%%" % int(ts * 100), func(): TGame.set_setting("touch_scale", 0.8 if ts >= 1.3 else ts + 0.1); show_settings())
	var ta: float = TGame.setting("touch_alpha", 0.55)
	_btn("شفافية الأزرار: %d%%" % int(ta * 100), func(): TGame.set_setting("touch_alpha", 0.3 if ta >= 0.85 else ta + 0.1); show_settings())
	var ls: float = TGame.setting("look_sens", 1.0)
	_btn("حساسية تلفّت الرأس: %.1f" % ls, func(): TGame.set_setting("look_sens", 0.5 if ls >= 2.0 else ls + 0.25); show_settings())
	var vol: float = TGame.setting("volume", 0.8)
	_btn("الصوت: %d%%" % int(vol * 100), func(): TGame.set_setting("volume", 0.0 if vol >= 1.0 else minf(vol + 0.2, 1.0)); show_settings())
	_space(6)
	_btn("رجوع", func(): show_main(), Color(0.2, 0.2, 0.22))


func show_about() -> void:
	_clear()
	_title("حول اللعبة", 36)
	_text("IBRA TRUCK – أساطير الطرق", 24, Color(0.35, 0.8, 1.0))
	_text("برمجة وتطوير ابراهيم الخزرجي", 24, Color(1, 0.85, 0.45))
	_text("موقع تطبيقاتي: " + TGame.SITE, 18)
	_text("تليكرام: " + TGame.TELEGRAM, 18)
	_text("تيك توك: " + TGame.TIKTOK, 18)
	_btn("فتح موقع تطبيقاتي", func(): OS.shell_open(TGame.SITE), Color(0.1, 0.3, 0.5))
	_btn("فتح التليكرام", func(): OS.shell_open(TGame.TELEGRAM), Color(0.1, 0.35, 0.55))
	_btn("تريد تطبيق أو لعبة؟ اطلبه من هنا", func(): OS.shell_open(TGame.REQUESTS), Color(0.45, 0.28, 0.06))
	_text("الخط: Cairo (رخصة SIL OFL)", 14, Color(0.6, 0.63, 0.68))
	_space(6)
	_btn("رجوع", func(): show_main(), Color(0.2, 0.2, 0.22))


func _start(trip: Dictionary) -> void:
	TGame.trip = trip
	get_parent().call("goto_drive")
