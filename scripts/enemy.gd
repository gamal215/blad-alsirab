extends CharacterBody3D
class_name Enemy

signal died(enemy)
signal hp_changed(enemy)
signal shake_requested(amount)

var kind: = "raider"
var max_hp: = 90.0
var hp: = 90.0
var damage: = 11.0
var move_speed: = 4.4
var aggro_range: = 19.0
var attack_range: = 2.7
var attack_cooldown: = 1.5
var is_boss: = false
var target: Node3D = null
var home: = Vector3.ZERO
var alive: = true
var reward: = 12

var humanoid: Humanoid
var _cd: = 0.0
var _swing_hit_at: = -1.0
var _wander_t: = 0.0
var _wander_dir: = Vector3.ZERO
var _gravity: = 24.0
var _slam_cd: = 5.0
var _telegraph: MeshInstance3D
var _tele_t: = -1.0
var _rage: = false
var _name_label: Label3D

func setup(k: String) -> void :
	kind = k
	is_boss = k == "boss"
	if is_boss:
		max_hp = 620.0
		damage = 22.0
		move_speed = 4.9
		aggro_range = 34.0
		attack_range = 4.6
		attack_cooldown = 2.1
		reward = 220
	else:
		max_hp = 90.0
		damage = 11.0
		move_speed = 4.4
		reward = 12
	hp = max_hp
	home = global_position

	var col: = CollisionShape3D.new()
	var cap: = CapsuleShape3D.new()
	cap.radius = 0.55 if is_boss else 0.38
	cap.height = 2.6 if is_boss else 1.8
	col.shape = cap
	col.position = Vector3(0, (1.3 if is_boss else 0.9), 0)
	add_child(col)

	humanoid = Humanoid.new()
	humanoid.name = "Body"
	if is_boss:
		humanoid.body_scale = 1.65
		humanoid.cloth = Color(0.3, 0.16, 0.12)
		humanoid.cloak_color = Color(0.45, 0.12, 0.1)
		humanoid.accent = Color(0.9, 0.72, 0.3)
		humanoid.skin = Color(0.55, 0.42, 0.32)
		humanoid.has_sword = true
	else:
		humanoid.body_scale = 1.0
		humanoid.cloth = Color(0.28, 0.22, 0.18)
		humanoid.cloak_color = Color(0.38, 0.2, 0.14)
		humanoid.accent = Color(0.55, 0.45, 0.3)
		humanoid.skin = Color(0.62, 0.46, 0.34)
	humanoid.build()
	add_child(humanoid)

	if not is_boss:
		for g in humanoid.find_children("*", "GeometryInstance3D", true, false):
			var gi: = g as GeometryInstance3D
			gi.visibility_range_end = 80.0
			gi.visibility_range_end_margin = 12.0

	if is_boss:
		_telegraph = MeshInstance3D.new()
		var cyl: = CylinderMesh.new()
		cyl.top_radius = 1.0
		cyl.bottom_radius = 1.0
		cyl.height = 0.06
		cyl.radial_segments = 24
		_telegraph.mesh = cyl
		var m: = StandardMaterial3D.new()
		m.albedo_color = Color(0.95, 0.35, 0.1, 0.35)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.emission_enabled = true
		m.emission = Color(1.0, 0.45, 0.1)
		m.emission_energy_multiplier = 1.6
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_telegraph.material_override = m
		_telegraph.visible = false
		_telegraph.position = Vector3(0, 0.08, 0)
		add_child(_telegraph)
		_name_label = Label3D.new()
		_name_label.text = "أمير الرمل"
		_name_label.font = Settings.font_bold
		_name_label.font_size = 64
		_name_label.pixel_size = 0.006
		_name_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_name_label.modulate = Color(1.0, 0.86, 0.55)
		_name_label.outline_size = 14
		_name_label.no_depth_test = false
		_name_label.position = Vector3(0, 3.6, 0)
		add_child(_name_label)

	add_to_group("enemy")
	if is_boss:
		add_to_group("boss")

func _physics_process(delta: float) -> void :
	if not alive:
		return
	if not is_on_floor():
		velocity.y -= _gravity * delta
	else:
		velocity.y = 0.0

	_cd = maxf(0.0, _cd - delta)

	var flat_dist: = 999.0
	var dir: = Vector3.ZERO
	if is_instance_valid(target):
		var to: = target.global_position - global_position
		flat_dist = Vector2(to.x, to.z).length()
		dir = Vector3(to.x, 0, to.z).normalized()

	if _swing_hit_at > 0.0:
		_swing_hit_at -= delta
		if _swing_hit_at <= 0.0:
			_swing_hit_at = -1.0
			_apply_hit()

	if flat_dist < aggro_range and flat_dist > 0.1:

		rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), clampf(9.0 * delta, 0.0, 1.0))
		if flat_dist > attack_range:
			velocity.x = dir.x * move_speed
			velocity.z = dir.z * move_speed
			humanoid.walk_amount = 1.0
		else:
			velocity.x = 0.0
			velocity.z = 0.0
			humanoid.walk_amount = 0.0
			if _cd <= 0.0 and _swing_hit_at < 0.0:
				_start_attack()
	else:
		_wander(delta)

	if is_boss:
		_boss_extras(delta, flat_dist)

	move_and_slide()


	if is_boss:
		var d: = Vector2(global_position.x - home.x, global_position.z - home.z).length()
		if d > 26.0:
			var back: = (home - global_position)
			back.y = 0
			global_position += back.normalized() * (d - 26.0) * 0.5

func _wander(delta: float) -> void :
	_wander_t -= delta
	if _wander_t <= 0.0:
		_wander_t = randf_range(2.5, 5.5)
		var a: = randf() * TAU
		_wander_dir = Vector3(sin(a), 0, cos(a))
		if randf() < 0.35:
			_wander_dir = Vector3.ZERO
	velocity.x = _wander_dir.x * move_speed * 0.42
	velocity.z = _wander_dir.z * move_speed * 0.42
	humanoid.walk_amount = 0.45 if _wander_dir.length() > 0.1 else 0.0
	if _wander_dir.length() > 0.1:
		rotation.y = lerp_angle(rotation.y, atan2(_wander_dir.x, _wander_dir.z), clampf(3.0 * delta, 0.0, 1.0))

func _start_attack() -> void :
	_cd = attack_cooldown
	humanoid.play_attack()
	_swing_hit_at = 0.24
	Audio.play_sfx("swing", randf_range(0.85, 1.1), -14.0)

func _apply_hit() -> void :
	if not is_instance_valid(target):
		return
	var to: = target.global_position - global_position
	var d: = Vector2(to.x, to.z).length()
	if d <= attack_range + 0.7:
		if target.has_method("take_damage"):
			target.call("take_damage", damage, self)

func _boss_extras(delta: float, dist: float) -> void :
	if not is_instance_valid(target):
		return

	if not _rage and hp < max_hp * 0.5:
		_rage = true
		move_speed *= 1.28
		attack_cooldown = 1.45
		damage *= 1.15
		if humanoid:
			for m in humanoid._mats:
				m.emission_enabled = true
				m.emission = Color(0.75, 0.12, 0.06)
				m.emission_energy_multiplier = 0.5
		Audio.play_sfx("roar", 0.9, -4.0)

	_slam_cd -= delta
	if _tele_t >= 0.0:
		_tele_t += delta
		var t: = clampf(_tele_t / 1.15, 0.0, 1.0)
		_telegraph.visible = true
		_telegraph.scale = Vector3(1.0 + t * 5.2, 1.0, 1.0 + t * 5.2)
		if _tele_t >= 1.15:
			_tele_t = -1.0
			_telegraph.visible = false
			_slam_cd = 6.5 if not _rage else 5.0
			Audio.play_sfx("hit", 0.6, 0.0)
			var d: = Vector2(target.global_position.x - global_position.x, target.global_position.z - global_position.z).length()
			if d < 6.4 and target.has_method("take_damage"):
				target.call("take_damage", damage * 1.4, self)
			shake_requested.emit(0.7)
	elif _slam_cd <= 0.0 and dist < 9.0:
		_tele_t = 0.0


func take_damage(amount: float, _from: Node = null) -> void :
	if not alive:
		return
	hp = maxf(0.0, hp - amount)
	humanoid.flash()
	hp_changed.emit(self)
	if hp <= 0.0:
		_die()
	else:

		if _from != null and is_instance_valid(_from) and not is_instance_valid(target):
			target = _from

func _die() -> void :
	alive = false
	humanoid.set_dead(true)
	remove_from_group("enemy")
	if is_boss:
		remove_from_group("boss")
		if _telegraph:
			_telegraph.visible = false
		if _name_label:
			_name_label.visible = false
	Audio.play_sfx("roar", 1.25 if is_boss else 1.6, -6.0)
	died.emit(self)
	var tw: = create_tween()
	tw.tween_interval(2.2 if is_boss else 1.4)
	tw.tween_callback(queue_free)

func health_ratio() -> float:
	return clampf(hp / max_hp, 0.0, 1.0)
