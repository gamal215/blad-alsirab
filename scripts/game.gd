extends Node



const SAVE_PATH: = "user://sirrab_save.json"
const DAY_SECONDS: = 480.0

var world: World
var player: Player
var horse: Horse
var hud: HUD
var cam_rig: Node3D
var spring: SpringArm3D
var cam: Camera3D
var boss: Enemy = null

var state: = "menu"
var quest_stage: = 0
var raiders_killed: = 0
var _save_acc: = 0.0
var day_time: = 0.06

var _cam_yaw: = 0.0
var _cam_pitch: = -0.34
var _narration_len: = 0.0
var _intro_t: = 0.0
var _intro_line: = -1
var _intro_lines: Array = []
var _tts_used: = false
var _remote: = {}
var _sync_t: = 0.0
var _shots_mode: = false
var _photo_mode: = false
var _photo_i: = 0
var _photo_req: = -1
var _pos_mode: = false
var _pos_t: = 0.0
var _prev_menu: = "menu"
var _loading: = false
var _last_prog_ms: = 0
var _stuck_shown: = false

const INTRO_AR: = [
	"في زمنٍ نسيت فيه الأرضُ أسماءها، بقيتْ بلادُ السراب آخرَ ما يذكره الناس.", 
	"هناك، تحت شمسٍ لا تغيب، تقف بلدةُ الغدير خلف أسوارها، تحرس بئرًا لا ينضب.", 
	"وخارج الأسوار تسير قبائلُ الرمل، ويستيقظ في الأطلال شيءٌ أقدم من الذاكرة.", 
	"أنت سراج. لا تملك إلا سيفًا، وحصانًا، واسمًا لم يسمعه أحد بعد.", 
	"امشِ حتى نهاية الرمل، وستعرف لماذا اختاروك.", 
]
const INTRO_EN: = [
	"In a time when the land forgot its own names, the Mirage Lands were the last thing people remembered.", 
	"There, under a sun that never sets, the town of Al-Ghadeer stands behind its walls, guarding a well that never runs dry.", 
	"Beyond the walls the sand tribes walk, and in the ruins something older than memory is waking.", 
	"You are Siraj. You own nothing but a sword, a horse, and a name nobody has heard yet.", 
	"Walk to the end of the sand, and you will know why they chose you.", 
]

func _ready() -> void :
	process_mode = Node.PROCESS_MODE_ALWAYS
	if OS.has_feature("web"):
		var q: = str(JavaScriptBridge.eval("window.location.search", true))
		var qi: = q.find("shot=")
		if qi >= 0:
			var qt: = q.substr(qi + 5)
			var qe: = qt.find("&")
			if qe >= 0:
				qt = qt.substr(0, qe)
			_photo_req = int(qt)
		if q.find("pos=1") >= 0:
			_pos_mode = true
	for a in OS.get_cmdline_user_args():
		if a == "--shots":
			_shots_mode = true
		elif a == "--q0":
			Settings.quality = 0
		elif a == "--q2":
			Settings.quality = 2
	_build_camera()
	_build_hud()
	await _build_world()
	_build_npc_bodies()
	Net.peer_joined.connect(_on_peer_joined)
	Net.peer_left.connect(_on_peer_left)
	Net.state_changed.connect(_on_net_state)
	Net.net_error.connect(_on_net_error)
	if _photo_req >= 0:
		_photo_mode = true
		_photo_i = _photo_req
		call_deferred("_enter_photo")
	elif _shots_mode:
		call_deferred("_run_shots")
	elif "--nettest-host" in OS.get_cmdline_user_args():
		call_deferred("_nettest", true)
	elif "--nettest-client" in OS.get_cmdline_user_args():
		call_deferred("_nettest", false)
	elif "--autoplay" in OS.get_cmdline_user_args():
		call_deferred("_autoplay")
	else:
		hud.hide_loading()
		show_menu()



func _build_camera() -> void :
	cam_rig = Node3D.new()
	cam_rig.name = "CameraRig"
	add_child(cam_rig)
	spring = SpringArm3D.new()
	spring.name = "Spring"
	spring.spring_length = 5.9
	spring.margin = 0.35
	spring.collision_mask = 1
	spring.rotation.x = _cam_pitch
	cam_rig.add_child(spring)
	cam = Camera3D.new()
	cam.name = "Cam"
	cam.fov = 70.0
	cam.far = 320.0
	cam.current = true
	spring.add_child(cam)

func _build_hud() -> void :
	var layer: = CanvasLayer.new()
	layer.name = "UI"
	layer.layer = 10
	add_child(layer)
	hud = HUD.new()
	hud.name = "HUD"
	hud.process_mode = Node.PROCESS_MODE_ALWAYS
	layer.add_child(hud)
	hud.ui_action.connect(_on_ui_action)
	hud.process_mode = Node.PROCESS_MODE_ALWAYS

func _build_world() -> void :
	world = World.new()
	world.name = "World"
	add_child(world)
	hud.show_loading(Settings.t("loading_world"))
	_loading = true
	_last_prog_ms = Time.get_ticks_msec()
	await world.build_staged(Settings.quality, _on_world_progress)
	_loading = false
	hud.set_loading(1.0)
	await get_tree().process_frame

	player = Player.new()
	player.name = "Player"
	player.setup()
	player.position = world.player_spawn
	add_child(player)
	player.health_changed.connect(_on_health)
	player.stamina_changed.connect(_on_stamina)
	player.coins_changed.connect(_on_coins)
	player.died.connect(_on_player_died)
	player.mounted_changed.connect(_on_mounted)
	player.level_changed.connect( func(l): hud.toast(Settings.t("level") + " " + str(l), 2.0))

	horse = Horse.new()
	horse.name = "Horse"
	horse.build()
	horse.position = world.horse_spawn
	add_child(horse)
	horse.gallop_step.connect( func(): Audio.play_sfx("hoof", randf_range(0.85, 1.1), -18.0))

	_spawn_raiders()
	world.set_time(day_time)

func _spawn_raiders() -> void :
	for p in world.enemy_spawns:
		var e: = Enemy.new()
		e.name = "Raider"
		e.position = p
		add_child(e)
		e.setup("raider")
		e.target = player
		e.died.connect(_on_enemy_died)

func _spawn_boss() -> void :
	if boss != null:
		return
	boss = Enemy.new()
	boss.name = "SandPrince"
	boss.position = world.boss_spawn
	add_child(boss)
	boss.setup("boss")
	boss.target = player
	boss.died.connect(_on_boss_died)
	boss.shake_requested.connect(_on_shake)
	hud.toast(Settings.t("boss") + " " + ("استيقظ في الأطلال" if Settings.lang == "ar" else "has woken at the ruins"), 3.5)



func show_menu() -> void :
	state = "menu"
	get_tree().paused = false
	hud.hide_all()
	hud.menu_layer.visible = true
	player.set_frozen(true)
	hud.hud_layer.visible = false
	var has_save: = FileAccess.file_exists(SAVE_PATH)

	for c in hud.menu_layer.find_children("*", "Button", true, false):
		var b: = c as Button
		if b and b.text == Settings.t("continue_journey"):
			b.disabled = not has_save
			b.modulate.a = 1.0 if has_save else 0.45

func start_game(load_save: = false) -> void :
	hud.hide_all()
	hud.hud_layer.visible = true
	hud.hud_layer.modulate.a = 1.0
	spring.spring_length = 5.9
	player.set_frozen(true)
	if load_save:
		_load_game()
	else:
		quest_stage = 0
		raiders_killed = 0
		player.global_position = world.player_spawn
		player.hp = player.max_hp
		player.coins = 0
		hud.set_quest(Settings.t("quest1_title"), Settings.t("quest1_obj"))
	_start_intro()

func _start_intro() -> void :
	state = "intro"
	_intro_lines = INTRO_AR if Settings.is_rtl() else INTRO_EN
	_intro_t = 0.0
	_intro_line = -1
	hud.show_intro(_intro_lines)
	Audio.duck_music(true)
	if Audio.has_narration():
		_narration_len = Audio.narration_length()
		Audio.play_narration()
		_tts_used = false
	else:
		_narration_len = 5.0 * float(_intro_lines.size())
		_tts_used = true
	# The intro must never depend on the audio actually playing, and it must never
	# sit on a frozen screen for long: clamp whatever length we got to a sane window.
	if not is_finite(_narration_len) or _narration_len <= 0.5:
		_narration_len = 5.0 * float(_intro_lines.size())
	_narration_len = clampf(_narration_len, 4.0, 15.0)

func _advance_intro(delta: float) -> void :
	_intro_t += delta
	if _intro_t >= _narration_len:
		_end_intro()
		return

	var total: = 0.0
	for l in _intro_lines:
		total += float(str(l).length())
	var pos: = _intro_t / maxf(_narration_len, 0.01)
	var acc: = 0.0
	var idx: = _intro_lines.size() - 1
	for i in _intro_lines.size():
		acc += float(str(_intro_lines[i]).length()) / maxf(total, 1.0)
		if pos <= acc:
			idx = i
			break
	if idx != _intro_line:
		_intro_line = idx
		hud.set_intro_line(idx)
		if _tts_used:
			_speak(str(_intro_lines[idx]))

func _speak(text: String) -> void :
	if DisplayServer.get_name() == "headless":
		return
	var voices: = DisplayServer.tts_get_voices_for_language("ar")
	var vid: = ""
	if voices.size() > 0:
		vid = voices[0]
	DisplayServer.tts_stop()
	DisplayServer.tts_speak(text, vid, 90, 0.82, 0.9, 1)

func _end_intro() -> void :
	if state != "intro":
		return
	Audio.stop_narration()
	if _tts_used and DisplayServer.get_name() != "headless":
		DisplayServer.tts_stop()
	Audio.duck_music(false)
	hud.end_intro()
	state = "play"
	player.set_frozen(false)
	hud.toast(Settings.t("tutorial"), 4.0)

func _set_paused(v: bool) -> void :
	if v:
		state = "pause"
		get_tree().paused = true
		hud.pause_layer.visible = true
		hud.hud_layer.visible = true
	else:
		state = "play"
		get_tree().paused = false
		hud.pause_layer.visible = false



func _process(delta: float) -> void :
	_check_stuck()
	_keep_in_world()
	_update_interact_hint()
	if _pos_mode:
		_pos_t += delta
		if _pos_t > 0.12:
			_pos_t = 0.0
			var pp2: = player.global_position if player != null else Vector3.ZERO
			var cc2: = cam.global_position if cam != null else Vector3.ZERO
			JavaScriptBridge.eval("window.__g={x:%.2f,y:%.2f,z:%.2f,cx:%.2f,cy:%.2f,cz:%.2f,s:'%s'}" % [pp2.x, pp2.y, pp2.z, cc2.x, cc2.y, cc2.z, state])
	if _photo_mode:
		_photo_apply()
		_update_day(delta)
		return
	if state == "play":
		_apply_look()
		if not _shots_mode:
			_update_camera(delta)
		_update_quest()
		_update_day(delta)
		_update_sync(delta)
		_update_objective_compass()
	elif state == "intro":
		_advance_intro(delta)
		_update_camera(delta)
		_update_day(delta)
	elif state == "menu":
		_menu_camera(delta)
		_update_day(delta)
		if _shots_mode:
			pass

func _apply_look() -> void :
	var d: = hud.look
	if d.length() > 0.0001:
		_cam_yaw -= d.x
		_cam_pitch = clampf(_cam_pitch - d.y, -0.95, 0.45)
		spring.rotation.x = _cam_pitch
		hud.look = Vector2.ZERO
	player.cam_yaw = _cam_yaw
	player.move_input = hud.move_vec

func _update_camera(delta: float) -> void :
	var focus: = player.global_position + Vector3(0, 1.55, 0)
	if player.mounted and is_instance_valid(horse):
		focus = horse.global_position + Vector3(0, 2.1, 0)
	cam_rig.global_position = cam_rig.global_position.lerp(focus, clampf(delta * 9.0, 0.0, 1.0))
	cam_rig.rotation.y = _cam_yaw
	# When the spring arm is squeezed against a wall or the well, the camera ends up
	# inside the hero and his back fills the screen. Drop the body instead.
	if player != null and not player.mounted:
		var cam_d: = cam.global_position.distance_to(player.global_position + Vector3(0, 1.2, 0))
		player.humanoid.visible = cam_d > 1.7

func _menu_camera(delta: float) -> void :

	_cam_yaw += delta * 0.09
	var c: = Vector3(0, 16.0, 62.0)
	cam_rig.global_position = c
	cam_rig.rotation.y = _cam_yaw
	spring.spring_length = 26.0
	spring.rotation.x = -0.16

func _update_day(delta: float) -> void :
	day_time = fmod(day_time + delta / DAY_SECONDS, 1.0)
	world.set_time(day_time)

func _update_quest() -> void :
	if state == "play" and player != null:
		_save_acc += get_process_delta_time()
		if _save_acc > 20.0:
			_save_acc = 0.0
			_save_game()
	if boss != null and is_instance_valid(boss) and boss.alive:
		var d: = player.global_position.distance_to(boss.global_position)
		hud.show_boss(d < 42.0)
		hud.set_boss_health(boss.health_ratio())
	else:
		hud.show_boss(false)

func _update_objective_compass() -> void :
	var target: = Vector3.ZERO
	match quest_stage:
		0: target = world.gate_guard_pos
		1: target = _nearest_raider_pos()
		2: target = world.boss_spawn
		_: target = world.well_pos
	var dir: = target - player.global_position
	dir.y = 0.0
	hud.set_compass(_cam_yaw, Vector2(dir.x, dir.z).normalized() if dir.length() > 1.0 else Vector2.ZERO)
	var marks: Array = [
		{"pos": world.well_pos, "color": Color(0.98, 0.84, 0.44), "size": 4.0}, 
		{"pos": Vector3(world.oasis.x, 0.0, world.oasis.y), "color": Color(0.42, 0.78, 0.92), "size": 4.0}, 
	]
	if quest_stage >= 2:
		marks.append({"pos": world.boss_spawn, "color": Color(0.95, 0.32, 0.22), "size": 6.0})
	for e in get_tree().get_nodes_in_group("enemy"):
		var en2: = e as Enemy
		if en2 and en2.alive and not en2.is_boss:
			marks.append({"pos": en2.global_position, "color": Color(0.9, 0.36, 0.28), "size": 3.0})
	hud.set_minimap(player.global_position, _cam_yaw, marks)

func _nearest_raider_pos() -> Vector3:
	var best: = Vector3.ZERO
	var best_d: = 1000000000.0
	for e in get_tree().get_nodes_in_group("enemy"):
		var en: = e as Enemy
		if en == null or not en.alive or en.is_boss:
			continue
		var d: = player.global_position.distance_to(en.global_position)
		if d < best_d:
			best_d = d
			best = en.global_position
	if best_d > 100000000.0:
		return world.ruins_pos
	return best



func _input(event: InputEvent) -> void :
	if event is InputEventKey and event.pressed and not event.echo:
		var k: = event as InputEventKey
		match k.keycode:
			KEY_ESCAPE:
				if state == "play":
					_set_paused(true)
				elif state == "pause":
					_set_paused(false)
			KEY_SPACE:
				if state == "play":
					player.try_jump()
			KEY_J, KEY_CTRL:
				if state == "play":
					player.try_attack()
			KEY_K:
				if state == "play":
					player.try_dash()
			KEY_E:
				if state == "play":
					_do_interact()
			KEY_F:
				if state == "play":
					_do_mount()
			KEY_ENTER:
				if state == "intro":
					_end_intro()
			KEY_UP:
				if _photo_mode:
					_photo_step(1)
			KEY_DOWN:
				if _photo_mode:
					_photo_step(-1)
	# Touch or click anywhere ends the intro. On a phone the player is frozen here
	# with nothing to press, so any tap must move the game on.
	if state == "intro":
		if (event is InputEventScreenTouch and event.pressed) \
				or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
			_end_intro()

func _keyboard_move() -> void :
	if state != "play":
		return
	var v: = Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
		v.y += 1.0
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
		v.y -= 1.0
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		v.x -= 1.0
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		v.x += 1.0
	if v.length() > 0.1:
		hud.move_vec = v.normalized()
	elif hud._joy_touch == -1:
		hud.move_vec = Vector2.ZERO
	player.want_run = Input.is_physical_key_pressed(KEY_SHIFT) or hud.move_vec.length() > 0.92

func _physics_process(_delta: float) -> void :
	_keyboard_move()



func _on_ui_action(name: String) -> void :
	match name:
		"attack":
			if state == "play":
				player.try_attack()
		"jump":
			if state == "play":
				player.try_jump()
		"dash":
			if state == "play":
				player.try_dash()
		"mount":
			if state == "play":
				_do_mount()
		"interact":
			if state == "play":
				_do_interact()
		"pause":
			if state == "play":
				_set_paused(true)
		"menu_new":
			start_game(false)
		"menu_continue":
			start_game(true)
		"menu_coop":
			hud.hide_all()
			hud.coop_layer.visible = true
			_prev_menu = "coop"
		"menu_settings":
			hud.settings_layer.visible = true
		"menu_quit":
			_quit()
		"toggle_lang":
			Settings.set_lang("en" if Settings.lang == "ar" else "ar")
			_refresh_texts()
		"skip_intro":
			if state == "intro":
				_end_intro()
		"pause_resume":
			_set_paused(false)
		"pause_settings":
			hud.settings_layer.visible = true
		"pause_menu":
			_set_paused(false)
			_save_game()
			show_menu()
		"settings_close":
			hud.settings_layer.visible = false
		"dialogue_close":
			hud.hide_dialogue()
			_on_dialogue_closed()
		"respawn":
			_respawn()
		"win_close":
			hud.win_layer.visible = false
			state = "play"
			get_tree().paused = false
		"coop_host":
			_start_host()
		"coop_back":
			show_menu()
		_:
			if name.begins_with("set_fps_"):
				Settings.set_fps(int(name.substr(8)))
				hud.toast(Settings.t("frame_cap") + ": " + name.substr(8), 1.6)
			elif name.begins_with("set_quality_"):
				var q: = int(name.substr(12))
				Settings.set_quality(q)
				hud.toast(Settings.t("quality") + ": " + ["منخفضة", "متوسطة", "عالية"][q], 2.0)
			elif name.begins_with("coop_join:"):
				_start_join(name.substr(10))

func _refresh_texts() -> void :

	var layer: = get_node_or_null("UI")
	if layer:
		var old: = hud
		hud = HUD.new()
		hud.process_mode = Node.PROCESS_MODE_ALWAYS
		layer.add_child(hud)
		hud.ui_action.connect(_on_ui_action)
		old.queue_free()
		hud.hide_all()
		match state:
			"menu":
				show_menu()
			"play", "pause":
				hud.hud_layer.visible = true
				if state == "pause":
					hud.pause_layer.visible = true
			"intro":
				hud.hud_layer.visible = true
				hud.intro_layer.visible = true
		hud.set_health(player.hp, player.max_hp)
		hud.set_stamina(player.stamina, player.max_stamina)
		hud.set_coins(player.coins)

func _do_mount() -> void :
	if player.mounted:
		player.dismount()
		hud.toast(Settings.t("mount"), 1.2)
		return
	if is_instance_valid(horse) and player.global_position.distance_to(horse.global_position) < 6.0:
		player.mount(horse)
	else:
		hud.toast(Settings.t("mount_hint"), 2.0)

func _do_interact() -> void :

	if _inside:
		if player.global_position.distance_to(world.interior_exit) < 2.8:
			_leave_house()
			return
	elif player.mounted:
		for dr in world.doors:
			if player.global_position.distance_to(dr["pos"]) < 2.6:
				hud.toast("انزل من الحصان الأول" if Settings.is_rtl() else "Get off the horse first", 2.0)
				return
	else:
		for dr in world.doors:
			if player.global_position.distance_to(dr["pos"]) < 2.6:
				_enter_house(dr)
				return

	var best: Dictionary = {}
	var best_d: = 5.0
	for n in world.npcs:
		var p: Vector3 = n["pos"]
		var d: = player.global_position.distance_to(p)
		if d < best_d:
			best_d = d
			best = n
	if not best.is_empty():
		_talk_lines = _npc_lines(best)
		_talk_i = 0
		hud.show_dialogue(str(best["name"]), String(_talk_lines[0]))
		hud.set_dialogue_button("التالي" if _talk_lines.size() > 1 else Settings.t("close"))
		player.set_frozen(true)
		_dialogue_open = true
		return
	if player.global_position.distance_to(horse.global_position) < 6.0:
		_do_mount()

var _inside: = false
var _door_back: = Vector3.ZERO

func _enter_house(dr: Dictionary) -> void :
	_door_back = dr["pos"]
	_inside = true
	# a 5.9 m arm sits outside the room through the doorway, so pull the camera in
	spring.spring_length = 3.6
	player.global_position = world.interior_spawn
	cam_rig.global_position = player.global_position + Vector3(0, 1.55, 0)
	hud.toast(String(dr.get("name", "البيت")) if Settings.is_rtl() else "Inside", 2.0)

func _leave_house() -> void :
	_inside = false
	spring.spring_length = 5.9
	player.global_position = _door_back + Vector3(0, 1.2, 0)
	cam_rig.global_position = player.global_position + Vector3(0, 1.55, 0)
	hud.toast("رجعت للساحة" if Settings.is_rtl() else "Back outside", 2.0)

var _dialogue_open: = false

func _on_dialogue_closed() -> void :
	if not _dialogue_open:
		return
	_talk_i += 1
	if _talk_i < _talk_lines.size():
		hud.set_dialogue_line(String(_talk_lines[_talk_i]))
		hud.set_dialogue_button("التالي" if _talk_i < _talk_lines.size() - 1 else Settings.t("close"))
		return
	_dialogue_open = false
	player.set_frozen(false)
	if quest_stage == 0:
		quest_stage = 1
		hud.set_quest(Settings.t("quest1_title"), Settings.t("quest2_obj"))
		hud.toast(Settings.t("quest2_obj"), 3.0)
		_save_game()



func _on_health(hp: float, max_hp: float) -> void :
	hud.set_health(hp, max_hp)

func _on_stamina(s: float, max_s: float) -> void :
	hud.set_stamina(s, max_s)

func _on_coins(c: int) -> void :
	hud.set_coins(c)

func _on_mounted(v: bool) -> void :
	if v:
		hud.toast(Settings.t("mount"), 1.4)

func _on_shake(amount: float) -> void :
	var tw: = create_tween()
	tw.tween_method( func(v: float): spring.rotation.z = v, amount * 0.12, 0.0, 0.5)

func _on_enemy_died(e: Enemy) -> void :
	if e.is_boss:
		return
	player.add_coins(e.reward)
	player.add_xp(28)
	if quest_stage == 1:
		raiders_killed += 1
		hud.toast(("قُطّاع الرمل: " if Settings.is_rtl() else "Raiders: ") + str(raiders_killed) + " / 5", 2.2)
		hud.set_quest(Settings.t("quest1_title"), Settings.t("quest2_obj") + " — " + str(raiders_killed) + "/5")
		_save_game()
		if raiders_killed >= 5:
			quest_stage = 2
			hud.set_quest(Settings.t("quest1_title"), Settings.t("quest3_obj"))
			hud.toast(Settings.t("quest3_obj"), 3.5)
			_spawn_boss()

func _on_boss_died(_e: Enemy) -> void :
	quest_stage = 3
	player.add_coins(240)
	player.add_xp(320)
	hud.set_quest(Settings.t("quest1_title"), Settings.t("quest_done"))
	hud.show_boss(false)
	_save_game()
	state = "win"
	get_tree().paused = true
	hud.win_layer.visible = true
	hud.hud_layer.visible = true

func _on_player_died() -> void :
	state = "dead"
	player.set_frozen(true)
	hud.death_layer.visible = true
	hud.hud_layer.visible = true

func _respawn() -> void :
	hud.death_layer.visible = false
	player.respawn_at(world.well_pos + Vector3(0, 1.6, 4.0))
	player.set_frozen(false)
	state = "play"
	get_tree().paused = false



func _notification(what: int) -> void :
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if state == "play" and player != null and is_instance_valid(player):
			_save_game()

func _save_game() -> void :
	var f: = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		return
	var sp: = _door_back if _inside else player.global_position
	var d: = {
		"pos": [sp.x, sp.y, sp.z], 
		"hp": player.hp, "coins": player.coins, "level": player.level, "xp": player.xp, 
		"quest": quest_stage, "killed": raiders_killed, "day": day_time, 
	}
	f.store_string(JSON.stringify(d))
	f.close()

func _load_game() -> void :
	if not FileAccess.file_exists(SAVE_PATH):
		quest_stage = 0
		return
	var f: = FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var d = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(d) != TYPE_DICTIONARY:
		return
	var p: Array = d.get("pos", [0, 2, 8])
	player.global_position = Vector3(float(p[0]), float(p[1]) + 0.2, float(p[2]))
	player.hp = float(d.get("hp", 100.0))
	player.coins = int(d.get("coins", 0))
	player.level = int(d.get("level", 1))
	player.xp = int(d.get("xp", 0))
	quest_stage = int(d.get("quest", 0))
	raiders_killed = int(d.get("killed", 0))
	day_time = float(d.get("day", 0.26))
	hud.set_health(player.hp, player.max_hp)
	hud.set_coins(player.coins)
	match quest_stage:
		0: hud.set_quest(Settings.t("quest1_title"), Settings.t("quest1_obj"))
		1: hud.set_quest(Settings.t("quest1_title"), Settings.t("quest2_obj") + " — " + str(raiders_killed) + "/5")
		2:
			hud.set_quest(Settings.t("quest1_title"), Settings.t("quest3_obj"))
			_spawn_boss()
		_: hud.set_quest(Settings.t("quest1_title"), Settings.t("quest_done"))

func _quit() -> void :
	_save_game()
	get_tree().quit()



func _start_host() -> void :
	if Net.host_game():
		hud.hide_all()
		hud.hud_layer.visible = true
		hud.toast(Settings.t("net_wait"), 3.0)
		start_game(false)
	else:
		hud.set_coop_status(Settings.t("net_fail"))

func _start_join(ip: String) -> void :
	if Net.join_game(ip.strip_edges()):
		hud.set_coop_status(Settings.t("loading"))
		hud.hide_all()
		hud.hud_layer.visible = true
		start_game(false)
	else:
		hud.set_coop_status(Settings.t("net_fail"))

func _on_net_state(s: String) -> void :
	match s:
		"connected":
			hud.toast(("اتصلت بالعالم المشترك" if Settings.is_rtl() else "Joined the shared world"), 2.5)
		"hosting":
			hud.toast(("العالم مفتوح — في انتظار لاعب" if Settings.is_rtl() else "World open — waiting for a player"), 3.0)
		"error", "offline":
			if Net.is_online():
				hud.toast(Settings.t("net_fail"), 2.5)

func _on_net_error(reason: String) -> void :
	hud.toast(Settings.t("net_fail") + " (" + reason + ")", 3.0)

func _on_peer_joined(id: int) -> void :
	_ensure_remote(id)
	if Net.is_host:
		for p in multiplayer.get_peers():
			_ensure_remote(p)

func _on_peer_left(id: int) -> void :
	if _remote.has(id):
		var node = _remote[id]
		if is_instance_valid(node):
			node.queue_free()
		_remote.erase(id)

func _ensure_remote(id: int) -> void :
	if id == multiplayer.get_unique_id():
		return
	if _remote.has(id) and is_instance_valid(_remote[id]):
		return
	var h: = Humanoid.new()
	h.name = "Peer" + str(id)
	var hue: = float(id % 5) / 5.0
	h.cloth = Color.from_hsv(hue, 0.45, 0.55)
	h.cloak_color = Color.from_hsv(fmod(hue + 0.4, 1.0), 0.55, 0.45)
	h.accent = Color(0.85, 0.75, 0.45)
	h.build()
	h.position = player.position + Vector3(1.6, 0.0, 1.6)
	add_child(h)
	_remote[id] = h
	hud.toast(("لاعب انضم" if Settings.is_rtl() else "A player joined"), 2.0)

func _update_sync(delta: float) -> void :
	if not Net.is_online():
		return
	_sync_t -= delta
	if _sync_t > 0.0:
		return
	_sync_t = 0.07
	var yaw: = player.humanoid.rotation.y + player.rotation.y if player.humanoid else 0.0
	if Net.is_host:
		rpc("net_client_state", player.global_position, yaw, player.anim_state(), player.mounted)
	else:
		rpc_id(1, "net_client_state", player.global_position, yaw, player.anim_state(), player.mounted)

@rpc("any_peer", "call_remote", "unreliable")
func net_client_state(pos: Vector3, yaw: float, walk: float, mounted: bool) -> void :
	var sender: = multiplayer.get_remote_sender_id()
	_apply_remote(sender, pos, yaw, walk, mounted)
	if Net.is_host:
		for id in multiplayer.get_peers():
			if id != sender:
				rpc_id(id, "net_relay_state", sender, pos, yaw, walk, mounted)

@rpc("authority", "call_remote", "unreliable")
func net_relay_state(id: int, pos: Vector3, yaw: float, walk: float, mounted: bool) -> void :
	_apply_remote(id, pos, yaw, walk, mounted)

func _apply_remote(id: int, pos: Vector3, yaw: float, walk: float, _mounted: bool) -> void :
	if id == multiplayer.get_unique_id():
		return
	if not _remote.has(id) or not is_instance_valid(_remote[id]):
		_ensure_remote(id)
	var h = _remote.get(id)
	if h == null:
		return
	h.global_position = h.global_position.lerp(pos, 0.55)
	h.rotation.y = lerp_angle(h.rotation.y, yaw, 0.5)
	h.walk_amount = walk



func _build_npc_bodies() -> void :


	var palette: = [
		Color(0.42, 0.19, 0.16), Color(0.2, 0.31, 0.24), Color(0.17, 0.22, 0.34), 
		Color(0.45, 0.35, 0.2), Color(0.3, 0.2, 0.3), Color(0.16, 0.3, 0.32), 
		Color(0.38, 0.26, 0.18), Color(0.28, 0.29, 0.31), Color(0.5, 0.44, 0.33), 
	]
	var accents: = [Color(0.8, 0.7, 0.45), Color(0.72, 0.66, 0.55), Color(0.85, 0.72, 0.5)]
	var ni: = 0
	for n in world.npcs:
		var h: = Humanoid.new()
		h.name = "Townsperson"
		h.cloth = palette[ni % palette.size()]
		h.cloak_color = h.cloth.darkened(0.35)
		h.body_scale = 0.94 + 0.05 * float(ni % 3)
		h.has_cloak = ni % 3 != 1
		h.accent = accents[ni % accents.size()]
		ni += 1
		h.skin = Color(0.62, 0.44, 0.31)
		h.has_sword = false
		h.build()
		var p: Vector3 = n["pos"]
		h.position = Vector3(p.x, p.y, p.z)
		h.rotation.y = float(n.get("yaw", 0.0))
		add_child(h)
		_bake_person(h)
		n["body"] = h




func _bake_person(h: Humanoid) -> void :
	var buckets: = {}
	var victims: Array = []
	var stack: Array = [h]
	var inv: = h.transform.affine_inverse()
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		for c in node.get_children():
			if c is MeshInstance3D:
				var mi: = c as MeshInstance3D
				if mi.mesh == null or mi.material_override == null:
					continue
				var key: = str(mi.material_override.get_instance_id())
				if not buckets.has(key):
					buckets[key] = {"mat": mi.material_override, "items": []}
				buckets[key]["items"].append([mi.mesh, inv * mi.global_transform])
				victims.append(mi)
			else:
				stack.append(c)
	for v in victims:
		if v.get_parent() != null:
			v.get_parent().remove_child(v)
	for key in buckets:
		var b: Dictionary = buckets[key]
		var st: = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for it in b["items"]:
			st.append_from(it[0], 0, it[1])
		var m: = MeshInstance3D.new()
		m.name = "Baked"
		m.mesh = st.commit()
		m.material_override = b["mat"]
		h.add_child(m)
	h.set_process(false)



func _report_perf() -> void :

	var t0: = Time.get_ticks_usec()
	for i in 20:
		await get_tree().process_frame
	var ms: = float(Time.get_ticks_usec() - t0) / 20.0 / 1000.0
	print("PERF q=", Settings.quality, 
		" draw_calls=", int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)), 
		" draws_perf=", int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)), 
		" primitives=", int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)), 
		" objects=", int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)), 
		" nodes=", int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), 
		" sw_render_ms_per_frame=", snappedf(ms, 0.1))
	var heavy: = []
	for n in get_tree().root.find_children("*", "MultiMeshInstance3D", true, false):
		var mmi: = n as MultiMeshInstance3D
		if mmi.multimesh == null or mmi.multimesh.mesh == null:
			continue
		heavy.append([mmi.multimesh.mesh.get_faces().size() / 3 * mmi.multimesh.instance_count, mmi.name])
	for n in get_tree().root.find_children("*", "MeshInstance3D", true, false):
		var mi: = n as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		heavy.append([mi.mesh.get_faces().size() / 3, mi.name])
	heavy.sort_custom( func(a, b): return a[0] > b[0])
	var visible_by_name: = {}
	for n in get_tree().root.find_children("*", "MultiMeshInstance3D", true, false):
		var mm2: = n as MultiMeshInstance3D
		if mm2 == null or not mm2.is_visible_in_tree():
			continue
		var nm2: String = str(mm2.name).rstrip("0123456789")
		visible_by_name[nm2] = int(visible_by_name.get(nm2, 0)) + 1
	for n in get_tree().root.find_children("*", "MeshInstance3D", true, false):
		var mi2: = n as MeshInstance3D
		if mi2 == null or not mi2.is_visible_in_tree():
			continue
		var nm: String = str(mi2.name).rstrip("0123456789_")
		if nm.begins_with("@"):
			nm = "anon_in_" + str(mi2.get_parent().name)
		visible_by_name[nm] = int(visible_by_name.get(nm, 0)) + 1
	var pairs: = []
	for k in visible_by_name:
		pairs.append([visible_by_name[k], k])
	pairs.sort_custom( func(a, b): return a[0] > b[0])
	var shown: = 0
	for n in get_tree().root.find_children("*", "Node3D", true, false):
		if shown >= 3:
			break
		if not str(n.name).begins_with("@Node3D@"):
			continue
		var kids: = n.find_children("*", "MeshInstance3D", true, false)
		if kids.size() < 10:
			continue
		shown += 1
		var k0: = kids[0] as MeshInstance3D
		print("GROUP14 ", n.name, " pos=", str(n.global_position.snapped(Vector3.ONE * 0.1)), 
			" parent=", n.get_parent().name, " meshes=", kids.size(), 
			" override=", k0.material_override, " active=", k0.get_active_material(0), 
			" vis=", k0.is_visible_in_tree())
	var bl: = "NODES_BY_NAME total="
	var tot: = 0
	for p in pairs:
		tot += int(p[0])
	bl += str(tot) + " "
	for i in mini(18, pairs.size()):
		bl += "%s:%d " % [pairs[i][1], pairs[i][0]]
	print(bl)
	var line: = "HEAVY "
	for i in mini(10, heavy.size()):
		line += "%s=%d " % [heavy[i][1], heavy[i][0]]
	print(line)

func _list_at(p: Vector3) -> void :
	var hits: = []
	for n in get_tree().root.find_children("*", "MeshInstance3D", true, false):
		var mi: = n as MeshInstance3D
		if mi == null or mi.mesh == null or not mi.is_visible_in_tree():
			continue
		var aabb: AABB = mi.global_transform * mi.get_aabb()
		if aabb.has_point(p):
			var col: = "?"
			if mi.material_override is StandardMaterial3D:
				col = str((mi.material_override as StandardMaterial3D).albedo_color)
			hits.append("%s<%s> %s size=%s" % [mi.name, mi.get_parent().name, col, str(aabb.size.snapped(Vector3.ONE * 0.1))])
	print("AT_POINT ", hits.size())
	for h in hits:
		print("   ", h)


func _mat_of(mi: GeometryInstance3D) -> Material:
	if mi.material_override != null:
		return mi.material_override
	var mm: = mi as MeshInstance3D
	if mm != null and mm.mesh != null and mm.mesh.get_surface_count() > 0:
		return mm.mesh.surface_get_material(0)
	return null

func _sweep_materials() -> void :


	var bad: = []
	var total: = 0
	var nodes: = get_tree().root.find_children("*", "GeometryInstance3D", true, false)
	for n in nodes:
		var mi: = n as GeometryInstance3D
		if mi == null:
			continue
		var mesh: Mesh = null
		if mi is MeshInstance3D:
			mesh = (mi as MeshInstance3D).mesh
		elif mi is MultiMeshInstance3D:
			var mmi: = mi as MultiMeshInstance3D
			if mmi.multimesh != null:
				mesh = mmi.multimesh.mesh
		if mesh == null:
			continue
		total += 1
		var m: = _mat_of(mi)
		var label: = "%s<-%s>" % [mi.name, mi.get_parent().name]
		if m == null:
			bad.append([label, "NO MATERIAL", "-"])
			continue
		if m is StandardMaterial3D:
			var sm: = m as StandardMaterial3D
			if sm.albedo_texture != null:
				var rp: = sm.albedo_texture.resource_path
				if rp == "":
					bad.append([label, "texture without path", "-"])
				elif not FileAccess.file_exists(rp):
					bad.append([label, "texture file missing", rp])
			else:


				var vc: = false
				for s in mesh.get_surface_count():
					var arr: = mesh.surface_get_arrays(s)
					if arr.size() > Mesh.ARRAY_COLOR and arr[Mesh.ARRAY_COLOR] != null:
						vc = true
						break
				if vc:
					bad.append([label, "vertex colours, flat albedo", str(sm.albedo_color)])
		elif m is ShaderMaterial:
			var rp2: = (m as ShaderMaterial).shader.resource_path if (m as ShaderMaterial).shader != null else ""
			bad.append([label, "SHADER (no texture)", rp2])
	print("SWEEP meshes=", total, " flagged=", bad.size())
	for b in bad:
		print("SWEEP | ", b[0], " | ", b[1], " | ", b[2])


func _what_at_screen(r: Rect2) -> void :
	var hits: = []
	for n in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		var mi: = n as GeometryInstance3D
		if mi == null or not mi.is_visible_in_tree():
			continue
		var sp: = cam.unproject_position(mi.global_position)
		if not r.has_point(sp):
			continue
		var m: = _mat_of(mi)
		var desc: = "NONE"
		if m != null:
			desc = m.get_class()
			if m is StandardMaterial3D:
				desc += " alb=" + str((m as StandardMaterial3D).albedo_color) + " tex=" + str((m as StandardMaterial3D).albedo_texture != null)
			elif m is ShaderMaterial:
				desc += " " + str((m as ShaderMaterial).shader.resource_path)
		hits.append("%s<%s> %s pos=%s" % [mi.name, mi.get_parent().name, desc, str(mi.global_position.snapped(Vector3.ONE * 0.1))])
	print("SCREEN ", r, " hits=", hits.size())
	for h in hits:
		print("  S| ", h)

func _probe_pixel(sp: Vector2) -> void :
	var o: = cam.project_ray_origin(sp)
	var d: = cam.project_ray_normal(sp)
	var best_t: = 1000000000.0
	var best_name: = ""
	var hits: Array = []
	for n in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		var mi: = n as GeometryInstance3D
		var msh: Mesh = null
		if mi is MeshInstance3D:
			msh = (mi as MeshInstance3D).mesh
		elif mi is MultiMeshInstance3D and (mi as MultiMeshInstance3D).multimesh != null:
			msh = (mi as MultiMeshInstance3D).multimesh.mesh
		if mi == null or not mi.is_visible_in_tree() or msh == null:
			continue
		if String(mi.name) == "Skirt":
			continue
		var aabb: AABB = mi.global_transform * mi.get_aabb()
		if aabb.has_point(o):
			continue
		var hit = aabb.intersects_ray(o, d)
		if hit != null:
			var t: float = o.distance_to(hit)
			hits.append([t, str(mi.name) + "<-" + str(mi.get_parent().name)])
			if t < best_t:
				best_t = t
				best_name = str(mi.name) + "<-" + str(mi.get_parent().name)
	var p: Vector3 = (o + d * best_t) if best_t < 100000000.0 else (o + d * 30.0)
	hits.sort_custom( func(x, y): return x[0] < y[0])
	var top: = []
	for i in mini(3, hits.size()):
		top.append("%s@%.0fm" % [hits[i][1], hits[i][0]])
	print("PIXEL ", sp, " -> ", str(p.snapped(Vector3.ONE * 0.1)), " dist=", snappedf(best_t, 0.1), " hit=", best_name, " top=", top)
	_probe_near(p, 2.5)

func _probe_ui(r: Rect2) -> void :
	for c in hud.hud_layer.find_children("*", "Control", true, false):
		var ctrl: = c as Control
		if ctrl == null or not ctrl.visible:
			continue
		if ctrl.get_global_rect().intersects(r):
			var txt: = ""
			if ctrl is Label:
				txt = (ctrl as Label).text
			print("UINODE ", ctrl.name, " rect=", ctrl.get_global_rect(), " text=", txt)

func _probe_near(p: Vector3, rad: float) -> void :
	var hits: = []
	for n in get_tree().root.find_children("*", "MeshInstance3D", true, false):
		var mi: = n as MeshInstance3D
		if mi == null or not mi.is_visible_in_tree():
			continue
		var aabb: AABB = mi.global_transform * mi.get_aabb()
		if aabb.get_center().distance_to(p) > rad and not aabb.has_point(p):
			continue
		var mat: = "own"
		if mi.material_override is StandardMaterial3D:
			mat = str((mi.material_override as StandardMaterial3D).albedo_color)
		elif mi.material_override is ShaderMaterial:
			mat = "shader"
		var tris: = 0
		if mi.mesh != null:
			tris = mi.mesh.get_faces().size() / 3
		hits.append("%s parent=%s mat=%s tris=%d centre=%s" % [mi.name, mi.get_parent().name, mat, tris, str(aabb.get_center().snapped(Vector3.ONE * 0.1))])
	print("PROBENEAR ", hits.size())
	for h in hits:
		print("  ", h)

func _probe_rect(r: Rect2) -> void :

	var hits: = []
	for n in get_tree().root.find_children("*", "MeshInstance3D", true, false):
		var mi: = n as MeshInstance3D
		if mi == null or not mi.is_visible_in_tree():
			continue
		if cam.is_position_behind(mi.global_position):
			continue
		var sp: = cam.unproject_position(mi.global_position)
		if not r.has_point(sp):
			continue
		var alb: = "?"
		var mm: = mi.material_override
		if mm is StandardMaterial3D:
			alb = str((mm as StandardMaterial3D).albedo_color)
		elif mm is ShaderMaterial:
			alb = "shader"
		elif mm == null:
			alb = "own"
		hits.append("%s [%s] mat=%s pos=%s" % [mi.name, mi.get_parent().name, alb, str(mi.global_position.snapped(Vector3.ONE * 0.1))])
	print("PROBE ", hits.size())
	for h in hits:
		print("  ", h)

func _enter_photo() -> void :
	state = "play"
	hud.hide_loading()
	hud.hide_all()
	player.set_frozen(true)
	_photo_apply()
	print("PHOTO spot ", _photo_i, " ", _photo_spots()[_photo_i]["n"])

func _photo_spots() -> Array:
	var pp: = player.global_position
	var fwd: = -player.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var pw: = Vector3(-17.0, 0.0, -4.0)
	var pn: = Vector3(3.5, 0.0, -4.0)
	return [
		{"n": "10_area", "eye": Vector3(2.0, 5.5, 18.0), "at": Vector3(0.0, 1.2, -3.0)}, 
		{"n": "20_well", "eye": Vector3(4.2, 2.2, 5.6), "at": Vector3(0.0, 1.0, 0.0)}, 
		{"n": "21_palm", "eye": pw + Vector3(4.6, 2.6, 4.6), "at": pw + Vector3(0.0, 3.6, 0.0)}, 
		{"n": "22_npc", "eye": pn + Vector3(2.0, 1.6, 2.4), "at": pn + Vector3(0.0, 1.05, 0.0)}, 
		{"n": "30_hero", "eye": pp - fwd * 2.5 + Vector3(0.0, 1.4, 0.0), "at": pp + Vector3(0.0, 1.12, 0.0)}, 
	]

func _photo_apply() -> void :
	var spots: = _photo_spots()
	_photo_i = clampi(_photo_i, 0, spots.size() - 1)
	var s: Dictionary = spots[_photo_i]
	spring.spring_length = 0.0
	spring.rotation = Vector3.ZERO
	cam_rig.global_position = s["eye"]
	cam_rig.look_at(s["at"], Vector3.UP)

func _photo_step(d: int) -> void :
	var spots: = _photo_spots()
	_photo_i = wrapi(_photo_i + d, 0, spots.size())
	_photo_apply()
	print("PHOTO spot ", _photo_i, " ", spots[_photo_i]["n"])


func _run_shots() -> void :
	state = "play"
	hud.hide_all()
	player.set_frozen(true)
	await get_tree().process_frame
	await get_tree().process_frame
	var dir: = "user://shots"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var shots: Array = []
	var pp: = player.global_position
	shots.append({"n": "20_wide", "eye": pp + Vector3(0.0, 1.55, 2.6), "at": pp + Vector3(0.0, 1.1, 0.0)})
	shots.append({"n": "21_well", "eye": Vector3(0.6, 1.75, 4.8), "at": Vector3(0.0, 1.05, 0.0)})
	var palm: Variant = _first_palm()
	if palm != null:
		var pv: Vector3 = palm
		shots.append({"n": "22_palm", "eye": pv + Vector3(2.9, 1.7, 2.9), "at": pv + Vector3(0.0, 2.7, 0.0)})
	if world.npcs.size() > 0:
		var np: Vector3 = world.npcs[0]["pos"]
		shots.append({"n": "23_npc", "eye": np + Vector3(1.5, 1.45, 1.9), "at": np + Vector3(0.0, 1.0, 0.0)})
	for s in shots:
		cam_rig.global_position = s["eye"]
		spring.spring_length = 0.0
		cam_rig.look_at(s["at"], Vector3.UP)
		spring.rotation.x = 0.0
		for i in 6:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img: = get_viewport().get_texture().get_image()
		var path: = ProjectSettings.globalize_path(dir + "/" + str(s["n"]) + ".png")
		img.save_png(path)
		print("SHOT ", path)


func _first_palm() -> Variant:
	for n in world.find_children("*", "MultiMeshInstance3D", true, false):
		var mm: = n as MultiMeshInstance3D
		if mm == null or mm.multimesh == null or mm.multimesh.instance_count <= 0:
			continue
		if str(mm.name).begins_with("KitPalms"):
			return mm.multimesh.get_instance_transform(0).origin + mm.global_position
	return null


func height_at_public(x: float, z: float) -> float:
	return world.height_at(x, z) + 0.2



func _nettest(as_host: bool) -> void :


	state = "play"
	hud.hide_all()
	player.set_frozen(true)
	await get_tree().process_frame
	if as_host:
		print("NETTEST host: ", Net.host_game())
	else:
		print("NETTEST client: ", Net.join_game("127.0.0.1"))
	var waited: = 0.0
	while waited < 9.0:
		await get_tree().create_timer(0.25).timeout
		waited += 0.25
		if Net.is_online() and _remote.size() > 0:
			break
	print("NETTEST state=", Net.state, " backend=", Net.active_backend_name(), " my_id=", multiplayer.get_unique_id(), " peers=", multiplayer.get_peers(), " remotes=", _remote.size())
	for id in _remote:
		var h = _remote[id]
		if is_instance_valid(h):
			print("NETTEST remote ", id, " at ", h.global_position)
	print("NETTEST done ", "HOST" if as_host else "CLIENT")
	get_tree().quit()

func _autoplay() -> void :

	state = "play"
	hud.hide_all()
	hud.hud_layer.visible = true
	player.set_frozen(false)
	quest_stage = 0
	print("AUTOPLAY start hp=", player.hp, " pos=", player.global_position)
	await get_tree().create_timer(0.6).timeout

	player.global_position = world.gate_guard_pos + Vector3(1.5, 1.2, 1.0)
	await get_tree().create_timer(0.3).timeout
	_do_interact()
	await get_tree().create_timer(0.2).timeout
	print("AUTOPLAY dialogue_open=", _dialogue_open, " stage=", quest_stage, " lines=", _talk_lines.size())
	var talk_loops: = 0
	while _dialogue_open and talk_loops < 8:
		_on_dialogue_closed()
		talk_loops += 1
		await get_tree().create_timer(0.1).timeout
	print("AUTOPLAY after talk stage=", quest_stage, " closed=", not _dialogue_open)

	var enemies: = get_tree().get_nodes_in_group("enemy")
	print("AUTOPLAY raiders=", enemies.size())
	if enemies.size() > 0:
		var e: Enemy = enemies[0]
		player.global_position = e.global_position + Vector3(0, 1.2, 1.8)
		await get_tree().create_timer(0.2).timeout
		for i in 6:
			player.try_attack()
			await get_tree().create_timer(0.6).timeout
			if not is_instance_valid(e) or not e.alive:
				break
		if is_instance_valid(e):
			print("AUTOPLAY raider hp=", e.hp, " alive=", e.alive)
		else:
			print("AUTOPLAY raider destroyed (killed by 3 sword hits)")
		print("AUTOPLAY quest stage=", quest_stage, " killed=", raiders_killed, " coins=", player.coins, " objective=", hud.objective_label.text)

	player.global_position = world.horse_spawn + Vector3(0, 1.0, 1.5)
	await get_tree().create_timer(0.3).timeout
	_do_mount()
	await get_tree().create_timer(0.3).timeout
	print("AUTOPLAY mounted=", player.mounted)

	hud.move_vec = Vector2(0, 1)
	player.want_run = true
	await get_tree().create_timer(1.2).timeout
	print("AUTOPLAY horse moved to ", horse.global_position, " player at ", player.global_position)
	hud.move_vec = Vector2.ZERO

	quest_stage = 2
	_spawn_boss()
	await get_tree().create_timer(0.3).timeout
	print("AUTOPLAY boss hp=", boss.hp, " at ", boss.global_position)
	boss.take_damage(700.0, player)
	await get_tree().create_timer(0.6).timeout
	print("AUTOPLAY boss alive=", boss.alive, " stage=", quest_stage, " coins=", player.coins, " level=", player.level)
	print("AUTOPLAY frames=", Engine.get_frames_drawn())
	print("AUTOPLAY done")
	get_tree().quit()


func _dump_controls(n: Node, depth: int) -> void :
	if depth > 3:
		return
	for c in n.get_children():
		if c is Control:
			var ct: = c as Control
			if ct.visible and ct.size.x > 1.0:
				print("RECT ", "  ".repeat(depth), ct.name, " ", ct.position, " ", ct.size)
		_dump_controls(c, depth + 1)


func _probe(hud) -> void :
	var pts: = [Vector2i(100, 600), Vector2i(1000, 560), Vector2i(640, 40)]
	var hl = hud.hud_layer
	await _sample("all-on", pts)
	var kids = hl.get_children()
	for k in kids:
		if k is Control and (k is Button or k.name == "JoyBase"):
			k.visible = false
	await _sample("no-buttons", pts)
	for k in kids:
		if k is Control:
			k.visible = true
	for k in kids:
		if k is Control and not (k is Button) and k.name != "JoyBase" and k.name != "DragArea":
			k.visible = false
	await _sample("no-panels", pts)
	for k in kids:
		if k is Control:
			k.visible = true

func _sample(tag: String, pts: Array) -> void :
	for i in 6:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img: = get_viewport().get_texture().get_image()
	var out: = ""
	for p in pts:
		out += " %s=%s" % [str(p), str(img.get_pixel(p.x, p.y))]
	print("PROBE ", tag, out)


func _on_world_progress(p: float) -> void :
	_last_prog_ms = Time.get_ticks_msec()
	if hud != null and world != null and world.step_label != "":
		hud.loading_label.text = Settings.t("loading_world") + "\n" + world.step_label
	if hud != null:
		hud.set_loading(p)


func _check_stuck() -> void :
	if not _loading or _stuck_shown:
		return
	if Time.get_ticks_msec() - _last_prog_ms < 15000:
		return
	_show_stuck()


func _show_stuck() -> void :
	_stuck_shown = true
	var layer: = CanvasLayer.new()
	layer.name = "StuckScreen"
	layer.layer = 200
	add_child(layer)
	var root: = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.theme = Settings.theme
	layer.add_child(root)
	var bg: = ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.05, 0.043, 0.036, 1.0)
	root.add_child(bg)
	var box: = VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 22)
	root.add_child(box)
	var l: = Label.new()
	var step: = "—"
	if world != null and world.step_label != "":
		step = world.step_label
	l.text = "اللعبة وقفت وهي بتجهّز: " + step + "\n\nجرّب تاني. ولو وقفت عند نفس الخطوة، ابعتلي صورة الشاشة دي."
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", 26)
	box.add_child(l)
	var b: = Button.new()
	b.text = "إعادة المحاولة"
	b.custom_minimum_size = Vector2(280, 64)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.pressed.connect( func(): get_tree().reload_current_scene())
	box.add_child(b)


# The terrain is 320 x 320. Without a boundary the player walks off the edge and
# falls forever, which on a phone looks like the game froze. Keep both the player
# and the horse inside the map and say so when the edge is reached.
const WORLD_LIMIT: = 152.0
var _bounds_told: = false

func _keep_in_world() -> void :
	if state != "play" or player == null:
		return
	var p: = player.global_position
	var cx: = clampf(p.x, - WORLD_LIMIT, WORLD_LIMIT)
	var cz: = clampf(p.z, - WORLD_LIMIT, WORLD_LIMIT)
	if is_equal_approx(cx, p.x) and is_equal_approx(cz, p.z):
		_bounds_told = false
		return
	player.global_position = Vector3(cx, p.y, cz)
	if horse != null and is_instance_valid(horse):
		var h: = horse.global_position
		horse.global_position = Vector3(clampf(h.x, - WORLD_LIMIT, WORLD_LIMIT), h.y, clampf(h.z, - WORLD_LIMIT, WORLD_LIMIT))
	if not _bounds_told:
		_bounds_told = true
		hud.toast("حدود العالم — ارجع للبلدة", 2.5)


var _interact_near: = false

# On a phone there is no cursor and no key hints, so the interact button has to
# say when something is in reach.
func _update_interact_hint() -> void :
	if hud == null or world == null or player == null or not hud._btn.has("interact"):
		return
	var near: = false
	for n in world.npcs:
		var np: Vector3 = n["pos"]
		if player.global_position.distance_to(np) < 5.0:
			near = true
			break
	if not near:
		if _inside:
			near = player.global_position.distance_to(world.interior_exit) < 2.8
		elif not player.mounted:
			for dr in world.doors:
				if player.global_position.distance_to(dr["pos"]) < 2.6:
					near = true
					break
	if not near and horse != null and is_instance_valid(horse):
		near = player.global_position.distance_to(horse.global_position) < 6.0
	var b: Button = hud._btn["interact"]
	b.modulate.a = 1.0 if near else 0.45
	if near and not _interact_near:
		hud.toast("اضغط «تفاعل»", 1.6)
	_interact_near = near


var _talk_lines: Array = []
var _talk_i: = 0

# One line per character reads like a signboard. Each townsperson gets a short
# back-and-forth that changes with the quest.
func _npc_lines(n: Dictionary) -> Array :
	var out: Array = []
	var nm: = String(n["name"])
	var rtl: = Settings.is_rtl()
	out.append(String(n["line"]) if rtl else String(n["line_en"]))
	var guard: = nm.contains("حارس") or nm.to_lower().contains("warden") or nm.contains("بوابة")
	if guard:
		if quest_stage == 0:
			out.append("خارج السور قبائل الرمل بتقطع الطريق على البئر. اطرد خمسة منهم وأنا أفتحلك البوابة.")
			out.append("لو اتأذيت ارجع للبئر وهترتاح. ولو لقيت حصان، اركبه — الرمل بعيد.")
		elif quest_stage == 1:
			out.append("لسه في ناس منهم بره. كمّل يا سراج، البئر مش هيفضل مستني.")
		elif quest_stage == 2:
			out.append("أمير الرمل في الأطلال. لو رحت له، ارجع بالكلام مش بالسيف لوحدك.")
		else:
			out.append("البلدة بقت في أمان بفضلك. ارتاح، ولو عايز تتمشى في الرمل مفيش مانع.")
	else:
		if quest_stage == 0:
			out.append("البئر كان أمان البلد. من يوم ما قُطّاع الرمل جم، الناس بقت تخاف تخرج.")
		elif quest_stage >= 3:
			out.append("شكرًا يا سراج. أول مرة ننام وإحنا مطمنين.")
		else:
			out.append("ربنا يوفقك يا سراج. حارس البوابة بيدوّر على حد يساعده.")
	return out
