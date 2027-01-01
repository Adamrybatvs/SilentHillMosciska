## Night-only first-person prop. A single contact window also catches leaping spiders.
extends Node3D

const DURATION := 0.78
var elapsed := DURATION
var connected := false
var cam: Camera3D
var player: CharacterBody3D
var pack: Node
var atmosphere: Node
var score_label: Label
var swish: AudioStreamPlayer
var thud: AudioStreamPlayer
const SPLATS := [preload("res://audio/slime_1.wav"), preload("res://audio/slime_2.wav"), preload("res://audio/slime_3.wav")]
var variant := 0


func _ready() -> void:
	cam = get_parent()
	player = cam.get_parent()
	pack = player.get_parent().get_node("Spiders")
	atmosphere = player.get_parent().get_node("Atmosphere")
	visible = false
	var wood := StandardMaterial3D.new()
	wood.albedo_texture = preload("res://textures/weathered_planks_diff_2k.jpg")
	wood.normal_enabled = true
	wood.normal_texture = preload("res://textures/weathered_planks_nor_gl_2k.jpg")
	wood.uv1_scale = Vector3(0.055, 0.51, 1)
	wood.roughness = 0.88
	wood.emission_enabled = true
	wood.emission_texture = wood.albedo_texture
	wood.emission = Color(0.32, 0.27, 0.21)
	wood.emission_energy_multiplier = 0.32
	_piece(Vector3(0.092, 0.78, 0.032), Vector3(0, 0.27, 0), wood)
	var nail := StandardMaterial3D.new()
	nail.albedo_color = Color(0.13, 0.10, 0.08)
	nail.metallic = 0.62
	for x in [-0.025, 0.024]:
		_piece(Vector3(0.009, 0.009, 0.004), Vector3(x, 0.56, 0.017), nail)
	swish = _swish()
	thud = AudioStreamPlayer.new()
	thud.bus = &"SFX"
	add_child(thud)
	var hud := CanvasLayer.new()
	hud.layer = 5
	add_child(hud)
	score_label = Label.new()
	score_label.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	score_label.offset_left = -290
	score_label.offset_right = -24
	score_label.offset_top = -150
	score_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	score_label.offset_bottom = -18
	score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	score_label.add_theme_font_size_override("font_size", 16)
	score_label.add_theme_constant_override("outline_size", 5)
	score_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75))
	score_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	score_label.hide()
	hud.add_child(score_label)


func _piece(size: Vector3, pos: Vector3, mat: Material) -> void:
	var part := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	part.mesh = box
	part.material_override = mat
	part.position = pos
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(part)


func _swish() -> AudioStreamPlayer:
	var clip := AudioStreamWAV.new()
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate = 22050
	var data := PackedByteArray()
	data.resize(11024)
	var rng := RandomNumberGenerator.new()
	rng.seed = 713
	var noise := 0.0
	for i in 5512:
		var t := float(i) / clip.mix_rate
		noise = lerpf(noise, rng.randf_range(-1, 1), 0.16)
		var sample := noise * sin(PI * t * 4.0) ** 2 * 0.45
		data.encode_s16(i*2, int(clampf(sample, -1, 1)*32000))
	clip.data = data
	var sound := AudioStreamPlayer.new()
	sound.bus = &"SFX"
	sound.stream = clip
	add_child(sound)
	return sound


func _allowed() -> bool:
	return atmosphere.mode == "night" and player.stunned <= 0.0 and not player.flying and player.is_processing_unhandled_input()


func swing() -> void:
	if not _allowed() or elapsed < DURATION:
		return
	elapsed = 0.0
	connected = false
	swish.play()


## Hits one thing: the monster that is upon the player, or else a spider, or else any other.
func _strike() -> bool:
	var beasts: Array = pack.beasts()
	return beasts.any(func(b: Node) -> bool: return b.upon_player() and b.strike(cam)) or pack.strike(cam) \
			or beasts.any(func(b: Node) -> bool: return b.strike(cam))


func _killed(kind: String, one: String, more: String) -> String:
	var n := get_tree().get_nodes_in_group(kind).filter(func(b: Node) -> bool: return b.state == "dead").size()
	return "" if n == 0 else one + "\n" if n == 1 else "%s   %d\n" % [more, n]


func _process(dt: float) -> void:
	score_label.visible = atmosphere.mode == "night"
	visible = _allowed()
	if not visible:
		elapsed = DURATION
		connected = false
		return
	var before := elapsed
	elapsed = minf(elapsed + dt, DURATION)
	if not connected and before < 0.38 and elapsed >= 0.12:
		var hit_boss := get_tree().get_first_node_in_group("night_boss")
		var boss_hp: int = hit_boss.hp if hit_boss else -1
		connected = _strike()
		if connected and (hit_boss == null or hit_boss.hp == boss_hp):
			variant = (variant + randi_range(1, SPLATS.size()-1)) % SPLATS.size()
			thud.stream = SPLATS[variant]
			thud.pitch_scale = randf_range(0.93, 1.06)
			thud.play()
	var pull := smoothstep(0.0, 0.11, elapsed) - smoothstep(0.11, 0.22, elapsed)
	var sweep := smoothstep(0.11, 0.32, elapsed) - smoothstep(0.39, DURATION, elapsed)
	var bob := sin(Time.get_ticks_msec() * 0.006) * minf(player.velocity.length(), 4.0) * 0.003
	position = Vector3(0.32 - sweep * 0.39, -0.39 + pull * 0.09 + bob, -0.4)
	rotation = Vector3(-0.88 + pull * 0.5 - sweep * 0.66, -0.26 + sweep * 1.12, -0.32 - pull * 0.5 + sweep * 0.85)
	var boss := get_tree().get_first_node_in_group("night_boss")
	score_label.text = (boss.status() if boss else "") + _killed("centipedes", "STONOGA ZABITA", "ZABITE STONOGI") + _killed("storks", "BOCIAN ZABITY", "ZABITE BOCIANY") \
			+ "ZABITE PAJĄKI   %d\nLPM   ·   SZTACHETA" % pack.score
	score_label.modulate = Color(1, 0.52, 0.27) if connected and elapsed < 0.55 else Color(0.93, 0.87, 0.77)
