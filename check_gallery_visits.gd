# Godot_console --headless --path godot --script ../check_gallery_visits.gd -- --no-story
extends SceneTree

var failed := false


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, what: String) -> void:
	if not ok:
		push_error(what)
		failed = true


func run() -> void:
	seed(812)
	root.size = Vector2i(1280, 720)
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	for i in 5:
		await physics_frame
	var hall = game.get_node("Gallery")
	var visits = hall.visits
	var player = game.get_node("Player")
	var weather = game.get_node("Atmosphere")
	player.place(hall.to_global(Vector3(0, 1.65, 3.4)), hall.global_basis.z)
	for i in 4:
		await physics_frame
	visits.set_physics_process(false)
	var seen := {}
	var camera := root.get_camera_3d()
	# All can leave in this fixture. Marianna is tested on her outward trip, then sent home.
	var marysia = game.get_node("Marysia")
	var subjects := ["Marysia", "Halinka", "Walker", "Krzychu", "Stasiu", "Ewonka", "Mlody"]
	for id in subjects:
		var npc = game.get_node(id)
		if id == "Halinka":
			marysia.state = "home"
		var body: Node3D = npc.actor if id == "Mlody" else npc
		var before := body.global_transform
		var tag_visible: bool = npc.tag.visible
		var process: bool = npc.is_processing()
		var physics: bool = npc.is_physics_processing()
		visits.queue = [id]
		visits.cooldown = 0.0
		visits._physics_process(0.1)
		check(visits.resident == npc, id + " did not start")
		if visits.resident != npc:
			continue
		var inside := 0.0
		var works := {}
		for i in 3000:
			if not visits.resident:
				break
			visits._physics_process(0.1)
			if not visits.resident:
				break
			check(get_nodes_in_group("gallery_visitor") == [npc], "More than one visitor")
			if hall.to_local(body.global_position).z > 0.0:
				inside += 0.1
			if visits.caption.visible:
				var work: String = visits.current
				check(visits.caption.text.ends_with(visits.comments[id][work]), "Wrong caption")
				seen[visits.caption.text] = true
				works[work] = true
		print(id, " seconds inside=", snapped(inside, 0.1), " comments=", works.size())
		check(inside >= 120.0 and inside < 190.0 and works.size() == 8, id + " duration or captions")
		check(not visits.resident and body.global_transform.is_equal_approx(before), id + " return")
		check(npc.is_processing() == process and npc.is_physics_processing() == physics, id + " routine")
		check(npc.tag.visible == tag_visible, id + " nameplate")
		check(not visits.caption.visible and visits.cooldown > 0, "Rest between visitors")
	check(seen.size() == 56, "Unique comments")
	# Watch someone walk in without a player opening the door.
	visits._pick(camera)
	check(visits.resident != null, "Random selection")
	var road: Vector3 = visits.actor.global_position
	player.place(road + Vector3(0.7, 1.65, 0), Vector3.LEFT)
	visits._physics_process(0.1)
	check(road == visits.actor.global_position, "Visitor walked through player")
	player.place(hall.to_global(Vector3(0, 1.65, 3.4)), hall.global_basis.z)
	var crossed := false
	for i in 800:
		if visits.current != "":
			break
		visits._physics_process(0.1)
		if hall.to_local(visits.actor.global_position).z > -2.2:
			await physics_frame
			if absf(hall.to_local(visits.actor.global_position).z) < 0.13:
				crossed = true
				check(hall.gate.position.x < 0.65, "Gate shut on visitor")
	check(crossed and visits.current != "", "Reached first exhibit")
	for i in 35:
		visits._physics_process(0.1)
	check(visits.caption.visible, "No caption near exhibit")
	await process_frame
	var rect: Rect2 = visits.caption.get_rect()
	check(rect.size.x > 800 and rect.position.y > 360 and rect.end.y < 720, "Caption layout")
	var plaque = hall.get_node(visits.current).find_children("*", "Interactable", true, false)[0]
	plaque.interact(player)
	visits._physics_process(0.1)
	check(not visits.caption.visible, "Comment overlaps description")
	plaque.get_child(0).close()
	await process_frame
	visits._physics_process(0.1)
	check(visits.caption.visible, "Missing caption after reading")
	weather.blend_to_fog(1.0)
	check(not visits.resident and not visits.caption.visible, "Fog transition did not clear visit")
	for mode in ["fog", "night"]:
		weather.set_mode(mode)
		visits.cooldown = 0.0
		visits._physics_process(1.0)
		check(not visits.resident, mode + " admitted visitor")
	weather.set_mode("day")
	visits.cooldown = 0.0
	visits._physics_process(0.1)
	check(visits.resident != null, "No visitor after dawn")
	weather.set_mode("night")
	check(get_nodes_in_group("gallery_visitor").is_empty(), "Night did not cancel visit")
	print("Gallery visits ", "FAILED" if failed else "PASS")
	game.queue_free()
	await create_timer(0.4).timeout
	quit(1 if failed else 0)
