class_name Outline
## Echte Umrisse statt Kreise: der Grundriss von Bauteilen als konvexe Vielecke (x, z) im Raum des Giants.
## Vielecke sind geschlossen (letzter Punkt = erster), wie Geometry2D.convex_hull sie liefert.

const FAR := 60.0

## Netze unter einem Knoten. skip = Knoten, die zu einer anderen Stelle gehören.
## Hat ein Glied ein Tintennetz (Gruppe "umriss"), reicht dieses: Es umschließt alles andere.
static func meshes(node: Node, skip: Array) -> Array:
	if node in skip:
		return []
	var out := [node] if node is MeshInstance3D else []
	var ink := node.get_children().filter(func(c): return c.is_in_group("umriss"))
	for c in node.get_children():
		if ink and c is MeshInstance3D and not c in ink:
			continue
		out += meshes(c, skip)
	return out

## Ecken eines Netzes, die den Grundriss bestimmen, auch wenn der Körper kippt.
static func corners(m: MeshInstance3D) -> PackedVector3Array:
	var verts := PackedVector3Array()
	for s in m.mesh.get_surface_count():
		verts.append_array(m.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX])
	var out := {}
	for i in 8:
		for tilt in [-0.6, 0.6]:
			var dir := Vector3(sin(i * PI / 4.0 + 0.1), tilt, cos(i * PI / 4.0 + 0.1))
			var best := -INF
			var at := Vector3.ZERO
			for v in verts:
				var d := v.dot(dir)
				if d > best:
					best = d
					at = v
			out[at] = true
	return PackedVector3Array(out.keys())

## Eine Gruppe von Netzen, die zusammen ein Vieleck ergibt: [[Netz, Ecken], ...].
static func group(nodes: Array, skip: Array) -> Array:
	var out := []
	for n in nodes:
		for m in meshes(n, skip):
			out.append([m, corners(m)])
	return out

## grow = so viel Zugabe rundum, damit dünne Teile (Sägeblatt von oben!) treffbar bleiben.
static func hull(group_: Array, frame: Transform3D, grow := 0.0) -> PackedVector2Array:
	var points := PackedVector2Array()
	for g in group_:
		for v in (frame * g[0].global_transform) * (g[1] as PackedVector3Array):
			if grow == 0.0:
				points.append(Vector2(v.x, v.z))
				continue
			for side in [Vector2(grow, 0), Vector2(-grow, 0), Vector2(0, grow), Vector2(0, -grow)]:
				points.append(Vector2(v.x, v.z) + side)
	return Geometry2D.convex_hull(points)

## Überlappende Vielecke zu einem gemeinsamen Rand verschmelzen, sonst schiebt jedes in eine andere Richtung.
static func merge(polys: Array) -> Array:
	var out := []
	for p in polys:
		var now: PackedVector2Array = p.slice(0, -1)
		var apart := []
		for q in out:
			var both := Geometry2D.merge_polygons(now, q).filter(func(m): return not Geometry2D.is_polygon_clockwise(m))
			if both.size() == 1:
				now = both[0]
			else:
				apart.append(q)
		out = apart + [now]
	return out.map(func(q): return q + PackedVector2Array([q[0]]))

static func disc(at: Vector2, radius: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 9:
		out.append(at + Vector2.from_angle(i * TAU / 8.0) * radius)
	return out

static func inside(poly: PackedVector2Array, at: Vector2) -> bool:
	return Geometry2D.is_point_in_polygon(at, poly)

static func nearest(poly: PackedVector2Array, at: Vector2) -> Vector2:
	var best := at
	var best_d := INF
	for i in poly.size() - 1:
		var p := Geometry2D.get_closest_point_to_segment(at, poly[i], poly[i + 1])
		var d := p.distance_squared_to(at)
		if d < best_d:
			best_d = d
			best = p
	return best

## Abstand von einem Punkt, 0 = darin.
static func gap(poly: PackedVector2Array, at: Vector2) -> float:
	return 0.0 if inside(poly, at) else at.distance_to(nearest(poly, at))

## Abstand zum Teil des Vielecks, der im Schlagkegel liegt (half = halber Winkel); INF, wenn keiner darin liegt.
static func cone_gap(poly: PackedVector2Array, at: Vector2, dir: Vector2, half: float) -> float:
	if half >= PI or inside(poly, at):
		return gap(poly, at)
	var best := INF
	for i in poly.size() - 1:
		var p := Geometry2D.get_closest_point_to_segment(at, poly[i], poly[i + 1])
		if absf(dir.angle_to(p - at)) <= half:
			best = minf(best, at.distance_to(p))
			continue
		for side in [-half, half]:
			var cut = Geometry2D.segment_intersects_segment(at, at + dir.rotated(side) * FAR, poly[i], poly[i + 1])
			if cut != null:
				best = minf(best, at.distance_to(cut))
	return best

## Abstand zu einer Strecke, für den Schnitt-Dash.
static func path_gap(poly: PackedVector2Array, a: Vector2, b: Vector2) -> float:
	if inside(poly, a) or inside(poly, b):
		return 0.0
	var best := INF
	for i in poly.size() - 1:
		var p := Geometry2D.get_closest_points_between_segments(a, b, poly[i], poly[i + 1])
		best = minf(best, p[0].distance_to(p[1]))
	return best

## Wie weit liegt das Vieleck neben dieser Blickrichtung? 0 = der Blick trifft es.
static func off_angle(poly: PackedVector2Array, at: Vector2, dir: Vector2) -> float:
	if inside(poly, at):
		return 0.0
	var best := PI
	for i in poly.size() - 1:
		if Geometry2D.segment_intersects_segment(at, at + dir * FAR, poly[i], poly[i + 1]) != null:
			return 0.0
		best = minf(best, absf(dir.angle_to(poly[i] - at)))
	return best
