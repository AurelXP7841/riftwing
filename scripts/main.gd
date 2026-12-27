extends Node3D
# Point d'entrée : environnement, état du jeu, menus, HUD, sauvegarde.

const Levels = preload("res://scripts/levels.gd")
const World = preload("res://scripts/world.gd")
const Jet = preload("res://scripts/plane.gd")
const Sfx = preload("res://scripts/sfx.gd")
const Touch = preload("res://scripts/touch.gd")
const UI = preload("res://scripts/ui.gd")
const Hud = preload("res://scripts/hud.gd")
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
var hud := Hud.new()
var veil := ColorRect.new()

var mirror := SubViewport.new()
var mirror_cam := Camera3D.new()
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
	quality = 2
	_load()
	_setup_environment()
	add_child(world)
	add_child(plane)
	add_child(camera)
	add_child(sfx)
	# Caméra miroir sous l'eau : vrais reflets en qualité Haute. L'eau (calque 2) est exclue.
	mirror.msaa_3d = Viewport.MSAA_DISABLED
	add_child(mirror)
	mirror.add_child(mirror_cam)
	mirror_cam.cull_mask = 1
	mirror_cam.far = 900.0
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
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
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
	post.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	post.mouse_filter = Control.MOUSE_FILTER_IGNORE
	post_layer.add_child(post)
	var ui := CanvasLayer.new()
	ui.layer = 2
	add_child(ui)
	ui.add_child(hud)
	ui.add_child(touch)
	touch.pause_pressed.connect(pause)
	# Voile dégradé animé derrière les menus.
	var shader := Shader.new()
	shader.code = """shader_type canvas_item;
void fragment() {
	float w = sin(UV.x * 5.0 + TIME * 0.7) * 0.5 + sin(UV.y * 7.0 - TIME * 0.5) * 0.5;
	vec3 c = mix(vec3(0.02, 0.10, 0.24), vec3(0.34, 0.10, 0.34), UV.x + w * 0.2);
	COLOR = vec4(mix(c, vec3(0.9, 0.35, 0.12), smoothstep(0.55, 1.1, UV.y + w * 0.12)), 0.55);
}
"""
	var veil_mat := ShaderMaterial.new()
	veil_mat.shader = shader
	veil.material = veil_mat
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(veil)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.add_child(menu)

# --- Menus -----------------------------------------------------------------

func _panel(title: String) -> VBoxContainer:
	for c in menu.get_children():
		c.queue_free()
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UI.box(Color(UI.NIGHT, 0.9), 34, Color(UI.CYAN, 0.75), 26.0))
	menu.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)
	box.add_child(UI.title(title, 72 if title == "RIFTWING" else 48))
	UI.appear(panel)
	menu.visible = true
	veil.visible = true
	hud.visible = false
	touch.visible = false
	touch.release()
	return box

func _button(parent: Control, text: String, color: Color, action: Callable, enabled := true, width := 440.0) -> Button:
	var b := UI.button(text, color, action, enabled, width)
	parent.add_child(b)
	if enabled and not mobile and parent.get_viewport().gui_get_focus_owner() == null:
		b.grab_focus.call_deferred()
	return b

func show_main_menu() -> void:
	state = State.MENU
	sfx.engine.stop()
	var box := _panel("RIFTWING")
	box.add_child(UI.label("Entre les montagnes, au ras de l'eau", 22, Color(0.7, 0.9, 1.0)))
	_button(box, "JOUER", UI.ORANGE, start_level.bind(mini(unlocked, Levels.LIST.size() - 1)))
	_button(box, "Niveaux", UI.CYAN, show_levels)
	_button(box, "Options", UI.VIOLET, show_options)
	if not mobile:
		_button(box, "Quitter", UI.SLATE, get_tree().quit)
	box.add_child(UI.label("Record : %d" % best, 26, Color(1.0, 0.82, 0.3)))

func show_levels() -> void:
	var box := _panel("Niveaux")
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	box.add_child(grid)
	for i in Levels.LIST.size():
		var level_name: String = Levels.LIST[i].name
		var open := i <= unlocked
		var text := "%d  %s" % [i + 1, level_name] if open else "%d  Verrouillé" % (i + 1)
		var b := _button(grid, text, UI.LEVEL_COLORS[i % UI.LEVEL_COLORS.size()], start_level.bind(i), open, 350.0)
		b.custom_minimum_size.y = 84
	_button(box, "Retour", UI.SLATE, show_main_menu)

func show_options() -> void:
	var box := _panel("Options")
	_button(box, "Graphismes : %s" % QUALITY_NAMES[quality], UI.ORANGE, func() -> void:
		quality = (quality + 1) % 3
		_apply_quality()
		_load_level(level_index)
		_save()
		show_options())
	_button(box, "Sensibilité tactile : %d %%" % roundi(sensitivity * 100.0), UI.CYAN, func() -> void:
		sensitivity = 0.75 if sensitivity >= 1.5 else sensitivity + 0.25
		_apply_controls()
		_save()
		show_options())
	_button(box, "Axe vertical inversé : %s" % ("oui" if invert_y else "non"), UI.VIOLET, func() -> void:
		invert_y = not invert_y
		_apply_controls()
		_save()
		show_options())
	_button(box, "Retour", UI.SLATE, show_main_menu)

func pause() -> void:
	if state != State.PLAY:
		return
	state = State.PAUSE
	sfx.engine.stop()
	var box := _panel("Pause")
	_button(box, "Reprendre", UI.GREEN, resume)
	_button(box, "Recommencer", UI.ORANGE, start_level.bind(level_index))
	_button(box, "Menu", UI.SLATE, show_main_menu)

func resume() -> void:
	state = State.PLAY
	menu.visible = false
	veil.visible = false
	hud.visible = true
	UI.appear(hud)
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
	var total := UI.label("0", 64, Color(1.0, 0.82, 0.3))
	box.add_child(total)
	# Score qui monte.
	var count := func(v: float) -> void:
		if is_instance_valid(total):
			total.text = str(int(v))
	total.create_tween().tween_method(count, 0.0, float(points), 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	box.add_child(UI.label("Record : %d" % best, 26))
	if won and level_index + 1 < Levels.LIST.size():
		_button(box, "Niveau suivant", UI.GREEN, start_level.bind(level_index + 1))
	_button(box, "Recommencer", UI.ORANGE, start_level.bind(level_index))
	_button(box, "Menu", UI.SLATE, show_main_menu)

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
	env.glow_enabled = quality > 0
	env.glow_intensity = 0.8
	env.glow_bloom = 0.04
	env.sky.radiance_size = Sky.RADIANCE_SIZE_256 if quality == 2 else Sky.RADIANCE_SIZE_128
	mirror.render_target_update_mode = SubViewport.UPDATE_ALWAYS if quality == 2 else SubViewport.UPDATE_DISABLED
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

func _update_mirror() -> void:
	if quality < 2:
		return
	var size := Vector2i(get_viewport().get_visible_rect().size * 0.6)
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

func _process(delta: float) -> void:
	_update_mirror()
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
	var distance := -plane.position.z
	var ratio := clampf(distance / length, 0.0, 1.0) if length > 0.0 else -1.0
	var text := "%d %%" % int(ratio * 100.0) if length > 0.0 else "%d m" % int(distance)
	hud.refresh(level.name, ratio, text, shields, score())
	if length > 0.0 and distance >= length:
		_end(true)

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
	quality = clampi(cfg.get_value("s", "gfx", quality), 0, 2)
	unlocked = cfg.get_value("s", "unlocked", 0)
	best = cfg.get_value("s", "best", 0)
	sensitivity = cfg.get_value("s", "sensitivity", 1.0)
	invert_y = cfg.get_value("s", "invert_y", false)

func _save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("s", "gfx", quality)
	cfg.set_value("s", "unlocked", unlocked)
	cfg.set_value("s", "best", best)
	cfg.set_value("s", "sensitivity", sensitivity)
	cfg.set_value("s", "invert_y", invert_y)
	cfg.save(SAVE)
