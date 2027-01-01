extends "res://characters/henas/henas.gd"

## W DLC Henas śpiewa tę pieśń podczas numeru z gitarą.
const SONG_PATH := "res://dlc_mosciska/henas_song.mp3"
const MOTION_PATH := "res://dlc_mosciska/henas_song_motion.json"

var song: AudioStreamMP3
var singing_song := false
const SongMenu := preload("res://dlc_mosciska/henas_song_menu.gd")
var song_menu: CanvasLayer
var old_mouse_mode := Input.MOUSE_MODE_CAPTURED
var was_paused := false

func _ready() -> void:
	turn_no = 1
	super._ready()
	talk_hint.text = "[E] Wybierz utwór Henasa"
	var bytes := FileAccess.get_file_as_bytes(SONG_PATH)
	if not bytes.is_empty():
		song = AudioStreamMP3.new()
		song.data = bytes
		song.loop = false
		var motion = JSON.parse_string(FileAccess.get_file_as_string(MOTION_PATH))
		if motion is Dictionary:
			man.moves.tempo["muzyka"]["gitara"] = motion
		else:
			push_warning("Brak animacji śpiewu Henasa.")

func _act(dt: float) -> void:
	if song != null and not plan.is_empty() and plan[0][0] == "play" and plan[0][1] == "gitara":
		step_time += dt
		if not man.playing:
			music.stream = song
			music.volume_db = MUSIC_DB
			music.play()
			man.track = 0.0
			man.playing = true
			singing_song = true
		elif not music.playing and not music.stream_paused:
			man.playing = false
			singing_song = false
			_done()
		return
	super._act(dt)

func _music(dt: float) -> void:
	super._music(dt)
	# Usta poruszają się według przebiegu przesłanego nagrania.
	if singing_song and man.playing and not music.stream_paused and not voice.playing:
		var opening := man.moves.value("gitara", "mouth", man.track)
		man.mouth = lerpf(man.mouth, opening, 1.0 - exp(-28.0 * dt))

func _stop_music() -> void:
	singing_song = false
	super._stop_music()



func _input(event: InputEvent) -> void:
	if song_menu != null:
		return
	if can_talk and event.is_action_pressed("interact") and get_tree().get_nodes_in_group("modal").is_empty():
		get_viewport().set_input_as_handled()
		was_paused = get_tree().paused
		old_mouse_mode = Input.mouse_mode
		song_menu = SongMenu.new()
		song_menu.connect("chosen", _choose_song)
		song_menu.connect("dismissed", _close_song_menu)
		add_child(song_menu)
		get_tree().paused = true
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		talk_hint.hide()

func _choose_song(instrument: String) -> void:
	if state == "concert":
		_stop_music()
		plan.clear()
		wish = instrument
		_concert()
	_close_song_menu()

func _close_song_menu() -> void:
	if is_instance_valid(song_menu):
		song_menu.queue_free()
	song_menu = null
	get_tree().paused = was_paused
	Input.mouse_mode = old_mouse_mode


## W DLC wybór utworu odbywa się bez dialogu głosowego.
func say(_key: String) -> float:
	return 0.0

