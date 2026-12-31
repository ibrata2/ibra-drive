extends Node
## يبدّل بين القائمة والرحلة

const MenuScript := preload("res://truck/scripts/menu.gd")
const DriveScript := preload("res://truck/scripts/drive.gd")

var current: Node


var _old_ticks := 60


## الفيزياء مال التريلات مضبوطة على 60 بالثانية (IBRA DRIVE يشتغل 120)
func _enter_tree() -> void:
	_old_ticks = Engine.physics_ticks_per_second
	Engine.physics_ticks_per_second = 60


func _exit_tree() -> void:
	Engine.physics_ticks_per_second = _old_ticks


func _ready() -> void:
	# نفس فلوس IBRA DRIVE: نقرا الرصيد كل ما تدخل أساطير الطرق
	TGame.pull_money()
	if TGame.arg("drive") != "" or TGame.arg("s") != "" or TGame.arg("test") != "" or TGame.arg("legends-test") != "":
		if TGame.arg("free") != "":
			TGame.trip = Contracts.make_trip("dates", "", "afternoon", "clear", "free")
		elif TGame.arg("chapter") != "":
			TGame.trip = Contracts.chapter_trip(int(TGame.arg("chapter")))
		elif TGame.arg("cargo") != "":
			TGame.trip = Contracts.make_trip(TGame.arg("cargo"), "abu_jasim", TGame.arg("time", "afternoon"), TGame.arg("weather", "clear"), "delivery")
		goto_drive()
	else:
		goto_menu()
	if TGame.arg("shot") != "" and TGame.arg("drive") == "" and TGame.arg("s") == "":
		_menu_shot()


## موسيقى الواجهة والكراج: تتبدل بتلاشي ناعم، وتوكف وقت السياقة
var _mus: AudioStreamPlayer
var _mus_file := ""


var _mus_off := 0.0


func music(file: String, db_offset := 0.0) -> void:
	if file == _mus_file:
		return
	_mus_file = file
	_mus_off = db_offset
	var old := _mus
	_mus = null
	if old:
		var tw := create_tween()
		tw.tween_property(old, "volume_db", -40.0, 1.2)
		tw.tween_callback(old.queue_free)
	var path := "res://truck/sounds/" + file
	if file == "" or not ResourceLoader.exists(path):
		return
	var st: AudioStream = load(path)
	if st is AudioStreamOggVorbis:
		st = st.duplicate()
		st.loop = true
	_mus = AudioStreamPlayer.new()
	_mus.stream = st
	add_child(_mus)
	var target := music_db() + _mus_off
	_mus.volume_db = -40.0
	_mus.play()
	create_tween().tween_property(_mus, "volume_db", target, 1.5)


func music_db() -> float:
	var v: float = TGame.setting("music", 0.6)
	return -80.0 if v <= 0.01 else linear_to_db(v)


func music_volume_changed() -> void:
	if _mus:
		_mus.volume_db = music_db() + _mus_off


func _swap(n: Node) -> void:
	if current:
		current.queue_free()
	current = n
	add_child(n)


func goto_menu() -> void:
	var n := Node3D.new()
	n.set_script(MenuScript)
	_swap(n)


func goto_contracts() -> void:
	goto_menu()
	await get_tree().process_frame
	current.call("show_contracts")


func goto_garage() -> void:
	goto_menu()
	await get_tree().process_frame
	current.call("show_garage")


func goto_drive() -> void:
	music("")
	var n := Node3D.new()
	n.set_script(DriveScript)
	_swap(n)


func _menu_shot() -> void:
	await get_tree().create_timer(float(TGame.arg("shot-time", "3"))).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(TGame.arg("shot"))
	print("SHOT menu")
	get_tree().quit()
