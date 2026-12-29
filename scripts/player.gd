class_name Player
extends Node3D
## Der Monarc: Bewegung, Ausweichen, Waffenkombos, Kernmodul, Reparatur.

const MAX_STAMINA := 100.0
const RADIUS := 0.6
const DODGE_TIME := 0.32
const DODGE_SPEED := 15.0
const DODGE_COST := 28.0
const MODULE_COOLDOWN := 18.0
const MODULE_RANGE := 6.0

var game  # main.gd
var weapon := "blades"
var damage_mult := 1.0
var max_hp := 100.0
var mods: Array = []
var combos: Array = []
var hits := 0
var hp := 100.0
var stamina := MAX_STAMINA
var meter := 0.0          # Klingen: 0..100, Hammer: 0..3 Patronen
var overdrive := 0.0
var module_cd := 0.0
var repairs := 3
var facing := Vector3(0, 0, 1)
var moving := false

var state := "idle"       # idle, attack, charge, dodge, hurt, repair, dead
var timer := 0.0
var invuln := 0.0
var attack := {}
var attack_done := false
var combo := 0
var combo_window := 0.0
var charge := 0.0
var shown_level := 0
var charge_label: Label3D
var hammer_head: MeshInstance3D
var queued := ""
var dodge_dir := Vector3.ZERO
var knock := Vector3.ZERO

var body: Node3D
var arms: Node3D
var charge_ring: Node3D

func _ready() -> void:
	Kit.sector(self, 0.62, 0.8, 360, Kit.PLAYER)
	# Marker, der auch hinter dem Boss sichtbar bleibt.
	var marker := Label3D.new()
	marker.text = "▼"
	marker.modulate = Kit.PLAYER
	marker.outline_modulate = Color.WHITE
	marker.font_size = 56
	marker.pixel_size = 0.009
	marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	marker.no_depth_test = true
	marker.position.y = 2.3
	add_child(marker)
	body = Node3D.new()
	body.scale = Vector3.ONE * 1.15
	add_child(body)
	Kit.box(body, Vector3(0.2, 0.6, 0.25), Kit.FRAME, Vector3(-0.22, 0.3, 0))
	Kit.box(body, Vector3(0.2, 0.6, 0.25), Kit.FRAME, Vector3(0.22, 0.3, 0))
	Kit.box(body, Vector3(0.75, 0.65, 0.5), Kit.CHROME, Vector3(0, 0.95, 0))
	Kit.box(body, Vector3(0.42, 0.36, 0.42), Kit.CHROME, Vector3(0, 1.48, 0))
	Kit.box(body, Vector3(0.32, 0.09, 0.05), Kit.PLAYER, Vector3(0, 1.5, 0.23), 0.0, true)
	Kit.box(body, Vector3(0.5, 0.5, 0.2), Kit.PLAYER, Vector3(0, 1.0, -0.34))
	arms = Node3D.new()
	arms.position.y = 0.95
	body.add_child(arms)
	if weapon == "blades":
		for side in [-1.0, 1.0]:
			Kit.box(arms, Vector3(0.16, 0.16, 0.45), Kit.FRAME, Vector3(side * 0.55, 0, 0.15))
			Kit.box(arms, Vector3(0.07, 0.2, 1.15), Kit.PHASE, Vector3(side * 0.55, 0, 0.9), 0.025, true)
	else:
		Kit.box(arms, Vector3(0.14, 0.14, 1.5), Kit.FRAME, Vector3(0.55, 0, 0.55))
		hammer_head = Kit.box(arms, Vector3(0.85, 0.6, 0.55), Kit.STEEL, Vector3(0.55, 0, 1.4))
		Kit.box(arms, Vector3(0.87, 0.62, 0.14), Kit.F10, Vector3(0.55, 0, 1.4), 0.0)
	# Ladebalken über dem Kopf, auch im Boss sichtbar.
	charge_label = Label3D.new()
	charge_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	charge_label.no_depth_test = true
	charge_label.render_priority = 2
	charge_label.outline_render_priority = 1
	charge_label.pixel_size = 0.009
	charge_label.font_size = 96
	charge_label.outline_size = 28
	charge_label.outline_modulate = Kit.INK
	charge_label.position.y = 3.3
	charge_label.visible = false
	add_child(charge_label)
	charge_ring = Kit.sector(self, 0.95, 1.15, 360, Kit.F10)
	charge_ring.position.y = 0.06
	charge_ring.visible = false

func _physics_process(delta: float) -> void:
	if state == "dead" or game.over:
		return
	invuln = max(0.0, invuln - delta)
	module_cd = max(0.0, module_cd - delta)
	combo_window = max(0.0, combo_window - delta)
	overdrive = max(0.0, overdrive - delta)
	if state != "dodge":
		stamina = min(MAX_STAMINA, stamina + 34.0 * delta)
	var move := _move_input()
	moving = move != Vector3.ZERO
	var speed_mult := (1.3 if overdrive > 0.0 else 1.0) * (1.12 if "servo" in mods else 1.0)

	# Am Touchscreen: Knopf halten führt die Kombo fort.
	if Input.is_action_just_pressed("attack") or (game.use_touch and Input.is_action_pressed("attack")):
		queued = "attack"
	if Input.is_action_just_pressed("heavy"):
		queued = "heavy"
	if Input.is_action_just_pressed("dodge") and stamina >= DODGE_COST and state in ["idle", "attack", "charge", "repair"]:
		_start_dodge(move)
	if Input.is_action_just_pressed("module") and module_cd <= 0.0:
		_fire_module()

	match state:
		"idle":
			if move != Vector3.ZERO:
				facing = move.normalized()
				position += move * Weapons.DEFS[weapon].move * speed_mult * delta
			if Input.is_action_just_pressed("repair") and repairs > 0 and hp < max_hp:
				state = "repair"
				timer = 1.1
			elif queued != "":
				_start_action()
		"attack":
			timer += delta * speed_mult
			var hit_at: float = attack.windup
			if timer < hit_at + 0.05:
				position += facing * (attack.lunge / (hit_at + 0.05)) * delta * speed_mult
			if not attack_done and timer >= hit_at:
				attack_done = true
				_resolve_attack()
			if timer >= hit_at + attack.recover:
				state = "idle"
				combo_window = 0.5
			elif attack_done and queued == "attack" and timer >= hit_at + attack.recover * 0.5:
				combo_window = 0.5
				_start_action()
		"charge":
			charge += delta
			_aim()
			position += move * 2.0 * delta
			if not Input.is_action_pressed("heavy"):
				_release_charge()
		"dodge":
			timer -= delta
			position += dodge_dir * DODGE_SPEED * delta
			if timer <= 0.0:
				state = "idle"
		"repair":
			timer -= delta
			position += move * 2.2 * delta
			if timer <= 0.0:
				repairs -= 1
				hp = min(max_hp, hp + 45.0)
				game.popup(position, "+45", Color("2f8f5b"))
				state = "idle"
		"hurt":
			timer -= delta
			position += knock * delta
			knock = knock.move_toward(Vector3.ZERO, 30.0 * delta)
			if timer <= 0.0:
				state = "idle"

	position = game.world.walk(position, RADIUS)
	_animate(delta)

func _move_input() -> Vector3:
	var v := Input.get_vector("left", "right", "up", "down")
	if game.touch and game.touch.stick != Vector2.ZERO:
		v = game.touch.stick
	# Bildschirmrichtungen auf die um 45° gedrehte Iso-Kamera abbilden.
	return Vector3(v.x, 0, v.y).rotated(Vector3.UP, game.CAM_YAW)

func _aim() -> void:
	var dir: Vector3 = game.aim_direction(self)
	if dir != Vector3.ZERO:
		facing = dir

func _start_dodge(move: Vector3) -> void:
	stamina -= DODGE_COST
	dodge_dir = move.normalized() if move != Vector3.ZERO else facing
	facing = dodge_dir
	state = "dodge"
	timer = DODGE_TIME
	invuln = DODGE_TIME * 0.85
	queued = ""
	charge_ring.visible = false

func _start_action() -> void:
	var kind := queued
	queued = ""
	_aim()
	if combo_window <= 0.0:
		combo = 0
	if weapon == "blades":
		if kind == "attack":
			_start_attack(Weapons.BLADE_LIGHT[combo % 4])
			combo += 1
		elif meter >= 100.0:
			meter = 0.0
			overdrive = 8.0
			game.popup(position, "ÜBERLADEN!", Kit.PHASE)
			game.ring(position, 2.5, Kit.PHASE)
		else:
			_start_attack(Weapons.BLADE_HEAVY)
			combo = 0
	else:
		if kind == "attack":
			var a: Dictionary = Weapons.HAMMER_LIGHT[combo % 3].duplicate()
			a["loads"] = combo % 3 == 2
			_start_attack(a)
			combo += 1
		else:
			state = "charge"
			charge = 0.0
			shown_level = 0
			combo = 0

func _start_attack(a: Dictionary) -> void:
	attack = a
	attack_done = false
	state = "attack"
	timer = 0.0

func charge_level() -> int:
	for i in range(3, -1, -1):
		if charge >= Weapons.HAMMER_CHARGE_TIMES[i]:
			return i
	return 0

func _release_charge() -> void:
	var level := charge_level()
	var a: Dictionary = Weapons.HAMMER_CHARGE[level].duplicate()
	a["level"] = level
	if level >= 2 and meter >= 1.0:
		meter -= 1.0
		a["damage"] = a.damage * 1.5
		a["blast"] = true
	charge_ring.visible = false
	_start_attack(a)

func _resolve_attack() -> void:
	var dmg: float = attack.damage * damage_mult * (1.15 if overdrive > 0.0 else 1.0)
	var color := Kit.PHASE if weapon == "blades" else Kit.F10
	game.swing(position, facing, attack.range, attack.arc, color)
	if attack.get("blast", false):
		game.ring(position + facing * 2.0, 3.0, Kit.ENEMY)
		game.shake(0.45)
	var part: float = attack.part
	if "chainsaw" in combos and hits % 4 == 3:
		part *= 2.0
	var hit := false
	for c in game.critters.duplicate():
		hit = c.take_hit(position, facing, attack.range, attack.arc, dmg) or hit
	if game.boss:
		hit = game.boss.take_hit(position, facing, attack.range, attack.arc, dmg, part, attack.stagger, weapon) or hit
	if not hit:
		return
	hits += 1
	if weapon == "blades":
		if overdrive <= 0.0:
			meter = min(100.0, meter + 7.0)
		game.hitstop(0.025)
	else:
		if attack.get("loads", false):
			meter = min(3.0, meter + 1.0)
		game.hitstop(0.09)
		game.vibrate(35)
		game.shake(0.2)

func _fire_module() -> void:
	module_cd = MODULE_COOLDOWN * (0.65 if "cell" in mods else 1.0)
	game.ring(position, MODULE_RANGE, Kit.SHIELD)
	for c in game.critters.duplicate():
		c.take_hit(position, facing, MODULE_RANGE, 360, 30.0)
	if game.boss:
		game.boss.impulse(position, MODULE_RANGE, 90.0 if "shockwave" in combos else 0.0)

func damage(amount: float, from: Vector3, source := "") -> void:
	if invuln > 0.0 or state == "dead" or game.over:
		return
	hp -= amount
	GameLog.add("schaden", {"von": source, "wert": amount})
	game.popup(position, "-%d" % amount, Kit.DANGER)
	game.shake(0.3)
	game.vibrate(80)
	charge_ring.visible = false
	queued = ""
	knock = Kit.flat(position - from).normalized() * 11.0
	state = "hurt"
	timer = 0.4
	invuln = 0.9
	if hp <= 0.0:
		hp = 0.0
		state = "dead"
		body.rotation.x = -PI / 2
		body.position.y = 0.3
		game.player_died()

const CHARGE_COLORS := [Color("e9edf3"), Color("ffd21a"), Color("ff7a1a"), Color("ff2d2d")]

func _show_charge() -> void:
	var active := state == "charge"
	charge_label.visible = active
	if hammer_head:
		var m: StandardMaterial3D = hammer_head.material_override
		var level := charge_level() if active else 0
		m.albedo_color = CHARGE_COLORS[level] if level > 0 else Kit.STEEL
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED if level > 0 else BaseMaterial3D.SHADING_MODE_PER_PIXEL
		hammer_head.scale = Vector3.ONE * (1.0 + 0.18 * level)
	if not active:
		return
	var level := charge_level()
	charge_label.text = "■".repeat(level) + "□".repeat(3 - level) + (" MAX" if level == 3 else "")
	charge_label.modulate = CHARGE_COLORS[level]
	if level > shown_level:
		shown_level = level
		game.ring(position, 1.4 + 0.5 * level, CHARGE_COLORS[level])
		game.vibrate(20 + 15 * level)

func _animate(_delta: float) -> void:
	_show_charge()
	rotation.y = Kit.yaw(facing)
	body.rotation = Vector3.ZERO
	arms.rotation = Vector3.ZERO
	body.visible = invuln <= 0.0 or state == "dodge" or int(invuln * 20) % 2 == 0
	match state:
		"dodge":
			body.rotation.x = 0.6
		"attack":
			var t: float = clamp((timer - attack.windup * 0.6) / (attack.windup * 0.4 + 0.08), 0.0, 1.0)
			if weapon == "blades":
				var side := 1.0 if combo % 2 == 0 else -1.0
				arms.rotation.y = lerp(1.4, -1.4, t) * side
			else:
				arms.rotation.x = lerp(-1.7, 0.35, t)
		"charge":
			arms.rotation.x = -1.7
			var level := charge_level()
			charge_ring.visible = true
			charge_ring.scale = Vector3.ONE * (1.0 + 0.25 * level)
			charge_ring.material_override.albedo_color = CHARGE_COLORS[level]
		"repair":
			body.position.y = -0.2
			return
	body.position.y = 0.0
