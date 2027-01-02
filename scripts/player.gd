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
var item := "blades"      # die Waffe aus der Schmiede, siehe Items.WEAPONS
var weapon := "blades"    # ihre Klasse: Bewegungen und Rolle
var look := {}            # angelegte Rüstung je Platz
var stats := {}
var max_hp := 100.0
var hits := 0
var hp := 100.0
var stamina := MAX_STAMINA
var meter := 0.0          # Klingen und Schwert: 0..100, Hammer: 0..4 Patronen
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
var burning := 0.0        # brennt so lange, Ausweichen löscht
var parry := 0.0          # Fenster für den Konter der Axt
var revenge := 0.0        # Zeit bis zum nächsten Treffer der Vergeltung
var since_dodge := 9.0
var perfect := false      # dieses Ausweichen war schon perfekt
var dodges := 0
var facing := Vector3(0, 0, 1)
var moving := false
var drawn := false        # Waffe in der Hand
var sprinting := false
var winded := false       # Ausdauer beim Rennen leer: erst wieder Luft holen

var state := "idle"       # idle, gear (ziehen/wegstecken), attack, flurry, charge, block, revenge, dodge, hurt, repair, dead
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
var route := ""           # "after" = leichte Schläge nach einem aufgeladenen
var smash := 0            # wievielter aufgeladener Schlag in Folge, 0..2
var smash_good := false   # der letzte traf mit mindestens Stufe 2
var lead := false         # kam aus A A
var air := false          # aus dem Sprung aufgeladen
var height := 0.0         # so hoch ist der Körper gerade
var dodged_under := false
var flurry := {}          # laufende Serie der Klingen
var strikes := 0          # zählt alle Schläge
var pressed_at := 0       # so viele waren es beim letzten Druck auf SCHLAG
var power := 0.0          # gehaltener Schlag der Axt, 0..1
var shown_level := 0
var charge_label: Label3D
var marker: Label3D
var queued := ""
var holding := false     # SCHWER ist gedrückt und noch nicht umgesetzt (Hammer, Axt)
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
	marker = Label3D.new()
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
	body.build(weapon, Items.WEAPONS[item].element, look)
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

## Anlaufen und Ausrollen statt Schalter: so lange bis zum vollen Tempo und bis zum Stillstand.
const START := 0.07
const STOP := 0.10

var velo := Vector3.ZERO           # Tempo am Boden; rollt auch in einen Schlag hinein aus
var gaze := INF                    # Blickwinkel des Körpers, zieht weich nach. Für Treffer zählt facing.
var foot := 0                      # welcher Schritt zuletzt aufkam

func _run_on(goal: Vector3, delta: float) -> void:
	var top := maxf(maxf(goal.length(), velo.length()), 1.0)
	velo = velo.move_toward(goal, top * delta / (STOP if goal == Vector3.ZERO else START))
	position += velo * delta

func _physics_process(delta: float) -> void:
	if state == "dead" or game.over:
		return
	for t in ["invuln", "module_cd", "combo_window", "overdrive", "rush", "ambush", "ambush_wait", "stance_time", "stance_pick", "dodge_want", "dash_free", "follow", "parry"]:
		set(t, maxf(0.0, get(t) - delta))
	if stance_time <= 0.0:
		stance = {}
	since_dodge += delta
	_cool_down(delta)
	_burn(delta)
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
			_run_on(move * _speed(), delta)
			if Input.is_action_just_pressed("repair") and repairs > 0 and hp < max_hp:
				state = "repair"
				timer = 1.1
			elif queued != "":
				_start_action()
			elif drawn and dodge_held > HOLD_TO_HOLSTER:
				toggle_gear()
		"gear":
			timer -= delta
			_run_on(move * _speed() * 0.6, delta)
			if timer <= 0.0:
				state = "idle"
		"attack":
			_run_on(Vector3.ZERO, delta)
			_run_attack(delta)
		"charge":
			charge += delta * (Weapons.CHAIN_RATE if smash > 0 else 1.0)
			stamina = maxf(0.0, stamina - Weapons.HAMMER_CHARGE_COST * stats.hold_cost * (Weapons.AIR.cost if air else 1.0) * delta)
			if moving or game.by_mouse():  # ohne Stick bleibt der Blick, wo er ist
				_aim(Weapons.HAMMER_CHARGE[3])
			_run_on(move * (Weapons.AIR.walk if air else 2.0), delta)
			# Ist die Ausdauer leer, schlägt er von selbst zu.
			if not Input.is_action_pressed("heavy") or stamina <= 0.0:
				if stamina <= 0.0:
					game.count("ausdauer_leer")
				_release_charge()
		"flurry":
			_run_flurry(move, delta)
		"block":
			if moving or game.by_mouse():
				_aim(Weapons.RELEASE.merged({"aim": 0.0}))
			_run_on(move * Weapons.AXE.walk, delta)
			if not Input.is_action_pressed("heavy"):
				parry = Weapons.AXE.parry
				_start_attack(Weapons.RELEASE, "heavy")
		"revenge":
			timer -= delta
			revenge -= delta
			if moving:
				facing = facing.slerp(move.normalized(), minf(1.0, 7.0 * delta)).normalized()
			position += facing * Weapons.REVENGE.speed * delta
			if revenge <= 0.0:
				revenge += Weapons.REVENGE.every
				_strike(Weapons.REVENGE, true)
			if timer <= 0.0:
				state = "idle"
				GameLog.add("vergeltung", {})
		"dodge":
			timer -= delta
			position += dodge_dir * dodge.length / dodge.time * delta
			if weapon == "blades":
				_cut_through()
			# Hammer: wer im Sprung SCHWER drückt, bleibt gleich oben.
			if timer <= 0.0 or (weapon == "hammer" and queued == "heavy" and timer < dodge.time * 0.5):
				state = "idle"
				follow = 0.35
				velo = dodge_dir * _speed() * (1.0 if moving else 0.5)  # aus dem Ausweichen weiterlaufen
		"repair":
			timer -= delta
			_run_on(move * 2.2, delta)
			if timer <= 0.0:
				repairs -= 1
				hp = min(max_hp, hp + stats.kit_heal)
				game.count("kits")
				game.popup(position, "+%d" % stats.kit_heal, Color("2f8f5b"))
				state = "idle"
		"hurt":
			timer -= delta
			position += knock * delta
			velo = Vector3.ZERO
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
	if Input.is_action_just_pressed("attack"):
		pressed_at = strikes
	if Input.is_action_just_pressed("attack") or (game.use_touch and Input.is_action_pressed("attack")):
		queued = "attack"
	if not drawn:
		return
	if Weapons.DEFS[weapon].heavy and (Input.is_action_just_pressed("heavy") or (Weapons.DEFS[weapon].chain and game.use_touch and Input.is_action_pressed("heavy"))):
		queued = "heavy"
		holding = not Weapons.DEFS[weapon].chain
	# Wer zu früh drückt oder dabei getroffen wird, muss nicht neu drücken: Gehalten zählt, sobald er frei ist.
	holding = holding and Input.is_action_pressed("heavy")
	if holding and queued == "" and not state in ["charge", "block"]:
		queued = "heavy"
	if Input.is_action_just_pressed("skill"):
		_use_skill()

## Mit weggesteckter Waffe läuft er schneller und kann rennen; das kostet nur im Kampf Ausdauer.
func _speed() -> float:
	var d: Dictionary = Weapons.DEFS[weapon]
	var speed: float = (d.move if drawn else d.run) * stats.move
	return speed * (Weapons.SPRINT if sprinting else 1.0) * (_boost().speed if overdrive > 0.0 else 1.0) * (1.2 if rush > 0.0 else 1.0)

func _recover_stamina(delta: float) -> void:
	sprinting = not drawn and moving and state == "idle" and dodge_held > 0.0 and not winded
	if sprinting and game.fighting():
		stamina = maxf(0.0, stamina - SPRINT_COST * delta)
		winded = stamina <= 0.0
	elif not state in ["dodge", "charge", "block", "flurry"]:
		stamina = minf(MAX_STAMINA, stamina + STAMINA_REGEN * delta)
		winded = winded and stamina < MAX_STAMINA * 0.3

## Die Wut des Schwerts sinkt erst, wenn man eine Weile nicht trifft.
func _cool_down(delta: float) -> void:
	calm += delta
	if weapon == "sword" and calm > Weapons.RAGE_CALM and stance_pick <= 0.0:
		meter = maxf(0.0, meter - Weapons.RAGE_LOSS * delta)

## Kabelbrand: kleiner Schaden alle halbe Sekunde, bis er ausgeht oder man ausweicht.
func _burn(delta: float) -> void:
	if burning <= 0.0:
		return
	var was := burning
	burning = maxf(0.0, burning - delta)
	if floorf(was * 2.0) != floorf(burning * 2.0):
		game.burst(position + Vector3(0, 1.0, 0), Kit.FIRE, 2)
		hp = maxf(1.0, hp - 2.0)  # bringt niemanden allein um
		game.count("erlitten", 2.0)

func ignite(time: float) -> void:
	if time <= 0.0 or state == "dodge" or airborne():
		return
	if burning <= 0.0:
		game.popup(position, "BRENNT! Ausweichen löscht", Kit.FIRE)
	burning = maxf(burning, time)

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
	return state in ["idle", "charge", "block", "repair", "flurry"] or (state == "attack" and (attack_done or attack.get("cancel", false)))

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
	since_dodge = 0.0
	perfect = false
	dodges += 1
	if burning > 0.0:
		burning = 0.0
		game.popup(position, "GELÖSCHT", Kit.SHIELD)
	dodge_dir = move.normalized() if move != Vector3.ZERO else facing
	dodge_from = position
	facing = dodge_dir
	if weapon == "hammer" and move == Vector3.ZERO:
		dodge_dir = Vector3.ZERO
	state = "dodge"
	timer = dodge.time
	invuln = maxf(invuln, dodge.safe)
	queued = ""
	charge_ring.visible = false
	game.dust(position, 0.36, 4, -dodge_dir * 1.3)
	game.count("freier_dash" if second else "ausgewichen")

## Gerade erst von dodge_from weg? Dann prüft der Giant, ob es dort getroffen hätte.
func just_left() -> bool:
	return since_dodge < 0.32 and not perfect

## Perfekt ausgewichen: Der Angriff hätte getroffen.
func slipped() -> void:
	if perfect:
		return
	perfect = true
	game.count("perfekt")
	game.popup(position, "PERFEKT", Kit.PHASE)
	game.ring(position, 1.8, Kit.PHASE)
	if stats.perfect > 0.0 and overdrive <= 0.0 and stance.is_empty():
		_fill(Weapons.DEFS[weapon].meter_max * stats.perfect)

## Schnitt-Dash: trifft jeden Gegner auf dem Weg einmal, am liebsten an einem Teil zum Abtrennen.
func _cut_through() -> void:
	var cut: Dictionary = Weapons.DASH[1] if dodge.has("damage") else Weapons.DASH[0]
	for t in game.critters.duplicate() + game.world.bosses:
		if t in dash_hit or not t.in_reach(position, cut.range):
			continue
		var hit := _make_hit(cut).merged({"load": Items.WEAPONS[item].get("load", 1.0)})
		hit["to"] = dodge_from + dodge_dir * (dodge.length + 0.5)
		if t.take_hit(dodge_from, dodge_dir, hit):
			dash_hit.append(t)
			_landed()
			game.swing(position, facing, 2.3, 230, Damage.COLORS.slash, -1.0, 0.7)
			game.hitstop(0.04)
			if not dodge.has("damage"):
				dash_free = Weapons.DASH_WINDOW + timer

# ---------------------------------------------------------------- Angriffe

func _run_attack(delta: float) -> void:
	var rate: float = attack.rate
	var hit_at: float = attack.windup
	# Axt: gehalten lädt der Schlag kurz vor dem Treffer auf.
	if attack.get("hold", false) and power < 1.0 and timer >= hit_at * 0.55 and not attack_done and Input.is_action_pressed("attack"):
		power = minf(1.0, power + delta / Weapons.HOLD.time)
		if moving:
			_aim(attack)
		if power >= 1.0:
			game.ring(position, 2.0, CHARGE_COLORS[2])
			game.vibrate(30)
		return
	timer += delta * rate
	if timer < hit_at + 0.05:
		position += facing * (attack.lunge / (hit_at + 0.05)) * delta * rate
	if not attack_done and timer >= hit_at:
		attack_done = true
		_resolve_attack()
		# Klingen: neu gedrückt und gehalten wird aus dem Schlag eine Serie. Durchgehaltene Kombos laufen normal weiter.
		if attack.has("flurry") and Input.is_action_pressed("attack") and pressed_at >= strikes - 1 and stamina > 5.0:
			state = "flurry"
			flurry = Weapons.FLURRY[attack.flurry]
			timer = flurry.every
			game.count("serie_" + attack.flurry)
			return
	elif attack_done and attack.has("again") and timer >= hit_at + attack.again:
		attack.erase("again")
		_strike(attack, false)
	elif attack.get("interrupts", false) and not attack_hit and timer >= hit_at * 0.5 and timer < hit_at + 0.15:
		_catch_jump()
	if timer >= hit_at + attack.recover:
		state = "idle"
		combo_window = 0.5
	elif attack_done and queued != "" and (queued != "heavy" or Weapons.DEFS[weapon].chain or weapon == "hammer") and not attack.has("again") and timer >= hit_at + attack.recover * 0.5:
		combo_window = 0.5
		_start_action()
	elif attack_done and moving and queued == "" and timer >= hit_at + attack.recover * (0.85 if last_kind == "heavy" else 0.6):
		# Wer weiterlaufen will, muss das Auspendeln nicht abwarten.
		state = "idle"
		combo_window = 0.5

## Serie der Klingen: trifft, bis man loslässt oder die Ausdauer leer ist.
func _run_flurry(move: Vector3, delta: float) -> void:
	stamina = maxf(0.0, stamina - flurry.cost * stats.hold_cost * delta)
	if moving or game.by_mouse():
		_aim(flurry.merged({"lunge": 0.0}))
	_run_on(move * flurry.speed, delta)
	timer -= delta * attack.rate
	if timer <= 0.0:
		timer += flurry.every
		_strike(flurry, false)
	if state == "flurry" and (stamina <= 0.0 or not Input.is_action_pressed("attack")):
		state = "idle"
		combo_window = 0.5

## In der Luft beim Aufladen, bis der Hammer unten ist.
func airborne() -> bool:
	return air and (state == "charge" or (state == "attack" and not attack_done))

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
	if kind == "skill":
		if skill_ready():
			_start_attack(Weapons.QUAKE, "skill")
		return
	if combo_window <= 0.0 and follow <= 0.0:
		combo = 0
		chain = 0
		route = ""
	# Direkt aus dem Ausweichen gibt es eigene Schläge.
	if follow > 0.0 and weapon in ["blades", "sword"]:
		follow = 0.0
		combo = 1
		var link: Dictionary = Weapons.LINKS["whirl" if weapon == "blades" else ("thrust" if kind == "attack" else "rollcut")]
		if dodge.has("damage"):  # nach dem zweiten Dash lässt sich der Drehangriff halten
			link = link.merged({"flurry": "cyclone"})
		_start_attack(link, kind)
		return
	if kind == "heavy" and weapon == "axe":
		state = "block"
		holding = false
		combo = 0
		_aim(Weapons.RELEASE)
		return
	if kind == "heavy" and weapon == "hammer":
		_start_charge()
		return
	if weapon == "hammer" and last_kind == "heavy" and combo_window > 0.0:
		route = "after"
		combo = 0
	var list := Weapons.AFTER if route == "after" else Weapons.moves(weapon, kind, stance)
	var own: bool = stance.has(kind)  # eigene Schlagfolge der Haltung, ohne Übergänge
	if own and kind != last_kind:
		combo = 0
	if kind == last_kind and combo >= list.size():  # nach dem letzten Schlag beginnt sie von vorn, samt L L S
		combo = 0
	var a: Dictionary = list[combo % list.size()]
	combo += 1
	if route == "after" and combo == list.size():
		route = ""
		combo = 0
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
		var list := Weapons.AFTER if weapon == "hammer" and combo_window > 0.0 and (route == "after" or last_kind == "heavy") else Weapons.moves(weapon, kind, stance)
		out.append(Weapons.LINKS.whirl if weapon == "blades" and follow > 0.0 else list[step % list.size()])
	return out

func _start_attack(a: Dictionary, kind: String) -> void:
	_aim(a)
	last_kind = kind
	chain += 1
	strikes += 1
	attack = a.duplicate()
	attack["rate"] = (_boost().speed if overdrive > 0.0 else 1.0) * (1.2 if rush > 0.0 else 1.0) * stats.speed * (stance.get("light_speed", 1.0) if kind == "attack" else 1.0)
	attack_done = false
	attack_hit = false
	power = 0.0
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

## Aufladen: der wievielte Schlag in Folge, aus A A heraus oder aus dem Sprung?
func _start_charge() -> void:
	var on: bool = combo_window > 0.0 and last_kind == "heavy" and follow <= 0.0
	air = follow > 0.0
	dodged_under = false
	lead = not air and combo_window > 0.0 and last_kind == "attack" and route == "" and combo == 2
	smash = (smash + 1) % Weapons.SMASHES.size() if on else 0
	if on and smash_good:
		_load(Weapons.SMASHES[smash - 1].get("chain", 0))
	smash_good = false
	follow = 0.0
	state = "charge"
	holding = false
	charge = 0.0
	shown_level = 0
	combo = 0
	route = ""
	_aim(Weapons.HAMMER_CHARGE[3].merged({"aim": Weapons.DEFS.hammer.aim}, true))

## So viele Patronen zündet der Schlag, wenn man jetzt loslässt.
func shells() -> int:
	return mini(charge_level(), int(meter + 0.01))

func _release_charge() -> void:
	var level := charge_level()
	var used := shells()
	var how: Dictionary = Weapons.AIR if air else Weapons.SMASHES[smash]
	var a: Dictionary = Weapons.HAMMER_CHARGE[level].duplicate()
	for k in ["windup", "lunge", "arc", "pose"]:
		if how.has(k):
			a[k] = how[k]
	a["damage"] = a.damage * Weapons.BLAST[used] * how.more
	a["stagger"] = a.stagger * how.more
	a["gives"] = (how.get("refund", 0) if level >= 2 else 0) + (Weapons.LEAD_REFUND if lead and level >= 1 else 0)
	a["level"] = level
	a["blast"] = used
	a["slam"] = smash == 2 and used == 3
	meter -= used
	charge_ring.visible = false
	if used > 0:
		game.count("patronen", used)
	_start_attack(a, "heavy")

## Patronen laden oder erstatten.
func _load(count: int) -> void:
	if count <= 0:
		return
	_fill(count)
	# Links neben der Figur, damit die Ladeanzeige frei bleibt.
	game.popup(position + Vector3(-2.2, 0, 0).rotated(Vector3.UP, game.CAM_YAW), "+%d PATRONE%s" % [count, "N" if count > 1 else ""], Kit.F10)
	game.vibrate(15)

## Schadensarten eines Schlags; eine Haltung macht alle Schläge zu ihrer Art.
func _mix(a: Dictionary) -> Dictionary:
	return stance.get("mix", a.mix)

## Was ein Schlag beim Gegner ankommen lässt: Waffe, Stufe, Haltung, Krit.
func _make_hit(a: Dictionary) -> Dictionary:
	var boosted := overdrive > 0.0
	var chance: float = stats.crit + (_boost().crit if boosted else 0.0)
	var crit := ambush > 0.0 or randf() < chance
	var element: String = Items.WEAPONS[item].element
	var more := 1.0 + Weapons.HOLD.more * power
	return {"damage": a.damage * more * stats.damage * (Weapons.CRIT_FACTOR if crit else 1.0), "mix": _mix(a), "crit": crit,
		"part": {"break": stats["break"], "sever": stats.sever, "rip": 2.0 if stats.rip > 0 and hits % stats.rip == stats.rip - 1 else 1.0},
		"stagger": a.stagger * more * stance.get("stagger", 1.0) * (Damage.TITAN_FORCE if element == "titan" else 1.0), "reach": a.range, "arc": a.get("arc", 360),
		"element": element, "share": a.get("share", _boost().get("share", Damage.SHARE) if boosted else Damage.SHARE), "interrupts": a.get("interrupts", false)}

## Überladen, bei manchen Waffen durch etwas Eigenes ersetzt.
func _boost() -> Dictionary:
	return Items.WEAPONS[item].get("boost", Weapons.OVERDRIVE)

func _resolve_attack() -> void:
	if attack.get("impulse", false):
		_fire_impulse()
	_strike(attack, last_kind == "heavy")

## Wie die Sichel zur Pose läuft: [Drehsinn, Neigung]; steil von oben = mit Staub am Boden.
const ARCS := {"saber_r": [1.0, 0.15], "saber_l": [-1.0, 0.15], "cut_r": [-1.0, 0.25], "cut_l": [1.0, 0.25], "iai": [-1.0, 0.1],
	"kesa": [1.0, -0.6], "gyaku": [-1.0, -0.6], "hammer": [-1.0, 1.1], "chop": [-1.0, 0.9], "over": [-1.0, 1.1], "leap": [-1.0, 1.1],
	"rise": [1.0, 1.1], "upper": [1.0, 1.1], "reap_r": [1.0, 0.1], "reap_l": [-1.0, 0.1], "whirl_r": [1.0, 0.1], "whirl_l": [-1.0, 0.1], "spin": [-1.0, 0.1],
	"twirl": [1.0, 0.1], "cyclone": [1.0, 0.1], "swat": [1.0, 0.2], "round": [-1.0, 1.1], "hop": [-1.0, 1.1], "double": [-1.0, 0.9],
	"whirl": [1.0, 0.1], "backswing": [-1.0, 0.8], "skyfall": [-1.0, 1.1], "plunge": [1.0, 0.1], "quake": [-1.0, 1.1]}

func _strike(a: Dictionary, heavy: bool) -> void:
	var hit := _make_hit(a)
	if a.get("counter", false):
		hit["load_more"] = Items.WEAPONS[item].get("load", 0.0)
	var path: Array = ARCS.get(a.get("pose", "spin"), [1.0, 0.1])
	if path[1] > 0.8 and path[0] < 0.0:  # von oben auf den Boden
		game.dust(position + facing * a.range * 0.75, 0.42, 6)
	game.swing(position, facing, a.range, minf(a.arc, 150.0) if path[1] > 0.7 else a.arc, Kit.FIRE if hit.share > 0.5 and hit.element == "fire" else Damage.COLORS[Damage.main_type(hit.mix)], path[0], path[1])
	var blast: int = a.get("blast", 0)
	if blast > 0:
		game.ring(position + facing * 2.0, 1.6 + 0.8 * blast, Kit.ENEMY)
		game.dust(position + facing * 2.0, 0.3 + 0.1 * blast, 4 * blast)
		game.shake(0.2 + 0.15 * blast)
	hit["slam"] = a.get("slam", false)
	if heavy and stance.has("wave"):
		_send_wave(hit)
	var landed := false
	for t in game.critters.duplicate() + game.world.bosses:
		landed = t.take_hit(position, facing, hit) or landed
	for f in game.world.finds.duplicate():
		if f.take_hit(position, facing, hit) and not landed:
			game.hitstop(0.03)
	if not landed:
		return
	attack_hit = true
	_landed()
	if overdrive <= 0.0 and stance.is_empty() and weapon != "hammer":
		_fill(a.get("fill", 0.0))  # ganze Kombos laden die Leiste schneller
	match weapon:
		"hammer":
			_load(a.get("gives", 0))
			smash_good = heavy and a.get("level", 0) >= 2
			game.hitstop((0.09 + 0.03 * blast) if heavy else 0.06)
			game.vibrate(35 + 20 * blast)
			game.shake(0.24 if heavy else 0.14)
		"sword":
			game.hitstop(0.085 if heavy else 0.04)
			game.shake(0.18 if heavy else 0.0)
			if heavy:
				game.vibrate(25)
		"axe":
			if state != "revenge":
				game.hitstop(0.07 + 0.05 * power)
				game.shake(0.14 + 0.14 * power)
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
				_fill(Weapons.DEFS.blades.gain * 0.4 if state == "flurry" else Weapons.DEFS.blades.gain + minf(chain, 5) * 0.3)
		"axe":
			if state != "revenge":
				_fill(Weapons.DEFS.axe.gain)
		"sword":  # längere Kombos machen wütender
			if stance.is_empty():
				_fill(Weapons.DEFS.sword.gain + minf(chain, 5) * 0.7 + (1.0 if last_kind == "heavy" else 0.0))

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
	return module_cd <= 0.0 and meter >= 0.99 if weapon == "hammer" else meter >= Weapons.DEFS[weapon].meter_max

## Füllstand der Fähigkeit 0..1; läuft sie gerade, die Restzeit.
func skill_level() -> float:
	if overdrive > 0.0:
		return overdrive / Weapons.OVERDRIVE.time
	if state == "revenge":
		return timer / Weapons.REVENGE.time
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
			var tint := Kit.FIRE if Items.WEAPONS[item].element == "fire" else Kit.PHASE
			game.popup(position, _boost().get("text", "ÜBERLADEN!"), tint)
			game.ring(position, 2.5, tint)
		"sword":
			stance_pick = Weapons.STANCE_PICK
			queued = ""
		"hammer":
			if state in ["idle", "charge"] or (state == "attack" and attack_done):
				_start_attack(Weapons.QUAKE, "skill")
			else:
				queued = "skill"
		"axe":
			if not state in ["idle", "attack", "block"]:
				return
			meter = 0.0
			state = "revenge"
			timer = Weapons.REVENGE.time
			revenge = 0.15
			queued = ""
			_aim(Weapons.RELEASE)
			game.count("vergeltung")
			game.popup(position, "VERGELTUNG!", Kit.PHASE)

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

## Der Hammer schlägt auf: Jetzt läuft die Welle los.
func _fire_impulse() -> void:
	meter -= 1.0
	module_cd = Weapons.IMPULSE.cooldown * stats.impulse_cd
	game.shake(0.3)
	game.count("impuls")
	var wave := Impulse.new()
	wave.game = game
	wave.position = position + facing * 1.5
	game.world.add_child(wave)

func damage(amount: float, from: Vector3, source := "", burns := 0.0, high := false) -> void:
	if airborne() and not high:
		if not dodged_under:
			dodged_under = true
			game.count("unten_durch")
			game.popup(position, "UNTEN DURCH", Kit.SHIELD)
		return
	if state == "dodge" and invuln > 0.0:
		slipped()
	if state == "dead" or game.over:
		return
	if parry > 0.0 and state == "attack" and not attack_done:
		_counter()
		return
	if invuln > 0.0 or state == "revenge":
		return
	if state == "block" and facing.angle_to(Kit.flat(from - position)) < deg_to_rad(105):
		stamina -= amount * Weapons.AXE.block_cost * stats.hold_cost
		_fill(amount * Weapons.AXE.block_fill)
		game.count("geblockt")
		game.popup(position, "GEBLOCKT", Kit.SHIELD)
		game.swing(position, facing, 1.6, 120, Kit.SHIELD)
		game.hitstop(0.06)
		game.vibrate(40)
		knock = Vector3.ZERO
		invuln = 0.25
		if stamina > 0.0:
			return
		stamina = 0.0  # Block durchbrochen: der halbe Schaden kommt an
		invuln = 0.0
		amount = roundf(amount * 0.5)
	hp -= amount
	GameLog.add("schaden", {"von": source, "wert": amount})
	game.count("erlitten", amount)
	game.popup(position, "-%d" % amount, Kit.DANGER, 1)
	game.shake(0.3)
	game.vibrate(80)
	invuln = 0.9
	ignite(burns)
	# Rammwerk: Wer ausholt oder auflädt, bleibt stehen.
	var steady: bool = stats.poise > 0 and hp > 0.0 and (state == "charge" or (state == "attack" and not attack_done))
	if not steady:
		charge_ring.visible = false
		queued = ""
		stance_pick = 0.0
		knock = Kit.flat(position - from).normalized() * 11.0
		state = "hurt"
		timer = 0.4
	if hp <= 0.0:
		hp = 0.0
		state = "dead"
		body.rotation.x = -PI / 2
		body.position.y = 0.3
		game.player_died()

## Genau beim Treffer losgelassen: kein Schaden, sofort der Gegenschlag.
func _counter() -> void:
	parry = 0.0
	invuln = 0.6
	game.count("konter")
	GameLog.add("konter", {})
	game.popup(position, "KONTER!", Kit.PHASE)
	game.hitstop(0.12)
	game.vibrate(60)
	_fill(30.0)
	_start_attack(Weapons.COUNTER.merged({"counter": true}), "heavy")

const CHARGE_COLORS := [Color("e9edf3"), Color("ffd21a"), Color("ff7a1a"), Color("ff2d2d")]

func _show_charge() -> void:
	var active := state == "charge"
	charge_label.visible = active
	var hot := charge_level() if active else 0
	body.show_heat(hot, CHARGE_COLORS[hot])
	if not active:
		return
	var level := charge_level()
	charge_label.text = "■".repeat(level) + "□".repeat(3 - level) + "\n" + "●".repeat(shells()) + "○".repeat(maxi(0, int(meter + 0.01) - shells()))
	charge_label.modulate = CHARGE_COLORS[level]
	if level > shown_level:
		shown_level = level
		game.ring(position, 1.4 + 0.5 * level, CHARGE_COLORS[level])
		game.vibrate(20 + 15 * level)

## Staub unter den Füßen, bei jedem Schritt etwas.
func _kick_dust() -> void:
	var now := int(body.step / PI)
	if now != foot and velo.length() > 5.0 and state == "idle":
		game.dust(position - velo.normalized() * 0.3, 0.36 if sprinting else 0.27, 1, -velo * 0.05)
	foot = now

## Sprunghöhe des Hammers: im Sprung ein Bogen, beim Aufladen oben bleiben, dann hinunter.
func _rise(delta: float) -> void:
	if state == "dodge" and dodge.has("height"):
		height = dodge.height * sin(clampf(1.0 - timer / dodge.time, 0.0, 1.0) * PI)
	elif airborne():
		if state == "charge":
			height = lerpf(height, Weapons.AIR.height + 0.08 * sin(charge * 5.0), 1.0 - exp(-11.0 * delta))
		else:
			height = Weapons.AIR.height * (1.0 - pow(clampf(timer / attack.windup, 0.0, 1.0), 2.0))
	else:
		height = move_toward(height, 0.0, 14.0 * delta)
	marker.position.y = 3.05 + height
	charge_label.position.y = 3.7 + height

func _animate(delta: float) -> void:
	_show_charge()
	_rise(delta)
	var goal := Kit.yaw(facing)
	if gaze == INF:
		gaze = goal
	gaze = lerp_angle(gaze, goal, 1.0 - exp(-delta * (45.0 if state in ["attack", "dodge", "block", "flurry"] else 17.0)))
	rotation.y = gaze
	body.turn = clampf(wrapf(goal - gaze, -PI, PI), -1.0, 1.0)
	_kick_dust()
	body.visible = invuln <= 0.0 or state == "dodge" or int(invuln * 20) % 2 == 0 or state in ["attack", "block", "revenge", "flurry", "charge"]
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
