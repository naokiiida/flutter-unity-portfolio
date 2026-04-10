using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine;
using UnityEngine.SceneManagement;

namespace Keyboard.Editor
{
    public static class SceneSetup
    {
        [MenuItem("Keyboard/Setup Scene")]
        public static void Setup()
        {
            // Open the first scene in build settings
            var scenes = EditorBuildSettings.scenes;
            if (scenes.Length > 0)
                EditorSceneManager.OpenScene(scenes[0].path);

            // Remove existing Cube
            var cube = GameObject.Find("Cube");
            if (cube != null)
            {
                Debug.Log("Removing Cube");
                Object.DestroyImmediate(cube);
            }

            // Remove existing Directional Light (we'll add our own)
            var oldLight = GameObject.Find("Directional Light");
            if (oldLight != null)
                Object.DestroyImmediate(oldLight);

            // Create KeyboardController
            var existing = GameObject.Find("KeyboardController");
            if (existing != null)
                Object.DestroyImmediate(existing);

            var keyboardGO = new GameObject("KeyboardController");
            keyboardGO.AddComponent<KeyboardController>();
            Debug.Log("Added KeyboardController");

            // Setup camera
            var cam = Camera.main;
            if (cam != null)
            {
                // Remove any existing scripts on camera (demo rotation etc)
                var existingScripts = cam.GetComponents<MonoBehaviour>();
                foreach (var s in existingScripts)
                {
                    if (s is OrbitCamera) continue;
                    if (s.GetType().Name != "Camera" && s.GetType().Namespace != "UnityEngine")
                        Object.DestroyImmediate(s);
                }

                // Add OrbitCamera if not present
                if (cam.GetComponent<OrbitCamera>() == null)
                    cam.gameObject.AddComponent<OrbitCamera>();

                cam.backgroundColor = new Color(0.12f, 0.12f, 0.14f);
                cam.clearFlags = CameraClearFlags.SolidColor;
                cam.nearClipPlane = 0.001f;
                Debug.Log("Setup camera with OrbitCamera");
            }

            // Add ambient light
            var lightGO = new GameObject("KeyLight");
            var light = lightGO.AddComponent<Light>();
            light.type = LightType.Directional;
            light.color = new Color(0.95f, 0.95f, 1.0f);
            light.intensity = 1.2f;
            lightGO.transform.rotation = Quaternion.Euler(50f, -30f, 0f);

            var fillGO = new GameObject("FillLight");
            var fill = fillGO.AddComponent<Light>();
            fill.type = LightType.Directional;
            fill.color = new Color(0.6f, 0.65f, 0.8f);
            fill.intensity = 0.4f;
            fillGO.transform.rotation = Quaternion.Euler(-20f, 160f, 0f);

            // Set ambient
            RenderSettings.ambientMode = UnityEngine.Rendering.AmbientMode.Flat;
            RenderSettings.ambientLight = new Color(0.25f, 0.25f, 0.28f);

            // Save
            EditorSceneManager.MarkSceneDirty(SceneManager.GetActiveScene());
            EditorSceneManager.SaveOpenScenes();
            Debug.Log("Scene setup complete");
        }
    }
}
