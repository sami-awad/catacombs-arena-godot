class_name ArenaCamera
extends Camera2D
## Follows the local player, looks ahead toward the aim, and shakes on hits.

var target: Node2D
var look := Vector2.ZERO
var shake := 0.0
var bounds := Rect2(0, 0, 3584, 1920)
var zoom_target := 1.0


func _ready() -> void:
	position_smoothing_enabled = false
	zoom = Vector2(Tune.camera_zoom, Tune.camera_zoom)
	process_priority = 10


func add_shake(amount: float) -> void:
	shake = minf(shake + amount * Tune.camera_shake, 1.0)


func _process(delta: float) -> void:
	if target == null or not is_instance_valid(target):
		return
	var want_look := Vector2(cos(target.aim), sin(target.aim)) * Tune.camera_lookahead
	if not target.alive:
		want_look = Vector2.ZERO
	look = look.lerp(want_look, 1.0 - exp(-6.0 * delta))
	var goal: Vector2 = target.global_position + Vector2(0, -40) + look
	var half := get_viewport_rect().size * 0.5 / zoom
	goal.x = clampf(goal.x, bounds.position.x + half.x, bounds.end.x - half.x)
	goal.y = clampf(goal.y, bounds.position.y + half.y, bounds.end.y - half.y)
	position = position.lerp(goal, 1.0 - exp(-10.0 * delta))
	if shake > 0.001:
		offset = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * shake * 14.0
		shake = maxf(0.0, shake - delta * 2.6)
	else:
		offset = Vector2.ZERO
	var speed: float = absf(target.velocity.x) / Tune.run_speed if target.alive else 0.0
	zoom_target = lerpf(Tune.camera_zoom, Tune.camera_zoom_run, clampf(speed, 0.0, 1.0))
	zoom = zoom.lerp(Vector2(zoom_target, zoom_target), 1.0 - exp(-3.0 * delta))
