extends Node3D
## Uses two existing ModKit CC0 GLB environment props for authored, mobile-sized street incident dressing.
## The source scenes ship in this repository at assets/modkit and are not downloaded at runtime.

const CRATE_STACK: PackedScene = preload("res://assets/modkit/SM_Crate_Stack.glb")
const DEBRIS_SCATTER: PackedScene = preload("res://assets/modkit/SM_Debris_Scatter.glb")
const PROP_LAYOUT: Array[Dictionary] = [
	{"asset":"crate", "name":"StreetIncident_FoundryCrates", "position":Vector3(-55.0, 0.0, 18.0), "rotation":-0.26, "scale":1.12},
	{"asset":"debris", "name":"StreetIncident_HelixDebris", "position":Vector3(55.0, 0.0, -18.0), "rotation":1.05, "scale":1.08},
	{"asset":"crate", "name":"StreetIncident_StationSupplies", "position":Vector3(16.0, 0.0, -55.0), "rotation":0.72, "scale":0.92},
	{"asset":"debris", "name":"StreetIncident_RiversideRubble", "position":Vector3(-16.0, 0.0, 55.0), "rotation":-0.88, "scale":1.18}
]

var _spawned_props: Array[Node3D] = []

func _ready() -> void:
	var city := get_parent() as Node3D
	if city == null:
		push_error("CityStreetStoryDirector requires the city district as its parent.")
		return
	for entry in PROP_LAYOUT:
		var asset: PackedScene = CRATE_STACK if str(entry["asset"]) == "crate" else DEBRIS_SCATTER
		var prop := asset.instantiate() as Node3D
		if prop == null:
			push_error("ModKit street incident prop failed to instantiate: " + str(entry["name"]))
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
	var passed := _spawned_props.size() == PROP_LAYOUT.size() and geometry_count >= 4
	print("CITY_STREET_STORY_PROPS=%s|INSTANCES=%d|MESHES=%d|SOURCE=MODKIT_CC0" % [
		"PASS" if passed else "FAIL", _spawned_props.size(), geometry_count
	])
	if not passed:
		push_error("City street incident prop placement failed its instance/mesh inventory gate.")

func _mark_comic_surfaces(node: Node) -> void:
	if node is MeshInstance3D:
		node.add_to_group("comic_toon_surfaces")
	for child in node.get_children():
		_mark_comic_surfaces(child)
