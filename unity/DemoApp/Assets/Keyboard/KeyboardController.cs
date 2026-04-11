using UnityEngine;
using Newtonsoft.Json.Linq;
using System.Collections;
using System.Collections.Generic;

public class KeyboardController : MonoBehaviour
{
    private const float KEY_SIZE = 0.018f;
    private const float KEY_PITCH = 0.019f;
    private const float KEY_HEIGHT = 0.008f;
    private const float GAP_COLUMNS = 2f;
    private const float BASE_THICKNESS = 0.003f;
    private const float BASE_MARGIN = 0.004f;
    private const float BASE_Y_OFFSET = -0.001f;
    private const float PRESS_DEPTH = 0.006f;
    private const float PRESS_DURATION = 0.08f;
    private const float LAYER_TRANSITION = 0.3f;
    private const int ROWS = 4;
    private const int COLS_PER_HALF = 6;

    private static readonly bool[,] ACTIVE_MASK =
    {
        { false, true, true, true, true, true,  true, true, true, true, true, false },
        { false, true, true, true, true, true,  true, true, true, true, true, false },
        { false, true, true, true, true, true,  true, true, true, true, true, false },
        { false, false, true, true, true, false, false, true, true, true, false, false }
    };

    private static readonly Color[] LAYER_COLORS =
    {
        new Color(0.55f, 0.56f, 0.60f),
        new Color(0.30f, 0.50f, 0.90f),
        new Color(0.20f, 0.70f, 0.70f),
        new Color(0.60f, 0.35f, 0.80f),
        new Color(0.90f, 0.60f, 0.25f),
        new Color(0.90f, 0.40f, 0.60f),
        new Color(0.30f, 0.78f, 0.45f),
    };

    private static readonly Color BASE_COLOR = new Color(0.18f, 0.18f, 0.20f);

    private GameObject[] keys;
    private Renderer[] keyRenderers;
    private TextMesh[] keyLabels;
    private Vector3[] restPositions;
    private bool[] animating;
    private int keyCount;
    private int currentLayer;
    private Coroutine layerCoroutine;
    private Renderer[] basePlateRenderers;

    void Start()
    {
        CleanupScene();
        BuildKeyboard();
        BuildBasePlates();
    }

    void CleanupScene()
    {
        // Remove DemoApp leftovers
        var names = new[] { "Cube", "Canvas", "Canvas_cool", "EventSystem", "GameManager" };
        foreach (var n in names)
        {
            var go = GameObject.Find(n);
            if (go != null) Destroy(go);
        }
    }

    void BuildKeyboard()
    {
        var keyList = new List<GameObject>();
        var rendererList = new List<Renderer>();
        var labelList = new List<TextMesh>();
        var posList = new List<Vector3>();
        var shader = FindShader();

        for (int r = 0; r < ROWS; r++)
        {
            for (int c = 0; c < COLS_PER_HALF * 2; c++)
            {
                if (!ACTIVE_MASK[r, c]) continue;

                var pos = GridToWorld(r, c);
                pos.y = KEY_HEIGHT * 0.5f;

                // Key cube
                var key = GameObject.CreatePrimitive(PrimitiveType.Cube);
                key.name = $"Key_{keyList.Count}";
                key.transform.SetParent(transform, false);
                key.transform.localPosition = pos;
                key.transform.localScale = new Vector3(KEY_SIZE, KEY_HEIGHT, KEY_SIZE);

                var mat = new Material(shader) { color = LAYER_COLORS[0] };
                var rend = key.GetComponent<Renderer>();
                rend.material = mat;

                // Label — parented to keyboard root (not key) to avoid
                // non-uniform scale issues. Positioned just above key surface.
                var labelGO = new GameObject($"Label_{keyList.Count}");
                labelGO.transform.SetParent(transform, false);
                labelGO.transform.localPosition = new Vector3(pos.x, KEY_HEIGHT + 0.0005f, pos.z);
                labelGO.transform.localRotation = Quaternion.Euler(90f, 0f, 0f);

                // Scale: characterSize controls text size in world units.
                // With characterSize=0.01 and fontSize=100, one char ≈ 0.01m = 10mm.
                // We want chars to be about 60% of key width = 0.011m.
                float textScale = 0.0004f;
                labelGO.transform.localScale = Vector3.one * textScale;

                var tm = labelGO.AddComponent<TextMesh>();
                tm.text = "";
                tm.fontSize = 100;
                tm.characterSize = 1f;
                tm.anchor = TextAnchor.MiddleCenter;
                tm.alignment = TextAlignment.Center;
                tm.color = new Color(0.95f, 0.95f, 0.95f);
                tm.fontStyle = FontStyle.Bold;

                // Back-face culling: use GUI/Text Shader which only renders front
                var labelRend = labelGO.GetComponent<MeshRenderer>();
                var labelMat = labelRend.material;
                var textShader = Shader.Find("GUI/Text Shader");
                if (textShader != null) labelMat.shader = textShader;

                keyList.Add(key);
                rendererList.Add(rend);
                labelList.Add(tm);
                posList.Add(pos);
            }
        }

        keys = keyList.ToArray();
        keyRenderers = rendererList.ToArray();
        keyLabels = labelList.ToArray();
        restPositions = posList.ToArray();
        keyCount = keys.Length;
        animating = new bool[keyCount];

        CenterKeyboard();
    }

    void BuildBasePlates()
    {
        var shader = FindShader();
        var plates = new List<Renderer>();
        plates.Add(CreatePlate("BaseLeft", 0, COLS_PER_HALF - 1, shader));
        plates.Add(CreatePlate("BaseRight", COLS_PER_HALF, COLS_PER_HALF * 2 - 1, shader));
        basePlateRenderers = plates.ToArray();
    }

    Renderer CreatePlate(string name, int colMin, int colMax, Shader shader)
    {
        var topLeft = GridToWorld(0, colMin);
        var bottomRight = GridToWorld(ROWS - 1, colMax);

        float xMin = topLeft.x - KEY_SIZE * 0.5f - BASE_MARGIN;
        float xMax = bottomRight.x + KEY_SIZE * 0.5f + BASE_MARGIN;
        float zMax = topLeft.z + KEY_SIZE * 0.5f + BASE_MARGIN;
        float zMin = bottomRight.z - KEY_SIZE * 0.5f - BASE_MARGIN;

        var plate = GameObject.CreatePrimitive(PrimitiveType.Cube);
        plate.name = name;
        plate.transform.SetParent(transform, false);
        plate.transform.localPosition = new Vector3(
            (xMin + xMax) * 0.5f,
            BASE_Y_OFFSET,
            (zMin + zMax) * 0.5f
        );
        plate.transform.localScale = new Vector3(xMax - xMin, BASE_THICKNESS, zMax - zMin);

        var mat = new Material(shader) { color = BASE_COLOR };
        var rend = plate.GetComponent<Renderer>();
        rend.material = mat;
        return rend;
    }

    Vector3 GridToWorld(int row, int col)
    {
        float x = col * KEY_PITCH;
        if (col >= COLS_PER_HALF) x += GAP_COLUMNS * KEY_PITCH;
        float z = -row * KEY_PITCH;
        return new Vector3(x, 0f, z);
    }

    void CenterKeyboard()
    {
        Vector3 min = Vector3.one * float.MaxValue;
        Vector3 max = Vector3.one * float.MinValue;
        foreach (var key in keys)
        {
            var p = key.transform.localPosition;
            min = Vector3.Min(min, p);
            max = Vector3.Max(max, p);
        }
        var center = (min + max) * 0.5f;
        center.y = 0;
        transform.position = -center;
    }

    Shader FindShader()
    {
        var s = Shader.Find("Universal Render Pipeline/Lit");
        return s ?? Shader.Find("Standard");
    }

    // --- Message handling ---

    public void HandleEvent(string json)
    {
        if (keys == null) return;

        var obj = JObject.Parse(json);
        string action = obj["action"]?.ToString();

        switch (action)
        {
            case "keyPress":
                int idx = obj["keyIndex"]?.ToObject<int>() ?? -1;
                if (idx >= 0 && idx < keyCount && !animating[idx])
                    StartCoroutine(AnimateKeyPress(idx));
                break;

            case "layerChange":
                int layer = obj["layer"]?.ToObject<int>() ?? 0;
                if (layer >= 0 && layer < LAYER_COLORS.Length)
                {
                    if (layerCoroutine != null) StopCoroutine(layerCoroutine);
                    layerCoroutine = StartCoroutine(AnimateLayerChange(layer));
                }
                break;

            case "setLabels":
                var labels = obj["labels"]?.ToObject<string[]>();
                if (labels != null)
                {
                    for (int i = 0; i < keyCount && i < labels.Length; i++)
                        keyLabels[i].text = labels[i];
                }
                break;

            case "setBackground":
                float r = obj["r"]?.ToObject<float>() ?? 0.12f;
                float g = obj["g"]?.ToObject<float>() ?? 0.12f;
                float b = obj["b"]?.ToObject<float>() ?? 0.14f;
                if (Camera.main != null)
                    Camera.main.backgroundColor = new Color(r, g, b);
                float baseBright = (r + g + b) / 3f > 0.5f ? 0.15f : 0.22f;
                foreach (var rend in basePlateRenderers)
                    rend.material.color = new Color(baseBright, baseBright, baseBright + 0.02f);
                break;
        }
    }

    IEnumerator AnimateKeyPress(int idx)
    {
        animating[idx] = true;
        var t = keys[idx].transform;
        var rest = restPositions[idx];
        var pressed = rest + Vector3.down * PRESS_DEPTH;

        for (float e = 0; e < PRESS_DURATION; e += Time.deltaTime)
        {
            t.localPosition = Vector3.Lerp(rest, pressed, e / PRESS_DURATION);
            yield return null;
        }
        for (float e = 0; e < PRESS_DURATION; e += Time.deltaTime)
        {
            t.localPosition = Vector3.Lerp(pressed, rest, e / PRESS_DURATION);
            yield return null;
        }
        t.localPosition = rest;
        animating[idx] = false;
    }

    IEnumerator AnimateLayerChange(int layer)
    {
        Color target = LAYER_COLORS[layer];
        Color from = keyRenderers[0].material.color;
        currentLayer = layer;

        for (float e = 0; e < LAYER_TRANSITION; e += Time.deltaTime)
        {
            Color c = Color.Lerp(from, target, e / LAYER_TRANSITION);
            foreach (var rend in keyRenderers)
                rend.material.color = c;
            yield return null;
        }
        foreach (var rend in keyRenderers)
            rend.material.color = target;
        layerCoroutine = null;
    }
}
