# The village kit (story/gear.gd): bottles lie where they can be picked up, Halinka and the note on her
# counter buy them and sell the rest, and at night pickle water, a candle and mayonnaise do their work.
# Godot --headless --path godot --script ../check_gear.gd -- --shots= --no-story [--half=day | --half=night]
# The halves can run side by side. Without --headless it saves out/godot/gear_*.png.
extends SceneTree

const Things = preload("res://story/items.gd")
const SPOKEN := ["kaucja", "bez_butelek", "kup_ogorki", "kup_znicz", "kup_majonez"]
var game: Node
var player: Node
var gear: Node
var spiders: Node
var sanity: Node
var ok := true
var windowed := DisplayServer.get_name() != "headless"


func _initialize():
	run.call_deferred()


func expect(what: String, cond: bool) -> void:
	print(("ok    " if cond else "FAIL  ") + what)
	ok = ok and cond


func wait(seconds: float) -> void:
	for i in ceili(seconds * 60.0):
		await physics_frame


func shot(title: String) -> void:
	if not windowed:
		return
	for i in 20:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("../out/godot/gear_%s.png" % title)


## The same moment from beside him.
func side_shot(title: String, from: Vector3, at: Vector3) -> void:
	if not windowed:
		return
	var cam := Camera3D.new()
	game.add_child(cam)
	cam.global_position = from
	cam.look_at(at)
	cam.fov = 60.0
	cam.current = true
	await shot(title)
	player.cam.current = true
	cam.queue_free()


func press(code: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = down
		Input.parse_input_event(e)
		await process_frame
		await process_frame


func count(thing: String) -> int:
	return player.inventory.count(thing)


## Puts the player `away` metres from `item`, on the first side where E would take it.
func stand_by(item: Node3D, away := 1.5) -> bool:
	var at := item.global_position
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	for k in 24:
		var side := Vector3.FORWARD.rotated(Vector3.UP, k * TAU / 24) * away
		var top := at + side + Vector3.UP * 1.7
		var ground := space.intersect_ray(PhysicsRayQueryParameters3D.create(top, top + Vector3.DOWN * 3.5, 1))
		if ground.is_empty() or absf(ground.position.y - at.y) > 0.6:
			continue
		var eye: Vector3 = ground.position + Vector3.UP * 1.65
		var sight := PhysicsRayQueryParameters3D.create(eye, at)        # fences count too, as in player.gd
		sight.exclude = [player.get_rid()]
		var wall := space.intersect_ray(sight)
		if not wall.is_empty() and wall.position.distance_to(at) > 0.15:
			continue
		player.place(eye + Vector3.UP * 0.05, -side)
		await wait(0.2)
		var to: Vector3 = at - player.cam.global_position
		player.rotation.y = atan2(-to.x, -to.z)
		player.cam.rotation.x = atan2(to.y, Vector2(to.x, to.z).length())
		await wait(0.1)
		if player.focus == item:
			return true
	return false


func run():
	if windowed:                       # keep the real mouse and keyboard out of it
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_MOUSE_PASSTHROUGH, true)
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await wait(1.0)
	player = game.get_node("Player")
	gear = game.get_node("Gear")
	spiders = game.get_node("Spiders")
	sanity = game.get_node("Sanity")
	while not spiders.nav_ok:          # placed before that, a hunter lands anywhere
		await physics_frame
	var args := OS.get_cmdline_user_args()
	if "--half=night" not in args:
		await by_day()
	if "--half=day" not in args:
		await by_night()
	print("RESULT: ", "PASS" if ok else "FAIL")
	quit(0 if ok else 1)


func by_day() -> void:
	expect("%d bottles lie about" % gear.bottles.size(), gear.bottles.size() == gear.BOTTLES)
	expect("both jars on the steps", gear.finds.size() == 2)
	# every place, also those not drawn today
	for p: Vector2 in gear.SPOTS:
		if p not in gear.bottles:
			gear._lay(gear.BOTTLE, p, 0.031, "Podnieś butelkę", gear.bottles, p)
	expect("ground under every place", gear.bottles.size() == gear.SPOTS.size())
	await wait(0.1)
	var before := 0
	for p: Vector2 in gear.SPOTS:
		var bottle: Node3D = gear.bottles[p]
		var there := await stand_by(bottle)
		if p in [gear.SPOTS[0], gear.SPOTS[8], gear.SPOTS[11]]:
			await shot("butelka_%d" % gear.SPOTS.find(p))
		await press(KEY_E)
		expect("bottle at %s picked up with E" % p, there and count(gear.BOTTLE) == before + 1)
		before = count(gear.BOTTLE)
	for thing: String in gear.FINDS:
		var there := await stand_by(gear.finds[thing], 1.1)
		await shot("schody_" + Things.texts[thing]["model"])
		await press(KEY_E)
		expect("found: " + thing, there and count(thing) == 1)
	gear.refill()
	expect("new ones, none under the player's nose", gear.bottles.size() == gear.BOTTLES and gear.finds.size() == 2 \
			and gear.bottles.keys().all(func(p: Vector2) -> bool: return p.distance_to(Vector2(player.position.x, player.position.z)) > gear.CLEAR))

	# by day he only says why not
	for thing in ["Woda po ogórkach", "Znicz", "Słoik majonezu"]:
		if count(thing) == 0:
			player.inventory.append(thing)
		player.bag.open()
		player.bag.choose(player.bag.names.find(thing))
		player.bag.use()
		expect("by day: '%s'" % player.bag.text_label.text, player.bag.visible and player.bag.text_label.text == Things.texts[thing]["use"] and count(thing) == 1)
		player.bag.close()

	# Halinka
	var halinka: Node = game.get_node("Halinka")
	player.place(Vector3(-175.3, 1.8, 13.6), Vector3.LEFT)
	await wait(0.6)
	expect("no note while she is in", not gear.note.visible and not gear.note.enabled)
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://characters/halinka/dialogue.json"))
	for id: String in SPOKEN:
		var take := load("res://characters/halinka/" + data["nodes"][id]["voice"][0]) as AudioStream
		expect("%s: recorded, %.1f s" % [id, take.get_length() if take else 0.0], take != null and take.get_length() > 3.0)
	for id: String in ["start", "start_fog", "start_night", "menu"]:
		var deeds: Array = data["nodes"][id]["choices"].map(func(c: Dictionary) -> String: return c.get("do", ""))
		expect("menu %s: %d answers, bottles and shopping" % [id, deeds.size()], "kaucja" in deeds and "towar" in deeds and deeds.size() <= 9)
	halinka.start_dialogue()
	await wait(0.2)
	await trade(halinka.dialogue, "Halinka")
	await wait(0.2)

	# and while she is away, the note
	for ui in halinka.find_children("*", "CanvasLayer", true, false):
		ui.hide()
	halinka.hide()                     # as story/outbreak.gd does it
	halinka.can_talk = false
	halinka.process_mode = Node.PROCESS_MODE_DISABLED
	await wait(0.3)
	expect("a note while she is away", gear.note.visible and gear.note.enabled)
	player.place(Vector3(-175.35, 1.8, 13.0), Vector3.LEFT)
	await wait(0.2)
	player.cam.look_at(gear.note.global_position)
	await wait(0.2)
	await shot("kartka")
	expect("prompt: '%s'" % gear.note.get_prompt(), player.focus == gear.note)
	await press(KEY_E)
	var box: Node = null
	for child in gear.note.get_children():
		if child is DialogueBox:
			box = child
	expect("E reads the note", box != null)
	if box:
		await trade(box, "note")
	halinka.process_mode = Node.PROCESS_MODE_INHERIT
	halinka.show()


## Whether Halinka says the line shown; the note on the counter keeps quiet.
func heard(box: Node, who: String) -> void:
	await process_frame
	await process_frame
	var voice: AudioStreamPlayer3D = box.voice
	if who == "note":
		expect("note: %s without a voice" % box.node_id, voice == null)
	else:
		expect("she says " + box.node_id, voice.playing and voice.stream.resource_path.get_file() == box.node_id + ".mp3")


## Returns seven bottles, buys what the money allows and is refused the rest.
func trade(box: Node, who: String) -> void:
	player.inventory.clear()
	pick(box, "kaucja")
	expect(who + ", nothing to return", box.node_id == "bez_butelek")
	await heard(box, who)
	for i in 7:
		player.inventory.append(gear.BOTTLE)
	pick(box, "towar") if who == "note" else box.show_node("menu")
	if who == "note":
		box.show_node("start")
	pick(box, "kaucja")
	expect(who + ", seven bottles: %d zl" % count(gear.COIN), box.node_id == "kaucja" and count(gear.COIN) == 7 and count(gear.BOTTLE) == 0)
	await heard(box, who)
	await shot("kaucja_" + who)
	pick(box, "towar")
	expect(who + ", three things and a way out", box.data["nodes"]["towar"]["choices"].size() == 4)
	box.typing.kill()
	box.text_label.visible_ratio = 1.0
	await shot("towar_" + who)
	box.choose(1)
	expect(who + " sold the candle", box.node_id == "kup_znicz" and count("Znicz") == 1 and count(gear.COIN) == 3)
	await heard(box, who)
	pick(box, "towar")
	box.choose(2)
	expect(who + ", no credit", box.node_id == "na_zeszyt" and count("Słoik majonezu") == 0 and count(gear.COIN) == 3)
	pick(box, "towar")
	box.choose(0)
	expect(who + " sold the pickle water", box.node_id == "kup_ogorki" and count("Woda po ogórkach") == 1 and count(gear.COIN) == 0)
	await heard(box, who)
	for i in 5:
		player.inventory.append(gear.COIN)
	pick(box, "towar")
	box.choose(2)
	expect(who + " sold the mayonnaise", box.node_id == "kup_majonez" and count("Słoik majonezu") == 1 and count(gear.COIN) == 0)
	await heard(box, who)
	pick(box, "towar")
	box.choose(3)
	await wait(0.1)
	expect(who + ", goodbye", not is_instance_valid(box) or box.is_queued_for_deletion())


func pick(box: Node, deed: String) -> void:
	var answers: Array = box.data["nodes"][box.node_id]["choices"]
	for i in answers.size():
		if answers[i].get("do", "") == deed:
			box.choose(i)
			return
	expect("an answer that does '%s' in %s" % [deed, box.node_id], false)


func use(thing: String) -> void:
	player.inventory.append(thing)
	player.bag.open()
	player.bag.choose(player.bag.names.find(thing))
	player.bag.use()


## Hunter number `i` on the road, `away` metres east of the player; the others are taken off.
func one_hunter(away: float) -> Node3D:
	for s in spiders.spiders + spiders.hunters:
		s.set_active(false)
	spiders.chaser = null
	spiders.attacker = null
	spiders.rest = 0.0
	spiders.grace = 0.0
	var h: Node3D = spiders.hunters[0]
	h.place_hunter(NavigationServer3D.map_get_closest_point(spiders.nav_map, player.global_position + Vector3(away, 0, 0)))
	return h


func said(thing: String) -> void:
	await wait(0.1)
	var about: Dictionary = Things.texts[thing]
	var voice: AudioStreamPlayer = gear.caption.voice
	expect("he says %s, %.1f s: '%s'" % [about["voice"], voice.stream.get_length() if voice.stream else 0.0, gear.caption.label.text],
			voice.playing and voice.stream.resource_path.get_file() == about["voice"] + ".mp3" \
			and gear.caption.label.visible and gear.caption.label.text == about["said"] and gear.caption.left > voice.stream.get_length() - 0.3)


func by_night() -> void:
	var road := Vector3(-30.0, 1.7, 11.0)             # his eyes, see player.place()
	player.place(road, Vector3.RIGHT)
	player.inventory.assign(["Łyżka z rowu", gear.COIN])
	game.get_node("Atmosphere").set_mode("night")
	await wait(0.3)

	game.get_node("Centipede").queue_free()                 # walks into the pictures
	game.get_node("AwokadoPatrol").queue_free()             # would club the hunters this is about

	# pickle water
	for s in spiders.spiders + spiders.hunters:
		s.set_active(false)
	sanity.madness = 0.0
	use("Woda po ogórkach")
	expect("nothing to drink it for", count("Woda po ogórkach") == 1)
	player.bag.close()
	sanity.madness = 60.0
	player.bag.open()
	player.bag.choose(player.bag.names.find("Woda po ogórkach"))
	player.bag.use()
	expect("pickle water: madness %d" % sanity.madness, sanity.madness == 35.0 and count("Woda po ogórkach") == 0 and not player.bag.visible)
	await said("Woda po ogórkach")
	sanity.madness = 0.0

	# without a candle the hunter gets him: the control that the rest is not just luck
	var h := one_hunter(9.0)
	h.alert(player.global_position)
	var bitten := false
	for i in 60 * 14:
		await physics_frame
		bitten = bitten or h.state in ["leap", "latch"]
		if bitten:
			break
	expect("without light it attacks", bitten)
	spiders.release_attack(h, false)
	h.set_active(false)
	player.stunned = 0.0
	sanity.madness = 0.0
	player.place(road, Vector3.RIGHT)
	await wait(0.2)

	# a candle
	h = one_hunter(9.0)
	use("Znicz")
	await wait(0.1)
	var candle: Node3D = get_nodes_in_group("candles")[0]
	expect("a candle on the ground at his feet", candle.global_position.distance_to(player.global_position) < 1.3 and candle.covers(player.global_position) and count("Znicz") == 0)
	await said("Znicz")
	h.alert(player.global_position)
	var nearest := INF
	var tried := false
	for i in 60 * 12:
		await physics_frame
		if h.visible:
			nearest = minf(nearest, Vector2(h.global_position.x - candle.global_position.x, h.global_position.z - candle.global_position.z).length())
		tried = tried or h.state in ["windup", "leap", "latch"]
		if i == 60 * 7:
			player.cam.look_at(h.global_position + Vector3.UP * 0.3)
			await shot("znicz")
			await side_shot("znicz_krag", candle.global_position + Vector3(-5.5, 3.2, 4.5), candle.global_position + Vector3(1.0, 0, 0))
	expect("in the light nothing touches him (nearest %.2f m, state %s)" % [nearest, h.state], not tried and nearest >= candle.CIRCLE - 0.1 and sanity.madness == 0.0)
	expect("but it came to the edge", nearest < candle.CIRCLE + 1.5)
	h.global_position = candle.global_position + Vector3(2.0, 0, 0)
	h.state = "chase"
	spiders.drive_off(candle)
	expect("one caught inside runs", h.state == "flee")
	candle.left = 0.05
	await wait(0.2)
	expect("burnt out: no more shelter", spiders.lit(player.global_position) == null and not candle.light.visible)

	# mayonnaise, with three hunters after him and a fourth too many
	for s in spiders.spiders + spiders.hunters:
		s.set_active(false)
	player.place(road, Vector3.RIGHT)
	player.cam.rotation.x = -0.05
	await wait(0.2)
	for i in 4:
		spiders.hunters[i].place_hunter(NavigationServer3D.map_get_closest_point(spiders.nav_map, road + Vector3(12.0 + 2.0 * i, -1.7, 0)))
	spiders.hunters[0].alert(player.global_position)
	spiders.chaser = spiders.hunters[0]
	use("Słoik majonezu")
	await said("Słoik majonezu")
	await wait(0.2)
	await shot("rzut")
	var bait: Node3D
	for i in 60 * 4:
		await physics_frame
		if not get_nodes_in_group("baits").is_empty():
			bait = get_nodes_in_group("baits")[0]
			break
	expect("the jar breaks on the ground %.1f m ahead" % (bait.global_position.distance_to(player.global_position) if bait else -1.0), bait != null and bait.global_position.x > player.global_position.x + 3.0)
	if bait == null:
		return
	await wait(5.0)
	var eating: int = spiders.hunters.slice(0, 4).filter(func(s: Node3D) -> bool: return s.state == "feast").size()
	var at_it: int = spiders.hunters.slice(0, 4).filter(func(s: Node3D) -> bool: return s.state == "feast" and s.global_position.distance_to(bait.global_position) < 1.2).size()
	expect("%d eating, %d of them over the jar" % [eating, at_it], eating == bait.EATERS and at_it >= 1)
	player.cam.look_at(bait.global_position)
	await side_shot("majonez", bait.global_position + Vector3(-1.6, 1.5, 2.6), bait.global_position + Vector3(0, 0.2, 0))
	expect("he was left alone", sanity.madness == 0.0)
	bait.left = 0.02
	await wait(0.3)
	expect("nothing left, back to roaming", spiders.hunters.slice(0, 4).all(func(s: Node3D) -> bool: return s.state != "feast"))

	# game over gives back what he had at nightfall, and puts the fire out
	use("Znicz")
	player.inventory.append("Znicz")
	player.inventory.erase(gear.COIN)
	sanity.hurt(100.0)
	await create_timer(0.2, true).timeout
	sanity.restart()
	await wait(0.2)
	expect("after GAME OVER: %s" % [player.inventory], player.inventory == Array(["Łyżka z rowu", gear.COIN], TYPE_STRING, "", null))
	expect("no candles, no jars", get_nodes_in_group("candles").is_empty() and get_nodes_in_group("baits").is_empty())
