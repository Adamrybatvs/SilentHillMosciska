## Madness bar ("obłąkanie"), shown only at night (fog_town.gd mode "night"), bottom left.
## It fills from 0 % (green) to 100 % (red); each spider attack adds ATTACK_COST (spiders.gd calls
## hurt()) and it never goes down by itself; pickle water helps (soothe(), story/gear.gd). At 100 % the screen goes black, GAME OVER, the game pauses;
## Enter restarts: empty bar, player back at the place they started from, every spider back on its
## spot, still night (story/outbreak.gd starts the night clock again). From 75 % on the bar trembles
## and pulses. Dawn clears it (clear()).
extends CanvasLayer

const MAX := 100.0
const ATTACK_COST := 25.0
const BAR_W := 260.0
const BAR_H := 9.0

var main: Node
var atmo: Node
var madness := 0.0
var shown := 0.0                 # the coloured part; it creeps up to `madness` after a hit, the pale
								 # part shows the new level at once
var percent: Label
var colors := Gradient.new()
var over := false
var t := 0.0
var box: Control
var fill: ColorRect
var lag: ColorRect
var screen: ColorRect
var title: Label
var sub: Label
var hint: Label
var drone: AudioStreamPlayer
var start_pos := Vector3.ZERO
var start_fwd := Vector3.FORWARD


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 7                                    # over the attack's red (6), under the menu (20)
	main = get_parent()
	_build()
	if not main.is_node_ready():
		await main.ready
	atmo = main.get_node("Atmosphere")
	var pl: Node3D = main.get("player")
	if pl:
		start_pos = pl.global_position + Vector3(0, pl.EYE + 0.05, 0)        # place() takes the eye position
		start_fwd = -pl.global_basis.z
	atmo.mode_changed.connect(func(_m): _refresh())
	_refresh()


func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


func _build() -> void:
	box = Control.new()
	box.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_place_box(Vector2.ZERO)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cap := _label("OBŁĄKANIE", 13, Color(0.78, 0.74, 0.7, 0.8))
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	cap.position = Vector2(0, -2)
	box.add_child(cap)
	percent = _label("0 %", 13, Color(0.78, 0.74, 0.7, 0.8))
	percent.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	percent.position = Vector2(BAR_W - 60, -2)
	percent.size = Vector2(60, 20)
	box.add_child(percent)
	colors.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	colors.colors = PackedColorArray([Color(0.2, 0.62, 0.16), Color(0.85, 0.72, 0.1), Color(0.75, 0.07, 0.04)])
	var frame := ColorRect.new()                 # 1 px dark frame round the bar
	frame.color = Color(0.0, 0.0, 0.0, 0.75)
	frame.position = Vector2(-1, 21)
	frame.size = Vector2(BAR_W + 2, BAR_H + 2)
	box.add_child(frame)
	var back := ColorRect.new()
	back.color = Color(0.12, 0.1, 0.1, 0.8)
	back.position = Vector2(0, 22)
	back.size = Vector2(BAR_W, BAR_H)
	box.add_child(back)
	lag = ColorRect.new()
	lag.color = Color(0.85, 0.8, 0.75, 0.75)
	lag.position = back.position
	lag.size = Vector2(0, BAR_H)
	box.add_child(lag)
	fill = ColorRect.new()
	fill.color = colors.sample(0.0)
	fill.position = back.position
	fill.size = Vector2(0, BAR_H)
	box.add_child(fill)
	add_child(box)

	screen = ColorRect.new()
	screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	screen.color = Color(0, 0, 0, 0)
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.visible = false
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_CENTER)
	col.grow_horizontal = Control.GROW_DIRECTION_BOTH
	col.grow_vertical = Control.GROW_DIRECTION_BOTH
	col.add_theme_constant_override("separation", 18)
	title = _label("GAME OVER", 76, Color(0.55, 0.04, 0.03))
	sub = _label("Obłęd cię pochłonął.", 24, Color(0.75, 0.7, 0.66))
	hint = _label("Enter - od nowa", 16, Color(0.6, 0.58, 0.55))
	for l in [title, sub, hint]:
		l.modulate.a = 0.0
		col.add_child(l)
	screen.add_child(col)
	add_child(screen)

	drone = AudioStreamPlayer.new()
	drone.bus = &"SFX"
	drone.stream = preload("res://audio/heartbeat.wav")
	drone.pitch_scale = 0.62
	drone.volume_db = 2.0
	drone.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(drone)


## The bar sits 22 px from the left edge and 52 px above the bottom edge of the window.
func _place_box(jitter: Vector2) -> void:
	box.offset_left = 22.0 + jitter.x
	box.offset_right = box.offset_left
	box.offset_top = -52.0 + jitter.y
	box.offset_bottom = box.offset_top


func _refresh() -> void:
	box.visible = atmo != null and atmo.mode == "night" and not over


## Takes `amount` off the bar; returns true when that was the end (game over has started).
func hurt(amount: float) -> bool:
	if over:
		return true
	madness = minf(MAX, madness + amount)
	if madness >= MAX:
		_game_over()
		return true
	return false


## Takes `amount` off the bar (story/gear.gd).
func soothe(amount: float) -> void:
	madness = maxf(0.0, madness - amount)


func _game_over() -> void:
	over = true
	sub.text = "Obłęd cię pochłonął.   •   Zabite pająki: %d" % main.get_node("Spiders").score
	_refresh()
	add_to_group("modal")                        # Esc must not open the menu and unpause the game
	get_tree().paused = true
	screen.visible = true
	drone.play()
	var tw := create_tween()
	tw.tween_property(screen, "color:a", 1.0, 1.6)
	tw.tween_property(title, "modulate:a", 1.0, 1.2)
	tw.tween_property(sub, "modulate:a", 1.0, 0.8)
	tw.tween_property(hint, "modulate:a", 1.0, 0.6).set_delay(0.6)


func restart() -> void:
	over = false
	remove_from_group("modal")
	madness = 0.0
	shown = 0.0
	drone.stop()
	screen.visible = false
	screen.color.a = 0.0
	for l in [title, sub, hint]:
		l.modulate.a = 0.0
	get_tree().paused = false
	var pl = main.get("player")
	if pl:
		pl.place(start_pos, start_fwd)
	var sp := main.get_node_or_null("Spiders")
	if sp:
		sp.reset_all()
	var stork := main.get_node_or_null("Stork")
	if stork:
		stork.reset_perch()
	var centipede := main.get_node_or_null("Centipede")
	if centipede:
		centipede.reset()
	var story := main.get_node_or_null("Outbreak")
	if story:
		story.restart_night()
	var gear := main.get_node_or_null("Gear")
	if gear:
		gear.restart_night()
	_refresh()


## Empty bar (the night is survived).
func clear() -> void:
	madness = 0.0
	shown = 0.0


func _input(e: InputEvent) -> void:
	if over and title.modulate.a > 0.5 and e is InputEventKey and e.pressed and not e.echo \
			and e.keycode in [KEY_ENTER, KEY_KP_ENTER]:
		get_viewport().set_input_as_handled()
		restart()


func _process(dt: float) -> void:
	t += dt
	shown = move_toward(shown, madness, dt * (12.0 if shown < madness else 40.0))
	lag.size.x = BAR_W * madness / MAX
	fill.size.x = BAR_W * shown / MAX
	percent.text = "%d %%" % roundi(shown)
	var high := madness >= MAX * 0.75
	_place_box(Vector2(randf_range(-1.5, 1.5), randf_range(-1.0, 1.0)) if high else Vector2.ZERO)
	var c := colors.sample(shown / MAX)
	fill.color = c.lerp(Color(1.0, 0.2, 0.1), (0.5 + 0.5 * sin(t * 7.0)) * 0.5) if high else c
