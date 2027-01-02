class_name Monarc
extends Node3D
## Körper der Spielfigur: bewegliche Glieder, Waffe in der Hand, Posen.
## Nur Aussehen. Zeiten, Treffer und Reichweiten stehen in player.gd und weapons.gd.
## Index 0 = rechte Seite (-X), 1 = linke Seite (+X). Vorne ist +Z.

const LINE := 0.032                       # Tintenumriss
const BLUE := Kit.PLAYER
const BLUE_LIGHT := Color("5d8dec")
const BLUE_DARK := Color("1b48a8")
const WHITE := Kit.CHROME
const GREY := Color("b4bdcb")

## Ein bewegliches Glied: sammelt Bauteile und wird zu höchstens drei Netzen.
class Limb:
	var solid := Kit.Batch.new(true)
	var ink := Kit.Batch.new()
	var glow := Kit.Batch.new()

	static func at(pos: Vector3, rot := Vector3.ZERO) -> Transform3D:
		return Transform3D(Basis.from_euler(rot), pos)

	func box(size: Vector3, color: Color, pos: Vector3, rot := Vector3.ZERO) -> void:
		solid.box(size, color, pos, rot)
		ink.box(size + Vector3.ONE * LINE * 2.0, Kit.INK, pos, rot)

	func cyl(bottom: float, top: float, height: float, color: Color, pos: Vector3, rot := Vector3.ZERO, sides := 8) -> void:
		solid.cyl(bottom, top, height, color, pos, sides, rot)
		ink.cyl(bottom + LINE, top + LINE, height + LINE * 2.0, Kit.INK, pos, sides, rot)

	func plate(bottom: Vector2, top: Vector2, height: float, color: Color, pos: Vector3, rot := Vector3.ZERO, shift := Vector2.ZERO) -> void:
		var more := Vector2.ONE * LINE * 2.0
		solid.frustum(bottom, top, height, color, at(pos, rot), shift)
		ink.frustum(bottom + more, top + more, height + LINE * 2.0, Kit.INK, at(pos, rot), shift)

	func prism(points: Array, thick: float, color: Color, pos := Vector3.ZERO, rot := Vector3.ZERO, outline := true) -> void:
		var shape := PackedVector2Array(points)
		solid.prism(shape, thick, color, at(pos, rot))
		if outline:
			_ink_prism(shape, thick, pos, rot)

	func light_prism(points: Array, thick: float, color: Color, pos := Vector3.ZERO, rot := Vector3.ZERO) -> void:
		glow.prism(PackedVector2Array(points), thick, color, at(pos, rot))
		_ink_prism(PackedVector2Array(points), thick, pos, rot)

	func _ink_prism(shape: PackedVector2Array, thick: float, pos: Vector3, rot: Vector3) -> void:
		if Geometry2D.is_polygon_clockwise(shape):
			shape.reverse()
		for grown in Geometry2D.offset_polygon(shape, LINE, Geometry2D.JOIN_MITER):
			ink.prism(grown, thick + LINE * 2.0, Kit.INK, at(pos, rot))

	func light(size: Vector3, pos: Vector3, color := Kit.OVERSHIELD, rot := Vector3.ZERO) -> void:
		glow.box(size, color, pos, rot)

	func commit(parent: Node3D, mats: Dictionary) -> void:
		for k in ["solid", "ink", "glow"]:
			var m: MeshInstance3D = get(k).commit(parent, mats[k])
			if m and k == "solid":
				m.add_to_group("monarc_solid")
			elif m and k == "ink":
				m.add_to_group("umriss")  # für die Trefferzonen der Giants, siehe outline.gd

var weapon := "blades"
var mats := {}
var flow := 0.0                    # Lauftempo 0..1, weich
var turn := 0.0                    # wie weit der Blick noch nachdreht
var hips: Node3D
var torso: Node3D
var head: Node3D
var arm := []
var elbow := []
var grip := []
var gear := []                     # Waffe je Hand; hängt weggesteckt an Rücken oder Hüfte
var worn := false                  # weggesteckt
var leg := []
var knee := []
var scarf := []
var flames := []
var edge_mat: StandardMaterial3D   # leuchtende Schneiden
var heat: MeshInstance3D           # Ladung des Hammers
var cartridges := []
var step := 0.0                    # Laufzyklus
var deep := 0.0                     # Ausfallschritt: so tief geht der Körper mit
var goal := {}                     # Zielwinkel der aktuellen Pose

var element := "titan"
var armor := {}                    # Platz -> angelegtes Teil, z. B. {"head": "ram_head"}
var edge_color := Kit.PHASE

## Farben je Set: a = Platten, b = zweite Farbe, trim = Kragen, light = Leuchtfugen.
static var LOOKS := {
	"": {"a": WHITE, "b": BLUE, "trim": Kit.F10, "light": Kit.OVERSHIELD},
	"scrap": {"a": Color("c8b28c"), "b": Color("b5622f"), "trim": Color("7f8d8c"), "light": Color("ffd76a")},
	"ram": {"a": Color("8c95a6"), "b": Kit.F10, "trim": Color("2b3244"), "light": Color("ffb347")},
	"wire": {"a": Color("434b63"), "b": Color("e9edf3"), "trim": Color("b56a3c"), "light": Kit.FIRE},
}

func _set_of(slot: String) -> String:
	return armor.get(slot, "").split("_")[0]

func _colors(slot: String) -> Dictionary:
	return LOOKS[_set_of(slot)]

func build(weapon_: String, element_ := "titan", armor_ := {}) -> void:
	weapon = weapon_
	element = element_
	armor = armor_
	if element == "fire":
		edge_color = Kit.FIRE
	mats = {"solid": Kit.batch_mat("toon"), "ink": Kit.batch_mat("ink"), "glow": Kit.batch_mat("glow")}
	scale = Vector3.ONE * 1.12
	hips = _joint(self, Vector3(0, 0.84, 0))
	_build_hips()
	torso = _joint(hips, Vector3(0, 0.08, 0))
	_build_torso()
	head = _joint(torso, Vector3(0, 0.6, 0.02))
	_build_head()
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		_build_leg(side)
		_build_arm(side)
	_build_scarf()
	for i in (2 if weapon == "blades" else 1):
		gear.append(_joint(grip[i], Vector3.ZERO))
	match weapon:
		"blades":
			for i in 2:
				_build_blade(i)
		"sword": _build_sword()
		"hammer": _build_hammer()
		"axe": _build_axe()

## Waffe von der Hand an den Körper hängen oder zurück. Ort und Lage je Waffe.
func wear(on: bool) -> void:
	if worn == on:
		return
	worn = on
	for i in gear.size():
		gear[i].reparent(grip[i] if not on else (hips if weapon == "blades" else torso), false)
		gear[i].transform = Transform3D.IDENTITY
		if not on:
			continue
		var s := -1.0 if i == 0 else 1.0
		match weapon:
			"blades":
				gear[i].position = Vector3(s * 0.4, -0.02, -0.12)
				gear[i].rotation = Vector3(0.35, PI + s * 0.18, s * 1.15)
				gear[i].scale = Vector3.ONE * 0.85
			"sword":  # schräg über dem Rücken, Griff an der rechten Schulter
				gear[i].position = Vector3(-0.42, 0.78, -0.5)
				gear[i].rotation = Vector3(1.0, 0.0, 0.0)
				gear[i].transform.basis = Basis.looking_at(Vector3(-0.52, 1.0, 0.12)) * Basis(Vector3.FORWARD, 1.2)
			"hammer", "axe":  # Kopf oben hinter der linken Schulter
				gear[i].position = Vector3(-0.14, 0.02, -0.56)
				gear[i].transform.basis = Basis.looking_at(Vector3(-0.42, -1.0, 0.1))

## Ruhige Haltung für die Vorschau in der Schmiede, ohne Spielfigur.
func pose_still() -> void:
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		leg[i].rotation = Vector3(0.16 if i == 0 else -0.18, 0, s * 0.09)
		knee[i].rotation.x = 0.14
		var long := weapon in ["axe", "hammer"] and i == 0  # lange Waffen zur Seite gehalten
		arm[i].rotation = Vector3(-0.35 if weapon == "blades" or i == 0 else 0.1, 0, s * (0.85 if long else 0.3))
		elbow[i].rotation.x = -0.6
		if i < grip.size() and (i == 0 or weapon == "blades"):
			_grip(i, {"blades": -0.5, "sword": -0.75, "hammer": 1.35, "axe": 1.35}[weapon], 1.0, {"blades": s * 0.35, "sword": 0.15}.get(weapon, -0.5))
	for i in scarf.size():
		scarf[i].rotation.x = 0.4 if i == 0 else 0.08

func _joint(parent: Node3D, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	parent.add_child(n)
	return n

# ---------------------------------------------------------------- Bauteile

func _build_hips() -> void:
	var c := _colors("legs")
	var l := Limb.new()
	l.plate(Vector2(0.3, 0.26), Vector2(0.38, 0.3), 0.16, Kit.FRAME, Vector3.ZERO)
	l.plate(Vector2(0.12, 0.07), Vector2(0.22, 0.1), 0.22, c.b, Vector3(0, -0.03, 0.17), Vector3(-0.15, 0, 0))
	for s in [-1.0, 1.0]:
		l.plate(Vector2(0.1, 0.24), Vector2(0.1, 0.32), 0.24, c.a, Vector3(s * 0.27, -0.03, 0), Vector3(0, 0, s * 0.22))
	l.commit(hips, mats)

func _build_torso() -> void:
	var c := _colors("chest")
	var l := Limb.new()
	l.cyl(0.15, 0.17, 0.18, Kit.FRAME, Vector3(0, 0.07, 0))
	l.plate(Vector2(0.4, 0.32), Vector2(0.74, 0.46), 0.42, c.a, Vector3(0, 0.33, 0))
	# Brustplatten mit leuchtender Fuge, darunter der Kern.
	for s in [-1.0, 1.0]:
		l.plate(Vector2(0.2, 0.07), Vector2(0.3, 0.09), 0.2, c.b, Vector3(s * 0.18, 0.4, 0.21), Vector3(0.16, 0, s * 0.12))
		l.light(Vector3(0.24, 0.035, 0.03), Vector3(s * 0.15, 0.27, 0.215), c.light, Vector3(0, 0, s * 0.5))
	l.cyl(0.09, 0.09, 0.08, Kit.FRAME, Vector3(0, 0.24, 0.19), Vector3(PI / 2, 0, 0), 6)
	l.glow.cyl(0.062, 0.062, 0.1, c.light, Vector3(0, 0.24, 0.195), 6, Vector3(PI / 2, 0, 0))
	# Kragen mit Warnstreifen.
	l.plate(Vector2(0.42, 0.36), Vector2(0.3, 0.28), 0.1, c.trim, Vector3(0, 0.57, 0))
	for x in [-0.14, 0.0, 0.14]:
		l.solid.box(Vector3(0.05, 0.075, 0.02), Kit.INK, Vector3(x, 0.565, 0.168), Vector3(-0.35, 0, 0.5))
	# Rückentornister mit zwei Düsen.
	l.plate(Vector2(0.38, 0.16), Vector2(0.5, 0.22), 0.4, c.a, Vector3(0, 0.36, -0.29))
	l.box(Vector3(0.16, 0.36, 0.06), c.b, Vector3(0, 0.38, -0.4))
	for s in [-1.0, 1.0]:
		l.cyl(0.11, 0.07, 0.2, Kit.FRAME, Vector3(s * 0.16, 0.12, -0.36), Vector3(0.35, 0, 0))
		l.glow.cyl(0.075, 0.075, 0.02, c.light, Vector3(s * 0.16, 0.022, -0.396), 8, Vector3(0.35, 0, 0))
		# Schulterplatten: blauer Rand, helle Kappe, Leuchtfuge.
		var tilt := Vector3(0, 0, -s * 0.3)
		l.plate(Vector2(0.4, 0.46), Vector2(0.38, 0.44), 0.09, c.b, Vector3(s * 0.5, 0.42, 0), tilt)
		l.plate(Vector2(0.36, 0.42), Vector2(0.22, 0.28), 0.18, c.a, Vector3(s * 0.54, 0.55, 0), tilt)
		l.solid.frustum(Vector2(0.375, 0.13), Vector2(0.235, 0.1), 0.19, c.b, Limb.at(Vector3(s * 0.54, 0.555, 0), tilt))
		l.light(Vector3(0.035, 0.03, 0.3), Vector3(s * 0.72, 0.485, 0), c.light, tilt)
	_trim_chest(l)
	l.commit(torso, mats)
	# Flammen nur beim Ausweichen und im Überladen.
	for s in [-1.0, 1.0]:
		var f := Kit.Batch.new()
		f.cyl(0.02, 0.11, 0.5, c.light, Vector3(0, -0.25, 0), 6)
		f.cyl(0.0, 0.06, 0.32, Color.WHITE, Vector3(0, -0.16, 0.05), 6)
		var n := _joint(torso, Vector3(s * 0.16, 0.02, -0.4))
		n.rotation.x = 0.8
		f.commit(n, mats.glow)
		n.visible = false
		flames.append(n)

func _build_head() -> void:
	var c := _colors("head")
	var l := Limb.new()
	l.cyl(0.09, 0.09, 0.12, Kit.FRAME, Vector3(0, 0.02, 0))
	l.plate(Vector2(0.27, 0.28), Vector2(0.36, 0.4), 0.27, c.a, Vector3(0, 0.2, 0))
	l.plate(Vector2(0.16, 0.09), Vector2(0.22, 0.12), 0.1, GREY, Vector3(0, 0.1, 0.16))
	# Ein durchgehendes Visierband, leicht nach oben geneigt, damit man es von oben sieht.
	l.solid.box(Vector3(0.385, 0.17, 0.06), Kit.INK, Vector3(0, 0.245, 0.195), Vector3(-0.45, 0, 0))
	l.light(Vector3(0.33, 0.095, 0.06), Vector3(0, 0.25, 0.208), c.light, Vector3(-0.45, 0, 0))
	# Nach hinten geschwungene Helmplatten.
	l.prism([Vector2(0.17, 0.34), Vector2(0.06, 0.43), Vector2(-0.12, 0.45), Vector2(-0.4, 0.44), Vector2(-0.24, 0.3), Vector2(-0.18, 0.26)], 0.13, c.b)
	for s in [-1.0, 1.0]:
		l.prism([Vector2(0.15, 0.33), Vector2(0.02, 0.39), Vector2(-0.32, 0.37), Vector2(-0.22, 0.26), Vector2(-0.18, 0.2)], 0.11, c.a, Vector3(s * 0.135, 0, 0))
		# Ohrscheibe, daran zwei Antennenblätter.
		l.cyl(0.1, 0.1, 0.07, GREY, Vector3(s * 0.2, 0.2, -0.03), Vector3(0, 0, PI / 2))
		l.glow.cyl(0.05, 0.05, 0.08, c.light, Vector3(s * 0.2, 0.2, -0.03), 8, Vector3(0, 0, PI / 2))
	l.prism([Vector2(-0.02, 0.2), Vector2(-0.1, 0.26), Vector2(-0.34, 0.6), Vector2(-0.16, 0.2)], 0.035, c.a, Vector3(0.25, 0, 0))
	l.prism([Vector2(-0.06, 0.16), Vector2(-0.12, 0.22), Vector2(-0.4, 0.36), Vector2(-0.16, 0.13)], 0.035, c.a, Vector3(0.25, 0, 0))
	_trim_head(l)
	l.commit(head, mats)

func _build_leg(side: float) -> void:
	var c := _colors("legs")
	var f := _colors("feet")
	var hip := _joint(hips, Vector3(side * 0.17, -0.05, 0))
	var l := Limb.new()
	l.cyl(0.085, 0.1, 0.34, Kit.FRAME, Vector3(0, -0.17, 0))
	l.plate(Vector2(0.2, 0.22), Vector2(0.23, 0.27), 0.22, c.a, Vector3(0, -0.14, 0.02))
	_trim_leg(l, side)
	l.commit(hip, mats)
	var k := _joint(hip, Vector3(0, -0.35, 0))
	l = Limb.new()
	l.plate(Vector2(0.27, 0.32), Vector2(0.18, 0.2), 0.32, f.a, Vector3(0, -0.19, 0))
	l.plate(Vector2(0.15, 0.08), Vector2(0.19, 0.1), 0.18, f.b, Vector3(0, -0.02, 0.12), Vector3(-0.1, 0, 0))
	l.plate(Vector2(0.25, 0.44), Vector2(0.2, 0.26), 0.11, Kit.FRAME, Vector3(0, -0.4, 0.05), Vector3.ZERO, Vector2(0, -0.05))
	l.light(Vector3(0.2, 0.03, 0.03), Vector3(0, -0.29, 0.15), f.light)
	_trim_foot(l, side)
	l.commit(k, mats)
	leg.append(hip)
	knee.append(k)

func _build_arm(side: float) -> void:
	var c := _colors("chest")
	var a := _joint(torso, Vector3(side * 0.46, 0.42, 0))
	var l := Limb.new()
	l.cyl(0.075, 0.085, 0.28, Kit.FRAME, Vector3(0, -0.13, 0))
	l.commit(a, mats)
	var e := _joint(a, Vector3(0, -0.27, 0))
	l = Limb.new()
	l.plate(Vector2(0.21, 0.23), Vector2(0.15, 0.17), 0.26, c.a, Vector3(0, -0.13, 0))
	l.plate(Vector2(0.25, 0.27), Vector2(0.24, 0.26), 0.07, c.b, Vector3(0, -0.21, 0))
	l.box(Vector3(0.12, 0.13, 0.13), Kit.FRAME, Vector3(0, -0.32, 0))
	l.commit(e, mats)
	arm.append(a)
	elbow.append(e)
	grip.append(_joint(e, Vector3(0, -0.33, 0)))

## Söldnerschal: Kette aus Stoffstücken, die der Bewegung nachhängt.
func _build_scarf() -> void:
	var l := Limb.new()
	l.plate(Vector2(0.4, 0.38), Vector2(0.32, 0.3), 0.08, BLUE_DARK, Vector3(0, 0.63, 0))
	l.commit(torso, mats)
	var at := _joint(torso, Vector3(0.1, 0.62, -0.2))
	for i in 4:
		l = Limb.new()
		var w := 0.2 + 0.035 * i
		l.plate(Vector2(w + 0.035, 0.035), Vector2(w, 0.035), 0.24, BLUE_DARK if i % 2 == 0 else BLUE, Vector3(0, -0.12, 0))
		l.commit(at, mats)
		scarf.append(at)
		at = _joint(at, Vector3(0, -0.23, 0))

func _edge() -> StandardMaterial3D:
	# Eigenes Material, damit die Schneide pulsieren kann.
	if edge_mat == null:
		edge_mat = Kit.batch_mat("glow")
	return edge_mat

## Doppelklinge: die Klinge läuft um die Faust herum, der Griff sitzt im Griffloch.
func _build_blade(i: int) -> void:
	var plate := Color("3c4358") if element == "fire" else WHITE
	var field := Color("b56a3c") if element == "fire" else BLUE
	var g: Node3D = gear[i]
	var roll := Vector3(0, 0, -1.15 if i == 0 else 1.15)
	var l := Limb.new()
	# Griff mit Wicklung, parallel zur Schneide.
	l.box(Vector3(0.07, 0.07, 0.56), Kit.FRAME, Vector3.ZERO)
	for z in [-0.17, 0.17]:
		l.box(Vector3(0.08, 0.08, 0.05), field, Vector3(0, 0, z))
	# Rahmen um das Griffloch: hinten Haken, außen Steg, vorn Übergang in die Klinge.
	l.prism([Vector2(-0.24, 0.07), Vector2(-0.4, 0.12), Vector2(-0.56, 0.08), Vector2(-0.44, -0.24), Vector2(-0.2, -0.44), Vector2(-0.2, -0.33), Vector2(-0.31, -0.12)], 0.09, plate, Vector3.ZERO, roll)
	l.prism([Vector2(-0.22, -0.33), Vector2(-0.22, -0.45), Vector2(0.3, -0.48), Vector2(0.3, -0.35)], 0.08, plate, Vector3.ZERO, roll)
	l.prism([Vector2(0.24, 0.07), Vector2(0.33, -0.12), Vector2(0.28, -0.34), Vector2(0.28, -0.48), Vector2(0.66, -0.41), Vector2(0.98, -0.2), Vector2(1.2, 0.18), Vector2(0.88, 0.05), Vector2(0.6, 0.0), Vector2(0.44, 0.13)], 0.08, plate, Vector3.ZERO, roll)
	l.prism([Vector2(0.44, -0.04), Vector2(0.42, -0.27), Vector2(0.68, -0.25), Vector2(0.92, -0.08), Vector2(0.62, -0.08)], 0.095, field, Vector3.ZERO, roll, false)
	l.commit(g, mats)
	var e := Limb.new()
	e.light_prism([Vector2(-0.44, -0.24), Vector2(-0.2, -0.44), Vector2(0.28, -0.48), Vector2(0.66, -0.41), Vector2(0.98, -0.2), Vector2(1.2, 0.18), Vector2(1.1, -0.22), Vector2(0.72, -0.52), Vector2(0.28, -0.6), Vector2(-0.24, -0.55)], 0.045, edge_color, Vector3.ZERO, roll)
	e.commit(g, {"solid": mats.solid, "ink": mats.ink, "glow": _edge()})

## Trennschwert: gerade, schmal und groß, mit kantiger Parierstange.
func _build_sword() -> void:
	var g: Node3D = gear[0]
	var roll := Vector3(0, 0, -1.2)
	var l := Limb.new()
	l.cyl(0.05, 0.05, 0.5, Kit.FRAME, Vector3(0, 0, -0.1), Vector3(PI / 2, 0, 0), 6)
	l.cyl(0.085, 0.06, 0.1, WHITE, Vector3(0, 0, -0.38), Vector3(PI / 2, 0, 0), 6)
	l.box(Vector3(0.12, 0.12, 0.08), BLUE, Vector3(0, 0, -0.16))
	# Parierstange: zwei nach vorn gezogene Zacken und ein leuchtender Kern.
	l.prism([Vector2(0.14, -0.1), Vector2(0.18, -0.36), Vector2(0.46, -0.3), Vector2(0.34, -0.12), Vector2(0.34, 0.12), Vector2(0.46, 0.3), Vector2(0.18, 0.36), Vector2(0.14, 0.1)], 0.16, WHITE, Vector3.ZERO, roll)
	l.prism([Vector2(0.16, -0.13), Vector2(0.34, -0.13), Vector2(0.4, 0.0), Vector2(0.34, 0.13), Vector2(0.16, 0.13)], 0.2, BLUE, Vector3.ZERO, roll)
	# Klingenrücken mit Hohlkehle.
	l.prism([Vector2(0.36, -0.08), Vector2(1.72, -0.065), Vector2(2.02, 0.0), Vector2(1.72, 0.065), Vector2(0.36, 0.08)], 0.08, WHITE, Vector3.ZERO, roll)
	l.prism([Vector2(0.44, -0.03), Vector2(1.45, -0.018), Vector2(1.58, 0.0), Vector2(1.45, 0.018), Vector2(0.44, 0.03)], 0.1, BLUE, Vector3.ZERO, roll, false)
	l.commit(g, mats)
	var e := Limb.new()
	for s in [-1.0, 1.0]:
		e.light_prism([Vector2(0.4, s * 0.08), Vector2(1.72, s * 0.065), Vector2(2.02, 0.0), Vector2(2.18, 0.0), Vector2(1.78, s * 0.135), Vector2(0.52, s * 0.15)], 0.04, edge_color, Vector3.ZERO, roll)
	e.commit(g, {"solid": mats.solid, "ink": mats.ink, "glow": _edge()})

## Stanzhammer: Kopf mit zwei Schlagflächen, Kolben und vier Patronen.
func _build_hammer() -> void:
	var g: Node3D = gear[0]
	var l := Limb.new()
	l.cyl(0.05, 0.05, 1.5, Kit.FRAME, Vector3(0, 0, 0.32), Vector3(PI / 2, 0, 0), 6)
	l.cyl(0.085, 0.06, 0.12, WHITE, Vector3(0, 0, -0.46), Vector3(PI / 2, 0, 0), 6)
	for z in [-0.1, 0.06, 0.5]:
		l.cyl(0.07, 0.07, 0.1, BLUE, Vector3(0, 0, z), Vector3(PI / 2, 0, 0), 6)
	var c := Vector3(0, 0, 1.12)
	l.plate(Vector2(0.3, 0.12), Vector2(0.2, 0.12), 0.2, GREY, c + Vector3(0, 0, -0.3), Vector3(PI / 2, 0, 0))
	l.box(Vector3(0.44, 0.5, 0.46), Kit.STEEL, c)
	for s in [-1.0, 1.0]:
		l.plate(Vector2(0.4, 0.42), Vector2(0.56, 0.58), 0.14, Kit.FRAME, c + Vector3(0, s * 0.31, 0), Vector3(0.0 if s > 0 else PI, 0, 0))
		l.box(Vector3(0.58, 0.1, 0.6), WHITE, c + Vector3(0, s * 0.42, 0))
		l.cyl(0.24, 0.24, 0.05, BLUE, c + Vector3(0, s * 0.485, 0), Vector3.ZERO, 6)
		l.cyl(0.13, 0.13, 0.06, Kit.INK, c + Vector3(0, s * 0.5, 0), Vector3.ZERO, 6)
		l.cyl(0.055, 0.055, 0.52, GREY, c + Vector3(s * 0.25, 0, -0.1), Vector3.ZERO, 6)
	l.box(Vector3(0.47, 0.15, 0.49), Kit.F10, c)
	for x in [-0.15, 0.0, 0.15]:
		l.solid.box(Vector3(0.06, 0.16, 0.5), Kit.INK, c + Vector3(x, 0, 0), Vector3(0, 0, 0.5))
	l.commit(g, mats)
	for i in 4:
		cartridges.append(Kit.box(g, Vector3(0.1, 0.09, 0.05), Kit.FRAME, c + Vector3(-0.18 + 0.12 * i, 0.17, 0.25), 0.015, true))
	# Glühender Kopf beim Aufladen.
	heat = Kit.box(g, Vector3(0.62, 1.1, 0.64), Color.WHITE, c, 0.035, true)
	heat.visible = false

## Klingenaxt nach der Vorlage: langer Stiel, zwei schmale geschwungene Klingen, oben ein Dorn, unten ein kantiges Gewicht.
func _build_axe() -> void:
	var g: Node3D = gear[0]
	var fire := element == "fire"
	var plate := Color("3c4358") if fire else WHITE
	var field := Color("b56a3c") if fire else BLUE
	var roll := Vector3(0, 0, -PI / 2)
	var l := Limb.new()
	l.cyl(0.05, 0.05, 2.0, Kit.FRAME, Vector3(0, 0, 0.5), Vector3(PI / 2, 0, 0), 6)
	l.plate(Vector2(0.2, 0.2), Vector2(0.1, 0.1), 0.26, field, Vector3(0, 0, -0.62), Vector3(PI / 2, 0, 0))
	for z in [-0.16, 0.12]:
		l.cyl(0.068, 0.068, 0.1, field, Vector3(0, 0, z), Vector3(PI / 2, 0, 0), 6)
	l.prism([Vector2(1.45, -0.07), Vector2(1.98, 0.0), Vector2(1.45, 0.07)], 0.09, plate, Vector3.ZERO, roll)
	l.box(Vector3(0.5, 0.12, 0.14), Kit.FRAME, Vector3(0, 0, 1.28))
	l.box(Vector3(0.42, 0.1, 0.1), Kit.FRAME, Vector3(0, 0, 0.72))
	var e := Limb.new()
	for s in [-1.0, 1.0]:
		l.prism([Vector2(1.66, s * 0.12), Vector2(1.5, s * 0.3), Vector2(1.1, s * 0.4), Vector2(0.66, s * 0.34), Vector2(0.3, s * 0.16), Vector2(0.62, s * 0.22), Vector2(1.08, s * 0.25), Vector2(1.38, s * 0.2)], 0.09, plate, Vector3.ZERO, roll)
		l.prism([Vector2(1.36, s * 0.27), Vector2(1.1, s * 0.33), Vector2(0.74, s * 0.29), Vector2(1.08, s * 0.28)], 0.11, field, Vector3.ZERO, roll, false)
		e.light_prism([Vector2(1.72, s * 0.1), Vector2(1.5, s * 0.3), Vector2(1.1, s * 0.4), Vector2(0.66, s * 0.34), Vector2(0.22, s * 0.14), Vector2(0.64, s * 0.42), Vector2(1.12, s * 0.52), Vector2(1.58, s * 0.38)], 0.045, edge_color, Vector3.ZERO, roll)
	if fire:  # glühendes Kabel um den Stiel
		for z in 6:
			e.glow.cyl(0.075, 0.075, 0.035, Kit.FIRE, Vector3(0, 0, 0.28 + 0.07 * z), 8, Vector3(PI / 2 + 0.3, 0, 0))
	l.commit(g, mats)
	e.commit(g, {"solid": mats.solid, "ink": mats.ink, "glow": _edge()})

# ---------------------------------------------------------------- Rüstung: Anbauten je Set

func _trim_head(l: Limb) -> void:
	match _set_of("head"):
		"ram":  # Rammbügel über der Stirn und zwei kurze Hörner
			l.box(Vector3(0.46, 0.09, 0.14), Kit.F10, Vector3(0, 0.37, 0.2), Vector3(-0.3, 0, 0))
			for s in [-1.0, 1.0]:
				l.cyl(0.07, 0.015, 0.3, Kit.CHROME, Vector3(s * 0.25, 0.4, 0.2), Vector3(0.9, 0, -s * 0.35), 6)
		"wire":  # lange Ohrsicheln
			for s in [-1.0, 1.0]:
				l.prism([Vector2(0.14, 0.24), Vector2(-0.1, 0.34), Vector2(-0.5, 0.72), Vector2(-0.28, 0.3), Vector2(-0.06, 0.14)], 0.045, Kit.CHROME, Vector3(s * 0.24, 0, 0), Vector3(0, -s * 0.25, 0))
				l.light(Vector3(0.03, 0.03, 0.26), Vector3(s * 0.265, 0.3, -0.12), Kit.FIRE, Vector3(0.5, 0, 0))
		"scrap":  # Grubenlampe und Nackenschutz
			l.cyl(0.085, 0.1, 0.1, Kit.FRAME, Vector3(0, 0.42, 0.14), Vector3(1.2, 0, 0), 8)
			l.glow.cyl(0.07, 0.07, 0.03, Color("ffe9a8"), Vector3(0, 0.435, 0.195), 8, Vector3(1.2, 0, 0))
			l.plate(Vector2(0.42, 0.08), Vector2(0.34, 0.08), 0.2, Color("7f8d8c"), Vector3(0, 0.1, -0.22), Vector3(0.3, 0, 0))

func _trim_chest(l: Limb) -> void:
	match _set_of("chest"):
		"ram":  # schwere Schulterblöcke mit Warnstreifen, Kolben am Rücken
			for s in [-1.0, 1.0]:
				var tilt := Vector3(0, 0, -s * 0.22)
				l.plate(Vector2(0.44, 0.52), Vector2(0.36, 0.42), 0.24, Color("8c95a6"), Vector3(s * 0.6, 0.66, 0), tilt)
				l.solid.box(Vector3(0.46, 0.07, 0.53), Kit.F10, Vector3(s * 0.59, 0.6, 0), tilt)
				l.cyl(0.06, 0.06, 0.4, Kit.CHROME, Vector3(s * 0.3, 0.52, -0.34), Vector3(0.5, 0, 0), 8)
		"wire":  # Rückenstacheln und glühende Kabel vom Tornister zur Schulter
			for s in [-1.0, 1.0]:
				l.prism([Vector2(-0.1, 0.5), Vector2(-0.3, 0.62), Vector2(-0.62, 1.05), Vector2(-0.5, 0.56), Vector2(-0.3, 0.42)], 0.06, Kit.CHROME, Vector3(s * 0.2, 0, 0), Vector3(0, -s * 0.5, 0))
				for k in 3:
					l.glow.cyl(0.03, 0.03, 0.22, Kit.FIRE, Vector3(s * (0.24 + 0.12 * k), 0.66 - 0.03 * k * k, -0.2 + 0.06 * k), 6, Vector3(0.5, 0, s * (1.2 + 0.2 * k)))
		"scrap":  # ungleiche Schulter aus einer Hüllenplatte, Werkzeugrolle
			l.plate(Vector2(0.5, 0.56), Vector2(0.3, 0.4), 0.16, Color("7f8d8c"), Vector3(0.62, 0.66, 0), Vector3(0, 0.1, -0.35))
			l.solid.box(Vector3(0.3, 0.05, 0.42), Kit.PLAYER, Vector3(0.66, 0.73, 0), Vector3(0, 0.1, -0.35))
			l.cyl(0.11, 0.11, 0.56, Color("8a5a34"), Vector3(0, 0.62, -0.36), Vector3(0, 0, PI / 2), 9)

func _trim_leg(l: Limb, side: float) -> void:
	match _set_of("legs"):
		"ram":
			l.plate(Vector2(0.12, 0.42), Vector2(0.1, 0.32), 0.34, Color("8c95a6"), Vector3(side * 0.15, -0.14, 0), Vector3(0, 0, side * 0.12))
			l.solid.box(Vector3(0.13, 0.06, 0.4), Kit.F10, Vector3(side * 0.17, -0.26, 0), Vector3(0, 0, side * 0.12))
		"wire":
			l.prism([Vector2(0.1, 0.05), Vector2(-0.3, 0.16), Vector2(-0.12, -0.24), Vector2(0.08, -0.2)], 0.05, Kit.CHROME, Vector3(side * 0.14, -0.1, 0))
			l.light(Vector3(0.03, 0.2, 0.03), Vector3(side * 0.13, -0.16, 0.11), Kit.FIRE)
		"scrap":
			l.box(Vector3(0.1, 0.18, 0.2), Color("8a5a34"), Vector3(side * 0.15, -0.16, 0.02))

func _trim_foot(l: Limb, side: float) -> void:
	match _set_of("feet"):
		"ram":
			l.plate(Vector2(0.34, 0.54), Vector2(0.28, 0.36), 0.12, Color("8c95a6"), Vector3(0, -0.39, 0.07), Vector3.ZERO, Vector2(0, -0.05))
			l.solid.box(Vector3(0.3, 0.07, 0.08), Kit.F10, Vector3(0, -0.38, 0.3))
		"wire":
			l.prism([Vector2(-0.1, -0.02), Vector2(-0.44, 0.2), Vector2(-0.26, -0.26), Vector2(-0.1, -0.3)], 0.05, Kit.CHROME, Vector3(side * 0.08, 0, 0))
		"scrap":
			l.box(Vector3(0.24, 0.12, 0.06), Color("7f8d8c"), Vector3(0, -0.14, 0.17), Vector3(-0.1, 0, 0.08))

# ---------------------------------------------------------------- Bewegung

## Weiche Annäherung; Angriffe setzen k hoch und sind damit sofort da.
func _to(node: Node3D, rot: Vector3, w: float) -> void:
	node.rotation = node.rotation.lerp(rot, w)

## Waffe in einen Winkel über der Waagerechten drehen, egal wie der Arm steht.
func _grip(i: int, up: float, w: float, side := 0.0) -> void:
	var goal: float = -up - arm[i].rotation.x - elbow[i].rotation.x
	grip[i].rotation.x = goal + wrapf(grip[i].rotation.x - goal, -PI, PI)  # immer auf dem kurzen Weg
	_to(grip[i], Vector3(goal, side, 0), w)

func animate(p: Player, delta: float) -> void:
	var now := Time.get_ticks_msec() * 0.001
	var breath := sin(now * 2.2)
	# Die Beine laufen mit dem echten Tempo, auch beim Anlaufen und Ausrollen.
	var ground: float = p.velo.length()
	flow = lerpf(flow, clampf(ground / 7.2, 0.0, 1.3), 1.0 - exp(-22.0 * delta))
	var pace := flow
	var run: bool = flow > 0.08 and p.state in ["idle", "gear", "charge", "block", "repair"]
	step = fmod(step + delta * ground * 1.85, TAU)
	var swing := sin(step)
	var w := 1.0 - exp(-16.0 * delta)
	var fast := 1.0 - exp(-55.0 * delta)
	var lean := 0.0          # Oberkörper nach vorn
	var twist := 0.0         # Oberkörper zur Seite
	var bob := breath * 0.012
	var stride := [0.0, 0.0]
	var bend := [0.12, 0.12]
	rotation = Vector3(0, 0, -turn * 0.38 * flow)  # legt sich in die Kurve
	position = Vector3.ZERO

	if run:
		lean = 0.3 * pace
		bob = (absf(cos(step)) * 0.10 - 0.045) * minf(1.0, pace)
		stride = [swing * 0.85 * pace, -swing * 0.85 * pace]
		bend = [0.25 + maxf(0.0, cos(step)) * 1.0 * pace, 0.25 + maxf(0.0, -cos(step)) * 1.0 * pace]

	if p.state in ["attack", "flurry", "charge", "block", "revenge", "dodge"]:
		wear(false)
	if p.sprinting:
		lean = 0.5
	match p.state:
		"attack":
			stride = [0.45, -0.6]
			bend = [0.35, 0.55]
			var t: float = clampf((p.timer - p.attack.windup * 0.6) / (p.attack.windup * 0.4 + 0.08), 0.0, 1.0)
			match weapon:
				"blades":
					_slash(p, t, fast)
					lean = 0.22
					twist = torso.rotation.y
				"sword":
					deep = 0.0
					lean = _sword_pose(p, fast)
					twist = torso.rotation.y
					stride = [0.45 + 0.75 * deep, -0.6 - 0.6 * deep]
					bend = [0.35 + 0.85 * deep, 0.55 - 0.2 * deep]
					bob -= 0.24 * deep
				"axe":
					deep = 0.0
					lean = _axe_pose(p, t, fast)
					twist = torso.rotation.y
					stride = [0.45 + 0.75 * deep, -0.6 - 0.6 * deep]
					bend = [0.35 + 0.85 * deep, 0.55 - 0.2 * deep]
					bob -= 0.22 * deep
				"hammer":
					lean = _follow_path(PATHS[p.attack.pose], p.timer / p.attack.windup, fast)
					twist = torso.rotation.y
					stride = [0.45 + 0.75 * deep, -0.6 - 0.6 * deep]
					bend = [0.35 + 0.85 * deep, 0.55 - 0.2 * deep]
					bob -= 0.24 * deep
					if p.height > 0.3:  # in der Luft die Beine anziehen
						stride = [-0.9, -0.3]
						bend = [1.3, 1.1]
		"flurry":
			lean = _flurry_pose(p, fast)
			twist = torso.rotation.y
			stride = [0.55, -0.55]
			bend = [0.6, 0.6]
			bob -= 0.1
		"charge":
			var level := p.charge_level()
			var shiver := sin(now * 70.0) * 0.012 * level
			lean = _follow_path(PATHS["load_air" if p.air else "load_%d" % p.smash], p.charge, 1.0 - exp(-26.0 * delta), shiver)
			twist = torso.rotation.y
			stride = [stride[0] - 0.35 - 0.3 * deep, stride[1] + 0.3 + 0.3 * deep]
			bend = [0.5 + 0.5 * deep, 0.5 + 0.3 * deep]
			bob -= 0.2 * deep
			if p.height > 0.3:
				stride = [-1.0, -0.2]
				bend = [1.5, 1.2]
		"block":  # Stiel quer vor dem Körper
			lean = -0.1
			stride = [stride[0] + 0.3, stride[1] - 0.35]
			bend = [0.55, 0.6]
			bob -= 0.1
			_to(arm[0], Vector3(-1.25, 0.75, 0), fast)
			_to(elbow[0], Vector3(-0.75, 0, 0), fast)
			_to(arm[1], Vector3(-1.35, -0.25, 0.2), fast)
			_to(elbow[1], Vector3(-0.5, 0, 0), fast)
			_grip(0, 0.55, 1.0, 1.35)
		"revenge":  # drehend vorwärts, Axt waagerecht ausgestreckt
			rotation.y = -TAU * 1.9 * (Weapons.REVENGE.time - p.timer)
			lean = 0.22
			bob = 0.05 * sin(now * 20.0)
			stride = [0.5, -0.45]
			bend = [0.5, 0.8]
			for i in 2:
				_to(arm[i], Vector3(-1.4, -0.45 if i == 0 else -0.9, 0), fast)
				_to(elbow[i], Vector3(-0.12, 0, 0), fast)
			_grip(0, 0.03, 1.0)
		"dodge":
			var k := clampf(1.0 - p.timer / p.dodge.time, 0.0, 1.0)
			match p.dodge.pose:
				"screw":  # Schnitt-Dash: waagerecht gestreckt, einmal um die Längsachse, die Klingen kreisen quer zum Flug
					var flat := sin(minf(1.0, k * 1.25) * PI) ** 0.5 if k < 0.8 else 0.0
					var way := -1.0 if p.dodge.has("damage") else 1.0  # zurück andersherum
					basis = Basis(Vector3.RIGHT, 1.25 * flat) * Basis(Vector3.UP, way * TAU * smoothstep(0.0, 0.85, k))
					position = Vector3(0, 0.95 + 0.25 * flat, 0) - basis * Vector3(0, 0.95, 0)
					lean = 0.1
					stride = [0.25 * flat, -0.15]
					bend = [0.35, 0.2]
					_spread_blades(fast)
				"jump":  # Hammer: kräftiger Absprung, Knie hoch, Hammer an die Schulter
					lean = 0.25
					stride = [-0.9 * sin(k * PI), 0.2]
					bend = [1.5 * sin(k * PI) + 0.2, 1.1 * sin(k * PI) + 0.2]
					_carry(p, false, w * 1.6)
				"roll":  # Rolle über die Schulter
					# Um die Körpermitte drehen, nicht um die Füße.
					rotation.x = TAU * smoothstep(0.0, 1.0, k)
					position = Vector3(0, 0.95 - 0.4 * sin(k * PI), 0) - Basis(Vector3.RIGHT, rotation.x) * Vector3(0, 0.95, 0)
					lean = 0.9 * sin(k * PI)
					stride = [-1.5 * sin(k * PI), -1.2 * sin(k * PI)]
					bend = [2.0 * sin(k * PI), 1.9 * sin(k * PI)]
					_carry(p, false, w * 1.6)
				_:
					rotation.x = 0.45
					lean = 0.5
					stride = [0.7, 0.25]
					bend = [0.9, 0.5]
					_carry(p, true, w * 1.6)
		"gear":  # Griff über die Schulter oder an die Hüfte
			var total := Weapons.DRAW_TIME if p.drawn else Weapons.HOLSTER_TIME
			var k := clampf(1.0 - p.timer / total, 0.0, 1.0)
			var reach := sin(k * PI)
			wear(k < 0.4 if p.drawn else k > 0.55)
			for i in grip.size():
				var s := -1.0 if i == 0 else 1.0
				if weapon == "blades":
					_to(arm[i], Vector3(0.9 * reach, 0, s * 0.5), fast)
					_to(elbow[i], Vector3(-0.9 * reach, 0, 0), fast)
				elif i == 0:
					_to(arm[i], Vector3(-2.9 * reach, 0, 0.15 * reach), fast)
					_to(elbow[i], Vector3(-1.6 * reach, 0, 0), fast)
			lean = 0.12 * reach
		"hurt":
			lean = -0.45
			bend = [0.6, 0.6]
			_carry(p, false, w)
		"repair":
			bob = -0.24
			lean = 0.45
			stride = [stride[0] - 0.9, stride[1] + 0.25]
			bend = [1.25, 1.1]
			_carry(p, false, w)
		_:
			_carry(p, run, w)

	hips.position.y = 0.84 + bob
	for i in 2:
		_to(leg[i], Vector3(stride[i] - lean * 0.1, 0, 0.06 if i == 1 else -0.06), fast if p.state == "attack" else 1.0 - exp(-30.0 * delta))
		_to(knee[i], Vector3(bend[i], 0, 0), 1.0 - exp(-30.0 * delta))
	position.y += p.height
	var busy: bool = p.state in ["attack", "flurry", "charge"]
	_to(torso, Vector3(lean, twist if busy else (swing * 0.2 * minf(1.0, pace) if run else 0.0), 0), fast if busy else w)
	# Der Kopf schaut immer nach vorn.
	_to(head, Vector3(-torso.rotation.x * 0.8, -torso.rotation.y * 0.8, 0), w)
	_wave_scarf(p, now, w)
	_glow(p, now)

## Waffe ruhig tragen: Klingen gesenkt, beim Laufen nach hinten; Hammer auf der Schulter.
func _carry(p: Player, run: bool, w: float) -> void:
	wear(not p.drawn)
	if worn:  # freie Hände: Arme schwingen mit
		for i in 2:
			var s := -1.0 if i == 0 else 1.0
			_to(arm[i], Vector3(sin(step) * (0.9 if p.sprinting else 0.7) * s if run else 0.05, 0, s * 0.2), w)
			_to(elbow[i], Vector3((-1.5 if p.sprinting else -0.8) if run else -0.25, 0, 0), w)
		return
	if weapon == "blades":
		for i in 2:
			var s := -1.0 if i == 0 else 1.0
			if run:
				_to(arm[i], Vector3(0.75, 0, s * 0.4), w)
				_to(elbow[i], Vector3(-0.35, 0, 0), w)
				_grip(i, PI - 0.05, w, -s * 0.12)
			else:
				_to(arm[i], Vector3(-0.1, 0, s * 0.32), w)
				_to(elbow[i], Vector3(-0.75, 0, 0), w)
				_grip(i, -0.3, w, s * 0.35)
		return
	if weapon == "sword":
		# Tief geführt, die Spitze zeigt schräg nach hinten außen.
		_to(arm[0], Vector3(0.55 if run else 0.2, 0, -0.42), w)
		_to(elbow[0], Vector3(-0.3, 0, 0), w)
		_grip(0, PI + (0.02 if run else 0.18), w, 0.5 if run else 0.75)
	else:
		_to(arm[0], Vector3(-0.75, 0, -0.25), w)
		_to(elbow[0], Vector3(-1.5, 0, 0.0), w)
		_grip(0, PI - 0.75, w, 0.0)
	_to(arm[1], Vector3(sin(step) * 0.7 if run else 0.0, 0, 0.22), w)
	_to(elbow[1], Vector3(-0.6 if run else -0.3, 0, 0), w)

## Klingenaxt: immer beide Hände und der ganze Körper. t = 0 ausgeholt, 1 durchgezogen. Ergebnis: Neigung.
func _axe_pose(p: Player, t: float, w: float) -> float:
	var a: Dictionary = p.attack
	var cut := smoothstep(0.1, 1.0, t)
	var shiver := sin(Time.get_ticks_msec() * 0.07) * 0.02 * p.power if not p.attack_done else 0.0
	match a.pose:
		"over":  # hinter dem Rücken ausgeholt, über den Kopf nach unten
			deep = 0.9 * cut
			torso.rotation.y = lerpf(-0.35, 0.15, cut)
			_hammer_pose(lerpf(2.5, -0.35, cut) + shiver, lerpf(-2.9, -0.8, cut), w)
			return lerpf(-0.35 - 0.15 * p.power, 0.6, cut)
		"upper":  # tief hinter dem Rücken, dicht am Körper vorbei nach oben
			deep = lerpf(1.0, 0.3, cut)
			torso.rotation.y = lerpf(-1.0, 0.45, cut)
			_hammer_pose(lerpf(-2.3, 1.15, cut) + shiver, lerpf(0.35, -2.2, cut), w)
			return lerpf(0.55, -0.25, cut)
	# Drehschläge: einmal um die eigene Achse, die Axt flach.
	var side := 1.0 if a.pose == "reap_r" else -1.0
	deep = 0.35
	rotation.y = TAU * smoothstep(0.15, 1.0, clampf(p.timer / (a.windup + 0.06), 0.0, 1.0)) * side
	torso.rotation.y = lerpf(-0.7, 0.5, cut) * side
	for i in 2:
		_to(arm[i], Vector3(-1.35, -0.5 if i == 0 else -0.9, 0), w)
		_to(elbow[i], Vector3(-0.15, 0, 0), w)
	_grip(0, 0.06, 1.0)
	return 0.25

## Schwert: leicht aus dem Handgelenk, schwer mit beiden Händen und dem ganzen Körper. Ergebnis: Neigung.
func _sword_pose(p: Player, w: float) -> float:
	var a: Dictionary = p.attack
	var t := clampf(p.timer / (a.windup + 0.12), 0.0, 1.0)
	var back := clampf((p.timer - a.windup - 0.12) / maxf(0.1, a.recover - 0.12), 0.0, 1.0)  # Auspendeln
	match a.pose:
		"saber_r", "saber_l":
			# Kurzer Säbelschwung vor dem Körper: ausholen, durchziehen, auspendeln.
			var way := 1.0 if a.pose == "saber_r" else -1.0
			var cut := smoothstep(0.45, 1.0, t)
			torso.rotation.y = way * lerpf(-0.5, 0.45, cut)
			_to(arm[0], Vector3(-1.25, way * lerpf(-1.15, 0.75, cut), 0), w)
			_to(elbow[0], Vector3(lerpf(-0.7, -0.15, cut), 0, 0), w)
			_grip(0, lerpf(0.7, 0.02, cut) + 0.25 * back, 1.0, way * lerpf(-0.8, 0.7, cut))
			_to(arm[1], Vector3(0.5, 0, 0.7), w)
			_to(elbow[1], Vector3(-1.1, 0, 0), w)
			return 0.18
		"stab":
			# Klinge an die Hüfte, dann den Arm und die Schulter nach vorn.
			var go := smoothstep(0.55, 0.95, t) * (1.0 - 0.5 * back)
			torso.rotation.y = lerpf(-0.75, 0.55, go)
			_to(arm[0], Vector3(lerpf(0.7, -1.5, go), 0, 0), w)
			_to(elbow[0], Vector3(lerpf(-1.7, -0.02, go), 0, 0), w)
			_grip(0, 0.02, 1.0, -torso.rotation.y)
			_to(arm[1], Vector3(lerpf(-0.9, 0.6, go), 0, 0.3), w)
			_to(elbow[1], Vector3(-0.8, 0, 0), w)
			return lerpf(0.0, 0.42, go)
		"sweep":
			# Waagerechter Hieb mit einer ganzen Körperdrehung.
			var s := smoothstep(0.35, 1.0, t)
			rotation.y = TAU * s
			torso.rotation.y = lerpf(-0.7, 0.4, s)
			for i in 2:
				_to(arm[i], Vector3(-1.3, -0.5 if i == 0 else -0.9, 0), w)
				_to(elbow[i], Vector3(-0.2, 0, 0), w)
			_grip(0, 0.05, 1.0)
			return 0.25
		"iai":
			# Katana: aus der linken Hüfte gezogen, flach durch, tiefer Schritt.
			var cut := smoothstep(0.5, 0.95, t)
			deep = lerpf(0.35, 1.0, cut) * (1.0 - 0.4 * back)
			torso.rotation.y = lerpf(0.95, -0.75, cut)
			_to(arm[0], Vector3(lerpf(-0.75, -1.4, cut), lerpf(0.95, -1.2, cut), 0), 1.0 if cut > 0.0 else w)
			_to(elbow[0], Vector3(lerpf(-1.1, -0.05, cut), 0, 0), w)
			_grip(0, lerpf(0.25, 0.0, cut), 1.0, lerpf(1.3, -0.5, cut))
			_to(arm[1], Vector3(0.4, 0, lerpf(0.15, 0.9, cut)), w)
			_to(elbow[1], Vector3(-1.2, 0, 0), w)
			return lerpf(0.35, 0.3, cut)
		"kesa", "gyaku":
			# Katana: schräg nach unten, dann denselben Weg schräg nach oben zurück.
			var cut := smoothstep(0.35, 0.95, t)
			var k := cut if a.pose == "kesa" else 1.0 - cut
			deep = 0.45
			torso.rotation.y = lerpf(-0.6, 0.5, k)
			_to(arm[0], Vector3(lerpf(-2.5, -0.65, k), lerpf(-0.75, 0.7, k), 0), 1.0 if cut > 0.0 else w)
			_to(elbow[0], Vector3(-0.15, 0, 0), w)
			_grip(0, lerpf(1.1, -0.25, k), 1.0, lerpf(-0.5, 0.6, k))
			_to(arm[1], Vector3(0.5, 0, 0.6), w)
			_to(elbow[1], Vector3(-1.0, 0, 0), w)
			return 0.25
		"whirl_r", "whirl_l":
			# Abspringen und sich mit gestreckter Klinge einmal drehen.
			var spin := smoothstep(0.2, 1.0, t)
			var air := clampf(p.timer / (a.windup + 0.14), 0.0, 1.0)
			position.y = 0.75 * sin(air * PI)
			rotation.y = TAU * spin * (1.0 if a.pose == "whirl_r" else -1.0)
			torso.rotation.y = 0.0
			for i in 2:
				_to(arm[i], Vector3(-1.35, -0.55 if i == 0 else -0.95, 0), w)
				_to(elbow[i], Vector3(-0.15, 0, 0), w)
			_grip(0, 0.08, 1.0)
			return 0.3
		"pierce":
			# Stoß mit beiden Händen und dem ganzen Körper.
			var go := smoothstep(0.62, 0.96, t)
			deep = lerpf(0.5, 1.0, go) * (1.0 - 0.5 * back)
			torso.rotation.y = lerpf(-0.95, 0.35, go)
			_to(arm[0], Vector3(lerpf(0.75, -1.5, go), lerpf(0.0, 0.2, go), 0), 1.0 if go > 0.0 else w)
			_to(elbow[0], Vector3(lerpf(-1.9, 0.0, go), 0, 0), w)
			_grip(0, 0.02, 1.0, -torso.rotation.y)
			_to(arm[1], Vector3(lerpf(-1.2, -1.3, go), lerpf(-0.9, -0.5, go), 0), w)
			_to(elbow[1], Vector3(lerpf(-1.0, -0.2, go), 0, 0), w)
			return lerpf(-0.1, 0.6, go)
		"cleave":
			# Weiter Hieb quer vor dem Körper, mit Schritt und voller Drehung der Schultern.
			var cut := smoothstep(0.5, 1.0, t)
			deep = lerpf(0.2, 0.9, cut) * (1.0 - 0.4 * back)
			torso.rotation.y = lerpf(-1.1, 0.9, cut)
			_hammer_pose(lerpf(1.3, -0.1, cut), lerpf(-2.2, -1.15, cut), w)
			return lerpf(-0.15, 0.45, cut)
		"rise":
			# Von unten nach oben gezogen.
			var up := smoothstep(0.45, 1.0, t)
			torso.rotation.y = lerpf(-0.6, 0.4, up)
			_hammer_pose(lerpf(-0.3, 1.5, up), lerpf(-0.75, -2.3, up), w)
			return lerpf(0.45, -0.2, up)
		"leap":
			# Hochspringen und mit vollem Gewicht nach unten.
			var air := clampf(p.timer / (a.windup + 0.04), 0.0, 1.0)
			position.y = 0.95 * sin(air * PI)
			var hit := smoothstep(0.78, 1.0, t)
			torso.rotation.y = 0.0
			_hammer_pose(lerpf(2.5, -0.25, hit), lerpf(-3.0, -1.0, hit), w)
			return lerpf(-0.35, 0.6, hit)
		_:
			# Diagonal über die Schulter.
			var down := smoothstep(0.62, 1.0, t)
			torso.rotation.y = lerpf(0.6, -0.4, down)
			_hammer_pose(lerpf(2.1, -0.2, down), lerpf(-2.8, -1.0, down), w)
			return lerpf(-0.3, 0.5, down)

## Beide Klingen weit ausgestreckt.
func _spread_blades(w: float) -> void:
	torso.rotation.y = 0.0
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		_to(arm[i], Vector3(-1.45, s * 1.35, 0), w)
		_to(elbow[i], Vector3(-0.05, 0, 0), w)
		_grip(i, 0.0, 1.0)

## Schnitte aus der Hüfte und der Scherenschnitt.
func _slash(p: Player, t: float, w: float) -> void:
	var pose: String = p.attack.pose
	if pose == "scissor":
		# Beide Klingen von außen nach innen.
		torso.rotation.y = 0.0
		for i in 2:
			var s := -1.0 if i == 0 else 1.0
			_to(arm[i], Vector3(-1.35, 0, 0), w)
			arm[i].rotation.y = lerpf(1.5, -0.75, t) * s
			_to(elbow[i], Vector3(-0.15, 0, 0), w)
			_grip(i, 0.0, 1.0)
		return
	if pose == "fork":
		# Beide Klingen an die Hüften, dann zusammen nach vorn.
		torso.rotation.y = 0.0
		for i in 2:
			_thrust(i, t, w)
		return
	if pose == "twirl":
		# Kleiner Drehschlag mit einem Schritt: einmal herum, die Klingen außen.
		rotation.y = TAU * smoothstep(0.1, 1.0, clampf(p.timer / (p.attack.windup + 0.1), 0.0, 1.0))
		position.y = 0.22 * sin(clampf(p.timer / (p.attack.windup + 0.12), 0.0, 1.0) * PI)
		_spread_blades(w)
		return
	var side := 1.0 if pose == "cut_r" else -1.0
	torso.rotation.y = lerpf(1.0, -0.9, t) * side
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		var leads := (s > 0.0) == (side > 0.0)
		_to(arm[i], Vector3(-1.4, s * 0.15, 0) if leads else Vector3(0.5, 0, s * 0.5), w)
		_to(elbow[i], Vector3(-0.1, 0, 0), w)
		_grip(i, 0.0 if leads else PI - 0.2, 1.0)

## Eine Klinge aus der Hüfte gerade nach vorn. go = 0 angezogen, 1 gestreckt.
func _thrust(i: int, go: float, w: float) -> void:
	var s := -1.0 if i == 0 else 1.0
	_to(arm[i], Vector3(lerpf(0.75, -1.5, go), -s * 0.12 * go, s * lerpf(0.3, 0.0, go)), w)
	_to(elbow[i], Vector3(lerpf(-2.0, -0.02, go), 0, 0), w)
	_grip(i, 0.03, 1.0)

## Serien: abwechselnd zustechen oder weiterdrehen. Ergebnis: Neigung.
func _flurry_pose(p: Player, w: float) -> float:
	var now := Time.get_ticks_msec() * 0.001
	if p.flurry.pose == "cyclone":
		rotation.y = TAU * fmod(now * 2.6 * p.attack.rate, 1.0)
		_spread_blades(w)
		return 0.2
	var beat := fmod(now / (p.flurry.every * 2.0) * p.attack.rate, 1.0)
	for i in 2:
		var k := fmod(beat + 0.5 * i, 1.0)
		_thrust(i, 1.0 - absf(k * 2.0 - 1.0), 1.0)
	torso.rotation.y = 0.35 * sin(beat * TAU)
	return 0.3

## Bahnen des Hammers, damit ein Schlag in den nächsten übergeht.
## Je Punkt: Zeit (1 = Treffer, beim Aufladen Sekunden), Hammer hoch, Arme hoch, Schultern, Ellbogen, Neigung, Ausfallschritt, Sprunghöhe, Körperdrehung.
const PATHS := {
	"hammer": [[0.0, 1.0, -1.9, -0.2, -0.3, 0.0, 0.1, 0.0, 0.0], [0.55, 2.2, -2.75, -0.3, -0.25, -0.3, 0.0, 0.0, 0.0], [1.0, -0.45, -0.85, 0.05, -0.25, 0.5, 0.7, 0.0, 0.0]],
	# Vom Boden weg klein nach links.
	"swat": [[0.0, -0.4, -0.85, -0.1, -0.25, 0.45, 0.6, 0.0, 0.0], [0.4, -0.25, -0.95, -0.85, -0.4, 0.35, 0.5, 0.0, 0.0], [1.0, -0.05, -1.15, 0.8, -0.1, 0.3, 0.6, 0.0, 0.0], [1.5, 0.0, -1.2, 1.05, -0.1, 0.25, 0.5, 0.0, 0.0]],
	# Der Schwung läuft links hoch, über den Kopf und wieder hinunter.
	"round": [[0.0, 0.05, -1.2, 1.1, -0.1, 0.25, 0.5, 0.0, 0.0], [0.35, 1.3, -1.9, 1.2, -0.2, 0.0, 0.2, 0.0, 0.0], [0.68, 2.4, -2.85, 0.3, -0.25, -0.35, 0.0, 0.0, 0.0], [1.0, -0.5, -0.85, -0.15, -0.2, 0.6, 0.9, 0.0, 0.0]],
	"shove": [[0.0, -0.3, -0.8, -0.1, -0.3, 0.45, 0.6, 0.0, 0.0], [0.5, 0.05, 0.25, -0.6, -1.7, 0.0, 0.1, 0.0, 0.0], [1.0, 0.0, -1.5, 0.3, -0.02, 0.45, 0.9, 0.0, 0.0]],
	# Rechts am Körper vorbei nach hinten, über den Kopf, mit einem Hopser.
	"hop": [[0.0, 0.0, -1.5, 0.2, -0.05, 0.4, 0.8, 0.0, 0.0], [0.28, -1.7, -0.2, -0.8, -0.1, 0.2, 0.2, 0.0, 0.0], [0.5, -3.1, 0.5, -0.9, -0.3, -0.1, 0.0, 0.25, 0.0], [0.72, -4.1, -2.85, -0.3, -0.25, -0.35, 0.0, 0.6, 0.0], [1.0, -6.75, -0.85, 0.0, -0.2, 0.6, 1.0, 0.0, 0.0]],
	"double": [[0.0, 0.2, -1.2, 0.5, -0.4, 0.1, 0.3, 0.0, 0.0], [0.5, 1.2, -1.9, 0.45, -0.6, 0.0, 0.3, 0.0, 0.0], [1.0, -0.35, -0.95, 0.25, -0.25, 0.35, 0.5, 0.0, 0.0], [1.45, 1.1, -1.8, -0.45, -0.6, 0.05, 0.4, 0.0, 0.0], [1.85, -0.35, -0.95, -0.25, -0.25, 0.4, 0.6, 0.0, 0.0]],
	"whirl": [[0.0, 0.0, -1.3, -0.9, -0.3, 0.1, 0.3, 0.0, 0.0], [0.3, 0.05, -1.35, -1.0, -0.1, 0.15, 0.4, 0.0, 0.0], [1.0, 0.0, -1.35, 0.4, -0.05, 0.25, 0.5, 0.0, 5.4], [1.3, 0.0, -1.3, 0.6, -0.05, 0.25, 0.5, 0.0, 6.283]],
	"backswing": [[0.0, 2.3, -2.6, 0.9, -0.3, -0.2, 0.2, 0.0, 0.0], [0.35, 2.3, -2.9, 0.6, -0.2, -0.3, 0.2, 0.0, 0.0], [1.0, -0.5, -0.85, -0.3, -0.2, 0.6, 1.0, 0.0, 0.0]],
	"skyfall": [[0.0, 0.1, -0.5, -0.9, -0.5, 0.4, 0.9, 0.0, -2.3], [0.35, 1.6, -2.2, -0.5, -0.3, -0.1, 0.0, 1.5, -1.0], [0.68, 2.5, -2.95, 0.0, -0.25, -0.4, 0.0, 2.2, 0.0], [1.0, -0.55, -0.8, 0.0, -0.15, 0.7, 1.1, 0.0, 0.0]],
	"plunge": [[0.0, 2.4, -2.9, 0.0, -0.3, -0.3, 0.0, 0.0, 0.0], [0.45, 2.4, -2.95, 0.0, -0.3, -0.35, 0.0, 0.0, 0.0], [1.0, -0.55, -0.8, 0.0, -0.15, 0.7, 1.1, 0.0, 0.0]],
	"quake": [[0.0, 1.0, -1.9, 0.0, -0.3, 0.0, 0.1, 0.0, 0.0], [0.6, 1.75, -2.95, 0.0, -0.4, -0.35, 0.0, 0.12, 0.0], [1.0, -1.0, -0.75, 0.0, -0.1, 0.75, 1.2, 0.0, 0.0]],
	"load_0": [[0.0, 1.95, -2.75, -0.2, -0.25, -0.2, 0.1, 0.0, 0.0]],
	# Links am Körper vorbei nach hinten oben.
	"load_1": [[0.0, -0.45, -0.85, 0.3, -0.25, 0.45, 0.7, 0.0, 0.0], [0.14, -1.7, -0.2, 0.9, -0.2, 0.25, 0.4, 0.0, 0.0], [0.28, -3.0, 0.4, 1.0, -0.4, 0.0, 0.2, 0.0, 0.0], [0.45, -3.98, -2.6, 0.9, -0.3, -0.2, 0.3, 0.0, 0.0]],
	# Dreht sich erst vom Gegner weg, der Hammer schleift tief hinter ihm.
	"load_2": [[0.0, -0.45, -0.85, -0.3, -0.25, 0.5, 0.8, 0.0, 0.0], [0.3, 0.1, -0.5, -0.9, -0.5, 0.45, 0.9, 0.0, -2.3]],
	"load_air": [[0.0, 2.4, -2.9, 0.0, -0.3, -0.25, 0.0, 0.0, 0.0]],
}

## Setzt Arme, Schultern und Körper auf den Punkt der Bahn zur Zeit t. Ergebnis: Neigung.
func _follow_path(path: Array, t: float, w: float, shiver := 0.0) -> float:
	var i := 0
	while i < path.size() - 1 and t > path[i + 1][0]:
		i += 1
	var a: Array = path[i]
	var b: Array = path[mini(i + 1, path.size() - 1)]
	var k := 1.0 if a == b else smoothstep(0.0, 1.0, clampf((t - a[0]) / (b[0] - a[0]), 0.0, 1.0))
	var v := range(9).map(func(n): return lerpf(a[n], b[n], k))
	deep = v[6]
	position.y += v[7]
	rotation.y = v[8]
	torso.rotation.y = lerpf(torso.rotation.y, v[3], w)
	for n in 2:
		var s := -1.0 if n == 0 else 1.0
		_to(arm[n], Vector3(v[2] + shiver, -s * 0.55, 0), w)
		_to(elbow[n], Vector3(v[4], 0, 0), w)
	_grip(0, v[1] + shiver, w, -0.35)
	return v[5]

## Beide Hände am Stiel. up = Winkel des Hammers, raise = Winkel der Arme.
func _hammer_pose(up: float, raise: float, w: float) -> void:
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		_to(arm[i], Vector3(raise, 0, 0), w)
		arm[i].rotation.y = lerpf(arm[i].rotation.y, -s * 0.55, w)
		_to(elbow[i], Vector3(-0.25, 0, 0), w)
	_grip(0, up, w, -0.35)

func _wave_scarf(p: Player, now: float, w: float) -> void:
	var wind := 0.15
	if p.state == "dodge":
		wind = 1.5
	elif p.moving:
		wind = 1.0
	for i in scarf.size():
		var wave := sin(now * (4.0 + 7.0 * wind) - i * 1.1) * (0.06 + 0.12 * wind)
		var rest := 0.35 + wind * 0.75 if i == 0 else wind * 0.12
		_to(scarf[i], Vector3(rest + wave - (torso.rotation.x if i == 0 else 0.0), wave * 0.4, 0), w)

func _glow(p: Player, now: float) -> void:
	var boost := p.overdrive > 0.0
	for f in flames:
		f.visible = (p.state == "dodge" and weapon != "sword") or boost or p.sprinting or p.height > 0.5
		f.scale = Vector3(1, randf_range(0.8, 1.25) * (1.3 if p.state == "dodge" else 0.7), 1)
	if weapon == "blades":
		edge_mat.albedo_color = Color.WHITE
		var size_ := 1.0
		if boost:
			# Vertexfarbe mal Material: über 1 wird die Schneide fast weiß.
			edge_mat.albedo_color = Color(1.7, 1.12, 1.18) if sin(now * 22.0) > 0.0 else Color(1.2, 1.05, 1.08)
			size_ = 1.18
		if not worn:
			for g in gear:
				g.scale = Vector3.ONE * size_
		return
	if weapon == "sword":
		# Volle Wut: die Schneide pulsiert. In einer Haltung leuchtet sie in deren Farbe.
		var beat := 1.0 + 0.35 * (0.5 + 0.5 * sin(now * 9.0)) if p.skill_ready() or p.stance else 1.0
		var tint: Color = {"speed": Color(0.8, 0.76, 1.3), "rupture": Color(1.9, 1.0, 0.45), "energy": Color(2.0, 0.5, 0.4)}.get(p.stance.get("id", ""), Color.WHITE)
		edge_mat.albedo_color = Color(tint.r * beat, tint.g * (1.0 + (beat - 1.0) * 0.3), tint.b * (1.0 + (beat - 1.0) * 0.3))
		if not worn:
			gear[0].scale = Vector3.ONE * (1.1 if p.stance else 1.0)
		return
	if weapon == "axe":
		var hot := p.power if p.state == "attack" and not p.attack_done else (1.0 if p.state == "revenge" else 0.0)
		edge_mat.albedo_color = Color.WHITE * (1.0 + 0.7 * hot + (0.3 * sin(now * 9.0) if p.skill_ready() else 0.0))
		return
	for i in 4:
		cartridges[i].material_override.albedo_color = Kit.ENEMY if p.meter >= i + 0.99 else Kit.FRAME

## Ladung am Hammerkopf: Farbe und Größe je Stufe.
func show_heat(level: int, color: Color) -> void:
	if heat == null:
		return
	heat.visible = level > 0
	heat.scale = Vector3.ONE * (1.0 + 0.14 * level)
	heat.material_override.albedo_color = color

## Nachbild beim Ausweichen.
func ghost(world: Node3D) -> void:
	var m := Kit.mat(Color(Kit.OVERSHIELD, 0.45))
	var root := Node3D.new()
	world.add_child(root)
	for n in find_children("*", "MeshInstance3D", true, false):
		if n.is_in_group("monarc_solid"):
			var c := MeshInstance3D.new()
			c.mesh = n.mesh
			c.material_override = m
			root.add_child(c)
			c.global_transform = n.global_transform
	var t := root.create_tween()
	t.tween_property(m, "albedo_color:a", 0.0, 0.28)
	t.tween_callback(root.queue_free)
