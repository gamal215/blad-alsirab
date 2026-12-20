extends CharacterBody3D
class_name Player

signal health_changed(hp: float, max_hp: float)
signal stamina_changed(s: float, max_s: float)
signal coins_changed(c: int)
signal level_changed(l: int)
signal died
signal mounted_changed(v: bool)
signal swung

const WALK: = 5.6
const RUN: = 8.6
const JUMP: = 8.8
const GRAVITY: = 24.0
const ATTACK_COST: = 6.0
const DASH_COST: = 26.0

var max_hp: = 100.0
var hp: = 100.0
var max_stamina: = 100.0
var stamina: = 100.0
var coins: = 0
var xp: = 0
var level: = 1

var mounted: = false
var horse: Horse = null
var humanoid: Humanoid

var move_input: = Vector2.ZERO
var cam_yaw: = 0.0
var want_run: = false

var _attack_cd: = 0.0
var _dash_cd: = 0.0
var _dash_time: = 0.0
var _invuln: = 0.0
var _foot_t: = 0.0
var _gravity: = GRAVITY
var _frozen: = false
var _anim_state: = 0.0

func setup() -> void :
	var col: = CollisionShape3D.new()
	var cap: = CapsuleShape3D.new()
	cap.radius = 0.36
	cap.height = 1.75
	col.shape = cap
	col.position = Vector3(0, 0.88, 0)
	add_child(col)

	humanoid = Humanoid.new()
	humanoid.name = "Body"
	humanoid.cloth = Color(0.2, 0.26, 0.36)
	humanoid.cloak_color = Color(0.55, 0.18, 0.16)
	humanoid.accent = Color(0.9, 0.74, 0.42)
	humanoid.skin = Color(0.76, 0.57, 0.42)
	humanoid.build()
	add_child(humanoid)

	add_to_group("player")

func set_frozen(v: bool) -> void :
	_frozen = v
	if v:
		move_input = Vector2.ZERO

func _physics_process(delta: float) -> void :
	_attack_cd = maxf(0.0, _attack_cd - delta)
	_dash_cd = maxf(0.0, _dash_cd - delta)
	_invuln = maxf(0.0, _invuln - delta)
	stamina = minf(max_stamina, stamina + delta * (16.0 if not want_run else 8.0))
	stamina_changed.emit(stamina, max_stamina)

	if mounted and is_instance_valid(horse):
		humanoid.visible = false
		humanoid.walk_amount = 0.0
		var dir: = _input_dir()
		horse.drive(dir, want_run and stamina > 4.0, delta)
		global_position = horse.seat_position()
		velocity = Vector3.ZERO
		if want_run and stamina > 4.0:
			stamina = maxf(0.0, stamina - delta * 9.0)
		_anim_state = 2.0
		return

	humanoid.visible = true
	if _frozen:
		velocity.x = 0.0
		velocity.z = 0.0
		humanoid.walk_amount = 0.0
		if not is_on_floor():
			velocity.y -= _gravity * delta
		move_and_slide()
		return

	var dir: = _input_dir()
	var spd: = RUN if (want_run and stamina > 2.0) else WALK
	if want_run and stamina > 2.0:
		stamina = maxf(0.0, stamina - delta * 7.0)

	if _dash_time > 0.0:
		_dash_time -= delta
		velocity.x = dir.x * 17.0
		velocity.z = dir.z * 17.0
	else:
		velocity.x = lerpf(velocity.x, dir.x * spd, delta * 12.0)
		velocity.z = lerpf(velocity.z, dir.z * spd, delta * 12.0)

	if not is_on_floor():
		velocity.y -= _gravity * delta
	elif velocity.y < 0.0:
		velocity.y = -0.5

	if dir.length() > 0.08:
		var target_yaw: = atan2(dir.x, dir.z)
		humanoid.rotation.y = lerp_angle(humanoid.rotation.y, target_yaw - rotation.y, clampf(12.0 * delta, 0.0, 1.0))
		humanoid.walk_amount = clampf(Vector2(velocity.x, velocity.z).length() / RUN, 0.0, 1.0)
		_foot_t -= delta
		if _foot_t <= 0.0 and is_on_floor():
			_foot_t = 0.34
			Audio.play_sfx("step", randf_range(0.9, 1.15), -22.0)
	else:
		humanoid.walk_amount = 0.0
	_anim_state = clampf(Vector2(velocity.x, velocity.z).length() / RUN, 0.0, 1.0)
	move_and_slide()

func _input_dir() -> Vector3:
	if move_input.length() < 0.08:
		return Vector3.ZERO
	var v: = move_input
	var fwd: = Vector3( - sin(cam_yaw), 0, - cos(cam_yaw))
	var right: = Vector3(cos(cam_yaw), 0, - sin(cam_yaw))
	var d: = (fwd * v.y + right * v.x)
	if d.length() > 1.0:
		d = d.normalized()
	return d

func try_jump() -> void :
	if mounted or _frozen:
		return
	if is_on_floor():
		velocity.y = JUMP
		Audio.play_sfx("step", 1.4, -18.0)

func try_dash() -> void :
	if mounted or _frozen:
		return
	if _dash_cd > 0.0 or stamina < DASH_COST:
		return
	var dir: = _input_dir()
	if dir.length() < 0.1:
		dir = Vector3(sin(humanoid.rotation.y + rotation.y), 0, cos(humanoid.rotation.y + rotation.y))
	_dash_cd = 0.85
	_dash_time = 0.2
	_invuln = 0.35
	stamina = maxf(0.0, stamina - DASH_COST)
	Audio.play_sfx("swing", 1.5, -16.0)

func try_attack() -> void :
	if _frozen or _attack_cd > 0.0:
		return
	if stamina < ATTACK_COST:
		return
	_attack_cd = 0.52
	stamina = maxf(0.0, stamina - ATTACK_COST)
	humanoid.play_attack()
	Audio.play_sfx("swing", randf_range(0.95, 1.1), -10.0)
	swung.emit()
	var reach: = 3.1 if not mounted else 3.4
	var dmg: = 34.0 if not mounted else 26.0

	if Vector2(velocity.x, velocity.z).length() < 1.0:
		var closest: Node3D = null
		var best: = reach + 1.6
		for e in get_tree().get_nodes_in_group("enemy"):
			var en: = e as Enemy
			if en == null or not en.alive:
				continue
			var d: = en.global_position - global_position
			d.y = 0.0
			if d.length() < best:
				best = d.length()
				closest = en
		if closest != null:
			var d2: = closest.global_position - global_position
			humanoid.rotation.y = atan2(d2.x, d2.z) - rotation.y
	var facing: = humanoid.rotation.y + rotation.y
	var fwd: = Vector3(sin(facing), 0, cos(facing))
	for e in get_tree().get_nodes_in_group("enemy"):
		var en: = e as Enemy
		if en == null or not en.alive:
			continue
		var to: = en.global_position - global_position
		to.y = 0.0
		if to.length() > reach + 0.6:
			continue
		if fwd.dot(to.normalized()) < 0.35:
			continue
		en.take_damage(dmg, self)
		Audio.play_sfx("hit", randf_range(0.9, 1.15), -6.0)

func take_damage(amount: float, _from: Node = null) -> void :
	if _invuln > 0.0 or hp <= 0.0:
		return
	hp = maxf(0.0, hp - amount)
	_invuln = 0.55
	health_changed.emit(hp, max_hp)
	Audio.play_sfx("hurt", randf_range(0.9, 1.1), -6.0)
	if humanoid:
		humanoid.flash()
	if hp <= 0.0:
		died.emit()

func heal(amount: float) -> void :
	hp = minf(max_hp, hp + amount)
	health_changed.emit(hp, max_hp)

func add_coins(n: int) -> void :
	coins += n
	coins_changed.emit(coins)

func add_xp(n: int) -> void :
	xp += n
	var need: = level * 100
	if xp >= need:
		xp -= need
		level += 1
		max_hp += 12.0
		hp = max_hp
		level_changed.emit(level)
		health_changed.emit(hp, max_hp)

func respawn_at(pos: Vector3) -> void :
	hp = max_hp
	stamina = max_stamina
	global_position = pos
	velocity = Vector3.ZERO
	health_changed.emit(hp, max_hp)
	_invuln = 1.2
	if mounted:
		dismount()

func mount(h: Horse) -> bool:
	if mounted or h == null:
		return false
	horse = h
	mounted = true
	h.ridden = true
	mounted_changed.emit(true)
	Audio.play_sfx("hoof", 1.0, -10.0)
	return true

func dismount() -> void :
	if not mounted:
		return
	mounted = false
	if is_instance_valid(horse):
		horse.ridden = false
		horse.velocity = Vector3.ZERO
		var side: = horse.global_position + horse.transform.basis.x * 1.6
		side.y = horse.global_position.y + 0.2
		global_position = side
	horse = null
	humanoid.visible = true
	mounted_changed.emit(false)

func anim_state() -> float:
	return _anim_state
