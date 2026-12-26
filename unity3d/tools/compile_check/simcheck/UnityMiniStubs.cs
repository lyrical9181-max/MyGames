// 컴파일 검증 전용 최소 UnityEngine 스텁 (실제 Unity 가 아닌 dotnet 에서 RacerData.cs/RaceEngine.cs 를 빌드하기 위한 것)
using System;
using System.Globalization;

namespace UnityEngine
{
    public struct Color
    {
        public float r, g, b, a;
        public Color(float r, float g, float b, float a = 1f) { this.r = r; this.g = g; this.b = b; this.a = a; }
        public static Color white { get { return new Color(1, 1, 1, 1); } }
    }
    public static class ColorUtility
    {
        public static string ToHtmlStringRGB(Color c)
        {
            return ((int)(Math.Min(1f, Math.Max(0f, c.r)) * 255f)).ToString("X2") + ((int)(Math.Min(1f, Math.Max(0f, c.g)) * 255f)).ToString("X2") + ((int)(Math.Min(1f, Math.Max(0f, c.b)) * 255f)).ToString("X2");
        }
    }
    [AttributeUsage(AttributeTargets.Field)] public class HeaderAttribute : Attribute { public HeaderAttribute(string h) { } }
    [AttributeUsage(AttributeTargets.Field)] public class TooltipAttribute : Attribute { public TooltipAttribute(string t) { } }
    [AttributeUsage(AttributeTargets.Field)] public class SerializeField : Attribute { }
    [AttributeUsage(AttributeTargets.Class)] public class DisallowMultipleComponent : Attribute { }
    public class Object { }
    public class Component : Object { public UnityEngine.GameObject gameObject; public T GetComponent<T>() { return default(T); } }
    public class Behaviour : Component { public bool enabled; }
    public class MonoBehaviour : Behaviour { }
    public class GameObject : Object { public string name; public T GetComponent<T>() { return default(T); } }
    public static class Time { public static float deltaTime; public static float unscaledDeltaTime; public static float time; public static float unscaledTime; public static float fixedDeltaTime; }
    public static class Random
    {
        private static readonly System.Random R = new System.Random(12345);
        public static int Range(int min, int max) { return min <= max ? R.Next(min, max) : min; }
        public static float Range(float min, float max) { return min + (float)R.NextDouble() * (max - min); }
        public static float value { get { return (float)R.NextDouble(); } }
    }
    public static class Mathf
    {
        public const float PI = (float)Math.PI;
        public static float Sin(float f) { return (float)Math.Sin(f); }
        public static float Cos(float f) { return (float)Math.Cos(f); }
        public static float Abs(float f) { return Math.Abs(f); }
        public static float Min(float a, float b) { return Math.Min(a, b); }
        public static float Max(float a, float b) { return Math.Max(a, b); }
        public static int Min(int a, int b) { return Math.Min(a, b); }
        public static int Max(int a, int b) { return Math.Max(a, b); }
        public static float Clamp(float v, float a, float b) { return v < a ? a : (v > b ? b : v); }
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
        public static int RoundToInt(float f) { return (int)Math.Round(f); }
        public static int FloorToInt(float f) { return (int)Math.Floor(f); }
        public static int CeilToInt(float f) { return (int)Math.Ceiling(f); }
    }
}
