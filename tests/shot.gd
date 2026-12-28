extends Node
## Boots the game under a real renderer and saves screenshots for inspection.

var main: Node


func _ready() -> void:
	main = get_parent()
	await get_tree().create_timer(1.5).timeout
	await _shot("menu")
	var menu = main.menu
	menu._name_edit.text = "Sami"
	menu._on_host()
	await get_tree().create_timer(0.8).timeout
	await _shot("lobby")
	menu._bots.selected = 3
	menu._on_start()
	await get_tree().create_timer(2.5).timeout
	await _shot("arena")
	var hud = main.hud
	if hud != null:
		hud.set_stick("aim", Vector2(0.97, -0.12))
		hud.set_stick("move", Vector2(0.85, 0.0))
	await get_tree().create_timer(0.7).timeout
	_dump_near(main.arena)
	await _shot("firing")
	if main.arena != null and main.arena.local != null:
		main.arena.local.mag["pistol"] = 1
		await get_tree().create_timer(0.42).timeout
		await _shot("reloading")
	if main.hud != null:
		main.hud._open_settings()
		await get_tree().create_timer(0.5).timeout
		await _shot("settings")
		main.hud._settings.close_panel()
	if main.arena != null and main.arena.local != null:
		main.arena.local.weapon_sprite.visible = false
		await get_tree().create_timer(0.2).timeout
		await _shot("noweapon")
		main.arena.local.weapon_sprite.visible = true
	get_tree().quit()


func _dump_near(arena) -> void:
	var lp = arena.local
	if lp == null:
		return
	for root in [arena._fx_root, arena._proj_root, lp]:
		for c in root.get_children():
			var gp: Vector2 = c.global_position if c is Node2D else Vector2.ZERO
			if gp.distance_to(lp.global_position) < 120.0:
				print("NEAR %s type=%s pos=%s visible=%s" % [c.name, c.get_class(), str(gp), str(c.visible) if "visible" in c else "?"])


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png("/tmp/shot_%s.png" % name)
	print("SHOT %s %dx%d" % [name, img.get_width(), img.get_height()])
	if main != null and main.hud != null and main.hud._reload_fill != null:
		print("  reloadfill visible=%s size=%s reloading=%.2f mag=%s" % [
			str(main.hud._reload_fill.visible), str(main.hud._reload_fill.size),
			main.arena.local.reloading if main.arena != null and main.arena.local != null else -1.0,
			str(main.arena.local.mag) if main.arena != null and main.arena.local != null else "?"])
