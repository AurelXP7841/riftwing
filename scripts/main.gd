extends Node3D
# Point d'entrée : environnement, état du jeu, menus, HUD, sauvegarde.

const Levels = preload("res://scripts/levels.gd")
const World = preload("res://scripts/world.gd")
const Jet = preload("res://scripts/plane.gd")
const Sfx = preload("res://scripts/sfx.gd")
const Touch = preload("res://scripts/touch.gd")
const SAVE := "user://riftwing.cfg"
const QUALITY_NAMES := ["Bas", "Moyen", "Haut"]

enum State { MENU, PLAY, PAUSE, OVER, WIN }

var state := State.MENU
var world := World.new()
var plane := Jet.new()
var sfx := Sfx.new()
var touch := Touch.new()
var camera := Camera3D.new()
var sun := DirectionalLight3D.new()
var env := Environment.new()
var sky_mat := ShaderMaterial.new()
var post := ColorRect.new()
var post_mat := ShaderMaterial.new()
var menu := CenterContainer.new()
var hud := Label.new()

var mobile := false
var quality := 2
var unlocked := 0
var best := 0
var sensitivity := 1.0
var invert_y := false
var level_index := 0
var shields := 3
var bonus := 0
var invulnerable := 0.0
var shake := 0.0
var god_mode := false

func _ready() -> void:
	mobile = OS.has_feature("mobile")
	quality = 1 if mobile else 2
	_load()
	_setup_environment()
	add_child(world)
	add_child(plane)
	add_child(camera)
	add_child(sfx)
	camera.far = 1500.0
	camera.fov = 70.0
	_setup_ui()
	_apply_quality()
	_load_level(0)
	show_main_menu()

func _setup_environment() -> void:
	sky_mat.shader = load("res://shaders/sky.gdshader")
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.9
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_density = 0.0022
	env.fog_sky_affect = 0.0
	env.fog_sun_scatter = 0.35
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun.light_energy = 1.5
	sun.directional_shadow_max_distance = 220.0
	add_child(sun)

func _setup_ui() -> void:
	var post_layer := CanvasLayer.new()
	post_layer.layer = 1
	add_child(post_layer)
	post_mat.shader = load("res://shaders/post.gdshader")
	post.material = post_mat
	post.set_anchors_preset(Control.PRESET_FULL_RECT)
	post.mouse_filter = Control.MOUSE_FILTER_IGNORE
	post_layer.add_child(post)
	var ui := CanvasLayer.new()
	ui.layer = 2
	add_child(ui)
	hud.position = Vector2(60, 24)
	hud.add_theme_font_size_override("font_size", 28)
	hud.add_theme_constant_override("outline_size", 8)
	hud.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	ui.add_child(hud)
	ui.add_child(touch)
	touch.pause_pressed.connect(pause)
	menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.add_child(menu)

# --- Menus -----------------------------------------------------------------

func _panel(title: String) -> VBoxContainer:
	for c in menu.get_children():
		c.queue_free()
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.03, 0.07, 0.13, 0.86)
	style.set_corner_radius_all(20)
	style.set_content_margin_all(28)
	panel.add_theme_stylebox_override("panel", style)
	menu.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	var label := Label.new()
	label.text = title
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 44)
	box.add_child(label)
	menu.visible = true
	touch.visible = false
	touch.release()
	return box

func _button(parent: Control, text: String, action: Callable, enabled := true) -> Button:
	var b := Button.new()
	b.text = text
	b.disabled = not enabled
	b.custom_minimum_size = Vector2(440, 62)
	b.add_theme_font_size_override("font_size", 26)
	b.pressed.connect(action)
	parent.add_child(b)
	if enabled and not mobile and parent.get_viewport().gui_get_focus_owner() == null:
		b.grab_focus.call_deferred()
	return b

func show_main_menu() -> void:
	state = State.MENU
	sfx.engine.stop()
	hud.text = ""
	var box := _panel("RIFTWING")
	_button(box, "Jouer", start_level.bind(mini(unlocked, Levels.LIST.size() - 1)))
	_button(box, "Niveaux", show_levels)
	_button(box, "Options", show_options)
	if not mobile:
		_button(box, "Quitter", get_tree().quit)
	var info := Label.new()
	info.text = "Record : %d" % best
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(info)

func show_levels() -> void:
	var box := _panel("Niveaux")
	var grid := GridContainer.new()
	grid.columns = 2
	box.add_child(grid)
	for i in Levels.LIST.size():
		var name: String = Levels.LIST[i].name
		var b := _button(grid, "%d. %s" % [i + 1, name], start_level.bind(i), i <= unlocked)
		b.custom_minimum_size = Vector2(340, 62)
	_button(box, "Retour", show_main_menu)

func show_options() -> void:
	var box := _panel("Options")
	_button(box, "Graphismes : %s" % QUALITY_NAMES[quality], func() -> void:
		quality = (quality + 1) % 3
		_apply_quality()
		_load_level(level_index)
		_save()
		show_options())
	_button(box, "Sensibilité tactile : %d %%" % roundi(sensitivity * 100.0), func() -> void:
		sensitivity = 0.75 if sensitivity >= 1.5 else sensitivity + 0.25
		_apply_controls()
		_save()
		show_options())
	_button(box, "Axe vertical inversé : %s" % ("oui" if invert_y else "non"), func() -> void:
		invert_y = not invert_y
		_apply_controls()
		_save()
		show_options())
	_button(box, "Retour", show_main_menu)

func pause() -> void:
	if state != State.PLAY:
		return
	state = State.PAUSE
	sfx.engine.stop()
	var box := _panel("Pause")
	_button(box, "Reprendre", resume)
	_button(box, "Recommencer", start_level.bind(level_index))
	_button(box, "Menu", show_main_menu)

func resume() -> void:
	state = State.PLAY
	menu.visible = false
	touch.visible = mobile
	sfx.engine.play()

func _end(won: bool) -> void:
	state = State.WIN if won else State.OVER
	sfx.engine.stop()
	var points := score()
	best = maxi(best, points)
	if won:
		unlocked = maxi(unlocked, mini(level_index + 1, Levels.LIST.size() - 1))
	_save()
	var box := _panel("Niveau réussi !" if won else "Crash !")
	var info := Label.new()
	info.text = "Score : %d   Record : %d" % [points, best]
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(info)
	if won and level_index + 1 < Levels.LIST.size():
		_button(box, "Niveau suivant", start_level.bind(level_index + 1))
	_button(box, "Recommencer", start_level.bind(level_index))
	_button(box, "Menu", show_main_menu)

# --- Jeu -------------------------------------------------------------------

func _load_level(i: int) -> void:
	level_index = i
	var level: Dictionary = Levels.LIST[i]
	var elevation: float = level.sun
	sun.rotation_degrees = Vector3(-maxf(elevation, 8.0) - 8.0, 155.0, 0)
	sun.light_color = Color(1.0, 0.72, 0.5).lerp(Color(1.0, 0.97, 0.92), clampf(elevation / 30.0, 0.0, 1.0))
	sky_mat.set_shader_parameter("sky_top", level.sky_top)
	sky_mat.set_shader_parameter("horizon", level.horizon)
	env.fog_light_color = level.horizon
	world.setup(level, quality, 1000 + i * 37)
	plane.reset()
	_place_camera(1.0)

func start_level(i: int) -> void:
	_load_level(i)
	shields = 3
	bonus = 0
	invulnerable = 1.0
	shake = 0.0
	_apply_controls()
	resume()

func score() -> int:
	return int(-plane.position.z) + bonus

func _apply_controls() -> void:
	touch.sensitivity = sensitivity
	touch.invert_y = invert_y

func _apply_quality() -> void:
	var vp := get_viewport()
	vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][quality]
	vp.scaling_3d_scale = [0.7, 0.9, 1.0][quality]
	sun.shadow_enabled = quality > 0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if quality == 2 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	env.glow_enabled = quality == 2
	env.glow_intensity = 0.6
	post.visible = quality > 0
	post_mat.set_shader_parameter("strength", 1.0 if quality == 2 else 0.5)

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

func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	if state == State.PLAY:
		_play(delta)
	elif state == State.MENU:
		world.update_world(plane.position.z, delta)

func _play(delta: float) -> void:
	var level: Dictionary = Levels.LIST[level_index]
	var boost: bool = touch.boost or Input.is_physical_key_pressed(KEY_SPACE) or Input.is_physical_key_pressed(KEY_SHIFT) or Input.is_joy_button_pressed(0, JOY_BUTTON_A)
	var speed: float = level.speed
	if float(level.length) <= 0.0:
		speed += minf(score() / 250.0, 35.0)
	if boost:
		speed *= 1.45
		bonus += int(delta * 60.0)
	var steer := touch.steer if touch.steer != Vector2.ZERO else _keyboard_steer()
	invulnerable = maxf(invulnerable - delta, 0.0)
	# Sous-pas pour ne pas traverser les obstacles à grande vitesse.
	var steps := int(ceil(speed * delta / 0.6))
	for i in maxi(steps, 1):
		var dt := delta / maxi(steps, 1)
		var prev := plane.position
		plane.fly(dt, steer, speed, boost)
		var got := world.collect_rings(prev, plane.position)
		if got > 0:
			bonus += 100 * got
			sfx.ring.play()
		if invulnerable <= 0.0 and not god_mode:
			for hp in plane.hit_points():
				if world.collides(hp[0], hp[1]):
					_damage()
					break
		if state != State.PLAY:
			return
	bonus += 25 * world.update_world(plane.position.z, delta)
	plane.visible = invulnerable <= 0.0 or int(invulnerable * 12.0) % 2 == 0
	_place_camera(1.0 - exp(-8.0 * delta))
	shake = maxf(shake - delta * 2.0, 0.0)
	camera.h_offset = randf_range(-shake, shake)
	camera.v_offset = randf_range(-shake, shake)
	camera.fov = lerpf(camera.fov, 84.0 if boost else 70.0, 1.0 - exp(-5.0 * delta))
	post_mat.set_shader_parameter("rush", 1.0 if boost else 0.0)
	sfx.engine.pitch_scale = 1.5 if boost else 1.0
	var length: float = level.length
	var progress := "%d m" % int(-plane.position.z)
	if length > 0.0:
		progress = "%d %%" % int(clampf(-plane.position.z / length, 0.0, 1.0) * 100.0)
		if -plane.position.z >= length:
			_end(true)
	hud.text = "%s   %s\nBoucliers %d   Score %d" % [level.name, progress, shields, score()]

func _damage() -> void:
	shields -= 1
	invulnerable = 1.6
	shake = 0.8
	sfx.hit.play()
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
		elif state == State.MENU:
			get_tree().quit()
		else:
			show_main_menu()
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready():
		pause()

# --- Sauvegarde ------------------------------------------------------------

func _load() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE) != OK:
		return
	quality = clampi(cfg.get_value("s", "quality", quality), 0, 2)
	unlocked = cfg.get_value("s", "unlocked", 0)
	best = cfg.get_value("s", "best", 0)
	sensitivity = cfg.get_value("s", "sensitivity", 1.0)
	invert_y = cfg.get_value("s", "invert_y", false)

func _save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("s", "quality", quality)
	cfg.set_value("s", "unlocked", unlocked)
	cfg.set_value("s", "best", best)
	cfg.set_value("s", "sensitivity", sensitivity)
	cfg.set_value("s", "invert_y", invert_y)
	cfg.save(SAVE)
