# Checks the shop interior: the front is open where it should be and closed elsewhere, the door swings
# and blocks when shut, the floor carries, and takes pictures inside and outside.
# Run: Godot_console --path godot --script ../check_shop.gd -- --shots=
extends SceneTree

var game: Node
var cam: Camera3D
var out := ""


func _initialize():
	run.call_deferred()


func shot(name: String) -> void:
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "/shop_" + name + ".png")


func look(from: Vector3, at: Vector3, fov := 60.0) -> void:
	cam.global_position = from
	cam.look_at(at)
	cam.fov = fov


func ray(space, a: Vector3, b: Vector3) -> Dictionary:
	return space.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1))


func run():
	out = ProjectSettings.globalize_path("res://../out/godot")
	DirAccess.make_dir_recursive_absolute(out)
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	for i in 8:
		await physics_frame
	var shop = game.get_node("Shop")
	var m = game.get_node("Marysia")
	m.frozen = true
	m.global_position = Vector3(-20, 0, 7.45)
	cam = Camera3D.new()
	game.add_child(cam)
	cam.current = true
	look(Vector3(-143.4, 1.7, 13.0), Vector3(-169.4, 1.5, 13.0))
	for i in 10:
		await physics_frame
	var space = game.get_world_3d().direct_space_state
	var ok: bool = shop.ready_done
	print("shop ready: ", ok)
	var h := ray(space, Vector3(-168.4, 1.0, 11.0), Vector3(-171.4, 1.0, 11.0))
	print("closed door ray: ", h.collider.get_parent().name if h else "nothing")
	ok = ok and h and h.collider.name == "LeafBody"
	h = ray(space, Vector3(-168.4, 1.0, 9.7), Vector3(-171.4, 1.0, 9.7))
	print("front wall ray: ", "%.3f %s" % [h.position.x, h.collider.get_parent().name] if h else "nothing")
	ok = ok and h and absf(h.position.x + 169.656) < 0.03
	h = ray(space, Vector3(-173.4, 2.5, 14.0), Vector3(-173.4, -1.0, 14.0))
	print("floor ray: ", "%.3f %s" % [h.position.y, h.collider.get_parent().name] if h else "nothing")
	ok = ok and h and absf(h.position.y - 0.12) < 0.01

	# outside, door shut
	look(Vector3(-162.9, 1.7, 14.5), Vector3(-169.7, 1.4, 13.5), 60.0)
	await shot("outside")
	# walk up to the door: it opens
	look(Vector3(-168.4, 1.65, 11.0), Vector3(-173.4, 1.3, 12.0), 70.0)
	for i in 90:
		await physics_frame
	print("door angle near: %.2f, bell played: %s" % [shop.angle, shop.bell.playing or shop.bell.get_playback_position() > 0.0])
	ok = ok and shop.is_open()
	await shot("doorway")
	h = ray(space, Vector3(-168.4, 1.0, 11.0), Vector3(-171.4, 1.0, 11.0))
	print("open door ray: ", h.collider.get_parent().name if h else "nothing")
	ok = ok and not h
	# inside
	look(Vector3(-170.7, 1.65, 10.6), Vector3(-178.4, 1.2, 15.0), 70.0)
	await shot("entrance")
	look(Vector3(-173.8, 1.6, 12.2), Vector3(-178.4, 1.3, 14.4), 65.0)
	await shot("counter")
	look(Vector3(-174.6, 1.6, 15.6), Vector3(-178.4, 1.2, 17.6), 65.0)
	await shot("deli")
	look(Vector3(-178.0, 1.75, 18.4), Vector3(-170.0, 1.0, 12.0), 70.0)
	await shot("room")
	var canvas_mask = root.canvas_cull_mask
	root.canvas_cull_mask = 0
	look(Vector3(-173.05, 1.58, 15.25), Vector3(-170.5, 1.02, 14.87), 60.0)
	await shot("window")
	look(Vector3(-171.05, 1.52, 16.04), Vector3(-170.28, 1.35, 16.16), 58.0)
	await shot("wine")
	root.canvas_cull_mask = canvas_mask
	h = ray(space, Vector3(-170.53, 1.6, 13.96), Vector3(-170.53, .2, 13.96))
	ok = ok and h and absf(h.position.y - .868) < .01
	# leave: the door shuts
	look(Vector3(-162.9, 1.7, 14.5), Vector3(-169.7, 1.4, 13.5), 60.0)
	for i in 180:
		await physics_frame
	print("door angle after leaving: %.2f" % shop.angle)
	ok = ok and absf(shop.angle) < 0.01
	# Marysia walks in to the counter and back out with the jar
	m.frozen = false
	m.global_position = Vector3(-164.4, 0.0, 10.95)
	m.path.assign([m.SHOP_DOOR])
	m._set_state("to_shop")
	look(Vector3(-153.4, 30, 43.0), Vector3(-169.4, 0, 11.0))
	Engine.time_scale = 4.0
	var t := 0.0
	while m.state != "in_shop" and t < 120.0:
		await physics_frame
		t += 4.0 / 60.0
	var at_counter: float = Vector2(m.global_position.x, m.global_position.z).distance_to(Vector2(m.COUNTER.x, m.COUNTER.z))
	print("Marysia in shop after %.0f s, %.2f m from the counter, visible %s" % [t, at_counter, m.visible])
	ok = ok and m.state == "in_shop" and m.visible and at_counter < 0.4      # her walk ends within ~0.3 m of a point
	Engine.time_scale = 1.0
	for i in 40:
		await physics_frame
	look(Vector3(-173.0, 1.6, 12.6), Vector3(-176.4, 1.1, 13.9), 60.0)
	await shot("marysia")
	look(Vector3(-153.4, 30, 43.0), Vector3(-169.4, 0, 11.0))
	m.wait = 0.0                     # ends her wait only without Halinka; with her, the counter scene does
	Engine.time_scale = 4.0
	t = 0.0
	var left_shop := false
	# Speech plays in real time even at 4x simulation speed.
	while t < 4.0 * 120.0 and not left_shop:
		await physics_frame
		t += 4.0 / 60.0
		left_shop = m.state == "to_home" and m.global_position.x > -168.4
	Engine.time_scale = 1.0
	print("Marysia out of the shop: %s after %.0f s, jar %s" % [left_shop, t, m.jar.visible])
	ok = ok and left_shop and m.jar.visible
	m.frozen = true
	m.global_position = Vector3(-20, 0, 7.45)

	# night outside
	var atm = game.get_node("Atmosphere")
	if atm.has_method("set_mode"):
		atm.set_mode("night")
	else:
		atm.set("mode", "night")
	for i in 30:
		await physics_frame
	await shot("night")
	print("Shop check passed: ", ok)
	game.queue_free()
	await create_timer(.3).timeout
	quit(0 if ok else 1)
