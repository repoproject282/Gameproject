using System;
using System.Collections.Generic;
using UnityEngine;
#if UNITY_EDITOR
using System.IO;
using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine.SceneManagement;
#endif

namespace Invincible
{
    [DisallowMultipleComponent, RequireComponent(typeof(CharacterController))]
    public sealed class InvincibleFlightController : MonoBehaviour
    {
        public Transform cameraTransform;
        public Transform visualRoot;
        public float walkSpeed = 8.5f, flightCruiseSpeed = 28f, flightBoostSpeed = 68f;
        private CharacterController body;
        private Vector3 velocity;
        private float yaw, pitch = 12f, cameraDistance = 7.2f, bank;
        private bool flying, flightButton, boostHeld, mouseCaptured;
        private Vector2 moveInput;
        private int moveTouch = -1, lookTouch = -1;
        private Vector2 moveTouchStart;

        public bool IsFlying { get { return flying; } }
        public float CurrentSpeed { get { return velocity.magnitude; } }

        private void Awake()
        {
            Application.targetFrameRate = 60;
            QualitySettings.vSyncCount = 0;
            body = GetComponent<CharacterController>();
            if (cameraTransform == null && Camera.main != null) cameraTransform = Camera.main.transform;
            yaw = transform.eulerAngles.y;
        }

        private void Update()
        {
            float dt = Mathf.Min(Time.deltaTime, 0.05f);
            ReadInput();
            if (Input.GetKeyDown(KeyCode.F) || flightButton)
            {
                flying = !flying;
                flightButton = false;
                if (flying && velocity.y < 2f) velocity.y = 2f;
            }

            Vector3 forward = cameraTransform != null ? cameraTransform.forward : transform.forward;
            Vector3 right = cameraTransform != null ? cameraTransform.right : transform.right;
            Vector3 wish = forward * moveInput.y + right * moveInput.x;
            bool boost = boostHeld || Input.GetKey(KeyCode.LeftShift) || Input.GetKey(KeyCode.RightShift);
            if (flying)
            {
                if (Input.GetKey(KeyCode.Space) || Input.GetKey(KeyCode.E)) wish.y += 1f;
                if (Input.GetKey(KeyCode.LeftControl) || Input.GetKey(KeyCode.Q)) wish.y -= 1f;
                if (wish.sqrMagnitude > 1f) wish.Normalize();
                Vector3 target = wish.sqrMagnitude > 0.001f ? wish * (boost ? flightBoostSpeed : flightCruiseSpeed) : velocity * 0.94f;
                velocity = Vector3.MoveTowards(velocity, target, 24f * (boost ? 1.55f : 1f) * dt);
                if (wish.sqrMagnitude > 0.01f)
                    transform.rotation = Quaternion.Slerp(transform.rotation, Quaternion.LookRotation(wish.normalized, Vector3.up), 5.5f * dt);
            }
            else
            {
                wish.y = 0f;
                if (wish.sqrMagnitude > 1f) wish.Normalize();
                Vector3 horizontal = Vector3.MoveTowards(new Vector3(velocity.x, 0f, velocity.z), wish * walkSpeed, 28f * dt);
                velocity.x = horizontal.x; velocity.z = horizontal.z;
                if (body.isGrounded)
                {
                    if (velocity.y < 0f) velocity.y = -1.5f;
                    if (Input.GetKeyDown(KeyCode.Space)) velocity.y = 8.5f;
                }
                else velocity.y -= 24f * dt;
                if (horizontal.sqrMagnitude > 0.35f)
                    transform.rotation = Quaternion.Slerp(transform.rotation, Quaternion.LookRotation(horizontal.normalized, Vector3.up), 12f * dt);
            }
            body.Move(velocity * dt);
            float targetBank = flying ? -moveInput.x * 22f : -moveInput.x * 5f;
            bank = Mathf.Lerp(bank, targetBank, 1f - Mathf.Exp(-8f * dt));
            if (visualRoot != null)
                visualRoot.localRotation = Quaternion.Slerp(visualRoot.localRotation, Quaternion.Euler(flying ? -7f : 0f, 0f, bank), 1f - Mathf.Exp(-8f * dt));
            if (Camera.main != null)
                Camera.main.fieldOfView = Mathf.Lerp(70f, 88f, flying ? Mathf.InverseLerp(0f, flightBoostSpeed, velocity.magnitude) : 0f);
        }

        private void LateUpdate()
        {
            if (cameraTransform == null) return;
            Quaternion orbit = Quaternion.Euler(pitch, yaw, 0f);
            Vector3 target = transform.position + Vector3.up * 2.1f;
            Vector3 desired = target + orbit * (Vector3.back * cameraDistance);
            cameraTransform.position = Vector3.Lerp(cameraTransform.position, desired, 1f - Mathf.Exp(-9f * Time.deltaTime));
            cameraTransform.rotation = Quaternion.LookRotation((target + transform.forward * 2.2f - cameraTransform.position).normalized, Vector3.up);
        }

        private void ReadInput()
        {
            float x = Input.GetAxisRaw("Horizontal"), y = Input.GetAxisRaw("Vertical");
            if (Mathf.Abs(x) + Mathf.Abs(y) > 0.05f) moveInput = Vector2.ClampMagnitude(new Vector2(x, y), 1f);
            else if (!Application.isMobilePlatform) moveInput = Vector2.zero;
            if (Input.GetMouseButtonDown(1)) { mouseCaptured = true; Cursor.lockState = CursorLockMode.Locked; }
            if (Input.GetKeyDown(KeyCode.Escape)) { mouseCaptured = false; Cursor.lockState = CursorLockMode.None; }
            if (mouseCaptured)
            {
                yaw += Input.GetAxis("Mouse X") * 2.4f;
                pitch = Mathf.Clamp(pitch - Input.GetAxis("Mouse Y") * 1.8f, -12f, 48f);
            }
            cameraDistance = Mathf.Clamp(cameraDistance - Input.GetAxis("Mouse ScrollWheel") * 3f, 4.5f, 11f);
            if (!Application.isMobilePlatform) return;
            for (int i = 0; i < Input.touchCount; i++)
            {
                Touch touch = Input.GetTouch(i);
                if (touch.phase == TouchPhase.Began)
                {
                    if (touch.position.x < Screen.width * 0.48f && moveTouch < 0) { moveTouch = touch.fingerId; moveTouchStart = touch.position; }
                    else if (touch.position.x >= Screen.width * 0.48f && lookTouch < 0) lookTouch = touch.fingerId;
                }
                if (touch.fingerId == moveTouch)
                {
                    moveInput = Vector2.ClampMagnitude((touch.position - moveTouchStart) / 105f, 1f);
                    if (touch.phase == TouchPhase.Ended || touch.phase == TouchPhase.Canceled) { moveTouch = -1; moveInput = Vector2.zero; }
                }
                if (touch.fingerId == lookTouch)
                {
                    if (touch.phase == TouchPhase.Moved) { yaw += touch.deltaPosition.x * 0.12f; pitch = Mathf.Clamp(pitch - touch.deltaPosition.y * 0.1f, -12f, 48f); }
                    if (touch.phase == TouchPhase.Ended || touch.phase == TouchPhase.Canceled) lookTouch = -1;
                }
            }
        }

        private void OnGUI()
        {
            if (!Application.isMobilePlatform) return;
            const int w = 150, h = 58;
            if (GUI.Button(new Rect(Screen.width - w - 22, Screen.height - h * 2 - 32, w, h), flying ? "LAND" : "FLIGHT")) flightButton = true;
            boostHeld = GUI.RepeatButton(new Rect(Screen.width - w - 22, Screen.height - h - 18, w, h), "BOOST");
            GUI.Label(new Rect(18, 18, 300, 34), flying ? "FLIGHT MODE  •  SWIPE TO STEER" : "GROUND MODE  •  SWIPE TO STEER");
        }
    }

#if UNITY_EDITOR
    [InitializeOnLoad]
    internal static class UnityGameplaySceneBootstrap
    {
        private const string ScenePath = "Assets/Scenes/InvincibleGameplay.unity";
        private const string HeroPath = "Assets/Art/Characters/InvincibleHero.glb";

        static UnityGameplaySceneBootstrap() { EditorApplication.delayCall += EnsureScene; }

        private static void EnsureScene()
        {
            if (EditorApplication.isCompiling || EditorApplication.isUpdating) return;
            ConfigurePlayerSettings();
            string fullScenePath = Path.GetFullPath(Path.Combine(Application.dataPath, "../" + ScenePath));
            if (File.Exists(fullScenePath)) { RegisterScene(); return; }
            GameObject heroPrefab = AssetDatabase.LoadAssetAtPath<GameObject>(HeroPath);
            if (heroPrefab == null)
            {
                Debug.LogError("INVINCIBLE_SCENE_BOOTSTRAP_FAILED: glTFast did not import " + HeroPath + " as a GameObject prefab.");
                return;
            }

            Directory.CreateDirectory(Path.GetDirectoryName(fullScenePath));
            Scene scene = EditorSceneManager.NewScene(NewSceneSetup.EmptyScene, NewSceneMode.Single);
            GameObject world = new GameObject("INVINCIBLE | Meridian Vertical Slice");
            GameObject player = new GameObject("Original Hero");
            player.transform.position = new Vector3(0f, 0.05f, -12f);
            CharacterController character = player.AddComponent<CharacterController>();
            character.height = 1.9f; character.radius = 0.36f; character.center = new Vector3(0f, 0.95f, 0f);
            character.slopeLimit = 48f; character.stepOffset = 0.32f;

            GameObject visual = (GameObject)PrefabUtility.InstantiatePrefab(heroPrefab, scene);
            visual.name = "Hero CC0 Base Model — retarget validation required";
            visual.transform.SetParent(player.transform, false);
            Renderer[] renderers = visual.GetComponentsInChildren<Renderer>(true);
            float minY = float.PositiveInfinity;
            float maxY = float.NegativeInfinity;
            foreach (Renderer renderer in renderers)
            {
                Bounds bounds = renderer.bounds;
                minY = Mathf.Min(minY, player.transform.InverseTransformPoint(new Vector3(bounds.center.x, bounds.min.y, bounds.center.z)).y);
                maxY = Mathf.Max(maxY, player.transform.InverseTransformPoint(new Vector3(bounds.center.x, bounds.max.y, bounds.center.z)).y);
            }
            if (renderers.Length == 0 || maxY - minY < 0.5f) throw new InvalidOperationException("Imported hero has no usable render geometry.");
            float scale = 1.86f / (maxY - minY);
            visual.transform.localScale = Vector3.one * scale;
            visual.transform.localPosition = Vector3.up * (-minY * scale);

            GameObject cameraObject = new GameObject("Gameplay Camera");
            cameraObject.tag = "MainCamera";
            Camera camera = cameraObject.AddComponent<Camera>();
            camera.fieldOfView = 70f; camera.nearClipPlane = 0.08f; camera.farClipPlane = 650f;
            cameraObject.AddComponent<AudioListener>();
            cameraObject.transform.position = new Vector3(0f, 3f, -20f);
            InvincibleFlightController controller = player.AddComponent<InvincibleFlightController>();
            controller.cameraTransform = cameraObject.transform; controller.visualRoot = visual.transform;

            CreateLighting(world.transform);
            CreateMeridianDistrict(world.transform);
            EditorSceneManager.SaveScene(scene, ScenePath);
            RegisterScene();
            AssetDatabase.SaveAssets();
            Debug.Log("INVINCIBLE_UNITY_SCENE_CREATED=PASS | HERO=IMPORTED_GLTF | WORLD=MERIDIAN_PROCEDURAL");
        }

        private static void ConfigurePlayerSettings()
        {
            PlayerSettings.companyName = "Original Studio";
            PlayerSettings.productName = "Invincible";
            PlayerSettings.applicationIdentifier = "com.originalstudio.superherogame";
            PlayerSettings.colorSpace = ColorSpace.Linear;
            PlayerSettings.SetScriptingBackend(BuildTargetGroup.Android, ScriptingImplementation.IL2CPP);
            PlayerSettings.Android.targetArchitectures = AndroidArchitecture.ARM64;
            PlayerSettings.Android.minSdkVersion = AndroidSdkVersions.AndroidApiLevel29;
            PlayerSettings.SetUseDefaultGraphicsAPIs(BuildTarget.Android, false);
            PlayerSettings.SetGraphicsAPIs(BuildTarget.Android, new[] { UnityEngine.Rendering.GraphicsDeviceType.OpenGLES3 });
        }

        private static void RegisterScene() { EditorBuildSettings.scenes = new[] { new EditorBuildSettingsScene(ScenePath, true) }; }

        private static void CreateLighting(Transform parent)
        {
            RenderSettings.ambientMode = UnityEngine.Rendering.AmbientMode.Trilight;
            RenderSettings.ambientSkyColor = new Color(0.31f, 0.39f, 0.50f);
            RenderSettings.ambientEquatorColor = new Color(0.19f, 0.22f, 0.27f);
            RenderSettings.ambientGroundColor = new Color(0.075f, 0.085f, 0.10f);
            RenderSettings.fog = true; RenderSettings.fogColor = new Color(0.43f, 0.50f, 0.58f);
            RenderSettings.fogMode = FogMode.ExponentialSquared; RenderSettings.fogDensity = 0.0017f;
            GameObject sun = new GameObject("Meridian Key Light"); sun.transform.SetParent(parent, false);
            sun.transform.rotation = Quaternion.Euler(38f, -28f, 0f);
            Light light = sun.AddComponent<Light>(); light.type = LightType.Directional;
            light.intensity = 1.25f; light.color = new Color(1f, 0.91f, 0.79f); light.shadows = LightShadows.Soft;
        }

        private static void CreateMeridianDistrict(Transform parent)
        {
            Material asphalt = Mat("Asphalt | fine aggregate", new Color(0.075f, 0.085f, 0.10f), 0.12f, 0.78f);
            Material concrete = Mat("Pavement | warm concrete", new Color(0.31f, 0.32f, 0.33f), 0.05f, 0.86f);
            Material[] facades = {
                Mat("Facade | slate glass", new Color(0.19f, 0.25f, 0.31f), 0.48f, 0.34f),
                Mat("Facade | graphite stone", new Color(0.24f, 0.25f, 0.27f), 0.08f, 0.78f),
                Mat("Facade | blue composite", new Color(0.16f, 0.22f, 0.28f), 0.34f, 0.46f)
            };
            Material windows = Mat("Windows | warm interior glow", new Color(0.85f, 0.66f, 0.39f), 0.1f, 0.25f);
            windows.EnableKeyword("_EMISSION"); windows.SetColor("_EmissionColor", new Color(0.9f, 0.52f, 0.20f) * 1.2f);
            Material lane = Mat("Road markings", new Color(0.72f, 0.69f, 0.58f), 0f, 0.8f);
            Prim("Street | asphalt carriageway", PrimitiveType.Cube, parent, new Vector3(0f, -0.22f, 22f), new Vector3(19f, 0.38f, 220f), asphalt);
            Prim("West sidewalk", PrimitiveType.Cube, parent, new Vector3(-11.3f, -0.05f, 22f), new Vector3(3.6f, 0.28f, 220f), concrete);
            Prim("East sidewalk", PrimitiveType.Cube, parent, new Vector3(11.3f, -0.05f, 22f), new Vector3(3.6f, 0.28f, 220f), concrete);
            for (int z = -75; z <= 115; z += 15) Prim("Lane dash", PrimitiveType.Cube, parent, new Vector3(0f, -0.012f, z), new Vector3(0.16f, 0.025f, 5.4f), lane);

            int seed = 17;
            for (int z = -48; z <= 96; z += 36)
                for (int side = -1; side <= 1; side += 2)
                {
                    seed = (seed * 31 + z + side * 7) & 0x7fffffff;
                    float depth = 22f + (seed % 900) / 100f, width = 15f + (seed % 700) / 100f;
                    float height = 34f + (seed % 5700) / 100f;
                    Tower(parent, new Vector3(side * (23f + width * 0.5f), 0f, z + seed % 13), width, depth, height, facades[seed % 3], windows, seed);
                }

            Material trunk = Mat("Tree bark", new Color(0.20f, 0.15f, 0.12f), 0f, 0.95f);
            Material foliage = Mat("Tree foliage", new Color(0.10f, 0.22f, 0.17f), 0f, 0.92f);
            for (int z = -55; z <= 105; z += 27)
                for (int side = -1; side <= 1; side += 2)
                {
                    Vector3 p = new Vector3(side * 12.1f, 0f, z + 8f);
                    Prim("Tree trunk", PrimitiveType.Cylinder, parent, p + Vector3.up * 2f, new Vector3(0.34f, 2f, 0.34f), trunk);
                    Prim("Tree canopy", PrimitiveType.Sphere, parent, p + Vector3.up * 4.7f, new Vector3(2.5f, 2.7f, 2.5f), foliage);
                }
        }

        private static void Tower(Transform parent, Vector3 p, float w, float d, float h, Material facade, Material glass, int seed)
        {
            List<Vector3> v = new List<Vector3>(512), gv = new List<Vector3>(2048);
            List<int> t = new List<int>(768), gt = new List<int>(3072);
            Vector2[] corners = { new Vector2(-.4f,-.5f), new Vector2(.4f,-.5f), new Vector2(.5f,-.4f), new Vector2(.5f,.4f), new Vector2(.4f,.5f), new Vector2(-.4f,.5f), new Vector2(-.5f,.4f), new Vector2(-.5f,-.4f) };
            float[] ys = { 0f, h*.12f, h*.70f, h*.88f, h }, ins = { .92f, 1f, .94f, .82f, .70f };
            Vector3[][] rings = new Vector3[ys.Length][];
            for (int r=0;r<ys.Length;r++) { rings[r]=new Vector3[8]; for(int c=0;c<8;c++) rings[r][c]=p+new Vector3(corners[c].x*w*ins[r],ys[r],corners[c].y*d*ins[r]); }
            for(int r=0;r<rings.Length-1;r++) for(int c=0;c<8;c++) Quad(v,t,rings[r][c],rings[r][(c+1)%8],rings[r+1][(c+1)%8],rings[r+1][c]);
            Quad(v,t,rings[4][0],rings[4][1],rings[4][5],rings[4][6]);
            int floors=Mathf.Max(4,Mathf.FloorToInt(h*.72f/3.35f));
            for(int f=1;f<floors;f++) { float y=f*3.35f+2.2f; if(y>h*.83f) break; Windows(gv,gt,p,w,d,y,seed+f); }
            GameObject building=new GameObject("Meridian tower | chamfered stepped facade"); building.transform.SetParent(parent,false);
            Mesh m=new Mesh(); m.name="Stepped chamfered tower"; m.SetVertices(v); m.SetTriangles(t,0); m.RecalculateNormals();
            building.AddComponent<MeshFilter>().sharedMesh=m; building.AddComponent<MeshRenderer>().sharedMaterial=facade;
            GameObject windowObject=new GameObject("Facade window bays"); windowObject.transform.SetParent(parent,false);
            Mesh wm=new Mesh(); wm.name="Emissive window geometry"; wm.SetVertices(gv); wm.SetTriangles(gt,0); wm.RecalculateNormals();
            windowObject.AddComponent<MeshFilter>().sharedMesh=wm; windowObject.AddComponent<MeshRenderer>().sharedMaterial=glass;
            Prim("Rooftop mechanical plant",PrimitiveType.Cylinder,parent,p+Vector3.up*(h+1f),new Vector3(w*.18f,1.1f,d*.16f),Mat("Roof metal",new Color(.12f,.14f,.16f),.55f,.42f));
        }

        private static void Windows(List<Vector3> v,List<int> t,Vector3 p,float w,float d,float y,int seed)
        {
            for(int side=0;side<4;side++)
            {
                bool alongX=side<2; float length=alongX?w:d; int count=Mathf.Clamp(Mathf.FloorToInt(length/3.2f),2,7);
                Vector3 normal=side==0?Vector3.back:side==1?Vector3.forward:side==2?Vector3.left:Vector3.right;
                Vector3 right=alongX?Vector3.right:Vector3.forward;
                Vector3 face=p+Vector3.up*y+normal*((alongX?d:w)*.5f+.035f);
                for(int c=0;c<count;c++)
                {
                    Vector3 center=face+right*((c-(count-1)*.5f)*(length/count));
                    float half=length/count*.285f, hh=.81f;
                    Quad(v,t,center-right*half-Vector3.up*hh,center+right*half-Vector3.up*hh,center+right*half+Vector3.up*hh,center-right*half+Vector3.up*hh);
                }
            }
        }

        private static void Quad(List<Vector3> v,List<int> t,Vector3 a,Vector3 b,Vector3 c,Vector3 d)
        {
            int i=v.Count; v.Add(a);v.Add(b);v.Add(c);v.Add(d);
            t.Add(i);t.Add(i+1);t.Add(i+2);t.Add(i);t.Add(i+2);t.Add(i+3);
        }
        private static GameObject Prim(string name,PrimitiveType type,Transform parent,Vector3 pos,Vector3 scale,Material mat)
        {
            GameObject o=GameObject.CreatePrimitive(type);o.name=name;o.transform.SetParent(parent,false);o.transform.position=pos;o.transform.localScale=scale;
            Renderer r=o.GetComponent<Renderer>();if(r!=null)r.sharedMaterial=mat;
            Collider c=o.GetComponent<Collider>();if(c!=null&&type!=PrimitiveType.Cube&&type!=PrimitiveType.Plane)UnityEngine.Object.DestroyImmediate(c);
            return o;
        }
        private static Material Mat(string name,Color color,float metallic,float smooth)
        {
            Shader shader=Shader.Find("Universal Render Pipeline/Lit");if(shader==null)shader=Shader.Find("Standard");
            Material m=new Material(shader);m.name=name;m.color=color;
            if(m.HasProperty("_Metallic"))m.SetFloat("_Metallic",metallic);
            if(m.HasProperty("_Smoothness"))m.SetFloat("_Smoothness",smooth);
            return m;
        }
    }
#endif
}