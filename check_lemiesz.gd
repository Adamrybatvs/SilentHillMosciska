# The team on the pitch (characters/lemiesz): eight men by day, nobody in the fog or at night, heads that follow the
# player, eyelids, a wall he cannot walk through; the banner, the table, the net.
# Godot --headless --fixed-fps 60 --path godot --script ../check_lemiesz.gd -- --shots= --no-story
extends SceneTree

var game: Node
var ok := true


func _initialize():
	run.call_deferred()


func expect(what: String, cond: bool) -> void:
	print(("ok    " if cond else "FAIL  ") + what)
	ok = ok and cond


func wait(seconds: float) -> void:
	for i in ceili(seconds * 60.0):
		await physics_frame
		await process_frame


func press(code: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		Input.parse_input_event(event)
		await wait(0.05)


## Every `next` exists and every node can be reached from one of the starts.
func check_graph(what: String, talk: Dictionary, roots: Array) -> void:
	var nodes: Dictionary = talk.get("nodes", {})
	var seen := {}
	var queue := roots.duplicate()
	var broken := []
	while not queue.is_empty():
		var id: String = queue.pop_back()
		if seen.has(id):
			continue
		if not nodes.has(id):
			broken.append(id)
			continue
		seen[id] = true
		for c: Dictionary in nodes[id].get("choices", []):
			if c.has("next"):
				queue.append(c.next)
	for id: String in nodes:
		for c: Dictionary in nodes[id].get("choices", []):
			if c.has("next") and not nodes.has(c.next):
				broken.append(c.next)
	expect("%s: %d of %d nodes reached, missing %s" % [what, seen.size(), nodes.size(), broken],
		broken.is_empty() and not nodes.is_empty() and seen.size() == nodes.size())


func read_json(path: String) -> Dictionary:
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	return data if data is Dictionary else {}


func check_texts(npc: Interactable) -> void:
	var fog := read_json("res://characters/awokado/fog.json")
	var lines := read_json("res://characters/awokado/lines.json")
	var mlody := read_json("res://characters/mlody/dialogue.json")
	check_graph("day talk", npc.TALK, [npc.TALK.start, "zakwasy"])
	check_graph("fog talk", fog, [fog.get("start", "start")])
	check_graph("Młody", mlody, [mlody.get("start", "start")])
	var keys := lines.keys()
	keys.sort()
	expect("night lines: the ten keys", keys == ["chodzi", "doliczony", "plecy_1", "plecy_2", "seria",
		"stoisz", "trafiony_1", "trafiony_2", "trafiony_3", "wstawaj"])
	var used := {}
	var named := true
	var count := 0
	for talk: Dictionary in [npc.TALK, fog]:
		for id: String in talk.get("nodes", {}):
			named = named and talk.nodes[id].get("voice", []) == ["voice/%s.mp3" % id]
			used[id] = true
			count += 1
	for id: String in lines:
		used[id] = true
		count += 1
	expect("a voice file for every node, %d names, none twice" % used.size(), named and used.size() == count)
	var silent := PackedStringArray()
	for id: String in used:
		if not ResourceLoader.exists("res://characters/awokado/voice/%s.mp3" % id):
			silent.append(id)
	for file: String in mlody.nodes.awokado.voice:
		if not ResourceLoader.exists("res://characters/mlody/" + file):
			silent.append(file)
	expect("every line is recorded; missing: %s" % ", ".join(silent), silent.is_empty())
	var voice: AudioStreamPlayer3D = npc.voice
	expect("his voice comes from the head", voice.is_inside_tree() and voice.unit_size == 4.0 and voice.max_distance == 25.0)


## After a night he speaks of it once, at the first talk by day.
func check_after_night(team: Node3D, player: Node, atmo: Node) -> void:
	var npc: Interactable = team.awokado
	var head: Node3D = team.people[2].head
	atmo.set_mode("night")
	await wait(0.2)
	atmo.set_mode("day")
	await wait(0.2)
	player.place(head.global_position + Vector3(-2.15, 0.1, 0), Vector3.RIGHT)
	await wait(0.25)
	for start: String in ["zakwasy", "zdjecie"]:
		await press(KEY_E)
		var box: DialogueBox = npc.dialogue
		expect("after the night the talk starts with " + start, is_instance_valid(box) and box.node_id == start)
		await press(KEY_ESCAPE)


func check_awokado(team: Node3D, player: Node, atmo: Node) -> void:
	var npc: Interactable = team.awokado
	var head: Node3D = team.people[2].head
	var eye := head.global_position + Vector3(-2.15, 0.1, 0)
	player.place(eye, Vector3.RIGHT)
	await wait(0.25)
	expect("Pan Awokado in focus from behind the front row", player.focus == npc and npc.tag.visible)
	for answer in ["ksywa", "koszulka"]:                 # keys 2 and 3
		await press(KEY_E)
		var box: DialogueBox = npc.dialogue
		expect("E opens Pan Awokado's conversation", is_instance_valid(box) and box.name_label.text == "Pan Awokado")
		if not is_instance_valid(box):
			return
		expect("he starts with the photograph", box.node_id == "zdjecie")
		expect("and is heard", npc.voice.playing and npc.voice.stream.resource_path.ends_with("/zdjecie.mp3"))
		await press(KEY_2 if answer == "ksywa" else KEY_3)
		expect("reply " + answer, box.node_id == answer and box.text_label.text == npc.TALK.nodes[answer].text)
		await press(KEY_ESCAPE)
		expect("control restored", player.is_physics_processing() and player.is_processing_unhandled_input())
	player.place(eye, team.people[3].head.global_position - eye)
	await wait(0.1)
	expect("the neighbouring player does not offer his dialogue", player.focus != npc)
	player.place(eye, Vector3.RIGHT)
	await wait(0.1)
	await press(KEY_E)
	atmo.set_mode("fog")
	await wait(0.2)
	expect("fog closes dialogue and hides prompt", not is_instance_valid(npc.dialogue) and player.focus != npc and player.is_physics_processing())
	atmo.set_mode("day")
	await wait(0.2)
	expect("can talk again in daylight", player.focus == npc)
	await press(KEY_E)
	expect("fog alone is not a night", is_instance_valid(npc.dialogue) and npc.dialogue.node_id == "zdjecie")
	await press(KEY_ESCAPE)


func run() -> void:
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await wait(1.0)
	var player: Node = game.player
	var team: Node3D = game.get_node("Lemiesz")
	var atmo: Node = game.get_node("Atmosphere")
	expect("eight men", team.people.size() == 8)
	var whole := true
	var size := 0
	for p in team.people:
		whole = whole and p.head != null and p.body != null and p.lids != null and p.head.material_override != null
		size += p.head.mesh.surface_get_array_len(0) + p.body.mesh.surface_get_array_len(0)
	expect("each with a body, a head and eyelids; %d vertices in all" % size, whole)
	expect("banner and table hang", team.get_node("Baner").visible and team.get_node("Tabela").visible)
	check_texts(team.awokado)
	await check_awokado(team, player, atmo)
	player.set_physics_process(false)
	player.set_process(false)
	var ends := []
	for z: float in [-19.4, -14.4]:                      # he comes close from the north, then from the south
		player.global_position = Vector3(250.4, 0.0, z)
		player.cam.global_position = Vector3(250.4, 1.65, z)
		await wait(4.0)
		ends.append(team.people.map(func(p: Dictionary) -> float: return p.yaw))
	var follow := 0
	for i in 8:
		if absf(ends[0][i] - ends[1][i]) > 0.9:
			follow += 1
	expect("all eight follow the camera: %d" % follow, follow == 8)
	player.cam.global_position = Vector3(235.0, 1.65, -16.9)
	await wait(4.0)
	var away: Array = team.people.map(func(p: Dictionary) -> float: return absf(p.yaw))
	expect("from afar they look at the phone: at most %.2f rad aside" % away.max(), away.max() < 0.45)
	var blinks := {}
	for i in 600:
		await process_frame
		for k in 8:
			if team.people[k].lids.visible:
				blinks[k] = true
	expect("they blink: %d" % blinks.size(), blinks.size() == 8)
	# he walks into them
	player.set_physics_process(true)
	player.set_process(true)
	player.global_position = Vector3(249.6, 0.1, -16.9)
	player.velocity = Vector3.ZERO
	await wait(0.3)
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(Vector3(249.0, 0.5, -16.0), Vector3(256.0, 0.5, -16.0), 1)
	var hit := space.intersect_ray(ray)
	expect("one cannot walk through them", not hit.is_empty() and team.is_ancestor_of(hit.collider))
	for m: String in ["fog", "night", "day"]:
		atmo.set_mode(m)
		await wait(0.5)
		hit = space.intersect_ray(ray)
		var there: bool = not hit.is_empty() and team.is_ancestor_of(hit.collider)
		expect("%s: %s" % [m, "they pose" if m == "day" else "nobody there"], team.crew.is_visible_in_tree() == (m == "day") and there == (m == "day"))
		expect("%s: the banner stays" % m, team.get_node("Baner").is_visible_in_tree())
	await check_after_night(team, player, atmo)
	game.queue_free()
	await process_frame
	await process_frame
	print("PASS" if ok else "FAIL")
	quit(0 if ok else 1)
