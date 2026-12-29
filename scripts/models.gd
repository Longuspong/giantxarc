class_name Models
## Körper der Giants aus Grundformen. Trägt body, core, legs und die Knoten der Teile ein.

static func build(b: Boss) -> void:
	match b.def.model:
		"rammbock": _rammbock(b)
		_: push_error("Kein Modell: " + b.def.model)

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
