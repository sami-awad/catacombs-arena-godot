class_name GameHud
extends CanvasLayer
## Dual-stick touch controls plus the in-match HUD. Both sticks are analogue:
## the left stick scales walk to run, the right stick aims and fires at full
## extension (Tune.fire_threshold).

signal leave_pressed

const DESIGN := Vector2(1280, 720)

var arena: Arena = null
var move_center := Vector2(210, 520)
var move_vec := Vector2.ZERO
var aim_center := Vector2(1070, 520)
var aim_vec := Vector2.ZERO
var knob_radius := 84.0  # set from Tune at runtime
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
var _touch_nodes: Array = []
var _hp_panel: Panel
var _score_panel: Panel
var _feed_panel: Panel
var _w_panel: Panel
var _hp_segs: Array = []
var _fuel_segs: Array = []
var _w_icon: Sprite2D
var _swap: Label
var _hit: Sprite2D
var _reload_bg: ColorRect
var _reload_fill: ColorRect
var _gear: Button
var _settings: Control
var _dmg: ColorRect
var _icon_for := ""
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

	_hp_panel = _panel(Vector2(28, 24), Vector2(330, 96))
	_hp_segs = _segments(Vector2(42, 40), 10, Vector2(28, 16), 3, Color(0.90, 0.26, 0.30))
	_fuel_segs = _segments(Vector2(42, 72), 10, Vector2(28, 10), 3, Color(0.98, 0.74, 0.30))
	_hp_label = _mk_label(Vector2(42, 88), 15)
	_hp_label.add_theme_color_override("font_color", Color(0.85, 0.82, 0.9))
	_score_panel = _panel(Vector2(520, 16), Vector2(240, 92))
	_timer = _mk_label(Vector2(520, 22), 40)
	_timer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_timer.size = Vector2(240, 46)
	_score = _mk_label(Vector2(520, 72), 19)
	_score.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_score.size = Vector2(240, 26)
	_feed_panel = _panel(Vector2(930, 16), Vector2(320, 116), 0.55)
	_feed = _mk_label(Vector2(942, 26), 16)
	_feed.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_feed.size = Vector2(296, 96)
	_w_panel = _panel(Vector2(28, 616), Vector2(330, 84))
	_w_icon = _mk_sprite("res://assets/sprites/w_pistol.png", 84.0)
	_w_icon.position = Vector2(74, 658)
	_weapon = _mk_label(Vector2(122, 626), 22)
	_ammo = _mk_label(Vector2(122, 648), 28)
	_reload_bg = ColorRect.new()
	_reload_bg.position = Vector2(122, 686)
	_reload_bg.size = Vector2(200, 7)
	_reload_bg.color = Color(0.16, 0.14, 0.2, 0.9)
	_reload_bg.visible = false
	_root.add_child(_reload_bg)
	_reload_fill = ColorRect.new()
	_reload_fill.position = Vector2(122, 686)
	_reload_fill.size = Vector2(0, 7)
	_reload_fill.color = Color(0.98, 0.82, 0.36)
	_reload_fill.visible = false
	_root.add_child(_reload_fill)
	_gear = Button.new()
	_gear.text = "\u2699"
	_gear.position = Vector2(372, 24)
	_gear.size = Vector2(56, 56)
	_gear.add_theme_font_size_override("font_size", 30)
	_gear.pressed.connect(_open_settings)
	_root.add_child(_gear)
	_swap = _mk_label(Vector2(240, 660), 15)
	_swap.add_theme_color_override("font_color", Color(0.66, 0.64, 0.75))
	_rtt = _mk_label(Vector2(1150, 690), 13)
	_toast = _mk_label(Vector2(430, 150), 26)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.size = Vector2(420, 40)
	_hit = _mk_sprite("res://assets/ui/hitmark.png", 46.0)
	_hit.position = Vector2(640, 360)
	_hit.modulate.a = 0.0
	_dmg = ColorRect.new()
	_dmg.color = Color(0.75, 0.05, 0.08, 0.0)
	_dmg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dmg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_dmg)

	_touch_nodes = [_move_base, _move_knob, _aim_base, _aim_knob,
		_btn_jet, _btn_jump, _btn_swap, _gear]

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


func _panel(pos: Vector2, size: Vector2, alpha := 0.72) -> Panel:
	var p := Panel.new()
	p.position = pos
	p.size = size
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.045, 0.075, alpha)
	sb.set_corner_radius_all(12)
	sb.set_border_width_all(2)
	sb.border_color = Color(0.36, 0.33, 0.46, 0.75)
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 6
	p.add_theme_stylebox_override("panel", sb)
	_root.add_child(p)
	return p


func _segments(pos: Vector2, count: int, size: Vector2, gap: int, col: Color) -> Array:
	var out := []
	for i in count:
		var r := ColorRect.new()
		r.position = pos + Vector2(i * (size.x + gap), 0)
		r.size = size
		r.color = col
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_root.add_child(r)
		out.append(r)
	return out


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
	_move_knob.position = mb + move_vec * Tune.move_knob_radius
	_aim_knob.position = ab + aim_vec * Tune.aim_knob_radius
	_move_base.modulate.a = 0.85 if _move_active else 0.45
	_aim_base.modulate.a = 0.85 if _aim_active else 0.45
	_aim_knob.modulate = Color(1, 0.55, 0.55) if aim_vec.length() >= Tune.fire_threshold else Color(1, 1, 1)
	_btn_jet.position = Vector2(1160, 300)
	_btn_jump.position = Vector2(1010, 190)
	_btn_swap.position = Vector2(1160, 140)
	_btn_jet.modulate.a = 0.95 if _jet else 0.5
	_btn_jump.modulate.a = 0.95 if _jump else 0.5
	# health and fuel as segments
	var hp_frac := clampf(p.hp / Tune.max_hp, 0.0, 1.0)
	var on := int(ceil(hp_frac * 10.0))
	var hp_col := Color(0.35, 0.82, 0.42) if hp_frac > 0.6 else (Color(0.98, 0.74, 0.30) if hp_frac > 0.3 else Color(0.90, 0.26, 0.30))
	for i in _hp_segs.size():
		var seg: ColorRect = _hp_segs[i]
		seg.color = hp_col if i < on else Color(0.16, 0.14, 0.2, 0.85)
	var fuel_on := int(ceil(clampf(p.fuel / Tune.fuel_max, 0.0, 1.0) * 10.0))
	for i in _fuel_segs.size():
		var seg2: ColorRect = _fuel_segs[i]
		seg2.color = Color(0.98, 0.74, 0.30) if i < fuel_on else Color(0.16, 0.14, 0.2, 0.85)
	_hp_label.text = "%d HP" % int(maxf(p.hp, 0.0))
	_timer.text = "%d:%02d" % [int(arena.time_left) / 60, int(arena.time_left) % 60]
	if Cfg.mode == 1:
		_score.text = "BLUE %d  -  %d RED" % [arena.team_score[0], arena.team_score[1]]
	else:
		var best := 0
		for id in arena.players:
			best = maxi(best, arena.players[id].score)
		_score.text = "YOU %d   BEST %d   / %d" % [p.score, best, Cfg.score_limit]
	_feed.text = "\n".join(arena.killfeed)
	var wid := p.current_weapon()
	if wid != "" and _icon_for != wid:
		_icon_for = wid
		_w_icon.texture = load("res://assets/sprites/w_%s.png" % wid)
		var tex := _w_icon.texture.get_size()
		var k := 84.0 / maxf(tex.x, tex.y)
		_w_icon.scale = Vector2(k, k)
	_weapon.text = Cfg.weapon(wid)["title"] if wid != "" else "-"
	var in_mag := int(p.mag.get(wid, 0))
	var reserve := int(p.ammo.get(wid, 0))
	if reserve > 9000:
		_ammo.text = "%d / \u221e" % in_mag
	else:
		_ammo.text = "%d / %d" % [in_mag, reserve]
	var rel_frac := 0.0
	if p.reloading > 0.0 and p.reload_total > 0.0:
		rel_frac = 1.0 - p.reloading / p.reload_total
	var show_reload := p.reloading > 0.0
	_reload_bg.visible = show_reload
	_reload_fill.visible = show_reload
	_reload_fill.size.x = 200.0 * clampf(rel_frac, 0.0, 1.0) if show_reload else 0.0
	var other: String = p.weapons[1 - p.slot_idx] if p.weapons[1 - p.slot_idx] != "" else "empty"
	_swap.text = "swap  %s" % other
	_rtt.text = ("host" if Net.is_host else "%d ms" % Net.rtt_ms)
	if _hit.modulate.a > 0.0:
		_hit.modulate.a = maxf(0.0, _hit.modulate.a - _delta * 3.2)
	if _dmg.color.a > 0.0:
		_dmg.color.a = maxf(0.0, _dmg.color.a - _delta * 1.4)
	_end_panel.visible = arena.state == 1
	if arena.state == 1:
		_end_title.text = "WINNER: %s" % arena.winner
		var lines := []
		for s in arena._scores():
			lines.append("%-14s %d  (%d deaths)" % [s["name"], s["score"], s["deaths"]])
		_end_list.text = "\n".join(lines)
		_rematch_btn.visible = Net.is_host


# ---------------- input ----------------
func settings_open() -> bool:
	return _settings != null and _settings.visible


## Hides every thumb control and drops any input it was holding.
func set_controls_visible(on: bool) -> void:
	for n in _touch_nodes:
		if is_instance_valid(n):
			n.visible = on
	if not on:
		_jump = false
		_jet = false
		_swap_edge = false
		_btn_touch.clear()
		_move_touch = -1
		_aim_touch = -1
		_move_active = false
		_aim_active = false
		move_vec = Vector2.ZERO
		aim_vec = Vector2.ZERO
		move_center = Vector2(210, 520)
		aim_center = Vector2(1070, 520)


func input_state() -> Dictionary:
	if settings_open():
		_swap_edge = false
		var a := 0.0
		if arena != null and arena.local != null:
			a = arena.local.aim
		return {"mx": 0.0, "ax": cos(a), "ay": sin(a), "fire": false,
			"jump": false, "jet": false, "swap": false}
	var out := {
		"mx": move_vec.x,
		"ax": aim_vec.x,
		"ay": aim_vec.y,
		"fire": aim_vec.length() >= Tune.fire_threshold,
		"jump": _jump,
		"jet": _jet,
		"swap": _swap_edge,
	}
	_swap_edge = false
	return out


func _in_rect(p: Vector2, c: Vector2, r: float) -> bool:
	return p.distance_to(c) <= r


func _input(event: InputEvent) -> void:
	if arena == null or settings_open():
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
			move_vec = ((pos - move_center) / Tune.move_knob_radius).limit_length(1.0)
		elif event.index == _aim_touch:
			aim_vec = (((pos - aim_center) / Tune.aim_knob_radius) * Tune.aim_sensitivity).limit_length(1.0)


## Test hook: drives a stick without touch hardware, same code path as a thumb.
func set_stick(which: String, vec: Vector2) -> void:
	if which == "move":
		move_vec = vec.limit_length(1.0)
	else:
		aim_vec = vec.limit_length(1.0)


func _open_settings() -> void:
	if _settings == null:
		_settings = load("res://scripts/settings_panel.gd").new()
		_settings.hud = self
		add_child(_settings)
		_settings.closed.connect(_on_settings_closed)
	_settings.z_index = 100
	_settings.open()
	set_controls_visible(false)


func _on_settings_closed() -> void:
	set_controls_visible(true)


func flash_hit() -> void:
	if _hit != null:
		_hit.modulate.a = 1.0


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
