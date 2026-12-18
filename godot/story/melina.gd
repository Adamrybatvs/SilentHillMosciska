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
		["Ty", "Ja tylko jednego.\nO ósmej mam autobus.", Vector2(1240, 680), Vector2(0.65, 1.02)],
		["Jacek", "To co tak stoisz?\nW kwadrans to my\npół litra zrobim.", Vector2(341, 670), Vector2(0.21, 0.50)]],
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
		["Ty", "Jacek… ten mały\ndalej stoi pod oknem.", Vector2(1210, 720), Vector2(0.59, 1.02)],
		["Jacek", "Cicho. Jak się odezwiesz,\nto znowu zacznie liczyć.", Vector2(434, 710), Vector2(0.26, 0.54)]],
	["WTOREK   /   23.59", 4.7,
		["Ty", "Co liczyć?", Vector2(360, 622), Vector2(0.32, 1.02)],
		["Mikuś", "Pięć.", Vector2(1100, 617), Vector2.ZERO]],
]

var screen := Control.new()
var shot := 0
var elapsed := 0.0
var song := AudioStreamPlayer.new()
var pulse := AudioStreamPlayer.new()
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
	for sound in [song, pulse]:
		sound.bus = &"SFX"
		add_child(sound)
	song.stream = preload("res://audio/wierzba.wav")
	song.volume_db = -12
	song.play()
	pulse.stream = preload("res://audio/heartbeat.wav")
	pulse.volume_db = -7


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.keycode == KEY_F11:
		return
	get_viewport().set_input_as_handled()
	if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_SPACE, KEY_ESCAPE]:
		finished.emit()


func _process(delta: float) -> void:
	elapsed += delta
	if elapsed >= SHOTS[shot][1]:
		elapsed = 0
		shot += 1
		if shot == SHOTS.size():
			finished.emit()
			return
		if shot == 3:
			create_tween().tween_property(song, "volume_db", -55, 5.0)
	if shot >= 4 and not pulse.playing:
		pulse.play()
	screen.queue_redraw()


func _draw_frame() -> void:
	screen.draw_rect(Rect2(Vector2.ZERO, screen.size), Color.BLACK)
	var scale_factor := minf(screen.size.x / PAGE.x, screen.size.y / PAGE.y)
	screen.draw_set_transform((screen.size - PAGE * scale_factor) / 2, 0, Vector2.ONE * scale_factor)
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
	var date := "U JACKA   •   " + str(row[0])
	var tag := Rect2(39, 43, lettering.get_string_size(date, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x + 48, 57)
	screen.draw_rect(tag.grow(5), INK)
	screen.draw_rect(tag, Color("ffcb56"))
	screen.draw_string(lettering, tag.position + Vector2(23, 38), date, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, INK)
	var skip := Rect2(1310, 818, 262, 48)
	screen.draw_rect(skip, INK)
	screen.draw_string(lettering, skip.position + Vector2(0, 32), "SPACJA / ESC   POMIŃ", HORIZONTAL_ALIGNMENT_CENTER, skip.size.x, 20, PAPER)
	_balloon(row[2 if elapsed < duration * 0.46 else 3], panel)
	var light := smoothstep(0, 0.36, elapsed) * smoothstep(0, 0.4, duration - elapsed)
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
