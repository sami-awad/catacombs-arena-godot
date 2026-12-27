class_name Projectile
extends Node2D
## Bullet, pellet or rocket. The host owns damage; every peer draws the tracer.

var vel := Vector2.ZERO
var damage := 10.0
var splash := 0.0
var splash_r := 0.0
var owner_id := 0
var team := 0
var life := 1.6
var is_rocket := false
var sprite: Sprite2D
var arena: Node


func setup(pos: Vector2, dir: Vector2, speed: float, dmg: float, owner_pid: int, owner_team: int, rocket: bool) -> void:
	position = pos
	vel = dir.normalized() * speed
	damage = dmg
	owner_id = owner_pid
	team = owner_team
	is_rocket = rocket
	rotation = dir.angle()


func _ready() -> void:
	sprite = Sprite2D.new()
	sprite.texture = load("res://assets/sprites/%s.png" % ("rocket" if is_rocket else "bullet"))
	sprite.z_index = 5
	add_child(sprite)


func _physics_process(delta: float) -> void:
	if vel == Vector2.ZERO:
		return
	life -= delta
	if life <= 0.0:
		queue_free()
		return
	var step := vel * delta
	var from := global_position
	var to := from + step
	var space := get_world_2d().direct_space_state
	var q := PhysicsRayQueryParameters2D.create(from, to)
	q.collide_with_areas = false
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		global_position = to
		return
	var col = hit.get("collider")
	if col != null and col.has_method("is_player") and col.id != owner_id:
		if arena != null and arena.is_host:
			col.take_damage(damage, owner_id)
		Fx.impact(get_parent(), hit.position, hit.get("normal", Vector2.UP))
		Fx.sparks(get_parent(), hit.position, 4)
		if is_rocket:
			_boom()
		queue_free()
		return
	if col != null and col.has_method("is_player"):
		return  # own team or self: pass through
	Fx.impact(get_parent(), hit.position, hit.get("normal", Vector2.UP))
	if is_rocket:
		_boom()
	else:
		queue_free()


func _boom() -> void:
	arena.explode(global_position, splash, splash_r, owner_id, team)
	queue_free()
