extends Control
# Tous les écrans de menu, avec transitions, entrées en cascade, particules, étoiles et confettis.

const UI = preload("res://scripts/ui.gd")
const Levels = preload("res://scripts/levels.gd")
const Jet = preload("res://scripts/plane.gd")

var game
var screen := ""
var page := 0
var veil := ColorRect.new()
var sparks := CPUParticles2D.new()
var holder := CenterContainer.new()
var wipe := ColorRect.new()
var _delay := 0.0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader := Shader.new()
	shader.code = """shader_type canvas_item;
void fragment() {
	float w = sin(UV.x * 5.0 + TIME * 0.7) * 0.5 + sin(UV.y * 7.0 - TIME * 0.5) * 0.5;
	vec3 c = mix(vec3(0.02, 0.10, 0.24), vec3(0.34, 0.10, 0.34), UV.x + w * 0.2);
	c = mix(c, vec3(0.9, 0.35, 0.12), smoothstep(0.55, 1.1, UV.y + w * 0.12));
	float ray = smoothstep(0.86, 1.0, sin((UV.x * 1.6 - UV.y) * 9.0 - TIME * 1.1));
	COLOR = vec4(c + ray * 0.25, 0.34 + ray * 0.08);
}
"""
	var m := ShaderMaterial.new()
	m.shader = shader
	veil.material = m
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(veil)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sparks.amount = 70
	sparks.lifetime = 7.0
	sparks.preprocess = 7.0
	sparks.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	sparks.direction = Vector2(0.2, -1)
	sparks.gravity = Vector2.ZERO
	sparks.initial_velocity_min = 30.0
	sparks.initial_velocity_max = 110.0
	sparks.scale_amount_min = 3.0
	sparks.scale_amount_max = 9.0
	sparks.color = Color(1.0, 0.8, 0.45, 0.55)
	add_child(sparks)
	add_child(holder)
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	wipe.color = Color(UI.CYAN, 0.9)
	wipe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wipe.visible = false
	add_child(wipe)
	resized.connect(_layout)
	_layout()

func _layout() -> void:
	sparks.position = Vector2(size.x * 0.5, size.y * 0.75)
	sparks.emission_rect_extents = Vector2(size.x * 0.5, size.y * 0.35)

func close() -> void:
	screen = ""
	visible = false

# Balayage en biais entre deux écrans.
func _sweep() -> void:
	wipe.visible = true
	wipe.size = Vector2(size.x * 0.35, size.y * 1.4)
	wipe.rotation = 0.18
	var t := wipe.create_tween()
	t.tween_property(wipe, "position", Vector2(size.x * 1.1, -size.y * 0.2), 0.38).from(Vector2(-size.x * 0.5, -size.y * 0.2)).set_trans(Tween.TRANS_CUBIC)
	t.tween_callback(wipe.hide)

func _open(name: String, title: String, color: Color) -> VBoxContainer:
	if name != screen:
		_sweep()
	screen = name
	visible = true
	game.hud.visible = false
	game.touch.visible = false
	game.touch.release()
	for c in holder.get_children():
		c.queue_free()
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UI.box(Color(UI.NIGHT, 0.82), 34, Color(color, 0.9), 22.0))
	holder.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	panel.add_child(column)
	var heading := UI.title(title, 76 if name == "main" else 46)
	column.add_child(heading)
	UI.appear(panel)
	_delay = 0.06
	return column

func _add(parent: Control, text: String, color: Color, action: Callable, enabled := true, width := 440.0) -> Button:
	var b := UI.button(text, color, action, enabled, width)
	parent.add_child(b)
	UI.appear(b, _delay)
	_delay += 0.035
	if enabled and not game.mobile and b.get_viewport().gui_get_focus_owner() == null:
		b.grab_focus.call_deferred()
	return b

func _row(parent: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	parent.add_child(row)
	return row

func _pulse(node: Control) -> void:
	var t := node.create_tween().set_loops()
	t.tween_property(node, "self_modulate", Color(1.35, 1.25, 1.1), 0.6).set_trans(Tween.TRANS_SINE)
	t.tween_property(node, "self_modulate", Color.WHITE, 0.6).set_trans(Tween.TRANS_SINE)

func _total_stars() -> int:
	var total := 0
	for v in game.stars.values():
		total += int(v)
	return total

func show_main() -> void:
	game.open_menu()
	var column := _open("main", "RIFTWING", UI.CYAN)
	column.add_child(UI.label("★ %d / 300     ● %d pièces     Record %d" % [_total_stars(), game.coins, game.best], 22, Color(1.0, 0.85, 0.4)))
	var next := mini(game.unlocked, Levels.COUNT - 1)
	_pulse(_add(column, "▶  JOUER — niveau %d" % (next + 1), UI.ORANGE, game.start_level.bind(next), true, 560.0))
	var first := _row(column)
	_add(first, "100 Niveaux", UI.CYAN, func() -> void:
		page = mini(game.unlocked, Levels.COUNT - 1) / 10
		show_levels(), true, 274.0)
	_pulse(_add(first, "∞ Infini (niv. %d)" % game.best_stage, UI.PINK, game.start_level.bind(Levels.INFINITE), true, 274.0))
	var second := _row(column)
	_add(second, "Hangar", UI.GREEN, show_hangar, true, 274.0)
	_add(second, "Options", UI.VIOLET, show_options, true, 274.0)
	if not game.mobile:
		_add(column, "Quitter", UI.SLATE, get_tree().quit, true, 560.0)

func show_levels() -> void:
	game.open_menu()
	var info: Dictionary = Levels.WORLDS[page]
	var color: Color = UI.LEVEL_COLORS[page % UI.LEVEL_COLORS.size()]
	var column := _open("levels%d" % page, "Monde %d — %s" % [page + 1, info.name], color)
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	column.add_child(grid)
	for k in 10:
		var i := page * 10 + k
		var open: bool = i <= game.unlocked
		var got: int = game.stars.get(str(i), 0)
		var text := "%d\n%s" % [i + 1, "★".repeat(got) + "☆".repeat(3 - got) if open else "—"]
		var b := _add(grid, text, UI.ORANGE if k == 9 else color, game.start_level.bind(i), open, 156.0)
		b.custom_minimum_size.y = 108
	var nav := _row(column)
	_add(nav, "◀", UI.SLATE, func() -> void:
		page = posmod(page - 1, 10)
		show_levels(), true, 130.0)
	_add(nav, "Retour", UI.VIOLET, show_main, true, 300.0)
	_add(nav, "▶", UI.SLATE, func() -> void:
		page = posmod(page + 1, 10)
		show_levels(), true, 130.0)

func show_hangar() -> void:
	game.open_menu()
	var column := _open("hangar", "Hangar", UI.GREEN)
	column.add_child(UI.label("● %d pièces (anneaux, étoiles et distance)" % game.coins, 24, Color(1.0, 0.85, 0.4)))
	for i in Jet.SKINS.size():
		var paint: Dictionary = Jet.SKINS[i]
		var mine: bool = game.owned.has(i)
		var text: String = paint.name
		if game.skin == i:
			text += "  ✔"
		elif not mine:
			text += "  —  ● %d" % paint.price
		var accent: Color = paint.accent
		_add(column, text, accent.darkened(0.15), _pick_skin.bind(i), mine or game.coins >= int(paint.price))
	_add(column, "Retour", UI.SLATE, show_main)

func _pick_skin(i: int) -> void:
	if not game.owned.has(i):
		game.coins -= int(Jet.SKINS[i].price)
		game.owned.append(i)
		_confetti()
	game.skin = i
	game.plane.set_skin(i)
	game._save()
	show_hangar()

func show_options() -> void:
	game.open_menu()
	var column := _open("options", "Options", UI.VIOLET)
	_add(column, "Graphismes : %s" % game.QUALITY_NAMES[game.quality], UI.ORANGE, func() -> void:
		game.set_quality((game.quality + 1) % 4)
		show_options())
	_add(column, "Sensibilité tactile : %d %%" % roundi(game.sensitivity * 100.0), UI.CYAN, func() -> void:
		game.sensitivity = 0.75 if game.sensitivity >= 1.5 else game.sensitivity + 0.25
		game._save()
		show_options())
	_add(column, "Axe vertical inversé : %s" % ("oui" if game.invert_y else "non"), UI.PINK, func() -> void:
		game.invert_y = not game.invert_y
		game._save()
		show_options())
	_add(column, "Retour", UI.SLATE, show_main)

func show_pause() -> void:
	var column := _open("pause", "Pause", UI.CYAN)
	_add(column, "Reprendre", UI.GREEN, game.resume)
	_add(column, "Recommencer", UI.ORANGE, game.start_level.bind(game.level_index))
	_add(column, "Menu", UI.SLATE, show_main)

func show_end(won: bool, points: int, record: bool, ratio: float) -> void:
	var column := _open("end", "NIVEAU RÉUSSI !" if won else "CRASH !", UI.GREEN if won else UI.PINK)
	if won and game.level_index < Levels.COUNT:
		var row := _row(column)
		for i in 3:
			var star := UI.label("★", 92, Color(1.0, 0.8, 0.15) if i < game.earned_stars else Color(1, 1, 1, 0.18))
			star.custom_minimum_size = Vector2(110, 110)
			star.pivot_offset = Vector2(55, 55)
			row.add_child(star)
			star.scale = Vector2.ZERO
			var t := star.create_tween()
			t.tween_interval(0.25 + i * 0.25)
			t.tween_property(star, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		_confetti()
	elif game.is_endless():
		column.add_child(UI.label("Niveau %d atteint   (record : %d)" % [game.stage, game.best_stage], 32, Color(1.0, 0.6, 0.8)))
		var missing: int = game.best_distance - int(-game.plane.position.z)
		if missing > 0:
			column.add_child(UI.label("Plus que %d m pour battre ton record !" % missing, 28, Color(1.0, 0.6, 0.4)))
	elif ratio >= 0.0:
		column.add_child(UI.label("Tu étais à %d %% de l'arrivée !" % int(ratio * 100.0), 30, Color(1.0, 0.6, 0.4)))
	var total := UI.label("0", 58, Color(1.0, 0.82, 0.3))
	column.add_child(total)
	var count := func(v: float) -> void: total.text = str(int(v))
	total.create_tween().tween_method(count, 0.0, float(points), 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	var line := "NOUVEAU RECORD !" if record else "Record : %d" % game.best
	column.add_child(UI.label("%s    ● +%d    Meilleur combo : %d" % [line, game.earned_coins, game.best_combo], 24))
	if won and game.level_index + 1 < Levels.COUNT:
		_pulse(_add(column, "Niveau suivant ▶", UI.GREEN, game.start_level.bind(game.level_index + 1)))
		_add(column, "Recommencer", UI.ORANGE, game.start_level.bind(game.level_index))
	else:
		_pulse(_add(column, "ENCORE UNE FOIS !", UI.ORANGE, game.start_level.bind(game.level_index)))
	_add(column, "Menu", UI.SLATE, show_main)

func _confetti() -> void:
	var colors := [UI.ORANGE, UI.CYAN, UI.PINK, UI.GREEN, UI.VIOLET]
	for i in colors.size():
		var c := CPUParticles2D.new()
		c.position = Vector2(size.x * (0.1 + 0.2 * i), -20)
		c.one_shot = true
		c.amount = 45
		c.lifetime = 2.6
		c.explosiveness = 0.85
		c.direction = Vector2(0, 1)
		c.spread = 70.0
		c.gravity = Vector2(0, 260)
		c.initial_velocity_min = 100.0
		c.initial_velocity_max = 380.0
		c.angular_velocity_min = -360.0
		c.angular_velocity_max = 360.0
		c.scale_amount_min = 6.0
		c.scale_amount_max = 14.0
		c.color = colors[i]
		add_child(c)
		c.finished.connect(c.queue_free)
		c.emitting = true
