## The story node pauses with the game. Keep both vision and subtitles on that clock.
extends CanvasLayer

const DURATION := 120.0
const THOUGHTS := [
	[1.4, 4.3, "O kurwa…"],
	[4.6, 8.3, "Co tak wyje?"],
	[8.7, 12.4, "Przystanek… Przecież miałem stąd odjechać w piątek."],
	[12.8, 16.8, "Gdzie mój telefon? I czemu na zegarku jest środa?!"],
	[17.1, 21.6, "Czekaj. Ktoś mi coś napisał na ręce."],
	[22.0, 27.5, "„Iwona. Za drogą w prawo. Dom z czerwonej cegły.”"],
	[28.0, 32.5, "To moje pismo. Co ja robiłem przez pięć dni?"],
]

var elapsed := 0.0
var caption := Label.new()
var pulse := AudioStreamPlayer.new()
var voice := AudioStreamPlayer.new()
var played_cues := {}
var hud_restored := false
@onready var atmo: Node = get_parent().atmo
@onready var hud: CanvasLayer = get_parent().main.get_node("Hud")
@onready var original_layer := hud.layer


func _ready() -> void:
	layer = 7
	hud.layer = 6 # Keep key hints sharp above FilmLook.
	hud.hide()
	atmo.set_hangover(Vector3(1, 0, 0))
	add_child(caption)
	caption.set_anchors_preset(Control.PRESET_FULL_RECT)
	caption.grow_vertical = Control.GROW_DIRECTION_BOTH
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption.add_theme_color_override("font_color", Color("fff4db"))
	caption.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.94))
	caption.add_theme_constant_override("outline_size", 7)
	get_viewport().size_changed.connect(_layout)
	_layout()
	pulse.stream = preload("res://audio/heartbeat.wav")
	pulse.bus = &"SFX"
	add_child(pulse)
	voice.bus = &"SFX"
	voice.volume_db = -1.0
	add_child(voice)


func _layout() -> void:
	var size := get_viewport().get_visible_rect().size
	caption.offset_left = size.x * 0.12
	caption.offset_right = -caption.offset_left
	caption.offset_bottom = -size.y * 0.10
	caption.add_theme_font_size_override("font_size", maxi(16, roundi(minf(size.x / 44, size.y / 25))))


func _eyes(t: float) -> float:
	# Two failed attempts to focus, a long opening and a final squint on standing.
	if t < 2.8:
		return 0.19 * smoothstep(0.7, 2.3, t) * (1.0 - smoothstep(2.3, 2.8, t))
	if t < 5.6:
		return 0.41 * smoothstep(3.1, 5.1, t) * (1.0 - smoothstep(5.1, 5.6, t))
	return smoothstep(5.8, 9.1, t) - 0.77 * smoothstep(9.2, 9.48, t) * (1.0 - smoothstep(9.48, 10.5, t))


func _process(delta: float) -> void:
	elapsed += delta
	if elapsed >= DURATION:
		hud.layer = original_layer
		atmo.set_hangover(Vector3.ZERO)
		queue_free()
		return
	var strength := (1.0 - elapsed / DURATION) * (1.0 - 0.38 * smoothstep(9, 26, elapsed))
	atmo.set_hangover(Vector3(strength, elapsed, _eyes(elapsed)))
	if elapsed < 34.0:
		pulse.volume_db = -9.0 - 40.0 * smoothstep(7, 34, elapsed)
		if not pulse.playing:
			pulse.play()
	if not hud_restored and elapsed >= 10.5:
		hud_restored = true
		hud.show()
	caption.hide()
	if elapsed > THOUGHTS.back()[1] or not get_tree().get_nodes_in_group("modal").is_empty():
		return
	for i in THOUGHTS.size():
		var cue: Array = THOUGHTS[i]
		if elapsed >= cue[0] and elapsed < cue[1]:
			caption.text = cue[2]
			caption.modulate.a = smoothstep(0, 0.35, elapsed - cue[0]) * smoothstep(0, 0.45, cue[1] - elapsed)
			caption.show()
			if not played_cues.has(i):
				played_cues[i] = true
				var path := "res://characters/player/voice/hangover_%d_%d.mp3" % [i, randi_range(1, 2)]
				if ResourceLoader.exists(path):
					var stream := load(path) as AudioStream
					if stream:
						voice.stream = stream
						voice.play()
			break
