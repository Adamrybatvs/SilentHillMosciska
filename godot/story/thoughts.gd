## What the hero mutters to himself about the village: each text once in a game, when he comes up to the
## thing and looks at it. Texts in thoughts.json, his takes in characters/player/voice/wies_<name>.mp3.
##   Places  - PLACES, plus the third hydrant he passes and three of the gallery's works seen.
##   People  - after Krzychu has sent him to China or Stasiu has asked whose he is; Jacek singing, Marianna
##             coming past with her jar for the third time, Marian with his rake, Młody lifting the shovel.
##   Night   - the first spider and the bird on the roof. The rest is for the day only.
## He keeps quiet while somebody speaks nearby, while a window is open and for GAP seconds after a remark.
extends Node

const GAP := 18.0                                     # seconds between two remarks
const HEARD := 14.0                                   # metres: whoever speaks closer has the word
const PLACES := {                                     # what he looks at, how far, how straight (cosine), from which side
	"pomnik": [Vector3(-81.5, 1.6, 20.7), 7.5, 0.9],
	"blizniak": [Vector3(38.4, 2.6, 21.4), 17.0, 0.86],
	"rura": [Vector3(-36.0, 3.0, -2.6), 15.0, 0.88],
	"skrzynki": [Vector3(175.0, 3.0, 23.0), 14.0, 0.86],
	"lemiesz": [Vector3(223.85, 1.65, 2.75), 6.5, 0.93, Vector3(0, 0, 1)],
	"murawa": [Vector3(251.2, 1.2, -16.9), 11.0, 0.9],
	"galeria": [Vector3(213.0, 1.9, 34.1), 12.0, 0.88, Vector3(0, 0, -1)],
	"kartka": [Vector3(-178.9, 2.36, 17.2), 6.5, 0.955],
	"wina": [Vector3(-170.4, 1.6, 16.2), 4.0, 0.93],
	"kalendarz": [Vector3(-174.0, 1.85, 19.3), 5.0, 0.955],
}
const HYDRANTS := [Vector2(-127.4, 2.7), Vector2(-63.0, 5.5), Vector2(-5.0, 18.4), Vector2(57.6, 18.1),
	Vector2(130.4, 17.6), Vector2(198.6, 18.0), Vector2(272.5, -1.3)]
const FACES := {                                      # in the gallery's own coordinates (gallery.gd): fur, armour, Anna
	"futro": Vector3(-7.6, 1.6, 1.98), "zbroja": Vector3(-4.84, 1.6, 6.8), "anna": Vector3(4.21, 1.6, 6.8)}
const PASSES := 3

var texts: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://story/thoughts.json"))
var said := {}
var main: Node
var player: Node
var cam: Camera3D
var atmo: Node
var caption: CanvasLayer                              # shared with the bag: he has one mouth
var speakers: Array[Node] = []                        # everybody with a "voice"
var saying := false
var rest := 8.0
var look_left := 0.0
var held := {}                                        # name -> seconds he has been looking at it
var hydrants: Array[Vector2] = []
var faces := {}
var passes := 0
var passing := false
var sent_to_china := false
var asked_whose := false


func _ready() -> void:
	name = "Thoughts"
	main = get_parent()
	player = main.player
	cam = player.cam
	await main.ready
	atmo = main.get_node("Atmosphere")
	caption = main.gear.caption
	for n in main.get_children():
		if n.get("voice") is AudioStreamPlayer3D:
			speakers.append(n)


func _process(dt: float) -> void:
	if atmo == null:
		return
	rest -= dt
	if saying:
		if not get_tree().get_nodes_in_group("modal").is_empty():
			caption.voice.stop()                      # a conversation begins: he shuts up
			caption.left = 0.0
		saying = caption.left > 0.0
		if saying:
			return
		rest = GAP
	look_left -= dt
	if look_left > 0.0:
		return
	var step := 0.2 - look_left
	look_left = 0.2
	if player.flying or player.stunned > 0.0:
		return
	if atmo.mode == "night":
		_night()
	elif atmo.mode == "day":
		_people()
		_places(step)


## He says it if nothing stands in the way; true when he does.
func _say(what: String) -> bool:
	if what in said or rest > 0.0 or _busy():
		return false
	said[what] = true
	saying = true
	caption.say(texts[what], "wies_" + what)
	return true


## Somebody else has the word, or the story is doing something to him.
func _busy() -> bool:
	if caption.left > 0.0 or not get_tree().get_nodes_in_group("modal").is_empty():
		return true
	for n in speakers:
		if is_instance_valid(n) and (n.get("dialogue") != null or _talks(n.voice)):
			return true
	if _talks(main.get_node("Marian").outing.voice):
		return true
	var visits: Node = main.get_node("Gallery").get("visits")
	if visits and visits.voice_playing:
		return true
	var story := main.get_node_or_null("Outbreak")
	if story == null:
		return false
	if story.busy or story.returning or story.has_node("Hangover") or story.note and story.note.modulate.a > 0.05 \
			or story.note_voice and story.note_voice.playing:
		return true
	if story.days and story.days.caption.left > 0.0:
		return true
	var errands := story.get_node_or_null("Errands")
	return errands != null and (errands.stopping or errands.held != null or errands.caption_left > 0.0 or errands.hero.playing)


func _talks(voice: AudioStreamPlayer3D) -> bool:
	return voice != null and voice.playing and voice.global_position.distance_to(cam.global_position) < HEARD


## `at` is no further than `far`, within the cone and not behind anything.
func _sees(at: Vector3, far: float, cone := 0.9) -> bool:
	var to := at - cam.global_position
	if to.length() > far or (-cam.global_basis.z).dot(to.normalized()) < cone:
		return false
	var ray := PhysicsRayQueryParameters3D.create(cam.global_position, at, 1)
	var hit := cam.get_world_3d().direct_space_state.intersect_ray(ray)
	return hit.is_empty() or hit.position.distance_to(at) < 2.2


## Looked at it for `long` seconds, which a glance in passing is not.
func _looked(what: String, seen: bool, step: float, long := 0.8) -> bool:
	held[what] = held.get(what, 0.0) + step if seen else 0.0
	return held[what] >= long


# ---------------------------------------------------------------- places
func _places(step: float) -> void:
	for what: String in PLACES:
		if what in said:
			continue
		var p: Array = PLACES[what]
		var side: bool = p.size() < 4 or (cam.global_position - p[0]).dot(p[3]) > 0.0
		if _looked(what, side and _sees(p[0], p[1], p[2]), step):
			_say(what)
	if "hydrant" not in said:
		for h: Vector2 in HYDRANTS:
			if h not in hydrants and _sees(Vector3(h.x, 0.8, h.y), 8.0, 0.8):
				# The third one counts only when he can say so: the fourth would make a liar of him.
				if hydrants.size() < 2 or _say("hydrant"):
					hydrants.append(h)
	if "ryj" not in said:
		var gallery: Node3D = main.get_node("Gallery")
		for f: String in FACES:
			if f not in faces and _looked(f, _sees(gallery.to_global(FACES[f]), 4.2, 0.88), step, 1.0):
				faces[f] = true
		if faces.size() == FACES.size():
			_say("ryj")


# ---------------------------------------------------------------- people
func _people() -> void:
	var krzychu: Node = main.get_node("Krzychu")
	if krzychu.voice.playing:
		sent_to_china = _near(krzychu, 9.0) and krzychu.voice.stream in krzychu.LINES + krzychu.STARE_LINES + krzychu.SHOUT_LINES
	elif sent_to_china:
		sent_to_china = false
		_say("chiny")
	var stasiu: Node = main.get_node("Stasiu")
	if stasiu.voice.playing:
		asked_whose = _near(stasiu, 6.0) and stasiu.voice.stream.resource_path.get_file().begins_with("greet")
	elif asked_whose:
		asked_whose = false
		_say("czyj")
	var jacek: Node = main.walker
	if "spiew" not in said and jacek.singing.playing and jacek.singing.get_playback_position() > 2.5 \
			and _sees(jacek.global_position + Vector3.UP * 1.5, 16.0, 0.86):
		_say("spiew")
	var marian: Node = main.get_node("Marian")
	if "grabie" not in said and marian.outing.state == "walk" and _sees(marian.outing.man.global_position + Vector3.UP * 1.2, 10.0, 0.88):
		_say("grabie")
	var mlody: Node = main.get_node("Mlody")
	if "szpadel" not in said and mlody.state == "curl" and mlody.state_time > 1.5 \
			and _sees(mlody.actor.global_position + Vector3.UP * 1.3, 9.0, 0.88):
		_say("szpadel")
	if "majonez" not in said:
		_count_marianna(main.get_node("Marysia"))


## A pass: she comes within five metres where he can see her, after having been well away.
func _count_marianna(marysia: Node3D) -> void:
	var gap := marysia.global_position.distance_to(player.global_position)
	if gap > 12.0 or not marysia.visible:
		passing = false
	elif not passing and gap < 5.0 and _sees(marysia.global_position + Vector3.UP * 1.3, 6.0, 0.6):
		# The last one has to be with the jar in her hand, on the way back from the shop.
		if passes < PASSES - 1 or marysia.jar.is_visible_in_tree() and _say("majonez"):
			passing = true
			passes += 1


func _near(who: Node3D, far: float) -> bool:
	return who.global_position.distance_to(cam.global_position) < far


# ---------------------------------------------------------------- night
func _night() -> void:
	if "pajak" not in said:
		for s in main.get_node("Spiders").spiders:
			if s.visible and _sees(s.global_position + Vector3.UP * 0.3, 9.0, 0.93):
				_say("pajak")
				break
	if "bocian" not in said:
		for stork in get_tree().get_nodes_in_group("storks"):
			if stork.visible and stork.reach > 0.2 and _sees(stork.head.global_position, 24.0, 0.93):
				_say("bocian")
				break
