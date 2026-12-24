## Pan Awokado stays in the team photograph. His head, breathing and blinks
## are animated by Lemiesz along with the other players.
extends Interactable

const DISPLAY_NAME := "Pan Awokado"
const VOICE_DIR := "res://characters/awokado/"
const TALK := {
	"speaker": DISPLAY_NAME,
	"start": "zdjecie",
	"nodes": {
		"zdjecie": {
			"text": "Nie właź w kadr! Raz w życiu wygraliśmy i bez zdjęcia nikt nam, kurwa, nie uwierzy.",
			"choices": [
				{"text": "Z kim wygraliście?", "next": "kto"},
				{"text": "Skąd się wziął Pan Awokado?", "next": "ksywa"},
				{"text": "A czemu grasz bez koszulki?", "next": "koszulka"},
				{"text": "Pakujesz?", "next": "pakujesz"},
				{"text": "Dobra, schodzę z kadru."}
			],
			"voice": ["voice/zdjecie.mp3"]
		},
		"zakwasy": {
			"text": "Nic nie pamiętam, ale mam zakwasy, jakbym całą noc grabił.",
			"choices": [
				{"text": "Z kim wygraliście?", "next": "kto"},
				{"text": "Skąd się wziął Pan Awokado?", "next": "ksywa"},
				{"text": "A czemu grasz bez koszulki?", "next": "koszulka"},
				{"text": "Pakujesz?", "next": "pakujesz"},
				{"text": "Dobra, schodzę z kadru."}
			],
			"voice": ["voice/zakwasy.mp3"]
		},
		"kto": {
			"text": "Z nikim. Nie dojechali. Ale trzy zero to trzy zero.",
			"choices": [
				{"text": "Skąd się wziął Pan Awokado?", "next": "ksywa"},
				{"text": "A czemu grasz bez koszulki?", "next": "koszulka"},
				{"text": "Pakujesz?", "next": "pakujesz"},
				{"text": "Dobra, schodzę z kadru."}
			],
			"voice": ["voice/kto.mp3"]
		},
		"ksywa": {
			"text": "Trener przez pół sezonu mówił, że jestem za zielony. W niedzielę w końcu dojrzałem do gry. W poniedziałek już było po mnie.",
			"choices": [
				{"text": "Z kim wygraliście?", "next": "kto"},
				{"text": "A czemu grasz bez koszulki?", "next": "koszulka"},
				{"text": "Pakujesz?", "next": "pakujesz"},
				{"text": "Dobra, schodzę z kadru."}
			],
			"voice": ["voice/ksywa.mp3"]
		},
		"koszulka": {
			"text": "Z radości rzuciłem ją w trybuny. Siedział tam jeden kibic. Wsiadł na rower i tyle ją widziałem.",
			"choices": [
				{"text": "Z kim wygraliście?", "next": "kto"},
				{"text": "Skąd się wziął Pan Awokado?", "next": "ksywa"},
				{"text": "Pakujesz?", "next": "pakujesz"},
				{"text": "Dobra, schodzę z kadru."}
			],
			"voice": ["voice/koszulka.mp3"]
		},
		"pakujesz": {
			"text": "Czasem, z wujem Młodym. On bierze szpadel, ja taczkę. Nóg nie robimy. Dlatego tak gramy.",
			"choices": [
				{"text": "Młody to twój wuj?", "next": "wuj"},
				{"text": "Z kim wygraliście?", "next": "kto"},
				{"text": "Skąd się wziął Pan Awokado?", "next": "ksywa"},
				{"text": "A czemu grasz bez koszulki?", "next": "koszulka"},
				{"text": "Dobra, schodzę z kadru."}
			],
			"voice": ["voice/pakujesz.mp3"]
		},
		"wuj": {
			"text": "No. Wuj Młody, wiem, jak to brzmi. Cały trening drze się nade mną: plecy, kurwa, plecy!",
			"choices": [
				{"text": "Z kim wygraliście?", "next": "kto"},
				{"text": "Skąd się wziął Pan Awokado?", "next": "ksywa"},
				{"text": "A czemu grasz bez koszulki?", "next": "koszulka"},
				{"text": "Pakujesz?", "next": "pakujesz"},
				{"text": "Dobra, schodzę z kadru."}
			],
			"voice": ["voice/wuj.mp3"]
		}
	}
}

var tag := Label.new()
var dialogue: DialogueBox
var voice := AudioStreamPlayer3D.new()
var slept := false                                    # a night has been and he has not spoken of it yet


func setup(head: MeshInstance3D) -> void:
	name = "PanAwokado"
	prompt = "Pogadaj z Panem Awokado"
	reach = 2.8
	# The team shares a box collider. Aim at the chest just in front of the box.
	position = head.position + Vector3(0, -0.02, 0.30)
	var skin := ShaderMaterial.new()
	skin.shader = preload("twarz.gdshader")
	skin.set_shader_parameter("portrait", preload("portret.png"))
	head.material_override = skin
	# Keep the name legible against the sky through the game's fog postprocessing.
	var layer := CanvasLayer.new()
	add_child(layer)
	tag.text = DISPLAY_NAME
	tag.add_theme_font_size_override("font_size", 23)
	tag.add_theme_constant_override("outline_size", 6)
	tag.add_theme_color_override("font_outline_color", Color(0.06, 0.05, 0.03))
	tag.visible = false
	layer.add_child(tag)
	voice.name = "Voice"
	voice.position = head.position - position
	voice.unit_size = 4.0
	voice.max_distance = 25.0
	add_child(voice)
	used.connect(_talk)


func _talk(player: Node) -> void:
	if not is_visible_in_tree() or is_instance_valid(dialogue):
		return
	dialogue = DialogueBox.new()
	add_child(dialogue)
	dialogue.closed.connect(voice.stop)
	var talk := TALK.duplicate()
	if slept:
		talk["start"] = "zakwasy"
		slept = false
	dialogue.open(talk, VOICE_DIR, voice, player)


func update_focus(player: Node) -> void:
	# Limit the shared interaction cone to his part of the lineup.
	var eye := to_local(player.cam.global_position)
	var aim: Vector3 = global_basis.inverse() * -player.cam.global_basis.z
	enabled = false
	if eye.z > 0.0 and eye.z < reach and aim.z < -0.01:
		var hit := eye + aim * ((-0.30 - eye.z) / aim.z)
		enabled = absf(hit.x) < 0.28 and hit.y > -0.68 and hit.y < 0.43
	tag.visible = enabled and player.focus == self
	if tag.visible:
		var anchor := to_global(Vector3(0, 0.44, -0.30))
		tag.position = player.cam.unproject_position(anchor) - tag.size * 0.5


func set_available(day: bool, night := false) -> void:
	slept = slept or night
	enabled = day
	tag.visible = false
	if not day and is_instance_valid(dialogue) and not dialogue.is_queued_for_deletion():
		dialogue.close()
