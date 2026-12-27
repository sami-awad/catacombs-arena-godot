class_name BotBrain
extends RefCounted
## Host-side bot: picks a target, strafes, jets over gaps, aims with error.

var reaction := 0.0
var target_id := 0
var strafe := 1.0
var strafe_t := 0.0
var aim_err := 0.0
var fire_hold := 0.0


func think(p: Player, arena: Node, delta: float) -> Dictionary:
	strafe_t -= delta
	reaction -= delta
	if strafe_t <= 0.0:
		strafe_t = randf_range(0.5, 1.4)
		strafe = -strafe if randf() < 0.7 else strafe
	var enemy = arena.nearest_enemy(p)
	var out := {"mx": 0.0, "ax": cos(p.aim), "ay": sin(p.aim), "fire": false,
		"jump": false, "jet": false, "swap": false}
	if enemy == null:
		out["mx"] = strafe * 0.4
		return out
	var to: Vector2 = enemy.global_position - p.global_position
	var dist := to.length()
	var dir := to.normalized()
	if reaction <= 0.0:
		aim_err = lerpf(aim_err, randf_range(-0.16, 0.16), 0.5)
		reaction = randf_range(0.12, 0.3)
	out["ax"] = dir.x + aim_err * 0.4
	out["ay"] = dir.y + aim_err * 0.4
	# keep a mid range, strafe sideways
	var want := 1.0
	if dist < 260.0:
		want = -0.8
	elif dist < 520.0:
		want = 0.0
	out["mx"] = clampf(dir.x * want + strafe * 0.5, -1.0, 1.0)
	if dist > 700.0 and p.fuel > 30.0:
		out["jet"] = true
	if enemy.global_position.y < p.global_position.y - 120.0 and p.fuel > 20.0:
		out["jet"] = true
	if p.is_on_floor() and randf() < 0.01:
		out["jump"] = true
	var aim_dot := Vector2(cos(p.aim), sin(p.aim)).dot(dir)
	if aim_dot > 0.93 and dist < 900.0:
		fire_hold = 0.35
	fire_hold -= delta
	out["fire"] = fire_hold > 0.0
	if p.weapons[1] != "" and randf() < 0.004:
		out["swap"] = true
	return out
