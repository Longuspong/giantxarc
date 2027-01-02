class_name Player
extends Node3D
## Der Monarc: Bewegung, Waffe ziehen und wegstecken, Ausweichen, Waffenkombos, Fähigkeiten, Reparatur.

const MAX_STAMINA := 100.0
const STAMINA_REGEN := 30.0
const RADIUS := 0.6
const DODGE_COST := 28.0
const SPRINT_COST := 24.0   # je s, nur im Kampf
const AMBUSH_PAUSE := 5.0   # Hinterhalt höchstens so oft
const HOLD_TO_HOLSTER := 0.75

var game  # main.gd
var weapon := "blades"
var stats := {}
var max_hp := 100.0
var hits := 0
var hp := 100.0
var stamina := MAX_STAMINA
var meter := 0.0          # Klingen und Schwert: 0..100, Hammer: 0..3 Patronen
var overdrive := 0.0
var stance := {}          # laufende Haltung des Schwerts, siehe Weapons.STANCES
var stance_time := 0.0
var stance_pick := 0.0    # Restzeit zum Wählen
var calm := 0.0           # so lange kein Treffer mehr
var rush := 0.0           # kurz schneller nach einem Impuls (Kombination)
var ambush := 0.0         # nächster Treffer nach dem Ausweichen sitzt (Kombination)
var ambush_wait := 0.0
var module_cd := 0.0
var repairs := 3
var facing := Vector3(0, 0, 1)
var moving := false
var drawn := false        # Waffe in der Hand
var sprinting := false
var winded := false       # Ausdauer beim Rennen leer: erst wieder Luft holen

var state := "idle"       # idle, gear (ziehen/wegstecken), attack, charge, dodge, hurt, repair, dead
var timer := 0.0
var invuln := 0.0
var attack := {}
var attack_done := false
var attack_hit := false   # der Schlag hat etwas getroffen
var last_kind := ""       # leicht oder schwer
var combo := 0
var chain := 0            # Schläge in Folge, für die Wut
var combo_window := 0.0
var charge := 0.0
var shown_level := 0
var charge_label: Label3D
var queued := ""
var dodge_want := 0.0     # gemerkter Druck auf Ausweichen
var dodge_held := 0.0
var dodge := {}           # Werte des laufenden Ausweichens
var dodge_dir := Vector3.ZERO
var dodge_from := Vector3.ZERO
var dash_hit := []        # schon getroffene Gegner dieses Dashs
var dash_free := 0.0      # Restzeit für den zweiten, freien Dash
var follow := 0.0         # kurz nach dem Ausweichen: besonderer Anschlussschlag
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
	for t in ["invuln", "module_cd", "combo_window", "overdrive", "rush", "ambush", "ambush_wait", "stance_time", "stance_pick", "dodge_want", "dash_free", "follow"]:
		set(t, maxf(0.0, get(t) - delta))
	if stance_time <= 0.0:
		stance = {}
	_cool_down(delta)
	var move := _move_input()
	moving = move != Vector3.ZERO
	_read_input(delta)
	_recover_stamina(delta)
	if dodge_want > 0.0 and _can_dodge():
		_start_dodge(move)

	match state:
		"idle":
			if moving:
				facing = move.normalized()
				position += move * _speed() * delta
			if Input.is_action_just_pressed("repair") and repairs > 0 and hp < max_hp:
				state = "repair"
				timer = 1.1
			elif queued != "":
				_start_action()
			elif drawn and dodge_held > HOLD_TO_HOLSTER:
				toggle_gear()
		"gear":
			timer -= delta
			position += move * _speed() * 0.6 * delta
			if timer <= 0.0:
				state = "idle"
		"attack":
			_run_attack(delta)
		"charge":
			charge += delta
			stamina = maxf(0.0, stamina - Weapons.HAMMER_CHARGE_COST * delta)
			if moving or game.by_mouse():  # ohne Stick bleibt der Blick, wo er ist
				_aim(Weapons.HAMMER_CHARGE[3])
			position += move * 2.0 * delta
			# Ist die Ausdauer leer, schlägt er von selbst zu.
			if not Input.is_action_pressed("heavy") or stamina <= 0.0:
				if stamina <= 0.0:
					game.count("ausdauer_leer")
				_release_charge()
		"dodge":
			timer -= delta
			position += dodge_dir * dodge.length / dodge.time * delta
			if weapon == "blades":
				_cut_through()
			if timer <= 0.0:
				state = "idle"
				follow = 0.35
		"repair":
			timer -= delta
			position += move * 2.2 * delta
			if timer <= 0.0:
				repairs -= 1
				hp = min(max_hp, hp + 45.0)
				game.count("kits")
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

func _read_input(delta: float) -> void:
	dodge_held = dodge_held + delta if Input.is_action_pressed("dodge") else 0.0
	if Input.is_action_just_pressed("holster") and state == "idle":
		toggle_gear()
	if drawn and Input.is_action_just_pressed("dodge"):
		dodge_want = 0.35
	# Haltung wählen: Die drei Kampftasten haben solange eine andere Bedeutung.
	if stance_pick > 0.0:
		for key in Weapons.STANCES:
			if Input.is_action_just_pressed(key):
				_take_stance(key)
		return
	# Am Touchscreen: Knopf halten führt die Kombo fort.
	if Input.is_action_just_pressed("attack") or (game.use_touch and Input.is_action_pressed("attack")):
		queued = "attack"
	if not drawn:
		return
	if Weapons.DEFS[weapon].heavy and (Input.is_action_just_pressed("heavy") or (Weapons.DEFS[weapon].chain and game.use_touch and Input.is_action_pressed("heavy"))):
		queued = "heavy"
	if Input.is_action_just_pressed("skill"):
		_use_skill()

## Mit weggesteckter Waffe läuft er schneller und kann rennen; das kostet nur im Kampf Ausdauer.
func _speed() -> float:
	var d: Dictionary = Weapons.DEFS[weapon]
	var speed: float = (d.move if drawn else d.run) * stats.move
	return speed * (Weapons.SPRINT if sprinting else 1.0) * (Weapons.OVERDRIVE.speed if overdrive > 0.0 else 1.0) * (1.2 if rush > 0.0 else 1.0)

func _recover_stamina(delta: float) -> void:
	sprinting = not drawn and moving and state == "idle" and dodge_held > 0.0 and not winded
	if sprinting and game.fighting():
		stamina = maxf(0.0, stamina - SPRINT_COST * delta)
		winded = stamina <= 0.0
	elif not state in ["dodge", "charge"]:
		stamina = minf(MAX_STAMINA, stamina + STAMINA_REGEN * delta)
		winded = winded and stamina < MAX_STAMINA * 0.3

## Die Wut des Schwerts sinkt erst, wenn man eine Weile nicht trifft.
func _cool_down(delta: float) -> void:
	calm += delta
	if weapon == "sword" and calm > Weapons.RAGE_CALM and stance_pick <= 0.0:
		meter = maxf(0.0, meter - Weapons.RAGE_LOSS * delta)

func toggle_gear() -> void:
	drawn = not drawn
	state = "gear"
	timer = Weapons.DRAW_TIME if drawn else Weapons.HOLSTER_TIME
	queued = ""
	combo = 0
	stance_pick = 0.0
	GameLog.add("waffe_bereit", {"an": drawn})

func _move_input() -> Vector3:
	var v := Input.get_vector("left", "right", "up", "down")
	if game.touch and game.touch.stick != Vector2.ZERO:
		v = game.touch.stick
	# Bildschirmrichtungen auf die um 45° gedrehte Iso-Kamera abbilden.
	return Vector3(v.x, 0, v.y).rotated(Vector3.UP, game.CAM_YAW)

## Zum passenden Ziel drehen, siehe main.aim_direction().
func _aim(a: Dictionary) -> void:
	var dir: Vector3 = game.aim_direction(self, Damage.main_type(_mix(a)), a.range + a.lunge, a.get("aim", Weapons.DEFS[weapon].aim))
	if dir != Vector3.ZERO:
		facing = dir

# ---------------------------------------------------------------- Ausweichen

func dodge_cost() -> float:
	return 0.0 if dash_free > 0.0 else DODGE_COST * stats.dodge_cost

## Schwere Schläge lassen sich erst abbrechen, wenn der Hieb durch ist.
func _can_dodge() -> bool:
	if not drawn or stamina < dodge_cost():
		return false
	return state in ["idle", "charge", "repair"] or (state == "attack" and (attack_done or attack.get("cancel", false)))

func _start_dodge(move: Vector3) -> void:
	dodge = Weapons.DODGE[weapon]
	var second := dash_free > 0.0
	if second:
		dodge = dodge.merged(Weapons.DASH[1], true)
	stamina -= dodge_cost()
	dash_free = 0.0
	dash_hit = []
	dodge_want = 0.0
	if stats.ambush > 0 and ambush_wait <= 0.0:
		ambush = 1.5
	dodge_dir = move.normalized() if move != Vector3.ZERO else facing
	dodge_from = position
	facing = dodge_dir
	state = "dodge"
	timer = dodge.time
	invuln = maxf(invuln, dodge.safe)
	queued = ""
	charge_ring.visible = false
	game.count("freier_dash" if second else "ausgewichen")

## Schnitt-Dash: trifft jeden Gegner auf dem Weg einmal, am liebsten an einem Teil zum Abtrennen.
func _cut_through() -> void:
	var cut: Dictionary = Weapons.DASH[1] if dodge.has("damage") else Weapons.DASH[0]
	for t in game.critters.duplicate() + game.world.bosses:
		if t in dash_hit or not t.in_reach(position, cut.range):
			continue
		var hit := _make_hit(cut)
		hit["to"] = dodge_from + dodge_dir * (dodge.length + 0.5)
		if t.take_hit(dodge_from, dodge_dir, hit):
			dash_hit.append(t)
			_landed()
			game.swing(position, facing, 2.3, 360, Damage.COLORS.slash)
			game.hitstop(0.04)
			if not dodge.has("damage"):
				dash_free = Weapons.DASH_WINDOW + timer

# ---------------------------------------------------------------- Angriffe

func _run_attack(delta: float) -> void:
	var rate: float = attack.rate
	timer += delta * rate
	var hit_at: float = attack.windup
	if timer < hit_at + 0.05:
		position += facing * (attack.lunge / (hit_at + 0.05)) * delta * rate
	if not attack_done and timer >= hit_at:
		attack_done = true
		_resolve_attack()
	elif attack.get("interrupts", false) and not attack_hit and timer >= hit_at * 0.5 and timer < hit_at + 0.15:
		_catch_jump()
	if timer >= hit_at + attack.recover:
		state = "idle"
		combo_window = 0.5
	elif attack_done and queued != "" and (queued == "attack" or Weapons.DEFS[weapon].chain) and timer >= hit_at + attack.recover * 0.5:
		combo_window = 0.5
		_start_action()

## Springt ein Giant in einen schweren Hieb hinein, zählt der schon in der zweiten Hälfte des Ausholens und kurz danach.
func _catch_jump() -> void:
	for b in game.world.bosses:
		if b.jumping() and b.in_reach(position, attack.range + 0.4):
			facing = Kit.flat(b.position - position).normalized()
			timer = maxf(timer, attack.windup)
			attack_done = true
			attack["range"] = attack.range + 0.4
			_resolve_attack()
			return

func _start_action() -> void:
	var kind := queued
	queued = ""
	if combo_window <= 0.0 and follow <= 0.0:
		combo = 0
		chain = 0
	# Direkt aus dem Ausweichen gibt es eigene Schläge.
	if follow > 0.0 and weapon != "hammer":
		follow = 0.0
		combo = 1
		_start_attack(Weapons.LINKS["scissor" if weapon == "blades" else ("thrust" if kind == "attack" else "rollcut")], kind)
		return
	if kind == "heavy" and weapon == "hammer":
		state = "charge"
		charge = 0.0
		shown_level = 0
		combo = 0
		_aim(Weapons.HAMMER_CHARGE[3].merged({"aim": Weapons.DEFS.hammer.aim}, true))
		return
	var list := Weapons.moves(weapon, kind, stance)
	var own: bool = stance.has(kind)  # eigene Schlagfolge der Haltung, ohne Übergänge
	if own and kind != last_kind:
		combo = 0
	var a: Dictionary = list[combo % list.size()]
	combo += 1
	if Weapons.DEFS[weapon].chain and not own and combo > 1 and kind != last_kind:
		if kind == "attack":  # S A: Rückhand, die Kombo läuft weiter
			a = Weapons.LINKS.back
			combo = 1
		elif combo == 3:      # A A S: schneller Aufwärtshieb
			a = Weapons.LINKS.up
			combo = 0
	if not drawn:             # ziehen und schlagen in einer Bewegung
		drawn = true
		dodge_held = -100.0   # wer noch auf Rennen drückt, steckt sie nicht gleich wieder weg
		a = a.merged({"windup": a.windup + 0.12}, true)
	_start_attack(a, kind)

## Die Schläge, die als Nächstes auf den beiden Tasten liegen (nur zum Anzeigen des Ziels).
func next_attacks() -> Array:
	var step := combo if combo_window > 0.0 or state == "attack" else 0
	var out := []
	for kind in (["attack", "heavy"] if weapon == "sword" else ["attack"]):
		var list := Weapons.moves(weapon, kind, stance)
		out.append(list[step % list.size()])
	return out

func _start_attack(a: Dictionary, kind: String) -> void:
	_aim(a)
	last_kind = kind
	chain += 1
	attack = a.duplicate()
	attack["rate"] = (Weapons.OVERDRIVE.speed if overdrive > 0.0 else 1.0) * (1.2 if rush > 0.0 else 1.0) * stats.speed * (stance.get("light_speed", 1.0) if kind == "attack" else 1.0)
	attack_done = false
	attack_hit = false
	state = "attack"
	timer = 0.0
	if kind == "heavy":
		game.count("schwer")
		if a.get("interrupts", false):
			for b in game.world.bosses:
				b.tried_to_interrupt(position)

func charge_level() -> int:
	for i in range(3, -1, -1):
		if charge >= Weapons.HAMMER_CHARGE_TIMES[i]:
			return i
	return 0

func _release_charge() -> void:
	var level := charge_level()
	var a: Dictionary = Weapons.HAMMER_CHARGE[level].duplicate()
	if level >= 2 and meter >= 1.0:
		meter -= 1.0
		a["damage"] = a.damage * 1.5
		a["blast"] = true
	charge_ring.visible = false
	_start_attack(a, "heavy")

## Schadensarten eines Schlags; eine Haltung macht alle Schläge zu ihrer Art.
func _mix(a: Dictionary) -> Dictionary:
	return stance.get("mix", a.mix)

## Was ein Schlag beim Gegner ankommen lässt: Waffe, Stufe, Haltung, Krit.
func _make_hit(a: Dictionary) -> Dictionary:
	var chance: float = stats.crit + (Weapons.OVERDRIVE.crit if overdrive > 0.0 else 0.0)
	var crit := ambush > 0.0 or randf() < chance
	return {"damage": a.damage * stats.damage * (Weapons.CRIT_FACTOR if crit else 1.0), "mix": _mix(a), "crit": crit,
		"part": {"break": stats["break"], "sever": stats.sever, "rip": 2.0 if stats.rip > 0 and hits % stats.rip == stats.rip - 1 else 1.0},
		"stagger": a.stagger * stance.get("stagger", 1.0), "reach": a.range, "arc": a.get("arc", 360),
		"element": Weapons.DEFS[weapon].element, "interrupts": a.get("interrupts", false)}

func _resolve_attack() -> void:
	var hit := _make_hit(attack)
	var heavy := last_kind == "heavy"
	game.swing(position, facing, attack.range, attack.arc, Damage.COLORS[Damage.main_type(hit.mix)])
	if attack.get("blast", false):
		game.ring(position + facing * 2.0, 3.0, Kit.ENEMY)
		game.shake(0.45)
	if heavy and stance.has("wave"):
		_send_wave(hit)
	var landed := false
	for t in game.critters.duplicate() + game.world.bosses:
		landed = t.take_hit(position, facing, hit) or landed
	if not landed:
		return
	attack_hit = true
	_landed()
	match weapon:
		"hammer":
			if attack.get("loads", false):
				_fill(Weapons.DEFS.hammer.gain)
			game.hitstop(0.1)
			game.vibrate(35)
			game.shake(0.22)
		"sword":
			game.hitstop(0.085 if heavy else 0.04)
			game.shake(0.18 if heavy else 0.0)
			if heavy:
				game.vibrate(25)
		_:
			game.hitstop(0.03)

## Nach jedem Treffer: Leiste füllen, Hinterhalt verbraucht.
func _landed() -> void:
	hits += 1
	calm = 0.0
	if ambush > 0.0:
		ambush = 0.0
		ambush_wait = AMBUSH_PAUSE
	match weapon:
		"blades":
			if overdrive <= 0.0:
				_fill(Weapons.DEFS.blades.gain)
		"sword":  # längere Kombos machen wütender
			if stance.is_empty():
				_fill(Weapons.DEFS.sword.gain + minf(chain, 4) * 0.5 + (1.0 if last_kind == "heavy" else 0.0))

func _fill(amount: float) -> void:
	meter = min(Weapons.DEFS[weapon].meter_max, meter + amount * stats.meter)

func _send_wave(hit: Dictionary) -> void:
	var w := Wave.new()
	w.game = game
	w.dir = facing
	w.hit = hit.merged({"damage": hit.damage * stance.wave, "stagger": hit.stagger * stance.wave, "arc": Weapons.WAVE.arc, "interrupts": false}, true)
	w.position = position
	game.world.add_child(w)

# ---------------------------------------------------------------- Fähigkeit

func skill_ready() -> bool:
	return module_cd <= 0.0 if weapon == "hammer" else meter >= Weapons.DEFS[weapon].meter_max

## Füllstand der Fähigkeit 0..1; läuft sie gerade, die Restzeit.
func skill_level() -> float:
	if overdrive > 0.0:
		return overdrive / Weapons.OVERDRIVE.time
	if stance_time > 0.0:
		return stance_time / Weapons.STANCE_TIME
	return meter / Weapons.DEFS[weapon].meter_max

func _use_skill() -> void:
	if not skill_ready():
		return
	match weapon:
		"blades":
			meter = 0.0
			overdrive = Weapons.OVERDRIVE.time
			game.count("ueberladen")
			game.popup(position, "ÜBERLADEN!", Kit.PHASE)
			game.ring(position, 2.5, Kit.PHASE)
		"sword":
			stance_pick = Weapons.STANCE_PICK
			queued = ""
		"hammer":
			_fire_impulse()

func _take_stance(key: String) -> void:
	stance = Weapons.STANCES[key]
	stance_time = Weapons.STANCE_TIME
	stance_pick = 0.0
	meter = 0.0
	queued = ""
	game.popup(position, stance.name + " STANCE", Kit.PHASE)
	game.ring(position, 2.5, Kit.PHASE)
	game.vibrate(30)
	game.count("haltung_" + stance.id)
	GameLog.add("haltung", {"id": stance.id})

func _fire_impulse() -> void:
	var i: Dictionary = Weapons.IMPULSE
	module_cd = i.cooldown * stats.impulse_cd
	game.ring(position, i.range, Kit.SHIELD)
	game.shake(0.3)
	game.count("impuls")
	for c in game.critters.duplicate():
		c.take_hit(position, facing, {"damage": 30.0, "reach": i.range, "arc": 360})
	for b in game.world.bosses:
		if b.impulse(position, i.range, stats.impulse_part, stats.impulse_stun):
			rush = stats.impulse_rush

func damage(amount: float, from: Vector3, source := "") -> void:
	if invuln > 0.0 or state == "dead" or game.over:
		return
	hp -= amount
	GameLog.add("schaden", {"von": source, "wert": amount})
	game.count("erlitten", amount)
	game.popup(position, "-%d" % amount, Kit.DANGER, 1)
	game.shake(0.3)
	game.vibrate(80)
	charge_ring.visible = false
	queued = ""
	stance_pick = 0.0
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
	if state == "dodge" and weapon != "sword":
		# Zwei Nachbilder je Ausweichen.
		if ghosts < 2 and timer < dodge.time * (0.95 - 0.4 * ghosts):
			ghosts += 1
			body.ghost(game.world)
	else:
		ghosts = 0
	if state == "charge":
		var level := charge_level()
		charge_ring.visible = true
		charge_ring.scale = Vector3.ONE * (1.0 + 0.25 * level)
		charge_ring.material_override.albedo_color = CHARGE_COLORS[level]
