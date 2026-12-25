# Thursday to Sunday (godot/story/days.gd, days.json, table.gd, finale.gd), one part per run:
# Godot_console --headless --fixed-fps 60 --path godot --script ../check_days.gd -- --no-intro --part=words|thursday|friday|witness|saturday|last|sunday|ride|again|cost
# Every line on the screen must have its recording, played by whoever says it (watch()); one cannot hear it here.
# With --loaded the part begins from a saved game (story/save.gd) instead of living through the nights before it.
# Windowed, with --capture as well, it saves out/dni_*.png (add --resolution 1600x900).
extends SceneTree

var ok := true
var complete := false                 # set by the last line of a part: a script error ends it without a word
var game: Node3D
var story: Node
var days: Node
var player: Node
var gear: Node
var S: Dictionary
var heard := {}                       # recordings that were played, and by which player
var mute := {}                        # lines without one


func _initialize() -> void:
	run.call_deferred()


func expect(condition: bool, description: String) -> void:
	print("OK    " if condition else "FAIL  ", description)
	ok = ok and condition


func shot(label: String) -> void:
	if "--capture" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://../out/dni_" + label + ".png")


func wait(seconds: float) -> void:
	await create_timer(seconds).timeout


## Until `test` is true; false if that takes longer than `limit` seconds.
func until(test: Callable, limit: float) -> bool:
	var end := Time.get_ticks_msec() + int(limit * 30000)
	var t := 0.0
	while not test.call():
		await process_frame
		t += root.get_process_delta_time()
		if t > limit or Time.get_ticks_msec() > end:
			return false
	return true


## Every frame: does the line on the screen come with its recording?
func watch() -> void:
	var b := box()
	if b and b.data.has("nodes") and (b.data.has("done") or b.data["nodes"][b.node_id].has("voice")):
		var files: Array = b.data["nodes"][b.node_id].get("voice", [])
		if b.mouth and b.mouth.stream and files.any(func(f: String) -> bool: return f.get_file() == b.mouth.stream.resource_path.get_file()):
			heard[b.mouth.stream.resource_path.get_file()] = String(b.mouth.get_path()).trim_prefix("/root/Main/")
		else:
			mute[b.node_id] = b.text_label.text
	if is_instance_valid(days) and days.caption.left > 0.0:
		if days.caption.mouth:
			heard[days.caption.mouth.stream.resource_path.get_file()] = String(days.caption.mouth.get_path()).trim_prefix("/root/Main/")
		elif not days.caption.label.text.begins_with("Mikuś"):          # his is played by mikus.gd
			mute[days.caption.label.text] = ""


func press(key: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = down
		Input.parse_input_event(event)
		await process_frame
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func hold(key: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = down
	Input.parse_input_event(event)


func box() -> DialogueBox:
	for m in get_nodes_in_group("modal"):
		if m is DialogueBox and not m.is_queued_for_deletion():
			return m
	return null


func at_node() -> String:
	return box().node_id if box() else ""


## Presses the number keys that lead through these nodes. A deed is given as "do:name" or "do:kup:thing".
func answer(path: Array) -> bool:
	for step: String in path:
		var b := box()
		if b == null:
			print("      no conversation at step ", step)
			return false
		var choices: Array = b.data["nodes"][b.node_id].get("choices", [])
		var pick := -1
		for i in choices.size():
			var c: Dictionary = choices[i]
			if step.begins_with("do:"):
				var parts := step.split(":")
				if c.get("do", "") == parts[1] and (parts.size() < 3 or c.get("what", "") == parts[2]):
					pick = i
			elif c.get("next") == step:
				pick = i
		if pick < 0:
			print("      %s does not lead to %s" % [b.node_id, step])
			return false
		await press(KEY_1 + pick)
	return true


## Stands `far` metres from someone, on the side he faces, and presses E.
func address(npc: Node3D, front: Vector3, far := 1.6) -> bool:
	var at: Vector3 = npc.global_position
	var eye := at + front.normalized() * far + Vector3.UP * 1.65
	player.place(eye, at + Vector3.UP * 1.5 - eye)
	await wait(0.5)
	await press(KEY_E)
	if npc.dialogue == null:
		print("      E went to %s, state %s" % [game.get_children().filter(func(n): return n.get("dialogue") != null).map(func(n): return n.name), npc.state])
	return npc.dialogue != null


## Wednesday is over and `n` more days have gone by.
func jump(n: int) -> void:
	if loaded():
		expect(await until(func(): return story.days != null and not story.busy, 12.0), "day %d, loaded" % (n + 1))
		days = story.days
		S = days.Stage
		expect(days.number == n and story.first_fog == null, "that is the one")
		return
	story.first_fog.queue_free()
	if story.has_node("Hangover"):
		story.get_node("Hangover").elapsed = 1000.0         # it opens his eyes itself when it ends
	story._first_evening()
	days = story.days
	S = days.Stage
	for i in n:
		days.dawn()
	if n > 0:
		player.inventory.append(days.WINE)
	story.siren.stop()
	game.get_node("Atmosphere").set_mode("night")
	story._dawn()
	expect(await until(func(): return not story.busy, 12.0), "day %d" % (n + 1))


func loaded() -> bool:
	return "--loaded" in OS.get_cmdline_user_args()


## From the siren to the night.
func dusk() -> void:
	expect(await until(func(): return story.phase == "fog", 5.0), "the siren brings the fog")
	expect(story.left > 115.0 and story.left < 145.0, "about two minutes of it (%.0f s)" % story.left)
	await wait(0.6)
	expect(story.objective.visible and story.objective.text.contains("Zaraz noc"), "he is told to get ready")
	story.left = 0.1
	expect(await until(func(): return story.phase == "night", 12.0), "night")
	await until(func(): return not story.busy, 6.0)


func bar_texts() -> void:
	await process_frame                                     # the label takes the size of its new text
	await process_frame
	var over := Rect2(story.objective.get_global_rect())
	expect(root.get_visible_rect().encloses(over), "the objective fits the screen: %s in %s" % [over, root.get_visible_rect().size])


func run() -> void:
	seed(5)
	if DisplayServer.get_name() == "headless":
		root.size = Vector2i(1600, 900)                       # it has 64 x 64 otherwise
	var part := "words"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--part="):
			part = a.trim_prefix("--part=")
	if loaded():
		var n: int = {"thursday": 0, "friday": 1, "witness": 1, "saturday": 2, "last": 2, "sunday": 3, "ride": 3, "again": 3}[part]
		preload("res://story/save.gd").waiting = {"day": n, "at": [0.0, 0.3, 9.0], "turn": 0.0, "knows": false, "score": 12, "crossings": 1,
				"inventory": ["Mój telefon"] + (["Mgła z Mościsk"] if n in [1, 2] else []), "said": []}
	if part == "again":                        # as the game itself does it: the last screen loads the scene anew
		change_scene_to_file("res://main.tscn")
		await until(func(): return current_scene != null and current_scene.is_node_ready(), 5.0)
		game = current_scene
	else:
		game = load("res://main.tscn").instantiate()
		root.add_child(game)
	story = game.get_node("Outbreak")
	player = game.player
	gear = game.gear
	await wait(0.2)
	process_frame.connect(watch)
	await call(part)
	process_frame.disconnect(watch)
	expect(complete, "the part ran to its end")
	expect(mute.is_empty(), "every line of it is spoken (%d recordings) %s" % [heard.size(), mute if not mute.is_empty() else ""])
	for take: String in heard:
		print("      heard %-22s from %s" % [take, heard[take]])
	print("days (%s): " % part, "all ok" if ok else "FAILED")
	quit(0 if ok else 1)


# ---------------------------------------------------------------- the texts
func words() -> void:
	var texts: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://story/days.json"))
	for day: String in texts:
		for who: String in texts[day]:
			if not texts[day][who] is Dictionary or not texts[day][who].has("nodes"):
				continue
			var nodes: Dictionary = texts[day][who]["nodes"]
			var starts := ["start"]
			if day == "Czwartek":
				starts = ["start", "przypomnij"] if who == "Stasiu" else ["suszy", "flaszka"]
			elif day == "Piątek":
				starts = {"Krzychu": ["obrazony"], "Stasiu": ["start", "ide"], "Walker": ["start", "czekam"], "Mlody": ["start", "lece"], "Stół": ["start"]}[who]
			var seen := {}
			var todo := starts.duplicate()
			var broken := []
			while not todo.is_empty():
				var id: String = todo.pop_back()
				if seen.has(id):
					continue
				seen[id] = true
				if not nodes.has(id):
					broken.append(id)
					continue
				for c: Dictionary in nodes[id].get("choices", []):
					if c["next"] != null:
						todo.append(c["next"])
			var dead := nodes.keys().filter(func(id: String) -> bool: return not nodes[id].get("end", false) and nodes[id].get("choices", []).is_empty())
			expect(broken.is_empty() and seen.size() == nodes.size() and dead.is_empty(), "%s, %s: %d nodes, all reachable, none a dead end" % [day, who, nodes.size()])
	# What has been recorded, and what the texts and the code ask for.
	var there := {}
	for take: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://story/days_voices.json"))["lines"]:
		there["res://" + take["file"]] = false
	there["res://story/klatwa_koniec.wav"] = false
	var wanted := ["res://story/klatwa.wav", "res://story/nd_bilet.mp3", "res://story/nd_kierowca.mp3", "res://characters/mikus/ty.mp3",
			"res://characters/krzychu/so_leziesz.mp3", "res://characters/halinka/voice/kup_mgla.mp3"]
	for own: String in ["sr_brzeczy", "sr_chiny", "sr_petla", "sr_ladowanie", "sr_bez_znicza", "sr_naladowany", "pt_szklanka", "nd_piechota", "nd_drobne"]:
		wanted.append("res://characters/player/voice/%s.mp3" % own)
	var folders := {"Krzychu": "krzychu", "Stasiu": "stasiu", "Walker": "jacek", "Mlody": "mlody", "Stół": "", "Północ": ""}
	var takes := {"Ty": "player/voice"}
	takes.merge(load("res://story/days.gd").TAKES)
	var all: Dictionary = texts.duplicate()
	all["Środa"] = JSON.parse_string(FileAccess.get_file_as_string("res://story/fog.json"))
	for day: String in all:
		for who: String in all[day]:
			if folders.has(who):
				for node: Dictionary in all[day][who]["nodes"].values():
					wanted.append("res://characters".path_join(folders[who]).path_join(node.get("voice", ["none for: " + node["text"]])[0]).simplify_path())
		for line: Array in all[day].get("po", []):
			wanted.append("res://characters/%s/%s.mp3" % [takes[line[0]], line[2]])
		for line: Array in all[day].get("przy stole", []):
			wanted.append("res://characters/%s/%s.mp3" % [takes[line[1]], line[3]])
	var gone := wanted.filter(func(f: String) -> bool: return not ResourceLoader.exists(f) or not there.has(f))
	for f: String in wanted:
		there[f] = true
	expect(gone.is_empty() and wanted.size() == 86, "%d lines, each with its recording %s" % [wanted.size(), gone])
	expect(there.values().all(func(used: bool) -> bool: return used), "none recorded for nothing %s" % [there.keys().filter(func(f: String) -> bool: return not there[f])])
	complete = true


# ---------------------------------------------------------------- Thursday
func thursday() -> void:
	await jump(0)
	var krzychu: Node3D = game.get_node("Krzychu")
	var stasiu: Node3D = game.get_node("Stasiu")
	expect(story.chapter == story.Chapter.DAY and story.phase == "day" and story.left == INF, "the day has no timer")
	expect(story.note.text.begins_with("Czwartek"), "it says which day it is")
	expect(story.objective.visible and story.objective.text.begins_with("CZWARTEK") and not game.get_node("Hud/Controls").visible, story.objective.text.replace("\n", " | "))
	await bar_texts()
	expect(game.get_node("Spiders").night == 2, "the next night is the second")
	await press(KEY_N)
	await press(KEY_T)
	expect(story.atmo.mode == "day", "no shortcuts through the story")
	expect(stasiu.state == "post" and stasiu.waves and Vector2(stasiu.position.x, stasiu.position.z).distance_to(days.BY_SHELTER) < 0.1, "Stasiu beckons by the shelter")
	player.place(Vector3(-88.4, 1.77, 21.4), stasiu.global_position + Vector3.UP * 1.2 - Vector3(-88.4, 1.77, 21.4))
	await wait(1.0)
	await shot("1_czwartek_stasiu")

	var front := Vector3(0.5, 0, -1)
	expect(await address(krzychu, Vector3(0, 0, 1)) and at_node() == "suszy", "Krzychu is not drinking today")
	await answer(["po_trzezwemu"])
	await press(KEY_ESCAPE)
	expect(days.stage == S.ADVICE, "and knows nothing of any conditions")
	player.place(stasiu.global_position + stasiu.global_basis.z * 2.0 + Vector3.UP * 1.65, -stasiu.global_basis.z)
	expect(await until(func(): return stasiu.can_talk, 4.0), "Stasiu turns round to who comes from behind")
	expect(await address(stasiu, front) and at_node() == "start", "Stasiu talks")
	await answer(["noc", "brat"])
	await press(KEY_ESCAPE)
	expect(days.stage == S.ADVICE and not gear.extra.has(days.WINE), "broken off: nothing yet")
	expect(await address(stasiu, front) and at_node() == "brat", "he goes on where he stopped")
	await answer(["warunki", "winny", "flaszka"])
	await shot("2_czwartek_flaszka")
	await press(KEY_E)
	await press(KEY_E)
	expect(days.stage == S.SHOP and gear.extra.has(days.WINE) and box() == null, "to the shop")
	expect(story.objective.text.contains("5 zł") and story.objective.text.contains("W kieszeni: 0 zł"), story.objective.text.replace("\n", " | "))
	await bar_texts()
	expect(await until(func(): return stasiu.state in ["walk", "stopped"], 2.0), "Stasiu goes back to his brother")

	# Not a bottle in the whole village, and no money: more turn up by the shop.
	for b in gear.bottles.values():
		b.queue_free()
	gear.bottles.clear()
	await wait(1.0)
	expect(gear.bottles.size() >= days.PRICE, "bottles for who has none left (%d)" % gear.bottles.size())
	for i in 4:
		player.inventory.append(gear.COIN)
	player.inventory.append(gear.BOTTLE)
	var halinka: Node3D = game.get_node("Halinka")
	var counter := Vector3(-175.0, 1.77, 13.7)
	player.place(counter, halinka.global_position + Vector3.UP * 1.5 - counter)
	await wait(0.5)
	await press(KEY_E)
	expect(await answer(["do:towar", "do:kup:" + days.WINE]) and at_node() == "na_zeszyt", "four zlotys are not enough")
	await press(KEY_ESCAPE)
	await wait(0.4)
	await press(KEY_E)
	expect(await answer(["do:kaucja", "do:towar"]), "one more for the bottle")
	await shot("3_czwartek_sklep")
	expect(await answer(["do:kup:" + days.WINE]) and at_node() == "kup_mgla" and player.inventory.has(days.WINE) and not player.inventory.has(gear.COIN), "the last one is his")
	expect(await answer(["do:towar"]) and not box().data["nodes"]["towar"]["choices"].any(func(c): return c.get("what") == days.WINE), "and there is no other")
	await press(KEY_ESCAPE)
	await wait(0.7)
	expect(days.stage == S.WINE and story.objective.text.contains("Zanieś"), "to Krzychu")

	stasiu.voice.stop()                        # he waits until he has finished speaking, but here the clock runs faster than the sound
	expect(await until(func(): return stasiu.state in ["stand", "scene"], 60.0) and stasiu.position.distance_to(krzychu.position) < 4.0, "Stasiu is home (%s, %.1f m from Krzychu)" % [stasiu.state, stasiu.position.distance_to(krzychu.position)])
	expect(await address(krzychu, Vector3(0, 0, 1)) and at_node() == "flaszka", "he can smell it")
	await press(KEY_ESCAPE)
	expect(days.stage == S.WINE and story.chapter == story.Chapter.DAY, "broken off: no curse")
	await address(krzychu, Vector3(0, 0, 1))
	await answer(["swiety", "klatwa"])
	await wait(3.0)
	expect(not story.siren.playing and box().spoken > 0.0, "he may finish the sentence")
	expect(await until(func(): return story.siren.playing, 6.0) and box().spoken <= 0.0, "the siren answers")
	await shot("4_czwartek_klatwa")
	expect(await until(func(): return days.caption.left > 0.0 and days.caption.label.text.contains("Nie odbiera"), 12.0) and box() == null, "he tries to take it back")
	await dusk()
	expect(days.caption.label.text.contains("Robactwo"), "the player has understood")
	expect(game.get_node("Spiders").night == 2 and story.clock.visible and story.clock.text.begins_with("DO ŚWITU"), "the second night")
	expect(story.note.text == story.NIGHT_NOTES[1], "it says so")
	expect(get_nodes_in_group("centipedes").all(func(c): return c.visible) and not get_nodes_in_group("storks").any(func(c): return c.is_physics_processing()), "with the centipedes")
	expect(not story.objective.visible and game.get_node("Hud/Controls").visible, "only the keys on the screen")
	expect(player.inventory.has(days.WINE), "the bottle is still his")
	story.restart_night()
	expect(absf(story.left - story.night_time) < 0.1 and days.number == 0, "GAME OVER: the same night again")
	story.left = 0.1
	expect(await until(func(): return days.number == 1 and not story.busy, 12.0), "dawn")
	expect(story.note.text.begins_with("Piątek") and days.stage == S.CREW and game.get_node("Spiders").night == 3, "Friday")
	complete = true


# ---------------------------------------------------------------- Friday
func friday() -> void:
	await jump(1)
	var krzychu: Node3D = game.get_node("Krzychu")
	var stasiu: Node3D = game.get_node("Stasiu")
	var jacek: Node3D = game.walker
	var mlody: Node3D = game.get_node("Mlody")
	var table: Node3D = days.table
	expect(is_instance_valid(table) and not table.spot.enabled and not table.lantern.visible, "the table is there, nobody at it")
	expect(["Jacek", "Stasiu", "Młody"].all(func(w): return story.objective.text.contains(w)), story.objective.text.replace("\n", " | "))
	await bar_texts()
	var over: Vector3 = table.global_position + Vector3(0.4, 1.75, 1.5)
	player.place(over, table.global_position + Vector3(0, 0.6, 0) - over)
	await wait(0.6)
	await shot("5_piatek_stol")
	player.place(table.global_position + Vector3(0, 1.67, 3.0), Vector3(0, 0, -1))
	hold(KEY_W, true)
	await wait(2.0)
	hold(KEY_W, false)
	expect(player.global_position.z > table.global_position.z + 0.5, "he cannot walk through it (%.2f m from the middle)" % (player.global_position.z - table.global_position.z))

	expect(jacek.state == "stand" and await address(jacek, -jacek.global_basis.z) and at_node() == "start", "Jacek at his fence")
	await answer(["ekipa"])
	await press(KEY_E)
	await press(KEY_E)
	expect(days.invited == ["Walker"] and not story.objective.text.contains("Jacek (") , "one")
	expect(await until(func(): return jacek.state == "post", 12.0), "he walks to the table")
	await wait(1.5)
	expect(jacek.sits and absf(jacek.parts["body"].position.y - jacek.SEAT) < 0.03, "and sits down")

	expect(await address(krzychu, Vector3(0, 0, 1)) and at_node() == "obrazony", "Krzychu does not want to talk")
	await press(KEY_ESCAPE)
	expect(await until(func(): return stasiu.state in ["stand", "scene", "stopped"], 20.0) and await address(stasiu, -stasiu.global_basis.z) and at_node() == "start", "Stasiu (%s, %s)" % [stasiu.state, stasiu.position])
	await answer(["krzychu"])
	await press(KEY_ESCAPE)
	expect(days.invited.size() == 2 and stasiu.state in ["to_post", "stopped"], "two; he sets out")
	await wait(3.0)
	expect(stasiu.state in ["to_post", "stopped"], "on foot, as long as somebody looks")
	expect(krzychu.at == "mouth", "Krzychu stays, too")
	var lad: Vector3 = mlody.actor.global_position
	player.place(lad + Vector3(0.6, 1.65, 2.0), Vector3(-0.6, -0.2, -2.0))
	await wait(0.6)
	await press(KEY_E)
	expect(at_node() == "start" and await answer(["siedziec", "prosi", "reka"]), "Młody lets himself be provoked (%s, %s)" % [mlody.state, at_node()])
	await press(KEY_ESCAPE)
	expect(days.invited.size() == 3 and story.objective.text.contains("Wszyscy idą"), story.objective.text.replace("\n", " | "))
	# he looks away
	player.place(Vector3(-150, 1.7, 12.0), Vector3(-1, 0, 0))
	expect(await until(func(): return days.stage == S.TABLE, 4.0), "all three are at the table")
	expect(krzychu.at == "lane", "and Krzychu happens to be in the lane")
	expect(table.spot.enabled and not jacek.has_meta("dialogue_override"), "it can begin")
	var eye: Vector3 = table.global_position + Vector3(0.1, 1.67, 1.45)
	player.place(table.global_position + Vector3(0.5, 1.67, 4.4), Vector3(-0.1, -0.12, -1))
	await wait(1.5)
	await shot("6_piatek_ekipa")
	player.place(eye, table.global_position + Vector3(0, 0.8, 0) - eye)
	await wait(0.6)
	expect(player.focus == table.spot and not jacek.can_talk and not stasiu.can_talk and not mlody.can_talk, "E sits down with them")
	await press(KEY_E)
	expect(at_node() == "start" and box().name_label.text == "Jacek", "Jacek opens")
	await answer(["korek"])
	expect(is_instance_valid(table.bottle) and player.inventory.has(days.WINE), "the bottle is on the table")
	await wait(0.3)
	expect(krzychu.state == "walk" and krzychu.at == "table", "and Krzychu comes at once")
	await answer(["jacek", "mlody", "stasiu"])
	await press(KEY_ESCAPE)
	expect(days.stage == S.TABLE and box() == null, "left halfway")
	expect(await until(func(): return krzychu.state != "walk", 15.0) and krzychu.position.distance_to(table.position + Vector3(0, 0, -1.3)) < 0.4, "he is there")
	player.place(eye, table.global_position + Vector3(0, 0.95, -0.6) - eye)
	await wait(0.6)
	await press(KEY_E)
	expect(at_node() == "stasiu" and box().name_label.text == "Stasiu", "they go on where they stopped")
	await answer(["krzychu"])
	await wait(0.5)
	await shot("7_piatek_klotnia")
	await answer(["dzieciak", "bociek", "bocian"])
	expect(await until(func(): return story.siren.playing, 8.0), "the stork, and the siren")
	await wait(0.4)
	await shot("8_piatek_bocian")
	await dusk()
	expect(not is_instance_valid(table.bottle) and player.inventory.has(days.WINE), "he has taken the bottle along")
	expect(game.get_node("Spiders").night == 3 and get_nodes_in_group("storks").any(func(c): return c.is_physics_processing()), "the third night, with storks")
	expect(jacek.state != "post" and mlody.state != "post" and stasiu.state != "post" and krzychu.at != "table", "they have gone home")
	expect(not jacek.has_meta("no_talk") and not mlody.has_meta("no_talk"), "and are their own men again")
	expect(table.lantern.visible, "the lantern burns")
	expect(days.stage == S.WITNESS and story.objective.text.contains("[Q]"), story.objective.text.replace("\n", " | "))
	complete = true


# ---------------------------------------------------------------- Mikuś
func witness() -> void:
	await jump(1)
	days.stage = S.DUSK
	story.curse()
	story.change_left = 0.05
	await until(func(): return story.phase == "fog", 5.0)
	story.left = 0.1
	expect(await until(func(): return story.phase == "night" and not story.busy, 14.0) and days.stage == S.WITNESS, "the third night")
	var mikus: Node3D = game.get_node("Mikus")
	var pack: Node = game.get_node("Spiders")
	pack.process_mode = Node.PROCESS_MODE_DISABLED      # one thing at a time
	for beast in get_nodes_in_group("centipedes") + get_nodes_in_group("storks"):
		beast.process_mode = Node.PROCESS_MODE_DISABLED
	var atmo: Node = game.get_node("Atmosphere")
	player.place(Vector3(-30, 1.67, 11.0), Vector3(1, 0, 0))
	expect(await until(func(): return mikus.state == "watch", 40.0), "he comes, %.1f m away" % mikus.global_position.distance_to(player.global_position))
	if not atmo.torch_on:
		atmo.torch_on = true
		atmo.set_flashlight(true)
	var look: Vector3 = mikus.global_position + Vector3.UP * 0.8 - (player.global_position + Vector3.UP * 1.65)
	player.place(player.global_position + Vector3.UP * 1.67, look)
	await wait(0.3)
	await shot("9_noc_mikus_latarka")
	expect(await until(func(): return mikus.state in ["scream", "run"], 3.0) and not days.knows, "the torch drives him off")
	atmo.torch_on = false
	atmo.set_flashlight(false)
	expect(await until(func(): return mikus.state == "gone", 20.0), "he is gone")
	expect(await until(func(): return mikus.state == "watch", 40.0), "and comes back soon")
	expect(await until(func(): return mikus.voice.playing, 8.0), "one can hear where he is")
	# walking up to him in the dark
	var steps := 0
	while mikus.state == "watch" and steps < 900:
		steps += 1
		var to: Vector3 = mikus.global_position - player.global_position
		to.y = 0.0
		player.place(player.global_position + Vector3.UP * 1.67 + to.normalized() * 0.03, to)
		await process_frame
	expect(mikus.state == "tell" and days.knows, "he lets him come up to %.1f m" % mikus.global_position.distance_to(player.global_position))
	expect(days.caption.label.text.ends_with("Ty.") and mikus.voice.stream.resource_path.ends_with("ty.mp3") and mikus.voice.playing, days.caption.label.text)
	await wait(0.8)
	await shot("10_noc_mikus_ty")
	expect(await until(func(): return days.caption.label.text.contains("Szklanka"), 8.0), days.caption.label.text)
	expect(mikus.state == "gone" and not mikus.on_told.is_valid() and not story.objective.visible, "that was all he wanted")
	story.left = 0.1
	expect(await until(func(): return days.number == 2 and not story.busy, 12.0), "Saturday")
	expect(story.objective.text.contains("To ty rozlałeś"), story.objective.text.replace("\n", " | "))
	expect(mikus.state == "gone" and game.get_node("Spiders").night == 4, "the last night ahead")
	complete = true


# ---------------------------------------------------------------- Saturday
func saturday() -> void:
	await jump(2)
	var krzychu: Node3D = game.get_node("Krzychu")
	expect(story.objective.text.contains("przy czyjej ręce"), story.objective.text.replace("\n", " | "))
	await bar_texts()
	# The debug switch: a night by day, and a GAME OVER in it, change nothing.
	game.get_node("Atmosphere").set_mode("night")
	await wait(0.3)
	story.restart_night()
	game.get_node("Atmosphere").set_mode("day")
	await wait(0.3)
	expect(days.stage == S.CONFESS and story.chapter == story.Chapter.DAY and story.left == INF, "a night switched on by hand leaves the story alone")
	expect(await address(krzychu, Vector3(0, 0, 1)) and await answer(["jacek", "stasiu", "mlody"]), "he may accuse everybody")
	await press(KEY_ESCAPE)
	expect(days.stage == S.CONFESS, "it does not help")
	expect(await address(krzychu, Vector3(0, 0, 1)) and at_node() == "mlody" and await answer(["ja", "cisza", "stol", "wybacza"]), "it was he")
	await shot("11_sobota_wybacza")
	expect(await until(func(): return story.siren.playing, 10.0), "forgiven, and the siren")
	await dusk()
	await at_last_table()
	complete = true


func at_last_table() -> void:
	var krzychu: Node3D = game.get_node("Krzychu")
	var table: Node3D = days.table
	expect(game.get_node("Spiders").night == 4 and story.note.text == days.day["noc"], "the fourth night")
	expect(["Stasiu", "Walker", "Mlody"].all(func(w): return game.get_node(w).state == "post") and krzychu.at == "table", "the company is at the table")
	expect(story.clock.text.begins_with("DO 23:59") and days.stage == S.POUR, story.clock.text)
	var before: float = story.left
	await wait(1.0)
	expect(story.left == before and absf(before - days.HOLD) < 0.1, "the clock waits for the bottle")
	var eye: Vector3 = table.global_position + Vector3(0.1, 1.67, 1.6)
	player.place(eye, table.global_position + Vector3(0, 0.8, 0) - eye)
	await wait(0.5)
	# On her way home Marysia passes here, and then the E key is hers.
	var marysia: Node3D = game.get_node("Marysia")
	await until(func(): return marysia.global_position.distance_to(player.global_position) > 5.0, 60.0)
	await wait(0.2)
	expect(player.focus == table.spot, "within reach: " + table.spot.prompt)
	await press(KEY_E)
	expect(days.stage == S.DRINK and is_instance_valid(table.bottle) and not player.inventory.has(days.WINE), "poured")
	player.place(table.global_position + Vector3(0.7, 1.67, 4.6), Vector3(-0.15, -0.1, -1))
	await wait(1.2)
	expect(story.left < before - 0.5 and days.caption.label.text.contains("Po pijaku"), days.caption.label.text)
	await shot("12_sobota_noc")
	player.place(table.global_position + Vector3(2.0, 1.7, 12.0), Vector3(0, 0, -1))
	await wait(0.2)
	before = story.left
	await wait(1.0)
	expect(story.left == before and story.objective.text.contains("zegar stoi") and days.caption.label.text.contains("lustra"), story.objective.text.replace("\n", " | "))
	player.place(table.global_position + Vector3(0.7, 1.67, 4.6), Vector3(-0.15, -0.1, -1))
	await wait(1.0)
	expect(story.left < before and story.objective.text.contains("Trzymaj się stołu"), "back: it runs again")


# ---------------------------------------------------------------- 23:59
func last() -> void:
	await jump(2)
	days.stage = S.DUSK
	story.curse()
	story.change_left = 0.05
	await until(func(): return story.phase == "fog", 5.0)
	story.left = 0.1
	expect(await until(func(): return story.phase == "night" and not story.busy, 14.0), "the last night")
	await at_last_table()
	var table: Node3D = days.table
	var sanity: Node = game.get_node("Sanity")
	sanity.madness = 100.0
	sanity._game_over()
	await create_timer(4.0).timeout
	sanity.restart()
	await wait(0.4)
	expect(days.stage == S.POUR and player.inventory.count(days.WINE) == 1 and not is_instance_valid(table.bottle) and story.left == days.HOLD, "GAME OVER: the night from the start, the bottle in the bag")
	expect(player.global_position.distance_to(table.global_position) < 7.0, "he comes to by the table (%.1f m)" % player.global_position.distance_to(table.global_position))
	var eye: Vector3 = table.global_position + Vector3(0.1, 1.67, 1.6)
	player.place(eye, table.global_position + Vector3(0, 0.8, 0) - eye)
	await wait(0.5)
	await press(KEY_E)
	expect(days.stage == S.DRINK, "poured again")
	# Młody hits what comes near him.
	var pack: Node = game.get_node("Spiders")
	var mlody: Node3D = game.get_node("Mlody")
	var victim: Node3D = pack.spiders[0]
	victim.global_position = mlody.actor.global_position + Vector3(1.4, 0.0, 0.9)
	days.shovel_left = 0.0
	var dead: int = pack.score
	expect(await until(func(): return mlody.blow >= 0.0, 3.0), "Młody swings his shovel")
	await wait(0.3)
	await shot("13_sobota_szpadel")
	expect(await until(func(): return pack.score > dead or victim.state in ["crushed", "gone", "off"], 3.0), "and hits (%s)" % victim.state)
	story.left = 0.2
	expect(await until(func(): return at_node() == "start", 20.0), "23:59: Stasiu asks")
	expect(days._monsters().all(func(b): return b.process_mode == Node.PROCESS_MODE_DISABLED), "everything has stopped")
	expect(not game.get_node("Atmosphere").torch_on and table.lantern.visible, "only the lantern burns")
	await wait(0.8)
	await shot("14_2359")
	await press(KEY_ESCAPE)
	expect(await until(func(): return at_node() == "start", 2.0), "there is no running away now")
	await answer(["odwolanie"])
	await wait(0.5)
	expect(at_node() == "odwolanie", "Krzychu takes it back")
	await press(KEY_E)
	await press(KEY_E)
	await wait(1.4)
	await shot("26_z_ziemi")
	await wait(0.6)
	var high: float = days._monsters().filter(func(b): return b.visible).map(func(b): return b.global_position.y).max()
	expect(high > 5.0, "they go up to heaven (%.0f m)" % high)
	await shot("15_wniebowziecie")
	expect(await until(func(): return days.number == 3 and not story.busy, 20.0), "Sunday")
	expect(story.note.text.begins_with("Niedziela") and story.phase == "day" and is_instance_valid(days.bus), "with a bus")
	expect(not days._monsters().any(func(b): return b.visible) and days._monsters().all(func(b): return b.process_mode != Node.PROCESS_MODE_DISABLED), "and no monsters")
	expect(player.is_physics_processing() and player.is_processing_unhandled_input(), "he can walk")
	complete = true


# ---------------------------------------------------------------- Sunday
func sunday() -> void:
	await jump(3)
	var bus: Node3D = days.bus
	expect(story.objective.text.contains("Autobus stoi"), story.objective.text.replace("\n", " | "))
	await bar_texts()
	expect(bus.boards.size() == 2 and bus.boards[0].text.contains("WARSZAWA"), bus.boards[0].text)
	player.place(Vector3(-84.0, 1.75, 21.5), Vector3(-0.55, -0.06, -0.62))
	await wait(1.0)
	await shot("16_niedziela")
	player.place(Vector3(-80.0, 1.75, 11.5), Vector3(-1.0, 0.03, 0.25))
	await wait(0.3)
	await shot("17_niedziela_tablica")
	for who: String in ["Krzychu", "Stasiu", "Walker", "Mlody"]:
		var npc: Node = game.get_node(who)
		var at: Vector3 = npc.actor.global_position if who == "Mlody" else npc.global_position
		var eye := at + Vector3(0.1, 1.65, -1.5)
		player.place(eye, at + Vector3.UP * 1.5 - eye)
		await wait(0.6)
		await press(KEY_E)
		expect(box() != null and box().text_label.text == days.day[who]["nodes"]["start"]["text"], "%s says goodbye" % who)
		await press(KEY_ESCAPE)
	player.place(Vector3(286, 1.65, 0), Vector3.RIGHT)
	await wait(2.0)
	expect(player.position.x > 240 and story.note.text.contains("na piechotę"), "the village lets him go, he does not want to walk")
	expect(story.note_voice.playing and story.note_voice.stream.resource_path.ends_with("nd_piechota.mp3"), "and says so")
	complete = true


func ride() -> void:
	await jump(3)
	var bus: Node3D = days.bus
	var eye := Vector3(-87.88, 1.72, 16.6)
	player.place(eye, days.DOOR - eye)
	await wait(0.5)
	expect(player.focus == days.door, "the door: " + days.door.prompt)
	await press(KEY_E)
	expect(await until(func(): return days.has_node("finale") or days.get_children().any(func(n): return n.has_method("_turn_board")), 1.0), "on board")
	var finale: Node = days.get_children().filter(func(n): return n.has_method("_turn_board"))[0]
	expect(finale.camera.current and not story.objective.visible and not player.is_physics_processing(), "the ride")
	for cue: Array in [[1.6, "18_bilet"], [3.0, "19_drobne"], [6.2, "20_krzychu"], [10.5, "21_warszawa"], [11.9, "22_klapki"], [14.2, "23_pekin"], [16.6, "24_odjazd"], [24.2, "25_koniec"]]:
		await until(func(): return finale.elapsed >= cue[0], 12.0)
		var left: float = finale.bus.position.x
		print("      %.1f s: bus x %.1f, board %s, \"%s\"" % [finale.elapsed, left, bus.boards[1].text, finale.line.text])
		if cue[0] in [1.6, 3.0, 14.2]:
			heard[finale.talk.stream.resource_path.get_file()] = "the bus"
			expect(finale.talk.stream.resource_path.ends_with({1.6: "nd_bilet.mp3", 3.0: "nd_drobne.mp3", 14.2: "nd_kierowca.mp3"}[cue[0]]), finale.line.text)
		if cue[0] == 6.2:
			expect(game.get_node("Krzychu").wave_time < 5.0 and finale.line.text.contains("Do Chin"), "Krzychu waves")
		await shot(cue[1])
	expect(bus.boards.all(func(b): return b.text == "17   PEKIN"), bus.boards[0].text)
	expect(finale.card.get_child(3).modulate.a > 0.9, "the end")
	expect(not loaded() or finale.card.get_child(2).text.contains("12"), "it counts the spiders: " + finale.card.get_child(2).text)
	await press(KEY_ENTER)
	expect(current_scene == null, "Enter would load the scene again (there is none to load in this check)")
	complete = true




## Enter after the end.
func again() -> void:
	await jump(3)
	days._board(player)
	var finale: Node = days.get_children().filter(func(n): return n.has_method("_turn_board"))[0]
	await wait(1.0)
	await press(KEY_SPACE)
	await wait(0.3)
	expect(finale.elapsed >= finale.TITLE, "Space skips the ride")
	await press(KEY_ENTER)
	expect(current_scene == game, "Enter waits until the end card can be read")
	await wait(3.0)
	await press(KEY_ENTER)
	expect(await until(func(): return current_scene != null and is_instance_valid(current_scene) and current_scene.is_node_ready() \
			and current_scene.has_node("Outbreak") and not is_instance_valid(finale), 20.0), "Enter loads the game anew")
	await wait(1.0)
	var fresh: Node = current_scene.get_node("Outbreak")
	expect(fresh != story and fresh.days == null and fresh.chapter == fresh.Chapter.FOG and not paused, "and it starts from the beginning (here from Wednesday, --no-intro)")
	complete = true


# ---------------------------------------------------------------- the cost of the table (windowed, 2560x1440)
func cost() -> void:
	root.size = Vector2i(2560, 1440)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	await jump(0)
	var atmo: Node = game.get_node("Atmosphere")
	var pack: Node = game.get_node("Spiders")
	await measure("day, no table")
	pack.night = 4
	atmo.set_mode("night")
	pack.grace = INF
	await measure("night 4, no table")
	atmo.set_mode("day")
	days.dawn()
	days._company()
	await measure("day, the company at the table")
	pack.night = 4
	atmo.set_mode("night")
	pack.grace = INF
	await measure("night 4, the company at the table")
	complete = true


func measure(what: String) -> void:
	player.place(Vector3(-15.4, 1.69, 10.5), Vector3(-0.1, -0.12, -1))
	await wait(3.0)
	var gpu := []
	var frame := []
	var last := Time.get_ticks_usec()
	for i in 240:
		await process_frame
		frame.append((Time.get_ticks_usec() - last) / 1000.0)
		last = Time.get_ticks_usec()
		gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()))
	frame.sort()
	gpu.sort()
	print("cost  %s: frame %.1f ms (95 %% %.1f), GPU %.1f, draw calls %d" % [what, frame[120], frame[228], gpu[120],
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
