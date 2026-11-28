extends RefCounted


static func box(parent: Node3D, size: Vector3, at: Vector3, color: Color) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return make(parent, mesh, at, color)


static func cylinder(parent: Node3D, radius: float, height: float, at: Vector3,
		color: Color, sides: int = 32, top_scale: float = 1.0) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius * top_scale
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = sides
	return make(parent, mesh, at, color)


static func make(parent: Node3D, mesh: Mesh, at: Vector3, color: Color) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	instance.mesh = mesh
	instance.material_override = material
	instance.position = at
	parent.add_child(instance)
	return instance
