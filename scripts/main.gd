extends Node2D
## Root: swaps between the menu and a match, and cleans the network up.

var menu: Menu
var arena: Arena
var hud: GameHud


func _ready() -> void:
	randomize()
	if "--shot" in OS.get_cmdline_user_args():
		_show_menu()
		add_child(load("res://tests/shot.gd").new())
		return
	if "--nethost" in OS.get_cmdline_user_args():
		add_child(load("res://tests/net_host.gd").new())
		return
	if "--netquick" in OS.get_cmdline_user_args():
		add_child(load("res://tests/net_quick.gd").new())
		return
	if "--netjoin" in OS.get_cmdline_user_args():
		add_child(load("res://tests/net_client.gd").new())
		return
	if "--test" in OS.get_cmdline_user_args():
		add_child(load("res://tests/headless_test.gd").new())
		return
	_show_menu()


func _show_menu() -> void:
	if arena != null:
		arena.queue_free()
		arena = null
	if hud != null:
		hud.queue_free()
		hud = null
	if menu == null:
		menu = Menu.new()
		add_child(menu)
		menu.begin_match.connect(_start_match)
	menu.visible = true


func _start_match() -> void:
	menu.visible = false
	arena = Arena.new()
	add_child(arena)
	hud = GameHud.new()
	add_child(hud)
	hud.arena = arena
	arena.hud = hud
	hud.leave_pressed.connect(_leave)


func _leave() -> void:
	Net.reset()
	_show_menu()
