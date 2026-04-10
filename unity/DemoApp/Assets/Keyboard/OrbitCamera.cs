using UnityEngine;

public class OrbitCamera : MonoBehaviour
{
    public Vector3 target = Vector3.zero;
    public float distance = 0.25f;
    public float xAngle = 30f;
    public float yAngle = 25f;
    public float minDistance = 0.08f;
    public float maxDistance = 0.6f;
    public float rotateSpeed = 0.3f;
    public float zoomSpeed = 0.05f;

    private float lastPinchDist;

    void Start()
    {
        UpdateCameraPosition();
    }

    void Update()
    {
        HandleInput();
        UpdateCameraPosition();
    }

    void HandleInput()
    {
        // Touch input (Android)
        if (Input.touchCount == 1)
        {
            var touch = Input.GetTouch(0);
            if (touch.phase == TouchPhase.Moved)
            {
                xAngle += touch.deltaPosition.x * rotateSpeed;
                yAngle -= touch.deltaPosition.y * rotateSpeed;
                yAngle = Mathf.Clamp(yAngle, -85f, 85f);
            }
        }
        else if (Input.touchCount == 2)
        {
            var t0 = Input.GetTouch(0);
            var t1 = Input.GetTouch(1);
            float pinchDist = Vector2.Distance(t0.position, t1.position);

            if (t0.phase == TouchPhase.Moved || t1.phase == TouchPhase.Moved)
            {
                float delta = pinchDist - lastPinchDist;
                distance -= delta * zoomSpeed * 0.01f;
                distance = Mathf.Clamp(distance, minDistance, maxDistance);
            }
            lastPinchDist = pinchDist;
        }

        // Mouse input (editor / desktop)
        if (Input.GetMouseButton(0) && Input.touchCount == 0)
        {
            xAngle += Input.GetAxis("Mouse X") * rotateSpeed * 5f;
            yAngle -= Input.GetAxis("Mouse Y") * rotateSpeed * 5f;
            yAngle = Mathf.Clamp(yAngle, -85f, 85f);
        }

        float scroll = Input.GetAxis("Mouse ScrollWheel");
        if (Mathf.Abs(scroll) > 0.001f)
        {
            distance -= scroll * zoomSpeed * 3f;
            distance = Mathf.Clamp(distance, minDistance, maxDistance);
        }
    }

    void UpdateCameraPosition()
    {
        var rotation = Quaternion.Euler(yAngle, xAngle, 0f);
        var offset = rotation * new Vector3(0f, 0f, -distance);
        transform.position = target + offset;
        transform.LookAt(target);
    }
}
