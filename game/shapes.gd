extends RefCounted


static func matte(color: Color, roughness: float = 0.84) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	return material


static func solid(parent: Node3D, mesh: Mesh, material: Material,
		point: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = point
	parent.add_child(instance)
	return instance


static func ball(parent: Node3D, point: Vector3, radii: Vector3,
		material: Material) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 2.0
	mesh.radial_segments = 24
	mesh.rings = 12
	var instance := solid(parent, mesh, material, point)
	instance.scale = radii
	return instance


static func rounded_box(parent: Node3D, point: Vector3, size: Vector3, radius: float,
		material: Material) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = size
	box.subdivide_width = 16
	box.subdivide_height = 8
	box.subdivide_depth = 20
	var arrays := box.get_mesh_arrays()
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var inner := size / 2.0 - Vector3.ONE * radius
	for index in vertices.size():
		var vertex := vertices[index]
		var center := vertex.clamp(-inner, inner)
		normals[index] = (vertex - center).normalized()
		vertices[index] = center + normals[index] * radius
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return solid(parent, mesh, material, point)


static func cylinder(parent: Node3D, point: Vector3, top: float, bottom: float, height: float,
		material: Material) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = 48
	return solid(parent, mesh, material, point)


static func profile(rings: Array[Vector3], subdivisions: int = 3, sides: int = 28,
		abdomen_depth: float = 0.0) -> ArrayMesh:
	# Each ring describes its position along the limb and its two radii.
	var smooth: Array[Vector3] = []
	for ring in rings.size() - 1:
		var start := rings[ring]
		var end := rings[ring + 1]
		var before := rings[maxi(0, ring - 1)]
		var after := rings[mini(rings.size() - 1, ring + 2)]
		for step in subdivisions:
			var weight := float(step) / subdivisions
			var sample := start.cubic_interpolate(end, before, after, weight)
			sample.x = lerpf(start.x, end.x, weight)
			sample.y = maxf(sample.y, 0.01)
			sample.z = maxf(sample.z, 0.01)
			smooth.append(sample)
	smooth.append(rings[-1])
	rings = smooth
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	for ring in rings.size():
		var shape := rings[ring]
		var abdomen_height := (shape.x + 0.14) / 0.28
		var abdomen := abdomen_depth * exp(-abdomen_height * abdomen_height)
		var width := shape.y * (1.0 + abdomen * 0.38)
		for side in sides:
			var angle := TAU * side / sides
			var x := cos(angle) * width
			var z := sin(angle)
			var front := maxf(z, 0.0)
			var depth := z * shape.z + abdomen * front * front
			vertices.append(Vector3(x, shape.x, depth))
			if ring < rings.size() - 1:
				var a := ring * sides + side
				var b := ring * sides + (side + 1) % sides
				indices.append_array(PackedInt32Array([a, b, a + sides, b, b + sides, a + sides]))

	for ring in rings.size():
		var row := ring * sides
		var previous_row := maxi(ring - 1, 0) * sides
		var next_row := mini(ring + 1, rings.size() - 1) * sides
		for side in sides:
			var across := vertices[row + (side + 1) % sides] - vertices[row + posmod(side - 1, sides)]
			var up := vertices[next_row + side] - vertices[previous_row + side]
			normals.append(up.cross(across).normalized())

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


static func between(node: Node3D, from: Vector3, to: Vector3, width: float, depth: float,
		right: Vector3 = Vector3.RIGHT) -> void:
	var axis := to - from
	var up := axis.normalized()
	var across := right.slide(up).normalized()
	if across.length_squared() < 0.01:
		across = Vector3.FORWARD.slide(up).normalized()
	node.transform = Transform3D(
		Basis(across * width, axis, across.cross(up) * depth), (from + to) * 0.5
	)
