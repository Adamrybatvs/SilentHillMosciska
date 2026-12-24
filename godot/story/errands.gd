## Friday's errands: how a stranger with a hundred-zloty note earns the change for his bus ticket
## before Jacek pours him "just one".
##   SHOP     Halinka sends him round the village with quark and cigarettes;
##   MLODY    quark for Młody;
##   COUNT    counts Młody's reps aloud, E at the top of each; a child behind the hedge says "Pięć";
##   KRZYCHU  Krzychu seizes the cigarettes as customs duty;
##   KEYS     his keys lie in the ditch behind the monument, under a bottle cap and a spoon;
##   RETURN   keys for cigarettes;
##   EWONKA   delivers them. On the way Marian may ask for his butter through the kitchen window;
##   GALLERY  Jacek sings in the gallery, louder and louder on the way there, and asks three
##            questions from the plaques. A wrong answer sends the player back to look;
##   BOOK     the guest book by the door. Closing it emits `finished`.
## All texts and voice files are in friday.json. A line without its recording is shown as text only.
## From the first frame of Friday nobody wanders off: Krzychu and Stasiu wait at the end of their
## drive, Jacek is in the gallery and nobody else visits it (gallery/visits.gd).
extends Node

signal finished
## For the guard lady, who is not in the game yet ("Proszę nie dotykać. Pan już dzisiaj był."):
## "enter" when the player first steps into the gallery, "book" when he has read the guest book.
signal lady_cue(moment: String)

const Things = preload("res://story/items.gd")

enum Stage { SHOP, MLODY, COUNT, KRZYCHU, KEYS, RETURN, EWONKA, GALLERY, BOOK }

const RED_HOUSE := "Dom z czerwonej cegły przy głównej drodze, za przystankiem, po lewej."
const GOALS := {
	Stage.SHOP: ["18:35", "Zapytaj w sklepie o bilet do miasta. Z wiaty na drogę i w lewo."],
	Stage.MLODY: ["18:50", "Zanieś twaróg Młodemu. Ćwiczy szpadlem w ogrodzie między sklepem a przystankiem, po lewej."],
	Stage.COUNT: ["18:55", "Policz Młodemu powtórzenia. Licz, kiedy szpadel jest u góry."],
	Stage.KRZYCHU: ["19:00", "Zanieś Ewonce fajki. " + RED_HOUSE],
	Stage.KEYS: ["19:05", "Krzychu wziął fajki na cło. Znajdź jego klucze w rowie, za pomnikiem Grzegorza."],
	Stage.RETURN: ["19:15", "Oddaj Krzychowi klucze i odbierz fajki."],
	Stage.EWONKA: ["19:20", "Zanieś Ewonce fajki. " + RED_HOUSE],
	Stage.GALLERY: ["19:25", "Znajdź Jacka w galerii. Od domu Ewonki w prawo, do końca wsi. Czerwony dach."],
	Stage.BOOK: ["19:40", "Wpisz się do księgi gości. Leży przy drzwiach galerii."],
}
# What people say from each stage on: the first node of their talk in friday.json, "" for everyday talk.
const TALK := {
	Stage.SHOP: {"Halinka": "start", "Mlody": "start", "Krzychu": "start", "Stasiu": "start",
		"Ewonka": "start", "Walker": "start"},
	Stage.MLODY: {"Halinka": "autobus", "Marysia": "start", "Mlody": "twarog", "Krzychu": "", "Stasiu": "",
		"Ewonka": "czeka"},
	Stage.COUNT: {"Mlody": "dzieciak"},
	Stage.KRZYCHU: {"Mlody": "", "Krzychu": "kontrola"},
	Stage.KEYS: {"Krzychu": "klucze"},
	Stage.RETURN: {"Krzychu": "kluczyki"},
	Stage.EWONKA: {"Krzychu": "galeria", "Ewonka": "gmina"},
	Stage.GALLERY: {"Ewonka": "droga", "Walker": "echo"},
	Stage.BOOK: {"Walker": "party"},
}
# Whose talk completes a stage, and the nodes where it may end. Left earlier, it goes on from there.
const LAST := {
	Stage.SHOP: ["Halinka", "autobus"],
	Stage.MLODY: ["Mlody", "policz"],
	Stage.COUNT: ["Mlody", "dzieciak"],
	Stage.KRZYCHU: ["Krzychu", "klucze", "stasiu"],
	Stage.RETURN: ["Krzychu", "kluczyki", "galeria"],
	Stage.EWONKA: ["Ewonka", "droga"],
	Stage.GALLERY: ["Walker", "party"],
}
const QUESTIONS := ["zbroja", "bukiety", "anna"]
const COUNTS := ["raz", "dwa", "trzy", "cztery"]
const FINDS := ["kapsel", "lyzka", "klucze"]          # in this order, whichever spot is searched first
const KEPT := {"kapsel": "Dwa kapsle", "lyzka": "Łyżka z rowu"}   # he pockets these too; the keys come with RETURN
const DITCH := [Vector2(-79.2, 24.3), Vector2(-76.4, 23.9), Vector2(-73.8, 24.5)]
const TWAROG := "Twaróg dla Młodego"
const FAJKI := "Fajki dla Ewonki"
const KLUCZE := "Klucze Krzycha"
const DROBNE := "Drobne na bilet"
const JACEK_SPOT := Vector3(-1.9, 0, 4.5)             # gallery's own coordinates; out of earshot of the book
const STASIU_SPOT := Vector2(-108.3, 5.3)             # abreast of Krzychu, who turns to him while they talk
const DOORWAY := Vector3(1.65, 0, 0.4)
const HEDGE := Vector3(3.4, 1.0, 2.6)                 # Młody's coordinates, behind the privet
const MARIAN_EAR := Vector3(-7.2, 1.95, 1.52)         # at the open kitchen window

var stage := Stage.SHOP
var started := false
var story: Node
var main: Node
var player: Node
var krzychu: Node
var mlody: Node
var jacek: Node
var marian: Node
var gallery: Node3D
var texts: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://story/friday.json"))
var caption := Label.new()
var caption_left := 0.0
var hero := AudioStreamPlayer.new()
var child := AudioStreamPlayer3D.new()
var counted := 0
var last_rep := -1
var stopping := false                                 # the player is being turned to Krzychu
var spots: Array[Interactable] = []
var found := 0
var held: Node3D                                      # the find before the player's eyes
var butter: Interactable
var butter_asked := false
var serenade := false                                 # Jacek's song carries over the village
var inside := false
var song := {}                                        # his everyday loudness, to put back


func _ready() -> void:
	name = "Errands"
	story = get_parent()
	main = story.main
	player = main.player
	jacek = main.walker
	gallery = main.get_node("Gallery")
	krzychu = main.get_node("Krzychu")
	mlody = main.get_node("Mlody")
	marian = main.get_node("Marian")
	hero.bus = &"SFX"
	add_child(hero)
	child.unit_size = 5.0
	child.bus = &"SFX"
	mlody.add_child(child)
	child.position = HEDGE
	_make_caption()
	# Every question has its own copy of "zle", so that Jacek repeats the one that was missed.
	var quiz: Dictionary = texts["Walker"]["nodes"]
	for q in QUESTIONS:
		quiz["zle:" + q] = quiz["zle"]
		for answer in quiz[q]["choices"]:
			if answer["next"] == "zle":
				answer["next"] = "zle:" + q
	_post_everyone.call_deferred()                    # after Stasiu has taken his first place, also deferred


func _make_caption() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	layer.add_child(caption)
	caption.anchor_left = 0.17
	caption.anchor_right = 0.83
	caption.anchor_top = 1.0
	caption.anchor_bottom = 1.0
	caption.offset_top = -156
	caption.offset_bottom = -156
	caption.grow_vertical = Control.GROW_DIRECTION_BEGIN
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	caption.add_theme_font_size_override("font_size", 23)
	caption.add_theme_color_override("font_color", Color("fff0cb"))
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color(0.02, 0.02, 0.02, 0.78)
	panel.set_content_margin_all(12)
	caption.add_theme_stylebox_override("normal", panel)
	caption.hide()


## Friday's places. The bus is still on its way, so nobody sees them move.
func _post_everyone() -> void:
	krzychu.at = "mouth"
	krzychu.path.clear()
	var spot: Vector2 = krzychu.SPOTS["mouth"][0]
	krzychu.global_position = Vector3(spot.x, krzychu._ground_y(Vector3(spot.x, 0, spot.y)), spot.y)
	krzychu.rotation.y = krzychu.SPOTS["mouth"][1]
	krzychu.track = krzychu.position
	krzychu._set_state("stand")
	krzychu.stand_left = INF
	krzychu.visit_left = INF
	var stasiu := main.get_node("Stasiu")
	stasiu.stays = true
	stasiu._place_beside()
	stasiu.global_position = Vector3(STASIU_SPOT.x, stasiu._ground_y(Vector3(STASIU_SPOT.x, 0, STASIU_SPOT.y)), STASIU_SPOT.y)
	stasiu._face(krzychu.global_position, 1.0)
	stasiu._set_state("stand")
	marian.idle_left = INF
	# In this group Marian knows that Jacek is away, and says so when he calls him.
	jacek.add_to_group("gallery_visitor")
	jacek._set_state("stand")
	jacek.stand_left = INF
	jacek.global_position = gallery.to_global(JACEK_SPOT)
	var to_door: Vector3 = gallery.to_global(DOORWAY) - jacek.global_position
	jacek.rotation.y = atan2(-to_door.x, -to_door.z)
	gallery.book.enabled = false
	gallery.entry.hide()


func start() -> void:
	started = true
	_enter(Stage.SHOP)


func _enter(next: Stage) -> void:
	stage = next
	story.objective.text = "PIĄTEK  %s   /   Nie te Mościska\n%s" % GOALS[stage]
	for who in TALK[stage]:
		_talk(who, TALK[stage][who])
	match stage:
		Stage.MLODY:
			player.inventory.append_array([TWAROG, FAJKI])
			story._show_note("Masz twaróg i fajki w reklamówce.", 1.6)
		Stage.COUNT:
			player.inventory.erase(TWAROG)
			counted = 0
			last_rep = -1
			mlody.stop_idx = 1                        # his curls, at the front of the garden
			mlody.act_idx = 0
			mlody.state = "walk"
			mlody.bark_cooldown = INF
		Stage.KRZYCHU:
			mlody.act_duration = 0.0
			mlody.bark_cooldown = 6.0
			mlody.talk_hint.text = "[E]  Pogadaj z Młodym"
		Stage.KEYS:
			player.inventory.erase(FAJKI)
			_fill_ditch()
		Stage.RETURN:
			player.inventory.append(KLUCZE)
		Stage.EWONKA:
			player.inventory.erase(KLUCZE)
			player.inventory.append(FAJKI)
		Stage.GALLERY:
			player.inventory.erase(FAJKI)
			player.inventory.append(DROBNE)
			story._show_note("Ewonka zapłaciła drobnymi.\nNa bilet będzie w sam raz.", 2.2)
			_carry_song()
		Stage.BOOK:
			gallery.entry.show()
			gallery.book.kind = "use"
			gallery.book.prompt = "Wpisz się"
			gallery.book.enabled = true
			gallery.book.used.connect(_read_book, CONNECT_ONE_SHOT)


## `who` starts the next conversation at node `start`; "" gives back the everyday talk.
func _talk(who: String, start: String) -> void:
	var npc := main.get_node(who)
	if start == "":
		npc.remove_meta(&"dialogue_override")
		return
	var talk: Dictionary = texts[who].duplicate()
	talk["start"] = start
	talk["done"] = _talked.bind(who)
	npc.set_meta(&"dialogue_override", talk)


func _talked(node: String, who: String) -> void:
	var last: Array = LAST.get(stage, [""])
	if who != last[0]:
		return
	if node in last.slice(1):
		_enter(stage + 1)
	else:
		_talk(who, node.trim_prefix("zle:"))
	if who == "Walker":
		_hush_song()


func _process(dt: float) -> void:
	if not started:
		return
	var modal := not get_tree().get_nodes_in_group("modal").is_empty()
	caption_left -= dt
	caption.visible = caption_left > 0.0 and not modal
	match stage:
		Stage.COUNT:
			_watch_reps()
		Stage.KRZYCHU:
			if not modal and not stopping:
				_customs()
		Stage.GALLERY:
			if serenade:
				jacek.sing_left = minf(jacek.sing_left, 2.0)
			if not inside and _in_gallery():
				inside = true
				lady_cue.emit("enter")
	if stage in [Stage.EWONKA, Stage.GALLERY] and not butter_asked and not modal:
		_offer_butter()


## Shows line `id` of `who`, plays it on `source` when it has been recorded, and returns its length.
func _line(who: String, id: String, source: Node) -> float:
	var node: Dictionary = texts[who]["nodes"][id]
	var length := maxf(1.4, node["text"].length() / 13.0)
	var path: String = texts[who]["folder"].path_join(node["voice"].pick_random())
	if ResourceLoader.exists(path):
		source.stream = load(path)
		source.play()
		length = maxf(length, source.stream.get_length() + 0.3)
	caption.text = "%s  —  %s" % [texts[who]["speaker"], node["text"]]
	caption_left = length
	return length


func _wait(seconds: float) -> Signal:
	return get_tree().create_timer(seconds, false).timeout


# ---------------------------------------------------------------- Młody
## Where he is in the curl: 0 shovel down, 1 up.
func _lift() -> float:
	return 0.5 - 0.5 * cos(mlody.state_time * 3.8)


func _watch_reps() -> void:
	if mlody.state == "curl":
		mlody.act_duration = INF
	if counted < COUNTS.size():
		var word: String = texts["Ty"]["nodes"][COUNTS[counted]]["text"]
		mlody.talk_hint.text = "[E]  " + word if _can_count() else "Patrz na szpadel…"
	else:
		mlody.talk_hint.text = ""


func _can_count() -> bool:
	return counted < COUNTS.size() and mlody.state == "curl" and _lift() > 0.45 \
			and floori(mlody.state_time * 3.8 / TAU) != last_rep


## Runs before the villagers' _input (the story node comes last in the tree), so E counts here
## instead of talking.
func _input(e: InputEvent) -> void:
	if not started or stage != Stage.COUNT or not mlody.can_talk or not e.is_action_pressed("interact"):
		return
	get_viewport().set_input_as_handled()
	if not _can_count():
		return
	last_rep = floori(mlody.state_time * 3.8 / TAU)
	_line("Ty", COUNTS[counted], hero)
	counted += 1
	if counted == COUNTS.size():
		_someone_says_five()


func _someone_says_five() -> void:
	await _wait(1.5)
	await _wait(_line("Mikus", "piec", child) + 0.9)
	await _wait(_line("Ty", "slyszales", hero))
	if mlody.dialogue == null and player.global_position.distance_to(mlody.actor.global_position) < 12.0:
		mlody.start_dialogue()
	else:
		_enter(Stage.KRZYCHU)


# ---------------------------------------------------------------- Krzychu
func _customs() -> void:
	var to: Vector3 = player.global_position - krzychu.global_position
	if absf(to.x) > 6.5 or absf(to.z) > 13.0 or krzychu.dialogue or player.stunned > 0.0:
		return
	stopping = true
	krzychu.wave_time = 0.0
	var look: Vector3 = krzychu.global_position + Vector3.UP * 1.6 - player.cam.global_position
	var turn := wrapf(atan2(-look.x, -look.z) - player.rotation.y, -PI, PI)
	var tw := create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	tw.tween_property(player, "rotation:y", player.rotation.y + turn, 0.5)
	tw.tween_property(player.cam, "rotation:x", atan2(look.y, Vector2(look.x, look.z).length()), 0.5)
	await tw.finished
	if krzychu.dialogue == null and get_tree().get_nodes_in_group("modal").is_empty():
		krzychu.start_dialogue()
		await krzychu.dialogue.closed
		# Closed too early: ask again once he has walked away and come back.
		while stage == Stage.KRZYCHU and player.global_position.distance_to(krzychu.global_position) < 16.0:
			await _wait(0.5)
	stopping = false


func _fill_ditch() -> void:
	for p: Vector2 in DITCH:
		var spot := Interactable.new()
		spot.prompt = "Pogrzeb w trawie"
		spot.reach = 2.6
		spot.once = true
		add_child(spot)
		var from := Vector3(p.x, 1.5, p.y)
		var hit := main.get_world_3d().direct_space_state.intersect_ray(
				PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 3.0, 1)) as Dictionary
		spot.position = Vector3(p.x, (hit["position"].y if hit else 0.0) + 0.1, p.y)
		spot.add_child(_glint())
		spot.used.connect(_dig.bind(spot))
		spots.append(spot)


func _dig(_player: Node, spot: Interactable) -> void:
	var what: String = FINDS[found]
	found += 1
	for c in spot.get_children():
		c.queue_free()
	_hold_up(Things.model(what), _line("Ty", what, hero))
	if what in KEPT:
		player.inventory.append(KEPT[what])
	if found == FINDS.size():
		_enter(Stage.RETURN)


## Lifts the find before the player's eyes for a moment; in the grass nobody would see it.
func _hold_up(thing: Node3D, seconds: float) -> void:
	if is_instance_valid(held):
		held.queue_free()
	held = thing
	player.cam.add_child(thing)
	for mesh in thing.find_children("*", "MeshInstance3D", true, false):
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	thing.position = Vector3(0.0, -0.36, -0.42)
	thing.rotation = Vector3(1.0, 0.5, 0.0)
	var tw := thing.create_tween().set_trans(Tween.TRANS_SINE)
	tw.tween_property(thing, "position:y", -0.045, 0.45).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(thing, "rotation:y", -0.35, 0.45 + seconds)
	tw.tween_property(thing, "position:y", -0.36, 0.3).set_ease(Tween.EASE_IN)
	tw.tween_callback(thing.queue_free)


## A small star of light in the grass.
func _glint() -> MeshInstance3D:
	var star := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.22, 0.22)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	var glow := GradientTexture2D.new()
	glow.fill = GradientTexture2D.FILL_RADIAL
	glow.fill_from = Vector2(0.5, 0.5)
	glow.fill_to = Vector2(1.0, 0.5)
	glow.gradient = Gradient.new()
	glow.gradient.offsets = [0.0, 0.18, 1.0]
	glow.gradient.colors = [Color(1, 0.97, 0.85), Color(0.55, 0.5, 0.36), Color.BLACK]
	mat.albedo_texture = glow
	quad.material = mat
	star.mesh = quad
	star.position.y = 0.16
	var tw := star.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	tw.tween_property(star, "scale", Vector3.ONE * 0.35, 0.8)
	tw.tween_property(star, "scale", Vector3.ONE, 0.5)
	tw.tween_interval(randf_range(0.3, 0.7))
	return star


# ---------------------------------------------------------------- Marian's butter
func _offer_butter() -> void:
	if not marian.built or marian.state != "idle" or player.global_position.distance_to(MARIAN_EAR) > 24.0:
		return
	butter_asked = true
	marian.lean_out()
	while marian.state != "favour":
		await get_tree().process_frame
	butter = Interactable.new()
	butter.prompt = "W drzwiczkach. Przed samym nosem."
	butter.reach = 4.2
	butter.once = true
	butter.position = MARIAN_EAR
	add_child(butter)
	butter.used.connect(_found_butter)
	marian.speaking = marian.voice
	_line("Marian", "maslo", marian.voice)
	while marian.state == "favour":
		await get_tree().process_frame
	butter.queue_free()                               # he has given up waiting, or got his answer
	marian.idle_left = randf_range(25.0, 45.0)


func _found_butter(_player: Node) -> void:
	marian.state_time = 0.0
	marian.speaking = marian.voice
	await _wait(_line("Marian", "jest", marian.voice) + 0.3)
	marian.favour = false
	var iwona := main.get_node("Ewonka")
	if iwona.dialogue == null:
		_line("Ewonka", "kielbasa", iwona.voice)


# ---------------------------------------------------------------- gallery
func _in_gallery() -> bool:
	var p: Vector3 = gallery.to_local(player.global_position)
	return p.z > 0.4 and p.z < 7.0 and absf(p.x + 0.5) < 7.3 and absf(p.y) < 2.0


## His song reaches a good way down the road, so that it grows on the way from Ewonka's.
func _carry_song() -> void:
	serenade = true
	var s: AudioStreamPlayer3D = jacek.singing
	song = {"unit_size": s.unit_size, "max_distance": s.max_distance, "max_db": s.max_db}
	s.unit_size = 24.0                                # silent at Ewonka's, 225 m away; full from 24 m
	s.max_distance = 260.0
	s.max_db = -3.0


func _hush_song() -> void:
	serenade = false
	for key in song:
		jacek.singing.set(key, song[key])


func _read_book(_player: Node) -> void:
	var box := DialogueBox.new()
	add_child(box)
	box.closed.connect(_shut_book, CONNECT_ONE_SHOT)
	box.open({"speaker": gallery.book.title, "start": "start",
		"nodes": {"start": {"text": gallery.book.text, "end": true}}}, "", null, player)


func _shut_book() -> void:
	gallery.book.enabled = false
	lady_cue.emit("book")
	await _wait(0.7)
	await _wait(_line("Ty", "pismo", hero) + 1.8)
	_let_everyone_go()
	finished.emit()


## Back to ordinary life, before the comic and the days that follow.
func _let_everyone_go() -> void:
	started = false
	caption.hide()
	for who in texts:
		var npc := main.get_node_or_null(who)
		if npc:
			npc.remove_meta(&"dialogue_override")
	_hush_song()
	child.queue_free()
	krzychu.stand_left = randf_range(10.0, 25.0)
	krzychu.visit_left = randf_range(240.0, 480.0)
	main.get_node("Stasiu").stays = false
	jacek.remove_from_group("gallery_visitor")
	jacek.singing.stop()
	jacek.global_position = jacek.home
	jacek.rotation.y = jacek.HOME_YAW
	jacek.stand_left = randf_range(16.0, 30.0)
	gallery.book.kind = "read"
	gallery.book.prompt = ""
	gallery.book.enabled = true
