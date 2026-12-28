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
const PHASE := Color("7de8d2")
const SHIELD := Color("29b6d8")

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
