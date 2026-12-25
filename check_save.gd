# The saved game (godot/story/save.gd): written at dawn, loaded from the title screen. One part per run:
# Godot_console --headless --fixed-fps 60 --path godot --script ../check_save.gd -- --no-intro --part=file|dawn|wednesday|thursday|friday|saturday|sunday
#   file    - what is written comes back; broken files and other versions do not count; check scripts cannot touch the real save
#   dawn    - Wednesday's night ends: the file holds what the player has. The next dawn writes over it
#   wednesday - the wake-up in the fog, begun as usual and loaded (check_opening.gd: that it is saved after the comic)
#   <day>   - that dawn saved in one game and loaded through the title screen: the village is the same as it was
# check_days.gd plays whole days on from a loaded game with --loaded. Windowed, with --capture, it saves out/zapis_*.png.
# The files are user://check_*.json, one per part, and are removed at the end.
extends SceneTree

const Save := preload("res://story/save.gd")
const DAY := {"thursday": 0, "friday": 1, "saturday": 2, "sunday": 3}
const WHO := ["Krzychu", "Stasiu", "Walker", "Mlody", "Halinka", "Ewonka", "Marysia"]

var ok := true
var complete := false
var game: Node3D
var story: Node


func _initialize() -> void:
	run.call_deferred()


func expect(condition: bool, description: String) -> void:
	print("OK    " if condition else "FAIL  ", description)
	ok = ok and condition


func shot(label: String) -> void:
	if "--capture" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://../out/zapis_" + label + ".png")


func wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func until(test: Callable, limit: float) -> bool:
	var end := Time.get_ticks_msec() + int(limit * 30000)
	var t := 0.0
	while not test.call():
		await process_frame
		t += root.get_process_delta_time()
		if t > limit or Time.get_ticks_msec() > end:
			return false
	return true


func run() -> void:
	seed(7)
	if DisplayServer.get_name() == "headless":
		root.size = Vector2i(1600, 900)       # it has 64 x 64 otherwise
	var part := "file"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--part="):
			part = a.trim_prefix("--part=")
	var real := FileAccess.get_md5(Save.FILE)
	expect(not Save.may_write(), "a check script may not write the player's save")
	Save.file = "user://check_%s.json" % part
	expect(Save.may_write(), "only one of its own")
	_clean()
	if DAY.has(part):
		await loaded(DAY[part])
	else:
		await call(part)
	_clean()
	expect(FileAccess.get_md5(Save.FILE) == real, "the player's save is as it was")
	expect(complete, "the part ran to its end")
	print("save (%s): " % part, "all ok" if ok else "FAILED")
	quit(0 if ok else 1)


func _clean() -> void:
	for f: String in [Save.file, Save.file + ".new"]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(f)


func put(text: String) -> void:
	var f := FileAccess.open(Save.file, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func start() -> void:
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	story = game.get_node("Outbreak")
	await wait(0.3)


## As in check_days.gd: Wednesday is over, and it is the night before day `n`.
func night_before(n: int) -> void:
	story.first_fog.queue_free()
	if story.has_node("Hangover"):
		story.get_node("Hangover").elapsed = 1000.0
	story._first_evening()
	for i in n:
		story.days.dawn()
		if i == 0:
			game.get_node("Stasiu").leave_post()       # Thursday's talk is over
	story.siren.stop()
	game.get_node("Atmosphere").set_mode("night")


# ---------------------------------------------------------------- the file
func file() -> void:
	expect(Save.read().is_empty(), "no file, no game")
	var a := {"day": 2, "at": [-15.5, 0.25, 9.0], "turn": 1.25, "inventory": ["Złotówka", "Złotówka", "Mój telefon"],
			"knows": true, "score": 17, "crossings": 1, "said": ["pomnik"]}
	expect(Save.write(a), "written")
	var b := Save.read()
	expect(a.keys().all(func(k: String) -> bool: return str(b[k]) == str(a[k]) or b[k] == a[k]), "and read back: %s" % b)
	a["day"] = 3
	expect(Save.write(a) and Save.read()["day"] == 3 and not FileAccess.file_exists(Save.file + ".new"), "written over, nothing left lying about")
	var good := FileAccess.get_file_as_string(Save.file)
	for bad: Array in [["", "an empty file"], [good.left(good.length() / 2), "half a file"], ["[1, 2]", "something else"],
			[good.replace("\"version\": 1", "\"version\": 2"), "another version"], [good.replace("\"day\": 3", "\"day\": 4"), "a day too many"],
			[good.replace("\"day\": 3", "\"day\": -2"), "a day before Wednesday"], [good.replace("\"day\": 3", "\"day\": 1.5"), "half a day"], [good.replace("\"Złotówka\"", "5"), "a thing without a name"]]:
		expect(bad[0] != good, "      (changed)")
		put(bad[0])
		expect(Save.read().is_empty(), "does not count: " + bad[1])
	var title: Control = load("res://ui/title/title.tscn").instantiate()
	root.add_child(title)
	expect(title.items[1].disabled and title.saved_label.text == "", "greyed on the title screen")
	title._load_game()
	expect(title.state == "press", "and it does nothing")
	title.queue_free()
	put(good)
	title = load("res://ui/title/title.tscn").instantiate()
	root.add_child(title)
	expect(not title.items[1].disabled and title.saved_label.text.begins_with("Niedziela o świcie"), title.saved_label.text)
	title._show_menu(false)
	var b2 := Save.read()
	b2["day"] = -1.0
	expect(Save.title(b2).begins_with("Środa we mgle   ·   "), Save.title(b2))
	await wait(0.3)
	await shot("menu")
	title.items[1].grab_focus()
	await wait(0.4)
	await shot("menu_wybrane")
	var over := Rect2(title.saved_label.get_global_rect())
	expect(root.get_visible_rect().encloses(over), "it fits the window: %s" % over)
	Save.file = "user://no/such/folder.json"
	expect(not Save.write(a), "what cannot be written is reported")
	Save.file = "user://check_file.json"
	title.queue_free()
	while ResourceLoader.load_threaded_get_status("res://main.tscn") == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await process_frame
	complete = true


# ---------------------------------------------------------------- dawn
func dawn() -> void:
	await start()
	var player: Node = game.player
	night_before(0)
	expect(not FileAccess.file_exists(Save.file), "nothing is saved before the first dawn")
	player.inventory.assign(["Mój telefon", "Złotówka"])
	player.place(Vector3(-40, 1.7, 9.0), Vector3(1, 0, 0))
	game.get_node("Spiders").score = 5
	game.get_node("Thoughts").said["pomnik"] = true
	await wait(0.5)
	story._dawn()
	expect(await until(func(): return FileAccess.file_exists(Save.file), 6.0), "saved at dawn")
	expect(story.busy and story.fade.color.a > 0.95, "while the screen is black")
	var g := Save.read()
	expect(g["day"] == 0 and g["score"] == 5 and g["said"] == ["pomnik"] and g["inventory"] == ["Mój telefon", "Złotówka"] and not g["knows"], str(g))
	expect(Vector2(g["at"][0], g["at"][2]).distance_to(Vector2(-40, 9)) < 0.3, "where he stands")
	expect(await until(func(): return story.saved_note.modulate.a > 0.95, 5.0) and story.saved_note.text == "Gra zapisana", "the screen says so")
	await until(func(): return not story.busy, 5.0)
	await wait(0.4)
	await shot("swit")
	expect(root.get_visible_rect().encloses(story.saved_note.get_global_rect()), "in the corner")
	expect(await until(func(): return story.saved_note.modulate.a < 0.01, 8.0), "and stops saying it")
	# the next one, from the air
	player.flying = true
	player.global_position = Vector3(10, 30, -20)
	game.get_node("Atmosphere").set_mode("night")
	story.chapter = story.Chapter.FREE
	story._dawn()
	expect(await until(func(): return Save.read()["day"] == 1, 6.0), "the next dawn writes over it")
	expect(Vector2(Save.read()["at"][0], Save.read()["at"][2]).distance_to(Vector2(-88.95, 22.85)) < 0.1, "whoever flies comes to by the bench")
	complete = true


# ---------------------------------------------------------------- the same dawn, seen and loaded
## What the village is like in the morning.
func village() -> Dictionary:
	var days: Node = story.days
	var player: Node = game.player
	var out := {
		"chapter": [story.chapter, story.phase, story.left if days else 0.0],      # Wednesday has a random time that nothing uses
		"goal": story.objective.text, "note": story.note.text, "keys": game.get_node("Hud/Controls").visible,
		"look": game.get_node("Atmosphere").mode, "night": game.get_node("Spiders").night, "score": game.get_node("Spiders").score,
		"things": player.inventory, "deeds": player.bag.actions.keys().filter(func(k): return k == "Mój telefon"), "bag": player.bag.owned,
		"crossings": story.crossings, "said": game.get_node("Thoughts").said.keys(),
		"bottles": game.gear.bottles.size(), "finds": game.gear.finds.keys(), "extra": game.gear.extra,
		"solid": player.collision_mask, "body": [player.flying, player.stunned > 0.0, player.is_physics_processing()],
		"ewonka stays out": game.get_node("Ewonka").out_left == INF, "madness": game.get_node("Sanity").madness,
	}
	for who: String in WHO:
		var npc: Node = game.get_node(who)
		var talk: Dictionary = npc.get_meta(&"dialogue_override", {})
		out[who] = [npc.visible, npc.can_process(), npc.has_meta(&"no_talk"), talk.get("start"), talk.get("nodes", {}).size()]
	out["Krzychu's place"] = [game.get_node("Krzychu").at, game.get_node("Krzychu").state, game.get_node("Krzychu").glory]
	out["Stasiu's place"] = [game.get_node("Stasiu").state, game.get_node("Stasiu").waves, game.get_node("Stasiu").stays, game.get_node("Stasiu").global_position.snappedf(0.1)]
	if days == null:
		out["fog"] = [story.first_fog.stage, story.first_fog.phone.enabled, story.sheltered.map(func(n): return n.name), story.has_node("Hangover")]
		return out
	out["day, stage"] = [days.number, days.stage, days.knows]
	out["table"] = days.table != null and [days.table.spot.enabled, is_instance_valid(days.table.bottle), days.table.lantern.visible, days.table.global_position.snappedf(0.01)]
	out["bus"] = days.bus != null
	out["beasts"] = days._monsters().filter(func(b): return b.visible).size()
	if days.number in [1, 3]:
		out["Jacek's place"] = [game.walker.state, game.walker.global_position.snappedf(0.1)]
	if days.number == 3:
		out["Młody's place"] = [game.get_node("Mlody").state, game.get_node("Mlody").actor.global_position.snappedf(0.1)]
	return out


func loaded(n: int) -> void:
	await start()
	night_before(n)
	var player: Node = game.player
	player.inventory.assign(["Dwa kapsle", "Mój telefon", "Złotówka", "Złotówka"] + (["Mgła z Mościsk"] if n in [1, 2] else []))
	player.bag.actions["Mój telefon"] = func() -> void: pass
	player.place(Vector3(-20, 1.7, 11.0), Vector3(-1, 0, 0.4))
	game.get_node("Spiders").score = 23
	story.crossings = 1
	story.days.knows = n >= 2
	game.get_node("Thoughts").said["pomnik"] = true
	if n == 3:
		story.days.table.set_bottle(true)
	await wait(0.3)
	story._dawn()
	expect(await until(func(): return story.days.number == n and not story.busy, 12.0), Save.DAYS[n])
	var at: Vector3 = player.global_position
	var turn: float = player.rotation.y
	var before := village()
	expect(Save.read().get("day") == n, "saved")
	await from_title()
	expect(story.busy and story.fade.color.a > 0.95, "black at first")
	expect(await until(func(): return story.days != null and not story.busy, 12.0), "then morning")
	player = game.player
	compare(before, village())
	expect(player.global_position.distance_to(at) < 0.3 and absf(wrapf(player.rotation.y - turn, -PI, PI)) < 0.02, "he stands where he stood (%s, %s)" % [player.global_position, at])
	expect(not story.has_node("FirstFog") and not story.has_node("Hangover") and not story.has_node("Arrival"), "nothing of Friday and Wednesday starts again")
	expect(player.bag.toast_left <= 0.0, "no list of new things")
	await shot("wczytane_%d" % n)
	player.bag.actions["Mój telefon"].call()
	await wait(0.2)
	expect(paused and get_nodes_in_group("modal").size() == 1 and get_nodes_in_group("modal")[0].audio.playing, "the recording still plays")
	complete = true


## The same with Wednesday, which has no dawn.
func wednesday() -> void:
	await start()
	game.player.inventory.assign(["Dwa kapsle", "Łyżka z rowu", "Drobne na bilet"])
	game.get_node("Thoughts").said["pomnik"] = true
	expect(Save.write(story._snapshot()) and Save.read()["day"] == Save.WEDNESDAY, "saved")
	await wait(3.0)
	var before := village()
	var at: Vector3 = game.player.global_position
	story._say_saved(true, story.UPRIGHT - 3.0)
	expect(await until(func(): return story.saved_note.modulate.a > 0.95, 12.0) and story.get_node("Hangover").hud_restored, "his eyes are open when the corner says so")
	await shot("sroda")
	await from_title()
	await wait(3.3)
	compare(before, village())
	expect(game.player.global_position.distance_to(at) < 0.1, "he wakes up by the bench")
	expect(not story.has_node("Arrival") and not story.has_node("Errands") and not story.has_node("Melina"), "Friday does not come again")
	expect(await until(func(): return story.first_fog.phone.enabled, 20.0), "his phone begins to buzz")
	expect(not FileAccess.file_exists(Save.file + ".new") and Save.read()["day"] == Save.WEDNESDAY, "the file is as it was")
	complete = true


## "Menu główne", "Wczytaj grę".
func from_title() -> void:
	game.queue_free()
	await process_frame
	change_scene_to_file("res://ui/title/title.tscn")
	await until(func(): return current_scene != null and current_scene.is_node_ready(), 5.0)
	var title := current_scene
	title._show_menu(false)
	title.items[1].grab_focus()
	await wait(0.2)
	for down in [true, false]:
		var enter := InputEventKey.new()
		enter.keycode = KEY_ENTER
		enter.physical_keycode = KEY_ENTER
		enter.pressed = down
		Input.parse_input_event(enter)
		await process_frame
	expect(title.state == "loading", "Enter on \"Wczytaj grę\"")
	expect(await until(func(): return is_instance_valid(current_scene) and current_scene != null and current_scene.name == "Main" and current_scene.is_node_ready(), 30.0), "the village is there")
	game = current_scene
	story = game.get_node("Outbreak")
	expect(Save.waiting.is_empty(), "the next new game starts from the beginning")


func compare(before: Dictionary, after: Dictionary) -> void:
	for what: String in before:
		var same := str(before[what]) == str(after[what])
		expect(same, "the same: " + what + ("" if same else "\n         was %s\n         is  %s" % [before[what], after[what]]))
