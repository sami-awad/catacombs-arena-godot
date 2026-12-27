class_name Fx
## One-shot visual effects. Everything is a real sprite or particle system,
## added to the world and freed when it finishes.

const SPR := "res://assets/sprites/"


static func _tex(name: String) -> Texture2D:
	return load(SPR + name + ".png")


static func flash(parent: Node, pos: Vector2, rot: float, idx: int) -> void:
	if idx < 0:
		return
	var s := Sprite2D.new()
	s.texture = _tex("flash_%d" % clampi(idx, 0, 2))
	s.position = pos
	s.rotation = rot
	s.modulate = Color(1, 1, 1, 0.95)
	s.z_index = 6
	parent.add_child(s)
	var t := parent.get_tree().create_timer(0.055)
	t.timeout.connect(func(): if is_instance_valid(s): s.queue_free())


static func sparks(parent: Node, pos: Vector2, amount := 10, spread := 1.0) -> void:
	var p := CPUParticles2D.new()
	p.texture = _tex("spark_1")
	p.position = pos
	p.emitting = true
	p.one_shot = true
	p.amount = amount
	p.lifetime = 0.34
	p.explosiveness = 0.95
	p.direction = Vector2(0, -1)
	p.spread = 60.0 * spread
	p.initial_velocity_min = 60.0
	p.initial_velocity_max = 300.0
	p.gravity = Vector2(0, 900)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.4
	p.z_index = 5
	parent.add_child(p)
	var t := parent.get_tree().create_timer(1.0)
	t.timeout.connect(func(): if is_instance_valid(p): p.queue_free())


static func impact(parent: Node, pos: Vector2, normal := Vector2.UP) -> void:
	var dust := CPUParticles2D.new()
	dust.texture = _tex("dust")
	dust.position = pos
	dust.emitting = true
	dust.one_shot = true
	dust.amount = 5
	dust.lifetime = 0.5
	dust.explosiveness = 0.9
	dust.direction = normal
	dust.spread = 70.0
	dust.initial_velocity_min = 30.0
	dust.initial_velocity_max = 110.0
	dust.gravity = Vector2(0, -30)
	dust.scale_amount_min = 0.6
	dust.scale_amount_max = 1.6
	dust.color = Color(0.78, 0.74, 0.7, 0.5)
	dust.z_index = 3
	parent.add_child(dust)
	var chips := CPUParticles2D.new()
	chips.texture = _tex("chip")
	chips.position = pos
	chips.emitting = true
	chips.one_shot = true
	chips.amount = 7
	chips.lifetime = 0.6
	chips.explosiveness = 1.0
	chips.direction = normal
	chips.spread = 55.0
	chips.initial_velocity_min = 90.0
	chips.initial_velocity_max = 260.0
	chips.gravity = Vector2(0, 1100)
	chips.angular_velocity_min = -360.0
	chips.angular_velocity_max = 360.0
	chips.scale_amount_min = 0.6
	chips.scale_amount_max = 1.2
	chips.z_index = 4
	parent.add_child(chips)
	parent.get_tree().create_timer(1.0).timeout.connect(func():
		if is_instance_valid(dust): dust.queue_free()
		if is_instance_valid(chips): chips.queue_free())


static func shell(parent: Node, pos: Vector2, dir: Vector2) -> void:
	var p := CPUParticles2D.new()
	p.texture = _tex("shell")
	p.position = pos
	p.emitting = true
	p.one_shot = true
	p.amount = 1
	p.lifetime = 0.75
	p.direction = Vector2(-dir.x, -0.9).normalized()
	p.spread = 18.0
	p.initial_velocity_min = 140.0
	p.initial_velocity_max = 240.0
	p.gravity = Vector2(0, 1500)
	p.angular_velocity_min = -720.0
	p.angular_velocity_max = 720.0
	p.scale_amount_min = 1.0
	p.scale_amount_max = 1.0
	p.z_index = 4
	parent.add_child(p)
	parent.get_tree().create_timer(1.1).timeout.connect(func():
		if is_instance_valid(p): p.queue_free())


static func explosion(parent: Node, pos: Vector2) -> void:
	var s := AnimatedSprite2D.new()
	var sf := SpriteFrames.new()
	sf.add_animation("boom")
	sf.set_animation_speed("boom", 16.0)
	sf.set_animation_loop("boom", false)
	for i in 8:
		sf.add_frame("boom", _tex("explosion_%d" % i))
	s.sprite_frames = sf
	s.position = pos
	s.scale = Vector2(1.4, 1.4)
	s.z_index = 7
	parent.add_child(s)
	s.play("boom")
	var light := PointLight2D.new()
	light.texture = _tex("light_soft")
	light.texture_scale = 2.2
	light.energy = 1.6
	light.color = Color(1.0, 0.72, 0.4)
	light.position = pos
	parent.add_child(light)
	sparks(parent, pos, 22, 1.6)
	var ring := Sprite2D.new()
	ring.texture = _tex("ring")
	ring.position = pos
	ring.scale = Vector2(0.3, 0.3)
	ring.modulate = Color(1, 1, 1, 0.95)
	ring.z_index = 8
	parent.add_child(ring)
	var tw := ring.create_tween()
	tw.set_parallel(true)
	tw.tween_property(ring, "scale", Vector2(2.6, 2.6), 0.42)
	tw.tween_property(ring, "modulate:a", 0.0, 0.42)
	var tree := parent.get_tree()
	tree.create_timer(0.55).timeout.connect(func():
		if is_instance_valid(s): s.queue_free()
		if is_instance_valid(light): light.queue_free())


static func jet_flame() -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.texture = _tex("spark_1")
	p.emitting = false
	p.amount = 26
	p.lifetime = 0.30
	p.direction = Vector2(0, 1)
	p.spread = 12.0
	p.initial_velocity_min = 120.0
	p.initial_velocity_max = 300.0
	p.gravity = Vector2(0, 260)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.5
	p.color = Color(1.0, 0.78, 0.42, 0.9)
	p.z_index = -1
	return p


static func muzzle_smoke(parent: Node, pos: Vector2, rot: float) -> void:
	var p := CPUParticles2D.new()
	p.texture = _tex("spark_2")
	p.position = pos
	p.emitting = true
	p.one_shot = true
	p.amount = 5
	p.lifetime = 0.4
	p.direction = Vector2(cos(rot), sin(rot))
	p.spread = 20.0
	p.initial_velocity_min = 40.0
	p.initial_velocity_max = 120.0
	p.gravity = Vector2(0, -40)
	p.scale_amount_min = 1.0
	p.scale_amount_max = 2.0
	p.color = Color(0.8, 0.8, 0.85, 0.25)
	p.z_index = 3
	parent.add_child(p)
	parent.get_tree().create_timer(0.8).timeout.connect(func():
		if is_instance_valid(p): p.queue_free())
