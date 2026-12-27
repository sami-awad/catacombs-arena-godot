class_name GameHud
extends CanvasLayer
## Dual-stick touch controls plus the in-match HUD. Both sticks are analogue:
## the left stick scales walk to run, the right stick aims and fires at full
## extension (Cfg.FIRE_THRESHOLD).

signal leave_pressed

const DESIGN := Vector2(1280, 720)

var arena: Arena = null
var move_center := Vector2(210, 520)
var move_vec := Vector2.ZERO
var aim_center := Vector2(1070, 520)
var aim_vec := Vector2.ZERO
var knob_radius := 84.0
var base_radius := 120.0

var _move_touch := -1
var _aim_touch := -1
var _btn_touch := {}
var _jet := false
var _jump := false
var _swap_edge := false
var _aim_active := false
var _move_active := false

var _root: Control
var _move_base: Sprite2D
var _move_knob: Sprite2D
var _aim_base: Sprite2D
var _aim_knob: Sprite2D
var _btn_jet: Sprite2D
var _btn_jump: Sprite2D
var _btn_swap: Sprite2D
var _hp_bar: ColorRect
var _fuel_bar: ColorRect
var _hp_bg: ColorRect
var _fuel_bg: ColorRect
var _hp_label: Label
var _timer: Label
var _score: Label
var _feed: Label
var _weapon: Label
var _ammo: Label
var _drop_panel: Control
var _drop_btns: Array = []
var _drop_wid := ""
var _end_panel: Control
var _end_title: Label
var _end_list: Label
var _rematch_btn: Button
var _toast: Label
var _drop_local: Array = []
var _rtt: Label


func _ready() -> void:
	layer = 5
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	_move_base = _mk_sprite("res://assets/ui/stick_base.png", 240.0)
	_move_knob = _mk_sprite("res://assets/ui/stick_knob.png", 96.0)
	_aim_base = _mk_sprite("res://assets/ui/stick_base.png", 240.0)
	_aim_knob = _mk_sprite("res://assets/ui/stick_knob.png", 96.0)
	_btn_jet = _mk_sprite("res://assets/ui/btn_jet.png", 124.0)
	_btn_jump = _mk_sprite("res://assets/ui/btn_jump.png", 124.0)
	_btn_swap = _mk_sprite("res://assets/ui/btn_swap.png", 96.0)

	_hp_bg = _mk_rect(Vector2(36, 34), Vector2(300, 26), Color(0.06, 0.05, 0.09, 0.75))
	_hp_bar = _mk_rect(Vector2(39, 37), Vector2(294, 20), Color(0.85, 0.25, 0.28))
	_fuel_bg = _mk_rect(Vector2(36, 68), Vector2(300, 18), Color(0.06, 0.05, 0.09, 0.75))
	_fuel_bar = _mk_rect(Vector2(39, 71), Vector2(294, 12), Color(0.95, 0.72, 0.28))
	_hp_label = _mk_label(Vector2(44, 33), 20)
	_timer = _mk_label(Vector2(600, 22), 34)
	_timer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_timer.size = Vector2(120, 40)
	_score = _mk_label(Vector2(500, 62), 20)
	_score.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_score.size = Vector2(320, 30)
	_feed = _mk_label(Vector2(940, 30), 17)
	_feed.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_feed.size = Vector2(310, 120)
	_weapon = _mk_label(Vector2(36, 640), 24)
	_ammo = _mk_label(Vector2(36, 668), 20)
	_rtt = _mk_label(Vector2(1130, 690), 14)
	_toast = _mk_label(Vector2(430, 150), 26)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.size = Vector2(420, 40)

	_build_drop_panel()
	_build_end_panel()
	Net.drop_prompt_local.connect(show_drop_prompt)
	Net.choice_made.connect(_on_choice)
	Net.disconnected.connect(_on_disconnected)


func _mk_sprite(path: String, px: float) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = load(path)
	var tex := s.texture.get_size()
	var k := px / maxf(tex.x, tex.y)
	s.scale = Vector2(k, k)
	s.z_index = 2
	_root.add_child(s)
	return s


func _mk_rect(pos: Vector2, size: Vector2, col: Color) -> ColorRect:
	var r := ColorRect.new()
	r.position = pos
	r.size = size
	r.color = col
	_root.add_child(r)
	return r


func _mk_label(pos: Vector2, px: int) -> Label:
	var l := Label.new()
	l.position = pos
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", Color(0.96, 0.97, 1.0))
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("shadow_offset_x", 2)
	l.add_theme_constant_override("shadow_offset_y", 2)
	_root.add_child(l)
	return l


func _build_drop_panel() -> void:
	_drop_panel = Control.new()
	_drop_panel.visible = false
	_root.add_child(_drop_panel)
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.04, 0.07, 0.88)
	bg.position = Vector2(390, 250)
	bg.size = Vector2(500, 200)
	_drop_panel.add_child(bg)
	var t := Label.new()
	t.text = "Third weapon: drop one"
	t.position = Vector2(410, 264)
	t.add_theme_font_size_override("font_size", 24)
	_drop_panel.add_child(t)
	for i in 2:
		var b := Button.new()
		b.position = Vector2(410 + i * 240, 320)
		b.size = Vector2(220, 100)
		b.add_theme_font_size_override("font_size", 20)
		b.pressed.connect(_on_drop_btn.bind(i))
		_drop_panel.add_child(b)
		_drop_btns.append(b)


func _build_end_panel() -> void:
	_end_panel = Control.new()
	_end_panel.visible = false
	_root.add_child(_end_panel)
	var bg := ColorRect.new()
	bg.color = Color(0.04, 0.03, 0.06, 0.9)
	bg.position = Vector2(340, 130)
	bg.size = Vector2(600, 460)
	_end_panel.add_child(bg)
	_end_title = Label.new()
	_end_title.position = Vector2(360, 150)
	_end_title.add_theme_font_size_override("font_size", 40)
	_end_panel.add_child(_end_title)
	_end_list = Label.new()
	_end_list.position = Vector2(360, 210)
	_end_list.size = Vector2(560, 260)
	_end_list.add_theme_font_size_override("font_size", 22)
	_end_panel.add_child(_end_list)
	_rematch_btn = Button.new()
	_rematch_btn.text = "REMATCH"
	_rematch_btn.position = Vector2(360, 480)
	_rematch_btn.size = Vector2(240, 80)
	_rematch_btn.add_theme_font_size_override("font_size", 26)
	_rematch_btn.pressed.connect(_on_rematch)
	_end_panel.add_child(_rematch_btn)


func _process(_delta: float) -> void:
	if arena == null:
		return
	var p := arena.local
	if p == null:
		return
	# sticks
	var mb := move_center
	var ab := aim_center
	_move_base.position = mb
	_aim_base.position = ab
	_move_knob.position = mb + move_vec * knob_radius
	_aim_knob.position = ab + aim_vec * knob_radius
	_move_base.modulate.a = 0.85 if _move_active else 0.45
	_aim_base.modulate.a = 0.85 if _aim_active else 0.45
	_aim_knob.modulate = Color(1, 0.55, 0.55) if aim_vec.length() >= Cfg.FIRE_THRESHOLD else Color(1, 1, 1)
	_btn_jet.position = Vector2(1160, 300)
	_btn_jump.position = Vector2(1010, 190)
	_btn_swap.position = Vector2(1160, 140)
	_btn_jet.modulate.a = 0.95 if _jet else 0.5
	_btn_jump.modulate.a = 0.95 if _jump else 0.5
	# bars
	_hp_bar.size.x = 294.0 * clampf(p.hp / Cfg.MAX_HP, 0.0, 1.0)
	_fuel_bar.size.x = 294.0 * clampf(p.fuel / Cfg.FUEL_MAX, 0.0, 1.0)
	_hp_label.text = "%d HP" % int(maxf(p.hp, 0.0))
	_timer.text = "%d:%02d" % [int(arena.time_left) / 60, int(arena.time_left) % 60]
	if Cfg.mode == 1:
		_score.text = "BLUE %d   -   %d RED" % [arena.team_score[0], arena.team_score[1]]
	else:
		var best := 0
		for id in arena.players:
			best = maxi(best, arena.players[id].score)
		_score.text = "YOU %d   -   BEST %d   /   %d" % [p.score, best, Cfg.score_limit]
	_feed.text = "\n".join(arena.killfeed)
	var wid := p.current_weapon()
	_weapon.text = Cfg.weapon(wid)["title"] if wid != "" else "-"
	var other: String = p.weapons[1 - p.slot_idx] if p.weapons[1 - p.slot_idx] != "" else "empty"
	_ammo.text = "%d   |   swap: %s" % [int(p.ammo.get(wid, 0)), other]
	_rtt.text = ("host" if Net.is_host else "%d ms" % Net.rtt_ms)
	_end_panel.visible = arena.state == 1
	if arena.state == 1:
		_end_title.text = "WINNER: %s" % arena.winner
		var lines := []
		for s in arena._scores():
			lines.append("%-14s %d  (%d deaths)" % [s["name"], s["score"], s["deaths"]])
		_end_list.text = "\n".join(lines)
		_rematch_btn.visible = Net.is_host


# ---------------- input ----------------
func input_state() -> Dictionary:
	var out := {
		"mx": move_vec.x,
		"ax": aim_vec.x,
		"ay": aim_vec.y,
		"fire": aim_vec.length() >= Cfg.FIRE_THRESHOLD,
		"jump": _jump,
		"jet": _jet,
		"swap": _swap_edge,
	}
	_swap_edge = false
	return out


func _in_rect(p: Vector2, c: Vector2, r: float) -> bool:
	return p.distance_to(c) <= r


func _input(event: InputEvent) -> void:
	if arena == null:
		return
	if event is InputEventScreenTouch:
		var pos: Vector2 = event.position
		if event.pressed:
			if _in_rect(pos, Vector2(1160, 300), 64):
				_jet = true
				_btn_touch[event.index] = "jet"
			elif _in_rect(pos, Vector2(1010, 190), 64):
				_jump = true
				_btn_touch[event.index] = "jump"
			elif _in_rect(pos, Vector2(1160, 140), 52):
				_swap_edge = true
				_btn_touch[event.index] = "swap"
			elif pos.x < DESIGN.x * 0.45:
				_move_touch = event.index
				_move_active = true
				move_center = pos
			else:
				_aim_touch = event.index
				_aim_active = true
				aim_center = pos
		else:
			var what = _btn_touch.get(event.index, "")
			if what == "jet":
				_jet = false
			elif what == "jump":
				_jump = false
			_btn_touch.erase(event.index)
			if event.index == _move_touch:
				_move_touch = -1
				_move_active = false
				move_vec = Vector2.ZERO
				move_center = Vector2(210, 520)
			if event.index == _aim_touch:
				_aim_touch = -1
				_aim_active = false
				aim_vec = Vector2.ZERO
				aim_center = Vector2(1070, 520)
	elif event is InputEventScreenDrag:
		var pos: Vector2 = event.position
		if event.index == _move_touch:
			move_vec = ((pos - move_center) / knob_radius).limit_length(1.0)
		elif event.index == _aim_touch:
			aim_vec = ((pos - aim_center) / knob_radius).limit_length(1.0)


## Test hook: drives a stick without touch hardware, same code path as a thumb.
func set_stick(which: String, vec: Vector2) -> void:
	if which == "move":
		move_vec = vec.limit_length(1.0)
	else:
		aim_vec = vec.limit_length(1.0)


func show_drop_prompt(wid: String) -> void:
	_drop_wid = wid
	_drop_panel.visible = true
	var p := arena.local
	for i in 2:
		var other: String = p.weapons[i]
		_drop_btns[i].text = "Drop %s" % (Cfg.weapon(other)["title"] if other != "" else "empty")


func _on_drop_btn(slot: int) -> void:
	_drop_panel.visible = false
	if Net.is_host:
		arena.apply_drop_choice(Net.local_id, _drop_wid, slot)
	else:
		Net.choose_slot(_drop_wid, slot)


func _on_choice(pid: int, wid: String, slot: int) -> void:
	if Net.is_host:
		arena.apply_drop_choice(pid, wid, slot)


func _on_rematch() -> void:
	_end_panel.visible = false
	if Net.is_host:
		arena.rematch()


func _on_disconnected(reason: String) -> void:
	_toast.text = reason
	_toast.visible = true
	await get_tree().create_timer(2.5).timeout
	leave_pressed.emit()
