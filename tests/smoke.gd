extends SceneTree
# Test headless : construit chaque obstacle, joue chaque niveau dans les 3 qualités.
# La CI échoue aussi sur toute ligne "SCRIPT ERROR" ou "SHADER ERROR".

var failures := 0

func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		printerr("ECHEC: " + what)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var scene: PackedScene = load("res://scenes/main.tscn")
	var main = scene.instantiate()
	root.add_child(main)
	await process_frame
	if main.get("world") == null:
		printerr("main.gd ne se charge pas")
		quit(1)
		return
	var lib = main.world.obstacles_lib
	var rng := RandomNumberGenerator.new()
	for type in ["bridge", "cables", "trees", "rocks", "arch", "turbine", "balloons"]:
		var o: Dictionary = lib.build(type, -50.0, rng)
		check(o.cols.size() > 0, "obstacle sans collision: " + type)
		lib.animate(o, 1.0)
		lib.hits(o, Vector3(0, 10, -50), 1.0)
		o.node.free()
	for i in main.Levels.LIST.size():
		main.quality = i % 3
		main._apply_quality()
		main.god_mode = true
		main.start_level(i)
		for f in 120:
			main._play(0.05)
		check(main.plane.position.z < -150.0, "l'avion n'avance pas, niveau %d" % i)
		check(main.world.obstacles.size() > 0, "aucun obstacle, niveau %d" % i)
		await process_frame
	# Contrôles tactiles : plein écran, boutons visibles, joystick et boost réactifs.
	root.size = Vector2i(1280, 720)
	main.start_level(0)
	main.touch.visible = true
	await process_frame
	await process_frame
	var t = main.touch
	var screen: Vector2 = t.get_viewport_rect().size
	check(t.size.is_equal_approx(screen) and screen.x > 600.0, "zone tactile pas plein écran: %s / %s" % [t.size, screen])
	for c in [t.boost_center(), t.pause_center(), t.stick_home()]:
		check(Rect2(Vector2.ZERO, screen).has_point(c), "bouton hors écran: %s" % c)
	var press := InputEventScreenTouch.new()
	press.index = 0
	press.pressed = true
	press.position = t.stick_home()
	t._input(press)
	var drag := InputEventScreenDrag.new()
	drag.index = 0
	drag.position = t.stick_home() + Vector2(90, -60)
	t._input(drag)
	check(t.steer.x > 0.5 and t.steer.y > 0.3, "le joystick ne répond pas: %s" % t.steer)
	var second := InputEventScreenTouch.new()
	second.index = 1
	second.pressed = true
	second.position = t.boost_center()
	t._input(second)
	check(t.boost, "le boost ne répond pas")
	t.release()
	main.god_mode = false
	main.start_level(0)
	for n in 3:
		main._damage()
	check(main.state == main.State.OVER, "3 chocs doivent finir la partie")
	main.show_main_menu()
	main.show_levels()
	main.show_options()
	await process_frame
	print("smoke: %d échec(s)" % failures)
	quit(1 if failures > 0 else 0)
