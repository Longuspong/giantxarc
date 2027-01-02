class_name Kit
## Baukasten: gemalter Look mit Tintenumriss, Farben aus dem xARC-Designsystem. Licht und Kanten macht shaders/toon.gdshader.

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
	if glow or color.a < 1.0:
		var b := BoxMesh.new()
		b.size = size
		return mesh(parent, b, color, pos, outline, glow)
	var solid := Batch.new(true)
	var ink := Batch.new()
	solid.box(size, color, Vector3.ZERO)
	ink.box(size + Vector3.ONE * outline * 2.0, INK, Vector3.ZERO)
	return _piece(parent, solid, ink, outline, pos)

static func cyl(parent: Node3D, radius: float, height: float, color: Color, pos := Vector3.ZERO, sides := 8, outline := 0.035, glow := false) -> MeshInstance3D:
	if glow or color.a < 1.0:
		var c := CylinderMesh.new()
		c.top_radius = radius
		c.bottom_radius = radius
		c.height = height
		c.radial_segments = Batch.rounded(sides)
		c.rings = 1
		return mesh(parent, c, color, pos, outline, glow)
	var solid := Batch.new(true)
	var ink := Batch.new()
	solid.cyl(radius, radius, height, color, Vector3.ZERO, sides)
	ink.cyl(radius + outline, radius + outline, height + outline * 2.0, INK, Vector3.ZERO, sides)
	return _piece(parent, solid, ink, outline, pos)

## Einzelnes Bauteil: Fläche und Umriss in einem Netz.
static func _piece(parent: Node3D, solid: Batch, ink: Batch, outline: float, pos: Vector3) -> MeshInstance3D:
	var mi := solid.commit(parent, null)
	mi.mesh.surface_set_material(0, batch_mat("toon"))
	if outline > 0.0:
		ink.into(mi.mesh, batch_mat("ink"))
	mi.position = pos
	return mi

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
## fine = Flächen für den Toon-Shader: Jeder Punkt kennt seinen Abstand zur nächsten Kante. Umriss und Licht brauchen das nicht.
class Batch:
	const FAR := Vector3(9, 9, 9)     # keine Kante in der Nähe
	static var _shapes := {}
	var fine := false
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var edges := PackedVector3Array()
	var weights := PackedVector2Array()  # nur Boden

	func _init(fine_ := false) -> void:
		fine = fine_

	## Ab sieben Seiten ist ein Zylinder rund gemeint, darunter kantig.
	static func rounded(sides: int) -> int:
		return sides if sides < 7 else 14

	## Einheitsform aus dem Speicher, sonst einmal gebaut.
	func _shape(key: String, build: Callable) -> Array:
		key += "+" if fine else ""
		if not _shapes.has(key):
			var b := Batch.new(fine)
			build.call(b)
			_shapes[key] = [b.verts, b.normals, b.edges, b.colors]
		return _shapes[key]

	func _add(shape: Array, color: Color, xf: Transform3D) -> void:
		verts.append_array(xf * (shape[0] as PackedVector3Array))
		normals.append_array(Transform3D(xf.basis.inverse().transposed()) * (shape[1] as PackedVector3Array))
		var c := PackedColorArray()
		c.resize(shape[0].size())
		c.fill(color)
		colors.append_array(c)
		if fine:
			edges.append_array(Transform3D(xf.basis) * (shape[2] as PackedVector3Array))

	func box(size: Vector3, color: Color, pos: Vector3, rot := Vector3.ZERO) -> void:
		_add(_shape("box", func(b: Batch):
			for axis in 3:
				for s in [-0.5, 0.5]:
					var n := Vector3.ZERO
					n[axis] = s
					var u := Vector3.ZERO
					u[(axis + 1) % 3] = 0.5
					var v := Vector3.ZERO
					v[(axis + 2) % 3] = 0.5
					b.panel([n - u - v, n + u - v, n + u + v, n - u + v], n * 2.0, Color.WHITE)), color, Transform3D(Basis.from_euler(rot) * Basis.from_scale(size), pos))

	## Kleinteil ohne Fase und ohne Unterseite, für Rippen und Leisten.
	func slab(size: Vector3, color: Color, pos: Vector3, rot := Vector3.ZERO) -> void:
		_add(_shape("slab", func(b: Batch):
			for n in [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.BACK, Vector3.FORWARD]:
				var u := Vector3(0, 0, 1) if n.y != 0.0 else Vector3(0, 1, 0)
				var v: Vector3 = n.cross(u)
				var p := [(n - u - v) * 0.5, (n + u - v) * 0.5, (n + u + v) * 0.5, (n - u + v) * 0.5]
				b.tri(p[0], p[1], p[2], n, Color.WHITE)
				b.tri(p[0], p[2], p[3], n, Color.WHITE)), color, Transform3D(Basis.from_euler(rot) * Basis.from_scale(size), pos))

	func cyl(bottom: float, top: float, height: float, color: Color, pos: Vector3, sides := 8, rot := Vector3.ZERO) -> void:
		var big: float = max(bottom, top, 0.001)
		_add(_shape("cyl%d_%.2f_%.2f" % [sides, bottom / big, top / big], _unit_cyl.bind(bottom / big, top / big, sides)), color,
			Transform3D(Basis.from_euler(rot) * Basis.from_scale(Vector3(big, height, big)), pos))

	static func _unit_cyl(b: Batch, low: float, high: float, sides: int) -> void:
		var smooth := sides >= 7
		var n := rounded(sides)
		var foot := []
		var head := []
		var out := []
		for i in n:
			var d := Vector3(sin(TAU * i / n), 0, cos(TAU * i / n))
			foot.append(d * low + Vector3(0, -0.5, 0))
			head.append(d * high + Vector3(0, 0.5, 0))
			out.append((d + Vector3(0, low - high, 0)).normalized())
		if low > 0.01:
			b.panel(foot, Vector3.DOWN, Color.WHITE)
		if high > 0.01:
			b.panel(head, Vector3.UP, Color.WHITE)
		for i in n:
			var k := (i + 1) % n
			if not smooth:
				b.panel([foot[i], foot[k], head[k], head[i]] if high > 0.01 else [foot[i], foot[k], head[i]], (out[i] + out[k]).normalized(), Color.WHITE)
			elif b.fine:
				# Zwei Streifen, damit der Abstand zu Ober- und Unterkante stimmt.
				var half := Vector3(0, 0.5, 0)
				var m0: Vector3 = (foot[i] + head[i]) * 0.5
				var m1: Vector3 = (foot[k] + head[k]) * 0.5
				b._quad([foot[i], foot[k], m1, m0], [out[i], out[k], out[k], out[i]], [Vector3.ZERO, Vector3.ZERO, half, half])
				b._quad([m0, m1, head[k], head[i]], [out[i], out[k], out[k], out[i]], [-half, -half, Vector3.ZERO, Vector3.ZERO])
			else:
				b._quad([foot[i], foot[k], head[k], head[i]], [out[i], out[k], out[k], out[i]], [FAR, FAR, FAR, FAR])

	func _quad(p: Array, n: Array, e: Array) -> void:
		for t in [[0, 1, 2], [0, 2, 3]]:
			corner_tri(p[t[0]], p[t[1]], p[t[2]], n[t[0]], n[t[1]], n[t[2]], e[t[0]], e[t[1]], e[t[2]], Color.WHITE)

	## Fels: unregelmäßig gedrehte Form, halb weich, halb kantig. Breite 2, Höhe 1, oben schmaler nach taper.
	func rock(bottom: float, top: float, height: float, color: Color, pos: Vector3, rot := Vector3.ZERO, kind := 0, small := false) -> void:
		var taper := snappedf(clampf(top / bottom, 0.1, 1.0), 0.15)
		_add(_shape("rock%d_%.2f_%s" % [kind % 5, taper, small], func(b: Batch):
			b._turned([Vector2(1.0, -0.5), Vector2(0.94, -0.18), Vector2(lerpf(0.9, taper, 0.6), 0.2), Vector2(taper * 0.8, 0.46), Vector2(0.0, 0.5)] if not small else [Vector2(1.0, -0.5), Vector2(0.8, 0.2), Vector2(0.0, 0.5)],
				9 if not small else 6, 0.17, kind % 5, 0.55)), color, Transform3D(Basis.from_euler(rot) * Basis.from_scale(Vector3(bottom, height, bottom)), pos))

	## Laubkugel: Breite 2, Höhe 2, leicht verbeult.
	func ball(r: Vector3, color: Color, pos: Vector3, kind := 0) -> void:
		_add(_shape("ball%d" % (kind % 4), func(b: Batch):
			b._turned([Vector2(0.0, -0.8), Vector2(0.66, -0.66), Vector2(0.98, -0.1), Vector2(0.8, 0.52), Vector2(0.42, 0.87), Vector2(0.0, 1.0)], 11, 0.12, kind % 4, 0.0)), color, Transform3D(Basis.from_scale(r), pos))

	## Tannenkranz: gezackter Kegel, Breite 2, Höhe 1.
	func fir(r: float, height: float, color: Color, pos: Vector3, yaw := 0.0) -> void:
		_add(_shape("fir", func(b: Batch):
			b._turned([Vector2(0.28, -0.36), Vector2(1.0, -0.5), Vector2(0.52, -0.02), Vector2(0.0, 0.5)], 14, 0.0, 0, 0.15, 0.17)), color, Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(r, height, r)), pos))

	## Gedrehte Form aus einem Umriss (Halbmesser, Höhe). bumpy verbeult sie, hard mischt flache Flächen ein, jag zackt den Rand.
	func _turned(profile: Array, sides: int, bumpy: float, kind: int, hard: float, jag := 0.0) -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = 31 + kind * 977
		var grid := []
		for k in profile.size():
			var ring := []
			var turn := rng.randf_range(-0.2, 0.2) if bumpy > 0.0 else 0.0
			for i in sides:
				var a := TAU * i / sides + turn
				var r: float = profile[k].x * (1.0 + rng.randf_range(-bumpy, bumpy)) * (1.0 - (jag * 2.0 if i % 2 == 1 and profile[k].x > 0.9 else 0.0))
				ring.append(Vector3(sin(a) * r, profile[k].y + (rng.randf_range(-bumpy, bumpy) * 0.4 if r > 0.0 and k > 0 else 0.0) + (0.1 if jag > 0.0 and i % 2 == 1 and profile[k].x > 0.9 else 0.0), cos(a) * r))
			grid.append(ring)
		# Weiche Normalen: Summe der angrenzenden Flächen.
		var soft := {}
		var faces := []
		for k in profile.size() - 1:
			for i in sides:
				var j := (i + 1) % sides
				for t in [[[k, i], [k, j], [k + 1, j]], [[k, i], [k + 1, j], [k + 1, i]]]:
					var p: Array = t.map(func(q): return grid[q[0]][q[1]])
					var n: Vector3 = (p[1] - p[0]).cross(p[2] - p[0])
					if n.length() < 0.00001:
						continue
					faces.append([t, p, n.normalized()])
					for q in t:
						var key: Array = q if profile[q[0]].x > 0.0 else [q[0], 0]
						soft[key] = soft.get(key, Vector3.ZERO) + n
		for f in faces:
			var n: Array = f[0].map(func(q): return (soft[q if profile[q[0]].x > 0.0 else [q[0], 0]] as Vector3).normalized().lerp(f[2], hard))
			corner_tri(f[1][0], f[1][1], f[1][2], n[0], n[1], n[2], FAR, FAR, FAR, Color.WHITE)

	func corner_tri(a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3, ea: Vector3, eb: Vector3, ec: Vector3, color: Color) -> void:
		if (c - a).cross(b - a).dot(na + nb + nc) < 0.0:
			corner_tri(a, c, b, na, nc, nb, ea, ec, eb, color)
			return
		verts.append_array([a, b, c])
		normals.append_array([na, nb, nc])
		colors.append_array([color, color, color])
		if fine:
			edges.append_array([ea, eb, ec])

	func tri(a: Vector3, b: Vector3, c: Vector3, normal: Vector3, color: Color) -> void:
		corner_tri(a, b, c, normal, normal, normal, FAR, FAR, FAR, color)

	## Gewölbtes Vieleck mit Kanten ringsum: Fächer um die Mitte.
	func panel(points: Array, normal: Vector3, color: Color) -> void:
		if not fine:
			for i in range(1, points.size() - 1):
				tri(points[0], points[i], points[i + 1], normal, color)
			return
		var mid := Vector3.ZERO
		for p in points:
			mid += p / points.size()
		for i in points.size():
			_side(points[i], points[(i + 1) % points.size()], mid, normal, color)

	## Dreieck, dessen Seite a-b eine echte Kante ist.
	func _side(a: Vector3, b: Vector3, c: Vector3, normal: Vector3, color: Color) -> void:
		var along := (b - a).normalized()
		corner_tri(a, b, c, normal, normal, normal, Vector3.ZERO, Vector3.ZERO, (c - a) - along * (c - a).dot(along), color)

	## Vieleck mit gleicher Fläche nach außen, egal wie herum die Punkte laufen.
	func _face(points: Array, inside: Vector3, color: Color) -> void:
		var normal: Vector3 = (points[2] - points[0]).cross(points[1] - points[0]).normalized()
		if normal.dot(points[0] - inside) < 0.0:
			normal = -normal
		panel(points, normal, color)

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
		var count := shape.size()
		for side in [-1.0, 1.0]:
			var normal := (xf.basis * Vector3(side, 0, 0)).normalized()
			for i in range(0, cap.size(), 3):
				var t := []
				for k in 3:
					t.append(xf * Vector3(h * side, shape[cap[i + k]].y, shape[cap[i + k]].x))
				if not fine:
					tri(t[0], t[1], t[2], normal, color)
					continue
				# Nur die Seiten, die am Rand liegen, sind Kanten.
				var mid: Vector3 = (t[0] + t[1] + t[2]) / 3.0
				for k in 3:
					var j := (k + 1) % 3
					if absi(cap[i + k] - cap[i + j]) in [1, count - 1]:
						_side(t[k], t[j], mid, normal, color)
					else:
						tri(t[k], t[j], mid, normal, color)
		for i in count:
			var a := shape[i]
			var b := shape[(i + 1) % count]
			var n := (b - a).orthogonal().normalized()
			panel([xf * Vector3(-h, a.y, a.x), xf * Vector3(h, a.y, a.x), xf * Vector3(h, b.y, b.x), xf * Vector3(-h, b.y, b.x)], (xf.basis * Vector3(0, n.y, n.x)).normalized(), color)

	func into(m: ArrayMesh, material: Material = null) -> void:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_COLOR] = colors
		var flags := 0
		if edges.size() == verts.size():
			arrays[Mesh.ARRAY_CUSTOM0] = edges.to_byte_array().to_float32_array()
			flags = Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
		if weights.size() == verts.size():
			arrays[Mesh.ARRAY_TEX_UV] = weights
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
		if material:
			m.surface_set_material(m.get_surface_count() - 1, material)

	func commit(parent: Node3D, material: Material) -> MeshInstance3D:
		if verts.is_empty():
			return null
		var mi := MeshInstance3D.new()
		mi.mesh = ArrayMesh.new()
		into(mi.mesh)
		mi.material_override = material
		parent.add_child(mi)
		return mi

static var _mats := {}

## Körnung für beide Shader: nahtloses Rauschen, einmal beim Start gerechnet.
static func _grain() -> Texture2D:
	if not _mats.has("grain"):
		var noise := FastNoiseLite.new()
		noise.seed = 5
		noise.frequency = 0.022
		noise.fractal_octaves = 4
		var image := noise.get_seamless_image(128, 128)
		image.generate_mipmaps()
		_mats["grain"] = ImageTexture.create_from_image(image)
	return _mats["grain"]

## Material für Batch-Netze. kind: "toon", "ground", "shadow", "ink" (Umriss), alle geteilt; "glow" ist jedes Mal ein eigenes.
static func batch_mat(kind: String) -> Material:
	if _mats.has(kind):
		return _mats[kind]
	if kind in ["toon", "ground", "shadow"]:
		var s := ShaderMaterial.new()
		s.shader = load("res://shaders/%s.gdshader" % kind)
		if kind != "shadow":
			s.set_shader_parameter("grain", _grain())
		_mats[kind] = s
		return s
	var m := mat(Color.WHITE, 0.0, true)
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	if kind == "ink":
		m.cull_mode = BaseMaterial3D.CULL_FRONT
		_mats[kind] = m
	return m
