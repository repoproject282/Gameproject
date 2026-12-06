using System;
using UnityEngine;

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
        private bool flying, flightButton, boostHeld, mouseCaptured, captureDemo;
        private float captureTime;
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
            captureDemo = Array.Exists(Environment.GetCommandLineArgs(), arg => arg == "-invincible-capture");
            if (cameraTransform == null && Camera.main != null) cameraTransform = Camera.main.transform;
            yaw = transform.eulerAngles.y;
        }

        private void Update()
        {
            float dt = Mathf.Min(Time.deltaTime, 0.05f);
            ReadInput();
            if (captureDemo)
            {
                captureTime += dt;
                if (captureTime > 0.55f) flying = true;
                moveInput = new Vector2(Mathf.Sin(captureTime * 0.42f) * 0.22f, 1f);
                yaw += Mathf.Sin(captureTime * 0.24f) * dt * 1.4f;
            }
            if (Input.GetKeyDown(KeyCode.F) || flightButton)
            {
                flying = !flying;
                flightButton = false;
                if (flying && velocity.y < 2f) velocity.y = 2f;
            }

            Vector3 forward = cameraTransform != null ? cameraTransform.forward : transform.forward;
            Vector3 right = cameraTransform != null ? cameraTransform.right : transform.right;
            Vector3 wish = forward * moveInput.y + right * moveInput.x;
            bool boost = boostHeld || Input.GetKey(KeyCode.LeftShift) || Input.GetKey(KeyCode.RightShift) ||
                         (captureDemo && captureTime > 4.0f && captureTime < 8.2f);
            if (flying)
            {
                if (Input.GetKey(KeyCode.Space) || Input.GetKey(KeyCode.E)) wish.y += 1f;
                if (Input.GetKey(KeyCode.LeftControl) || Input.GetKey(KeyCode.Q)) wish.y -= 1f;
                if (captureDemo) wish.y += Mathf.Sin(captureTime * 0.72f) * 0.18f;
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
            // Start the cast above the CharacterController capsule. Casting from the look
            // target can begin overlapped with the hero and falsely pull the camera inward.
            Vector3 castOrigin = target + Vector3.up * 0.35f;
            Vector3 cameraOffset = desired - castOrigin;
            float desiredDistance = cameraOffset.magnitude;
            bool obstructed = false;
            if (desiredDistance > 0.01f)
            {
                Vector3 cameraDirection = cameraOffset / desiredDistance;
                RaycastHit obstruction;
                if (Physics.SphereCast(castOrigin, 0.28f, cameraDirection, out obstruction,
                    desiredDistance, Physics.DefaultRaycastLayers, QueryTriggerInteraction.Ignore))
                {
                    obstructed = true;
                    float safeDistance = Mathf.Max(0.25f, obstruction.distance - 0.18f);
                    desired = castOrigin + cameraDirection * Mathf.Min(desiredDistance, safeDistance);
                }
            }
            // Move inward immediately when a wall is hit; smoothing through the wall
            // would leave the camera clipped for several frames after the obstruction.
            cameraTransform.position = obstructed
                ? desired
                : Vector3.Lerp(cameraTransform.position, desired, 1f - Mathf.Exp(-12f * Time.deltaTime));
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
            if (Application.isMobilePlatform)
            {
                const int w = 150, h = 58;
                if (GUI.Button(new Rect(Screen.width - w - 22, Screen.height - h * 2 - 32, w, h), flying ? "LAND" : "FLIGHT")) flightButton = true;
                boostHeld = GUI.RepeatButton(new Rect(Screen.width - w - 22, Screen.height - h - 18, w, h), "BOOST");
            }
            if (captureDemo)
            {
                GUIStyle telemetry = new GUIStyle(GUI.skin.box);
                telemetry.alignment = TextAnchor.MiddleLeft;
                telemetry.fontSize = 17;
                telemetry.normal.textColor = Color.white;
                string mode = flying ? "FLIGHT" : "GROUND";
                string speed = velocity.magnitude.ToString("0.0");
                string altitude = transform.position.y.ToString("0");
                string fps = (1f / Mathf.Max(Time.unscaledDeltaTime, 0.001f)).ToString("0");
                GUI.Box(new Rect(18, 18, 390, 76), string.Format("INVINCIBLE  |  {0}  |  {1} m/s\nALT {2} m  |  {3} FPS  |  CAPTURE ROUTE", mode, speed, altitude, fps), telemetry);
            }
        }
    }


}
