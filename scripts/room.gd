class_name Room
extends Node3D
## Ein Raum der Welt: unregelmäßiger Umriss, Boden, Wände, Hindernisse, Landmarke
## und die eigene Hälfte jedes Gangs. Alle Positionen sind Weltkoordinaten.

const HALF_WIDTH := 3.2   # halbe Gangbreite
const SUN := Vector3(0.107, -0.788, -0.606)  # Lichtrichtung für gemalte Schatten

var id := ""
var data := {}
var center := Vector3.ZERO
var radius := 20.0
var ground := Color.WHITE
var glow := Color.WHITE
var links: Array = []        # gemeinsam mit dem Nachbarn: {"a", "b", "pts"}
var solids: Array = []       # {"pos", "r"}
var pylons: Array = []       # Knoten, zerstörbar; stammen aus dem Mörser des Rammbocks
var find_spots := []       # [Ort, Material]
var pack_spots: Array = []
var nest_pos := Vector3.ZERO
var live := false            # Gegner vorhanden
var cleared := false
var respawn_at := 0.0

var _wobble := Vector3.ZERO
var _phase := Vector3.ZERO
var _rng := RandomNumberGenerator.new()
var _solid := Kit.Batch.new(true)
var _ink := Kit.Batch.new()
var _glow := Kit.Batch.new()
var _floor := Kit.Batch.new(true)
var _shade := Kit.Batch.new()
var _shades := 0
var _poly := PackedVector2Array()

static func to_world(v: Vector2) -> Vector3:
	return Vector3(v.x, 0, -v.y).rotated(Vector3.UP, PI / 4.0)

func setup(id_: String, data_: Dictionary, origin := Vector3.ZERO) -> void:
	id = id_
	data = data_
	center = origin + to_world(data.at)
	radius = data.radius
	ground = Color(data.ground)
	glow = Color(data.glow)
	_rng.seed = data.get("seed", hash(id))
	_wobble = Vector3(_rng.randf_range(0.05, 0.1), _rng.randf_range(0.04, 0.08), _rng.randf_range(0.02, 0.045))
	_phase = Vector3(_rng.randf(), _rng.randf(), _rng.randf()) * TAU
	if data.has("nest"):
		nest_pos = center + to_world(data.nest)

# ---------------------------------------------------------------- Form

func rim(dir: Vector3) -> float:
	var a := atan2(dir.x, dir.z)
	return radius * (1.0 + _wobble.x * cos(2.0 * a + _phase.x) + _wobble.y * cos(3.0 * a + _phase.y) + _wobble.z * cos(5.0 * a + _phase.z))

func contains(pos: Vector3, r: float) -> bool:
	var o := Kit.flat(pos - center)
	return o.length() <= rim(o) - r

func clamp_in(pos: Vector3, r: float) -> Vector3:
	var o := Kit.flat(pos - center)
	return center + o.limit_length(rim(o) - r)

## Hindernisse schieben alles aus ihrem Kreis.
func push_out(pos: Vector3, r: float) -> Vector3:
	for s in solids:
		var off: Vector3 = Kit.flat(pos - s.pos)
		if off.length() < s.r + r:
			pos = s.pos + off.normalized() * (s.r + r)
	for n in pylons:
		var off: Vector3 = Kit.flat(pos - n.position)
		if off.length() < 1.0 + r:
			pos = n.position + off.normalized() * (1.0 + r)
	return pos

func blocked(pos: Vector3, r: float) -> bool:
	return solids.any(func(s): return Kit.flat(pos - s.pos).length() < s.r + r)

## Nächster Punkt auf einem Gang: [Punkt, Fortschritt 0..1, Abstand].
static func nearest(pts: PackedVector2Array, p: Vector2) -> Array:
	var best := [pts[0], 0.0, INF]
	for i in pts.size() - 1:
		var q := Geometry2D.get_closest_point_to_segment(p, pts[i], pts[i + 1])
		var d := q.distance_to(p)
		if d < best[2]:
			var step: float = pts[i].distance_to(q) / max(0.001, pts[i].distance_to(pts[i + 1]))
			best = [q, (i + step) / (pts.size() - 1), d]
	return best

## Gang vom eigenen Rand bis zur Mitte zwischen den Räumen.
func half(link: Dictionary) -> PackedVector2Array:
	var pts: PackedVector2Array = link.pts
	if link.b == self:
		pts = pts.duplicate()
		pts.reverse()
	return pts.slice(0, pts.size() / 2 + 1)

func other(link: Dictionary) -> Room:
	return link.b if link.a == self else link.a

## Punkt am Rand, an dem der Gang zu einem Nachbarn beginnt.
func mouth(to: Room) -> Vector3:
	for l in links:
		if other(l) == to:
			var p := half(l)[1]
			return Vector3(p.x, 0, p.y)
	return center

static func connect_rooms(a: Room, b: Room, bend: float) -> void:
	var d := Kit.flat(b.center - a.center).normalized()
	var p0 := a.center + d * (a.rim(d) - 3.0)
	var p3 := b.center - d * (b.rim(-d) - 3.0)
	var length := p0.distance_to(p3)
	var side := d.cross(Vector3.UP) * bend
	var c0 := p0 + d * length * 0.35 + side
	var c1 := p3 - d * length * 0.35 - side * 0.6
	var pts := PackedVector2Array()
	for i in 15:
		var p := p0.bezier_interpolate(c0, c1, p3, i / 14.0)
		pts.append(Vector2(p.x, p.z))
	var link := {"a": a, "b": b, "pts": pts}
	a.links.append(link)
	b.links.append(link)

# ---------------------------------------------------------------- Aufbau

func build() -> void:
	_place_things()
	_build_outline()
	_build_landmark()
	_build_walls()
	_build_corridors()
	_scatter()
	_build_ground()
	_floor.commit(self, Kit.batch_mat("ground"))
	_shade.commit(self, Kit.batch_mat("shadow"))
	_solid.commit(self, Kit.batch_mat("toon"))
	_ink.commit(self, Kit.batch_mat("ink"))
	_glow.commit(self, Kit.batch_mat("glow"))
	_solid = null
	_ink = null
	_glow = null
	_floor = null
	_shade = null

func _place_things() -> void:
	if data.has("mark"):
		solids.append({"pos": center + to_world(data.mark), "r": 3.0 if id != "home" else 3.4, "mark": true})
	if data.biome == "wreck":  # langer Rumpf
		for x in [-3.6, 3.4]:
			solids.append({"pos": center + to_world(data.mark + Vector2(x, 0)), "r": 2.4, "mark": true})
	var taken: Array = solids.duplicate()
	if data.has("practice"):
		taken.append({"pos": center + to_world(data.practice), "r": 3.0})
	if data.has("nest"):
		taken.append({"pos": nest_pos, "r": 3.5})
	if data.get("entry", Vector2.ZERO) != Vector2.ZERO:
		taken.append({"pos": center + to_world(data.entry), "r": 4.0})
	for i in data.solids:
		var r := _rng.randf_range(1.2, 1.9)
		var p = _free_spot(taken, r, 7.0)
		if p != null:
			var s := {"pos": p, "r": r}
			solids.append(s)
			taken.append(s)
	for i in data.packs:
		var p = _free_spot(taken, 2.5, 5.0, 1.0)
		if p != null:
			pack_spots.append(p)
			taken.append({"pos": p, "r": 5.0})

	# Fundstellen mit eigenem Zufall, damit die Räume sonst bleiben, wie sie sind.
	var keep := _rng
	_rng = RandomNumberGenerator.new()
	_rng.seed = hash("fund" + id + str(data.get("seed", 0)))
	for i in int(data.get("finds", 2 if data.biome == "nest" else 4)):
		var p = _free_spot(taken, 1.0, 4.0, 2.0)
		if p != null:
			find_spots.append([p, ("Kristall" if data.biome in ["basin", "grove", "crater", "nest"] else "Legierung") if i % 4 < 3 else ("Legierung" if data.biome in ["basin", "grove", "crater", "nest"] else "Kristall")])
			taken.append({"pos": p, "r": 1.5})
	_rng = keep

## Freier Platz mit Luft zu Rand, Gängen und anderen Dingen. gap lässt den Giant durch.
func _free_spot(taken: Array, r: float, from_center: float, gap := 5.0):
	for attempt in 60:
		var dir := Vector3(0, 0, 1).rotated(Vector3.UP, _rng.randf() * TAU)
		var limit := rim(dir) - r - 3.5
		if limit <= from_center:
			continue
		var p := center + dir * _rng.randf_range(from_center, limit)
		var ok := true
		for t in taken:
			if p.distance_to(t.pos) < r + t.r + gap:
				ok = false
		for l in links:
			var m := mouth(other(l))
			if p.distance_to(m) < r + 7.0:
				ok = false
		if ok:
			return p
	return null

func _build_outline() -> void:
	var ring := PackedVector2Array()
	for i in 72:
		var d := Vector3(0, 0, 1).rotated(Vector3.UP, TAU * i / 72.0)
		var p := center + d * (rim(d) + 0.6)
		ring.append(Vector2(p.x, p.z))
	_poly = ring
	for l in links:
		var pts := half(l)
		# Etwas über die Mitte hinaus, damit keine Fuge bleibt.
		pts.append(pts[-1] + (pts[-1] - pts[-2]).normalized() * 0.2)
		for strip in Geometry2D.offset_polyline(pts, HALF_WIDTH + 0.5, Geometry2D.JOIN_ROUND, Geometry2D.END_BUTT):
			var merged := Geometry2D.merge_polygons(_poly, strip)
			var biggest := merged[0]
			for m in merged:
				if m.size() > biggest.size():
					biggest = m
			_poly = biggest

func _on_path(p: Vector3, margin: float) -> bool:
	return links.any(func(l): return nearest(l.pts, Vector2(p.x, p.z))[2] < margin)

# ---------------------------------------------------------------- Boden

func _build_ground() -> void:
	# Tinte am Rand: gleiche Form, etwas größer, etwas tiefer.
	for grown in Geometry2D.offset_polygon(_poly, 0.16):
		var idx := Geometry2D.triangulate_polygon(grown)
		for i in range(0, idx.size(), 3):
			_flat_tri(grown[idx[i]], grown[idx[i + 1]], grown[idx[i + 2]], -0.05, Kit.INK)
	var noise := FastNoiseLite.new()
	noise.seed = _rng.seed % 100000
	noise.frequency = 0.045
	var points := PackedVector2Array()
	for i in _poly.size():
		var a := _poly[i]
		var b := _poly[(i + 1) % _poly.size()]
		var n: int = max(1, int(a.distance_to(b) / 2.2))
		for k in n:
			points.append(a.lerp(b, float(k) / n))
	var box := Rect2(_poly[0], Vector2.ZERO)
	for p in _poly:
		box = box.expand(p)
	var inner := Geometry2D.offset_polygon(_poly, -0.9)
	var step := 2.1
	var row := 0
	var y := box.position.y
	while y < box.end.y:
		var x := box.position.x + (step * 0.5 if row % 2 == 1 else 0.0)
		while x < box.end.x:
			var p := Vector2(x, y) + Vector2(_rng.randf_range(-0.6, 0.6), _rng.randf_range(-0.6, 0.6))
			for q in inner:
				if Geometry2D.is_point_in_polygon(p, q):
					points.append(p)
					break
			x += step
		y += step * 0.87
		row += 1
	# Je Punkt zwei Farben und wie viel von der zweiten; die Grenze dazwischen malt der Shader.
	var first := []
	var second := []
	var weight := []
	var patch := Color(data.patch)
	for p in points:
		var one := ground
		var two := patch
		var w := Vector2(clampf(noise.get_noise_2d(p.x, p.y) * 1.6 + 0.4, 0.0, 1.0), 0.0)
		for l in links:
			# Ausgetretener Pfad von der Mitte zum Gang, im Gang Übergang zum Nachbarn.
			var pts := half(l)
			var near := nearest(pts, p)
			if near[2] < HALF_WIDTH + 2.5:
				var k: float = smoothstep(0.1, 1.0, near[1])
				one = one.lerp(ground.lerp(other(l).ground, 0.5), k)
				two = two.lerp(patch.lerp(Color(other(l).data.patch), 0.5), k)
				w.x = lerpf(w.x, 0.4, k)
			var trail := Geometry2D.get_closest_point_to_segment(p, Vector2(center.x, center.z), pts[0]).distance_to(p)
			w.y = maxf(w.y, maxf(1.0 - trail / 3.6, 1.0 - near[2] / 4.2))
		first.append(one)
		second.append(Vector3(two.r, two.g, two.b))
		weight.append(w)
	var tris := Geometry2D.triangulate_delaunay(points)
	for i in range(0, tris.size(), 3):
		if not Geometry2D.is_point_in_polygon((points[tris[i]] + points[tris[i + 1]] + points[tris[i + 2]]) / 3.0, _poly):
			continue
		for k in 3:
			var q: int = tris[i + k]
			_floor.verts.append(Vector3(points[q].x, 0, points[q].y))
			_floor.normals.append(Vector3.UP)
			_floor.colors.append(first[q])
			_floor.edges.append(second[q])
			_floor.weights.append(weight[q])
	# Abbruchkante nach unten.
	var edge := ground.darkened(0.45)
	for i in _poly.size():
		var a := _poly[i]
		var b := _poly[(i + 1) % _poly.size()]
		var out := (b - a).orthogonal().normalized()
		var normal := Vector3(out.x, 0, out.y)
		var top_a := Vector3(a.x, 0, a.y)
		var top_b := Vector3(b.x, 0, b.y)
		var down := Vector3(0, -2.6, 0)
		_plain(top_a, top_b, top_b + down, normal, edge)
		_plain(top_a, top_b + down, top_a + down, normal, edge)

func _flat_tri(a: Vector2, b: Vector2, c: Vector2, y: float, color: Color) -> void:
	_plain(Vector3(a.x, y, a.y), Vector3(b.x, y, b.y), Vector3(c.x, y, c.y), Vector3.UP, color)

## Einfarbige Auflage in der Bodenschicht.
func _plain(a: Vector3, b: Vector3, c: Vector3, normal: Vector3, color: Color) -> void:
	_floor.tri(a, b, c, normal, color)
	for i in 3:
		_floor.weights.append(Vector2(-1, 0))

## Flache Fläche auf dem Boden (Pfützen, Platten, Schatten), am Raumrand abgeschnitten.
func _decal(shape: PackedVector2Array, color: Color, y: float) -> void:
	for piece in Geometry2D.intersect_polygons(shape, _poly):
		var idx := Geometry2D.triangulate_polygon(piece)
		for i in range(0, idx.size(), 3):
			_flat_tri(piece[idx[i]], piece[idx[i + 1]], piece[idx[i + 2]], y, color)

func _blob(pos: Vector3, r: float, color: Color, y: float) -> void:
	var shape := PackedVector2Array()
	var wave := [_rng.randf() * TAU, _rng.randf() * TAU, _rng.randf() * TAU]
	for i in 36:
		var a := TAU * i / 36.0
		var bump: float = 1.0 + 0.10 * sin(a * 2.0 + wave[0]) + 0.06 * sin(a * 3.0 + wave[1]) + 0.03 * sin(a * 7.0 + wave[2])
		shape.append(Vector2(pos.x, pos.z) + Vector2(sin(a), cos(a)) * r * bump)
	_decal(shape, color, y)

# ---------------------------------------------------------------- Bauteile (Form + Umriss + Schatten)

func _shadow(points: Array) -> void:
	var flat := PackedVector2Array()
	for p in points:
		var q: Vector3 = p + SUN * (max(0.0, p.y) / -SUN.y)
		flat.append(Vector2(q.x, q.z))
	var hull := Geometry2D.convex_hull(flat)
	hull.remove_at(hull.size() - 1)
	if hull.size() < 3:
		return
	_shades += 1
	for piece in Geometry2D.intersect_polygons(hull, _poly):
		var idx := Geometry2D.triangulate_polygon(piece)
		for i in idx:
			_shade.verts.append(Vector3(piece[i].x, 0.035 - _shades * 0.00004, piece[i].y))
			_shade.normals.append(Vector3.UP)
			_shade.colors.append(Color.WHITE)

func _box(size: Vector3, color: Color, pos: Vector3, rot := Vector3.ZERO, shadow := true) -> void:
	_solid.box(size, color, pos, rot)
	_ink.box(size + Vector3.ONE * 0.13, Kit.INK, pos, rot)
	if shadow:
		var basis_ := Basis.from_euler(rot)
		var corners := []
		for x in [-0.5, 0.5]:
			for y in [-0.5, 0.5]:
				for z in [-0.5, 0.5]:
					corners.append(pos + basis_ * (size * Vector3(x, y, z)))
		_shadow(corners)

func _cyl(bottom: float, top: float, height: float, color: Color, pos: Vector3, sides := 8, rot := Vector3.ZERO, shadow := true) -> void:
	_solid.cyl(bottom, top, height, color, pos, sides, rot)
	_ink.cyl(bottom + 0.065, top + 0.065, height + 0.13, Kit.INK, pos, sides, rot)
	if shadow:
		var basis_ := Basis.from_euler(rot)
		var ring := []
		for i in 12:
			var d := Vector3(sin(TAU * i / 12.0), 0, cos(TAU * i / 12.0))
			ring.append(pos + basis_ * (d * bottom + Vector3(0, -height * 0.5, 0)))
			ring.append(pos + basis_ * (d * top + Vector3(0, height * 0.5, 0)))
		_shadow(ring)

## Fels: wie ein Kegelstumpf, aber unregelmäßig.
func _rock(bottom: float, top: float, height: float, color: Color, pos: Vector3, rot := Vector3.ZERO, shadow := true) -> void:
	var kind := _rng.randi() % 5
	_solid.rock(bottom, top, height, color, pos, rot, kind)
	_ink.rock(bottom + 0.07, top + 0.07, height + 0.13, Kit.INK, pos, rot, kind)
	if shadow:
		var basis_ := Basis.from_euler(rot)
		var ring := []
		for i in 10:
			var d := Vector3(sin(TAU * i / 10.0), 0, cos(TAU * i / 10.0))
			ring.append(pos + basis_ * (d * bottom + Vector3(0, -height * 0.5, 0)))
			ring.append(pos + basis_ * (d * top * 0.8 + Vector3(0, height * 0.46, 0)))
		_shadow(ring)

func _leaf_ball(r: Vector3, color: Color, pos: Vector3) -> void:
	var kind := _rng.randi() % 4
	_solid.ball(r, color, pos, kind)
	_ink.ball(r + Vector3.ONE * 0.07, Kit.INK, pos, kind)
	var ring := []
	for i in 12:
		var d := Vector3(sin(TAU * i / 12.0) * r.x, 0, cos(TAU * i / 12.0) * r.z)
		ring.append(pos + d)
		ring.append(pos + d * 0.7 + Vector3(0, r.y * 0.7, 0))
	_shadow(ring)

## Frachtcontainer: Wellblech, Eckpfosten, Türriegel, ab und zu ein Streifen.
func _container(size: Vector3, color: Color, pos: Vector3, rot: Vector3) -> void:
	_box(size, color, pos, rot)
	var b := Basis.from_euler(rot)
	var dark := color.darkened(0.28)
	var h := size * 0.5
	for x in [-1.0, 1.0]:
		for z in [-1.0, 1.0]:
			_solid.slab(Vector3(0.16, size.y + 0.08, 0.16), dark, pos + b * Vector3(x * (h.x - 0.04), 0, z * (h.z - 0.04)), rot)
	for z in [-1.0, 1.0]:
		for y in [-1.0, 1.0]:
			_solid.slab(Vector3(size.x, 0.14, 0.14), dark, pos + b * Vector3(0, y * (h.y - 0.05), z * (h.z - 0.03)), rot)
		var ribs := int(size.x / 0.42)
		for i in range(1, ribs):
			_solid.slab(Vector3(0.16, size.y - 0.3, 0.08), color.lightened(0.06), pos + b * Vector3(-h.x + size.x * i / ribs, 0, z * (h.z + 0.01)), rot)
	for x in [-1.0, 1.0]:
		_solid.slab(Vector3(0.06, size.y - 0.3, 0.07), dark, pos + b * Vector3(x * (h.x + 0.02), 0, 0), rot)
		for z in [-0.45, 0.45]:
			_solid.slab(Vector3(0.06, size.y - 0.35, 0.06), Kit.CHROME, pos + b * Vector3(x * (h.x + 0.06), 0, z * size.z * 0.5), rot)
	for i in 3:
		_solid.slab(Vector3(0.1, 0.05, size.z - 0.35), color.lightened(0.05), pos + b * Vector3(-h.x + size.x * (i + 1) / 4.0, h.y + 0.01, 0), rot)

## Reifen mit Felge, liegend oder gekippt.
func _tire(r: float, pos: Vector3, rot := Vector3.ZERO) -> void:
	_cyl(r, r, 0.42, Color("39404f"), pos, 9, rot)
	var up := Basis.from_euler(rot) * Vector3.UP
	_solid.cyl(r * 0.62, r * 0.56, 0.06, Color("2a3040"), pos + up * 0.22, 9, rot)
	_solid.cyl(r * 0.3, r * 0.3, 0.1, Kit.STEEL, pos + up * 0.24, 9, rot)

## Grasbüschel: gebogene Halme, die im Wind wiegen (Alpha = wie fest ein Punkt steht).
func _tuft(p: Vector3, color: Color, size := 1.0) -> void:
	for k in 6:
		var a := TAU * k / 6.0 + _rng.randf()
		var d := Vector3(sin(a), 0, cos(a))
		var side := Vector3(d.z, 0, -d.x) * 0.045 * size
		var h := _rng.randf_range(0.3, 0.62) * size
		var foot := p + d * 0.08 * size
		var bend := foot + d * 0.10 * size + Vector3(0, h * 0.6, 0)
		var tip := foot + d * 0.26 * size + Vector3(0, h, 0)
		var low := color.darkened(0.22)
		var high := color.lightened(_rng.randf_range(0.05, 0.25))
		for t in [[foot - side, foot + side, bend + side * 0.7, 1.0, 1.0, 0.7], [foot - side, bend + side * 0.7, bend - side * 0.7, 1.0, 0.7, 0.7], [bend - side * 0.7, bend + side * 0.7, tip, 0.7, 0.7, 0.2]]:
			for turn in [[0, 1, 2], [0, 2, 1]]:
				for i in turn:
					var free: float = t[3 + i]
					_solid.verts.append(t[i])
					_solid.normals.append(Vector3(0, 0.9, 0.44))
					_solid.colors.append(Color(low.lerp(high, 1.0 - free), free))
					_solid.edges.append(Kit.Batch.FAR)

func _light(size: Vector3, pos: Vector3, color := glow, rot := Vector3.ZERO) -> void:
	_glow.box(size, color, pos, rot)

func _pick(list: Array):
	return list[_rng.randi() % list.size()]

# ---------------------------------------------------------------- Wände

func _build_walls() -> void:
	var a := 0.0
	while a < TAU:
		var d := Vector3(0, 0, 1).rotated(Vector3.UP, a)
		var r := rim(d)
		var p := center + d * (r + 1.3)
		a += 2.5 / r
		if _on_path(p, HALF_WIDTH + 1.7):
			continue
		# Unten im Bild niedrig (freie Sicht), oben hoch.
		var up := clampf(d.dot(to_world(Vector2(0, 1))) * 0.5 + 0.5, 0.0, 1.0)
		_wall(p, atan2(d.x, d.z), up)

func _wall(p: Vector3, yaw: float, up: float) -> void:
	var h := lerpf(0.7, 2.6, up) * _rng.randf_range(0.7, 1.25)
	var tilt := _rng.randf_range(-0.12, 0.12)
	match data.biome:
		"home":
			_box(Vector3(2.3, 0.75, 0.16), Color("f3ecdf"), p + Vector3(0, 0.45, 0), Vector3(0, yaw, 0))
			_box(Vector3(0.22, 1.1, 0.26), Kit.PLAYER, p + Vector3(0, 0.55, 0) + Vector3(1.2, 0, 0).rotated(Vector3.UP, yaw), Vector3(0, yaw, 0))
			if up > 0.45 and _rng.randf() < 0.55:
				_tree(p + Vector3(sin(yaw), 0, cos(yaw)) * 2.0, _rng.randf_range(2.2, 3.4), Color("7fa45c"))
		"scrap":
			if _rng.randf() < 0.55:
				var c: Color = _pick([Kit.STEEL, Color("b5652f"), Kit.F10, Kit.FRAME, Color("7c8f94")])
				_container(Vector3(2.7, 1.1 + h * 0.35, 1.7), c, p + Vector3(0, 0.45 + h * 0.17, 0), Vector3(0, yaw + tilt * 2.0, 0))
				if up > 0.5 and _rng.randf() < 0.6:
					_container(Vector3(2.5, 1.3, 1.6), _pick([Kit.STEEL, Color("b5652f"), Color("d6c9a8")]), p + Vector3(0, 1.8 + h * 0.34, 0), Vector3(0, yaw + tilt * 5.0, 0))
			elif _rng.randf() < 0.5:
				for k in 3:
					_tire(0.8, p + Vector3(tilt * (k + 1), 0.2 + k * 0.42, 0))
			else:
				_box(Vector3(1.6, h, 0.35), Color("a87a52"), p + Vector3(0, h * 0.4, 0), Vector3(tilt * 3.0, yaw, tilt * 3.0))
		"grove":
			if up > 0.3:
				_tree(p, h * 1.7 + 0.8, _pick([Color("5f8f5a"), Color("4f7d58"), Color("79a055")]))
			else:
				_leaf_ball(Vector3(1.15, 0.7, 1.15), _pick([Color("79a055"), Color("5f8f5a")]), p + Vector3(0, 0.35, 0))
		"basin":
			_cyl(0.55, 0.55, 2.7, _pick([Kit.CHROME, Color("7fa8ad")]), p + Vector3(0, 0.6, 0), 8, Vector3(0, yaw, PI / 2))
			_cyl(0.72, 0.72, 0.3, Kit.FRAME, p + Vector3(0, 0.6, 0), 8, Vector3(0, yaw, PI / 2), false)
			if up > 0.5 and _rng.randf() < 0.45:
				_cyl(1.1, 1.1, h * 1.3, Kit.CHROME, p + Vector3(sin(yaw), 0, cos(yaw)) * 1.6 + Vector3(0, h * 0.65, 0), 9)
		"crater":
			_rock(_rng.randf_range(1.2, 1.8), _rng.randf_range(0.4, 0.9), h * 1.2 + 0.4, _pick([Color("8f6a58"), Color("7a5548"), Color("a27a66")]), p + Vector3(0, h * 0.5, 0), Vector3(tilt * 2.0, yaw, tilt * 2.0))
			if _rng.randf() < 0.18:
				_light(Vector3(0.12, 0.5, 0.12), p - Vector3(sin(yaw), 0, cos(yaw)) * 1.2 + Vector3(0, 0.35, 0), glow, Vector3(tilt, yaw, 0.3))
		"pipes":
			if up > 0.4 and _rng.randf() < 0.6:
				_cyl(0.75, 0.75, h * 1.9, _pick([Kit.STEEL, Color("a87a52"), Kit.FRAME]), p + Vector3(0, h * 0.95, 0), 8)
				_cyl(0.92, 0.92, 0.3, Kit.F10, p + Vector3(0, h * 1.4, 0), 8, Vector3.ZERO, false)
			else:
				_cyl(0.6, 0.6, 2.7, _pick([Color("a87a52"), Kit.STEEL]), p + Vector3(0, 0.65, 0), 8, Vector3(0, yaw, PI / 2))
		"wreck":
			_box(Vector3(2.5, 0.8 + h * 0.7, 0.3), _pick([Kit.CHROME, Color("c9d2de"), Kit.STEEL]), p + Vector3(0, 0.3 + h * 0.3, 0), Vector3(-0.25 + tilt, yaw, tilt * 2.0))
			if _rng.randf() < 0.3:
				_box(Vector3(2.52, 0.2, 0.34), Kit.PLAYER, p + Vector3(0, 0.3 + h * 0.4, 0), Vector3(-0.25 + tilt, yaw, tilt * 2.0), false)
		"nest":
			if _rng.randf() < 0.4:
				_crystal(p, h * 1.1 + 0.5, yaw)
			else:
				_rock(1.6, 0.8, h * 1.3 + 0.5, _pick([Color("4e445c"), Color("5d5270")]), p + Vector3(0, h * 0.55, 0), Vector3(tilt * 2.0, yaw, tilt))

## Nadelbaum aus gezackten Kränzen; zuhause runde Laubbäume.
func _tree(p: Vector3, h: float, leaf: Color) -> void:
	if data.biome == "home":
		_cyl(0.2, 0.14, h * 0.6, Color("7a5f48"), p + Vector3(0, h * 0.3, 0), 7)
		_leaf_ball(Vector3(1.05, 0.85, 1.05) * h * 0.34, leaf, p + Vector3(0, h * 0.72, 0))
		_leaf_ball(Vector3(0.75, 0.62, 0.75) * h * 0.34, leaf.lightened(0.07), p + Vector3(h * 0.17, h * 0.98, h * 0.06))
		_leaf_ball(Vector3(0.62, 0.5, 0.62) * h * 0.34, leaf.lightened(0.03), p + Vector3(-h * 0.2, h * 0.88, h * 0.12))
		return
	_cyl(0.24, 0.15, h * 0.5, Color("7a5f48"), p + Vector3(0, h * 0.25, 0), 7)
	var yaw := _rng.randf() * TAU
	for k in 4:
		var r := (1.28 - k * 0.27) * (0.8 + h * 0.07)
		var tall := h * (0.36 - k * 0.02)
		var at := p + Vector3(0, h * (0.42 + k * 0.19), 0)
		_solid.fir(r, tall, leaf.lightened(0.045 * k), at, yaw + k * 0.9)
		_ink.fir(r + 0.08, tall + 0.14, Kit.INK, at, yaw + k * 0.9)
	var cone := [p + Vector3(0, h * 1.15, 0)]
	for i in 12:
		cone.append(p + Vector3(sin(TAU * i / 12.0), 0, cos(TAU * i / 12.0)) * (0.95 + h * 0.06) + Vector3(0, h * 0.3, 0))
	_shadow(cone)

func _crystal(p: Vector3, h: float, yaw: float) -> void:
	for k in 3:
		var lean := Vector3(0.35 * (k - 1), yaw + k * 1.3, 0.3 * (k - 1))
		_cyl(0.34, 0.02, h * (1.0 - 0.25 * k), glow.darkened(0.12 * k), p + Vector3(0.4 * (k - 1), h * 0.4, 0), 5, lean, k == 0)

# ---------------------------------------------------------------- Gänge

func _build_corridors() -> void:
	for l in links:
		var pts := half(l)
		var to: Room = other(l)
		var walked := 1.2
		var count := 0
		for i in pts.size() - 1:
			var length := pts[i].distance_to(pts[i + 1])
			while walked < length:
				var q := pts[i].lerp(pts[i + 1], walked / length)
				var dir := (pts[i + 1] - pts[i]).normalized()
				walked += 2.3
				count += 1
				for s in [-1.0, 1.0]:
					var side: Vector3 = Vector3(-dir.y, 0, dir.x) * s
					var p: Vector3 = Vector3(q.x, 0, q.y) + side * (HALF_WIDTH + 0.75)
					if contains(p, -1.8):
						continue
					var yaw := atan2(dir.x, dir.y)
					if count % 3 == 0:
						# Laternen in der Farbe des Ziels: man lernt, wohin ein Gang führt.
						_box(Vector3(0.3, 1.7, 0.3), Kit.FRAME, p + Vector3(0, 0.85, 0), Vector3(0, yaw, 0))
						_light(Vector3(0.42, 0.42, 0.42), p + Vector3(0, 1.9, 0), to.glow, Vector3(0, yaw, 0))
					else:
						_wall_low(p, yaw)
			walked -= length
		if l.a == self:
			_arch(l)

func _wall_low(p: Vector3, yaw: float) -> void:
	var h := _rng.randf_range(0.5, 0.95)
	match data.biome:
		"home":
			_box(Vector3(0.16, 0.7, 2.0), Color("f3ecdf"), p + Vector3(0, 0.4, 0), Vector3(0, yaw, 0))
		"grove":
			_leaf_ball(Vector3(0.95, 0.55 + h * 0.2, 0.95), _pick([Color("79a055"), Color("5f8f5a")]), p + Vector3(0, h * 0.35, 0))
		"basin", "pipes":
			_cyl(0.42, 0.42, 2.3, _pick([Kit.STEEL, Color("7fa8ad") if data.biome == "basin" else Color("a87a52")]), p + Vector3(0, 0.45, 0), 8, Vector3(PI / 2, yaw, 0))
		"crater", "nest":
			var c := Color("7a5548") if data.biome == "crater" else Color("4e445c")
			_rock(1.05, 0.6, h * 1.5, c.lightened(_rng.randf() * 0.12), p + Vector3(0, h * 0.55, 0), Vector3(0, _rng.randf() * TAU, 0))
		_:
			_box(Vector3(1.0, h, 1.9), _pick([Kit.STEEL, Kit.FRAME, Color("a87a52")]), p + Vector3(0, h * 0.45, 0), Vector3(0, yaw + _rng.randf_range(-0.2, 0.2), 0))

## Torbogen genau zwischen zwei Räumen.
func _arch(l: Dictionary) -> void:
	var n: int = l.pts.size() / 2
	var p := Vector3(l.pts[n].x, 0, l.pts[n].y)
	var dir: Vector2 = (l.pts[n + 1] - l.pts[n - 1]).normalized()
	var yaw := atan2(dir.x, dir.y)
	var side := Vector3(-dir.y, 0, dir.x)
	for s in [-1.0, 1.0]:
		_box(Vector3(0.8, 4.4, 1.0), Kit.FRAME, p + side * s * (HALF_WIDTH + 0.6) + Vector3(0, 2.2, 0), Vector3(0, yaw, 0))
		_light(Vector3(0.12, 3.0, 1.04), p + side * s * (HALF_WIDTH + 0.22) + Vector3(0, 2.0, 0), Kit.SHIELD, Vector3(0, yaw, 0))
	_box(Vector3(HALF_WIDTH * 2.0 + 2.2, 0.6, 1.2), Kit.STEEL, p + Vector3(0, 4.6, 0), Vector3(0, yaw, 0))
	_glow.box(Vector3(HALF_WIDTH * 2.0, 0.02, 0.18), Kit.SHIELD, p + Vector3(0, 0.02, 0), Vector3(0, yaw, 0))

# ---------------------------------------------------------------- Hindernisse und Kleinkram

func _scatter() -> void:
	for s in solids:
		if not s.has("mark"):
			_obstacle(s.pos, s.r)
	match data.biome:
		"basin":
			for k in 4:
				var p := clamp_in(center + Vector3(_rng.randf_range(-1, 1), 0, _rng.randf_range(-1, 1)) * radius * 0.7, 4.0)
				var r := _rng.randf_range(2.2, 4.0)
				_blob(p, r + 0.35, Color("5f8f98"), 0.006)
				_blob(p, r, Color("7cc4cc"), 0.009)
		"crater":
			for k in 3:
				_blob(center, radius * (0.42 - k * 0.11), ground.darkened(0.1 + k * 0.09), 0.004 + k * 0.002)
	for i in int(radius * radius * 0.14):
		var d := Vector3(0, 0, 1).rotated(Vector3.UP, _rng.randf() * TAU)
		var p := center + d * sqrt(_rng.randf()) * (rim(d) - 0.8)
		if blocked(p, 0.4) or (nest_pos != Vector3.ZERO and p.distance_to(nest_pos) < 3.4):
			continue
		_detail(p)

func _obstacle(p: Vector3, r: float) -> void:
	var yaw := _rng.randf() * TAU
	match data.biome:
		"home":
			_box(Vector3(1.5, 1.0, 1.2) * (r / 1.4), Kit.F10, p + Vector3(0, 0.5 * r / 1.4, 0), Vector3(0, yaw, 0))
			_box(Vector3(0.9, 0.7, 0.9), Kit.STEEL, p + Vector3(0.2, r * 0.71 + 0.35, 0), Vector3(0, yaw + 0.5, 0))
			_solid.box(Vector3(1.56, 0.16, 1.26) * (r / 1.4), Kit.FRAME, p + Vector3(0, 0.3, 0), Vector3(0, yaw, 0))
			_solid.box(Vector3(0.3, 0.12, 0.94), Kit.PLAYER, p + Vector3(0.2, r * 0.71 + 0.4, 0), Vector3(0, yaw + 0.5, 0))
		"scrap":
			# Ausgeschlachteter Container mit Schrott obendrauf.
			_container(Vector3(r * 1.7, 1.5, r * 1.1), _pick([Color("b5652f"), Color("7c8f94")]), p + Vector3(0, 0.75, 0), Vector3(0, yaw, 0))
			_tire(r * 0.36, p + Vector3(r * 0.45, 1.72, 0).rotated(Vector3.UP, yaw), Vector3(0.12, yaw, 0.05))
			_box(Vector3(r * 0.7, 0.55, r * 0.6), Kit.FRAME, p + Vector3(-r * 0.35, 1.78, 0).rotated(Vector3.UP, yaw), Vector3(0.1, yaw + 0.5, 0.08))
			_cyl(0.1, 0.1, r * 1.5, Color("b56a3c"), p + Vector3(-r * 0.1, 2.1, 0.1).rotated(Vector3.UP, yaw), 7, Vector3(0.2, yaw + 0.9, PI / 2 - 0.15))
		"grove":
			_rock(r * 1.05, r * 0.75, 1.3, Color("8a9180"), p + Vector3(0, 0.55, 0), Vector3(0, yaw, 0))
			_tree(p + Vector3(0, 0.9, 0), 3.6, Color("5f8f5a"))
		"basin":
			_cyl(r, r, 2.2, Kit.CHROME, p + Vector3(0, 1.1, 0), 10)
			_cyl(r + 0.05, r + 0.05, 0.35, Color("29b6d8"), p + Vector3(0, 1.5, 0), 10, Vector3.ZERO, false)
			_cyl(r * 0.96, r * 0.5, 0.35, Kit.CHROME, p + Vector3(0, 2.36, 0), 10, Vector3.ZERO, false)
			_cyl(r * 0.34, r * 0.3, 0.4, Kit.FRAME, p + Vector3(0, 2.65, 0), 8, Vector3.ZERO, false)
			_solid.cyl(r + 0.08, r + 0.08, 0.12, Kit.STEEL, p + Vector3(0, 0.3, 0), 10)
			for k in 4:
				_solid.box(Vector3(0.12, 2.1, 0.12), Kit.STEEL, p + Vector3(r + 0.02, 1.05, 0).rotated(Vector3.UP, yaw + k * PI / 2), Vector3(0, yaw + k * PI / 2, 0))
		"crater":
			_rock(r, r * 0.5, 2.6 * r / 1.4, Color("8f6a58"), p + Vector3(0, 1.1, 0), Vector3(0.12, yaw, 0.08))
			_rock(r * 0.65, r * 0.35, 1.5, Color("a27a66"), p + Vector3(r * 0.6, 0.6, 0.3), Vector3(-0.2, yaw, -0.15))
		"pipes":
			_cyl(r * 0.75, r * 0.75, 2.4, Color("a87a52"), p + Vector3(0, 1.2, 0), 9)
			_cyl(r * 0.95, r * 0.95, 0.3, Kit.FRAME, p + Vector3(0, 0.5, 0), 9, Vector3.ZERO, false)
			_cyl(r * 0.84, r * 0.84, 0.22, Color("8f6643"), p + Vector3(0, 2.3, 0), 9, Vector3.ZERO, false)
			# Handrad und Anzeige
			_cyl(0.09, 0.09, 0.5, Kit.STEEL, p + Vector3(0, 2.6, 0), 7, Vector3.ZERO, false)
			_cyl(0.52, 0.52, 0.1, Kit.DANGER, p + Vector3(0, 2.86, 0), 8, Vector3.ZERO, false)
			_solid.cyl(0.36, 0.36, 0.04, Color("8a2f2f"), p + Vector3(0, 2.92, 0), 8)
			_solid.cyl(0.24, 0.24, 0.1, Kit.CHROME, p + Vector3(0, 1.5, r * 0.75).rotated(Vector3.UP, PI / 4), 8, Vector3(PI / 2, PI / 4, 0))
			for k in 8:
				_solid.cyl(0.07, 0.07, 0.1, Kit.STEEL, p + Vector3(r * 0.86, 0.68, 0).rotated(Vector3.UP, k * PI / 4), 6)
		"wreck":
			_cyl(r * 0.8, r * 0.55, r * 1.9, Kit.STEEL, p + Vector3(0, r * 0.7, 0), 9, Vector3(PI / 2, yaw, 0))
			_glow.cyl(r * 0.42, r * 0.42, r * 1.96, Kit.SHIELD, p + Vector3(0, r * 0.7, 0), 9, Vector3(PI / 2, yaw, 0))
			for k in 3:
				_solid.cyl(r * (0.84 - k * 0.07), r * (0.84 - k * 0.07), 0.16, Kit.FRAME, p + Vector3(0, r * 0.7, 0) + Vector3(0, 0, -r * 0.62 + k * r * 0.6).rotated(Vector3.UP, yaw), 9, Vector3(PI / 2, yaw, 0))
		"nest":
			_rock(r * 1.05, r * 0.8, 0.9, Color("4e445c"), p + Vector3(0, 0.35, 0), Vector3(0, yaw, 0))
			_crystal(p + Vector3(0, 0.6, 0), 2.6, yaw)

## Winziges ohne Kollision, damit der Boden lebt.
func _detail(p: Vector3) -> void:
	var yaw := _rng.randf() * TAU
	var roll := _rng.randf()
	match data.biome:
		"grove", "home":
			if roll < 0.8:
				# Gras wächst in Gruppen.
				for k in _rng.randi_range(1, 4):
					var q := p + Vector3(_rng.randf_range(-0.9, 0.9), 0, _rng.randf_range(-0.9, 0.9)) * (1.0 if k else 0.0)
					if contains(q, 0.3):
						_tuft(q, Color("6f9a4a").lightened(_rng.randf() * 0.12), _rng.randf_range(0.8, 1.25))
				if roll < 0.1:
					for k in 3:
						var q := p + Vector3(0.3, 0, 0).rotated(Vector3.UP, yaw + k * 2.1)
						_solid.cyl(0.015, 0.015, 0.3, Color("5f8f5a"), q + Vector3(0, 0.15, 0), 3)
						_solid.ball(Vector3(0.09, 0.06, 0.09), _pick([Color("f2e6c0"), Color("e8b923"), Color("d98aa8")]), q + Vector3(0, 0.32, 0))
			else:
				_pebbles(p, Color("b9b5a2"), yaw)
		"scrap", "pipes", "wreck":
			if roll < 0.3:
				# Halb versunkene Bodenplatte mit Nieten.
				var s := _rng.randf_range(0.7, 1.5)
				var tone := ground.lerp(Kit.STEEL, 0.55)
				var rot := Vector3(_rng.randf_range(-0.02, 0.02), yaw, _rng.randf_range(-0.02, 0.02))
				_solid.box(Vector3(s * 2.0, 0.07, s * 1.2), tone, p + Vector3(0, 0.005, 0), rot)
				for c in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
					_solid.cyl(0.06, 0.05, 0.04, tone.darkened(0.25), p + Vector3(c.x * (s - 0.16), 0.05, c.y * (s * 0.6 - 0.16)).rotated(Vector3.UP, yaw), 6)
			elif roll < 0.55:
				_pebbles(p, ground.darkened(0.25), yaw)
			elif roll < 0.68:
				_tuft(p, Color("a79a55"), _rng.randf_range(0.7, 1.1))
			else:
				var c: Color = _pick([Kit.STEEL, Kit.FRAME, Color("a87a52")])
				match _rng.randi() % 3:
					0: _solid.box(Vector3(_rng.randf_range(0.2, 0.5), 0.12, _rng.randf_range(0.12, 0.3)), c, p + Vector3(0, 0.06, 0), Vector3(0.1, yaw, 0.15))
					1: _solid.cyl(0.05, 0.05, _rng.randf_range(0.5, 0.9), c, p + Vector3(0, 0.07, 0), 7, Vector3(0, yaw, PI / 2))
					2: _solid.cyl(0.2, 0.2, 0.09, c, p + Vector3(0, 0.05, 0), 7, Vector3(0.1, yaw, 0))
		"basin":
			_pebbles(p, Color("cfdede"), yaw)
		"crater":
			if roll < 0.12:
				var at := p
				for k in 3:
					var d := Vector3(0, 0, 1).rotated(Vector3.UP, yaw + _rng.randf_range(-0.6, 0.6))
					var long := _rng.randf_range(0.35, 0.8)
					_glow.box(Vector3(0.1 - k * 0.025, 0.02, long), glow, at + d * long * 0.5 + Vector3(0, 0.015, 0), Vector3(0, Kit.yaw(d), 0))
					at += d * long
			else:
				_pebbles(p, Color("8f6a58"), yaw)
		"nest":
			if roll < 0.3:
				_glow.cyl(0.1, 0.0, _rng.randf_range(0.25, 0.6), glow, p + Vector3(0, 0.2, 0), 4, Vector3(0.3, yaw, 0))
			else:
				_pebbles(p, Color("5d5270"), yaw)

func _pebbles(p: Vector3, color: Color, yaw: float) -> void:
	for k in _rng.randi_range(1, 3):
		var r := _rng.randf_range(0.1, 0.3) / (1.0 + k * 0.5)
		_solid.rock(r, r * 0.7, r * 1.1, color.lightened(_rng.randf_range(0.0, 0.12)), p + Vector3(0.34 * k, r * 0.35, 0).rotated(Vector3.UP, yaw + k), Vector3(0, yaw * (k + 1), 0), _rng.randi() % 5, true)

# ---------------------------------------------------------------- Landmarken

func _build_landmark() -> void:
	if not data.has("mark"):
		return
	var p := center + to_world(data.mark)
	var turn := PI / 4.0  # frontal zur Kamera
	match data.biome:
		"home":
			_box(Vector3(5.2, 2.6, 3.6), Color("f3ecdf"), p + Vector3(0, 1.3, 0), Vector3(0, turn, 0))
			_box(Vector3(5.8, 0.5, 4.2), Kit.PLAYER, p + Vector3(0, 2.85, 0), Vector3(0, turn, 0))
			_box(Vector3(3.0, 0.9, 2.4), Color("f3ecdf"), p + Vector3(0, 3.5, 0), Vector3(0, turn, 0))
			var front := Vector3(0, 0, 1).rotated(Vector3.UP, turn)
			var right := Vector3(1, 0, 0).rotated(Vector3.UP, turn)
			_box(Vector3(1.1, 1.7, 0.2), Kit.FRAME, p + front * 1.8 + Vector3(0, 0.85, 0), Vector3(0, turn, 0), false)
			for s in [-1.0, 1.0]:
				_light(Vector3(0.9, 0.7, 0.1), p + front * 1.84 + right * 1.7 * s + Vector3(0, 1.45, 0), glow, Vector3(0, turn, 0))
			_cyl(0.06, 0.06, 2.4, Kit.CHROME, p + right * 1.0 + Vector3(0, 5.1, 0), 5, Vector3.ZERO, false)
			_light(Vector3.ONE * 0.3, p + right * 1.0 + Vector3(0, 6.4, 0), Kit.DANGER)
		"scrap":
			_box(Vector3(2.4, 1.2, 2.4), Kit.FRAME, p + Vector3(0, 0.6, 0), Vector3(0, turn, 0))
			_box(Vector3(1.0, 11.0, 1.0), Kit.F10, p + Vector3(0, 6.5, 0), Vector3(0, turn, 0))
			for k in 4:
				_box(Vector3(1.06, 0.3, 1.06), Kit.INK, p + Vector3(0, 3.0 + k * 2.4, 0), Vector3(0, turn, 0), false)
			var arm := Vector3(1, 0, 0).rotated(Vector3.UP, turn)
			_box(Vector3(11.0, 0.8, 0.8), Kit.F10, p + arm * 3.4 + Vector3(0, 11.8, 0), Vector3(0, turn, 0))
			_box(Vector3(1.6, 1.4, 1.4), Kit.STEEL, p - arm * 2.4 + Vector3(0, 11.4, 0), Vector3(0, turn, 0), false)
			_cyl(0.05, 0.05, 6.0, Kit.INK, p + arm * 8.0 + Vector3(0, 8.6, 0), 4, Vector3.ZERO, false)
			_cyl(1.3, 1.1, 0.5, Kit.DANGER, p + arm * 8.0 + Vector3(0, 5.4, 0), 8)
		"grove":
			_rock(2.3, 1.7, 1.8, Color("8a9180"), p + Vector3(0, 0.7, 0))
			_cyl(0.7, 0.35, 12.0, Kit.CHROME, p + Vector3(0, 7.0, 0), 6)
			for k in 3:
				_cyl(1.9 - k * 0.45, 1.9 - k * 0.45, 0.35, Kit.FRAME, p + Vector3(0, 6.6 + k * 2.4, 0), 8, Vector3.ZERO, false)
				_glow.cyl(1.96 - k * 0.45, 1.96 - k * 0.45, 0.12, glow, p + Vector3(0, 6.6 + k * 2.4, 0), 8)
			for k in 4:
				_leaf_ball(Vector3(0.95, 0.75, 0.95), Color("5f8f5a"), p + Vector3(2.1, 0.5, 0).rotated(Vector3.UP, k * 1.6))
		"basin":
			var right := Vector3(1, 0, 0).rotated(Vector3.UP, turn)
			_cyl(2.8, 1.7, 7.0, Kit.CHROME, p + Vector3(0, 3.5, 0), 12)
			_cyl(1.75, 2.0, 1.4, Kit.CHROME, p + Vector3(0, 7.7, 0), 12, Vector3.ZERO, false)
			_cyl(2.45, 2.25, 0.6, Color("29b6d8"), p + Vector3(0, 2.4, 0), 12, Vector3.ZERO, false)
			_cyl(1.0, 1.0, 2.2, Color("7fa8ad"), p + right * 2.3 + Vector3(0, 1.1, 1.2), 9)
			_glow.cyl(1.6, 1.6, 0.1, glow, p + Vector3(0, 8.4, 0), 12)
		"crater":
			_rock(3.0, 1.1, 9.0, Color("7a5548"), p + Vector3(0, 4.2, 0), Vector3(0.06, 0.4, 0.05))
			_rock(1.8, 0.7, 5.5, Color("8f6a58"), p + Vector3(2.0, 2.5, 0.8), Vector3(-0.16, 1.2, -0.2))
			_rock(1.5, 0.6, 4.2, Color("a27a66"), p + Vector3(-1.7, 1.9, 1.2), Vector3(0.2, 0.3, 0.22))
			for k in 5:
				_light(Vector3(0.22, 1.1, 0.22), p + Vector3(2.0 - k * 0.22, 0.8 + k * 1.3, 0).rotated(Vector3.UP, -0.9 + k * 0.35), glow, Vector3(0, k, 0.25))
		"pipes":
			var right := Vector3(1, 0, 0).rotated(Vector3.UP, turn)
			_box(Vector3(5.2, 1.6, 3.0), Kit.FRAME, p + Vector3(0, 0.8, 0), Vector3(0, turn, 0))
			for k in 3:
				var h := 9.0 - k * 1.7
				var q := p + right * (k * 1.7 - 1.7)
				_cyl(0.8, 0.65, h, [Kit.STEEL, Color("a87a52"), Kit.STEEL][k], q + Vector3(0, 1.4 + h * 0.5, 0), 9)
				_cyl(0.85, 0.85, 0.5, Kit.DANGER, q + Vector3(0, h, 0), 9, Vector3.ZERO, false)
				_glow.cyl(0.5, 0.5, 0.1, glow, q + Vector3(0, 1.45 + h, 0), 8)
		"wreck":
			# Zerbrochener Frachter: Rumpf, Spanten, Cockpit.
			var along := Vector3(1, 0, 0).rotated(Vector3.UP, turn)
			_cyl(2.6, 2.6, 7.0, Kit.CHROME, p + Vector3(0, 1.9, 0), 8, Vector3(0.12, turn, PI / 2 + 0.08))
			_cyl(2.66, 2.66, 0.8, Kit.PLAYER, p - along * 1.6 + Vector3(0, 2.0, 0), 8, Vector3(0.12, turn, PI / 2 + 0.08), false)
			_cyl(2.55, 0.9, 3.0, Kit.STEEL, p - along * 5.0 + Vector3(0, 1.5, 0), 8, Vector3(0.12, turn, PI / 2 + 0.08))
			for k in 3:
				_box(Vector3(0.35, 5.2 - k * 0.9, 0.5), Kit.FRAME, p + along * (4.4 + k * 1.5) + Vector3(0, 2.0 - k * 0.4, 0), Vector3(0.25, turn, 0.18 + k * 0.1))
			_box(Vector3(2.4, 0.3, 4.4), Kit.STEEL, p + along * 0.8 + Vector3(0, 4.7, 0), Vector3(0.12, turn, 0.3))
