extends Control
signal closed
## On-phone tuning panel. Pauses the match only when nobody else is playing;
## in a live multiplayer match it opens without pausing.

const ROWS := [
	["run_speed", "Run speed", 80.0, 700.0, 10.0],
	["walk_speed", "Walk speed", 20.0, 300.0, 5.0],
	["move_curve_exp", "Stick feel", 0.4, 1.6, 0.02],
	["move_deadzone", "Stick slack", 0.0, 0.3, 0.01],
	["fire_threshold", "Fire point", 0.6, 1.0, 0.01],
	["aim_sensitivity", "Aim sensitivity", 0.4, 2.0, 0.05],
	["jet_accel", "Jet thrust", 1200.0, 4200.0, 50.0],
	["fuel_drain", "Fuel drain", 15.0, 90.0, 1.0],
	["camera_zoom", "Camera zoom", 1.2, 2.4, 0.05],
]

var hud: Node = null
var _panel: Panel
var _sliders := {}
var _values := {}
var _note: Label
var _open_vals := {}
var _saved := false


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.02, 0.04, 0.72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	_panel = Panel.new()
	_panel.position = Vector2(180, 40)
	_panel.size = Vector2(920, 640)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.055, 0.085, 0.97)
	sb.set_corner_radius_all(16)
	sb.set_border_width_all(2)
	sb.border_color = Color(0.38, 0.35, 0.48)
	_panel.add_theme_stylebox_override("panel", sb)
	add_child(_panel)
	var title := Label.new()
	title.text = "FEEL SETTINGS"
	title.position = Vector2(28, 18)
	title.add_theme_font_size_override("font_size", 30)
	_panel.add_child(title)
	var y := 74
	for row in ROWS:
		var key: String = row[0]
		var lab := Label.new()
		lab.text = row[1]
		lab.position = Vector2(28, y + 4)
		lab.size = Vector2(250, 30)
		lab.add_theme_font_size_override("font_size", 20)
		_panel.add_child(lab)
		var sl := HSlider.new()
		sl.min_value = row[2]
		sl.max_value = row[3]
		sl.step = row[4]
		sl.value = float(Tune.get(key))
		sl.position = Vector2(290, y)
		sl.size = Vector2(440, 34)
		sl.value_changed.connect(_on_slide.bind(key))
		_panel.add_child(sl)
		var val := Label.new()
		val.text = str(Tune.get(key))
		val.position = Vector2(748, y + 4)
		val.size = Vector2(120, 30)
		val.add_theme_font_size_override("font_size", 20)
		_panel.add_child(val)
		_sliders[key] = sl
		_values[key] = val
		y += 56
	_note = Label.new()
	_note.position = Vector2(28, 580)
	_note.size = Vector2(700, 30)
	_note.add_theme_font_size_override("font_size", 17)
	_note.add_theme_color_override("font_color", Color(0.7, 0.68, 0.8))
	_panel.add_child(_note)
	var save := Button.new()
	save.text = "SAVE"
	save.position = Vector2(600, 572)
	save.size = Vector2(140, 52)
	save.pressed.connect(_on_save)
	_panel.add_child(save)
	var close := Button.new()
	close.text = "CLOSE"
	close.position = Vector2(754, 572)
	close.size = Vector2(140, 52)
	close.pressed.connect(close_panel)
	_panel.add_child(close)


func _on_slide(v: float, key: String) -> void:
	Tune.set(key, v)
	if _values.has(key):
		_values[key].text = "%.2f" % v if v < 10.0 else str(int(v))


func _on_save() -> void:
	var err := Tune.save_overrides()
	if err == OK:
		_saved = true
		_note.text = "Saved to this device. It survives restarts."
	else:
		_note.text = "Could not save (error %d). This match keeps the values." % err


func open() -> void:
	visible = true
	_saved = false
	_open_vals.clear()
	for row in ROWS:
		_open_vals[row[0]] = float(Tune.get(row[0]))
	for row in ROWS:
		var key: String = row[0]
		_sliders[key].value = float(Tune.get(key))
		_values[key].text = str(Tune.get(key))
	var solo := true
	for id in Net.roster:
		if not Net.roster[id]["bot"] and int(id) != Net.local_id:
			solo = false
	if solo and Net.is_host:
		get_tree().paused = true
		_note.text = "Match paused."
	else:
		_note.text = "Others are playing: the match keeps running."


func close_panel() -> void:
	visible = false
	get_tree().paused = false
	# Closing without SAVE must leave the running match exactly as it was.
	if not _saved:
		for k in _open_vals:
			Tune.set(k, _open_vals[k])
	_open_vals.clear()
	closed.emit()
