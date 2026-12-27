extends Node
## Every feel value lives here, nowhere else. Change a number, rebuild, ship.
## At runtime the same keys can be overridden without a rebuild by putting a
## tuning.cfg in the app's user directory (Android: Android/data/<pkg>/files/),
## section [tuning], key = value. Press F5 in a debug build to reload it.

const PATH := "user://tuning.cfg"

# ---- movement ----
var walk_speed := 120.0        # px/s at a short drag
var run_speed := 360.0         # px/s at full extension
var move_curve_exp := 0.82     # <1 = quicker to reach run speed
var move_deadzone := 0.04      # fraction of the stick before anything happens
var accel_ground := 2600.0
var accel_air := 1500.0
var friction := 2200.0

# ---- jumping and jetpack ----
var gravity := 2100.0
var max_fall := 1250.0
var jump_velocity := -700.0
var jet_accel := 2650.0
var jet_max_up := -520.0
var fuel_max := 100.0
var fuel_drain := 46.0
var fuel_regen := 24.0
var fuel_regen_delay := 0.45

# ---- aiming and firing ----
var fire_threshold := 0.92     # right stick extension that pulls the trigger
var aim_deadzone := 0.12
var aim_sensitivity := 1.0     # >1 = smaller thumb travel for the same aim
var aim_knob_radius := 84.0
var move_knob_radius := 84.0

# ---- camera ----
var camera_zoom := 1.85
var camera_zoom_run := 1.72
var camera_lookahead := 90.0
var camera_shake := 1.0

# ---- match feel ----
var max_hp := 100.0
var respawn_time := 2.6
var spawn_protect := 1.2

var _keys := []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_keys = _defaults().keys()
	load_overrides()


func _defaults() -> Dictionary:
	return {
		"walk_speed": walk_speed, "run_speed": run_speed, "move_curve_exp": move_curve_exp,
		"move_deadzone": move_deadzone, "accel_ground": accel_ground, "accel_air": accel_air,
		"friction": friction, "gravity": gravity, "max_fall": max_fall,
		"jump_velocity": jump_velocity, "jet_accel": jet_accel, "jet_max_up": jet_max_up,
		"fuel_max": fuel_max, "fuel_drain": fuel_drain, "fuel_regen": fuel_regen,
		"fuel_regen_delay": fuel_regen_delay, "fire_threshold": fire_threshold,
		"aim_deadzone": aim_deadzone, "aim_sensitivity": aim_sensitivity,
		"aim_knob_radius": aim_knob_radius, "move_knob_radius": move_knob_radius,
		"camera_zoom": camera_zoom, "camera_zoom_run": camera_zoom_run,
		"camera_lookahead": camera_lookahead, "camera_shake": camera_shake,
		"max_hp": max_hp, "respawn_time": respawn_time, "spawn_protect": spawn_protect,
	}


func load_overrides() -> void:
	var cf := ConfigFile.new()
	if cf.load(PATH) != OK:
		return
	for k in _keys:
		if cf.has_section_key("tuning", k):
			set(k, float(cf.get_value("tuning", k)))


func save_overrides() -> void:
	var cf := ConfigFile.new()
	for k in _keys:
		cf.set_value("tuning", k, get(k))
	cf.save(PATH)


func dump() -> String:
	var lines := []
	for k in _keys:
		lines.append("%s = %s" % [k, str(get(k))])
	return "\n".join(lines)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_F5:
		load_overrides()
		print("tuning reloaded:\n" + dump())
