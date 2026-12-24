# Godot_console --path godot --headless --script ../check_gallery.gd -- --no-story
# Omit --headless and replace --no-story with --shots= to render into out/godot.
extends SceneTree

var player: CharacterBody3D
var gallery: Node3D
var failed := false


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, what: String) -> void:
	print(what, " ", "OK" if ok else "FAILED")
	failed = failed or not ok


func shot(id: String) -> void:
	if not "--shots=" in OS.get_cmdline_user_args():
		return
	var out := ProjectSettings.globalize_path("res://../out/godot")
	DirAccess.make_dir_recursive_absolute(out)
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "/gallery_" + id + ".png")


## A spot given in the layout of the building (boisko.py): facade at z 20.6, door at x 188.65.
func at(x: float, y: float, z: float) -> Vector3:
	return gallery.to_global(Vector3(x - 187.0, y - 0.387, z - 20.6))


func run() -> void:
	var game := (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	gallery = game.get_node("Gallery")
	player = game.get_node("Player")
	player.place(at(188.65, 1.7, 13.6), gallery.global_basis * Vector3(0, 0.06, 1))
	for i in 8:
		await physics_frame
	root.canvas_cull_mask = 0
	await shot("outside")
	var space := gallery.get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(at(188.65, 1.4, 19.5), at(188.65, 1.4, 21.2), 1)
	check(space.intersect_ray(ray).get("collider") == gallery.gate, "Closed door")
	player.place(at(188.65, 1.7, 17.7), gallery.global_basis.z)
	Input.action_press("ui_up")
	for i in 166:
		await physics_frame
	Input.action_release("ui_up")
	print("After walking in ", player.global_position)
	check(space.intersect_ray(ray).is_empty(), "Open door")
	check(gallery.to_local(player.global_position).z > 0.7 and absf(player.global_position.y - 0.387) < 0.03, "Walk inside")
	await shot("hall")
	Input.action_press("ui_down")
	for i in 170:
		await physics_frame
	Input.action_release("ui_down")
	check(gallery.to_local(player.global_position).z < -2.4, "Walk out")
	for i in 32:
		await physics_frame
	check(space.intersect_ray(ray).get("collider") == gallery.gate, "Door closes after leaving")
	var notes := gallery.find_children("*", "Interactable", true, false)
	notes.erase(gallery.book)
	check(notes.size() == 9, "Eight works and the bonus")
	for note in notes:
		var forward: Vector3 = -note.global_basis.z
		var eye: Vector3 = note.global_position - forward * 1.4
		eye.y = 2.037
		player.place(eye, note.global_position - eye)
		for i in 3:
			await physics_frame
		player._update_focus()
		check(player.focus == note, note.title)
		for label in note.get_parent().find_children("*", "Label3D", true, false):
			check(label.get_aabb().size.x < 1.12, "Label fits plaque")
		if note.title.begins_with("05"):
			player.place(eye, note.global_position - eye - Vector3.UP * 0.6)
			await shot("label")
		if note.title.begins_with("Bonus"):
			await shot("bonus")
			note.interact(player)
			var box := note.get_child(0) as DialogueBox
			check(box != null and box.text_label.text.ends_with("leżała w rowie."), "The whole caption")
			box.text_label.visible_ratio = 1.0
			box.typing.kill()
			root.canvas_cull_mask = 0xffffffff
			await shot("bonus_text")
			root.canvas_cull_mask = 0
			box.close()
		if note.title.begins_with("04"):
			note.interact(player)
			var box := note.get_child(0) as DialogueBox
			check(box != null and box.text_label.text == note.text, "Read caption")
			box.close()
	for view in [[189, 23.0, 194, 24.6, "statues"], [188, 24.2, 179, 24.2, "portraits"],
			[190.9, 22.25, 185, 27.1, "interior"],
			[187.0, 26.4, 184, 20.6, "exit"], [186.6, 25.8, 185.9, 20.6, "exit_wall"]]:
		var pos := at(view[0], 2.037, view[1])
		player.place(pos, at(view[2], 1.9, view[3]) - pos)
		await shot(view[4])
	game.get_node("Atmosphere").set_mode("night")
	player.place(at(185, 2.037, 22.35), gallery.global_basis * Vector3(0.75, -0.07, 1))
	for i in 12:
		await physics_frame
	await shot("night")
	game.queue_free()
	await create_timer(0.3).timeout
	quit(1 if failed else 0)
