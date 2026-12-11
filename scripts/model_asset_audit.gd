extends RefCounted
## Lightweight intake audit for high-detail humanoid assets; no scene mutation.

const MIN_DETAIL_TRIANGLES := 40000
const MOBILE_TRIANGLE_WARNING := 150000

static func inspect_model(root: Node) -> Dictionary:
	var triangles := 0
	var mesh_count := 0
	var skeleton_count := 0
	var skeleton_bone_count := 0
	var animation_count := 0
	var skinned_surface_count := 0
	var skinned_vertex_count := 0
	var max_weighted_bone_index := -1
	if root == null:
		return _result(0, 0, 0, 0, 0, 0, -1)
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node is MeshInstance3D and node.mesh != null:
			mesh_count += 1
			for surface in range(node.mesh.get_surface_count()):
				var arrays: Array = node.mesh.surface_get_arrays(surface)
				var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays.size() > Mesh.ARRAY_INDEX else PackedInt32Array()
				var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX] if arrays.size() > Mesh.ARRAY_VERTEX else PackedVector3Array()
				triangles += indices.size() / 3 if not indices.is_empty() else vertices.size() / 3
				var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES] if arrays.size() > Mesh.ARRAY_BONES else PackedInt32Array()
				var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS] if arrays.size() > Mesh.ARRAY_WEIGHTS else PackedFloat32Array()
				var influence_width := 4
				if vertices.is_empty() or bones.size() < vertices.size() * influence_width or weights.size() < vertices.size() * influence_width:
					continue
				var valid_weighted_vertices := 0
				for vertex_index in range(vertices.size()):
					var offset := vertex_index * influence_width
					var total_weight := 0.0
					var valid_influences := true
					for influence in range(influence_width):
						var bone_index := bones[offset + influence]
						var weight := weights[offset + influence]
						if weight < 0.0:
							valid_influences = false
						if weight > 0.0001:
							max_weighted_bone_index = maxi(max_weighted_bone_index, bone_index)
						total_weight += weight
					if not is_finite(total_weight) or absf(total_weight - 1.0) > 0.025:
						valid_influences = false
					if valid_influences:
						valid_weighted_vertices += 1
				if valid_weighted_vertices == vertices.size():
					skinned_surface_count += 1
					skinned_vertex_count += valid_weighted_vertices
		if node is Skeleton3D:
			skeleton_count += 1
			skeleton_bone_count += node.get_bone_count()
		if node is AnimationPlayer:
			animation_count += node.get_animation_list().size()
		for child in node.get_children():
			stack.append(child)
	var bone_indices_fit := max_weighted_bone_index >= 0 and max_weighted_bone_index < skeleton_bone_count
	return _result(triangles, mesh_count, skeleton_count, animation_count, skeleton_bone_count, skinned_surface_count, skinned_vertex_count, bone_indices_fit)

static func _result(triangles: int, meshes: int, skeletons: int, animations: int, bones: int, skinned_surfaces: int, skinned_vertices: int, bone_indices_fit: bool = false) -> Dictionary:
	return {
		"triangles": triangles,
		"mesh_count": meshes,
		"skeleton_count": skeletons,
		"skeleton_bone_count": bones,
		"skinned_surface_count": skinned_surfaces,
		"skinned_vertex_count": skinned_vertices,
		"detail_pass": triangles >= MIN_DETAIL_TRIANGLES,
		"mobile_warning": triangles > MOBILE_TRIANGLE_WARNING,
		"rigged": skeletons > 0 and bones > 0,
		"skinned": skinned_surfaces > 0 and skinned_vertices > 0 and bone_indices_fit,
		"animated": animations > 0,
		"ready_for_character_integration": triangles >= MIN_DETAIL_TRIANGLES and skeletons > 0 and bones > 0 and skinned_surfaces > 0 and skinned_vertices > 0 and bone_indices_fit and animations > 0
	}
