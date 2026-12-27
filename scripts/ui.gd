extends RefCounted
# Style commun à toute l'interface : palette, panneaux, boutons animés, titre.

const NIGHT := Color(0.035, 0.075, 0.15)
const ORANGE := Color(1.0, 0.45, 0.10)
const CYAN := Color(0.08, 0.68, 0.86)
const VIOLET := Color(0.52, 0.33, 0.90)
const PINK := Color(0.93, 0.27, 0.52)
const GREEN := Color(0.12, 0.70, 0.46)
const SLATE := Color(0.27, 0.35, 0.50)
const LEVEL_COLORS := [GREEN, CYAN, ORANGE, SLATE, PINK, VIOLET]

static func box(color: Color, radius := 22, border := Color(1, 1, 1, 0.3), margin := 16.0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(radius)
	s.set_border_width_all(2)
	s.border_color = border
	s.set_content_margin_all(margin)
	s.shadow_color = Color(0, 0, 0, 0.35)
	s.shadow_size = 8
	s.shadow_offset = Vector2(0, 5)
	return s

static func label(text: String, font_size: int, color := Color.WHITE) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0.02, 0.08, 0.85))
	l.add_theme_constant_override("outline_size", maxi(4, font_size / 6))
	return l

# Titre avec dégradé qui défile.
static func title(text: String, font_size: int) -> Label:
	var l := label(text, font_size)
	var shader := Shader.new()
	shader.code = """shader_type canvas_item;
varying vec2 p;
void vertex() { p = VERTEX; }
void fragment() {
	float k = 0.5 + 0.5 * sin(p.x * 0.014 - TIME * 2.2);
	float j = 0.5 + 0.5 * sin(p.x * 0.006 + TIME * 1.3);
	COLOR.rgb *= mix(mix(vec3(1.0, 0.72, 0.15), vec3(1.0, 0.3, 0.55), k), vec3(0.3, 0.9, 1.0), j * 0.65);
}
"""
	var m := ShaderMaterial.new()
	m.shader = shader
	l.material = m
	return l

static func button(text: String, color: Color, action: Callable, enabled := true, width := 440.0) -> Button:
	var b := Button.new()
	b.text = text
	b.disabled = not enabled
	b.custom_minimum_size = Vector2(width, 64)
	b.add_theme_font_size_override("font_size", 28)
	b.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.45))
	b.add_theme_constant_override("outline_size", 5)
	b.add_theme_stylebox_override("normal", box(color.darkened(0.12), 30))
	b.add_theme_stylebox_override("hover", box(color.lightened(0.1), 30, Color.WHITE))
	b.add_theme_stylebox_override("pressed", box(color.darkened(0.35), 30, Color.WHITE))
	b.add_theme_stylebox_override("focus", box(Color(0, 0, 0, 0), 30, Color.WHITE))
	b.add_theme_stylebox_override("disabled", box(Color(0.14, 0.17, 0.24, 0.9), 30, Color(1, 1, 1, 0.08)))
	b.pressed.connect(action)
	if enabled:
		var grow := func(to: float) -> void:
			b.pivot_offset = b.size * 0.5
			b.create_tween().tween_property(b, "scale", Vector2(to, to), 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		b.mouse_entered.connect(grow.bind(1.05))
		b.focus_entered.connect(grow.bind(1.05))
		b.mouse_exited.connect(grow.bind(1.0))
		b.focus_exited.connect(grow.bind(1.0))
		b.button_down.connect(grow.bind(0.95))
		b.button_up.connect(grow.bind(1.0))
	return b

# Apparition : fondu + rebond, à appeler quand le nœud est dans l'arbre.
static func appear(node: Control, delay := 0.0) -> void:
	node.modulate.a = 0.0
	var tween := node.create_tween().set_parallel()
	tween.tween_property(node, "modulate:a", 1.0, 0.22).set_delay(delay)
	tween.tween_property(node, "scale", Vector2.ONE, 0.34).from(Vector2(0.85, 0.85)).set_delay(delay).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var center := func() -> void: node.pivot_offset = node.size * 0.5
	center.call_deferred()
