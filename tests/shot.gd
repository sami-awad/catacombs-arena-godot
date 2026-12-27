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
	await _shot("firing")
	get_tree().quit()


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png("/tmp/shot_%s.png" % name)
	print("SHOT %s %dx%d" % [name, img.get_width(), img.get_height()])
