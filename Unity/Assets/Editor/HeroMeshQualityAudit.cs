#if UNITY_EDITOR
using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Linq;
using System.Text;
using UnityEditor;
using UnityEditor.Build;
using UnityEditor.Build.Reporting;
using UnityEditor.SceneManagement;
using UnityEngine;
using UnityEngine.SceneManagement;

namespace Invincible.EditorTools
{
    /// <summary>
    /// Produces objective mesh/skin diagnostics and six real renders of the imported hero.
    /// It is a review gate, not an automatic model upgrade or a substitute for art approval.
    /// </summary>
    internal static class HeroMeshQualityAudit
    {
        private const string HeroPath = "Assets/Art/Characters/InvincibleHero.glb";
        private const string OutputRoot = "Artifacts/Invincible/character-review";
        private const int TargetBodyTriangles = 70000;
        private const int ReviewResolution = 1024;

        private struct MeshRecord
        {
            public string renderer;
            public string mesh;
            public int vertices;
            public int triangles;
            public int bones;
            public int weightedVertices;
            public int invalidWeights;
            public bool skinned;
        }

        [MenuItem("Tools/Invincible/Run Hero Mesh Quality & Six-View Audit")]
        internal static void Run()
        {
            GameObject prefab = AssetDatabase.LoadAssetAtPath<GameObject>(HeroPath);
            if (prefab == null)
                throw new InvalidOperationException("Imported hero GLB is missing: " + HeroPath);

            Directory.CreateDirectory(OutputRoot);
            List<MeshRecord> records = CollectMeshRecords(prefab);
            if (records.Count == 0)
                throw new InvalidOperationException("Hero contains no readable MeshFilter or SkinnedMeshRenderer meshes.");

            WriteMeshReport(records);
            RenderReviewViews(prefab);
            int largestSkinnedMesh = records.Where(r => r.skinned).Select(r => r.triangles).DefaultIfEmpty(0).Max();
            string gate = largestSkinnedMesh >= TargetBodyTriangles ? "LARGEST_SKINNED_MESH_TARGET_MET_REVIEW_REQUIRED" : "LARGEST_SKINNED_MESH_BELOW_70K_TARGET";
            Debug.Log("INVINCIBLE_HERO_MESH_AUDIT=COMPLETE | LARGEST_SKINNED_MESH_TRIANGLES=" + largestSkinnedMesh +
                      " | TARGET=" + TargetBodyTriangles + " | GATE=" + gate +
                      " | VIEWS=" + ReviewViews.Length + " | OUTPUT=" + Path.GetFullPath(OutputRoot));
        }

        private static readonly string[] ReviewViews =
        {
            "CHARACTER_00_FRONT",
            "CHARACTER_01_THREE_QUARTER",
            "CHARACTER_02_FLIGHT_SILHOUETTE",
            "CHARACTER_03_COMBAT_GUARD",
            "CHARACTER_04_MATERIAL_CLOSEUP",
            "CHARACTER_05_LOD_DISTANCE"
        };

        private static List<MeshRecord> CollectMeshRecords(GameObject prefab)
        {
            var records = new List<MeshRecord>();
            foreach (SkinnedMeshRenderer renderer in prefab.GetComponentsInChildren<SkinnedMeshRenderer>(true))
            {
                Mesh mesh = renderer.sharedMesh;
                if (mesh == null) continue;
                MeshRecord record = Inspect(mesh, renderer.name, renderer.bones == null ? 0 : renderer.bones.Length, true);
                records.Add(record);
            }
            foreach (MeshFilter filter in prefab.GetComponentsInChildren<MeshFilter>(true))
            {
                Mesh mesh = filter.sharedMesh;
                if (mesh == null) continue;
                if (filter.GetComponent<SkinnedMeshRenderer>() != null) continue;
                records.Add(Inspect(mesh, filter.name, 0, false));
            }
            return records;
        }

        private static MeshRecord Inspect(Mesh mesh, string rendererName, int boneCount, bool skinned)
        {
            MeshRecord record = new MeshRecord
            {
                renderer = rendererName,
                mesh = mesh.name,
                vertices = mesh.vertexCount,
                triangles = CountTriangles(mesh),
                bones = boneCount,
                skinned = skinned
            };

            if (skinned)
            {
                BoneWeight[] weights = mesh.boneWeights;
                for (int i = 0; i < weights.Length; i++)
                {
                    BoneWeight w = weights[i];
                    float total = w.weight0 + w.weight1 + w.weight2 + w.weight3;
                    if (total > 0.0001f) record.weightedVertices++;
                    if (Invalid(w.boneIndex0, w.weight0, boneCount) ||
                        Invalid(w.boneIndex1, w.weight1, boneCount) ||
                        Invalid(w.boneIndex2, w.weight2, boneCount) ||
                        Invalid(w.boneIndex3, w.weight3, boneCount))
                        record.invalidWeights++;
                }
            }
            return record;
        }

        private static bool Invalid(int index, float weight, int boneCount)
        {
            return weight > 0.0001f && (index < 0 || index >= boneCount);
        }

        private static int CountTriangles(Mesh mesh)
        {
            int count = 0;
            for (int i = 0; i < mesh.subMeshCount; i++)
                if (mesh.GetTopology(i) == MeshTopology.Triangles)
                    count += (int)mesh.GetIndexCount(i) / 3;
            return count;
        }

        private static void WriteMeshReport(List<MeshRecord> records)
        {
            int skinnedTriangles = records.Where(r => r.skinned).Sum(r => r.triangles);
            int largestSkinnedMesh = records.Where(r => r.skinned).Select(r => r.triangles).DefaultIfEmpty(0).Max();
            int totalTriangles = records.Sum(r => r.triangles);
            int invalidWeights = records.Sum(r => r.invalidWeights);
            int weightedVertices = records.Where(r => r.skinned).Sum(r => r.weightedVertices);
            var csv = new StringBuilder();
            csv.AppendLine("renderer,mesh,skinned,vertices,triangles,bones,weighted_vertices,invalid_weight_indices");
            foreach (MeshRecord r in records)
                csv.Append(Escape(r.renderer)).Append(',')
                    .Append(Escape(r.mesh)).Append(',')
                    .Append(r.skinned ? "true" : "false").Append(',')
                    .Append(r.vertices).Append(',')
                    .Append(r.triangles).Append(',')
                    .Append(r.bones).Append(',')
                    .Append(r.weightedVertices).Append(',')
                    .Append(r.invalidWeights).AppendLine();

            File.WriteAllText(Path.Combine(OutputRoot, "hero-mesh-quality.csv"), csv.ToString(), new UTF8Encoding(false));
            string summary = "hero_path=" + HeroPath + "\n" +
                             "skinned_triangles=" + skinnedTriangles + "\n" +
                             "all_rendered_triangles=" + totalTriangles + "\n" +
                             "largest_skinned_mesh_triangles=" + largestSkinnedMesh + "\n" +
                             "target_largest_skinned_mesh_triangles=" + TargetBodyTriangles + "\n" +
                             "largest_mesh_triangle_gate=" + (largestSkinnedMesh >= TargetBodyTriangles ? "MET" : "NOT_MET") + "\n" +
                             "weighted_vertices=" + weightedVertices + "\n" +
                             "invalid_weight_indices=" + invalidWeights + "\n" +
                             "mesh_count=" + records.Count + "\n" +
                             "visual_approval=REQUIRES_MANUAL_REVIEW_OF_SIX_RENDERED_VIEWS\n";
            File.WriteAllText(Path.Combine(OutputRoot, "hero-mesh-quality-summary.txt"), summary, new UTF8Encoding(false));
        }

        private static void RenderReviewViews(GameObject prefab)
        {
            Scene preview = EditorSceneManager.NewPreviewScene();
            GameObject instance = null;
            RenderTexture target = new RenderTexture(ReviewResolution, ReviewResolution, 24, RenderTextureFormat.ARGB32);
            Texture2D image = new Texture2D(ReviewResolution, ReviewResolution, TextureFormat.RGB24, false);
            try
            {
                instance = (GameObject)PrefabUtility.InstantiatePrefab(prefab, preview);
                Bounds bounds = CalculateBounds(instance);
                if (bounds.size.sqrMagnitude < 0.0001f)
                    throw new InvalidOperationException("Hero renderers have empty or invalid combined bounds.");

                GameObject lightObject = new GameObject("Review Key Light");
                SceneManager.MoveGameObjectToScene(lightObject, preview);
                Light key = lightObject.AddComponent<Light>();
                key.type = LightType.Directional;
                key.intensity = 1.25f;
                key.color = new Color(1f, 0.91f, 0.82f);
                lightObject.transform.rotation = Quaternion.Euler(32f, -28f, 0f);

                GameObject fillObject = new GameObject("Review Fill Light");
                SceneManager.MoveGameObjectToScene(fillObject, preview);
                Light fill = fillObject.AddComponent<Light>();
                fill.type = LightType.Directional;
                fill.intensity = 0.45f;
                fill.color = new Color(0.45f, 0.62f, 1f);
                fillObject.transform.rotation = Quaternion.Euler(18f, 145f, 0f);

                GameObject cameraObject = new GameObject("Review Camera");
                SceneManager.MoveGameObjectToScene(cameraObject, preview);
                Camera camera = cameraObject.AddComponent<Camera>();
                camera.enabled = false;
                camera.fieldOfView = 34f;
                camera.nearClipPlane = 0.01f;
                camera.farClipPlane = Mathf.Max(100f, bounds.size.magnitude * 20f);
                camera.clearFlags = CameraClearFlags.SolidColor;
                camera.backgroundColor = new Color(0.055f, 0.065f, 0.085f, 1f);
                camera.targetTexture = target;

                Vector3 center = bounds.center;
                float height = Mathf.Max(bounds.size.y, 0.5f);
                float distance = height * 2.65f;
                Vector3[] offsets =
                {
                    new Vector3(0f, 0f, -distance),
                    new Vector3(-distance * 0.72f, height * 0.04f, -distance * 0.72f),
                    new Vector3(distance * 0.95f, height * 0.12f, distance * 0.95f),
                    new Vector3(-distance * 0.86f, height * 0.08f, -distance * 0.52f),
                    new Vector3(-distance * 0.24f, height * 0.27f, -distance * 0.56f),
                    new Vector3(0f, height * 0.08f, -distance * 5.2f)
                };
                float[] fovs = { 34f, 34f, 30f, 34f, 24f, 34f };
                for (int i = 0; i < ReviewViews.Length; i++)
                {
                    Vector3 focus = center;
                    if (i == 4) focus.y = bounds.max.y - height * 0.19f;
                    camera.fieldOfView = fovs[i];
                    camera.transform.position = focus + offsets[i];
                    camera.transform.rotation = Quaternion.LookRotation(focus - camera.transform.position, Vector3.up);
                    camera.Render();
                    RenderTexture.active = target;
                    image.ReadPixels(new Rect(0, 0, ReviewResolution, ReviewResolution), 0, 0, false);
                    image.Apply(false, false);
                    File.WriteAllBytes(Path.Combine(OutputRoot, ReviewViews[i] + ".png"), image.EncodeToPNG());
                }
            }
            finally
            {
                RenderTexture.active = null;
                if (instance != null) UnityEngine.Object.DestroyImmediate(instance);
                EditorSceneManager.ClosePreviewScene(preview);
                target.Release();
                UnityEngine.Object.DestroyImmediate(target);
                UnityEngine.Object.DestroyImmediate(image);
            }
        }

        private static Bounds CalculateBounds(GameObject root)
        {
            Renderer[] renderers = root.GetComponentsInChildren<Renderer>(true);
            if (renderers.Length == 0) return new Bounds(root.transform.position, Vector3.zero);
            Bounds bounds = renderers[0].bounds;
            for (int i = 1; i < renderers.Length; i++) bounds.Encapsulate(renderers[i].bounds);
            return bounds;
        }

        private static string Escape(string value)
        {
            return "\"" + (value ?? string.Empty).Replace("\"", "\"\"").Replace("\r", " ").Replace("\n", " ") + "\"";
        }
    }

    public sealed class HeroMeshQualityBuildAudit : IPreprocessBuildWithReport
    {
        public int callbackOrder { get { return -900; } }

        public void OnPreprocessBuild(BuildReport report)
        {
            HeroMeshQualityAudit.Run();
        }
    }
}
#endif
