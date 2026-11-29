extends RefCounted
## A flat dueling floor with broken ledges outside the marked foot limit.

static func build(parent: Node3D, radius: float) -> void:
	var stone := SurfaceTool.new()
	stone.begin(Mesh.PRIMITIVE_TRIANGLES)
	stone.set_smooth_group(-1)
	var previous := PackedVector3Array()
	const SIDES := 60
	for layer: int in 4:
		var ring := PackedVector3Array()
		for i: int in SIDES:
			var angle: float = TAU * i / SIDES
			var shelf := 0.10 * sin(5*angle) + 0.09 * cos(9*angle) + 0.04 * sin(19*angle)
			var r: float = radius + shelf + [0.07, 0.21, 0.45, 0.63][layer]
			var y: float = [0.0, -0.083, -0.14, -0.32][layer]
			ring.append(Vector3(r*cos(angle), y + layer * 0.011 * sin(7*angle), r*sin(angle)))
		for i: int in SIDES:
			var j := (i + 1) % SIDES
			var tint: Color = [Color("859088"), Color("7b816a"), Color("777d78"), Color("535e62")][layer]
			stone.set_color(tint.darkened(0.012 * (i % 3) if layer > 0 else 0.0))
			var face: Array = [Vector3.ZERO, ring[i], ring[j]] if layer == 0 else [previous[i], ring[i], ring[j], previous[i], ring[j], previous[j]]
			for p: Vector3 in face:
				stone.set_uv(Vector2(p.x + 0.31*p.z, p.z + p.y) * 0.27)
				stone.add_vertex(p)
		previous = ring
	stone.generate_normals()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = preload("res://assets/surfaces/schist.png")
	stone.set_material(mat)
	var out := MeshInstance3D.new()
	out.name = "LayeredSchist"
	out.mesh = stone.commit()
	parent.add_child(out)
	_rim_grass(parent, radius)


static func _rim_grass(parent: Node3D, radius: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 523
	var grass := SurfaceTool.new()
	grass.begin(Mesh.PRIMITIVE_TRIANGLES)
	for clump: int in 28:
		var base := Vector3.RIGHT.rotated(Vector3.UP, rng.randf()*TAU) * (radius - 0.11)
		for blade: int in 7:
			var foot := base + Vector3(rng.randf_range(-0.09, 0.09), -0.008, rng.randf_range(-0.06, 0.06))
			var width := Vector3.RIGHT.rotated(Vector3.UP, rng.randf()*TAU) * 0.025
			grass.set_color(Color("68704e").lerp(Color("a59d68"), rng.randf()))
			grass.add_vertex(foot-width)
			grass.add_vertex(foot+width)
			grass.add_vertex(foot+Vector3(0.055, rng.randf_range(0.08, 0.19), 0.018))
	grass.generate_normals()
	var straw := StandardMaterial3D.new()
	straw.vertex_color_use_as_albedo = true
	straw.cull_mode = BaseMaterial3D.CULL_DISABLED
	grass.set_material(straw)
	var tufts := MeshInstance3D.new()
	tufts.mesh = grass.commit()
	parent.add_child(tufts)
