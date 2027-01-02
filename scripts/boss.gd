class_name Boss
extends Node3D
## Ein Giant. Alle Werte kommen aus giants.gd, der Körper aus models.gd.
## Brechbare Teile, Betäubung, angesagte Angriffe, Eigenarten je Giant.

const NOTICE := 13.0      # ab hier bemerkt er den Spieler
const GIVE_UP := 17.0
const LINE := 18.0        # Länge von Sturm und Strahl
const FALL := 6.0         # so lange liegt er nach einer Unterbrechung
const AIM_RANGE := 7.5    # bis hier dreht sich ein Schlag zu ihm
const TEACH := 3          # so oft zeigt ein neuer Angriff noch seine Fläche
const TOO_SOON := 0.4     # so lange nach Beginn des Aufladens zählt noch kein Schlag: nur gezieltes Unterbrechen
## Leichte Giants (mit "hop") straucheln nach Treffern ab so viel Wucht: kurz langsamer, kein Wegspringen.
const REEL := {"from": 45.0, "time": 2.2, "slow": 0.45}
const ALONE := 0.8          # so viel näher als alles andere steht ein Teil allein im Weg
const TRACE := 3          # alle so viele Bilder folgen die Umrisse der Pose

var id := "rammbock"
var alpha := false
var def := {}
var parts := {}
var max_hp := 1.0
var size := 1.0
var radius := 2.0

var game
var room: Room
var hp := 1.0
var stagger := 0.0
var state := "roam"   # roam (ahnungslos), walk, hop, windup, active, recover, down, dead
var roam_goal := Vector3.ZERO
var lost := 0.0           # so lange ist der Spieler schon weg
var timer := 1.5
var attack := ""
var move := {}            # Daten des laufenden Angriffs
var last_attack := ""
var overclock := false
var heat := 0.0            # Restzeit im Overclock, danach Abklingzeit
var severed := 0
var repeats := 0           # noch folgende Wiederholungen eines Angriffs
var fresh := true          # erstes Ausholen; nur das lässt sich unterbrechen
var tried := false         # jemand hat versucht, das Aufladen zu unterbrechen
var ready_shown := false   # das Zeichen zum Unterbrechen war schon da
var dazed := false         # Betäubung voll, fällt aber erst nach dem laufenden Angriff
var passes := 0            # Schwenks des Strahls
var hop_wait := 2.0
var reeling := 0.0           # strauchelt nach einem schweren Treffer
var hop_dir := Vector3.ZERO
var orbit_side := 1.0
var pace := 0.0            # Lauftempo in diesem Bild, für die Bewegung des Modells
var lift := 0.0            # Sprunghöhe in diesem Bild
var telegraphs: Array = []
var zones: Array = []      # Mörser-/Strahlziele
var charge_left := 0.0
var charge_hit := false
var flash := 0.0
var shove := Vector3.ZERO          # Rückstoß des Körpers nach einem Treffer, nur fürs Auge
var shown := Vector3.ZERO          # davon steckt gerade im Körper
var rng := RandomNumberGenerator.new()

var body: Node3D
var core: MeshInstance3D
var load_ := 0.0             # Belastung, siehe Damage.LOAD
var load_limit := 1.0
var burning := 0.0
var burn_tick := 0.0
var base_ring: MeshInstance3D   # türkis am Boden, nur solange man ihn unterbrechen kann
var rig := {}              # bewegliche Glieder, siehe models.gd
var spots := {}            # Teil -> leuchtende offene Stelle
var glows := {}            # Stelle -> Leuchthülle {"mat", "nodes"}
var marks := {}            # Stellen, die der nächste Schlag träfe -> true
var signs := {}            # Stelle -> kleines Zeichen darüber (✂ oder ◆)
var sources := {}          # Stelle -> Gruppen von Netzen, siehe Outline.group()
var shapes := {}           # Stelle -> {"polys", "mid", "far"}, Umrisse im eigenen Raum
var solid := []            # Vielecke, in die der Spieler nicht hineinläuft
var half_width := 1.0
var drawing: MeshInstance3D  # Umrisse auf dem Boden, nur zum Testen
var hits := 0
var open_hits := 0
var crits := 0
var fight_time := 0.0

func _ready() -> void:
	rng.randomize()
	def = Giants.make(id, alpha)
	parts = def.parts
	size = def.size
	radius = def.radius * size
	max_hp = def.hp
	load_limit = Damage.LOAD.fire * (2.0 if def.element == "fire" else 1.0)
	hp = max_hp
	scale = Vector3.ONE * size
	roam_goal = position
	Kit.sector(self, 0.0, def.radius + 0.3, 360, Color(Kit.INK, 0.22)).position.y = 0.03
	base_ring = Kit.sector(self, def.radius + 0.5, def.radius + 0.8, 360, Color(Kit.PHASE, 0.95))
	base_ring.visible = false
	orbit_side = 1.0 if rng.randf() < 0.5 else -1.0
	body = Node3D.new()
	add_child(body)
	Models.build(self)
	_find_sources()
	for part in parts:
		if parts[part].get("open", false):
			_break(part, true)
	_trace()
	for poly in solid:
		for v in poly:
			half_width = maxf(half_width, absf(v.x))
	if def.has("practice"):
		state = "walk"

## Name im Spiel-Log.
func tag() -> String:
	return id + ("_alpha" if alpha else "")

func broken(part: String) -> bool:
	return parts[part].hp <= 0.0

## Sitzt noch unter einem anderen Teil und ist deshalb nicht treffbar.
func covered(part: String) -> bool:
	return parts[part].has("after") and not broken(parts[part].after)

## Ab, aber dahinter hängt noch ein Teil: hier ist nichts mehr zu treffen.
func gone(part: String) -> bool:
	return broken(part) and parts.values().any(func(p): return p.get("after", "") == part)

func _to_world(local: Vector3) -> Vector3:
	return position + local.rotated(Vector3.UP, rotation.y) * size

# ---------------------------------------------------------------- Treffer

## Welche Netze gehören zu welcher Stelle? rig.hull = fester Körper, rig.limbs = treffbar, aber man kann hindurch.
func _find_sources() -> void:
	var own := []
	for part in parts:
		own += parts[part].nodes
	var roots: Array = rig.hull.map(func(g): return g[0]) + rig.get("limbs", []).map(func(g): return g[0]) + rig.get("skip", [])
	var groups := func(list: Array) -> Array:
		return list.map(func(g): return Outline.group(g, own + roots.filter(func(n): return not n in g)))
	sources["hull"] = groups.call(rig.hull)
	sources["limbs"] = groups.call(rig.get("limbs", []))
	for part in parts:
		sources[part] = [Outline.group(parts[part].nodes, own.filter(func(n): return not n in parts[part].nodes))]

## Umrisse aus der laufenden Pose nachziehen.
func _trace() -> void:
	var frame := Transform3D(Basis(Vector3.UP, rotation.y), position).affine_inverse()
	var trace := func(groups: Array, grow := 0.0) -> Array: return groups.map(func(g): return Outline.hull(g, frame, grow))
	var found := {"body": trace.call(sources.hull)}
	solid = found.body.duplicate()
	found.body += trace.call(sources.limbs)
	for part in parts:
		if gone(part):
			continue
		if broken(part):  # offene Stelle: rund um das Leuchtzeichen
			var at: Vector3 = frame * spots[part].global_position
			found[part] = [Outline.disc(Vector2(at.x, at.z), 0.7 * size)]
			continue
		var polys: Array = trace.call(sources[part], 0.2)
		# Was noch unter einem anderen Teil steckt, zählt zu diesem: Schweif -> erst die Spitze.
		var place: String = parts[part].after if covered(part) else part
		found[place] = found.get(place, []) + polys
		if parts[part].kind == "break":
			solid += trace.call(sources[part])
	solid = Outline.merge(solid)
	shapes.clear()
	for place in found:
		var all := PackedVector2Array()
		for poly in found[place]:
			all.append_array(poly)
		var box := Rect2(all[0], Vector2.ZERO)
		for v in all:
			box = box.expand(v)
		shapes[place] = {"polys": found[place], "mid": box.get_center(), "far": box.size.length() * 0.5}
	if game.save.settings.get("outlines", false) or drawing:
		_draw_outlines()

## Trefferzonen auf den Boden zeichnen (Einstellung zum Testen).
func _draw_outlines() -> void:
	if drawing == null:
		drawing = MeshInstance3D.new()
		drawing.mesh = ImmediateMesh.new()
		drawing.material_override = Kit.batch_mat("glow")
		drawing.material_override.no_depth_test = true
		drawing.top_level = true
		add_child(drawing)
	drawing.visible = game.save.settings.outlines and state != "dead"
	drawing.global_transform = Transform3D(Basis(Vector3.UP, rotation.y), position + Vector3(0, 0.08, 0))
	var mesh: ImmediateMesh = drawing.mesh
	mesh.clear_surfaces()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for place in shapes:
		var color: Color = Kit.PLAYER if place == "body" else (Kit.ENEMY if broken(place) else (Damage.COLORS.slash if parts[place].kind == "sever" else Damage.COLORS["break"]))
		for poly in shapes[place].polys:
			for i in poly.size() - 1:
				var side: Vector2 = (poly[i + 1] - poly[i]).normalized().orthogonal() * 0.05
				var q := [poly[i] - side, poly[i] + side, poly[i + 1] + side, poly[i + 1] - side]
				for k in [0, 1, 2, 0, 2, 3]:
					mesh.surface_set_color(color)
					mesh.surface_add_vertex(Vector3(q[k].x, 0, q[k].y))
	mesh.surface_end()

func _local(at: Vector3) -> Vector2:
	var l := (at - position).rotated(Vector3.UP, -rotation.y)
	return Vector2(l.x, l.z)

func _local_dir(dir: Vector3) -> Vector2:
	var l := dir.rotated(Vector3.UP, -rotation.y)
	return Vector2(l.x, l.z)

## Punkt einer Stelle in der Welt.
func spot_of(place: String) -> Vector3:
	var mid: Vector2 = shapes[place].mid
	return position + Vector3(mid.x, 0, mid.y).rotated(Vector3.UP, rotation.y)

## Abstand eines Schlags zum Umriss einer Stelle; INF, wenn sie nicht im Schlagkegel liegt.
## hit.to = Ende einer Strecke (Schnitt-Dash), sonst zählt der Kegel vor from.
func _gap(place: String, from: Vector3, dir: Vector3, hit: Dictionary) -> float:
	var at := _local(from)
	var shape: Dictionary = shapes[place]
	var best := INF
	if hit.has("to"):
		for poly in shape.polys:
			best = minf(best, Outline.path_gap(poly, at, _local(hit.to)))
		return best
	if at.distance_to(shape.mid) - shape.far > hit.get("reach", INF):
		return INF  # viel zu weit weg, Rechnung sparen
	for poly in shape.polys:
		best = minf(best, Outline.cone_gap(poly, at, _local_dir(dir), deg_to_rad(hit.arc * 0.5)))
	return best

## Abstand des Spielers zum festen Körper, für Sturm und Sprünge.
func _touching(at: Vector3) -> float:
	var l := _local(at)
	return solid.reduce(func(best, poly): return minf(best, Outline.gap(poly, l)), INF)

## Spieler aus dem Umriss schieben, zügig statt mit einem Sprung.
func _push_out(player: Player, delta: float) -> void:
	if player.state == "dodge" or player.airborne():
		return
	var at := _local(player.position)
	var away := Vector2.ZERO
	var depth := 0.0
	for poly in solid:
		var edge := Outline.nearest(poly, at)
		var in_it := Outline.inside(poly, at)
		var d := Player.RADIUS + (edge.distance_to(at) if in_it else -edge.distance_to(at))
		if d > depth:
			depth = d
			away = (edge - at if in_it else at - edge).normalized()
	if depth > 0.0:
		var dir := Vector3(away.x, 0, away.y).rotated(Vector3.UP, rotation.y)
		player.position += dir * minf(depth, 16.0 * delta)

## Die Schadensart sucht sich ihr Ziel: Kern offene Stellen, Schnitt und Bruch ihre Teile.
func _suits(place: String, type: String) -> bool:
	if type == "core" and place == weak_spot():
		return true
	if place == "body":
		return false
	if type == "core":
		return broken(place)
	return not broken(place) and parts[place].kind == ("sever" if type == "slash" else "break")

func _score(place: String, type: String) -> float:
	if _suits(place, type):
		return -10.0
	if type == "core":
		return 0.0 if place == "body" else 1.5  # Kern prallt an heilen Teilen ab, lieber daran vorbei auf den Rumpf
	if place == "body":
		return 0.8  # Teile liegen außen, der Rumpf dahinter
	return -1.0 if broken(place) else 0.0

## Welche Stelle trifft dieser Schlag? "" = keine. Die passende geht vor, außer ein Teil steht allein als Erstes
## im Weg (Schwanz von hinten): Wer genau dorthin schlägt, trifft es mit jeder Waffe.
func pick(from: Vector3, dir: Vector3, hit: Dictionary, type: String) -> String:
	var best := ""
	var best_d := INF
	var first := ""
	var gaps := [INF, INF]  # die beiden kleinsten Abstände
	var at := _local(from)
	var look := _local_dir(dir)
	for place in shapes:
		var gap := _gap(place, from, dir, hit)
		if gap < gaps[0]:
			gaps = [gap, gaps[0]]
			first = place
		elif gap < gaps[1]:
			gaps[1] = gap
		if gap > hit.reach:
			continue
		var d := gap + _score(place, type)
		if place != "body" and not hit.has("to"):
			d += 0.8 * absf(look.angle_to(shapes[place].mid - at))
		if d < best_d:
			best_d = d
			best = place
	if best != "" and first != best and first != "body" and gaps[1] - gaps[0] > ALONE and not hit.has("to"):
		if shapes[first].polys.any(func(poly): return Outline.off_angle(poly, at, look) < 0.2):
			return first
	return best

## Alle Stellen, die ein Schlag überstreicht (Energiewelle).
func touched(from: Vector3, dir: Vector3, hit: Dictionary) -> Array:
	return [] if state == "dead" else shapes.keys().filter(func(p): return _gap(p, from, dir, hit) <= hit.reach)

func in_reach(from: Vector3, reach: float) -> bool:
	return state != "dead" and shapes.keys().any(func(p): return _gap(p, from, Vector3.ZERO, {"arc": 360, "reach": reach}) <= reach)

## Zielhilfe: [Wertung, Richtung] zur besten Stelle, sonst [].
## Ohne Stick sucht sie frei. Mit Stick schlägt man dahin, wohin man drückt; nur eine passende Stelle
## bis help Grad daneben zieht den Schlag noch zu sich.
func aim_spot(from: Vector3, stick: Vector3, type: String, reach: float, help := 180.0) -> Array:
	var best := []
	var at := _local(from)
	for place in shapes:
		var shape: Dictionary = shapes[place]
		var gap := _gap(place, from, Vector3.ZERO, {"arc": 360, "reach": AIM_RANGE})
		if gap > AIM_RANGE:
			continue
		var aim: Vector2 = shape.mid
		if place == "body":  # großer Umriss: die nächste Kante, nicht die Mitte
			var edges: Array = shape.polys.map(func(poly): return Outline.nearest(poly, at))
			edges.sort_custom(func(a, b): return a.distance_to(at) < b.distance_to(at))
			aim = edges[0]
		var score := gap + _score(place, type) if gap <= reach else 50.0 + gap + (0.0 if place == "body" else 1.0)
		if stick != Vector3.ZERO:
			var look := _local_dir(stick)
			var off: float = shape.polys.reduce(func(m, poly): return minf(m, Outline.off_angle(poly, at, look)), PI)
			if gap > reach or not _suits(place, type) or off > deg_to_rad(help):
				continue
			score += off * 2.0
		if best.is_empty() or score < best[0]:
			var way := aim - at if aim.distance_to(at) > 0.05 else -at
			var dir := Vector3(way.x, 0, way.y).rotated(Vector3.UP, rotation.y).normalized()
			if stick != Vector3.ZERO:  # nie weiter als erlaubt vom Stick weg
				dir = stick.rotated(Vector3.UP, clampf(stick.signed_angle_to(dir, Vector3.UP), -deg_to_rad(help), deg_to_rad(help)))
			best = [score, dir]
	return best

## hit = Werte des Schlags, siehe Player._make_hit().
func take_hit(from: Vector3, dir: Vector3, hit: Dictionary) -> bool:
	if state == "dead":
		return false
	var type := Damage.main_type(hit.mix)
	# only = genau diese Stelle (Energiewelle geht durch mehrere).
	var best: String = hit.only if hit.has("only") else pick(from, dir, hit, type)
	if not shapes.has(best):
		return false
	notice()
	hits += 1
	if _suits(best, type):
		game.count("passend")
	var intact: bool = best != "body" and not broken(best)
	# Ein aufladendes Teil zählt solange als offene Stelle.
	var open: bool = best == weak_spot() or (best != "body" and not intact)
	var where := spot_of(best)
	var element: String = parts[best].element if intact else def.element
	var dealt := Damage.deal(hit.damage, hit.mix, "open" if open else ("part" if intact else "body"), parts[best].kind if intact else "", hit.element, element, hit.get("share", Damage.SHARE))
	var boost := 1.25 if state == "down" else 1.0
	for t in dealt.by:
		game.count(Damage.NAMES[t].to_lower(), dealt.by[t] * boost)
	var push: float = hit.stagger
	var color: Color = Damage.COLORS[type]
	if hit.get("interrupts", false) and can_interrupt():
		_interrupted()
	if hit.get("slam", false):
		_slammed()
	if intact:
		var p: Dictionary = parts[best]
		var rip: Dictionary = hit.get("part", {})
		p.hp -= Damage.deal(hit.damage, hit.mix, "part", p.kind, hit.element, element, hit.get("share", Damage.SHARE)).part * rip.get(p.kind, 1.0) * rip.get("rip", 1.0)
		# Blass: Diese Schadensart taugt für dieses Teil kaum.
		if not open and Damage.PART[p.kind][type] < 0.5:
			color = color.lerp(Kit.STEEL, 0.6)
		if p.hp <= 0.0:
			_break(best)
			push += 110.0
	if open:
		open_hits += 1
		game.burst(where + Vector3(0, 1.6 * size, 0), Kit.ENEMY, 4)
	if hit.crit:
		crits += 1
	var total: float = dealt.life * boost
	_note(type, dealt.by, boost)
	hp -= total
	flash = 0.1
	# Der Körper gibt kurz nach, je wuchtiger der Schlag.
	shove = dir.rotated(Vector3.UP, -rotation.y) * clampf(push / 260.0, 0.03, 0.22)
	# Jeder Schlag macht ein wenig von allem; gezeigt wird nur die Art mit dem meisten Schaden.
	game.popup(where + Vector3(rng.randf_range(-0.5, 0.5), 0, 0), ("%d!" if open or hit.crit else "%d") % maxf(1.0, dealt.by.values().max() * boost), color, 2 if hit.crit else (1 if open else 0))
	if dealt.load > 0.0:
		_heat_up(dealt.load * hit.get("load", 1.0) + hit.get("load_more", 0.0))
	if push >= REEL.from and def.has("hop"):
		if reeling <= 0.0:
			game.popup(position, "STRAUCHELT", Kit.STEEL)
		reeling = REEL.time
	_add_stagger(push)
	_check_life()
	return true

## Belastung: Ist das Konto voll, brennt er eine Weile.
func _heat_up(amount: float) -> void:
	if burning > 0.0 or def.has("practice"):
		return
	load_ += amount
	if load_ < load_limit:
		return
	load_ = 0.0
	load_limit *= Damage.LOAD_GROWTH
	burning = Damage.BURN.time
	game.count("brand")
	game.popup(position + Vector3(0, 0.9, 0), "BRENNT", Kit.FIRE)
	game.ring(position, radius + 1.5, Kit.FIRE)

func _burn(delta: float) -> void:
	if burning <= 0.0 or state == "dead":
		return
	burning = maxf(0.0, burning - delta)
	var was := burn_tick
	burn_tick += delta
	var loss: float = max_hp * Damage.BURN.rate * (0.5 if def.element == "fire" else 1.0)
	hp -= loss * delta
	if floorf(was / 0.2) != floorf(burn_tick / 0.2):
		game.burst(spot_of(shapes.keys()[rng.randi() % shapes.size()]) + Vector3(0, 1.2 * size, 0), Kit.FIRE, 2)
	if floorf(was) != floorf(burn_tick):
		game.count("brandschaden", loss)
		game.popup(position, "%d" % loss, Kit.FIRE)
	_check_life()

func _break(part: String, silent := false) -> void:
	parts[part].hp = 0.0
	glows.erase(part)
	for n in parts[part].nodes:
		n.visible = false
	if parts[part].kind == "sever":
		severed += 1
	# Kaputte Stelle leuchtet als Schwachstelle.
	if not gone(part):
		var spot := Vector3(parts[part].offset.x * 0.8, def.get("spot_height", 1.7), parts[part].offset.z * 0.8)
		var w := Kit.box(body, Vector3(0.5, 0.5, 0.5), Kit.ENEMY, spot, 0.04, true)
		w.rotation = Vector3(0.7, 0.7, 0)
		spots[part] = w
	_trace()
	if silent:
		return
	game.part_broken(self, part)
	game.popup(_to_world(parts[part].offset), ("%s ABGETRENNT" if parts[part].kind == "sever" else "%s GEBROCHEN") % parts[part].name.to_upper(), Kit.F10)
	game.burst(_to_world(parts[part].offset) + Vector3(0, 1.5, 0), Kit.F10, 14)
	game.hitstop(0.18)
	game.shake(0.6)
	if def.has("practice"):
		return
	# Kernschock: Jedes verlorene Teil kostet ihn ein festes Stück Leben.
	var shock: float = max_hp * Damage.SHOCK
	hp -= shock
	game.count("kernschock", shock)
	game.popup(position + Vector3(0, 0.9, 0), "KERNSCHOCK %d" % shock, Damage.COLORS.core)

func _check_life() -> void:
	if def.has("practice"):
		hp = max_hp
	elif hp <= 0.0 and state != "dead":
		_die()

func _add_stagger(amount: float) -> void:
	if state == "down" or def.has("practice"):
		return
	stagger = minf(stagger + amount, def.stagger)
	if stagger >= def.stagger:
		# Abbrechen lassen sich nur aufgeladene Angriffe: Alles andere bringt er zu Ende und fällt danach.
		if state in ["windup", "active"]:
			dazed = true
		else:
			_daze()

func _daze() -> void:
	game.count("betaeubt")
	knock_down(4.0, "BETÄUBT")

func knock_down(time: float, text: String) -> void:
	clear_telegraphs()
	# Liegt er schon, wird die Zeit nie kürzer.
	timer = max(time, timer) if state == "down" else time
	state = "down"
	stagger = 0.0
	dazed = false
	repeats = 0
	game.popup(position + Vector3(0, 1.8 * size, 0), text, Kit.SHIELD)  # über der Schadenszahl

# ---------------------------------------------------------------- Unterbrechen

## Lädt er gerade sichtbar auf?
func charging() -> bool:
	return state == "windup" and fresh and move.has("glow")

## Mitten im Sprung (Drahtmarder)?
func jumping() -> bool:
	return state == "active" and move.get("air", false)

## Nur jetzt lässt er sich unterbrechen: beim Aufladen, sobald es hell leuchtet, und im Sprung.
func can_interrupt() -> bool:
	return jumping() or (charging() and move.windup - timer >= TOO_SOON)

## Die leuchtende Stelle, sonst "".
func shining() -> String:
	return move.get("glow", "legs") if charging() or jumping() else ""

## Diese Stelle zählt beim Aufladen als offen.
func weak_spot() -> String:
	return move.get("weak", move.glow) if charging() else ""

## Ein unterbrechender Schlag holt in der Nähe aus.
func tried_to_interrupt(from: Vector3) -> void:
	tried = tried or (charging() and Kit.flat(from - position).length() < radius + 6.0)

func _interrupted(longer := 1.0) -> void:
	var air := jumping()
	var after := snappedf(move.windup - timer, 0.01) if not air else 0.0
	game.count("abgefangen" if air else "unterbrochen")
	GameLog.add("unterbrochen", {"gegner": tag(), "angriff": move.log, "sprung": true} if air else {"gegner": tag(), "angriff": move.log, "nach": after})
	tried = false
	knock_down(def.get("fall", FALL) * longer, "ABGEFANGEN" if air else "UNTERBROCHEN")
	verdict = "Unterbrochen nach %.1f s" % after
	game.burst(position + Vector3(0, 1.8 * size, 0), Kit.PHASE, 22)
	game.ring(position, radius + 2.0, Kit.PHASE)
	game.shake(0.7)
	game.hitstop(0.16)
	game.vibrate(70)

## Dritter Hammerschlag mit allem, was geht: Er liegt, egal was er gerade tut.
func _slammed() -> void:
	game.count("geschmettert")
	GameLog.add("geschmettert", {"gegner": tag(), "in": state})
	knock_down(Weapons.SLAM_TIME, "NIEDERGESCHMETTERT")
	game.ring(position, radius + 3.0, Kit.ENEMY)
	game.dust(position, 0.6 * size, 14)
	game.shake(0.9)
	game.vibrate(120)

## Das Aufladen ist durch: War ein Versuch dabei, kam er zu spät.
func _charge_done() -> void:
	if tried:
		tried = false
		game.count("zu_spaet")
		verdict = "Zu spät"
		if def.has("practice"):
			game.popup(position, "ZU SPÄT", Kit.STEEL)

## Die Impulswelle des Hammers kommt an: unterbricht Aufgeladenes, sonst gibt es nur viel Wucht.
func impulse(part_damage := 0.0, longer := 1.0) -> bool:
	if state == "dead":
		return false
	notice()
	if part_damage > 0.0:
		for part in parts:
			if parts[part].hp > 0.0 and not covered(part):
				parts[part].hp -= part_damage
				if parts[part].hp <= 0.0:
					_break(part)
	if can_interrupt():
		_interrupted(longer)
	else:
		_add_stagger(Weapons.IMPULSE.stagger)
	_check_life()
	return true

# ---------------------------------------------------------------- Leuchten

## Leuchthülle über einem Teil, einer offenen Stelle oder einem anderen Bauteil (rig.glow).
func _shell(place: String) -> Dictionary:
	if not glows.has(place):
		var source: Array = [core]
		if spots.has(place):
			source = [spots[place]]
		elif parts.has(place):
			source = parts[place].nodes
		elif rig.get("glow", {}).has(place):
			source = rig.glow[place]
		var mat := Kit.mat(Color(Kit.PHASE, 0.5))
		mat.cull_mode = BaseMaterial3D.CULL_BACK
		mat.grow = true
		mat.grow_amount = 0.05
		var nodes := []
		for n in source:
			for m in ([n] if n is MeshInstance3D else []) + n.find_children("*", "MeshInstance3D", true, false):
				var shell := MeshInstance3D.new()
				shell.mesh = m.mesh
				shell.material_override = mat
				m.add_child(shell)
				nodes.append(shell)
		glows[place] = {"mat": mat, "nodes": nodes}
	return glows[place]

## Am Giant leuchtet immer nur eines: türkis = jetzt unterbrechen. Erst matt, dann hell und ohne Flackern.
## Offene Stellen sind ruhig orange. Was der nächste Schlag träfe, zeigt ein kleines Zeichen wie in der Teileliste.
func _update_glow() -> void:
	var hot := shining()
	if hot != "":
		_shell(hot)
	var now_ := can_interrupt()
	if now_ and not ready_shown and not jumping():
		game.ring(position, radius + 1.6, Kit.PHASE)
	ready_shown = now_
	base_ring.visible = now_
	for place in glows:
		var color := Color(Kit.PHASE, 0.0)
		if place == hot:
			color = Color(Kit.PHASE.lerp(Color.WHITE, 0.25), 0.85) if now_ else Color(Kit.PHASE, 0.25)
		for n in glows[place].nodes:
			n.visible = color.a > 0.0
		glows[place].mat.albedo_color = color
	for part in spots:
		spots[part].scale = Vector3.ONE * (1.5 if marks.has(part) else 1.1)
	for place in parts:
		var on: bool = marks.has(place) and not broken(place)
		if on and not signs.has(place):
			var l := Label3D.new()
			l.text = "✂" if parts[place].kind == "sever" else "◆"
			l.modulate = Color.WHITE
			l.outline_modulate = Kit.INK
			l.font_size = 72
			l.outline_size = 20
			l.pixel_size = 0.008
			l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			l.no_depth_test = true
			l.top_level = true
			add_child(l)
			signs[place] = l
		if signs.has(place):
			signs[place].visible = on
			if on:
				signs[place].global_position = spot_of(place) + Vector3(0, def.get("spot_height", 1.7) * size + 1.1, 0)

# ---------------------------------------------------------------- Prüfstand

var verdict := ""          # letztes Ergebnis beim Unterbrechen
var noted := []            # Schaden der letzten Sekunden: [Zeit, Art, Menge]

var session := {}          # laufende Messung fürs Log: Waffe, Beginn, letzter Treffer, Schaden je Art

func _note(_type: String, by: Dictionary, boost: float) -> void:
	if def.has("practice"):
		var item: String = game.player.item
		if session and session.waffe != item:
			_log_session()
		if session.is_empty():
			session = {"waffe": item, "von": fight_time, "treffer": 0, "slash": 0.0, "break": 0.0, "core": 0.0}
		session["bis"] = fight_time
		session.treffer += 1
		for t in by:
			noted.append([fight_time, t, by[t] * boost])
			session[t] += by[t] * boost

## Nach 4 s Pause kommt die Messung ins Log: Schaden je Sekunde, damit sich Waffen vergleichen lassen.
func _log_session() -> void:
	var time: float = session.bis - session.von
	if time >= 5.0:
		var sum: float = session.slash + session["break"] + session.core
		GameLog.add("pruefstand", {"waffe": session.waffe, "stufe": game.save.levels[session.waffe], "dauer": roundi(time), "treffer": session.treffer,
			"je_s": roundi(sum / time), "schnitt": roundi(session.slash / time), "bruch": roundi(session["break"] / time), "kern": roundi(session.core / time)})
	session = {}

## Schaden je Sekunde und Art über die letzten Sekunden.
func readout() -> Dictionary:
	var out := {"slash": 0.0, "break": 0.0, "core": 0.0}
	noted = noted.filter(func(n): return fight_time - n[0] < 8.0)
	if noted:
		var time := maxf(2.0, fight_time - noted[0][0])
		for n in noted:
			out[n[1]] += n[2] / time
	return out

## Übungsgegner: steht still, lädt alle paar Sekunden auf, heilt sich und seine Teile.
func _practice(delta: float) -> void:
	fight_time += delta
	if session and fight_time - session.bis > 4.0:
		_log_session()
	timer -= delta
	match state:
		"roam", "walk":
			if timer <= 0.0:
				begin_attack("pulse")
		"windup":
			if timer <= 0.0:
				_charge_done()
				game.ring(position, 3.4, Kit.ENEMY)
				state = "recover"
				timer = move.recover
		_:
			if timer <= 0.0:
				state = "walk"
				timer = def.pause[0]
	for part in parts:
		var p: Dictionary = parts[part]
		if broken(part) and not p.get("open", false):
			p["mend"] = p.get("mend", 6.0) - delta
			if p.mend <= 0.0:
				p.erase("mend")
				p.hp = p.full
				spots[part].queue_free()
				spots.erase(part)
				glows.erase(part)
				for n in p.nodes:
					n.visible = true
				_trace()
	_push_out(game.player, delta)
	Models.animate(self, delta)
	_follow_pose()

func _die() -> void:
	hp = 0.0
	clear_telegraphs()
	state = "dead"
	for l in signs.values():
		l.visible = false
	if drawing:
		drawing.visible = false
	body.rotation.z = 0.35
	body.position.y = -0.5
	core.visible = false
	game.burst(position + Vector3(0, 2, 0), Kit.ENEMY, 40)
	game.shake(0.8)
	game.enemy_died(self)

# ---------------------------------------------------------------- Verhalten

func _follow_pose() -> void:
	if Engine.get_physics_frames() % TRACE == get_index() % TRACE:
		_trace()

func _physics_process(delta: float) -> void:
	if state == "dead":
		return
	flash = max(0.0, flash - delta)
	_burn(delta)
	if state == "dead":
		return
	_update_glow()
	core.material_override.albedo_color = Color.WHITE if flash > 0.0 else (Kit.DANGER if overclock else Kit.ENEMY)
	if game.over:
		return
	if def.has("practice"):
		_practice(delta)
		return
	if state != "roam":
		fight_time += delta
	hop_wait = max(0.0, hop_wait - delta)
	reeling = maxf(0.0, reeling - delta)
	if def.has("overclock"):
		_update_overclock(delta)
	var rate: float = def.overclock.rate if overclock else 1.0
	var player: Player = game.player
	var to := Kit.flat(player.position - position)
	lift = 0.0
	pace = 0.0

	# Verliert er den Spieler durch einen Gang, streift er weiter.
	lost = lost + delta if to.length() > GIVE_UP and not room.contains(player.position, 0.0) else 0.0
	if lost > 2.5 and state in ["walk", "recover"]:
		state = "roam"
		roam_goal = position

	match state:
		"roam":
			_roam(delta)
			if to.length() < NOTICE and room.contains(player.position, -2.0):
				notice()
		"walk":
			if def.has("orbit"):
				_prowl(to, delta)
			else:
				_turn(to, def.turn * rate, delta)
				if to.length() > def.keep * size:
					_advance(def.speed * rate, delta)
			timer -= delta * rate
			if _wants_hop(to):
				_start_hop(to)
			elif timer <= 0.0:
				_choose_attack(to)
		"hop":
			timer -= delta
			if not room.blocked(position + hop_dir * 0.6, radius):
				position += hop_dir * 15.0 * delta
			pace = 8.0
			lift = sin(clampf(timer / 0.34, 0.0, 1.0) * PI) * 1.1
			if timer <= 0.0:
				state = "walk"
				timer = 0.45
		"windup":
			# Aufladen dauert auch im Overclock gleich lang, sonst wäre das Fenster zu knapp.
			timer -= delta * (1.0 if charging() else rate)
			if move.has("track") and timer > move.get("lock", 0.3):
				_turn(to, move.track, delta)
				_place_area()
			for t in telegraphs:
				t.material_override.albedo_color.a = 0.25 if timer > 0.3 else 0.6
			if timer <= 0.0:
				_execute()
		"active":
			_run_active(delta, rate, player)
		"recover":
			timer -= delta * rate
			if dazed:
				_daze()
			elif timer <= 0.0:
				state = "walk"
				timer = rng.randf_range(def.pause[0], def.pause[1])
		"down":
			timer -= delta
			if timer <= 0.0:
				state = "walk"
				timer = 0.8

	position = game.world.confine(position, radius, room)
	_push_out(player, delta)
	Models.animate(self, delta)
	_follow_pose()

## Eigenart Rammbock: schneller, aber nur für eine Weile; danach überhitzt er kurz.
func _update_overclock(delta: float) -> void:
	heat -= delta
	if state == "roam" or heat > 0.0 or (overclock and state in ["windup", "active"]):
		return
	if overclock:
		overclock = false
		heat = def.overclock.rest
		knock_down(def.overclock.overheat, "ÜBERHITZT")
		game.burst(position + Vector3(0, 2.4 * size, 0), Kit.CHROME, 12)
		GameLog.add("overclock", {"gegner": tag(), "an": false})
	elif hp < max_hp * def.overclock.below:
		overclock = true
		heat = def.overclock.time
		game.popup(position, "OVERCLOCK!", Kit.DANGER)
		game.shake(0.5)
		GameLog.add("overclock", {"gegner": tag(), "an": true})

## Abgetrennte Teile machen flinke Giants langsamer.
func _agility() -> float:
	return maxf(0.4, 1.0 - def.get("lame", 0.0) * severed) * (REEL.slow if reeling > 0.0 else 1.0)

func _advance(speed: float, delta: float) -> void:
	position += _forward() * speed * delta
	pace = speed

## Umkreisen: läuft um den Spieler herum und dreht sich erst kurz vor dem Angriff zu ihm.
func _prowl(to: Vector3, delta: float) -> void:
	if timer < 0.35:
		_turn(to, 8.0 * _agility(), delta)
		return
	var away: float = to.length() - def.orbit * size
	var side := to.normalized().rotated(Vector3.UP, PI * 0.5 * orbit_side)
	var way := (side + to.normalized() * clampf(away * 0.5, -0.8, 1.5)).normalized()
	_turn(way, def.turn * _agility(), delta)
	var ahead := position + _forward() * 2.0
	if room.blocked(ahead, radius) or not room.contains(ahead, radius):
		orbit_side = -orbit_side if hop_wait < 4.0 else orbit_side
	_advance(def.speed * _agility(), delta)

## Rückt man ihm auf die Pelle, springt er weg. Mit drei abgetrennten Teilen geht das nicht mehr.
func _wants_hop(to: Vector3) -> bool:
	return def.has("hop") and severed < 3 and hop_wait <= 0.0 and reeling <= 0.0 and to.length() < def.hop.near * size and timer > 0.35

func _start_hop(to: Vector3) -> void:
	state = "hop"
	timer = 0.34
	hop_wait = def.hop.wait / _agility()
	hop_dir = -to.normalized().rotated(Vector3.UP, rng.randf_range(0.5, 1.1) * orbit_side)

func notice() -> void:
	if state != "roam":
		return
	if not game.fighting():
		game.tally.clear()  # neue Jagd, neue Zählung
	state = "walk"
	timer = 1.4
	game.popup(position, "!", Kit.DANGER)
	GameLog.add("gegner", {"art": tag()})

func _roam(delta: float) -> void:
	var way := Kit.flat(roam_goal - position)
	timer -= delta
	if way.length() > 1.0 and timer > 0.0:
		_turn(way, 1.0, delta)
		if _forward().angle_to(way) < 0.6:
			_advance(1.7, delta)
	elif way.length() <= 1.0 and timer > 2.5:
		timer = rng.randf_range(1.0, 2.5)  # kurz stehen bleiben
	elif timer <= 0.0:
		timer = 14.0
		var a := rng.randf() * TAU
		roam_goal = game.world.confine(room.center + Vector3(sin(a), 0, cos(a)) * room.radius * rng.randf_range(0.1, 0.6), radius + 0.5, room)

func _forward() -> Vector3:
	return Vector3(0, 0, 1).rotated(Vector3.UP, rotation.y)

func _turn(to: Vector3, speed: float, delta: float) -> void:
	rotation.y = rotate_toward(rotation.y, Kit.yaw(to), speed * delta)

func _choose_attack(to: Vector3) -> void:
	var d := to.length() / size
	var behind := _forward().angle_to(to) > deg_to_rad(110)
	var options: Array = def.pattern["behind" if behind and d < 6.0 else ("near" if d < 5.5 else "far")].duplicate()
	if overclock:
		options += def.pattern.overclock
	# Stehen Pylonen im Raum, stürmt er öfter: so lockt man ihn hinein.
	if last_attack != "" and room.pylons and def.attacks[last_attack].has("then"):
		options = [def.attacks[last_attack].then]
	options = options.filter(_can_use)
	# Nicht zweimal hintereinander dasselbe, wenn es anders geht.
	var fresh := options.filter(func(a): return a != last_attack)
	if fresh:
		options = fresh
	begin_attack(options[rng.randi() % options.size()])

func _can_use(attack_: String) -> bool:
	var needs = def.attacks[attack_].get("needs", [])
	return (needs if needs is Array else [needs]).all(func(p): return not broken(p))

func begin_attack(name_: String) -> void:
	attack = name_
	last_attack = name_
	move = def.attacks[name_]
	repeats = (move.get("repeat_overclock", 1) if overclock else move.get("repeat", 1)) - 1
	fresh = true
	tried = false
	if move.has("glow"):
		game.count("aufgeladen")
	_wind_up(move.windup)

## Rote Fläche? Nur bei Flächenangriffen, solange ein Angriff neu ist oder auf Wunsch immer.
func _shows_area() -> bool:
	if def.get("show_all", false) or move.get("area", false) or game.save.settings.areas:
		return true
	var key := id + "." + attack
	if fresh:
		game.save.seen[key] = game.save.seen.get(key, 0) + 1
	return game.save.seen.get(key, 0) <= TEACH

func _wind_up(time: float) -> void:
	state = "windup"
	timer = time
	clear_telegraphs()
	if def.has("practice") or (not _shows_area() and move.shape != "rain"):
		return
	var red := Color(Kit.DANGER, 0.25)
	match move.shape:
		"circle":
			_tele(Kit.sector(game.world, 0.0, move.reach * size, 360, red), position)
		"cone":
			_tele(Kit.sector(game.world, 0.0, move.reach * size, move.arc, red), position)
			_place_area()
		"beam" when move.has("sweep"):
			_tele(Kit.sector(game.world, 0.0, LINE, move.sweep, red), position)
			_place_area()
		"dash", "beam":
			var wide := half_width * 2.0 if move.shape == "dash" else 1.6
			for a in move.get("fan", [0.0]):
				_tele(Kit.box(game.world, Vector3(wide, 0.02, _length()), red, Vector3.ZERO, 0.0), position)
			_place_area()
		"rain":
			for i in (move.count_overclock if overclock else move.count):
				var p: Vector3 = game.player.position
				if i > 0:
					p += Vector3(rng.randf_range(-6, 6), 0, rng.randf_range(-6, 6))
				p = game.world.walk(p, 0.5)
				zones.append(p)
				_tele(Kit.sector(game.world, 0.0, move.reach, 360, red), p)

func _tele(node: Node3D, pos: Vector3) -> void:
	node.position = Vector3(pos.x, 0.05 + telegraphs.size() * 0.002, pos.z)
	telegraphs.append(node)

func _length() -> float:
	return move.get("length", LINE)

## Richtungen des Angriffs: eine Linie, ein Fächer oder der schwenkende Strahl.
func _lines() -> Array:
	if move.has("sweep") and state == "active":
		var k := clampf(1.0 - timer / move.time, 0.0, 1.0)
		var side := -1.0 if passes % 2 == 0 else 1.0  # erst von seiner rechten zur linken Seite
		return [_forward().rotated(Vector3.UP, deg_to_rad(move.sweep * (k - 0.5) * -side))]
	return move.get("fan", [0.0]).map(func(a): return _forward().rotated(Vector3.UP, deg_to_rad(a)))

func _place_area() -> void:
	if telegraphs.is_empty():
		return
	if move.shape == "cone" or move.has("sweep"):
		telegraphs[0].rotation.y = rotation.y + (PI if move.get("back", false) else 0.0)
		return
	var dirs := _lines()
	for i in mini(telegraphs.size(), dirs.size()):
		telegraphs[i].position = position + dirs[i] * _length() * 0.5 + Vector3(0, 0.05 + i * 0.002, 0)
		telegraphs[i].rotation.y = Kit.yaw(dirs[i])

func clear_telegraphs() -> void:
	for t in telegraphs:
		t.queue_free()
	telegraphs.clear()
	zones.clear()

func _execute() -> void:
	var player: Player = game.player
	if charging():
		_charge_done()
	var to := Kit.flat(player.position - position)
	match move.shape:
		"circle":
			game.ring(position, move.reach * size, Kit.ENEMY)
			game.dust(position, 0.55 * size, 12)
			game.shake(0.5)
			if to.length() < move.reach * size + Player.RADIUS:
				_hurt(position)
			elif player.just_left():
				_near_miss(Kit.flat(player.dodge_from - position).length() < move.reach * size + Player.RADIUS)
		"cone":
			var back: bool = move.get("back", false)
			var dir := -_forward() if back else _forward()
			game.swing(position, dir, move.reach * size, move.arc, Kit.CHROME if back else Kit.DANGER)
			var old := Kit.flat(player.dodge_from - position)
			if to.length() < move.reach * size and dir.angle_to(to) < deg_to_rad(move.arc * 0.5):
				_hurt(position)
			elif player.just_left():
				_near_miss(old.length() < move.reach * size and dir.angle_to(old) < deg_to_rad(move.arc * 0.5))
			if repeats > 0:
				repeats -= 1
				fresh = false
				_wind_up(move.again)
				return
		"dash":
			clear_telegraphs()
			state = "active"
			charge_left = _length()
			charge_hit = false
			return
		"beam":
			clear_telegraphs()
			state = "active"
			timer = move.get("time", 0.5)
			passes = 0
			repeats = 1 if overclock and move.has("sweep") else 0
			charge_hit = false
			for dir in _lines():
				var b := Kit.box(game.world, Vector3(1.4, 0.5, LINE) if not move.has("fan") else Vector3(0.7, 0.25, LINE), Kit.ENEMY, Vector3.ZERO, 0.0, true)
				telegraphs.append(b)
			_place_beams()
			return
		"rain":
			for p in zones:
				game.burst(p + Vector3(0, 0.5, 0), Kit.ENEMY, 10)
				game.ring(p, move.reach, Kit.ENEMY)
				if Kit.flat(player.position - p).length() < move.reach + Player.RADIUS * 0.5:
					_hurt(p)
			game.shake(0.35)
			_plant_pylons(move.get("pylons", 0))
	clear_telegraphs()
	state = "recover"
	timer = move.recover

## Einzelne Einschläge bleiben als Pylonen stehen, nie unter Spieler oder Giant.
func _plant_pylons(count: int) -> void:
	var spots := zones.slice(1) + zones.slice(0, 1)
	for p in spots:
		if count <= 0:
			return
		if Kit.flat(p - game.player.position).length() > 2.2 and Kit.flat(p - position).length() > radius + 1.8 and game.world.plant_pylon(p, room):
			count -= 1

func _place_beams() -> void:
	var dirs := _lines()
	for i in mini(telegraphs.size(), dirs.size()):
		telegraphs[i].position = position + dirs[i] * (LINE * 0.5 + 2.4 * size) + Vector3(0, 0.9 if move.has("fan") else 1.3, 0)
		telegraphs[i].rotation.y = Kit.yaw(dirs[i])

func _run_active(delta: float, rate: float, player: Player) -> void:
	if move.shape == "beam":
		timer -= delta * (rate if move.has("sweep") else 1.0)
		_place_beams()
		var rel := Kit.flat(player.position - position)
		for dir in _lines():
			var along := rel.dot(dir)
			if not charge_hit and along > 1.0 and along < LINE + 2.0 and (rel - dir * along).length() < 0.7 + Player.RADIUS:
				charge_hit = true
				_hurt(position)
		if timer <= 0.0 and repeats > 0:  # im Overclock schwenkt er auch zurück
			repeats -= 1
			passes += 1
			charge_hit = false
			timer = move.time
		elif timer <= 0.0:
			clear_telegraphs()
			state = "recover"
			timer = move.recover
		return
	# Sturmangriff
	var step: float = move.speed * rate * delta
	position += _forward() * step
	charge_left -= step
	pace = move.speed
	if not charge_hit and _touching(player.position) < Player.RADIUS + 0.1:
		charge_hit = true
		_hurt(position - _forward())
	elif not charge_hit and player.just_left():
		_near_miss(_touching(player.dodge_from) < Player.RADIUS)
	if move.get("flames", false) and floorf(charge_left / 2.4) != floorf((charge_left + step) / 2.4):
		Flame.light(game, position)
	# Lockt man ihn in einen Pylon, betäubt er sich selbst.
	if game.world.smash_pylon(position + _forward() * radius, room):
		game.count("pylon")
		knock_down(4.5, "IN PYLON GERAMMT")
		game.shake(0.8)
	elif charge_left <= 0.0 or not room.contains(position + _forward() * 0.3, radius) or room.blocked(position + _forward() * 0.3, radius):
		if repeats > 0:
			repeats -= 1
			fresh = false
			_wind_up(move.again)
			return
		state = "recover"
		timer = move.recover

func _hurt(from: Vector3) -> void:
	game.player.damage(roundf(move.damage * def.damage), from, move.log, move.get("burns", 0.0), move.get("high", move.get("air", false)))

## Knapp daneben: Wo man gerade weggewichen ist, hätte es getroffen.
func _near_miss(would_hit: bool) -> void:
	if would_hit:
		game.player.slipped()
