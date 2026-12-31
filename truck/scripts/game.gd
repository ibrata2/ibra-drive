extends Node
## IBRA TRUCK – أساطير الطرق
## الحالة العامة: الحفظ، الإعدادات، الأزرار، الخط العربي
## برمجة وتطوير ابراهيم الخزرجي — https://ibraprogram.netlify.app/

const VERSION := "0.5.3"
const SAVE_PATH := "user://save_%d.json"
const SAVE_PATH_EMB := "user://truck_save_%d.json"
const SITE := "https://ibraprogram.netlify.app/"
const TELEGRAM := "https://t.me/ibraprogram"
const TIKTOK := "ibraprogram"
const REQUESTS := "https://ibraprogram.netlify.app/requests"

const STEER_AUTO := 0
const STEER_ASSIST := 1
const STEER_FREE := 2
const STEER_NAMES := ["استدارة آلية", "استدارة مساعدة", "قيادة حرة بالمقود"]

var slot := 0
## مدمجة داخل IBRA DRIVE (مو لعبة مستقلة)
var embedded := false
var data := {}
var font: FontFile
var font_black: FontFile
var theme: Theme
# الرحلة الحالية (يملاها شاشة العقود)
var trip := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	embedded = str(ProjectSettings.get_setting("application/config/name")) != "IBRA TRUCK"
	_setup_font()
	_setup_input()
	load_game()
	apply_settings()


# ------------------------------------------------------------------ الخط
func _setup_font() -> void:
	font = _load_font("res://truck/fonts/cairo_ar_700.woff2", "res://truck/fonts/cairo_lat_700.woff2")
	font_black = _load_font("res://truck/fonts/cairo_ar_900.woff2", "res://truck/fonts/cairo_lat_900.woff2")
	theme = Theme.new()
	theme.default_font = font
	theme.default_font_size = 20
	if not embedded:
		get_tree().root.theme = theme


func _load_font(ar: String, lat: String) -> FontFile:
	var f: FontFile = load(ar)
	var l: FontFile = load(lat)
	if f == null:
		return l
	if l:
		f.fallbacks = [l]
	return f


# ------------------------------------------------------------------ الأزرار
## داخل IBRA DRIVE الأزرار تاخذ بادئة tr_ حتى ما تتعارض ويه أزرار اللعبة الأم
func act(a: String) -> String:
	return ("tr_" + a) if embedded else a


func _key(action: String, keys: Array, pads: Array = [], axis := -1, axis_dir := 0.0) -> void:
	action = act(action)
	if not InputMap.has_action(action):
		InputMap.add_action(action, 0.2)
	for k in keys:
		var e := InputEventKey.new()
		e.physical_keycode = k
		InputMap.action_add_event(action, e)
	for b in pads:
		var j := InputEventJoypadButton.new()
		j.button_index = b
		InputMap.action_add_event(action, j)
	if axis >= 0:
		var m := InputEventJoypadMotion.new()
		m.axis = axis
		m.axis_value = axis_dir
		InputMap.action_add_event(action, m)


func _setup_input() -> void:
	_key("gas", [KEY_W, KEY_UP], [], JOY_AXIS_TRIGGER_RIGHT, 1.0)
	_key("brake", [KEY_S, KEY_DOWN], [], JOY_AXIS_TRIGGER_LEFT, 1.0)
	_key("left", [KEY_A, KEY_LEFT], [JOY_BUTTON_DPAD_LEFT], JOY_AXIS_LEFT_X, -1.0)
	_key("right", [KEY_D, KEY_RIGHT], [JOY_BUTTON_DPAD_RIGHT], JOY_AXIS_LEFT_X, 1.0)
	_key("ebrake", [KEY_SPACE], [JOY_BUTTON_B])
	_key("boost", [KEY_SHIFT], [JOY_BUTTON_A])
	_key("horn", [KEY_H], [JOY_BUTTON_LEFT_STICK])
	_key("horn_song", [KEY_J], [])
	_key("lights", [KEY_L], [JOY_BUTTON_DPAD_UP])
	_key("deco", [KEY_K], [JOY_BUTTON_DPAD_DOWN])
	_key("camera", [KEY_C], [JOY_BUTTON_Y])
	_key("cab", [KEY_F], [JOY_BUTTON_RIGHT_STICK])
	_key("look_back", [KEY_V], [JOY_BUTTON_LEFT_SHOULDER])
	_key("reset", [KEY_R], [JOY_BUTTON_BACK])
	_key("map", [KEY_M], [])
	_key("steer_mode", [KEY_G], [JOY_BUTTON_RIGHT_SHOULDER])
	_key("interact", [KEY_E, KEY_ENTER], [JOY_BUTTON_X])
	_key("pause", [KEY_ESCAPE, KEY_P], [JOY_BUTTON_START])


# ------------------------------------------------------------------ الحفظ
func defaults() -> Dictionary:
	return {
		"money": 250000,
		"xp": 0,
		"rep": 0,
		"deliveries": 0,
		"wins": 0,
		"truck_color": [0.62, 0.08, 0.06],
		"chapter": 0,
		"driver_name": "",
		"settings": {
			"steer_mode": STEER_AUTO,
			"camera": 1,
			"shake": true,
			"fov_fx": true,
			"mirrors": true,
			"touch_scale": 1.0,
			"touch_alpha": 0.55,
			"look_sens": 1.0,
			"gfx": 1 if is_mobile() else 2,
			"volume": 0.8,
			"music": 0.5,
			"auto_park": true,
			"gearbox_auto": true,
		},
	}


func load_game() -> void:
	data = defaults()
	var p := (SAVE_PATH_EMB if embedded else SAVE_PATH) % slot
	for path in [p, p + ".bak"]:
		if not FileAccess.file_exists(path):
			continue
		var f := FileAccess.open(path, FileAccess.READ)
		if f == null:
			continue
		var j = JSON.parse_string(f.get_as_text())
		if j is Dictionary:
			_merge(data, j)
			# تعويض مرة وحدة: الغرامات القديمة جانت تاخذ هواي فلوس
			if not j.has("eco2") and int(data.get("deliveries", 0)) > 0:
				data.money = int(data.money) + 1500000
				data["eco2_gift"] = true
			break
	data["eco2"] = true
	_sync_host_money(true)


func _merge(dst: Dictionary, src: Dictionary) -> void:
	for k in src:
		if dst.has(k) and dst[k] is Dictionary and src[k] is Dictionary:
			_merge(dst[k], src[k])
		else:
			dst[k] = src[k]


func save_game() -> void:
	var p := (SAVE_PATH_EMB if embedded else SAVE_PATH) % slot
	# نسخة احتياطية من آخر حفظ سليم
	if FileAccess.file_exists(p):
		DirAccess.copy_absolute(ProjectSettings.globalize_path(p), ProjectSettings.globalize_path(p + ".bak"))
	var f := FileAccess.open(p, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data, "\t"))
	_sync_host_money(false)


## فلوس وحدة ويه IBRA DRIVE: كل 1 من فلوس درايف = 1000 دينار بأساطير الطرق
const COIN := 1000


func _host() -> Node:
	if not embedded or arg("legends-test") != "" or arg("test") != "":
		return null
	var host := get_node_or_null("/root/Game")
	if host == null or host == self or not ("data" in host) or not (host.data as Dictionary).has("coins"):
		return null
	return host


func _sync_host_money(pull: bool) -> void:
	var host := _host()
	if host == null:
		return
	var hd: Dictionary = host.data
	if pull:
		data.money = int(hd.coins) * COIN + clampi(int(data.get("money_rem", 0)), 0, COIN - 1)
	else:
		var m := maxi(int(data.money), 0)
		var c := m / COIN
		data["money_rem"] = m - c * COIN
		if int(hd.coins) != c:
			hd.coins = c
			if host.has_method("save_game"):
				host.call("save_game")


## يقرا رصيد درايف من جديد (يتنادى وقت تدخل أساطير الطرق)
func pull_money() -> void:
	_sync_host_money(true)


func shared_money() -> bool:
	return _host() != null


func setting(k: String, def = null):
	return data["settings"].get(k, def)


func set_setting(k: String, v) -> void:
	data["settings"][k] = v
	save_game()
	apply_settings()


func apply_settings() -> void:
	var vol: float = setting("volume", 0.8)
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(vol, 0.001)))


## الرجوع لقائمة IBRA DRIVE (لما تكون مدمجة)
func exit_to_host() -> void:
	var host := get_node_or_null("/root/Game")
	if host and host != self and host.has_method("goto"):
		host.call("goto", "menu")
	else:
		get_tree().quit()


static func is_mobile() -> bool:
	return OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios") or OS.get_cmdline_user_args().has("--mobile")


## المبلغ مثل ما ينكتب: نفس فلوس IBRA DRIVE (كل 1000 دينار = 1 من فلوس درايف)
static func money_str(v: int) -> String:
	var shared: bool = TGame.shared_money()
	var c := int(round(v / float(COIN))) if shared else v
	var s := str(absi(c))
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if c < 0 else "") + s + out + (" فلوس" if shared else " د.ع")


static func arg(name: String, def := "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--" + name + "="):
			return a.substr(name.length() + 3)
		if a == "--" + name:
			return "1"
	return def
