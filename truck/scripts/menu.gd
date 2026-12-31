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
	if TGame.arg("garage") != "":
		show_shop(TGame.arg("garage")) if TGame.arg("garage") != "1" else show_garage()
	elif TGame.arg("story") != "":
		show_story()
	elif TGame.arg("contracts") != "":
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
	deco_mat = ShaderMaterial.new()
	deco_mat.shader = DecoShader
	rebuild_truck()
	cam = Camera3D.new()
	cam.fov = 50.0
	add_child(cam)
	cam.current = true


var preview: Dictionary = {}
var cab: Cab
var cam_focus := "orbit"
var map: TruckMap


## يبني تريلة الكراج بكل الزينة اللي مركبها اللاعب
func rebuild_truck() -> void:
	for c in truck_root.get_children():
		c.queue_free()
	Models.wheel_style = str(Custom.eq("rims").get("id", "std"))
	var tr := Models.tractor(Custom.paint_color(), int(Custom.eq("tractor").style))
	truck_root.add_child(tr.root)
	tr.root.position = Vector3(0, 0, -2.0)
	var trl := Models.trailer("box")
	Models.wheel_style = ""
	tr.root.add_child(trl.root)
	trl.root.position = Vector3(0, 0, -0.3)
	var leds := Custom.dress(tr, trl, "box")
	if tr.has("glb_node") and str(Custom.data().equip.paint) != "red":
		var pp := Custom.part("paint", str(Custom.data().equip.paint))
		Custom.repaint(tr.glb_node, Custom.paint_color(), float(pp.get("metal", 0.3)))
	var lamps := Custom.eq("lamps")
	deco_mat.set_shader_parameter("pattern", 4 if lamps.get("rainbow", false) else int(Custom.eq("led").pattern))
	deco_mat.set_shader_parameter("base_color", Custom.lamp_color())
	deco_mat.set_shader_parameter("on", 1.0)
	var i := 0
	for d in tr.deco + trl.deco + leds:
		(d as MeshInstance3D).material_override = deco_mat
		(d as MeshInstance3D).set_instance_shader_parameter("idx", float(i))
		i += 1
	for l in tr.lights:
		(l as MeshInstance3D).material_override = Models.mat(Color(1, 0.97, 0.85), 0, 0.2, 4.0)
	cab = Cab.new(tr.body)
	Custom.dress_cab(cab)
	preview = tr


func _process(dt: float) -> void:
	t += dt
	if TGame.arg("icon") != "":
		ui.visible = false
		truck_root.rotation.y = -0.65
		cam.fov = 34.0
		cam.position = Vector3(-7.5, 3.2, -14.5)
		cam.look_at(Vector3(0.2, 2.1, -5.0))
		return
	var inside := cam_focus == "interior"
	if cab:
		cab.set_visible(inside)
		if inside:
			cab.beads.rotation.z = sin(t * 1.3) * 0.15
	if preview.has("glb_node") and is_instance_valid(preview.glb_node):
		(preview.glb_node as Node3D).visible = not inside
	match cam_focus:
		"front":
			# الواجهة مقابيل الكاميرا (زاوية 3/4 مثل اللعبة الأصلية)
			truck_root.rotation.y = lerp_angle(truck_root.rotation.y, PI - 0.6 + sin(t * 0.4) * 0.12, dt * 2.0)
			cam.position = cam.position.lerp(Vector3(-7.6, 2.9, 11.0), dt * 3.0)
			cam.look_at(Vector3(-1.2, 2.0, 5.2))
		"side":
			truck_root.rotation.y = lerp_angle(truck_root.rotation.y, PI * 0.5 + sin(t * 0.3) * 0.2, dt * 2.0)
			cam.position = cam.position.lerp(Vector3(-5.0, 3.8, 20.0), dt * 3.0)
			cam.look_at(Vector3(3.5, 2.4, 0.0))
		"interior":
			truck_root.rotation.y = 0.0
			cam.global_position = truck_root.global_transform * Vector3(-0.55, 2.75, -5.75)
			cam.global_rotation = Vector3(-0.1 + sin(t * 0.3) * 0.04, -0.15 + sin(t * 0.35) * 0.3, 0.0)
		_:
			truck_root.rotation.y = t * 0.18
			cam.position = cam.position.lerp(Vector3(-6.0, 3.6, 17.0), dt * 3.0)
			cam.look_at(Vector3(4.2, 2.6, 0.0))


# ------------------------------------------------------------------ أدوات
func _music(file: String) -> void:
	if get_parent() and get_parent().has_method("music"):
		get_parent().call("music", file)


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
	_music("music_menu.ogg")
	_map(false)
	cam_focus = "orbit"
	_title("IBRA TRUCK", 52, Color(0.35, 0.8, 1.0))
	_title("أساطير الطرق", 44)
	var ch := int(TGame.data.get("chapter", 0))
	_text("القصة: %d / %d فصول  •  الأداء %d%%  •  الزينة %d%%" % [mini(ch, Contracts.CHAPTERS.size()), Contracts.CHAPTERS.size(), Custom.perf_pct(), Custom.deco_pct()], 18)
	_text("الفلوس: %s   •   التوصيلات: %d   •   الفوز: %d   •   السمعة: %d" % [TGame.money_str(int(TGame.data.money)), int(TGame.data.deliveries), int(TGame.data.wins), int(TGame.data.rep)], 16, Color(1, 0.85, 0.45))
	if TGame.data.get("eco2_gift", false):
		_text("🎁 تعويض: انضافلك " + TGame.money_str(1500000) + " لأن الغرامات خفّت والأجور زادت. طوّر تريلتك!", 17, Color(0.45, 1, 0.6))
		TGame.data.erase("eco2_gift")
		TGame.save_game()
	_space(10)
	var first := _btn("القصة: مسيرة الأسطورة 🗺", func(): show_story(), Color(0.55, 0.3, 0.05), 64)
	_btn("عقود توصيل حرة (فلوس)", func(): show_routes(), Color(0.12, 0.3, 0.45))
	_btn("الكراج والمحل 🔧 (تطوير وزينة)", func(): show_garage(), Color(0.45, 0.12, 0.35), 60)
	_btn("قيادة حرة (بدون منافس ولا وقت)", func(): _start(Contracts.make_trip("dates", "", "afternoon", "clear", "free")), Color(0.1, 0.32, 0.22))
	_btn("الإعدادات", func(): show_settings())
	_btn("حول اللعبة", func(): show_about())
	if TGame.embedded:
		_btn("رجوع إلى IBRA DRIVE", func(): TGame.exit_to_host(), Color(0.25, 0.08, 0.06))
	elif not TGame.is_mobile():
		_btn("خروج", func(): get_tree().quit(), Color(0.25, 0.08, 0.06))
	_space(14)
	_text("برمجة وتطوير ابراهيم الخزرجي  •  IBRA DRIVE v" + str(ProjectSettings.get_setting("application/config/version", "")), 14, Color(0.6, 0.63, 0.68))
	first.grab_focus()


func show_contracts(from := "baghdad", to := "hilla") -> void:
	_clear()
	_music("music_story.ogg")
	_map(false)
	cam_focus = "orbit"
	offers = Contracts.offers(int(TGame.data.deliveries) * 7 + 3 + hash(from) % 97, from, to)
	_title("عقود النقل: " + Contracts.route_name(from, to), 32)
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
	_btn("رجوع", func(): show_routes(), Color(0.2, 0.2, 0.22))
	if first:
		first.grab_focus()


func _map(on: bool) -> void:
	if map == null:
		map = TruckMap.new()
		map.anchor_left = 0.02
		map.anchor_right = 0.56
		map.anchor_top = 0.06
		map.anchor_bottom = 0.94
		map.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ui.add_child(map)
		ui.move_child(map, 0)
	map.visible = on


func show_routes() -> void:
	_clear()
	_music("music_story.ogg")
	_map(true)
	cam_focus = "orbit"
	_title("عقود حرة", 34)
	_text("الطرق اللي فتحتها بالقصة. كل رحلة تجيبلك فلوس تطوّر بيها تريلتك.", 16)
	for r in Contracts.open_routes():
		var from: String = r[0]
		var to: String = r[1]
		_btn(Contracts.route_name(from, to), func(): show_contracts(from, to), Color(0.1, 0.2, 0.3))
		_btn(Contracts.route_name(to, from), func(): show_contracts(to, from), Color(0.1, 0.17, 0.26))
	_space(6)
	_btn("رجوع", func(): show_main(), Color(0.2, 0.2, 0.22))


func show_story() -> void:
	_clear()
	_music("music_story.ogg")
	_map(true)
	cam_focus = "orbit"
	var ch := int(TGame.data.get("chapter", 0))
	_title("مسيرة الأسطورة", 36)
	if ch >= Contracts.CHAPTERS.size():
		_text("🏆 خلصت القصة! إنت أسطورة الطرق. تكدر تعيد أي فصل.", 18, Color(1, 0.85, 0.4))
	else:
		_text("وصّل الحمل وعبر منافس كل طريق حتى تفتح المحافظة الجاية. المنافسين يقوون كل فصل، فطوّر تريلتك بالكراج.", 16)
	var first: Button = null
	for i in Contracts.CHAPTERS.size():
		var c: Dictionary = Contracts.CHAPTERS[i]
		var r: Dictionary = Contracts.RIVALS[c.rival]
		var lab := "%s\n%s  •  المنافس: %s «%s»" % [c.title, Contracts.route_name(c.from, c.to), r.name, r.title]
		var idx := i
		if i < ch:
			var b := _btn("✓ " + lab, func(): show_chapter(idx), Color(0.14, 0.3, 0.16), 78)
			b.add_theme_font_size_override("font_size", 17)
		elif i == ch:
			var b2 := _btn("▶ " + lab, func(): show_chapter(idx), Color(0.6, 0.35, 0.05), 82)
			b2.add_theme_font_size_override("font_size", 18)
			first = b2
		else:
			var b3 := _btn("🔒 " + lab, func(): pass, Color(0.16, 0.16, 0.18), 74)
			b3.add_theme_font_size_override("font_size", 16)
			b3.disabled = true
	_space(6)
	_btn("رجوع", func(): show_main(), Color(0.2, 0.2, 0.22))
	if first:
		first.grab_focus()


func show_chapter(i: int) -> void:
	_clear()
	_music("music_story.ogg")
	_map(true)
	map.selected = i
	var c: Dictionary = Contracts.CHAPTERS[i]
	var r: Dictionary = Contracts.RIVALS[c.rival]
	var trip := Contracts.chapter_trip(i)
	_title(c.title, 32)
	_text(Contracts.route_name(c.from, c.to), 22, Color(0.4, 0.85, 1.0))
	_text(str(c.intro).replace("\\n", "\n"), 18, Color(0.92, 0.92, 0.95))
	_space(4)
	_text("المنافس: %s «%s» من %s  •  قوته %d/5" % [r.name, r.title, r.city, r.power], 17, Color(1, 0.6, 0.45))
	_text("الحمل: %s  •  الأجر: %s  •  جائزة الفوز: %s" % [trip.cargo_name, TGame.money_str(trip.pay), TGame.money_str(trip.prize)], 17, Color(1, 0.85, 0.45))
	if i < Custom.GIFTS.size():
		var got := int(TGame.data.get("chapter", 0)) > i
		_text(("🎁 هداياك من هالفصل: " if got else "🎁 هدية الفوز: ") + Custom.gift_names(Custom.GIFTS[i]), 17, Color(1, 0.75, 0.3))
	_text("تريلتك: الأداء %d%%  •  الزينة %d%%" % [Custom.perf_pct(), Custom.deco_pct()], 16)
	_space(4)
	var go := _btn("انطلق!", func(): _start(trip), Color(0.6, 0.3, 0.04), 64)
	_btn("الكراج قبل السفر", func(): show_garage(), Color(0.45, 0.12, 0.35))
	_btn("رجوع", func(): map.selected = -1; show_story(), Color(0.2, 0.2, 0.22))
	go.grab_focus()


# ------------------------------------------------------------------ الكراج والمحل
const FOCUS := {"bumper": "front", "visor": "front", "lamps": "front", "led": "front", "paint": "front", "tractor": "front",
	"mural": "side", "trailer": "side", "neon": "side", "interior": "interior"}
var shop_msg := ""


func _stats_line() -> void:
	_text("الأداء %d%%   •   الزينة %d%%   •   فلوسك: %s" % [Custom.perf_pct(), Custom.deco_pct(), TGame.money_str(int(TGame.data.money))], 18, Color(1, 0.85, 0.45))


func show_garage() -> void:
	_clear()
	_music("music_garage.ogg")
	_map(false)
	cam_focus = "orbit"
	_title("الكراج والمحل", 36)
	_stats_line()
	_text("اختار القسم. كل قطعة تشتريها تنركب فوراً وتشوفها على التريلة.", 15)
	var groups := [["perf", "⚙ الأداء"], ["look", "🎨 الشكل"], ["deco", "✨ الزينة (ديكوترا)"]]
	for g in groups:
		_text(g[1], 20, Color(0.4, 0.85, 1.0))
		var row := HFlowContainer.new()
		row.layout_direction = Control.LAYOUT_DIRECTION_RTL
		row.add_theme_constant_override("h_separation", 8)
		row.add_theme_constant_override("v_separation", 8)
		page.add_child(row)
		for c in Custom.CATS:
			if c[2] != g[0]:
				continue
			var cat: String = c[0]
			var b := _btn(c[1], func(): show_shop(cat), Color(0.14, 0.18, 0.26), 48)
			b.reparent(row)
			b.custom_minimum_size = Vector2(170, 48)
			b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_space(8)
	_btn("رجوع", func(): show_main(), Color(0.2, 0.2, 0.22))


func show_shop(cat: String) -> void:
	_clear()
	_music("music_garage.ogg")
	_map(false)
	cam_focus = FOCUS.get(cat, "orbit")
	var title := ""
	for c in Custom.CATS:
		if c[0] == cat:
			title = c[1]
	_title(title, 32)
	_stats_line()
	if shop_msg != "":
		_text(shop_msg, 17, Color(1, 0.5, 0.4) if shop_msg.begins_with("فلوسك") or shop_msg.begins_with("هذي هدية") else Color(0.4, 1, 0.55))
		shop_msg = ""
	if cat == "mural":
		_text("الرسوم تبين على مقطورة الصندوق والتبريد.", 14)
	var first: Button = null
	for p in Custom.PARTS[cat]:
		var id: String = p.id
		var owned := Custom.owns(cat, id)
		var on := Custom.has_eq(cat, id)
		var st := "✅ مركّب" if on else ("مملوك – اضغط حتى تركبه" if owned else ("🎁 هدية الفصل %d" % int(p.gift) if p.has("gift") else TGame.money_str(int(p.price))))
		var txt := "%s\n%s" % [p.name, st]
		if p.get("desc", "") != "":
			txt += "  •  " + str(p.desc)
		var col := Color(0.12, 0.35, 0.18) if on else (Color(0.13, 0.2, 0.3) if owned else Color(0.28, 0.16, 0.06))
		var b := _btn(txt, func(): _shop_pick(cat, id), col, 70)
		b.add_theme_font_size_override("font_size", 17)
		if first == null:
			first = b
	if cat == "mural":
		_btn("📁 اختار صورة من جهازك", func(): _pick_image(), Color(0.1, 0.3, 0.5))
	if cat == "visor":
		_text("الاسم على تاج السقف (يبين ويه تاج النجوم والملك):", 15)
		var le := LineEdit.new()
		le.text = str(Custom.data().get("plate", ""))
		le.max_length = 22
		le.alignment = HORIZONTAL_ALIGNMENT_RIGHT
		le.custom_minimum_size = Vector2(0, 46)
		le.text_submitted.connect(func(tx): Custom.data().plate = tx; TGame.save_game(); rebuild_truck())
		le.focus_exited.connect(func(): Custom.data().plate = le.text; TGame.save_game(); rebuild_truck())
		page.add_child(le)
	_space(6)
	_btn("رجوع للكراج", func(): show_garage(), Color(0.2, 0.2, 0.22))
	if first:
		first.grab_focus()


func _shop_pick(cat: String, id: String) -> void:
	if Custom.owns(cat, id):
		Custom.equip(cat, id)
		shop_msg = "تم التركيب ✓"
	else:
		var err := Custom.buy(cat, id)
		shop_msg = err if err != "" else "اشتريتها وانركبت ✓"
	if cat == "mural" and id == "custom" and str(Custom.data().get("custom_img", "")) == "" and Custom.owns(cat, id):
		_pick_image()
	rebuild_truck()
	show_shop(cat)


func _pick_image() -> void:
	if not Custom.owns("mural", "custom"):
		shop_msg = "اشتري «صورتك أنت» أول"
		show_shop("mural")
		return
	var fd := FileDialog.new()
	fd.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	fd.access = FileDialog.ACCESS_FILESYSTEM
	fd.use_native_dialog = true
	fd.filters = PackedStringArray(["*.png, *.jpg, *.jpeg, *.webp ; الصور"])
	fd.title = "اختار صورة للمقطورة"
	add_child(fd)
	fd.file_selected.connect(func(path):
		var img := Image.load_from_file(path)
		if img:
			if img.get_width() > 2048:
				img.resize(2048, int(2048.0 * img.get_height() / img.get_width()))
			var dst := "user://custom_mural.png"
			img.save_png(dst)
			Custom._mural_cache.clear()
			Custom.data().custom_img = dst
			Custom.equip("mural", "custom")
			shop_msg = "انطبعت صورتك على المقطورة ✓"
		rebuild_truck()
		show_shop("mural")
		fd.queue_free())
	fd.canceled.connect(func(): fd.queue_free())
	fd.popup_centered_ratio(0.7)


func show_settings() -> void:
	_clear()
	_music("music_menu.ogg")
	_map(false)
	_title("الإعدادات", 36)
	var sm: int = TGame.setting("steer_mode", 0)
	_btn("وضع القيادة: " + TGame.STEER_NAMES[sm], func(): TGame.set_setting("steer_mode", (sm + 1) % 3); show_settings())
	var gx: int = TGame.setting("gfx", 2)
	_btn("الرسوم: " + ["منخفضة جداً", "منخفضة", "متوسطة", "عالية", "ألترا"][clampi(gx, 0, 4)], func(): TGame.set_setting("gfx", (gx + 1) % 5); show_settings())
	_btn("التوقف الآلي بالسيطرة والمحطات: " + ("شغّال" if TGame.setting("auto_stop", true) else "طافي"), func(): TGame.set_setting("auto_stop", not TGame.setting("auto_stop", true)); show_settings())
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
	var mv: float = TGame.setting("music", 0.6)
	_btn("الموسيقى: %d%%" % int(mv * 100), func():
		TGame.set_setting("music", 0.0 if mv >= 1.0 else minf(mv + 0.2, 1.0))
		if get_parent() and get_parent().has_method("music_volume_changed"):
			get_parent().call("music_volume_changed")
		show_settings())
	var vol: float = TGame.setting("volume", 0.8)
	_btn("الصوت: %d%%" % int(vol * 100), func(): TGame.set_setting("volume", 0.0 if vol >= 1.0 else minf(vol + 0.2, 1.0)); show_settings())
	_space(6)
	_btn("رجوع", func(): show_main(), Color(0.2, 0.2, 0.22))


func show_about() -> void:
	_clear()
	_music("music_menu.ogg")
	_map(false)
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
