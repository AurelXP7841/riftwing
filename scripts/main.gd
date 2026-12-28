extends Node3D
# Point d'entrée : rendu, état du jeu, boucle de jeu. Les écrans sont dans menus.gd.

const Levels = preload("res://scripts/levels.gd")
const World = preload("res://scripts/world.gd")
const Jet = preload("res://scripts/plane.gd")
const Sfx = preload("res://scripts/sfx.gd")
const Touch = preload("res://scripts/touch.gd")
const UI = preload("res://scripts/ui.gd")
const Hud = preload("res://scripts/hud.gd")
const Menus = preload("res://scripts/menus.gd")
const SAVE := "user://riftwing.cfg"
const QUALITY_NAMES := ["Bas", "Moyen", "Haut", "EXTRÊME"]

enum State { MENU, PLAY, PAUSE, OVER, WIN }

var state := State.MENU
var world := World.new()
var plane := Jet.new()
var sfx := Sfx.new()
var touch := Touch.new()
var hud := Hud.new()
var menus := Menus.new()
var camera := Camera3D.new()
var sun := DirectionalLight3D.new()
var env := Environment.new()
var sky_mat := ShaderMaterial.new()
var post := ColorRect.new()
var post_mat := ShaderMaterial.new()
var mirror := SubViewport.new()
var mirror_cam := Camera3D.new()
var popups := Control.new()
var sun_cache := {}

# Sauvegarde
var mobile := false
var quality := 3
var unlocked := 0
var best := 0
var best_stage := 1
var best_distance := 0
var coins := 0
var stars := {}
var skin := 0
var owned := [0]
var sensitivity := 1.0
var invert_y := false

# Partie en cours
var level_index := 0
var level := {}
var stage := 1
var fever := false
var record_announced := false
var cur_speed := 0.0
var shields := 3
var bonus := 0
var combo := 0
var combo_time := 0.0
var best_combo := 0
var energy := 1.0
var rings_got := 0
var earned_stars := 0
var earned_coins := 0
var invulnerable := 0.0
var shake := 0.0
var flash := 0.0
var menu_time := 0.0
var god_mode := false

func _ready() -> void:
	mobile = OS.has_feature("mobile")
	_load()
	_setup_environment()
	add_child(world)
	add_child(plane)
	add_child(camera)
	add_child(sfx)
	camera.far = 1500.0
	camera.fov = 70.0
	# Caméra miroir sous l'eau : vrais reflets. L'eau (calque 2) est exclue.
	add_child(mirror)
	mirror.add_child(mirror_cam)
	mirror_cam.cull_mask = 1
	mirror_cam.far = 900.0
	_setup_ui()
	_apply_quality()
	plane.set_skin(skin)
	_load_level(mini(unlocked, Levels.COUNT - 1))
	menus.show_main()

func _setup_environment() -> void:
	sky_mat.shader = load("res://shaders/sky.gdshader")
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.fog_enabled = true
	env.fog_sky_affect = 0.0
	env.fog_sun_scatter = 0.35
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun.directional_shadow_max_distance = 240.0
	add_child(sun)

func _setup_ui() -> void:
	var post_layer := CanvasLayer.new()
	post_layer.layer = 1
	add_child(post_layer)
	post_mat.shader = load("res://shaders/post.gdshader")
	post.material = post_mat
	post.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	post.mouse_filter = Control.MOUSE_FILTER_IGNORE
	post_layer.add_child(post)
	var ui := CanvasLayer.new()
	ui.layer = 2
	add_child(ui)
	ui.add_child(hud)
	ui.add_child(touch)
	touch.pause_pressed.connect(pause)
	popups.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(popups)
	popups.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menus.game = self
	ui.add_child(menus)

# --- Ciel et soleil --------------------------------------------------------

# Position du soleil dans un ciel photo : le pixel le plus lumineux.
func _find_sun(name: String, tex: Texture2D) -> Vector2:
	if not sun_cache.has(name):
		var found := Vector2(0.5, 0.35)
		var img := tex.get_image()
		if img != null and not img.is_empty():
			if img.is_compressed():
				img.decompress()
			img.clear_mipmaps()
			img.resize(256, 128, Image.INTERPOLATE_BILINEAR)
			var brightest := 0.0
			for y in 64:
				for x in 256:
					var l := img.get_pixel(x, y).get_luminance()
					if l > brightest:
						brightest = l
						found = Vector2((x + 0.5) / 256.0, (y + 0.5) / 128.0)
		sun_cache[name] = found
	return sun_cache[name]

func _apply_sky() -> void:
	var info: Dictionary = Levels.WORLDS[level.world]
	var sky_name: String = info.sky
	var tint: Color = info.tint
	var fog: Color = level.fog
	var path := "res://assets/sky_%s.hdr" % sky_name
	var direction := Vector3(0.45, 0.3, -0.84).normalized()
	var photo := quality > 0 and ResourceLoader.exists(path)
	sky_mat.set_shader_parameter("use_pano", photo)
	sky_mat.set_shader_parameter("horizon", fog)
	sky_mat.set_shader_parameter("sky_top", fog.darkened(0.55))
	sky_mat.set_shader_parameter("tint", tint)
	if photo:
		var tex: Texture2D = load(path)
		var at := _find_sun(sky_name, tex)
		# On tourne le ciel pour placer le soleil devant, légèrement à droite.
		var azimuth := 0.6
		var turn := at.x - (azimuth / TAU + 0.5)
		sky_mat.set_shader_parameter("pano", tex)
		sky_mat.set_shader_parameter("rotation_u", turn)
		var theta := clampf(at.y * PI, 0.25, 1.45)
		direction = Vector3(sin(theta) * sin(azimuth), cos(theta), -sin(theta) * cos(azimuth))
	# La lumière vient de côté/arrière pour bien éclairer l'avion et les reliefs visibles.
	var light_from := Vector3(direction.x, maxf(direction.y, 0.3), absf(direction.z) * 0.6).normalized()
	sun.look_at_from_position(light_from * 10.0, Vector3.ZERO, Vector3.UP)
	sun.light_color = Color(1.0, 0.95, 0.88).lerp(Color(1.0, 0.68, 0.45), 1.0 if sky_name == "sunset" else 0.0) * tint
	sun.light_energy = 1.1 if sky_name == "dusk" else 1.6
	env.ambient_light_energy = 0.85
	env.fog_light_color = fog
	env.fog_density = 0.0030 if level.world == 8 else 0.0018
	set_meta("sun_direction", direction)

# --- Partie ----------------------------------------------------------------

func _load_level(i: int) -> void:
	level_index = i
	level = Levels.get_level(i)
	stage = 1
	level["fog"] = Levels.WORLDS[level.world].fog
	_apply_sky()
	world.setup(level, quality, 1000 + i * 37)
	plane.reset()
	_place_camera(1.0)

func start_level(i: int) -> void:
	_load_level(i)
	shields = 3
	bonus = 0
	combo = 0
	best_combo = 0
	energy = 1.0
	fever = false
	record_announced = false
	rings_got = 0
	invulnerable = 1.2
	shake = 0.0
	flash = 0.0
	_apply_controls()
	menus.close()
	resume()
	popup(level.name, UI.CYAN, 44)

func resume() -> void:
	state = State.PLAY
	menus.close()
	hud.visible = true
	UI.appear(hud)
	touch.visible = mobile
	sfx.engine.play()

func pause() -> void:
	if state != State.PLAY:
		return
	state = State.PAUSE
	sfx.engine.stop()
	menus.show_pause()

func open_menu() -> void:
	state = State.MENU
	sfx.engine.stop()
	for c in popups.get_children():
		c.queue_free()

func score() -> int:
	return int(-plane.position.z) + bonus

func popup(text: String, color: Color, font_size := 40) -> void:
	var l := UI.label(text, font_size, color)
	l.size = Vector2(700, font_size + 20)
	var screen := popups.get_viewport_rect().size
	l.position = Vector2(screen.x * 0.5 - 350.0, screen.y * 0.22 + (popups.get_child_count() % 3) * 56.0)
	l.pivot_offset = l.size * 0.5
	popups.add_child(l)
	var tween := l.create_tween()
	tween.tween_property(l, "scale", Vector2.ONE, 0.25).from(Vector2(0.3, 0.3)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_interval(0.5)
	tween.tween_property(l, "position:y", l.position.y - 70.0, 0.4)
	tween.parallel().tween_property(l, "modulate:a", 0.0, 0.4)
	tween.tween_callback(l.queue_free)

func _multiplier() -> int:
	return 1 + mini(combo / 2, 7)

func _reward(points: int, charge: float, label: String, color: Color) -> void:
	combo += 1
	combo_time = 5.0
	best_combo = maxi(best_combo, combo)
	if _multiplier() >= 5 and not fever:
		fever = true
		sfx.ring.play()
		popup("FIÈVRE !  POINTS DOUBLÉS", UI.PINK, 56)
	var gained := points * _multiplier() * (2 if fever else 1)
	bonus += gained
	energy = minf(energy + charge, 1.0)
	flash = 0.6
	popup("%s +%d%s" % [label, gained, "  x%d" % _multiplier() if _multiplier() > 1 else ""], color)

func _end(won: bool) -> void:
	state = State.WIN if won else State.OVER
	sfx.engine.stop()
	var points := score()
	var record := points > best
	best = maxi(best, points)
	earned_stars = 0
	earned_coins = rings_got * 5 + int(points / 250.0)
	if won and level_index < Levels.COUNT:
		earned_stars = 1
		if shields == 3:
			earned_stars += 1
		if world.rings_total == 0 or rings_got >= int(ceil(world.rings_total * 0.6)):
			earned_stars += 1
		var key := str(level_index)
		var before: int = stars.get(key, 0)
		earned_coins += maxi(earned_stars - before, 0) * 20
		stars[key] = maxi(before, earned_stars)
		unlocked = maxi(unlocked, mini(level_index + 1, Levels.COUNT - 1))
	coins += earned_coins
	if is_endless():
		best_stage = maxi(best_stage, stage)
		best_distance = maxi(best_distance, int(-plane.position.z))
	_save()
	var length: float = level.length
	var ratio := clampf(-plane.position.z / length, 0.0, 1.0) if length > 0.0 else -1.0
	menus.show_end(won, points, record, ratio)

func _apply_controls() -> void:
	touch.sensitivity = sensitivity
	touch.invert_y = invert_y

func _apply_quality() -> void:
	var vp := get_viewport()
	vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X, Viewport.MSAA_4X][quality]
	vp.scaling_3d_scale = [0.7, 0.9, 1.0, 1.0][quality]
	vp.use_debanding = quality >= 2
	sun.shadow_enabled = quality > 0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if quality >= 2 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	RenderingServer.directional_shadow_atlas_set_size(4096 if quality == 3 else 2048, true)
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_HIGH if quality == 3 else RenderingServer.SHADOW_QUALITY_SOFT_LOW)
	env.glow_enabled = quality > 0
	env.glow_intensity = 1.0 if quality == 3 else 0.8
	env.glow_bloom = 0.08 if quality == 3 else 0.03
	env.sky.radiance_size = Sky.RADIANCE_SIZE_256 if quality >= 2 else Sky.RADIANCE_SIZE_128
	mirror.msaa_3d = Viewport.MSAA_2X if quality == 3 else Viewport.MSAA_DISABLED
	mirror.render_target_update_mode = SubViewport.UPDATE_ALWAYS if quality >= 2 else SubViewport.UPDATE_DISABLED
	post.visible = quality > 0
	post_mat.set_shader_parameter("strength", 1.0 if quality >= 2 else 0.5)
	plane.set_effects(quality)

func set_quality(q: int) -> void:
	quality = q
	_apply_quality()
	_load_level(level_index)
	_save()

func _keyboard_steer() -> Vector2:
	# Codes physiques : ZQSD sur clavier AZERTY, WASD sur QWERTY, plus les flèches.
	var v := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		v.x -= 1.0
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		v.x += 1.0
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
		v.y += 1.0
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
		v.y -= 1.0
	var pad := Vector2(Input.get_joy_axis(0, JOY_AXIS_LEFT_X), -Input.get_joy_axis(0, JOY_AXIS_LEFT_Y))
	if pad.length() > 0.2:
		v += pad
	if invert_y:
		v.y = -v.y
	return v.limit_length(1.0)

func _place_camera(weight: float) -> void:
	var p := plane.position
	var target := Vector3(p.x * 0.82, p.y * 0.85 + 4.5, p.z + 11.5)
	camera.position.x = lerpf(camera.position.x, target.x, weight)
	camera.position.y = lerpf(camera.position.y, target.y, weight)
	camera.position.z = target.z
	camera.look_at(Vector3(p.x * 0.9, p.y * 0.9 + 1.0, p.z - 14.0))

func _update_render() -> void:
	if quality >= 2:
		var size := Vector2i(get_viewport().get_visible_rect().size * (0.85 if quality == 3 else 0.6))
		if mirror.size != size:
			mirror.size = size
		var t := camera.global_transform
		var forward := -t.basis.z
		var pos := Vector3(t.origin.x, -t.origin.y, t.origin.z)
		mirror_cam.look_at_from_position(pos, pos + Vector3(forward.x, -forward.y, forward.z), Vector3.UP)
		mirror_cam.fov = camera.fov
		mirror_cam.h_offset = camera.h_offset
		mirror_cam.v_offset = -camera.v_offset
		mirror_cam.make_current()
		world.water_mat.set_shader_parameter("mirror_tex", mirror.get_texture())
	var rays := 0.0
	if quality == 3:
		var direction: Vector3 = get_meta("sun_direction", Vector3.FORWARD)
		var point := camera.global_position + direction * 500.0
		if not camera.is_position_behind(point):
			var screen := get_viewport().get_visible_rect().size
			post_mat.set_shader_parameter("sun_uv", camera.unproject_position(point) / screen)
			rays = 1.0
	post_mat.set_shader_parameter("rays", rays)
	post_mat.set_shader_parameter("flash", flash)

# Derrière les menus : l'avion vole tout seul et la caméra tourne autour.
func _attract(delta: float) -> void:
	menu_time += delta
	var target := Vector3(sin(menu_time * 0.45) * 14.0, 17.0 + sin(menu_time * 0.7) * 3.0, 0)
	var steer := Vector2(clampf((target.x - plane.position.x) * 0.1, -0.6, 0.6), clampf((target.y - plane.position.y) * 0.1, -0.5, 0.5))
	plane.visible = true
	plane.fly(delta, steer, 30.0, false)
	plane.position.y = maxf(plane.position.y, 30.0)
	world.update_world(plane.position.z, delta)
	var angle := sin(menu_time * 0.18) * 1.3
	camera.position = plane.position + Vector3(sin(angle) * 12.0, 3.5, cos(angle) * 12.0)
	camera.look_at(plane.position + Vector3(0, 0, -3.0))
	camera.h_offset = 0.0
	camera.v_offset = 0.0
	if plane.position.z < -700.0:
		_load_level(level_index)

func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	flash = maxf(flash - delta * 2.0, 0.0)
	_update_render()
	if state == State.PLAY:
		_play(delta)
	elif state == State.MENU:
		_attract(delta)

func is_endless() -> bool:
	return level_index >= Levels.INFINITE

# Passage au niveau suivant en plein vol, sans recharger le monde.
func _next_stage() -> void:
	stage += 1
	var previous: int = level.world
	level.merge(Levels.endless(stage), true)
	level["fog"] = Levels.WORLDS[level.world].fog
	if level.world != previous:
		_apply_sky()
		world.water_mat.set_shader_parameter("sky_color", level.fog)
		popup(Levels.WORLDS[level.world].name, UI.CYAN, 46)
	flash = 1.0
	sfx.ring.pitch_scale = 1.5
	sfx.ring.play()
	bonus += 250 * stage
	energy = 1.0
	popup("NIVEAU %d  —  PLUS VITE !" % stage, UI.ORANGE, 56)
	if stage % 3 == 0 and shields < 3:
		shields += 1
		popup("BOUCLIER RÉCUPÉRÉ", UI.GREEN, 36)

func _play(delta: float) -> void:
	var wants_boost: bool = touch.boost or Input.is_physical_key_pressed(KEY_SPACE) or Input.is_physical_key_pressed(KEY_SHIFT) or Input.is_joy_button_pressed(0, JOY_BUTTON_A)
	var boost := wants_boost and energy > 0.02
	energy = clampf(energy + delta * (-0.3 if boost else 0.06), 0.0, 1.0)
	var speed: float = level.speed
	var length: float = level.length
	if is_endless():
		# Accélération continue d'un niveau au suivant.
		var within := clampf(-plane.position.z / Levels.STAGE_LENGTH - (stage - 1), 0.0, 1.0)
		speed = lerpf(speed, Levels.endless_speed(stage + 1), within)
	else:
		# Dans un niveau : jusqu'à +25 % à l'arrivée.
		speed *= 1.0 + 0.25 * clampf(-plane.position.z / length, 0.0, 1.0)
	world.cur_speed = speed
	cur_speed = speed
	if boost:
		speed *= 1.55
		bonus += int(delta * 60.0 * _multiplier())
	if combo > 0:
		combo_time -= delta
		if combo_time <= 0.0:
			combo = 0
			fever = false
	var steer := touch.steer if touch.steer != Vector2.ZERO else _keyboard_steer()
	invulnerable = maxf(invulnerable - delta, 0.0)
	# Sous-pas pour ne pas traverser les obstacles à grande vitesse.
	var steps := maxi(int(ceil(speed * delta / 0.6)), 1)
	for i in steps:
		var prev := plane.position
		plane.fly(delta / steps, steer, speed, boost)
		var got := world.collect_rings(prev, plane.position)
		for n in got:
			rings_got += 1
			sfx.ring.pitch_scale = 1.0 + mini(combo, 12) * 0.05
			sfx.ring.play()
			_reward(100, 0.3, "ANNEAU", Color(1.0, 0.82, 0.3))
		if invulnerable <= 0.0 and not god_mode:
			for hp in plane.hit_points():
				if world.collides(hp[0], hp[1]):
					_damage()
					break
		if state != State.PLAY:
			return
	if invulnerable <= 0.0:
		for n in world.near_misses(plane.position):
			_reward(60, 0.2, "RASANT !", Color(0.4, 0.95, 1.0))
	bonus += 25 * world.update_world(plane.position.z, delta)
	plane.visible = invulnerable <= 0.0 or int(invulnerable * 12.0) % 2 == 0
	_place_camera(1.0 - exp(-8.0 * delta))
	shake = maxf(shake - delta * 2.0, 0.0)
	var tremble := shake + (0.05 if boost else 0.0)
	camera.h_offset = randf_range(-tremble, tremble)
	camera.v_offset = randf_range(-tremble, tremble)
	camera.fov = lerpf(camera.fov, 90.0 if boost else 70.0, 1.0 - exp(-5.0 * delta))
	post_mat.set_shader_parameter("rush", 1.0 if boost else 0.0)
	sfx.engine.pitch_scale = 1.5 if boost else 1.0
	var distance := -plane.position.z
	var ratio := 0.0
	var text := ""
	if is_endless():
		if distance >= stage * Levels.STAGE_LENGTH:
			_next_stage()
		ratio = clampf(distance / Levels.STAGE_LENGTH - (stage - 1), 0.0, 1.0)
		text = "%d m   %d km/h" % [int(distance), int(cur_speed * (1.55 if boost else 1.0) * 3.6)]
		if not record_announced and best_distance > 0 and distance > best_distance:
			record_announced = true
			popup("NOUVEAU RECORD !", Color(1.0, 0.82, 0.3), 56)
			sfx.ring.play()
	else:
		ratio = clampf(distance / length, 0.0, 1.0)
		text = "%d %%   %d km/h" % [int(ratio * 100.0), int(cur_speed * (1.55 if boost else 1.0) * 3.6)]
	touch.energy = energy
	touch.fever = fever
	hud.refresh(level.name, ratio, text, shields, score(), energy, combo, _multiplier(), fever)
	if length > 0.0 and distance >= length:
		_end(true)

func _damage() -> void:
	shields -= 1
	combo = 0
	fever = false
	invulnerable = 1.6
	shake = 0.8
	sfx.hit.play()
	popup("CHOC !", Color(1.0, 0.3, 0.25), 52)
	if mobile:
		Input.vibrate_handheld(180)
	# Recentrer pour ne pas rester coincé dans le décor.
	plane.position.x *= 0.6
	plane.vel = Vector2.ZERO
	if shields <= 0:
		plane.visible = false
		_end(false)

func _unhandled_input(event: InputEvent) -> void:
	var key: bool = event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE
	var button: bool = event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_START
	if key or button:
		if state == State.PLAY:
			pause()
		elif state == State.PAUSE:
			resume()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if state == State.PLAY:
			pause()
		elif menus.screen == "main":
			get_tree().quit()
		else:
			menus.show_main()
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready():
		pause()

# --- Sauvegarde ------------------------------------------------------------

func _load() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE) != OK:
		return
	quality = clampi(cfg.get_value("s", "gfx2", quality), 0, 3)
	unlocked = cfg.get_value("s", "unlocked", 0)
	best = cfg.get_value("s", "best", 0)
	best_stage = cfg.get_value("s", "best_stage", 1)
	best_distance = cfg.get_value("s", "best_distance", 0)
	coins = cfg.get_value("s", "coins", 0)
	stars = cfg.get_value("s", "stars", {})
	skin = cfg.get_value("s", "skin", 0)
	owned = cfg.get_value("s", "owned", [0])
	sensitivity = cfg.get_value("s", "sensitivity", 1.0)
	invert_y = cfg.get_value("s", "invert_y", false)

func _save() -> void:
	var cfg := ConfigFile.new()
	var data := {"gfx2": quality, "unlocked": unlocked, "best": best, "best_stage": best_stage, "best_distance": best_distance, "coins": coins, "stars": stars,
		"skin": skin, "owned": owned, "sensitivity": sensitivity, "invert_y": invert_y}
	for key in data:
		cfg.set_value("s", key, data[key])
	cfg.save(SAVE)
