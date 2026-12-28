extends Node
## Every feel value lives here, nowhere else. Change a number, rebuild, ship.
##
## SHIPPED DEFAULTS (build-8 era, all speeds in px/s, times in seconds)
##   walk_speed 120      run_speed 360        move_curve_exp 0.82   move_deadzone 0.04
##   accel_ground 2600   accel_air 1500       friction 2200
##   gravity 2100        max_fall 1250        jump_velocity -700
##   jet_accel 2650      jet_max_up -520      fuel_max 100
##   fuel_drain 46       fuel_regen 24        fuel_regen_delay 0.45
##   fire_threshold 0.92 aim_deadzone 0.12    aim_sensitivity 1.0
##   aim_knob_radius 84  move_knob_radius 84
##   camera_zoom 1.85    camera_zoom_run 1.72 camera_lookahead 90    camera_shake 1.0
##   max_hp 100          respawn_time 2.6     spawn_protect 1.2
##
## At runtime the same keys can be overridden without a rebuild by putting a
## tuning.cfg in the app's user directory (Android: Android/data/<pkg>/files/),
## section [tuning], key = value. A missing, unreadable or malformed file is
## ignored key by key and the defaults above stay in force. F5 reloads it.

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


const LIMITS := {
	"move_deadzone": [0.0, 0.4], "fire_threshold": [0.5, 1.0], "aim_deadzone": [0.0, 0.5],
	"move_curve_exp": [0.3, 2.0], "aim_sensitivity": [0.2, 3.0], "camera_zoom": [0.6, 3.0],
	"camera_zoom_run": [0.6, 3.0], "camera_shake": [0.0, 3.0], "camera_lookahead": [0.0, 400.0],
	"fuel_regen_delay": [0.0, 5.0], "gravity": [100.0, 6000.0], "max_fall": [100.0, 4000.0],
	"jump_velocity": [-2000.0, -100.0], "jet_max_up": [-2000.0, 0.0],
	"walk_speed": [0.0, 600.0], "run_speed": [10.0, 1200.0],
	"move_knob_radius": [30.0, 200.0], "aim_knob_radius": [30.0, 200.0],
	"max_hp": [10.0, 1000.0], "respawn_time": [0.2, 20.0], "spawn_protect": [0.0, 10.0],
}


func _sanitise(key: String, raw) -> float:
	## Anything that is not a finite number, or is outside sane bounds, is
	## rejected so a hand-edited file on a phone can never break the game.
	if typeof(raw) != TYPE_FLOAT and typeof(raw) != TYPE_INT:
		push_warning("tuning: %s is not a number, keeping default" % key)
		return float(get(key))
	var v := float(raw)
	if is_nan(v) or is_inf(v):
		push_warning("tuning: %s is not finite, keeping default" % key)
		return float(get(key))
	if LIMITS.has(key):
		var lo: float = LIMITS[key][0]
		var hi: float = LIMITS[key][1]
		v = clampf(v, lo, hi)
	return v


func load_overrides() -> void:
	var cf := ConfigFile.new()
	if not FileAccess.file_exists(PATH):
		return
	if cf.load(PATH) != OK:
		push_warning("tuning: %s could not be parsed, keeping defaults" % PATH)
		return
	if not cf.has_section("tuning"):
		push_warning("tuning: no [tuning] section, keeping defaults")
		return
	for k in _keys:
		if cf.has_section_key("tuning", k):
			set(k, _sanitise(k, cf.get_value("tuning", k)))


func save_overrides() -> Error:
	var cf := ConfigFile.new()
	for k in _keys:
		cf.set_value("tuning", k, get(k))
	return cf.save(PATH)


func dump() -> String:
	var lines := []
	for k in _keys:
		lines.append("%s = %s" % [k, str(get(k))])
	return "\n".join(lines)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_F5:
		load_overrides()
		print("tuning reloaded:\n" + dump())
