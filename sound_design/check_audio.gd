extends SceneTree

func _initialize():
    test.call_deferred()

func test():
    var capture = AudioEffectCapture.new()
    capture.buffer_length = 2.0
    AudioServer.add_bus_effect(0, capture)
    var game = load("res://main.tscn").instantiate()
    root.add_child(game)
    await physics_frame
    var voice = game.get_node("Walker/body/Singing")
    var wind = game.get_node("Wind")
    for p in [voice,wind]:
        print(p.name, " playing=",p.playing," loop=",p.stream.loop_mode," end=",p.stream.loop_end," length=",p.stream.get_length())
        if not p.playing or p.stream.loop_mode != AudioStreamWAV.LOOP_FORWARD:
            quit(1)
            return
    game.walker.set_physics_process(false)
    game.player.set_physics_process(false)
    var levels = []
    for distance in [3,12,48]:
        game.player.place(voice.global_position+Vector3(0,0,distance),Vector3.FORWARD)
        voice.play(.13)
        await create_timer(.2).timeout
        capture.clear_buffer()
        await create_timer(1.0).timeout
        var data = capture.get_buffer(capture.get_frames_available())
        var energy = 0.0
        for frame in data: energy += frame.length_squared()
        var level = linear_to_db(sqrt(energy/max(1,2*data.size())))
        print(distance," m: ", level, " dBFS, ",data.size()," frames")
        levels.append(level)
    for p in [wind,voice]:
        p.play(p.stream.get_length()-.2)
    await create_timer(.65).timeout
    print("loop positions ", wind.get_playback_position()," ",voice.get_playback_position())
    var ok = levels[0]>levels[1] and levels[1]>levels[2] and levels[2]>-65 and voice.playing and wind.playing
    AudioServer.remove_bus_effect(0,0)
    wind.stop()
    voice.stop()
    game.queue_free()
    await create_timer(.25).timeout
    quit(0 if ok else 1)

