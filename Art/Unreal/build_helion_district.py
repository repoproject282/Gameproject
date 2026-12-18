"""Import generated Blender assets and assemble the first playable Unreal map.

Run from Unreal Editor's Python console after the Blender generators have run:
  exec(open(r"<project>/Art/Unreal/build_helion_district.py").read())

Expected inputs:
  Art/Generated/Helion_Hero.fbx
  Art/Generated/Helion_District.fbx

This is editor automation; it does not run in a packaged Android build.
"""
from pathlib import Path
import unreal

PROJECT_DIR = Path(unreal.Paths.project_dir()).resolve()
# The Unreal project lives in <repo>/Unreal while Blender writes to <repo>/Art.
# Resolve the repository root so both tools use the same generated-asset folder.
REPO_ROOT = PROJECT_DIR.parent if (PROJECT_DIR.parent / "Art" / "Blender").is_dir() else PROJECT_DIR
GENERATED = REPO_ROOT / "Art" / "Generated"
HERO_FBX = GENERATED / "Helion_Hero.fbx"
CITY_FBX = GENERATED / "Helion_District.fbx"
CONTENT_HERO = "/Game/Characters/Helion"
CONTENT_CITY = "/Game/World/HelionDistrict"
# Keep the generated district on the project-configured startup map so packaged builds load it.
MAP_PATH = "/Game/Maps/FlightTest"

def require_file(path):
    if not path.is_file():
        raise RuntimeError("Missing generated Blender asset: " + str(path))

def import_fbx(path, destination, name, skeletal):
    task = unreal.AssetImportTask()
    task.set_editor_property("filename", str(path))
    task.set_editor_property("destination_path", destination)
    task.set_editor_property("destination_name", name)
    task.set_editor_property("automated", True)
    task.set_editor_property("replace_existing", True)
    task.set_editor_property("save", True)

    options = unreal.FbxImportUI()
    options.set_editor_property("import_mesh", True)
    options.set_editor_property("import_as_skeletal", skeletal)
    options.set_editor_property("import_animations", skeletal)
    options.set_editor_property("import_materials", True)
    options.set_editor_property("import_textures", False)
    if skeletal:
        options.set_editor_property("mesh_type_to_import", unreal.FBXImportType.FBXIT_SKELETAL_MESH)
    else:
        options.set_editor_property("mesh_type_to_import", unreal.FBXImportType.FBXIT_STATIC_MESH)
    task.set_editor_property("options", options)
    unreal.AssetToolsHelpers.get_asset_tools().import_asset_tasks([task])
    paths = task.get_editor_property("imported_object_paths")
    assets = [unreal.load_asset(p) for p in paths]
    return [a for a in assets if a]

def create_blueprint(name, folder, parent_class):
    factory = unreal.BlueprintFactory()
    factory.set_editor_property("parent_class", parent_class)
    asset = unreal.AssetToolsHelpers.get_asset_tools().create_asset(
        name, folder, unreal.Blueprint, factory
    )
    if not asset:
        raise RuntimeError("Could not create Blueprint: " + name)
    unreal.KismetEditorUtilities.compile_blueprint(asset)
    return asset

def main():
    require_file(HERO_FBX)
    require_file(CITY_FBX)

    hero_assets = import_fbx(HERO_FBX, CONTENT_HERO, "Helion_Hero", True)
    hero_meshes = [a for a in hero_assets if isinstance(a, unreal.SkeletalMesh)]
    if not hero_meshes:
        raise RuntimeError("FBX import produced no SkeletalMesh; inspect import log.")
    hero_mesh = hero_meshes[0]

    city_assets = import_fbx(CITY_FBX, CONTENT_CITY, "Helion_District", False)
    city_meshes = [a for a in city_assets if isinstance(a, unreal.StaticMesh)]
    if not city_meshes:
        raise RuntimeError("City FBX import produced no StaticMesh assets.")

    character_class = unreal.load_class(None, "/Script/InvincibleTelemetry.InvincibleHeroCharacter")
    game_mode_class = unreal.load_class(None, "/Script/Invincible.InvincibleGameMode")
    if not character_class or not game_mode_class:
        raise RuntimeError("Invincible C++ classes are unavailable. Compile the project first.")

    hero_blueprint = create_blueprint("BP_HelionPlayer", CONTENT_HERO, character_class)
    hero_cdo = unreal.get_default_object(hero_blueprint.generated_class)
    hero_component = hero_cdo.get_editor_property("mesh")
    hero_component.set_editor_property("skeletal_mesh", hero_mesh)
    hero_component.set_editor_property("relative_location", unreal.Vector(0, 0, -96))
    hero_component.set_editor_property("relative_rotation", unreal.Rotator(0, -90, 0))
    unreal.EditorAssetLibrary.save_loaded_asset(hero_blueprint)

    mode_blueprint = create_blueprint("BP_HelionGameMode", "/Game/Blueprints", game_mode_class)
    mode_cdo = unreal.get_default_object(mode_blueprint.generated_class)
    mode_cdo.set_editor_property("default_pawn_class", hero_blueprint.generated_class)
    unreal.EditorAssetLibrary.save_loaded_asset(mode_blueprint)

    if not unreal.EditorLevelLibrary.new_level(MAP_PATH):
        raise RuntimeError("Could not create map " + MAP_PATH)
    world = unreal.EditorLevelLibrary.get_editor_world()
    world.get_world_settings().set_editor_property("default_game_mode", mode_blueprint.generated_class)

    # Imported meshes share one authored coordinate system and are placed at the origin.
    for mesh in city_meshes:
        actor = unreal.EditorLevelLibrary.spawn_actor_from_class(
            unreal.StaticMeshActor, unreal.Vector(0, 0, 0), unreal.Rotator(0, 0, 0)
        )
        actor.set_actor_label(mesh.get_name())
        component = actor.get_editor_property("static_mesh_component")
        component.set_static_mesh(mesh)
        component.set_collision_profile_name("BlockAll")

    unreal.EditorLevelLibrary.spawn_actor_from_class(
        # Capsule half-height is 96 cm; this places the hero mesh feet just above the street.
        unreal.PlayerStart, unreal.Vector(0, 0, 100), unreal.Rotator(0, 0, 0)
    )
    sun = unreal.EditorLevelLibrary.spawn_actor_from_class(
        unreal.DirectionalLight, unreal.Vector(0, 0, 900), unreal.Rotator(-42, -28, 0)
    )
    sun_component = sun.get_component_by_class(unreal.DirectionalLightComponent)
    sun_component.set_editor_property("intensity", 10.0)
    sky = unreal.EditorLevelLibrary.spawn_actor_from_class(
        unreal.SkyLight, unreal.Vector(0, 0, 500), unreal.Rotator(0, 0, 0)
    )
    sky_component = sky.get_component_by_class(unreal.SkyLightComponent)
    sky_component.set_editor_property("mobility", unreal.ComponentMobility.MOVABLE)
    sky_component.set_editor_property("real_time_capture", True)

    unreal.EditorLevelLibrary.save_current_level()
    unreal.EditorAssetLibrary.save_directory("/Game/Characters/Helion", only_if_is_dirty=False)
    unreal.EditorAssetLibrary.save_directory("/Game/World/HelionDistrict", only_if_is_dirty=False)
    unreal.EditorAssetLibrary.save_directory("/Game/Maps", only_if_is_dirty=False)
    unreal.log("HELION_DISTRICT_MAP_BUILD=COMPLETE")
    unreal.log("Map: " + MAP_PATH)
    unreal.log("Hero mesh: " + hero_mesh.get_path_name())
    unreal.log("City mesh assets: " + str(len(city_meshes)))
    unreal.log_warning("Review rig weights, collisions, scale, lighting and Android performance before release.")

if __name__ == "__main__":
    main()
