"""Generate a deterministic, lightweight flight-test map inside Unreal Editor.

Run by the provisioned UE 5.8 remote pipeline after the editor target is built.
The resulting .umap is generated in the workspace and is not a hand-authored binary.
"""

import unreal

MAP_ASSET_PATH = "/Game/Maps/FlightTest"


def spawn_static_mesh(mesh, location, scale, label):
    actor = unreal.EditorLevelLibrary.spawn_actor_from_class(
        unreal.StaticMeshActor, location, unreal.Rotator(0.0, 0.0, 0.0)
    )
    if not actor:
        raise RuntimeError("Could not spawn map mesh: " + label)
    actor.set_actor_label(label)
    component = actor.get_editor_property("static_mesh_component")
    component.set_static_mesh(mesh)
    actor.set_actor_scale3d(scale)
    return actor


def main():
    if not unreal.EditorLevelLibrary.new_level(MAP_ASSET_PATH):
        raise RuntimeError("Unreal Editor could not create " + MAP_ASSET_PATH)

    cube = unreal.load_object(None, "/Engine/BasicShapes/Cube.Cube")
    if not cube:
        raise RuntimeError("Engine basic Cube mesh asset is unavailable")

    # Broad collision floor and a simple skyline course for flight-path capture.
    spawn_static_mesh(
        cube, unreal.Vector(0.0, 0.0, -120.0), unreal.Vector(90.0, 90.0, 2.0),
        "FlightTest_Ground"
    )
    towers = [
        (-5200, -2600, 900, 10, 10, 18), (-3200, 1800, 1500, 8, 8, 30),
        (1200, -4200, 2200, 9, 9, 44), (3800, 2200, 3000, 10, 10, 60),
        (6500, -900, 4200, 8, 8, 84), (8500, 3800, 2500, 9, 9, 50),
        (-7800, 4200, 1800, 8, 8, 36), (-9800, -1800, 3600, 10, 10, 72),
    ]
    for index, (x, y, z, sx, sy, sz) in enumerate(towers):
        spawn_static_mesh(
            cube, unreal.Vector(x, y, z), unreal.Vector(sx, sy, sz),
            "FlightTest_Tower_{:02d}".format(index + 1)
        )

    player_start = unreal.EditorLevelLibrary.spawn_actor_from_class(
        unreal.PlayerStart, unreal.Vector(0.0, 0.0, 650.0), unreal.Rotator(0.0, 0.0, 0.0)
    )
    if not player_start:
        raise RuntimeError("Could not create the flight-test PlayerStart")
    player_start.set_actor_label("FlightTest_HeroStart")

    sun = unreal.EditorLevelLibrary.spawn_actor_from_class(
        unreal.DirectionalLight, unreal.Vector(0.0, 0.0, 800.0),
        unreal.Rotator(-45.0, -35.0, 0.0)
    )
    if not sun:
        raise RuntimeError("Could not create the flight-test directional light")
    sun.set_actor_label("FlightTest_Sun")
    sun_component = sun.get_editor_property("directional_light_component")
    sun_component.set_editor_property("intensity", 8.0)

    sky = unreal.EditorLevelLibrary.spawn_actor_from_class(
        unreal.SkyLight, unreal.Vector(0.0, 0.0, 700.0), unreal.Rotator(0.0, 0.0, 0.0)
    )
    if sky:
        sky.set_actor_label("FlightTest_SkyLight")
        sky_component = sky.get_editor_property("light_component")
        sky_component.set_editor_property("mobility", unreal.ComponentMobility.MOVABLE)
        sky_component.set_editor_property("intensity", 0.8)

    if not unreal.EditorLevelLibrary.save_current_level():
        raise RuntimeError("Unreal Editor failed to save FlightTest.umap")
    if not unreal.EditorAssetLibrary.does_asset_exist(MAP_ASSET_PATH):
        raise RuntimeError("FlightTest map asset is missing after save")
    unreal.log("INVINCIBLE_MAP_GENERATION_OK: " + MAP_ASSET_PATH)


main()
