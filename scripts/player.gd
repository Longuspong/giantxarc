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
var stats := {}
var max_hp := 100.0
var hits := 0
var hp := 100.0
var stamina := MAX_STAMINA
var meter := 0.0          # Klingen und Schwert: 0..100, Hammer: 0..3 Patronen
var overdrive := 0.0
var rush := 0.0           # kurz schneller nach einem Impuls (Kombination)
var ambush := 0.0         # nächster Treffer nach dem Ausweichen sitzt (Kombination)
var module_cd := 0.0
var repairs := 3
var facing := Vector3(0, 0, 1)
var moving := false

var state := "idle"       # idle, attack, charge, dodge, hurt, repair, dead
var timer := 0.0
var invuln := 0.0
var attack := {}
var attack_done := false
var again_done := false   # zweiter Treffer mancher Angriffe
var last_kind := ""       # leicht oder schwer
var switched := false     # dieser Angriff wechselt mitten in der Kombo die Art
var combo := 0
var combo_window := 0.0
var charge := 0.0
var shown_level := 0
var charge_label: Label3D
var queued := ""
var dodge_dir := Vector3.ZERO
var knock := Vector3.ZERO

var body: Monarc
var ghosts := 0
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
	marker.position.y = 3.05
	add_child(marker)
	Kit.sector(self, 0.0, 0.62, 360, Color(Kit.INK, 0.25), 16).position.y = 0.03
	body = Monarc.new()
	add_child(body)
	body.build(weapon)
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
	charge_label.position.y = 3.6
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
	rush = max(0.0, rush - delta)
	ambush = max(0.0, ambush - delta)
	if state != "dodge":
		stamina = min(MAX_STAMINA, stamina + 34.0 * delta)
	var move := _move_input()
	moving = move != Vector3.ZERO
	var speed_mult: float = (Weapons.OVERDRIVE.speed if overdrive > 0.0 else 1.0) * (1.2 if rush > 0.0 else 1.0) * stats.speed

	# Am Touchscreen: Knopf halten führt die Kombo fort.
	if Input.is_action_just_pressed("attack") or (game.use_touch and Input.is_action_pressed("attack")):
		queued = "attack"
	# Volle Leiste: die besondere Fähigkeit braucht einen neuen Druck, damit sie nicht beim Halten losgeht.
	if Input.is_action_just_pressed("heavy") or (Weapons.DEFS[weapon].mix and game.use_touch and Input.is_action_pressed("heavy") and not special_ready()):
		queued = "heavy"
	if Input.is_action_just_pressed("dodge") and stamina >= dodge_cost() and state in ["idle", "attack", "charge", "repair"]:
		_start_dodge(move)
	if Input.is_action_just_pressed("module") and module_cd <= 0.0:
		_fire_module()

	match state:
		"idle":
			if move != Vector3.ZERO:
				facing = move.normalized()
				position += move * Weapons.DEFS[weapon].move * stats.move * speed_mult * delta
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
			if attack.has("again") and not again_done and timer >= hit_at + attack.again:
				again_done = true
				_resolve_attack()
			if timer >= hit_at + attack.recover:
				state = "idle"
				combo_window = 0.5
			elif attack_done and (queued == "attack" or (queued == "heavy" and Weapons.DEFS[weapon].mix)) and timer >= hit_at + attack.recover * 0.5:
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

func dodge_cost() -> float:
	return DODGE_COST * stats.dodge_cost

## Leiste voll: die schwere Taste löst die besondere Fähigkeit aus.
func special_ready() -> bool:
	var d: Dictionary = Weapons.DEFS[weapon]
	return d.special != "" and meter >= d.meter_max

func _start_dodge(move: Vector3) -> void:
	stamina -= dodge_cost()
	if stats.ambush > 0:
		ambush = 1.5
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
	if kind == "attack":
		var light: Array = Weapons.LIGHT[weapon]
		_start_attack(light[combo % light.size()], kind)
		combo += 1
	elif special_ready():
		_use_special()
	elif weapon == "hammer":
		state = "charge"
		charge = 0.0
		shown_level = 0
		combo = 0
	else:
		var heavy: Array = Weapons.HEAVY[weapon]
		_start_attack(heavy[combo % heavy.size()], kind)
		combo = combo + 1 if Weapons.DEFS[weapon].mix else 0

func _use_special() -> void:
	meter = 0.0
	combo = 0
	if weapon == "blades":
		overdrive = Weapons.OVERDRIVE.time
		game.popup(position, "ÜBERLADEN!", Kit.PHASE)
		game.ring(position, 2.5, Kit.PHASE)
	else:
		_start_attack(Weapons.WAVE, "")

func _start_attack(a: Dictionary, kind: String) -> void:
	# Wechsel zwischen leicht und schwer füllt die Leiste des Schwerts doppelt.
	switched = combo > 0 and last_kind != "" and kind != last_kind
	last_kind = kind
	attack = a
	attack_done = false
	again_done = false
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
	_start_attack(a, "heavy")

func _resolve_attack() -> void:
	var dmg: float = attack.damage * stats.damage
	var chance: float = stats.crit + (Weapons.OVERDRIVE.crit if overdrive > 0.0 else 0.0)
	var crit := ambush > 0.0 or randf() < chance
	if crit:
		dmg *= Weapons.CRIT_FACTOR
	if attack.get("wave", false):
		_send_wave(dmg, crit)
		return
	game.swing(position, facing, attack.range, attack.arc, Kit.F10 if weapon == "hammer" else Kit.PHASE)
	if attack.get("blast", false):
		game.ring(position + facing * 2.0, 3.0, Kit.ENEMY)
		game.shake(0.45)
	var part: float = attack.part
	if stats.rip > 0 and hits % stats.rip == stats.rip - 1:
		part *= 2.0
	var hit := false
	for c in game.critters.duplicate():
		hit = c.take_hit(position, facing, attack.range, attack.arc, dmg, crit) or hit
	for b in game.world.bosses:
		hit = b.take_hit(position, facing, attack.range, attack.arc, dmg, part, attack.stagger, crit) or hit
	if not hit:
		return
	hits += 1
	ambush = 0.0
	var d: Dictionary = Weapons.DEFS[weapon]
	if weapon == "hammer":
		if attack.get("loads", false):
			_fill(d.gain)
		game.hitstop(0.09)
		game.vibrate(35)
		game.shake(0.2)
		return
	if overdrive <= 0.0:
		_fill(d.gain * (2.0 if switched and d.mix else 1.0))
	if weapon == "sword":
		game.hitstop(0.06 if last_kind == "heavy" else 0.035)
		game.shake(0.12 if last_kind == "heavy" else 0.0)
	else:
		game.hitstop(0.025)

func _fill(amount: float) -> void:
	meter = min(Weapons.DEFS[weapon].meter_max, meter + amount * stats.meter)

func _send_wave(dmg: float, crit: bool) -> void:
	var w := Wave.new()
	w.game = game
	w.dir = facing
	w.hit = attack.merged({"damage": dmg, "crit": crit}, true)
	w.position = position
	game.world.add_child(w)
	game.ring(position, 2.2, Kit.PHASE)
	game.shake(0.5)
	game.vibrate(60)

func _fire_module() -> void:
	module_cd = MODULE_COOLDOWN * stats.impulse_cd
	game.ring(position, MODULE_RANGE, Kit.SHIELD)
	game.shake(0.3)
	for c in game.critters.duplicate():
		c.take_hit(position, facing, MODULE_RANGE, 360, 30.0)
	for b in game.world.bosses:
		if b.impulse(position, MODULE_RANGE, stats.impulse_part, stats.impulse_stun):
			rush = stats.impulse_rush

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
	var hot := charge_level() if active else 0
	body.show_heat(hot, CHARGE_COLORS[hot])
	if not active:
		return
	var level := charge_level()
	charge_label.text = "■".repeat(level) + "□".repeat(3 - level) + (" MAX" if level == 3 else "")
	charge_label.modulate = CHARGE_COLORS[level]
	if level > shown_level:
		shown_level = level
		game.ring(position, 1.4 + 0.5 * level, CHARGE_COLORS[level])
		game.vibrate(20 + 15 * level)

func _animate(delta: float) -> void:
	_show_charge()
	rotation.y = Kit.yaw(facing)
	body.visible = invuln <= 0.0 or state == "dodge" or int(invuln * 20) % 2 == 0
	body.animate(self, delta)
	if state == "dodge":
		# Zwei Nachbilder je Ausweichen.
		if ghosts < 2 and timer < DODGE_TIME * (0.95 - 0.4 * ghosts):
			ghosts += 1
			body.ghost(game.world)
	else:
		ghosts = 0
	if state == "charge":
		var level := charge_level()
		charge_ring.visible = true
		charge_ring.scale = Vector3.ONE * (1.0 + 0.25 * level)
		charge_ring.material_override.albedo_color = CHARGE_COLORS[level]
