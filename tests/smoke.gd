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
