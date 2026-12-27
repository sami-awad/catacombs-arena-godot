class_name Menu
extends Control
## Front end: name, host or join, host-only match settings, lobby roster.

signal begin_match

var _name_edit: LineEdit
var _status: Label
var _hosts_box: VBoxContainer
var _lobby: VBoxContainer
var _settings: VBoxContainer
var _roster: Label
var _start_btn: Button
var _ready_btn: Button
var _toggles := {}
var _bots: OptionButton
var _score: OptionButton
var _time: OptionButton
var _mode: OptionButton
var _ff: CheckBox
var _main_box: VBoxContainer
var _join_box: VBoxContainer


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color(0.055, 0.05, 0.075)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var title := Label.new()
	title.text = "CATACOMBS ARENA"
	title.position = Vector2(60, 40)
	title.add_theme_font_size_override("font_size", 54)
	title.add_theme_color_override("font_color", Color(0.95, 0.93, 0.85))
	add_child(title)
	var sub := Label.new()
	sub.text = "local Wi-Fi only  -  no internet, no accounts"
	sub.position = Vector2(64, 104)
	sub.add_theme_font_size_override("font_size", 20)
	sub.add_theme_color_override("font_color", Color(0.62, 0.6, 0.7))
	add_child(sub)

	_status = Label.new()
	_status.position = Vector2(64, 660)
	_status.add_theme_font_size_override("font_size", 20)
	add_child(_status)

	_main_box = _vbox(Vector2(64, 170))
	_name_edit = LineEdit.new()
	_name_edit.text = _default_name()
	_name_edit.custom_minimum_size = Vector2(320, 52)
	_name_edit.add_theme_font_size_override("font_size", 22)
	_main_box.add_child(_label("Your name"))
	_main_box.add_child(_name_edit)
	var host_btn := _button("HOST A MATCH")
	host_btn.pressed.connect(_on_host)
	_main_box.add_child(host_btn)
	var join_btn := _button("JOIN A MATCH")
	join_btn.pressed.connect(_on_join)
	_main_box.add_child(join_btn)
	var quit_btn := _button("QUIT")
	quit_btn.pressed.connect(func(): get_tree().quit())
	_main_box.add_child(quit_btn)

	_join_box = _vbox(Vector2(560, 170))
	_join_box.visible = false
	_join_box.add_child(_label("Matches found on this Wi-Fi"))
	_hosts_box = VBoxContainer.new()
	_hosts_box.custom_minimum_size = Vector2(460, 260)
	_join_box.add_child(_hosts_box)
	var ip_row := HBoxContainer.new()
	var ip_edit := LineEdit.new()
	ip_edit.placeholder_text = "or type host IP, e.g. 192.168.1.7"
	ip_edit.custom_minimum_size = Vector2(320, 48)
	ip_row.add_child(ip_edit)
	var go := _button("Connect")
	go.pressed.connect(func(): _connect_to(ip_edit.text.strip_edges()))
	ip_row.add_child(go)
	_join_box.add_child(ip_row)
	var back := _button("Back")
	back.pressed.connect(func():
		_join_box.visible = false
		_main_box.visible = true
		Net.stop_discovery())
	_join_box.add_child(back)

	_settings = _vbox(Vector2(560, 170))
	_settings.visible = false
	_settings.add_child(_label("Weapons in play"))
	for wid in Cfg.WEAPON_ORDER:
		var cb := CheckBox.new()
		cb.text = Cfg.weapon(wid)["title"]
		cb.button_pressed = true
		cb.add_theme_font_size_override("font_size", 20)
		cb.toggled.connect(_on_toggle.bind(wid))
		_settings.add_child(cb)
		_toggles[wid] = cb
	_bots = _option("Bots", ["0", "1", "2", "3", "4", "5", "6", "8", "10"], 3)
	_score = _option("Score limit", ["5", "10", "15", "20", "30", "50"], 3)
	_time = _option("Match time", ["2 min", "3 min", "4 min", "5 min", "8 min"], 2)
	_mode = _option("Mode", ["Free for all", "Two teams"], 0)
	_ff = CheckBox.new()
	_ff.text = "Friendly fire"
	_ff.add_theme_font_size_override("font_size", 20)
	_settings.add_child(_ff)
	var start := _button("START MATCH")
	start.pressed.connect(_on_start)
	_settings.add_child(start)

	_lobby = _vbox(Vector2(64, 170))
	_lobby.visible = false
	_lobby.add_child(_label("Lobby"))
	_roster = Label.new()
	_roster.add_theme_font_size_override("font_size", 22)
	_roster.custom_minimum_size = Vector2(460, 240)
	_lobby.add_child(_roster)
	_start_btn = _button("START MATCH")
	_start_btn.pressed.connect(_on_start)
	_lobby.add_child(_start_btn)
	_ready_btn = _button("I'M READY")
	_ready_btn.pressed.connect(func():
		Net.set_ready(true)
		_status.text = "Ready.")
	_lobby.add_child(_ready_btn)
	var leave := _button("Leave")
	leave.pressed.connect(func():
		Net.reset()
		_show_main())
	_lobby.add_child(leave)

	Net.hosts_changed.connect(_refresh_hosts)
	Net.roster_changed.connect(_refresh_roster)
	Net.match_started.connect(_on_match_started)
	Net.disconnected.connect(func(reason: String):
		_status.text = reason
		_show_main())


func _default_name() -> String:
	var os_name := OS.get_environment("USER")
	if os_name == "":
		os_name = "Player"
	return os_name.substr(0, 12)


func _vbox(pos: Vector2) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.position = pos
	v.add_theme_constant_override("separation", 10)
	add_child(v)
	return v


func _label(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 22)
	l.add_theme_color_override("font_color", Color(0.8, 0.78, 0.9))
	return l


func _button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(320, 56)
	b.add_theme_font_size_override("font_size", 24)
	b.pressed.connect(func(): Sfx.play("click"))
	return b


func _option(title: String, values: Array, default_idx: int) -> OptionButton:
	var l := _label(title)
	_settings.add_child(l)
	var o := OptionButton.new()
	for v in values:
		o.add_item(v)
	o.selected = default_idx
	o.custom_minimum_size = Vector2(240, 46)
	o.add_theme_font_size_override("font_size", 20)
	_settings.add_child(o)
	return o


func _show_main() -> void:
	_main_box.visible = true
	_settings.visible = false
	_lobby.visible = false
	_join_box.visible = false
	_status.text = ""
	Net.reset()


func _on_host() -> void:
	var err := Net.host_game(_name_edit.text.strip_edges())
	if err != "":
		_status.text = err
		return
	_main_box.visible = false
	_settings.visible = true
	_lobby.visible = true
	_start_btn.visible = true
	_ready_btn.visible = false
	var ips := ", ".join(Net.local_ips())
	_status.text = "Hosting on port %d   (%s). Others: Join a match." % [Net.PORT, ips]
	_refresh_roster()


func _on_join() -> void:
	_main_box.visible = false
	_join_box.visible = true
	Net.start_discovery()
	_status.text = "Searching this Wi-Fi for matches..."


func _connect_to(ip: String) -> void:
	if ip == "":
		_status.text = "Type the host IP first."
		return
	var err := Net.join_game(ip, _name_edit.text.strip_edges())
	if err != "":
		_status.text = err
		return
	_status.text = "Connecting to %s ..." % ip
	_main_box.visible = false
	_join_box.visible = false
	_lobby.visible = true
	_start_btn.visible = false
	_ready_btn.visible = true
	Net.stop_discovery()


func _refresh_hosts() -> void:
	for c in _hosts_box.get_children():
		c.queue_free()
	for h in Net.hosts:
		var b := _button("%s  (%d/%d)  %s" % [h["name"], h["players"], h["max"], h["ip"]])
		b.custom_minimum_size = Vector2(460, 52)
		b.pressed.connect(_connect_to.bind(h["ip"]))
		_hosts_box.add_child(b)
	if Net.hosts.is_empty():
		var l := _label("none yet - ask the host to press HOST A MATCH")
		_hosts_box.add_child(l)


func _refresh_roster() -> void:
	if _roster == null:
		return
	var lines := []
	for id in Net.roster:
		var r: Dictionary = Net.roster[id]
		var team := ""
		if Cfg.mode == 1:
			team = "  [%s]" % ("Blue" if int(r["team"]) == 0 else "Red")
		lines.append("%s%s%s" % [r["name"], "  (bot)" if r["bot"] else "", team])
	_roster.text = "\n".join(lines)


func _on_toggle(state: bool, wid: String) -> void:
	Cfg.enabled[wid] = state


func _on_start() -> void:
	Cfg.bots = int(_bots.get_item_text(_bots.selected))
	Cfg.score_limit = int(_score.get_item_text(_score.selected))
	Cfg.time_limit = float(_time.selected) * 60.0
	Cfg.mode = _mode.selected
	Cfg.friendly_fire = _ff.button_pressed
	if Net.is_host:
		var have := 0
		for id in Net.roster:
			if not Net.roster[id]["bot"]:
				have += 1
		if Cfg.bots > 0:
			Net.add_bots(Cfg.bots)
		Net.host_start()
	else:
		_status.text = "Waiting for the host to start..."


func _on_match_started(_settings: Dictionary) -> void:
	begin_match.emit()
