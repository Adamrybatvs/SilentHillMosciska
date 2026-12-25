## Thursday to Sunday: how Krzychu's curse is taken back. Made by story/outbreak.gd when he has cursed the village the first
## time (first_fog.gd). A day lasts until the player has done his part; then something goes wrong, Krzychu adds a verse
## (story.curse(): siren, fog, night), and the night brings what he said.
##   Thursday - the same bottle.  Stasiu, waiting by the shelter, knows the three conditions. The last "Mgła z Mościsk" stands
##              at Halinka's; Krzychu has given up drinking today: "robactwo". Second night, centipedes
##   Friday   - the same company. Three people to call to the table in front of Jacek's fence (table.gd). They quarrel about
##              who spilled the wine: "bocian". Third night, storks, and Mikuś, who saw it through the window: "Ty." (mikus.gd)
##   Saturday - the culprit confesses. Krzychu forgives: "niech wam wszystko wyjdzie". Fourth night, everything at once: the
##              bottle on the table, and the clock to 23:59 runs only while the player stays within RING of it. Then
##              everything stops, he takes the curse back, and heaven takes the monsters
##   Sunday   - no fog; the bus stands at the stop (finale.gd)
## GAME OVER repeats the same night. All words are in days.json, their recordings are listed in days_voices.json.
extends Node

const DAYS := preload("res://story/save.gd").DAYS
const WINE := "Mgła z Mościsk"
const PRICE := 5
const BY_SHOP := Vector2(-135.0, 12.0)                # his bottles lie round here if he runs out of money
const BY_SHELTER := Vector2(-90.9, 19.3)
const RING := 9.0                                     # metres from the table
const HOLD := 180.0                                   # seconds of the last night
const UNSEEN := 60.0                                  # from this far away nobody notices who comes and goes
const SIT := {"Stasiu": -1.25, "Walker": 1.25}        # along the table, on the crates
const MLODY_AT := Vector2(-17.3, 4.95)
const AT_STOP := {"Stasiu": Vector2(-92.5, 17.8), "Walker": Vector2(-94.0, 17.3), "Mlody": Vector2(-95.6, 17.9)}
const DOOR := Vector3(-87.88, 1.35, 14.5)             # of the bus
const RISEN := 8                                      # spiders that go up right behind Jacek's fence, for the player to see
const YARD := Rect2(-19.6, 1.4, 7.4, 2.2)             # there, x and z
const SHOVEL := 3.0                                   # metres from Młody
const SHOVEL_REST := 14.0                             # seconds
const TAKES := {"Krzychu": "krzychu", "Stasiu": "stasiu/voice", "Jacek": "jacek", "Młody": "mlody/voice"}     # below characters/

enum Stage { QUIET, ADVICE, SHOP, WINE, CREW, TABLE, CONFESS, DUSK, WITNESS, POUR, DRINK, MIDNIGHT, BUS, GONE }
const CURSES := {Stage.WINE: "klatwa", Stage.TABLE: "bocian", Stage.CONFESS: "wybacza"}
const AGREED := {"Stasiu": ["krzychu", "ide"], "Walker": ["ekipa", "czekam"], "Mlody": ["reka", "lece"]}

var number := -1                                      # of DAYS; -1: Wednesday's night
var stage := Stage.QUIET
var day := {}                                         # its part of days.json
var texts: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://story/days.json"))
var story: Node
var main: Node
var player: Node
var gear: Node
var pack: Node                                        # characters/spider/spiders.gd
var krzychu: Node
var stasiu: Node
var jacek: Node
var mlody: Node
var caption := preload("res://ui/caption.gd").new()
var table: Node3D
var talk: DialogueBox                                 # the one at the table
var talk_from := "start"
var invited: Array[String] = []
var knows := false                                    # who spilled it
var next_line := 0                                    # of "przy stole"
var near_table := true
var shout_left := 0.0
var shovel_left := 5.0
var frozen: Array[Node] = []
var look_left := 0.0
var bus: Node3D
var door: Interactable


func _ready() -> void:
	name = "Days"
	story = get_parent()
	main = story.main
	player = main.player
	gear = main.gear
	pack = main.get_node("Spiders")
	krzychu = main.get_node("Krzychu")
	stasiu = main.get_node("Stasiu")
	jacek = main.walker
	mlody = main.get_node("Mlody")
	add_child(caption)


# ---------------------------------------------------------------- what outbreak.gd asks and tells
## The screen is black and day has just come back, or a saved game begins on this morning: then nothing of the days before
## is there yet.
func dawn() -> void:
	number += 1
	day = texts[DAYS[number]]
	pack.night = mini(number + 2, pack.NIGHTS.size())
	caption.hush()
	krzychu.voice.stop()
	main.get_node("Mikus").on_told = Callable()
	_send_home()
	if number > 0 and table == null:
		_put_table()
	match number:
		0:
			krzychu.keep_at("mouth")
			_tell("Krzychu", "suszy")
			stasiu.post(BY_SHELTER, BY_SHELTER + Vector2(-0.4, -3))
			stasiu.waves = true
			_tell("Stasiu", "start")
			stage = Stage.ADVICE
		1:
			krzychu.keep_at("mouth")
			stasiu.keep_beside()
			jacek.go_home(true)
			_tell("Krzychu", "obrazony")
			for who: String in AGREED:
				_tell(who, "start")
			stage = Stage.CREW
		2:
			krzychu.keep_at("mouth")
			stasiu.keep_beside()
			_tell("Krzychu", "start")
			_tell("Stasiu", "start")
			stage = Stage.CONFESS
		3:
			_sunday()
	_goal()


func _put_table() -> void:
	table = preload("res://story/table.gd").new()
	table.main = main
	main.add_child(table)
	table.spot.used.connect(_at_table)


## The screen is black and it is night (or somebody has switched it on in the Esc menu after the curse).
func night() -> void:
	match number:
		1:
			_send_home()
			krzychu.keep_at("mouth")
			krzychu.let_go()
			stasiu.keep_beside()
			table.set_bottle(false)
			stage = Stage.QUIET
			if not knows:
				stage = Stage.WITNESS
				main.get_node("Mikus").on_told = _told
		2:
			_company()
			_lay_table()
	_goal()


## After GAME OVER. The last night is about the table, so he comes to by it and not at the bus stop.
func restart_night() -> void:
	if number != 2:
		return
	player.place(table.global_position + Vector3(1.2, 1.7, 5.5), Vector3(-0.2, 0, -1))
	_lay_table()
	_goal()


func _lay_table() -> void:
	stage = Stage.POUR
	next_line = 0
	near_table = true
	shovel_left = 5.0
	table.set_bottle(false)
	table.spot.prompt = "Postaw flaszkę na stole"
	table.spot.enabled = true


func last_night() -> bool:
	return number == 2


func night_length(usual: float) -> float:
	return HOLD * usual / story.NIGHT_TIME if last_night() else usual


## Does the night clock run?
func time_runs() -> bool:
	return not last_night() or stage == Stage.DRINK and near_table


## Is this villager busy with the story? (gallery/visits.gd)
func needs(who: StringName) -> bool:
	return who in [&"Krzychu", &"Stasiu"] or number == 1 and who in [&"Walker", &"Mlody"] or number == 3 and who in [&"Walker", &"Mlody"]


# ---------------------------------------------------------------- goals
func _goal() -> void:
	var text := ""
	if number >= 0:
		var goals: Dictionary = day["cele"]
		match stage:
			Stage.ADVICE:
				text = goals["rada"]
			Stage.SHOP:
				text = goals["flaszka"] % [PRICE, player.inventory.count(gear.COIN), player.inventory.count(gear.BOTTLE)]
			Stage.WINE:
				text = goals["krzychu"]
			Stage.CREW:
				var left := AGREED.keys().filter(func(who: String) -> bool: return who not in invited)
				text = goals["czekaj"] if left.is_empty() else goals["ekipa"] % ", ".join(left.map(func(who: String) -> String: return day["ludzie"][who]))
			Stage.TABLE:
				text = goals["stol"]
			Stage.CONFESS:
				text = goals["winny" if knows else "kto"]
			Stage.DUSK:
				text = goals["mgla"] if story.phase == "fog" else ""
			Stage.WITNESS:
				text = goals["swiadek"]
			Stage.POUR:
				text = goals["postaw"]
			Stage.DRINK:
				text = goals["pije" if near_table else "lustro"]
			Stage.BUS:
				text = goals["autobus"]
	if text != "":
		var hour: String = {"day": "Dzień", "fog": "Mgła", "night": "Noc"}[story.phase]
		text = "%s   /   %s\n%s" % [DAYS[number].to_upper(), hour, text]
	story.objective.text = text
	story.objective.visible = text != ""
	main.get_node("Hud/Controls").visible = text == ""


func _process(dt: float) -> void:
	if number < 0:
		return
	if stage in CURSES:                               # the siren does not let him finish
		var box: DialogueBox = talk if stage == Stage.TABLE else krzychu.dialogue
		if box and box.node_id == CURSES[stage] and box.finished():
			_curse(box)
	if stage == Stage.DRINK:
		_drinking(dt)
	look_left -= dt
	if look_left > 0.0:
		return
	look_left = 0.5
	match stage:
		Stage.SHOP:
			if player.inventory.has(WINE):
				stage = Stage.WINE
				_tell("Krzychu", "flaszka")
			elif player.inventory.count(gear.COIN) + player.inventory.count(gear.BOTTLE) + gear.bottles.size() < PRICE:
				gear.refill(BY_SHOP)                  # he has spent the zlotys on something else
		Stage.CREW:
			_gather()
	_goal()


# ---------------------------------------------------------------- people
func _who(who: String) -> Node:
	return main.get_node(who)


## Gives `who` today's conversation, from node `start` on.
func _tell(who: String, start: String) -> void:
	var words: Dictionary = day[who].duplicate()
	words["start"] = start
	words["done"] = _talked.bind(who)
	words["mouths"] = {day.get("Stasiu", {}).get("speaker", ""): stasiu.voice}
	_who(who).set_meta(&"dialogue_override", words)


## `node` is the last one he has heard. Left halfway, the conversation goes on from there next time.
func _talked(node: String, who: String) -> void:
	match stage:
		Stage.ADVICE when who == "Stasiu":
			if node != "flaszka":
				_tell(who, node)
				return
			stage = Stage.SHOP
			_tell(who, "przypomnij")
			stasiu.leave_post()
			gear.extra[WINE] = [PRICE, "kup_mgla"]
		Stage.CREW when who in AGREED and who not in invited:
			if node != AGREED[who][0]:
				_tell(who, node)
				return
			invited.append(who)
			_tell(who, AGREED[who][1])
			if who != "Mlody":                        # he will be along when nobody looks
				_seat(who, true)
		Stage.WINE, Stage.CONFESS:
			if who != "Krzychu":
				return
			if node == CURSES[stage]:
				_curse(null)
			else:
				_tell(who, node)
	_goal()


## A place at the table for Stasiu or Jacek; with `walks` they go there on foot.
func _seat(who: String, walks := false) -> void:
	var middle := Vector2(table.AT.x, table.AT.z)
	_who(who).post(middle + Vector2(SIT[who], 0), middle, true, walks)


func _posted(who: String) -> bool:
	return who in invited and _who(who).state == "post"


## Would the player notice somebody appearing or vanishing at `p`?
func _in_view(p: Vector3) -> bool:
	var to: Vector3 = p - player.global_position
	return to.length() < 4.0 or to.length() < UNSEEN and player.cam.is_position_in_frustum(p + Vector3.UP)


## Whoever has agreed to come turns up at the table while the player looks elsewhere.
func _gather() -> void:
	var place: Vector3 = table.global_position
	if not _in_view(place):
		if "Stasiu" in invited and stasiu.state != "post" and stasiu.dialogue == null and not _in_view(stasiu.global_position):
			_seat("Stasiu")
		if "Mlody" in invited and mlody.state != "post" and mlody.dialogue == null and not _in_view(mlody.actor.global_position):
			mlody.post(MLODY_AT, Vector2(place.x, place.z))
		# The one who has given up drinking happens to be passing by.
		if "Stasiu" in invited and krzychu.at != "lane" and krzychu.dialogue == null and not _in_view(krzychu.global_position):
			_hush("Krzychu", true)
			krzychu.keep_at("lane")
	if AGREED.keys().all(_posted):
		stage = Stage.TABLE
		for who: String in AGREED:
			_hush(who, true)
		table.spot.prompt = "Siadaj z ekipą"
		table.spot.enabled = true


## While hushed they do not offer to talk and do not call after the player.
func _hush(who: String, on: bool) -> void:
	if on:
		_who(who).remove_meta(&"dialogue_override")
		_who(who).set_meta(&"no_talk", true)
	elif _who(who).has_meta(&"no_talk"):
		_who(who).remove_meta(&"no_talk")


## All four in their places at the table.
func _company() -> void:
	for who: String in ["Krzychu", "Stasiu", "Walker", "Mlody"]:
		_hush(who, true)
	krzychu.keep_at("table")
	krzychu.glory = 0.22                              # so near, his halo would drown the lantern and himself
	_seat("Stasiu")
	_seat("Walker")
	mlody.post(MLODY_AT, Vector2(table.AT.x, table.AT.z))


## Everybody back to his own life.
func _send_home() -> void:
	for who: String in ["Krzychu", "Stasiu", "Walker", "Mlody"]:
		_hush(who, false)
		_who(who).remove_meta(&"dialogue_override")
	krzychu.glory = 1.0
	if jacek.state in ["post", "to_post"] or jacek.stand_left == INF:
		jacek.go_home()
	if mlody.state in ["post", "talk"]:
		mlody.go_home()


## Lines one after another, each when the one before has gone and no window is open.
func _say_all(lines: Array) -> void:
	for line: Array in lines:
		while caption.left > 0.0 or not get_tree().get_nodes_in_group("modal").is_empty():
			await get_tree().process_frame
		_say(line[0], line[1], line[2])


func _mouths() -> Dictionary:
	return {"Krzychu": krzychu.voice, "Stasiu": stasiu.voice, "Jacek": jacek.voice, "Młody": mlody.voice}


func _say(who: String, text: String, take: String) -> void:
	if who == "Ty":
		caption.say(text, take)
	else:
		caption.say(who + "  —  " + text, "res://characters/%s/%s.mp3" % [TAKES[who], take], _mouths()[who])
	if who == "Krzychu":
		krzychu.wave_time = 0.0
	krzychu.dark_left = maxf(krzychu.dark_left, caption.left + 2.0)       # what they shout at night anyway can wait
	jacek.night_left = maxf(jacek.night_left, caption.left + 2.0)


## Seconds until Krzychu has finished what he is saying.
func _rest() -> float:
	return krzychu.voice.stream.get_length() - krzychu.voice.get_playback_position() if krzychu.voice.playing else 0.0


# ---------------------------------------------------------------- the curse
func _curse(box: DialogueBox) -> void:
	stage = Stage.DUSK
	gear.extra.clear()
	if table:
		table.spot.enabled = false
	krzychu.wave_time = 0.0
	story.curse()
	var after: Array = day["po"]
	var today := number
	await get_tree().create_timer(maxf(1.4, _rest()), false).timeout
	if is_instance_valid(box) and not box.is_queued_for_deletion():
		box.close()
	for who: String in ["Krzychu", "Stasiu"]:
		_who(who).remove_meta(&"dialogue_override")
	_goal()
	await _say_all(after)
	match today:
		0:
			krzychu.let_go()
		1:
			table.set_bottle(false)                   # he takes it along


# ---------------------------------------------------------------- at the table
func _at_table(_player: Node) -> void:
	if stage == Stage.POUR:
		player.inventory.erase(WINE)
		table.set_bottle(true)
		table.spot.enabled = false
		gear._ring(0.8)
		stage = Stage.DRINK
		_goal()
		return
	talk = _open(day["Stół"], talk_from, func(node: String) -> void:
		talk = null
		talk_from = node
		if stage == Stage.TABLE and node == CURSES[Stage.TABLE]:
			_curse(null))
	_follow_talk()


## A conversation of several people at the table.
func _open(words: Dictionary, start: String, done: Callable) -> DialogueBox:
	var box := DialogueBox.new()
	table.add_child(box)
	var data := words.duplicate()
	data["start"] = start
	data["done"] = done
	data["mouths"] = _mouths()
	box.open(data, "res://characters", null, player)
	return box


## The bottle comes out, Krzychu comes for it, and whoever speaks moves his hands.
func _follow_talk() -> void:
	var seen := ""
	while is_instance_valid(talk):
		if talk.node_id != seen:
			seen = talk.node_id
			if seen != "start":
				if not is_instance_valid(table.bottle):
					table.set_bottle(true)
					gear._ring(0.8)
				if krzychu.at != "table":
					if krzychu.at == "lane":
						krzychu._go("table")
					else:
						krzychu.keep_at("table")
			if day["Stół"]["nodes"][seen]["speaker"] == "Krzychu" and krzychu.state != "walk":
				krzychu.wave_time = 0.0
		await get_tree().process_frame


# ---------------------------------------------------------------- the third night
func _told() -> void:
	knows = true
	caption.say("Mikuś  —  " + day["ty"])
	main.get_node("Mikus")._say(preload("res://characters/mikus/ty.mp3"), 0.0, Vector2.ONE)
	await get_tree().create_timer(3.4, false).timeout
	if stage == Stage.WITNESS:
		stage = Stage.QUIET
		_goal()
	_say_all([["Ty", day["szklanka"], "pt_szklanka"]])


# ---------------------------------------------------------------- the last night
func _drinking(dt: float) -> void:
	var to: Vector3 = player.global_position - table.global_position
	var was := near_table
	near_table = Vector2(to.x, to.z).length() < RING
	shout_left -= dt
	if near_table != was:
		_goal()
		if was and shout_left <= 0.0:
			shout_left = 12.0
			_say("Krzychu", day["odszedl"], "so_leziesz")
	var lines: Array = day["przy stole"]
	if next_line < lines.size() and near_table and caption.left <= 0.0 and story.left <= lines[next_line][0] * night_length(story.night_time):
		_say(lines[next_line][1], lines[next_line][2], lines[next_line][3])
		next_line += 1
	shovel_left -= dt
	if shovel_left <= 0.0:
		shovel_left = 0.4
		var from: Vector3 = mlody.actor.global_position
		for s: Node3D in pack.hunters + pack.spiders:
			if s.visible and s.state not in ["off", "gone", "crushed", "leap", "latch"] and s.global_position.distance_to(from) < SHOVEL:
				shovel_left = SHOVEL_REST
				_shovel(s)
				break


func _shovel(s: Node3D) -> void:
	mlody.strike(s.global_position)
	await get_tree().create_timer(mlody.BLOW, false).timeout
	if s.global_position.distance_to(mlody.actor.global_position) < SHOVEL + 0.8:
		pack.club(s)


## The clock has run out. Whoever is on the player now finishes first; then everything stops.
func midnight() -> void:
	if stage != Stage.DRINK:
		return
	stage = Stage.MIDNIGHT
	while player.stunned > 0.0 or pack.attacker != null or not get_tree().get_nodes_in_group("modal").is_empty():
		await get_tree().process_frame
		if stage != Stage.MIDNIGHT:
			return                                    # that was the end of him: the night starts again
	_stop_monsters()
	caption.hush()
	story.atmo.set_flashlight(false)                  # even the torch: only the lantern on the table burns
	await _turn_to(table.global_position + Vector3(0, 1.45, -1.2))
	var node := ["start"]
	while node[0] != "odwolanie":
		var box := _open(day["Północ"], node[0], func(last: String) -> void: node[0] = last)
		await box.closed
		await get_tree().process_frame
	_hold_player(true)                                # until Sunday he can only look up
	krzychu.wave_time = 0.0
	_ascend()
	await get_tree().create_timer(clampf(_rest(), 3.6, 7.0), false).timeout
	story._dawn()


func _monsters() -> Array:
	return pack.spiders + pack.hunters + get_tree().get_nodes_in_group("centipedes") + get_tree().get_nodes_in_group("storks")


func _stop_monsters() -> void:
	pack.grace = INF
	pack.rest = INF
	main.get_node("Mikus")._vanish()
	frozen.assign(_monsters() + [main.get_node("Mikus")])
	for beast in frozen:
		beast.process_mode = Node.PROCESS_MODE_DISABLED


## Heaven takes him at his word: everything goes up.
func _ascend() -> void:
	create_tween().tween_property(krzychu, "glory", 2.6, 2.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	create_tween().tween_property(player.cam, "rotation:x", 0.42, 2.8).set_trans(Tween.TRANS_SINE).set_delay(0.5)
	for beast: Node3D in _monsters():
		if beast.visible and beast not in pack.hunters:
			_lift(beast, randf_range(0.0, 0.7), 60.0)
	for i in pack.hunters.size():
		var spider: Node3D = pack.hunters[i]
		spider.visible = i < RISEN
		if i < RISEN:                                 # out of the ground, one after another
			var share: float = (i * 3 % RISEN + 0.5) / RISEN
			spider.global_position = Vector3(YARD.position.x + YARD.size.x * share, -1.4, YARD.position.y + YARD.size.y * randf())
			_lift(spider, 0.16 * i, 26.0)


func _lift(beast: Node3D, delay: float, height: float) -> void:
	var tw := create_tween()
	tw.tween_interval(delay)
	tw.tween_property(beast, "position:y", beast.position.y + height, 2.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(beast, "rotation:y", beast.rotation.y + randf_range(-2.5, 2.5), 2.6)


func _hold_player(on: bool) -> void:
	player.set_physics_process(not on)
	player.set_process_unhandled_input(not on)


func _turn_to(point: Vector3) -> void:
	_hold_player(true)
	var to: Vector3 = point - player.cam.global_position
	var turn := wrapf(atan2(-to.x, -to.z) - player.rotation.y, -PI, PI)
	var tw := create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	tw.tween_property(player, "rotation:y", player.rotation.y + turn, 0.7)
	tw.tween_property(player.cam, "rotation:x", atan2(to.y, Vector2(to.x, to.z).length()), 0.7)
	await tw.finished


# ---------------------------------------------------------------- Sunday
func _sunday() -> void:
	for beast in frozen:
		beast.process_mode = Node.PROCESS_MODE_INHERIT
	frozen.clear()
	var killed: int = pack.score                      # reset_all() forgets it, and the last screen tells it (finale.gd)
	pack.reset_all()
	pack.score = killed
	table.set_bottle(true)                            # as they left it at 23:59
	_hold_player(false)
	bus = preload("res://story/bus.gd").new()
	add_child(bus)
	bus.position = preload("res://story/arrival.gd").STOP
	bus.show_town("WARSZAWA")
	bus.animate(0.0, 1.0)
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(9.6, 3.0, 2.5)
	shape.position.y = 1.6
	body.add_child(shape)
	bus.add_child(body)
	door = Interactable.new()
	door.prompt = "Wsiadaj. Warszawa, kurwa!"
	door.reach = 2.8
	add_child(door)
	door.global_position = DOOR
	door.used.connect(_board)
	krzychu.keep_at("stop")
	stasiu.post(AT_STOP["Stasiu"], AT_STOP["Stasiu"] + Vector2.UP)
	jacek.post(AT_STOP["Walker"], AT_STOP["Walker"] + Vector2.UP)
	mlody.post(AT_STOP["Mlody"], AT_STOP["Mlody"] + Vector2.UP)
	for who: String in ["Krzychu", "Stasiu", "Walker", "Mlody"]:
		_tell(who, "start")
	stage = Stage.BUS


func _board(_player: Node) -> void:
	stage = Stage.GONE
	door.enabled = false
	for who: String in ["Krzychu", "Stasiu", "Walker", "Mlody"]:
		_hush(who, true)
	stasiu.waves = true
	_goal()
	story.busy = true
	var finale := preload("res://story/finale.gd").new()
	finale.bus = bus
	finale.words = day["odjazd"]
	add_child(finale)
