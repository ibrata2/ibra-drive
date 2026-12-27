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
	var n := Node3D.new()
	n.set_script(DriveScript)
	_swap(n)


func _menu_shot() -> void:
	await get_tree().create_timer(float(TGame.arg("shot-time", "3"))).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(TGame.arg("shot"))
	print("SHOT menu")
	get_tree().quit()
