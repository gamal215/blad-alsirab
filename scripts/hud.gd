extends Control
class_name HUD




signal ui_action(name: String)
signal look_delta(v: Vector2)

var move_vec: = Vector2.ZERO
var look: = Vector2.ZERO
var look_sensitivity: = 0.0075

var _btn: = {}
var _joystick_base: Control
var _joystick_knob: Control
var _joy_touch: = -1
var _joy_center: = Vector2.ZERO
var _joy_radius: = 92.0

var _drag_touch: = -1
var _drag_last: = Vector2.ZERO
var _drag_total: = 0.0

var menu_layer: Control
var hud_layer: Control
var loading_layer: Control
var loading_bar: ProgressBar
var loading_label: Label
var intro_layer: Control
var pause_layer: Control
var settings_layer: Control
var dialogue_layer: Control
var death_layer: Control
var win_layer: Control
var coop_layer: Control
var toast_label: Label
var objective_label: Label
var quest_title: Label
var hp_bar: ProgressBar
var sp_bar: ProgressBar
var coins_label: Label
var fps_label: Label
var boss_bar: Control
var boss_fill: ColorRect
var intro_label: Label
var dialogue_text: Label
var dialogue_name: Label
var compass: Control
var minimap: Control
var _map_pos: = Vector3.ZERO
var _map_yaw: = 0.0
var _map_marks: Array = []
var _toast_t: = 0.0
var _intro_index: = 0
var _intro_lines: Array = []

func _ready() -> void :
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_PASS
	process_mode = Node.PROCESS_MODE_ALWAYS
	theme = Settings.theme
	var vp: = get_viewport()
	if vp and is_inside_tree():
		set_deferred("size", vp.get_visible_rect().size)
		vp.size_changed.connect(_on_viewport_resized)
	_build_hud()
	_build_loading()
	_build_menu()
	_build_intro()
	_build_pause()
	_build_settings()
	_build_dialogue()
	_build_death()
	_build_win()
	_build_coop()
	hide_all()
	call_deferred("_on_viewport_resized")
	call_deferred("_layout")

func _on_viewport_resized() -> void :
	var vp: = get_viewport()
	if vp:
		size = vp.get_visible_rect().size
	position = Vector2.ZERO
	for l in [menu_layer, hud_layer, loading_layer, intro_layer, pause_layer, settings_layer, dialogue_layer, death_layer, win_layer, coop_layer]:
		if l:
			l.position = Vector2.ZERO
			l.size = size
	_layout()

func hide_all() -> void :
	for l in [menu_layer, hud_layer, loading_layer, intro_layer, pause_layer, settings_layer, dialogue_layer, death_layer, win_layer, coop_layer]:
		if l:
			l.visible = false

func show_loading(text: String) -> void :
	hide_all()
	loading_layer.visible = true
	loading_label.text = text
	set_loading(0.0)

func set_loading(p: float) -> void :
	loading_bar.value = clampf(p, 0.0, 1.0) * 100.0

func hide_loading() -> void :
	loading_layer.visible = false

func _build_loading() -> void :
	loading_layer = Control.new()
	loading_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(loading_layer)
	var bg: = ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.05, 0.043, 0.036, 1.0)
	loading_layer.add_child(bg)

	loading_label = _label(Settings.t("loading_world"), 28, Color(0.97, 0.92, 0.8))
	loading_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	loading_label.offset_bottom = -40.0
	loading_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	loading_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	loading_layer.add_child(loading_label)

	loading_bar = ProgressBar.new()
	loading_bar.min_value = 0.0
	loading_bar.max_value = 100.0
	loading_bar.value = 0.0
	loading_bar.show_percentage = false
	loading_bar.anchor_left = 0.25
	loading_bar.anchor_right = 0.75
	loading_bar.anchor_top = 0.5
	loading_bar.anchor_bottom = 0.5
	loading_bar.offset_top = 40.0
	loading_bar.offset_bottom = 60.0
	loading_layer.add_child(loading_bar)
	loading_layer.visible = false



func _label(text: String, size: int, color: = Color(0.96, 0.93, 0.87)) -> Label:
	var l: = Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.75))
	l.add_theme_constant_override("shadow_offset_x", 1)
	l.add_theme_constant_override("shadow_offset_y", 2)
	if Settings.is_rtl():
		l.layout_direction = Control.LAYOUT_DIRECTION_RTL
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	return l

func _panel(color: = Color(0.07, 0.06, 0.05, 0.82)) -> PanelContainer:
	var p: = PanelContainer.new()
	var sb: = StyleBoxFlat.new()
	sb.bg_color = color
	sb.border_color = Color(0.8, 0.65, 0.36, 0.85)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(12)
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	p.add_theme_stylebox_override("panel", sb)
	return p

func _button(text: String, size: Vector2, font_size: = 24) -> Button:
	var b: = Button.new()
	b.text = text
	b.custom_minimum_size = size
	b.add_theme_font_size_override("font_size", font_size)
	if Settings.is_rtl():
		b.layout_direction = Control.LAYOUT_DIRECTION_RTL
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect( func(): Audio.play_sfx("ui", 1.0, -14.0))
	return b

func _empty_sb() -> StyleBoxEmpty:
	var e: = StyleBoxEmpty.new()
	e.content_margin_left = 0
	e.content_margin_right = 0
	e.content_margin_top = 0
	e.content_margin_bottom = 0
	return e

func _ring_art(radius: float, hot: bool) -> Control:
	var art: = Control.new()
	art.show_behind_parent = true
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.set_anchors_preset(Control.PRESET_FULL_RECT)
	var r: = radius
	art.draw.connect( func():
		var c: = Vector2(r, r)
		var base: = Color(0.3, 0.22, 0.11, 0.98) if hot else Color(0.13, 0.11, 0.08, 0.86)
		art.draw_circle(c + Vector2(0, 2), r - 1.0, Color(0, 0, 0, 0.35))
		art.draw_circle(c, r - 1.0, base)
		art.draw_circle(c + Vector2(0, r * 0.1), r - 5.0, Color(0.06, 0.05, 0.04, 0.55))
		art.draw_circle(c - Vector2(0, r * 0.1), r - 9.0, Color(0.24, 0.19, 0.12, 0.55 if hot else 0.4))
		art.draw_arc(c, r - 2.0, 0.0, TAU, 64, Color(0.86, 0.68, 0.33, 0.95), 3.0, true)
		art.draw_arc(c, r - 6.0, 0.0, TAU, 64, Color(0.42, 0.31, 0.14, 0.95), 2.0, true)
		art.draw_arc(c, r - 9.5, PI * 1.15, PI * 1.85, 24, Color(1.0, 0.9, 0.62, 0.55), 2.0, true)
	)
	return art

func _round_button(text: String, radius: float, font_size: = 20) -> Button:
	var b: = _button(text, Vector2(radius * 2.0, radius * 2.0), font_size)
	for st in ["normal", "hover", "pressed", "disabled", "focus"]:
		b.add_theme_stylebox_override(st, _empty_sb())
	b.add_theme_color_override("font_color", Color(1.0, 0.94, 0.8))
	b.add_theme_color_override("font_pressed_color", Color(1.0, 1.0, 0.9))
	b.add_theme_color_override("font_hover_color", Color(1.0, 0.98, 0.88))
	b.add_child(_ring_art(radius, false))
	var hot: = _ring_art(radius, true)
	hot.visible = false
	b.add_child(hot)
	b.button_down.connect( func(): hot.visible = true)
	b.button_up.connect( func(): hot.visible = false)
	return b



func _build_hud() -> void :
	hud_layer = Control.new()
	hud_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hud_layer)


	var drag: = Control.new()
	drag.name = "DragArea"
	drag.set_anchors_preset(Control.PRESET_FULL_RECT)
	drag.mouse_filter = Control.MOUSE_FILTER_PASS
	drag.gui_input.connect(_on_drag_input)
	hud_layer.add_child(drag)


	_joystick_base = Control.new()
	_joystick_base.name = "JoyBase"
	_joystick_base.custom_minimum_size = Vector2(_joy_radius * 2.0, _joy_radius * 2.0)
	_joystick_base.size = Vector2(_joy_radius * 2.0, _joy_radius * 2.0)
	_joystick_base.anchor_left = 0.0
	_joystick_base.anchor_top = 1.0
	_joystick_base.anchor_right = 0.0
	_joystick_base.anchor_bottom = 1.0
	_joystick_base.offset_left = 36.0
	_joystick_base.offset_top = - (_joy_radius * 2.0) - 36.0
	_joystick_base.offset_right = 36.0 + _joy_radius * 2.0
	_joystick_base.offset_bottom = -36.0
	_joystick_base.mouse_filter = Control.MOUSE_FILTER_STOP
	_joystick_base.gui_input.connect(_on_joy_input)
	_joystick_base.draw.connect(_draw_joystick)
	hud_layer.add_child(_joystick_base)

	_joystick_knob = Control.new()
	_joystick_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_joystick_knob.size = Vector2(76, 76)
	_joystick_knob.position = Vector2(_joy_radius - 38.0, _joy_radius - 38.0)
	_joystick_knob.draw.connect(_draw_knob)
	_joystick_base.add_child(_joystick_knob)


	var attack: = _round_button(Settings.t("attack"), 78.0, 24)
	_btn["attack"] = attack
	attack.pressed.connect( func(): ui_action.emit("attack"))
	hud_layer.add_child(attack)

	var jump: = _round_button(Settings.t("jump"), 54.0, 20)
	_btn["jump"] = jump
	jump.pressed.connect( func(): ui_action.emit("jump"))
	hud_layer.add_child(jump)

	var dash: = _round_button(Settings.t("dash"), 54.0, 20)
	_btn["dash"] = dash
	dash.pressed.connect( func(): ui_action.emit("dash"))
	hud_layer.add_child(dash)

	var mount: = _round_button(Settings.t("mount"), 48.0, 18)
	_btn["mount"] = mount
	mount.pressed.connect( func(): ui_action.emit("mount"))
	hud_layer.add_child(mount)

	var interact: = _round_button(Settings.t("interact"), 48.0, 18)
	_btn["interact"] = interact
	interact.pressed.connect( func(): ui_action.emit("interact"))
	hud_layer.add_child(interact)

	var pause: = _button("II", Vector2(58, 58), 22)
	_btn["pause"] = pause
	pause.pressed.connect( func(): ui_action.emit("pause"))
	hud_layer.add_child(pause)


	var bars: = Control.new()
	bars.anchor_left = 0.5
	bars.anchor_right = 0.5
	bars.anchor_top = 1.0
	bars.anchor_bottom = 1.0
	bars.offset_left = -220.0
	bars.offset_right = 220.0
	bars.offset_top = -122.0
	bars.offset_bottom = -18.0
	bars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_layer.add_child(bars)

	var name_l: = _label(Settings.hero_name if Settings.is_rtl() else "Siraj", 20, Color(1.0, 0.88, 0.62))
	bars.add_child(name_l)
	name_l.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	name_l.offset_left = 0.0
	name_l.offset_right = 0.0
	name_l.offset_top = -36.0
	name_l.offset_bottom = -10.0
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if Settings.is_rtl() else HORIZONTAL_ALIGNMENT_LEFT

	var portrait: = Control.new()
	portrait.position = Vector2(-78, 2)
	portrait.size = Vector2(64, 64)
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait.draw.connect( func():
		var pc: = Vector2(32, 32)
		portrait.draw_circle(pc + Vector2(0, 2), 31.0, Color(0, 0, 0, 0.4))
		portrait.draw_circle(pc, 30.0, Color(0.16, 0.12, 0.08, 0.92))
		portrait.draw_circle(pc, 27.0, Color(0.26, 0.19, 0.12, 0.95))

		portrait.draw_circle(pc + Vector2(0, -5), 9.0, Color(0.62, 0.5, 0.34, 0.95))
		portrait.draw_colored_polygon(PackedVector2Array([
			pc + Vector2(-15, 24), pc + Vector2(-11, 4), pc + Vector2(0, -1), 
			pc + Vector2(11, 4), pc + Vector2(15, 24)]), Color(0.46, 0.34, 0.2, 0.95))
		portrait.draw_circle(pc, 30.0, Color(0, 0, 0, 0))
		portrait.draw_arc(pc, 29.0, 0.0, TAU, 48, Color(0.9, 0.74, 0.42, 0.95), 3.0, true)
		portrait.draw_arc(pc, 25.0, 0.0, TAU, 48, Color(0.36, 0.26, 0.12, 0.95), 2.0, true)
	)
	bars.add_child(portrait)

	hp_bar = _make_bar(Color(0.72, 0.18, 0.14), Color(0.2, 0.05, 0.05))
	hp_bar.position = Vector2(0, 24)
	hp_bar.size = Vector2(440, 22)
	bars.add_child(hp_bar)

	sp_bar = _make_bar(Color(0.32, 0.62, 0.42), Color(0.06, 0.14, 0.1))
	sp_bar.position = Vector2(0, 50)
	sp_bar.size = Vector2(440, 12)
	bars.add_child(sp_bar)


	var q: = _panel()
	q.anchor_left = 0.0
	q.anchor_top = 0.0
	q.offset_left = 18.0
	q.offset_top = 92.0
	q.custom_minimum_size = Vector2(360, 0)
	hud_layer.add_child(q)
	var qv: = VBoxContainer.new()
	q.add_child(qv)
	quest_title = _label(Settings.t("quest1_title"), 22, Color(1.0, 0.84, 0.52))
	objective_label = _label(Settings.t("quest1_obj"), 19, Color(0.93, 0.9, 0.84))
	objective_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	objective_label.custom_minimum_size = Vector2(330, 0)
	qv.add_child(quest_title)
	qv.add_child(objective_label)


	var top_right: = Control.new()
	top_right.anchor_left = 1.0
	top_right.anchor_right = 1.0
	top_right.offset_left = -300.0
	top_right.offset_right = -90.0
	top_right.offset_top = 92.0
	top_right.offset_bottom = 130.0
	top_right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_layer.add_child(top_right)
	coins_label = _label("0 " + Settings.t("coins"), 20, Color(1.0, 0.88, 0.55))
	coins_label.size = Vector2(210, 26)
	coins_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	top_right.add_child(coins_label)
	fps_label = _label("", 16, Color(0.85, 0.85, 0.85))
	fps_label.size = Vector2(210, 22)
	fps_label.position = Vector2(0, 30)
	fps_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	top_right.add_child(fps_label)


	compass = Control.new()
	compass.anchor_left = 0.5
	compass.anchor_right = 0.5
	compass.offset_left = -230.0
	compass.offset_right = 230.0
	compass.offset_top = 14.0
	compass.offset_bottom = 60.0
	compass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	compass.draw.connect(_draw_compass)
	hud_layer.add_child(compass)


	minimap = Control.new()
	minimap.anchor_left = 1.0
	minimap.anchor_right = 1.0
	minimap.offset_left = -196.0
	minimap.offset_right = -36.0
	minimap.offset_top = 142.0
	minimap.offset_bottom = 302.0
	minimap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	minimap.draw.connect(_draw_minimap)
	hud_layer.add_child(minimap)


	boss_bar = Control.new()
	boss_bar.anchor_left = 0.5
	boss_bar.anchor_right = 0.5
	boss_bar.anchor_top = 0.0
	boss_bar.anchor_bottom = 0.0
	boss_bar.offset_left = -260.0
	boss_bar.offset_right = 260.0
	boss_bar.offset_top = 74.0
	boss_bar.offset_bottom = 128.0
	boss_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_bar.visible = false
	hud_layer.add_child(boss_bar)
	var bl: = _label(Settings.t("boss"), 20, Color(1.0, 0.8, 0.55))
	bl.size = Vector2(520, 24)
	bl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boss_bar.add_child(bl)
	var bbg: = ColorRect.new()
	bbg.color = Color(0.12, 0.05, 0.04, 0.85)
	bbg.position = Vector2(0, 28)
	bbg.size = Vector2(520, 16)
	boss_bar.add_child(bbg)
	boss_fill = ColorRect.new()
	boss_fill.color = Color(0.85, 0.28, 0.16)
	boss_fill.position = Vector2(0, 28)
	boss_fill.size = Vector2(520, 16)
	boss_bar.add_child(boss_fill)
	var bfr: = Control.new()
	bfr.position = Vector2(0, 26)
	bfr.size = Vector2(520, 20)
	bfr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bfr.draw.connect( func():
		var w: = bfr.size.x
		var hh: = bfr.size.y
		bfr.draw_rect(Rect2(-2, -2, w + 4, hh + 4), Color(0.3, 0.09, 0.06, 0.95), false, 3.0)
		bfr.draw_rect(Rect2(-1, -1, w + 2, hh + 2), Color(0.92, 0.7, 0.36, 0.95), false, 2.0)
		bfr.draw_rect(Rect2(0, 0, w, hh * 0.45), Color(1, 1, 1, 0.12))
		for i in range(1, 10):
			var x: = w * float(i) / 10.0
			bfr.draw_line(Vector2(x, 0), Vector2(x, hh), Color(0.05, 0.02, 0.02, 0.55), 2.0)
	)
	boss_bar.add_child(bfr)


	toast_label = _label("", 22, Color(1.0, 0.92, 0.72))
	toast_label.anchor_left = 0.5
	toast_label.anchor_right = 0.5
	toast_label.offset_left = -300.0
	toast_label.offset_right = 300.0
	toast_label.offset_top = 140.0
	toast_label.offset_bottom = 180.0
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_label.modulate.a = 0.0
	hud_layer.add_child(toast_label)

func _layout() -> void :
	var w: = size.x
	var h: = size.y
	if _joystick_base:
		_joystick_base.position = Vector2(36.0, h - _joy_radius * 2.0 - 36.0)
		_joystick_base.size = Vector2(_joy_radius * 2.0, _joy_radius * 2.0)
		_joystick_knob.position = Vector2(_joy_radius - 38.0, _joy_radius - 38.0)
	var spots: = {
		"attack": [Vector2(w - 232.0, h - 232.0), 150.0], 
		"jump": [Vector2(w - 148.0, h - 368.0), 100.0], 
		"mount": [Vector2(w - 392.0, h - 142.0), 96.0], 
		"dash": [Vector2(w - 508.0, h - 262.0), 100.0], 
		"interact": [Vector2(w - 392.0, h - 318.0), 96.0], 
	}
	for k in spots:
		if _btn.has(k):
			var b: Button = _btn[k]
			b.position = spots[k][0]
			b.size = Vector2(spots[k][1], spots[k][1])
	if _btn.has("pause"):
		var p: Button = _btn["pause"]
		p.position = Vector2(w - 78.0, 18.0)
		p.size = Vector2(58.0, 58.0)

func _place(c: Control, ox: float, oy: float, s: float) -> void :
	c.anchor_left = 1.0
	c.anchor_right = 1.0
	c.anchor_top = 1.0
	c.anchor_bottom = 1.0
	c.offset_left = ox
	c.offset_top = oy
	c.offset_right = ox + s
	c.offset_bottom = oy + s

func _make_bar(fill: Color, back: Color) -> ProgressBar:
	var b: = ProgressBar.new()
	b.min_value = 0.0
	b.max_value = 100.0
	b.value = 100.0
	b.show_percentage = false
	var sb: = StyleBoxFlat.new()
	sb.bg_color = back
	sb.set_corner_radius_all(6)
	b.add_theme_stylebox_override("background", sb)
	var sf: = StyleBoxFlat.new()
	sf.bg_color = fill
	sf.set_corner_radius_all(6)
	b.add_theme_stylebox_override("fill", sf)
	var f: = Control.new()
	f.set_anchors_preset(Control.PRESET_FULL_RECT)
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	f.draw.connect( func():
		var w: = f.size.x
		var hh: = f.size.y
		f.draw_rect(Rect2(-2, -2, w + 4, hh + 4), Color(0.34, 0.25, 0.12, 0.95), false, 3.0)
		f.draw_rect(Rect2(-1, -1, w + 2, hh + 2), Color(0.9, 0.74, 0.42, 0.9), false, 1.5)
		f.draw_rect(Rect2(0, 0, w, hh * 0.45), Color(1, 1, 1, 0.1))
		var n: = int(w / 44.0)
		for i in range(1, n):
			var x: = w * float(i) / float(n)
			f.draw_line(Vector2(x, 0), Vector2(x, hh), Color(0.02, 0.02, 0.02, 0.45), 2.0)
	)
	b.add_child(f)
	return b

func _draw_joystick() -> void :
	var c: = Vector2(_joy_radius, _joy_radius)
	_joystick_base.draw_circle(c, _joy_radius, Color(0.1, 0.09, 0.07, 0.34))
	_joystick_base.draw_circle(c, _joy_radius - 6.0, Color(0.16, 0.13, 0.09, 0.22))
	_joystick_base.draw_arc(c, _joy_radius - 1.5, 0, TAU, 64, Color(0.88, 0.71, 0.38, 0.85), 3.0, true)
	_joystick_base.draw_arc(c, _joy_radius - 5.0, 0, TAU, 64, Color(0.34, 0.25, 0.12, 0.85), 2.0, true)
	_joystick_base.draw_arc(c, _joy_radius * 0.52, 0, TAU, 40, Color(0.88, 0.72, 0.4, 0.3), 2.0, true)
	for i in 4:
		var a: = float(i) * PI * 0.5
		var p0: = c + Vector2(cos(a), sin(a)) * (_joy_radius - 14.0)
		var p1: = c + Vector2(cos(a), sin(a)) * (_joy_radius - 8.0)
		_joystick_base.draw_line(p0, p1, Color(0.92, 0.8, 0.52, 0.55), 3.0)

func _draw_knob() -> void :
	var c: = Vector2(38, 38)
	_joystick_knob.draw_circle(c + Vector2(0, 2), 34.0, Color(0, 0, 0, 0.35))
	_joystick_knob.draw_circle(c, 34.0, Color(0.16, 0.13, 0.09, 0.94))
	_joystick_knob.draw_circle(c - Vector2(0, 5), 27.0, Color(0.27, 0.21, 0.13, 0.95))
	_joystick_knob.draw_arc(c, 34.0, 0, TAU, 40, Color(0.95, 0.82, 0.52, 0.95), 3.0, true)
	_joystick_knob.draw_arc(c, 29.0, PI * 1.1, PI * 1.9, 20, Color(1.0, 0.92, 0.68, 0.5), 2.0, true)

func _draw_compass() -> void :
	if compass == null:
		return
	var w: = compass.size.x
	var h: = compass.size.y
	compass.draw_rect(Rect2(0, 0, w, h), Color(0.06, 0.05, 0.04, 0.55))
	compass.draw_line(Vector2(0, h - 1), Vector2(w, h - 1), Color(0.85, 0.7, 0.4, 0.8), 2.0)
	var yaw: = _compass_yaw
	var span: = 2.2
	var labels: = ["شمال", "شرق", "جنوب", "غرب"]
	for i in 4:
		var ang: = float(i) * PI * 0.5
		var d: = wrapf(ang - yaw, - PI, PI)
		if absf(d) > span:
			continue
		var x: = w * 0.5 + (d / span) * (w * 0.5)
		compass.draw_string(Settings.font_regular, Vector2(x - 22, h - 12), labels[i], HORIZONTAL_ALIGNMENT_CENTER, 44, 15, Color(0.96, 0.93, 0.86))
		compass.draw_line(Vector2(x, 6), Vector2(x, 14), Color(0.85, 0.7, 0.4), 2.0)

	if _objective_dir != Vector2.ZERO:
		var ang2: = atan2(_objective_dir.x, - _objective_dir.y)
		var d2: = wrapf(ang2 - yaw, - PI, PI)
		if absf(d2) <= span:
			var x2: = w * 0.5 + (d2 / span) * (w * 0.5)
			compass.draw_colored_polygon(PackedVector2Array([
				Vector2(x2, 4), Vector2(x2 - 7, 16), Vector2(x2 + 7, 16)
			]), Color(1.0, 0.78, 0.3))
		else:
			var edge: = 12.0 if d2 > 0.0 else w - 12.0
			compass.draw_colored_polygon(PackedVector2Array([
				Vector2(edge, h * 0.5 - 8), Vector2(edge, h * 0.5 + 8), Vector2(edge + (8.0 if d2 > 0.0 else -8.0), h * 0.5)
			]), Color(1.0, 0.78, 0.3))

var _compass_yaw: = 0.0
var _objective_dir: = Vector2.ZERO

func set_minimap(pos: Vector3, yaw: float, marks: Array) -> void :
	_map_pos = pos
	_map_yaw = yaw
	_map_marks = marks
	if minimap:
		minimap.queue_redraw()

func _draw_minimap() -> void :
	if minimap == null:
		return
	var r: = 76.0
	var c: = Vector2(80.0, 80.0)
	var k: = 0.6
	minimap.draw_circle(c + Vector2(0, 2), r, Color(0, 0, 0, 0.35))
	minimap.draw_circle(c, r, Color(0.09, 0.08, 0.06, 0.8))
	minimap.draw_circle(c, r - 5.0, Color(0.32, 0.25, 0.16, 0.72))

	minimap.draw_arc(c, 40.0 * k, 0.0, TAU, 40, Color(0.62, 0.5, 0.32, 0.85), 2.0, true)
	minimap.draw_line(c + Vector2(0, 40.0 * k), c + Vector2(0, r - 8.0), Color(0.55, 0.44, 0.28, 0.7), 3.0)

	for m in _map_marks:
		var mp: Vector2 = Vector2((m["pos"].x - _map_pos.x), (m["pos"].z - _map_pos.z)) * k
		if mp.length() > r - 12.0:
			mp = mp.normalized() * (r - 12.0)
		var col: Color = m.get("color", Color(1, 0.8, 0.3))
		minimap.draw_circle(c + mp, float(m.get("size", 4.0)), col)

	var fwd: = Vector2( - sin(_map_yaw), - cos(_map_yaw))
	var side: = Vector2( - fwd.y, fwd.x)
	minimap.draw_colored_polygon(PackedVector2Array([
		c + fwd * 11.0, c - fwd * 7.0 + side * 7.0, c - fwd * 3.0, c - fwd * 7.0 - side * 7.0
	]), Color(1.0, 0.92, 0.62))
	minimap.draw_arc(c, r - 2.0, 0.0, TAU, 64, Color(0.9, 0.73, 0.4, 0.95), 3.0, true)
	minimap.draw_arc(c, r - 6.0, 0.0, TAU, 64, Color(0.34, 0.25, 0.12, 0.95), 2.0, true)
	minimap.draw_string(Settings.font_regular, c + Vector2(-6, - r + 18), "ش", HORIZONTAL_ALIGNMENT_CENTER, 14, 13, Color(1.0, 0.88, 0.6))

func set_compass(yaw: float, objective_dir: Vector2) -> void :
	_compass_yaw = yaw
	_objective_dir = objective_dir
	if compass:
		var w: = size.x
		compass.position = Vector2(w * 0.5 - 230.0, 14.0)
		compass.size = Vector2(460.0, 46.0)
		compass.queue_redraw()



func _on_joy_input(event: InputEvent) -> void :
	if event is InputEventScreenTouch:
		var t: = event as InputEventScreenTouch
		if t.pressed and _joy_touch == -1:
			_joy_touch = t.index
			_joy_center = _joystick_base.size * 0.5
			_update_joy(t.position)
		elif not t.pressed and t.index == _joy_touch:
			_joy_touch = -1
			move_vec = Vector2.ZERO
			_joystick_knob.position = _joy_center - Vector2(38, 38)
	elif event is InputEventScreenDrag:
		var d: = event as InputEventScreenDrag
		if d.index == _joy_touch:
			_update_joy(d.position)

func _update_joy(local_pos: Vector2) -> void :
	var c: = _joystick_base.size * 0.5
	var v: = local_pos - c
	if v.length() > _joy_radius:
		v = v.normalized() * _joy_radius
	move_vec = v / _joy_radius
	_joystick_knob.position = c + v - Vector2(38, 38)

func _on_drag_input(event: InputEvent) -> void :
	if event is InputEventScreenTouch:
		var t: = event as InputEventScreenTouch
		if t.pressed and _drag_touch == -1:
			_drag_touch = t.index
			_drag_last = t.position
			_drag_total = 0.0
		elif not t.pressed and t.index == _drag_touch:
			_drag_touch = -1
	elif event is InputEventScreenDrag:
		var d: = event as InputEventScreenDrag
		if d.index == _drag_touch:
			var rel: = d.position - _drag_last
			_drag_last = d.position
			_drag_total += rel.length()
			look += rel * look_sensitivity
			look_delta.emit(rel * look_sensitivity)



func _build_menu() -> void :
	menu_layer = Control.new()
	menu_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(menu_layer)

	var shade: = ColorRect.new()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.03, 0.03, 0.04, 0.35)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu_layer.add_child(shade)

	var box: = VBoxContainer.new()
	box.anchor_left = 0.5
	box.anchor_right = 0.5
	box.anchor_top = 0.5
	box.anchor_bottom = 0.5
	box.offset_left = -230.0
	box.offset_right = 230.0
	box.offset_top = -300.0
	box.offset_bottom = 300.0
	box.add_theme_constant_override("separation", 10)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	menu_layer.add_child(box)

	var title: = _label(Settings.t("game_title"), 50, Color(1.0, 0.88, 0.6))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_shadow_color", Color(0.35, 0.22, 0.05, 0.9))
	title.add_theme_constant_override("shadow_offset_y", 4)
	box.add_child(title)

	var sub: = _label(Settings.t("game_sub") + "  ·  " + Settings.t("tagline"), 18, Color(0.92, 0.88, 0.78))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(sub)

	var spacer: = Control.new()
	spacer.custom_minimum_size = Vector2(0, 12)
	box.add_child(spacer)

	for spec in [
		["new", Settings.t("new_journey")], 
		["continue", Settings.t("continue_journey")], 
		["coop", Settings.t("coop")], 
		["settings", Settings.t("settings")], 
		["quit", Settings.t("quit")], 
	]:
		var b: = _button(spec[1], Vector2(420, 50), 23)
		b.pressed.connect( func(): ui_action.emit("menu_" + spec[0]))
		box.add_child(b)

	var lang: = _button(Settings.t("lang_btn"), Vector2(150, 42), 18)
	lang.anchor_left = 0.0
	lang.anchor_top = 0.0
	lang.offset_left = 18.0
	lang.offset_top = 18.0
	lang.offset_right = 168.0
	lang.offset_bottom = 60.0
	lang.pressed.connect( func(): ui_action.emit("toggle_lang"))
	menu_layer.add_child(lang)



func _build_intro() -> void :
	intro_layer = Control.new()
	intro_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(intro_layer)
	var shade: = ColorRect.new()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.02, 0.02, 0.03, 0.86)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	intro_layer.add_child(shade)

	intro_label = _label("", 30, Color(0.97, 0.92, 0.8))
	intro_label.anchor_left = 0.08
	intro_label.anchor_right = 0.92
	intro_label.anchor_top = 0.62
	intro_label.anchor_bottom = 0.82
	intro_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	intro_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	intro_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	intro_layer.add_child(intro_label)

	var skip: = _button(Settings.t("skip"), Vector2(200, 64), 24)
	skip.anchor_left = 1.0
	skip.anchor_top = 1.0
	skip.anchor_right = 1.0
	skip.anchor_bottom = 1.0
	skip.offset_left = -230.0
	skip.offset_top = -96.0
	skip.offset_right = -30.0
	skip.offset_bottom = -32.0
	skip.pressed.connect( func(): ui_action.emit("skip_intro"))
	intro_layer.add_child(skip)

	var hint: = _label(Settings.t("tap_to_skip"), 16, Color(0.85, 0.8, 0.68, 0.85))
	hint.anchor_left = 0.0
	hint.anchor_right = 1.0
	hint.anchor_top = 1.0
	hint.anchor_bottom = 1.0
	hint.offset_left = 30.0
	hint.offset_top = -60.0
	hint.offset_right = -250.0
	hint.offset_bottom = -30.0
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	intro_layer.add_child(hint)

func show_intro(lines: Array) -> void :
	_intro_lines = lines
	_intro_index = 0
	intro_label.text = ""
	hide_all()
	intro_layer.visible = true
	hud_layer.visible = false
	hud_layer.modulate.a = 1.0

func set_intro_line(i: int) -> void :
	if i < 0 or i >= _intro_lines.size():
		return
	intro_label.text = str(_intro_lines[i])

func end_intro() -> void :
	intro_layer.visible = false
	hud_layer.visible = true
	hud_layer.modulate.a = 1.0



func _build_pause() -> void :
	pause_layer = Control.new()
	pause_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(pause_layer)
	var shade: = ColorRect.new()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.02, 0.02, 0.03, 0.72)
	pause_layer.add_child(shade)

	var box: = VBoxContainer.new()
	box.anchor_left = 0.5
	box.anchor_right = 0.5
	box.anchor_top = 0.5
	box.anchor_bottom = 0.5
	box.offset_left = -180.0
	box.offset_right = 180.0
	box.offset_top = -170.0
	box.offset_bottom = 170.0
	box.add_theme_constant_override("separation", 14)
	pause_layer.add_child(box)

	var t: = _label(Settings.t("pause"), 40, Color(1.0, 0.88, 0.6))
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(t)
	for spec in [["resume", Settings.t("resume")], ["settings", Settings.t("settings")], ["menu", Settings.t("main_menu")]]:
		var b: = _button(spec[1], Vector2(340, 54), 22)
		b.pressed.connect( func(): ui_action.emit("pause_" + spec[0]))
		box.add_child(b)

func _build_settings() -> void :
	settings_layer = Control.new()
	settings_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(settings_layer)
	var shade: = ColorRect.new()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.02, 0.02, 0.03, 0.88)
	settings_layer.add_child(shade)

	var box: = VBoxContainer.new()
	box.anchor_left = 0.5
	box.anchor_right = 0.5
	box.anchor_top = 0.5
	box.anchor_bottom = 0.5
	box.offset_left = -260.0
	box.offset_right = 260.0
	box.offset_top = -240.0
	box.offset_bottom = 240.0
	box.add_theme_constant_override("separation", 16)
	settings_layer.add_child(box)

	var t: = _label(Settings.t("settings"), 36, Color(1.0, 0.88, 0.6))
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(t)


	var fps_row: = HBoxContainer.new()
	fps_row.add_theme_constant_override("separation", 10)
	fps_row.add_child(_label(Settings.t("frame_cap"), 20))
	for v in [30, 40, 60]:
		var b: = _button(str(v), Vector2(76, 46), 20)
		b.pressed.connect( func(): ui_action.emit("set_fps_" + str(v)))
		fps_row.add_child(b)
	box.add_child(fps_row)


	var q_row: = HBoxContainer.new()
	q_row.add_theme_constant_override("separation", 10)
	q_row.add_child(_label(Settings.t("quality"), 20))
	var names: = ["منخفضة", "متوسطة", "عالية"] if Settings.lang == "ar" else ["Low", "Medium", "High"]
	for i in 3:
		var b: = _button(names[i], Vector2(104, 46), 18)
		b.pressed.connect( func(): ui_action.emit("set_quality_" + str(i)))
		q_row.add_child(b)
	box.add_child(q_row)


	var l_row: = HBoxContainer.new()
	l_row.add_theme_constant_override("separation", 10)
	l_row.add_child(_label("اللغة / Language", 20))
	var lb: = _button(Settings.t("lang_btn"), Vector2(140, 46), 18)
	lb.pressed.connect( func(): ui_action.emit("toggle_lang"))
	l_row.add_child(lb)
	box.add_child(l_row)

	var done: = _button(Settings.t("close"), Vector2(200, 52), 22)
	done.pressed.connect( func(): ui_action.emit("settings_close"))
	box.add_child(done)



func _build_dialogue() -> void :
	dialogue_layer = Control.new()
	dialogue_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	dialogue_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dialogue_layer)

	var p: = _panel(Color(0.05, 0.05, 0.06, 0.92))
	p.anchor_left = 0.5
	p.anchor_right = 0.5
	p.anchor_top = 1.0
	p.anchor_bottom = 1.0
	p.offset_left = -380.0
	p.offset_right = 380.0
	p.offset_top = -290.0
	p.offset_bottom = -150.0
	dialogue_layer.add_child(p)

	var v: = VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	p.add_child(v)
	dialogue_name = _label("", 22, Color(1.0, 0.84, 0.52))
	v.add_child(dialogue_name)
	dialogue_text = _label("", 21, Color(0.95, 0.92, 0.86))
	dialogue_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dialogue_text.custom_minimum_size = Vector2(700, 0)
	v.add_child(dialogue_text)

	var next: = _button(Settings.t("close"), Vector2(140, 46), 18)
	_btn["dialogue"] = next
	next.anchor_left = 0.5
	next.anchor_right = 0.5
	next.anchor_top = 1.0
	next.anchor_bottom = 1.0
	next.offset_left = -70.0
	next.offset_right = 70.0
	next.offset_top = -134.0
	next.offset_bottom = -88.0
	next.pressed.connect( func(): ui_action.emit("dialogue_close"))
	dialogue_layer.add_child(next)

func show_dialogue(npc_name: String, line: String) -> void :
	dialogue_name.text = npc_name
	dialogue_text.text = line
	dialogue_layer.visible = true

func set_dialogue_line(line: String) -> void :
	dialogue_text.text = line

func set_dialogue_button(text: String) -> void :
	if _btn.has("dialogue"):
		(_btn["dialogue"] as Button).text = text

func hide_dialogue() -> void :
	dialogue_layer.visible = false



func _build_death() -> void :
	death_layer = Control.new()
	death_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(death_layer)
	var shade: = ColorRect.new()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.1, 0.02, 0.02, 0.82)
	death_layer.add_child(shade)
	var box: = VBoxContainer.new()
	box.anchor_left = 0.5
	box.anchor_right = 0.5
	box.anchor_top = 0.5
	box.anchor_bottom = 0.5
	box.offset_left = -240.0
	box.offset_right = 240.0
	box.offset_top = -120.0
	box.offset_bottom = 120.0
	box.add_theme_constant_override("separation", 16)
	death_layer.add_child(box)
	var t: = _label(Settings.t("dead_title"), 40, Color(1.0, 0.72, 0.62))
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(t)
	var s: = _label(Settings.t("dead_sub"), 20)
	s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(s)
	var b: = _button(Settings.t("respawn"), Vector2(260, 54), 22)
	b.pressed.connect( func(): ui_action.emit("respawn"))
	box.add_child(b)

func _build_win() -> void :
	win_layer = Control.new()
	win_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(win_layer)
	var shade: = ColorRect.new()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.03, 0.05, 0.04, 0.86)
	win_layer.add_child(shade)
	var box: = VBoxContainer.new()
	box.anchor_left = 0.5
	box.anchor_right = 0.5
	box.anchor_top = 0.5
	box.anchor_bottom = 0.5
	box.offset_left = -280.0
	box.offset_right = 280.0
	box.offset_top = -140.0
	box.offset_bottom = 140.0
	box.add_theme_constant_override("separation", 16)
	win_layer.add_child(box)
	var t: = _label(Settings.t("won_title"), 38, Color(1.0, 0.88, 0.6))
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(t)
	var s: = _label(Settings.t("won_sub"), 20)
	s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	s.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(s)
	var b: = _button(Settings.t("keep_playing"), Vector2(280, 54), 22)
	b.pressed.connect( func(): ui_action.emit("win_close"))
	box.add_child(b)



func _build_coop() -> void :
	coop_layer = Control.new()
	coop_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(coop_layer)
	var shade: = ColorRect.new()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.02, 0.02, 0.03, 0.9)
	coop_layer.add_child(shade)

	var box: = VBoxContainer.new()
	box.anchor_left = 0.5
	box.anchor_right = 0.5
	box.anchor_top = 0.5
	box.anchor_bottom = 0.5
	box.offset_left = -280.0
	box.offset_right = 280.0
	box.offset_top = -190.0
	box.offset_bottom = 190.0
	box.add_theme_constant_override("separation", 14)
	coop_layer.add_child(box)

	var t: = _label(Settings.t("coop"), 34, Color(1.0, 0.88, 0.6))
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(t)
	var note: = _label(Settings.t("net_note"), 18, Color(0.9, 0.88, 0.82))
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(note)

	var host: = _button(Settings.t("host"), Vector2(360, 52), 22)
	host.pressed.connect( func(): ui_action.emit("coop_host"))
	box.add_child(host)

	var ip: = LineEdit.new()
	ip.placeholder_text = Settings.t("ip_hint")
	ip.text = "192.168.1."
	ip.custom_minimum_size = Vector2(360, 46)
	ip.add_theme_font_size_override("font_size", 20)
	if Settings.is_rtl():
		ip.layout_direction = Control.LAYOUT_DIRECTION_LTR
	box.add_child(ip)

	var join: = _button(Settings.t("join"), Vector2(360, 52), 22)
	join.pressed.connect( func(): ui_action.emit("coop_join:" + ip.text))
	box.add_child(join)

	var status: = _label("", 18, Color(0.95, 0.85, 0.55))
	status.name = "CoopStatus"
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(status)

	var back: = _button(Settings.t("back"), Vector2(200, 46), 20)
	back.pressed.connect( func(): ui_action.emit("coop_back"))
	box.add_child(back)

func set_coop_status(txt: String) -> void :
	var n: = coop_layer.find_child("CoopStatus", true, false)
	if n is Label:
		(n as Label).text = txt



func set_health(hp: float, max_hp: float) -> void :
	if hp_bar:
		hp_bar.max_value = max_hp
		hp_bar.value = hp

func set_stamina(s: float, max_s: float) -> void :
	if sp_bar:
		sp_bar.max_value = max_s
		sp_bar.value = s

func set_coins(c: int) -> void :
	if coins_label:
		coins_label.text = str(c) + " " + Settings.t("coins")

func set_quest(title: String, objective: String) -> void :
	if quest_title:
		quest_title.text = title
	if objective_label:
		objective_label.text = objective

func show_boss(v: bool) -> void :
	if boss_bar:
		boss_bar.visible = v

func set_boss_health(ratio: float) -> void :
	if boss_fill:
		boss_fill.size.x = 520.0 * clampf(ratio, 0.0, 1.0)

func toast(txt: String, seconds: = 2.6) -> void :
	if toast_label == null:
		return
	toast_label.text = txt
	toast_label.modulate.a = 1.0
	_toast_t = seconds

func _process(delta: float) -> void :
	if _toast_t > 0.0:
		_toast_t -= delta
		if _toast_t <= 0.0:
			var tw: = create_tween()
			tw.tween_property(toast_label, "modulate:a", 0.0, 0.5)
	if fps_label and Settings.show_fps:
		fps_label.text = str(Engine.get_frames_per_second()) + " FPS"
	elif fps_label:
		fps_label.text = ""
