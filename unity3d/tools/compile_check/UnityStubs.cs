// =====================================================================================================
//  컴파일 정적 검증 전용 UnityEngine / UnityEditor 스텁 (실제 Unity 아님 · dotnet/csc 로 문법·타입 검사용)
//  ※ 이 파일은 Assets/ 밖(tools/compile_check)에 있어 Unity 프로젝트에는 포함되지 않습니다.
//  ※ 시그니처는 Unity 2022.3 LTS / Unity 6 의 실제 API 를 본떠 작성했습니다.
// =====================================================================================================
using System;
using System.Collections;
using System.Collections.Generic;

namespace UnityEngine
{
    public class Object
    {
        public string name;
        public static void Destroy(Object obj) { }
        public static void DestroyImmediate(Object obj) { }
        public static T FindFirstObjectByType<T>() where T : Object { return null; }
        public static T[] FindObjectsByType<T>(FindObjectsSortMode sortMode) where T : Object { return new T[0]; }
        public static implicit operator bool(Object o) { return !ReferenceEquals(o, null); }
    }

    public enum FindObjectsSortMode { None, InstanceID }

    public struct Vector2
    {
        public float x, y;
        public Vector2(float x, float y) { this.x = x; this.y = y; }
        public static Vector2 zero { get { return new Vector2(0, 0); } }
        public static Vector2 one { get { return new Vector2(1, 1); } }
        public static Vector2 operator +(Vector2 a, Vector2 b) { return new Vector2(a.x + b.x, a.y + b.y); }
        public static Vector2 operator -(Vector2 a, Vector2 b) { return new Vector2(a.x - b.x, a.y - b.y); }
        public static Vector2 operator *(Vector2 a, float d) { return new Vector2(a.x * d, a.y * d); }
    }

    public struct Vector3
    {
        public float x, y, z;
        public Vector3(float x, float y, float z) { this.x = x; this.y = y; this.z = z; }
        public static Vector3 zero { get { return new Vector3(0, 0, 0); } }
        public static Vector3 one { get { return new Vector3(1, 1, 1); } }
        public static Vector3 up { get { return new Vector3(0, 1, 0); } }
        public static Vector3 down { get { return new Vector3(0, -1, 0); } }
        public static Vector3 right { get { return new Vector3(1, 0, 0); } }
        public static Vector3 forward { get { return new Vector3(0, 0, 1); } }
        public float magnitude { get { return (float)Math.Sqrt(x * x + y * y + z * z); } }
        public float sqrMagnitude { get { return x * x + y * y + z * z; } }
        public Vector3 normalized { get { float m = magnitude; return m > 1e-5f ? new Vector3(x / m, y / m, z / m) : zero; } }
        public static float Distance(Vector3 a, Vector3 b) { return (a - b).magnitude; }
        public static Vector3 Lerp(Vector3 a, Vector3 b, float t) { t = Mathf.Clamp01(t); return new Vector3(a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t, a.z + (b.z - a.z) * t); }
        public static Vector3 SmoothDamp(Vector3 current, Vector3 target, ref Vector3 currentVelocity, float smoothTime, float maxSpeed, float deltaTime) { return target; }
        public static Vector3 SmoothDamp(Vector3 current, Vector3 target, ref Vector3 currentVelocity, float smoothTime) { return target; }
        public static Vector3 operator +(Vector3 a, Vector3 b) { return new Vector3(a.x + b.x, a.y + b.y, a.z + b.z); }
        public static Vector3 operator -(Vector3 a, Vector3 b) { return new Vector3(a.x - b.x, a.y - b.y, a.z - b.z); }
        public static Vector3 operator -(Vector3 a) { return new Vector3(-a.x, -a.y, -a.z); }
        public static Vector3 operator *(Vector3 a, float d) { return new Vector3(a.x * d, a.y * d, a.z * d); }
        public static Vector3 operator *(float d, Vector3 a) { return new Vector3(a.x * d, a.y * d, a.z * d); }
        public static Vector3 operator /(Vector3 a, float d) { return new Vector3(a.x / d, a.y / d, a.z / d); }
    }

    public struct Quaternion
    {
        public float x, y, z, w;
        public static Quaternion identity { get { return new Quaternion(); } }
        public static Quaternion Euler(float x, float y, float z) { return new Quaternion(); }
        public static Quaternion Euler(Vector3 e) { return new Quaternion(); }
        public static Quaternion LookRotation(Vector3 forward, Vector3 upwards) { return new Quaternion(); }
        public static Quaternion LookRotation(Vector3 forward) { return new Quaternion(); }
        public static Quaternion Slerp(Quaternion a, Quaternion b, float t) { return a; }
        public static Quaternion operator *(Quaternion a, Quaternion b) { return new Quaternion(); }
        public static Vector3 operator *(Quaternion q, Vector3 v) { return v; }
    }

    public struct Color
    {
        public float r, g, b, a;
        public Color(float r, float g, float b, float a) { this.r = r; this.g = g; this.b = b; this.a = a; }
        public Color(float r, float g, float b) { this.r = r; this.g = g; this.b = b; this.a = 1f; }
        public static Color white { get { return new Color(1, 1, 1, 1); } }
        public static Color black { get { return new Color(0, 0, 0, 1); } }
        public static Color red { get { return new Color(1, 0, 0, 1); } }
        public static Color yellow { get { return new Color(1, 0.92f, 0.016f, 1); } }
        public static Color Lerp(Color a, Color b, float t) { t = Mathf.Clamp01(t); return new Color(a.r + (b.r - a.r) * t, a.g + (b.g - a.g) * t, a.b + (b.b - a.b) * t, a.a + (b.a - a.a) * t); }
    }

    public static class ColorUtility
    {
        public static string ToHtmlStringRGB(Color c) { return "FFFFFF"; }
        public static string ToHtmlStringRGBA(Color c) { return "FFFFFFFF"; }
    }

    public static class Mathf
    {
        public const float PI = (float)Math.PI;
        public const float Infinity = float.PositiveInfinity;
        public static float Sin(float f) { return (float)Math.Sin(f); }
        public static float Cos(float f) { return (float)Math.Cos(f); }
        public static float Abs(float f) { return Math.Abs(f); }
        public static float Min(float a, float b) { return Math.Min(a, b); }
        public static float Max(float a, float b) { return Math.Max(a, b); }
        public static int Min(int a, int b) { return Math.Min(a, b); }
        public static int Max(int a, int b) { return Math.Max(a, b); }
        public static float Clamp(float v, float a, float b) { return v < a ? a : (v > b ? b : v); }
        public static int Clamp(int v, int a, int b) { return v < a ? a : (v > b ? b : v); }
        public static float Clamp01(float v) { return v < 0 ? 0 : (v > 1 ? 1 : v); }
        public static float Lerp(float a, float b, float t) { return a + (b - a) * Clamp01(t); }
        public static float LerpUnclamped(float a, float b, float t) { return a + (b - a) * t; }
        public static float InverseLerp(float a, float b, float v) { return a != b ? Clamp01((v - a) / (b - a)) : 0f; }
        public static float SmoothStep(float a, float b, float t) { t = Clamp01(t); t = -2f * t * t * t + 3f * t * t; return b * t + a * (1f - t); }
        public static float Sqrt(float f) { return (float)Math.Sqrt(f); }
        public static float Pow(float f, float p) { return (float)Math.Pow(f, p); }
        public static float Exp(float f) { return (float)Math.Exp(f); }
        public static float Sign(float f) { return f >= 0f ? 1f : -1f; }
        public static float Repeat(float t, float length) { return Clamp(t - (float)Math.Floor(t / length) * length, 0f, length); }
        public static float PingPong(float t, float length) { t = Repeat(t, length * 2f); return length - Math.Abs(t - length); }
        public static float MoveTowards(float a, float b, float d) { return Math.Abs(b - a) <= d ? b : a + Sign(b - a) * d; }
        public static float Damp(float a, float b, float lambda, float dt) { return Lerp(a, b, 1f - Exp(-lambda * dt)); }
        public static float PerlinNoise(float x, float y) { return 0.5f; }
        public static int RoundToInt(float f) { return (int)Math.Round(f); }
        public static int FloorToInt(float f) { return (int)Math.Floor(f); }
        public static int CeilToInt(float f) { return (int)Math.Ceiling(f); }
    }

    public static class Time
    {
        public static float deltaTime;
        public static float unscaledDeltaTime;
        public static float time;
        public static float unscaledTime;
        public static float fixedDeltaTime;
        public static float timeScale = 1f;
    }

    public static class Random
    {
        private static readonly System.Random R = new System.Random(12345);
        public static int Range(int min, int max) { return min <= max ? R.Next(min, max) : min; }
        public static float Range(float min, float max) { return min + (float)R.NextDouble() * (max - min); }
        public static float value { get { return (float)R.NextDouble(); } }
    }

    public static class Screen { public static int width; public static int height; }

    public enum RuntimePlatform { Android, IPhonePlayer, WindowsEditor, OSXEditor, WindowsPlayer, OSXPlayer, LinuxPlayer, LinuxEditor, WebGLPlayer }

    public static class Application
    {
        public static bool isPlaying;
        public static bool isBatchMode;
        public static string unityVersion;
        public static string dataPath;
        public static RuntimePlatform platform;
        public static string streamingAssetsPath;
        public static string persistentDataPath;
    }

    public static class Debug
    {
        public static void Log(object message) { }
        public static void LogWarning(object message) { }
        public static void LogError(object message) { }
    }

    public enum KeyCode { Space, Return, Escape, M, R, None }
    public static class Input
    {
        public static bool GetKeyDown(KeyCode key) { return false; }
        public static bool GetMouseButtonDown(int button) { return false; }
        public static int touchCount { get { return 0; } }
    }

    public class YieldInstruction { }
    public class Coroutine : YieldInstruction { }
    public class WaitForSeconds : YieldInstruction { public WaitForSeconds(float seconds) { } }
    public class WaitForEndOfFrame : YieldInstruction { }
    public class WaitForSecondsRealtime : YieldInstruction { public WaitForSecondsRealtime(float seconds) { } }

    // ── Attributes ─────────────────────────────────────────────
    [AttributeUsage(AttributeTargets.Field)] public class HeaderAttribute : Attribute { public HeaderAttribute(string h) { } }
    [AttributeUsage(AttributeTargets.Field)] public class TooltipAttribute : Attribute { public TooltipAttribute(string t) { } }
    [AttributeUsage(AttributeTargets.Field)] public class RangeAttribute : Attribute { public RangeAttribute(float min, float max) { } }
    [AttributeUsage(AttributeTargets.Field)] public class SerializeField : Attribute { }
    [AttributeUsage(AttributeTargets.Field)] public class SpaceAttribute : Attribute { public SpaceAttribute(float h) { } }
    [AttributeUsage(AttributeTargets.Class)] public class DisallowMultipleComponent : Attribute { }
    [AttributeUsage(AttributeTargets.Method)] public class ContextMenu : Attribute { public ContextMenu(string name) { } }
    [AttributeUsage(AttributeTargets.Class)] public class RequireComponent : Attribute { public RequireComponent(Type t) { } }
    [AttributeUsage(AttributeTargets.Class)] public class AddComponentMenu : Attribute { public AddComponentMenu(string m) { } }

    // ── Object model ──────────────────────────────────────────
    public class Component : Object
    {
        public GameObject gameObject { get { return null; } }
        public Transform transform { get { return null; } }
        public string tag { get; set; }
        public T GetComponent<T>() { return default(T); }
        public T GetComponentInParent<T>() { return default(T); }
        public T GetComponentInChildren<T>() { return default(T); }
        public T[] GetComponentsInChildren<T>() { return new T[0]; }
    }

    public class Behaviour : Component { public bool enabled { get; set; } }
    public class MonoBehaviour : Behaviour
    {
        public Coroutine StartCoroutine(IEnumerator routine) { return new Coroutine(); }
        public void StopCoroutine(Coroutine routine) { }
        public void StopCoroutine(IEnumerator routine) { }
        public void StopAllCoroutines() { }
        public void Invoke(string methodName, float time) { }
    }

    public class GameObject : Object
    {
        public GameObject() { }
        public GameObject(string name) { this.name = name; }
        public GameObject(string name, params Type[] components) { this.name = name; }
        public Transform transform { get { return null; } }
        public string tag { get; set; }
        public bool activeSelf { get { return true; } }
        public void SetActive(bool value) { }
        public T AddComponent<T>() where T : Component { return default(T); }
        public T GetComponent<T>() { return default(T); }
        public T GetComponentInChildren<T>() { return default(T); }
        public static GameObject Find(string name) { return null; }
        public static GameObject CreatePrimitive(PrimitiveType type) { return new GameObject(type.ToString()); }
    }

    public enum PrimitiveType { Sphere, Capsule, Cylinder, Cube, Plane, Quad }

    public class Transform : Component, IEnumerable
    {
        public Vector3 localPosition { get; set; }
        public Quaternion localRotation { get; set; }
        public Vector3 localScale { get; set; }
        public Vector3 position { get; set; }
        public Quaternion rotation { get; set; }
        public Vector3 forward { get { return Vector3.forward; } }
        public Vector3 right { get { return Vector3.right; } }
        public Vector3 up { get { return Vector3.up; } }
        public Transform parent { get; set; }
        public int childCount { get { return 0; } }
        public Transform GetChild(int index) { return null; }
        public Transform Find(string name) { return null; }
        public void SetParent(Transform parent) { }
        public void SetParent(Transform parent, bool worldPositionStays) { }
        public void LookAt(Vector3 worldPosition) { }
        public IEnumerator GetEnumerator() { yield break; }
    }

    public class RectTransform : Transform
    {
        public Vector2 anchorMin { get; set; }
        public Vector2 anchorMax { get; set; }
        public Vector2 pivot { get; set; }
        public Vector2 anchoredPosition { get; set; }
        public Vector2 sizeDelta { get; set; }
        public Vector2 offsetMin { get; set; }
        public Vector2 offsetMax { get; set; }
        public Rect rect { get { return new Rect(0, 0, 1920, 1080); } }
    }

    public struct Rect
    {
        public float x, y, width, height;
        public Rect(float x, float y, float w, float h) { this.x = x; this.y = y; this.width = w; this.height = h; }
    }

    // ── Rendering ─────────────────────────────────────────────
    public enum CameraClearFlags { Skybox = 1, SolidColor = 2, Depth = 3, Nothing = 4 }

    public class Camera : Behaviour
    {
        public static Camera main { get { return null; } }
        public CameraClearFlags clearFlags { get; set; }
        public Color backgroundColor { get; set; }
        public float nearClipPlane { get; set; }
        public float farClipPlane { get; set; }
        public float fieldOfView { get; set; }
    }

    public enum LightType { Spot, Directional, Point, Area }
    public enum LightShadows { None, Hard, Soft }

    public class Light : Behaviour
    {
        public LightType type { get; set; }
        public Color color { get; set; }
        public float intensity { get; set; }
        public LightShadows shadows { get; set; }
        public float spotAngle { get; set; }
        public float range { get; set; }
        public float shadowStrength { get; set; }
    }

    public enum FogMode { Linear = 1, Exponential = 2, ExponentialSquared = 3 }
    public enum TextureWrapMode { Repeat, Clamp, Mirror, MirrorOnce }
    public enum FilterMode { Point, Bilinear, Trilinear }
    public enum RenderTextureFormat { ARGB32 = 0, Default = 7 }

    public class Texture : Object
    {
        public int width { get; set; }
        public int height { get; set; }
        public TextureWrapMode wrapMode { get; set; }
        public FilterMode filterMode { get; set; }
    }

    public class Texture2D : Texture
    {
        public Texture2D(int w, int h) { }
    }

    public class RenderTexture : Texture
    {
        public RenderTexture(int width, int height, int depth) { }
        public RenderTexture(int width, int height, int depth, RenderTextureFormat format) { }
        public int antiAliasing { get; set; }
        public bool Create() { return true; }
        public void Release() { }
    }

    public class Shader : Object
    {
        public static Shader Find(string name) { return new Shader(); }
        public static int PropertyToID(string name) { return 0; }
    }

    public class Material : Object
    {
        public Material(Shader shader) { }
        public Material(Material source) { }
        public Shader shader { get; set; }
        public Color color { get; set; }
        public Texture mainTexture { get; set; }
        public Vector2 mainTextureScale { get; set; }
        public bool enableInstancing { get; set; }
        public int renderQueue { get; set; }
        public bool HasProperty(string name) { return false; }
        public void SetFloat(string name, float value) { }
        public void SetColor(string name, Color value) { }
        public void SetTexture(string name, Texture value) { }
        public void SetInt(string name, int value) { }
        public void EnableKeyword(string keyword) { }
    }

    public class Mesh : Object
    {
        public Vector3[] vertices { get; set; }
        public Vector2[] uv { get; set; }
        public Color[] colors { get; set; }
        public int[] triangles { get; set; }
        public void SetVertices(List<Vector3> inVertices) { }
        public void SetUVs(int channel, List<Vector2> uvs) { }
        public void SetColors(List<Color> inColors) { }
        public void SetTriangles(List<int> triangles, int submesh) { }
        public void RecalculateNormals() { }
        public void RecalculateBounds() { }
        public void Clear() { }
    }

    public struct Matrix4x4
    {
        public static Matrix4x4 identity { get { return new Matrix4x4(); } }
        public static Matrix4x4 TRS(Vector3 pos, Quaternion q, Vector3 s) { return new Matrix4x4(); }
    }

    public class Renderer : Component
    {
        public Material sharedMaterial { get; set; }
        public Material material { get; set; }
        public int sortingOrder { get; set; }
        public bool receiveShadows { get; set; }
        public Rendering.ShadowCastingMode shadowCastingMode { get; set; }
        public bool enabled { get; set; }
    }

    public class MeshRenderer : Renderer { }
    public class MeshFilter : Component { public Mesh sharedMesh { get; set; } public Mesh mesh { get; set; } }

    public class TrailRenderer : Renderer
    {
        public float time { get; set; }
        public float startWidth { get; set; }
        public float endWidth { get; set; }
        public float minVertexDistance { get; set; }
        public Color startColor { get; set; }
        public Color endColor { get; set; }
        public bool emitting { get; set; }
        public LineAlignment alignment { get; set; }
        public void Clear() { }
    }
    public enum LineAlignment { View, TransformZ }

    public class Collider : Component { }
    public class BoxCollider : Collider { }
    public class SphereCollider : Collider { }
    public class MeshCollider : Collider { }

    public static class Graphics
    {
        public static void DrawMeshInstanced(Mesh mesh, int submeshIndex, Material material, Matrix4x4[] matrices, int count) { }
        public static void DrawMeshInstanced(Mesh mesh, int submeshIndex, Material material, Matrix4x4[] matrices) { }
    }

    public class Font : Object
    {
        public Material material { get; set; }
        public static Font CreateDynamicFontFromOSFont(string[] fontnames, int size) { return new Font(); }
        public static Font CreateDynamicFontFromOSFont(string fontname, int size) { return new Font(); }
    }

    public static class Resources
    {
        public static T GetBuiltinResource<T>(string path) where T : Object { return null; }
        public static T Load<T>(string path) where T : Object { return null; }
    }

    public enum HorizontalWrapMode { Wrap, Overflow }
    public enum VerticalWrapMode { Truncate, Overflow }
    public enum TextAnchor { UpperLeft, UpperCenter, UpperRight, MiddleLeft, MiddleCenter, MiddleRight, LowerLeft, LowerCenter, LowerRight }
    public enum TextAlignment { Left, Center, Right }
    public enum FontStyle { Normal, Bold, Italic, BoldAndItalic }

    public class TextMesh : Component
    {
        public string text { get; set; }
        public Font font { get; set; }
        public int fontSize { get; set; }
        public float characterSize { get; set; }
        public TextAnchor anchor { get; set; }
        public TextAlignment alignment { get; set; }
        public Color color { get; set; }
        public FontStyle fontStyle { get; set; }
        public float lineSpacing { get; set; }
        public float offsetZ { get; set; }
    }

    // ── Audio ─────────────────────────────────────────────────
    public class AudioClip : Object
    {
        public float length { get; set; }
        public int frequency { get; set; }
    }

    public class AudioSource : Behaviour
    {
        public AudioClip clip { get; set; }
        public float volume { get; set; }
        public float pitch { get; set; }
        public bool loop { get; set; }
        public bool playOnAwake { get; set; }
        public float spatialBlend { get; set; }
        public int priority { get; set; }
        public float dopplerLevel { get; set; }
        public bool isPlaying { get { return false; } }
        public float time { get; set; }
        public bool ignoreListenerPause { get; set; }
        public void Play() { }
        public void Stop() { }
        public void Pause() { }
        public void UnPause() { }
        public void PlayOneShot(AudioClip clip, float volumeScale) { }
        public void PlayOneShot(AudioClip clip) { }
    }

    public class AudioListener : Behaviour
    {
        public static float volume { get; set; }
        public static bool pause { get; set; }
    }

    // ── Particles ─────────────────────────────────────────────
    public enum ParticleSystemSimulationSpace { Local, World, Custom }
    public enum ParticleSystemShapeType { Sphere, Cone, Box, Circle, Hemisphere, SingleSidedEdge }
    public enum ParticleSystemRenderMode { Billboard, Stretch, HorizontalBillboard, VerticalBillboard, Mesh, None }
    public enum ParticleSystemCurveMode { Constant, Curve, TwoCurves, TwoConstants }

    public struct GradientColorKey { public Color color; public float time; public GradientColorKey(Color col, float t) { color = col; time = t; } }
    public struct GradientAlphaKey { public float alpha; public float time; public GradientAlphaKey(float a, float t) { alpha = a; time = t; } }
    public class Gradient
    {
        public void SetKeys(GradientColorKey[] colorKeys, GradientAlphaKey[] alphaKeys) { }
    }
    public struct Keyframe { public float time; public float value; public Keyframe(float t, float v) { time = t; value = v; } }
    public class AnimationCurve
    {
        public AnimationCurve(params Keyframe[] keys) { }
        public float Evaluate(float t) { return 0f; }
    }

    public class ParticleSystem : Component
    {
        public struct MinMaxCurve
        {
            public MinMaxCurve(float constant) { }
            public MinMaxCurve(float min, AnimationCurve max) { }
            public static implicit operator MinMaxCurve(float constant) { return new MinMaxCurve(constant); }
        }
        public struct MinMaxGradient
        {
            public MinMaxGradient(Gradient g) { }
            public MinMaxGradient(Color c) { }
            public static implicit operator MinMaxGradient(Color c) { return new MinMaxGradient(c); }
            public static implicit operator MinMaxGradient(Gradient g) { return new MinMaxGradient(g); }
        }
        public struct MainModule
        {
            public bool loop { get; set; }
            public bool playOnAwake { get; set; }
            public float duration { get; set; }
            public MinMaxCurve startLifetime { get; set; }
            public MinMaxCurve startSpeed { get; set; }
            public MinMaxCurve startSize { get; set; }
            public MinMaxGradient startColor { get; set; }
            public float gravityModifier { get; set; }
            public ParticleSystemSimulationSpace simulationSpace { get; set; }
            public int maxParticles { get; set; }
            public MinMaxCurve startRotation { get; set; }
        }
        public struct EmissionModule
        {
            public bool enabled { get; set; }
            public MinMaxCurve rateOverTime { get; set; }
            public MinMaxCurve rateOverDistance { get; set; }
        }
        public struct ShapeModule
        {
            public bool enabled { get; set; }
            public ParticleSystemShapeType shapeType { get; set; }
            public float angle { get; set; }
            public float radius { get; set; }
            public Vector3 rotation { get; set; }
            public Vector3 position { get; set; }
        }
        public struct ColorOverLifetimeModule
        {
            public bool enabled { get; set; }
            public MinMaxGradient color { get; set; }
        }
        public struct SizeOverLifetimeModule
        {
            public bool enabled { get; set; }
            public MinMaxCurve size { get; set; }
        }
        public MainModule main { get { return new MainModule(); } }
        public EmissionModule emission { get { return new EmissionModule(); } }
        public ShapeModule shape { get { return new ShapeModule(); } }
        public ColorOverLifetimeModule colorOverLifetime { get { return new ColorOverLifetimeModule(); } }
        public SizeOverLifetimeModule sizeOverLifetime { get { return new SizeOverLifetimeModule(); } }
        public void Play() { }
        public void Stop() { }
        public void Clear() { }
        public void Emit(int count) { }
    }

    public class ParticleSystemRenderer : Renderer
    {
        public ParticleSystemRenderMode renderMode { get; set; }
    }

    public class Animator : Behaviour
    {
        public static int StringToHash(string name) { return 0; }
        public void SetFloat(int id, float value, float dampTime, float deltaTime) { }
        public void SetFloat(int id, float value) { }
        public void SetFloat(string name, float value) { }
        public void SetTrigger(int id) { }
        public void SetInteger(int id, int value) { }
        public float speed { get; set; }
    }

    // ── RenderSettings ────────────────────────────────────────
    public class MaterialPropertyBlock
    {
        public void SetColor(string name, Color value) { }
        public void SetFloat(string name, float value) { }
    }

    public static class RenderSettings
    {
        public static Rendering.AmbientMode ambientMode { get; set; }
        public static Color ambientSkyColor { get; set; }
        public static Color ambientEquatorColor { get; set; }
        public static Color ambientGroundColor { get; set; }
        public static bool fog { get; set; }
        public static FogMode fogMode { get; set; }
        public static Color fogColor { get; set; }
        public static float fogDensity { get; set; }
        public static Material skybox { get; set; }
    }

    public class Canvas : Behaviour
    {
        public RenderMode renderMode { get; set; }
        public int sortingOrder { get; set; }
        public Camera worldCamera { get; set; }
    }
    public enum RenderMode { ScreenSpaceOverlay, ScreenSpaceCamera, WorldSpace }

    public class CanvasGroup : Behaviour
    {
        public float alpha { get; set; }
        public bool interactable { get; set; }
        public bool blocksRaycasts { get; set; }
    }
}

namespace UnityEngine.Rendering
{
    public enum ShadowCastingMode { Off, On, TwoSided, ShadowsOnly }
    public enum AmbientMode { Skybox, Trilight, Flat, Custom }
    public class GraphicsSettings : UnityEngine.Object
    {
        public static UnityEngine.Shader defaultRenderPipeline { get; set; }
    }
}

namespace UnityEngine.Events
{
    public delegate void UnityAction();
    public class UnityEvent
    {
        public void AddListener(UnityAction call) { }
        public void RemoveListener(UnityAction call) { }
        public void RemoveAllListeners() { }
        public void Invoke() { }
    }
}

namespace UnityEngine.UI
{
    public class Graphic : UnityEngine.Behaviour
    {
        public UnityEngine.Color color { get; set; }
        public bool raycastTarget { get; set; }
        public UnityEngine.RectTransform rectTransform { get { return null; } }
    }

    public class Image : Graphic
    {
        public UnityEngine.Sprite sprite { get; set; }
        public bool preserveAspect { get; set; }
        public Image.Type type { get; set; }
        public enum Type { Simple, Sliced, Tiled, Filled }
        public float fillAmount { get; set; }
    }

    public class RawImage : Graphic
    {
        public UnityEngine.Texture texture { get; set; }
        public UnityEngine.Rect uvRect { get; set; }
    }

    public class Text : Graphic
    {
        public string text { get; set; }
        public UnityEngine.Font font { get; set; }
        public int fontSize { get; set; }
        public UnityEngine.TextAnchor alignment { get; set; }
        public UnityEngine.FontStyle fontStyle { get; set; }
        public UnityEngine.HorizontalWrapMode horizontalOverflow { get; set; }
        public UnityEngine.VerticalWrapMode verticalOverflow { get; set; }
        public float lineSpacing { get; set; }
        public bool resizeTextForBestFit { get; set; }
        public bool supportRichText { get; set; }
    }

    public class Selectable : UnityEngine.EventSystems.UIBehaviour
    {
        public Graphic targetGraphic { get; set; }
        public bool interactable { get; set; }
        public UnityEngine.UI.ColorBlock colors { get; set; }
    }

    public struct ColorBlock { public UnityEngine.Color normalColor; public UnityEngine.Color highlightedColor; public UnityEngine.Color pressedColor; public UnityEngine.Color selectedColor; public UnityEngine.Color disabledColor; }

    public class Button : Selectable
    {
        [Serializable] public class ButtonClickedEvent : UnityEngine.Events.UnityEvent { }
        public ButtonClickedEvent onClick { get { return new ButtonClickedEvent(); } set { } }
    }

    public class CanvasScaler : UnityEngine.EventSystems.UIBehaviour
    {
        public enum ScaleMode { ConstantPixelSize, ScaleWithScreenSize, ConstantPhysicalSize }
        public ScaleMode uiScaleMode { get; set; }
        public UnityEngine.Vector2 referenceResolution { get; set; }
        public float matchWidthOrHeight { get; set; }
    }

    public class GraphicRaycaster : UnityEngine.EventSystems.UIBehaviour { }
}

namespace UnityEngine.EventSystems
{
    public class UIBehaviour : UnityEngine.MonoBehaviour { }
    public class EventSystem : UIBehaviour
    {
        public static EventSystem current { get { return null; } }
    }
    public class StandaloneInputModule : UIBehaviour { }
}

namespace UnityEngine.Video
{
    public enum VideoSource { VideoClip, Url }
    public enum VideoRenderMode { APIOnly, RenderTexture, MaterialOverride, Renderer, CameraFarPlane, CameraNearPlane }
    public enum VideoAspectRatio { NoScaling, FitVertically, FitHorizontally, FitInside, FitOutside, Stretch }
    public enum VideoAudioOutputMode { None, AudioSource, Direct, APIOnly }

    public class VideoClip : UnityEngine.Object { }

    public class VideoPlayer : UnityEngine.Behaviour
    {
        public delegate void EventHandler(VideoPlayer source);
        public delegate void ErrorEventHandler(VideoPlayer source, string message);
        public string url { get; set; }
        public VideoClip clip { get; set; }
        public VideoSource source { get; set; }
        public bool playOnAwake { get; set; }
        public bool isLooping { get; set; }
        public bool waitForFirstFrame { get; set; }
        public bool skipOnDrop { get; set; }
        public VideoRenderMode renderMode { get; set; }
        public UnityEngine.RenderTexture targetTexture { get; set; }
        public VideoAspectRatio aspectRatio { get; set; }
        public VideoAudioOutputMode audioOutputMode { get; set; }
        public ushort controlledAudioTrackCount { get; set; }
        public ushort audioTrackCount { get { return 0; } }
        public bool isPrepared { get { return false; } }
        public bool isPlaying { get { return false; } }
        public double time { get; set; }
        public double length { get { return 0; } }
        public float playbackSpeed { get; set; }
        public event EventHandler prepareCompleted;
        public event EventHandler loopPointReached;
        public event EventHandler started;
        public event ErrorEventHandler errorReceived;
        public void Prepare() { }
        public void Play() { }
        public void Stop() { }
        public void Pause() { }
        public bool EnableAudioTrack(ushort trackIndex, bool enabled) { return true; }
        public void SetTargetAudioSource(ushort trackIndex, UnityEngine.AudioSource source) { }
    }
}

namespace UnityEngine.Networking
{
    public class DownloadHandler { }
    public class DownloadHandlerFile : DownloadHandler
    {
        public DownloadHandlerFile(string path) { }
    }
    public class UnityWebRequestAsyncOperation : UnityEngine.YieldInstruction { }
    public class UnityWebRequest : IDisposable
    {
        public enum Result { InProgress, Success, ConnectionError, ProtocolError, DataProcessingError }
        public UnityWebRequest(string url) { }
        public UnityWebRequest(string url, string method) { }
        public DownloadHandler downloadHandler { get; set; }
        public Result result { get { return Result.Success; } }
        public string error { get { return ""; } }
        public UnityWebRequestAsyncOperation SendWebRequest() { return new UnityWebRequestAsyncOperation(); }
        public void Dispose() { }
    }
}

namespace UnityEngine
{
    public class Sprite : Object { }
}

namespace UnityEngine.SceneManagement
{
    public struct Scene
    {
        public string name { get { return ""; } }
        public string path { get { return ""; } }
        public bool IsValid() { return true; }
    }
    public static class SceneManager
    {
        public static Scene GetActiveScene() { return new Scene(); }
    }
}
