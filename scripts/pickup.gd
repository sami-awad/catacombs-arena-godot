class_name Pickup
extends Area2D
## A weapon crate. The host decides who gets it; the crate respawns on a timer.

var weapon_id := "pistol"
var arena: Node
var _t := 0.0
var icon: Sprite2D
var base: Sprite2D


func _ready() -> void:
	collision_layer = 8
	collision_mask = 2
	icon = Sprite2D.new()
	icon.texture = load("res://assets/sprites/pickup_%s.png" % weapon_id)
	icon.z_index = 2
	add_child(icon)
	var cs := CollisionShape2D.new()
	var sh := CircleShape2D.new()
	sh.radius = 34.0
	cs.shape = sh
	add_child(cs)
	body_entered.connect(_on_body)


func _process(delta: float) -> void:
	_t += delta
	icon.position.y = sin(_t * 2.4) * 6.0 - 6.0


func _on_body(body: Node) -> void:
	if arena == null or not arena.is_host:
		return
	if body.has_method("is_player") and body.alive:
		if arena.offer_weapon(body, weapon_id):
			queue_free()
