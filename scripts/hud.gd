extends PanelContainer
# Affichage en jeu : niveau, progression, boucliers, score.

const UI = preload("res://scripts/ui.gd")

var _name := UI.label("", 26)
var _bar := ProgressBar.new()
var _distance := UI.label("", 22, Color(0.65, 0.92, 1.0))
var _score := UI.label("", 30, Color(1.0, 0.82, 0.3))
var _pips: Array = []
var _energy := ProgressBar.new()
var _combo := UI.label("", 34, Color(0.4, 0.95, 1.0))
var _last_combo := 0
var _shields := 3

func _ready() -> void:
	position = Vector2(56, 20)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("panel", UI.box(Color(UI.NIGHT, 0.78), 22, Color(UI.CYAN, 0.6), 14.0))
	var column := VBoxContainer.new()
	add_child(column)
	column.add_child(_name)
	_bar.custom_minimum_size = Vector2(300, 14)
	_bar.show_percentage = false
	_bar.add_theme_stylebox_override("background", UI.box(Color(1, 1, 1, 0.14), 7, Color(0, 0, 0, 0), 0.0))
	_bar.add_theme_stylebox_override("fill", UI.box(UI.ORANGE, 7, Color(0, 0, 0, 0), 0.0))
	column.add_child(_bar)
	column.add_child(_distance)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	column.add_child(row)
	for i in 3:
		var pip := Panel.new()
		pip.custom_minimum_size = Vector2(46, 18)
		pip.add_theme_stylebox_override("panel", UI.box(UI.CYAN, 9, Color.WHITE, 0.0))
		row.add_child(pip)
		_pips.append(pip)
	column.add_child(_score)
	_energy.custom_minimum_size = Vector2(300, 18)
	_energy.show_percentage = false
	_energy.add_theme_stylebox_override("background", UI.box(Color(1, 1, 1, 0.14), 9, Color(0, 0, 0, 0), 0.0))
	_energy.add_theme_stylebox_override("fill", UI.box(UI.CYAN, 9, Color.WHITE, 0.0))
	column.add_child(_energy)
	column.add_child(_combo)

func refresh(level_name: String, ratio: float, distance: String, shields: int, score: int, energy: float, combo: int, multiplier: int, fever: bool) -> void:
	_combo.add_theme_color_override("font_color", Color(1.0, 0.35, 0.65) if fever else Color(0.4, 0.95, 1.0))
	_energy.value = energy * 100.0
	_combo.visible = combo > 1
	_combo.text = ("FIÈVRE  " if fever else "COMBO ") + "%d  x%d" % [combo, multiplier]
	if combo > _last_combo and combo > 1:
		_combo.pivot_offset = _combo.size * 0.5
		_combo.create_tween().tween_property(_combo, "scale", Vector2.ONE, 0.3).from(Vector2(1.5, 1.5)).set_trans(Tween.TRANS_BACK)
	_last_combo = combo
	_name.text = level_name
	_bar.visible = ratio >= 0.0
	_bar.value = ratio * 100.0
	_distance.text = distance
	_score.text = "%d pts" % score
	if shields != _shields:
		_shields = shields
		for i in 3:
			var pip: Panel = _pips[i]
			pip.create_tween().tween_property(pip, "modulate", Color.WHITE if i < shields else Color(1, 0.2, 0.2, 0.25), 0.35)
