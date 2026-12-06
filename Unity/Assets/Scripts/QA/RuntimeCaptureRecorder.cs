using System;
using System.Collections;
using System.IO;
using System.Text;
using UnityEngine;

namespace Invincible.QA
{
    /// <summary>
    /// Opt-in runtime frame recorder for genuine Unity player captures.
    /// Enable with -invincible-capture; normal gameplay has no recorder overhead.
    /// </summary>
    public sealed class RuntimeCaptureRecorder : MonoBehaviour
    {
        private const int DefaultFramesPerSecond = 30;
        private const int MaximumCaptureSeconds = 60;

        [RuntimeInitializeOnLoadMethod(RuntimeInitializeLoadType.AfterSceneLoad)]
        private static void Bootstrap()
        {
            string[] args = Environment.GetCommandLineArgs();
            bool enabled = false;
            for (int i = 0; i < args.Length; i++)
            {
                if (args[i] == "-invincible-capture")
                {
                    enabled = true;
                    break;
                }
            }

            if (!enabled)
                return;

            GameObject host = new GameObject("InvincibleRuntimeCapture");
            DontDestroyOnLoad(host);
            host.AddComponent<RuntimeCaptureRecorder>();
        }

        private IEnumerator Start()
        {
            Application.targetFrameRate = DefaultFramesPerSecond;
            QualitySettings.vSyncCount = 0;

            string outputDirectory = GetArgument("-invincible-capture-dir=", Path.Combine(Application.persistentDataPath, "Captures"));
            int durationSeconds = Mathf.Clamp(ParseIntArgument("-invincible-capture-seconds=", 12), 1, MaximumCaptureSeconds);
            int frameRate = DefaultFramesPerSecond;

            try
            {
                Directory.CreateDirectory(outputDirectory);
            }
            catch (Exception exception)
            {
                Debug.LogError("INVINCIBLE_CAPTURE_ERROR=OUTPUT_DIRECTORY " + exception);
                Application.Quit(2);
                yield break;
            }

            // Allow scene startup, shader warmup and camera rig initialization to settle.
            yield return new WaitForSecondsRealtime(2f);

            Camera captureCamera = null;
            float cameraWaitDeadline = Time.realtimeSinceStartup + 15f;
            while (captureCamera == null && Time.realtimeSinceStartup < cameraWaitDeadline)
            {
                captureCamera = Camera.main;
                if (captureCamera == null)
                    captureCamera = FindFirstObjectByType<Camera>();
                if (captureCamera == null)
                    yield return null;
            }

            if (captureCamera == null)
            {
                Debug.LogError("INVINCIBLE_CAPTURE_ERROR=NO_GAME_CAMERA");
                WriteMetadata(outputDirectory, 0, 0, 0, "failed_no_camera");
                Application.Quit(2);
                yield break;
            }

            int width = Mathf.Max(1, Screen.width);
            int height = Mathf.Max(1, Screen.height);
            int frameCount = durationSeconds * frameRate;
            Texture2D frame = new Texture2D(width, height, TextureFormat.RGB24, false, false);
            Rect readRect = new Rect(0, 0, width, height);
            Debug.Log("INVINCIBLE_CAPTURE_STARTED=" + width + "x" + height + "@" + frameRate);

            for (int index = 0; index < frameCount; index++)
            {
                yield return new WaitForEndOfFrame();
                try
                {
                    RenderTexture previous = RenderTexture.active;
                    RenderTexture.active = null;
                    frame.ReadPixels(readRect, 0, 0, false);
                    frame.Apply(false, false);
                    byte[] png = frame.EncodeToPNG();
                    string framePath = Path.Combine(outputDirectory, "frame_" + index.ToString("D5") + ".png");
                    File.WriteAllBytes(framePath, png);
                    RenderTexture.active = previous;
                }
                catch (Exception exception)
                {
                    Debug.LogError("INVINCIBLE_CAPTURE_ERROR=FRAME_" + index + " " + exception);
                    Destroy(frame);
                    WriteMetadata(outputDirectory, index, width, height, "failed_frame_write");
                    Application.Quit(2);
                    yield break;
                }

                yield return null;
            }

            Destroy(frame);
            WriteMetadata(outputDirectory, frameCount, width, height, "complete");
            Debug.Log("INVINCIBLE_CAPTURE_COMPLETE=" + frameCount);
            Application.Quit(0);
        }

        private static string GetArgument(string prefix, string fallback)
        {
            string[] args = Environment.GetCommandLineArgs();
            for (int i = 0; i < args.Length; i++)
            {
                if (args[i].StartsWith(prefix, StringComparison.Ordinal))
                    return args[i].Substring(prefix.Length);
            }
            return fallback;
        }

        private static int ParseIntArgument(string prefix, int fallback)
        {
            string value = GetArgument(prefix, fallback.ToString());
            int parsed;
            return int.TryParse(value, out parsed) ? parsed : fallback;
        }

        private static void WriteMetadata(string directory, int frames, int width, int height, string status)
        {
            string json = "{\n" +
                "  \"status\": \"" + status + "\",\n" +
                "  \"frames\": " + frames + ",\n" +
                "  \"width\": " + width + ",\n" +
                "  \"height\": " + height + ",\n" +
                "  \"fps\": " + DefaultFramesPerSecond + "\n" +
                "}\n";
            File.WriteAllText(Path.Combine(directory, "capture-metadata.json"), json, Encoding.UTF8);
        }
    }
}
