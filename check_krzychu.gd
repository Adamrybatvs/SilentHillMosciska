# Run with the Godot project and -- --shots= to leave the mouse free.
extends SceneTree
func _initialize():
    run.call_deferred()

func run():
    var game = load("res://main.tscn").instantiate()
    root.add_child(game)
    await physics_frame
    var npc = game.get_node("Krzychu")
    var event = InputEventKey.new()
    event.keycode = KEY_K
    event.pressed = true
    game.player._unhandled_input(event)
    await create_timer(1.15).timeout
    var d = game.player.global_position.distance_to(npc.global_position)
    print("Krzychu distance=",d," wave=",npc.wave_time," nameplate=",npc.tag.visible," arm=",npc.arm.rotation.z)
    var ok = abs(d-2.68)<.06 and npc.tag.visible and npc.arm.rotation.z<-.9 and game.walker.get_node("body/Singing").playing
    await RenderingServer.frame_post_draw
    root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../out/godot/greeting.png"))
    await create_timer(1.75).timeout
    ok = ok and npc.arm.rotation.z>-.1
    print("Greeting test passed: ",ok)
    game.queue_free()
    await create_timer(.3).timeout
    quit(0 if ok else 1)

