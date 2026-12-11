extends RefCounted
## Lightweight intake audit for high-detail humanoid assets; no scene mutation.

const MIN_DETAIL_TRIANGLES := 40000
const MOBILE_TRIANGLE_WARNING := 150000

static func inspect_model(root: Node) -> Dictionary:
	var triangles := 0
	var mesh_count := 0
	var skeleton_count := 0
	var animation_count := 0
	if root == null:
		return _result(0, 0, 0, 0)
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node is MeshInstance3D and node.mesh != null:
			mesh_count += 1
			for surface in range(node.mesh.get_surface_count()):
				var arrays: Array = node.mesh.surface_get_arrays(surface)
				var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays.size() > Mesh.ARRAY_INDEX else PackedInt32Array()
				if not indices.is_empty():
					triangles += indices.size() / 3
				elif arrays.size() > Mesh.ARRAY_VERTEX:
					var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
					triangles += vertices.size() / 3
		if node is Skeleton3D:
			skeleton_count += 1
		if node is AnimationPlayer:
			animation_count += node.get_animation_list().size()
		for child in node.get_children():
			stack.append(child)
	return _result(triangles, mesh_count, skeleton_count, animation_count)

static func _result(triangles: int, meshes: int, skeletons: int, animations: int) -> Dictionary:
	return {
		"triangles": triangles,
		"mesh_count": meshes,
		"skeleton_count": skeletons,
		"animation_count": animations,
		"detail_pass": triangles >= MIN_DETAIL_TRIANGLES,
		"mobile_warning": triangles > MOBILE_TRIANGLE_WARNING,
		"rigged": skeletons > 0,
		"animated": animations > 0,
		"ready_for_character_integration": triangles >= MIN_DETAIL_TRIANGLES and skeletons > 0 and animations > 0
	}
