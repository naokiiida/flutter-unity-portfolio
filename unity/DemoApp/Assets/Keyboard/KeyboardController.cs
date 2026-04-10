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
        new Color(0.55f, 0.56f, 0.60f), // 0 Base - neutral gray
        new Color(0.30f, 0.50f, 0.90f), // 1 Nav - blue
        new Color(0.20f, 0.70f, 0.70f), // 2 Mouse - teal
        new Color(0.60f, 0.35f, 0.80f), // 3 Media - purple
        new Color(0.90f, 0.60f, 0.25f), // 4 Num - orange
        new Color(0.90f, 0.40f, 0.60f), // 5 Sym - pink
        new Color(0.30f, 0.78f, 0.45f), // 6 Fun - green
    };

    private static readonly Color BASE_COLOR = new Color(0.18f, 0.18f, 0.20f);

    private GameObject[] keys;
    private Renderer[] keyRenderers;
    private int keyCount;
    private int currentLayer;
    private Vector3 centerOffset;

    void Start()
    {
        // Remove the demo Cube if present
        var cube = GameObject.Find("Cube");
        if (cube != null) Destroy(cube);

        BuildKeyboard();
        BuildBasePlates();
    }

    void BuildKeyboard()
    {
        var keyList = new List<GameObject>();
        var rendererList = new List<Renderer>();
        var shader = FindShader();

        for (int r = 0; r < ROWS; r++)
        {
            for (int c = 0; c < COLS_PER_HALF * 2; c++)
            {
                if (!ACTIVE_MASK[r, c]) continue;

                var pos = GridToWorld(r, c);
                pos.y = KEY_HEIGHT * 0.5f;

                var key = GameObject.CreatePrimitive(PrimitiveType.Cube);
                key.name = $"Key_{keyList.Count}";
                key.transform.SetParent(transform, false);
                key.transform.localPosition = pos;
                key.transform.localScale = new Vector3(KEY_SIZE, KEY_HEIGHT, KEY_SIZE);

                var mat = new Material(shader) { color = LAYER_COLORS[0] };
                var rend = key.GetComponent<Renderer>();
                rend.material = mat;

                keyList.Add(key);
                rendererList.Add(rend);
            }
        }

        keys = keyList.ToArray();
        keyRenderers = rendererList.ToArray();
        keyCount = keys.Length;

        CenterKeyboard();
    }

    void BuildBasePlates()
    {
        var shader = FindShader();
        CreatePlate("BaseLeft", 0, COLS_PER_HALF - 1, shader);
        CreatePlate("BaseRight", COLS_PER_HALF, COLS_PER_HALF * 2 - 1, shader);
    }

    void CreatePlate(string name, int colMin, int colMax, Shader shader)
    {
        var topLeft = GridToWorld(0, colMin);
        var bottomRight = GridToWorld(ROWS - 1, colMax);

        float xMin = topLeft.x - KEY_SIZE * 0.5f - BASE_MARGIN;
        float xMax = bottomRight.x + KEY_SIZE * 0.5f + BASE_MARGIN;
        float zMax = topLeft.z + KEY_SIZE * 0.5f + BASE_MARGIN;
        float zMin = bottomRight.z - KEY_SIZE * 0.5f - BASE_MARGIN;

        float w = xMax - xMin;
        float d = zMax - zMin;

        var plate = GameObject.CreatePrimitive(PrimitiveType.Cube);
        plate.name = name;
        plate.transform.SetParent(transform, false);
        plate.transform.localPosition = new Vector3(
            (xMin + xMax) * 0.5f,
            BASE_Y_OFFSET,
            (zMin + zMax) * 0.5f
        );
        plate.transform.localScale = new Vector3(w, BASE_THICKNESS, d);

        var mat = new Material(shader) { color = BASE_COLOR };
        plate.GetComponent<Renderer>().material = mat;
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
        // Find bounding center of all keys
        Vector3 min = Vector3.one * float.MaxValue;
        Vector3 max = Vector3.one * float.MinValue;
        foreach (var key in keys)
        {
            var p = key.transform.localPosition;
            min = Vector3.Min(min, p);
            max = Vector3.Max(max, p);
        }
        centerOffset = (min + max) * 0.5f;
        centerOffset.y = 0;
        transform.position = -centerOffset;
    }

    Shader FindShader()
    {
        var s = Shader.Find("Universal Render Pipeline/Lit");
        if (s != null) return s;
        s = Shader.Find("Standard");
        return s;
    }

    // --- Message handling (for Increment 2+) ---

    public void HandleEvent(string json)
    {
        var obj = JObject.Parse(json);
        string action = obj["action"]?.ToString();

        switch (action)
        {
            case "keyPress":
                int idx = obj["keyIndex"]?.ToObject<int>() ?? -1;
                if (idx >= 0 && idx < keyCount)
                    StartCoroutine(AnimateKeyPress(idx));
                break;

            case "layerChange":
                int layer = obj["layer"]?.ToObject<int>() ?? 0;
                if (layer >= 0 && layer < LAYER_COLORS.Length)
                    StartCoroutine(AnimateLayerChange(layer));
                break;
        }
    }

    IEnumerator AnimateKeyPress(int idx)
    {
        var t = keys[idx].transform;
        var start = t.localPosition;
        var pressed = start + Vector3.down * 0.006f;
        float duration = 0.08f;

        // Press down
        for (float elapsed = 0; elapsed < duration; elapsed += Time.deltaTime)
        {
            t.localPosition = Vector3.Lerp(start, pressed, elapsed / duration);
            yield return null;
        }
        // Release
        for (float elapsed = 0; elapsed < duration; elapsed += Time.deltaTime)
        {
            t.localPosition = Vector3.Lerp(pressed, start, elapsed / duration);
            yield return null;
        }
        t.localPosition = start;
    }

    IEnumerator AnimateLayerChange(int layer)
    {
        Color target = LAYER_COLORS[layer];
        Color from = LAYER_COLORS[currentLayer];
        currentLayer = layer;
        float duration = 0.3f;

        for (float elapsed = 0; elapsed < duration; elapsed += Time.deltaTime)
        {
            Color c = Color.Lerp(from, target, elapsed / duration);
            foreach (var rend in keyRenderers)
                rend.material.color = c;
            yield return null;
        }
        foreach (var rend in keyRenderers)
            rend.material.color = target;
    }
}
