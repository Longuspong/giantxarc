class_name Models
## Körper der Giants aus Grundformen. Trägt body, core, legs und die Knoten der Teile ein.

static func build(b: Boss) -> void:
	match b.def.model:
		"rammbock": _rammbock(b)
		"marder": _marder(b)
		"pruefstand": _pruefstand(b)
		_: push_error("Kein Modell: " + b.def.model)

## Bewegung je Bild, nach dem Verhalten.
static func animate(b: Boss, delta: float) -> void:
	match b.def.model:
		"rammbock": _move_rammbock(b, delta)
		"marder": _move_marder(b, delta)
		"pruefstand": _move_pruefstand(b, delta)

## Fortschritt des Ausholens 0..1, und wie frisch der Schlag danach ist (1 = gerade eben, 0 = vorbei).
static func _wind(b: Boss) -> float:
	if b.state != "windup":
		return 0.0
	return clampf(1.0 - b.timer / (b.move.windup if b.fresh else b.move.again), 0.0, 1.0)

static func _after(b: Boss, time: float) -> float:
	return clampf((b.timer - b.move.recover + time) / time, 0.0, 1.0) if b.state == "recover" else 0.0

static func _rammbock(b: Boss) -> void:
	var body := b.body
	var legs := []
	for x in [-1.3, 1.3]:
		for z in [-1.1, 1.2]:
			var hip := _joint(body, Vector3(x, 1.25, z))
			Kit.box(hip, Vector3(0.6, 1.2, 0.7), Kit.FRAME, Vector3(0, -0.65, 0), 0.05)
			Kit.box(hip, Vector3(0.66, 0.16, 0.76), Kit.F10, Vector3(0, -0.95, 0), 0.0)
			legs.append(hip)
	Kit.box(body, Vector3(2.5, 1.2, 3.4), Kit.STEEL, Vector3(0, 1.6, 0), 0.06)
	Kit.box(body, Vector3(2.54, 0.22, 3.44), Kit.F10, Vector3(0, 1.3, 0), 0.0)
	# Mörserrohre auf dem Rücken, fahren beim Aufladen aus.
	var stacks := []
	for x in [-0.6, 0.6]:
		var pipe := _joint(body, Vector3(x, 2.6, -1.0))
		Kit.cyl(pipe, 0.28, 1.1, Kit.FRAME, Vector3.ZERO, 8, 0.05)
		Kit.cyl(pipe, 0.34, 0.16, Kit.F10, Vector3(0, 0.5, 0), 8, 0.03)
		stacks.append(pipe)
	b.core = Kit.cyl(body, 0.55, 0.3, Kit.ENEMY, Vector3(0, 2.32, 0.2), 6, 0.05, true)
	# Kopf mit Hals: holt zum Biss nach hinten aus.
	var head := _joint(body, Vector3(0, 1.55, 1.5))
	Kit.box(head, Vector3(1.3, 0.9, 1.0), Kit.FRAME, Vector3(0, 0, 0.5), 0.05)
	Kit.box(head, Vector3(0.9, 0.16, 0.08), Kit.DANGER, Vector3(0, 0.2, 1.02), 0.0, true)
	var jaw := _joint(head, Vector3(0, -0.35, 0.5))
	Kit.box(jaw, Vector3(1.1, 0.22, 1.1), Kit.STEEL, Vector3(0, -0.1, 0.45), 0.04)
	for x in [-0.36, 0.0, 0.36]:
		Kit.box(jaw, Vector3(0.16, 0.26, 0.16), Kit.CHROME, Vector3(x, 0.1, 0.9), 0.02)
	b.parts.head.nodes = [
		Kit.box(head, Vector3(2.3, 1.3, 0.45), Kit.F10, Vector3(0, -0.35, 1.25), 0.05),
		Kit.box(head, Vector3(0.3, 0.3, 0.9), Kit.CHROME, Vector3(0.95, 0.35, 1.3), 0.04),
		Kit.box(head, Vector3(0.3, 0.3, 0.9), Kit.CHROME, Vector3(-0.95, 0.35, 1.3), 0.04),
	]
	# Strahlkugel vor dem Maul, wächst beim Aufladen.
	var orb := SphereMesh.new()
	orb.radius = 0.5
	orb.height = 1.0
	orb.radial_segments = 10
	orb.rings = 5
	var ball := Kit.mesh(head, orb, Kit.PHASE, Vector3(0, 0.35, 1.9), 0.0, true)
	ball.visible = false
	for side in ["left", "right"]:
		var x := 1.55 if side == "left" else -1.55
		b.parts[side].nodes = [
			Kit.box(body, Vector3(0.6, 1.3, 1.8), Kit.STEEL, Vector3(x, 2.0, 0.4), 0.05),
			Kit.box(body, Vector3(0.64, 0.2, 1.84), Kit.F10, Vector3(x, 2.35, 0.4), 0.0),
		]
	var tail := _joint(body, Vector3(0, 1.6, -1.7))
	Kit.box(tail, Vector3(0.45, 0.45, 1.6), Kit.FRAME, Vector3(0, 0, -0.6), 0.05)
	var saw := Kit.cyl(tail, 0.95, 0.18, Kit.CHROME, Vector3(0, 0, -1.6), 10, 0.05)
	saw.rotation.z = PI / 2
	b.parts.tail.nodes = [saw]
	if b.parts.has("spike"):
		var horn := Kit.cyl(body, 0.22, 1.6, Kit.DANGER, Vector3(0, 3.0, 0.9), 5, 0.05)
		horn.rotation.x = 0.6
		b.parts.spike.nodes = [horn]
	b.rig = {"head": head, "jaw": jaw, "tail": tail, "saw": saw, "legs": legs, "stacks": stacks, "orb": ball, "run": 0.0,
		"glow": {"orb": [ball]}, "hull": [[body], [head]], "limbs": [[tail]], "skip": [ball]}

## Jeder Angriff hat seine eigene Haltung beim Ausholen, damit man ihn ohne rote Fläche erkennt.
static func _move_rammbock(b: Boss, delta: float) -> void:
	var r: Dictionary = b.rig
	var now := Time.get_ticks_msec() * 0.001
	var k := _wind(b)
	var ease_k := smoothstep(0.0, 0.7, k)
	var pos := Vector3(0, sin(now * 1.8) * 0.03, 0)
	var rot := Vector3.ZERO
	var head := Vector3(sin(now * 1.3) * 0.04, 0, 0)
	var head_z := 1.5
	var jaw := 0.0
	var tail := sin(now * 1.6) * 0.12
	var stack := 0.0
	var step := 0.0
	var quick := 9.0
	var orb := 0.0
	r.run += delta * b.pace * 2.1
	if b.pace > 0.1:
		step = 0.5 if b.pace < 8.0 else 0.95
		pos.y += absf(sin(r.run)) * 0.08
	var hit := 0.0
	match b.state:
		"windup":
			match b.attack:
				"slam":  # bäumt sich auf
					rot.x = -0.5 * ease_k
					pos = Vector3(0, 0.75 * ease_k, -0.3 * ease_k)
				"bite":  # Kopf weit zurück, Maul auf
					head = Vector3(-0.55 * ease_k, 0, 0)
					head_z = 1.5 - 0.55 * ease_k
					jaw = 0.75 * ease_k
					pos.z = -0.35 * ease_k
				"tail":  # dreht die Hüfte ein
					tail = 1.25 * ease_k
					rot.y = -0.35 * ease_k
				"charge":  # duckt sich, scharrt
					pos = Vector3(0, -0.12, -0.75 * ease_k)
					rot.x = 0.14 * ease_k
					head = Vector3(0.28 * ease_k, 0, 0)
					r.legs[1].rotation.x = sin(now * 16.0) * 0.5
				"beam":  # Kopf hoch, Kugel wächst
					rot.x = -0.12 * ease_k
					head = Vector3(-0.15 * ease_k, 0, 0)
					jaw = 0.5 * ease_k
					orb = 0.25 + 1.15 * k
				"mortar":  # senkt die Front, Rohre fahren aus
					rot.x = 0.3 * ease_k
					pos.y = -0.1 * ease_k
					stack = 0.6 * ease_k
			if b.charging():  # zittert unter der Ladung
				pos.x += sin(now * 55.0) * 0.03 * k
		"active":
			quick = 22.0
			match b.attack:
				"charge":
					rot.x = 0.12
					head.x = 0.25
				"beam":
					orb = 1.5 + 0.2 * sin(now * 40.0)
					jaw = 0.6
					var line: Array = b._lines()
					if line.size() == 1:
						rot.y = clampf(b._forward().signed_angle_to(line[0], Vector3.UP), -0.9, 0.9) * 0.55
						head.y = rot.y * 0.6
		"recover":
			hit = _after(b, 0.3)
			quick = 30.0 if hit > 0.0 else 7.0
			match b.attack:
				"slam":
					rot.x = 0.16 * hit
					pos.y = -0.22 * hit
				"bite":
					head = Vector3(0.22 * hit, 0, 0)
					head_z = 1.5 + 0.9 * hit
				"tail":
					tail = -1.35 * hit
					rot.y = 0.35 * hit
				"mortar":
					stack = -0.3 * hit
		"down":  # liegt auf der Seite und strampelt
			quick = 11.0
			rot.z = 0.95 if b.timer > 0.7 else 0.95 * b.timer / 0.7
			pos.y = -0.25
			pos.x = -0.5
			step = 0.35
			r.run += delta * 7.0
	# Zwischen den Bissen schnappt der Kopf vor, obwohl er schon wieder ausholt.
	if b.state == "windup" and not b.fresh and b.attack == "bite" and k < 0.45:
		head_z = 1.5 + 0.9 * (1.0 - k / 0.45)
		quick = 30.0
	var w := 1.0 - exp(-quick * delta)
	b.body.position = b.body.position.lerp(pos, w)
	b.body.rotation = b.body.rotation.lerp(rot, w)
	r.head.rotation = r.head.rotation.lerp(head, w)
	r.head.position.z = lerpf(r.head.position.z, head_z, w)
	r.jaw.rotation.x = lerpf(r.jaw.rotation.x, jaw, w)
	r.tail.rotation.y = lerpf(r.tail.rotation.y, tail, w)
	r.saw.rotation.x += delta * (14.0 if b.attack == "tail" and b.state == "windup" else 1.5)
	for s in r.stacks:
		s.position.y = lerpf(s.position.y, 2.6 + stack, w)
	r.orb.visible = orb > 0.0
	r.orb.scale = Vector3.ONE * maxf(0.05, orb)
	for i in 4:
		if b.state == "windup" and b.attack == "charge" and i == 1:
			continue
		var phase: float = r.run + (0.0 if i in [0, 3] else PI)
		r.legs[i].rotation.x = lerpf(r.legs[i].rotation.x, sin(phase) * step - b.body.rotation.x * 0.8, 1.0 - exp(-20.0 * delta))

# ---------------------------------------------------------------- Prüfstand

## Übungsgegner: Sockel mit Panzerplatte, Kabelarm und offener Stelle; der Ring oben lädt auf.
static func _pruefstand(b: Boss) -> void:
	var body := b.body
	Kit.cyl(body, 1.35, 0.3, Kit.FRAME, Vector3(0, 0.15, 0), 8, 0.05)
	Kit.cyl(body, 0.62, 2.3, Kit.STEEL, Vector3(0, 1.35, 0), 8, 0.05)
	Kit.cyl(body, 0.68, 0.24, Kit.F10, Vector3(0, 0.9, 0), 8, 0.0)
	b.core = Kit.cyl(body, 0.4, 0.3, Kit.ENEMY, Vector3(0, 2.65, 0), 6, 0.05, true)
	var ring := Kit.cyl(body, 0.8, 0.26, Kit.CHROME, Vector3(0, 2.35, 0), 8, 0.05)
	b.parts.plate.nodes = [
		Kit.box(body, Vector3(0.35, 1.5, 1.3), Kit.F10, Vector3(1.25, 1.3, 0.1), 0.05),
		Kit.box(body, Vector3(0.4, 0.2, 1.34), Kit.INK, Vector3(1.25, 1.3, 0.1), 0.0),
	]
	var arm := _joint(body, Vector3(-0.6, 1.5, 0.1))
	var cable := Kit.cyl(arm, 0.14, 1.1, COIL, Vector3(-0.45, 0, 0), 7, 0.04)
	cable.rotation.z = PI / 2
	Kit.box(arm, Vector3(0.5, 0.5, 0.5), Kit.CHROME, Vector3(-1.05, 0, 0), 0.05)
	b.parts.cable.nodes = [arm]
	b.rig = {"glow": {"ring": [ring, b.core]}, "ring": ring, "fall": 0.0, "hull": [[body]]}

static func _move_pruefstand(b: Boss, delta: float) -> void:
	var tilt := 0.5 if b.state == "down" else (0.06 * sin(Time.get_ticks_msec() * 0.05) * _wind(b))
	b.body.rotation.z = lerpf(b.body.rotation.z, tilt, 1.0 - exp(-12.0 * delta))
	b.rig.ring.position.y = lerpf(b.rig.ring.position.y, 2.35 + 0.5 * _wind(b), 1.0 - exp(-14.0 * delta))

# ---------------------------------------------------------------- Drahtmarder

const GRAPHITE := Color("3a4056")
const EMBER := Kit.FIRE             # glühende Kabel
const COIL := Color("b56a3c")   # Kupferdraht

static func _joint(parent: Node3D, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	parent.add_child(n)
	return n

## Lang und niedrig: Kopf, drei Rumpfglieder, vier schmale Beine, zwei Sicheln, langer Kabelschweif.
static func _marder(b: Boss) -> void:
	var mats := {"solid": Kit.batch_mat("toon"), "ink": Kit.batch_mat("ink"), "glow": Kit.batch_mat("glow")}
	var spine := []
	# Rumpfglieder: Brust, Mitte, Hüfte.
	for k in 3:
		var n := _joint(b.body, Vector3(0, [1.12, 1.18, 1.05][k], [0.95, -0.15, -1.2][k]))
		var l := Monarc.Limb.new()
		var w: float = [1.15, 0.92, 1.0][k]
		l.plate(Vector2(w * 0.72, 1.12), Vector2(w, 1.0), 0.34, GRAPHITE, Vector3(0, -0.16, 0))
		l.plate(Vector2(w, 1.0), Vector2(w * 0.5, 0.72), 0.34, Kit.STEEL if k != 1 else GRAPHITE, Vector3(0, 0.18, 0))
		# Drahtwicklung zwischen den Gliedern.
		if k < 2:
			for r in 2:
				l.cyl(0.36, 0.36, 0.1, COIL, Vector3(0, 0, -0.52 - r * 0.13), Vector3(PI / 2, 0, 0), 9)
			l.glow.cyl(0.33, 0.33, 0.06, EMBER, Vector3(0, 0, -0.585), 9, Vector3(PI / 2, 0, 0))
		for s in [-1.0, 1.0]:
			l.light(Vector3(0.04, 0.06, 0.7), Vector3(s * w * 0.5, 0.03, 0), EMBER)
		l.commit(n, mats)
		spine.append(n)
		# Rückenkamm: Panzerplatten, werden nach hinten kleiner und brechen zusammen ab.
		var fin := _joint(n, Vector3.ZERO)
		l = Monarc.Limb.new()
		var tall: float = [1.0, 0.86, 0.66][k]
		l.prism([Vector2(0.36, 0.3), Vector2(-0.1, 0.4), Vector2(-0.58, tall), Vector2(-0.42, 0.3)], 0.1, Kit.CHROME)
		for s in [-1.0, 1.0]:
			l.plate(Vector2(0.14, 0.62), Vector2(0.08, 0.36), 0.16, Kit.F10 if k == 1 else Kit.CHROME, Vector3(s * 0.26, 0.38, -0.12), Vector3(0.1, 0, s * 0.5))
		l.commit(fin, mats)
		b.parts.crest.nodes.append(fin)
	b.core = Kit.cyl(spine[1], 0.27, 0.16, Kit.ENEMY, Vector3(0, 0.4, 0.22), 6, 0.04, true)

	# Kopf unter der Maske: dunkel, schmaler Kiefer, zwei Augen.
	var head := _joint(spine[0], Vector3(0, 0.12, 0.72))
	var h := Monarc.Limb.new()
	h.cyl(0.24, 0.2, 0.3, COIL, Vector3(0, -0.02, -0.02), Vector3(PI / 2, 0, 0), 8)
	h.plate(Vector2(0.5, 0.8), Vector2(0.36, 0.5), 0.36, GRAPHITE, Vector3(0, 0.02, 0.5), Vector3(0.12, 0, 0))
	h.plate(Vector2(0.2, 0.44), Vector2(0.3, 0.4), 0.16, Kit.FRAME, Vector3(0, -0.16, 0.82))
	for s in [-1.0, 1.0]:
		h.light(Vector3(0.05, 0.08, 0.2), Vector3(s * 0.23, 0.08, 0.66), Kit.DANGER)
	h.commit(head, mats)
	var mask := _joint(head, Vector3.ZERO)
	var m := Monarc.Limb.new()
	m.plate(Vector2(0.68, 0.98), Vector2(0.44, 0.5), 0.3, Kit.CHROME, Vector3(0, 0.2, 0.6), Vector3(0.2, 0, 0), Vector2(0, -0.1))
	m.prism([Vector2(1.0, 0.18), Vector2(0.6, 0.38), Vector2(0.5, 0.3), Vector2(0.94, 0.02)], 0.16, Kit.F10)
	for s in [-1.0, 1.0]:
		m.prism([Vector2(0.35, 0.28), Vector2(0.12, 0.3), Vector2(-0.35, 0.78), Vector2(0.08, 0.5)], 0.08, Kit.CHROME, Vector3(s * 0.25, 0, 0))
		m.light(Vector3(0.14, 0.05, 0.05), Vector3(s * 0.17, 0.2, 1.08), EMBER, Vector3(0.2, s * 0.35, 0))
	m.commit(mask, mats)
	b.parts.mask.nodes = [mask]

	# Strahlkugel vor dem Maul, wie beim Rammbock: wächst beim Aufladen.
	var orb := SphereMesh.new()
	orb.radius = 0.4
	orb.height = 0.8
	orb.radial_segments = 10
	orb.rings = 5
	var ball := Kit.mesh(head, orb, Kit.PHASE, Vector3(0, 0.1, 1.5), 0.0, true)
	ball.visible = false

	# Beine: Oberschenkel und langer Lauf mit Kralle.
	var legs := []
	for k in 4:
		var s := -1.0 if k % 2 == 0 else 1.0
		var hip := _joint(spine[0 if k < 2 else 2], Vector3(s * 0.55, -0.1, 0.1))
		var l := Monarc.Limb.new()
		l.plate(Vector2(0.16, 0.24), Vector2(0.26, 0.44), 0.62, Kit.STEEL, Vector3(s * 0.06, -0.2, 0), Vector3(0, 0, s * 0.35))
		l.commit(hip, mats)
		var shin := _joint(hip, Vector3(s * 0.16, -0.46, 0))
		l = Monarc.Limb.new()
		l.plate(Vector2(0.12, 0.14), Vector2(0.17, 0.22), 0.5, GRAPHITE, Vector3(0, -0.2, 0))
		l.plate(Vector2(0.24, 0.44), Vector2(0.15, 0.2), 0.12, Kit.CHROME, Vector3(0, -0.44, 0.08), Vector3.ZERO, Vector2(0, -0.06))
		l.commit(shin, mats)
		legs.append([hip, shin])

	# Sicheln: große Klingen an den Schultern.
	var scythes := []
	for side in ["left", "right"]:
		var s := 1.0 if side == "left" else -1.0
		var n := _joint(spine[0], Vector3(s * 0.62, 0.2, 0.1))
		var l := Monarc.Limb.new()
		l.cyl(0.17, 0.17, 0.26, Kit.F10, Vector3(s * 0.08, 0, 0), Vector3(0, 0, PI / 2), 8)
		# Flach liegend: Umriss von oben gesehen, Schneide nach außen.
		var flat := Vector3(0, 0, -s * PI * 0.5 + s * 0.35)
		l.prism([Vector2(-0.3, 0.1), Vector2(0.1, 0.16), Vector2(0.75, 0.52), Vector2(1.6, 0.42), Vector2(0.95, 0.86), Vector2(0.2, 0.82), Vector2(-0.35, 0.45)], 0.07, Kit.CHROME, Vector3.ZERO, flat)
		l.light_prism([Vector2(1.6, 0.42), Vector2(0.95, 0.86), Vector2(0.2, 0.82), Vector2(-0.35, 0.45), Vector2(-0.4, 0.54), Vector2(0.18, 0.95), Vector2(1.0, 0.97)], 0.05, EMBER, Vector3.ZERO, flat)
		l.commit(n, mats)
		b.parts[side].nodes = [n]
		scythes.append(n)

	# Schweif: Kette aus Kabelgliedern, die Spitze trägt eine Klinge.
	var chain := []
	var at := _joint(spine[2], Vector3(0, 0.12, -0.6))
	var stump := Monarc.Limb.new()
	stump.cyl(0.24, 0.3, 0.24, Kit.F10, Vector3(0, 0, 0.02), Vector3(PI / 2, 0, 0), 8)
	stump.commit(at, mats)
	at = _joint(at, Vector3(0, 0, -0.12))
	b.parts.tail.nodes = [at]
	for k in 7:
		var l := Monarc.Limb.new()
		var r := 0.2 - 0.014 * k
		l.cyl(r, r * 0.92, 0.36, COIL if k % 2 == 0 else GRAPHITE, Vector3(0, 0, -0.2), Vector3(-PI / 2, 0, 0), 7)
		if k == 3:
			l.cyl(0.24, 0.24, 0.12, Kit.F10, Vector3(0, 0, -0.02), Vector3(PI / 2, 0, 0), 8)
			b.parts.tip.nodes = [at]
		if k == 6:
			l.prism([Vector2(-0.2, -0.1), Vector2(-0.2, 0.12), Vector2(-0.7, 0.42), Vector2(-1.35, 0.1), Vector2(-0.7, -0.06)], 0.08, Kit.CHROME)
			l.light(Vector3(0.1, 0.05, 0.5), Vector3(0, 0.16, -0.6), EMBER, Vector3(0.2, 0, 0))
		l.commit(at, mats)
		chain.append(at)
		at = _joint(at, Vector3(0, 0, -0.37))
	b.rig = {"spine": spine, "head": head, "legs": legs, "scythes": scythes, "tail": chain, "run": 0.0, "yaw": b.rotation.y, "bend": 0.0,
		"orb": ball, "glow": {"legs": legs.map(func(l): return l[1]), "orb": [ball]}, "hull": [[spine[0]], [spine[1]], [spine[2]], [head]], "skip": [ball]}

static func _move_marder(b: Boss, delta: float) -> void:
	var r: Dictionary = b.rig
	var now := Time.get_ticks_msec() * 0.001
	var w := 1.0 - exp(-10.0 * delta)
	r.run += delta * (3.0 + b.pace * 1.7) if b.pace > 0.1 else 0.0
	b.body.position.y = b.lift
	b.body.rotation.z = lerpf(b.body.rotation.z, 1.0 if b.state == "down" and b.timer > 0.5 else 0.0, w)
	# Der Körper biegt sich in die Kurve.
	var turn := wrapf(b.rotation.y - r.yaw, -PI, PI) / maxf(delta, 0.001)
	r.yaw = b.rotation.y
	r.bend = lerpf(r.bend, clampf(turn * 0.09, -0.45, 0.45), w)
	var stride: float = clampf(b.pace / 6.0, 0.0, 1.2)
	var crouch := 0.0
	var spread := 0.0
	if b.state == "windup":
		crouch = 0.22
		spread = 0.5
	elif b.state == "active" and b.move.shape == "dash":
		spread = -0.35
	for k in 3:
		var n: Node3D = r.spine[k]
		n.position.y = [1.12, 1.18, 1.05][k] - crouch * [1.0, 0.6, 0.2][k] + sin(r.run * 2.0 - k * 1.2) * 0.1 * stride + sin(now * 2.0 - k) * 0.02
		n.rotation = Vector3(cos(r.run * 2.0 - k * 1.2) * 0.12 * stride + crouch * 0.4, -r.bend * (k - 0.6) * 0.9 + sin(r.run - k * 0.9) * 0.1 * stride, 0)
		n.position.x = -r.bend * [0.1, -0.12, 0.3][k]
	r.head.rotation = Vector3(-crouch * 0.6 + sin(now * 1.7) * 0.05, r.bend * 0.6, 0)
	for k in 4:
		# Vorder- und Hinterpaar versetzt: Galopp.
		var phase: float = r.run * 2.0 + (0.0 if k < 2 else 2.4) + (0.5 if k % 2 == 0 else 0.0)
		var swing := sin(phase) * 0.8 * stride
		r.legs[k][0].rotation.x = lerpf(r.legs[k][0].rotation.x, swing + (0.35 if k < 2 else -0.35) * crouch * 3.0, 0.5)
		r.legs[k][1].rotation.x = lerpf(r.legs[k][1].rotation.x, maxf(0.0, cos(phase)) * 0.9 * stride + crouch, 0.5)
	for k in 2:
		var s := 1.0 if k == 0 else -1.0
		r.scythes[k].rotation = r.scythes[k].rotation.lerp(Vector3(sin(now * 2.0 + k) * 0.05, s * spread, s * (0.12 + spread * 0.3)), w)
	r.orb.visible = b.attack == "wires" and b.charging()
	r.orb.scale = Vector3.ONE * (0.25 + 1.1 * _wind(b))
	# Schweif hängt nach und peitscht beim passenden Angriff.
	var lash: float = 0.0
	if b.attack == "whip":
		lash = 0.32 if b.state == "windup" else (-0.32 if b.state == "recover" and b.timer > b.move.recover * 0.5 else 0.0)
	for k in r.tail.size():
		var goal := Vector3(0.16 - k * 0.07 + sin(now * 2.4 - k * 0.7) * 0.05, -r.bend * 0.35 + sin(now * (2.0 + b.pace) - k * 0.8) * (0.09 + 0.08 * stride) + lash, 0)
		r.tail[k].rotation = r.tail[k].rotation.lerp(goal, clampf(w * (1.6 - k * 0.12), 0.0, 1.0))
