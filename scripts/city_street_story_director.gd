extends Node3D
## Adds authored street-incident dressing, using the ModKit GLBs when their LFS
## payloads are available and lightweight procedural placeholders otherwise.

const CRATE_STACK_PATH := "res://assets/modkit/SM_Crate_Stack.glb"
const DEBRIS_SCATTER_PATH := "res://assets/modkit/SM_Debris_Scatter.glb"
const PROP_LAYOUT: Array[Dictionary] = [
	{"asset":"crate", "name":"StreetIncident_FoundryCrates", "position":Vector3(-55.0, 0.0, 18.0), "rotation":-0.26, "scale":1.12},
	{"asset":"debris", "name":"StreetIncident_HelixDebris", "position":Vector3(55.0, 0.0, -18.0), "rotation":1.05, "scale":1.08},
	{"asset":"crate", "name":"StreetIncident_StationSupplies", "position":Vector3(16.0, 0.0, -55.0), "rotation":0.72, "scale":0.92},
	{"asset":"debris", "name":"StreetIncident_RiversideRubble", "position":Vector3(-16.0, 0.0, 55.0), "rotation":-0.88, "scale":1.18}
]

var _spawned_props: Array[Node3D] = []
var _used_fallbacks: int = 0

func _ready() -> void:
	var city := get_parent() as Node3D
	if city == null:
		push_error("CityStreetStoryDirector requires the city district as its parent.")
		return

	var crate_scene := _load_prop_scene(CRATE_STACK_PATH)
	var debris_scene := _load_prop_scene(DEBRIS_SCATTER_PATH)
	for entry in PROP_LAYOUT:
		var is_crate := str(entry["asset"]) == "crate"
		var source_scene: PackedScene = crate_scene if is_crate else debris_scene
		var prop: Node3D
		if source_scene != null:
			prop = source_scene.instantiate() as Node3D
		else:
			prop = _make_fallback_prop(is_crate)
			_used_fallbacks += 1
		if prop == null:
			push_error("Street incident prop failed to instantiate: " + str(entry["name"]))
			continue
		prop.name = str(entry["name"])
		prop.position = entry["position"]
		prop.rotation.y = float(entry["rotation"])
		prop.scale = Vector3.ONE * float(entry["scale"])
		city.add_child(prop)
		_mark_comic_surfaces(prop)
		_spawned_props.append(prop)

	var geometry_count := 0
	for prop in _spawned_props:
		geometry_count += prop.find_children("*", "MeshInstance3D", true, false).size()
	var passed: bool = _spawned_props.size() == PROP_LAYOUT.size() and geometry_count >= 4
	print("CITY_STREET_STORY_PROPS=%s|INSTANCES=%d|MESHES=%d|FALLBACKS=%d" % [
		"PASS" if passed else "FAIL", _spawned_props.size(), geometry_count, _used_fallbacks
	])
	if not passed:
		push_error("City street incident prop placement failed its instance/mesh inventory gate.")

func _load_prop_scene(path: String) -> PackedScene:
	if not ResourceLoader.exists(path):
		push_warning("Optional ModKit prop is unavailable; using editor-safe placeholder: " + path)
		return null
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_warning("Optional ModKit prop cannot be read; using placeholder: " + path)
		return null
	var header := file.get_buffer(40).get_string_from_utf8()
	file.close()
	if header.begins_with("version https://git-lfs.github.com/spec/v1"):
		push_warning("Optional ModKit prop is only a Git LFS pointer in this checkout; using placeholder: " + path)
		return null
	var resource := load(path)
	if resource is PackedScene:
		return resource as PackedScene
	push_warning("Optional ModKit prop did not load as a PackedScene; using placeholder: " + path)
	return null

func _make_fallback_prop(is_crate: bool) -> Node3D:
	var root := Node3D.new()
	if is_crate:
		for index in range(3):
			var mesh_instance := MeshInstance3D.new()
			var box := BoxMesh.new()
			box.size = Vector3(1.8, 1.2, 1.5)
			mesh_instance.mesh = box
			mesh_instance.position = Vector3(0.0, 0.62 + float(index) * 1.18, 0.0)
			root.add_child(mesh_instance)
	else:
		for index in range(4):
			var mesh_instance := MeshInstance3D.new()
			var rock := SphereMesh.new()
			rock.radius = 0.55 + float(index % 2) * 0.18
			rock.height = rock.radius * 1.5
			mesh_instance.mesh = rock
			mesh_instance.position = Vector3(float(index % 2) * 0.9 - 0.45, 0.25, float(index / 2) * 0.8 - 0.4)
			mesh_instance.scale = Vector3(1.3, 0.65, 0.9)
			root.add_child(mesh_instance)
	return root

func _mark_comic_surfaces(node: Node) -> void:
	if node is MeshInstance3D:
		node.add_to_group("comic_toon_surfaces")
	for child in node.get_children():
		_mark_comic_surfaces(child)
