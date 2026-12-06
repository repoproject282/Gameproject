#if UNITY_EDITOR
using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Text;
using UnityEditor;
using UnityEditor.Build;
using UnityEditor.Build.Reporting;
using UnityEngine;

namespace Invincible.EditorTools
{
    /// <summary>
    /// Audits the existing CC0 animation library against the imported hero rig.
    /// It deliberately does not assign or play clips: mismatched rest poses must be reviewed first.
    /// </summary>
    internal static class HeroAnimationRetargetAudit
    {
        private const string HeroPath = "Assets/Art/Characters/InvincibleHero.glb";
        private const string LibraryPath = "Assets/Art/Animations/QuaterniusUniversalAnimationLibrary.glb";
        private const string ReportPath = "Artifacts/Invincible/hero-animation-retarget-audit.csv";

        [MenuItem("Tools/Invincible/Run Hero Animation Retarget Audit")]
        internal static void Run()
        {
            GameObject hero = AssetDatabase.LoadAssetAtPath<GameObject>(HeroPath);
            GameObject library = AssetDatabase.LoadAssetAtPath<GameObject>(LibraryPath);
            if (hero == null || library == null)
                throw new InvalidOperationException("Hero or animation GLB has not imported. Check glTFast importer errors first.");

            Dictionary<string, Transform> targetByPath = BuildPathMap(hero.transform);
            Dictionary<string, List<Transform>> targetByName = BuildNameMap(hero.transform);
            Dictionary<string, Transform> sourceByPath = BuildPathMap(library.transform);
            UnityEngine.Object[] assets = AssetDatabase.LoadAllAssetsAtPath(LibraryPath);
            AnimationClip[] clips = assets.OfType<AnimationClip>().Where(c => c != null && !string.IsNullOrEmpty(c.name)).ToArray();
            if (clips.Length == 0)
                throw new InvalidOperationException("No AnimationClip assets were imported from the animation library GLB.");

            var csv = new StringBuilder();
            csv.AppendLine("clip,curve_bindings,unique_transform_paths,matched_paths,coverage_percent,rest_pose_pairs,mean_rest_pose_delta_degrees,max_rest_pose_delta_degrees,notes");
            foreach (AnimationClip clip in clips.OrderBy(c => c.name, StringComparer.Ordinal))
            {
                EditorCurveBinding[] bindings = AnimationUtility.GetCurveBindings(clip);
                string[] paths = bindings.Where(b => b.type == typeof(Transform))
                    .Select(b => b.path).Where(p => !string.IsNullOrEmpty(p)).Distinct().ToArray();
                int matched = 0, posePairs = 0;
                float poseSum = 0f, poseMax = 0f;
                foreach (string path in paths)
                {
                    Transform target = null;
                    if (!targetByPath.TryGetValue(path, out target))
                    {
                        string leaf = Leaf(path);
                        List<Transform> candidates;
                        if (targetByName.TryGetValue(leaf, out candidates) && candidates.Count == 1)
                            target = candidates[0];
                    }
                    if (target == null) continue;
                    matched++;
                    Transform source;
                    if (sourceByPath.TryGetValue(path, out source))
                    {
                        float delta = Quaternion.Angle(source.localRotation, target.localRotation);
                        poseSum += delta;
                        poseMax = Mathf.Max(poseMax, delta);
                        posePairs++;
                    }
                }

                float coverage = paths.Length == 0 ? 0f : 100f * matched / paths.Length;
                string notes = paths.Length == 0 ? "no_transform_curves" :
                    coverage < 65f ? "low_bone_path_coverage_review_mapping" :
                    posePairs > 0 && poseMax > 35f ? "large_rest_pose_delta_do_not_enable_blindly" :
                    "candidate_only_visual_validation_required";
                csv.Append(Escape(clip.name)).Append(',')
                    .Append(bindings.Length).Append(',')
                    .Append(paths.Length).Append(',')
                    .Append(matched).Append(',')
                    .Append(coverage.ToString("0.0", System.Globalization.CultureInfo.InvariantCulture)).Append(',')
                    .Append(posePairs).Append(',')
                    .Append((posePairs == 0 ? 0f : poseSum / posePairs).ToString("0.0", System.Globalization.CultureInfo.InvariantCulture)).Append(',')
                    .Append(poseMax.ToString("0.0", System.Globalization.CultureInfo.InvariantCulture)).Append(',')
                    .AppendLine(Escape(notes));
            }

            string fullPath = Path.GetFullPath(ReportPath);
            Directory.CreateDirectory(Path.GetDirectoryName(fullPath));
            File.WriteAllText(fullPath, csv.ToString(), new UTF8Encoding(false));
            Debug.Log("INVINCIBLE_HERO_ANIMATION_AUDIT=COMPLETE | CLIPS=" + clips.Length +
                      " | REPORT=" + fullPath + " | No clips were assigned or enabled.");
        }

        private static Dictionary<string, Transform> BuildPathMap(Transform root)
        {
            var result = new Dictionary<string, Transform>(StringComparer.Ordinal);
            foreach (Transform item in root.GetComponentsInChildren<Transform>(true))
                result[AnimationUtility.CalculateTransformPath(item, root)] = item;
            return result;
        }

        private static Dictionary<string, List<Transform>> BuildNameMap(Transform root)
        {
            var result = new Dictionary<string, List<Transform>>(StringComparer.Ordinal);
            foreach (Transform item in root.GetComponentsInChildren<Transform>(true))
            {
                List<Transform> values;
                if (!result.TryGetValue(item.name, out values))
                    result[item.name] = values = new List<Transform>();
                values.Add(item);
            }
            return result;
        }

        private static string Leaf(string path)
        {
            int index = path.LastIndexOf('/');
            return index < 0 ? path : path.Substring(index + 1);
        }

        private static string Escape(string value)
        {
            return "\"" + (value ?? string.Empty).Replace("\"", "\"\"").Replace("\r", " ").Replace("\n", " ") + "\"";
        }
    }

    /// <summary>
    /// Executes the rig audit during every licensed player build, after Unity has imported
    /// the GLB assets. The report is uploaded separately from the player binaries.
    /// </summary>
    internal sealed class HeroAnimationRetargetBuildAudit : IPreprocessBuildWithReport
    {
        public int callbackOrder { get { return -1000; } }

        public void OnPreprocessBuild(BuildReport report)
        {
            HeroAnimationRetargetAudit.Run();
        }
    }
}
#endif
