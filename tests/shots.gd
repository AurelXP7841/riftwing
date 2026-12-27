extends SceneTree
# Captures d'écran en CI (Xvfb) : vérifie aussi que les shaders compilent.

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	DirAccess.make_dir_recursive_absolute("res://shots")
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _shot("menu")
	main.god_mode = true
	for i in [0, 2, 4]:
		main.quality = 2
		main._apply_quality()
		main.start_level(i)
		for f in 70:
			main._play(0.05)
		main.touch.visible = true
		main._update_mirror()
		main.state = main.State.PAUSE
		main.menu.visible = false
		await _shot("niveau%d" % (i + 1))
	quit()

func _shot(name: String) -> void:
	for f in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://shots/%s.png" % name)
