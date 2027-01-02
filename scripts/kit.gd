class_name Kit
## Low-Poly-Baukasten: flache Farben + Tintenumriss, Farben aus dem xARC-Designsystem.

const INK := Color("1f2a44")
const GROUND := Color("d6c9a8")
const GROUND_LINE := Color("b9ab8c")
const PLAYER := Color("2563d9")
const ENEMY := Color("f59a2f")
const DANGER := Color("c43d3d")
const F10 := Color("e8b923")
const STEEL := Color("8b93a1")
const FRAME := Color("4b5468")
const CHROME := Color("e9edf3")
const FIRE := Color("ff4a26")
const PHASE := Color("7de8d2")
const SHIELD := Color("29b6d8")
const OVERSHIELD := Color("8fe3f5")

static func mat(color: Color, outline := 0.035, glow := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 1.0
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	if glow:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if color.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	elif outline > 0.0:
		var o := StandardMaterial3D.new()
		o.albedo_color = INK
		o.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		o.cull_mode = BaseMaterial3D.CULL_FRONT
		o.grow = true
		o.grow_amount = outline
		m.next_pass = o
	return m

static func mesh(parent: Node3D, shape: Mesh, color: Color, pos := Vector3.ZERO, outline := 0.035, glow := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = shape
	mi.material_override = mat(color, outline, glow)
	mi.position = pos
	parent.add_child(mi)
	return mi

static func box(parent: Node3D, size: Vector3, color: Color, pos := Vector3.ZERO, outline := 0.035, glow := false) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = size
	return mesh(parent, b, color, pos, outline, glow)

static func cyl(parent: Node3D, radius: float, height: float, color: Color, pos := Vector3.ZERO, sides := 8, outline := 0.035, glow := false) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.top_radius = radius
	c.bottom_radius = radius
	c.height = height
	c.radial_segments = sides
	c.rings = 1
	return mesh(parent, c, color, pos, outline, glow)

## Flache Bodenform (Gefahrenzonen, Ringe). Winkel in Grad, 0 = +Z.
static func sector(parent: Node3D, r_in: float, r_out: float, arc_deg: float, color: Color, steps := 40) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var a := deg_to_rad(arc_deg)
	for i in steps:
		var a0 := -a * 0.5 + a * i / steps
		var a1 := -a * 0.5 + a * (i + 1) / steps
		var d0 := Vector3(sin(a0), 0, cos(a0))
		var d1 := Vector3(sin(a1), 0, cos(a1))
		for v in [d0 * r_in, d0 * r_out, d1 * r_out, d0 * r_in, d1 * r_out, d1 * r_in]:
			st.add_vertex(v)
	return mesh(parent, st.commit(), color, Vector3(0, 0.04, 0), 0.0)

## Winkel (um Y), der +Z in Richtung dir dreht.
static func yaw(dir: Vector3) -> float:
	return atan2(dir.x, dir.z)

static func flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)

## Sammelt viele Bauteile in ein Netz: ein Raum kostet so wenige Zeichenaufrufe.
class Batch:
	static var _shapes := {}
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()

	## Einheitsform ohne Index mit flachen Normalen (Low-Poly-Kanten).
	static func _shape(key: String, source: PrimitiveMesh) -> Array:
		if not _shapes.has(key):
			var arrays := source.get_mesh_arrays()
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			var v := PackedVector3Array()
			var n := PackedVector3Array()
			for i in range(0, index.size(), 3):
				var a := points[index[i]]
				var b := points[index[i + 1]]
				var c := points[index[i + 2]]
				var normal := (c - a).cross(b - a)
				if normal.length() < 0.00001:
					continue
				normal = normal.normalized()
				v.append_array([a, b, c])
				n.append_array([normal, normal, normal])
			_shapes[key] = [v, n]
		return _shapes[key]

	func _add(shape: Array, color: Color, xf: Transform3D) -> void:
		verts.append_array(xf * (shape[0] as PackedVector3Array))
		normals.append_array(Transform3D(xf.basis.inverse().transposed()) * (shape[1] as PackedVector3Array))
		var c := PackedColorArray()
		c.resize(shape[0].size())
		c.fill(color)
		colors.append_array(c)

	func box(size: Vector3, color: Color, pos: Vector3, rot := Vector3.ZERO) -> void:
		_add(_shape("box", BoxMesh.new()), color, Transform3D(Basis.from_euler(rot) * Basis.from_scale(size), pos))

	func cyl(bottom: float, top: float, height: float, color: Color, pos: Vector3, sides := 8, rot := Vector3.ZERO) -> void:
		var big: float = max(bottom, top, 0.001)
		var source := CylinderMesh.new()
		source.bottom_radius = bottom / big
		source.top_radius = top / big
		source.height = 1.0
		source.radial_segments = sides
		source.rings = 0
		_add(_shape("cyl%d_%.2f_%.2f" % [sides, bottom / big, top / big], source), color,
			Transform3D(Basis.from_euler(rot) * Basis.from_scale(Vector3(big, height, big)), pos))

	func tri(a: Vector3, b: Vector3, c: Vector3, normal: Vector3, color: Color) -> void:
		# Vorderseite zur Normale drehen, sonst wird das Dreieck von hinten beleuchtet.
		if (c - a).cross(b - a).dot(normal) < 0.0:
			var swap := b
			b = c
			c = swap
		verts.append_array([a, b, c])
		normals.append_array([normal, normal, normal])
		colors.append_array([color, color, color])

	## Vieleck mit gleicher Fläche nach außen, egal wie herum die Punkte laufen.
	func _face(points: Array, inside: Vector3, color: Color) -> void:
		var normal: Vector3 = (points[2] - points[0]).cross(points[1] - points[0]).normalized()
		if normal.dot(points[0] - inside) < 0.0:
			normal = -normal
		for i in range(1, points.size() - 1):
			tri(points[0], points[i], points[i + 1], normal, color)

	## Kantiger Stumpf: Grundfläche (x, z) unten und oben verschieden, oben verschiebbar.
	func frustum(bottom: Vector2, top: Vector2, height: float, color: Color, xf: Transform3D, shift := Vector2.ZERO) -> void:
		var low := []
		var high := []
		for c in [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, 0.5)]:
			low.append(xf * Vector3(c.x * bottom.x, -height * 0.5, c.y * bottom.y))
			high.append(xf * Vector3(c.x * top.x + shift.x, height * 0.5, c.y * top.y + shift.y))
		var mid := xf * Vector3(shift.x * 0.5, 0, shift.y * 0.5)
		_face(low, mid, color)
		_face(high, mid, color)
		for i in 4:
			var k := (i + 1) % 4
			_face([low[i], low[k], high[k], high[i]], mid, color)

	## Umriss in der Seitenansicht (x = nach vorn, y = nach oben), in die Dicke gezogen.
	func prism(shape: PackedVector2Array, thick: float, color: Color, xf: Transform3D) -> void:
		if Geometry2D.is_polygon_clockwise(shape):
			shape = shape.duplicate()
			shape.reverse()
		var h := thick * 0.5
		var cap := Geometry2D.triangulate_polygon(shape)
		for side in [-1.0, 1.0]:
			for i in range(0, cap.size(), 3):
				var t := []
				for k in 3:
					t.append(xf * Vector3(h * side, shape[cap[i + k]].y, shape[cap[i + k]].x))
				tri(t[0], t[1], t[2], (xf.basis * Vector3(side, 0, 0)).normalized(), color)
		for i in shape.size():
			var a := shape[i]
			var b := shape[(i + 1) % shape.size()]
			var n := (b - a).orthogonal().normalized()
			var normal := (xf.basis * Vector3(0, n.y, n.x)).normalized()
			var q := [xf * Vector3(-h, a.y, a.x), xf * Vector3(h, a.y, a.x), xf * Vector3(h, b.y, b.x), xf * Vector3(-h, b.y, b.x)]
			tri(q[0], q[1], q[2], normal, color)
			tri(q[0], q[2], q[3], normal, color)

	func commit(parent: Node3D, material: Material) -> MeshInstance3D:
		if verts.is_empty():
			return null
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_COLOR] = colors
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var mi := MeshInstance3D.new()
		mi.mesh = m
		mi.material_override = material
		parent.add_child(mi)
		return mi

## Material für Batch-Netze. kind: "toon", "ground" (beidseitig), "glow", "ink" (Umriss).
static func batch_mat(kind: String) -> StandardMaterial3D:
	var m := mat(Color.WHITE, 0.0, kind in ["glow", "ink"])
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	if kind == "ink":
		m.cull_mode = BaseMaterial3D.CULL_FRONT
	elif kind == "ground":
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m
