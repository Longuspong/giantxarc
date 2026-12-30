class_name Models
## Körper der Giants aus Grundformen. Trägt body, core, legs und die Knoten der Teile ein.

static func build(b: Boss) -> void:
	match b.def.model:
		"rammbock": _rammbock(b)
		"marder": _marder(b)
		_: push_error("Kein Modell: " + b.def.model)

## Bewegung je Bild, nach dem Verhalten.
static func animate(b: Boss, delta: float) -> void:
	if b.def.model == "marder":
		_move_marder(b, delta)

static func _rammbock(b: Boss) -> void:
	var body := b.body
	for x in [-1.3, 1.3]:
		for z in [-1.1, 1.2]:
			b.legs.append(Kit.box(body, Vector3(0.6, 1.2, 0.7), Kit.FRAME, Vector3(x, 0.6, z), 0.05))
	Kit.box(body, Vector3(2.5, 1.2, 3.4), Kit.STEEL, Vector3(0, 1.6, 0), 0.06)
	Kit.box(body, Vector3(2.54, 0.22, 3.44), Kit.F10, Vector3(0, 1.3, 0), 0.0)
	Kit.box(body, Vector3(1.3, 0.9, 1.0), Kit.FRAME, Vector3(0, 1.55, 2.0), 0.05)
	Kit.box(body, Vector3(0.9, 0.16, 0.08), Kit.DANGER, Vector3(0, 1.75, 2.52), 0.0, true)
	for x in [-0.6, 0.6]:
		Kit.cyl(body, 0.28, 1.1, Kit.FRAME, Vector3(x, 2.6, -1.0), 8, 0.05)
	b.core = Kit.cyl(body, 0.55, 0.3, Kit.ENEMY, Vector3(0, 2.32, 0.2), 6, 0.05, true)
	b.parts.head.nodes = [
		Kit.box(body, Vector3(2.3, 1.3, 0.45), Kit.F10, Vector3(0, 1.2, 2.75), 0.05),
		Kit.box(body, Vector3(0.3, 0.3, 0.9), Kit.CHROME, Vector3(0.95, 1.9, 2.8), 0.04),
		Kit.box(body, Vector3(0.3, 0.3, 0.9), Kit.CHROME, Vector3(-0.95, 1.9, 2.8), 0.04),
	]
	for side in ["left", "right"]:
		var x := 1.55 if side == "left" else -1.55
		b.parts[side].nodes = [
			Kit.box(body, Vector3(0.6, 1.3, 1.8), Kit.STEEL, Vector3(x, 2.0, 0.4), 0.05),
			Kit.box(body, Vector3(0.64, 0.2, 1.84), Kit.F10, Vector3(x, 2.35, 0.4), 0.0),
		]
	var tail := Node3D.new()
	tail.position = Vector3(0, 1.6, -1.7)
	body.add_child(tail)
	Kit.box(tail, Vector3(0.45, 0.45, 1.6), Kit.FRAME, Vector3(0, 0, -0.6), 0.05)
	var saw := Kit.cyl(tail, 0.95, 0.18, Kit.CHROME, Vector3(0, 0, -1.6), 10, 0.05)
	saw.rotation.z = PI / 2
	b.parts.tail.nodes = [saw]
	if b.parts.has("spike"):
		var horn := Kit.cyl(body, 0.22, 1.6, Kit.DANGER, Vector3(0, 3.0, 0.9), 5, 0.05)
		horn.rotation.x = 0.6
		b.parts.spike.nodes = [horn]

# ---------------------------------------------------------------- Drahtmarder

const GRAPHITE := Color("3a4056")
const MAGENTA := Color("ff5fb8")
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
		# Rückenkamm, wird nach hinten kleiner.
		l.prism([Vector2(0.32, 0.3), Vector2(-0.1, 0.36), Vector2(-0.55, [0.95, 0.8, 0.62][k]), Vector2(-0.38, 0.3)], 0.09, Kit.CHROME)
		for s in [-1.0, 1.0]:
			l.light(Vector3(0.04, 0.06, 0.7), Vector3(s * w * 0.5, 0.03, 0), MAGENTA)
		l.commit(n, mats)
		spine.append(n)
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
		m.light(Vector3(0.14, 0.05, 0.05), Vector3(s * 0.17, 0.2, 1.08), MAGENTA, Vector3(0.2, s * 0.35, 0))
	m.commit(mask, mats)
	b.parts.mask.nodes = [mask]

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
		l.light_prism([Vector2(1.6, 0.42), Vector2(0.95, 0.86), Vector2(0.2, 0.82), Vector2(-0.35, 0.45), Vector2(-0.4, 0.54), Vector2(0.18, 0.95), Vector2(1.0, 0.97)], 0.05, MAGENTA, Vector3.ZERO, flat)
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
			l.light(Vector3(0.1, 0.05, 0.5), Vector3(0, 0.16, -0.6), MAGENTA, Vector3(0.2, 0, 0))
		l.commit(at, mats)
		chain.append(at)
		at = _joint(at, Vector3(0, 0, -0.37))
	b.rig = {"spine": spine, "head": head, "legs": legs, "scythes": scythes, "tail": chain, "run": 0.0, "yaw": b.rotation.y, "bend": 0.0}

static func _move_marder(b: Boss, delta: float) -> void:
	var r: Dictionary = b.rig
	var now := Time.get_ticks_msec() * 0.001
	var w := 1.0 - exp(-10.0 * delta)
	r.run += delta * (3.0 + b.pace * 1.7) if b.pace > 0.1 else 0.0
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
	# Schweif hängt nach und peitscht beim passenden Angriff.
	var lash: float = 0.0
	if b.attack == "whip":
		lash = 0.32 if b.state == "windup" else (-0.32 if b.state == "recover" and b.timer > b.move.recover * 0.5 else 0.0)
	for k in r.tail.size():
		var goal := Vector3(0.16 - k * 0.07 + sin(now * 2.4 - k * 0.7) * 0.05, -r.bend * 0.35 + sin(now * (2.0 + b.pace) - k * 0.8) * (0.09 + 0.08 * stride) + lash, 0)
		r.tail[k].rotation = r.tail[k].rotation.lerp(goal, clampf(w * (1.6 - k * 0.12), 0.0, 1.0))
