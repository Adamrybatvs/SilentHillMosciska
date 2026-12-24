## Six panels. Each line is lettered separately so translations stay editable.
extends CanvasLayer

signal finished

const STILLS := preload("res://story/melina_comic.png")
const ROW_EDGES := [0, 452, 840, 1254]
const INK := Color("110f10")
const PAPER := Color("fff3d4")
const PAGE := Vector2(1600, 900)
# Balloon centers in page coordinates, tail tips relative to the illustrated panel.
const SHOTS := [
	["PIĄTEK   /   19.45", 6.8,
		["Ty", "Jacek, za kwadrans\nmam autobus.\nUmawialiśmy się\nna jednego!", Vector2(1240, 680), Vector2(0.65, 1.02)],
		["Jacek", "No i jest jeden.\nA że litrowy,\nto co ja poradzę?", Vector2(341, 670), Vector2(0.21, 0.50)]],
	["SOBOTA   /   07.12", 5.5,
		["Ty", "Stasiu, kurwa,\nna czczo?", Vector2(348, 682), Vector2(0.32, 1.02)],
		["Stasiu", "Jak na czczo?\nA ten ogórek to co?", Vector2(1230, 458), Vector2(0.61, 0.40)]],
	["NIEDZIELA   /   22.36", 5.8,
		["Krzychu", "Młody, ze mną się,\nkurwa, nie napijesz?!", Vector2(375, 658), Vector2(0.32, 0.46)],
		["Młody", "Ja mam jutro trening.\nLej po małym.", Vector2(1220, 689), Vector2(0.65, 0.59)]],
	["PONIEDZIAŁEK   /   03.18", 6.7,
		["Jacek", "Ty mi powiedz…\nale tak szczerze.\nJak brat bratu.", Vector2(326, 667), Vector2(0.37, 0.58)],
		["Jacek", "Tyś mi, kurwa,\npopielniczkę do\nlodówki wsadził?", Vector2(1240, 645), Vector2(0.57, 0.58)]],
	["WTOREK   /   23.54", 7.0,
		["Ty", "Czekaj, nagrywam…\nJacek, ten mały dalej\nstoi pod oknem.", Vector2(1210, 700), Vector2(0.59, 1.02)],
		["Jacek", "Cicho. Jak się odezwiesz,\nto znowu zacznie liczyć.", Vector2(434, 710), Vector2(0.26, 0.54)]],
	["WTOREK   /   23.59", 4.7,
		["Ty", "Co liczyć?", Vector2(360, 622), Vector2(0.32, 1.02)],
		["Mikuś", "Pięć.", Vector2(1100, 617), Vector2.ZERO]],
]

const VOICE_DIR := "res://story/melina_voice/"
const VOICE_KEYS := [
	["melina_0a", "melina_0b"],
	["melina_1a", "melina_1b"],
	["melina_2a", "melina_2b"],
	["melina_3a", "melina_3b"],
	["melina_4a", "melina_4b"],
	["melina_5a", "melina_5b"],
]

const PARTY_BED_PATH := "res://story/melina_voice/party_bed.mp3"
const PARTY_CLINK_PATH := "res://story/melina_voice/party_clink_1.mp3"
const PARTY_CHANTS := [
	["party_krzychu_1.mp3", "party_krzychu_2.mp3"],
	["party_stasiu_1.mp3", "party_stasiu_2.mp3"],
	["party_mlody_1.mp3", "party_mlody_2.mp3", "party_chant_sfx_1.mp3"],
]
const PARTY_LAUGHS := ["party_laugh_1.mp3", "party_laugh_2.mp3"]

var screen := Control.new()
var shot := 0
var part := 0                    # 0 = first balloon, 1 = second balloon, 2 = cheerful party chant/laugh beat (shots 0..2)
var elapsed := 0.0
var part_elapsed := 0.0
var song := AudioStreamPlayer.new()
var party_fx := AudioStreamPlayer.new()
var party_clink := AudioStreamPlayer.new()
var party_laugh := AudioStreamPlayer.new()
var pulse := AudioStreamPlayer.new()
var voice := AudioStreamPlayer.new()
var lettering := FontVariation.new()


func _ready() -> void:
	name = "Melina"
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("modal")
	lettering.base_font = ThemeDB.fallback_font
	lettering.variation_embolden = 0.8
	lettering.variation_transform = Transform2D(Vector2.RIGHT, Vector2(-0.12, 1), Vector2.ZERO)
	screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	screen.draw.connect(_draw_frame)
	add_child(screen)
	for sound in [song, party_fx, party_clink, party_laugh, pulse, voice]:
		sound.bus = &"SFX"
		add_child(sound)
	if ResourceLoader.exists(PARTY_BED_PATH):
		var bed := load(PARTY_BED_PATH) as AudioStreamMP3
		if bed:
			var looped := bed.duplicate() as AudioStreamMP3
			looped.loop = true
			song.stream = looped
			song.volume_db = -13.0
			song.play()
	if ResourceLoader.exists(PARTY_CLINK_PATH):
		party_clink.stream = load(PARTY_CLINK_PATH) as AudioStream
		party_clink.volume_db = -6.0
		party_clink.play()
	party_fx.volume_db = -4.5
	party_laugh.volume_db = -6.5
	pulse.stream = preload("res://audio/heartbeat.wav")
	pulse.volume_db = -7
	_play_balloon_voice()


func _stop_all_audio() -> void:
	for sound in [song, party_fx, party_clink, party_laugh, pulse, voice]:
		sound.stop()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.keycode == KEY_F11:
		return
	get_viewport().set_input_as_handled()
	if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_SPACE, KEY_ESCAPE]:
		_stop_all_audio()
		finished.emit()


func _play_balloon_voice() -> void:
	voice.stop()
	var key: String = VOICE_KEYS[shot][part]
	if key == "":
		return
	var path := VOICE_DIR + "%s_%d.mp3" % [key, randi_range(1, 2)]
	if ResourceLoader.exists(path):
		var stream := load(path) as AudioStream
		if stream:
			voice.stream = stream
			voice.play()


func _play_party_beat() -> void:
	party_fx.stop()
	party_laugh.stop()
	if shot < PARTY_CHANTS.size():
		var pool: Array = PARTY_CHANTS[shot]
		var chant_path := VOICE_DIR + String(pool.pick_random())
		if ResourceLoader.exists(chant_path):
			party_fx.stream = load(chant_path) as AudioStream
			if party_fx.stream:
				party_fx.play()
	var laugh_path := VOICE_DIR + String(PARTY_LAUGHS.pick_random())
	if ResourceLoader.exists(laugh_path) and shot != 0:
		party_laugh.stream = load(laugh_path) as AudioStream
		if party_laugh.stream:
			party_laugh.play()


func _process(delta: float) -> void:
	elapsed += delta
	part_elapsed += delta
	var duration: float = SHOTS[shot][1]
	if part == 2:
		if part_elapsed >= 1.2 and not party_fx.playing and not party_laugh.playing:
			_next_shot()
		screen.queue_redraw()
		return
	var min_part := duration * 0.46 if part == 0 else duration * 0.54
	if part_elapsed >= min_part and not voice.playing:
		if part == 0:
			part = 1
			part_elapsed = 0.0
			if shot < 3 and party_clink.stream:
				party_clink.play()
			_play_balloon_voice()
		elif shot < 3:
			part = 2
			part_elapsed = 0.0
			_play_party_beat()
		else:
			_next_shot()
	if shot >= 4 and not pulse.playing:
		pulse.play()
	screen.queue_redraw()


func _next_shot() -> void:
	elapsed = 0
	part_elapsed = 0.0
	part = 0
	shot += 1
	if shot == SHOTS.size():
		_stop_all_audio()
		finished.emit()
		return
	if shot == 3:
		create_tween().tween_property(song, "volume_db", -55, 4.5)
	if shot < 3 and party_clink.stream:
		party_clink.play()
	_play_balloon_voice()


func _draw_frame() -> void:
	screen.draw_rect(Rect2(Vector2.ZERO, screen.size), Color.BLACK)
	var scale_factor := minf(screen.size.x / PAGE.x, screen.size.y / PAGE.y)
	screen.draw_set_transform((screen.size - PAGE * scale_factor) / 2, 0, Vector2.ONE * scale_factor)
	if shot == SHOTS.size():                          # the last redraw comes after the last panel
		return
	var row: Array = SHOTS[shot]
	var duration: float = row[1]
	var band := floori(shot / 2.0)
	var width := STILLS.get_width() * 0.5
	var source := Rect2(shot % 2 * width, ROW_EDGES[band], width, ROW_EDGES[band + 1] - ROW_EDGES[band]).grow(-5)
	var extent := source.size * (844.0 / source.size.y)
	var panel := Rect2((PAGE - extent) / 2, extent)
	screen.draw_rect(Rect2(Vector2.ZERO, PAGE), INK)
	screen.draw_rect(panel.grow(7), PAPER)
	screen.draw_texture_rect_region(STILLS, panel, source)
	# Newspaper-style dateline, kept clear of the faces.
	var date := "I   /   TYLKO JEDEN     •     " + str(row[0])
	var tag := Rect2(39, 43, lettering.get_string_size(date, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x + 48, 57)
	screen.draw_rect(tag.grow(5), INK)
	screen.draw_rect(tag, Color("ffcb56"))
	screen.draw_string(lettering, tag.position + Vector2(23, 38), date, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, INK)
	var skip := Rect2(1310, 818, 262, 48)
	screen.draw_rect(skip, INK)
	screen.draw_string(lettering, skip.position + Vector2(0, 32), "SPACJA / ESC   POMIŃ", HORIZONTAL_ALIGNMENT_CENTER, skip.size.x, 20, PAPER)
	if part < 2:
		_balloon(row[2 + part], panel)
	var fade_in := smoothstep(0, 0.36, elapsed)
	var light := fade_in if part == 0 else 1.0
	screen.draw_rect(Rect2(Vector2.ZERO, PAGE), Color(0, 0, 0, 1 - light))


func _balloon(line: Array, panel: Rect2) -> void:
	var ghost: bool = line[0] == "Mikuś"
	var center: Vector2 = line[2]
	var words := str(line[1]).to_upper().split("\n")
	var points := 76 if ghost else 36
	var leading := points * 1.18
	var radius := Vector2(0, leading * words.size() / 2 + 46)
	for word in words:
		radius.x = maxf(radius.x, lettering.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x / 2 + 66)
	var fill := INK if ghost else (Color("ffe5a0") if line[0] == "Ty" else PAPER)
	var edge := Color("acd9ff") if ghost else INK
	var contour := PackedVector2Array()
	for i in 96:
		var v := Vector2.from_angle(TAU * i / 96)
		var point := Vector2(signf(v.x) * pow(absf(v.x), 0.78), signf(v.y) * pow(absf(v.y), 0.78))
		if ghost:
			point *= 1.0 + (0.18 + 0.08 * sin(i * 5.0)) * (i % 2)
		contour.append(center + point * radius)
	contour.append(contour[0])
	# Ink both outlines first so the fill erases the seam at the tail.
	screen.draw_polyline(contour, edge, 14, true)
	if not ghost:
		var tip: Vector2 = panel.position + panel.size * line[3]
		var direction := ((tip - center) / radius).normalized()
		var base := center + direction * radius * 0.80
		var side := (tip - base).normalized().orthogonal() * 29
		var tail := PackedVector2Array([base + side, tip, base - side])
		screen.draw_polyline(tail, edge, 7, true)
		screen.draw_colored_polygon(tail, fill)
	screen.draw_colored_polygon(contour, fill)
	var baseline := center.y - (words.size() - 1) * leading / 2 + points * 0.36
	for word in words:
		screen.draw_string(lettering, Vector2(center.x - radius.x, baseline), word,
			HORIZONTAL_ALIGNMENT_CENTER, radius.x * 2, points, edge)
		baseline += leading
