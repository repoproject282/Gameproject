#if UNITY_EDITOR
using System;
using System.Collections.Generic;
using UnityEditor;
using UnityEngine;

namespace Invincible
{
    /// <summary>
    /// Builds original, reusable Meridian rooftop prop prefabs from deterministic mesh
    /// geometry. High-detail source meshes are paired with a lighter LOD for mobile use.
    /// All generated Mesh/Material/Prefab files live under Assets/Art/Generated/Meridian.
    /// </summary>
    internal static class MeridianHighPolyAssetFactory
    {
        private const string Root = "Assets/Art/Generated/Meridian";
        private const string MeshFolder = Root + "/Meshes";
        private const string MaterialFolder = Root + "/Materials";
        private const string PrefabFolder = Root + "/Prefabs";

        private sealed class Materials
        {
            public Material body, dark, trim, accent, glass;
        }

        private sealed class Roof
        {
            public Vector3 center;
            public float width, depth, height;
        }

        internal static void CreateAndPlace(Transform districtRoot)
        {
            EnsureFolders();
            Materials mats = CreateMaterials();
            GameObject hvac = BuildPrefab("Meridian_Rooftop_HVAC_Chiller", mats, BuildHvac,
                12000, new Vector3(5.4f, 3.2f, 4.0f));
            GameObject tank = BuildPrefab("Meridian_Elevated_Water_Tank", mats, BuildWaterTank,
                14000, new Vector3(6.8f, 9.5f, 6.8f));
            GameObject antenna = BuildPrefab("Meridian_Telecom_Lattice_Mast", mats, BuildAntenna,
                10000, new Vector3(4.8f, 11.5f, 4.8f));
            GameObject bulkhead = BuildPrefab("Meridian_Roof_Access_Bulkhead", mats, BuildBulkhead,
                6000, new Vector3(4.8f, 4.0f, 4.8f));
            GameObject exhaust = BuildPrefab("Meridian_Industrial_Exhaust_Cluster", mats, BuildExhaust,
                7000, new Vector3(5.4f, 4.2f, 4.2f));

            List<Roof> roofs = GetDistrictRoofs();
            Place(districtRoot, hvac, roofs[0], new Vector3(-2.4f, 0.05f, 1.5f), 12f);
            Place(districtRoot, exhaust, roofs[0], new Vector3(2.2f, 0.05f, -1.5f), -8f);
            Place(districtRoot, tank, roofs[3], new Vector3(0f, 0.05f, 0f), 18f);
            Place(districtRoot, antenna, roofs[4], new Vector3(1.8f, 0.05f, -1.5f), -14f);
            Place(districtRoot, bulkhead, roofs[7], new Vector3(-1.2f, 0.05f, 0.8f), 4f);
            Place(districtRoot, hvac, roofs[8], new Vector3(1.6f, 0.05f, 1.2f), 26f);

            AssetDatabase.SaveAssets();
            AssetDatabase.Refresh();
            Debug.Log("INVINCIBLE_HIGH_POLY_ASSETS=PASS | HVAC=" + CountTriangles(hvac) +
                      " | WATER_TANK=" + CountTriangles(tank) + " | TELECOM=" + CountTriangles(antenna) +
                      " | BULKHEAD=" + CountTriangles(bulkhead) + " | EXHAUST=" + CountTriangles(exhaust) +
                      " | LODS=0,1 | PREFABS=5");
        }

        private static void EnsureFolders()
        {
            EnsureFolder("Assets/Art/Generated");
            EnsureFolder(Root);
            EnsureFolder(MeshFolder);
            EnsureFolder(MaterialFolder);
            EnsureFolder(PrefabFolder);
        }

        private static void EnsureFolder(string path)
        {
            if (AssetDatabase.IsValidFolder(path)) return;
            int split = path.LastIndexOf('/');
            EnsureFolder(path.Substring(0, split));
            AssetDatabase.CreateFolder(path.Substring(0, split), path.Substring(split + 1));
        }

        private static Materials CreateMaterials()
        {
            return new Materials
            {
                body = GetMaterial("M_Meridian_Anodised_Graphite", new Color(0.16f, 0.19f, 0.22f), 0.68f, 0.58f),
                dark = GetMaterial("M_Meridian_Vent_Ceramic", new Color(0.035f, 0.047f, 0.058f), 0.22f, 0.32f),
                trim = GetMaterial("M_Meridian_Brushed_Titanium", new Color(0.46f, 0.51f, 0.55f), 0.78f, 0.72f),
                accent = GetMaterial("M_Meridian_Safety_Amber", new Color(0.92f, 0.39f, 0.055f), 0.28f, 0.44f),
                glass = GetMaterial("M_Meridian_Indicator_Glass", new Color(0.10f, 0.47f, 0.66f), 0.38f, 0.62f)
            };
        }

        private static Material GetMaterial(string name, Color color, float metallic, float smoothness)
        {
            string path = MaterialFolder + "/" + name + ".mat";
            Material material = AssetDatabase.LoadAssetAtPath<Material>(path);
            if (material == null)
            {
                Shader shader = Shader.Find("Universal Render Pipeline/Lit");
                if (shader == null) shader = Shader.Find("Standard");
                material = new Material(shader) { name = name };
                AssetDatabase.CreateAsset(material, path);
            }
            material.color = color;
            if (material.HasProperty("_Metallic")) material.SetFloat("_Metallic", metallic);
            if (material.HasProperty("_Smoothness")) material.SetFloat("_Smoothness", smoothness);
            if (material.HasProperty("_BaseColor")) material.SetColor("_BaseColor", color);
            EditorUtility.SetDirty(material);
            return material;
        }

        private delegate void ModelBuilder(Transform root, bool highDetail, Materials mats, List<Renderer> output);

        private static GameObject BuildPrefab(string name, Materials mats, ModelBuilder builder,
            int minimumTriangles, Vector3 colliderSize)
        {
            string prefabPath = PrefabFolder + "/" + name + ".prefab";
            GameObject existing = AssetDatabase.LoadAssetAtPath<GameObject>(prefabPath);
            if (existing != null && CountTriangles(existing) >= minimumTriangles) return existing;
            if (existing != null) AssetDatabase.DeleteAsset(prefabPath);

            GameObject root = new GameObject(name);
            GameObject high = new GameObject("LOD0_High_Detail");
            high.transform.SetParent(root.transform, false);
            GameObject low = new GameObject("LOD1_Mobile_Detail");
            low.transform.SetParent(root.transform, false);
            List<Renderer> highRenderers = new List<Renderer>(8);
            List<Renderer> lowRenderers = new List<Renderer>(8);
            builder(high.transform, true, mats, highRenderers);
            builder(low.transform, false, mats, lowRenderers);
            int triangles = CountTriangles(high);
            if (triangles < minimumTriangles)
            {
                UnityEngine.Object.DestroyImmediate(root);
                throw new InvalidOperationException(name + " generated only " + triangles +
                    " triangles; required high-detail minimum is " + minimumTriangles + ".");
            }

            LODGroup lod = root.AddComponent<LODGroup>();
            lod.fadeMode = LODFadeMode.None;
            lod.SetLODs(new[] { new LOD(0.34f, highRenderers.ToArray()), new LOD(0.07f, lowRenderers.ToArray()) });
            lod.RecalculateBounds();
            BoxCollider collider = root.AddComponent<BoxCollider>();
            collider.center = new Vector3(0f, colliderSize.y * 0.5f, 0f);
            collider.size = colliderSize;
            GameObject prefab = PrefabUtility.SaveAsPrefabAsset(root, prefabPath);
            UnityEngine.Object.DestroyImmediate(root);
            if (prefab == null) throw new InvalidOperationException("Could not save generated prefab " + prefabPath);
            return prefab;
        }

        private static void AddPart(Transform parent, string model, string detail, string part,
            MeshBuilder builder, Material material, List<Renderer> output)
        {
            if (builder.TriangleCount == 0) return;
            string meshName = model + "_" + detail + "_" + part;
            string path = MeshFolder + "/" + meshName + ".asset";
            Mesh previous = AssetDatabase.LoadAssetAtPath<Mesh>(path);
            if (previous != null) AssetDatabase.DeleteAsset(path);
            Mesh mesh = builder.Build(meshName);
            AssetDatabase.CreateAsset(mesh, path);
            GameObject node = new GameObject(part);
            node.transform.SetParent(parent, false);
            node.AddComponent<MeshFilter>().sharedMesh = mesh;
            MeshRenderer renderer = node.AddComponent<MeshRenderer>();
            renderer.sharedMaterial = material;
            output.Add(renderer);
        }

        private static void Place(Transform parent, GameObject prefab, Roof roof, Vector3 offset, float yaw)
        {
            if (prefab == null) throw new InvalidOperationException("A generated Meridian prop prefab is missing.");
            GameObject instance = (GameObject)PrefabUtility.InstantiatePrefab(prefab);
            instance.name = prefab.name + " | rooftop placement";
            instance.transform.SetParent(parent, true);
            instance.transform.position = roof.center + Vector3.up * roof.height + offset;
            instance.transform.rotation = Quaternion.Euler(0f, yaw, 0f);
        }

        private static List<Roof> GetDistrictRoofs()
        {
            List<Roof> roofs = new List<Roof>(10);
            int seed = 17;
            for (int z = -48; z <= 96; z += 36)
                for (int side = -1; side <= 1; side += 2)
                {
                    seed = (seed * 31 + z + side * 7) & 0x7fffffff;
                    float depth = 22f + (seed % 900) / 100f;
                    float width = 15f + (seed % 700) / 100f;
                    float height = 34f + (seed % 5700) / 100f;
                    roofs.Add(new Roof { center = new Vector3(side * (23f + width * 0.5f), 0f, z + seed % 13),
                        width = width, depth = depth, height = height });
                }
            return roofs;
        }

        private static int CountTriangles(GameObject root)
        {
            if (root == null) return 0;
            int count = 0;
            MeshFilter[] filters = root.GetComponentsInChildren<MeshFilter>(true);
            foreach (MeshFilter filter in filters)
                if (filter.sharedMesh != null) count += (int)filter.sharedMesh.GetIndexCount(0) / 3;
            return count;
        }

        private static void BuildHvac(Transform root, bool high, Materials m, List<Renderer> output)
        {
            const string id = "HVAC"; string detail = high ? "LOD0" : "LOD1";
            int seg = high ? 96 : 24;
            MeshBuilder body = new MeshBuilder(), dark = new MeshBuilder(), trim = new MeshBuilder(), accent = new MeshBuilder();
            body.Box(new Vector3(0f, 1.05f, 0f), new Vector3(4.4f, 2.1f, 3.25f));
            body.Box(new Vector3(0f, 2.12f, 0f), new Vector3(4.56f, 0.16f, 3.38f));
            for (int x = -1; x <= 1; x += 2)
                for (int z = -1; z <= 1; z += 2)
                    body.Box(new Vector3(x * 1.65f, 0.22f, z * 1.18f), new Vector3(0.42f, 0.44f, 0.42f));
            int fans = high ? 4 : 2;
            for (int i = 0; i < fans; i++)
            {
                float x = (i % 2 == 0 ? -1f : 1f) * 1.05f;
                float z = (i < 2 ? -0.78f : 0.78f);
                dark.CylinderY(new Vector3(x, 2.22f, z), 0.82f, 0.035f, seg, 2);
                trim.Torus(new Vector3(x, 2.30f, z), 0.78f, 0.095f, seg, high ? 20 : 8);
                dark.CylinderY(new Vector3(x, 2.31f, z), 0.20f, 0.12f, high ? 32 : 12, 2);
                int blades = high ? 9 : 5;
                for (int b = 0; b < blades; b++)
                {
                    float angle = b * (360f / blades);
                    Quaternion rotation = Quaternion.Euler(0f, angle, 0f);
                    trim.Box(new Vector3(x, 2.32f, z) + rotation * new Vector3(0f, 0f, 0.46f),
                        new Vector3(0.18f, 0.055f, 0.58f), rotation * Quaternion.Euler(0f, 0f, -18f));
                }
                if (high)
                {
                    for (int b = 0; b < 8; b++)
                    {
                        float angle = b * 45f * Mathf.Deg2Rad;
                        trim.Tube(new Vector3(x, 2.39f, z), new Vector3(x + Mathf.Sin(angle) * 0.74f, 2.39f,
                            z + Mathf.Cos(angle) * 0.74f), 0.022f, 8);
                    }
                }
            }
            int fins = high ? 34 : 10;
            for (int side = -1; side <= 1; side += 2)
                for (int i = 0; i < fins; i++)
                {
                    float y = 0.42f + i * (1.45f / Mathf.Max(1, fins - 1));
                    trim.Box(new Vector3(side * 2.225f, y, 0f), new Vector3(0.06f, 0.027f, 2.66f));
                }
            for (int i = 0; i < (high ? 72 : 16); i++)
            {
                float x = (i % 4) * 1.15f - 1.72f;
                float y = 0.48f + (i / 4 % 4) * 0.43f;
                float z = (i / 16 % 2 == 0 ? -1.64f : 1.64f);
                trim.Sphere(new Vector3(x, y, z), Vector3.one * 0.055f, high ? 8 : 5, high ? 6 : 4);
            }
            accent.Box(new Vector3(0f, 1.58f, -1.69f), new Vector3(0.72f, 0.30f, 0.07f));
            dark.Box(new Vector3(0f, 1.58f, -1.735f), new Vector3(0.50f, 0.16f, 0.025f));
            trim.Tube(new Vector3(-2.0f, 0.32f, 1.55f), new Vector3(-2.0f, 0.32f, 2.15f), 0.075f, high ? 24 : 8);
            trim.Tube(new Vector3(-2.0f, 0.32f, 2.15f), new Vector3(-1.1f, 0.32f, 2.15f), 0.075f, high ? 24 : 8);
            AddPart(root, id, detail, "Casing", body, m.body, output);
            AddPart(root, id, detail, "Fan_And_Vent_Cavities", dark, m.dark, output);
            AddPart(root, id, detail, "Grilles_Fans_Fasteners", trim, m.trim, output);
            AddPart(root, id, detail, "Safety_Panels", accent, m.accent, output);
        }

        private static void BuildWaterTank(Transform root, bool high, Materials m, List<Renderer> output)
        {
            const string id = "WATER_TANK"; string detail = high ? "LOD0" : "LOD1";
            int radial = high ? 112 : 28;
            MeshBuilder shell = new MeshBuilder(), steel = new MeshBuilder(), dark = new MeshBuilder(), accent = new MeshBuilder();
            float legRadius = 2.05f;
            for (int i = 0; i < 8; i++)
            {
                float a = i * Mathf.PI / 4f;
                Vector3 foot = new Vector3(Mathf.Cos(a) * legRadius, 0.12f, Mathf.Sin(a) * legRadius);
                Vector3 top = new Vector3(Mathf.Cos(a) * 1.52f, 5.25f, Mathf.Sin(a) * 1.52f);
                steel.Tube(foot, top, 0.105f, high ? 16 : 7);
                steel.Box(foot, new Vector3(0.46f, 0.20f, 0.46f));
                if (high || i % 2 == 0)
                {
                    Vector3 next = new Vector3(Mathf.Cos(a + Mathf.PI / 4f) * legRadius, 0.14f,
                        Mathf.Sin(a + Mathf.PI / 4f) * legRadius);
                    steel.Tube(foot, new Vector3(top.x, 2.75f, top.z), 0.045f, high ? 10 : 5);
                    steel.Tube(next, new Vector3(top.x, 2.75f, top.z), 0.045f, high ? 10 : 5);
                }
            }
            shell.Lathe(new Vector3(0f, 5.2f, 0f), new[] { new Vector2(1.42f, 0f), new Vector2(1.85f, 0.20f),
                new Vector2(2.25f, 0.56f), new Vector2(2.38f, 1.10f), new Vector2(2.38f, 3.10f),
                new Vector2(2.24f, 3.55f), new Vector2(1.80f, 3.88f), new Vector2(0.55f, 4.08f),
                new Vector2(0.04f, 4.12f) }, radial);
            for (int ring = 0; ring < 5; ring++)
                steel.Torus(new Vector3(0f, 5.55f + ring * 0.68f, 0f), 2.39f, high ? 0.075f : 0.05f,
                    radial, high ? 14 : 6);
            int rivets = high ? 84 : 20;
            for (int ring = 0; ring < 3; ring++)
                for (int i = 0; i < rivets; i++)
                {
                    float a = i * Mathf.PI * 2f / rivets;
                    steel.Sphere(new Vector3(Mathf.Cos(a) * 2.39f, 5.82f + ring * 1.20f,
                        Mathf.Sin(a) * 2.39f), Vector3.one * 0.052f, high ? 7 : 4, high ? 5 : 3);
                }
            steel.Tube(new Vector3(-1.1f, 1.0f, -2.07f), new Vector3(-1.1f, 8.2f, -2.07f), 0.055f, high ? 14 : 6);
            steel.Tube(new Vector3(-0.55f, 1.0f, -2.07f), new Vector3(-0.55f, 8.2f, -2.07f), 0.055f, high ? 14 : 6);
            int rungs = high ? 26 : 10;
            for (int i = 0; i < rungs; i++)
                steel.Tube(new Vector3(-1.12f, 1.1f + i * 0.27f, -2.08f),
                    new Vector3(-0.53f, 1.1f + i * 0.27f, -2.08f), 0.032f, high ? 10 : 5);
            dark.CylinderY(new Vector3(0f, 9.36f, 0f), 0.72f, 0.12f, high ? 64 : 20, 2);
            accent.Box(new Vector3(0f, 6.4f, -2.405f), new Vector3(0.62f, 0.38f, 0.06f));
            AddPart(root, id, detail, "Tank_Shell", shell, m.body, output);
            AddPart(root, id, detail, "Support_Frame_Ladder_Rings_Rivets", steel, m.trim, output);
            AddPart(root, id, detail, "Roof_Hatch", dark, m.dark, output);
            AddPart(root, id, detail, "Safety_Marker", accent, m.accent, output);
        }

        private static void BuildAntenna(Transform root, bool high, Materials m, List<Renderer> output)
        {
            const string id = "TELECOM"; string detail = high ? "LOD0" : "LOD1";
            MeshBuilder frame = new MeshBuilder(), dish = new MeshBuilder(), panels = new MeshBuilder(), dark = new MeshBuilder();
            int sides = 3; float radius = 0.78f; int levels = high ? 18 : 7;
            Vector3[] basePoints = new Vector3[sides], topPoints = new Vector3[sides];
            for (int i = 0; i < sides; i++)
            {
                float a = i * Mathf.PI * 2f / sides;
                basePoints[i] = new Vector3(Mathf.Cos(a) * radius, 0.15f, Mathf.Sin(a) * radius);
                topPoints[i] = new Vector3(Mathf.Cos(a) * 0.18f, 9.1f, Mathf.Sin(a) * 0.18f);
                frame.Tube(basePoints[i], topPoints[i], 0.055f, high ? 14 : 6);
            }
            for (int level = 0; level < levels; level++)
            {
                float t0 = level / (float)levels, t1 = (level + 1f) / levels;
                for (int i = 0; i < sides; i++)
                {
                    int next = (i + 1) % sides;
                    Vector3 a = Vector3.Lerp(basePoints[i], topPoints[i], t0);
                    Vector3 b = Vector3.Lerp(basePoints[next], topPoints[next], t0);
                    Vector3 c = Vector3.Lerp(basePoints[next], topPoints[next], t1);
                    Vector3 d = Vector3.Lerp(basePoints[i], topPoints[i], t1);
                    frame.Tube(a, c, 0.028f, high ? 10 : 5);
                    frame.Tube(b, d, 0.028f, high ? 10 : 5);
                    frame.Tube(a, b, 0.026f, high ? 10 : 5);
                }
            }
            int dishRings = high ? 72 : 24, dishSegments = high ? 56 : 20;
            dish.ParabolicDish(new Vector3(0f, 6.65f, -0.1f), 1.15f, 0.42f, dishRings, dishSegments);
            dish.Torus(new Vector3(0f, 6.65f, -0.1f), 1.15f, high ? 0.055f : 0.035f, dishSegments * 2, high ? 12 : 6);
            frame.Tube(new Vector3(0f, 6.65f, -0.1f), new Vector3(0f, 6.65f, 1.15f), 0.07f, high ? 20 : 8);
            frame.Tube(new Vector3(0f, 6.65f, 1.15f), new Vector3(0f, 6.65f, 1.62f), 0.035f, high ? 16 : 6);
            int panelsCount = high ? 4 : 2;
            for (int i = 0; i < panelsCount; i++)
            {
                float y = 3.0f + i * 1.05f;
                panels.Box(new Vector3((i % 2 == 0 ? -1f : 1f) * 1.08f, y, 0f), new Vector3(0.12f, 1.0f, 0.72f));
                dark.Box(new Vector3((i % 2 == 0 ? -1f : 1f) * 1.15f, y, -0.37f), new Vector3(0.025f, 0.84f, 0.025f));
            }
            for (int i = 0; i < (high ? 36 : 10); i++)
            {
                float y = 0.45f + (i % 9) * 0.95f;
                float a = i * 2.39996f;
                frame.Sphere(new Vector3(Mathf.Cos(a) * (0.78f - y * 0.06f), y,
                    Mathf.Sin(a) * (0.78f - y * 0.06f)), Vector3.one * 0.055f, high ? 7 : 4, high ? 5 : 3);
            }
            AddPart(root, id, detail, "Lattice_Mast_Brackets_Feed", frame, m.trim, output);
            AddPart(root, id, detail, "Parabolic_Dish_Reflector", dish, m.body, output);
            AddPart(root, id, detail, "Panel_Antennas", panels, m.glass, output);
            AddPart(root, id, detail, "Panel_Detail", dark, m.dark, output);
        }

        private static void BuildBulkhead(Transform root, bool high, Materials m, List<Renderer> output)
        {
            const string id = "BULKHEAD"; string detail = high ? "LOD0" : "LOD1";
            MeshBuilder body = new MeshBuilder(), dark = new MeshBuilder(), trim = new MeshBuilder(), accent = new MeshBuilder();
            body.Box(new Vector3(0f, 1.5f, 0f), new Vector3(3.2f, 3.0f, 3.0f));
            body.Box(new Vector3(0f, 3.02f, 0f), new Vector3(3.5f, 0.16f, 3.3f));
            body.Box(new Vector3(0f, 1.32f, -1.53f), new Vector3(1.32f, 2.48f, 0.13f));
            trim.Box(new Vector3(0f, 1.35f, -1.62f), new Vector3(1.48f, 2.64f, 0.08f));
            trim.Box(new Vector3(0.44f, 1.35f, -1.70f), new Vector3(0.06f, 0.44f, 0.08f));
            trim.Box(new Vector3(-0.53f, 1.35f, -1.70f), new Vector3(0.08f, 0.22f, 0.12f));
            int louvers = high ? 30 : 9;
            for (int i = 0; i < louvers; i++)
            {
                float y = 0.58f + i * (1.58f / Mathf.Max(1, louvers - 1));
                dark.Box(new Vector3(1.63f, y, 0f), new Vector3(0.06f, 0.035f, 1.44f));
            }
            int bolts = high ? 160 : 28;
            for (int i = 0; i < bolts; i++)
            {
                float x = (i % 8) * 0.42f - 1.47f;
                float y = 0.2f + (i / 8) * 0.17f;
                trim.Sphere(new Vector3(x, y, -1.59f), Vector3.one * 0.043f, high ? 7 : 4, high ? 5 : 3);
            }
            for (int side = -1; side <= 1; side += 2)
            {
                trim.Tube(new Vector3(side * 2.15f, 0.2f, -1.4f), new Vector3(side * 2.15f, 1.15f, -1.4f), 0.045f, high ? 14 : 6);
                trim.Tube(new Vector3(side * 2.15f, 1.15f, -1.4f), new Vector3(side * 2.15f, 1.15f, 1.4f), 0.045f, high ? 14 : 6);
                trim.Tube(new Vector3(side * 2.15f, 1.15f, 1.4f), new Vector3(side * 2.15f, 0.2f, 1.4f), 0.045f, high ? 14 : 6);
            }
            accent.Box(new Vector3(0f, 2.65f, -1.56f), new Vector3(0.72f, 0.15f, 0.06f));
            AddPart(root, id, detail, "Reinforced_Structure_Door", body, m.body, output);
            AddPart(root, id, detail, "Door_Frame_Fasteners_Rails", trim, m.trim, output);
            AddPart(root, id, detail, "Vent_Louvers", dark, m.dark, output);
            AddPart(root, id, detail, "Safety_Sign", accent, m.accent, output);
        }

        private static void BuildExhaust(Transform root, bool high, Materials m, List<Renderer> output)
        {
            const string id = "EXHAUST"; string detail = high ? "LOD0" : "LOD1";
            MeshBuilder body = new MeshBuilder(), dark = new MeshBuilder(), trim = new MeshBuilder();
            body.Box(new Vector3(0f, 0.42f, 0f), new Vector3(4.2f, 0.84f, 3.0f));
            int count = high ? 3 : 2, segments = high ? 96 : 24;
            for (int i = 0; i < count; i++)
            {
                float x = (i - (count - 1) * 0.5f) * 1.32f;
                float height = 2.0f + (i % 2) * 0.55f;
                body.CylinderY(new Vector3(x, 0.92f + height * 0.5f, 0f), 0.49f, height, segments, 2);
                dark.CylinderY(new Vector3(x, 0.98f + height, 0f), 0.40f, 0.12f, segments, 2);
                trim.Torus(new Vector3(x, 0.98f + height, 0f), 0.48f, high ? 0.075f : 0.045f, segments, high ? 16 : 7);
                int fins = high ? 24 : 8;
                for (int f = 0; f < fins; f++)
                {
                    float a = f * Mathf.PI * 2f / fins;
                    trim.Box(new Vector3(x + Mathf.Cos(a) * 0.50f, 0.98f + height * 0.55f,
                        Mathf.Sin(a) * 0.50f), new Vector3(0.10f, height * 0.56f, 0.075f),
                        Quaternion.Euler(0f, -a * Mathf.Rad2Deg, 0f));
                }
                if (high)
                    for (int b = 0; b < 24; b++)
                    {
                        float a = b * Mathf.PI * 2f / 24f;
                        trim.Sphere(new Vector3(x + Mathf.Cos(a) * 0.50f, 1.05f, Mathf.Sin(a) * 0.50f),
                            Vector3.one * 0.04f, 6, 4);
                    }
            }
            body.Tube(new Vector3(-2.0f, 0.68f, 1.15f), new Vector3(2.0f, 0.68f, 1.15f), 0.12f, high ? 32 : 10);
            trim.Tube(new Vector3(-1.8f, 0.14f, -1.2f), new Vector3(1.8f, 0.14f, -1.2f), 0.08f, high ? 24 : 8);
            AddPart(root, id, detail, "Exhaust_Housings_Ducts", body, m.body, output);
            AddPart(root, id, detail, "Dark_Outlet_Interiors", dark, m.dark, output);
            AddPart(root, id, detail, "Cooling_Fins_Rims_Fasteners", trim, m.trim, output);
        }

        private sealed class MeshBuilder
        {
            private readonly List<Vector3> vertices = new List<Vector3>(4096);
            private readonly List<Vector3> normals = new List<Vector3>(4096);
            private readonly List<Vector2> uv = new List<Vector2>(4096);
            private readonly List<int> indices = new List<int>(8192);
            public int TriangleCount { get { return indices.Count / 3; } }

            public void Box(Vector3 center, Vector3 size, Quaternion rotation = default(Quaternion))
            {
                if (rotation == default(Quaternion)) rotation = Quaternion.identity;
                Vector3 half = size * 0.5f;
                Vector3[] ns = { Vector3.right, Vector3.left, Vector3.up, Vector3.down, Vector3.forward, Vector3.back };
                Vector3[] us = { Vector3.back, Vector3.forward, Vector3.right, Vector3.right, Vector3.right, Vector3.left };
                Vector3[] vs = { Vector3.up, Vector3.up, Vector3.back, Vector3.forward, Vector3.up, Vector3.up };
                for (int face = 0; face < 6; face++)
                {
                    Vector3 n = ns[face], u = us[face], v = vs[face];
                    Vector3 faceCenter = center + rotation * Vector3.Scale(n, half);
                    Vector3 du = rotation * Vector3.Scale(u, half);
                    Vector3 dv = rotation * Vector3.Scale(v, half);
                    Vector3 normal = rotation * n;
                    AddQuad(faceCenter - du - dv, faceCenter + du - dv, faceCenter + du + dv,
                        faceCenter - du + dv, normal);
                }
            }

            public void Sphere(Vector3 center, Vector3 scale, int longitude, int latitude)
            {
                int start = vertices.Count;
                for (int y = 0; y <= latitude; y++)
                {
                    float v = y / (float)latitude;
                    float phi = v * Mathf.PI;
                    for (int x = 0; x <= longitude; x++)
                    {
                        float u = x / (float)longitude;
                        float theta = u * Mathf.PI * 2f;
                        Vector3 n = new Vector3(Mathf.Sin(phi) * Mathf.Cos(theta), Mathf.Cos(phi), Mathf.Sin(phi) * Mathf.Sin(theta));
                        Vector3 p = center + Vector3.Scale(n, scale * 0.5f);
                        vertices.Add(p); normals.Add(n.normalized); uv.Add(new Vector2(u, v));
                    }
                }
                for (int y = 0; y < latitude; y++) for (int x = 0; x < longitude; x++)
                {
                    int a = start + y * (longitude + 1) + x, b = a + longitude + 1;
                    indices.Add(a); indices.Add(a + 1); indices.Add(b);
                    indices.Add(a + 1); indices.Add(b + 1); indices.Add(b);
                }
            }

            public void CylinderY(Vector3 center, float radius, float height, int segments, int verticalSegments)
            {
                int start = vertices.Count;
                for (int y = 0; y <= verticalSegments; y++)
                    for (int i = 0; i <= segments; i++)
                    {
                        float a = i * Mathf.PI * 2f / segments;
                        Vector3 n = new Vector3(Mathf.Cos(a), 0f, Mathf.Sin(a));
                        vertices.Add(center + new Vector3(n.x * radius, (y / (float)verticalSegments - 0.5f) * height, n.z * radius));
                        normals.Add(n); uv.Add(new Vector2(i / (float)segments, y / (float)verticalSegments));
                    }
                for (int y = 0; y < verticalSegments; y++) for (int i = 0; i < segments; i++)
                {
                    int a = start + y * (segments + 1) + i, b = a + segments + 1;
                    indices.Add(a); indices.Add(b); indices.Add(a + 1);
                    indices.Add(a + 1); indices.Add(b); indices.Add(b + 1);
                }
                AddDisk(center + Vector3.up * (height * 0.5f), radius, segments, true);
                AddDisk(center - Vector3.up * (height * 0.5f), radius, segments, false);
            }

            public void Tube(Vector3 a, Vector3 b, float radius, int segments)
            {
                Vector3 axis = (b - a).normalized;
                if (axis.sqrMagnitude < 0.9f) return;
                Vector3 tangent = Vector3.Cross(axis, Mathf.Abs(Vector3.Dot(axis, Vector3.up)) > 0.94f ? Vector3.right : Vector3.up).normalized;
                Vector3 bitangent = Vector3.Cross(axis, tangent).normalized;
                int start = vertices.Count;
                for (int end = 0; end < 2; end++)
                {
                    Vector3 c = end == 0 ? a : b;
                    for (int i = 0; i <= segments; i++)
                    {
                        float angle = i * Mathf.PI * 2f / segments;
                        Vector3 n = tangent * Mathf.Cos(angle) + bitangent * Mathf.Sin(angle);
                        vertices.Add(c + n * radius); normals.Add(n); uv.Add(new Vector2(i / (float)segments, end));
                    }
                }
                for (int i = 0; i < segments; i++)
                {
                    int p = start + i, q = p + segments + 1;
                    indices.Add(p); indices.Add(p + 1); indices.Add(q);
                    indices.Add(p + 1); indices.Add(q + 1); indices.Add(q);
                }
            }

            public void Torus(Vector3 center, float major, float minor, int radial, int tubular)
            {
                int start = vertices.Count;
                for (int i = 0; i <= radial; i++)
                {
                    float u = i * Mathf.PI * 2f / radial;
                    for (int j = 0; j <= tubular; j++)
                    {
                        float v = j * Mathf.PI * 2f / tubular;
                        Vector3 n = new Vector3(Mathf.Cos(u) * Mathf.Cos(v), Mathf.Sin(v), Mathf.Sin(u) * Mathf.Cos(v));
                        vertices.Add(center + new Vector3((major + minor * Mathf.Cos(v)) * Mathf.Cos(u),
                            minor * Mathf.Sin(v), (major + minor * Mathf.Cos(v)) * Mathf.Sin(u)));
                        normals.Add(n.normalized); uv.Add(new Vector2(i / (float)radial, j / (float)tubular));
                    }
                }
                for (int i = 0; i < radial; i++) for (int j = 0; j < tubular; j++)
                {
                    int a = start + i * (tubular + 1) + j, b = a + tubular + 1;
                    indices.Add(a); indices.Add(a + 1); indices.Add(b);
                    indices.Add(a + 1); indices.Add(b + 1); indices.Add(b);
                }
            }

            public void Lathe(Vector3 center, Vector2[] profile, int segments)
            {
                int start = vertices.Count;
                for (int r = 0; r < profile.Length; r++) for (int i = 0; i <= segments; i++)
                {
                    float a = i * Mathf.PI * 2f / segments;
                    vertices.Add(center + new Vector3(Mathf.Cos(a) * profile[r].x, profile[r].y, Mathf.Sin(a) * profile[r].x));
                    normals.Add(new Vector3(Mathf.Cos(a), 0.12f, Mathf.Sin(a)).normalized);
                    uv.Add(new Vector2(i / (float)segments, r / (float)(profile.Length - 1)));
                }
                for (int r = 0; r < profile.Length - 1; r++) for (int i = 0; i < segments; i++)
                {
                    int a = start + r * (segments + 1) + i, b = a + segments + 1;
                    indices.Add(a); indices.Add(b); indices.Add(a + 1);
                    indices.Add(a + 1); indices.Add(b); indices.Add(b + 1);
                }
            }

            public void ParabolicDish(Vector3 center, float radius, float depth, int radialRings, int segments)
            {
                int start = vertices.Count;
                for (int r = 0; r <= radialRings; r++)
                {
                    float t = r / (float)radialRings;
                    for (int i = 0; i <= segments; i++)
                    {
                        float a = i * Mathf.PI * 2f / segments;
                        float x = Mathf.Cos(a) * radius * t, y = Mathf.Sin(a) * radius * t;
                        vertices.Add(center + new Vector3(x, y, -depth * (1f - t * t)));
                        normals.Add(new Vector3(x * depth * 2f / (radius * radius), y * depth * 2f / (radius * radius), 1f).normalized);
                        uv.Add(new Vector2((x / radius + 1f) * 0.5f, (y / radius + 1f) * 0.5f));
                    }
                }
                for (int r = 0; r < radialRings; r++) for (int i = 0; i < segments; i++)
                {
                    int a = start + r * (segments + 1) + i, b = a + segments + 1;
                    indices.Add(a); indices.Add(b); indices.Add(a + 1);
                    indices.Add(a + 1); indices.Add(b); indices.Add(b + 1);
                }
            }

            private void AddDisk(Vector3 center, float radius, int segments, bool up)
            {
                int c = vertices.Count; vertices.Add(center); normals.Add(up ? Vector3.up : Vector3.down); uv.Add(new Vector2(0.5f, 0.5f));
                int ring = vertices.Count;
                for (int i = 0; i <= segments; i++)
                {
                    float a = i * Mathf.PI * 2f / segments;
                    vertices.Add(center + new Vector3(Mathf.Cos(a) * radius, 0f, Mathf.Sin(a) * radius));
                    normals.Add(up ? Vector3.up : Vector3.down); uv.Add(new Vector2(0.5f + Mathf.Cos(a) * 0.5f, 0.5f + Mathf.Sin(a) * 0.5f));
                }
                for (int i = 0; i < segments; i++)
                {
                    if (up) { indices.Add(c); indices.Add(ring + i + 1); indices.Add(ring + i); }
                    else { indices.Add(c); indices.Add(ring + i); indices.Add(ring + i + 1); }
                }
            }

            private void AddQuad(Vector3 a, Vector3 b, Vector3 c, Vector3 d, Vector3 normal)
            {
                int start = vertices.Count;
                vertices.Add(a); vertices.Add(b); vertices.Add(c); vertices.Add(d);
                for (int i = 0; i < 4; i++) normals.Add(normal);
                uv.Add(new Vector2(0f, 0f)); uv.Add(new Vector2(1f, 0f));
                uv.Add(new Vector2(1f, 1f)); uv.Add(new Vector2(0f, 1f));
                indices.Add(start); indices.Add(start + 1); indices.Add(start + 2);
                indices.Add(start); indices.Add(start + 2); indices.Add(start + 3);
            }

            public Mesh Build(string name)
            {
                if (vertices.Count > 65000) throw new InvalidOperationException(name + " exceeds the 16-bit mobile mesh vertex budget.");
                if (vertices.Count != normals.Count || vertices.Count != uv.Count || indices.Count % 3 != 0)
                    throw new InvalidOperationException(name + " has inconsistent vertex/normal/UV/index data.");
                for (int i = 0; i < vertices.Count; i++)
                    if (float.IsNaN(vertices[i].x) || float.IsNaN(vertices[i].y) || float.IsNaN(vertices[i].z) ||
                        float.IsInfinity(vertices[i].x) || float.IsInfinity(vertices[i].y) || float.IsInfinity(vertices[i].z))
                        throw new InvalidOperationException(name + " contains a non-finite vertex at index " + i + ".");
                Mesh mesh = new Mesh { name = name, indexFormat = UnityEngine.Rendering.IndexFormat.UInt16 };
                mesh.SetVertices(vertices); mesh.SetNormals(normals); mesh.SetUVs(0, uv); mesh.SetTriangles(indices, 0);
                mesh.RecalculateBounds();
                return mesh;
            }
        }
    }
}
#endif
