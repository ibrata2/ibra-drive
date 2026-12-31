extends Node3D
## يصور كل قطعة من الكراج على القاطرة (صور المحل). يتشغل مرة بالتطوير:
## godot --path . res://tools/part_icons.tscn  (مع xvfb بدون شاشة)
const OUT := "res://truck/icons/parts/"
var cam: Camera3D

func shot(cat: String, id: String, style: int, look: Dictionary, view: String, rims := "std") -> void:
	var holder := Node3D.new(); add_child(holder)
	Models.wheel_style = rims
	var tr: Dictionary = Models.tractor(Color(0.72, 0.06, 0.05), style)
	var trl: Dictionary = Models.trailer("box")
	Models.wheel_style = ""
	tr.root.add_child(trl.root); trl.root.position = Vector3(0, 0, -0.3)
	holder.add_child(tr.root)
	var full: Dictionary = Custom.defaults().equip.duplicate(true)
	for k in look: full[k] = look[k]
	var leds: Array = Custom.dress(tr, trl, "box", full)
	var lm := StandardMaterial3D.new(); lm.albedo_color = Color(1, 0.7, 0.3); lm.emission_enabled = true; lm.emission = Color(1, 0.65, 0.25); lm.emission_energy_multiplier = 2.5
	for l in leds:
		if l is MeshInstance3D: (l as MeshInstance3D).material_override = lm
	var b := Custom.tractor_bounds(tr)
	var fz: float = b.front
	match view:
		"front": cam.look_at_from_position(Vector3(-4.2, 2.9, fz - 6.8), Vector3(0, 2.0, fz + 1.2))
		"top": cam.look_at_from_position(Vector3(-2.6, b.roof + 0.9, fz - 3.6), Vector3(0, b.roof - 0.2, b.roof_front + 0.3))
		"bumper": cam.look_at_from_position(Vector3(-2.4, 1.6, fz - 3.6), Vector3(0, 1.0, fz + 0.2))
		"wheel": cam.look_at_from_position(Vector3(-3.2, 1.0, -5.6), Vector3(-1.0, 0.6, -3.9))
		"side": cam.look_at_from_position(Vector3(-15.0, 3.0, 1.5), Vector3(0, 1.8, 2.5))
	for k in 8: await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	img.resize(320, 220, Image.INTERPOLATE_LANCZOS)
	img.save_png(ProjectSettings.globalize_path(OUT + "%s_%s.png" % [cat, id]))
	holder.queue_free()
	await get_tree().process_frame

func _ready():
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var we := WorldEnvironment.new(); var env := Environment.new()
	var sky := Sky.new(); var ps := ProceduralSkyMaterial.new(); ps.sky_top_color = Color(0.25, 0.4, 0.62); ps.sky_horizon_color = Color(0.85, 0.72, 0.55); sky.sky_material = ps
	env.sky = sky; env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY; env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	we.environment = env; add_child(we)
	var l := DirectionalLight3D.new(); l.rotation = Vector3(-0.6, 0.9, 0); l.shadow_enabled = true; add_child(l)
	var g := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(120, 120); g.mesh = pm; g.material_override = Models.mat(Color(0.33, 0.31, 0.29)); add_child(g)
	cam = Camera3D.new(); cam.fov = 40; add_child(cam); cam.current = true
	for p in Custom.PARTS.tractor:
		await shot("tractor", p.id, int(p.style), {}, "front")
	for p in Custom.PARTS.rims:
		await shot("rims", p.id, 0, {}, "wheel", p.id)
	for p in Custom.PARTS.bumper:
		await shot("bumper", p.id, 0, {"bumper": p.id}, "bumper")
	for p in Custom.PARTS.visor:
		await shot("visor", p.id, 0, {"visor": p.id}, "top")
	l.light_energy = 0.15
	ps.sky_top_color = Color(0.03, 0.04, 0.09); ps.sky_horizon_color = Color(0.18, 0.12, 0.16)
	for p in Custom.PARTS.neon:
		await shot("neon", p.id, 0, {"neon": p.id}, "side")
	print("ICONS DONE")
	get_tree().quit()
