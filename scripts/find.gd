class_name Find
extends Node3D
## Fundstelle: Wrackplatten (Legierung) oder Kristalle. Ein paar Schläge mit irgendeiner Waffe, und das Material ist da.

const RADIUS := 0.9
const HP := 90.0
const YIELD := 3

var game
var item := "Legierung"
var hp := HP
var model: Node3D
var wobble := 0.0

func _ready() -> void:
	model = Node3D.new()
	add_child(model)
	var l := Monarc.Limb.new()
	if item == "Kristall":
		for k in 5:
			var a := TAU * k / 5.0
			var tall := 1.5 - 0.22 * k
			var lean := Vector3(sin(a) * 0.45, a, cos(a) * 0.45) * (0.0 if k == 0 else 1.0)
			var at := Vector3(cos(a), 0, -sin(a)) * (0.0 if k == 0 else 0.42) + Vector3(0, tall * 0.42, 0)
			l.solid.cyl(0.2, 0.26, tall * 0.7, Color("49c9b6"), at, 6, lean)
			l.solid.cyl(0.26, 0.0, tall * 0.35, Color("b4fff0"), at + Basis.from_euler(lean) * Vector3(0, tall * 0.5, 0), 6, lean)
			l.ink.cyl(0.24, 0.3, tall * 0.76, Kit.INK, at, 6, lean)
			l.ink.cyl(0.31, 0.0, tall * 0.45, Kit.INK, at + Basis.from_euler(lean) * Vector3(0, tall * 0.5, 0), 6, lean)
	else:
		# Aufgebogene Hüllenplatten mit blanken Bruchkanten.
		for k in 3:
			var a := 0.5 + TAU * k / 3.0
			var rot := Vector3(-0.35, a, 0.12 * (k - 1))
			var at := Vector3(sin(a), 0, cos(a)) * 0.42
			var tall := 1.35 - 0.25 * k
			l.plate(Vector2(0.95, 0.16), Vector2(0.62, 0.1), tall, [Kit.CHROME, Kit.STEEL, Color("b9c6d8")][k], at + Vector3(0, tall * 0.42, 0), rot, Vector2(0.14, 0))
			l.box(Vector3(0.7, 0.1, 0.2), Kit.PLAYER if k == 0 else Kit.FRAME, at + Vector3(0, tall * 0.3, 0) + Vector3(sin(a), 0, cos(a)) * 0.05, rot)
		l.light(Vector3(0.16, 0.16, 0.16), Vector3(0, 0.55, 0), Kit.OVERSHIELD, Vector3(0.6, 0.6, 0))
	l.commit(model, {"solid": Kit.batch_mat("toon"), "ink": Kit.batch_mat("ink"), "glow": Kit.batch_mat("glow")})
	Kit.sector(self, 0.0, 1.0, 360, Color(Kit.INK, 0.2), 16).position.y = 0.03
	set_process(false)

func _process(delta: float) -> void:
	wobble = maxf(0.0, wobble - delta * 3.0)
	model.rotation.z = sin(wobble * 26.0) * 0.12 * wobble
	if wobble <= 0.0:
		set_process(false)

func take_hit(from: Vector3, facing: Vector3, hit: Dictionary) -> bool:
	var to := Kit.flat(position - from)
	if to.length() - RADIUS > hit.reach or (hit.arc < 360 and to.length() > 1.2 and facing.angle_to(to) > deg_to_rad(hit.arc * 0.5)):
		return false
	hp -= hit.damage
	wobble = 1.0
	set_process(true)
	game.burst(position + Vector3(0, 0.8, 0), Color("b4fff0") if item == "Kristall" else Kit.CHROME, 4)
	if hp <= 0.0:
		game.world.finds.erase(self)
		game.found(item, YIELD)
		game.burst(position + Vector3(0, 0.8, 0), Color("49c9b6") if item == "Kristall" else Kit.STEEL, 9)
		queue_free()
	return true
