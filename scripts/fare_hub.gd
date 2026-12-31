extends Node3D
## كراج التكسي والكوستر: الشغل (تكسي بالشارع أو بالتطبيق، خطوط مدارس وكليات وموظفين، كراوي بين المحافظات)،
## المعرض (اشتري سيارات أجرة)، والتطوير

var ui: Control
var turn: Node3D
var cam: Camera3D
var holder: Node3D
var tabs: TabContainer
var top_info: Label
var work_list: VBoxContainer
var shop_list: VBoxContainer
var up_list: VBoxContainer
var toast_l: Label
var preview := ""


func _ready() -> void:
	Jobs.ensure()
	Fares.store()
	var sr := UIKit.showroom(self)
	turn = sr["turn"]
	cam = sr["cam"]
	holder = Node3D.new()
	turn.add_child(holder)
	_build_ui()
	_refresh()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--tab="):
			tabs.current_tab = int(a.get_slice("=", 1))


func _process(delta: float) -> void:
	turn.rotation.y += delta * 0.2
	var big := preview in ["coach"]
	cam.position = Vector3(-9.0 if not big else -15.0, 3.6 if not big else 5.5, 11.0 if not big else 17.0)
	cam.look_at(Vector3(-4.5 if not big else -7.0, 1.0, 0.0))


func _show(id: String) -> void:
	preview = id
	for c in holder.get_children():
		c.queue_free()
	holder.position = Vector3(-4.5 if id != "coach" else -7.0, 0, 0)
	var m := CarModel.build(Game.get_car(id)["body"], Game.car_paint(id), Game.car_deco(id), Game.car_skin(id))
	holder.add_child(m["root"])


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	ui = Control.new()
	ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.layout_direction = Control.LAYOUT_DIRECTION_RTL
	layer.add_child(ui)
	var top := PanelContainer.new()
	top.add_theme_stylebox_override("panel", UIKit.style(Color(0.04, 0.05, 0.07, 0.85), 0, 10))
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	ui.add_child(top)
	var th := HBoxContainer.new()
	th.add_theme_constant_override("separation", 16)
	top.add_child(th)
	th.add_child(UIKit.label("تكسي وكوستر IBRA", 28, UIKit.GOLD))
	top_info = UIKit.label("", 18, Color(0.85, 0.88, 0.95))
	th.add_child(top_info)
	th.add_child(UIKit.spacer())
	var back := UIKit.button("القائمة الرئيسية", Color(0.22, 0.24, 0.28), 16, 40)
	back.custom_minimum_size.x = 170
	back.pressed.connect(func(): Game.goto("menu"))
	th.add_child(back)
	var side := UIKit.panel(Color(0.05, 0.06, 0.08, 0.9), 16, 10)
	side.anchor_left = 1.0
	side.anchor_right = 1.0
	side.anchor_bottom = 1.0
	side.offset_left = -760
	side.offset_right = -16
	side.offset_top = 70
	side.offset_bottom = -16
	ui.add_child(side)
	tabs = TabContainer.new()
	tabs.add_theme_font_size_override("font_size", 18)
	side.add_child(tabs)
	work_list = _tab("الشغل")
	shop_list = _tab("المعرض")
	up_list = _tab("التطوير")
	toast_l = UIKit.label("", 24, Color(0.6, 1, 0.7))
	toast_l.set_anchors_preset(Control.PRESET_CENTER_TOP)
	toast_l.position = Vector2(-300, 80)
	toast_l.custom_minimum_size = Vector2(600, 0)
	toast_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ui.add_child(toast_l)


func _tab(title: String) -> VBoxContainer:
	var c := VBoxContainer.new()
	c.name = title
	tabs.add_child(c)
	return UIKit.scroll_list(c)


func _toast(t: String, col := Color(0.6, 1, 0.7)) -> void:
	toast_l.text = t
	toast_l.add_theme_color_override("font_color", col)
	var tw := create_tween()
	toast_l.modulate.a = 1.0
	tw.tween_interval(2.0)
	tw.tween_property(toast_l, "modulate:a", 0.0, 0.6)


func _refresh() -> void:
	var st: Dictionary = Fares.store()
	top_info.text = "فلوسك: %d   •   تقييمك %.1f ★   •   كروات: %d   •   ركاب الخطوط: %d" % [int(Game.data["coins"]), float(st["rating"]), int(st["rides"]), int(st["riders"])]
	_fill_work()
	_fill_shop()
	_fill_up()
	if preview == "" or not Fares.owns(preview):
		_show(str(st["taxi"]))


func _sec(v: VBoxContainer, t: String, sub := "") -> void:
	v.add_child(UIKit.label(t, 22, UIKit.GOLD))
	if sub != "":
		v.add_child(UIKit.label(sub, 15, Color(0.7, 0.74, 0.82), true))


func _fill_work() -> void:
	for c in work_list.get_children():
		c.queue_free()
	var st: Dictionary = Fares.store()
	var cities: Array = []
	for id in Jobs.CITIES:
		if Jobs.city_unlocked(id):
			cities.append(id)
	if not cities.has(str(st["city"])):
		st["city"] = cities[0] if not cities.is_empty() else "baghdad"
	var city: String = st["city"]
	# اختيار المدينة
	var ch := HFlowContainer.new()
	ch.add_theme_constant_override("h_separation", 6)
	ch.add_theme_constant_override("v_separation", 6)
	work_list.add_child(UIKit.label("المدينة: " + Jobs.city_name(city), 20, Color(0.9, 0.92, 1.0)))
	work_list.add_child(ch)
	for id in cities:
		var b := UIKit.button(Jobs.city_name(id), Color(0.75, 0.45, 0.1) if id == city else Color(0.16, 0.2, 0.28), 15, 38)
		b.pressed.connect(func():
			st["city"] = id
			_refresh())
		ch.add_child(b)
	# التكسي
	var taxi: String = st["taxi"]
	_sec(work_list, "التكسي • " + str(Fares.VEHICLES[taxi]["name"]), "الناس تأشر بالشارع: وكّف يمهم ويصعدون، والعداد يحسب لحد ما توصلهم. أو اشتغل بالتطبيق: تختار الطلب وتروح تجيب الراكب.")
	var hr: float = [7.0, 9.5, 13.0, 18.5, 21.0][randi() % 5]
	var b1 := UIKit.button("تكسي بالشارع (ناس تأشر)", Color(0.85, 0.6, 0.08), 19, 52)
	b1.pressed.connect(func(): Game.goto("drive", Fares.taxi_spec(city, false, hr)))
	work_list.add_child(b1)
	var b2 := UIKit.button("تكسي التطبيقات (طلبات بالموبايل)", Color(0.12, 0.45, 0.3), 19, 52)
	b2.pressed.connect(func(): Game.goto("drive", Fares.taxi_spec(city, true, hr)))
	work_list.add_child(b2)
	# الكوستر
	var bus: String = st["bus"]
	_sec(work_list, "الكوستر" + ((" • " + str(Fares.VEHICLES[bus]["name"]) + " (%d راكب)" % Fares.seats(bus)) if bus != "" else ""),
		"خطوط الصبح: تلمهم من بيوتهم وتوصلهم قبل الدوام. خطوط الظهر: من المدرسة/الكلية/الدائرة وكل واحد ينزل ببيته." if bus != "" else "لازم تشتري كوستر من المعرض أول.")
	if bus != "":
		for line in Fares.LINES:
			var L: Dictionary = Fares.LINES[line]
			var hb := HBoxContainer.new()
			hb.add_theme_constant_override("separation", 6)
			work_list.add_child(hb)
			for morning in [true, false]:
				var t: Array = L["am"] if morning else L["pm"]
				var b := UIKit.button("%s %s  (%02d:%02d)" % [L["name"], "الصبح" if morning else "الظهر", int(t[0]), int(fmod(float(t[0]), 1.0) * 60.0)], Color(0.15, 0.32, 0.55), 16, 46)
				b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				b.pressed.connect(func(): Game.goto("drive", Fares.line_spec(city, line, morning)))
				hb.add_child(b)
		_sec(work_list, "كراوي بين المحافظات", "صعود بالكراج بس، وكلهم ينزلون بكراج المدينة الثانية. ماكو نزول بالطريق.")
		for nb in Jobs.neighbors(city):
			var km := int(Jobs.path(city, nb)["total"])
			var b3 := UIKit.button("%s ← %s  (%d كم)" % [Jobs.city_name(nb), Jobs.city_name(city), km], Color(0.35, 0.2, 0.45), 16, 44)
			b3.pressed.connect(func(): Game.goto("drive", Fares.intercity_spec(city, nb)))
			work_list.add_child(b3)


func _fill_shop() -> void:
	for c in shop_list.get_children():
		c.queue_free()
	var st: Dictionary = Fares.store()
	for id in Fares.VEHICLES:
		var vd: Dictionary = Fares.VEHICLES[id]
		var p := UIKit.panel(Color(0.08, 0.09, 0.12, 0.95), 12, 10)
		shop_list.add_child(p)
		var v := VBoxContainer.new()
		p.add_child(v)
		var kind_txt := "تكسي" if vd["kind"] == "taxi" else "كوستر/باص"
		v.add_child(UIKit.label("%s  •  %s  •  %d راكب" % [vd["name"], kind_txt, int(vd["seats"])], 19, Color(1, 0.9, 0.6)))
		v.add_child(UIKit.label(str(vd["desc"]), 15, Color(0.75, 0.78, 0.85), true))
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 6)
		v.add_child(h)
		var look := UIKit.button("معاينة", Color(0.2, 0.24, 0.3), 15, 38)
		look.pressed.connect(func(): _show(id))
		h.add_child(look)
		if Fares.owns(id):
			var using: bool = str(st["taxi"]) == id or str(st["bus"]) == id
			var b := UIKit.button("مستعملها ✓" if using else "استعملها", Color(0.15, 0.45, 0.25) if not using else Color(0.2, 0.22, 0.26), 15, 38)
			b.disabled = using
			b.pressed.connect(func():
				st["taxi" if vd["kind"] == "taxi" else "bus"] = id
				Game.save_game()
				_show(id)
				_refresh())
			h.add_child(b)
		else:
			var b2 := UIKit.button("اشتري (%d فلوس)" % int(vd["price"]), Color(0.75, 0.45, 0.1), 15, 38)
			b2.pressed.connect(func():
				if Fares.buy(id):
					st["taxi" if vd["kind"] == "taxi" else "bus"] = id
					Game.save_game()
					_toast("مبروك! %s صارت إلك" % vd["name"])
					_show(id)
					_refresh()
				else:
					_toast("ما عندك فلوس كافية", Color(1, 0.6, 0.5)))
			h.add_child(b2)


func _fill_up() -> void:
	for c in up_list.get_children():
		c.queue_free()
	var st: Dictionary = Fares.store()
	for id in [str(st["taxi"]), str(st["bus"])]:
		if id == "":
			continue
		_sec(up_list, str(Fares.VEHICLES[id]["name"]))
		for u in Fares.UPGRADES:
			var lv := Fares.level(id, u["id"])
			var h := HBoxContainer.new()
			h.add_theme_constant_override("separation", 8)
			up_list.add_child(h)
			var l := UIKit.label("%s  %s\n%s" % [u["name"], "●".repeat(lv) + "○".repeat(3 - lv), u["desc"]], 16, Color(0.88, 0.9, 0.95), true)
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			h.add_child(l)
			if lv < 3:
				var cost := int(u["cost"][lv])
				var b := UIKit.button("طوّر (%d)" % cost, Color(0.15, 0.4, 0.6), 15, 40)
				b.custom_minimum_size.x = 150
				b.pressed.connect(func():
					if Fares.upgrade(id, u["id"]):
						_toast("تطورت: " + str(u["name"]))
						_refresh()
					else:
						_toast("ما عندك فلوس كافية", Color(1, 0.6, 0.5)))
				h.add_child(b)
			else:
				h.add_child(UIKit.label("كامل ✓", 16, Color(0.5, 1, 0.6)))
