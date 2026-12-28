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
	for i in 101:
		var data: Dictionary = main.Levels.get_level(i)
		check(data.types.size() > 0 and data.gap >= data.speed * 0.9, "niveau injouable: %d %s" % [i, data])
	for i in 99:
		check(main.Levels.get_level(i + 1).speed > main.Levels.get_level(i).speed, "niveau %d pas plus rapide" % (i + 2))
	for n in range(1, 200):
		check(main.Levels.endless_speed(n + 1) >= main.Levels.endless_speed(n), "infini ralentit au niveau %d" % n)
	main.god_mode = true
	main.start_level(100)
	for f in 700:
		main._play(0.05)
	check(main.stage >= 3, "le mode infini ne monte pas de niveau: %d" % main.stage)
	check(main.cur_speed > main.Levels.endless_speed(1), "le mode infini n'accélère pas")
	main._end(false)
	check(main.best_stage >= 3, "record de niveau non enregistré")
	for i in [0, 9, 19, 34, 45, 56, 67, 78, 89, 99, 100]:
		main.quality = i % 4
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
	for n in 10:
		main.menus.page = n
		main.menus.show_levels()
	main.menus.show_hangar()
	main.menus.show_options()
	main.menus.show_main()
	for f in 20:
		main._attract(0.05)
	main.start_level(0)
	main._end(true)
	check(main.earned_stars >= 1 and main.unlocked >= 1, "la victoire ne débloque pas la suite")
	await process_frame
	print("smoke: %d échec(s)" % failures)
	quit(1 if failures > 0 else 0)
